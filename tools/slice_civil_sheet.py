#!/usr/bin/env python3
"""
Slice assets/raw/civil_officials_sheet.png into aligned transparent RGBA PNGs.

Sheet layout (1536x1024, clean background, no text labels):
  - Left column  (3 heroes):    civil_young, civil_mid, civil_old
  - Middle grid  (6 rows x 9):  rows 0-1 young, rows 2-3 mid, rows 4-5 old
  - Right column (7 rows x 3):  rows 0-2 young (9), rows 3-4 mid (6), rows 5-6 old (6)

Outputs under assets/sprites/officials/{civil_young,civil_mid,civil_old}/:
  - hero.png
  - idle.png
  - report.png
  - sprites/r{0|1}_c{0..8}.png  (18 unified-canvas foot-aligned sprites per age group)
  - portraits/p_{00..08}.png    (square centered portraits: 9 young, 6 mid, 6 old)
  - assets/raw/civil_crop_preview.png (visual QA overlay)
"""

from collections import deque
from pathlib import Path
from typing import Dict, List, Tuple

import numpy as np
from PIL import Image, ImageDraw, ImageFont


PROJECT_ROOT = Path(__file__).resolve().parent.parent
INPUT_PATH = PROJECT_ROOT / "assets" / "raw" / "civil_officials_sheet.png"
PREVIEW_PATH = PROJECT_ROOT / "assets" / "raw" / "civil_crop_preview.png"
OUT_ROOT = PROJECT_ROOT / "assets" / "sprites" / "officials"

SEG_ALPHA_THRESHOLD = 28
CELL_PADDING = 4
BG_FLOOD_TOLERANCE = 18

AGE_GROUPS = ["civil_young", "civil_mid", "civil_old"]
# (local_row, col) for idle.png and report.png (holding tablet/memorial) per age group
IDLE_POSE_SLOTS: Dict[str, Tuple[int, int]] = {
    "civil_young": (0, 0),
    "civil_mid": (0, 0),
    "civil_old": (0, 0),
}
REPORT_POSE_SLOTS: Dict[str, Tuple[int, int]] = {
    "civil_young": (1, 1),  # standing upright holding wooden tablet (笏板)
    "civil_mid": (1, 2),    # standing holding unfolded memorial scroll (奏折)
    "civil_old": (0, 6),    # standing holding wooden tablet facing audience
}
PORTRAIT_ROW_RANGES: Dict[str, List[int]] = {
    "civil_young": [0, 1, 2],  # 9 portraits
    "civil_mid": [3, 4],       # 6 portraits
    "civil_old": [5, 6],       # 6 portraits
}


