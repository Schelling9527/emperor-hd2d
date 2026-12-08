#!/usr/bin/env python3
"""
Slice assets/raw/emperor_sheet.png into aligned transparent RGBA PNGs for Godot.

Outputs:
  - assets/sprites/emperor/emperor_hero.png
  - assets/sprites/emperor/emperor_idle.png          (4x1 horizontal strip)
  - assets/sprites/emperor/actions/*.png             (8 unified-canvas poses)
  - assets/sprites/emperor/portraits/*.png           (6 unified-square portraits)
  - assets/sprites/emperor/props/*.png               (3 props: throne, banner_small, banner_large)
  - assets/sprites/emperor/walk/*.png                (4 directional walk strips)
  - assets/raw/crop_preview.png                      (visual QA overlay on original sheet)
"""

from collections import deque
from pathlib import Path
from typing import Dict, List, Tuple

import numpy as np
from PIL import Image, ImageDraw, ImageFont


PROJECT_ROOT = Path(__file__).resolve().parent.parent
INPUT_PATH = PROJECT_ROOT / "assets" / "raw" / "emperor_sheet.png"
PREVIEW_PATH = PROJECT_ROOT / "assets" / "raw" / "crop_preview.png"
OUT_ROOT = PROJECT_ROOT / "assets" / "sprites" / "emperor"

# Foreground alpha threshold for segmentation (filters out faint alpha <= 24 haze)
SEG_ALPHA_THRESHOLD = 28
# Padding added to max(width, height) for unified cells
CELL_PADDING = 4
# Flood-fill color tolerance when removing opaque white/near-white backgrounds
BG_FLOOD_TOLERANCE = 18


def remove_background_safe(img: Image.Image) -> Tuple[np.ndarray, str]:
    """
    Safely remove background without touching internal white face or inner lining.
    - If image already has true alpha transparency at corners (alpha <= 10),
      keep original alpha, clear faint edge-connected haze (alpha <= 22) and
      tiny residual noise (alpha <= 12), plus 1px semi-transparent bright fringe.
    - Otherwise perform 4-neighbor BFS flood fill from all 4 edges with tolerance
      ~18 against corner background color, then clean 1px bright semi-transparent fringe.
    """
    rgba = img.convert("RGBA")
    arr = np.array(rgba, dtype=np.uint8)
    h, w, _ = arr.shape

    corners = [arr[0, 0], arr[0, w - 1], arr[h - 1, 0], arr[h - 1, w - 1]]
    corner_alphas = [int(c[3]) for c in corners]
    has_true_alpha = all(a <= 10 for a in corner_alphas)

    if has_true_alpha:
        mode_note = f"true RGBA alpha detected (corner alphas={corner_alphas}); cleaned haze + 1px white fringe"
        # 1. Clear faint edge-connected alpha <= 22 haze via BFS
        low_alpha = arr[:, :, 3] <= 22
        visited = np.zeros((h, w), dtype=bool)
        q: deque[Tuple[int, int]] = deque()
        for x in range(w):
            if low_alpha[0, x] and not visited[0, x]:
                visited[0, x] = True
                q.append((0, x))
            if low_alpha[h - 1, x] and not visited[h - 1, x]:
                visited[h - 1, x] = True
                q.append((h - 1, x))
        for y in range(h):
            if low_alpha[y, 0] and not visited[y, 0]:
                visited[y, 0] = True
                q.append((y, 0))
            if low_alpha[y, w - 1] and not visited[y, w - 1]:
                visited[y, w - 1] = True
                q.append((y, w - 1))

        while q:
            cy, cx = q.popleft()
            for dy, dx in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                ny, nx = cy + dy, cx + dx
                if 0 <= ny < h and 0 <= nx < w and low_alpha[ny, nx] and not visited[ny, nx]:
                    visited[ny, nx] = True
                    q.append((ny, nx))

        arr[visited, 3] = 0
        # Also zero out ultra-faint residual haze everywhere (alpha <= 12)
        arr[arr[:, :, 3] <= 12, 3] = 0
    else:
        bg_rgb = np.median(np.array([c[:3] for c in corners], dtype=np.float32), axis=0)
        mode_note = (
            f"opaque background detected (median RGB={bg_rgb.astype(int).tolist()}); "
            f"edge flood-fill (tol={BG_FLOOD_TOLERANCE}) + 1px white fringe cleanup"
        )
        rgb = arr[:, :, :3].astype(np.int16)
        diff = np.max(np.abs(rgb - bg_rgb.astype(np.int16)), axis=2)
        is_bg_candidate = (diff <= BG_FLOOD_TOLERANCE) | (arr[:, :, 3] <= 12)

        visited = np.zeros((h, w), dtype=bool)
        q = deque()
        for x in range(w):
            if is_bg_candidate[0, x] and not visited[0, x]:
                visited[0, x] = True
                q.append((0, x))
            if is_bg_candidate[h - 1, x] and not visited[h - 1, x]:
                visited[h - 1, x] = True
                q.append((h - 1, x))
        for y in range(h):
            if is_bg_candidate[y, 0] and not visited[y, 0]:
                visited[y, 0] = True
                q.append((y, 0))
            if is_bg_candidate[y, w - 1] and not visited[y, w - 1]:
                visited[y, w - 1] = True
                q.append((y, w - 1))

        while q:
            cy, cx = q.popleft()
            for dy, dx in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                ny, nx = cy + dy, cx + dx
                if 0 <= ny < h and 0 <= nx < w and is_bg_candidate[ny, nx] and not visited[ny, nx]:
                    visited[ny, nx] = True
                    q.append((ny, nx))

        arr[visited, 3] = 0

    # Clean 1px semi-transparent near-white edge halo adjacent to transparent background
    trans = arr[:, :, 3] == 0
    adj_trans = np.zeros((h, w), dtype=bool)
    adj_trans[1:, :] |= trans[:-1, :]
    adj_trans[:-1, :] |= trans[1:, :]
    adj_trans[:, 1:] |= trans[:, :-1]
    adj_trans[:, :-1] |= trans[:, 1:]

    min_rgb = np.min(arr[:, :, :3], axis=2)
    white_fringe = adj_trans & (arr[:, :, 3] > 0) & (arr[:, :, 3] < 210) & (min_rgb >= 220)
    arr[white_fringe, 3] = 0
    # Zero RGB on fully transparent pixels for clean compression
    arr[arr[:, :, 3] == 0, :3] = 0
    return arr, mode_note


