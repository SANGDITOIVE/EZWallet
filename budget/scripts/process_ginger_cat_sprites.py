#!/usr/bin/env python3
"""Process Mèo GINGER static PNG sprite poses.

- Removes solid #0000FF chroma background + Gemini bottom-right sparkle watermark
  from the 2 high-resolution JPG sources (`push`, `jump`), aligning their scale
  and position to their matching reference RGBA silhouettes.
- Applies boundary-only blue/violet despill to the 4 existing RGBA PNG sources
  (`sit_front`, `walk_a`, `sniff`, `paw_play`) without touching olive-green eyes
  or neutral white whiskers.
- Exports uniform 444x256 RGBA PNG sprites with lowest opaque pixel aligned to
  y = 252 into `budget/plugin_samples/decor_ginger_cat/poses/`.
- Writes a high-resolution verification contact sheet on white & dark backgrounds
  plus 3x zoomed edge crops.
"""

from __future__ import annotations

import argparse
from pathlib import Path
from typing import Dict, Tuple

import cv2
import numpy as np
from PIL import Image, ImageDraw, ImageFont

CANVAS_W = 444
CANVAS_H = 256
BASELINE_Y = 252  # H - 4 (inclusive bottom opaque pixel target)

DEFAULT_UPLOAD_DIR = Path(
    r"C:\Users\Admin\.gemini\antigravity\brain\2b992eb2-3ddb-4bb1-a7bc-095520708faa\.user_uploaded"
)
DEFAULT_OUT_DIR = Path(__file__).resolve().parents[1] / "plugin_samples" / "decor_ginger_cat" / "poses"
DEFAULT_CONTACT_SHEET = Path(
    r"C:\Users\Admin\.gemini\antigravity\brain\2b992eb2-3ddb-4bb1-a7bc-095520708faa\ginger_cat_sprites_check.png"
)

SOURCES = {
    "sit_front": ("rgba", "media_1798381455666_d0f80371.png", None),
    "walk_a": ("rgba", "media_1798381455735_82eb14c6.png", None),
    "push": ("blue_jpg", "media_1798381456938_3c4f5b72.jpg", "media_1798381455793_147055d5.png"),
    "sniff": ("rgba", "media_1798381455839_af7f207c.png", None),
    "paw_play": ("rgba", "media_1798381455868_ff1c3ccd.png", None),
    "jump": ("blue_jpg", "media_1798381457151_d2ea4040.jpg", "media_1798381456152_127be690.png"),
}


def bbox_from_alpha(alpha: np.ndarray, threshold: int = 8) -> Tuple[int, int, int, int]:
    ys, xs = np.where(alpha > threshold)
    if len(xs) == 0:
        raise ValueError("Empty alpha mask")
    return int(xs.min()), int(ys.min()), int(xs.max()) + 1, int(ys.max()) + 1


