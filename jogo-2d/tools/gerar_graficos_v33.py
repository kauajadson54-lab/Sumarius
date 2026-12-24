#!/usr/bin/env python3
"""v3.3 do Sumarius 2D: gráficos mais inspirados em jogo de luta 2D anime.

Arte 100% original gerada por código (nenhum asset de terceiros). Reaproveita
o desenho de `gerar_assets.py` (poses, identidade de cada personagem, cenários
em 3 camadas) e aplica um acabamento novo, mantendo nomes/formatos/dimensões:

1. SPRITES assets/sprites/<id>.png — folhas 3648x256 (19 frames de 192x256):
   render suave -> cel-shading (luminância em degraus, 3-4 tons por cor) ->
   rim light quente na borda superior/esquerda -> pixel art em grade FINA
   96x128 por frame (2px por pixel; a v3.2 usava 48x64), paleta de 56 cores
   saturadas por folha, contorno preto de 1px na grade, NEAREST. Mais detalhe
   de cabelo/olhos/robe sem perder o pixel nítido.
2. RETRATOS assets/portraits/<id>.png — 320x320, grade 160x160, cel + saturação.
3. CENÁRIOS assets/stages/<id>{,_mid,_fg}.png — 1920x1080 em 3 camadas:
   fundo com céu em faixas cel, cores vibrantes, luz superior, sombra de arena
   no chão (destaca os lutadores) e grade 640x360; camadas mid/fg com
   contraste/saturação e a mesma grade (alfa preservado em degraus).

NÃO toca em assets/audio nem assets/vozes.
Uso: python3 tools/gerar_graficos_v33.py [--so-sprites|--so-retratos|--so-cenarios]
Requer: Pillow + numpy. Determinístico (sementes fixas nos geradores base).
"""
import os
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import gerar_assets as ga
from gerar_pixel_vozes import pixelizar

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))


# --------------------------------------------------------------------------
# acabamento cel / rim light
# --------------------------------------------------------------------------

def cel_shading(img_rgba, degraus=7, forca=0.85):
    """Quantiza a luminância em degraus (cel 3-4 tons por cor), mantendo o matiz."""
    arr = np.asarray(img_rgba.convert("RGBA")).astype(np.float64)
    rgb, alfa = arr[:, :, :3], arr[:, :, 3:4]
    lum = (0.299 * rgb[:, :, 0] + 0.587 * rgb[:, :, 1] + 0.114 * rgb[:, :, 2])
    passo = 255.0 / degraus
    lum_q = np.clip(np.round(lum / passo) * passo, 8, 255)
    fator = (1.0 - forca) + forca * (lum_q / np.maximum(lum, 1.0))
    rgb = np.clip(rgb * fator[:, :, None], 0, 255)
    return Image.fromarray(np.dstack([rgb, alfa]).astype(np.uint8), "RGBA")


def rim_light(img_rgba, cor=(255, 226, 170), forca=0.55):
    """Luz de contorno quente onde a silhueta encosta no vazio (topo/esquerda)."""
    arr = np.asarray(img_rgba.convert("RGBA")).astype(np.float64)
    alfa = arr[:, :, 3]
    solido = alfa > 160
    vizinho_vazio = np.zeros_like(solido)
    vizinho_vazio[1:, :] |= ~solido[:-1, :]      # vazio acima
    vizinho_vazio[:, 1:] |= ~solido[:, :-1]      # vazio à esquerda
    borda = solido & vizinho_vazio
    rgb = arr[:, :, :3]
    alvo = np.array(cor, dtype=np.float64)
    rgb[borda] = rgb[borda] * (1 - forca) + alvo * forca
    return Image.fromarray(np.dstack([rgb, arr[:, :, 3:4]]).astype(np.uint8), "RGBA")


def contraste(img_rgba, fator=1.08, brilho=1.02):
    arr = np.asarray(img_rgba.convert("RGBA")).astype(np.float64)
    rgb = np.clip((arr[:, :, :3] - 128.0) * fator + 128.0, 0, 255) * brilho
    return Image.fromarray(
        np.dstack([np.clip(rgb, 0, 255), arr[:, :, 3:4]]).astype(np.uint8), "RGBA")


