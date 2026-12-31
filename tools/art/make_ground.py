#!/usr/bin/env python3
"""Paints the game's ground surfaces, leaves and grass from the photo scans in assets/scans.

Run from the project folder:  python3 tools/art/make_ground.py
Writes assets/ground/*.webp: NAME.webp (colour, alpha = height for blending) and NAME_n.webp
(normal, alpha = roughness), all 1024 px and tileable; assets/plants/*.webp: leaves with alpha.
Seeded: the same files every time (with the same Pillow and numpy).
"""
import math, os, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

N = 1024
SCANS, GROUND, PLANTS = "assets/scans", "assets/ground", "assets/plants"
rng = np.random.default_rng(2026)


def scan(name):
    return np.asarray(Image.open(f"{SCANS}/{name}.webp").convert("RGB")).astype(np.float32) / 255


def lum(a):
    return a @ np.array([0.3, 0.59, 0.11], np.float32)


def noise(cells, octaves=4):
    """Tileable value noise, 0..1."""
    out, amp, total = np.zeros((N, N), np.float32), 1.0, 0.0
    for o in range(octaves):
        c = cells * 2 ** o
        g = rng.random((c, c)).astype(np.float32)
        t = np.arange(N) * c / N
        i = t.astype(int)
        f = t - i
        f = f * f * (3 - 2 * f)
        a, b = g[i % c], g[(i + 1) % c]
        row = a * (1 - f[:, None]) + b * f[:, None]
        out += amp * (row[:, i % c] * (1 - f) + row[:, (i + 1) % c] * f)
        total += amp
        amp *= 0.5
    return out / total


def blur(a, r):
    """Gaussian, wrapping round at the edges."""
    f = np.fft.fftfreq(N)
    g = np.exp(-2 * (np.pi * r * f) ** 2)
    return np.fft.ifft2(np.fft.fft2(a) * g[:, None] * g[None, :]).real.astype(np.float32)


def normals(h, strength):
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * strength
    dy = (np.roll(h, 1, 0) - np.roll(h, -1, 0)) * strength
    n = np.stack([-dx, -dy, np.ones_like(h)], -1)
    return n / np.linalg.norm(n, axis=-1, keepdims=True) * 0.5 + 0.5


def mix_normals(a, b):
    n = (a - 0.5) * 2 + (b - 0.5) * 2 * np.array([1, 1, 0])
    return n / np.linalg.norm(n, axis=-1, keepdims=True) * 0.5 + 0.5


def save(name, color, height, normal, rough):
    h = np.clip((height - height.min()) / (np.ptp(height) + 1e-6), 0, 1)
    if np.ndim(rough) == 0:
        rough = np.full((N, N), rough, np.float32)
    for path, rgb, a in ((name, color, h), (name + "_n", normal, rough)):
        d = (np.clip(np.dstack([rgb, a]), 0, 1) * 255 + 0.5).astype(np.uint8)
        Image.fromarray(d, "RGBA").save(f"{GROUND}/{path}.webp", quality=88, exact=True, method=4)


def strokes(count, long, wide, colors, spread=math.pi, lean=0.0, base=None, base_h=None):
    """Thousands of blades (tapering strokes) over `base`; the later ones lie on top. -> colour, height."""
    img = Image.fromarray((np.clip(base, 0, 1) * 255).astype(np.uint8))
    hgt = Image.fromarray((np.clip(base_h, 0, 1) * 90).astype(np.uint8))
    d, e = ImageDraw.Draw(img), ImageDraw.Draw(hgt)
    colors = np.array(colors, np.float32)
    xs, ys = rng.random(count) * N, rng.random(count) * N
    for i in range(count):
        t = i / count
        a = lean + rng.uniform(-spread, spread)
        l = long * rng.uniform(0.5, 1.2)
        w = wide * rng.uniform(0.6, 1.3)
        c = colors[rng.integers(len(colors))] * rng.uniform(0.75, 1.1) * (0.45 + 0.62 * t)
        c = tuple(int(v) for v in np.clip(c * 255, 0, 255))
        g = int(90 + 165 * t)
        dx, dy = math.cos(a) * l, math.sin(a) * l
        bend = rng.uniform(-0.3, 0.3)
        mx, my = dx * 0.55 - dy * bend, dy * 0.55 + dx * bend
        nx, ny = -math.sin(a) * w, math.cos(a) * w
        for ox in (-N, 0, N):
            for oy in (-N, 0, N):
                x, y = xs[i] + ox, ys[i] + oy
                if not (-l < x < N + l and -l < y < N + l):
                    continue
                p = [(x - nx, y - ny), (x + mx - nx * .7, y + my - ny * .7), (x + dx, y + dy), (x + mx + nx * .7, y + my + ny * .7), (x + nx, y + ny)]
                d.polygon(p, fill=c)
                e.polygon(p, fill=g)
    return np.asarray(img).astype(np.float32) / 255, np.asarray(hgt).astype(np.float32) / 255


