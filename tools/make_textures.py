"""Génère toutes les matières du jeu (raccordables). Usage : python3 tools/make_textures.py
Dépendances : numpy, scipy, pillow. *_a : couleur + rugosité (alpha), *_n : normales."""
import os
import sys
from concurrent.futures import ProcessPoolExecutor

import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy.ndimage import gaussian_filter
from scipy.spatial import cKDTree

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "../assets/textures/")
N = 1024


def noise(seed, beta=2.0, lo=1, hi=400, sx=1.0, sy=1.0):
    """Bruit fractal raccordable, normalisé 0..1."""
    rng = np.random.default_rng(seed)
    f = np.fft.fft2(rng.standard_normal((N, N)))
    fy = np.fft.fftfreq(N)[:, None] * N * sy
    fx = np.fft.fftfreq(N)[None, :] * N * sx
    r = np.sqrt(fx**2 + fy**2)
    amp = np.where((r >= lo) & (r <= hi), 1 / np.maximum(r, 1) ** (beta / 2 + 0.5), 0)
    x = np.fft.ifft2(f * amp).real
    a, b = np.percentile(x, [0.5, 99.5])
    return np.clip((x - a) / (b - a), 0, 1)


def cells(seed, count):
    """Voronoï raccordable : distance au bord et numéro de cellule."""
    rng = np.random.default_rng(seed)
    pts = rng.random((count, 2)) * N
    y, x = np.mgrid[0:N, 0:N]
    d, i = cKDTree(pts, boxsize=N).query(np.c_[x.ravel(), y.ravel()], k=2)
    return (d[:, 1] - d[:, 0]).reshape(N, N), i[:, 0].reshape(N, N), d[:, 0].reshape(N, N)


def mix(a, b, k):
    k = np.asarray(k)[..., None]
    return np.asarray(a, float) * (1 - k) + np.asarray(b, float) * k


def step(a, b, x):
    k = np.clip((x - a) / (b - a), 0, 1)
    return k * k * (3 - 2 * k)


def save(name, color, height, rough, strength):
    ao = np.clip(1 + (height - gaussian_filter(height, 10, mode="wrap")) * 2.2, 0.45, 1.15)
    rgb = np.clip(color * ao[..., None], 0, 1)
    rgba = np.dstack([rgb, np.clip(rough, 0.03, 1)])
    Image.fromarray((rgba * 255).astype(np.uint8), "RGBA").save(OUT + name + "_a.png")
    dx = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) * strength
    dy = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) * strength
    n = np.dstack([-dx, dy, np.ones_like(dx)])
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    Image.fromarray(((n * 0.5 + 0.5) * 255).astype(np.uint8), "RGB").save(OUT + name + "_n.png")


def rock():
    ridge = 1 - np.abs(noise(1, 2.2) * 2 - 1)
    edge, _, _ = cells(3, 60)
    warp = noise(4, 2.4)
    crack = step(0, 9, edge + warp * 10 - 3)
    h = 0.5 * noise(5, 2.4) + 0.3 * ridge + 0.2 * noise(6, 1.0, 20)
    h = h * (0.75 + 0.25 * crack)
    c = mix([0.25, 0.24, 0.23], [0.52, 0.49, 0.45], step(0.2, 0.8, h))
    c = mix(c, [0.42, 0.33, 0.24], step(0.55, 0.85, noise(7, 2.6)) * 0.5)
    c = mix(c, [0.3, 0.35, 0.17], step(0.62, 0.8, noise(8, 2.0, 3)) * 0.6)
    save("rock", c, h, 0.75 + 0.2 * noise(9, 1), 26)


