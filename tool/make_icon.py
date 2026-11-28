"""Draws the AgentForge launcher icon (full + adaptive foreground) with Pillow.

Motif: an indigo hexagon (the forge / a tool) enclosing an agent graph —
three orbit nodes wired to an emerald core node, with an amber spark.
Run from the project root:  python tool/make_icon.py
"""
import math
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

S = 1024  # working resolution; downsampled with LANCZOS for clean edges
BG = (11, 15, 25, 255)        # #0B0F19
SURFACE = (19, 26, 42, 255)   # #131A2A
INDIGO = (99, 102, 241, 255)  # #6366F1
INDIGO_LIGHT = (165, 167, 255, 255)
EMERALD = (16, 185, 129, 255)  # #10B981
AMBER = (245, 158, 11, 255)    # #F59E0B


def hexagon(cx, cy, r, rot=-90):
    return [
        (cx + r * math.cos(math.radians(rot + 60 * i)),
         cy + r * math.sin(math.radians(rot + 60 * i)))
        for i in range(6)
    ]


def draw_mark(img, scale):
    """Draws the mark centred on img; scale = mark radius / canvas size."""
    w = img.size[0]
    cx = cy = w / 2
    r = w * scale

    glow = Image.new("RGBA", img.size, (0, 0, 0, 0))
    ImageDraw.Draw(glow).polygon(hexagon(cx, cy, r * 1.02), fill=(99, 102, 241, 120))
    img.alpha_composite(glow.filter(ImageFilter.GaussianBlur(w * 0.04)))

    d = ImageDraw.Draw(img)
    d.polygon(hexagon(cx, cy, r), fill=SURFACE, outline=INDIGO, width=int(w * 0.035))

    # Agent graph: three orbit nodes around a core.
    orbit = r * 0.52
    nodes = [(cx + orbit * math.cos(math.radians(a)), cy + orbit * math.sin(math.radians(a)))
             for a in (-90, 30, 150)]
    lw = int(w * 0.022)
    for i, (x, y) in enumerate(nodes):
        d.line([(cx, cy), (x, y)], fill=INDIGO_LIGHT, width=lw)
        nx, ny = nodes[(i + 1) % 3]
        d.line([(x, y), (nx, ny)], fill=(99, 102, 241, 200), width=int(lw * 0.7))
    nr = r * 0.12
    for x, y in nodes:
        d.ellipse([x - nr, y - nr, x + nr, y + nr], fill=INDIGO, outline=INDIGO_LIGHT, width=int(w * 0.012))
    cr = r * 0.17
    d.ellipse([cx - cr, cy - cr, cx + cr, cy + cr], fill=EMERALD, outline=(209, 250, 229, 255), width=int(w * 0.014))

    # Amber spark (the "forge" moment) near the top-right orbit edge.
    sx, sy, sr = cx + r * 0.58, cy - r * 0.62, r * 0.13
    spark = [(sx, sy - sr), (sx + sr * 0.28, sy - sr * 0.28), (sx + sr, sy), (sx + sr * 0.28, sy + sr * 0.28),
             (sx, sy + sr), (sx - sr * 0.28, sy + sr * 0.28), (sx - sr, sy), (sx - sr * 0.28, sy - sr * 0.28)]
    d.polygon(spark, fill=AMBER)


def main():
    out = Path("assets/icon")
    out.mkdir(parents=True, exist_ok=True)

    full = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    mask = Image.new("L", (S, S), 0)
    ImageDraw.Draw(mask).rounded_rectangle([0, 0, S - 1, S - 1], radius=int(S * 0.22), fill=255)
    bg = Image.new("RGBA", (S, S), BG)
    full.paste(bg, (0, 0), mask)
    draw_mark(full, 0.36)
    full.resize((512, 512), Image.LANCZOS).save(out / "icon.png")

    # Adaptive foreground: keep the mark inside the 66% safe zone.
    fg = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    draw_mark(fg, 0.25)
    fg.resize((432, 432), Image.LANCZOS).save(out / "icon_foreground.png")
    print("wrote", out / "icon.png", out / "icon_foreground.png")


if __name__ == "__main__":
    main()
