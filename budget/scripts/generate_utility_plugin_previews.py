#!/usr/bin/env python3
"""Generate crisp 960x540 (16:9) dark Pro UI specimen preview cards (WebP)
for all EZWallet utility & decor plugins (plus refreshed FinaMap preview)
and generate the 128x128 icon art thumbnail for `elastic-income-jars`.
"""
from __future__ import annotations

from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[2]  # finance_app/
BUDGET = ROOT / "budget"
PREVIEW_OUT = ROOT / "plugins" / "previews"
ART_OUT = BUDGET / "assets" / "plugins" / "art"
INTER_REG = BUDGET / "assets" / "fonts" / "Inter-Regular.ttf"
INTER_BOLD = BUDGET / "assets" / "fonts" / "Inter-Bold.ttf"

PREVIEW_OUT.mkdir(parents=True, exist_ok=True)
ART_OUT.mkdir(parents=True, exist_ok=True)

# Pro OKX Dark palette
BG = (14, 15, 19, 255)
CARD = (22, 24, 30, 255)
CARD_HIGH = (29, 32, 40, 255)
BORDER = (44, 48, 59, 255)
TEXT = (244, 245, 248, 255)
TEXT_2 = (158, 164, 178, 255)
TEXT_3 = (112, 118, 132, 255)
GREEN = (74, 222, 128, 255)
GREEN_SOFT = (24, 52, 36, 255)
RED = (248, 113, 113, 255)
RED_SOFT = (58, 27, 29, 255)
AMBER = (251, 191, 36, 255)
AMBER_SOFT = (56, 46, 22, 255)
BLUE = (96, 165, 250, 255)
BLUE_SOFT = (25, 41, 66, 255)
PILL_BG = (244, 245, 248, 255)
PILL_FG = (14, 15, 19, 255)


def fnt(bold: bool, size: int) -> ImageFont.FreeTypeFont:
    return ImageFont.truetype(str(INTER_BOLD if bold else INTER_REG), size=size)


def base_canvas(title: str, subtitle: str, badge: str) -> tuple[Image.Image, ImageDraw.ImageDraw]:
    img = Image.new("RGBA", (960, 540), BG)
    d = ImageDraw.Draw(img)
    d.rounded_rectangle((16, 16, 944, 524), radius=24, fill=BG, outline=BORDER, width=2)
    d.text((48, 40), title, font=fnt(True, 29), fill=TEXT)
    d.text((48, 79), subtitle, font=fnt(False, 17), fill=TEXT_2)
    # Badge pill top right
    bf = fnt(True, 14)
    bw = d.textbbox((0, 0), badge, font=bf)[2] + 28
    d.rounded_rectangle((912 - bw, 46, 912, 78), radius=16, fill=CARD_HIGH, outline=BORDER, width=1)
    d.text((912 - bw + 14, 53), badge, font=bf, fill=TEXT)
    d.line((48, 114, 912, 114), fill=BORDER, width=1)
    return img, d


def draw_card(d: ImageDraw.ImageDraw, box, fill=CARD, radius=18):
    d.rounded_rectangle(box, radius=radius, fill=fill, outline=BORDER, width=1)


def draw_row(d: ImageDraw.ImageDraw, x1: int, x2: int, y: int, left: str, right: str, right_color=TEXT, sub: str | None = None, divider=True):
    d.text((x1, y), left, font=fnt(True, 16), fill=TEXT)
    if sub:
        d.text((x1, y + 22), sub, font=fnt(False, 13), fill=TEXT_2)
    rf = fnt(True, 16)
    rw = d.textbbox((0, 0), right, font=rf)[2]
    d.text((x2 - rw, y + (8 if sub else 0)), right, font=rf, fill=right_color)
    if divider:
        line_y = y + (48 if sub else 32)
        d.line((x1, line_y, x2, line_y), fill=BORDER, width=1)


def save_webp(img: Image.Image, name: str):
    out = PREVIEW_OUT / f"{name}.webp"
    img.convert("RGB").save(out, format="WEBP", quality=82, method=6)
    print(f"preview {out.name}: {out.stat().st_size} bytes")