def ground():
    fibre = np.zeros((N, N))
    img = Image.new("L", (N, N), 0)
    d = ImageDraw.Draw(img)
    rng = np.random.default_rng(2)
    for _ in range(16000):
        x, y = rng.random(2) * N
        a, l = rng.random() * 6.28, rng.uniform(8, 26)
        v = int(rng.uniform(60, 255))
        for ox in (-N, 0, N):
            for oy in (-N, 0, N):
                if -40 < x + ox < N + 40 and -40 < y + oy < N + 40:
                    d.line([x + ox, y + oy, x + ox + np.cos(a) * l, y + oy + np.sin(a) * l], fill=v, width=2)
    fibre = np.asarray(img) / 255.0
    base = noise(11, 2.0)
    h = 0.45 * base + 0.4 * fibre + 0.15 * noise(12, 0.8, 30)
    c = mix([0.10, 0.13, 0.04], [0.27, 0.33, 0.10], fibre)
    c = mix(c, [0.24, 0.17, 0.10], step(0.6, 0.8, noise(13, 2.2, 2)) * 0.75)
    c = mix(c, [0.38, 0.36, 0.14], step(0.6, 0.9, noise(14, 1.6, 4)) * 0.3)
    save("ground", c, h, 0.9 - 0.1 * fibre, 14)


def sand():
    y, x = np.mgrid[0:N, 0:N] / N
    ripple = np.sin((y * 22 + noise(21, 2.8) * 2.2) * 2 * np.pi) * 0.5 + 0.5
    grain = noise(22, 0.0, 150, 512)
    h = ripple * 0.35 + 0.4 * noise(23, 2.4) + grain * 0.12
    c = mix([0.55, 0.43, 0.29], [0.78, 0.66, 0.47], 0.5 * h + 0.5 * grain)
    save("sand", c, h, 0.85 + grain * 0.1, 9)


def bark():
    plates = 1 - np.abs(noise(31, 1.8, 3, 300, 1.0, 4.5) * 2 - 1)
    fine = noise(32, 1.2, 10, 500, 1, 3)
    h = step(0.25, 0.95, 1 - plates) * 0.75 + fine * 0.25
    c = mix([0.09, 0.06, 0.045], [0.36, 0.27, 0.2], h)
    c = mix(c, [0.22, 0.26, 0.13], step(0.65, 0.85, noise(33, 2)) * 0.5)
    save("bark", c, h, np.full((N, N), 0.92), 20)


def stone():
    """Appareil de pierres taillées, 4 rangs."""
    y, x = np.mgrid[0:N, 0:N].astype(float)
    wx, wy = (noise(41, 2.4) - 0.5) * 14, (noise(42, 2.4) - 0.5) * 14
    rows = 4
    v = (y + wy) / N * rows
    r = np.floor(v).astype(int) % rows
    cols = np.array([3, 2, 3, 2])[r]
    u = (x + wx) / N * cols + np.array([0.0, 0.5, 0.35, 0.2])[r]
    c_id = np.floor(u).astype(int) % cols + r * 7
    du = np.minimum(u % 1, 1 - u % 1) * N / cols
    dv = np.minimum(v % 1, 1 - v % 1) * N / rows
    dist = 1 / np.sqrt(np.sqrt(1 / np.maximum(du, 0.5) ** 4 + 1 / np.maximum(dv, 0.5) ** 4))
    face = step(5, 24, dist)
    rng = np.random.default_rng(4)
    tone = rng.random(40)[c_id]
    pit = noise(43, 1.4, 6)
    h = face * (0.6 + tone * 0.12) + pit * 0.28 * face + 0.1 * noise(44, 0.6, 60)
    c = mix([0.36, 0.34, 0.32], [0.56, 0.52, 0.46], np.clip(tone * 0.7 + pit * 0.4, 0, 1))
    c = mix([0.17, 0.15, 0.13], c, face)
    c = mix(c, [0.2, 0.25, 0.1], step(0.6, 0.85, noise(45, 2.0, 2) + (1 - face) * 0.18) * 0.65)
    save("stone", c, h, 0.8 + 0.15 * pit, 18)


