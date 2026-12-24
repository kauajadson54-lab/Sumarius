#!/usr/bin/env python3
"""Gera as texturas procedurais tileáveis do Sumarius (Godot 4.3).

Uso: python3 gerar_texturas.py
Saída: PNGs + arquivos .import ao lado deste script.
Técnica: ruído de valor periódico (wrap nas células) em múltiplas escalas,
padrões com módulo e desenho com wrap nas bordas -> sem emenda visível.
Sementes fixas: resultado reprodutível.
"""
import hashlib
import math
import os
import string

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

OUT = os.path.dirname(os.path.abspath(__file__))
HEIGHTS = {}  # nome -> altura float 0..1 (para normal maps)


# ---------------------------------------------------------------- helpers
def value_noise(h, w, cx, cy, rng):
    """Ruído de valor periódico: cx x cy células, tileável nos dois eixos."""
    grid = rng.random((cy, cx)).astype(np.float32)
    y = np.arange(h, dtype=np.float32) * (cy / h)
    y0 = np.floor(y).astype(int) % cy
    fy = y - np.floor(y)
    fy = fy * fy * (3 - 2 * fy)
    tmp = grid[y0] * (1 - fy)[:, None] + grid[(y0 + 1) % cy] * fy[:, None]
    x = np.arange(w, dtype=np.float32) * (cx / w)
    x0 = np.floor(x).astype(int) % cx
    fx = x - np.floor(x)
    fx = fx * fx * (3 - 2 * fx)
    return tmp[:, x0] * (1 - fx)[None, :] + tmp[:, (x0 + 1) % cx] * fx[None, :]


def fbm(h, w, base, octaves, rng, gain=0.55):
    """fBm periódico. base = células (int) ou (cx, cy) anisotrópico."""
    if isinstance(base, int):
        cx = cy = base
    else:
        cx, cy = base
    total = np.zeros((h, w), np.float32)
    amp, norm = 1.0, 0.0
    for _ in range(octaves):
        total += amp * value_noise(h, w, cx, cy, rng)
        norm += amp
        amp *= gain
        cx *= 2
        cy *= 2
    return total / norm


def norm01(a, lo=1.0, hi=99.0):
    a = np.asarray(a, np.float32)
    p_lo, p_hi = np.percentile(a, [lo, hi])
    return np.clip((a - p_lo) / max(p_hi - p_lo, 1e-6), 0, 1)


def grad(v, stops):
    """Mapeia v (0..1) numa rampa de cores [(pos, (r,g,b)), ...] via LUT."""
    xs = np.array([s[0] for s in stops], np.float32)
    cols = np.array([s[1] for s in stops], np.float32)
    lut_x = np.linspace(0, 1, 1024, dtype=np.float32)
    lut = np.stack([np.interp(lut_x, xs, cols[:, c]) for c in range(3)], 1)
    idx = np.clip((v * 1023).astype(int), 0, 1023)
    return lut[idx]


def mix(a, b, t):
    if np.isscalar(t):
        return a * (1 - t) + b * t
    return a * (1 - t[..., None]) + b * t[..., None]


def shade(img, factor):
    return img * factor[..., None]