def find_components(mask: np.ndarray, x0: int = 0, y0: int = 0) -> List[Dict]:
    """Find 8-connected components in a binary mask."""
    sh, sw = mask.shape
    vis = np.zeros((sh, sw), dtype=bool)
    comps: List[Dict] = []

    for y in range(sh):
        for x in range(sw):
            if mask[y, x] and not vis[y, x]:
                q: deque[Tuple[int, int]] = deque([(y, x)])
                vis[y, x] = True
                coords: List[Tuple[int, int]] = []
                miny = maxy = y
                minx = maxx = x
                while q:
                    cy, cx = q.popleft()
                    coords.append((cy, cx))
                    if cy < miny:
                        miny = cy
                    if cy > maxy:
                        maxy = cy
                    if cx < minx:
                        minx = cx
                    if cx > maxx:
                        maxx = cx
                    for dy in (-1, 0, 1):
                        for dx in (-1, 0, 1):
                            if dy == 0 and dx == 0:
                                continue
                            ny, nx = cy + dy, cx + dx
                            if 0 <= ny < sh and 0 <= nx < sw and mask[ny, nx] and not vis[ny, nx]:
                                vis[ny, nx] = True
                                q.append((ny, nx))
                comps.append({
                    "area": len(coords),
                    "bbox": (minx + x0, miny + y0, maxx + x0, maxy + y0),
                    "coords": coords,
                    "origin": (x0, y0),
                })
    return comps


