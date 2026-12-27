#!/usr/bin/env python3
"""Generate 8 lightweight bundled WebP thumbnails (128x128) and
8 high-resolution 960x540 specimen preview cards for EZWallet asset-pack plugins.

Outputs:
- Bundled thumbnails: finance_app/budget/assets/plugins/art/<id>.webp
- GitHub previews:    finance_app/plugins/previews/<id>.webp
"""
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
            "font-pack-avenir",
            "Avenir",
            SAMPLES / "font_pack_avenir" / "fonts" / "AvenirLTStd-Roman.otf",
            SAMPLES / "font_pack_avenir" / "fonts" / "AvenirLTStd-Black.otf",
            "Kiểu chữ hình học thanh lịch, thoáng mắt trên cả nền sáng và tối",
        ),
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


if __name__ == "__main__":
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
        "font-pack-avenir",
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
