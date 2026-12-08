#!/usr/bin/env python3
"""
Process 3 new unified HD-2D raw assets for KingsLife:
  1. Backup old iron-helmet military_young|mid|old -> general_young|mid|old (if not already backed up)
  2. Slice assets/raw/emperor_v2_sheet.png -> assets/sprites/emperor/{young,mid,old}/
     + assets/raw/emperor_v2_crop_preview.png
  3. Slice assets/raw/military_court_sheet.png -> assets/sprites/officials/military_{young,mid,old}/
     + assets/raw/military_court_crop_preview.png
  4. Slice & pixelize assets/raw/palace_textures_2x2.png -> assets/textures/*.png (128x128 NEAREST)
     with bottom 11% drip-tile (瓦当) removal on roof tiles + Sobel *_normal.png generation.
"""

from collections import deque
import shutil
from pathlib import Path
from typing import Dict, List, Tuple

import numpy as np
from PIL import Image, ImageDraw, ImageFont


PROJECT_ROOT = Path(__file__).resolve().parent.parent
RAW_DIR = PROJECT_ROOT / "assets" / "raw"
EMPEROR_OUT_ROOT = PROJECT_ROOT / "assets" / "sprites" / "emperor"
OFFICIALS_OUT_ROOT = PROJECT_ROOT / "assets" / "sprites" / "officials"
TEXTURES_OUT_ROOT = PROJECT_ROOT / "assets" / "textures"

SEG_ALPHA_THRESHOLD = 32
CELL_PADDING = 4
BG_FLOOD_TOLERANCE = 24
TILE_TARGET_SIZE = 128
ROOF_WADANG_CROP_RATIO = 0.115  # Trim bottom ~11.5% circular eaves medallions (瓦当)


def backup_old_military_assets() -> List[str]:
    """Move existing military_{young,mid,old} -> general_{young,mid,old} only if general_* doesn't exist."""
    moved: List[str] = []
    for tier in ("young", "mid", "old"):
        src = OFFICIALS_OUT_ROOT / f"military_{tier}"
        dst = OFFICIALS_OUT_ROOT / f"general_{tier}"
        if src.exists() and not dst.exists():
            shutil.move(str(src), str(dst))
            moved.append(f"military_{tier} -> general_{tier}")
        elif dst.exists():
            moved.append(f"general_{tier} already backed up (kept)")
    return moved


