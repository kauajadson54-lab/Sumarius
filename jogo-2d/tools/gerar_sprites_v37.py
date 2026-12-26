#!/usr/bin/env python3
"""Sprites v3.7 do Sumarius 2D — TODOS os personagens redesenhados do zero.

Arte 100% original desenhada por código (nenhum sprite copiado), pixel art
nítida estilo jogo de luta 2D arcade: grade 96x128 ampliada 2x com NEAREST,
contorno escuro, sombreamento em camadas, identidade forte de cada lutador.

Contrato com o jogo (main.gd, Lutador.atualizar_quadro):
- Folha: 42 frames de 192x256 em linha única (8064x256), fundo transparente.
- Mapa de frames (índice: animação):
    0-3   idle respirando (4 frames)
    4-9   andar (6 frames)
    10-11 dash/corrida (2)
    12    pulo subindo      13  pulo caindo
    14-23 ataques leves 1-5 (2 frames cada: preparação + golpe)
    24-25 golpe pesado (preparação + impacto)
    26-27 especial/conjuração (carga + disparo)
    28-29 ultimate (carga + liberação)
    30    defesa            31  defesa perfeita (parry)
    32    apanhando leve    33  apanhando forte
    34    caído             35  levantando
    36    K.O.              37-38 vitória (2)
    39    entrada           40-41 falando (boca/gesto, 2)
- Retratos: 320x320 com fundo temático, arco e moldura dourada.

Uso: python3 tools/gerar_sprites_v37.py [ids...]   (sem ids = todos)
"""
import math, os, random, sys
from PIL import Image, ImageDraw, ImageEnhance, ImageFilter

ROOT = os.path.join(os.path.dirname(__file__), "..")
SPRITES = os.path.join(ROOT, "assets", "sprites")
RETRATOS = os.path.join(ROOT, "assets", "portraits")
FW, FH = 192, 256          # frame final
GW, GH = 96, 128           # grade pixel (ampliada 2x)
SS = 2                     # supersampling do desenho vetorial

# id: pele, cabelo, estilo, roupa, detalhe/trim, calça, capa, acessório,
#     arma, olhos, bulk, cabeça, emblema
# arma: varinha | espada (Arthur) | guarda-chuva (Hagrid) | bengala | nenhuma
CHARS = {
 "harry":    dict(pele=(242,196,155), cabelo=(38,28,24), estilo="messy", roupa=(42,42,66), trim=(168,34,44), calca=(52,52,74), capa=(30,30,48), acc="oculos", arma="varinha", olhos=(38,132,74), bulk=1.0, cabeca=1.0, emblema=(232,184,64), cachecol=((150,30,40),(232,184,64))),
 "ron":      dict(pele=(250,212,182), cabelo=(208,94,32), estilo="messy", roupa=(42,42,66), trim=(168,34,44), calca=(58,56,72), capa=(30,30,48), acc="sardas", arma="varinha", olhos=(70,110,160), bulk=1.02, cabeca=1.0, emblema=(232,184,64), cachecol=((150,30,40),(232,184,64))),
 "hermione": dict(pele=(246,206,170), cabelo=(112,70,40), estilo="bushy", roupa=(42,42,66), trim=(168,34,44), calca=(52,52,74), capa=(30,30,48), acc="livro", arma="varinha", olhos=(96,62,38), bulk=0.97, cabeca=1.0, emblema=(232,184,64), cachecol=((150,30,40),(232,184,64))),
 "ginny":    dict(pele=(250,212,182), cabelo=(198,74,36), estilo="ponytail", roupa=(42,42,66), trim=(168,34,44), calca=(52,52,74), capa=(30,30,48), acc="sardas", arma="varinha", olhos=(96,62,38), bulk=0.96, cabeca=1.0, emblema=(232,184,64), cachecol=((150,30,40),(232,184,64))),
 "luna":     dict(pele=(250,218,198), cabelo=(238,224,172), estilo="long", roupa=(52,62,114), trim=(140,180,232), calca=(60,66,96), capa=(38,44,84), acc="oculos2", arma="varinha", olhos=(140,176,208), bulk=0.95, cabeca=1.02, emblema=(120,180,230), cachecol=((38,64,140),(170,140,90))),
 "neville":  dict(pele=(244,202,166), cabelo=(92,62,36), estilo="short", roupa=(42,42,66), trim=(168,34,44), calca=(54,58,70), capa=(30,30,48), acc="planta", arma="varinha", olhos=(80,58,40), bulk=1.06, cabeca=1.0, emblema=(232,184,64), cachecol=((150,30,40),(232,184,64))),
 "draco":    dict(pele=(250,218,192), cabelo=(230,220,186), estilo="slick", roupa=(36,48,42), trim=(44,128,78), calca=(42,50,48), capa=(24,34,28), acc="anel", arma="varinha", olhos=(132,154,164), bulk=0.98, cabeca=1.0, emblema=(170,190,180), cachecol=((24,80,52),(190,200,200))),
 "cedric":   dict(pele=(246,208,176), cabelo=(108,78,46), estilo="short", roupa=(58,58,60), trim=(232,188,64), calca=(52,52,58), capa=(40,40,44), acc="emblema", arma="varinha", olhos=(90,100,110), bulk=1.03, cabeca=1.0, emblema=(232,188,64), cachecol=((210,170,50),(40,40,40))),
 "fred":     dict(pele=(250,212,182), cabelo=(208,94,32), estilo="messy", roupa=(96,52,116), trim=(244,166,64), calca=(66,52,84), capa=(66,36,84), acc="gravata", arma="varinha", olhos=(96,62,38), bulk=1.0, cabeca=1.0, emblema=(244,166,64)),
 "george":   dict(pele=(250,212,182), cabelo=(214,100,38), estilo="short", roupa=(116,62,42), trim=(244,166,64), calca=(78,56,44), capa=(80,42,30), acc="gravata", arma="varinha", olhos=(96,62,38), bulk=1.0, cabeca=1.0, emblema=(244,166,64)),
 "dobby":    dict(pele=(208,192,166), cabelo=(208,192,166), estilo="ears", roupa=(218,208,188), trim=(184,168,142), calca=(196,184,160), capa=(196,184,160), acc="meia", arma="nenhuma", olhos=(62,146,94), bulk=0.88, cabeca=1.28, emblema=(184,168,142)),
 "sirius":   dict(pele=(236,192,156), cabelo=(46,36,36), estilo="long", roupa=(62,52,58), trim=(150,150,162), calca=(52,48,56), capa=(38,32,38), acc="barba_curta", arma="varinha", olhos=(90,90,100), bulk=1.04, cabeca=1.0, emblema=(170,170,185)),
 "lupin":    dict(pele=(240,200,170), cabelo=(124,104,82), estilo="short", roupa=(94,78,62), trim=(166,146,104), calca=(72,62,52), capa=(64,52,40), acc="cicatriz", arma="varinha", olhos=(110,88,60), bulk=1.02, cabeca=1.0, emblema=(190,170,130)),
 "mcgonagall":dict(pele=(242,202,172), cabelo=(92,87,92), estilo="bun", roupa=(36,84,58), trim=(212,178,88), calca=(36,64,48), capa=(26,60,42), acc="chapeu2", arma="varinha", olhos=(70,110,90), bulk=0.99, cabeca=1.0, emblema=(212,178,88)),
 "hagrid":   dict(pele=(242,197,162), cabelo=(72,52,36), estilo="beard2", roupa=(98,72,46), trim=(146,114,74), calca=(70,56,42), capa=(66,48,32), acc="cinto", arma="guarda-chuva", olhos=(70,50,36), bulk=1.24, cabeca=0.94, emblema=(190,150,100)),
 "moody":    dict(pele=(234,192,162), cabelo=(152,142,132), estilo="wild", roupa=(72,62,52), trim=(128,96,64), calca=(56,50,44), capa=(48,42,36), acc="olho", arma="varinha", olhos=(90,140,200), bulk=1.06, cabeca=1.0, emblema=(160,130,90)),
 "umbridge": dict(pele=(250,208,198), cabelo=(124,98,88), estilo="bun", roupa=(238,154,184), trim=(255,214,234), calca=(226,150,180), capa=(232,160,192), acc="laco", arma="varinha", olhos=(90,70,80), bulk=1.13, cabeca=1.0, emblema=(255,220,240)),
 "lucius":   dict(pele=(246,212,188), cabelo=(232,224,198), estilo="long", roupa=(36,36,46), trim=(44,128,78), calca=(40,40,50), capa=(24,26,34), acc="anel", arma="bengala", olhos=(110,130,130), bulk=1.03, cabeca=1.0, emblema=(170,190,180)),
 "bellatrix":dict(pele=(242,208,188), cabelo=(26,21,26), estilo="wild", roupa=(32,22,42), trim=(122,46,142), calca=(36,28,46), capa=(22,16,30), acc="colar", arma="varinha", olhos=(70,50,80), bulk=0.98, cabeca=1.0, emblema=(170,90,210)),
 "snape":    dict(pele=(234,197,167), cabelo=(21,19,23), estilo="long", roupa=(26,26,36), trim=(74,96,74), calca=(30,30,40), capa=(16,16,22), acc="botao", arma="varinha", olhos=(42,37,37), bulk=1.02, cabeca=1.0, emblema=(120,150,120)),
 "tom":      dict(pele=(244,208,178), cabelo=(42,34,30), estilo="slick", roupa=(36,48,42), trim=(44,128,78), calca=(42,50,48), capa=(24,34,28), acc="diario", arma="varinha", olhos=(128,54,54), bulk=1.0, cabeca=1.0, emblema=(170,190,180), cachecol=((24,80,52),(190,200,200))),
 "albus_jovem":dict(pele=(242,200,170), cabelo=(154,94,58), estilo="beard3", roupa=(94,64,146), trim=(212,178,88), calca=(70,54,110), capa=(64,42,104), acc="broche", arma="varinha", olhos=(90,140,200), bulk=1.04, cabeca=1.0, emblema=(232,200,120)),
 "dumbledore":dict(pele=(240,192,158), cabelo=(228,228,234), estilo="beard", roupa=(74,54,136), trim=(212,178,88), calca=(58,46,104), capa=(50,38,98), acc="chapeu", arma="varinha", olhos=(90,140,200), bulk=1.03, cabeca=1.0, emblema=(232,200,120)),
 "voldemort":dict(pele=(218,224,208), cabelo=(218,224,208), estilo="bald", roupa=(26,26,32), trim=(64,96,64), calca=(30,30,36), capa=(16,18,20), acc="cobra", arma="varinha", olhos=(208,42,42), bulk=1.0, cabeca=1.02, emblema=(110,170,110)),
 "harry_mestre":dict(pele=(242,196,155), cabelo=(38,28,24), estilo="messy", roupa=(22,22,38), trim=(236,204,96), calca=(34,34,52), capa=(14,14,26), acc="oculos", arma="varinha", olhos=(38,132,74), bulk=1.03, cabeca=1.0, emblema=(244,214,110)),
 # Rei Arthur: armadura prateada/dourada, capa vermelha, coroa, Excalibur na mão
 "arthur":   dict(pele=(244,200,164), cabelo=(150,104,52), estilo="wavy", roupa=(196,202,214), trim=(232,184,64), calca=(120,126,142), capa=(168,30,38), acc="coroa", arma="espada", olhos=(52,96,168), bulk=1.08, cabeca=1.0, emblema=(232,184,64), armadura=True),
}