def gen_elastic_icon_art():
    size = 128
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    # Minimalist 3 layered rounded bars representing flexible vaults (monochrome for host mask tint)
    white = (255, 255, 255, 255)
    d.rounded_rectangle((18, 22, 110, 46), radius=10, fill=white)
    d.rounded_rectangle((18, 54, 86, 78), radius=10, fill=white)
    d.rounded_rectangle((18, 86, 100, 110), radius=10, fill=white)
    d.rounded_rectangle((94, 54, 110, 78), radius=8, outline=white, width=4)
    out = ART_OUT / "elastic-income-jars.webp"
    img.save(out, format="WEBP", lossless=True)
    print(f"art {out.name}: {out.stat().st_size} bytes")


def gen_split_bill():
    img, d = base_canvas("Chia tiền & Quỹ nhóm", "Quét bill OCR, chia phí ship & tạo mã VietQR tức thì", "OCR + VietQR")
    # Left card: itemized bill
    draw_card(d, (48, 138, 570, 496))
    d.text((72, 160), "Hóa đơn Lẩu Manwa · 4 người", font=fnt(True, 18), fill=TEXT)
    d.rounded_rectangle((438, 156, 546, 186), radius=15, fill=PILL_BG)
    d.text((456, 162), "Quét bill", font=fnt(True, 13), fill=PILL_FG)
    draw_row(d, 72, 546, 212, "Set lẩu bò Mỹ", "480.000 đ", TEXT, "An, Bình, Chi, Dũng")
    draw_row(d, 72, 546, 276, "Nước uống (4 ly)", "140.000 đ", TEXT, "Chia đều từng người")
    draw_row(d, 72, 546, 340, "Phí ship & VAT 8%", "72.000 đ", AMBER, "Chia theo tỷ lệ món")
    draw_row(d, 72, 546, 412, "Tổng cộng hóa đơn", "692.000 đ", GREEN, None, divider=False)
    # Right card: VietQR transfer
    draw_card(d, (596, 138, 912, 496))
    d.text((624, 160), "Thanh toán VietQR", font=fnt(True, 18), fill=TEXT)
    draw_card(d, (654, 200, 854, 376), fill=(248, 249, 251, 255), radius=14)
    # Stylised QR matrix pattern
    for r in range(7):
        for c in range(7):
            if (r * 3 + c * 5 + (r == c)) % 2 == 0 or (r < 2 and c < 2) or (r < 2 and c > 4) or (r > 4 and c < 2):
                x0 = 678 + c * 22
                y0 = 214 + r * 22
                d.rectangle((x0, y0, x0 + 16, y0 + 16), fill=(18, 20, 26, 255))
    d.text((646, 398), "Bình → An", font=fnt(False, 15), fill=TEXT_2)
    d.text((734, 394), "173.000 đ", font=fnt(True, 22), fill=GREEN)
    d.rounded_rectangle((624, 438, 884, 474), radius=18, fill=PILL_BG)
    d.text((690, 446), "Ghi phần của tôi", font=fnt(True, 15), fill=PILL_FG)
    save_webp(img, "split-bill-group")


def gen_vn_tax():
    img, d = base_canvas("Tính lương Gross–Net & Thuế", "Quy đổi TNCN, gom thẻ khấu trừ & nhắc lịch nộp thuế", "v1.1.0")
    # 3-tab pill
    draw_card(d, (48, 136, 510, 178), fill=CARD_HIGH, radius=21)
    d.rounded_rectangle((53, 141, 198, 173), radius=16, fill=PILL_BG)
    d.text((100, 148), "Lương", font=fnt(True, 14), fill=PILL_FG)
    d.text((246, 148), "Khấu trừ", font=fnt(True, 14), fill=TEXT_2)
    d.text((394, 148), "Lịch thuế", font=fnt(True, 14), fill=TEXT_2)
    # Hero Net
    draw_card(d, (48, 198, 510, 496))
    d.text((74, 220), "Lương thực nhận (Net)", font=fnt(False, 15), fill=TEXT_2)
    d.text((74, 246), "21.465.000 đ", font=fnt(True, 34), fill=GREEN)
    draw_row(d, 74, 484, 312, "Lương Gross", "25.000.000 đ")
    draw_row(d, 74, 484, 358, "Bảo hiểm (10,5%)", "-2.625.000 đ", TEXT_2)
    draw_row(d, 74, 484, 404, "Thuế TNCN tạm tính", "-910.000 đ", RED)
    draw_row(d, 74, 484, 450, "Thẻ khấu trừ đã gom", "3.450.000 đ", BLUE, divider=False)
    # Right side: deadlines
    draw_card(d, (536, 136, 912, 496))
    d.text((562, 160), "Lịch nộp & quyết toán thuế", font=fnt(True, 18), fill=TEXT)
    draw_row(d, 562, 886, 210, "Kê khai thuế Quý 1", "30/04", AMBER, "Còn 118 ngày · Thêm Lịch")
    draw_row(d, 562, 886, 278, "Quyết toán TNCN", "30/04", RED, "Tự quyết toán cá nhân")
    draw_row(d, 562, 886, 346, "Kê khai thuế Quý 2", "31/07", TEXT_2, "Hạn nộp tờ khai & tạm nộp")
    draw_row(d, 562, 886, 414, "Kê khai thuế Quý 3", "31/10", TEXT_2, "Xuất CSV bảng kê chi phí", divider=False)
    save_webp(img, "vn-salary-tax-calc")