def detect_blue_bg_color(rgb: np.ndarray) -> np.ndarray:
    """Estimate exact chroma-blue background RGB from image corners."""
    h, w, _ = rgb.shape
    patch = max(16, min(h, w) // 25)
    samples = np.concatenate(
        [
            rgb[:patch, :patch].reshape(-1, 3),
            rgb[:patch, -patch:].reshape(-1, 3),
            rgb[-patch:, :patch].reshape(-1, 3),
            rgb[-patch:, -patch:].reshape(-1, 3),
        ],
        axis=0,
    )
    return np.median(samples, axis=0).astype(np.float32)


def process_blue_jpg(jpg_path: Path, ref_png_path: Path) -> Image.Image:
    rgb = np.array(Image.open(jpg_path).convert("RGB"), dtype=np.float32)
    h, w, _ = rgb.shape
    bg = detect_blue_bg_color(rgb)

    r = rgb[:, :, 0]
    g = rgb[:, :, 1]
    b = rgb[:, :, 2]

    # Blue excess relative to the stronger of red/green channels.
    # Warm ginger fur, white whiskers, pink nose/tongue, and olive-green eyes
    # all have blue_excess <= 0 or very small (< 20).
    max_rg = np.maximum(r, g)
    blue_excess = b - max_rg

    # Also measure Euclidean distance from detected blue background.
    dist_bg = np.linalg.norm(rgb - bg[None, None, :], axis=2)

    # Pure background mask (flood-filled from edges so interior features can never hole out).
    is_bg_candidate = ((blue_excess > 30.0) | (dist_bg < 95.0)).astype(np.uint8)
    num_labels, labels = cv2.connectedComponents(is_bg_candidate, connectivity=4)
    border_labels = set(np.unique(labels[0, :]))
    border_labels.update(np.unique(labels[-1, :]))
    border_labels.update(np.unique(labels[:, 0]))
    border_labels.update(np.unique(labels[:, -1]))
    border_labels.discard(0)

    ext_bg = np.isin(labels, list(border_labels))

    # Build smooth anti-aliased alpha from blue_excess only in the exterior background
    # and a narrow halo band around it.
    low_t = 12.0   # definitely foreground below this
    high_t = 115.0 # definitely pure blue background above this
    raw_alpha = np.clip((high_t - blue_excess) / (high_t - low_t), 0.0, 1.0)

    # Any pixel NOT reachable from exterior background stays fully opaque (protects eyes/whites).
    bg_band = cv2.dilate(ext_bg.astype(np.uint8), np.ones((7, 7), np.uint8)) > 0
    alpha = np.where(bg_band, raw_alpha, 1.0)
    # Strongly blue exterior background is strictly 0.
    alpha = np.where(ext_bg & (blue_excess > 85.0), 0.0, alpha)

    # Remove Gemini sparkle watermark + any stray speckles using connected components.
    # Keep the largest component (the cat) and tiny detached whisker pieces near the cat.
    fg_bin = (alpha > 0.12).astype(np.uint8)
    n_fg, fg_labels, stats, _ = cv2.connectedComponentsWithStats(fg_bin, connectivity=8)
    if n_fg <= 1:
        raise ValueError(f"No foreground cat found in {jpg_path}")
    # Label 0 is background. Find largest non-background component.
    areas = stats[1:, cv2.CC_STAT_AREA]
    main_label = int(np.argmax(areas)) + 1
    main_mask = (fg_labels == main_label).astype(np.uint8)

    # Dilate main cat mask moderately to rescue any 1-2px detached whisker tips,
    # while staying far away from the corner Gemini sparkle watermark.
    keep_zone = cv2.dilate(main_mask, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (21, 21))) > 0
    keep_mask = main_mask > 0
    for lbl in range(1, n_fg):
        if lbl == main_label:
            continue
        comp_mask = fg_labels == lbl
        comp_area = stats[lbl, cv2.CC_STAT_AREA]
        # Only rescue very small pieces touching the cat's keep_zone (whisker fragments).
        if comp_area < 800 and np.any(comp_mask & keep_zone):
            keep_mask |= comp_mask

    # Hard-clear the bottom-right sparkle zone if it is detached from the main cat body.
    # For both push & jump, Gemini sparkle sits near (x >= 0.87*w, y >= 0.72*h).
    # Connected component filtering already eliminates it because it is detached.
    keep_dilated = cv2.dilate(keep_mask.astype(np.uint8), np.ones((3, 3), np.uint8)) > 0
    alpha = np.where(keep_dilated, alpha, 0.0)

    # Zero out very faint noise halos.
    alpha = np.where(alpha < 0.06, 0.0, alpha)

    # Color decontamination (un-premultiply #0000FF bleed from edge pixels).
    out_rgb = rgb.copy()
    edge_zone = (alpha > 0.0) & (
        cv2.dilate((alpha < 0.99).astype(np.uint8), np.ones((7, 7), np.uint8)) > 0
    )

    # First, unmix pure blue background contribution on semi-transparent pixels.
    safe_a = np.maximum(alpha, 0.15)
    semi = (alpha > 0.0) & (alpha < 0.98)
    for c in range(3):
        unmixed = (out_rgb[:, :, c] - (1.0 - alpha) * bg[c]) / safe_a
        out_rgb[:, :, c] = np.where(semi, np.clip(unmixed, 0.0, 255.0), out_rgb[:, :, c])

    # Second, apply blue/violet despill on the boundary band.
    r_d = out_rgb[:, :, 0]
    g_d = out_rgb[:, :, 1]
    b_d = out_rgb[:, :, 2]
    # Neutral/warm fur & white whiskers have b <= ~max(r,g). Clamp excess blue smoothly.
    despill_limit = np.minimum(np.maximum(r_d, g_d), 0.55 * g_d + 0.45 * r_d + 6.0)
    need_despill = edge_zone & (b_d > despill_limit)
    out_rgb[:, :, 2] = np.where(need_despill, np.clip(despill_limit, 0.0, 255.0), b_d)

    # Neutralize residual lavender/purple tint on semi-transparent white whiskers.
    still_violet = edge_zone & (out_rgb[:, :, 2] > out_rgb[:, :, 1] + 4.0) & (out_rgb[:, :, 2] >= out_rgb[:, :, 0] - 18.0)
    neutral_b = np.clip(0.65 * out_rgb[:, :, 1] + 0.35 * out_rgb[:, :, 0], 0.0, 255.0)
    out_rgb[:, :, 2] = np.where(still_violet, neutral_b, out_rgb[:, :, 2])

    # Tightening: drop any ultra-faint residual blue-tinted pixels (< 0.14 alpha).
    alpha_u8 = np.clip(np.round(alpha * 255.0), 0, 255).astype(np.uint8)
    alpha_u8 = np.where(
        (alpha_u8 < 36) & (out_rgb[:, :, 2] > out_rgb[:, :, 1] + 8.0),
        0,
        alpha_u8,
    )

    rgba = np.dstack([np.clip(np.round(out_rgb), 0, 255).astype(np.uint8), alpha_u8])

    # Align bounding box to reference RGBA PNG (915x528) so relative scale matches other 4 poses.
    ref_im = Image.open(ref_png_path).convert("RGBA")
    ref_w, ref_h = ref_im.size
    ref_bbox = bbox_from_alpha(np.array(ref_im)[:, :, 3], threshold=16)

    sx0, sy0, sx1, sy1 = bbox_from_alpha(alpha_u8, threshold=16)
    crop = Image.fromarray(rgba, mode="RGBA").crop((sx0, sy0, sx1, sy1))

    # Scale uniformly preserving aspect ratio to fit reference height, centered horizontally on ref bbox.
    ref_bw = ref_bbox[2] - ref_bbox[0]
    ref_bh = ref_bbox[3] - ref_bbox[1]
    scale = min(ref_bw / crop.width, ref_bh / crop.height)
    new_w = max(1, int(round(crop.width * scale)))
    new_h = max(1, int(round(crop.height * scale)))
    resized = crop.resize((new_w, new_h), Image.Resampling.LANCZOS)

    aligned = Image.new("RGBA", (ref_w, ref_h), (0, 0, 0, 0))
    paste_x = ref_bbox[0] + (ref_bw - new_w) // 2
    paste_y = ref_bbox[3] - new_h
    aligned.alpha_composite(resized, (paste_x, paste_y))
    return aligned


