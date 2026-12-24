#!/usr/bin/env python3
"""v3.2 do Sumarius 2D: pixel art fiel ao estilo de jogo de luta 2D + vozes + SFX.

Tudo original, gerado/transformado por código (nenhum asset de terceiros):

1. PIXEL ART (sobrescreve os PNG existentes, mesmas dimensões/modos):
   - sprites/*.png   folhas 3648x256 (19 frames de 192x256): cada frame é
     reduzido para grade baixa 48x64 (média premultiplicada por alfa, sem halo),
     paleta quantizada p/ no máx. 32 cores saturadas (paleta única por folha,
     p/ não cintilar entre frames), alfa quantizado em degraus, contorno preto
     de 1px na grade baixa (borda sólida vira preto, silhueta preservada) e
     ampliação de volta a 192x256 com NEAREST (pixelzão nítido).
   - portraits/*.png 320x320 -> grade 80x80, 32 cores, volta a 320 NEAREST.
   - stages/*.png    1920x1080 -> 480x270, quantização leve (96 cores no fundo,
     64 nas camadas mid/fg, alfa em degraus preservado), volta NEAREST.

2. VOZES assets/vozes/<id>_<tipo>.wav — 25 lutadores x 6 tipos
   (entrada, especial, ultimate, dor, vitoria, derrota) = 150 arquivos.
   Síntese original por formantes: fonte harmônica (glote) com contorno de
   pitch por sílaba, filtro de formantes vocálicos (a/e/i/o/u) via FFT,
   ataques consonantais (sibilante/plosivo/nasal/respiração), envelope por
   sílaba e reverberação curta. Timbre/altura por personagem na tabela VOZES.
   Não é fala inteligível palavra a palavra: soa como grito/frase enfática
   de personagem de jogo de luta. 22050 Hz, mono, 16-bit, normalizado.

3. SFX novos em assets/audio/: sino_torneio, torcida (loopável ~3s),
   carga_crescente, explosao, circulo_magico, vfx_feixe. Mesmo formato.

Uso:  python3 tools/gerar_pixel_vozes.py [--so-pixel|--so-vozes|--so-sfx]
Requer: Pillow + numpy. Faça backup dos PNG antes de rodar (a transformação
de pixel art é destrutiva; rodar de novo sobre o resultado é quase estável,
mas a saturação pode derivar um pouco a cada passada).
"""
import hashlib
import math
import os
import sys
import wave

import numpy as np
from PIL import Image

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
SR = 22050  # mesmo formato dos áudios existentes

ORDEM = ["harry", "ron", "hermione", "ginny", "luna", "neville", "draco",
         "cedric", "fred", "george", "dobby", "sirius", "lupin", "mcgonagall",
         "hagrid", "moody", "umbridge", "lucius", "bellatrix", "snape", "tom",
         "albus_jovem", "dumbledore", "voldemort", "harry_mestre"]
TIPOS_VOZ = ["entrada", "especial", "ultimate", "dor", "vitoria", "derrota"]

# --------------------------------------------------------------------------
# PIXEL ART
# --------------------------------------------------------------------------

def _saturar(rgb, fator=1.35, brilho=1.03):
    """Aumenta saturação (cores vivas de pixel art) num array float HxWx3 0..255."""
    mx = rgb.max(axis=2, keepdims=True)
    mn = rgb.min(axis=2, keepdims=True)
    media = (mx + mn) / 2.0
    return np.clip(media + (rgb - media) * fator, 0, 255) * brilho


def _reduzir_premult(img_rgba, largura, altura):
    """Reduz RGBA com média premultiplicada por alfa (evita halo escuro/claro).

    Retorna (rgb float HxWx3 0..255, alfa float HxW 0..255) na grade baixa.
    """
    arr = np.asarray(img_rgba).astype(np.float64)
    alfa = arr[:, :, 3:4] / 255.0
    premult = np.concatenate([arr[:, :, :3] * alfa, arr[:, :, 3:4]], axis=2)
    pequeno = Image.fromarray(np.clip(premult, 0, 255).astype(np.uint8), "RGBA")
    pequeno = pequeno.resize((largura, altura), Image.BOX)
    p = np.asarray(pequeno).astype(np.float64)
    a = p[:, :, 3]
    rgb = np.zeros_like(p[:, :, :3])
    visivel = a > 1.0
    rgb[visivel] = p[:, :, :3][visivel] / (a[visivel, None] / 255.0)
    return np.clip(rgb, 0, 255), a