def shade(c, f):
    return tuple(max(0, min(255, int(v * f))) for v in c[:3])
def mixc(a, b, t):
    return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(3))
def alpha(c, a):
    return tuple(c[:3]) + (a,)

# ---------------------------------------------------------------- poses
# Espaço do frame 192x256, personagem virado p/ direita, pés em y=244.
# armR/armL = (cotovelo, mão); legR/legL = (joelho, pé); arma = ângulo graus
# (0=direita, -90=cima); capa 0..1 fluxo; boca 0 fechada 1 falando 2 grito.
_BASE = dict(bob=0, lean=0, face="calm", boca=0, capa=0.32, fx="glow", arma=-38,
             armR=((122, 128), (128, 156)), armL=((70, 128), (64, 156)),
             legR=((107, 198), (111, 240)), legL=((85, 198), (81, 240)),
             cabeca_dx=0, deitado=False, ajoelhado=False)
def _p(**kw):
    p = dict(_BASE); p.update(kw); return p

def _poses():
    P = []
    # idle respirando (4): sobe/desce, braço da arma balança, capa ondula
    for i in range(4):
        s = math.sin(i / 4 * math.tau)
        P.append(_p(bob=-2.2 * s, capa=0.32 + 0.1 * s, arma=-38 - 9 * s,
                    fx="glow" if i % 2 else "none",
                    armR=((122, 128 - 2 * s), (128, 156 - 5 * s)),
                    armL=((70, 128 + 1.5 * s), (64, 156 + 3 * s))))
    # andar (6): pernas alternando, braços em contrapeso, bob duplo
    for i in range(6):
        ph = i / 6 * math.tau
        sw, sw2 = math.sin(ph), math.sin(ph + math.pi)
        lift_r = max(0.0, math.cos(ph)) * 13
        lift_l = max(0.0, math.cos(ph + math.pi)) * 13
        P.append(_p(bob=-abs(math.sin(ph)) * 3, lean=4, capa=0.5, fx="none",
                    arma=-24 + 6 * sw, face="focus",
                    legR=((96 + 17 * sw, 198 - lift_r * 0.5), (96 + 27 * sw, 240 - lift_r)),
                    legL=((96 + 17 * sw2, 198 - lift_l * 0.5), (96 + 27 * sw2, 240 - lift_l)),
                    armR=((118 - 7 * sw, 128), (122 - 13 * sw, 154)),
                    armL=((74 - 7 * sw2, 128), (70 - 13 * sw2, 154))))
    # dash (2): inclinação forte, capa voando, pernas para trás
    for i in range(2):
        P.append(_p(bob=-5 - 3 * i, lean=26 + 5 * i, capa=1.0, fx="speed",
                    arma=150, face="grit",
                    legR=((84, 194), (54 - 8 * i, 220)), legL=((96, 206), (72, 240)),
                    armR=((106, 132), (94, 158)), armL=((98, 116), (126, 124))))
    # pulo subindo / caindo
    P.append(_p(bob=-18, lean=5, capa=0.85, fx="none", arma=-72, face="focus",
                legR=((117, 190), (104, 220)), legL=((78, 192), (90, 222)),
                armR=((130, 110), (144, 90)), armL=((62, 110), (48, 92))))
    P.append(_p(bob=-12, lean=8, capa=0.7, fx="speed", arma=-18, face="grit",
                legR=((114, 196), (126, 232)), legL=((80, 194), (68, 228)),
                armR=((132, 122), (150, 128)), armL=((64, 118), (48, 100))))
    # ataques leves 1-5 (preparação + golpe), cada um distinto
    P += [
        _p(lean=-4, capa=0.45, fx="none", arma=-120, face="grit",          # atk1 prepara
           armR=((112, 116), (96, 88)), armL=((72, 128), (60, 152))),
        _p(lean=12, capa=0.65, fx="slash1", arma=4, face="shout", boca=2,  # atk1 corte horizontal
           legR=((119, 198), (136, 240)), legL=((80, 200), (60, 238)),
           armR=((142, 102), (160, 100)), armL=((66, 126), (54, 148))),
        _p(bob=-4, lean=-6, capa=0.5, fx="glow", arma=-105, face="grit",   # atk2 prepara (alto)
           armR=((124, 96), (118, 58)), armL=((70, 126), (58, 150))),
        _p(bob=4, lean=15, capa=0.7, fx="slash2", arma=42, face="shout", boca=2,  # atk2 machadada
           legR=((117, 200), (132, 240)), legL=((82, 202), (64, 238)),
           armR=((140, 114), (156, 136)), armL=((64, 116), (46, 96))),
        _p(lean=-7, capa=0.42, fx="none", arma=165, face="focus",          # atk3 prepara (recua)
           armR=((108, 124), (84, 130)), armL=((78, 122), (96, 104)),
           legR=((104, 200), (98, 240)), legL=((84, 198), (66, 238))),
        _p(lean=18, capa=0.75, fx="thrust", arma=0, face="shout", boca=2,  # atk3 estocada
           legR=((122, 198), (144, 240)), legL=((78, 202), (52, 236)),
           armR=((144, 110), (166, 110)), armL=((64, 124), (48, 142))),
        _p(lean=-10, capa=0.6, fx="spin", arma=-160, face="grit",          # atk4 prepara (giro)
           armR=((104, 118), (76, 96)), armL=((84, 130), (104, 150)),
           legR=((106, 200), (112, 240)), legL=((86, 198), (74, 238))),
        _p(lean=8, capa=0.85, fx="slash3", arma=28, face="shout", boca=2,  # atk4 reverso girando
           legR=((114, 200), (128, 240)), legL=((82, 202), (62, 238)),
           armR=((138, 128), (158, 146)), armL=((66, 112), (50, 88))),
        _p(bob=6, lean=2, capa=0.45, fx="none", arma=72, face="grit",      # atk5 prepara (baixo)
           armR=((126, 140), (138, 168)), armL=((68, 130), (56, 154)),
           legR=((112, 204), (124, 240)), legL=((82, 204), (68, 240))),
        _p(bob=-8, lean=10, capa=0.8, fx="launcher", arma=-58, face="shout", boca=2,  # atk5 lançador
           legR=((118, 194), (134, 232)), legL=((80, 200), (60, 238)),
           armR=((138, 88), (152, 54)), armL=((64, 120), (48, 140))),
    ]
    # pesado (preparação alta + impacto no chão)
    P.append(_p(bob=-6, lean=-8, capa=0.55, fx="glow", arma=-118, face="grit",
                armR=((126, 92), (124, 50)), armL=((68, 120), (54, 142))))
    P.append(_p(bob=8, lean=20, capa=0.85, fx="slam", arma=62, face="shout", boca=2,
                legR=((121, 202), (140, 240)), legL=((78, 204), (56, 238)),
                armR=((141, 120), (159, 148)), armL=((66, 122), (50, 144))))
    # especial (carga + disparo)
    P.append(_p(bob=-3, lean=2, capa=0.55, fx="spiral", arma=-86, face="focus",
                armR=((128, 82), (136, 52)), armL=((66, 126), (54, 146))))
    P.append(_p(lean=14, capa=0.7, fx="bolt", arma=-4, face="shout", boca=2,
                legR=((118, 198), (134, 240)), legL=((80, 200), (60, 238)),
                armR=((143, 108), (162, 106)), armL=((64, 124), (48, 142))))
    # ultimate (carga com aura + liberação)
    P.append(_p(bob=-10, lean=0, capa=0.95, fx="aura", arma=-64, face="shout", boca=2,
                legR=((112, 196), (121, 234)), legL=((80, 196), (71, 234)),
                armR=((134, 90), (152, 62)), armL=((58, 90), (40, 62))))
    P.append(_p(bob=-4, lean=16, capa=0.9, fx="beam", arma=-6, face="shout", boca=2,
                legR=((120, 198), (138, 240)), legL=((78, 202), (54, 238)),
                armR=((144, 106), (164, 104)), armL=((96, 118), (128, 108))))
    # defesa / defesa perfeita
    P.append(_p(bob=5, lean=-4, capa=0.35, fx="shield", arma=-132, face="grit",
                legR=((111, 200), (119, 240)), legL=((81, 200), (73, 240)),
                armR=((118, 128), (94, 112)), armL=((74, 128), (104, 124))))
    P.append(_p(bob=2, lean=4, capa=0.6, fx="parry", arma=-96, face="grit",
                legR=((114, 200), (126, 240)), legL=((80, 200), (66, 238)),
                armR=((130, 112), (142, 84)), armL=((72, 122), (98, 104))))
    # apanhando leve / forte
    P.append(_p(bob=2, lean=-13, capa=0.5, fx="impact", arma=-104, face="hurt", boca=1,
                legR=((112, 198), (127, 240)), legL=((82, 196), (67, 235)),
                armR=((126, 98), (142, 74)), armL=((66, 96), (47, 73))))
    P.append(_p(bob=-6, lean=-24, capa=0.8, fx="impact2", arma=-140, face="hurt", boca=2,
                legR=((116, 192), (136, 228)), legL=((80, 196), (58, 232)),
                armR=((122, 88), (146, 58)), armL=((64, 88), (40, 62))))
    # caído / levantando / K.O.
    P.append(_p(face="hurt", boca=1, fx="none", deitado=True, arma=-20,
                armR=((124, 120), (142, 142)), armL=((68, 120), (50, 142))))
    P.append(_p(bob=26, lean=10, capa=0.4, fx="dust", arma=58, face="grit", ajoelhado=True,
                legR=((118, 214), (128, 240)), legL=((82, 220), (66, 240)),
                armR=((130, 150), (142, 196)), armL=((70, 148), (58, 188))))
    P.append(_p(face="ko", fx="stars", deitado=True, arma=-20,
                armR=((124, 120), (142, 142)), armL=((68, 120), (50, 142))))
    # vitória (2): pulinho com arma erguida + pose triunfal
    P.append(_p(bob=-17, lean=-2, capa=0.75, fx="sparkle", arma=-86, face="smile", boca=1,
                legR=((114, 192), (128, 216)), legL=((80, 196), (68, 222)),
                armR=((129, 88), (138, 58)), armL=((61, 94), (48, 68))))
    P.append(_p(bob=-2, lean=-3, capa=0.55, fx="sparkle", arma=-70, face="smile",
                armR=((128, 100), (142, 74)), armL=((66, 124), (54, 148))))
    # entrada: braços abertos, capa voando
    P.append(_p(bob=-3, lean=0, capa=0.92, fx="ring", arma=-56, face="smile", boca=1,
                armR=((135, 102), (153, 82)), armL=((57, 102), (39, 82))))
    # falando (2): boca aberta gesticulando / boca fechada outra mão
    P.append(_p(bob=-1, capa=0.36, fx="none", arma=-52, face="talk", boca=1,
                armR=((126, 116), (140, 96)), armL=((70, 128), (62, 154))))
    P.append(_p(bob=1, capa=0.36, fx="none", arma=-30, face="talk", boca=0,
                armR=((120, 130), (124, 156)), armL=((66, 116), (50, 98))))
    assert len(P) == 42, len(P)
    return P