# --------------------------------------------------------------------------
# sprites e retratos
# --------------------------------------------------------------------------

def fazer_sprites():
    pasta = os.path.join(ROOT, "assets", "sprites")
    os.makedirs(pasta, exist_ok=True)
    for cid in ga.CHARS:
        folha = Image.new("RGBA", (192 * len(ga.POSES), 256), (0, 0, 0, 0))
        for i, pose in enumerate(ga.POSES):
            frame = ga.render_pose(cid, pose)
            frame = rim_light(cel_shading(frame, degraus=7))
            folha.alpha_composite(frame, (i * 192, 0))
        # grade fina 96x128/frame (pixel de 2px), paleta única p/ não cintilar
        folha = pixelizar(folha, 19 * 96, 128, 56, contorno=True,
                          frames_x=19, saturacao=1.42)
        folha.save(os.path.join(pasta, cid + ".png"), optimize=True)
    print("sprites v3.3:", len(ga.CHARS), "folhas 3648x256 (grade 96x128/frame)")


def fazer_retratos():
    pasta = os.path.join(ROOT, "assets", "portraits")
    os.makedirs(pasta, exist_ok=True)
    for cid in ga.CHARS:
        ga._portrait(cid)  # salva o retrato suave 320x320
        caminho = os.path.join(pasta, cid + ".png")
        with Image.open(caminho) as img:
            novo = cel_shading(img.convert("RGBA"), degraus=9, forca=0.7)
        novo = pixelizar(novo, 160, 160, 64, saturacao=1.3)
        novo.convert("RGB").save(caminho, optimize=True)
    print("retratos v3.3:", len(ga.CHARS), "320x320 (grade 160x160)")


# --------------------------------------------------------------------------
# cenários
# --------------------------------------------------------------------------

def _luz_e_sombra_arena(bg):
    """Luz suave de cima + sombra elíptica da arena no chão (lutadores destacam)."""
    w, h = bg.size
    luz = Image.new("RGBA", (1, h), (0, 0, 0, 0))
    for y in range(h):
        a = int(46 * max(0.0, 1.0 - y / (h * 0.75)))
        luz.putpixel((0, y), (255, 240, 200, a))
    bg.alpha_composite(luz.resize((w, h)))
    sombra = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(sombra)
    d.ellipse([w * 0.08, h * 0.845, w * 0.92, h * 0.965], fill=(8, 6, 20, 74))
    d.ellipse([w * 0.2, h * 0.865, w * 0.8, h * 0.945], fill=(8, 6, 20, 52))
    bg.alpha_composite(sombra.filter(ImageFilter.GaussianBlur(26)))
    return bg


def fazer_cenarios():
    pasta = os.path.join(ROOT, "assets", "stages")
    os.makedirs(pasta, exist_ok=True)
    for st in ga.STAGES:
        bg, mid, fg = ga.STAGE_FN[st]()
        bg = _luz_e_sombra_arena(bg.convert("RGBA"))
        bg = contraste(cel_shading(bg, degraus=13, forca=0.62), 1.07, 1.03)
        bg = pixelizar(bg, 640, 360, 128, saturacao=1.3)
        bg.convert("RGB").save(os.path.join(pasta, st + ".png"), optimize=True)
        for camada, sufixo in ((mid, "_mid"), (fg, "_fg")):
            camada = contraste(cel_shading(camada.convert("RGBA"), degraus=11,
                                            forca=0.6), 1.08, 1.02)
            camada = pixelizar(camada, 640, 360, 96, saturacao=1.28)
            camada.save(os.path.join(pasta, st + sufixo + ".png"), optimize=True)
    print("cenários v3.3:", len(ga.STAGES), "x3 camadas 1920x1080 (grade 640x360)")


if __name__ == "__main__":
    args = sys.argv[1:]
    if not args or "--so-sprites" in args:
        fazer_sprites()
    if not args or "--so-retratos" in args:
        fazer_retratos()
    if not args or "--so-cenarios" in args:
        fazer_cenarios()