def extract_clean_crop(
    arr: np.ndarray,
    region_bbox: Tuple[int, int, int, int],
    min_component_area: int = 25,
    keep_only_largest: bool = False,
) -> Tuple[Image.Image, Tuple[int, int, int, int], float]:
    """
    Extract a denoised RGBA sprite crop from `region_bbox` (inclusive x0, y0, x1, y1).
    Returns:
      - tightly cropped RGBA PIL Image
      - tight bbox in original image coords (x0, y0, x1, y1 inclusive)
      - anchor_x_in_crop: horizontal center-of-mass of the lower body (for jitter-free alignment)
    """
    rx0, ry0, rx1, ry1 = region_bbox
    sub = arr[ry0 : ry1 + 1, rx0 : rx1 + 1].copy()
    sub_mask = sub[:, :, 3] >= SEG_ALPHA_THRESHOLD
    comps = find_components(sub_mask, 0, 0)

    if not comps:
        raise ValueError(f"No foreground pixels found in region {region_bbox}")

    comps.sort(key=lambda c: c["area"], reverse=True)
    if keep_only_largest:
        kept = [comps[0]]
    else:
        kept = [c for c in comps if c["area"] >= min_component_area]
        if not kept:
            kept = [comps[0]]

    keep_mask = np.zeros_like(sub_mask, dtype=bool)
    for c in kept:
        for cy, cx in c["coords"]:
            keep_mask[cy, cx] = True

    # Dilate keep_mask by 1px to preserve soft 1px dark AA edges of kept components
    dilated = keep_mask.copy()
    dilated[1:, :] |= keep_mask[:-1, :]
    dilated[:-1, :] |= keep_mask[1:, :]
    dilated[:, 1:] |= keep_mask[:, :-1]
    dilated[:, :-1] |= keep_mask[:, 1:]

    sub[~dilated] = 0
    # Compute tight bbox on alpha >= 20 pixels inside kept mask
    valid = (sub[:, :, 3] >= 20) & dilated
    ys, xs = np.where(valid)
    min_y, max_y = int(ys.min()), int(ys.max())
    min_x, max_x = int(xs.min()), int(xs.max())

    tight_arr = sub[min_y : max_y + 1, min_x : max_x + 1]
    tight_bbox = (rx0 + min_x, ry0 + min_y, rx0 + max_x, ry0 + max_y)

    # Compute lower-body horizontal center (bottom 45% of sprite height) for stable foot centering
    th, tw, _ = tight_arr.shape
    foot_start = int(th * 0.55)
    foot_alpha = tight_arr[foot_start:, :, 3].astype(np.float64)
    total_w = float(foot_alpha.sum())
    if total_w > 0.0:
        x_indices = np.arange(tw, dtype=np.float64)
        anchor_x = float((foot_alpha.sum(axis=0) * x_indices).sum() / total_w)
    else:
        anchor_x = tw * 0.5

    return Image.fromarray(tight_arr, mode="RGBA"), tight_bbox, anchor_x


def find_x_clusters(
    mask: np.ndarray,
    x0: int,
    y0: int,
    x1: int,
    y1: int,
    min_gap: int = 8,
    min_width: int = 20,
) -> List[Tuple[int, int, int, int]]:
    """Cluster foreground columns inside a Y-band into horizontal sprite slots."""
    sub = mask[y0 : y1 + 1, x0 : x1 + 1]
    col_has_px = sub.sum(axis=0) > 0

    raw_runs: List[Tuple[int, int]] = []
    in_run = False
    start = 0
    for i, val in enumerate(col_has_px):
        if val and not in_run:
            in_run = True
            start = i
        elif not val and in_run:
            in_run = False
            raw_runs.append((start, i - 1))
    if in_run:
        raw_runs.append((start, len(col_has_px) - 1))

    # Merge tiny horizontal gaps (< min_gap) so detached emotion icons stay with their portrait
    merged: List[Tuple[int, int]] = []
    for a, b in raw_runs:
        if merged and (a - merged[-1][1] - 1) < min_gap:
            merged[-1] = (merged[-1][0], b)
        else:
            merged.append((a, b))

    slots: List[Tuple[int, int, int, int]] = []
    for a, b in merged:
        if (b - a + 1) < min_width:
            continue
        col_slice = sub[:, a : b + 1]
        ys = np.where(col_slice.sum(axis=1) > 0)[0]
        if len(ys) == 0:
            continue
        slots.append((x0 + a, y0 + int(ys.min()), x0 + b, y0 + int(ys.max())))
    return slots