POSES = _poses()

# ------------------------------------------------------------- desenho
class Ctx:
    """Desenha no espaço 192x256 (2x) com escala/inclinação do personagem."""
    def __init__(self, img, bulk=1.0, lean=0, bob=0):
        self.d = ImageDraw.Draw(img, "RGBA")
        self.bulk, self.lean, self.bob = bulk, lean, bob
    def T(self, x, y):
        xx = 96 + (x - 96) * self.bulk + self.lean * (244 - y) / 244.0
        yy = y + self.bob
        return (xx * SS, yy * SS)
    def poly(self, pts, c):
        self.d.polygon([self.T(x, y) for x, y in pts], fill=c)
    def line(self, pts, c, w=3):
        self.d.line([self.T(x, y) for x, y in pts], fill=c,
                    width=max(1, int(w * SS)), joint="curve")
    def ell(self, cx, cy, rx, ry, c):
        x0, y0 = self.T(cx - rx, cy - ry); x1, y1 = self.T(cx + rx, cy + ry)
        self.d.ellipse([x0, y0, x1, y1], fill=c)
    def circ(self, cx, cy, r, c):
        self.ell(cx, cy, r, r, c)
    def arc(self, cx, cy, rx, ry, a0, a1, c, w=3):
        x0, y0 = self.T(cx - rx, cy - ry); x1, y1 = self.T(cx + rx, cy + ry)
        self.d.arc([x0, y0, x1, y1], a0, a1, fill=c, width=max(1, int(w * SS)))
    def limb(self, p0, p1, p2, c, w0=17, w1=12):
        """Membro afunilado com sombra inferior e brilho superior."""
        for a, b, wa, wb in ((p0, p1, w0, (w0 + w1) / 2), (p1, p2, (w0 + w1) / 2, w1)):
            dx, dy = b[0] - a[0], b[1] - a[1]
            n = max(1.0, math.hypot(dx, dy)); px, py = -dy / n, dx / n
            self.poly([(a[0] + px * wa / 2, a[1] + py * wa / 2),
                       (b[0] + px * wb / 2, b[1] + py * wb / 2),
                       (b[0] - px * wb / 2, b[1] - py * wb / 2),
                       (a[0] - px * wa / 2, a[1] - py * wa / 2)], c)
            sgn = 1 if py > 0 else -1
            self.line([(a[0] + px * wa / 2 * sgn * 0.7, a[1] + py * wa / 2 * sgn * 0.7),
                       (b[0] + px * wb / 2 * sgn * 0.7, b[1] + py * wb / 2 * sgn * 0.7)],
                      shade(c, 0.7), max(2, wa * 0.34))
            self.line([(a[0] - px * wa / 2 * sgn * 0.64, a[1] - py * wa / 2 * sgn * 0.64),
                       (b[0] - px * wb / 2 * sgn * 0.64, b[1] - py * wb / 2 * sgn * 0.64)],
                      shade(c, 1.24), max(2, wa * 0.26))
        self.circ(p1[0], p1[1], w1 * 0.54, c)