def _paleta(rgb, mascara, n_cores):
    """Paleta de até n_cores a partir dos pixels visíveis (median-cut do PIL)."""
    pixels = rgb[mascara].astype(np.uint8)
    if len(pixels) == 0:
        return np.zeros((1, 3), dtype=np.uint8)
    # imagem-tira com os pixels visíveis (amostra p/ não pesar)
    if len(pixels) > 120000:
        passo = len(pixels) // 120000 + 1
        pixels = pixels[::passo]
    tira = Image.fromarray(pixels.reshape(1, -1, 3), "RGB")
    quant = tira.quantize(colors=n_cores, method=Image.MEDIANCUT)
    pal = np.array(quant.getpalette()[: n_cores * 3], dtype=np.uint8).reshape(-1, 3)
    usados = np.unique(np.asarray(quant))
    return pal[usados]


def _aplicar_paleta(rgb, paleta):
    """Mapeia cada pixel p/ a cor mais próxima da paleta (sem dithering)."""
    img = Image.fromarray(np.clip(rgb, 0, 255).astype(np.uint8), "RGB")
    pal_img = Image.new("P", (1, 1))
    # repete a paleta até 256 entradas p/ o PIL não mapear p/ o preenchimento
    rep = np.tile(paleta.astype(np.uint8), (256 // len(paleta) + 1, 1))[:256]
    pal_img.putpalette(rep.reshape(-1).tolist())
    quant = img.quantize(palette=pal_img, dither=Image.NONE)
    return paleta[np.asarray(quant) % len(paleta)].astype(np.float64)


def _quantizar_alfa(alfa, degraus=(0, 64, 128, 192, 255)):
    d = np.array(degraus, dtype=np.float64)
    idx = np.argmin(np.abs(alfa[:, :, None] - d[None, None, :]), axis=2)
    return d[idx]


def pixelizar(img, grade_w, grade_h, n_cores, contorno=False, frames_x=1,
              saturacao=1.35):
    """Transforma uma imagem em pixel art e devolve no tamanho/modo originais."""
    modo_original = img.mode
    rgba = img.convert("RGBA")
    w0, h0 = rgba.size
    rgb, alfa = _reduzir_premult(rgba, grade_w, grade_h)
    rgb = np.clip(_saturar(rgb, saturacao), 0, 255)
    mascara = alfa > 24
    paleta = _paleta(rgb, mascara, n_cores)
    rgb = _aplicar_paleta(rgb, paleta)
    alfa_q = _quantizar_alfa(alfa)
    rgb[alfa_q == 0] = 0

    if contorno:
        # Contorno preto de 1px na grade baixa: pixel sólido encostado em
        # pixel não-sólido vira (quase) preto. Por frame, p/ um frame não
        # contornar o vizinho; borda do frame não força contorno (replica).
        fw = grade_w // frames_x
        solido = (alfa_q >= 160).reshape(grade_h, frames_x, fw)
        vizinho_vazio = np.zeros_like(solido)
        vizinho_vazio[:, :, 1:] |= ~solido[:, :, :-1]
        vizinho_vazio[:, :, :-1] |= ~solido[:, :, 1:]
        vizinho_vazio[1:, :, :] |= ~solido[:-1, :, :]
        vizinho_vazio[:-1, :, :] |= ~solido[1:, :, :]
        borda = (solido & vizinho_vazio).reshape(grade_h, grade_w)
        rgb[borda] = (12, 10, 16)

    pequeno = Image.fromarray(
        np.dstack([rgb, alfa_q]).astype(np.uint8), "RGBA")
    grande = pequeno.resize((w0, h0), Image.NEAREST)
    return grande.convert(modo_original) if modo_original != "RGBA" else grande


def fazer_pixel():
    feitos = {"sprites": 0, "portraits": 0, "stages": 0}
    pasta = os.path.join(ROOT, "assets", "sprites")
    for nome in sorted(os.listdir(pasta)):
        if not nome.endswith(".png"):
            continue
        caminho = os.path.join(pasta, nome)
        with Image.open(caminho) as img:
            assert img.size == (3648, 256), (nome, img.size)
            novo = pixelizar(img, 19 * 48, 64, 32, contorno=True, frames_x=19)
        novo.save(caminho, optimize=True)
        feitos["sprites"] += 1

    pasta = os.path.join(ROOT, "assets", "portraits")
    for nome in sorted(os.listdir(pasta)):
        if not nome.endswith(".png"):
            continue
        caminho = os.path.join(pasta, nome)
        with Image.open(caminho) as img:
            assert img.size == (320, 320), (nome, img.size)
            novo = pixelizar(img, 80, 80, 32, saturacao=1.25)
        novo.save(caminho, optimize=True)
        feitos["portraits"] += 1

    pasta = os.path.join(ROOT, "assets", "stages")
    for nome in sorted(os.listdir(pasta)):
        if not nome.endswith(".png"):
            continue
        caminho = os.path.join(pasta, nome)
        camada = nome.endswith(("_mid.png", "_fg.png"))
        with Image.open(caminho) as img:
            assert img.size == (1920, 1080), (nome, img.size)
            novo = pixelizar(img, 480, 270, 64 if camada else 96,
                             saturacao=1.18)
        novo.save(caminho, optimize=True)
        feitos["stages"] += 1
    print("pixel art:", feitos)
    return feitos

# --------------------------------------------------------------------------
# SÍNTESE DE VOZ POR FORMANTES
# --------------------------------------------------------------------------

# id: (f0 base Hz, escala de formantes, respiração 0..1, aspereza 0..1,
#      brilho harmônico, ritmo)  — grave: hagrid/voldemort/snape/dumbledore;
# aguda: dobby/hermione/luna/ginny/umbridge; etc.
VOZES = {
    "harry":        (165, 1.00, 0.10, 0.15, 1.00, 1.00),
    "ron":          (155, 0.98, 0.12, 0.20, 0.95, 1.05),
    "hermione":     (235, 1.12, 0.06, 0.05, 1.10, 1.15),
    "ginny":        (250, 1.14, 0.08, 0.10, 1.10, 1.10),
    "luna":         (255, 1.10, 0.30, 0.00, 0.85, 0.85),
    "neville":      (150, 0.97, 0.14, 0.15, 0.90, 0.95),
    "draco":        (160, 1.02, 0.08, 0.10, 1.15, 1.00),   # nasal, arrogante
    "cedric":       (145, 0.96, 0.08, 0.08, 1.00, 1.00),
    "fred":         (178, 1.00, 0.10, 0.18, 1.05, 1.18),
    "george":       (168, 0.99, 0.10, 0.18, 1.00, 1.12),
    "dobby":        (345, 1.35, 0.18, 0.25, 1.20, 1.25),   # agudíssimo
    "sirius":       (120, 0.92, 0.16, 0.40, 0.95, 1.00),
    "lupin":        (125, 0.93, 0.22, 0.18, 0.85, 0.92),
    "mcgonagall":   (205, 0.98, 0.05, 0.12, 1.05, 0.95),   # severa
    "hagrid":       (78,  0.78, 0.14, 0.45, 0.85, 0.88),   # gravíssimo, enorme
    "moody":        (95,  0.86, 0.20, 0.65, 0.90, 0.95),   # rosnado
    "umbridge":     (300, 1.22, 0.10, 0.05, 1.25, 1.05),   # doce e estridente
    "lucius":       (110, 0.90, 0.06, 0.08, 1.10, 0.90),   # frio
    "bellatrix":    (262, 1.08, 0.16, 0.35, 1.20, 1.12),   # selvagem
    "snape":        (92,  0.88, 0.18, 0.22, 0.95, 0.82),   # grave, lento, nasal
    "tom":          (140, 0.96, 0.10, 0.12, 1.08, 0.95),
    "albus_jovem":  (150, 0.96, 0.08, 0.08, 1.00, 0.98),
    "dumbledore":   (88,  0.84, 0.16, 0.15, 0.88, 0.85),   # grave e quente
    "voldemort":    (82,  0.86, 0.38, 0.30, 1.05, 0.88),   # grave, sibilante
    "harry_mestre": (135, 0.95, 0.08, 0.12, 1.02, 0.98),
}

# formantes (F1, F2, F3) Hz + ganhos relativos das vogais
VOGAIS = {
    "a": ((730, 1090, 2440), (1.0, 0.55, 0.25)),
    "e": ((530, 1840, 2480), (0.9, 0.65, 0.30)),
    "i": ((270, 2290, 3010), (0.75, 0.70, 0.35)),
    "o": ((570, 840, 2410), (1.0, 0.50, 0.20)),
    "u": ((300, 870, 2240), (0.85, 0.45, 0.15)),
}

# prosódia por tipo: (nº sílabas, duração total aprox. s, curva de pitch em
# semitons por sílaba (interpolada), volume, reverberação)
PROSODIA = {
    "entrada":  (5, 1.05, [0, 2, 4, 3, 0], 0.90, 0.16),
    "especial": (3, 0.50, [2, 5, 8], 1.00, 0.10),
    "ultimate": (4, 0.78, [0, 4, 7, 10], 1.00, 0.30),
    "dor":      (1, 0.25, [3, -2], 0.95, 0.05),
    "vitoria":  (4, 1.10, [0, 3, 5, 7], 0.92, 0.18),
    "derrota":  (4, 1.05, [2, 0, -3, -6], 0.70, 0.14),
}


def _rng(*chaves):
    semente = int(hashlib.md5("|".join(chaves).encode()).hexdigest()[:8], 16)
    return np.random.default_rng(semente)


def _filtrar_fft(sinal, resposta):
    """Aplica resposta em frequência (função de Hz -> ganho) via FFT."""
    espectro = np.fft.rfft(sinal)
    freqs = np.fft.rfftfreq(len(sinal), 1.0 / SR)
    return np.fft.irfft(espectro * resposta(freqs), len(sinal))


def _silaba(rng, dur, f0_ini, f0_fim, vogal, escala_form, respiracao,
            aspereza, brilho, ataque):
    """Uma sílaba: ataque consonantal + vogal com formantes e envelope."""
    dur_ataque = {"s": 0.055, "h": 0.045, "p": 0.035, "m": 0.06}.get(ataque, 0.0)
    n = max(64, int(max(0.04, dur - dur_ataque) * SR))
    t = np.arange(n) / SR
    # contorno de pitch com vibrato leve e jitter conforme aspereza
    f0 = np.linspace(f0_ini, f0_fim, n)
    f0 *= 1.0 + 0.012 * np.sin(2 * math.pi * 5.5 * t)
    if aspereza > 0.02:
        jitter = np.convolve(rng.standard_normal(n), np.ones(24) / 24,
                             mode="same")
        f0 *= 1.0 + aspereza * 0.05 * jitter
    fase = 2 * math.pi * np.cumsum(f0) / SR
    # fonte glótica: pilha de harmônicos com queda espectral
    fonte = np.zeros(n)
    k = 1
    while k * min(f0_ini, f0_fim) < 7500 and k <= 60:
        fonte += np.sin(k * fase + 0.3 * k) / (k ** (1.15 / brilho))
        k += 1
    # filtro de formantes da vogal (resposta suave em log-frequência)
    formantes, ganhos = VOGAIS[vogal]

    def resposta(freqs):
        f = np.maximum(freqs, 20.0)
        h = np.full_like(f, 0.06)
        for fc, g in zip(formantes, ganhos):
            h += g * np.exp(-0.5 * (np.log2(f / (fc * escala_form)) / 0.32) ** 2)
        h *= 1.0 / (1.0 + (f / 5200.0) ** 2)          # teto de brilho
        return h
    voz = _filtrar_fft(fonte, resposta)
    # respiração/chiado misturado (voldemort, luna...)
    if respiracao > 0.01:
        ruido = rng.standard_normal(n)
        ruido = _filtrar_fft(ruido, lambda f: (f / (f + 900.0)) *
                             np.exp(-np.maximum(f - 6500, 0) / 2500.0))
        voz = voz + respiracao * 0.55 * ruido / (np.max(np.abs(ruido)) + 1e-9) \
            * (np.max(np.abs(voz)) + 1e-9)
    # envelope da sílaba (ataque rápido, sustentação, queda)
    env = np.ones(n)
    a = max(8, int(0.018 * SR))
    r = max(16, int(0.35 * n))
    env[:a] = np.linspace(0, 1, a) ** 1.5
    env[-r:] *= np.linspace(1, 0.12, r) ** 1.3
    voz *= env

    # ataque consonantal curto antes da vogal
    if ataque == "s":        # sibilante
        m = int(0.055 * SR)
        ruido = _filtrar_fft(rng.standard_normal(m),
                             lambda f: (f / (f + 3200.0)) ** 2)
        ruido *= np.linspace(0.2, 1, m) * np.linspace(1, 0.4, m)
        pre = 0.5 * ruido / (np.max(np.abs(ruido)) + 1e-9)
    elif ataque == "h":      # aspiração
        m = int(0.045 * SR)
        ruido = _filtrar_fft(rng.standard_normal(m),
                             lambda f: np.exp(-0.5 * (np.log2(np.maximum(f, 20) / 1100) / 0.7) ** 2))
        ruido *= np.linspace(0, 1, m)
        pre = 0.35 * ruido / (np.max(np.abs(ruido)) + 1e-9)
    elif ataque == "p":      # plosivo: estalo grave + silêncio breve
        m = int(0.035 * SR)
        ruido = _filtrar_fft(rng.standard_normal(m),
                             lambda f: 1.0 / (1.0 + (f / 900.0) ** 2))
        ruido *= np.exp(-np.arange(m) / (0.006 * SR))
        pre = 0.7 * ruido / (np.max(np.abs(ruido)) + 1e-9)
    elif ataque == "m":      # nasal: murmúrio grave
        m = int(0.06 * SR)
        tt = np.arange(m) / SR
        pre = 0.4 * np.sin(2 * math.pi * f0_ini * tt) * np.linspace(0.3, 1, m)
        pre = _filtrar_fft(pre, lambda f: 1.0 / (1.0 + (f / 500.0) ** 2))
    else:
        pre = np.zeros(0)
    if len(pre):
        # normaliza o ataque em relação ao pico da vogal
        pre = pre * (np.max(np.abs(voz)) + 1e-9)
        return np.concatenate([pre, voz])
    return voz


def _reverb(sinal, quantidade):
    if quantidade <= 0:
        return sinal
    saida = sinal.copy()
    for atraso_ms, ganho in ((31, 0.5), (57, 0.34), (93, 0.22), (141, 0.13)):
        d = int(atraso_ms * SR / 1000)
        saida[d:] += quantidade * ganho * sinal[:-d]
    return saida


def gerar_voz(personagem, tipo):
    f0_base, escala, respiracao, aspereza, brilho, ritmo = VOZES[personagem]
    n_sil, dur_total, curva, volume, reverb = PROSODIA[tipo]
    rng = _rng(personagem, tipo)
    dur_total *= float(rng.uniform(0.94, 1.06)) / math.sqrt(ritmo)
    if tipo == "derrota":
        respiracao = min(1.0, respiracao + 0.18)
    if tipo == "dor":
        aspereza = min(1.0, aspereza + 0.25)
    # vogais/ataques pseudo-silábicos determinísticos por personagem+tipo
    vogais = list("aeiou")
    pesos = {"a": 3, "e": 3, "i": 2, "o": 2, "u": 1}
    pool_v = [v for v in vogais for _ in range(pesos[v])]
    if tipo == "dor":
        pool_v = ["a", "o", "a", "e"]
    ataques_pool = ["", "", "h", "p", "m", "s", ""]
    if personagem in ("voldemort", "snape", "draco", "lucius"):
        ataques_pool += ["s", "s"]
    # durações por sílaba (última mais longa, exceto dor)
    pesos_dur = rng.uniform(0.8, 1.15, n_sil)
    if n_sil > 1:
        pesos_dur[-1] *= 1.55
    gap = 0.028 if tipo != "derrota" else 0.05
    util = dur_total - gap * (n_sil - 1)
    duracoes = util * pesos_dur / pesos_dur.sum()
    curva = np.interp(np.linspace(0, len(curva) - 1, n_sil),
                      np.arange(len(curva)), curva)
    partes = []
    for i in range(n_sil):
        # excursão de pitch maior p/ personagens "selvagens"
        excursao = 1.0 + (0.5 if personagem == "bellatrix" else 0.0)
        semi = curva[i] * excursao + rng.uniform(-0.7, 0.7)
        f0_ini = f0_base * 2 ** (semi / 12.0)
        semi_fim = semi + (rng.uniform(-1.5, 1.5) if tipo != "dor" else -5.0)
        f0_fim = f0_base * 2 ** (semi_fim / 12.0)
        amp = volume * (0.82 + 0.18 * i / max(1, n_sil - 1))
        if tipo == "derrota":
            amp = volume * (1.0 - 0.35 * i / max(1, n_sil - 1))
        sil = _silaba(rng, duracoes[i], f0_ini, f0_fim,
                      pool_v[rng.integers(len(pool_v))], escala, respiracao,
                      aspereza, brilho,
                      ataques_pool[rng.integers(len(ataques_pool))])
        pico = np.max(np.abs(sil)) + 1e-9
        partes.append(amp * sil / pico)
        if i < n_sil - 1:
            partes.append(np.zeros(int(gap * SR)))
    sinal = np.concatenate(partes)
    sinal = _reverb(sinal, reverb)
    # fade-out final curtinho anti-clique
    m = int(0.012 * SR)
    sinal[-m:] *= np.linspace(1, 0, m)
    return _normalizar(sinal, 0.88)


def _normalizar(sinal, pico_alvo=0.88):
    pico = np.max(np.abs(sinal))
    if pico > 0:
        sinal = sinal * (pico_alvo / pico)
    return sinal


def salvar_wav(caminho, sinal):
    os.makedirs(os.path.dirname(caminho), exist_ok=True)
    dados = (np.clip(sinal, -1, 1) * 32767).astype("<i2").tobytes()
    with wave.open(caminho, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(dados)


def fazer_vozes():
    pasta = os.path.join(ROOT, "assets", "vozes")
    n = 0
    for personagem in ORDEM:
        for tipo in TIPOS_VOZ:
            salvar_wav(os.path.join(pasta, f"{personagem}_{tipo}.wav"),
                       gerar_voz(personagem, tipo))
            n += 1
    print("vozes:", n)
    return n

# --------------------------------------------------------------------------
# SFX NOVOS
# --------------------------------------------------------------------------

def _ruido_filtrado(rng, n, resposta):
    ruido = rng.standard_normal(n)
    saida = _filtrar_fft(ruido, resposta)
    return saida / (np.max(np.abs(saida)) + 1e-9)


def sfx_sino_torneio():
    """Três badaladas de sino (parciais inarmônicos), a última mais forte."""
    rng = _rng("sino")
    dur = 2.0
    sinal = np.zeros(int(dur * SR))
    for inicio, base, ganho in ((0.0, 660, 0.55), (0.42, 660, 0.7),
                                (0.84, 880, 1.0)):
        m = int(1.1 * SR)
        t = np.arange(m) / SR
        sino = np.zeros(m)
        for razao, g, dec in ((1.0, 1.0, 2.6), (2.02, 0.6, 3.4), (2.74, 0.45, 4.5),
                              (3.76, 0.3, 6.0), (5.4, 0.16, 8.0)):
            sino += g * np.sin(2 * math.pi * base * razao * t +
                               rng.uniform(0, 6.28)) * np.exp(-dec * t)
        sino *= 1 - np.exp(-t / 0.002)
        i = int(inicio * SR)
        sinal[i:i + m] += ganho * sino[:len(sinal) - i]
    return _normalizar(_reverb(sinal, 0.12), 0.9)


def sfx_torcida():
    """Torcida loopável ~3s: murmúrio (ruído de fase aleatória = periódico,
    logo sem clique no loop) + palmas com cauda circular."""
    rng = _rng("torcida")
    n = int(3.0 * SR)
    freqs = np.fft.rfftfreq(n, 1.0 / SR)
    f = np.maximum(freqs, 20.0)
    forma = np.exp(-0.5 * (np.log2(f / 750.0) / 1.05) ** 2)      # corpo da multidão
    forma += 0.35 * np.exp(-0.5 * (np.log2(f / 2400.0) / 0.8) ** 2)
    fases = rng.uniform(0, 2 * math.pi, len(freqs))
    murmuro = np.fft.irfft(forma * np.exp(1j * fases), n)
    murmuro /= np.max(np.abs(murmuro))
    # ondulação lenta também periódica (2 ciclos no loop)
    t = np.arange(n) / SR
    murmuro *= 0.78 + 0.22 * np.sin(2 * math.pi * 2 * t / 3.0 + 0.7) \
        * np.sin(2 * math.pi * 1 * t / 3.0)
    sinal = 0.62 * murmuro
    # palmas: estalos curtos em rajadas, somados circularmente (loop perfeito)
    for _ in range(46):
        centro = int(rng.uniform(0, n))
        m = int(0.045 * SR)
        palma = _ruido_filtrado(rng, m, lambda fr: np.exp(
            -0.5 * (np.log2(np.maximum(fr, 20) / 1700.0) / 0.75) ** 2))
        palma *= np.exp(-np.arange(m) / (0.009 * SR))
        palma *= rng.uniform(0.25, 0.6)
        idx = (centro + np.arange(m)) % n
        sinal[idx] += palma
    # assobios esparsos também circulares
    for _ in range(3):
        centro = int(rng.uniform(0, n))
        m = int(0.28 * SR)
        tt = np.arange(m) / SR
        apito = 0.10 * np.sin(2 * math.pi * (2150 + 130 * np.sin(2 * math.pi * 22 * tt)) * tt)
        apito *= np.sin(math.pi * np.arange(m) / m) ** 2
        idx = (centro + np.arange(m)) % n
        sinal[idx] += apito
    return _normalizar(sinal, 0.85)


def sfx_carga_crescente():
    """Carga de energia ~1.2s: pitch subindo com trêmolo acelerando."""
    rng = _rng("carga")
    dur = 1.2
    n = int(dur * SR)
    t = np.arange(n) / SR
    prog = t / dur
    freq = 140 * (980 / 140) ** prog
    fase = 2 * math.pi * np.cumsum(freq) / SR
    sinal = (np.sin(fase) + 0.5 * np.sin(2 * fase) + 0.28 * np.sin(3 * fase)
             + 0.14 * np.sin(5 * fase))
    sinal *= 0.75 + 0.25 * np.sin(2 * math.pi * (6 + 26 * prog) * t)
    ruido = _ruido_filtrado(rng, n, lambda f: np.exp(
        -0.5 * (np.log2(np.maximum(f, 20) / 2600.0) / 0.9) ** 2))
    sinal = sinal / 1.92 + 0.22 * prog ** 2 * ruido
    sinal *= (0.12 + 0.88 * prog ** 1.4) * np.minimum(1, (dur - t) / 0.03)
    return _normalizar(sinal, 0.9)


def sfx_explosao():
    """Explosão: estalo inicial + ruído grave varrendo p/ baixo + sub."""
    rng = _rng("explosao")
    dur = 1.1
    n = int(dur * SR)
    t = np.arange(n) / SR
    # ruído com corte caindo: filtra em janelas sobrepostas simples via
    # dois ruídos (agudo no início, grave no fim) cruzados
    agudo = _ruido_filtrado(rng, n, lambda f: 1.0 / (1.0 + (f / 5200.0) ** 2))
    grave = _ruido_filtrado(rng, n, lambda f: 1.0 / (1.0 + (f / 380.0) ** 2))
    sinal = agudo * np.exp(-t / 0.09) + 1.15 * grave * np.exp(-t / 0.34)
    sub_freq = 125 * np.exp(-t / 0.30) + 34
    sinal += 0.9 * np.sin(2 * math.pi * np.cumsum(sub_freq) / SR) * np.exp(-t / 0.42)
    sinal *= 1 - np.exp(-t / 0.0015)
    return _normalizar(sinal, 0.95)


def sfx_circulo_magico():
    """Círculo mágico: arpejo de sininhos harmônicos + brilho cintilante."""
    rng = _rng("circulo")
    dur = 1.3
    sinal = np.zeros(int(dur * SR))
    notas = [523.25, 659.25, 783.99, 1046.5, 1318.5, 1568.0]  # dó maior subindo
    for i, freq in enumerate(notas):
        inicio = int(i * 0.11 * SR)
        m = int(0.75 * SR)
        t = np.arange(m) / SR
        sino = (np.sin(2 * math.pi * freq * t)
                + 0.45 * np.sin(2 * math.pi * freq * 2.01 * t)
                + 0.18 * np.sin(2 * math.pi * freq * 3.02 * t))
        sino *= np.exp(-t / 0.30) * (1 - np.exp(-t / 0.003))
        trecho = sinal[inicio:inicio + m]
        sinal[inicio:inicio + m] += 0.5 * sino[:len(trecho)]
    n = len(sinal)
    t = np.arange(n) / SR
    brilho = _ruido_filtrado(rng, n, lambda f: (f / (f + 5200.0)) ** 2)
    brilho *= (0.5 + 0.5 * np.sin(2 * math.pi * 13 * t)) * np.sin(math.pi * t / dur) ** 1.5
    sinal += 0.16 * brilho
    # zumbido grave de fundo do círculo
    sinal += 0.10 * np.sin(2 * math.pi * 130.8 * t) * np.sin(math.pi * t / dur)
    return _normalizar(_reverb(sinal, 0.22), 0.88)


def sfx_vfx_feixe():
    """Feixe de energia: zumbido serrilhado com vibrato + chiado + zap."""
    rng = _rng("feixe")
    dur = 0.75
    n = int(dur * SR)
    t = np.arange(n) / SR
    freq = 320 + 90 * np.sin(2 * math.pi * 31 * t) + 260 * np.exp(-t / 0.05)
    fase = 2 * math.pi * np.cumsum(freq) / SR
    serra = np.zeros(n)
    for k in range(1, 14):
        serra += np.sin(k * fase) / k
    serra *= 0.55
    chiado = _ruido_filtrado(rng, n, lambda f: np.exp(
        -0.5 * (np.log2(np.maximum(f, 20) / 3400.0) / 0.85) ** 2))
    env = np.minimum(1, t / 0.012) * np.minimum(1, np.maximum(0, dur - t) / 0.14)
    sinal = (serra + 0.38 * chiado) * env
    # zap de disparo no início
    m = int(0.09 * SR)
    zap_t = np.arange(m) / SR
    zap = np.sin(2 * math.pi * np.cumsum(2400 * np.exp(-zap_t / 0.03) + 500) / SR)
    sinal[:m] += 0.45 * zap * np.exp(-zap_t / 0.035)
    return _normalizar(sinal, 0.9)


SFX = {
    "sino_torneio.wav": sfx_sino_torneio,
    "torcida.wav": sfx_torcida,
    "carga_crescente.wav": sfx_carga_crescente,
    "explosao.wav": sfx_explosao,
    "circulo_magico.wav": sfx_circulo_magico,
    "vfx_feixe.wav": sfx_vfx_feixe,
}


def fazer_sfx():
    pasta = os.path.join(ROOT, "assets", "audio")
    for nome, func in SFX.items():
        salvar_wav(os.path.join(pasta, nome), func())
    print("sfx novos:", len(SFX))
    return len(SFX)


if __name__ == "__main__":
    args = sys.argv[1:]
    if not args or "--so-pixel" in args:
        fazer_pixel()
    if not args or "--so-vozes" in args:
        fazer_vozes()
    if not args or "--so-sfx" in args:
        fazer_sfx()
    print("pronto.")