def despill_existing_rgba(png_path: Path) -> Image.Image:
    """Surgical violet/blue fringe removal on existing transparent RGBA PNGs."""
    arr = np.array(Image.open(png_path).convert("RGBA"), dtype=np.float32)
    r = arr[:, :, 0]
    g = arr[:, :, 1]
    b = arr[:, :, 2]
    a = arr[:, :, 3]

    # Boundary band: pixels within 4px of any semi-transparent/transparent pixel.
    not_solid = (a < 250).astype(np.uint8)
    edge_band = cv2.dilate(not_solid, np.ones((9, 9), np.uint8)) > 0

    # Any pixel inside edge_band with blue/violet bias relative to green/red
    # (olive eyes are strictly interior + green > blue; whiskers are neutral white).
    is_violet = (
        edge_band
        & (a > 0)
        & (b > g + 3.0)
        & (b >= r - 24.0)
    )
    # Compute target blue channel that preserves neutral white whiskers and warm orange fur.
    target_b = np.where(
        (r - g) > 18.0,
        # Warm orange/brown/pink fur: pull excess blue down near green (gentle warm edge).
        np.minimum(b, g + (r - g) * 0.25),
        # Neutral cream/white/grey whiskers: match green/red balance closely.
        np.minimum(b, 0.60 * g + 0.40 * r),
    )
    arr[:, :, 2] = np.where(is_violet, np.clip(target_b, 0.0, 255.0), b)

    # Also mildly trim ultra-faint purplish halo pixels (alpha < 42).
    is_faint_halo = (a > 0) & (a < 42) & (b > g + 2.0) & (b >= r - 25.0)
    arr[:, :, 3] = np.where(is_faint_halo, 0.0, a)

    # Clean RGB values of fully transparent pixels to zero to improve PNG compression & filtering.
    dead = arr[:, :, 3] == 0
    arr[dead, 0] = 0
    arr[dead, 1] = 0
    arr[dead, 2] = 0

    # Also gently despill outer semi-transparent pixels that still show slight blue excess.
    semi = (arr[:, :, 3] > 0) & (arr[:, :, 3] < 245) & (arr[:, :, 2] > arr[:, :, 1] + 2.0)
    arr[:, :, 2] = np.where(
        semi,
        np.clip(np.minimum(arr[:, :, 2], 0.55 * arr[:, :, 1] + 0.45 * arr[:, :, 0]), 0.0, 255.0),
        arr[:, :, 2],
    )

    return Image.fromarray(np.clip(np.round(arr), 0, 255).astype(np.uint8), mode="RGBA")