def gen_elastic_vaults():
    img, d = base_canvas("Quỹ Linh Hoạt", "Tự co giãn tỷ lệ trích quỹ theo biến động thu nhập 90 ngày", "Mới")
    draw_card(d, (48, 138, 912, 266))
    d.text((76, 160), "Thu nhập trung bình 90 ngày", font=fnt(False, 14), fill=TEXT_2)
    d.text((76, 184), "24.500.000 đ", font=fnt(True, 32), fill=TEXT)
    d.rounded_rectangle((740, 164, 882, 198), radius=17, fill=GREEN_SOFT)
    d.text((764, 172), "Tháng dư", font=fnt(True, 15), fill=GREEN)
    # Segmented ratio bar
    bx = 76
    total_w = 806
    for pct, col in [(40, TEXT), (28, GREEN), (10, AMBER), (22, BLUE)]:
        seg_w = int(total_w * pct / 100) - 4
        d.rounded_rectangle((bx, 238, bx + seg_w, 250), radius=6, fill=col)
        bx += seg_w + 4
    # Vault list
    draw_card(d, (48, 290, 912, 496))
    draw_row(d, 76, 884, 312, "Thiết yếu", "40% · 9.800.000 đ", TEXT, "Tự giảm 15% khi thu nhập cao")
    draw_row(d, 76, 884, 374, "Dự phòng khẩn cấp", "28% · 6.860.000 đ", GREEN, "Tự tăng ưu tiên trích lập")
    draw_row(d, 76, 884, 436, "Đầu tư & Mục tiêu", "22% · 5.390.000 đ", BLUE, "1 chạm gửi trích quỹ vào Inbox", divider=False)
    save_webp(img, "elastic-income-jars")


def gen_impulse():
    img, d = base_canvas("Chặn mua sắm cảm tính", "Quy đổi giá món đồ ra giờ làm việc & đặt đồng hồ chờ 24h", "Tiện ích")
    draw_card(d, (48, 138, 490, 496))
    d.text((76, 168), "Tai nghe chống ồn mới", font=fnt(True, 20), fill=TEXT)
    d.text((76, 202), "6.400.000 đ", font=fnt(True, 34), fill=RED)
    d.text((76, 258), "Tương đương", font=fnt(False, 15), fill=TEXT_2)
    d.text((76, 282), "42,6 giờ làm việc", font=fnt(True, 28), fill=AMBER)
    d.rounded_rectangle((76, 356, 462, 404), radius=24, fill=PILL_BG)
    d.text((168, 370), "Giữ lại suy nghĩ 48h", font=fnt(True, 16), fill=PILL_FG)
    d.rounded_rectangle((76, 422, 462, 468), radius=23, fill=CARD_HIGH, outline=BORDER)
    d.text((196, 436), "Bỏ qua & giữ tiền", font=fnt(True, 15), fill=GREEN)

    draw_card(d, (518, 138, 912, 496))
    d.text((544, 164), "Đang trong thời gian chờ", font=fnt(True, 18), fill=TEXT)
    draw_row(d, 544, 886, 220, "Bàn phím cơ", "18h còn lại", AMBER, "2.150.000 đ · 14,3h làm")
    draw_row(d, 544, 886, 294, "Áo khoác gió", "Đã bỏ qua", GREEN, "Tiết kiệm 890.000 đ")
    draw_row(d, 544, 886, 368, "Ốp lưng điện thoại", "Đã bỏ qua", GREEN, "Tiết kiệm 350.000 đ", divider=False)
    save_webp(img, "impulse-buy-blocker")


