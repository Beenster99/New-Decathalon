#!/usr/bin/env python3
"""Paints the flat stadium's layers into stadium/textures/. Every layer repeats sideways every W pixels.
Needs: pip install skia-python pillow numpy, and libegl1. Takes about ten seconds.
Heights are counted on one tall sheet, where the foot of the stands is at BASE. Each layer is saved as a strip of that sheet, and
places.json says where the strip begins and where the game itself draws flags, lamps and the big screens."""
import json, math, os, random
import numpy as np, skia
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "../textures/")
FONT = os.path.join(HERE, "../../ui/fonts/")
W, H, BASE = 3840, 1080, 742
SCREENS = [430, 2640]        # the middle of each big screen, clear of the gap
ADS = [("HALVORSUND", "boats that mostly float", "#0c4a6e", "#e8f6fb"), ("Tumbleroot", "tea for afterwards", "#f3e6cf", "#8a3b12"),
       ("BRACKENBY", "umbrellas. You'll see", "#e4572e", "#ffffff"), ("fizzwick", "now with more bubble", "#ffd23f", "#4b1d6b"),
       ("Oomple Oats", "slow food for fast people", "#fdf6e9", "#1f6f5c"), ("ZANDERLOOP", "shoelaces since Tuesday", "#14213d", "#ff9f5a"),
       ("KETTLEWHIN", "kettles and hinges", "#0f7173", "#f5fbef"), ("Snoutley", "a perfectly good sausage", "#ffb4a2", "#5c1a33")]
# The game shows each block between two stairs (x = 320, 960 and so on) in its own pose, so nothing may lie across a stair.
SIGNS = [(130, "HELLO MUM"), (780, "TEN? IN TWO DAYS?"), (1120, "GO ON THEN"), (1430, "RUN FASTER"), (1920, "I CAME FOR THE PIES"),
         (2400, "SIT DOWN, BRIAN"), (3050, "MY LEGS HURT TOO"), (3360, "IS THIS THE QUEUE?")]
INK = "#1d2433"
SKINS = ["#f1c7a3", "#d99a6c", "#a86b43", "#6f4329", "#4a2c1d", "#e8b08a"]
SHIRTS = ["#f4efe2", "#28344a", "#3e6a8f", "#b23a48", "#e6ad3c", "#5b8a5a", "#ef7a4d", "#7c5a92", "#1f8a8c", "#c9d4d6", "#f3c9b5"]
SUPPORT = ["#ef7a4d", "#1f8a8c", "#f2c14e", "#f7f3e8", "#c8414f"]      # sun hats
def col(h, a=1.0):
    c = skia.Color4f(int(h[1:3], 16) / 255, int(h[3:5], 16) / 255, int(h[5:7], 16) / 255, a)
    return c


def mix(a, b, t):
    p = [round(int(a[i:i + 2], 16) * (1 - t) + int(b[i:i + 2], 16) * t) for i in (1, 3, 5)]
    return "#%02x%02x%02x" % tuple(p)


class Layer:
    def __init__(self, seed, w=W, h=H):
        self.s = skia.Surface(w, h)
        self.c = self.s.getCanvas()
        self.c.clear(skia.ColorTRANSPARENT)
        self.r = random.Random(seed)
        self.w = w

    def fill(self, path, colour, a=1.0, wobble=0.0):
        p = skia.Paint(AntiAlias=True, Color4f=col(colour, a))
        if wobble:
            p.setPathEffect(skia.DiscretePathEffect.Make(14, wobble, self.r.randrange(1 << 20)))
        self.wrap(path, p)

    def line(self, path, width=3.0, colour=INK, a=1.0, wobble=0.9):
        p = skia.Paint(AntiAlias=True, Color4f=col(colour, a), Style=skia.Paint.kStroke_Style, StrokeWidth=width, StrokeCap=skia.Paint.kRound_Cap, StrokeJoin=skia.Paint.kRound_Join)
        if wobble:
            p.setPathEffect(skia.DiscretePathEffect.Make(11, wobble, self.r.randrange(1 << 20)))
        self.wrap(path, p)

    def both(self, path, colour, width=3.0, wobble=0.9):
        self.fill(path, colour)
        self.line(path, width, wobble=wobble)

    def wrap(self, path, paint):
        """Anything over one edge comes back in at the other, so that the layer repeats."""
        b = path.getBounds()
        for dx in ([0] + ([self.w] if b.left() < 8 else []) + ([-self.w] if b.right() > self.w - 8 else [])):
            self.c.save(); self.c.translate(dx, 0); self.c.drawPath(path, paint); self.c.restore()

    def text(self, words, x, y, f, colour):
        """Written round x."""
        self.c.drawString(words, x - f.measureText(words) / 2, y, f, skia.Paint(AntiAlias=True, Color4f=col(colour)))


