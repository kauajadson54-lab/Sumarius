#!/usr/bin/env python3
"""v3.4 do Sumarius 2D: assets de UI originais + acabamento gráfico.

Arte 100% original gerada por código (Pillow + numpy), apenas inspirada no
estilo arcade de jogos de luta 2D (menu com modos, seleção com stats, HUD com
botões circulares). Nenhum sprite/UI/ícone copiado de outro jogo e nenhum
asset oficial de franquia alguma.

O que este script faz, nesta ordem (reproduzível e idempotente: a base v3.3 é
sempre regenerada do zero antes do acabamento, então rodar de novo produz os
mesmos arquivos):

1. UI em assets/ui/ (RGBA, fundo transparente fora da forma):
   - Placas de botão 9-patch 240x96 (margens sugeridas p/ o Godot: 30 px nos
     lados, 26 px em cima/baixo): degradê vivo, gloss superior, borda externa
     escura + borda interna clara/dourada, sombra interna inferior, cantos
     arredondados. Variantes e versão _pressionado (mais clara, gloss menor):
       botao_vermelho.png, botao_azul.png, botao_roxo.png, botao_verde.png,
       botao_dourado.png, botao_teal.png, botao_cinza.png, botao_escuro.png
       (+ botao_<cor>_pressionado.png para cada uma)
   - painel.png 320x240 9-patch (margens sugeridas: 34 px): painel escuro
     azulado, moldura dourada dupla, cantos decorados com losangos.
   - Botões circulares de luta 160x160 (degradê, anel claro/dourado, gloss):
       circulo_vermelho.png, circulo_azul.png, circulo_roxo.png,
       circulo_verde.png, circulo_dourado.png, circulo_cinza.png
       (+ circulo_<cor>_pressionado.png, mais claros)
   - Ícones 128x128 transparentes, contorno escuro, desenhados por código:
       icone_espadas.png, icone_livro.png, icone_infinito.png,
       icone_trofeu.png, icone_alvo.png, icone_loja.png,
       icone_engrenagem.png, icone_globo.png, icone_chave_inglesa.png,
       icone_moeda.png, icone_estrela.png, icone_punho.png,
       icone_explosao.png, icone_escudo.png, icone_raio.png,
       icone_energia.png, icone_seta_esq.png, icone_seta_dir.png,
       icone_seta_cima.png, icone_pausa.png, icone_varinha.png,
       icone_coracao.png, icone_cadeado.png, icone_voltar.png
   - brilho.png 256x256: brilho radial suave (aura/glow atrás de botões).
   - faixa_titulo.png 640x128: faixa/placa de título com pontas dobradas
     (centro esticável; margens 9-patch sugeridas: 90 px nos lados).

2. Acabamento v3.4 sobre a base regenerada por gerar_graficos_v33.py
   (import; sprites/retratos/cenários), mantendo nomes, dimensões, alfa e a
   grade pixel nítida (o acabamento roda na grade e volta com NEAREST):
   - Sprites 3648x256 (25): saturação/contraste um pouco maiores, contorno
     reforçado (borda da silhueta escurecida), highlights quentes nos tons
     claros.
   - Retratos 320x320 (25): saturação/contraste, highlights, vinheta leve.
   - Cenários 1920x1080 (24): saturação/contraste, luz ambiente quente de
     cima, vinheta p/ profundidade e speckles determinísticos (semente pelo
     nome do arquivo: brilhos no alto, textura no chão; nas camadas mid/fg
     só onde o alfa é sólido).
   NÃO toca em assets/audio nem assets/vozes, nem em scripts/README/presets.

Uso: python3 tools/gerar_ui_graficos_v34.py [--so-ui|--so-acabamento]
Requer: Pillow + numpy.
"""
import math
import os
import sys
import zlib

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import gerar_graficos_v33 as v33

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
UI = os.path.join(ROOT, "assets", "ui")
SS = 4  # supersampling da UI (desenha grande, reduz com LANCZOS)

CONTORNO = (26, 18, 40, 255)      # contorno escuro roxo-marinho dos ícones
DOURADO = (255, 205, 84, 255)
DOURADO_ESC = (176, 118, 28, 255)


# --------------------------------------------------------------------------
# utilidades de cor / forma
# --------------------------------------------------------------------------

def mistura(a, b, t):
    return tuple(int(round(a[i] + (b[i] - a[i]) * t)) for i in range(3))


def clarear(c, t):
    return mistura(c, (255, 255, 255), t)


def escurecer(c, t):
    return mistura(c, (0, 0, 0), t)


def degradê_vertical(w, h, paradas):
    """paradas: [(pos 0..1, (r,g,b)), ...] -> imagem RGBA opaca w x h."""
    ys = np.linspace(0.0, 1.0, h)
    pos = np.array([p for p, _ in paradas])
    cols = np.array([c for _, c in paradas], dtype=np.float64)
    rgb = np.stack([np.interp(ys, pos, cols[:, i]) for i in range(3)], axis=1)
    arr = np.repeat(rgb[:, None, :], w, axis=1)
    alfa = np.full((h, w, 1), 255.0)
    return Image.fromarray(np.dstack([arr, alfa]).astype(np.uint8), "RGBA")


def mascara_arredondada(w, h, raio, caixa=None):
    m = Image.new("L", (w, h), 0)
    ImageDraw.Draw(m).rounded_rectangle(caixa or [0, 0, w - 1, h - 1],
                                        radius=raio, fill=255)
    return m


def aplicar_mascara(img, mascara):
    img.putalpha(mascara)
    return img