def roof():
    y, x = np.mgrid[0:N, 0:N] / N
    rows, cols = 8, 8
    v = y * rows
    r = np.floor(v).astype(int)
    u = x * cols + (r % 2) * 0.5
    fu, fv = u % 1 - 0.5, v % 1
    c_id = (np.floor(u).astype(int) % cols) + r * 11
    tone = np.random.default_rng(5).random(200)[c_id]
    edge = fv - (0.72 + 0.26 * np.sqrt(np.clip(1 - (fu * 2) ** 2, 0, 1)))
    inside = step(0.02, -0.02, edge)
    h = inside * (0.3 + 0.55 * fv) * (1 - 0.5 * np.abs(fu * 2) ** 6) + 0.12 * noise(51, 1.4, 8) + tone * 0.06
    c = mix([0.30, 0.12, 0.08], [0.56, 0.25, 0.15], np.clip(tone * 0.8 + noise(52, 1.5) * 0.4 - 0.1, 0, 1))
    c = mix([0.09, 0.05, 0.04], c, inside * 0.85 + 0.15)
    c = mix(c, [0.25, 0.27, 0.13], step(0.62, 0.9, noise(53, 2, 2)) * 0.6)
    save("roof", c, h, np.full((N, N), 0.82), 16)


def wood():
    y, x = np.mgrid[0:N, 0:N] / N
    planks = 4
    p = np.floor(x * planks).astype(int)
    fx = np.minimum(x * planks % 1, 1 - x * planks % 1)
    grain = noise(61, 1.6, 2, 500, 0.7, 14)
    ring = np.sin((x * 60 + noise(62, 2.4, 1, 40, 1, 4) * 9 + p * 2.3) * 2 * np.pi) * 0.5 + 0.5
    gap = step(0.012, 0.045, fx)
    tone = np.array([0.1, 0.5, 0.3, 0.75])[p]
    h = gap * (0.65 + tone * 0.1) + grain * 0.22 + ring * 0.05
    c = mix([0.20, 0.12, 0.07], [0.47, 0.32, 0.19], np.clip(grain * 0.6 + ring * 0.2 + tone * 0.35 - 0.1, 0, 1))
    c = mix([0.05, 0.03, 0.02], c, gap)
    save("wood", c, h, 0.7 + grain * 0.2, 12)


def plaster():
    h = 0.6 * noise(71, 2) + 0.4 * noise(72, 1, 20)
    edge, _, _ = cells(74, 9)
    crack = step(0, 5, edge + noise(75, 2) * 14 - 4)
    c = mix([0.62, 0.54, 0.42], [0.82, 0.76, 0.64], h)
    c = mix(c, [0.4, 0.33, 0.24], step(0.6, 0.95, noise(73, 2.4)) * 0.6)
    c = mix(c * 0.7, c, crack)
    save("plaster", c, h * (0.85 + 0.15 * crack), np.full((N, N), 0.92), 9)


def cloth():
    y, x = np.mgrid[0:N, 0:N] / N
    a = np.sin(x * 2 * np.pi * 96)
    b = np.sin(y * 2 * np.pi * 96)
    weave = np.where((np.floor(x * 96) + np.floor(y * 96)) % 2 == 0, np.abs(a), np.abs(b))
    h = weave * 0.35 + noise(81, 1.8, 2) * 0.65
    c = np.repeat((0.72 + 0.28 * h)[..., None], 3, 2)
    save("cloth", c, h, np.full((N, N), 0.85), 7)


def water():
    h = 0.6 * noise(91, 2.4, 3, 90) + 0.4 * (1 - np.abs(noise(92, 2.2, 4, 80) * 2 - 1))
    save("water", np.repeat(noise(93, 1.4, 6)[..., None], 3, 2), h, np.full((N, N), 1.0), 12)


def puff():
    """Bouffée de fumée / flamme, en blanc sur alpha."""
    global N
    N = 256
    y, x = np.mgrid[0:N, 0:N] / N * 2 - 1
    r = np.sqrt(x * x + y * y)
    n = noise(101, 2.0, 2)
    a = step(0.95, 0.1, r + (n - 0.5) * 0.9) * (0.35 + 0.65 * n) * step(1, 0.75, r)
    white = np.full((N, N), 1.0) * (0.6 + 0.4 * n)
    im = np.dstack([white, white, white, a])
    Image.fromarray((im * 255).astype(np.uint8), "RGBA").save(OUT + "puff.png")