def tint(a, color, amount=1.0):
    l = lum(a)[..., None]
    return a * (1 - amount) + l / max(float(l.mean()), 1e-3) * np.array(color, np.float32) * amount


def ground():
    os.makedirs(GROUND, exist_ok=True)
    earth, earth_n = scan("forest_ground"), scan("forest_ground_n")
    eh = blur(lum(earth), 1.5)
    # meadow: blades over dark soil, drier in patches
    greens = [(.30, .40, .13), (.36, .45, .16), (.26, .36, .12), (.43, .47, .20), (.52, .50, .27)]
    c, h = strokes(42000, 30, 1.9, greens, base=tint(earth, (.13, .13, .07)), base_h=eh * .5)
    c *= (0.86 + 0.28 * noise(4))[..., None]
    save("meadow", c, h, normals(blur(h, .7), 1.5), 0.92)
    # the floor of a wood: soil, dead leaves, needles, moss
    leaf = [(.36, .24, .13), (.28, .19, .11), (.44, .30, .16), (.23, .17, .11), (.33, .29, .15)]
    c, h = strokes(15000, 20, 5.0, leaf, base=tint(earth, (.20, .15, .10)), base_h=eh * .6)
    moss = np.clip(noise(6) * 3.2 - 1.75, 0, 1)[..., None]
    c = c * (1 - moss * .65) + tint(c, (.17, .23, .08)) * moss * .65
    save("woods", c, h, mix_normals(normals(blur(h, .8), 1.4), earth_n), 0.95)
    # rock: the mossy scan, less green
    r, rn = scan("mossy_rock"), scan("mossy_rock_n")
    save("rock", tint(r, (.36, .35, .32), .62) * .95, lum(r), rn, 0.85)
    # sand: fine grain and ripples
    g = noise(256, 2)
    rip = np.sin((np.arange(N)[:, None] / N * 26 + noise(3) * 5) * 2 * np.pi) * .5 + .5
    base = np.array([.72, .62, .46], np.float32) * (0.80 + .22 * g + .10 * rip + .16 * noise(5) - .1)[..., None]
    save("sand", base, rip * .6 + g * .4, normals(blur(rip * .5 + g * .18, .8), 5.0), 0.9)
    # ploughed earth: furrows, clods
    f = np.sin((np.arange(N)[None, :] / N * 14 + noise(5, 3) * .35) * 2 * np.pi) * .5 + .5
    clod = noise(48, 4)
    h = f * .7 + clod * .5
    c = tint(scan("rock"), (.30, .21, .14)) * (.55 + .6 * h)[..., None]
    save("earth", c, h, mix_normals(normals(blur(h, 1.2), 9.0), scan("rock_n")), 0.95)
    # corn: ears seen from above, all leaning one way
    gold = [(.72, .56, .27), (.80, .65, .34), (.62, .47, .22), (.86, .73, .43)]
    c, h = strokes(36000, 34, 2.3, gold, .55, -1.2, tint(earth, (.24, .18, .09)), eh * .4)
    save("wheat", c, h, normals(blur(h, .7), 1.7), 0.9)
    # rape in flower: green below, yellow on top
    c, h = strokes(17000, 24, 2.4, [(.24, .36, .10), (.31, .42, .14)], base=tint(earth, (.12, .13, .06)), base_h=eh * .4)
    c, h2 = strokes(30000, 7, 3.4, [(.86, .74, .10), (.93, .82, .17), (.78, .68, .08)], base=c, base_h=h * .6)
    save("rape", c, h2, normals(blur(h2, .8), 1.6), 0.9)
    # paving: slabs of 1/8 of the tile, worn, with grit
    grit = noise(200, 3)
    t = np.arange(N) % (N // 8)
    edge = np.minimum(t, N // 8 - t)
    joint = np.clip(np.minimum(edge[None, :], edge[:, None]) / 3.0, 0, 1)
    slab = rng.random((8, 8)).astype(np.float32).repeat(N // 8, 0).repeat(N // 8, 1)
    v = (.40 + .05 * slab + .16 * (grit - .5) + .12 * (noise(5) - .5)) * (.45 + .55 * joint)
    save("paving", v[..., None] * np.array([1.0, .98, .94]), joint * .8 + grit * .2, normals(blur(joint * .6 + grit * .12, .7), 4.0), .82)
    # asphalt: tar and chippings, with cracks and oil
    chip = noise(256, 2)
    crack = np.clip(1 - np.abs(noise(5, 5) - .5) * 60, 0, 1) * np.clip(noise(3) * 4 - 2.1, 0, 1)
    v = .145 + .13 * (chip - .42) + .05 * (noise(6) - .5) - .09 * crack
    save("asphalt", v[..., None] * np.array([1.0, 1.0, 1.03]), chip, normals(chip * .5 - crack * .6, 3.0), .88)
    # plaster / concrete for the walls: faint stains and pores, neutral (the wall gives the colour)
    st = noise(4, 6)
    streak = blur(np.repeat(noise(64, 3)[:1], N, 0), 1.0)
    v = .5 + .16 * (st - .5) + .10 * (noise(180, 2) - .5) + .06 * (streak - .5)
    save("plaster", np.repeat(v[..., None], 3, 2), st, normals(noise(120, 4) * .5, 3.0), .9)
    # brick, 16 courses, neutral too: 1.0 = the colour of the wall
    rows, cols = 16, 6
    y = np.arange(N) * rows / N
    ri = y.astype(int)
    b = np.zeros((N, N), np.float32); m = np.zeros((N, N), np.float32)
    tone = rng.random((rows, cols)).astype(np.float32)
    for py in range(N):
        x = (np.arange(N) * cols / N + (0.5 if ri[py] % 2 else 0)) % cols
        fx, fy = x - x.astype(int), y[py] - ri[py]
        b[py] = tone[ri[py], x.astype(int)]
        m[py] = np.minimum(np.clip(np.minimum(fx, 1 - fx) * 170.7 / 3.2 - .7, 0, 1), np.clip(min(fy, 1 - fy) * 64 / 3.2 - .7, 0, 1))
    grit = noise(150, 3)
    v = (.40 + .20 * b + .18 * (grit - .5)) * m + (.62 + .1 * grit) * (1 - m)
    save("brick", np.repeat(v[..., None], 3, 2), m * .8 + grit * .2, normals(blur(m * .7 + grit * .15, .7), 5.0), .9)


    # little waves: a normal map for the water
    w = noise(9, 5)
    save("waves", np.repeat(w[..., None], 3, 2), w, normals(blur(w, 2.0), 26.0), 1.0)


    # billows for the clouds in the sky: soft lumps, one channel
    lump = 1 - np.abs(noise(5, 6) * 2 - 1)
    v = noise(4, 7) * .62 + lump * .38
    v = (v - v.min()) / np.ptp(v)
    Image.fromarray((v * 255).astype(np.uint8), "L").save(f"{GROUND}/clouds.png")


def scanned():
    """The photo scans in place of what ground() painted, brought to the same mean and spread:
    the shaders multiply by these and tell worn from new by their brightness."""
    def like(name, a, hue, contrast=1.15):
        was = np.asarray(Image.open(f"{GROUND}/{name}.webp").convert("RGB")).astype(np.float32) / 255
        low = lum(a)
        a = a * (1 - hue) + low[..., None] * hue        # hue 1 = grey: the vertex gives the colour
        flat = a - blur(low, 90)[..., None] + low.mean()  # no light and dark ends: it repeats less
        flat = (flat - flat.mean((0, 1))) / (lum(flat).std() + 1e-4)
        return np.clip(flat * lum(was).std() * contrast + was.mean((0, 1)), 0, 1)
    for name, src, hue, rough in (("asphalt", "tar", .9, .88), ("sand", "beach", .2, .93), ("woods", "litter", .1, .95),
                                  ("brick", "bricks", 1, .9), ("plaster", "render", 1, .9), ("paving", "slabs", .8, .84)):
        a = scan(src)
        save(name, like(name, a, hue) * (1.35 if name == "woods" else 1), lum(a), scan(src + "_n"), rough)
    # a field: the soil over the furrows that were painted
    old = np.asarray(Image.open(f"{GROUND}/earth.webp").convert("RGB")).astype(np.float32) / 255
    furrow = np.asarray(Image.open(f"{GROUND}/earth.webp"))[..., 3].astype(np.float32) / 255
    old_n = np.asarray(Image.open(f"{GROUND}/earth_n.webp").convert("RGB")).astype(np.float32) / 255
    soil = scan("soil")
    c = soil / lum(soil).mean() * lum(old).mean() * (.62 + .76 * blur(furrow, 6))[..., None]
    # a track: the same soil, trodden flat
    t = soil / lum(soil).mean() * lum(old).mean() * 1.15
    save("dirt", t - (blur(lum(t), 90) - lum(t).mean())[..., None], lum(soil), scan("soil_n"), .95)
    save("earth", c, furrow, mix_normals(old_n, scan("soil_n")), .95)


def leafy(name, size, draw):
    k = 2
    im = Image.new("RGBA", (size * k, size * k), (0, 0, 0, 0))
    draw(ImageDraw.Draw(im), size * k)
    a = np.asarray(im.resize((size, size), Image.LANCZOS)).astype(np.float32)
    # bleed the leaves' colour into the empty part, so the edges don't get a dark rim
    al = a[..., 3:] / 255
    rgb = a[..., :3]
    seen = al[..., 0] > .5
    mean = rgb[seen].mean(0)
    blurred = Image.fromarray((np.where(seen[..., None], rgb, mean)).astype(np.uint8)).filter(ImageFilter.GaussianBlur(9))
    rgb = np.where(seen[..., None], rgb, np.asarray(blurred))
    Image.fromarray(np.dstack([rgb, a[..., 3]]).astype(np.uint8), "RGBA").save(f"{PLANTS}/{name}.webp", quality=90, exact=True)


def leaf_shape(d, x, y, a, l, w, c):
    ux, uy = math.cos(a), math.sin(a)
    left, right = [], []
    for i in range(8):
        t = i / 7
        ww = w * math.sin(math.pi * t ** .75) * .5
        px, py = x + ux * l * t, y + uy * l * t
        left.append((px - uy * ww, py + ux * ww)); right.append((px + uy * ww, py - ux * ww))
    dark = tuple(int(v * .82) for v in c[:3]) + (255,)
    d.polygon(left + right[::-1], fill=c)
    d.polygon(left + [(x + ux * l * i / 7, y + uy * l * i / 7) for i in range(7, -1, -1)], fill=dark)
    d.line([(x, y), (x + ux * l, y + uy * l)], fill=tuple(int(v * 1.18) if v < 210 else 255 for v in c[:3]) + (255,), width=max(1, int(w * .07)))


def col(c, lo=.75, hi=1.2):
    k = rng.uniform(lo, hi)
    return tuple(int(min(v * k, 255)) for v in c) + (255,)


def plants():
    os.makedirs(PLANTS, exist_ok=True)

    def spray(tone, l, w, n):
        def draw(d, s):
            for i in range(9):   # twigs from the middle outwards
                a = i / 9 * 2 * math.pi + rng.uniform(-.3, .3)
                r = s * rng.uniform(.30, .44)
                d.line([(s / 2, s / 2), (s / 2 + math.cos(a) * r, s / 2 + math.sin(a) * r)], fill=(70, 52, 36, 255), width=int(s * .008))
            for i in range(n):
                t = i / n
                a = rng.uniform(0, 2 * math.pi)
                r = s * .43 * math.sqrt(rng.uniform(0, 1)) * (1 - .1 * t)
                lx = s / 2 + math.cos(a) * r; ly = s / 2 + math.sin(a) * r
                ll = l * s * rng.uniform(.7, 1.15)
                ang = a + rng.uniform(-1.1, 1.1)
                if math.hypot(lx + math.cos(ang) * ll - s / 2, ly + math.sin(ang) * ll - s / 2) > s * .49:
                    continue
                leaf_shape(d, lx, ly, ang, ll, ll * w, col(tone, .55 + .3 * t, .95 + .3 * t))
        return draw
    leafy("leaves_oak", 512, spray((92, 118, 48), .105, .55, 420))
    leafy("leaves_birch", 512, spray((122, 142, 62), .07, .62, 620))

    def fir(d, s):
        for b in range(15):   # branches seen from the side, hanging a little
            y0 = s * (.05 + .06 * b)
            for side in (-1, 1):
                long = s * (.12 + .33 * (b + 1) / 15) * rng.uniform(.85, 1.05)
                px, py = s / 2, y0
                for k in range(26):
                    t = k / 26
                    qx, qy = s / 2 + side * long * t, y0 + long * (.18 * t + .30 * t * t)
                    d.line([(px, py), (qx, qy)], fill=(66, 50, 36, 255), width=int(s * .005))
                    for e in (-1, 1):
                        for j in range(2):
                            a = math.atan2(.45, side) + e * rng.uniform(.5, 1.0)
                            l = s * .05 * (1.05 - .5 * t) * rng.uniform(.8, 1.2)
                            d.line([(qx, qy), (qx + math.cos(a) * l, qy + math.sin(a) * l)], fill=col((52, 80, 44), .65, 1.25), width=max(2, int(s * .0045)))
                    px, py = qx, qy
        d.line([(s / 2, 0), (s / 2, s)], fill=(62, 46, 34, 255), width=int(s * .012))
    leafy("fir", 512, fir)

    def tuft(tones, n, tall, head=None):
        def draw(d, s):
            for i in range(n):
                x = s * (.5 + rng.normal(0, .17))
                a = -math.pi / 2 + (x / s - .5) * 1.5 + rng.uniform(-.22, .22)
                l = s * tall * rng.uniform(.5, 1.0)
                w = s * .011 * rng.uniform(.7, 1.3)
                bend = rng.uniform(-.25, .25)
                p, q = [], []
                for k in range(9):
                    t = k / 8
                    aa = a + bend * t * t * 2
                    px, py = x + math.cos(aa) * l * t, s * .995 + math.sin(aa) * l * t
                    ww = w * (1 - t) ** .7
                    p.append((px - ww, py)); q.append((px + ww, py))
                d.polygon(p + q[::-1], fill=col(tones[rng.integers(len(tones))], .6, 1.25))
                if head is not None and rng.random() < head[1]:
                    hx, hy = p[-1]
                    r = s * .02 * rng.uniform(.8, 1.4)
                    d.ellipse([hx - r, hy - r, hx + r, hy + r], fill=col(head[0][rng.integers(len(head[0]))], .85, 1.1))
        return draw
    # one sheet for all trees: oak, birch / fir, bark
    sheet = Image.new("RGBA", (1024, 1024))
    for i, n in enumerate(("leaves_oak", "leaves_birch", "fir")):
        sheet.paste(Image.open(f"{PLANTS}/{n}.webp").convert("RGBA"), (i % 2 * 512, i // 2 * 512))
        os.remove(f"{PLANTS}/{n}.webp")
    bark = Image.open(f"{SCANS}/bark.webp").convert("RGB").resize((512, 512), Image.LANCZOS)
    sheet.paste(bark.convert("RGBA"), (512, 512))
    sheet.save(f"{PLANTS}/trees.webp", quality=92, exact=True)

    green = [(98, 122, 50), (118, 138, 62), (84, 108, 42), (142, 148, 80)]
    leafy("grass", 256, tuft(green, 75, .9))
    leafy("flowers", 256, tuft(green, 60, .85, ([(232, 226, 214), (226, 186, 60), (150, 110, 190), (200, 70, 60)], .3)))
    leafy("corn", 256, tuft([(196, 158, 82), (212, 176, 100), (176, 138, 66)], 80, .98, ([(214, 178, 100)], .5)))
    leafy("reeds", 256, tuft([(120, 128, 66), (150, 148, 90)], 40, .98, ([(96, 64, 40)], .35)))


def strip():
    """Grass, flowers, corn, reeds side by side: one material for all that Greenery plants."""
    out = Image.new("RGBA", (1024, 256))
    for i, n in enumerate(("grass", "flowers", "corn", "reeds")):
        out.paste(Image.open(f"{PLANTS}/{n}.webp").convert("RGBA").resize((256, 256), Image.LANCZOS), (i * 256, 0))
        os.remove(f"{PLANTS}/{n}.webp")
    out.save(f"{PLANTS}/tufts.webp", quality=92, exact=True)


if __name__ == "__main__":
    ground()
    plants()
    strip()
    scanned()
