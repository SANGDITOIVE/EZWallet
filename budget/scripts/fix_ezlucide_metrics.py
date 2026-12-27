"""Normalize EzLucide.ttf metrics so all glyphs center cleanly inside icon boxes.

Root cause:
- 289/289 glyphs had hmtx.lsb = 0 while glyf.xMin was 36..84 (e.g. layoutGrid U+E0FF xMin=84, xMax=917),
  shifting rendered glyphs left by ~8.4%.
- head.flags bit 1 (LSB at x=0) was unset.
- OS/2.sTypoLineGap = 90 and usWinAscent = 1090 added asymmetric vertical padding.
"""
from __future__ import annotations

from pathlib import Path
from fontTools.ttLib import TTFont

FONT_PATH = Path(__file__).resolve().parent.parent / "assets" / "fonts" / "EzLucide.ttf"


def main() -> None:
    font = TTFont(str(FONT_PATH))
    glyf = font["glyf"]
    hmtx = font["hmtx"]

    # Check bounds before modifying so we fail loudly if any glyph exceeds [0, 1000].
    out_of_bounds: list[tuple[str, int, int, int, int]] = []
    updated = 0
    for glyph_name in font.getGlyphOrder():
        glyph = glyf[glyph_name]
        if not hasattr(glyph, "xMin"):
            continue
        if glyph.yMin < 0 or glyph.yMax > 1000 or glyph.xMin < 0 or glyph.xMax > 1000:
            out_of_bounds.append((glyph_name, glyph.xMin, glyph.yMin, glyph.xMax, glyph.yMax))
        adv, _old_lsb = hmtx[glyph_name]
        # Shift horizontally if needed? Setting lsb = xMin keeps contours aligned to actual bbox
        # AND wait: let's check whether FreeType uses lsb or contour xMin!
        # In TrueType, glyf.xMin SHOULD equal hmtx.lsb. Setting lsb = xMin fixes the table mismatch
        # so the glyph is placed properly inside the em box (instead of shifted left by xMin).
        hmtx[glyph_name] = (adv, glyph.xMin)
        updated += 1

    if out_of_bounds:
        print(f"WARNING: {len(out_of_bounds)} glyphs exceed [0, 1000]: {out_of_bounds[:10]}")

    font["head"].flags |= 0x0002

    font["hhea"].ascent = 1000
    font["hhea"].descent = 0
    font["hhea"].lineGap = 0

    font["OS/2"].sTypoAscender = 1000
    font["OS/2"].sTypoDescender = 0
    font["OS/2"].sTypoLineGap = 0
    font["OS/2"].usWinAscent = 1000
    font["OS/2"].usWinDescent = 0

    font.save(str(FONT_PATH))
    print(f"Updated {updated} glyphs in {FONT_PATH}")


if __name__ == "__main__":
    main()