def remove_background_safe(img: Image.Image) -> Tuple[np.ndarray, str]:
    """
    Safe edge-based background removal:
      - If true RGBA corners (alpha <= 10): clear edge-connected alpha <= 24 haze & global alpha <= 14,
        plus 1px semi-transparent bright fringe touching transparent background.
      - If opaque white/near-white RGB: 4-neighbor BFS flood fill from all 4 outer edges (tol=24),
        then clean 1px neutral near-white outer fringe without touching faces/eyewhites/white beards.
    """
    rgba = img.convert("RGBA")
    arr = np.array(rgba, dtype=np.uint8)
    h, w, _ = arr.shape

    corners = [arr[0, 0], arr[0, w - 1], arr[h - 1, 0], arr[h - 1, w - 1]]
    corner_alphas = [int(c[3]) for c in corners]
    has_true_alpha = all(a <= 10 for a in corner_alphas)

    if has_true_alpha:
        mode_note = f"true RGBA detected (corners={corner_alphas}); edge-haze BFS + 1px white-fringe cleanup"
        low_alpha = arr[:, :, 3] <= 24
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
        arr[arr[:, :, 3] <= 14, 3] = 0
    else:
        bg_rgb = np.median(np.array([c[:3] for c in corners], dtype=np.float32), axis=0)
        mode_note = (
            f"opaque white background detected (median RGB={bg_rgb.astype(int).tolist()}); "
            f"edge flood-fill (tol={BG_FLOOD_TOLERANCE}) + 1px outer fringe cleanup"
        )
        rgb = arr[:, :, :3].astype(np.int16)
        diff = np.max(np.abs(rgb - bg_rgb.astype(np.int16)), axis=2)
        is_bg = (diff <= BG_FLOOD_TOLERANCE) | (arr[:, :, 3] <= 14)

        visited = np.zeros((h, w), dtype=bool)
        q = deque()
        for x in range(w):
            for y in (0, h - 1):
                if is_bg[y, x] and not visited[y, x]:
                    visited[y, x] = True
                    q.append((y, x))
        for y in range(h):
            for x in (0, w - 1):
                if is_bg[y, x] and not visited[y, x]:
                    visited[y, x] = True
                    q.append((y, x))
        while q:
            cy, cx = q.popleft()
            for dy, dx in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                ny, nx = cy + dy, cx + dx
                if 0 <= ny < h and 0 <= nx < w and is_bg[ny, nx] and not visited[ny, nx]:
                    visited[ny, nx] = True
                    q.append((ny, nx))
        arr[visited, 3] = 0

    # Clean 1px outer neutral bright white-halo pixels touching transparent background
    trans = arr[:, :, 3] == 0
    adj_trans = np.zeros((h, w), dtype=bool)
    adj_trans[1:, :] |= trans[:-1, :]
    adj_trans[:-1, :] |= trans[1:, :]
    adj_trans[:, 1:] |= trans[:, :-1]
    adj_trans[:, :-1] |= trans[:, 1:]

    rgb_i = arr[:, :, :3].astype(np.int16)
    min_rgb = np.min(rgb_i, axis=2)
    max_rgb = np.max(rgb_i, axis=2)
    sat = max_rgb - min_rgb
    lum = np.mean(rgb_i, axis=2)

    if has_true_alpha:
        white_fringe = adj_trans & (arr[:, :, 3] > 0) & (arr[:, :, 3] < 210) & (min_rgb >= 220)
        arr[white_fringe, 3] = 0
    else:
        hard_fringe = adj_trans & (arr[:, :, 3] > 0) & (lum >= 218) & (sat <= 24)
        arr[hard_fringe, 3] = 0
        soft_fringe = adj_trans & (arr[:, :, 3] > 0) & (lum >= 186) & (lum < 218) & (sat <= 22)
        if np.any(soft_fringe):
            fade = np.clip((220.0 - lum[soft_fringe]) / 36.0, 0.15, 1.0)
            arr[soft_fringe, 3] = (arr[soft_fringe, 3].astype(np.float32) * fade).astype(np.uint8)

    arr[arr[:, :, 3] == 0, :3] = 0
    return arr, mode_note


def clean_crown_tassel_white_islands(crop_arr: np.ndarray, crown_height_ratio: float = 0.25) -> np.ndarray:
    """
    Remove tiny enclosed pure-white background islands trapped between the emperor's
    imperial crown bead tassels (冕旒), strictly restricted to the upper crown region
    above the forehead/eyes/beard so face, eye whites, and elder white beard are NEVER touched.
    """
    out = crop_arr.copy()
    ch, cw, _ = out.shape
    max_y = max(4, int(round(ch * crown_height_ratio)))
    top_slice = out[:max_y, :, :]

    # Strictly pure/near-pure white enclosed background pixels (R,G,B >= 232, low saturation)
    rgb = top_slice[:, :, :3].astype(np.int16)
    is_pure_white = (
        (top_slice[:, :, 3] >= 180)
        & (np.min(rgb, axis=2) >= 232)
        & ((np.max(rgb, axis=2) - np.min(rgb, axis=2)) <= 16)
    )
    vis = np.zeros((max_y, cw), dtype=bool)
    max_island_area = max(35, int((cw * ch) * 0.008))

    for y in range(max_y):
        for x in range(cw):
            if is_pure_white[y, x] and not vis[y, x]:
                q: deque[Tuple[int, int]] = deque([(y, x)])
                vis[y, x] = True
                coords: List[Tuple[int, int]] = []
                touches_bottom = False
                while q:
                    cy, cx = q.popleft()
                    coords.append((cy, cx))
                    if cy >= max_y - 1:
                        touches_bottom = True
                    for dy, dx in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                        ny, nx = cy + dy, cx + dx
                        if 0 <= ny < max_y and 0 <= nx < cw and is_pure_white[ny, nx] and not vis[ny, nx]:
                            vis[ny, nx] = True
                            q.append((ny, nx))
                # Only clear small enclosed crown gaps that do NOT bleed down into the face/forehead
                if (not touches_bottom) and len(coords) <= max_island_area:
                    for cy, cx in coords:
                        out[cy, cx] = 0
    return out