def normalize_to_canvas(im: Image.Image) -> Image.Image:
    """Scale uniformly to 444x256 canvas with bottom opaque pixel at BASELINE_Y."""
    # Resize full 915x528 frame proportionally to 444x256 (exact aspect ratio match).
    resized = im.resize((CANVAS_W, CANVAS_H), Image.Resampling.LANCZOS)
    arr = np.array(resized, dtype=np.uint8)

    # Final micro-despill pass after Lanczos resampling to guarantee zero fringe pixels.
    a = arr[:, :, 3]
    r = arr[:, :, 0].astype(np.float32)
    g = arr[:, :, 1].astype(np.float32)
    b = arr[:, :, 2].astype(np.float32)
    edge_band = cv2.dilate((a < 250).astype(np.uint8), np.ones((5, 5), np.uint8)) > 0
    is_violet = edge_band & (a > 0) & (b > g + 3.0) & (b >= r - 20.0)
    new_b = np.clip(np.minimum(b, 0.55 * g + 0.45 * r), 0, 255)
    arr[:, :, 2] = np.where(is_violet, new_b, b).astype(np.uint8)

    # Zero RGB for fully transparent pixels.
    dead = arr[:, :, 3] == 0
    arr[dead, :3] = 0

    # Align lowest visible pixel (alpha > 16) precisely to y = BASELINE_Y (inclusive).
    x0, y0, x1, y1 = bbox_from_alpha(arr[:, :, 3], threshold=16)
    crop = Image.fromarray(arr, mode="RGBA").crop((x0, y0, x1, y1))

    # Ensure crop fits cleanly within canvas with >= 2px top margin.
    max_h = BASELINE_Y - 1
    max_w = CANVAS_W - 4
    if crop.height > max_h or crop.width > max_w:
        scale = min(max_w / crop.width, max_h / crop.height)
        crop = crop.resize(
            (max(1, int(round(crop.width * scale))), max(1, int(round(crop.height * scale)))),
            Image.Resampling.LANCZOS,
        )

    out = Image.new("RGBA", (CANVAS_W, CANVAS_H), (0, 0, 0, 0))
    # Preserve horizontal center around the original cropped centroid center.
    orig_center_x = (x0 + x1) / 2.0
    paste_x = int(round(orig_center_x - crop.width / 2.0))
    paste_x = max(2, min(CANVAS_W - crop.width - 2, paste_x))
    paste_y = (BASELINE_Y + 1) - crop.height
    out.alpha_composite(crop, (paste_x, paste_y))

    # Verify exact lowest pixel via alpha threshold > 16; nudge by 1px if Lanczos shifted it.
    out_arr = np.array(out, dtype=np.uint8)
    ys, _ = np.where(out_arr[:, :, 3] > 16)
    actual_bottom = int(ys.max())
    if actual_bottom != BASELINE_Y:
        delta = BASELINE_Y - actual_bottom
        shifted = np.zeros_like(out_arr)
        for y in range(CANVAS_H):
            ny = y + delta
            if 0 <= ny < CANVAS_H:
                shifted[ny] = out_arr[y]
        out_arr = shifted

    # Clear RGB under alpha == 0.
    out_arr[out_arr[:, :, 3] == 0, :3] = 0
    return Image.fromarray(out_arr, mode="RGBA")