def gloss_superior(base, caixa, raio, forca=120):
    """Brilho branco suave na metade superior dentro da caixa arredondada."""
    x0, y0, x1, y1 = caixa
    w, h = x1 - x0, max(2, int((y1 - y0) * 0.52))
    alfa = np.linspace(forca, 0, h)[:, None] * np.ones((1, w))
    camada = np.zeros((h, w, 4), dtype=np.uint8)
    camada[:, :, :3] = 255
    camada[:, :, 3] = alfa.astype(np.uint8)
    brilho = Image.fromarray(camada, "RGBA")
    brilho.putalpha(Image.composite(
        brilho.getchannel("A"), Image.new("L", (w, h), 0),
        mascara_arredondada(w, h, raio)))
    base.alpha_composite(brilho, (x0, y0))
    return base


def sombra_interna_inferior(base, caixa, raio, forca=110):
    x0, y0, x1, y1 = caixa
    w, h = x1 - x0, max(2, int((y1 - y0) * 0.34))
    alfa = np.linspace(0, forca, h)[:, None] * np.ones((1, w))
    camada = np.zeros((h, w, 4), dtype=np.uint8)
    camada[:, :, 3] = alfa.astype(np.uint8)
    sombra = Image.fromarray(camada, "RGBA")
    sombra.putalpha(Image.composite(
        sombra.getchannel("A"), Image.new("L", (w, h), 0),
        mascara_arredondada(w, h, raio)))
    base.alpha_composite(sombra, (x0, y1 - h))
    return base


# --------------------------------------------------------------------------
# placas de botão, painel, círculos, brilho, faixa de título
# --------------------------------------------------------------------------

CORES_BOTAO = {
    "vermelho": (232, 48, 56),
    "azul":     (38, 110, 235),
    "roxo":     (138, 62, 220),
    "verde":    (34, 176, 84),
    "dourado":  (238, 166, 30),
    "teal":     (16, 178, 178),
    "cinza":    (118, 128, 148),
    "escuro":   (34, 42, 78),
}


def placa_botao(cor, pressionado=False, w=240, h=96):
    """Placa 9-patch: degradê vivo + gloss + bordas + sombra interna."""
    W, H, r = w * SS, h * SS, 22 * SS
    base_cor = clarear(cor, 0.16) if pressionado else cor
    img = degradê_vertical(W, H, [
        (0.0, clarear(base_cor, 0.42)),
        (0.42, clarear(base_cor, 0.10)),
        (0.55, base_cor),
        (1.0, escurecer(base_cor, 0.38)),
    ])
    aplicar_mascara(img, mascara_arredondada(W, H, r))
    d = ImageDraw.Draw(img)
    # sombra interna inferior e gloss (antes das bordas p/ não vazar)
    sombra_interna_inferior(img, [3 * SS, 3 * SS, W - 3 * SS, H - 3 * SS],
                            r - 3 * SS, forca=70 if pressionado else 115)
    gloss_superior(img, [5 * SS, 4 * SS, W - 5 * SS, H - 4 * SS],
                   r - 5 * SS, forca=70 if pressionado else 125)
    d = ImageDraw.Draw(img)
    # borda interna clara/dourada + borda externa escura
    interna = DOURADO[:3] if cor == CORES_BOTAO["escuro"] \
        else clarear(cor, 0.62)
    d.rounded_rectangle([3 * SS, 3 * SS, W - 3 * SS - 1, H - 3 * SS - 1],
                        radius=r - 3 * SS, outline=interna + (255,),
                        width=3 * SS)
    d.rounded_rectangle([0, 0, W - 1, H - 1], radius=r,
                        outline=escurecer(cor, 0.55) + (255,), width=3 * SS)
    # filete de luz no topo interno
    d.line([(r, 6 * SS), (W - r, 6 * SS)], fill=(255, 255, 255, 150),
           width=2 * SS)
    return img.resize((w, h), Image.LANCZOS)


def painel(w=320, h=240):
    """Painel escuro azulado, moldura dourada dupla, cantos decorados."""
    W, H, r = w * SS, h * SS, 26 * SS
    img = degradê_vertical(W, H, [
        (0.0, (44, 56, 104)), (0.5, (28, 36, 74)), (1.0, (16, 20, 46))])
    aplicar_mascara(img, mascara_arredondada(W, H, r))
    # poeira de estrelas sutil e determinística no fundo do painel
    rng = np.random.default_rng(34)
    d = ImageDraw.Draw(img)
    for _ in range(90):
        x, y = rng.uniform(0.06, 0.94) * W, rng.uniform(0.06, 0.94) * H
        s = rng.uniform(1.2, 3.0) * SS
        a = int(rng.uniform(28, 80))
        d.ellipse([x - s, y - s, x + s, y + s], fill=(190, 210, 255, a))
    gloss_superior(img, [6 * SS, 5 * SS, W - 6 * SS, H - 5 * SS],
                   r - 6 * SS, forca=42)
    d = ImageDraw.Draw(img)
    d.rounded_rectangle([2 * SS, 2 * SS, W - 2 * SS - 1, H - 2 * SS - 1],
                        radius=r - 2 * SS, outline=DOURADO_ESC, width=4 * SS)
    d.rounded_rectangle([9 * SS, 9 * SS, W - 9 * SS - 1, H - 9 * SS - 1],
                        radius=r - 9 * SS, outline=DOURADO, width=2 * SS)
    d.rounded_rectangle([0, 0, W - 1, H - 1], radius=r,
                        outline=(10, 12, 30, 255), width=2 * SS)
    # losangos decorados nos cantos da moldura
    for cx, cy in ((16, 16), (w - 16, 16), (16, h - 16), (w - 16, h - 16)):
        cx, cy, s = cx * SS, cy * SS, 8 * SS
        d.polygon([(cx, cy - s), (cx + s, cy), (cx, cy + s), (cx - s, cy)],
                  fill=DOURADO, outline=DOURADO_ESC, width=2 * SS)
        d.ellipse([cx - 2 * SS, cy - 2 * SS, cx + 2 * SS, cy + 2 * SS],
                  fill=(120, 40, 60, 255))
    return img.resize((w, h), Image.LANCZOS)