def find_bands(sub_mask: np.ndarray, axis: int, offset: int, min_gap: int = 1, min_len: int = 10) -> List[Tuple[int, int]]:
    """Find contiguous foreground intervals along `axis` (0 = Y, 1 = X)."""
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
                    "coords": coords,
                    "bbox": (minx + x0, miny + y0, maxx + x0, maxy + y0),
                })
    return comps


def extract_clean_crop(
    arr: np.ndarray,
    region_bbox: Tuple[int, int, int, int],
    min_component_area: int = 20,
    keep_only_largest: bool = False,
    clean_crown_islands: bool = False,
    crown_height_ratio: float = 0.25,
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
    if clean_crown_islands:
        tight_arr = clean_crown_tassel_white_islands(tight_arr, crown_height_ratio)

    tight_bbox = (rx0 + min_x, ry0 + min_y, rx0 + max_x, ry0 + max_y)
    return Image.fromarray(tight_arr, mode="RGBA"), tight_bbox


def split_bands_to_count(sub_mask: np.ndarray, axis: int, offset: int, target_count: int) -> List[Tuple[int, int]]:
    """
    Find `target_count` intervals along `axis`. If 2 adjacent rows/cols touch by 1-2 stray hair pixels,
    recursively split the widest merged band along its minimum-density valley near its midpoint.
    """
    bands = find_bands(sub_mask, axis=axis, offset=offset, min_gap=1, min_len=40)
    counts = sub_mask.sum(axis=1 - axis)

    while len(bands) < target_count:
        # Pick the widest band to split at its lowest-density valley in middle 40%..60%
        widest_idx = max(range(len(bands)), key=lambda i: bands[i][1] - bands[i][0])
        a, b = bands[widest_idx]
        la, lb = a - offset, b - offset
        span = lb - la + 1
        search_lo = la + int(span * 0.38)
        search_hi = la + int(span * 0.62)
        valley_local = search_lo + int(np.argmin(counts[search_lo : search_hi + 1]))
        valley_abs = valley_local + offset
        left_band = (a, max(a, valley_abs - 1))
        right_band = (min(b, valley_abs + 1), b)
        bands = bands[:widest_idx] + [left_band, right_band] + bands[widest_idx + 1 :]

    assert len(bands) == target_count, f"Expected {target_count} bands, got {len(bands)}: {bands}"
    return bands


def place_in_cell(
    crop: Image.Image,
    cell_w: int,
    cell_h: int,
    align: str = "bottom_center",
    bottom_margin: int = 2,
) -> Image.Image:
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


def slice_three_age_sheet(
    input_path: Path,
    out_root: Path,
    group_names: List[str],
    tag_prefixes: List[str],
    preview_path: Path,
    special_pose_name: str,
    special_pose_slots: Dict[str, Tuple[int, int]],
    clean_crown_islands: bool = False,
    hero_x_max: int = 248,
    mid_x_min: int = 240,
    right_x_min: int = 1205,
) -> Dict:
    """
    Slice a 3-age character sheet with layout:
      - Left:   3 tall hero portraits
      - Middle: 6 rows x 9 cols = 54 action sprites
      - Right:  6 rows x 2 cols = 12 portraits (4 per age group)
    """
    orig_img = Image.open(input_path).convert("RGBA")
    arr, bg_note = remove_background_safe(orig_img)
    h, w, _ = arr.shape
    mask = arr[:, :, 3] >= SEG_ALPHA_THRESHOLD

    for g in group_names:
        (out_root / g / "sprites").mkdir(parents=True, exist_ok=True)
        (out_root / g / "portraits").mkdir(parents=True, exist_ok=True)

    qa_boxes: List[Tuple[Tuple[int, int, int, int], str, Tuple[int, int, int]]] = []

    # 1. Left column: 3 tall hero portraits extracted via top-3 largest connected components
    #    (cleanly isolates any overlapping sword/cape tips from middle col 0)
    left_comps = find_components(mask[:, 0:hero_x_max + 20], 0, 0)
    hero_comps = [c for c in left_comps if c["area"] >= 18000]
    hero_comps.sort(key=lambda c: c["bbox"][1])
    assert len(hero_comps) == 3, f"{input_path.name}: expected 3 hero components, got {len(hero_comps)}"

    hero_sizes: Dict[str, Tuple[int, int]] = {}
    for g, comp in zip(group_names, hero_comps):
        # Extract strictly from this hero's exact connected component
        x0, y0, x1, y1 = comp["bbox"]
        sub = arr[y0 : y1 + 1, x0 : x1 + 1].copy()
        cmask = np.zeros((y1 - y0 + 1, x1 - x0 + 1), dtype=bool)
        for cy, cx in comp["coords"]:
            cmask[cy - y0, cx - x0] = True
        dil = cmask.copy()
        dil[1:, :] |= cmask[:-1, :]
        dil[:-1, :] |= cmask[1:, :]
        dil[:, 1:] |= cmask[:, :-1]
        dil[:, :-1] |= cmask[:, 1:]
        sub[~dil] = 0
        if clean_crown_islands:
            sub = clean_crown_tassel_white_islands(sub, 0.22)
        crop = Image.fromarray(sub, mode="RGBA")
        out_hero = place_in_cell(
            crop,
            crop.size[0] + CELL_PADDING,
            crop.size[1] + CELL_PADDING,
            align="center",
        )
        out_hero.save(out_root / g / "hero.png", "PNG")
        hero_sizes[g] = out_hero.size
        qa_boxes.append((comp["bbox"], f"{g}/hero", (210, 42, 42)))

    # 2. Middle 6x9 sprites
    #    Mask out the 3 hero components first so protruding cape/sword tips never bleed into col 0
    mid_mask = mask.copy()
    for comp in hero_comps:
        for cy, cx in comp["coords"]:
            mid_mask[cy, cx] = False

    mid_y_bands = split_bands_to_count(mid_mask[:, mid_x_min:right_x_min], axis=0, offset=0, target_count=6)
    all_sprites: List[Tuple[str, int, int, Image.Image, Tuple[int, int, int, int]]] = []

    for global_row, (y0, y1) in enumerate(mid_y_bands):
        g = group_names[global_row // 2]
        local_row = global_row % 2
        x_bands = split_bands_to_count(
            mid_mask[y0 : y1 + 1, mid_x_min:right_x_min],
            axis=1,
            offset=mid_x_min,
            target_count=9,
        )
        for col, (x0, x1) in enumerate(x_bands):
            # Use mid_mask-cleaned copy of arr for col 0 so hero cape tips don't appear in col 0
            crop_arr_src = arr.copy()
            if col == 0:
                crop_arr_src[~mid_mask & (arr[:, :, 3] >= SEG_ALPHA_THRESHOLD)] = 0
            crop, bbox = extract_clean_crop(
                crop_arr_src,
                (x0, y0, x1, y1),
                min_component_area=20,
                keep_only_largest=True,
                clean_crown_islands=clean_crown_islands,
                crown_height_ratio=0.27,
            )
            all_sprites.append((g, local_row, col, crop, bbox))

    sprite_max_w = max(item[3].size[0] for item in all_sprites)
    sprite_max_h = max(item[3].size[1] for item in all_sprites)
    sprite_cell_w = sprite_max_w + CELL_PADDING
    sprite_cell_h = sprite_max_h + CELL_PADDING

    row_colors = [(24, 140, 66), (26, 102, 204), (196, 104, 18)]
    for g, local_row, col, crop, bbox in all_sprites:
        cell = place_in_cell(
            crop,
            sprite_cell_w,
            sprite_cell_h,
            align="bottom_center",
            bottom_margin=CELL_PADDING // 2,
        )
        cell.save(out_root / g / "sprites" / f"r{local_row}_c{col}.png", "PNG")
        if (local_row, col) == (0, 0):
            cell.save(out_root / g / "idle.png", "PNG")
        if special_pose_slots[g] == (local_row, col):
            cell.save(out_root / g / f"{special_pose_name}.png", "PNG")

        g_idx = group_names.index(g)
        qa_boxes.append((bbox, f"{tag_prefixes[g_idx]}_r{local_row}c{col}", row_colors[g_idx]))

    # 3. Right 6x2 portraits (4 per age group -> p_00..p_03)
    rt_y_bands = split_bands_to_count(mask[:, right_x_min:w], axis=0, offset=0, target_count=6)
    all_portraits: List[Tuple[str, int, Image.Image, Tuple[int, int, int, int]]] = []
    group_p_idx: Dict[str, int] = {g: 0 for g in group_names}

    for global_row, (y0, y1) in enumerate(rt_y_bands):
        g = group_names[global_row // 2]
        x_bands = split_bands_to_count(
            mask[y0 : y1 + 1, right_x_min:w],
            axis=1,
            offset=right_x_min,
            target_count=2,
        )
        for x0, x1 in x_bands:
            crop, bbox = extract_clean_crop(
                arr,
                (x0, y0, x1, y1),
                min_component_area=20,
                keep_only_largest=True,
                clean_crown_islands=clean_crown_islands,
                crown_height_ratio=0.35,
            )
            p_idx = group_p_idx[g]
            group_p_idx[g] += 1
            all_portraits.append((g, p_idx, crop, bbox))

    portrait_max_side = max(max(item[2].size[0], item[2].size[1]) for item in all_portraits)
    portrait_sq = portrait_max_side + CELL_PADDING

    for g, p_idx, crop, bbox in all_portraits:
        cell = place_in_cell(crop, portrait_sq, portrait_sq, align="center")
        cell.save(out_root / g / "portraits" / f"p_{p_idx:02d}.png", "PNG")
        g_idx = group_names.index(g)
        qa_boxes.append((bbox, f"{tag_prefixes[g_idx]}_p{p_idx:02d}", (138, 46, 174)))

    draw_qa_preview(orig_img, qa_boxes, preview_path)

    return {
        "bg_note": bg_note,
        "hero_sizes": hero_sizes,
        "sprite_cell": (sprite_cell_w, sprite_cell_h),
        "sprite_raw_max": (sprite_max_w, sprite_max_h),
        "portrait_sq": portrait_sq,
        "boxes": len(qa_boxes),
    }


def generate_sobel_normal_map(rgb_img: Image.Image, strength: float = 2.0) -> Image.Image:
    """
    Generate a tileable tangent-space normal map from an RGB texture using periodic
    (wrap-around) Sobel gradients on grayscale luminance so tile edges remain seamless.
    """
    arr = np.array(rgb_img.convert("RGB"), dtype=np.float32) / 255.0
    gray = 0.299 * arr[:, :, 0] + 0.587 * arr[:, :, 1] + 0.114 * arr[:, :, 2]

    # Periodic (wrapped) 3x3 Sobel kernel for seamless tile edges
    tl = np.roll(np.roll(gray, 1, axis=0), 1, axis=1)
    tc = np.roll(gray, 1, axis=0)
    tr = np.roll(np.roll(gray, 1, axis=0), -1, axis=1)
    ml = np.roll(gray, 1, axis=1)
    mr = np.roll(gray, -1, axis=1)
    bl = np.roll(np.roll(gray, -1, axis=0), 1, axis=1)
    bc = np.roll(gray, -1, axis=0)
    br = np.roll(np.roll(gray, -1, axis=0), -1, axis=1)

    gx = (tr + 2.0 * mr + br) - (tl + 2.0 * ml + bl)
    gy = (bl + 2.0 * bc + br) - (tl + 2.0 * tc + tr)

    nx = -gx * strength
    ny = gy * strength  # OpenGL +G = upward normal
    nz = np.ones_like(gray, dtype=np.float32)

    inv_len = 1.0 / np.sqrt(nx * nx + ny * ny + nz * nz)
    nx *= inv_len
    ny *= inv_len
    nz *= inv_len

    out = np.zeros((gray.shape[0], gray.shape[1], 3), dtype=np.uint8)
    out[:, :, 0] = np.clip((nx * 0.5 + 0.5) * 255.0, 0, 255).astype(np.uint8)
    out[:, :, 1] = np.clip((ny * 0.5 + 0.5) * 255.0, 0, 255).astype(np.uint8)
    out[:, :, 2] = np.clip((nz * 0.5 + 0.5) * 255.0, 0, 255).astype(np.uint8)
    return Image.fromarray(out, mode="RGB")


def process_palace_textures() -> List[str]:
    """Split 2x2 palace_textures_2x2.png, trim roof drip medallions (11.5%), resize to 128x128 NEAREST + Sobel normals."""
    src_path = RAW_DIR / "palace_textures_2x2.png"
    img = Image.open(src_path).convert("RGB")
    w, h = img.size
    hw, hh = w // 2, h // 2
    inset = 2

    quadrants = [
        ("roof_gold_glazed", (inset, inset, hw - inset, hh - inset), True, 2.2),
        ("roof_gray_slate", (hw + inset, inset, w - inset, hh - inset), True, 2.2),
        ("wall_crimson_palace", (inset, hh + inset, hw - inset, h - inset), False, 1.8),
        ("courtyard_stone_paver", (hw + inset, hh + inset, w - inset, h - inset), False, 1.6),
    ]

    TEXTURES_OUT_ROOT.mkdir(parents=True, exist_ok=True)
    outputs: List[str] = []

    for base_name, (x0, y0, x1, y1), is_roof, normal_strength in quadrants:
        crop = img.crop((x0, y0, x1, y1))
        if is_roof:
            cw, ch = crop.size
            keep_h = int(round(ch * (1.0 - ROOF_WADANG_CROP_RATIO)))
            crop = crop.crop((0, 0, cw, keep_h))

        # Pixelate cleanly to 128x128 via NEAREST resampling
        pix = crop.resize((TILE_TARGET_SIZE, TILE_TARGET_SIZE), Image.Resampling.NEAREST)
        albedo_path = TEXTURES_OUT_ROOT / f"{base_name}.png"
        normal_path = TEXTURES_OUT_ROOT / f"{base_name}_normal.png"

        pix.save(albedo_path, "PNG")
        norm = generate_sobel_normal_map(pix, strength=normal_strength)
        norm.save(normal_path, "PNG")
        outputs.append(f"{base_name}.png + _normal.png ({TILE_TARGET_SIZE}x{TILE_TARGET_SIZE})")

    return outputs


def main() -> None:
    print("=== Step 1: Backup old iron-helmet military officials ===")
    backup_notes = backup_old_military_assets()
    for note in backup_notes:
        print(f"  - {note}")

    print("\n=== Step 2: Slice Three-Era Emperor (emperor_v2_sheet.png) ===")
    emp_res = slice_three_age_sheet(
        input_path=RAW_DIR / "emperor_v2_sheet.png",
        out_root=EMPEROR_OUT_ROOT,
        group_names=["young", "mid", "old"],
        tag_prefixes=["EY", "EM", "EO"],
        preview_path=RAW_DIR / "emperor_v2_crop_preview.png",
        special_pose_name="sit",
        special_pose_slots={"young": (0, 8), "mid": (0, 8), "old": (0, 8)},
        clean_crown_islands=True,
        hero_x_max=238,
        mid_x_min=239,
        right_x_min=1205,
    )
    print(f"  BG: {emp_res['bg_note']}")
    print(f"  Heroes: {emp_res['hero_sizes']}")
    print(f"  Sprites (54 + idle/sit): unified cell={emp_res['sprite_cell']} (raw max={emp_res['sprite_raw_max']})")
    print(f"  Portraits (12): unified square={emp_res['portrait_sq']}x{emp_res['portrait_sq']}")
    print(f"  QA Preview: assets/raw/emperor_v2_crop_preview.png ({emp_res['boxes']} boxes)")

    print("\n=== Step 3: Slice Court Military Officials (military_court_sheet.png) ===")
    mil_res = slice_three_age_sheet(
        input_path=RAW_DIR / "military_court_sheet.png",
        out_root=OFFICIALS_OUT_ROOT,
        group_names=["military_young", "military_mid", "military_old"],
        tag_prefixes=["CY", "CM", "CO"],
        preview_path=RAW_DIR / "military_court_crop_preview.png",
        special_pose_name="report",
        special_pose_slots={
            "military_young": (0, 7),
            "military_mid": (0, 7),
            "military_old": (0, 7),
        },
        clean_crown_islands=False,
        hero_x_max=244,
        mid_x_min=238,
        right_x_min=1215,
    )
    print(f"  BG: {mil_res['bg_note']}")
    print(f"  Heroes: {mil_res['hero_sizes']}")
    print(f"  Sprites (54 + idle/report): unified cell={mil_res['sprite_cell']} (raw max={mil_res['sprite_raw_max']})")
    print(f"  Portraits (12): unified square={mil_res['portrait_sq']}x{mil_res['portrait_sq']}")
    print(f"  QA Preview: assets/raw/military_court_crop_preview.png ({mil_res['boxes']} boxes)")

    print("\n=== Step 4: Slice & Pixelize 2x2 Palace Textures ===")
    tex_notes = process_palace_textures()
    for t in tex_notes:
        print(f"  - {t}")


if __name__ == "__main__":
    main()