def grain(img, rng, amp=7.0):
    """Detalhe fino multi-escala: micro-ruído periódico correlacionado
    (células de ~8px até ~2px) + pitada de grão por pixel. Dá textura
    real de material sem virar ruído branco (que inflaria o PNG)."""
    h, w = img.shape[:2]
    base = max(64, min(h, w) // 8)
    micro = fbm(h, w, base, 3, rng)
    micro2 = fbm(h, w, base // 2, 3, rng)
    g = (micro - 0.5) * amp * 2.4 + (micro2 - 0.5) * amp * 1.1
    g = g + rng.normal(0, amp * 0.20, (h, w)).astype(np.float32)
    c = rng.normal(0, amp * 0.10, img.shape).astype(np.float32)
    return img + g[..., None] + c


def speckle(img, rng, p, color, strength=0.8):
    m = rng.random(img.shape[:2]) < p
    col = np.array(color, np.float32)
    img[m] = img[m] * (1 - strength) + col * strength
    return img


def save(name, img):
    arr = np.clip(img, 0, 255).astype(np.uint8)
    Image.fromarray(arr, "RGB").save(os.path.join(OUT, name), compress_level=9)
    print(" ", name, arr.shape[1], "x", arr.shape[0])


def offsets(x, y, margin, w, h):
    ox = [0]
    oy = [0]
    if x < margin:
        ox.append(w)
    if x > w - margin:
        ox.append(-w)
    if y < margin:
        oy.append(h)
    if y > h - margin:
        oy.append(-h)
    return [(a, b) for a in ox for b in oy]


def to_pil(img):
    return Image.fromarray(np.clip(img, 0, 255).astype(np.uint8), "RGB")


def from_pil(im):
    return np.asarray(im).astype(np.float32)


def cracks(draw, rng, w, h, n, color, width=2, steps=(8, 22), step=26):
    """Rachaduras em passeio aleatório, desenhadas com wrap (9 cópias)."""
    for _ in range(n):
        x, y = rng.uniform(0, w), rng.uniform(0, h)
        ang = rng.uniform(0, 2 * math.pi)
        pts = [(x, y)]
        for _ in range(rng.integers(*steps)):
            ang += rng.normal(0, 0.55)
            x += math.cos(ang) * rng.uniform(step * 0.4, step)
            y += math.sin(ang) * rng.uniform(step * 0.4, step)
            pts.append((x, y))
        for ox in (-w, 0, w):
            for oy in (-h, 0, h):
                draw.line([(px + ox, py + oy) for px, py in pts],
                          fill=color, width=width)


def block_pattern(s, row_h, col_w, offset_frac=0.5):
    """Retorna (lx, ly, row, col) locais p/ padrão de blocos desencontrados."""
    yy, xx = np.mgrid[0:s, 0:s].astype(np.float32)
    row = (yy // row_h).astype(int)
    shift = (row % 2) * col_w * offset_frac
    lx = (xx + shift) % col_w
    ly = yy % row_h
    col = (((xx + shift) // col_w).astype(int)) % (s // col_w)
    return lx, ly, row % (s // row_h), col


# ---------------------------------------------------------------- texturas
def pedra_castelo(s=2048):
    rng = np.random.default_rng(101)
    lx, ly, row, col = block_pattern(s, 256, 512)
    dist = np.minimum(np.minimum(lx, 512 - lx), np.minimum(ly, 256 - ly))
    mortar = dist < 11
    tint = rng.uniform(0.78, 1.12, (8, 4)).astype(np.float32)[row, col]
    warm = rng.uniform(-9, 11, (8, 4)).astype(np.float32)[row, col]
    n = fbm(s, s, 6, 7, rng)
    fine = fbm(s, s, 96, 4, rng)
    base = grad(norm01(0.62 * n + 0.38 * fine),
                [(0, (74, 72, 70)), (0.45, (118, 114, 108)),
                 (0.75, (152, 146, 136)), (1, (178, 170, 156))])
    base = shade(base, tint)
    base[..., 0] += warm
    base[..., 2] -= warm * 0.6
    # desgaste: manchas escuras e claras, escorrido vertical
    stain = norm01(fbm(s, s, (10, 3), 5, rng))
    base = shade(base, 0.82 + 0.30 * stain)
    # argamassa escura
    mort_col = grad(norm01(fbm(s, s, 64, 4, rng)),
                    [(0, (38, 36, 33)), (1, (72, 68, 60))])
    img = mix(base, mort_col, mortar.astype(np.float32))
    # bisel: sombra junto à junta, luz no centro do bloco
    img = shade(img, 0.68 + 0.42 * np.clip(dist / 46, 0, 1))
    # musgo nas juntas e cantos úmidos
    moss_n = norm01(fbm(s, s, 14, 6, rng))
    moss = np.clip((moss_n - 0.52) * 3, 0, 1) * np.exp(-dist / 34)
    moss_col = grad(norm01(fbm(s, s, 128, 3, rng)),
                    [(0, (34, 58, 26)), (0.6, (62, 96, 38)), (1, (104, 138, 58))])
    img = mix(img, moss_col, np.clip(moss, 0, 0.92))
    img = grain(img, rng, 8)
    img = speckle(img, rng, 0.004, (210, 204, 190), 0.5)
    img = speckle(img, rng, 0.004, (30, 28, 26), 0.6)
    im = to_pil(img)
    d = ImageDraw.Draw(im)
    cracks(d, rng, s, s, 26, (44, 42, 40), width=2)
    cracks(d, rng, s, s, 12, (150, 144, 132), width=1)
    HEIGHTS["pedra_castelo"] = np.clip(
        0.25 + 0.75 * np.clip(dist / 60, 0, 1) * (0.7 + 0.3 * fine)
        - 0.55 * mortar, 0, 1)
    save("pedra_castelo.png", from_pil(im))


def tijolo(s=2048):
    rng = np.random.default_rng(202)
    lx, ly, row, col = block_pattern(s, 128, 256)
    dist = np.minimum(np.minimum(lx, 256 - lx), np.minimum(ly, 128 - ly))
    mortar = dist < 7
    tint = rng.uniform(0.72, 1.18, (16, 8)).astype(np.float32)[row, col]
    hue = rng.uniform(-16, 14, (16, 8)).astype(np.float32)[row, col]
    dark_brick = (rng.random((16, 8)) < 0.10).astype(np.float32)[row, col]
    n = fbm(s, s, 8, 6, rng)
    fine = fbm(s, s, 128, 4, rng)
    base = grad(norm01(0.55 * n + 0.45 * fine),
                [(0, (104, 44, 32)), (0.4, (148, 62, 42)),
                 (0.75, (178, 84, 54)), (1, (202, 112, 74))])
    base = shade(base, tint * (1 - 0.38 * dark_brick))
    base[..., 0] += hue
    base[..., 1] += hue * 0.35
    # eflorescência esbranquiçada e fuligem
    eff = np.clip((norm01(fbm(s, s, 5, 5, rng)) - 0.62) * 2.6, 0, 1)
    base = mix(base, np.array([196, 188, 172], np.float32), eff * 0.45)
    mort_col = grad(norm01(fbm(s, s, 96, 4, rng)),
                    [(0, (128, 118, 104)), (1, (176, 166, 148))])
    img = mix(base, mort_col, mortar.astype(np.float32))
    img = shade(img, 0.74 + 0.34 * np.clip(dist / 26, 0, 1))
    moss = np.clip((norm01(fbm(s, s, 10, 5, rng)) - 0.66) * 3, 0, 1) \
        * np.exp(-dist / 22)
    img = mix(img, np.array([58, 88, 40], np.float32), np.clip(moss, 0, 0.8))
    img = grain(img, rng, 9)
    img = speckle(img, rng, 0.006, (60, 28, 20), 0.55)
    img = speckle(img, rng, 0.003, (226, 196, 168), 0.5)
    im = to_pil(img)
    d = ImageDraw.Draw(im)
    cracks(d, rng, s, s, 14, (70, 36, 26), width=2)
    # lascas: pequenos polígonos escuros
    for _ in range(240):
        x, y = rng.uniform(0, s, 2)
        r = rng.uniform(3, 13)
        pts = [(x + r * math.cos(a), y + r * 0.6 * math.sin(a))
               for a in np.linspace(0, 2 * math.pi, 6)[:-1]]
        for ox, oy in offsets(x, y, 20, s, s):
            d.polygon([(px + ox, py + oy) for px, py in pts],
                      fill=(88, 42, 30))
    HEIGHTS["tijolo"] = np.clip(
        0.3 + 0.7 * np.clip(dist / 34, 0, 1) * (0.75 + 0.25 * fine)
        - 0.5 * mortar, 0, 1)
    save("tijolo.png", from_pil(im))


def marmore(s=2048):
    rng = np.random.default_rng(303)
    yy, xx = np.mgrid[0:s, 0:s].astype(np.float32)
    warp = fbm(s, s, 4, 6, rng)
    warp2 = fbm(s, s, 7, 6, rng)
    cloud = norm01(fbm(s, s, 3, 6, rng))
    base = grad(cloud, [(0, (214, 216, 220)), (0.5, (238, 239, 241)),
                        (1, (252, 252, 250))])
    # veios principais cinza: linhas finas de seno deformado
    v1 = np.abs(np.sin((xx * 2 + yy * 1 + warp * 900) * math.pi / s * 3))
    vein1 = np.exp(-v1 * 26) * np.clip((fbm(s, s, 5, 5, rng) - 0.28) * 2.4, 0, 1)
    v2 = np.abs(np.sin((xx * -1 + yy * 3 + warp2 * 1100) * math.pi / s * 4))
    vein2 = np.exp(-v2 * 34) * np.clip((fbm(s, s, 6, 5, rng) - 0.34) * 2.4, 0, 1)
    # veios dourados mais raros e ramificados
    v3 = np.abs(np.sin((xx * 3 + yy * -2 + warp * 1400) * math.pi / s * 2))
    gold = np.exp(-v3 * 40) * np.clip((fbm(s, s, 4, 5, rng) - 0.52) * 3, 0, 1)
    img = mix(base, np.array([128, 132, 140], np.float32),
              np.clip(vein1, 0, 1) * 0.75)
    img = mix(img, np.array([92, 96, 106], np.float32),
              np.clip(vein2, 0, 1) * 0.8)
    img = mix(img, np.array([196, 158, 84], np.float32),
              np.clip(gold, 0, 1) * 0.9)
    # halo suave ao redor dos veios + brilho cristalino fino
    img = shade(img, 0.97 + 0.05 * norm01(fbm(s, s, 160, 3, rng)))
    img = grain(img, rng, 5.5)
    img = speckle(img, rng, 0.0025, (255, 255, 255), 0.7)
    img = speckle(img, rng, 0.0012, (212, 178, 104), 0.6)
    HEIGHTS["marmore"] = np.clip(
        0.62 + 0.2 * cloud - 0.3 * np.clip(vein1 + vein2, 0, 1)
        - 0.18 * np.clip(gold, 0, 1), 0, 1)
    save("marmore.png", img)


def madeira(s=2048):
    rng = np.random.default_rng(404)
    yy, xx = np.mgrid[0:s, 0:s].astype(np.float32)
    plank_h = 256
    plank = (yy // plank_h).astype(int) % 8
    ly = yy % plank_h
    gap = np.minimum(ly, plank_h - ly) < 5
    tint = rng.uniform(0.8, 1.14, 8).astype(np.float32)[plank]
    phase = rng.uniform(0, 40, 8).astype(np.float32)[plank]
    # veios: ruído alongado na horizontal + anéis senoidais deformados
    warp = fbm(s, s, (3, 24), 5, rng)
    rings = 0.5 + 0.5 * np.sin((ly * 0.55 + warp * 90 + phase) * 0.55)
    streak = norm01(fbm(s, s, (4, 160), 4, rng))
    v = norm01(0.45 * rings + 0.35 * streak + 0.2 * fbm(s, s, 10, 5, rng))
    base = grad(v, [(0, (92, 58, 34)), (0.35, (128, 84, 48)),
                    (0.65, (160, 112, 66)), (1, (190, 144, 92))])
    base = shade(base, tint)
    # nós da madeira: distância com wrap a centros aleatórios
    knots = rng.uniform(0, s, (14, 2))
    dmin = np.full((s, s), 1e9, np.float32)
    for kx, ky in knots:
        dx = np.minimum(np.abs(xx - kx), s - np.abs(xx - kx))
        dy = np.minimum(np.abs(yy - ky), s - np.abs(yy - ky))
        dmin = np.minimum(dmin, np.sqrt((dx * 0.62) ** 2 + dy ** 2))
    knot_ring = 0.5 + 0.5 * np.sin(dmin * 0.42)
    knot_m = np.exp(-dmin / 62)
    base = shade(base, 1 - knot_m * (0.34 + 0.3 * knot_ring))
    base = mix(base, np.array([62, 38, 22], np.float32),
               np.exp(-dmin / 13) * 0.85)
    # desgaste acinzentado em manchas
    wear = np.clip((norm01(fbm(s, s, 4, 5, rng)) - 0.58) * 2.2, 0, 1)
    base = mix(base, np.array([150, 138, 120], np.float32), wear * 0.35)
    img = mix(base, np.array([40, 26, 16], np.float32), gap.astype(np.float32))
    img = shade(img, 0.8 + 0.26 * np.clip(np.minimum(ly, plank_h - ly) / 30, 0, 1))
    img = grain(img, rng, 7)
    im = to_pil(img)
    d = ImageDraw.Draw(im)
    cracks(d, rng, s, s, 10, (66, 42, 24), width=2, step=44)
    # pregos nas extremidades das tábuas
    for p in range(8):
        for nx in (70, s // 2 + 70, s - 70):
            ny = p * plank_h + plank_h // 2 + rng.integers(-50, 50)
            for ox, oy in offsets(nx, ny, 16, s, s):
                d.ellipse([nx + ox - 9, ny + oy - 9, nx + ox + 9, ny + oy + 9],
                          fill=(52, 50, 54), outline=(24, 22, 24), width=2)
                d.ellipse([nx + ox - 4, ny + oy - 5, nx + ox + 1, ny + oy],
                          fill=(150, 152, 158))
    HEIGHTS["madeira"] = np.clip(
        0.45 + 0.3 * rings + 0.25 * streak - 0.55 * gap
        - 0.3 * np.exp(-dmin / 30), 0, 1)
    save("madeira.png", from_pil(im))


def casca_arvore(s=2048):
    rng = np.random.default_rng(505)
    # sulcos verticais: ruído anisotrópico (muita variação em x, pouca em y)
    ridge = fbm(s, s, (72, 5), 5, rng)
    ridge = norm01(ridge)
    deep = np.clip((0.42 - ridge) * 3.2, 0, 1)          # fundo dos sulcos
    crest = np.clip((ridge - 0.62) * 2.6, 0, 1)         # cristas claras
    plates = norm01(fbm(s, s, (26, 9), 5, rng))         # placas de casca
    v = norm01(0.55 * ridge + 0.45 * plates)
    base = grad(v, [(0, (42, 30, 22)), (0.35, (78, 56, 38)),
                    (0.7, (112, 84, 56)), (1, (146, 116, 82))])
    base = shade(base, 1 - 0.62 * deep + 0.22 * crest)
    # fissuras horizontais curtas quebrando as placas
    fiss = np.exp(-np.abs(fbm(s, s, (18, 60), 4, rng) - 0.5) * 22)
    base = shade(base, 1 - 0.4 * np.clip(fiss, 0, 1))
    # musgo e líquen
    moss = np.clip((norm01(fbm(s, s, 8, 6, rng)) - 0.6) * 2.8, 0, 1)
    base = mix(base, np.array([66, 96, 44], np.float32), moss * 0.55)
    lich = np.clip((norm01(fbm(s, s, 22, 5, rng)) - 0.72) * 3.4, 0, 1)
    base = mix(base, np.array([168, 176, 140], np.float32), lich * 0.5)
    img = grain(base, rng, 9)
    img = speckle(img, rng, 0.005, (28, 20, 14), 0.6)
    img = speckle(img, rng, 0.003, (190, 158, 116), 0.45)
    im = to_pil(img)
    d = ImageDraw.Draw(im)
    # lascas verticais destacadas
    for _ in range(500):
        x, y = rng.uniform(0, s, 2)
        ln = rng.uniform(30, 130)
        col = tuple(int(c) for c in rng.choice(
            [(58, 42, 28), (128, 98, 66), (96, 70, 46)]))
        for ox, oy in offsets(x, y, 140, s, s):
            d.line([x + ox, y + oy, x + ox + rng.normal(0, 5), y + oy + ln],
                   fill=col, width=int(rng.integers(2, 6)))
    HEIGHTS["casca_arvore"] = np.clip(ridge * 0.85 + 0.15 * plates
                                      - 0.35 * deep, 0, 1)
    save("casca_arvore.png", from_pil(im))


def telha(s=2048):
    rng = np.random.default_rng(606)
    row_h, col_w = 256, 256
    lx, ly, row, col = block_pattern(s, row_h, col_w)
    tint = rng.uniform(0.78, 1.16, (8, 8)).astype(np.float32)[row, col]
    hue = rng.uniform(-14, 12, (8, 8)).astype(np.float32)[row, col]
    # curvatura da telha canal: luz no centro, sombra nas laterais
    curve = np.sin(lx / col_w * math.pi) ** 0.8
    n = fbm(s, s, 10, 6, rng)
    fine = fbm(s, s, 128, 4, rng)
    v = norm01(0.5 * n + 0.3 * fine + 0.2 * curve)
    base = grad(v, [(0, (116, 52, 36)), (0.4, (156, 76, 48)),
                    (0.75, (186, 104, 64)), (1, (212, 138, 92))])
    base = shade(base, tint * (0.55 + 0.55 * curve))
    base[..., 0] += hue
    # sobreposição: sombra forte na base de cada fileira + lábio claro
    shadow = np.exp(-(row_h - ly) / 26)
    lip = np.exp(-np.abs(ly - (row_h - 16)) / 7)
    base = shade(base, 1 - 0.52 * shadow + 0.16 * lip)
    # junta vertical entre telhas
    joint = np.exp(-np.minimum(lx, col_w - lx) / 9)
    base = shade(base, 1 - 0.45 * joint)
    # musgo e sujeira acumulada
    moss = np.clip((norm01(fbm(s, s, 9, 6, rng)) - 0.6) * 2.8, 0, 1) \
        * (0.35 + 0.65 * shadow)
    base = mix(base, np.array([70, 102, 46], np.float32), np.clip(moss, 0, 0.85))
    dirt = np.clip((norm01(fbm(s, s, (6, 18), 5, rng)) - 0.62) * 2.4, 0, 1)
    base = mix(base, np.array([84, 66, 50], np.float32), dirt * 0.4)
    img = grain(base, rng, 8)
    img = speckle(img, rng, 0.004, (70, 36, 24), 0.55)
    im = to_pil(img)
    d = ImageDraw.Draw(im)
    cracks(d, rng, s, s, 16, (80, 42, 28), width=2)
    HEIGHTS["telha"] = np.clip(
        0.25 + 0.55 * curve + 0.2 * (ly / row_h) - 0.3 * shadow
        + 0.14 * (fine - 0.5), 0, 1)
    save("telha.png", from_pil(im))


def grama(s=2048):
    rng = np.random.default_rng(707)
    patch = norm01(fbm(s, s, 5, 6, rng))
    fine = norm01(fbm(s, s, 90, 4, rng))
    base = grad(norm01(0.6 * patch + 0.4 * fine),
                [(0, (34, 66, 26)), (0.4, (54, 102, 36)),
                 (0.75, (86, 140, 52)), (1, (128, 172, 74))])
    # clareiras de terra seca
    dry = np.clip((norm01(fbm(s, s, 4, 5, rng)) - 0.66) * 3, 0, 1)
    base = mix(base, np.array([128, 108, 62], np.float32), dry * 0.55)
    img = grain(base, rng, 8)
    im = to_pil(img)
    d = ImageDraw.Draw(im)
    greens = [(46, 96, 34), (66, 128, 44), (92, 156, 56), (120, 180, 76),
              (38, 78, 30), (146, 192, 92), (104, 150, 60)]
    # lâminas: dezenas de milhares de tracinhos curvos
    for _ in range(34000):
        x, y = rng.uniform(0, s, 2)
        ln = rng.uniform(12, 34)
        lean = rng.normal(0, 7)
        col = greens[rng.integers(len(greens))]
        for ox, oy in offsets(x, y, 40, s, s):
            d.line([x + ox, y + oy, x + ox + lean * 0.4, y + oy - ln * 0.55,
                    x + ox + lean, y + oy - ln], fill=col,
                   width=int(rng.integers(2, 4)))
    # trevos / folhinhas redondas
    for _ in range(1600):
        x, y = rng.uniform(0, s, 2)
        r = rng.uniform(4, 10)
        col = greens[rng.integers(len(greens))]
        for ox, oy in offsets(x, y, 14, s, s):
            d.ellipse([x + ox - r, y + oy - r * 0.7, x + ox + r,
                       y + oy + r * 0.7], fill=col)
    # floresinhas raras
    petal_cols = [(246, 244, 232), (250, 214, 84), (238, 150, 196),
                  (196, 168, 246)]
    for _ in range(240):
        x, y = rng.uniform(0, s, 2)
        col = petal_cols[rng.integers(len(petal_cols))]
        for ox, oy in offsets(x, y, 14, s, s):
            for a in range(5):
                px = x + ox + 6 * math.cos(a * 2 * math.pi / 5)
                py = y + oy + 6 * math.sin(a * 2 * math.pi / 5)
                d.ellipse([px - 5, py - 5, px + 5, py + 5], fill=col)
            d.ellipse([x + ox - 3.5, y + oy - 3.5, x + ox + 3.5,
                       y + oy + 3.5], fill=(246, 188, 48))
    HEIGHTS["grama"] = np.clip(0.35 + 0.4 * fine + 0.25 * patch, 0, 1)
    save("grama.png", from_pil(im))


def caminho_terra(s=2048):
    rng = np.random.default_rng(808)
    n = norm01(fbm(s, s, 6, 7, rng))
    fine = norm01(fbm(s, s, 110, 4, rng))
    base = grad(norm01(0.58 * n + 0.42 * fine),
                [(0, (96, 72, 50)), (0.4, (130, 102, 72)),
                 (0.75, (160, 130, 94)), (1, (188, 158, 118))])
    # trilhas mais claras de terra batida
    track = np.clip((norm01(fbm(s, s, (3, 9), 5, rng)) - 0.55) * 2.4, 0, 1)
    base = mix(base, np.array([176, 148, 110], np.float32), track * 0.4)
    # umidade escura
    wet = np.clip((norm01(fbm(s, s, 4, 5, rng)) - 0.62) * 2.8, 0, 1)
    base = mix(base, np.array([74, 56, 40], np.float32), wet * 0.5)
    img = grain(base, rng, 10)
    img = speckle(img, rng, 0.01, (210, 190, 156), 0.5)
    img = speckle(img, rng, 0.01, (64, 48, 34), 0.55)
    im = to_pil(img)
    d = ImageDraw.Draw(im)
    # pegadas leves (pares alternados, sola + calcanhar)
    for _ in range(46):
        x, y = rng.uniform(0, s, 2)
        ang = rng.uniform(0, 2 * math.pi)
        for side in (-1, 1):
            for step in range(3):
                cx = x + math.cos(ang) * step * 74 \
                    + math.cos(ang + math.pi / 2) * side * 30
                cy = y + math.sin(ang) * step * 74 \
                    + math.sin(ang + math.pi / 2) * side * 30
                for ox, oy in offsets(cx, cy, 60, s, s):
                    d.ellipse([cx + ox - 17, cy + oy - 30, cx + ox + 17,
                               cy + oy + 8], fill=(104, 80, 56))
                    d.ellipse([cx + ox - 13, cy + oy + 16, cx + ox + 13,
                               cy + oy + 36], fill=(108, 84, 58))
    # pedrinhas com sombra e brilho
    for _ in range(2600):
        x, y = rng.uniform(0, s, 2)
        r = rng.uniform(3, 15)
        tone = int(rng.uniform(96, 196))
        col = (tone, int(tone * rng.uniform(0.86, 0.98)),
               int(tone * rng.uniform(0.72, 0.9)))
        for ox, oy in offsets(x, y, 20, s, s):
            d.ellipse([x + ox - r, y + oy - r * 0.72 + 3, x + ox + r,
                       y + oy + r * 0.72 + 3], fill=(70, 54, 38))
            d.ellipse([x + ox - r, y + oy - r * 0.72, x + ox + r,
                       y + oy + r * 0.72], fill=col)
            d.ellipse([x + ox - r * 0.45, y + oy - r * 0.5,
                       x + ox + r * 0.1, y + oy - r * 0.05],
                      fill=tuple(min(255, c + 42) for c in col))
    cracks(d, rng, s, s, 18, (84, 64, 44), width=2)
    save("caminho_terra.png", from_pil(im))


def areia(s=2048):
    rng = np.random.default_rng(909)
    yy, xx = np.mgrid[0:s, 0:s].astype(np.float32)
    warp = fbm(s, s, 4, 5, rng)
    # ondulações do vento (periódicas: frequências inteiras no tile)
    ripple = 0.5 + 0.5 * np.sin((xx * 6 + yy * 14) * 2 * math.pi / s
                                + warp * 7)
    ripple = ripple ** 1.6
    n = norm01(fbm(s, s, 7, 6, rng))
    base = grad(norm01(0.45 * n + 0.55 * ripple),
                [(0, (196, 164, 112)), (0.45, (224, 196, 142)),
                 (0.8, (242, 220, 172)), (1, (252, 238, 202))])
    base = shade(base, 0.9 + 0.16 * ripple)
    img = grain(base, rng, 9)
    img = speckle(img, rng, 0.012, (255, 248, 226), 0.65)
    img = speckle(img, rng, 0.008, (168, 132, 88), 0.55)
    img = speckle(img, rng, 0.0015, (96, 84, 78), 0.6)
    im = to_pil(img)
    d = ImageDraw.Draw(im)
    # conchinhas: leques com sulcos
    shell_cols = [(248, 236, 220), (244, 206, 188), (236, 196, 204),
                  (250, 244, 230)]
    for _ in range(320):
        x, y = rng.uniform(0, s, 2)
        r = rng.uniform(7, 20)
        a0 = rng.uniform(0, 2 * math.pi)
        col = shell_cols[rng.integers(len(shell_cols))]
        for ox, oy in offsets(x, y, 26, s, s):
            d.pieslice([x + ox - r, y + oy - r, x + ox + r, y + oy + r],
                       start=math.degrees(a0), end=math.degrees(a0) + 130,
                       fill=col, outline=(196, 164, 140), width=1)
            for k in range(4):
                a = a0 + (k + 0.5) * math.radians(130) / 4
                d.line([x + ox, y + oy, x + ox + r * math.cos(a),
                        y + oy + r * math.sin(a)], fill=(206, 176, 150),
                       width=1)
    # estrelinhas / fragmentos de coral raros
    for _ in range(60):
        x, y = rng.uniform(0, s, 2)
        r = rng.uniform(6, 13)
        for ox, oy in offsets(x, y, 18, s, s):
            pts = []
            for k in range(10):
                a = k * math.pi / 5
                rr = r if k % 2 == 0 else r * 0.45
                pts.append((x + ox + rr * math.cos(a),
                            y + oy + rr * math.sin(a)))
            d.polygon(pts, fill=(238, 168, 128))
    save("areia.png", from_pil(im))


def neve(s=2048):
    rng = np.random.default_rng(1010)
    drift = norm01(fbm(s, s, 4, 6, rng))
    fine = norm01(fbm(s, s, 80, 4, rng))
    # sombras azuladas nas depressões, branco quente nas cristas
    base = grad(norm01(0.68 * drift + 0.32 * fine),
                [(0, (168, 192, 228)), (0.35, (206, 224, 246)),
                 (0.7, (238, 246, 254)), (1, (255, 255, 255))])
    # fendas azuladas suaves
    crev = np.exp(-np.abs(fbm(s, s, 6, 6, rng) - 0.5) * 9)
    base = mix(base, np.array([150, 182, 226], np.float32),
               np.clip(crev, 0, 1) * 0.4)
    # crosta de gelo brilhante em manchas
    ice = np.clip((norm01(fbm(s, s, 5, 5, rng)) - 0.64) * 2.8, 0, 1)
    base = mix(base, np.array([214, 234, 252], np.float32), ice * 0.6)
    img = grain(base, rng, 6.5)
    # brilhos: cristais que cintilam
    img = speckle(img, rng, 0.006, (255, 255, 255), 1.0)
    img = speckle(img, rng, 0.002, (190, 220, 255), 0.9)
    im = to_pil(img)
    d = ImageDraw.Draw(im)
    # flocos / estrelas de gelo desenhados
    for _ in range(420):
        x, y = rng.uniform(0, s, 2)
        r = rng.uniform(4, 11)
        for ox, oy in offsets(x, y, 16, s, s):
            for k in range(6):
                a = k * math.pi / 3 + rng.uniform(0, 0.4)
                d.line([x + ox, y + oy, x + ox + r * math.cos(a),
                        y + oy + r * math.sin(a)], fill=(255, 255, 255),
                       width=2)
    # pegadas suaves afundadas
    for _ in range(30):
        x, y = rng.uniform(0, s, 2)
        for ox, oy in offsets(x, y, 50, s, s):
            d.ellipse([x + ox - 20, y + oy - 34, x + ox + 20, y + oy + 34],
                      fill=(196, 216, 242))
            d.ellipse([x + ox - 15, y + oy - 28, x + ox + 15, y + oy + 28],
                      fill=(222, 236, 252))
    save("neve.png", from_pil(im))


def rocha_montanha(s=2048):
    rng = np.random.default_rng(1111)
    yy, xx = np.mgrid[0:s, 0:s].astype(np.float32)
    warp = fbm(s, s, 5, 6, rng)
    # estratos horizontais deformados
    strata = 0.5 + 0.5 * np.sin((yy * 9 + warp * 420) * 2 * math.pi / s)
    strata2 = 0.5 + 0.5 * np.sin((yy * 23 + warp * 260) * 2 * math.pi / s)
    n = norm01(fbm(s, s, 8, 7, rng))
    fine = norm01(fbm(s, s, 120, 4, rng))
    v = norm01(0.34 * strata + 0.16 * strata2 + 0.32 * n + 0.18 * fine)
    base = grad(v, [(0, (62, 60, 62)), (0.3, (96, 92, 90)),
                    (0.55, (128, 120, 110)), (0.8, (158, 146, 130)),
                    (1, (186, 172, 152))])
    # faixas avermelhadas de ferro
    iron = np.clip((strata - 0.78) * 4, 0, 1) \
        * np.clip((norm01(fbm(s, s, 4, 5, rng)) - 0.4) * 2, 0, 1)
    base = mix(base, np.array([146, 96, 70], np.float32), iron * 0.55)
    # fissuras profundas (linhas de nível do ruído)
    fiss = np.exp(-np.abs(fbm(s, s, 7, 7, rng) - 0.5) * 30)
    fiss2 = np.exp(-np.abs(fbm(s, s, 16, 6, rng) - 0.5) * 38)
    base = shade(base, 1 - 0.62 * np.clip(fiss, 0, 1)
                 - 0.45 * np.clip(fiss2, 0, 1))
    # líquen laranja/verde e neve nos platôs
    lich = np.clip((norm01(fbm(s, s, 18, 5, rng)) - 0.7) * 3.2, 0, 1)
    base = mix(base, np.array([196, 122, 52], np.float32), lich * 0.5)
    lich2 = np.clip((norm01(fbm(s, s, 14, 5, rng)) - 0.72) * 3.2, 0, 1)
    base = mix(base, np.array([110, 138, 88], np.float32), lich2 * 0.45)
    snow = np.clip((norm01(fbm(s, s, 4, 5, rng)) - 0.7) * 3, 0, 1) \
        * np.clip((strata2 - 0.4) * 2, 0, 1)
    base = mix(base, np.array([240, 246, 252], np.float32), snow * 0.7)
    img = grain(base, rng, 9)
    img = speckle(img, rng, 0.005, (34, 32, 34), 0.6)
    img = speckle(img, rng, 0.004, (214, 204, 186), 0.5)
    im = to_pil(img)
    d = ImageDraw.Draw(im)
    cracks(d, rng, s, s, 30, (40, 38, 40), width=3)
    cracks(d, rng, s, s, 20, (170, 160, 146), width=1)
    HEIGHTS["rocha_montanha"] = np.clip(
        0.3 + 0.35 * n + 0.2 * strata + 0.15 * fine
        - 0.45 * np.clip(fiss + fiss2, 0, 1), 0, 1)
    save("rocha_montanha.png", from_pil(im))


def folhagem(s=2048):
    rng = np.random.default_rng(1212)
    base = grad(norm01(fbm(s, s, 7, 6, rng)),
                [(0, (18, 38, 18)), (0.5, (30, 58, 26)), (1, (44, 78, 34))])
    img = grain(base, rng, 7)
    im = to_pil(img)
    d = ImageDraw.Draw(im)
    greens = [(34, 84, 32), (48, 112, 40), (66, 140, 50), (88, 168, 62),
              (26, 66, 28), (112, 188, 78), (76, 152, 66), (140, 204, 96),
              (58, 126, 72)]
    # folhas densas em camadas (sombra -> luz), forma de folha com nervura
    for layer in range(3):
        count = 2300
        for _ in range(count):
            x, y = rng.uniform(0, s, 2)
            ln = rng.uniform(64, 150) * (1 - layer * 0.12)
            wd = ln * rng.uniform(0.3, 0.44)
            ang = rng.uniform(0, 2 * math.pi)
            col = greens[min(len(greens) - 1,
                             int(rng.integers(0, 5) + layer * 2))]
            ca, sa = math.cos(ang), math.sin(ang)
            pts = []
            for t in np.linspace(0, 1, 9):
                wdt = wd * math.sin(math.pi * t) ** 0.75
                pts.append((x + (t - 0.5) * ln * ca - wdt * sa,
                            y + (t - 0.5) * ln * sa + wdt * ca))
            for t in np.linspace(1, 0, 9):
                wdt = wd * math.sin(math.pi * t) ** 0.75
                pts.append((x + (t - 0.5) * ln * ca + wdt * sa,
                            y + (t - 0.5) * ln * sa - wdt * ca))
            for ox, oy in offsets(x, y, 120, s, s):
                d.polygon([(px + ox + 3, py + oy + 5) for px, py in pts],
                          fill=(14, 30, 14))
                d.polygon([(px + ox, py + oy) for px, py in pts], fill=col)
                if rng.random() < 0.55:
                    tip = (x + ox + 0.48 * ln * ca, y + oy + 0.48 * ln * sa)
                    bas = (x + ox - 0.48 * ln * ca, y + oy - 0.48 * ln * sa)
                    d.line([bas, tip],
                           fill=tuple(min(255, c + 34) for c in col), width=2)
    # frutinhas e flores entre as folhas
    for _ in range(260):
        x, y = rng.uniform(0, s, 2)
        r = rng.uniform(4, 8)
        col = (196, 52, 60) if rng.random() < 0.6 else (246, 240, 220)
        for ox, oy in offsets(x, y, 12, s, s):
            d.ellipse([x + ox - r, y + oy - r, x + ox + r, y + oy + r],
                      fill=col)
            d.ellipse([x + ox - r * 0.4, y + oy - r * 0.5, x + ox,
                       y + oy - r * 0.1], fill=(255, 255, 255))
    arr = grain(from_pil(im), rng, 7.5)
    arr = speckle(arr, rng, 0.004, (210, 240, 170), 0.45)
    arr = speckle(arr, rng, 0.004, (12, 26, 12), 0.5)
    save("folhagem.png", arr)


def tecido_tunica(s=2048):
    rng = np.random.default_rng(1313)
    yy, xx = np.mgrid[0:s, 0:s].astype(np.float32)
    # trama: fios alternados de 4px (periódica)
    weave = ((xx // 4 + yy // 4) % 2).astype(np.float32)
    thread = 0.5 + 0.5 * np.sin(xx * math.pi / 2) * np.sin(yy * math.pi / 2)
    folds = norm01(fbm(s, s, (14, 3), 5, rng))     # drapeado vertical
    n = norm01(fbm(s, s, 9, 6, rng))
    v = norm01(0.4 * n + 0.35 * folds + 0.25 * thread)
    base = grad(v, [(0, (38, 52, 104)), (0.4, (54, 74, 142)),
                    (0.75, (76, 102, 178)), (1, (104, 134, 206))])
    base = shade(base, 0.92 + 0.13 * weave + 0.1 * thread)
    # bordado dourado nas bordas do tile (faixas superior/inferior)
    band = (yy < 150) | (yy > s - 150)
    edge_dist = np.minimum(yy, s - 1 - yy)
    gold_base = grad(norm01(fbm(s, s, 60, 4, rng)),
                     [(0, (150, 112, 40)), (0.5, (204, 162, 66)),
                      (1, (246, 212, 118))])
    # padrão de losangos e pontos dentro da faixa (módulo 128px)
    dia = np.abs((xx % 128) - 64) / 64 + np.abs((edge_dist % 128) - 64) / 64
    motif = (dia < 0.55) & band
    inner = (dia < 0.26) & band
    lines = band & ((np.abs(edge_dist - 18) < 5) | (np.abs(edge_dist - 134) < 5))
    img = mix(base, gold_base * 0.82, band.astype(np.float32) * 0.92)
    img = mix(img, gold_base, motif.astype(np.float32))
    img = mix(img, np.array([120, 32, 44], np.float32),
              inner.astype(np.float32) * 0.9)
    img = mix(img, np.array([252, 226, 150], np.float32),
              lines.astype(np.float32))
    img = shade(img, 0.9 + 0.16 * folds)
    img = grain(img, rng, 6.5)
    im = to_pil(img)
    d = ImageDraw.Draw(im)
    # pontinhos de bordado ao longo das linhas
    for x in range(32, s, 64):
        for y in (18, 134, s - 18, s - 134):
            d.ellipse([x - 6, y - 6, x + 6, y + 6], fill=(255, 240, 190))
    save("tecido_tunica.png", from_pil(im))


def couro(s=2048):
    rng = np.random.default_rng(1414)
    n = norm01(fbm(s, s, 6, 7, rng))
    cells = norm01(fbm(s, s, 150, 3, rng))          # grão / células do couro
    v = norm01(0.55 * n + 0.45 * cells)
    base = grad(v, [(0, (84, 52, 32)), (0.4, (118, 76, 46)),
                    (0.75, (150, 102, 64)), (1, (178, 130, 88))])
    # poros: pontinhos escuros densos
    pores = rng.random((s, s)) < 0.02
    base[pores] *= 0.62
    pores2 = rng.random((s, s)) < 0.008
    base[pores2] = base[pores2] * 0.5 + np.array([52, 32, 20]) * 0.5
    # vincos e rachaduras finas
    crease = np.exp(-np.abs(fbm(s, s, 11, 6, rng) - 0.5) * 26)
    base = shade(base, 1 - 0.34 * np.clip(crease, 0, 1))
    # desgaste claro e manchas escuras
    wear = np.clip((norm01(fbm(s, s, 4, 5, rng)) - 0.62) * 2.6, 0, 1)
    base = mix(base, np.array([196, 156, 112], np.float32), wear * 0.4)
    stain = np.clip((norm01(fbm(s, s, 3, 5, rng)) - 0.66) * 2.8, 0, 1)
    base = mix(base, np.array([66, 40, 26], np.float32), stain * 0.45)
    img = grain(base, rng, 7)
    im = to_pil(img)
    d = ImageDraw.Draw(im)
    cracks(d, rng, s, s, 20, (70, 44, 28), width=1, step=18)
    # costura: moldura dupla de pontos claros perto das bordas do tile
    for inset in (64, 104):
        for x in range(inset, s - inset, 46):
            for y in (inset, s - inset):
                d.line([x, y, x + 26, y], fill=(232, 204, 156), width=7)
        for y in range(inset, s - inset, 46):
            for x in (inset, s - inset):
                d.line([x, y, x, y + 26], fill=(232, 204, 156), width=7)
    HEIGHTS["couro"] = np.clip(0.55 + 0.3 * cells - 0.25 * np.clip(crease, 0, 1)
                               - 0.3 * pores, 0, 1)
    save("couro.png", from_pil(im))


def metal_forja(s=2048):
    rng = np.random.default_rng(1515)
    plate = 512
    lx = np.tile(np.arange(s, dtype=np.float32) % plate, (s, 1))
    ly = np.tile((np.arange(s, dtype=np.float32) % plate)[:, None], (1, s))
    dist = np.minimum(np.minimum(lx, plate - lx), np.minimum(ly, plate - ly))
    gap = dist < 7
    row = (np.arange(s) // plate)[:, None] * np.ones((1, s), int)
    col = np.ones((s, 1), int) * (np.arange(s) // plate)[None, :]
    tint = rng.uniform(0.8, 1.14, (4, 4)).astype(np.float32)[row, col]
    brushed = norm01(fbm(s, s, (4, 220), 3, rng))   # escovado horizontal
    n = norm01(fbm(s, s, 8, 6, rng))
    v = norm01(0.45 * n + 0.4 * brushed + 0.15 * fbm(s, s, 60, 4, rng))
    base = grad(v, [(0, (44, 48, 56)), (0.35, (72, 78, 90)),
                    (0.65, (104, 112, 126)), (1, (146, 154, 168))])
    base = shade(base, tint)
    # oxidação azulada do calor + ferrugem
    heat = np.clip((norm01(fbm(s, s, 4, 5, rng)) - 0.6) * 2.6, 0, 1)
    base = mix(base, np.array([74, 84, 140], np.float32), heat * 0.4)
    rust = np.clip((norm01(fbm(s, s, 12, 6, rng)) - 0.64) * 3, 0, 1)
    rust_col = grad(norm01(fbm(s, s, 90, 4, rng)),
                    [(0, (110, 58, 30)), (1, (178, 104, 52))])
    base = mix(base, rust_col, rust * 0.75)
    img = mix(base, np.array([22, 24, 28], np.float32), gap.astype(np.float32))
    img = shade(img, 0.72 + 0.36 * np.clip(dist / 34, 0, 1))
    img = grain(img, rng, 7.5)
    im = to_pil(img)
    d = ImageDraw.Draw(im)
    # arranhões claros e escuros
    for _ in range(340):
        x, y = rng.uniform(0, s, 2)
        ang = rng.normal(0, 0.35) + rng.choice([0, math.pi / 2])
        ln = rng.uniform(30, 240)
        colr = (196, 204, 216) if rng.random() < 0.6 else (40, 44, 52)
        for ox, oy in offsets(x, y, 250, s, s):
            d.line([x + ox, y + oy, x + ox + ln * math.cos(ang),
                    y + oy + ln * math.sin(ang)], fill=colr,
                   width=int(rng.integers(1, 3)))
    # rebites nos cantos de cada placa
    for pr in range(4):
        for pc in range(4):
            for cx in (pc * plate + 52, (pc + 1) * plate - 52):
                for cy in (pr * plate + 52, (pr + 1) * plate - 52):
                    d.ellipse([cx - 20, cy - 20, cx + 20, cy + 20],
                              fill=(30, 32, 38))
                    d.ellipse([cx - 16, cy - 17, cx + 16, cy + 15],
                              fill=(128, 136, 150))
                    d.ellipse([cx - 9, cy - 12, cx + 3, cy - 2],
                              fill=(212, 220, 232))
    HEIGHTS["metal_forja"] = np.clip(
        0.35 + 0.45 * np.clip(dist / 40, 0, 1) + 0.2 * brushed
        - 0.5 * gap, 0, 1)
    save("metal_forja.png", from_pil(im))


def lava(s=2048):
    rng = np.random.default_rng(1616)
    crust = norm01(fbm(s, s, 9, 7, rng))
    fine = norm01(fbm(s, s, 110, 4, rng))
    # veios incandescentes: linhas de nível de dois ruídos
    vein_a = np.exp(-np.abs(fbm(s, s, 5, 6, rng) - 0.5) * 13)
    vein_b = np.exp(-np.abs(fbm(s, s, 11, 6, rng) - 0.5) * 20)
    glow = np.clip(np.maximum(vein_a, vein_b * 0.85), 0, 1)
    # calor difuso ao redor dos veios
    heat = np.clip((norm01(fbm(s, s, 5, 5, rng)) - 0.35) * 1.4, 0, 1) \
        * np.clip(glow * 2.2, 0, 1)
    v = norm01(0.6 * crust + 0.4 * fine)
    base = grad(v, [(0, (16, 14, 16)), (0.4, (38, 32, 34)),
                    (0.75, (64, 52, 50)), (1, (92, 74, 66))])
    # crosta avermelhada perto do calor
    base = mix(base, np.array([96, 34, 22], np.float32), heat * 0.65)
    lava_col = grad(np.clip(glow, 0, 1),
                    [(0, (120, 24, 8)), (0.35, (206, 62, 10)),
                     (0.62, (246, 120, 18)), (0.85, (252, 190, 52)),
                     (1, (255, 246, 196))])
    img = mix(base, lava_col, np.clip(glow * 1.6 - 0.12, 0, 1))
    img = grain(img, rng, 8)
    img = speckle(img, rng, 0.004, (255, 214, 110), 0.8)
    im = to_pil(img)
    d = ImageDraw.Draw(im)
    # bolhas e brasas
    for _ in range(500):
        x, y = rng.uniform(0, s, 2)
        r = rng.uniform(3, 14)
        col = (250, 140, 30) if rng.random() < 0.5 else (52, 42, 40)
        for ox, oy in offsets(x, y, 18, s, s):
            d.ellipse([x + ox - r, y + oy - r * 0.7, x + ox + r,
                       y + oy + r * 0.7], fill=col)
    save("lava.png", from_pil(im))


def palha(s=1024):
    rng = np.random.default_rng(1717)
    base = grad(norm01(fbm(s, s, (6, 30), 5, rng)),
                [(0, (150, 116, 58)), (0.5, (188, 150, 82)),
                 (1, (222, 186, 112))])
    img = grain(base, rng, 8)
    im = to_pil(img)
    d = ImageDraw.Draw(im)
    straw = [(196, 158, 84), (222, 186, 110), (168, 130, 64),
             (238, 206, 138), (146, 112, 54), (208, 172, 96)]
    # feixes verticais levemente inclinados, em camadas
    for _ in range(9000):
        x, y = rng.uniform(0, s, 2)
        ln = rng.uniform(90, 260)
        lean = rng.normal(0, 12)
        col = straw[rng.integers(len(straw))]
        for ox, oy in offsets(x, y, 270, s, s):
            d.line([x + ox, y + oy, x + ox + lean, y + oy + ln], fill=col,
                   width=int(rng.integers(2, 5)))
    # faixas de sobreposição do telhado (sombra + corda de amarração)
    arr = from_pil(im)
    yy = np.arange(s, dtype=np.float32)[:, None]
    band = yy % 256
    shadow = np.exp(-(256 - band) / 22) * np.ones((1, s), np.float32)
    arr = shade(arr, 1 - 0.4 * shadow)
    im = to_pil(arr)
    d = ImageDraw.Draw(im)
    for y in range(0, s, 256):
        d.line([0, y + 238, s, y + 238], fill=(110, 82, 44), width=7)
        d.line([0, y + 234, s, y + 234], fill=(168, 134, 76), width=3)
    save("palha.png", grain(from_pil(im), rng, 7))


def pele(s=1024):
    rng = np.random.default_rng(1818)
    n = norm01(fbm(s, s, 5, 6, rng))
    fine = norm01(fbm(s, s, 120, 3, rng))
    base = grad(norm01(0.62 * n + 0.38 * fine),
                [(0, (196, 146, 116)), (0.4, (220, 172, 140)),
                 (0.75, (238, 196, 164)), (1, (250, 218, 190))])
    # rubor e veias azuladas bem sutis
    blush = np.clip((norm01(fbm(s, s, 4, 5, rng)) - 0.6) * 2.4, 0, 1)
    base = mix(base, np.array([232, 158, 138], np.float32), blush * 0.35)
    vein = np.exp(-np.abs(fbm(s, s, 7, 6, rng) - 0.5) * 30)
    base = mix(base, np.array([150, 158, 196], np.float32),
               np.clip(vein, 0, 1) * 0.22)
    # poros e sardas
    pores = rng.random((s, s)) < 0.012
    base[pores] *= 0.9
    img = grain(base, rng, 5)
    im = to_pil(img)
    d = ImageDraw.Draw(im)
    for _ in range(700):
        x, y = rng.uniform(0, s, 2)
        r = rng.uniform(1.2, 3.4)
        for ox, oy in offsets(x, y, 6, s, s):
            d.ellipse([x + ox - r, y + oy - r, x + ox + r, y + oy + r],
                      fill=(178, 128, 92))
    # linhas finas da pele
    cracks(d, rng, s, s, 26, (206, 160, 128), width=1, step=14)
    save("pele.png", from_pil(im))


def cristal(s=1024):
    rng = np.random.default_rng(1919)
    # facetas de Voronoi periódicas (distância com wrap)
    npts = 90
    pts = rng.uniform(0, s, (npts, 2)).astype(np.float32)
    tone = rng.random(npts).astype(np.float32)
    yy, xx = np.mgrid[0:s, 0:s].astype(np.float32)
    d1 = np.full((s, s), 1e18, np.float32)
    d2 = np.full((s, s), 1e18, np.float32)
    owner = np.zeros((s, s), int)
    for i, (px, py) in enumerate(pts):
        dx = np.minimum(np.abs(xx - px), s - np.abs(xx - px))
        dy = np.minimum(np.abs(yy - py), s - np.abs(yy - py))
        dist = dx * dx + dy * dy
        closer = dist < d1
        d2 = np.where(closer, d1, np.minimum(d2, dist))
        owner = np.where(closer, i, owner)
        d1 = np.minimum(d1, dist)
    edge = np.sqrt(d2) - np.sqrt(d1)
    facet = tone[owner]
    base = grad(facet, [(0, (52, 36, 110)), (0.35, (92, 62, 176)),
                        (0.62, (128, 96, 216)), (0.85, (96, 140, 230)),
                        (1, (168, 196, 252))])
    # brilho interno e arestas claras das facetas
    inner = norm01(fbm(s, s, 9, 6, rng))
    base = shade(base, 0.78 + 0.45 * inner)
    base = mix(base, np.array([226, 236, 255], np.float32),
               np.exp(-edge / 3.2) * 0.85)
    base = mix(base, np.array([30, 22, 70], np.float32),
               np.exp(-np.abs(edge - 9) / 4) * 0.35)
    img = grain(base, rng, 6)
    img = speckle(img, rng, 0.004, (255, 255, 255), 0.95)
    im = to_pil(img)
    d = ImageDraw.Draw(im)
    # cintilações em cruz
    for _ in range(160):
        x, y = rng.uniform(0, s, 2)
        r = rng.uniform(6, 18)
        for ox, oy in offsets(x, y, 22, s, s):
            d.line([x + ox - r, y + oy, x + ox + r, y + oy],
                   fill=(240, 246, 255), width=2)
            d.line([x + ox, y + oy - r, x + ox, y + oy + r],
                   fill=(240, 246, 255), width=2)
    save("cristal.png", from_pil(im))


def pergaminho(s=1024):
    rng = np.random.default_rng(2020)
    n = norm01(fbm(s, s, 5, 7, rng))
    fine = norm01(fbm(s, s, 90, 4, rng))
    base = grad(norm01(0.6 * n + 0.4 * fine),
                [(0, (196, 162, 110)), (0.4, (222, 192, 140)),
                 (0.75, (240, 216, 168)), (1, (250, 234, 196))])
    # manchas de idade e umidade
    stain = np.clip((norm01(fbm(s, s, 4, 6, rng)) - 0.58) * 2.6, 0, 1)
    base = mix(base, np.array([172, 128, 76], np.float32), stain * 0.5)
    ring = np.exp(-np.abs(fbm(s, s, 3, 5, rng) - 0.62) * 16)
    base = mix(base, np.array([150, 106, 60], np.float32),
               np.clip(ring, 0, 1) * 0.4)
    img = grain(base, rng, 6)
    im = to_pil(img)
    d = ImageDraw.Draw(im)
    # fibras do papel
    for _ in range(2600):
        x, y = rng.uniform(0, s, 2)
        ang = rng.uniform(0, math.pi)
        ln = rng.uniform(8, 30)
        col = (226, 200, 152) if rng.random() < 0.5 else (198, 166, 116)
        for ox, oy in offsets(x, y, 34, s, s):
            d.line([x + ox, y + oy, x + ox + ln * math.cos(ang),
                    y + oy + ln * math.sin(ang)], fill=col, width=1)
    ink = (84, 56, 34)
    # círculo mágico central
    cx = cy = s // 2
    for r, wd in ((330, 4), (300, 2), (190, 3)):
        d.ellipse([cx - r, cy - r, cx + r, cy + r], outline=ink, width=wd)
    for k in range(12):
        a = k * math.pi / 6
        d.line([cx + 300 * math.cos(a), cy + 300 * math.sin(a),
                cx + 330 * math.cos(a), cy + 330 * math.sin(a)],
               fill=ink, width=3)
    # estrela de 5 pontas
    star = [(cx + 190 * math.cos(-math.pi / 2 + k * 4 * math.pi / 5),
             cy + 190 * math.sin(-math.pi / 2 + k * 4 * math.pi / 5))
            for k in range(6)]
    d.line(star, fill=ink, width=3)
    # runas: traços angulares em grade ao redor e linhas de escrita
    def rune(x, y, sc=1.0):
        d.line([x, y - 16 * sc, x, y + 16 * sc], fill=ink, width=3)
        for _ in range(int(rng.integers(1, 4))):
            y0 = y + rng.uniform(-14, 8) * sc
            side = rng.choice([-1, 1])
            d.line([x, y0, x + side * 13 * sc, y0 + rng.uniform(-12, 12) * sc],
                   fill=ink, width=3)
    for k in range(24):
        a = k * 2 * math.pi / 24
        rune(cx + 262 * math.cos(a), cy + 262 * math.sin(a), 0.85)
    for row_y in range(70, s - 40, 64):
        x = 60
        while x < s - 80:
            if math.hypot(x - cx, row_y - cy) > 370:
                rune(x, row_y, rng.uniform(0.7, 1.0))
            x += int(rng.uniform(38, 58))
    save("pergaminho.png", from_pil(im))


def ceu_nuvens(w=2048, h=1024):
    rng = np.random.default_rng(2121)
    yy = np.linspace(0, 1, h, dtype=np.float32)[:, None] * np.ones((1, w),
                                                                   np.float32)
    base = grad(yy, [(0, (46, 104, 196)), (0.45, (96, 156, 228)),
                     (0.8, (168, 208, 248)), (1, (222, 240, 252))])
    # nuvens alongadas: fBm anisotrópico com limiar suave, 2 camadas
    for cells, thresh, alpha, tint in (((5, 3), 0.52, 0.95, 1.0),
                                       ((11, 6), 0.56, 0.75, 0.94)):
        n = norm01(fbm(h, w, cells, 6, rng))
        detail = norm01(fbm(h, w, (cells[0] * 6, cells[1] * 6), 4, rng))
        dens = np.clip((0.72 * n + 0.28 * detail - thresh) * 3.4, 0, 1)
        dens = dens ** 1.35
        # sombra azulada na base da nuvem, branco no topo
        cloud_col = grad(np.clip(dens * 1.25, 0, 1),
                         [(0, (176, 198, 232)), (0.5, (226, 238, 252)),
                          (1, (255, 255, 255))]) * tint
        base = mix(base, cloud_col, dens * alpha)
    # véu fino de cirros
    cirrus = np.clip((norm01(fbm(h, w, (3, 14), 5, rng)) - 0.62) * 2.6, 0, 1)
    base = mix(base, np.array([248, 252, 255], np.float32), cirrus * 0.35)
    img = grain(base, rng, 3.2)
    im = to_pil(img).filter(ImageFilter.GaussianBlur(1.1))
    save("ceu_nuvens.png", from_pil(im))


# ---------------------------------------------------------------- normais
def normal_map(name, strength=2.4, size=1024):
    """Normal map tangente (RGB, azul dominante) via Sobel com wrap."""
    hgt = HEIGHTS[name]
    im = Image.fromarray((np.clip(hgt, 0, 1) * 255).astype(np.uint8))
    im = im.resize((size, size), Image.LANCZOS)
    h = np.asarray(im).astype(np.float32) / 255.0
    # Sobel com wrap (np.roll) -> normal também tileável
    tl = np.roll(np.roll(h, 1, 0), 1, 1)
    tc = np.roll(h, 1, 0)
    tr = np.roll(np.roll(h, 1, 0), -1, 1)
    ml = np.roll(h, 1, 1)
    mr = np.roll(h, -1, 1)
    bl = np.roll(np.roll(h, -1, 0), 1, 1)
    bc = np.roll(h, -1, 0)
    br = np.roll(np.roll(h, -1, 0), -1, 1)
    dx = (tr + 2 * mr + br) - (tl + 2 * ml + bl)
    dy = (bl + 2 * bc + br) - (tl + 2 * tc + tr)
    nx, ny, nz = -dx * strength, dy * strength, np.ones_like(h)
    ln = np.sqrt(nx ** 2 + ny ** 2 + nz ** 2)
    rgb = np.stack([(nx / ln * 0.5 + 0.5) * 255,
                    (ny / ln * 0.5 + 0.5) * 255,
                    (nz / ln * 0.5 + 0.5) * 255], -1)
    save(name + "_n.png", rgb)


# ---------------------------------------------------------------- .import
IMPORT_TEMPLATE = """[remap]

importer="texture"
type="CompressedTexture2D"
uid="uid://{uid}"
path="res://.godot/imported/{name}-{hash}.etc2.ctex"
metadata={{"vram_texture": true}}

[deps]

source_file="res://assets/textures/{name}.png"
dest_files=["res://.godot/imported/{name}-{hash}.etc2.ctex"]

[params]

compress/mode=2
compress/high_quality=false
compress/lossy_quality=0.7
compress/hdr_compression=1
compress/normal_map={normal}
compress/channel_pack=0
mipmaps/generate=true
mipmaps/limit=-1
roughness/mode=0
roughness/src_normal=""
process/fix_alpha_border=true
process/premult_alpha=false
process/normal_map_invert_y=false
process/hdr_as_srgb=false
process/hdr_clamp_exposure=false
process/size_limit=0
detect_3d/compress_to=1
"""


def write_imports(names):
    rng = np.random.default_rng(424242)
    alphabet = string.ascii_lowercase + string.digits
    used = set()
    for name in names:
        while True:
            uid = "".join(alphabet[i] for i in rng.integers(0, len(alphabet), 13))
            if uid not in used:
                used.add(uid)
                break
        digest = hashlib.md5(("sumarius/" + name + "/" + uid).encode()).hexdigest()
        text = IMPORT_TEMPLATE.format(
            uid=uid, name=name, hash=digest,
            normal=1 if name.endswith("_n") else 0)
        with open(os.path.join(OUT, name + ".png.import"), "w") as f:
            f.write(text)
    print("imports:", len(names))


def main():
    albedo_2048 = [pedra_castelo, tijolo, marmore, madeira, casca_arvore,
                   telha, grama, caminho_terra, areia, neve, rocha_montanha,
                   folhagem, tecido_tunica, couro, metal_forja, lava]
    for fn in albedo_2048:
        print(fn.__name__)
        fn()
    for fn in (palha, pele, cristal, pergaminho):
        print(fn.__name__)
        fn()
    print("ceu_nuvens")
    ceu_nuvens()
    normals = ["pedra_castelo", "tijolo", "madeira", "telha", "grama",
               "rocha_montanha", "casca_arvore", "couro", "metal_forja",
               "marmore"]
    for name in normals:
        print(name + "_n")
        normal_map(name)
    names = [fn.__name__ for fn in albedo_2048] + \
        ["palha", "pele", "cristal", "pergaminho", "ceu_nuvens"] + \
        [n + "_n" for n in normals]
    assert len(names) == 31, len(names)
    write_imports(names)
    total = 0
    for name in sorted(names):
        path = os.path.join(OUT, name + ".png")
        size = os.path.getsize(path)
        total += size
        with Image.open(path) as im:
            print(f"{name}.png {im.size[0]}x{im.size[1]} {im.mode} "
                  f"{size / 1024:.0f} KB")
    print(f"TOTAL {total / 1024 / 1024:.2f} MB em {len(names)} PNGs")


if __name__ == "__main__":
    main()
