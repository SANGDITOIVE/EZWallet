#!/usr/bin/env python3
"""Generate 8 lightweight bundled WebP thumbnails (128x128) and
8 high-resolution 960x540 specimen preview cards for EZWallet asset-pack plugins.

Outputs:
- Bundled thumbnails: finance_app/budget/assets/plugins/art/<id>.webp
- GitHub previews:    finance_app/plugins/previews/<id>.webp
"""
import argparse
import json
import os
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[2]  # finance_app/
BUDGET = ROOT / "budget"
SAMPLES = BUDGET / "plugin_samples"
ART_OUT = BUDGET / "assets" / "plugins" / "art"
PREVIEW_OUT = ROOT / "plugins" / "previews"
INTER_REG = BUDGET / "assets" / "fonts" / "Inter-Regular.ttf"
INTER_BOLD = BUDGET / "assets" / "fonts" / "Inter-Bold.ttf"

ART_OUT.mkdir(parents=True, exist_ok=True)
PREVIEW_OUT.mkdir(parents=True, exist_ok=True)

# Clean dark Pro-inspired surface palette for preview cards
BG = (16, 17, 22, 255)
CARD = (26, 28, 35, 255)
BORDER = (46, 49, 60, 255)
TEXT_PRI = (244, 245, 248, 255)
TEXT_SEC = (158, 163, 176, 255)
TEXT_TER = (112, 117, 130, 255)
LIME = (195, 255, 38, 255)
GREEN = (74, 222, 128, 255)
RED = (248, 113, 113, 255)
WHITE = (255, 255, 255, 255)


def load_font(path: Path, size: int) -> ImageFont.FreeTypeFont:
    return ImageFont.truetype(str(path), size=size)


def check_font_has_vietnamese(font_path: Path) -> bool:
    """Quick best-effort check using fontTools if available, else pixel diff."""
    try:
        from fontTools.ttLib import TTFont
        tt = TTFont(str(font_path))
        cmap = tt.getBestCmap() or {}
        sample = "Tổng tài sản chi tiêu ₫ăâđêôơư"
        return all(ord(ch) in cmap for ch in sample if ch != " ")
    except Exception:
        # Fallback: compare bounding box of '₫' and 'ổ' against missing glyph '\ufffe'
        try:
            f = load_font(font_path, 40)
            img_ref = Image.new("L", (64, 64), 0)
            ImageDraw.Draw(img_ref).text((8, 8), "\ufffe", fill=255, font=f)
            ref_bytes = img_ref.tobytes()
            for ch in ["ổ", "ả", "ệ", "ă", "đ", "ư", "₫"]:
                im = Image.new("L", (64, 64), 0)
                ImageDraw.Draw(im).text((8, 8), ch, fill=255, font=f)
                if im.tobytes() == ref_bytes:
                    return False
            return True
        except Exception:
            return False


def draw_centered_text(draw: ImageDraw.ImageDraw, xy, text: str, font, fill):
    bbox = draw.textbbox((0, 0), text, font=font)
    w = bbox[2] - bbox[0]
    h = bbox[3] - bbox[1]
    x = xy[0] - w / 2 - bbox[0]
    y = xy[1] - h / 2 - bbox[1]
    draw.text((x, y), text, font=font, fill=fill)


def fit_paste(canvas: Image.Image, img: Image.Image, box):
    x, y, w, h = box
    src = img.convert("RGBA")
    src.thumbnail((w, h), Image.Resampling.LANCZOS)
    px = x + (w - src.width) // 2
    py = y + (h - src.height) // 2
    canvas.alpha_composite(src, (px, py))


def new_preview_canvas(title: str, subtitle: str):
    canvas = Image.new("RGBA", (960, 540), BG)
    draw = ImageDraw.Draw(canvas)
    # Subtle outer frame
    draw.rounded_rectangle((18, 18, 942, 522), radius=24, fill=BG, outline=BORDER, width=2)
    f_title = load_font(INTER_BOLD, 30)
    f_sub = load_font(INTER_REG, 19)
    draw.text((52, 42), title, font=f_title, fill=TEXT_PRI)
    draw.text((52, 82), subtitle, font=f_sub, fill=TEXT_SEC)
    draw.line((52, 118, 908, 118), fill=BORDER, width=1)
    return canvas, draw