def gen_vehicle():
    img, d = base_canvas("Xăng xe & Tiền điện EVN", "Tính mức tiêu hao nhiên liệu theo ODO & điện 6 bậc + VAT", "Hằng ngày")
    draw_card(d, (48, 138, 468, 496))
    d.text((74, 162), "Xăng & ODO xe", font=fnt(True, 18), fill=TEXT)
    d.text((74, 200), "2,18 L / 100 km", font=fnt(True, 30), fill=GREEN)
    draw_row(d, 74, 442, 266, "ODO hiện tại", "18.420 km")
    draw_row(d, 74, 442, 322, "Chu kỳ thay nhớt", "Còn 580 km", AMBER)
    draw_row(d, 74, 442, 378, "Lần đổ gần nhất", "85.000 đ · 3,9L", TEXT, divider=False)
    draw_card(d, (492, 138, 912, 496))
    d.text((518, 162), "Điện sinh hoạt 6 bậc", font=fnt(True, 18), fill=TEXT)
    d.text((518, 200), "612.400 đ", font=fnt(True, 30), fill=RED)
    draw_row(d, 518, 886, 266, "Điện năng tiêu thụ", "268 kWh")
    draw_row(d, 518, 886, 322, "Thuế VAT (8%)", "45.360 đ", TEXT_2)
    draw_row(d, 518, 886, 378, "So với tháng trước", "-6,2%", GREEN, divider=False)
    save_webp(img, "vehicle-utility-tracker")


def gen_fire():
    img, d = base_canvas("Lãi kép & Tự do Tài chính", "Mô phỏng tăng trưởng tài sản & ước tính mốc FIRE", "Kế hoạch")
    draw_card(d, (48, 138, 912, 496))
    d.text((76, 162), "Mốc tự do tài chính dự kiến", font=fnt(False, 14), fill=TEXT_2)
    d.text((76, 186), "14 năm 6 tháng · 4,8 tỷ đ", font=fnt(True, 30), fill=GREEN)
    # Curve bars
    vals = [12, 18, 26, 38, 52, 70, 92, 118, 150, 188, 224]
    bx = 96
    for i, h in enumerate(vals):
        y1 = 448 - h
        col = GREEN if i >= 8 else BLUE
        d.rounded_rectangle((bx, y1, bx + 48, 448), radius=8, fill=col)
        bx += 68
    d.line((76, 448, 884, 448), fill=BORDER, width=2)
    d.text((96, 460), "Năm 1", font=fnt(False, 12), fill=TEXT_3)
    d.text((436, 460), "Năm 7", font=fnt(False, 12), fill=TEXT_3)
    d.text((770, 460), "Năm 15", font=fnt(False, 12), fill=GREEN)
    save_webp(img, "compound-fire-planner")


def gen_loan():
    img, d = base_canvas("So sánh vay & Trả góp", "Bóc tách lãi thực gói trả góp 0% & lộ trình tất toán sớm", "Kế hoạch")
    draw_card(d, (48, 138, 470, 496))
    d.text((74, 162), "Gói trả góp 0% + phí", font=fnt(True, 18), fill=TEXT)
    d.text((74, 200), "Lãi thực 13,8% / năm", font=fnt(True, 26), fill=AMBER)
    draw_row(d, 74, 444, 266, "Gốc mua máy", "24.000.000 đ")
    draw_row(d, 74, 444, 322, "Phí chuyển đổi", "1.680.000 đ", RED)
    draw_row(d, 74, 444, 378, "Trả hàng tháng", "2.140.000 đ", TEXT, divider=False)
    draw_card(d, (494, 138, 912, 496))
    d.text((520, 162), "Lộ trình trả nợ sớm", font=fnt(True, 18), fill=TEXT)
    d.text((520, 200), "Tiết kiệm 14,2 tr đ", font=fnt(True, 26), fill=GREEN)
    draw_row(d, 520, 886, 266, "Trả thêm / tháng", "1.500.000 đ")
    draw_row(d, 520, 886, 322, "Rút ngắn thời gian", "8 tháng", GREEN)
    draw_row(d, 520, 886, 378, "Nguồn dữ liệu", "Đồng bộ sổ nợ", BLUE, divider=False)
    save_webp(img, "loan-installment-lab")