def poly(*pts, closed=True):
    p = skia.Path(); p.moveTo(*pts[0])
    for q in pts[1:]: p.lineTo(*q)
    if closed: p.close()
    return p


def smooth(pts, closed=False):
    p = skia.Path(); p.moveTo(*pts[0])
    for i in range(1, len(pts) - 1):
        m = ((pts[i][0] + pts[i + 1][0]) / 2, (pts[i][1] + pts[i + 1][1]) / 2)
        p.quadTo(*pts[i], *m)
    p.lineTo(*pts[-1])
    if closed: p.close()
    return p


def oval(x, y, rx, ry):
    return skia.Path().addOval(skia.Rect.MakeLTRB(x - rx, y - ry, x + rx, y + ry))


def periodic(x, seeds, base=1):
    return sum(a * math.sin(2 * math.pi * k * base * x / W + ph) for k, a, ph in seeds)


def clouds(seed=1):
    l = Layer(seed)
    for i in range(13):
        x, y, n = l.r.uniform(0, W), l.r.uniform(135, 350), l.r.randint(4, 7)
        size = l.r.uniform(.6, 1.35)
        puffs = [((k - n / 2) * 52 * size + x, y - math.sin((k + .5) / n * math.pi) * 34 * size - l.r.uniform(0, 14), l.r.uniform(36, 56) * size) for k in range(n)]
        body = skia.Path()
        for px, py, pr in puffs: body = skia.Op(body, oval(px, py, pr * 1.15, pr * .8), skia.kUnion_PathOp)
        body = skia.Op(body, skia.Path().addRect(skia.Rect.MakeLTRB(x - 900, y - 400, x + 900, y + 12 * size)), skia.kIntersect_PathOp)
        l.fill(body, "#c3d9e2")
        lit = skia.Path(body); lit.offset(-7 * size, -11 * size)
        l.fill(skia.Op(body, lit, skia.kIntersect_PathOp), "#fffaf0")
        l.line(body, 2.4, mix("#c3d9e2", INK, .3), wobble=.55)
    return l


def stars(seed=11):
    l = Layer(seed)
    for i in range(300):
        x, y = l.r.uniform(0, W), l.r.uniform(0, 420)
        l.fill(oval(x, y, *[l.r.uniform(0.9, 2.8)] * 2), "#f4efd8", l.r.uniform(.4, 1))
    return l