def gen_classic_color():
    src_dir = SAMPLES / "icon_pack_classic_color" / "icons"
    # Thumbnail: 2x2 grid (128x128)
    thumb = Image.new("RGBA", (128, 128), (0, 0, 0, 0))
    for idx, stem in enumerate(["cutlery", "car", "shopping", "piggy-bank"]):
        im = Image.open(src_dir / f"{stem}.png")
        col, row = idx % 2, idx // 2
        fit_paste(thumb, im, (col * 64 + 6, row * 64 + 6, 52, 52))
    thumb.save(ART_OUT / "icon-pack-classic-color.webp", "WEBP", quality=86, method=6)

    # Preview: 4x2 grid of 8 real category PNGs
    canvas, draw = new_preview_canvas(
        "Icon Danh Mục Màu Cổ Điển",
        "277 icon màu sắc đồng bộ trên Giao dịch, Tổng quan, Biểu đồ tròn & Ngân sách",
    )
    items = [
        ("cutlery", "Ăn uống"),
        ("coffee", "Cà phê"),
        ("car", "Di chuyển"),
        ("home2", "Nhà cửa"),
        ("shopping", "Mua sắm"),
        ("heart", "Sức khỏe"),
        ("bill", "Hóa đơn"),
        ("money", "Thu nhập"),
    ]
    f_lbl = load_font(INTER_BOLD, 18)
    cell_w, cell_h = 198, 166
    start_x, start_y = 52, 148
    gap_x, gap_y = 20, 20
    for idx, (stem, label) in enumerate(items):
        col, row = idx % 4, idx // 4
        cx = start_x + col * (cell_w + gap_x)
        cy = start_y + row * (cell_h + gap_y)
        draw.rounded_rectangle((cx, cy, cx + cell_w, cy + cell_h), radius=18, fill=CARD, outline=BORDER, width=1)
        im = Image.open(src_dir / f"{stem}.png")
        fit_paste(canvas, im, (cx + 55, cy + 20, 88, 88))
        draw_centered_text(draw, (cx + cell_w / 2, cy + 134), label, f_lbl, TEXT_PRI)
    canvas.save(PREVIEW_OUT / "icon-pack-classic-color.webp", "WEBP", quality=86, method=6)


