#!/usr/bin/env python3
"""Credit + logo on chart PNGs (layout modeled on Platypus Economics charts; our own branding).

Usage:  ~/.venvs/unemp2026/bin/python code/brand_fig.py output/figures/NAME.png [more.png ...]
        ~/.venvs/unemp2026/bin/python code/brand_fig.py --all     (every PNG in output/figures)
        --out DIR        write branded copies there (default output/figures/branded)

Post charts (names in CREDITS): Stata draws title / subtitle / units / footnote line 1.
This adds footnote line 2 under line 1 ("Chart: Travis Tatman • Source: ... • Created: ...")
and the real teal logo (grey outline, original colors) bottom-right on the same band. No URL.
Older charts: logo bottom-right in existing whitespace if it fits with clear padding,
otherwise in a minimal padded white strip (no hairline). Originals are never touched.
"""
import sys, os, glob, datetime
from PIL import Image, ImageDraw, ImageFont, ImageOps

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
LOGO = os.path.join(ROOT, "assets", "tat-logo-card-942px.png")   # Travis's logo with its card background (hi-res of "tat logo 12.6.19 150px.png"), used as-is
OUT = os.path.join(ROOT, "output", "figures", "branded")
HANDLE = "Travis A. Tatman"
FONT = "/System/Library/Fonts/HelveticaNeue.ttc"   # same family as the charts (Lato/Inter not installed)
FONT_REGULAR = 0
GRAY2 = (128, 128, 128)                            # #808080 credit line
GRAY = (102, 102, 102)                             # #666666
# real sources per post chart (line 2 of the footnote)
CREDITS = {
    "tatman_01_prime-age-employment.png":    "BLS Current Population Survey",
    "tatman_02_unemployment-drop-causes.png": "BLS CPS; IPUMS-CPS; Census; CBO",
    "tatman_03_layoffs-vs-hiring.png":        "BLS CPS labor force flows",
    "tatman_04_full-time-work.png":           "IPUMS-CPS",
}

def mark():
    lg = Image.open(LOGO).convert("RGBA")       # keep original colors and outline
    return lg.crop(lg.getbbox())

def ink_mask(im):
    """255 where the pixel is visibly non-white."""
    return ImageOps.grayscale(im).point(lambda v: 255 if v < 235 else 0)

def bbox(mask, box):
    return mask.crop(box).getbbox()

def today():
    d = datetime.date.today()
    return f"{d:%b} {d.day}, {d.year}"

def logo_img(ink, h):
    return ink.resize((round(ink.width * h / ink.height), h), Image.LANCZOS)

def brand_post(im, ink, src):
    W, H = im.size
    u = W / 1456.0
    m = ink_mask(im)
    L, T, R, B = m.getbbox()                     # B = bottom of footnote line 1
    R = bbox(m, (0, round(H * 0.35), W, round(H * 0.80)))[2]   # plot area's right edge
    rm = W - R                                   # right margin = chart's own right edge
    y = B                                        # find top of footnote line 1 (first blank row above it)
    while y > 0 and bbox(m, (0, y - 1, W, y)) is not None:
        y -= 1
    l1_top = y
    l1 = bbox(m, (0, l1_top, W, B))
    x1, l1_right = l1[0], l1[2]
    f2 = ImageFont.truetype(FONT, round(20 * u), index=FONT_REGULAR)
    fu = ImageFont.truetype(FONT, round(16 * u), index=FONT_REGULAR)
    line2 = f"Chart: {HANDLE}  •  Source: {src}  •  Created: {today()}"
    gap = round(9 * u)
    l2_h = f2.getbbox("Ag")[3]
    l2_bottom = B + gap + l2_h
    pad = round(30 * u)
    lh = round((l2_bottom - l1_top) * 1.6)       # card logo spans the footnote band
    top = l2_bottom + round(10 * u) - lh         # card bottom just below the credit line
    height = top + lh + round(34 * u)            # clear space under the card
    c = Image.new("RGB", (W, height), (255, 255, 255))
    c.paste(im.crop((0, 0, W, B + 2)), (0, 0))
    d = ImageDraw.Draw(c)
    d.text((x1, B + gap), line2, font=f2, fill=GRAY2, anchor="la")
    l2_right = x1 + round(f2.getlength(line2))
    lg = logo_img(ink, lh)
    lx = W - rm - lg.width
    c.paste(lg, (lx, top), lg)
    above = bbox(m, (lx - pad, max(0, top - round(14 * u)), W, l1_top))
    if above is not None:
        print("  WARN logo crowds the plot/axis in", top)
    clear = lx - max(l1_right, l2_right)
    if clear < round(24 * u):
        print(f"  WARN footnote comes within {clear}px of the logo")
    return c

def brand_generic(im, ink):
    W, H = im.size
    u = W / 1456.0
    m = ink_mask(im)
    L, T, R, B = m.getbbox()
    rm = max(W - R, round(40 * u))
    pad = round(22 * u)
    lh = round(60 * u)
    lg = logo_img(ink, lh)
    gx = W - rm - lg.width
    top = H - pad - lh                            # existing bottom-right whitespace first
    if top > 0 and bbox(m, (gx - pad, top - pad, W, H)) is None:
        c = im.copy()
    else:                                         # minimal padded strip, no hairline
        c = Image.new("RGB", (W, B + pad + lh + pad), (255, 255, 255))
        c.paste(im.crop((0, 0, W, B + 1)), (0, 0))
        top = B + pad
    c.paste(lg, (gx, top), lg)
    return c

def brand(path, ink, out=None, url_bottom=False):
    im = Image.open(path).convert("RGB")
    name = os.path.basename(path)
    c = brand_post(im, ink, CREDITS[name]) if name in CREDITS else brand_generic(im, ink)
    od = out or OUT
    os.makedirs(od, exist_ok=True)
    dst = os.path.join(od, name)
    c.save(dst, optimize=True)
    return dst

if __name__ == "__main__":
    args = sys.argv[1:]
    out = None
    if "--out" in args:                       # optional: --out DIR (branded copies go there)
        i = args.index("--out"); out = args[i + 1]; del args[i:i + 2]
    url_bottom = "--url-bottom" in args
    args = [a for a in args if a != "--url-bottom"]
    if args == ["--all"]:
        args = sorted(glob.glob(os.path.join(ROOT, "output", "figures", "*.png")))
    ink = mark()
    for p in args:
        print("branded ->", brand(p, ink, out, url_bottom))