def hills(seed=2):
    """The town on its hills, and apart from it the windows that light up after dark."""
    l = Layer(seed); r = l.r
    windows = Layer(seed)
    for depth, (y, amp, c) in enumerate([(395, 40, "#9dbdb4"), (440, 46, "#7ca681"), (505, 34, "#5f9160")]):
        waves = [(k, amp / k ** .8 * r.uniform(.5, 1), r.uniform(0, 6.28)) for k in (1, 2, 3, 5, 8)]
        f = lambda x, waves=waves, y=y: y - periodic(x, waves)
        pts = [(x, f(x)) for x in range(-40, W + 41, 24)]
        land = smooth([(-40, 900)] + pts + [(W + 40, 900)], True)
        l.fill(land, c)
        l.line(smooth(pts), 2.6, mix(c, INK, .55))
        for i in range(26):   # hatching follows the slope
            x = r.uniform(0, W); yy = f(x) + r.uniform(20, 110)
            for k in range(4): l.line(poly((x + k * 13, yy + k * 3), (x + k * 13 - 16, yy + 24 + k * 3), closed=False), 2, mix(c, INK, .3), .5)
        things = []
        for i in range([0, 62, 40][depth]):
            x = r.uniform(0, W); things.append((f(x) + r.uniform(6, 120), x, "house"))
        for i in range([22, 40, 60][depth]):
            x = r.uniform(0, W); things.append((f(x) + r.uniform(0, 110), x, "tree"))
        for yy, x, kind in sorted(things):
            s = [.5, .8, 1.15][depth] * r.uniform(.85, 1.15)
            if kind == "tree":
                g = mix(mix("#3f7a4b", "#7a9b45", r.random()), c, .35 if depth < 2 else .1)
                l.line(poly((x, yy + 8 * s), (x, yy - 14 * s), closed=False), 4 * s, "#5a4032")
                blob = skia.Path()
                for k in range(5): blob = skia.Op(blob, oval(x + r.uniform(-13, 13) * s, yy - r.uniform(18, 40) * s, 14 * s, 13 * s), skia.kUnion_PathOp)
                l.both(blob, g, 2.0)
            else:
                w, h = r.uniform(30, 50) * s, r.uniform(24, 40) * s
                wall = r.choice(["#f6ead2", "#f0d2b0", "#e9e4da", "#e8b99a", "#d5e0dc"]); roof = r.choice(["#c8553d", "#b5473a", "#d7734f"])
                l.both(poly((x, yy), (x + w, yy), (x + w, yy - h), (x, yy - h)), wall, 2.0)
                l.fill(poly((x + w * .72, yy), (x + w, yy), (x + w, yy - h), (x + w * .72, yy - h)), INK, .13)
                l.both(poly((x - 4 * s, yy - h), (x + w + 4 * s, yy - h), (x + w * .8, yy - h - 15 * s), (x + w * .2, yy - h - 15 * s)), roof, 2.0)
                for k in range(2):
                    pane = skia.Path().addRect(skia.Rect.MakeXYWH(x + w * (.18 + .4 * k), yy - h * .7, 7 * s, 10 * s))
                    l.fill(pane, "#37465c")
                    if r.random() < .7: windows.fill(pane, "#ffd98a")
    return l, windows


def person(l, x, y, s, pose, shade, r):
    """Waist up. pose 0 sits, 1 claps, 2 has both arms in the air."""
    skin, shirt = r.choice(SKINS), r.choice(SHIRTS)
    hair = r.choice(["#2a1d18", "#4d3222", "#8a5a30", "#1a1718", "#c79a55", "#b8b2a8"])
    skin, shirt, hair = (mix(c, "#26304a", shade) for c in (skin, shirt, hair))
    ink = mix(INK, "#26304a", shade)
    up = {0: 0, 1: 5, 2: 13}[pose] * s
    y -= up
    lean = r.uniform(-2.5, 2.5) * s
    body = smooth([(x - 14 * s, y + 34 * s + up), (x - 15 * s, y + 6 * s), (x - 11 * s, y - 2 * s), (x, y - 5 * s), (x + 11 * s, y - 2 * s), (x + 15 * s, y + 6 * s), (x + 14 * s, y + 34 * s + up)], True)
    if pose == 2:
        for d in (-1, 1):
            a = r.uniform(.8, 1.25)
            hand = (x + d * 19 * s, y - 32 * s * a)
            arm = poly((x + d * 11 * s, y + 3 * s), (x + d * 19 * s, y - 14 * s), hand, closed=False)
            l.line(arm, 8.5 * s, ink, wobble=0); l.line(arm, 5.4 * s, skin, wobble=0)
    l.both(body, shirt, 1.9 * s, .5)
    if r.random() < .22: l.fill(poly((x - 14 * s, y + 12 * s), (x + 14 * s, y + 12 * s), (x + 14 * s, y + 18 * s), (x - 14 * s, y + 18 * s)), mix(r.choice(SHIRTS), "#26304a", shade), .9)
    if pose == 1:
        for d in (-1, 1):
            arm = poly((x + d * 13 * s, y + 6 * s), (x + d * 14 * s, y + 17 * s), (x + d * 1.5 * s, y + 9 * s), closed=False)
            l.line(arm, 7.5 * s, ink, wobble=0); l.line(arm, 4.6 * s, skin, wobble=0)
    hx, hy = x + lean, y - 14 * s
    l.both(oval(hx, hy, 8.6 * s, 10 * s), skin, 1.9 * s, .4)
    kind = r.random()
    top = skia.Op(oval(hx, hy - 1.5 * s, 9.6 * s, 11 * s), skia.Path().addRect(skia.Rect.MakeLTRB(hx - 20 * s, hy - 20 * s, hx + 20 * s, hy - 3.5 * s)), skia.kIntersect_PathOp)
    if kind < .72: l.both(top, hair, 1.6 * s, .4)
    elif kind < .88:
        l.both(top, mix(r.choice(SUPPORT), "#26304a", shade), 1.6 * s, .3)
        l.line(poly((hx - 2 * s, hy - 4 * s), (hx + 13 * s, hy - 3 * s), closed=False), 3 * s, ink)
    if s > .8:
        for d in (-1, 1): l.fill(oval(hx + d * 3.1 * s, hy + .5 * s, 1.1 * s, 1.4 * s), ink)
        mouth = skia.Path(); mouth.addArc(skia.Rect.MakeLTRB(hx - 3.5 * s, hy + .5 * s, hx + 3.5 * s, hy + 6.5 * s), 20, 140)
        l.line(mouth, 1.3 * s, ink, wobble=0) if pose < 2 else l.fill(oval(hx, hy + 5 * s, 2.6 * s, 2.8 * s), "#7a2530")