def gen_material_symbols():
    ms_dir = SAMPLES / "icon_pack_material_symbols"
    ms_font_path = ms_dir / "MaterialSymbolsRoundedSubset.ttf"
    ms_pack = json.loads((ms_dir / "pack.json").read_text(encoding="utf-8"))
    glyphs = ms_pack["glyphs"]

    # Thumbnail: 2x2 white monochrome glyphs (for BlendMode.srcIn tinting)
    thumb = Image.new("RGBA", (128, 128), (0, 0, 0, 0))
    draw_t = ImageDraw.Draw(thumb)
    f_t = load_font(ms_font_path, 48)
    for idx, key in enumerate(["restaurant", "directions_car", "shopping_bag", "payments"]):
        code = glyphs[key]
        col, row = idx % 2, idx // 2
        draw_centered_text(draw_t, (col * 64 + 32, row * 64 + 32), chr(code), f_t, WHITE)
    thumb.save(ART_OUT / "icon-pack-material-symbols.webp", "WEBP", quality=86, method=6)

    # Preview: 4x2 grid of 8 real glyphs
    canvas, draw = new_preview_canvas(
        "Material Symbols Rounded",
        "Bộ icon bo tròn hiện đại áp dụng đồng loạt cho mọi danh mục & biểu đồ",
    )
    items = [
        ("restaurant", "Ăn uống"),
        ("local_cafe", "Cà phê"),
        ("directions_car", "Di chuyển"),
        ("home", "Nhà cửa"),
        ("shopping_bag", "Mua sắm"),
        ("favorite", "Sức khỏe"),
        ("receipt_long", "Hóa đơn"),
        ("payments", "Thu nhập"),
    ]
    f_glyph = load_font(ms_font_path, 66)
    f_lbl = load_font(INTER_BOLD, 18)
    cell_w, cell_h = 198, 166
    start_x, start_y = 52, 148
    gap_x, gap_y = 20, 20
    for idx, (key, label) in enumerate(items):
        col, row = idx % 4, idx // 4
        cx = start_x + col * (cell_w + gap_x)
        cy = start_y + row * (cell_h + gap_y)
        draw.rounded_rectangle((cx, cy, cx + cell_w, cy + cell_h), radius=18, fill=CARD, outline=BORDER, width=1)
        draw.ellipse((cx + cell_w // 2 - 42, cy + 18, cx + cell_w // 2 + 42, cy + 102), fill=(36, 42, 28, 255))
        draw_centered_text(draw, (cx + cell_w / 2, cy + 60), chr(glyphs[key]), f_glyph, LIME)
        draw_centered_text(draw, (cx + cell_w / 2, cy + 134), label, f_lbl, TEXT_PRI)
    canvas.save(PREVIEW_OUT / "icon-pack-material-symbols.webp", "WEBP", quality=86, method=6)


def gen_pro_3d():
    src_dir = SAMPLES / "icon_pack_pro_3d" / "icons"
    thumb = Image.new("RGBA", (128, 128), (0, 0, 0, 0))
    fit_paste(thumb, Image.open(src_dir / "badge_ez_dark.webp"), (6, 6, 116, 116))
    thumb.save(ART_OUT / "icon-pack-pro-3d.webp", "WEBP", quality=86, method=6)

    canvas, draw = new_preview_canvas(
        "Bộ Đồ Họa 3D Pro",
        "18 hình nổi 3D cho huy hiệu, banner tổng quan, thẻ biểu đồ & màn hình trống",
    )
    items = [
        ("badge_ez_dark.webp", "Huy hiệu tiêu đề"),
        ("banner_overview_dark.webp", "Thẻ Tổng quan"),
        ("bento_cashflow_dark.webp", "Nền Biểu đồ"),
        ("empty_tx_dark.webp", "Màn hình trống"),
    ]
    f_lbl = load_font(INTER_BOLD, 18)
    cell_w, cell_h = 414, 170
    start_x, start_y = 52, 146
    gap_x, gap_y = 28, 20
    for idx, (fname, label) in enumerate(items):
        col, row = idx % 2, idx // 2
        cx = start_x + col * (cell_w + gap_x)
        cy = start_y + row * (cell_h + gap_y)
        draw.rounded_rectangle((cx, cy, cx + cell_w, cy + cell_h), radius=18, fill=CARD, outline=BORDER, width=1)
        im = Image.open(src_dir / fname)
        fit_paste(canvas, im, (cx + 22, cy + 16, 150, 138))
        draw.text((cx + 190, cy + 56), label, font=f_lbl, fill=TEXT_PRI)
        draw.text((cx + 190, cy + 88), "Tự đổi Sáng / Tối", font=load_font(INTER_REG, 15), fill=TEXT_SEC)
    canvas.save(PREVIEW_OUT / "icon-pack-pro-3d.webp", "WEBP", quality=86, method=6)


def gen_festive_fun():
    src_dir = SAMPLES / "icon_pack_festive_fun" / "icons"
    santa = Image.open(src_dir / "santa-hat.png").convert("RGBA")
    party = Image.open(src_dir / "party-hat.png").convert("RGBA")

    # Thumbnail: dual hat emblem
    thumb = Image.new("RGBA", (128, 128), (0, 0, 0, 0))
    fit_paste(thumb, party.rotate(-12, expand=True, resample=Image.Resampling.BICUBIC), (46, 14, 72, 72))
    fit_paste(thumb, santa.rotate(10, expand=True, resample=Image.Resampling.BICUBIC), (8, 34, 82, 82))
    thumb.save(ART_OUT / "icon-pack-festive-fun.webp", "WEBP", quality=86, method=6)

    # Preview: Side-by-side Home header mockup
    canvas, draw = new_preview_canvas(
        "Trang Trí Lễ Hội",
        "Mũ lễ hội đặt trên lời chào Trang chủ — bật lên là thấy ngay trên cả giao diện Pro",
    )
    f_greet = load_font(INTER_BOLD, 46)
    f_cap = load_font(INTER_BOLD, 20)
    f_desc = load_font(INTER_REG, 16)
    cards = [
        (52, santa, "Mũ Giáng sinh", "Tự động từ 15/12 đến 30/12"),
        (494, party, "Mũ Tiệc & Năm mới", "31/12 – 01/01 và ngày thường khi bật"),
    ]
    for cx, hat_img, title, desc in cards:
        cy, cw, ch = 156, 414, 326
        draw.rounded_rectangle((cx, cy, cx + cw, cy + ch), radius=22, fill=CARD, outline=BORDER, width=1)
        # Mock greeting pill inside card
        draw.rounded_rectangle((cx + 36, cy + 44, cx + cw - 36, cy + 204), radius=18, fill=(18, 19, 24, 255), outline=BORDER, width=1)
        draw.text((cx + 96, cy + 122), "Xin chào", font=f_greet, fill=TEXT_PRI)
        hat_rot = hat_img.copy()
        hat_rot.thumbnail((60, 60), Image.Resampling.LANCZOS)
        hat_rot = hat_rot.rotate(14, expand=True, resample=Image.Resampling.BICUBIC)
        canvas.alpha_composite(hat_rot, (cx + 62, cy + 56))
        draw_centered_text(draw, (cx + cw / 2, cy + 242), title, f_cap, TEXT_PRI)
        draw_centered_text(draw, (cx + cw / 2, cy + 278), desc, f_desc, TEXT_SEC)
    canvas.save(PREVIEW_OUT / "icon-pack-festive-fun.webp", "WEBP", quality=86, method=6)


def gen_font_packs():
    specs = [
        (
            "font-pack-dm-sans",
            "DM Sans",
            SAMPLES / "font_pack_dm_sans" / "fonts" / "DMSans-Regular.ttf",
            SAMPLES / "font_pack_dm_sans" / "fonts" / "DMSans-Bold.ttf",
            "Kiểu chữ sans-serif tối giản chuẩn ứng dụng tài chính hiện đại",
        ),
        (
            "font-pack-metropolis",
            "Metropolis",
            SAMPLES / "font_pack_metropolis" / "fonts" / "Metropolis-Regular.otf",
            SAMPLES / "font_pack_metropolis" / "fonts" / "Metropolis-Bold.otf",
            "Kiểu chữ đô thị sắc nét, gọn gàng cho bảng chi tiêu nhiều dòng",
        ),
        (
            "font-pack-roboto-condensed",
            "Roboto Condensed",
            SAMPLES / "font_pack_roboto_condensed" / "fonts" / "RobotoCondensed-Regular.ttf",
            SAMPLES / "font_pack_roboto_condensed" / "fonts" / "RobotoCondensed-Bold.ttf",
            "Kiểu chữ hẹp ngang tối ưu hiển thị số tiền dài trên màn hình nhỏ",
        ),
    ]

    for pid, label, reg_path, bold_path, desc in specs:
        has_vi = check_font_has_vietnamese(reg_path)
        print(f"FONT {pid}: has_vietnamese={has_vi}")

        # Thumbnail: crisp monochrome white "Aa" + "123" rendered from real font
        thumb = Image.new("RGBA", (128, 128), (0, 0, 0, 0))
        dt = ImageDraw.Draw(thumb)
        draw_centered_text(dt, (64, 52), "Aa", load_font(bold_path, 66), WHITE)
        draw_centered_text(dt, (64, 102), "123", load_font(reg_path, 26), WHITE)
        thumb.save(ART_OUT / f"{pid}.webp", "WEBP", quality=86, method=6)

        # Preview card
        canvas, draw = new_preview_canvas(f"Font {label}", desc)
        specimen_reg_path = reg_path if has_vi else INTER_REG
        specimen_bold_path = bold_path if has_vi else INTER_BOLD

        # Hero numeric card using REAL bold font (numbers are always Latin!)
        draw.rounded_rectangle((52, 146, 908, 300), radius=20, fill=CARD, outline=BORDER, width=1)
        draw.text((84, 170), "Tổng tài sản · Chi tiêu tháng 12", font=load_font(specimen_reg_path, 21), fill=TEXT_SEC)
        draw.text((84, 206), "12.500.000", font=load_font(bold_path, 58), fill=TEXT_PRI)
        # Currency symbol safe fallback if font lacks '₫'
        cur_x = 84 + draw.textbbox((0, 0), "12.500.000 ", font=load_font(bold_path, 58))[2]
        draw.text((cur_x, 214), "đ", font=load_font(specimen_bold_path, 46), fill=LIME)

        # Income / expense mini badges
        draw.text((610, 198), "+4.250.000", font=load_font(bold_path, 28), fill=GREEN)
        draw.text((610, 240), "-850.000", font=load_font(bold_path, 28), fill=RED)

        # Alphabet + Vietnamese note row
        draw.rounded_rectangle((52, 322, 908, 488), radius=20, fill=CARD, outline=BORDER, width=1)
        draw.text((84, 348), "Aa Bb Cc Dd Ee Ff Gg Hh  0123456789", font=load_font(reg_path, 32), fill=TEXT_PRI)
        draw.text((84, 400), "Aa Bb Cc Dd Ee Ff Gg Hh  0123456789", font=load_font(bold_path, 30), fill=TEXT_SEC)
        if not has_vi:
            note = "Lưu ý: Font này tối ưu số & chữ Latin; dấu tiếng Việt tự dự phòng bằng Inter."
            draw.text((84, 448), note, font=load_font(INTER_REG, 16), fill=(250, 204, 21, 255))
        else:
            note = "Hỗ trợ đầy đủ dấu tiếng Việt & chữ số rõ nét trên toàn ứng dụng."
            draw.text((84, 448), note, font=load_font(specimen_reg_path, 17), fill=TEXT_TER)

        canvas.save(PREVIEW_OUT / f"{pid}.webp", "WEBP", quality=86, method=6)


def _draw_pin_marker(draw: ImageDraw.ImageDraw, cx: int, cy: int, color, outline_color):
    """Draw a crisp minimalist map pin marker (zero emojis)."""
    r = 12
    draw.ellipse((cx - r - 3, cy - r - 3, cx + r + 3, cy + r + 3), fill=(color[0], color[1], color[2], 65))
    draw.polygon([(cx - 8, cy + 5), (cx + 8, cy + 5), (cx, cy + 20)], fill=color)
    draw.ellipse((cx - r, cy - r, cx + r, cy + r), fill=color, outline=outline_color, width=2)
    draw.ellipse((cx - 4, cy - 4, cx + 4, cy + 4), fill=BG)


def _draw_sparkle(draw: ImageDraw.ImageDraw, cx: float, cy: float, outer: float, inner: float, fill):
    """Draw a clean 4-pointed sparkle polygon."""
    pts = [
        (cx, cy - outer),
        (cx + inner, cy - inner),
        (cx + outer, cy),
        (cx + inner, cy + inner),
        (cx, cy + outer),
        (cx - inner, cy + inner),
        (cx - outer, cy),
        (cx - inner, cy - inner),
    ]
    draw.polygon(pts, fill=fill)


def gen_fina_map():
    """Generate 960x540 showcase preview card for FinaMap."""
    canvas, draw = new_preview_canvas(
        "FinaMap — Bản đồ Chi tiêu",
        "Ghim địa điểm, cào sương mù khám phá & thống kê 34 tỉnh/TP Việt Nam",
    )

    f_lbl_b = load_font(INTER_BOLD, 18)
    f_lbl = load_font(INTER_REG, 15)
    f_sm_b = load_font(INTER_BOLD, 13)
    f_sm = load_font(INTER_REG, 12)
    f_kpi = load_font(INTER_BOLD, 28)

    # Left panel: stylized vector map canvas mockup (52..516, 146..490)
    mx1, my1, mx2, my2 = 52, 146, 516, 490
    draw.rounded_rectangle((mx1, my1, mx2, my2), radius=20, fill=(20, 22, 29, 255), outline=BORDER, width=1)

    # Subtle grid & vector road lines inside map canvas
    map_layer = Image.new("RGBA", canvas.size, (0, 0, 0, 0))
    md = ImageDraw.Draw(map_layer)
    # Fog-of-war subtle dark overlay regions
    md.rounded_rectangle((mx1 + 10, my1 + 10, mx2 - 10, my2 - 10), radius=14, fill=(24, 28, 38, 255))
    # Road grid lines
    road_col = (40, 46, 58, 255)
    road_hi = (52, 60, 74, 255)
    md.line((mx1 + 20, my1 + 92, mx2 - 20, my1 + 124), fill=road_col, width=4)
    md.line((mx1 + 20, my1 + 210, mx2 - 20, my1 + 182), fill=road_hi, width=6)
    md.line((mx1 + 20, my1 + 286, mx2 - 20, my1 + 258), fill=road_col, width=3)
    md.line((mx1 + 115, my1 + 20, mx1 + 152, my2 - 20), fill=road_col, width=4)
    md.line((mx1 + 270, my1 + 20, mx1 + 240, my2 - 20), fill=road_hi, width=6)
    md.line((mx1 + 375, my1 + 20, mx1 + 408, my2 - 20), fill=road_col, width=4)
    md.line((mx1 + 60, my1 + 318, mx2 - 42, my1 + 60), fill=(46, 54, 68, 255), width=3)

    # Unveiled fog-of-war trail polygon + lime rim
    trail_poly = [
        (mx1 + 92, my1 + 132),
        (mx1 + 178, my1 + 96),
        (mx1 + 266, my1 + 128),
        (mx1 + 368, my1 + 162),
        (mx1 + 392, my1 + 226),
        (mx1 + 306, my1 + 264),
        (mx1 + 210, my1 + 250),
        (mx1 + 118, my1 + 218),
    ]
    md.polygon(trail_poly, fill=(195, 255, 38, 34))
    md.line(trail_poly + [trail_poly[0]], fill=(195, 255, 38, 170), width=3, joint="curve")

    # Inner brighter explored core
    inner_poly = [
        (mx1 + 148, my1 + 144),
        (mx1 + 250, my1 + 138),
        (mx1 + 332, my1 + 188),
        (mx1 + 256, my1 + 230),
        (mx1 + 160, my1 + 204),
    ]
    md.polygon(inner_poly, fill=(74, 222, 128, 30))

    canvas.alpha_composite(map_layer)

    # Miniature floating 4-tab pill bar inside map mockup
    pill_x1, pill_y1, pill_x2, pill_y2 = mx1 + 26, my1 + 18, mx2 - 26, my1 + 52
    draw.rounded_rectangle((pill_x1, pill_y1, pill_x2, pill_y2), radius=17, fill=(22, 24, 30, 245), outline=BORDER, width=1)
    tabs = [("Bản đồ", True), ("Địa điểm", False), ("Cần duyệt", False), ("Khám phá", False)]
    seg_w = (pill_x2 - pill_x1 - 8) / 4
    for idx, (lbl, active) in enumerate(tabs):
        sx1 = pill_x1 + 4 + idx * seg_w
        sx2 = sx1 + seg_w
        if active:
            draw.rounded_rectangle((sx1, pill_y1 + 4, sx2, pill_y2 - 4), radius=13, fill=TEXT_PRI)
            draw_centered_text(draw, ((sx1 + sx2) / 2, (pill_y1 + pill_y2) / 2), lbl, f_sm_b, BG)
        else:
            draw_centered_text(draw, ((sx1 + sx2) / 2, (pill_y1 + pill_y2) / 2), lbl, f_sm, TEXT_SEC)

    # 3 crisp spending pin markers with callouts (auto-sized width so text never overlaps)
    pins = [
        (mx1 + 142, my1 + 132, "Phúc Long", "-65k", LIME, (-62, -44)),
        (mx1 + 292, my1 + 150, "Cơm tấm", "-45k", GREEN, (-48, -44)),
        (mx1 + 226, my1 + 244, "Xăng A95", "-120k", RED, (26, -14)),
    ]
    for px, py, name, amt, col, (ox, oy) in pins:
        _draw_pin_marker(draw, px, py, col, BG)
        name_w = draw.textbbox((0, 0), name, font=f_sm_b)[2]
        amt_w = draw.textbbox((0, 0), amt, font=f_sm_b)[2]
        bw = name_w + amt_w + 30
        bx1 = px + ox
        by1 = py + oy
        draw.rounded_rectangle((bx1, by1, bx1 + bw, by1 + 28), radius=9, fill=(18, 20, 26, 242), outline=BORDER, width=1)
        draw.text((bx1 + 10, by1 + 6), name, font=f_sm_b, fill=TEXT_PRI)
        draw.text((bx1 + bw - amt_w - 10, by1 + 6), amt, font=f_sm_b, fill=col)

    # Subtle bottom-left status chip on map
    draw.rounded_rectangle((mx1 + 20, my2 - 44, mx1 + 206, my2 - 16), radius=10, fill=(18, 20, 26, 235), outline=BORDER, width=1)
    draw.ellipse((mx1 + 31, my2 - 34, mx1 + 39, my2 - 26), fill=LIME)
    draw.text((mx1 + 47, my2 - 37), "148 ô pixel đã mở khóa", font=f_sm, fill=TEXT_SEC)

    # Top-right card: Ghim 1:1 & Google Maps
    rx1, ry1, rx2, ry2 = 540, 146, 908, 308
    draw.rounded_rectangle((rx1, ry1, rx2, ry2), radius=20, fill=CARD, outline=BORDER, width=1)
    draw.text((rx1 + 24, ry1 + 22), "Ghim 1:1 & Google Maps", font=f_lbl_b, fill=TEXT_PRI)
    draw.text((rx1 + 24, ry1 + 52), "Kéo thả ghim chính xác, chia sẻ link", font=f_lbl, fill=TEXT_SEC)
    draw.text((rx1 + 24, ry1 + 74), "từ Google Maps & gắn hàng loạt giao dịch.", font=f_lbl, fill=TEXT_SEC)
    # Compact pill highlights (auto-sized with generous horizontal padding)
    chip_labels = ["Drag Pin", "Google Maps", "Ngoại tuyến"]
    chip_x = rx1 + 24
    cy = ry1 + 112
    for label in chip_labels:
        lw = draw.textbbox((0, 0), label, font=f_sm_b)[2]
        cw = lw + 26
        draw.rounded_rectangle((chip_x, cy, chip_x + cw, cy + 28), radius=14, fill=(36, 40, 50, 255), outline=BORDER, width=1)
        draw_centered_text(draw, (chip_x + cw / 2, cy + 14), label, f_sm_b, LIME if label == "Drag Pin" else TEXT_PRI)
        chip_x += cw + 10

    # Bottom-right card: Khám phá 34 tỉnh/TP & Phát lại
    bx1, by1, bx2, by2 = 540, 328, 908, 490
    draw.rounded_rectangle((bx1, by1, bx2, by2), radius=20, fill=CARD, outline=BORDER, width=1)
    draw.text((bx1 + 24, by1 + 20), "Khám phá 34 tỉnh/TP & Phát lại", font=f_lbl_b, fill=TEXT_PRI)
    draw.text((bx1 + 24, by1 + 50), "12 / 34 tỉnh", font=f_kpi, fill=LIME)
    draw.text((bx1 + 194, by1 + 60), "· 148 ô đã mở", font=f_lbl, fill=TEXT_SEC)
    # Province progress bar
    pbx1, pby1, pbx2, pby2 = bx1 + 24, by1 + 98, bx2 - 24, by1 + 108
    draw.rounded_rectangle((pbx1, pby1, pbx2, pby2), radius=5, fill=(40, 44, 54, 255))
    fill_w = int((pbx2 - pbx1) * (12 / 34))
    draw.rounded_rectangle((pbx1, pby1, pbx1 + fill_w, pby2), radius=5, fill=LIME)
    # Mini timeline replay scrubber
    draw.rounded_rectangle((bx1 + 24, by1 + 124, bx2 - 24, by1 + 146), radius=11, fill=(20, 22, 29, 255), outline=BORDER, width=1)
    draw.polygon([(bx1 + 38, by1 + 130), (bx1 + 38, by1 + 140), (bx1 + 47, by1 + 135)], fill=TEXT_PRI)
    draw.line((bx1 + 60, by1 + 135, bx2 - 74, by1 + 135), fill=BORDER, width=3)
    draw.line((bx1 + 60, by1 + 135, bx1 + 216, by1 + 135), fill=GREEN, width=3)
    draw.ellipse((bx1 + 210, by1 + 129, bx1 + 222, by1 + 141), fill=TEXT_PRI)
    draw.text((bx2 - 64, by1 + 128), "Ngày 14", font=f_sm, fill=TEXT_SEC)

    canvas.save(PREVIEW_OUT / "fina-map.webp", "WEBP", quality=86, method=6)


def gen_ai_copilot():
    """Generate 960x540 showcase preview card for AI Copilot."""
    canvas, draw = new_preview_canvas(
        "AI Copilot — Trợ lý Tài chính",
        "Bản tin sáng/tối & Widget 4×2, kiểm toán 6 nhóm, đối soát ví & hỏi đáp đa tác tử",
    )

    f_lbl_b = load_font(INTER_BOLD, 18)
    f_lbl = load_font(INTER_REG, 15)
    f_sm_b = load_font(INTER_BOLD, 13)
    f_sm = load_font(INTER_REG, 12)
    f_kpi = load_font(INTER_BOLD, 30)
    f_sub_kpi = load_font(INTER_BOLD, 20)

    # Left panel: Daily Brief + 4x2 Widget mockup
    lx1, ly1, lx2, ly2 = 52, 146, 516, 490
    draw.rounded_rectangle((lx1, ly1, lx2, ly2), radius=22, fill=CARD, outline=BORDER, width=1)
    _draw_sparkle(draw, lx1 + 36, ly1 + 38, 12, 4, LIME)
    draw.text((lx1 + 58, ly1 + 26), "Bản tin hôm nay", font=f_lbl_b, fill=TEXT_PRI)
    # Green status pill
    draw.rounded_rectangle((lx2 - 122, ly1 + 22, lx2 - 24, ly1 + 50), radius=14, fill=(24, 52, 36, 255), outline=(48, 108, 72, 255), width=1)
    draw_centered_text(draw, (lx2 - 73, ly1 + 36), "Đúng nhịp", f_sm_b, GREEN)

    draw.line((lx1 + 24, ly1 + 66, lx2 - 24, ly1 + 66), fill=BORDER, width=1)

    # Main KPI block
    draw.text((lx1 + 24, ly1 + 84), "Hôm nay nên chi tối đa", font=f_lbl, fill=TEXT_SEC)
    draw.text((lx1 + 24, ly1 + 110), "215.000 đ", font=f_kpi, fill=LIME)

    draw.rounded_rectangle((lx1 + 24, ly1 + 158, lx2 - 24, ly1 + 222), radius=14, fill=(18, 20, 26, 255), outline=BORDER, width=1)
    draw.text((lx1 + 40, ly1 + 170), "Hạn mức tháng còn lại", font=f_sm, fill=TEXT_SEC)
    draw.text((lx1 + 40, ly1 + 190), "4.820.000 đ", font=f_sub_kpi, fill=TEXT_PRI)
    draw.text((lx2 - 84, ly1 + 184), "62%", font=f_lbl_b, fill=GREEN)

    # Budget utilization bar
    bx1, by1, bx2, by2 = lx1 + 24, ly1 + 244, lx2 - 24, ly1 + 256
    draw.rounded_rectangle((bx1, by1, bx2, by2), radius=6, fill=(40, 44, 54, 255))
    draw.rounded_rectangle((bx1, by1, bx1 + int((bx2 - bx1) * 0.62), by2), radius=6, fill=GREEN)
    draw.text((lx1 + 24, ly1 + 266), "Widget Android 4×2 · Tự cập nhật sáng / tối", font=f_sm, fill=TEXT_TER)

    # Offline 0-token badge
    badge_txt = "0-token cục bộ khi ngoại tuyến"
    badge_tw = draw.textbbox((0, 0), badge_txt, font=f_sm_b)[2]
    draw.rounded_rectangle((lx1 + 24, ly2 - 48, lx1 + 68 + badge_tw, ly2 - 18), radius=12, fill=(32, 36, 46, 255), outline=BORDER, width=1)
    draw.ellipse((lx1 + 36, ly2 - 37, lx1 + 44, ly2 - 29), fill=GREEN)
    draw.text((lx1 + 52, ly2 - 40), badge_txt, font=f_sm_b, fill=TEXT_PRI)

    # Top-right card: Kiểm toán 6 nhóm & Đối soát ví
    rx1, ry1, rx2, ry2 = 540, 146, 908, 308
    draw.rounded_rectangle((rx1, ry1, rx2, ry2), radius=20, fill=CARD, outline=BORDER, width=1)
    draw.text((rx1 + 24, ry1 + 20), "Kiểm toán 6 nhóm & Đối soát ví", font=f_lbl_b, fill=TEXT_PRI)

    # Finding row 1
    draw.rounded_rectangle((rx1 + 24, ry1 + 54, rx2 - 24, ry1 + 84), radius=10, fill=(20, 22, 29, 255), outline=BORDER, width=1)
    draw.ellipse((rx1 + 36, ry1 + 65, rx1 + 44, ry1 + 73), fill=(250, 204, 21, 255))
    draw.text((rx1 + 52, ry1 + 61), "Trùng giao dịch", font=f_sm_b, fill=TEXT_PRI)
    draw.text((rx2 - 76, ry1 + 61), "2 mục", font=f_sm_b, fill=(250, 204, 21, 255))

    # Finding row 2
    draw.rounded_rectangle((rx1 + 24, ry1 + 92, rx2 - 24, ry1 + 122), radius=10, fill=(20, 22, 29, 255), outline=BORDER, width=1)
    draw.ellipse((rx1 + 36, ry1 + 103, rx1 + 44, ry1 + 111), fill=RED)
    draw.text((rx1 + 52, ry1 + 99), "Sai dấu / Lệch số dư ví", font=f_sm_b, fill=TEXT_PRI)
    draw.text((rx2 - 76, ry1 + 99), "1 mục", font=f_sm_b, fill=RED)

    # Action pill
    draw.rounded_rectangle((rx1 + 24, ry1 + 131, rx1 + 224, ry1 + 154), radius=11, fill=LIME)
    draw_centered_text(draw, (rx1 + 124, ry1 + 142), "Sửa 1 chạm · Có Hoàn tác", f_sm_b, BG)

    # Bottom-right card: Hỏi đáp đa tác tử có trích dẫn
    qx1, qy1, qx2, qy2 = 540, 328, 908, 490
    draw.rounded_rectangle((qx1, qy1, qx2, qy2), radius=20, fill=CARD, outline=BORDER, width=1)
    draw.text((qx1 + 24, qy1 + 20), "Hỏi đáp đa tác tử có trích dẫn", font=f_lbl_b, fill=TEXT_PRI)
    # Q&A bubble
    draw.rounded_rectangle((qx1 + 24, qy1 + 52, qx2 - 24, qy1 + 110), radius=12, fill=(20, 22, 29, 255), outline=BORDER, width=1)
    draw.text((qx1 + 38, qy1 + 61), "Tuần này chi ăn uống tăng 14% do", font=f_sm, fill=TEXT_PRI)
    draw.text((qx1 + 38, qy1 + 81), "2 bữa cuối tuần. Nên giữ < 215k/ngày.", font=f_sm, fill=TEXT_SEC)
    # Citation chips
    draw.rounded_rectangle((qx1 + 24, qy1 + 122, qx1 + 188, qy1 + 148), radius=13, fill=(36, 40, 50, 255), outline=BORDER, width=1)
    draw_centered_text(draw, (qx1 + 106, qy1 + 135), "#tx · Ăn uống 125k", f_sm_b, LIME)
    draw.rounded_rectangle((qx1 + 198, qy1 + 122, qx1 + 332, qy1 + 148), radius=13, fill=(36, 40, 50, 255), outline=BORDER, width=1)
    draw_centered_text(draw, (qx1 + 265, qy1 + 135), "6 tác tử tích hợp", f_sm_b, TEXT_PRI)

    canvas.save(PREVIEW_OUT / "ai-copilot.webp", "WEBP", quality=86, method=6)


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument(
        "--feature-modules",
        action="store_true",
        help="Generate only fina-map and ai-copilot 16:9 showcase previews.",
    )
    args = parser.parse_args()

    if args.feature_modules:
        gen_fina_map()
        gen_ai_copilot()
        for pid in ("fina-map", "ai-copilot"):
            sz = (PREVIEW_OUT / f"{pid}.webp").stat().st_size
            print(f"  {pid}.webp: {sz:,} bytes")
        raise SystemExit(0)

    gen_classic_color()
    gen_material_symbols()
    gen_pro_3d()
    gen_festive_fun()
    gen_font_packs()

    new_ids = [
        "icon-pack-classic-color",
        "icon-pack-material-symbols",
        "icon-pack-pro-3d",
        "icon-pack-festive-fun",
        "font-pack-dm-sans",
        "font-pack-metropolis",
        "font-pack-roboto-condensed",
    ]
    total_art = 0
    total_prev = 0
    print("\n=== BUNDLED THUMBNAILS (assets/plugins/art/) ===")
    for pid in new_ids:
        sz = (ART_OUT / f"{pid}.webp").stat().st_size
        total_art += sz
        print(f"  {pid}.webp: {sz:,} bytes")
    print(f"TOTAL THUMBNAILS: {total_art:,} bytes ({total_art/1024:.1f} KB)")

    print("\n=== GITHUB PREVIEWS (plugins/previews/) ===")
    for pid in new_ids:
        sz = (PREVIEW_OUT / f"{pid}.webp").stat().st_size
        total_prev += sz
        print(f"  {pid}.webp: {sz:,} bytes")
    print(f"TOTAL PREVIEWS: {total_prev:,} bytes ({total_prev/1024:.1f} KB)")