def place_in_cell(
    crop: Image.Image,
    cell_w: int,
    cell_h: int,
    align: str = "bottom_center",
    bottom_margin: int = 2,
    anchor_x: float = -1.0,
) -> Image.Image:
    """Place an RGBA crop onto a transparent cell with specified alignment."""
    canvas = Image.new("RGBA", (cell_w, cell_h), (0, 0, 0, 0))
    cw, ch = crop.size

    if align == "bottom_anchor" and anchor_x >= 0.0:
        # Align foot/body center-of-mass to cell horizontal center while clamping inside cell
        px = int(round(cell_w * 0.5 - anchor_x))
        px = max(0, min(cell_w - cw, px))
        py = max(0, cell_h - bottom_margin - ch)
    elif align == "bottom_center":
        px = (cell_w - cw) // 2
        py = max(0, cell_h - bottom_margin - ch)
    elif align == "center":
        px = (cell_w - cw) // 2
        py = (cell_h - ch) // 2
    else:
        raise ValueError(f"Unsupported align mode: {align}")

    canvas.paste(crop, (px, py), crop)
    return canvas


def build_strip(
    crops: List[Tuple[Image.Image, Tuple[int, int, int, int], float]],
    pad: int = CELL_PADDING,
    use_foot_anchor: bool = True,
) -> Tuple[Image.Image, Tuple[int, int]]:
    """Build an equal-width horizontal sprite strip (N x 1) with bottom + horizontal alignment."""
    max_w = max(c[0].size[0] for c in crops)
    max_h = max(c[0].size[1] for c in crops)
    cell_w = max_w + pad
    cell_h = max_h + pad

    strip = Image.new("RGBA", (cell_w * len(crops), cell_h), (0, 0, 0, 0))
    for idx, (crop, _bbox, anchor_x) in enumerate(crops):
        cell = place_in_cell(
            crop,
            cell_w,
            cell_h,
            align="bottom_anchor" if use_foot_anchor else "bottom_center",
            bottom_margin=pad // 2,
            anchor_x=anchor_x,
        )
        strip.paste(cell, (idx * cell_w, 0), cell)
    return strip, (cell_w, cell_h)


def draw_qa_preview(
    orig_rgba: Image.Image,
    annotations: List[Tuple[Tuple[int, int, int, int], str, Tuple[int, int, int]]],
    out_path: Path,
) -> None:
    """Render visual QA preview with crisp colored boxes and labels over white-backed sheet."""
    base = Image.new("RGBA", orig_rgba.size, (245, 245, 245, 255))
    base.alpha_composite(orig_rgba)
    preview = base.convert("RGB")
    draw = ImageDraw.Draw(preview)

    try:
        font = ImageFont.truetype("arial.ttf", 13)
    except OSError:
        font = ImageFont.load_default()

    for (x0, y0, x1, y1), label, color in annotations:
        # Draw 2px crisp bounding box
        draw.rectangle([x0, y0, x1, y1], outline=color, width=2)
        # Draw solid label pill at top-left of box
        tb = draw.textbbox((0, 0), label, font=font)
        tw = tb[2] - tb[0]
        th = tb[3] - tb[1]
        ly = max(2, y0 - th - 5)
        lx = max(2, min(preview.width - tw - 8, x0))
        draw.rectangle([lx, ly, lx + tw + 6, ly + th + 4], fill=color)
        draw.text((lx + 3, ly + 1), label, fill=(255, 255, 255), font=font)

    out_path.parent.mkdir(parents=True, exist_ok=True)
    preview.save(out_path, "PNG")