def remove_background_safe(img: Image.Image) -> Tuple[np.ndarray, str]:
    """
    Safely remove background while strictly protecting internal white pixels
    (faces, white inner collars, and the elder official's white beard).
    - If corners already have true alpha (alpha <= 10), keep original alpha,
      clean edge-connected haze (alpha <= 22) + faint noise (alpha <= 12),
      and trim 1px semi-transparent near-white outer fringe.
    - If opaque white/near-white background, flood-fill from all 4 outer edges
      with tolerance 18 and clean 1px bright semi-transparent boundary fringe.
    """
    rgba = img.convert("RGBA")
    arr = np.array(rgba, dtype=np.uint8)
    h, w, _ = arr.shape

    corners = [arr[0, 0], arr[0, w - 1], arr[h - 1, 0], arr[h - 1, w - 1]]
    corner_alphas = [int(c[3]) for c in corners]
    has_true_alpha = all(a <= 10 for a in corner_alphas)

    if has_true_alpha:
        mode_note = (
            f"true RGBA alpha detected (corner alphas={corner_alphas}); "
            "edge-haze BFS cleanup + 1px outer white-fringe cleanup"
        )
        low_alpha = arr[:, :, 3] <= 22
        visited = np.zeros((h, w), dtype=bool)
        q: deque[Tuple[int, int]] = deque()
        for x in range(w):
            for y in (0, h - 1):
                if low_alpha[y, x] and not visited[y, x]:
                    visited[y, x] = True
                    q.append((y, x))
        for y in range(h):
            for x in (0, w - 1):
                if low_alpha[y, x] and not visited[y, x]:
                    visited[y, x] = True
                    q.append((y, x))

        while q:
            cy, cx = q.popleft()
            for dy, dx in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                ny, nx = cy + dy, cx + dx
                if 0 <= ny < h and 0 <= nx < w and low_alpha[ny, nx] and not visited[ny, nx]:
                    visited[ny, nx] = True
                    q.append((ny, nx))

        arr[visited, 3] = 0
        arr[arr[:, :, 3] <= 12, 3] = 0
    else:
        bg_rgb = np.median(np.array([c[:3] for c in corners], dtype=np.float32), axis=0)
        mode_note = (
            f"opaque background detected (median RGB={bg_rgb.astype(int).tolist()}); "
            f"edge flood-fill (tol={BG_FLOOD_TOLERANCE}) + 1px outer white-fringe cleanup"
        )
        rgb = arr[:, :, :3].astype(np.int16)
        diff = np.max(np.abs(rgb - bg_rgb.astype(np.int16)), axis=2)
        is_bg_candidate = (diff <= BG_FLOOD_TOLERANCE) | (arr[:, :, 3] <= 12)

        visited = np.zeros((h, w), dtype=bool)
        q = deque()
        for x in range(w):
            for y in (0, h - 1):
                if is_bg_candidate[y, x] and not visited[y, x]:
                    visited[y, x] = True
                    q.append((y, x))
        for y in range(h):
            for x in (0, w - 1):
                if is_bg_candidate[y, x] and not visited[y, x]:
                    visited[y, x] = True
                    q.append((y, x))

        while q:
            cy, cx = q.popleft()
            for dy, dx in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                ny, nx = cy + dy, cx + dx
                if 0 <= ny < h and 0 <= nx < w and is_bg_candidate[ny, nx] and not visited[ny, nx]:
                    visited[ny, nx] = True
                    q.append((ny, nx))

        arr[visited, 3] = 0

    # Clean only 1px semi-transparent bright fringe touching outer transparent pixels
    trans = arr[:, :, 3] == 0
    adj_trans = np.zeros((h, w), dtype=bool)
    adj_trans[1:, :] |= trans[:-1, :]
    adj_trans[:-1, :] |= trans[1:, :]
    adj_trans[:, 1:] |= trans[:, :-1]
    adj_trans[:, :-1] |= trans[:, 1:]

    min_rgb = np.min(arr[:, :, :3], axis=2)
    white_fringe = adj_trans & (arr[:, :, 3] > 0) & (arr[:, :, 3] < 210) & (min_rgb >= 220)
    arr[white_fringe, 3] = 0
    arr[arr[:, :, 3] == 0, :3] = 0
    return arr, mode_note


def find_bands(sub_mask: np.ndarray, axis: int, offset: int, min_gap: int = 1, min_len: int = 10) -> List[Tuple[int, int]]:
    """Find contiguous foreground intervals along `axis` (0 = Y bands, 1 = X bands)."""
    counts = sub_mask.sum(axis=1 - axis)
    raw: List[Tuple[int, int]] = []
    in_b = False
    start = 0
    for i, c in enumerate(counts):
        if c > 0 and not in_b:
            in_b = True
            start = i
        elif c == 0 and in_b:
            in_b = False
            raw.append((start, i - 1))
    if in_b:
        raw.append((start, len(counts) - 1))

    merged: List[Tuple[int, int]] = []
    for a, b in raw:
        if merged and (a - merged[-1][1] - 1) < min_gap:
            merged[-1] = (merged[-1][0], b)
        else:
            merged.append((a, b))

    return [(a + offset, b + offset) for a, b in merged if (b - a + 1) >= min_len]


