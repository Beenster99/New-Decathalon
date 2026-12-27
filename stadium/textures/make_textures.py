#!/usr/bin/env python3
"""Makes every picture in this folder. Run it from anywhere: python3 stadium/textures/make_textures.py
Needs numpy, Pillow and the Inter fonts. The sponsors are invented, and so are their marks."""
import glob
import os
import numpy as np
from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
rng = np.random.default_rng(1984)


def noise(size, low, high):
    """Seamless noise holding only the wave counts from low to high, scaled to 0..1."""
    f = np.fft.fftfreq(size) * size
    radius = np.hypot(*np.meshgrid(f, f))
    band = np.exp(-((np.log(np.maximum(radius, 0.5)) - np.log(np.sqrt(low * high))) / np.log(high / low) * 2) ** 2)
    out = np.fft.ifft2(np.fft.fft2(rng.normal(size=(size, size))) * band).real
    out = (out - out.mean()) / out.std()
    return np.clip(out * 0.22 + 0.5, 0, 1)


def grass(size=1024, blades=26000):
    """Two metres of short grass from above: overlapping blades, seamless at the edges."""
    img = Image.new("L", (size, size), 60)
    draw = ImageDraw.Draw(img)
    x, y = rng.uniform(0, size, (2, blades))
    angle = rng.uniform(0, np.pi * 2, blades)
    length = rng.uniform(12, 30, blades)
    tone = np.sort(rng.normal(120, 42, blades) + np.linspace(-45, 45, blades))
    order = np.argsort(np.linspace(0, 1, blades) + rng.uniform(0, 0.4, blades))
    for i in order:
        dx, dy = np.cos(angle[i]) * length[i], np.sin(angle[i]) * length[i]
        for ox in (-size, 0, size) if not 40 < x[i] < size - 40 else (0,):
            for oy in (-size, 0, size) if not 40 < y[i] < size - 40 else (0,):
                draw.line((x[i] + ox, y[i] + oy, x[i] + ox + dx, y[i] + oy + dy), int(np.clip(tone[i], 25, 235)), 3)
    return np.asarray(img) / 255.0


def ground():
    size = 1024
    rubber = np.clip((noise(size, 60, 200) - 0.5) * 1.5 + 0.5, 0, 1) * 0.75 + noise(size, 150, 400) * 0.25
    sand = noise(size, 100, 480) * 0.6 + noise(size, 10, 60) * 0.4
    broad = noise(size, 2, 12) * 0.65 + noise(size, 12, 60) * 0.35
    out = np.stack([rubber, grass(size), sand, broad], -1)
    Image.fromarray((out * 255).astype(np.uint8), "RGBA").save(HERE + "/ground.png")


def font(weight, size):
    for path in glob.glob("/usr/share/fonts/**/*nter*", recursive=True):
        if path.lower().endswith((".ttf", ".ttc", ".otf")) and "Italic" not in path:
            try:
                f = ImageFont.truetype(path, size)
                names = [n.decode() if isinstance(n, bytes) else n for n in f.get_variation_names()] if hasattr(f, "get_variation_names") else []
                if weight in names:
                    f.set_variation_by_name(weight)
                    return f
            except OSError:
                pass
            if weight.replace(" ", "") in os.path.basename(path).replace("InterDisplay", "Inter"):
                return ImageFont.truetype(path, size)
    raise SystemExit("Inter %s is missing" % weight)


def boards():
    """Sixteen boards of 8 m by 1 m, one below the other."""
    w, h = 1024, 128
    wave = lambda d, c: [d.arc((x, y, x + 60, y + 40), 200, 340, c, 6) for y in (34, 54) for x in range(40, 180, 50)]
    dots = lambda d, c: [d.ellipse((50 + i * 34, 64 - r, 50 + i * 34 + 2 * r, 64 + r), c) for i, r in enumerate((8, 14, 20, 26))]
    steps = lambda d, c: [d.rectangle((50 + i * 30, 92 - i * 18, 76 + i * 30, 98), c) for i in range(4)]
    leaf = lambda d, c: (d.chord((40, 30, 180, 170), 215, 325, c), d.chord((40, -46, 180, 94), 35, 145, c), d.line((40, 62, 60, 62), c, 6))
    bolt = lambda d, c: d.polygon([(120, 18), (64, 72), (104, 72), (84, 112), (150, 54), (108, 54)], c)
    ring = lambda d, c: (d.ellipse((58, 22, 142, 106), outline=c, width=16), d.rectangle((92, 56, 180, 72), c))
    house = lambda d, c: (d.polygon([(50, 64), (105, 22), (160, 64)], c), d.rectangle((66, 64, 144, 104), c))
    sun = lambda d, c: (d.pieslice((56, 40, 156, 140), 180, 360, c), [d.line((106 + 58 * np.cos(a), 90 + 58 * np.sin(a), 106 + 76 * np.cos(a), 90 + 76 * np.sin(a)), c, 7) for a in np.linspace(np.pi, 2 * np.pi, 7)])
    ads = [
        ("HALVORSUND", "still water", "#0c4a6e", "#e8f6fb", wave), ("Tumbleroot", "tea for two halves", "#f3e6cf", "#8a3b12", leaf),
        ("BRACKENBY", "saws and spanners", "#e4572e", "#ffffff", steps), ("fizzwick", "pop!", "#ffd23f", "#4b1d6b", dots),
        ("Oomple Oats", "up before you are", "#fdf6e9", "#1f6f5c", sun), ("NIMBLEWIT", "radio", "#1f6f5c", "#ffe8a3", bolt),
        ("MARROWMERE", "ferries", "#f7f9fb", "#12355b", wave), ("Plinthwaite", "bricks since brunch", "#a63d2f", "#fbe9dc", house),
        ("ZANDERLOOP", "bicycles", "#14213d", "#ff9f5a", ring), ("Mossgather", "outdoor coats", "#33523b", "#dfeccb", leaf),
        ("Pipkin & Thrupp", "clockmakers", "#efe9f7", "#3b2a63", ring), ("GLIMMERDYKE", "lamps", "#12121c", "#ffe066", sun),
        ("Snoutley", "biscuits for good dogs", "#ffb4a2", "#5c1a33", dots), ("KETTLEWHIN", "kitchens", "#0f7173", "#f5fbef", house),
        ("Dabberlock", "sea vegetables", "#d7f2e3", "#0b5d4b", wave), ("WUTHERWICK", "wind power", "#2d6cdf", "#ffffff", bolt)]
    sheet = Image.new("RGB", (w, h * len(ads)))
    for i, (name, line, back, fore, mark) in enumerate(ads):
        ad = Image.new("RGB", (w, h), back)
        draw = ImageDraw.Draw(ad)
        mark(draw, fore)
        big = font("Black" if name.isupper() else "ExtraBold", 84)
        draw.text((250, 62), name, fore, font=big, anchor="lm")
        end = 250 + draw.textlength(name, font=big)
        small = font("Medium", 34)
        if end + 24 + draw.textlength(line, font=small) < w - 16:
            draw.text((end + 24, 74), line, fore, font=small, anchor="lm")
        sheet.paste(ad, (0, i * h))
    sheet.save(HERE + "/boards.png")


if __name__ == "__main__":
    ground()
    boards()