def _cabelo(ctx, ch, hx, hy, hrx, hry, flow):
    hair, style = ch["cabelo"], ch["estilo"]
    dark, light = shade(hair, 0.6), shade(hair, 1.38)
    back = -15 * flow
    if style == "bald":
        ctx.arc(hx, hy - 2, hrx * 0.94, hry * 0.94, 195, 345, shade(hair, 1.1), 5)
        ctx.ell(hx - hrx * 0.4, hy - hry * 0.6, hrx * 0.36, hry * 0.2, (255, 255, 255, 80))
        # veias/testa marcada
        ctx.line([(hx - 8, hy - hry * 0.42), (hx + 10, hy - hry * 0.5)], shade(hair, 0.82), 2)
        return
    if style == "ears":
        skin = ch["pele"]
        for sgn in (-1, 1):
            ctx.poly([(hx + sgn * hrx * 0.66, hy - hry * 0.4),
                      (hx + sgn * (hrx + 34), hy - hry * 1.05),
                      (hx + sgn * (hrx + 29), hy + hry * 0.02),
                      (hx + sgn * hrx * 0.85, hy + hry * 0.32)], skin)
            ctx.poly([(hx + sgn * hrx * 0.85, hy - hry * 0.34),
                      (hx + sgn * (hrx + 22), hy - hry * 0.78),
                      (hx + sgn * (hrx + 19), hy - hry * 0.04)], shade(skin, 0.78))
        ctx.arc(hx, hy - 4, hrx * 0.78, hry * 0.78, 200, 340, shade(skin, 0.84), 3)
        return
    longo = style in ("long", "beard", "beard2", "beard3", "wild", "bushy", "ponytail")
    # massa principal
    ctx.ell(hx + back * 0.4, hy - hry * 0.86, hrx * 1.12, hry * 0.56, hair)
    ctx.ell(hx - hrx * 0.3 + back * 0.4, hy - hry * 1.04, hrx * 0.64, hry * 0.38, shade(hair, 1.16))
    if style == "bushy":  # cachos volumosos
        rnd = random.Random(7)
        for i in range(26):
            a = math.pi + i / 25 * math.pi
            cx = hx + math.cos(a) * hrx * 1.06 + back * 0.4
            cy = hy - hry * 0.55 + math.sin(a) * hry * 0.72
            ctx.circ(cx, cy, 9 + rnd.random() * 6, shade(hair, 0.92 + rnd.random() * 0.3))
        for sgn in (-1, 1):
            for j in range(4):
                ctx.circ(hx + sgn * hrx * 1.02 + back * (0.4 + j * 0.2),
                         hy - hry * 0.1 + j * 15, 11 - j, shade(hair, 0.95 + j * 0.07))
    if longo and style != "bushy":
        comp = {"wild": 78, "long": 70, "ponytail": 30}.get(style, 48)
        for sgn in (-1, 1):
            x = hx + sgn * hrx * 1.0
            ctx.poly([(x - sgn * 6, hy - hry * 0.62), (x + sgn * 9, hy - hry * 0.55),
                      (x + sgn * 10 + back, hy + comp * 0.55),
                      (x + sgn * 2 + back * 1.35, hy + comp),
                      (x - sgn * 6 + back, hy + comp * 0.6)], hair)
            ctx.poly([(x - sgn * 5 + back * 1.25, hy + comp * 0.8),
                      (x + sgn * 3 + back * 1.5, hy + comp + 14),
                      (x + sgn * 8 + back, hy + comp * 0.68)], hair)
            ctx.line([(x + sgn * 3, hy - hry * 0.3), (x + sgn * 5 + back, hy + comp * 0.7)], dark, 3)
            ctx.line([(x - sgn * 2, hy - hry * 0.35), (x - sgn * 1 + back, hy + comp * 0.55)], light, 2.5)
    if style == "ponytail":
        ctx.poly([(hx - hrx * 0.7, hy - hry * 0.95), (hx - hrx * 1.5 + back, hy - hry * 0.2),
                  (hx - hrx * 1.25 + back * 1.4, hy + 62), (hx - hrx * 0.75, hy + 30)], hair)
        ctx.line([(hx - hrx * 0.95, hy - hry * 0.6), (hx - hrx * 1.15 + back, hy + 44)], light, 3)
        ctx.circ(hx - hrx * 0.72, hy - hry * 0.92, 5, (168, 34, 44))
    if style in ("messy", "wild"):
        for i in range(10):
            x = hx - hrx + i * (hrx * 2 / 9)
            h = 20 + (i * 7) % 16
            ctx.poly([(x - 6.5, hy - hry * 0.8), (x + 2 + back, hy - hry * 0.82 - h),
                      (x + 8.5, hy - hry * 0.76)], hair)
            ctx.poly([(x - 2, hy - hry * 0.82), (x + 2 + back, hy - hry * 0.82 - h),
                      (x + 4.5, hy - hry * 0.78)], light)
    if style == "slick":
        for i in range(5):
            ctx.arc(hx + back * 0.4, hy - hry * 0.7, hrx * (1.06 - i * 0.13),
                    hry * (0.62 - i * 0.08), 185, 352, dark if i % 2 else light, 2.5)
    if style in ("short", "wavy"):
        ctx.ell(hx, hy - hry * 0.8, hrx * 1.06, hry * 0.52, hair)
        if style == "wavy":
            for i in range(6):
                x = hx - hrx * 0.85 + i * hrx * 0.34
                ctx.arc(x, hy - hry * 0.92, 9, 8, 180, 360, light, 3)
    if style == "bun":
        ctx.ell(hx, hy - hry * 0.78, hrx * 1.07, hry * 0.54, hair)
        ctx.circ(hx - 4, hy - hry * 1.36, 12.5, hair)
        ctx.arc(hx - 4, hy - hry * 1.36, 9.5, 9.5, 200, 330, light, 3)
    if style != "bun":
        for i in range(6):  # franja em mechas
            x = hx - hrx * 0.85 + i * (hrx * 1.7 / 5)
            drop = 8 + (i * 5) % 12
            ctx.poly([(x - 6.5, hy - hry * 0.98), (x + 6.5, hy - hry * 0.98),
                      (x + 2 + back * 0.4, hy - hry * 0.6 + drop)], hair)
            ctx.line([(x - 2, hy - hry * 0.95), (x + 1 + back * 0.4, hy - hry * 0.66 + drop)], light, 1.8)
    ctx.arc(hx - 3 + back * 0.4, hy - hry * 0.78, hrx * 0.88, hry * 0.48, 195, 320, light, 4)
    for i in range(5):
        x = hx - hrx * 0.7 + i * hrx * 0.35
        ctx.line([(x, hy - hry * 1.14), (x + back * 0.6, hy - hry * 0.66)], dark, 2)

def _barba(ctx, ch, hx, hy, hrx, hry):
    style = ch["estilo"]
    if style not in ("beard", "beard2", "beard3") and ch.get("acc") != "barba_curta":
        return
    hair = ch["cabelo"]
    if ch.get("acc") == "barba_curta":
        ctx.arc(hx, hy + hry * 0.34, hrx * 0.82, hry * 0.62, 15, 165, shade(hair, 0.9), 7)
        return
    dark, light = shade(hair, 0.7), shade(hair, 1.18)
    comp = {"beard": 82, "beard2": 66, "beard3": 42}[style]
    larg = hrx * 1.04 if style == "beard2" else hrx * 0.9
    ctx.poly([(hx - larg, hy + hry * 0.0), (hx - larg * 0.55, hy + hry * 0.44),
              (hx, hy + hry * 0.58), (hx + larg * 0.55, hy + hry * 0.44),
              (hx + larg, hy + hry * 0.0), (hx + larg * 0.74, hy + comp * 0.7),
              (hx + larg * 0.26, hy + comp), (hx, hy + comp * 0.88),
              (hx - larg * 0.3, hy + comp * 1.04), (hx - larg * 0.77, hy + comp * 0.66)], hair)
    for i in range(6):
        x = hx - larg * 0.7 + i * larg * 0.28
        ctx.line([(x, hy + hry * 0.4), (x * 0.97 + hx * 0.03, hy + comp * (0.72 + (i % 3) * 0.1))],
                 dark if i % 2 else light, 2.5)
    # bigode
    ctx.ell(hx, hy + hry * 0.42, hrx * 0.52, hry * 0.17, shade(hair, 1.05))