def bleed(img):
    """Étend la couleur sous les pixels transparents : pas de liseré sombre."""
    a = np.asarray(img).astype(float)
    alpha = a[..., 3:] / 255
    col = a[..., :3] * alpha
    acc, w = col.copy(), alpha.copy()
    for s in (2, 6, 20, 60):
        k = (w > 0.02)
        bc = np.dstack([gaussian_filter(col[..., i], s) for i in range(3)])
        bw = gaussian_filter(alpha[..., 0], s)[..., None]
        fill = np.where(bw > 1e-4, bc / np.maximum(bw, 1e-4), 0)
        acc = np.where(k, acc, fill)
        w = np.where(k, w, (bw > 1e-3) * 1.0)
    rgb = np.where(alpha > 0.02, a[..., :3], acc)
    return Image.fromarray(np.dstack([rgb, a[..., 3]]).clip(0, 255).astype(np.uint8), "RGBA")


def pine():
    """Branche de sapin : base en bas au centre, pointe en haut."""
    s = 2048
    im = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    rng = np.random.default_rng(6)

    def twig(x, y, ang, length, width):
        steps = int(length / 7)
        for i in range(steps):
            k = i / steps
            px, py = x + np.cos(ang) * length * k, y + np.sin(ang) * length * k
            for side in (-1, 1):
                for _ in range(2):
                    na = ang + side * rng.uniform(0.55, 1.0)
                    nl = rng.uniform(46, 74) * (1 - 0.45 * k)
                    g = rng.uniform(0.55, 1.15) * (0.75 + 0.4 * k)
                    col = (int(38 * g + 14 * k), int(68 * g + 18 * k), int(30 * g), 255)
                    d.line([px, py, px + np.cos(na) * nl, py + np.sin(na) * nl], fill=col, width=5)
        d.line([x, y, x + np.cos(ang) * length, y + np.sin(ang) * length], fill=(64, 44, 30, 255), width=width)

    up = -np.pi / 2
    for i in range(15):
        k = i / 15
        y = s - 60 - k * (s - 420)
        for side in (-1, 1):
            twig(s / 2, y, up + side * rng.uniform(0.75, 1.0), 860 * (1 - k * 0.78) * rng.uniform(0.85, 1.08), 9)
    twig(s / 2, s - 20, up, s - 150, 20)
    bleed(im.resize((1024, 1024), Image.LANCZOS)).save(OUT + "pine.png")


def leaves():
    """Grappe de feuilles d'arbre feuillu."""
    s = 2048
    im = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    rng = np.random.default_rng(8)
    for _ in range(26):
        a = rng.random() * 6.28
        r = rng.uniform(300, 820)
        d.line([s / 2, s / 2, s / 2 + np.cos(a) * r, s / 2 + np.sin(a) * r], fill=(70, 52, 36, 255), width=9)
    for i in range(520):
        a, r = rng.random() * 6.28, np.sqrt(rng.random()) * 860
        cx, cy = s / 2 + np.cos(a) * r, s / 2 + np.sin(a) * r
        t, l = a + rng.uniform(-1, 1), rng.uniform(80, 130)
        w = l * 0.3
        k = np.linspace(0, np.pi, 10)
        edge = [(j / 9 * l, np.sin(k[j]) ** 0.8 * w) for j in range(10)]
        pts = edge + [(p, -q) for p, q in reversed(edge)]
        g = 0.5 + 0.6 * i / 520 + rng.uniform(-0.1, 0.12)
        col = (int(74 * g + rng.uniform(0, 24)), int(104 * g), int(32 * g), 255)
        rot = [(cx + p * np.cos(t) - q * np.sin(t), cy + p * np.sin(t) + q * np.cos(t)) for p, q in pts]
        d.polygon(rot, fill=col)
        d.line([rot[0], rot[9]], fill=tuple(min(255, int(c * 1.3)) for c in col[:3]) + (255,), width=3)
    bleed(im.resize((1024, 1024), Image.LANCZOS)).save(OUT + "leaves.png")


JOBS = [rock, ground, sand, bark, stone, roof, wood, plaster, cloth, water, puff, pine, leaves]


def run(i):
    JOBS[i]()


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    with ProcessPoolExecutor(4) as pool:
        list(pool.map(run, range(len(JOBS))))