def gen_health():
    img, d = base_canvas("Sức khỏe Tài chính", "Chấm điểm thang 100 & tổng kết 4 trụ cột hàng tháng", "Kế hoạch")
    draw_card(d, (48, 138, 390, 496))
    d.ellipse((118, 186, 320, 388), outline=BORDER, width=18)
    d.arc((118, 186, 320, 388), start=-90, end=212, fill=GREEN, width=18)
    d.text((186, 252), "84", font=fnt(True, 52), fill=TEXT)
    d.text((188, 314), "/ 100 điểm", font=fnt(False, 14), fill=TEXT_2)
    d.text((168, 424), "Tình trạng: Tốt", font=fnt(True, 16), fill=GREEN)
    draw_card(d, (414, 138, 912, 496))
    d.text((442, 162), "4 trụ cột đánh giá", font=fnt(True, 18), fill=TEXT)
    draw_row(d, 442, 884, 214, "Tỷ lệ tiết kiệm", "26% · Rất tốt", GREEN, "Mục tiêu tối thiểu 20%")
    draw_row(d, 442, 884, 282, "Quỹ khẩn cấp", "4,2 tháng chi", GREEN, "Đang tiến gần mốc 6 tháng")
    draw_row(d, 442, 884, 350, "Tuân thủ ngân sách", "91%", BLUE, "Còn 1 nhóm sắp chạm trần")
    draw_row(d, 442, 884, 418, "Tỷ lệ trả nợ", "12% thu nhập", TEXT, "Mức an toàn", divider=False)
    save_webp(img, "financial-health-wrapped")


def gen_gold():
    img, d = base_canvas("Sổ Vàng & Tiết Kiệm", "Theo dõi lời/lỗ vàng SJC, 9999 & lãi sổ tiết kiệm", "Tài sản")
    draw_card(d, (48, 138, 912, 260))
    d.text((76, 160), "Tổng giá trị vàng & tiền gửi", font=fnt(False, 14), fill=TEXT_2)
    d.text((76, 186), "184.500.000 đ", font=fnt(True, 34), fill=TEXT)
    d.rounded_rectangle((724, 178, 882, 216), radius=19, fill=GREEN_SOFT)
    d.text((748, 188), "+12,4% lãi", font=fnt(True, 16), fill=GREEN)
    draw_card(d, (48, 282, 912, 496))
    draw_row(d, 76, 884, 304, "Nhẫn tròn trơn 9999 (5 chỉ)", "44.200.000 đ", GREEN, "Giá vốn 38.500.000 đ · +14,8%")
    draw_row(d, 76, 884, 368, "SJC miếng (1 lượng)", "86.000.000 đ", GREEN, "Giá vốn 78.200.000 đ · +9,9%")
    draw_row(d, 76, 884, 432, "Tiết kiệm 12 tháng (5,2%/năm)", "54.300.000 đ", BLUE, "Đáo hạn 15/09/2027", divider=False)
    save_webp(img, "gold-savings-vault")


def gen_crypto():
    img, d = base_canvas("Theo dõi giá Crypto", "Xem nhanh giá USD/VND & biến động 24h trực tuyến", "Trực tuyến")
    draw_card(d, (48, 138, 912, 496))
    draw_row(d, 76, 884, 170, "BTC · Bitcoin", "98.420 USD · +2,4%", GREEN, "Cập nhật qua host proxy an toàn")
    draw_row(d, 76, 884, 244, "ETH · Ethereum", "3.480 USD · +1,1%", GREEN, "Quy đổi tự động sang VND")
    draw_row(d, 76, 884, 318, "SOL · Solana", "194,5 USD · -1,8%", RED, "Lưu ghi chú cá nhân offline")
    draw_row(d, 76, 884, 392, "USDT · Tether", "25.410 đ · 0,0%", TEXT_2, "Không cần khóa API riêng", divider=False)
    save_webp(img, "crypto-price-tracker")