def _rosto(ctx, cid, ch, hx, hy, hrx, hry, face, boca):
    skin = ch["pele"]
    # orelhas + rosto com sombra lateral
    if ch["estilo"] != "ears":
        for sgn in (-1, 1):
            ctx.ell(hx + sgn * hrx * 0.98, hy + 2, 6, 9, shade(skin, 0.92))
    ctx.ell(hx, hy, hrx, hry, skin)
    ctx.ell(hx + hrx * 0.52, hy + hry * 0.18, hrx * 0.5, hry * 0.78, shade(skin, 0.93))
    ctx.ell(hx - hrx * 0.34, hy - hry * 0.3, hrx * 0.52, hry * 0.5, shade(skin, 1.06))
    # bochechas
    for sgn in (-1, 1):
        ctx.ell(hx + sgn * hrx * 0.58, hy + hry * 0.34, 7.5, 4.5, (246, 150, 140, 90))
    if ch.get("acc") == "sardas":
        for i in range(7):
            ctx.circ(hx - 12 + i * 4, hy + hry * 0.22 + (i % 2) * 2.5, 1.5, (196, 120, 80))
    if cid in ("harry", "harry_mestre"):  # cicatriz de raio
        ctx.line([(hx + 13, hy - hry * 0.72), (hx + 8, hy - hry * 0.52),
                  (hx + 14, hy - hry * 0.52), (hx + 9, hy - hry * 0.34)], (206, 110, 92), 2.6)
    if ch.get("acc") == "cicatriz":
        ctx.line([(hx - 16, hy - hry * 0.3), (hx - 4, hy + hry * 0.34)], (206, 140, 118), 2.4)
        ctx.line([(hx + 6, hy - hry * 0.44), (hx + 15, hy + hry * 0.1)], (206, 140, 118), 2)
    # olhos grandes anime
    olho_y = hy + hry * 0.02
    for sgn in (-1, 1):
        ex = hx + sgn * hrx * 0.42
        if face == "ko":
            ctx.line([(ex - 6, olho_y - 6), (ex + 6, olho_y + 6)], (40, 32, 40), 3)
            ctx.line([(ex - 6, olho_y + 6), (ex + 6, olho_y - 6)], (40, 32, 40), 3)
            continue
        if face == "smile" and boca == 0:
            ctx.arc(ex, olho_y + 2, 7, 6, 200, 340, (40, 32, 40), 3.2)
            continue
        ctx.ell(ex, olho_y, 7.6, 10.5, (255, 255, 255))
        ctx.ell(ex + 1.2, olho_y + 0.5, 5.4, 8.6, ch["olhos"])
        ctx.ell(ex + 1.2, olho_y + 0.5, 2.7, 5.2, (24, 20, 30))
        ctx.circ(ex - 0.6, olho_y - 3.6, 2.1, (255, 255, 255))
        ctx.circ(ex + 2.8, olho_y + 3.4, 1.2, (255, 255, 255, 220))
        ctx.arc(ex, olho_y - 1, 8.2, 10.8, 190, 355, (34, 26, 34), 3.4)  # cílio
        if cid in ("bellatrix", "hermione", "ginny", "luna", "mcgonagall", "umbridge"):
            ctx.line([(ex + sgn * 7, olho_y - 6), (ex + sgn * 11, olho_y - 10)], (34, 26, 34), 2.4)
    if ch.get("acc") == "olho":  # olho mágico do Moody
        ex = hx - hrx * 0.42
        ctx.circ(ex, olho_y, 11.5, (86, 168, 232))
        ctx.circ(ex + 2, olho_y - 1, 5.2, (16, 30, 60))
        ctx.circ(ex - 2, olho_y - 4, 2.6, (255, 255, 255))
        ctx.arc(ex, olho_y, 12.5, 12.5, 0, 360, (70, 54, 40), 3.4)
        ctx.line([(hx - hrx, hy - hry * 0.34), (hx + hrx * 0.9, hy - hry * 0.52)], (70, 54, 40), 4.5)
    # sobrancelhas por expressão
    brow = {"grit": 7, "shout": 6, "hurt": -6, "focus": 4, "ko": -4}.get(face, 0)
    for sgn in (-1, 1):
        ex = hx + sgn * hrx * 0.42
        ctx.line([(ex - 8, olho_y - 15 - brow * 0.4), (ex + 8, olho_y - 15 + brow * sgn * 0.55)],
                 shade(ch["cabelo"], 0.8) if ch["estilo"] not in ("bald", "ears") else shade(skin, 0.7), 3.4)
    # nariz
    if cid == "voldemort":
        for sgn in (-1, 1):
            ctx.line([(hx + sgn * 3.5, hy + hry * 0.3), (hx + sgn * 4.5, hy + hry * 0.42)],
                     shade(skin, 0.66), 2.4)
    else:
        ctx.line([(hx + 2.5, hy + hry * 0.16), (hx + 4.5, hy + hry * 0.34), (hx + 1, hy + hry * 0.4)],
                 shade(skin, 0.78), 2.2)
    # boca
    my = hy + hry * 0.62
    tem_barba = ch["estilo"] in ("beard", "beard2", "beard3")
    if not tem_barba:
        if boca == 2 or face == "shout":
            ctx.ell(hx + 1, my + 2, 8.5, 10, (122, 44, 48))
            ctx.ell(hx + 1, my + 7, 6, 4.6, (214, 104, 110))
            ctx.poly([(hx - 6.5, my - 6), (hx + 8.5, my - 6), (hx + 7, my - 1.5), (hx - 5, my - 1.5)],
                     (255, 255, 255))
        elif boca == 1:
            ctx.ell(hx + 1, my + 1.5, 6.4, 6.8, (140, 62, 64))
            ctx.ell(hx + 1, my + 5, 4.4, 3.2, (220, 118, 122))
        elif face == "smile":
            ctx.arc(hx + 1, my - 4, 9.5, 8, 25, 155, (150, 84, 76), 3.2)
        elif face in ("grit", "hurt"):
            ctx.line([(hx - 7, my), (hx + 8, my + 1.5)], (150, 84, 76), 3.2)
            for i in range(4):
                ctx.line([(hx - 4 + i * 4, my - 2.4), (hx - 4 + i * 4, my + 3)], (255, 255, 255), 1.8)
        elif face == "ko":
            ctx.ell(hx + 1, my + 1, 5.5, 4, (140, 80, 80))
        else:
            ctx.arc(hx + 1, my - 3, 7.5, 6, 30, 150, (164, 96, 86), 2.8)
    # óculos
    if ch.get("acc") in ("oculos", "oculos2"):
        cor_oc = (36, 30, 36) if ch["acc"] == "oculos" else (238, 120, 170)
        for sgn in (-1, 1):
            ex = hx + sgn * hrx * 0.42
            r = 12.5 if ch["acc"] == "oculos" else 14
            ctx.arc(ex, olho_y, r, r * 0.92, 0, 360, cor_oc, 3)
            if ch["acc"] == "oculos2":
                ctx.circ(ex, olho_y, 4.5, (140, 210, 240, 150))
        ctx.line([(hx - hrx * 0.42 + 12, olho_y - 2), (hx + hrx * 0.42 - 12, olho_y - 2)], cor_oc, 3)
        ctx.line([(hx - hrx * 0.42 - 12, olho_y - 3), (hx - hrx - 2, olho_y - 7)], cor_oc, 2.6)
        ctx.line([(hx + hrx * 0.42 + 12, olho_y - 3), (hx + hrx + 2, olho_y - 7)], cor_oc, 2.6)

def _acessorio_cabeca(ctx, cid, ch, hx, hy, hrx, hry):
    acc = ch.get("acc")
    if acc == "chapeu":  # chapéu pontudo do Dumbledore
        cor = (74, 54, 136)
        ctx.ell(hx, hy - hry * 0.86, hrx * 1.5, 9, shade(cor, 0.85))
        ctx.poly([(hx - hrx * 0.92, hy - hry * 0.86), (hx + hrx * 0.92, hy - hry * 0.86),
                  (hx + 26, hy - hry * 2.15), (hx + 8, hy - hry * 1.5)], cor)
        ctx.line([(hx - hrx * 0.8, hy - hry * 0.98), (hx + hrx * 0.8, hy - hry * 0.98)],
                 (232, 200, 120), 5)
        ctx.circ(hx + 24, hy - hry * 2.08, 5, (255, 226, 140))
    elif acc == "chapeu2":  # chapéu da McGonagall
        cor = (30, 72, 50)
        ctx.ell(hx, hy - hry * 0.88, hrx * 1.42, 8.5, shade(cor, 0.85))
        ctx.poly([(hx - hrx * 0.88, hy - hry * 0.88), (hx + hrx * 0.88, hy - hry * 0.88),
                  (hx + 12, hy - hry * 1.95)], cor)
        ctx.line([(hx - hrx * 0.76, hy - hry * 1.0), (hx + hrx * 0.76, hy - hry * 1.0)],
                 (212, 178, 88), 4.5)
        ctx.circ(hx + 30, hy - hry * 0.98, 6.5, (212, 178, 88))  # broche/pena
        ctx.line([(hx + 30, hy - hry * 0.98), (hx + 44, hy - hry * 1.5)], (90, 160, 110), 4)
    elif acc == "laco":
        for sgn in (-1, 1):
            ctx.poly([(hx + 14, hy - hry * 1.18), (hx + 14 + sgn * 20, hy - hry * 1.42),
                      (hx + 14 + sgn * 21, hy - hry * 0.96)], (244, 120, 172))
        ctx.circ(hx + 14, hy - hry * 1.18, 6.5, (255, 190, 220))
    elif acc == "coroa":  # coroa dourada do Rei Arthur
        y0 = hy - hry * 1.02
        ctx.poly([(hx - hrx * 0.86, y0), (hx - hrx * 0.86, y0 - 20), (hx - hrx * 0.44, y0 - 8),
                  (hx, y0 - 26), (hx + hrx * 0.44, y0 - 8), (hx + hrx * 0.86, y0 - 20),
                  (hx + hrx * 0.86, y0)], (240, 196, 72))
        ctx.line([(hx - hrx * 0.86, y0 - 2), (hx + hrx * 0.86, y0 - 2)], (196, 148, 40), 4)
        for dx, cor_gema in ((-0.55, (200, 40, 60)), (0, (52, 110, 220)), (0.55, (40, 180, 110))):
            ctx.circ(hx + hrx * dx, y0 - 7, 4.6, cor_gema)
            ctx.circ(hx + hrx * dx - 1.4, y0 - 8.6, 1.5, (255, 255, 255))
        for dx in (-0.86, 0, 0.86):
            ctx.circ(hx + hrx * dx, y0 - (27 if dx == 0 else 21), 3.6, (255, 226, 140))