def find_components(mask: np.ndarray) -> List[Dict]:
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
                while q:
                    cy, cx = q.popleft()
                    coords.append((cy, cx))
                    for dy in (-1, 0, 1):
                        for dx in (-1, 0, 1):
                            if dy == 0 and dx == 0:
                                continue
                            ny, nx = cy + dy, cx + dx
                            if 0 <= ny < sh and 0 <= nx < sw and mask[ny, nx] and not vis[ny, nx]:
                                vis[ny, nx] = True
                                q.append((ny, nx))
                comps.append({"area": len(coords), "coords": coords})
    return comps


def extract_clean_crop(
    arr: np.ndarray,
    region_bbox: Tuple[int, int, int, int],
    min_component_area: int = 20,
    keep_only_largest: bool = False,
) -> Tuple[Image.Image, Tuple[int, int, int, int]]:
    """Extract a denoised tight RGBA crop from `region_bbox` (inclusive x0, y0, x1, y1)."""
    rx0, ry0, rx1, ry1 = region_bbox
    sub = arr[ry0 : ry1 + 1, rx0 : rx1 + 1].copy()
    sub_mask = sub[:, :, 3] >= SEG_ALPHA_THRESHOLD
    comps = find_components(sub_mask)
    if not comps:
        raise ValueError(f"Empty foreground in region {region_bbox}")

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

    # 1px dilation preserves soft dark AA contour edges around kept components
    dilated = keep_mask.copy()
    dilated[1:, :] |= keep_mask[:-1, :]
    dilated[:-1, :] |= keep_mask[1:, :]
    dilated[:, 1:] |= keep_mask[:, :-1]
    dilated[:, :-1] |= keep_mask[:, 1:]

    sub[~dilated] = 0
    valid = (sub[:, :, 3] >= 20) & dilated
    ys, xs = np.where(valid)
    min_y, max_y = int(ys.min()), int(ys.max())
    min_x, max_x = int(xs.min()), int(xs.max())

    tight_arr = sub[min_y : max_y + 1, min_x : max_x + 1]
    tight_bbox = (rx0 + min_x, ry0 + min_y, rx0 + max_x, ry0 + max_y)
    return Image.fromarray(tight_arr, mode="RGBA"), tight_bbox


def place_in_cell(
    crop: Image.Image,
    cell_w: int,
    cell_h: int,
    align: str = "bottom_center",
    bottom_margin: int = 2,
) -> Image.Image:
    """Place an RGBA crop onto a transparent canvas with requested alignment."""
    canvas = Image.new("RGBA", (cell_w, cell_h), (0, 0, 0, 0))
    cw, ch = crop.size
    if align == "bottom_center":
        px = (cell_w - cw) // 2
        py = max(0, cell_h - bottom_margin - ch)
    elif align == "center":
        px = (cell_w - cw) // 2
        py = (cell_h - ch) // 2
    else:
        raise ValueError(f"Unknown alignment: {align}")
    canvas.paste(crop, (px, py), crop)
    return canvas


def draw_qa_preview(
    orig_rgba: Image.Image,
    annotations: List[Tuple[Tuple[int, int, int, int], str, Tuple[int, int, int]]],
    out_path: Path,
) -> None:
    """Render visual QA preview with distinct colored boxes and IDs over light background."""
    base = Image.new("RGBA", orig_rgba.size, (245, 245, 245, 255))
    base.alpha_composite(orig_rgba)
    preview = base.convert("RGB")
    draw = ImageDraw.Draw(preview)

    try:
        font = ImageFont.truetype("arial.ttf", 11)
    except OSError:
        font = ImageFont.load_default()

    for (x0, y0, x1, y1), label, color in annotations:
        draw.rectangle([x0, y0, x1, y1], outline=color, width=2)
        tb = draw.textbbox((0, 0), label, font=font)
        tw = tb[2] - tb[0]
        th = tb[3] - tb[1]
        ly = max(1, y0 - th - 3)
        lx = max(1, min(preview.width - tw - 6, x0))
        draw.rectangle([lx, ly, lx + tw + 4, ly + th + 2], fill=color)
        draw.text((lx + 2, ly), label, fill=(255, 255, 255), font=font)

    out_path.parent.mkdir(parents=True, exist_ok=True)
    preview.save(out_path, "PNG")