def main() -> None:
    if not INPUT_PATH.exists():
        raise FileNotFoundError(f"Input sheet not found: {INPUT_PATH}")

    orig_img = Image.open(INPUT_PATH).convert("RGBA")
    arr, bg_note = remove_background_safe(orig_img)
    print(f"[1] Input: {INPUT_PATH.relative_to(PROJECT_ROOT)} ({orig_img.size[0]}x{orig_img.size[1]})")
    print(f"    Background removal: {bg_note}")

    mask = arr[:, :, 3] >= SEG_ALPHA_THRESHOLD

    # Create output directories
    actions_dir = OUT_ROOT / "actions"
    portraits_dir = OUT_ROOT / "portraits"
    props_dir = OUT_ROOT / "props"
    walk_dir = OUT_ROOT / "walk"
    for d in (OUT_ROOT, actions_dir, portraits_dir, props_dir, walk_dir):
        d.mkdir(parents=True, exist_ok=True)

    qa_boxes: List[Tuple[Tuple[int, int, int, int], str, Tuple[int, int, int]]] = []

    # ------------------------------------------------------------------
    # A. Hero portrait (top-left, x: 0..335, y: 0..640)
    # ------------------------------------------------------------------
    hero_crop, hero_bbox, _ = extract_clean_crop(arr, (0, 0, 334, 640), keep_only_largest=True)
    hero_canvas = place_in_cell(
        hero_crop,
        hero_crop.size[0] + CELL_PADDING,
        hero_crop.size[1] + CELL_PADDING,
        align="center",
    )
    hero_path = OUT_ROOT / "emperor_hero.png"
    hero_canvas.save(hero_path, "PNG")
    qa_boxes.append((hero_bbox, "emperor_hero.png", (215, 45, 45)))
    print(f"[2] Hero: emperor_hero.png -> {hero_canvas.size[0]}x{hero_canvas.size[1]} (tight={hero_crop.size[0]}x{hero_crop.size[1]})")

    # ------------------------------------------------------------------
    # B. Idle 4-frame horizontal strip (x: 335..860, y: 52..255; excludes title y:9..48)
    # ------------------------------------------------------------------
    idle_slots = find_x_clusters(mask, 335, 52, 860, 255, min_gap=8, min_width=40)
    assert len(idle_slots) == 4, f"Expected 4 idle frames, got {len(idle_slots)}: {idle_slots}"
    idle_items = [extract_clean_crop(arr, slot, min_component_area=25) for slot in idle_slots]
    idle_strip, (idle_cw, idle_ch) = build_strip(idle_items, pad=CELL_PADDING, use_foot_anchor=True)
    idle_path = OUT_ROOT / "emperor_idle.png"
    idle_strip.save(idle_path, "PNG")
    for idx, (_c, bbox, _ax) in enumerate(idle_items):
        qa_boxes.append((bbox, f"idle[{idx}]", (22, 145, 62)))
    print(
        f"[3] Idle (4x1): emperor_idle.png -> cell={idle_cw}x{idle_ch}, "
        f"total={idle_strip.size[0]}x{idle_strip.size[1]} "
        f"(raw frames={[c[0].size for c in idle_items]})"
    )

    # ------------------------------------------------------------------
    # C. Actions (4) + Special (4) = 8 unified-canvas poses
    #    Y band 715..934 strictly excludes black titles (671..711) and gray Chinese labels (938..958)
    # ------------------------------------------------------------------
    action_names = [
        "bow.png",
        "sit.png",
        "summon.png",
        "command.png",
        "angry.png",
        "think.png",
        "tired.png",
        "happy.png",
    ]
    action_slots = find_x_clusters(mask, 10, 715, 1220, 934, min_gap=10, min_width=50)
    assert len(action_slots) == 8, f"Expected 8 action/special poses, got {len(action_slots)}: {action_slots}"
    action_items = [extract_clean_crop(arr, slot, min_component_area=25) for slot in action_slots]
    act_cw = max(item[0].size[0] for item in action_items) + CELL_PADDING
    act_ch = max(item[0].size[1] for item in action_items) + CELL_PADDING
    for name, (crop, bbox, _ax) in zip(action_names, action_items):
        cell = place_in_cell(crop, act_cw, act_ch, align="bottom_center", bottom_margin=CELL_PADDING // 2)
        cell.save(actions_dir / name, "PNG")
        qa_boxes.append((bbox, f"actions/{name}", (28, 102, 205)))
    print(f"[4] Actions (8 files): unified canvas={act_cw}x{act_ch} -> {', '.join(action_names)}")

    # ------------------------------------------------------------------
    # D. Portraits (6 square centered avatars)
    #    Y band 1033..1192, X 0..900 strictly excludes title (988..1027) and gray labels (1198..1216)
    # ------------------------------------------------------------------
    portrait_names = [
        "calm.png",
        "smile.png",
        "angry.png",
        "sad.png",
        "surprised.png",
        "confused.png",
    ]
    portrait_slots = find_x_clusters(mask, 10, 1033, 900, 1192, min_gap=18, min_width=60)
    assert len(portrait_slots) == 6, f"Expected 6 portraits, got {len(portrait_slots)}: {portrait_slots}"
    # Preserve intentional emotion icons (area >= 20, e.g. '!!', '?', anger vein, tear drops)
    portrait_items = [extract_clean_crop(arr, slot, min_component_area=20) for slot in portrait_slots]
    max_p = max(max(item[0].size[0], item[0].size[1]) for item in portrait_items)
    portrait_sq = max_p + 8
    for name, (crop, bbox, _ax) in zip(portrait_names, portrait_items):
        cell = place_in_cell(crop, portrait_sq, portrait_sq, align="center")
        cell.save(portraits_dir / name, "PNG")
        qa_boxes.append((bbox, f"portraits/{name}", (142, 48, 178)))
    print(f"[5] Portraits (6 files): unified square={portrait_sq}x{portrait_sq} -> {', '.join(portrait_names)}")

    # ------------------------------------------------------------------
    # E. Props (bottom-right, x: 910..1228, y: 1025..1205)
    #    Use connected components to avoid black title bar (916..1087, 993..1032) and
    #    exclude stray 15x12 gold dust speck at bottom-left of banner_large (area ~121).
    # ------------------------------------------------------------------
    prop_region = (910, 985, 1228, 1205)
    pr_mask = mask[prop_region[1] : prop_region[3] + 1, prop_region[0] : prop_region[2] + 1]
    pr_comps = find_components(pr_mask, prop_region[0], prop_region[1])
    # Filter out title bar (top y < 1015 and x_max < 1105) and small dust specks (area < 500)
    valid_props = [
        c for c in pr_comps
        if c["area"] >= 500 and not (c["bbox"][1] < 1015 and c["bbox"][2] < 1105)
    ]
    valid_props.sort(key=lambda c: c["bbox"][0])
    assert len(valid_props) == 3, f"Expected 3 props, got {len(valid_props)}: {[c['bbox'] for c in valid_props]}"
    prop_names = ["throne.png", "banner_small.png", "banner_large.png"]
    prop_sizes: List[str] = []
    for name, comp in zip(prop_names, valid_props):
        crop, bbox, _ = extract_clean_crop(arr, comp["bbox"], min_component_area=500, keep_only_largest=True)
        out_img = place_in_cell(
            crop,
            crop.size[0] + CELL_PADDING,
            crop.size[1] + CELL_PADDING,
            align="center",
        )
        out_img.save(props_dir / name, "PNG")
        qa_boxes.append((bbox, f"props/{name}", (204, 112, 16)))
        prop_sizes.append(f"{name}={out_img.size[0]}x{out_img.size[1]}")
    print(f"[6] Props (3 files): {', '.join(prop_sizes)}")

    # ------------------------------------------------------------------
    # F. Optional Walk strips (4 directional cycles: down 6f, up 6f, side_row1 5f, side_row2 5f)
    # ------------------------------------------------------------------
    walk_groups = [
        ("walk_down.png", "wd", (340, 320, 815, 478), 6),
        ("walk_up.png", "wu", (340, 480, 815, 640), 6),
        ("walk_side_1.png", "ws1_", (855, 320, 1222, 478), 5),
        ("walk_side_2.png", "ws2_", (855, 480, 1222, 640), 5),
    ]
    walk_summary: List[str] = []
    for fname, short_tag, (wx0, wy0, wx1, wy1), expected_n in walk_groups:
        w_slots = find_x_clusters(mask, wx0, wy0, wx1, wy1, min_gap=1, min_width=35)
        if len(w_slots) != expected_n:
            print(f"    [Warn] Skipping {fname}: expected {expected_n} frames, got {len(w_slots)}")
            continue
        w_items = [extract_clean_crop(arr, slot, min_component_area=25) for slot in w_slots]
        w_strip, (wcw, wch) = build_strip(w_items, pad=CELL_PADDING, use_foot_anchor=True)
        w_strip.save(walk_dir / fname, "PNG")
        for idx, (_c, bbox, _ax) in enumerate(w_items):
            qa_boxes.append((bbox, f"{short_tag}{idx}", (18, 138, 152)))
        walk_summary.append(f"{fname}({expected_n}x1, cell={wcw}x{wch}, total={w_strip.size[0]}x{w_strip.size[1]})")
    print(f"[7] Walk (optional): {', '.join(walk_summary)}")

    # ------------------------------------------------------------------
    # G. Visual QA preview image
    # ------------------------------------------------------------------
    draw_qa_preview(orig_img, qa_boxes, PREVIEW_PATH)
    print(f"[8] QA Preview saved -> {PREVIEW_PATH.relative_to(PROJECT_ROOT)} ({len(qa_boxes)} boxes)")


if __name__ == "__main__":
    main()