def _arma(ctx, ch, mao, ang_graus, fx):
    """Desenha a arma na mão direita apontando no ângulo dado."""
    a = math.radians(ang_graus)
    dx, dy = math.cos(a), math.sin(a)
    px, py = -dy, dx
    tipo = ch["arma"]
    if tipo == "nenhuma":  # Dobby: estalo de dedos
        for i in range(4):
            ang = a + (i - 1.5) * 0.5
            ctx.line([mao, (mao[0] + math.cos(ang) * 17, mao[1] + math.sin(ang) * 17)],
                     (255, 226, 140, 220), 2.6)
        ctx.circ(mao[0] + dx * 8, mao[1] + dy * 8, 5, (255, 240, 180, 200))
        return
    if tipo == "espada":  # Excalibur na mão do Arthur (versão sprite)
        comp = 92
        ponta = (mao[0] + dx * comp, mao[1] + dy * comp)
        base = (mao[0] + dx * 13, mao[1] + dy * 13)
        ctx.poly([(base[0] + px * 5.5, base[1] + py * 5.5),
                  (ponta[0] + px * 1.2, ponta[1] + py * 1.2),
                  (mao[0] + dx * (comp + 13), mao[1] + dy * (comp + 13)),
                  (ponta[0] - px * 1.2, ponta[1] - py * 1.2),
                  (base[0] - px * 5.5, base[1] - py * 5.5)], (226, 234, 246))
        ctx.line([base, ponta], (168, 184, 206), 2.6)               # fio central
        ctx.line([(base[0] + px * 3.4, base[1] + py * 3.4),
                  (ponta[0] + px * 0.8, ponta[1] + py * 0.8)], (255, 255, 255), 2.2)
        for t in (0.3, 0.5, 0.7):  # runas douradas
            rx, ry = mao[0] + dx * comp * t, mao[1] + dy * comp * t
            ctx.line([(rx - px * 3, ry - py * 3), (rx + px * 3, ry + py * 3)], (232, 184, 64), 2)
        guarda = (mao[0] + dx * 11, mao[1] + dy * 11)
        ctx.line([(guarda[0] + px * 15, guarda[1] + py * 15),
                  (guarda[0] - px * 15, guarda[1] - py * 15)], (232, 184, 64), 6.5)
        ctx.circ(guarda[0], guarda[1], 6, (52, 110, 220))           # safira
        ctx.circ(guarda[0] - 1.8, guarda[1] - 1.8, 2, (200, 226, 255))
        ctx.line([(mao[0] - dx * 3, mao[1] - dy * 3), (mao[0] + dx * 9, mao[1] + dy * 9)],
                 (44, 74, 150), 8)                                    # cabo azul
        pomo = (mao[0] - dx * 7, mao[1] - dy * 7)
        ctx.circ(pomo[0], pomo[1], 6, (232, 184, 64))
        ctx.circ(pomo[0], pomo[1], 3, (52, 110, 220))
        return
    if tipo == "guarda-chuva":  # Hagrid
        ponta = (mao[0] + dx * 58, mao[1] + dy * 58)
        ctx.line([(mao[0] - dx * 12, mao[1] - dy * 12), ponta], (110, 76, 48), 6)
        ctx.poly([(ponta[0] + px * 30 - dx * 16, ponta[1] + py * 30 - dy * 16),
                  (ponta[0] + dx * 20, ponta[1] + dy * 20),
                  (ponta[0] - px * 30 - dx * 16, ponta[1] - py * 30 - dy * 16),
                  (ponta[0] - dx * 6, ponta[1] - dy * 6)], (238, 140, 176))
        ctx.line([ponta, (ponta[0] + dx * 22, ponta[1] + dy * 22)], (150, 90, 110), 3.4)
        return
    if tipo == "bengala":  # Lucius
        ponta = (mao[0] + dx * 66, mao[1] + dy * 66)
        ctx.line([(mao[0] - dx * 10, mao[1] - dy * 10), ponta], (30, 30, 36), 7)
        cab = (mao[0] - dx * 14, mao[1] - dy * 14)
        ctx.ell(cab[0], cab[1], 9, 7, (196, 206, 200))
        ctx.circ(cab[0] + 4, cab[1] - 2, 2, (44, 128, 78))
        ctx.line([(cab[0] + 8, cab[1] + 2), (cab[0] + 14, cab[1] + 5)], (196, 60, 60), 2)
        ctx.circ(ponta[0], ponta[1], 4.5, (170, 230, 190, 200))
        return
    # varinha
    comp = 46
    ponta = (mao[0] + dx * comp, mao[1] + dy * comp)
    ctx.line([(mao[0] - dx * 9, mao[1] - dy * 9), ponta], (104, 70, 42), 6.5)
    ctx.line([(mao[0] - dx * 9, mao[1] - dy * 9), (mao[0] + dx * 8, mao[1] + dy * 8)],
             (74, 48, 30), 8)  # cabo
    ctx.line([(mao[0] + dx * 14, mao[1] + dy * 14), ponta], (150, 104, 62), 3)
    brilho = fx in ("glow", "spiral", "aura", "bolt", "beam", "slash1", "slash2",
                    "slash3", "thrust", "launcher", "slam", "parry", "ring")
    if brilho:
        cor = ch["emblema"]
        ctx.circ(ponta[0], ponta[1], 9, alpha(cor, 70))
        ctx.circ(ponta[0], ponta[1], 5, alpha(mixc(cor, (255, 255, 255), 0.55), 220))
        ctx.circ(ponta[0], ponta[1], 2.4, (255, 255, 255))

def _fx(ctx, ch, pose, mao_r):
    fx = pose["fx"]
    cor = ch["emblema"]
    claro = mixc(cor, (255, 255, 255), 0.6)
    if fx in ("slash1", "slash2", "slash3", "launcher"):
        cx, cy = mao_r[0] + 6, mao_r[1]
        a0, a1 = {"slash1": (-58, 42), "slash2": (-95, 18), "slash3": (-20, 78),
                  "launcher": (-118, -18)}[fx]
        for r, w, c in ((64, 15, alpha(cor, 90)), (60, 9, alpha(claro, 170)),
                        (56, 4.5, (255, 255, 255, 235))):
            ctx.arc(cx - 34, cy, r, r * 0.92, a0, a1, c, w)
    elif fx == "thrust":
        for i, dy in enumerate((-14, 0, 14)):
            ctx.line([(mao_r[0] + 8, mao_r[1] + dy), (mao_r[0] + 62 - abs(dy), mao_r[1] + dy * 0.4)],
                     alpha(claro, 200 - i * 40), 4 - i * 0.7)
    elif fx == "slam":
        for i in range(7):
            ang = -math.pi / 2 + (i - 3) * 0.42
            ctx.line([(mao_r[0] + 16, 242),
                      (mao_r[0] + 16 + math.cos(ang) * 44, 242 + math.sin(ang) * 34)],
                     alpha(claro, 210), 4.5)
        ctx.ell(mao_r[0] + 16, 244, 42, 8, alpha(cor, 110))
    elif fx == "bolt":
        pts = [(mao_r[0] + 34, mao_r[1] - 4)]
        for i in range(1, 5):
            pts.append((mao_r[0] + 34 + i * 13, mao_r[1] - 4 + (10 if i % 2 else -10)))
        ctx.line(pts, alpha(claro, 230), 5)
        ctx.line(pts, (255, 255, 255), 2.2)
    elif fx == "beam":
        ctx.poly([(mao_r[0] + 30, mao_r[1] - 13), (192, mao_r[1] - 26),
                  (192, mao_r[1] + 26), (mao_r[0] + 30, mao_r[1] + 13)], alpha(cor, 105))
        ctx.poly([(mao_r[0] + 30, mao_r[1] - 6), (192, mao_r[1] - 11),
                  (192, mao_r[1] + 11), (mao_r[0] + 30, mao_r[1] + 6)], alpha(claro, 200))
        ctx.line([(mao_r[0] + 30, mao_r[1]), (192, mao_r[1])], (255, 255, 255), 4)
    elif fx == "spiral":
        for i in range(3):
            ctx.arc(mao_r[0] + 4, mao_r[1] - 34, 17 - i * 4.5, 17 - i * 4.5,
                    i * 70, i * 70 + 250, alpha(claro, 210 - i * 45), 3.4)
    elif fx == "aura":
        for i in range(9):
            x = 52 + i * 11
            h = 74 + (i * 37) % 66
            ctx.poly([(x - 9, 244), (x + (i % 3 - 1) * 7, 244 - h), (x + 9, 244)],
                     alpha(cor, 66 + (i % 3) * 26))
    elif fx == "shield":
        ctx.arc(104, 138, 56, 84, -72, 72, (140, 210, 255, 120), 9)
        ctx.arc(104, 138, 56, 84, -72, 72, (220, 245, 255, 200), 3.4)
    elif fx == "parry":
        cx, cy = mao_r[0] + 16, mao_r[1] - 22
        for i in range(8):
            ang = i / 8 * math.tau
            ctx.line([(cx + math.cos(ang) * 7, cy + math.sin(ang) * 7),
                      (cx + math.cos(ang) * 27, cy + math.sin(ang) * 27)],
                     (255, 240, 170, 235), 4)
        ctx.circ(cx, cy, 8, (255, 252, 230))
    elif fx in ("impact", "impact2"):
        cx, cy = 118, 96
        n = 7 if fx == "impact" else 10
        r = 26 if fx == "impact" else 38
        for i in range(n):
            ang = i / n * math.tau + 0.4
            ctx.line([(cx + math.cos(ang) * 8, cy + math.sin(ang) * 8),
                      (cx + math.cos(ang) * r, cy + math.sin(ang) * r)],
                     (255, 214, 110, 230), 4.4)
        ctx.circ(cx, cy, 7.5, (255, 246, 210))
    elif fx == "speed":
        for i, y in enumerate((84, 118, 152, 188)):
            ctx.line([(8 + (i % 2) * 16, y), (58 + (i % 2) * 10, y)], (220, 236, 255, 150), 3.6)
    elif fx == "spin":
        ctx.arc(96, 140, 66, 96, 130, 300, alpha(claro, 150), 7)
    elif fx == "ring":
        ctx.ell(96, 240, 58, 13, alpha(cor, 90))
        ctx.arc(96, 240, 58, 13, 0, 360, alpha(claro, 220), 3.6)
        for i in range(8):
            ang = i / 8 * math.tau
            ctx.circ(96 + math.cos(ang) * 52, 240 + math.sin(ang) * 11, 3.2, claro)
    elif fx == "sparkle":
        rnd = random.Random(11)
        for i in range(12):
            x, y = 36 + rnd.random() * 122, 34 + rnd.random() * 150
            ctx.line([(x - 6, y), (x + 6, y)], alpha(claro, 220), 2.6)
            ctx.line([(x, y - 6), (x, y + 6)], alpha(claro, 220), 2.6)
    elif fx == "stars":
        for i, (x, y) in enumerate(((58, 196), (96, 184), (134, 196))):
            for k in range(4):
                ang = k / 4 * math.tau + i
                ctx.line([(x, y), (x + math.cos(ang) * 9, y + math.sin(ang) * 9)],
                         (255, 226, 110), 3.2)
    elif fx == "dust":
        for i in range(6):
            ctx.ell(52 + i * 17, 242, 13, 5.5, (206, 192, 168, 110))