def main() -> None:
    if not INPUT_PATH.exists():
        raise FileNotFoundError(f"Input sheet not found: {INPUT_PATH}")

    orig_img = Image.open(INPUT_PATH).convert("RGBA")
    arr, bg_note = remove_background_safe(orig_img)
    h, w, _ = arr.shape
    mask = arr[:, :, 3] >= SEG_ALPHA_THRESHOLD

    print(f"[1] Input: {INPUT_PATH.relative_to(PROJECT_ROOT)} ({w}x{h})")
    print(f"    Background removal: {bg_note}")

    # Create output directories
    for group in AGE_GROUPS:
        (OUT_ROOT / group / "sprites").mkdir(parents=True, exist_ok=True)
        (OUT_ROOT / group / "portraits").mkdir(parents=True, exist_ok=True)

    qa_boxes: List[Tuple[Tuple[int, int, int, int], str, Tuple[int, int, int]]] = []

    # ------------------------------------------------------------------
    # A. Left Column: 3 Hero Portraits (x: 0..240)
    # ------------------------------------------------------------------
    hero_y_bands = find_bands(mask[:, 0:240], axis=0, offset=0, min_gap=4, min_len=200)
    assert len(hero_y_bands) == 3, f"Expected 3 heroes, got {len(hero_y_bands)}: {hero_y_bands}"
    hero_sizes: Dict[str, Tuple[int, int]] = {}
    for group, (y0, y1) in zip(AGE_GROUPS, hero_y_bands):
        crop, bbox = extract_clean_crop(arr, (0, y0, 240, y1), keep_only_largest=True)
        out_hero = place_in_cell(
            crop,
            crop.size[0] + CELL_PADDING,
            crop.size[1] + CELL_PADDING,
            align="center",
        )
        out_hero.save(OUT_ROOT / group / "hero.png", "PNG")
        hero_sizes[group] = out_hero.size
        qa_boxes.append((bbox, f"{group}/hero", (210, 42, 42)))
    print(f"[2] Heroes (3): " + ", ".join(f"{g}={sz[0]}x{sz[1]}" for g, sz in hero_sizes.items()))

    # ------------------------------------------------------------------
    # B. Middle Grid: 6 rows x 9 cols = 54 miniature sprites (x: 240..1160)
    # ------------------------------------------------------------------
    mid_y_bands = find_bands(mask[:, 240:1160], axis=0, offset=0, min_gap=4, min_len=80)
    assert len(mid_y_bands) == 6, f"Expected 6 sprite rows, got {len(mid_y_bands)}: {mid_y_bands}"

    all_sprites: List[Tuple[str, int, int, Image.Image, Tuple[int, int, int, int]]] = []
    for global_row, (y0, y1) in enumerate(mid_y_bands):
        group = AGE_GROUPS[global_row // 2]
        local_row = global_row % 2
        x_bands = find_bands(mask[y0 : y1 + 1, 240:1160], axis=1, offset=240, min_gap=3, min_len=40)
        assert len(x_bands) == 9, f"Row {global_row} expected 9 cols, got {len(x_bands)}: {x_bands}"
        for col, (x0, x1) in enumerate(x_bands):
            # Keep largest connected component per official to cleanly drop faint stray foot arcs
            crop, bbox = extract_clean_crop(arr, (x0, y0, x1, y1), min_component_area=20, keep_only_largest=True)
            all_sprites.append((group, local_row, col, crop, bbox))

    sprite_max_w = max(item[3].size[0] for item in all_sprites)
    sprite_max_h = max(item[3].size[1] for item in all_sprites)
    sprite_cell_w = sprite_max_w + CELL_PADDING
    sprite_cell_h = sprite_max_h + CELL_PADDING

    row_colors = [
        (24, 140, 66),   # civil_young
        (26, 102, 204),  # civil_mid
        (196, 104, 18),  # civil_old
    ]
    for group, local_row, col, crop, bbox in all_sprites:
        cell = place_in_cell(
            crop,
            sprite_cell_w,
            sprite_cell_h,
            align="bottom_center",
            bottom_margin=CELL_PADDING // 2,
        )
        out_path = OUT_ROOT / group / "sprites" / f"r{local_row}_c{col}.png"
        cell.save(out_path, "PNG")

        if IDLE_POSE_SLOTS[group] == (local_row, col):
            cell.save(OUT_ROOT / group / "idle.png", "PNG")
        if REPORT_POSE_SLOTS[group] == (local_row, col):
            cell.save(OUT_ROOT / group / "report.png", "PNG")

        g_idx = AGE_GROUPS.index(group)
        tag_prefix = ["Y", "M", "O"][g_idx]
        qa_boxes.append((bbox, f"{tag_prefix}_r{local_row}c{col}", row_colors[g_idx]))

    print(
        f"[3] Sprites (54 total = 18/group + idle.png + report.png): "
        f"unified cell={sprite_cell_w}x{sprite_cell_h} (max raw={sprite_max_w}x{sprite_max_h})"
    )

    # ------------------------------------------------------------------
    # C. Right Column: 7 rows x 3 cols = 21 expression portraits (x: 1160..1536)
    # ------------------------------------------------------------------
    rt_y_bands = find_bands(mask[:, 1160:w], axis=0, offset=0, min_gap=4, min_len=70)
    assert len(rt_y_bands) == 7, f"Expected 7 portrait rows, got {len(rt_y_bands)}: {rt_y_bands}"

    all_portraits: List[Tuple[str, int, Image.Image, Tuple[int, int, int, int]]] = []
    group_portrait_idx: Dict[str, int] = {g: 0 for g in AGE_GROUPS}

    for global_row, (y0, y1) in enumerate(rt_y_bands):
        target_group = ""
        for g, rows in PORTRAIT_ROW_RANGES.items():
            if global_row in rows:
                target_group = g
                break
        assert target_group, f"Unmapped portrait row {global_row}"

        x_bands = find_bands(mask[y0 : y1 + 1, 1160:w], axis=1, offset=1160, min_gap=4, min_len=60)
        assert len(x_bands) == 3, f"Portrait row {global_row} expected 3 cols, got {len(x_bands)}: {x_bands}"
        for x0, x1 in x_bands:
            # Keep emotion icons (area >= 15, e.g. anger mark & sweat drop on civil_young p_08)
            crop, bbox = extract_clean_crop(arr, (x0, y0, x1, y1), min_component_area=15, keep_only_largest=False)
            p_idx = group_portrait_idx[target_group]
            group_portrait_idx[target_group] += 1
            all_portraits.append((target_group, p_idx, crop, bbox))

    portrait_max_side = max(max(item[2].size[0], item[2].size[1]) for item in all_portraits)
    portrait_sq = portrait_max_side + CELL_PADDING

    for group, p_idx, crop, bbox in all_portraits:
        cell = place_in_cell(crop, portrait_sq, portrait_sq, align="center")
        cell.save(OUT_ROOT / group / "portraits" / f"p_{p_idx:02d}.png", "PNG")
        g_idx = AGE_GROUPS.index(group)
        tag_prefix = ["Y", "M", "O"][g_idx]
        qa_boxes.append((bbox, f"{tag_prefix}_p{p_idx:02d}", (138, 46, 174)))

    print(
        f"[4] Portraits (21 total: 9 young, 6 mid, 6 old): "
        f"unified square={portrait_sq}x{portrait_sq} (max raw side={portrait_max_side})"
    )

    # ------------------------------------------------------------------
    # D. Visual QA Preview
    # ------------------------------------------------------------------
    draw_qa_preview(orig_img, qa_boxes, PREVIEW_PATH)
    print(f"[5] QA Preview saved -> {PREVIEW_PATH.relative_to(PROJECT_ROOT)} ({len(qa_boxes)} boxes)")


if __name__ == "__main__":
    main()