def circulo_luta(cor, pressionado=False, tam=160):
    """Botão circular de luta: degradê, anel claro/dourado, gloss."""
    T = tam * SS
    base_cor = clarear(cor, 0.18) if pressionado else cor
    img = degradê_vertical(T, T, [
        (0.0, clarear(base_cor, 0.45)),
        (0.45, clarear(base_cor, 0.08)),
        (0.58, base_cor),
        (1.0, escurecer(base_cor, 0.40)),
    ])
    m = Image.new("L", (T, T), 0)
    ImageDraw.Draw(m).ellipse([0, 0, T - 1, T - 1], fill=255)
    aplicar_mascara(img, m)
    # sombra interna inferior + gloss em crescente no topo
    sombra = Image.new("RGBA", (T, T), (0, 0, 0, 0))
    alfa = np.linspace(0, 120, T)[:, None] * np.ones((1, T))
    arr = np.zeros((T, T, 4), dtype=np.uint8)
    arr[:, :, 3] = np.clip(alfa - 55, 0, 120).astype(np.uint8)
    sombra = Image.fromarray(arr, "RGBA")
    sombra.putalpha(Image.composite(sombra.getchannel("A"),
                                    Image.new("L", (T, T), 0), m))
    img.alpha_composite(sombra)
    gloss = Image.new("L", (T, T), 0)
    ImageDraw.Draw(gloss).ellipse(
        [T * 0.18, T * 0.05, T * 0.82, T * 0.52],
        fill=64 if pressionado else 118)
    gloss = gloss.filter(ImageFilter.GaussianBlur(6 * SS))
    camada = Image.new("RGBA", (T, T), (255, 255, 255, 255))
    camada.putalpha(Image.composite(gloss, Image.new("L", (T, T), 0), m))
    img.alpha_composite(camada)
    d = ImageDraw.Draw(img)
    d.ellipse([3 * SS, 3 * SS, T - 3 * SS - 1, T - 3 * SS - 1],
              outline=clarear(cor, 0.65) + (255,), width=4 * SS)
    d.ellipse([9 * SS, 9 * SS, T - 9 * SS - 1, T - 9 * SS - 1],
              outline=(255, 255, 255, 90), width=2 * SS)
    d.ellipse([0, 0, T - 1, T - 1],
              outline=escurecer(cor, 0.55) + (255,), width=3 * SS)
    return img.resize((tam, tam), Image.LANCZOS)


def brilho(tam=256):
    """Brilho radial suave branco p/ aura/glow (alfa cai do centro à borda)."""
    yy, xx = np.mgrid[0:tam, 0:tam]
    dist = np.sqrt((xx - tam / 2 + 0.5) ** 2 + (yy - tam / 2 + 0.5) ** 2)
    t = np.clip(1.0 - dist / (tam / 2), 0.0, 1.0)
    alfa = (t ** 2.2 * 255).astype(np.uint8)
    arr = np.zeros((tam, tam, 4), dtype=np.uint8)
    arr[:, :, :3] = 255
    arr[:, :, 3] = alfa
    return Image.fromarray(arr, "RGBA")