def gap(x):
    """1 where the stand dips low and the town shows, 0 where it stands tall."""
    d = abs((x - 1500 + W / 2) % W - W / 2)
    t = min(max((760 - d) / 420, 0), 1)
    return t * t * (3 - 2 * t)


def front(x):
    """The roof's front edge."""
    return 226 + 30 * math.cos(2 * math.pi * x / W * 2) + 236 * gap(x)


def back(x):
    return front(x) + 8 + 14 * min(1, max(0, (.93 - gap(x)) / .3)) ** .5 + 78 * (1 - gap(x))


def roof(seed=3):
    l = Layer(seed)
    xs = [x for x in range(1500 - W, 1500, 20) if gap(x) < .93]        # one long roof, over the edge of the strip
    l.fill(smooth([(x, front(x)) for x in xs] + [(x, back(x)) for x in reversed(xs)], True), "#d9d3c4")
    for x in range(xs[0] // 160 * 160, xs[-1], 160):
        if gap(x) > .6 or gap(x + 74) > .8: continue
        rib = skia.Path(); rib.moveTo(x, back(x) + 90 * (1 - gap(x))); rib.quadTo(x + 4, back(x) - 34, x + 74, front(x + 74) + 4)
        l.line(rib, 13, INK); l.line(rib, 8, "#f7f4ea", wobble=.5)
        l.line(poly((x + 150, front(x + 150) + 20), (x + 90, back(x + 90) - 8), closed=False), 2, INK, .25)
    ends = lambda x: min(1, min(x - xs[0], xs[-1] - x) / 60 + .15)     # the hem runs out to a tip
    hem = smooth([(x, front(x) - 7 - 15 * ends(x)) for x in xs] + [(x, front(x) - 7 + 15 * ends(x)) for x in reversed(xs)], True)
    l.both(hem, "#ef7a4d", 3.4)
    l.line(smooth([(x, front(x) - 10) for x in xs]), 2.5, "#ffd9b8", .8)
    for x, y in lamps():
        l.both(poly((x - 38, y - 8), (x + 38, y - 8), (x + 32, y + 16), (x - 32, y + 16)), "#39455a", 2.6)
        for k in range(5): l.fill(oval(x - 24 + k * 12, y + 5, 4.6, 5.4), "#c9d3da")
    return l


def lamps():
    return [(x, round(front(x) + 16)) for x in range(80, W, 320) if gap(x) < .5]


def tops(x):
    """The last row of seats."""
    return 318 + 30 * math.cos(2 * math.pi * x / W * 2) + 232 * gap(x)


def crowd(pose, shift=0, seed=4):
    """pose 0 sits, 1 claps, 2 is on its feet. The same people in every pose; shift picks who joins in."""
    l = Layer(seed)
    edge = [(x, tops(x)) for x in range(-20, W + 21, 20)]
    l.fill(smooth([(-20, BASE)] + edge + [(W + 20, BASE)], True), "#3a4660")
    l.line(smooth(edge), 9, INK); l.line(smooth(edge), 4.5, "#f3eee0")
    rows = 7
    for n in range(rows):
        t = n / (rows - 1)
        y = 380 + 262 * t ** 1.08
        s = .72 + .55 * t
        free = [x for x in range(-20, W + 21, 20) if tops(x) < y - 26 * s]
        for a in free:
            l.fill(skia.Path().addRect(skia.Rect.MakeLTRB(a, y + 14 * s, a + 21, y + 60 * s)), mix("#3a4660", "#8b8f95", t * .55))
        wide = W / round(W / (34 * s))
        for k in range(round(W / wide)):
            r = random.Random(seed * 1000003 + n * 7919 + k)   # the same people in every pose
            x = (k + .5 + (n % 2) * .5) * wide + r.uniform(-4, 4)
            if tops(x) > y - 30 * s: continue
            along = (x % 640)
            if abs(along - 320) < 24 * s:
                continue
            if r.random() < .08:
                l.both(poly((x - 12 * s, y + 24 * s), (x + 12 * s, y + 24 * s), (x + 11 * s, y + 2 * s), (x - 11 * s, y + 2 * s)), mix("#1f8a8c", "#26304a", .55 * (1 - t)), 1.8)
                continue
            joins = (r.random() + shift * .37) % 1.0
            own = pose if joins < (.72 if pose == 2 else .8) else max(0, pose - 1)
            person(l, x, y, s, own, .50 * (1 - t) ** 1.3, r)
        for a in range(320, W, 640):   # stairs
            if tops(a) > y - 20 * s: continue
            l.both(poly((a - 20 * s, y + 30 * s), (a + 20 * s, y + 30 * s), (a + 20 * s, y + 14 * s), (a - 20 * s, y + 14 * s)), mix("#d9d0ba", "#26304a", .45 * (1 - t)), 1.8)
    for i, (x, words) in enumerate(SIGNS):
        y = 560 + 22 * (i * 5 % 3) - (8 if pose and (i + shift) % 2 else 0)
        l.line(poly((x, y), (x + 3, y + 70), closed=False), 7, INK); l.line(poly((x, y), (x + 3, y + 70), closed=False), 3.5, "#b98d5c")
        f = font(30); half = f.measureText(words) / 2 + 12
        l.both(poly((x - half, y - 22), (x + half, y - 25), (x + half + 2, y + 17), (x - half + 2, y + 20)), "#fbf3dd", 2.6)
        l.text(words, x, y + 9, f, INK)
    return l


def font(size, weight="800-italic"):
    return skia.Font(skia.Typeface.MakeFromFile(FACES[weight]), size)


def boards(seed=5):
    l = Layer(seed)
    y0, wide = BASE - 66, W / len(ADS)
    for i, (name, words, ground, fore) in enumerate(ADS):
        x = i * wide
        l.both(poly((x + 3, y0), (x + wide - 3, y0), (x + wide - 3, BASE), (x + 3, BASE)), ground, 3.2)
        big, small = font(52), font(24, "600-normal")
        a, b = big.measureText(name), small.measureText(words)
        left = x + (wide - a - 18 - b) / 2
        l.text(name, left + a / 2, y0 + 51, big, fore)
        l.text(words, left + a + 18 + b / 2, y0 + 47, small, fore)
    l.fill(poly((0, y0 - 12), (W, y0 - 12), (W, y0), (0, y0)), "#f3eee0")
    for y in (y0 - 12, y0): l.line(poly((0, y), (W, y), closed=False), 2.8)
    return l


# Small sheets for the ground, which repeat both ways ---------------------------------------------------------------

def sheet(name, seed, count, stroke, w=1024, h=512):
    l = Layer(seed, w, h); r = l.r
    for i in range(count):
        x, y = r.uniform(0, w), r.uniform(0, h)
        path, width, colour, a = stroke(r, x, y)
        for dy in (-h, 0, h):
            p = skia.Path(path); p.offset(0, dy); l.line(p, width, colour, a, .5)
    save(l, name, 0, h)


def ground():
    def brush(r, x, y):
        return poly((x, y), (x + r.uniform(20, 130), y + r.uniform(-1, 1)), closed=False), r.uniform(1.5, 4), r.choice(["#ffffff", "#0d2238"]), .09
    def tuft(r, x, y):
        return poly((x, y), (x + r.uniform(-4, 4), y - r.uniform(5, 13)), closed=False), 2.2, r.choice(["#4a8340", "#a5d078", "#3c6f38"]), .55
    def grain(r, x, y):
        return poly((x, y), (x + r.uniform(1, 6), y + r.uniform(-1, 1)), closed=False), r.uniform(1.6, 3), r.choice(["#b48f55", "#fff2cc", "#8f6d3d"]), .5
    sheet("brush", 6, 330, brush); sheet("tufts", 7, 420, tuft); sheet("grains", 8, 700, grain, 512, 256)
    l = Layer(9, 2048, 512)
    for i in range(12):
        x, y, wide, high = l.r.uniform(0, 2048), l.r.uniform(30, 480), l.r.uniform(60, 190), l.r.uniform(7, 15)
        l.fill(oval(x, y, wide, high), "#c4dfec", .45, 2)
        l.line(poly((x - wide * .5, y - 2), (x + wide * .2, y - 2), closed=False), 2.5, "#ffffff", .7)
    save(l, "puddles", 0, 512)
    n = np.random.default_rng(9).normal(0, 1, (256, 256))
    grey = np.where(n > 0, 255, 0).astype(np.uint8)
    paper = np.dstack([grey, grey, grey, np.clip(np.abs(n) * 3.4, 0, 14).astype(np.uint8)])
    Image.fromarray(np.kron(paper, np.ones((2, 2, 1), np.uint8))).save(OUT + "paper.png")


def save(layer, name, top, bottom):
    a = layer.s.toarray(colorType=skia.kRGBA_8888_ColorType)[top:bottom]
    a = a.astype(np.float32); alpha = np.maximum(a[:, :, 3:], 1)
    a[:, :, :3] = np.minimum(a[:, :, :3] * 255 / alpha, 255)      # from premultiplied to plain
    Image.fromarray(a.round().astype(np.uint8)).save(OUT + name + ".png")
    PLACES["strips"][name] = [top, bottom - top]


FACES = {}
PLACES = {"width": W, "base": BASE, "strips": {}}

if __name__ == "__main__":
    import tempfile
    from fontTools.ttLib import TTFont
    for weight in ("800-italic", "600-normal"):
        f = TTFont(FONT + "barlow-condensed-latin-%s.woff2" % weight); f.flavor = None
        FACES[weight] = os.path.join(tempfile.gettempdir(), weight + ".ttf"); f.save(FACES[weight])
    os.makedirs(OUT, exist_ok=True)
    save(clouds(), "clouds", 0, 400)
    save(stars(), "stars", 0, 420)
    town, windows = hills()
    save(town, "hills", 330, 880); save(windows, "windows", 330, 880)
    for name, pose, shift in [("sitting", 0, 0), ("clapping", 1, 0), ("cheering_a", 2, 0), ("cheering_b", 2, 1)]:
        save(crowd(pose, shift), name, 260, BASE)
    save(roof(), "roof", 160, 640)
    save(boards(), "boards", BASE - 80, BASE + 2)
    ground()
    PLACES["lamps"] = lamps()
    PLACES["screens"] = [[x, 356 + round(30 * math.cos(2 * math.pi * x / W * 2))] for x in SCREENS]
    # Flag poles along the roof, and flags held up in the crowd: the foot of each pole.
    PLACES["roof_flags"] = [[x, round(front(x) - 18)] for x in range(0, W, 160) if gap(x) < .75]
    r = random.Random(21)
    flags = PLACES["crowd_flags"] = []
    for x in sorted(range(20, W - 110), key=lambda x: r.random()):     # whole, clear of signs, screens and each other
        foot = min(645, max(r.choice([500, 500, 590]), round(tops(x) + 110)))
        if (len(flags) < 16 and gap(x) < .9 and all(abs(x - f[0]) > 112 for f in flags) and all(not s - 270 < x < s + 175 for s in SCREENS)
                and (foot < 530 or all(not s - 215 < x < s + 105 for s, words in SIGNS))):
            flags.append([x, foot])
    json.dump(PLACES, open(OUT + "places.json", "w"))