def desenhar_personagem(cid, pose, escala_extra=1.0):
    """Um frame 192x256 (RGBA) do personagem na pose dada."""
    ch = CHARS[cid]
    img = Image.new("RGBA", (FW * SS, FH * SS), (0, 0, 0, 0))
    ctx = Ctx(img, bulk=ch["bulk"], lean=pose["lean"], bob=pose["bob"])
    roupa, trim, capa_cor = ch["roupa"], ch["trim"], ch["capa"]
    armadura = ch.get("armadura", False)
    # aura atrás de tudo
    if pose["fx"] == "aura":
        _fx(ctx, ch, pose, pose["armR"][1])
    # capa fluindo para trás
    fluxo = pose["capa"]
    bx = 78 - 46 * fluxo
    ctx.poly([(84, 96), (110, 100), (104, 168), (96 - 20 * fluxo, 236),
              (bx - 12, 228), (bx, 150), (76, 108)], capa_cor)
    for i in range(3):  # dobras da capa
        x = 82 - i * 9 - 22 * fluxo
        ctx.line([(x + 12, 112), (x, 222)], shade(capa_cor, 0.72), 4)
        ctx.line([(x + 17, 112), (x + 6, 214)], shade(capa_cor, 1.22), 2.6)
    ctx.line([(bx - 10, 226), (96 - 20 * fluxo, 234)], trim, 4)  # barra da capa
    # braço de trás (esquerdo)
    ombro_l, ombro_r = (76, 110), (116, 110)
    cot_l, mao_l = pose["armL"]; cot_r, mao_r = pose["armR"]
    manga = shade(roupa, 0.88)
    ctx.limb(ombro_l, cot_l, mao_l, manga, 19, 13)
    ctx.circ(mao_l[0], mao_l[1], 8, ch["pele"])
    # pernas + sapatos
    for (joelho, pe), tom in ((pose["legL"], 0.9), (pose["legR"], 1.0)):
        quadril = (86 if tom < 1 else 106, 162)
        ctx.limb(quadril, joelho, (pe[0], pe[1] - 7), shade(ch["calca"], tom), 20, 14)
        ctx.poly([(pe[0] - 9, pe[1] - 8), (pe[0] + 13, pe[1] - 8),
                  (pe[0] + 17, pe[1] + 1), (pe[0] - 10, pe[1] + 1)],
                 (44, 34, 30) if not armadura else (150, 156, 172))
        ctx.line([(pe[0] - 8, pe[1] - 7), (pe[0] + 12, pe[1] - 7)],
                 (96, 74, 58) if not armadura else (232, 184, 64), 3)
    # torso: manto/armadura
    ctx.poly([(74, 102), (118, 102), (124, 168), (116, 206), (76, 206), (68, 168)], roupa)
    ctx.poly([(74, 102), (96, 102), (96, 206), (76, 206), (68, 168)], shade(roupa, 1.1))
    ctx.poly([(108, 102), (118, 102), (124, 168), (116, 206), (104, 206)], shade(roupa, 0.8))
    for i in range(4):  # dobras do manto
        x = 80 + i * 11
        ctx.line([(x, 150), (x - 3, 202)], shade(roupa, 0.74), 3.4)
    ctx.line([(76, 204), (116, 204)], trim, 4.5)  # barra
    if armadura:
        # peitoral prateado com brilho, faixas douradas e emblema do reino
        ctx.poly([(76, 104), (116, 104), (120, 150), (96, 164), (72, 150)], (210, 217, 232))
        ctx.poly([(76, 104), (96, 104), (96, 164), (72, 150)], (232, 238, 248))
        ctx.line([(96, 106), (96, 160)], (150, 160, 182), 3.4)
        ctx.arc(96, 126, 30, 24, 15, 165, (232, 184, 64), 4.5)
        ctx.poly([(96, 114), (106, 126), (96, 146), (86, 126)], (168, 30, 38))  # escudo
        ctx.line([(96, 116), (96, 144)], (240, 210, 110), 3.4)
        ctx.line([(88, 128), (104, 128)], (240, 210, 110), 3.4)
        for i in range(3):  # tassets (saiote de placas)
            y = 168 + i * 13
            ctx.poly([(74 + i * 3, y), (118 - i * 3, y), (114 - i * 3, y + 12),
                      (78 + i * 3, y + 12)], shade((196, 202, 214), 0.92 - i * 0.08))
            ctx.line([(74 + i * 3, y + 11), (118 - i * 3, y + 11)], (232, 184, 64), 2.6)
    else:
        # gola em V com trim + camisa
        ctx.poly([(84, 100), (108, 100), (96, 132)], (240, 238, 232))
        ctx.line([(84, 100), (96, 132), (108, 100)], trim, 5)
        if ch.get("cachecol"):
            c1, c2 = ch["cachecol"]
            for i in range(4):
                y = 104 + i * 9
                ctx.poly([(82 + i * 1.5, y), (96, y + 12), (110 - i * 1.5, y),
                          (104 - i * 1.5, y - 4), (96, y + 4), (88 + i * 1.5, y - 4)],
                         c1 if i % 2 == 0 else c2)
            ctx.poly([(104, 128), (114, 132), (112, 166), (102, 160)], c1)  # ponta do cachecol
            ctx.line([(104, 140), (113, 144)], c2, 4)
            ctx.line([(103, 152), (112, 156)], c2, 4)
        if ch.get("acc") == "gravata":
            ctx.poly([(92, 104), (100, 104), (98, 140), (96, 148), (94, 140)], trim)
        if ch.get("acc") == "colar":
            ctx.arc(96, 108, 17, 15, 20, 160, (200, 200, 215), 3.4)
            ctx.circ(96, 124, 5, (150, 80, 200))
        if ch.get("acc") == "broche":
            ctx.circ(112, 122, 6.5, (232, 200, 120))
            ctx.circ(112, 122, 3, (120, 90, 200))
        if ch.get("acc") == "botao":
            for i in range(4):
                ctx.circ(96, 138 + i * 13, 3.2, (190, 200, 190))
        if ch.get("acc") == "diario":
            ctx.poly([(58, 138), (76, 134), (78, 160), (60, 164)], (52, 38, 30))
            ctx.line([(60, 146), (77, 142)], (232, 200, 120), 3)
        if ch.get("acc") == "livro":
            ctx.poly([(46, 132), (66, 128), (68, 156), (48, 160)], (110, 52, 60))
            ctx.poly([(50, 136), (64, 133), (65, 152), (51, 155)], (244, 238, 222))
        if ch.get("acc") == "planta":
            ctx.poly([(50, 146), (68, 146), (64, 164), (54, 164)], (160, 96, 58))
            for ang in (-0.9, -0.4, 0.1, 0.6):
                ctx.line([(59, 146), (59 + math.sin(ang) * 18, 146 - math.cos(ang) * 20)],
                         (70, 160, 80), 4)
        if ch.get("acc") == "meia":
            ctx.poly([(106, 128), (120, 132), (116, 156), (104, 148)], (240, 200, 80))
            ctx.line([(107, 138), (118, 142)], (200, 60, 70), 4)
        if ch.get("acc") == "cobra":
            ctx.arc(128, 196, 26, 34, 300, 130, (70, 130, 80), 8)
            ctx.ell(146, 162, 11, 8, (84, 150, 94))
            ctx.circ(150, 159, 2.4, (208, 42, 42))
            ctx.line([(156, 164), (166, 166)], (208, 60, 80), 2.4)
    # cinto + fivela
    ctx.poly([(72, 158), (120, 158), (121, 170), (71, 170)], (64, 44, 30))
    ctx.poly([(89, 159), (103, 159), (103, 169), (89, 169)], (232, 196, 96))
    ctx.poly([(93, 161), (99, 161), (99, 167), (93, 167)], (120, 88, 36))
    if ch.get("acc") == "cinto":
        ctx.circ(116, 176, 7, (150, 110, 70))  # bolsinha do Hagrid
    # emblema no peito
    if not armadura and not ch.get("cachecol"):
        ctx.poly([(110, 118), (118, 126), (110, 138), (102, 126)], ch["emblema"])
        ctx.circ(110, 127, 3.2, mixc(ch["emblema"], (255, 255, 255), 0.55))
    # braço da frente (direito) + ombreira/manga larga
    ctx.limb(ombro_r, cot_r, mao_r, roupa, 21, 14)
    if armadura:
        for ombro in (ombro_l, ombro_r):  # ombreiras douradas
            ctx.ell(ombro[0], ombro[1] - 2, 17, 14, (214, 220, 234))
            ctx.arc(ombro[0], ombro[1] - 2, 17, 14, 180, 360, (232, 184, 64), 5)
            ctx.circ(ombro[0], ombro[1] - 8, 4.5, (232, 184, 64))
    else:
        ctx.ell(ombro_r[0], ombro_r[1] - 1, 15, 12, shade(roupa, 1.14))
        ctx.arc(ombro_r[0], ombro_r[1] - 1, 15, 12, 180, 360, trim, 4)
    ctx.circ(mao_r[0], mao_r[1], 8.5, ch["pele"])
    if ch.get("acc") == "anel":
        ctx.circ(mao_r[0] + 3, mao_r[1] + 4, 3.4, (210, 214, 224))
        ctx.circ(mao_r[0] + 3, mao_r[1] + 4, 1.8, (44, 160, 90))
    _arma(ctx, ch, mao_r, pose["arma"], pose["fx"])
    # cabeça
    hrx = 29 * ch["cabeca"]; hry = 33 * ch["cabeca"]
    hx = 96 + pose.get("cabeca_dx", 0)
    hy = 64 + (0 if not pose["ajoelhado"] else 4)
    ctx.poly([(88, 92), (104, 92), (104, 108), (88, 108)], shade(ch["pele"], 0.9))  # pescoço
    _cabelo(ctx, ch, hx, hy, hrx, hry, fluxo)          # cabelo atrás/laterais
    _rosto(ctx, cid, ch, hx, hy, hrx, hry, pose["face"], pose["boca"])
    if ch["estilo"] in ("messy", "wild", "slick", "short", "wavy", "bushy", "long", "ponytail"):
        # franja por cima da testa (sem cobrir os olhos)
        hair = ch["cabelo"]
        for i in range(6):
            x = hx - hrx * 0.82 + i * (hrx * 1.64 / 5)
            drop = 6 + (i * 5) % 10
            ctx.poly([(x - 6.5, hy - hry * 1.0), (x + 6.5, hy - hry * 1.0),
                      (x + 2, hy - hry * 0.66 + drop)], hair)
    _barba(ctx, ch, hx, hy, hrx, hry)
    _acessorio_cabeca(ctx, cid, ch, hx, hy, hrx, hry)
    if pose["fx"] != "aura":
        _fx(ctx, ch, pose, mao_r)
    # deitado (caído/K.O.): gira o corpo inteiro
    if pose["deitado"]:
        img = img.rotate(76, resample=Image.BICUBIC, center=(96 * SS, 200 * SS))
        desloc = Image.new("RGBA", img.size, (0, 0, 0, 0))
        desloc.alpha_composite(img, (-6 * SS, 26 * SS))
        img = desloc
        if pose["fx"] == "stars":
            ctx2 = Ctx(img)
            _fx(ctx2, ch, pose, mao_r)
    if escala_extra != 1.0:
        img = img.resize((int(FW * SS * escala_extra), int(FH * SS * escala_extra)),
                         Image.LANCZOS)
    return img