def inspect_sprite(im: Image.Image) -> Dict[str, int]:
    arr = np.array(im, dtype=np.uint8)
    r = arr[:, :, 0].astype(np.int32)
    g = arr[:, :, 1].astype(np.int32)
    b = arr[:, :, 2].astype(np.int32)
    a = arr[:, :, 3]
    ys, xs = np.where(a > 16)
    edge_band = cv2.dilate((a < 250).astype(np.uint8), np.ones((5, 5), np.uint8)) > 0
    blue_fringe = int(np.sum((a > 0) & (b > r + 25) & (b > g + 25)))
    violet_edge = int(np.sum(edge_band & (a > 0) & (b > g + 12) & (b >= r - 15)))
    semi_blue = int(np.sum((a > 0) & (a < 245) & (b > g + 5)))
    return {
        "w": im.width,
        "h": im.height,
        "left_x": int(xs.min()),
        "top_y": int(ys.min()),
        "right_x": int(xs.max()),
        "bottom_y": int(ys.max()),
        "blue_fringe": blue_fringe,
        "violet_edge": violet_edge,
        "semi_blue": semi_blue,
    }


def build_contact_sheet(sprites: Dict[str, Image.Image], out_path: Path) -> None:
    order = ["sit_front", "walk_a", "push", "sniff", "paw_play", "jump"]
    cols = 3
    tile_w, tile_h = CANVAS_W, CANVAS_H
    pad = 16
    header_h = 26

    # 2 rows white + 2 rows dark + 1 row zoomed edge crops
    sheet_w = cols * tile_w + (cols + 1) * pad
    light_section_h = 2 * (tile_h + header_h) + 3 * pad
    dark_section_h = 2 * (tile_h + header_h) + 3 * pad
    zoom_section_h = 280 + 2 * pad
    sheet_h = light_section_h + dark_section_h + zoom_section_h

    sheet = Image.new("RGBA", (sheet_w, sheet_h), (245, 245, 245, 255))
    draw = ImageDraw.Draw(sheet)

    try:
        font = ImageFont.truetype("arial.ttf", 16)
    except OSError:
        font = ImageFont.load_default()

    # Fill dark section background
    draw.rectangle([0, light_section_h, sheet_w, light_section_h + dark_section_h], fill=(18, 18, 18, 255))
    draw.rectangle([0, light_section_h + dark_section_h, sheet_w, sheet_h], fill=(230, 232, 235, 255))

    def paste_grid(y_offset: int, text_color: Tuple[int, int, int, int], show_guide: bool) -> None:
        for idx, name in enumerate(order):
            r_idx = idx // cols
            c_idx = idx % cols
            x = pad + c_idx * (tile_w + pad)
            y = y_offset + pad + r_idx * (tile_h + header_h + pad)
            draw.text((x + 6, y), name, fill=text_color, font=font)
            sheet.alpha_composite(sprites[name], (x, y + header_h))
            if show_guide:
                gy = y + header_h + BASELINE_Y
                draw.line([x, gy, x + tile_w, gy], fill=(235, 64, 52, 170), width=1)

    paste_grid(0, (25, 25, 25, 255), show_guide=True)
    paste_grid(light_section_h, (240, 240, 240, 255), show_guide=True)

    # Row 3: 3x zoomed edge crops on light & dark backgrounds for critical poses
    zoom_specs = [
        ("push (head/whiskers)", "push", (250, 75, 405, 185)),
        ("jump (head/paws)", "jump", (250, 50, 415, 165)),
        ("sit_front (face/whiskers)", "sit_front", (145, 5, 300, 120)),
        ("paw_play (raised paw)", "paw_play", (275, 125, 405, 230)),
    ]
    z_y = light_section_h + dark_section_h + pad
    cell_w = (sheet_w - (len(zoom_specs) + 1) * pad) // len(zoom_specs)
    half_w = cell_w // 2
    crop_h = 220

    for i, (label, key, box) in enumerate(zoom_specs):
        zx = pad + i * (cell_w + pad)
        draw.text((zx, z_y), label, fill=(25, 25, 25, 255), font=font)
        crop = sprites[key].crop(box)
        # Left half white, right half dark
        tile_l = Image.new("RGBA", (half_w, crop_h), (255, 255, 255, 255))
        tile_d = Image.new("RGBA", (cell_w - half_w, crop_h), (18, 18, 18, 255))
        scale = min((half_w - 8) / crop.width, (crop_h - 8) / crop.height)
        zc = crop.resize(
            (max(1, int(crop.width * scale)), max(1, int(crop.height * scale))),
            Image.Resampling.NEAREST,
        )
        px = (half_w - zc.width) // 2
        py = (crop_h - zc.height) // 2
        tile_l.alpha_composite(zc, (px, py))
        tile_d.alpha_composite(zc, (px, py))
        sheet.alpha_composite(tile_l, (zx, z_y + 26))
        sheet.alpha_composite(tile_d, (zx + half_w, z_y + 26))

    out_path.parent.mkdir(parents=True, exist_ok=True)
    sheet.convert("RGB").save(out_path, format="PNG", optimize=True)


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--upload-dir", type=Path, default=DEFAULT_UPLOAD_DIR)
    parser.add_argument("--out-dir", type=Path, default=DEFAULT_OUT_DIR)
    parser.add_argument("--contact-sheet", type=Path, default=DEFAULT_CONTACT_SHEET)
    args = parser.parse_args()

    args.out_dir.mkdir(parents=True, exist_ok=True)
    processed: Dict[str, Image.Image] = {}
    total_bytes = 0

    for name, (kind, src_name, ref_name) in SOURCES.items():
        src_path = args.upload_dir / src_name
        if not src_path.exists():
            raise FileNotFoundError(f"Missing source image: {src_path}")
        if kind == "blue_jpg":
            assert ref_name is not None
            raw_im = process_blue_jpg(src_path, args.upload_dir / ref_name)
        else:
            raw_im = despill_existing_rgba(src_path)

        final_im = normalize_to_canvas(raw_im)
        out_file = args.out_dir / f"{name}.png"
        final_im.save(out_file, format="PNG", optimize=True)
        size_b = out_file.stat().st_size
        total_bytes += size_b
        info = inspect_sprite(final_im)
        # Check bottom-right Gemini watermark zone (x >= 380, y >= 210)
        wm_crop = np.array(final_im, dtype=np.uint8)[210:, 380:, 3]
        wm_px = int(np.sum(wm_crop > 0))
        print(
            f"{name:10s}: {info['w']}x{info['h']} {size_b//1024:3d}KB "
            f"bbox=({info['left_x']},{info['top_y']},{info['right_x']},{info['bottom_y']}) "
            f"blue_fringe={info['blue_fringe']} violet_edge={info['violet_edge']} "
            f"semi_blue={info['semi_blue']} wm_zone_px={wm_px}"
        )
        processed[name] = final_im

    print(f"TOTAL_SIZE: {total_bytes} bytes ({total_bytes / 1024:.1f} KB)")
    build_contact_sheet(processed, args.contact_sheet)
    print(f"CONTACT_SHEET: {args.contact_sheet}")


if __name__ == "__main__":
    main()