def faixa_titulo(w=640, h=128):
    """Faixa de título: placa central azul-noite/dourada + pontas dobradas."""
    W, H = w * SS, h * SS
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    ponta, margem_y = 92 * SS, 26 * SS
    # pontas dobradas (atrás da placa)
    for sinal in (0, 1):
        x0 = 6 * SS if sinal == 0 else W - 6 * SS - ponta
        dobra = 26 * SS if sinal == 0 else -26 * SS
        d.polygon([(x0, margem_y + 14 * SS), (x0 + ponta, margem_y),
                   (x0 + ponta, H - margem_y),
                   (x0, H - margem_y - 14 * SS),
                   (x0 + dobra, H // 2)],
                  fill=(120, 34, 52, 255), outline=(52, 12, 26, 255),
                  width=3 * SS)
    # placa central
    placa = degradê_vertical(W - 2 * (ponta - 18 * SS), H - 8 * SS, [
        (0.0, (58, 74, 140)), (0.5, (34, 44, 96)), (1.0, (20, 26, 60))])
    aplicar_mascara(placa, mascara_arredondada(
        placa.width, placa.height, 20 * SS))
    img.alpha_composite(placa, (ponta - 18 * SS, 4 * SS))
    d = ImageDraw.Draw(img)
    caixa = [ponta - 18 * SS, 4 * SS, W - ponta + 18 * SS - 1, H - 4 * SS - 1]
    d.rounded_rectangle(caixa, radius=20 * SS, outline=DOURADO, width=4 * SS)
    d.rounded_rectangle([caixa[0] + 8 * SS, caixa[1] + 8 * SS,
                         caixa[2] - 8 * SS, caixa[3] - 8 * SS],
                        radius=14 * SS, outline=(255, 230, 150, 160),
                        width=2 * SS)
    for cx in (ponta + 6 * SS, W - ponta - 6 * SS):  # losangos nas pontas
        cy, s = H // 2, 10 * SS
        d.polygon([(cx, cy - s), (cx + s, cy), (cx, cy + s), (cx - s, cy)],
                  fill=DOURADO, outline=DOURADO_ESC, width=2 * SS)
    return img.resize((w, h), Image.LANCZOS)


# --------------------------------------------------------------------------
# ícones 128x128 (desenhados em grade 128, renderizados x4 e reduzidos)
# --------------------------------------------------------------------------

def _novo():
    img = Image.new("RGBA", (128 * SS, 128 * SS), (0, 0, 0, 0))
    return img, ImageDraw.Draw(img)


def _fim(img):
    return img.resize((128, 128), Image.LANCZOS)


def _p(pts):
    return [(x * SS, y * SS) for x, y in pts]


def _poli(d, pts, fill, outline=CONTORNO, w=5):
    d.polygon(_p(pts), fill=fill)
    if outline:
        d.line(_p(pts + [pts[0]]), fill=outline, width=int(w * SS),
               joint="curve")


def _linha(d, pts, fill, w=6):
    d.line(_p(pts), fill=fill, width=int(w * SS), joint="curve")


def _elipse(d, caixa, fill, outline=CONTORNO, w=5):
    d.ellipse([c * SS for c in caixa], fill=fill, outline=outline,
              width=int(w * SS) if outline else 1)


def _rret(d, caixa, raio, fill, outline=CONTORNO, w=5):
    d.rounded_rectangle([c * SS for c in caixa], radius=raio * SS, fill=fill,
                        outline=outline, width=int(w * SS) if outline else 1)


def _estrela_pts(cx, cy, r_ext, r_int, rot=-90):
    pts = []
    for i in range(10):
        r = r_ext if i % 2 == 0 else r_int
        a = math.radians(rot + i * 36)
        pts.append((cx + r * math.cos(a), cy + r * math.sin(a)))
    return pts


def _brilho_ponto(d, cx, cy, r=4):
    _elipse(d, [cx - r, cy - r, cx + r, cy + r], (255, 255, 255, 220),
            outline=None)


def icone_espadas():
    img, d = _novo()
    for espelho in (1, -1):  # duas espadas cruzadas
        def X(x):
            return 64 + espelho * (x - 64)
        lamina = [(X(30), 14), (X(44), 22), (X(84), 82), (X(72), 90)]
        _poli(d, lamina, (216, 228, 244, 255))
        _linha(d, [(X(38), 24), (X(76), 84)], (140, 160, 190, 255), 3)
        _linha(d, [(X(66), 78), (X(92), 100)], DOURADO, 9)       # guarda
        _linha(d, [(X(66), 78), (X(92), 100)], CONTORNO, 2)
        _linha(d, [(X(82), 92), (X(98), 110)], (120, 72, 40, 255), 10)  # cabo
        _elipse(d, [X(98) - 7, 103, X(98) + 7, 117], DOURADO)    # pomo
    return _fim(img)


def icone_livro():
    img, d = _novo()
    _poli(d, [(64, 34), (26, 22), (26, 102), (64, 112), (102, 102),
              (102, 22)], (104, 52, 168, 255))                    # capa
    _poli(d, [(64, 42), (34, 32), (34, 96), (64, 104)], (252, 244, 214, 255))
    _poli(d, [(64, 42), (94, 32), (94, 96), (64, 104)], (244, 232, 196, 255))
    _linha(d, [(64, 42), (64, 104)], CONTORNO, 4)
    for i, y in enumerate((54, 66, 78)):
        _linha(d, [(42, y - 4), (56, y)], (150, 130, 110, 255), 4)
        _linha(d, [(72, y), (86, y - 4)], (150, 130, 110, 255), 4)
    _poli(d, _estrela_pts(64, 26, 13, 5.5), DOURADO)             # estrela
    return _fim(img)


def icone_infinito():
    img, d = _novo()
    pts = []
    for i in range(121):
        t = i / 120 * 2 * math.pi
        den = 1 + math.sin(t) ** 2
        pts.append((64 + 46 * math.cos(t) / den,
                    64 + 46 * math.sin(t) * math.cos(t) / den))
    _linha(d, pts, CONTORNO, 24)
    _linha(d, pts, (64, 200, 235, 255), 15)
    _linha(d, [(x, y - 3) for x, y in pts[::2]], (190, 240, 255, 200), 5)
    return _fim(img)


def icone_trofeu():
    img, d = _novo()
    _elipse(d, [16, 26, 52, 70], None, outline=DOURADO_ESC, w=9)  # alças
    _elipse(d, [76, 26, 112, 70], None, outline=DOURADO_ESC, w=9)
    _poli(d, [(34, 16), (94, 16), (90, 58), (76, 80), (52, 80), (38, 58)],
          (250, 190, 52, 255))                                    # taça
    _rret(d, [32, 12, 96, 26], 6, DOURADO)                        # borda
    _poli(d, _estrela_pts(64, 48, 15, 6.5), (255, 240, 180, 255))
    _rret(d, [56, 78, 72, 96], 3, DOURADO_ESC)                    # haste
    _rret(d, [38, 96, 90, 112], 5, (150, 96, 30, 255))            # base
    _brilho_ponto(d, 46, 34, 5)
    return _fim(img)


def icone_alvo():
    img, d = _novo()
    for r, cor in ((46, (228, 52, 60, 255)), (34, (250, 248, 240, 255)),
                   (22, (228, 52, 60, 255)), (11, (250, 248, 240, 255))):
        _elipse(d, [58 - r, 70 - r, 58 + r, 70 + r], cor)
    _linha(d, [(112, 14), (62, 64)], (120, 72, 40, 255), 8)       # flecha
    _poli(d, [(112, 14), (92, 18), (108, 34)], (64, 200, 235, 255))
    _poli(d, [(112, 14), (110, 36), (94, 24)], (38, 140, 200, 255))
    _elipse(d, [53, 65, 63, 75], (228, 52, 60, 255), outline=None)
    return _fim(img)


def icone_loja():
    img, d = _novo()
    _rret(d, [26, 52, 102, 112], 4, (250, 236, 205, 255))         # corpo
    _rret(d, [52, 76, 76, 112], 4, (120, 72, 40, 255))            # porta
    _elipse(d, [68, 92, 74, 98], DOURADO, outline=None)
    _rret(d, [34, 66, 46, 82], 3, (140, 210, 240, 255))           # janelas
    _rret(d, [82, 66, 94, 82], 3, (140, 210, 240, 255))
    for i in range(5):                                            # toldo
        cor = (228, 52, 60, 255) if i % 2 == 0 else (252, 248, 238, 255)
        x = 18 + i * 18.4
        _poli(d, [(x, 20), (x + 18.4, 20), (x + 20, 48), (x - 2, 48)], cor)
        _elipse(d, [x - 2, 40, x + 20, 58], cor)
    _linha(d, [(16, 20), (112, 20)], CONTORNO, 5)
    _poli(d, _estrela_pts(64, 34, 9, 4), DOURADO)
    return _fim(img)


def icone_engrenagem():
    img, d = _novo()
    pts = []
    for i in range(8):
        a = i * math.pi / 4
        for da, r in ((-0.30, 34), (-0.17, 34), (-0.13, 48), (0.13, 48),
                      (0.17, 34), (0.30, 34)):
            pts.append((64 + r * math.cos(a + da), 64 + r * math.sin(a + da)))
    _poli(d, pts, (140, 160, 190, 255))
    _elipse(d, [42, 42, 86, 86], (96, 116, 150, 255))
    _elipse(d, [52, 52, 76, 76], (0, 0, 0, 0))                     # furo
    _brilho_ponto(d, 48, 40, 5)
    return _fim(img)


def icone_globo():
    img, d = _novo()
    _elipse(d, [16, 16, 112, 112], (52, 140, 230, 255))
    terra = Image.new("RGBA", img.size, (0, 0, 0, 0))
    td = ImageDraw.Draw(terra)
    for caixa in ([30, 34, 62, 58], [66, 26, 94, 48], [52, 62, 82, 92],
                  [28, 74, 48, 96]):
        _elipse(td, caixa, (64, 190, 100, 255), outline=None)
    masc = Image.new("L", img.size, 0)
    ImageDraw.Draw(masc).ellipse([16 * SS, 16 * SS, 112 * SS, 112 * SS],
                                 fill=255)
    terra.putalpha(Image.composite(terra.getchannel("A"),
                                   Image.new("L", img.size, 0), masc))
    img.alpha_composite(terra)
    d = ImageDraw.Draw(img)
    for rx in (16, 32):                                           # meridianos
        d.ellipse([(64 - rx) * SS, 16 * SS, (64 + rx) * SS, 112 * SS],
                  outline=(220, 240, 255, 190), width=3 * SS)
    _linha(d, [(18, 64), (110, 64)], (220, 240, 255, 190), 3)
    _elipse(d, [16, 16, 112, 112], None)
    _brilho_ponto(d, 42, 36, 6)
    return _fim(img)


def icone_chave_inglesa():
    img, d = _novo()
    _linha(d, [(44, 84), (92, 36)], CONTORNO, 26)                 # cabo
    _linha(d, [(44, 84), (92, 36)], (170, 184, 205, 255), 17)
    _elipse(d, [28, 84, 58, 114], (170, 184, 205, 255))           # ponta anel
    _elipse(d, [38, 94, 48, 104], (0, 0, 0, 0), outline=None)
    cabeca = Image.new("RGBA", img.size, (0, 0, 0, 0))            # boca aberta
    hd = ImageDraw.Draw(cabeca)
    _elipse(hd, [72, 8, 120, 56], (190, 202, 222, 255))
    hd.polygon(_p([(96, 32), (124, 6), (124, 40)]), fill=(0, 0, 0, 0))
    _elipse(hd, [88, 24, 104, 40], (0, 0, 0, 0), outline=None)
    img.alpha_composite(cabeca)
    d = ImageDraw.Draw(img)
    d.arc([72 * SS, 8 * SS, 120 * SS, 56 * SS], start=40, end=320,
          fill=CONTORNO, width=5 * SS)
    _brilho_ponto(d, 56, 76, 4)
    return _fim(img)


def icone_moeda():
    img, d = _novo()
    _elipse(d, [18, 18, 110, 110], (250, 190, 52, 255))
    _elipse(d, [30, 30, 98, 98], None, outline=DOURADO_ESC, w=5)
    _poli(d, _estrela_pts(64, 64, 24, 10.5), (255, 226, 130, 255),
          outline=DOURADO_ESC, w=4)
    _brilho_ponto(d, 42, 38, 6)
    return _fim(img)


def icone_estrela():
    img, d = _novo()
    _poli(d, _estrela_pts(64, 66, 50, 21), (250, 196, 44, 255), w=6)
    _poli(d, _estrela_pts(64, 62, 34, 14.5), (255, 226, 120, 255),
          outline=None)
    _brilho_ponto(d, 50, 46, 5)
    return _fim(img)


def icone_punho():
    img, d = _novo()
    pele, pele_esc = (244, 178, 128, 255), (214, 140, 96, 255)
    _rret(d, [34, 52, 96, 112], 16, pele)                         # palma
    for i, x in enumerate((36, 52, 68, 82)):                      # dedos
        _rret(d, [x, 26 + (4 if i in (0, 3) else 0), x + 17, 66], 8,
              pele if i % 2 == 0 else pele_esc)
    _elipse(d, [86, 62, 114, 96], pele_esc)                       # polegar
    for x in (52, 68, 83):
        _linha(d, [(x, 34), (x, 58)], CONTORNO, 4)
    _linha(d, [(42, 84), (88, 84)], pele_esc, 5)
    _rret(d, [40, 104, 92, 118], 6, (228, 52, 60, 255))           # munhequeira
    return _fim(img)


def icone_explosao():
    img, d = _novo()
    def raios(r_ext, r_int, n=12, rot=0):
        pts = []
        for i in range(n * 2):
            r = r_ext if i % 2 == 0 else r_int
            a = math.radians(rot + i * 180 / n)
            pts.append((64 + r * math.cos(a), 64 + r * math.sin(a)))
        return pts
    _poli(d, raios(54, 30), (240, 96, 32, 255), w=6)
    _poli(d, raios(40, 22, rot=15), (252, 170, 36, 255), outline=None)
    _poli(d, raios(26, 14), (255, 232, 150, 255), outline=None)
    _elipse(d, [54, 54, 74, 74], (255, 252, 235, 255), outline=None)
    return _fim(img)


def icone_escudo():
    img, d = _novo()
    def escudo(escala, cy=64):
        pts = []
        for t in np.linspace(0, 1, 14):                           # lado direito
            x = 64 + 40 * escala * math.sin(t * math.pi * 0.62)
            y = 16 + (t ** 1.35) * 96
            pts.append((64 + (x - 64), cy + (y - 64) * escala))
        esq = [(128 - x, y) for x, y in reversed(pts)]
        return pts + esq
    _poli(d, escudo(1.0), (52, 110, 220, 255), w=6)
    _poli(d, escudo(0.80), (96, 160, 245, 255), outline=DOURADO, w=4)
    _poli(d, _estrela_pts(64, 58, 20, 8.5), DOURADO)
    _linha(d, [(64, 82), (64, 98)], DOURADO, 6)
    _brilho_ponto(d, 44, 34, 5)
    return _fim(img)


def icone_raio():
    img, d = _novo()
    _poli(d, [(74, 8), (34, 70), (58, 70), (46, 120), (96, 52), (68, 52)],
          (252, 205, 36, 255), w=6)
    _poli(d, [(70, 24), (48, 62), (62, 62), (56, 96), (82, 56), (64, 56)],
          (255, 238, 150, 255), outline=None)
    return _fim(img)


def icone_energia():
    img, d = _novo()
    _rret(d, [14, 40, 104, 92], 12, (36, 48, 84, 255), w=6)       # bateria
    _rret(d, [104, 54, 116, 78], 5, (140, 160, 190, 255))         # terminal
    for i, cor in enumerate(((64, 220, 110, 255), (64, 220, 110, 255),
                             (150, 235, 90, 255))):
        _rret(d, [24 + i * 26, 50, 44 + i * 26, 82], 5, cor, outline=None)
    _poli(d, [(66, 30), (48, 66), (60, 66), (54, 100), (82, 60), (68, 60)],
          (252, 205, 36, 255), w=4)                               # raio
    return _fim(img)


def _seta():
    img, d = _novo()
    _poli(d, [(24, 50), (66, 50), (66, 26), (108, 64), (66, 102),
              (66, 78), (24, 78)], (64, 200, 235, 255), w=6)
    _poli(d, [(32, 56), (62, 56), (62, 42), (90, 64), (62, 86), (62, 72),
              (32, 72)], (170, 235, 255, 255), outline=None)
    return img


def icone_seta_dir():
    return _fim(_seta())


def icone_seta_esq():
    return _fim(_seta().transpose(Image.FLIP_LEFT_RIGHT))


def icone_seta_cima():
    return _fim(_seta().transpose(Image.ROTATE_90))


def icone_pausa():
    img, d = _novo()
    _rret(d, [30, 24, 56, 104], 10, (250, 248, 240, 255), w=6)
    _rret(d, [72, 24, 98, 104], 10, (250, 248, 240, 255), w=6)
    _rret(d, [36, 30, 46, 98], 5, (190, 215, 245, 255), outline=None)
    _rret(d, [78, 30, 88, 98], 5, (190, 215, 245, 255), outline=None)
    return _fim(img)


def icone_varinha():
    img, d = _novo()
    _linha(d, [(26, 104), (84, 46)], CONTORNO, 17)                # haste
    _linha(d, [(26, 104), (84, 46)], (120, 72, 40, 255), 10)
    _linha(d, [(34, 96), (80, 50)], (170, 116, 66, 255), 4)
    _poli(d, _estrela_pts(94, 34, 22, 9.5), DOURADO, w=5)        # ponta
    for cx, cy, r in ((62, 22, 8), (108, 66, 7), (40, 52, 6)):
        _poli(d, _estrela_pts(cx, cy, r, r * 0.42, rot=-90),
              (170, 235, 255, 255), outline=None)
    return _fim(img)


def icone_coracao():
    img, d = _novo()
    pts = []
    for i in range(80):
        t = i / 80 * 2 * math.pi
        x = 16 * math.sin(t) ** 3
        y = (13 * math.cos(t) - 5 * math.cos(2 * t) - 2 * math.cos(3 * t)
             - math.cos(4 * t))
        pts.append((64 + x * 2.9, 62 - y * 2.9))
    _poli(d, pts, (232, 48, 76, 255), w=6)
    _elipse(d, [38, 34, 58, 50], (255, 160, 175, 200), outline=None)
    return _fim(img)


def icone_cadeado():
    img, d = _novo()
    d.arc([36 * SS, 12 * SS, 92 * SS, 76 * SS], start=180, end=360,
          fill=CONTORNO, width=17 * SS)                           # arco
    d.arc([36 * SS, 12 * SS, 92 * SS, 76 * SS], start=180, end=360,
          fill=(170, 184, 205, 255), width=10 * SS)
    _rret(d, [26, 56, 102, 114], 12, (250, 190, 52, 255), w=6)    # corpo
    _elipse(d, [54, 72, 74, 92], CONTORNO, outline=None)          # fechadura
    _rret(d, [60, 84, 68, 102], 4, CONTORNO, outline=None)
    _brilho_ponto(d, 42, 70, 5)
    return _fim(img)


def icone_voltar():
    img, d = _novo()
    arco = [(64 + 34 * math.cos(math.radians(a)),
             70 + 34 * math.sin(math.radians(a)))
            for a in range(-40, 221, 8)]
    _linha(d, arco, CONTORNO, 24)
    _linha(d, arco, (64, 200, 235, 255), 15)
    _poli(d, [(16, 30), (52, 22), (40, 56)], (64, 200, 235, 255), w=6)
    return _fim(img)


ICONES = {
    "icone_espadas": icone_espadas, "icone_livro": icone_livro,
    "icone_infinito": icone_infinito, "icone_trofeu": icone_trofeu,
    "icone_alvo": icone_alvo, "icone_loja": icone_loja,
    "icone_engrenagem": icone_engrenagem, "icone_globo": icone_globo,
    "icone_chave_inglesa": icone_chave_inglesa, "icone_moeda": icone_moeda,
    "icone_estrela": icone_estrela, "icone_punho": icone_punho,
    "icone_explosao": icone_explosao, "icone_escudo": icone_escudo,
    "icone_raio": icone_raio, "icone_energia": icone_energia,
    "icone_seta_esq": icone_seta_esq, "icone_seta_dir": icone_seta_dir,
    "icone_seta_cima": icone_seta_cima, "icone_pausa": icone_pausa,
    "icone_varinha": icone_varinha, "icone_coracao": icone_coracao,
    "icone_cadeado": icone_cadeado, "icone_voltar": icone_voltar,
}


# --------------------------------------------------------------------------
# acabamento v3.4 (roda na grade pixel e volta com NEAREST: pixel nítido)
# --------------------------------------------------------------------------

def _ajuste_cor(arr, saturacao=1.0, contraste=1.0, brilho=1.0):
    rgb = arr[:, :, :3]
    lum = (0.299 * rgb[:, :, 0] + 0.587 * rgb[:, :, 1]
           + 0.114 * rgb[:, :, 2])[:, :, None]
    rgb = lum + (rgb - lum) * saturacao
    rgb = (rgb - 128.0) * contraste + 128.0
    arr[:, :, :3] = np.clip(rgb * brilho, 0, 255)
    return arr


def _highlights(arr, limiar=185, forca=0.16):
    rgb = arr[:, :, :3]
    lum = 0.299 * rgb[:, :, 0] + 0.587 * rgb[:, :, 1] + 0.114 * rgb[:, :, 2]
    mascara = (lum > limiar) & (arr[:, :, 3] > 160)
    alvo = np.array([255.0, 244.0, 214.0])
    rgb[mascara] = rgb[mascara] * (1 - forca) + alvo * forca
    return arr


def _contorno_reforcado(arr, forca=0.45):
    """Escurece o pixel da silhueta que encosta no vazio (contorno firme)."""
    solido = arr[:, :, 3] > 160
    vizinho_vazio = np.zeros_like(solido)
    vizinho_vazio[1:, :] |= ~solido[:-1, :]
    vizinho_vazio[:-1, :] |= ~solido[1:, :]
    vizinho_vazio[:, 1:] |= ~solido[:, :-1]
    vizinho_vazio[:, :-1] |= ~solido[:, 1:]
    borda = solido & vizinho_vazio
    arr[:, :, :3][borda] *= (1.0 - forca)
    return arr


def _vinheta(arr, forca=0.25):
    h, w = arr.shape[:2]
    yy, xx = np.mgrid[0:h, 0:w]
    dist = np.sqrt(((xx - w / 2) / (w / 2)) ** 2
                   + ((yy - h / 2) / (h / 2)) ** 2) / math.sqrt(2)
    fator = 1.0 - forca * np.clip(dist, 0, 1) ** 2
    onde = arr[:, :, 3] > 0
    arr[:, :, :3][onde] *= fator[onde][:, None]
    return arr


def _luz_ambiente(arr, forca=24.0):
    """Luz quente suave vindo de cima (profundidade no cenário)."""
    h = arr.shape[0]
    queda = np.linspace(1.0, 0.0, h)[:, None] ** 1.6
    quente = np.array([1.0, 0.88, 0.62]) * forca
    onde = (arr[:, :, 3] > 0).astype(np.float64)
    arr[:, :, :3] = np.clip(
        arr[:, :, :3] + queda[:, :, None] * quente * onde[:, :, None],
        0, 255)
    return arr


def _speckles(arr, nome, n_brilho=0, n_chao=0):
    """Detalhes determinísticos de 1px da grade (semente pelo nome)."""
    rng = np.random.default_rng(zlib.crc32(nome.encode()))
    h, w = arr.shape[:2]
    solido = arr[:, :, 3] > 200
    for n, y_max, cores, mistura_v in (
            (n_brilho, 0.62, [(255, 244, 200), (210, 230, 255)], 0.30),
            (n_chao, 1.0, [(255, 250, 230), (20, 16, 30)], 0.22)):
        feitos, tentativas = 0, 0
        while feitos < n and tentativas < n * 30:
            tentativas += 1
            x = int(rng.integers(0, w))
            y = int(rng.integers(int(h * (0.55 if n_chao and y_max == 1.0
                                           else 0.0)), max(1, int(h * y_max))))
            if not solido[y, x]:
                continue
            cor = np.array(cores[int(rng.integers(0, len(cores)))],
                           dtype=np.float64)
            arr[y, x, :3] = arr[y, x, :3] * (1 - mistura_v) + cor * mistura_v
            feitos += 1
    return arr


def _acabar(caminho, fator_grade, fn):
    """Abre, reduz p/ a grade (NEAREST), aplica fn(arr), volta e salva."""
    with Image.open(caminho) as img:
        modo, tamanho = img.mode, img.size
        grade = img.convert("RGBA").resize(
            (tamanho[0] // fator_grade, tamanho[1] // fator_grade),
            Image.NEAREST)
    arr = fn(np.asarray(grade).astype(np.float64))
    novo = Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), "RGBA")
    novo = novo.resize(tamanho, Image.NEAREST)
    if modo == "RGB":
        novo = novo.convert("RGB")
    novo.save(caminho, optimize=True)


def acabamento_v34():
    pasta = os.path.join(ROOT, "assets", "sprites")
    for nome in sorted(os.listdir(pasta)):
        if nome.endswith(".png"):
            _acabar(os.path.join(pasta, nome), 2, lambda a: _contorno_reforcado(
                _highlights(_ajuste_cor(a, 1.12, 1.06, 1.01))))
    print("acabamento v3.4: sprites (saturação/contraste/contorno/highlight)")

    pasta = os.path.join(ROOT, "assets", "portraits")
    for nome in sorted(os.listdir(pasta)):
        if nome.endswith(".png"):
            _acabar(os.path.join(pasta, nome), 2, lambda a: _vinheta(
                _highlights(_ajuste_cor(a, 1.10, 1.05, 1.01)), 0.14))
    print("acabamento v3.4: retratos (saturação/contraste/highlight/vinheta)")

    pasta = os.path.join(ROOT, "assets", "stages")
    for nome in sorted(os.listdir(pasta)):
        if not nome.endswith(".png"):
            continue
        camada = nome.endswith(("_mid.png", "_fg.png"))
        if camada:
            _acabar(os.path.join(pasta, nome), 3, lambda a, n=nome: _speckles(
                _vinheta(_ajuste_cor(a, 1.08, 1.05, 1.0), 0.16), n,
                n_brilho=260, n_chao=180))
        else:
            _acabar(os.path.join(pasta, nome), 3, lambda a, n=nome: _speckles(
                _vinheta(_luz_ambiente(_ajuste_cor(a, 1.10, 1.06, 1.01)),
                         0.30), n, n_brilho=700, n_chao=650))
    print("acabamento v3.4: cenários (luz ambiente/vinheta/speckles/contraste)")


# --------------------------------------------------------------------------
# geração da UI + validação
# --------------------------------------------------------------------------

def gerar_ui():
    os.makedirs(UI, exist_ok=True)
    gerados = []

    def salvar(img, nome):
        img.save(os.path.join(UI, nome), optimize=True)
        gerados.append(nome)

    for cor_nome, cor in CORES_BOTAO.items():
        salvar(placa_botao(cor), f"botao_{cor_nome}.png")
        salvar(placa_botao(cor, pressionado=True),
               f"botao_{cor_nome}_pressionado.png")
    salvar(painel(), "painel.png")
    for cor_nome in ("vermelho", "azul", "roxo", "verde", "dourado", "cinza"):
        salvar(circulo_luta(CORES_BOTAO[cor_nome]), f"circulo_{cor_nome}.png")
        salvar(circulo_luta(CORES_BOTAO[cor_nome], pressionado=True),
               f"circulo_{cor_nome}_pressionado.png")
    for nome, fn in ICONES.items():
        salvar(fn(), nome + ".png")
    salvar(brilho(), "brilho.png")
    salvar(faixa_titulo(), "faixa_titulo.png")
    print(f"UI v3.4: {len(gerados)} arquivos em assets/ui/")
    return gerados


def validar():
    erros = []

    def checar(pasta, esperado, tamanho, rotulo):
        arquivos = sorted(f for f in os.listdir(pasta) if f.endswith(".png"))
        if len(arquivos) != esperado:
            erros.append(f"{rotulo}: {len(arquivos)} arquivos, "
                         f"esperado {esperado}")
        for nome in arquivos:
            with Image.open(os.path.join(pasta, nome)) as img:
                if img.size != tamanho:
                    erros.append(f"{rotulo}/{nome}: {img.size} != {tamanho}")
        print(f"validação: {rotulo} = {len(arquivos)} x {tamanho}")
        return arquivos

    checar(os.path.join(ROOT, "assets", "sprites"), 25, (3648, 256), "sprites")
    checar(os.path.join(ROOT, "assets", "portraits"), 25, (320, 320),
           "retratos")
    checar(os.path.join(ROOT, "assets", "stages"), 24, (1920, 1080),
           "cenários")

    ui = sorted(f for f in os.listdir(UI) if f.endswith(".png"))
    esperado = {"botao": (240, 96), "circulo": (160, 160), "icone": (128, 128)}
    for nome in ui:
        with Image.open(os.path.join(UI, nome)) as img:
            if img.mode != "RGBA":
                erros.append(f"ui/{nome}: modo {img.mode} != RGBA")
            for prefixo, tamanho in esperado.items():
                if nome.startswith(prefixo) and img.size != tamanho:
                    erros.append(f"ui/{nome}: {img.size} != {tamanho}")
            if nome.startswith(("icone", "circulo", "botao")):
                alfa = np.asarray(img)[:, :, 3]
                cantos = [alfa[0, 0], alfa[0, -1], alfa[-1, 0], alfa[-1, -1]]
                if max(cantos) > 40:
                    erros.append(f"ui/{nome}: cantos não transparentes "
                                 f"{cantos}")
                if alfa[img.height // 2, img.width // 2] < 200 and \
                        not nome.startswith("icone"):
                    erros.append(f"ui/{nome}: centro não opaco")
    print(f"validação: assets/ui = {len(ui)} arquivos RGBA "
          f"(botões 240x96, círculos 160x160, ícones 128x128, "
          f"painel 320x240, brilho 256x256, faixa 640x128)")
    if erros:
        raise SystemExit("ERROS DE VALIDAÇÃO:\n- " + "\n- ".join(erros))
    print("validação: OK, sem erros")


if __name__ == "__main__":
    args = sys.argv[1:]
    if "--so-ui" not in args:
        # base v3.3 regenerada do zero (idempotência) + acabamento v3.4
        v33.fazer_sprites()
        v33.fazer_retratos()
        v33.fazer_cenarios()
        acabamento_v34()
    if "--so-acabamento" not in args:
        gerar_ui()
    validar()