def pixelar(img):
    """Vetorial 384x512 -> grade pixel 96x128 -> 192x256 NEAREST + contorno."""
    pequeno = img.resize((GW, GH), Image.LANCZOS)
    pequeno = ImageEnhance.Color(pequeno).enhance(1.14)
    pequeno = ImageEnhance.Contrast(pequeno).enhance(1.05)
    # alfa firme (pixel art sem borrão)
    alfa = pequeno.getchannel("A").point(lambda a: 255 if a > 96 else (a if a > 40 else 0))
    pequeno.putalpha(alfa)
    # contorno escuro na borda do alfa
    mascara = alfa.point(lambda a: 255 if a > 40 else 0)
    dilatada = mascara.filter(ImageFilter.MaxFilter(3))
    borda = Image.new("RGBA", (GW, GH), (24, 18, 34, 255))
    borda.putalpha(dilatada)
    base = Image.new("RGBA", (GW, GH), (0, 0, 0, 0))
    base.alpha_composite(borda)
    base.alpha_composite(pequeno)
    return base.resize((FW, FH), Image.NEAREST)

def folha(cid):
    sheet = Image.new("RGBA", (FW * len(POSES), FH), (0, 0, 0, 0))
    for i, pose in enumerate(POSES):
        sheet.alpha_composite(pixelar(desenhar_personagem(cid, pose)), (i * FW, 0))
    return sheet

def retrato(cid):
    ch = CHARS[cid]
    cor = ch["emblema"]
    img = Image.new("RGBA", (320, 320), (0, 0, 0, 255))
    d = ImageDraw.Draw(img, "RGBA")
    # fundo: degradê + raios + arco
    topo, fundo = mixc(cor, (18, 14, 44), 0.45), (16, 12, 38)
    for y in range(320):
        d.line([(0, y), (320, y)], fill=mixc(topo, fundo, y / 320) + (255,))
    for i in range(12):
        ang = i / 12 * math.tau
        d.polygon([(160, 168), (160 + math.cos(ang) * 330, 168 + math.sin(ang) * 330),
                   (160 + math.cos(ang + 0.26) * 330, 168 + math.sin(ang + 0.26) * 330)],
                  fill=(255, 255, 255, 14))
    d.ellipse([34, 18, 286, 330], fill=mixc(cor, (24, 18, 54), 0.62) + (255,))
    d.arc([34, 18, 286, 330], 0, 360, fill=(232, 196, 96, 255), width=5)
    d.arc([46, 30, 274, 318], 0, 360, fill=alpha(cor, 170), width=3)
    rnd = random.Random(hash(cid) & 0xffff)
    for _ in range(26):
        x, y = rnd.random() * 320, rnd.random() * 320
        d.line([(x - 4, y), (x + 4, y)], fill=(255, 240, 200, 150), width=2)
        d.line([(x, y - 4), (x, y + 4)], fill=(255, 240, 200, 150), width=2)
    # busto grande (pose de entrada, pixel art ampliada)
    corpo = pixelar(desenhar_personagem(cid, POSES[39]))
    corpo = corpo.resize((FW * 2, FH * 2), Image.NEAREST)
    img.alpha_composite(corpo, (160 - FW, 320 - 300))
    # vinheta + moldura dourada dupla
    vin = Image.new("RGBA", (320, 320), (0, 0, 0, 0))
    dv = ImageDraw.Draw(vin)
    dv.rectangle([0, 252, 320, 320], fill=(10, 8, 28, 90))
    img.alpha_composite(vin.filter(ImageFilter.GaussianBlur(18)))
    d = ImageDraw.Draw(img, "RGBA")
    d.rounded_rectangle([4, 4, 316, 316], 22, outline=(232, 196, 96, 255), width=7)
    d.rounded_rectangle([14, 14, 306, 306], 16, outline=(255, 238, 190, 190), width=3)
    for cx, cy in ((22, 22), (298, 22), (22, 298), (298, 298)):
        d.polygon([(cx, cy - 9), (cx + 9, cy), (cx, cy + 9), (cx - 9, cy)],
                  fill=(240, 210, 110, 255))
    return img

def main():
    ids = sys.argv[1:] or list(CHARS)
    os.makedirs(SPRITES, exist_ok=True)
    os.makedirs(RETRATOS, exist_ok=True)
    for cid in ids:
        folha(cid).save(os.path.join(SPRITES, cid + ".png"))
        retrato(cid).save(os.path.join(RETRATOS, cid + ".png"))
        print("sprite+retrato", cid, "ok")

if __name__ == "__main__":
    main()