def gen_finamap():
    img, d = base_canvas("FinaMap", "Bản đồ chi tiêu Bump, hỏi điểm dừng tự động & Replay hành trình", "3 tab mới")
    # 3-tab floating pill
    draw_card(d, (48, 136, 480, 178), fill=CARD_HIGH, radius=21)
    d.rounded_rectangle((53, 141, 184, 173), radius=16, fill=PILL_BG)
    d.text((88, 148), "Bản đồ", font=fnt(True, 14), fill=PILL_FG)
    d.text((226, 148), "Địa điểm", font=fnt(True, 14), fill=TEXT_2)
    d.text((366, 148), "Khám phá", font=fnt(True, 14), fill=TEXT_2)
    # Stylized map panel with route trail + glowing pin
    draw_card(d, (48, 198, 560, 496), fill=(19, 25, 32, 255))
    for gy in range(230, 490, 48):
        d.line((64, gy, 544, gy), fill=(32, 40, 50, 255), width=1)
    for gx in range(90, 540, 64):
        d.line((gx, 212, gx, 482), fill=(32, 40, 50, 255), width=1)
    pts = [(110, 430), (195, 390), (265, 320), (360, 300), (455, 255)]
    d.line(pts, fill=(96, 165, 250, 255), width=6)
    for px, py in pts:
        d.ellipse((px - 7, py - 7, px + 7, py + 7), fill=BLUE)
    d.ellipse((440, 240, 470, 270), fill=GREEN_SOFT, outline=GREEN, width=3)
    d.ellipse((449, 249, 461, 261), fill=GREEN)
    # Replay bar at bottom of map
    draw_card(d, (74, 432, 534, 478), fill=CARD_HIGH, radius=14)
    d.text((98, 446), "Replay · 1x · Đang theo dõi camera", font=fnt(True, 13), fill=TEXT)
    # Bump review popup card right side
    draw_card(d, (584, 136, 912, 496))
    d.rounded_rectangle((610, 160, 740, 190), radius=15, fill=BLUE_SOFT)
    d.text((626, 167), "2 điểm mới", font=fnt(True, 13), fill=BLUE)
    d.text((610, 208), "Bạn vừa ở đây 34 phút", font=fnt(True, 18), fill=TEXT)
    d.text((610, 236), "Gợi ý địa điểm gần nhất:", font=fnt(False, 13), fill=TEXT_2)
    draw_row(d, 610, 886, 274, "Phúc Long Coffee", "25m", BLUE)
    draw_row(d, 610, 886, 322, "Highlands Landmark", "68m", TEXT_2)
    draw_row(d, 610, 886, 370, "WinMart+ 12B", "95m", TEXT_2, divider=False)
    d.rounded_rectangle((610, 428, 742, 468), radius=20, fill=CARD_HIGH, outline=BORDER)
    d.text((650, 439), "Bỏ qua", font=fnt(True, 14), fill=TEXT_2)
    d.rounded_rectangle((754, 428, 886, 468), radius=20, fill=PILL_BG)
    d.text((802, 439), "Lưu", font=fnt(True, 14), fill=PILL_FG)
    save_webp(img, "fina-map")


def gen_ginger_cat():
    img, d = base_canvas("Mèo GINGER", "Linh vật tương tác ngay cạnh lời chào trên Trang chủ", "Trang trí")
    draw_card(d, (48, 138, 912, 496))
    cat_path = BUDGET / "assets" / "images" / "ginger_lab_cat.png"
    if cat_path.exists():
        cat = Image.open(cat_path).convert("RGBA")
        cat.thumbnail((250, 250), Image.Resampling.LANCZOS)
        img.alpha_composite(cat, (128, 190))
    d.text((430, 210), "Chào buổi sáng!", font=fnt(True, 30), fill=TEXT)
    d.text((430, 256), "Mèo GINGER phản ứng khi bạn chạm,\nlưu giao dịch hoặc bật lễ hội.", font=fnt(False, 17), fill=TEXT_2)
    d.rounded_rectangle((430, 344, 690, 386), radius=21, fill=CARD_HIGH, outline=BORDER)
    d.text((458, 355), "Kết hợp tốt với Icon 3D", font=fnt(True, 14), fill=TEXT)
    save_webp(img, "decor-ginger-cat")


def main():
    gen_elastic_icon_art()
    gen_split_bill()
    gen_vn_tax()
    gen_elastic_vaults()
    gen_impulse()
    gen_vehicle()
    gen_fire()
    gen_loan()
    gen_health()
    gen_gold()
    gen_crypto()
    gen_finamap()
    gen_ginger_cat()


if __name__ == "__main__":
    main()
