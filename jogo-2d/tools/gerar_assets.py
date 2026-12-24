#!/usr/bin/env python3
"""Gera sprites, retratos, cenários e áudios 100% originais do Sumarius 2D.

Arte desenhada por código (nenhum asset oficial), estilo apresentação
de jogo de luta 2D: contorno escuro, sombreamento em 3 tons, poses
expressivas e cenários em 3 camadas para parallax.

Contrato com o jogo (v3.1, desenho reforçado na v3.3: olhos anime maiores,
cabelo em pontas com brilho e capa com mais dobras — ver gerar_graficos_v33.py):
- Spritesheet: 19 frames de 192x256 (3648x256), ordem POSES abaixo.
- Retratos: 320x320.
- Cenários: 1920x1080 em 3 camadas (<id>.png, <id>_mid.png, <id>_fg.png).
"""
import math, os, random, struct, wave
from PIL import Image, ImageDraw, ImageFilter

ROOT = os.path.join(os.path.dirname(__file__), "..")
random.seed(42)

# id: (pele, cabelo, estilo_cabelo, roupa, detalhe, acessório)
CHARS = {
 "harry":    ((240,195,155),(35,25,20),"messy",(40,40,60),(150,30,40),"glasses"),
 "hermione": ((245,205,170),(110,70,40),"bushy",(40,40,60),(150,30,40),"book"),
 "ron":      ((248,210,180),(200,90,30),"messy",(40,40,60),(150,30,40),"freckles"),
 "dumbledore":((238,190,155),(225,225,230),"beard",(70,50,130),(200,170,80),"hat"),
 "voldemort":((215,220,205),(215,220,205),"bald",(25,25,30),(60,90,60),"snake"),
 "snape":    ((232,195,165),(20,18,22),"long",(25,25,35),(70,90,70),"none"),
 "draco":    ((248,215,190),(225,215,180),"slick",(35,45,40),(40,110,70),"none"),
 "luna":     ((248,215,195),(235,220,170),"long",(50,60,110),(120,160,220),"glasses2"),
 "neville":  ((242,200,165),(90,60,35),"short",(40,40,60),(150,30,40),"plant"),
 "ginny":    ((248,210,180),(190,70,35),"long",(40,40,60),(150,30,40),"none"),
 "sirius":   ((235,190,155),(45,35,35),"long",(60,50,55),(140,140,150),"none"),
 "lupin":    ((238,198,168),(120,100,80),"short",(90,75,60),(160,140,100),"scar"),
 "mcgonagall":((240,200,170),(90,85,90),"bun",(35,80,55),(200,170,80),"hat2"),
 "hagrid":   ((240,195,160),(70,50,35),"beard2",(95,70,45),(140,110,70),"none"),
 "bellatrix":((240,205,185),(25,20,25),"wild",(30,20,40),(110,40,130),"none"),
 "lucius":   ((245,210,185),(228,220,195),"long",(35,35,45),(40,110,70),"cane"),
 "cedric":   ((245,205,175),(105,75,45),"short",(55,55,55),(220,180,60),"none"),
 "fred":     ((248,210,180),(200,90,30),"messy",(90,50,110),(240,160,60),"none"),
 "george":   ((248,210,180),(205,95,35),"short",(110,60,40),(240,160,60),"none"),
 "moody":    ((232,190,160),(150,140,130),"wild",(70,60,50),(120,90,60),"eye"),
 "umbridge": ((248,205,195),(120,95,85),"bun",(235,150,180),(255,210,230),"bow"),
 "dobby":    ((205,190,165),(205,190,165),"ears",(215,205,185),(180,165,140),"none"),
 "tom":      ((242,205,175),(40,32,28),"slick",(35,45,40),(40,110,70),"none"),
 "albus_jovem":((240,198,168),(150,90,55),"beard3",(90,60,140),(200,170,80),"none"),
 "harry_mestre":((240,195,155),(35,25,20),"messy",(20,20,35),(230,200,90),"glasses"),
}
EYES = {"harry":(35,120,70),"harry_mestre":(35,120,70),"voldemort":(200,40,40),
        "dumbledore":(90,140,200),"luna":(140,170,200),"draco":(130,150,160),
        "snape":(40,35,35),"tom":(120,50,50),"dobby":(60,140,90)}
SCALE = {"hagrid":1.08,"dobby":0.74,"umbridge":0.94}          # altura relativa
BULK = {"hagrid":1.22,"umbridge":1.12,"dobby":0.9}            # largura relativa
HEAD = {"dobby":1.25,"hagrid":0.95}                           # tamanho da cabeça
SCARF = {"harry","hermione","ron","neville","ginny","draco","tom","cedric","luna"}

# Ordem EXATA dos 19 frames do spritesheet.
POSES = ["idle","idle2","walk1","walk2","walk3","walk4","jump","dash",
         "atk1","atk2","atk3","pesado","cast","ult","defesa","hurt",
         "ko","vitoria","entrada"]

def shade(c, f):
    return tuple(max(0, min(255, int(v*f))) for v in c[:3])
def mixc(a, b, t):
    return tuple(int(a[i]+(b[i]-a[i])*t) for i in range(3))
def alpha(c, a):
    return tuple(c[:3]) + (a,)

# ---------------------------------------------------------------- poses
# Pontos no espaço do frame 192x256 (personagem virado p/ direita).
# armR/armL = (cotovelo, mão); legR/legL = (joelho, pé).
# wand = ângulo em graus (0=direita, -90=cima). cape 0..1 = fluxo da capa.
_P = dict(bob=0, lean=0, face="calm", cape=0.3, fx="glow", wand=-35,
          armR=((122,130),(126,158)), armL=((70,130),(66,158)),
          legR=((106,198),(110,240)), legL=((86,198),(82,240)))
def _pose(**kw):
    p = dict(_P); p.update(kw); return p

POSE_DEF = {
 "idle":    _pose(),
 "idle2":   _pose(bob=-3, cape=0.4, wand=-55, fx="glow2",
                  armR=((124,128),(129,151)), armL=((69,129),(64,155))),
 "walk1":   _pose(bob=-2, lean=3, cape=0.45, fx="none", wand=-20,
                  legR=((120,196),(138,234)), legL=((78,200),(58,238)),
                  armR=((116,128),(109,156)), armL=((72,128),(81,154))),
 "walk2":   _pose(lean=2, cape=0.4, fx="none",
                  legR=((103,202),(99,240)), legL=((92,195),(87,231)),
                  armR=((121,129),(124,157)), armL=((71,129),(68,157))),
 "walk3":   _pose(bob=-2, lean=3, cape=0.45, fx="none", wand=-45,
                  legL=((114,198),(132,238)), legR=((76,200),(56,236)),
                  armR=((124,127),(133,152)), armL=((68,128),(59,156))),
 "walk4":   _pose(lean=2, cape=0.4, fx="none",
                  legL=((95,202),(93,240)), legR=((99,194),(105,230)),
                  armR=((120,129),(121,157)), armL=((72,129),(70,157))),
 "jump":    _pose(bob=-17, lean=4, cape=0.85, fx="none", wand=-70, face="focus",
                  legR=((116,190),(103,219)), legL=((78,192),(89,221)),
                  armR=((129,112),(143,93)), armL=((63,112),(49,95))),
 "dash":    _pose(bob=-5, lean=27, cape=1.0, fx="speed", wand=155, face="grit",
                  legR=((82,195),(55,224)), legL=((95,205),(72,239)),
                  armR=((104,132),(92,158)), armL=((97,118),(123,127))),
 "atk1":    _pose(lean=10, cape=0.6, fx="slash1", wand=2, face="grit",
                  legR=((118,198),(134,240)), legL=((80,200),(61,238)),
                  armR=((140,103),(158,100)), armL=((66,126),(55,148))),
 "atk2":    _pose(bob=3, lean=13, cape=0.65, fx="slash2", wand=38, face="shout",
                  legR=((116,200),(130,240)), legL=((82,202),(66,238)),
                  armR=((138,112),(154,133)), armL=((64,118),(48,98))),
 "atk3":    _pose(bob=4, lean=17, cape=0.75, fx="bolt", wand=0, face="shout",
                  legR=((124,200),(142,240)), legL=((76,204),(51,238)),
                  armR=((141,112),(158,112)), armL=((64,124),(50,140))),
 "pesado":  _pose(bob=7, lean=19, cape=0.8, fx="slam", wand=58, face="shout",
                  legR=((120,202),(138,240)), legL=((78,204),(58,238)),
                  armR=((139,118),(157,144)), armL=((66,122),(52,142))),
 "cast":    _pose(bob=-3, lean=3, cape=0.55, fx="spiral", wand=-85, face="focus",
                  armR=((127,84),(135,54)), armL=((66,126),(54,146))),
 "ult":     _pose(bob=-9, lean=0, cape=0.95, fx="aura", wand=-62, face="shout",
                  legR=((112,196),(120,234)), legL=((80,196),(72,234)),
                  armR=((133,92),(151,65)), armL=((59,92),(41,65))),
 "defesa":  _pose(bob=5, lean=-3, cape=0.35, fx="shield", wand=-135, face="grit",
                  legR=((110,200),(118,240)), legL=((82,200),(74,240)),
                  armR=((117,129),(93,114)), armL=((75,129),(103,125))),
 "hurt":    _pose(bob=2, lean=-15, cape=0.5, fx="impact", wand=-105, face="hurt",
                  legR=((112,198),(126,240)), legL=((82,196),(68,235)),
                  armR=((125,96),(141,72)), armL=((67,94),(48,71))),
 "ko":      _pose(bob=0, lean=0, cape=0.2, fx="stars", wand=-20, face="ko",
                  armR=((124,120),(140,140)), armL=((68,120),(52,140))),
 "vitoria": _pose(bob=-16, lean=-2, cape=0.75, fx="sparkle", wand=-85, face="smile",
                  legR=((114,192),(127,216)), legL=((80,196),(69,222)),
                  armR=((128,90),(137,62)), armL=((62,96),(49,70))),
 "entrada": _pose(bob=-3, lean=0, cape=0.9, fx="ring", wand=-55, face="smile",
                  legR=((110,198),(118,240)), legL=((82,198),(74,240)),
                  armR=((134,104),(151,85)), armL=((58,104),(41,85))),
}

# ------------------------------------------------- contexto de desenho
SS = 2  # supersampling: desenha 2x e reduz (bordas suaves)
class Ctx:
    """Desenha no espaço 192x256 com transformada do personagem aplicada."""
    def __init__(self, img, scale=1.0, bulk=1.0, lean=0, bob=0):
        self.d = ImageDraw.Draw(img)
        self.s, self.bulk, self.lean, self.bob = scale, bulk, lean, bob
    def T(self, x, y):
        # escala em torno dos pés (96,244); lean = cisalhamento p/ frente
        xx = 96 + (x-96)*self.s*self.bulk + self.lean*(244-y)/244.0*self.s
        yy = 244 + (y-244)*self.s + self.bob
        return (xx*SS, yy*SS)
    def poly(self, pts, c):
        self.d.polygon([self.T(x, y) for x, y in pts], fill=c)
    def line(self, pts, c, w=3):
        self.d.line([self.T(x, y) for x, y in pts], fill=c,
                    width=max(1, int(w*self.s*SS)), joint="curve")
    def ell(self, cx, cy, rx, ry, c):
        x0, y0 = self.T(cx-rx, cy-ry); x1, y1 = self.T(cx+rx, cy+ry)
        self.d.ellipse([x0, y0, x1, y1], fill=c)
    def circ(self, cx, cy, r, c):
        self.ell(cx, cy, r, r, c)
    def arc(self, cx, cy, rx, ry, a0, a1, c, w=3):
        x0, y0 = self.T(cx-rx, cy-ry); x1, y1 = self.T(cx+rx, cy+ry)
        self.d.arc([x0, y0, x1, y1], a0, a1, fill=c,
                   width=max(1, int(w*self.s*SS)))
    def limb(self, p0, p1, p2, c, w0=17, w1=12):
        """Membro afunilado p0->p1->p2 com sombra inferior e brilho."""
        for (a, b, wa, wb) in ((p0, p1, w0, (w0+w1)/2), (p1, p2, (w0+w1)/2, w1)):
            dx, dy = b[0]-a[0], b[1]-a[1]
            n = max(1.0, math.hypot(dx, dy)); px, py = -dy/n, dx/n
            self.poly([(a[0]+px*wa/2, a[1]+py*wa/2), (b[0]+px*wb/2, b[1]+py*wb/2),
                       (b[0]-px*wb/2, b[1]-py*wb/2), (a[0]-px*wa/2, a[1]-py*wa/2)], c)
            # sombra no lado de baixo / brilho no de cima
            sgn = 1 if py > 0 else -1
            self.line([(a[0]+px*wa/2*sgn*0.72, a[1]+py*wa/2*sgn*0.72),
                       (b[0]+px*wb/2*sgn*0.72, b[1]+py*wb/2*sgn*0.72)],
                      shade(c, 0.72), max(2, wa*0.34))
            self.line([(a[0]-px*wa/2*sgn*0.66, a[1]-py*wa/2*sgn*0.66),
                       (b[0]-px*wb/2*sgn*0.66, b[1]-py*wb/2*sgn*0.66)],
                      shade(c, 1.22), max(2, wa*0.26))
        self.circ(p1[0], p1[1], w1*0.52, c)

# ------------------------------------------------------- personagem
def _hair(ctx, cid, hx, hy, hrx, hry, hair, style, flow):
    """Cabelo com volume e mechas. flow 0..1 empurra p/ trás (dash/pulo)."""
    dark, light = shade(hair, 0.62), shade(hair, 1.35)
    back = -14*flow
    if style == "bald":
        ctx.arc(hx, hy-2, hrx*0.92, hry*0.92, 195, 345, shade(hair, 1.12), 5)
        ctx.ell(hx-hrx*0.42, hy-hry*0.62, hrx*0.34, hry*0.2, (255,255,255,70))
        return
    if style == "ears":  # Dobby: orelhas enormes
        skin = CHARS[cid][0]
        for sgn in (-1, 1):
            ctx.poly([(hx+sgn*hrx*0.7, hy-hry*0.35),
                      (hx+sgn*(hrx+30), hy-hry*0.95),
                      (hx+sgn*(hrx+26), hy+hry*0.05),
                      (hx+sgn*hrx*0.85, hy+hry*0.3)], skin)
            ctx.poly([(hx+sgn*hrx*0.85, hy-hry*0.3),
                      (hx+sgn*(hrx+20), hy-hry*0.7),
                      (hx+sgn*(hrx+17), hy-hry*0.02)], shade(skin, 0.8))
        ctx.arc(hx, hy-4, hrx*0.8, hry*0.8, 200, 340, shade(skin, 0.85), 3)
        return
    long_ = style in ("long", "beard", "beard2", "beard3", "wild", "bushy")
    # massa principal (linha do cabelo acima das sobrancelhas)
    ctx.ell(hx+back*0.4, hy-hry*0.88, hrx*1.1, hry*0.54, hair)
    ctx.ell(hx-hrx*0.3+back*0.4, hy-hry*1.02, hrx*0.62, hry*0.36, shade(hair, 1.14))
    if long_:
        length = {"bushy": 52, "wild": 74, "long": 66}.get(style, 46)
        for sgn in (-1, 1):
            x = hx + sgn*hrx*1.0
            pts = [(x-sgn*6, hy-hry*0.62), (x+sgn*8, hy-hry*0.55),
                   (x+sgn*9+back, hy+length*0.55), (x+sgn*2+back*1.3, hy+length),
                   (x-sgn*6+back, hy+length*0.6)]
            ctx.poly(pts, hair)
            # ponta afiada na extremidade (mecha anime)
            ctx.poly([(x-sgn*5+back*1.2, hy+length*0.82),
                      (x+sgn*3+back*1.45, hy+length+13),
                      (x+sgn*7+back, hy+length*0.7)], hair)
            ctx.line([(x+sgn*3, hy-hry*0.3), (x+sgn*5+back, hy+length*0.7)], dark, 3)
            ctx.line([(x-sgn*2, hy-hry*0.35), (x-sgn*1+back, hy+length*0.55)], light, 2.5)
            ctx.line([(x+sgn*6, hy-hry*0.2), (x+sgn*7+back, hy+length*0.6)], light, 2)
    if style in ("messy", "wild"):
        for i in range(9):
            x = hx - hrx + i*(hrx*2/8)
            h = 19 + (i*7) % 15
            ctx.poly([(x-6, hy-hry*0.82), (x+2+back, hy-hry*0.82-h),
                      (x+8, hy-hry*0.78)], hair)
            ctx.poly([(x-2, hy-hry*0.84), (x+2+back, hy-hry*0.82-h),
                      (x+4, hy-hry*0.8)], light)
    if style == "slick":
        for i in range(5):
            ctx.arc(hx+back*0.4, hy-hry*0.72, hrx*(1.04-i*0.13), hry*(0.6-i*0.08),
                    185, 352, dark if i % 2 else light, 2.5)
    if style == "short":
        ctx.ell(hx, hy-hry*0.8, hrx*1.04, hry*0.5, hair)
    if style == "bun":
        ctx.ell(hx, hy-hry*0.78, hrx*1.05, hry*0.52, hair)
        ctx.circ(hx-4, hy-hry*1.32, 12, hair)
        ctx.arc(hx-4, hy-hry*1.32, 9, 9, 200, 330, light, 3)
    # franja / mechas frontais
    if style not in ("bun",):
        for i in range(6):
            x = hx - hrx*0.85 + i*(hrx*1.7/5)
            drop = 8 + (i*5) % 11
            ctx.poly([(x-6.5, hy-hry*0.98), (x+6.5, hy-hry*0.98),
                      (x+2+back*0.4, hy-hry*0.62+drop)], hair)
            ctx.line([(x-2, hy-hry*0.95), (x+1+back*0.4, hy-hry*0.68+drop)], light, 1.8)
    # brilho superior + fios
    ctx.arc(hx-3+back*0.4, hy-hry*0.78, hrx*0.86, hry*0.46, 195, 320, light, 4)
    for i in range(5):
        x = hx - hrx*0.7 + i*hrx*0.35
        ctx.line([(x, hy-hry*1.12), (x+back*0.6, hy-hry*0.66)], dark, 2)

def _beard(ctx, hx, hy, hrx, hry, hair, style):
    if style not in ("beard", "beard2", "beard3"):
        return
    dark, light = shade(hair, 0.7), shade(hair, 1.18)
    length = {"beard": 78, "beard2": 62, "beard3": 40}[style]
    width = hrx*1.02 if style == "beard2" else hrx*0.88
    pts = [(hx-width, hy+hry*0.02), (hx-width*0.55, hy+hry*0.42),
           (hx, hy+hry*0.56), (hx+width*0.55, hy+hry*0.42),
           (hx+width, hy+hry*0.02),
           (hx+width*0.72, hy+length*0.7), (hx+width*0.25, hy+length),
           (hx, hy+length*0.88), (hx-width*0.3, hy+length*1.02),
           (hx-width*0.75, hy+length*0.66)]
    ctx.poly(pts, hair)
    for i in range(7):
        x = hx - width*0.75 + i*width*0.25
        ctx.line([(x, hy+hry*0.52), (x*0.4+hx*0.6, hy+length*(0.75+(i % 3)*0.1))],
                 dark if i % 2 else light, 2.5)
    # bigode
    ctx.ell(hx-8, hy+hry*0.58, 10, 5, hair)
    ctx.ell(hx+8, hy+hry*0.58, 10, 5, hair)

def _face(ctx, cid, hx, hy, hrx, hry, face, hair, style):
    skin = CHARS[cid][0]
    eye_c = EYES.get(cid, (62, 42, 30))
    ex, ey = hrx*0.42, hy - hry*0.02
    er = 7.6 if cid == "dobby" else 5.8
    brow_c = shade(hair, 0.75) if style not in ("bald", "ears") else shade(skin, 0.7)
    # sobrancelhas
    tilt = {"grit": 5, "shout": 4, "focus": 4, "hurt": -4, "ko": -3}.get(face, 1)
    for sgn in (-1, 1):
        x0, x1 = hx+sgn*(ex-7), hx+sgn*(ex+7)
        ctx.line([(x0, ey-13+ (tilt if sgn > 0 else tilt)),
                  (x1, ey-14)], brow_c, 3.6)
    # olhos
    for sgn in (-1, 1):
        cx = hx + sgn*ex
        if face == "ko":
            ctx.line([(cx-5, ey-5), (cx+5, ey+5)], (45,35,35), 3)
            ctx.line([(cx-5, ey+5), (cx+5, ey-5)], (45,35,35), 3)
        elif face == "hurt":
            ctx.line([(cx-6, ey-4), (cx+sgn*1, ey+1), (cx-6, ey+6)], (45,35,35), 3.2)
        elif face == "smile":
            ctx.arc(cx, ey+1, 6, 6, 195, 345, (45,35,35), 3.4)
        else:
            # olho anime: branco alto, íris grande em degradê, 2 brilhos, cílio grosso
            ctx.ell(cx, ey, er+1.7, er+3.6, (252,250,246))
            ctx.ell(cx+1.2, ey+0.6, er*0.82, er*1.08, shade(eye_c, 0.72))
            ctx.ell(cx+1.2, ey-0.4, er*0.74, er*0.92, eye_c)
            ctx.ell(cx+1.2, ey+0.8, er*0.42, er*0.58, (18,14,16))
            ctx.circ(cx+2.9, ey-2.6, 2.1, (255,255,255))
            ctx.circ(cx-0.6, ey+2.8, 1.2, (255,255,255))
            ctx.arc(cx, ey-0.8, er+1.9, er+3.8, 185, 355, (35,26,30), 3.8)
            ctx.arc(cx, ey+1.2, er+1.4, er+3.0, 25, 155, (120,90,85), 1.8)
    # nariz
    if CHARS[cid][5] == "snake":
        ctx.circ(hx-3.5, hy+hry*0.34, 1.8, shade(skin, 0.62))
        ctx.circ(hx+3.5, hy+hry*0.34, 1.8, shade(skin, 0.62))
    else:
        ctx.line([(hx+1, hy+hry*0.16), (hx+3.5, hy+hry*0.36), (hx, hy+hry*0.42)],
                 shade(skin, 0.78), 2.4)
    # boca (barba cobre nos estilos com barba, exceto grito)
    my = hy + hry*0.62
    if style in ("beard", "beard2", "beard3") and face != "shout":
        pass
    elif face == "smile":
        ctx.arc(hx, my-4, 10, 8, 15, 165, (140,70,60), 3.2)
        ctx.poly([(hx-8, my-1), (hx+8, my-1), (hx+5, my+5), (hx-5, my+5)],
                 (250,248,244))
    elif face == "grit":
        ctx.poly([(hx-8, my-3), (hx+8, my-3), (hx+7, my+4), (hx-7, my+4)],
                 (250,248,244))
        for i in range(4):
            ctx.line([(hx-4+i*3.4, my-3), (hx-4+i*3.4, my+4)], (160,150,145), 1.4)
        ctx.line([(hx-8, my+0.5), (hx+8, my+0.5)], (160,150,145), 1.4)
    elif face in ("shout", "hurt"):
        ctx.ell(hx, my+1, 7.5, 9, (105,42,42))
        ctx.ell(hx, my+5.5, 5, 4, (205,110,110))
        ctx.poly([(hx-6, my-6), (hx+6, my-6), (hx+5, my-2), (hx-5, my-2)],
                 (250,248,244))
    elif face == "ko":
        ctx.arc(hx-2, my, 7, 5, 200, 340, (140,70,60), 2.6)
        ctx.ell(hx+8, my+3, 5, 3.4, (225,130,140))  # língua de fora
    elif face == "focus":
        ctx.line([(hx-6, my+1), (hx+6, my+1)], (140,80,70), 2.8)
    else:  # calm
        ctx.arc(hx, my-4, 8, 6.5, 25, 155, (150,85,72), 2.8)
    # bochechas
    if cid not in ("voldemort", "snape"):
        ctx.ell(hx-hrx*0.62, hy+hry*0.42, 6, 3.6, (246,168,155,120))
        ctx.ell(hx+hrx*0.62, hy+hry*0.42, 6, 3.6, (246,168,155,120))

def _accessories(ctx, cid, hx, hy, hrx, hry, robe, accent, acc, handL, pose):
    if acc in ("glasses", "glasses2") or cid in ("dumbledore", "mcgonagall"):
        col = (40,35,38) if acc == "glasses" else (225,120,185) if acc == "glasses2" else (190,160,90)
        ey = hy - hry*0.02
        for sgn in (-1, 1):
            cx = hx + sgn*hrx*0.42
            ctx.arc(cx, ey, 11, 11, 0, 360, col, 2.8)
        ctx.line([(hx-hrx*0.42+11, ey-2), (hx+hrx*0.42-11, ey-2)], col, 2.4)
        ctx.line([(hx-hrx*0.42-11, ey-3), (hx-hrx*0.95, ey-6)], col, 2.2)
        ctx.line([(hx+hrx*0.42+11, ey-3), (hx+hrx*0.95, ey-6)], col, 2.2)
    if cid.startswith("harry"):
        ctx.line([(hx-4, hy-hry*0.78), (hx-1, hy-hry*0.52), (hx+3, hy-hry*0.66),
                  (hx+1, hy-hry*0.4)], (185,85,75), 2.6)
    if acc in ("hat", "hat2"):
        col = shade(robe, 0.92)
        ctx.poly([(hx-17, hy-hry*0.72), (hx+17, hy-hry*0.72),
                  (hx+13, hy-hry*1.55), (hx+22, hy-hry*2.05),
                  (hx+2, hy-hry*1.85), (hx-9, hy-hry*1.5)], col)
        ctx.poly([(hx-17, hy-hry*0.72), (hx+2, hy-hry*0.72),
                  (hx-2, hy-hry*1.8), (hx-9, hy-hry*1.5)], shade(col, 1.2))
        ctx.ell(hx, hy-hry*0.7, hrx*1.45, 6.5, shade(col, 0.8))
        ctx.line([(hx-16, hy-hry*0.86), (hx+16, hy-hry*0.86)], accent, 5)
        if acc == "hat":
            ctx.circ(hx+19, hy-hry*2.0, 4, (255,225,140))
            ctx.line([(hx+19, hy-hry*2.0), (hx+26, hy-hry*2.18)], (255,225,140), 2.4)
        else:
            ctx.poly([(hx+14, hy-hry*1.5), (hx+30, hy-hry*1.72),
                      (hx+16, hy-hry*1.28)], (60,140,80))
    if acc == "bow":
        bx, by = hx+hrx*0.55, hy-hry*1.05
        ctx.poly([(bx, by), (bx-15, by-9), (bx-15, by+9)], (255,120,180))
        ctx.poly([(bx, by), (bx+15, by-9), (bx+15, by+9)], (255,120,180))
        ctx.circ(bx, by, 5, (235,80,150))
    if acc == "eye":  # olho mágico do Moody
        ctx.line([(hx+hrx*0.1, hy-hry*0.28), (hx+hrx*0.75, hy-hry*0.28)],
                 (90,70,50), 4)
        ctx.circ(hx+hrx*0.42, hy-hry*0.02, 9, (150,205,240))
        ctx.circ(hx+hrx*0.42+3, hy-hry*0.02-2, 3.6, (20,35,70))
        ctx.circ(hx+hrx*0.42+4.5, hy-hry*0.02-3.5, 1.6, (255,255,255))
    if acc == "scar":
        ctx.line([(hx-hrx*0.62, hy-hry*0.3), (hx-hrx*0.3, hy+hry*0.45)],
                 (205,145,132), 2.6)
        ctx.line([(hx-hrx*0.5, hy-hry*0.1), (hx-hrx*0.22, hy+hry*0.5)],
                 (205,145,132), 2)
    if acc == "freckles":
        for dx, dy in [(-13,12),(-9,15),(-16,15),(9,15),(13,12),(16,15),(0,14)]:
            ctx.circ(hx+dx, hy+dy, 1.5, (195,125,82))
    if cid == "luna":  # brincos de rabanete
        for sgn in (-1, 1):
            ctx.circ(hx+sgn*hrx*0.98, hy+hry*0.42, 4.5, (240,130,60))
            ctx.line([(hx+sgn*hrx*0.98, hy+hry*0.3), (hx+sgn*hrx*0.98, hy+hry*0.2)],
                     (70,150,70), 2.4)
    # objetos na mão esquerda (só quando o braço está abaixado)
    if pose in ("idle", "idle2", "walk1", "walk2", "walk3", "walk4", "cast"):
        x, y = handL
        if acc == "book":
            ctx.poly([(x-13, y-4), (x+11, y-8), (x+11, y+22), (x-13, y+26)],
                     (125,45,60))
            ctx.poly([(x-9, y-1), (x+8, y-4), (x+8, y+19), (x-9, y+22)],
                     (242,232,202))
            ctx.line([(x-1, y-3), (x-1, y+20)], (190,175,150), 2)
            ctx.circ(x-1, y+8, 4, (220,180,80))
        elif acc == "plant":
            ctx.poly([(x-11, y+4), (x+11, y+4), (x+8, y+24), (x-8, y+24)],
                     (165,100,60))
            ctx.line([(x-11, y+9), (x+11, y+9)], (130,78,45), 3)
            for dx, dy, r in [(0,-8,11),(-10,-2,8),(10,-2,8),(-5,-14,7),(6,-13,7)]:
                ctx.circ(x+dx, y+dy, r, (62,150,72))
            ctx.circ(x-3, y-12, 4, (120,200,110))
        elif acc == "cane":
            ctx.line([(x, y-2), (x-2, y+72)], (38,32,36), 5)
            ctx.circ(x, y-8, 7, (215,218,228))
            ctx.circ(x-2.5, y-10.5, 2.4, (255,255,255))
            ctx.line([(x-5, y-12), (x+5, y-12)], (170,175,190), 2.4)

def draw_body(img, cid, pose_name, face_override=None):
    """Desenha o corpo (sem efeitos) numa imagem RGBA 384x512."""
    skin, hair, style, robe, accent, acc = CHARS[cid]
    p = POSE_DEF[pose_name]
    ctx = Ctx(img, SCALE.get(cid, 1.0), BULK.get(cid, 1.0), p["lean"], p["bob"])
    face = face_override or p["face"]
    flow = p["cape"]
    shR, shL = (114, 100), (78, 100)
    hipR, hipL = (105, 158), (87, 158)
    (elbR, handR), (elbL, handL) = p["armR"], p["armL"]
    (kneeR, footR), (kneeL, footL) = p["legR"], p["legL"]
    hx, hy = 96, 62
    hrx = 25*HEAD.get(cid, 1.0); hry = 29*HEAD.get(cid, 1.0)

    # ---- capa atrás (fluindo p/ esquerda conforme a pose)
    sway = 6 if pose_name in ("idle2", "walk2", "walk4") else -4
    cape_len = 100 + flow*30
    back_x = 96 - 24 - flow*74
    ctx.poly([(82, 92), (108, 92), (110, 148),
              (104-flow*8, 92+cape_len*0.8),
              (88+sway, 92+cape_len), (70-flow*14+sway, 92+cape_len*0.88),
              (back_x, 140-flow*42), (back_x+20, 106-flow*16)],
             shade(robe, 0.55))
    ctx.poly([(82, 92), (96, 92), (93, 92+cape_len*0.9),
              (70-flow*14+sway, 92+cape_len*0.88), (back_x, 140-flow*42),
              (back_x+20, 106-flow*16)], shade(robe, 0.68))
    ctx.line([(70-flow*14+sway, 92+cape_len*0.88), (88+sway, 92+cape_len),
              (104-flow*8, 92+cape_len*0.8)], shade(accent, 0.75), 4)
    for i in range(5):
        ctx.line([(84+i*6, 108), (80+i*8-flow*24, 94+cape_len*0.82)],
                 shade(robe, 0.42) if i % 2 == 0 else shade(robe, 0.85), 3)

    # ---- perna de trás + bota
    trousers = shade(robe, 0.62) if cid != "dobby" else skin
    boot = (42, 32, 28)
    ctx.limb(hipL, kneeL, (footL[0], footL[1]-6), shade(trousers, 0.85), 16, 12)
    ctx.poly([(footL[0]-8, footL[1]-12), (footL[0]+6, footL[1]-12),
              (footL[0]+13, footL[1]-2), (footL[0]+13, footL[1]+3),
              (footL[0]-8, footL[1]+3)], shade(boot, 0.85))
    ctx.line([(footL[0]-8, footL[1]+3), (footL[0]+13, footL[1]+3)], (20,16,14), 3)

    # ---- braço de trás
    ctx.limb(shL, elbL, handL, shade(robe, 0.82), 17, 12)
    ctx.circ(handL[0], handL[1], 7.5, shade(skin, 0.94))

    # ---- tronco / robe com dobras
    hem = 198 + (4 if pose_name in ("walk1", "walk3") else 0)
    hem_sway = sway*1.4 - flow*8
    torso = [(76, 96), (116, 96), (113, 148), (122+hem_sway*0.3, hem),
             (108+hem_sway, hem+6), (96+hem_sway, hem-2), (84+hem_sway, hem+6),
             (70+hem_sway*0.3, hem), (79, 148)]
    ctx.poly(torso, robe)
    # luz (esquerda) e sombra (direita): 3 tons
    ctx.poly([(76, 96), (96, 96), (94, 150), (88+hem_sway, hem+2),
              (70+hem_sway*0.3, hem), (79, 148)], shade(robe, 1.16))
    ctx.poly([(106, 96), (116, 96), (113, 148), (122+hem_sway*0.3, hem),
              (110+hem_sway, hem+4), (104, 150)], shade(robe, 0.74))
    # faixa diagonal de sombra cel (4º tom) + vivo na lateral
    ctx.poly([(96, 150), (113, 148), (122+hem_sway*0.3, hem),
              (108+hem_sway, hem+6), (100+hem_sway*0.6, 176)], shade(robe, 0.62))
    ctx.line([(78, 100), (74+hem_sway*0.3, hem-6)], shade(accent, 0.95), 3)
    # dobras
    for i, fx_ in enumerate((84, 92, 101, 109)):
        ctx.line([(fx_, 152), (fx_+hem_sway*(0.7+0.1*i), hem-4)],
                 shade(robe, 0.74), 2.6)
        ctx.line([(fx_+3, 152), (fx_+3+hem_sway*0.8, hem-6)],
                 shade(robe, 1.18), 1.8)
    ctx.line([(70+hem_sway*0.3, hem), (84+hem_sway, hem+6),
              (96+hem_sway, hem-2), (108+hem_sway, hem+6),
              (122+hem_sway*0.3, hem)], shade(accent, 0.85), 4)
    # abertura frontal mostrando a camisa
    shirt = (234, 232, 228) if cid in SCARF else shade(accent, 0.9)
    ctx.poly([(88, 98), (104, 98), (96, 132)], shirt)
    ctx.poly([(88, 98), (96, 98), (96, 132)], shade(shirt, 1.05))
    if cid in SCARF:
        ctx.poly([(93, 104), (99, 104), (97.5, 128), (94.5, 128)], accent)
    # cinto com fivela
    ctx.poly([(80, 146), (112, 146), (113, 158), (79, 158)], shade(accent, 0.7))
    ctx.line([(80, 149), (112, 149)], shade(accent, 1.05), 2.5)
    ctx.poly([(90, 144), (103, 144), (103, 160), (90, 160)], (228,192,92))
    ctx.poly([(93, 147), (100, 147), (100, 157), (93, 157)], shade(accent, 0.7))
    ctx.circ(96.5, 152, 2.4, (255,232,160))
    # gola / cachecol
    if cid in SCARF:
        ctx.poly([(82, 92), (110, 92), (112, 106), (96, 116), (80, 106)], accent)
        ctx.line([(84, 100), (108, 100)], mixc(accent, (255,215,120), 0.55), 4)
        tail_x = 103 - flow*16 + sway
        ctx.poly([(101, 108), (111, 104), (tail_x+8, 150-flow*14),
                  (tail_x-1, 154-flow*14)], accent)
        for i in range(3):
            y = 118 + i*12 - flow*4
            ctx.line([(102-i*flow*3, y), (110-i*flow*3, y-2)],
                     mixc(accent, (255,215,120), 0.55), 3)
        for i in range(4):
            ctx.line([(tail_x+i*2.8, 152-flow*14), (tail_x+i*2.8-2, 160-flow*14)],
                     shade(accent, 0.85), 2)
    else:
        ctx.poly([(84, 92), (108, 92), (104, 108), (96, 114), (88, 108)],
                 shade(accent, 0.95))
        ctx.circ(96, 110, 4.5, (228,192,92))
        ctx.circ(94.6, 108.6, 1.6, (255,240,190))

    # ---- perna da frente + bota
    ctx.limb(hipR, kneeR, (footR[0], footR[1]-6), trousers, 16, 12)
    ctx.poly([(footR[0]-8, footR[1]-12), (footR[0]+6, footR[1]-12),
              (footR[0]+14, footR[1]-2), (footR[0]+14, footR[1]+3),
              (footR[0]-8, footR[1]+3)], boot)
    ctx.line([(footR[0]-7, footR[1]-11), (footR[0]+5, footR[1]-11)],
             shade(boot, 1.7), 3)
    ctx.line([(footR[0]-8, footR[1]+3), (footR[0]+14, footR[1]+3)], (20,16,14), 3)

    # ---- braço da frente + mão + varinha
    ctx.limb(shR, elbR, handR, robe, 17, 12)
    ctx.circ(handR[0], handR[1], 7.5, skin)
    ctx.arc(handR[0], handR[1], 6, 6, 300, 140, shade(skin, 0.82), 2.4)
    ang = math.radians(p["wand"])
    tip = (handR[0]+math.cos(ang)*31, handR[1]+math.sin(ang)*31)
    base = (handR[0]-math.cos(ang)*7, handR[1]-math.sin(ang)*7)
    ctx.line([base, tip], (96, 62, 36), 5)
    ctx.line([base, (handR[0]+math.cos(ang)*16, handR[1]+math.sin(ang)*16)],
             (140, 95, 55), 2.4)
    ctx.circ(handR[0], handR[1], 4.6, skin)  # dedos sobre a varinha

    # ---- pescoço e cabeça
    ctx.poly([(88, 82), (104, 82), (104, 100), (88, 100)], shade(skin, 0.9))
    if style not in ("long", "beard", "beard2", "wild", "bushy", "ears"):
        ctx.ell(hx-hrx*0.98, hy+4, 6, 8.5, skin)
        ctx.ell(hx+hrx*0.98, hy+4, 6, 8.5, shade(skin, 0.94))
    ctx.ell(hx, hy, hrx, hry, skin)
    ctx.ell(hx+hrx*0.55, hy+hry*0.3, hrx*0.5, hry*0.62, shade(skin, 0.93))
    ctx.ell(hx-hrx*0.45, hy-hry*0.45, hrx*0.42, hry*0.34, shade(skin, 1.06))
    _hair(ctx, cid, hx, hy, hrx, hry, hair, style, flow)
    _beard(ctx, hx, hy, hrx, hry, hair, style)
    _face(ctx, cid, hx, hy, hrx, hry, face, hair, style)
    _accessories(ctx, cid, hx, hy, hrx, hry, robe, accent, acc, handL, pose_name)
    return tip, handR

def draw_fx(img, cid, pose_name, tip, handR, fx_override=None):
    """Efeitos (sem contorno): faíscas, arcos de golpe, aura, escudo..."""
    skin, hair, style, robe, accent, acc = CHARS[cid]
    p = POSE_DEF[pose_name]
    ctx = Ctx(img, SCALE.get(cid, 1.0), BULK.get(cid, 1.0), p["lean"], p["bob"])
    glow = mixc(accent, (255, 240, 190), 0.55)
    fx = fx_override or p["fx"]
    def sparkles(cx, cy, r, n, col=(255,228,140)):
        for i in range(n):
            a = i*2.399 + r
            x, y = cx+math.cos(a)*r*(0.55+0.45*((i*37) % 10)/10), \
                   cy+math.sin(a)*r*(0.55+0.45*((i*53) % 10)/10)
            s = 3.2 + (i % 3)*1.6
            ctx.poly([(x, y-s), (x+s*0.32, y-s*0.32), (x+s, y), (x+s*0.32, y+s*0.32),
                      (x, y+s), (x-s*0.32, y+s*0.32), (x-s, y), (x-s*0.32, y-s*0.32)],
                     alpha(col, 235))
    # sombra no chão
    air = max(0, -p["bob"]-3)
    ctx.ell(96, 245, 44-air*0.7, 6.2, (10, 8, 18, max(45, 105-air*3)))
    if fx in ("glow", "glow2", "spiral", "sparkle", "ring", "aura"):
        r = 9 if fx == "glow" else 14
        ctx.circ(tip[0], tip[1], r, alpha(glow, 70))
        ctx.circ(tip[0], tip[1], r*0.55, alpha(glow, 130))
        ctx.circ(tip[0], tip[1], 3.6, (255, 250, 225, 255))
    if fx == "glow2":
        sparkles(tip[0], tip[1], 17, 6)
    elif fx == "spiral":
        for i in range(12):
            a = i*0.85; rr = 7+i*1.85
            ctx.circ(tip[0]+math.cos(a)*rr, tip[1]+math.sin(a)*rr*0.8,
                     3.4-i*0.14, alpha(glow, 240-i*13))
        sparkles(tip[0], tip[1], 21, 8)
    elif fx == "sparkle":
        sparkles(96, 80, 74, 14)
        sparkles(tip[0], tip[1], 20, 7)
    elif fx == "ring":
        ctx.arc(96, 138, 82, 108, 0, 360, alpha(glow, 90), 7)
        ctx.arc(96, 138, 70, 95, 0, 360, alpha(accent, 70), 4)
        sparkles(96, 120, 80, 12)
    elif fx == "aura":
        for i in range(16):
            a = i/16*2*math.pi
            x = 96+math.cos(a)*63; y = 150+math.sin(a)*108
            h = 26+((i*29) % 17)
            ctx.poly([(x-11, y+14), (x, y-h), (x+11, y+14)],
                     alpha(mixc(accent, (255,255,255), 0.62), 135))
        ctx.ell(96, 150, 64, 110, alpha(mixc(accent, (255,255,255), 0.3), 30))
        sparkles(96, 130, 78, 14, mixc(accent, (255,255,255), 0.5))
    elif fx in ("slash1", "slash2", "slam"):
        big = fx == "slam"
        cx, cy = (104, 118) if fx != "slash2" else (102, 106)
        rr = 72 if big else 64
        a0, a1 = {"slash1": (-58, 62), "slash2": (-112, 34), "slam": (-96, 80)}[fx]
        ctx.arc(cx, cy, rr, rr*1.12, a0, a1, alpha(mixc(accent,(255,255,255),0.35), 160), 21 if big else 17)
        ctx.arc(cx, cy, rr-9, (rr-9)*1.12, a0+6, a1-6, alpha((255,255,255), 215), 7)
        ctx.arc(cx, cy, rr+9, (rr+9)*1.12, a0+10, a1-14, alpha(glow, 120), 5)
        sparkles(tip[0], tip[1], 20, 7)
        if big:  # rachadura no chão
            for dx, dy in [(-34,4),(-16,-2),(2,5),(20,-1),(38,5)]:
                ctx.line([(150, 245), (150+dx, 245+dy)], (30,24,30,200), 3)
            sparkles(158, 232, 26, 8, (255,210,140))
    elif fx == "bolt":
        ctx.poly([(tip[0]-4, tip[1]-9), (tip[0]+16, tip[1]), (tip[0]-4, tip[1]+9)],
                 alpha(glow, 190))
        ctx.circ(tip[0]+4, tip[1], 8, alpha((255,252,235), 235))
        for dy in (-22, 0, 22):
            ctx.line([(tip[0]-52, tip[1]+dy), (tip[0]-16, tip[1]+dy)],
                     alpha((255,255,255), 150), 3.4)
        sparkles(tip[0]+8, tip[1], 18, 6)
    elif fx == "speed":
        for i, dy in enumerate((-58, -30, 0, 34, 66)):
            x0 = 8 + (i % 3)*14
            ctx.line([(x0, 140+dy), (x0+44+(i % 2)*18, 140+dy)],
                     alpha((255,255,255), 130), 3.4)
        sparkles(handR[0], handR[1], 16, 5)
    elif fx == "shield":
        ctx.arc(96, 140, 74, 102, -72, 72, alpha(mixc(accent,(160,220,255),0.5), 110), 16)
        ctx.arc(96, 140, 74, 102, -72, 72, alpha((230,248,255), 220), 4.5)
        ctx.arc(96, 140, 58, 84, -60, 60, alpha((255,255,255), 90), 3.5)
        sparkles(158, 110, 30, 7, (190,230,255))
    elif fx == "impact":
        cx, cy = 122, 126
        pts = []
        for i in range(16):
            a = i/16*2*math.pi; rr = 30 if i % 2 == 0 else 13
            pts.append((cx+math.cos(a)*rr, cy+math.sin(a)*rr))
        ctx.poly(pts, alpha((255,214,110), 225))
        ctx.circ(cx, cy, 10, alpha((255,246,220), 240))
    elif fx == "stars":
        sparkles(96, 66, 40, 7)

def render_pose(cid, pose_name, face_override=None, fx_override=None):
    """Frame 192x256 RGBA com contorno escuro ao redor da silhueta."""
    W, H = 192*SS, 256*SS
    body = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    tip, handR = draw_body(body, cid, pose_name, face_override)
    # contorno: dilata o alfa e pinta de escuro atrás do corpo
    mask = body.split()[3].filter(ImageFilter.MaxFilter(7))
    outline = Image.new("RGBA", (W, H), (28, 21, 30, 255))
    outline.putalpha(mask)
    img = Image.alpha_composite(outline, body)
    fx = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    draw_fx(fx, cid, pose_name, tip, handR, fx_override)
    # sombra do chão vai atrás do corpo; resto dos efeitos na frente
    img = Image.alpha_composite(img, fx)
    if pose_name == "ko":
        img = _ko_transform(img)
    return img.resize((192, 256), Image.LANCZOS)

def _ko_transform(img):
    """Deita o personagem no chão (rotaciona e apoia na base do frame)."""
    small = img.resize((int(img.width*0.68), int(img.height*0.68)), Image.LANCZOS)
    rot = small.rotate(-84, resample=Image.BICUBIC, expand=True)
    canvas = Image.new("RGBA", img.size, (0, 0, 0, 0))
    x = (img.width - rot.width)//2
    y = img.height - rot.height - int(5*SS)
    sh = ImageDraw.Draw(canvas)
    sh.ellipse([img.width*0.08, img.height-16*SS, img.width*0.92, img.height-3*SS],
               fill=(10, 8, 18, 95))
    canvas.alpha_composite(rot, (x, max(0, y)))
    # estrelinhas girando sobre a cabeça (que fica à direita)
    d = ImageDraw.Draw(canvas)
    cx, cy = img.width*0.78, img.height - rot.height - int(16*SS)
    for i in range(5):
        a = i/5*2*math.pi
        sx, sy = cx+math.cos(a)*30*SS*0.55, cy+math.sin(a)*11*SS*0.55
        s = 5*SS
        d.polygon([(sx, sy-s), (sx+s*0.32, sy-s*0.32), (sx+s, sy),
                   (sx+s*0.32, sy+s*0.32), (sx, sy+s), (sx-s*0.32, sy+s*0.32),
                   (sx-s, sy), (sx-s*0.32, sy-s*0.32)], fill=(255,228,140,255))
    return canvas

# ------------------------------------------------- sprites e retratos
def _vgrad(w, h, top, bottom):
    g = Image.new("RGB", (1, h))
    for y in range(h):
        g.putpixel((0, y), mixc(top, bottom, y/max(1, h-1)))
    return g.resize((w, h))

def make_sprites_and_portraits():
    os.makedirs(os.path.join(ROOT, "assets/sprites"), exist_ok=True)
    os.makedirs(os.path.join(ROOT, "assets/portraits"), exist_ok=True)
    for cid in CHARS:
        sheet = Image.new("RGBA", (192*len(POSES), 256), (0, 0, 0, 0))
        for i, pose in enumerate(POSES):
            sheet.alpha_composite(render_pose(cid, pose), (i*192, 0))
        sheet.save(os.path.join(ROOT, "assets/sprites", cid + ".png"),
                   optimize=True)
        _portrait(cid)

def _portrait(cid):
    skin, hair, style, robe, accent, acc = CHARS[cid]
    S = 320
    top = mixc(shade(robe, 0.55), accent, 0.35)
    img = _vgrad(S, S, shade(top, 0.75), shade(robe, 0.4)).convert("RGBA")
    d = ImageDraw.Draw(img)
    # arco decorativo + brilho atrás da cabeça
    glow = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    gd = ImageDraw.Draw(glow)
    gd.ellipse([30, -70, 290, 250], fill=alpha(mixc(accent, (255,240,200), 0.4), 120))
    gd.ellipse([70, -30, 250, 210], fill=alpha((255,244,210), 90))
    img.alpha_composite(glow.filter(ImageFilter.GaussianBlur(28)))
    d = ImageDraw.Draw(img)
    d.arc([16, 16, S-16, S-16], 0, 360, fill=alpha((232,200,120), 160), width=3)
    d.arc([26, 26, S-26, S-26], 0, 360, fill=alpha((232,200,120), 80), width=2)
    rng = random.Random(hash(cid) & 0xffff)
    for _ in range(46):
        x, y = rng.randint(8, S-8), rng.randint(8, S-8)
        r = rng.choice((1.4, 1.4, 2.2, 3.0))
        d.ellipse([x-r, y-r, x+r, y+r], fill=alpha((255,240,200), rng.randint(70, 200)))
    # busto grande: pose de entrada com sorriso, recortado na cintura
    char = render_pose(cid, "entrada", face_override="smile", fx_override="glow")
    bb = char.getbbox()
    k = min(448/(bb[3]-bb[1]), 336/(bb[2]-bb[0]))
    big = char.resize((int(192*k), int(256*k)), Image.LANCZOS)
    img.alpha_composite(big, (int((S-(bb[2]-bb[0])*k)/2 - bb[0]*k),
                              int(14 - bb[1]*k)))
    # vinheta + moldura dourada
    vig = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    vd = ImageDraw.Draw(vig)
    vd.ellipse([-90, -70, S+90, S+110], fill=(0, 0, 0, 0))
    vd.rectangle([0, S-46, S, S], fill=(0, 0, 0, 90))
    img.alpha_composite(vig.filter(ImageFilter.GaussianBlur(18)))
    d = ImageDraw.Draw(img)
    d.rounded_rectangle([3, 3, S-4, S-4], 18, outline=(232, 200, 120, 255), width=5)
    d.rounded_rectangle([10, 10, S-11, S-11], 14, outline=alpha(accent, 200), width=2)
    img.convert("RGB").save(os.path.join(ROOT, "assets/portraits", cid + ".png"),
                            optimize=True)

# ------------------------------------------------------- cenários
SW, SH = 1920, 1080
FY = 886  # topo visual do chão da arena (~82% da altura)
STAGES = ["patio", "salao", "floresta", "quadribol",
          "hogsmeade", "camara", "ministerio", "lago"]

def _sky(top, mid, bottom):
    img = Image.new("RGB", (SW, SH))
    d = ImageDraw.Draw(img)
    for y in range(SH):
        t = y/SH
        c = mixc(top, mid, t*2) if t < 0.5 else mixc(mid, bottom, (t-0.5)*2)
        d.line([(0, y), (SW, y)], fill=c)
    return img

def _stars(d, rng, n=220, ymax=620):
    for _ in range(n):
        x, y = rng.randint(0, SW), rng.randint(0, ymax)
        r = rng.choice((1.2, 1.2, 1.8, 2.6))
        a = int(255*(1-y/(ymax*1.25)))
        d.ellipse([x-r, y-r, x+r, y+r], fill=(255, 250, 230, max(30, a)))
        if r > 2.2:
            d.line([(x-7, y), (x+7, y)], fill=(255, 250, 230, 90), width=2)
            d.line([(x, y-7), (x, y+7)], fill=(255, 250, 230, 90), width=2)

def _moon(img, x, y, r, crescent=False):
    glow = Image.new("RGBA", (SW, SH), (0, 0, 0, 0))
    gd = ImageDraw.Draw(glow)
    gd.ellipse([x-r*2.6, y-r*2.6, x+r*2.6, y+r*2.6], fill=(220, 232, 255, 80))
    img.alpha_composite(glow.filter(ImageFilter.GaussianBlur(40)))
    layer = Image.new("RGBA", (SW, SH), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    d.ellipse([x-r, y-r, x+r, y+r], fill=(242, 246, 252, 255))
    for dx, dy, rr in [(-0.3,-0.2,0.16),(0.25,0.3,0.12),(0.05,-0.45,0.1),(-0.45,0.35,0.09)]:
        d.ellipse([x+dx*r-rr*r, y+dy*r-rr*r, x+dx*r+rr*r, y+dy*r+rr*r],
                  fill=(214, 222, 236, 255))
    if crescent:
        cut = Image.new("L", (SW, SH), 0)
        ImageDraw.Draw(cut).ellipse([x-r*0.15, y-r*1.08, x+r*1.35, y+r*0.92], fill=255)
        a = layer.split()[3]
        layer.putalpha(Image.composite(Image.new("L", (SW, SH), 0), a, cut))
    img.alpha_composite(layer)

def _sun(img, x, y, r, col=(255, 236, 180)):
    glow = Image.new("RGBA", (SW, SH), (0, 0, 0, 0))
    gd = ImageDraw.Draw(glow)
    gd.ellipse([x-r*3.4, y-r*3.4, x+r*3.4, y+r*3.4], fill=alpha(col, 110))
    img.alpha_composite(glow.filter(ImageFilter.GaussianBlur(55)))
    d = ImageDraw.Draw(img)
    d.ellipse([x-r, y-r, x+r, y+r], fill=alpha(col, 255))
    d.ellipse([x-r*0.72, y-r*0.72, x+r*0.72, y+r*0.72],
              fill=alpha(mixc(col, (255,255,255), 0.55), 255))

def _clouds(img, rng, n, col, alpha_v=200, ymax=380, smin=0.7, smax=1.5):
    layer = Image.new("RGBA", (SW, SH), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    for _ in range(n):
        x, y = rng.randint(-120, SW), rng.randint(30, ymax)
        s = rng.uniform(smin, smax)
        for dx, dy, r in [(0,0,62),(-58,12,44),(58,10,48),(-28,-20,42),(30,-16,40)]:
            d.ellipse([x+(dx-r)*s, y+(dy-r*0.55)*s, x+(dx+r)*s, y+(dy+r*0.55)*s],
                      fill=alpha(col, alpha_v))
        d.ellipse([x-70*s, y+16*s, x+78*s, y+40*s], fill=alpha(shade(col, 0.88), alpha_v))
    img.alpha_composite(layer.filter(ImageFilter.GaussianBlur(7)))

def _mountains(d, rng, base_y, col, snow=None, hmin=180, hmax=380):
    x = -80
    while x < SW+80:
        w = rng.randint(340, 620); h = rng.randint(hmin, hmax)
        peak = (x+w/2+rng.randint(-60, 60), base_y-h)
        d.polygon([(x, base_y), peak, (x+w, base_y)], fill=col)
        d.polygon([peak, (x+w, base_y), (peak[0]+w*0.16, base_y)], fill=shade(col, 0.82))
        if snow:
            sw = w*0.13
            d.polygon([(peak[0]-sw, peak[1]+h*0.2), peak, (peak[0]+sw, peak[1]+h*0.2),
                       (peak[0]+sw*0.4, peak[1]+h*0.15), (peak[0], peak[1]+h*0.23),
                       (peak[0]-sw*0.4, peak[1]+h*0.15)], fill=snow)
        x += int(w*0.72)

def _window(d, x, y, w, h, rng, lit_p=0.75, frame=(70, 62, 66)):
    d.rectangle([x-3, y-3, x+w+3, y+h+3], fill=frame)
    if rng.random() < lit_p:
        c = rng.choice([(255, 214, 130), (255, 196, 105), (255, 228, 160)])
        d.rectangle([x, y, x+w, y+h], fill=c)
        d.rectangle([x, y, x+w, y+h*0.4], fill=mixc(c, (255,255,255), 0.35))
    else:
        d.rectangle([x, y, x+w, y+h], fill=(52, 60, 82))
    d.line([(x+w/2, y), (x+w/2, y+h)], fill=frame, width=3)
    d.line([(x, y+h/2), (x+w, y+h/2)], fill=frame, width=3)
    d.polygon([(x-3, y-3), (x+w+3, y-3), (x+w/2, y-3-h*0.42)], fill=frame)

def _tower(d, x, base, w, h, wall, roof, rng, flag=None):
    d.rectangle([x, base-h, x+w, base], fill=wall)
    d.rectangle([x+w*0.68, base-h, x+w, base], fill=shade(wall, 0.8))
    d.rectangle([x, base-h, x+w*0.2, base], fill=shade(wall, 1.12))
    for y in range(int(base-h)+26, int(base)-30, 44):  # fiadas de pedra
        d.line([(x+4, y), (x+w-4, y)], fill=shade(wall, 0.88), width=2)
    # ameias
    for bx in range(int(x)-4, int(x+w), 22):
        d.rectangle([bx, base-h-16, bx+13, base-h], fill=shade(wall, 0.94))
    d.rectangle([x-7, base-h-4, x+w+7, base-h+8], fill=shade(wall, 0.9))
    # telhado cônico
    rh = w*1.25
    d.polygon([(x-12, base-h-12), (x+w+12, base-h-12), (x+w/2, base-h-12-rh)], fill=roof)
    d.polygon([(x+w/2, base-h-12-rh), (x+w+12, base-h-12), (x+w*0.62, base-h-12)],
              fill=shade(roof, 0.78))
    d.line([(x+w/2, base-h-12-rh), (x+w*0.2, base-h-12)], shade(roof, 1.25), 3)
    if flag:
        fx, fy = x+w/2, base-h-12-rh
        d.line([(fx, fy), (fx, fy-44)], (60, 55, 60), 4)
        d.polygon([(fx, fy-44), (fx+46, fy-34), (fx, fy-22)], fill=flag)
    for wy in range(int(base-h)+44, int(base)-64, 92):
        _window(d, x+w/2-11, wy, 22, 36, rng)

def _castle(d, cx, base, s, wall, roof, rng, flag=(150, 35, 45)):
    """Castelo detalhado centrado em cx, base em `base`, escala s."""
    w = 620*s
    # muralha principal
    d.rectangle([cx-w/2, base-300*s, cx+w/2, base], fill=wall)
    d.rectangle([cx+w*0.22, base-300*s, cx+w/2, base], fill=shade(wall, 0.82))
    for y in range(int(base-280*s), int(base)-24, int(40*s)):
        d.line([(cx-w/2+8, y), (cx+w/2-8, y)], fill=shade(wall, 0.9), width=2)
    for bx in range(int(cx-w/2), int(cx+w/2)-16, int(34*s)):
        d.rectangle([bx, base-322*s, bx+20*s, base-300*s], fill=shade(wall, 0.95))
    # torres laterais e central
    _tower(d, cx-w/2-58*s, base, 116*s, 430*s, shade(wall, 0.96), roof, rng)
    _tower(d, cx+w/2-58*s, base, 116*s, 390*s, shade(wall, 0.92), roof, rng)
    _tower(d, cx-88*s, base, 176*s, 560*s, wall, roof, rng, flag=flag)
    _tower(d, cx-300*s, base, 96*s, 340*s, shade(wall, 0.9), roof, rng)
    _tower(d, cx+204*s, base, 96*s, 360*s, shade(wall, 0.9), roof, rng)
    # janelas da muralha
    for i in range(7):
        for j in range(2):
            _window(d, cx-w/2+52*s+i*82*s, base-262*s+j*104*s, 30*s, 48*s, rng)
    # portão em arco
    gw, gh = 92*s, 150*s
    d.pieslice([cx-gw/2, base-gh, cx+gw/2, base-gh+gw], 180, 360, fill=(58, 42, 34))
    d.rectangle([cx-gw/2, base-gh+gw/2, cx+gw/2, base], fill=(58, 42, 34))
    d.arc([cx-gw/2-8*s, base-gh-8*s, cx+gw/2+8*s, base-gh+gw+8*s], 180, 360,
          fill=shade(wall, 1.15), width=int(9*s))
    for i in range(4):
        d.line([(cx-gw/2+14*s+i*22*s, base-gh+30*s), (cx-gw/2+14*s+i*22*s, base)],
               (40, 29, 23), 3)
    d.ellipse([cx-7*s, base-84*s, cx+7*s, base-70*s], fill=(226, 190, 100))

def _tree(d, x, base, s, leaf, rng, pine=False, trunk=(84, 58, 38)):
    if pine:
        d.rectangle([x-9*s, base-70*s, x+9*s, base], fill=trunk)
        for i in range(4):
            w = (120-i*24)*s; y = base-(60+i*78)*s
            d.polygon([(x-w/2, y), (x+w/2, y), (x, y-120*s)], fill=shade(leaf, 0.85+i*0.09))
            d.polygon([(x, y-120*s), (x+w/2, y), (x+w*0.14, y)], fill=shade(leaf, 0.72+i*0.09))
        return
    # tronco com galhos
    d.polygon([(x-15*s, base), (x+15*s, base), (x+7*s, base-150*s), (x-7*s, base-150*s)],
              fill=trunk)
    d.line([(x, base-120*s), (x-62*s, base-196*s)], trunk, int(13*s))
    d.line([(x, base-135*s), (x+58*s, base-205*s)], trunk, int(12*s))
    d.line([(x-8*s, base-10*s), (x-8*s, base-140*s)], shade(trunk, 0.7), int(5*s))
    # copa em camadas (sombra -> base -> luz)
    blobs = [(0,-268,104),(-82,-216,76),(82,-216,76),(-44,-300,72),(48,-302,70),(0,-208,84)]
    for dx, dy, r in blobs:
        d.ellipse([x+(dx-r)*s, base+(dy-r)*s, x+(dx+r)*s, base+(dy+r)*s],
                  fill=shade(leaf, 0.68))
    for dx, dy, r in blobs:
        d.ellipse([x+(dx-r*0.92)*s, base+(dy-r*1.04)*s, x+(dx+r*0.92)*s,
                   base+(dy+r*0.8)*s], fill=leaf)
    for dx, dy, r in [(-40,-292,52),(30,-312,46),(-86,-232,40),(66,-244,42)]:
        d.ellipse([x+(dx-r)*s, base+(dy-r)*s, x+(dx+r)*s, base+(dy+r)*s],
                  fill=shade(leaf, 1.22))
    for _ in range(int(26*s)+8):  # folhas soltas / frutos de luz
        a, rr = rng.uniform(0, 6.28), rng.uniform(30, 105)*s
        lx, ly = x+math.cos(a)*rr, base-252*s+math.sin(a)*rr*0.72
        d.ellipse([lx-5*s, ly-4*s, lx+5*s, ly+4*s],
                  fill=shade(leaf, rng.uniform(1.15, 1.45)))

def _house(d, x, base, w, h, wall, roof, rng, snow=False, sign=None):
    d.rectangle([x, base-h, x+w, base], fill=wall)
    d.rectangle([x+w*0.72, base-h, x+w, base], fill=shade(wall, 0.84))
    for bx in range(int(x)+10, int(x+w)-10, 46):  # vigas enxaimel
        d.line([(bx, base-h), (bx, base)], shade(wall, 0.78), 5)
    d.line([(x, base-h*0.52), (x+w, base-h*0.52)], shade(wall, 0.78), 6)
    # telhado
    d.polygon([(x-26, base-h), (x+w+26, base-h), (x+w*0.78, base-h-h*0.52),
               (x+w*0.22, base-h-h*0.52)], fill=roof)
    d.polygon([(x+w*0.5, base-h-h*0.52), (x+w*0.78, base-h-h*0.52), (x+w+26, base-h),
               (x+w*0.5, base-h)], fill=shade(roof, 0.8))
    for i in range(5):
        y = base-h-h*0.1-i*h*0.1
        d.line([(x-14+i*8, y), (x+w+14-i*8, y)], shade(roof, 0.85), 3)
    if snow:
        d.polygon([(x+w*0.2, base-h-h*0.52-7), (x+w*0.8, base-h-h*0.52-7),
                   (x+w*0.9, base-h-h*0.3), (x+w*0.68, base-h-h*0.36),
                   (x+w*0.5, base-h-h*0.29), (x+w*0.32, base-h-h*0.37),
                   (x+w*0.1, base-h-h*0.3)], fill=(246, 249, 252))
        d.polygon([(x-26, base-h-6), (x+w+26, base-h-6), (x+w+14, base-h+13),
                   (x-14, base-h+13)], fill=(238, 244, 250))
    # chaminé + fumaça
    chx = x+w*0.7
    d.rectangle([chx, base-h-h*0.62, chx+34, base-h-h*0.3], fill=shade(wall, 0.75))
    d.rectangle([chx-5, base-h-h*0.66, chx+39, base-h-h*0.6], fill=shade(wall, 0.6))
    for i in range(4):
        r = 13+i*8
        d.ellipse([chx+17-r+i*16, base-h-h*0.66-26-i*30-r,
                   chx+17+r+i*16, base-h-h*0.66-26-i*30+r],
                  fill=(238, 240, 244, 120-i*22))
    # porta e janelas
    d.pieslice([x+w*0.42, base-118, x+w*0.42+64, base-54], 180, 360, fill=(86, 56, 36))
    d.rectangle([x+w*0.42, base-86, x+w*0.42+64, base], fill=(86, 56, 36))
    d.ellipse([x+w*0.42+46, base-52, x+w*0.42+56, base-42], fill=(226, 190, 100))
    _window(d, x+w*0.1, base-h*0.78, 46, 58, rng, lit_p=0.92)
    _window(d, x+w*0.72, base-h*0.78, 46, 58, rng, lit_p=0.92)
    _window(d, x+w*0.1, base-108, 42, 52, rng, lit_p=0.9)
    if sign:
        sx = x+w*0.82
        d.line([(sx, base-h*0.62), (sx, base-h*0.34)], (60, 48, 40), 6)
        d.rounded_rectangle([sx-42, base-h*0.34, sx+42, base-h*0.34+52], 8,
                            fill=(96, 66, 42))
        d.rounded_rectangle([sx-42, base-h*0.34, sx+42, base-h*0.34+52], 8,
                            outline=(226, 190, 100), width=3)
        d.ellipse([sx-15, base-h*0.34+11, sx+15, base-h*0.34+41], fill=sign)

def _column(d, x, top, base, w, col, flute=True):
    d.rectangle([x, top, x+w, base], fill=col)
    d.rectangle([x+w*0.7, top, x+w, base], fill=shade(col, 0.78))
    d.rectangle([x, top, x+w*0.22, base], fill=shade(col, 1.14))
    if flute:
        for i in range(1, 5):
            d.line([(x+w*i/5, top+16), (x+w*i/5, base-16)], shade(col, 0.86), 3)
    d.rectangle([x-10, top-22, x+w+10, top+6], fill=shade(col, 0.94))   # capitel
    d.rectangle([x-14, top-34, x+w+14, top-20], fill=shade(col, 1.06))
    d.rectangle([x-10, base-8, x+w+10, base+20], fill=shade(col, 0.9))   # base

def _candle(img, x, y, s=1.0):
    r = int(72*s)
    glow = Image.new("RGBA", (r*2, r*2), (0, 0, 0, 0))
    ImageDraw.Draw(glow).ellipse([r-46*s, r-56*s, r+46*s, r+36*s],
                                 fill=(255, 205, 110, 95))
    img.alpha_composite(glow.filter(ImageFilter.GaussianBlur(16)),
                        (int(x-r), int(y-r)))
    d = ImageDraw.Draw(img)
    d.rectangle([x-6*s, y, x+6*s, y+34*s], fill=(246, 238, 220, 255))
    d.rectangle([x+2*s, y, x+6*s, y+34*s], fill=(222, 210, 188, 255))
    d.ellipse([x-6*s, y-5*s, x+6*s, y+5*s], fill=(252, 246, 230, 255))
    d.polygon([(x, y-26*s), (x+7*s, y-8*s), (x, y-3*s), (x-7*s, y-8*s)],
              fill=(255, 196, 84, 255))
    d.polygon([(x, y-17*s), (x+3.6*s, y-7*s), (x, y-4*s), (x-3.6*s, y-7*s)],
              fill=(255, 240, 190, 255))

def _fog(img, rng, ys, alpha_v=52, col=(235, 242, 250)):
    layer = Image.new("RGBA", (SW, SH), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    for y in ys:
        for _ in range(9):
            x = rng.randint(-200, SW)
            w = rng.randint(380, 820); h = rng.randint(36, 74)
            d.ellipse([x-w/2, y-h/2, x+w/2, y+h/2], fill=alpha(col, alpha_v))
    img.alpha_composite(layer.filter(ImageFilter.GaussianBlur(26)))

def _floor(d, rng, col, path=None, style="grass", top=FY):
    d.rectangle([0, top, SW, SH], fill=col)
    d.rectangle([0, top, SW, top+10], fill=shade(col, 1.18))
    for i in range(7):  # faixas de perspectiva
        y = top + (SH-top)*(i/7)**1.6
        d.line([(0, y), (SW, y)], shade(col, 0.92), 3)
    if path:
        d.polygon([(SW*0.30, SH), (SW*0.445, top), (SW*0.555, top), (SW*0.70, SH)],
                  fill=path)
        for i in range(9):
            t = i/9; y = top+(SH-top)*t**1.35
            w = 40+t*150
            d.ellipse([SW/2-w/2+rng.randint(-30, 30), y, SW/2+w/2+rng.randint(-30, 30),
                       y+16+t*30], fill=shade(path, rng.uniform(0.88, 1.1)))
    if style == "grass":
        for _ in range(1500):
            x, y = rng.randint(0, SW), rng.randint(top+6, SH-4)
            h = 5+(y-top)/ (SH-top)*15
            d.line([(x, y), (x+rng.randint(-4, 4), y-h)],
                   shade(col, rng.uniform(1.08, 1.4)), 2)
        for _ in range(90):
            x, y = rng.randint(0, SW), rng.randint(top+16, SH-8)
            d.ellipse([x-3, y-3, x+3, y+3],
                      fill=rng.choice([(250,240,200),(246,190,210),(255,255,255)]))
    elif style in ("stone", "wood", "marble"):
        step = 150 if style != "wood" else 110
        for x in range(-200, SW+200, step):
            d.line([(x, SH), (SW/2+(x-SW/2)*0.42, top)], shade(col, 0.82), 4)
        for _ in range(500):
            x, y = rng.randint(0, SW), rng.randint(top+8, SH-4)
            d.line([(x, y), (x+rng.randint(14, 60), y)], shade(col, rng.uniform(0.9, 1.16)), 2)
    elif style == "snow":
        for _ in range(260):
            x, y = rng.randint(0, SW), rng.randint(top+8, SH-6)
            r = rng.randint(8, 42)
            d.ellipse([x-r, y-r*0.32, x+r, y+r*0.32], fill=shade(col, rng.uniform(0.94, 1.05)))
    elif style == "water":
        for _ in range(240):
            x, y = rng.randint(0, SW-160), rng.randint(top+10, SH-8)
            ln = rng.randint(30, 170)
            d.line([(x, y), (x+ln, y)], shade(col, rng.uniform(1.15, 1.55)), 3)

def _grass_fg(d, rng, col, n=260, hmax=130):
    """Grama/silhuetas nas bordas e base, sem cobrir o centro da arena."""
    for _ in range(n):
        side = rng.random()
        if side < 0.42:
            x = rng.randint(-10, 430)
        elif side < 0.84:
            x = rng.randint(SW-430, SW+10)
        else:
            x = rng.randint(0, SW)
        depth = rng.random()
        y = SH - depth*depth*46
        h = (26+depth*hmax) * (1.25 if x < 300 or x > SW-300 else 0.55)
        lean = rng.randint(-16, 16)
        d.polygon([(x-5, y), (x+5, y), (x+lean, y-h)], fill=col)
    for _ in range(26):  # pedras nas bordas
        x = rng.choice([rng.randint(0, 360), rng.randint(SW-360, SW)])
        r = rng.randint(16, 52)
        d.ellipse([x-r, SH-r*0.72, x+r, SH+8], fill=col)
        d.ellipse([x-r*0.7, SH-r*0.72, x+r*0.2, SH-r*0.2], fill=shade(col, 1.22))

def _vignette(img, strength=70):
    mask = Image.new("L", (SW, SH), 0)
    ImageDraw.Draw(mask).ellipse([-SW*0.18, -SH*0.25, SW*1.18, SH*1.22], fill=255)
    mask = mask.filter(ImageFilter.GaussianBlur(140))
    dark = Image.new("RGBA", (SW, SH), (6, 6, 16, 255))
    dark.putalpha(Image.eval(mask, lambda v: int(strength*(255-v)/255)))
    img.alpha_composite(dark)

def _layer():
    return Image.new("RGBA", (SW, SH), (0, 0, 0, 0))

def _lamp(img, x, base, h=300, col=(52, 50, 58)):
    d = ImageDraw.Draw(img)
    d.rectangle([x-6, base-h, x+6, base], fill=alpha(col, 255))
    d.polygon([(x-22, base), (x+22, base), (x+10, base-34), (x-10, base-34)],
              fill=alpha(col, 255))
    d.line([(x, base-h), (x, base-h-16)], alpha(col, 255), 6)
    glow = Image.new("RGBA", (260, 260), (0, 0, 0, 0))
    ImageDraw.Draw(glow).ellipse([45, 25, 215, 195], fill=(255, 214, 130, 105))
    img.alpha_composite(glow.filter(ImageFilter.GaussianBlur(30)),
                        (int(x-130), int(base-h-130)))
    d = ImageDraw.Draw(img)
    d.polygon([(x-26, base-h-16), (x+26, base-h-16), (x+17, base-h-62),
               (x-17, base-h-62)], fill=alpha(col, 255))
    d.polygon([(x-19, base-h-22), (x+19, base-h-22), (x+12, base-h-56),
               (x-12, base-h-56)], fill=(255, 222, 150, 255))
    d.ellipse([x-8, base-h-48, x+8, base-h-30], fill=(255, 246, 214, 255))
    d.polygon([(x-30, base-h-62), (x+30, base-h-62), (x, base-h-88)],
              fill=alpha(shade(col, 0.85), 255))

def stage_patio():
    rng = random.Random(11)
    bg = _sky((64, 106, 188), (150, 188, 232), (226, 214, 186)).convert("RGBA")
    _sun(bg, 1660, 150, 58)
    _clouds(bg, rng, 11, (252, 253, 255), 215, ymax=330)
    d = ImageDraw.Draw(bg)
    _mountains(d, rng, 700, (104, 128, 168), snow=(240, 246, 252), hmin=220, hmax=420)
    _mountains(d, rng, 740, (86, 118, 110), hmin=130, hmax=260)
    _castle(d, 960, 800, 1.06, (156, 150, 160), (74, 72, 118), rng)
    _castle(d, 235, 815, 0.52, (146, 142, 152), (88, 70, 104), rng, flag=(40, 110, 70))
    _castle(d, 1700, 820, 0.46, (146, 142, 152), (88, 70, 104), rng, flag=(50, 90, 170))
    for x in range(90, SW, 215):
        _tree(d, x+rng.randint(-30, 30), 872, rng.uniform(0.62, 0.85), (56, 128, 66), rng)
    _floor(d, rng, (82, 146, 76), path=(182, 166, 138), style="grass")
    _fog(bg, rng, [736], 20)
    _vignette(bg, 46)
    mid = _layer(); d = ImageDraw.Draw(mid)
    _tree(d, 118, 950, 1.5, (48, 122, 60), rng)
    _tree(d, 1810, 955, 1.6, (52, 128, 64), rng)
    _tree(d, 330, 918, 0.95, (60, 138, 70), rng)
    _tree(d, 1600, 915, 0.9, (58, 134, 68), rng)
    _lamp(mid, 452, 946, 320); _lamp(mid, 1472, 946, 320)
    d = ImageDraw.Draw(mid)
    for x in range(0, 470, 58):  # cerca baixa nas laterais
        d.rectangle([x, 884, x+12, 946], fill=(96, 72, 50, 255))
        d.polygon([(x-3, 884), (x+15, 884), (x+6, 868)], fill=(110, 84, 58, 255))
    for x in range(SW-470, SW, 58):
        d.rectangle([x, 884, x+12, 946], fill=(96, 72, 50, 255))
        d.polygon([(x-3, 884), (x+15, 884), (x+6, 868)], fill=(110, 84, 58, 255))
    d.line([(0, 906), (470, 906)], (110, 84, 58, 255), 9)
    d.line([(SW-470, 906), (SW, 906)], (110, 84, 58, 255), 9)
    fg = _layer(); d = ImageDraw.Draw(fg)
    _grass_fg(d, rng, (34, 84, 44, 255), n=330, hmax=150)
    for _ in range(40):
        x = rng.choice([rng.randint(0, 380), rng.randint(SW-380, SW)])
        y = rng.randint(SH-70, SH-8)
        d.ellipse([x-5, y-5, x+5, y+5],
                  fill=rng.choice([(250,240,200,255),(246,170,200,255),(255,255,255,255)]))
    return bg, mid, fg

def stage_salao():
    rng = random.Random(22)
    bg = _sky((30, 26, 54), (52, 40, 76), (84, 62, 78)).convert("RGBA")
    d = ImageDraw.Draw(bg)
    # teto encantado com estrelas
    _stars(d, rng, 300, ymax=430)
    _moon(bg, 1620, 130, 44, crescent=True)
    d = ImageDraw.Draw(bg)
    # vitrais altos
    for i, x in enumerate(range(150, SW-180, 300)):
        d.rectangle([x, 150, x+180, 720], fill=(34, 46, 102))
        d.polygon([(x, 150), (x+180, 150), (x+90, 58)], fill=(34, 46, 102))
        for j in range(4):
            for k in range(3):
                c = rng.choice([(52, 76, 150), (86, 60, 140), (40, 96, 130),
                                (120, 84, 60), (60, 60, 130)])
                d.rectangle([x+12+k*54, 176+j*132, x+58+k*54, 296+j*132], fill=c)
        d.rectangle([x, 150, x+180, 720], outline=(168, 134, 84), width=9)
        d.line([(x, 150), (x+90, 58), (x+180, 150)], (168, 134, 84), 9)
        d.line([(x+90, 58), (x+90, 720)], (168, 134, 84), 6)
    # parede inferior + lambris
    d.rectangle([0, 720, SW, FY], fill=(96, 70, 58))
    for x in range(40, SW, 190):
        d.rectangle([x, 742, x+140, FY-18], outline=(70, 50, 40), width=6)
    _floor(d, rng, (116, 84, 56), style="wood")
    # mesas longas ao fundo com pratos e taças
    for cx in (330, 960, 1590):
        d.rectangle([cx-265, 806, cx+265, 838], fill=(140, 98, 60))
        d.rectangle([cx-265, 838, cx+265, 852], fill=(104, 72, 42))
        for i in range(9):
            px = cx-228+i*57
            d.ellipse([px-19, 792, px+19, 810], fill=(236, 232, 222))
            d.ellipse([px-11, 796, px+11, 807], fill=(214, 206, 192))
            d.polygon([(px+24, 788), (px+34, 788), (px+29, 802)], fill=(220, 190, 110))
    # velas flutuantes
    for _ in range(64):
        _candle(bg, rng.randint(50, SW-50), rng.randint(90, 520), rng.uniform(0.8, 1.5))
    _fog(bg, rng, [700], 26, col=(255, 226, 180))
    _vignette(bg, 66)
    mid = _layer(); d = ImageDraw.Draw(mid)
    _column(d, 26, 120, 990, 92, (122, 96, 84))
    _column(d, SW-118, 120, 990, 92, (122, 96, 84))
    # estandartes das casas
    for x, c in [(190, (150, 35, 45)), (SW-300, (40, 110, 70))]:
        d.rectangle([x, 96, x+110, 470], fill=alpha(c, 255))
        d.polygon([(x, 470), (x+110, 470), (x+55, 548)], fill=alpha(shade(c, 0.85), 255))
        d.rectangle([x, 96, x+110, 470], outline=(226, 190, 100, 255), width=6)
        d.ellipse([x+22, 170, x+88, 252], outline=(226, 190, 100, 255), width=7)
        d.polygon([(x+55, 196), (x+72, 236), (x+38, 236)], fill=(226, 190, 100, 255))
        d.line([(x-16, 96), (x+126, 96)], (90, 70, 50, 255), 10)
    for _ in range(16):
        _candle(mid, rng.choice([rng.randint(60, 420), rng.randint(SW-420, SW-60)]),
                rng.randint(200, 560), rng.uniform(1.1, 1.7))
    fg = _layer(); d = ImageDraw.Draw(fg)
    # bordas de mesa + candelabros nos cantos
    for x0 in (-40, SW-360):
        d.rectangle([x0, 986, x0+400, SH], fill=(66, 46, 34, 255))
        d.rectangle([x0, 986, x0+400, 1010], fill=(96, 66, 42, 255))
        for i in range(4):
            px = x0+56+i*96
            d.ellipse([px-30, 962, px+30, 992], fill=(226, 220, 208, 255))
            d.ellipse([px-17, 968, px+17, 987], fill=(198, 188, 170, 255))
    for x in (120, SW-120):
        d.rectangle([x-7, 880, x+7, 1000], fill=(52, 42, 36, 255))
        d.polygon([(x-34, 1000), (x+34, 1000), (x+14, 968), (x-14, 968)],
                  fill=(52, 42, 36, 255))
        for dx in (-38, 0, 38):
            d.line([(x, 905), (x+dx, 872)], (52, 42, 36, 255), 8)
            _candle(fg, x+dx, 838, 1.25)
    return bg, mid, fg

def stage_floresta():
    rng = random.Random(33)
    bg = _sky((16, 30, 54), (30, 56, 72), (44, 78, 66)).convert("RGBA")
    _stars(d := ImageDraw.Draw(bg), rng, 260, ymax=480)
    _moon(bg, 330, 140, 56)
    d = ImageDraw.Draw(bg)
    _mountains(d, rng, 760, (30, 58, 66), hmin=200, hmax=380)
    for x in range(-60, SW+80, 128):  # pinheiros distantes
        _tree(d, x+rng.randint(-24, 24), 838, rng.uniform(0.9, 1.35),
              (26, 74, 52), rng, pine=True, trunk=(42, 36, 34))
    for x in range(40, SW, 250):
        _tree(d, x+rng.randint(-40, 40), 884, rng.uniform(0.8, 1.05),
              (34, 96, 58), rng)
    _floor(d, rng, (42, 92, 54), path=(104, 88, 64), style="grass")
    # vaga-lumes e cogumelos brilhantes
    for _ in range(90):
        x, y = rng.randint(0, SW), rng.randint(480, 1000)
        d.ellipse([x-3, y-3, x+3, y+3], fill=(190, 240, 170, rng.randint(90, 230)))
    for _ in range(26):
        x, y = rng.randint(30, SW-30), rng.randint(900, 1050)
        d.rectangle([x-4, y, x+4, y+16], fill=(226, 216, 196))
        d.pieslice([x-15, y-14, x+15, y+12], 180, 360,
                   fill=rng.choice([(120, 200, 220), (170, 130, 220), (220, 90, 90)]))
    _fog(bg, rng, [800, 884], 46)
    _vignette(bg, 78)
    mid = _layer(); d = ImageDraw.Draw(mid)
    _tree(d, 96, 980, 1.85, (30, 92, 54), rng)
    _tree(d, 1830, 985, 1.95, (28, 88, 52), rng)
    _tree(d, 356, 930, 1.05, (38, 106, 62), rng, pine=True)
    _tree(d, 1570, 928, 1.0, (38, 106, 62), rng, pine=True)
    _fog(mid, rng, [930], 40)
    fg = _layer(); d = ImageDraw.Draw(fg)
    _grass_fg(d, rng, (16, 48, 34, 255), n=380, hmax=175)
    # galhos escuros nos cantos superiores
    for sgn, x0 in ((1, -20), (-1, SW+20)):
        for i in range(5):
            y0 = -10+i*34
            d.line([(x0, y0), (x0+sgn*(300-i*36), y0+120+i*16)],
                   (12, 34, 26, 255), 26-i*4)
            for j in range(7):
                lx = x0+sgn*(60+j*38-i*6); ly = y0+34+j*15+i*8
                d.ellipse([lx-34, ly-20, lx+34, ly+20], fill=(15, 46, 32, 255))
    for _ in range(14):
        x = rng.choice([rng.randint(20, 360), rng.randint(SW-360, SW-20)])
        y = rng.randint(SH-64, SH-16)
        d.rectangle([x-5, y, x+5, y+22], fill=(210, 198, 178, 255))
        d.pieslice([x-21, y-19, x+21, y+15], 180, 360, fill=(96, 196, 226, 255))
        d.ellipse([x-7, y-13, x+1, y-7], fill=(230, 250, 255, 255))
    return bg, mid, fg

def stage_quadribol():
    rng = random.Random(44)
    bg = _sky((70, 132, 216), (140, 192, 242), (214, 234, 248)).convert("RGBA")
    _sun(bg, 240, 140, 52)
    _clouds(bg, rng, 13, (253, 254, 255), 225, ymax=360)
    d = ImageDraw.Draw(bg)
    _mountains(d, rng, 780, (110, 140, 170), snow=(242, 248, 252), hmin=170, hmax=330)
    # arquibancadas distantes
    for i, (x, c) in enumerate([(120, (160, 40, 50)), (560, (220, 180, 60)),
                                 (1000, (50, 90, 170)), (1440, (50, 140, 80))]):
        d.rectangle([x, 560, x+360, 860], fill=shade(c, 0.72))
        for row in range(6):
            for seat in range(16):
                d.ellipse([x+16+seat*21, 586+row*42, x+30+seat*21, 604+row*42],
                          fill=rng.choice([(246,220,200),(230,200,180),(210,180,160),
                                           shade(c, 1.25)]))
        d.polygon([(x-34, 566), (x+394, 566), (x+180, 412)], fill=c)
        d.polygon([(x+180, 412), (x+394, 566), (x+180, 566)], fill=shade(c, 0.8))
        d.rectangle([x-34, 556, x+394, 580], fill=shade(c, 0.62))
        d.line([(x+180, 412), (x+180, 362)], (70, 60, 55), 6)
        d.polygon([(x+180, 362), (x+242, 376), (x+180, 392)], fill=shade(c, 1.2))
    # aros dourados
    for x, h in [(620, 470), (960, 560), (1300, 470)]:
        d.rectangle([x-9, FY-h+120, x+9, FY+6], fill=(198, 200, 210))
        d.rectangle([x+2, FY-h+120, x+9, FY+6], fill=(158, 162, 176))
        d.ellipse([x-72, FY-h, x+72, FY-h+150], outline=(232, 198, 92), width=15)
        d.ellipse([x-72, FY-h, x+72, FY-h+150], outline=(255, 232, 160), width=5)
    _floor(d, rng, (74, 160, 82), style="grass")
    d = ImageDraw.Draw(bg)
    d.ellipse([560, FY+44, SW-560, SH+120], outline=(246, 250, 244), width=9)
    d.line([(SW/2, FY+16), (SW/2, SH)], (246, 250, 244), 7)
    _vignette(bg, 42)
    mid = _layer(); d = ImageDraw.Draw(mid)
    for x, c in [(58, (160, 40, 50)), (SW-58, (50, 140, 80))]:
        d.rectangle([x-13, 430, x+13, 968], fill=(120, 92, 62, 255))
        d.polygon([(x-118, 452), (x+118, 452), (x, 300)], fill=alpha(c, 255))
        d.polygon([(x, 300), (x+118, 452), (x, 452)], fill=alpha(shade(c, 0.8), 255))
        d.rectangle([x-118, 452, x+118, 520], fill=alpha(shade(c, 0.7), 255))
        for i in range(5):
            d.line([(x-100+i*50, 452), (x-100+i*50, 520)], alpha(shade(c, 1.25), 255), 10)
        d.line([(x, 300), (x, 238)], (70, 60, 55, 255), 7)
        d.polygon([(x, 238), (x+74*(1 if x < SW/2 else -1), 256), (x, 276)],
                  fill=alpha(shade(c, 1.25), 255))
    fg = _layer(); d = ImageDraw.Draw(fg)
    _grass_fg(d, rng, (40, 110, 52, 255), n=340, hmax=145)
    for x, c in [(150, (160, 40, 50)), (SW-150, (50, 90, 170))]:
        d.rectangle([x-6, 760, x+6, SH], fill=(96, 74, 52, 255))
        d.polygon([(x, 762), (x+96*(1 if x < SW/2 else -1), 792), (x, 824)],
                  fill=alpha(c, 255))
    return bg, mid, fg

def stage_hogsmeade():
    rng = random.Random(55)
    bg = _sky((238, 164, 116), (250, 204, 158), (252, 232, 204)).convert("RGBA")
    _sun(bg, 300, 210, 66, col=(255, 214, 150))
    _clouds(bg, rng, 8, (255, 238, 224), 190, ymax=300)
    d = ImageDraw.Draw(bg)
    _mountains(d, rng, 800, (168, 150, 168), snow=(250, 244, 246), hmin=240, hmax=440)
    _castle(d, 1620, 806, 0.5, (150, 138, 150), (96, 76, 108), rng)
    houses = [(60, (198, 168, 146), (122, 76, 84)), (430, (184, 164, 182), (92, 78, 110)),
              (790, (206, 182, 152), (134, 88, 70)), (1150, (172, 184, 198), (84, 96, 124)),
              (1490, (196, 172, 150), (118, 80, 88))]
    for x, wall, roof in houses:
        _house(d, x, 872, 320, 330, wall, roof, rng, snow=True,
               sign=rng.choice([(150,35,45), (40,110,70), (220,180,60)]))
    for x in (400, 760, 1120, 1460):
        _tree(d, x, 884, 0.72, (70, 118, 84), rng, pine=True)
        d.ellipse([x-56, 700, x+56, 760], fill=(246, 250, 252))  # neve na copa
    _floor(d, rng, (238, 242, 248), path=(206, 196, 188), style="snow")
    # flocos de neve
    d = ImageDraw.Draw(bg)
    for _ in range(420):
        x, y = rng.randint(0, SW), rng.randint(0, SH-60)
        r = rng.choice((2, 2, 3, 4.4))
        d.ellipse([x-r, y-r, x+r, y+r], fill=(255, 255, 255, rng.randint(90, 220)))
    _fog(bg, rng, [846], 36, col=(255, 240, 226))
    _vignette(bg, 44)
    mid = _layer(); d = ImageDraw.Draw(mid)
    _house(d, -90, 972, 400, 430, (188, 158, 138), (110, 68, 78), rng, snow=True,
           sign=(150, 35, 45))
    _house(d, SW-310, 972, 400, 430, (176, 172, 192), (84, 88, 118), rng, snow=True,
           sign=(40, 110, 70))
    _lamp(mid, 430, 958, 330); _lamp(mid, SW-430, 958, 330)
    fg = _layer(); d = ImageDraw.Draw(fg)
    _grass_fg(d, rng, (214, 228, 242, 255), n=200, hmax=80)
    for x in (90, SW-90):  # bonecos de neve nos cantos
        d.ellipse([x-56, SH-96, x+56, SH+16], fill=(248, 251, 253, 255))
        d.ellipse([x-40, SH-168, x+40, SH-84], fill=(250, 252, 254, 255))
        d.ellipse([x-27, SH-222, x+27, SH-164], fill=(252, 253, 255, 255))
        d.polygon([(x, SH-196), (x+38*(1 if x < SW/2 else -1), SH-188), (x, SH-182)],
                  fill=(238, 128, 52, 255))
        d.ellipse([x-13, SH-206, x-6, SH-199], fill=(40, 38, 44, 255))
        d.ellipse([x+7, SH-206, x+14, SH-199], fill=(40, 38, 44, 255))
        d.rectangle([x-30, SH-168, x+30, SH-152],
                    fill=(150, 35, 45, 255) if x < SW/2 else (40, 110, 70, 255))
        d.rectangle([x-26, SH-248, x+26, SH-218], fill=(44, 42, 52, 255))
        d.rectangle([x-38, SH-224, x+38, SH-214], fill=(44, 42, 52, 255))
    return bg, mid, fg

def _serpent_pillar(d, x, top, base, w, col, eye=(255, 84, 70)):
    _column(d, x, top+120, base, w, col)
    cx = x+w/2
    # cabeça de serpente no topo
    d.ellipse([cx-w*0.62, top, cx+w*0.62, top+150], fill=shade(col, 0.94))
    d.polygon([(cx-w*0.4, top+118), (cx+w*0.4, top+118), (cx+w*0.2, top+196),
               (cx-w*0.2, top+196)], fill=shade(col, 0.86))
    for sgn in (-1, 1):
        ex = cx+sgn*w*0.3
        d.ellipse([ex-13, top+52, ex+13, top+84], fill=eye)
        d.ellipse([ex-3, top+56, ex+3, top+80], fill=(30, 10, 10))
        d.arc([ex-20, top+38, ex+20, top+78], 190, 340, fill=shade(col, 0.7), width=7)
        d.polygon([(cx+sgn*w*0.18, top+168), (cx+sgn*w*0.3, top+168),
                   (cx+sgn*w*0.24, top+208)], fill=(240, 238, 226))
    d.line([(cx, top+186), (cx, top+224)], (214, 70, 80), 6)
    d.line([(cx, top+224), (cx-16, top+244)], (214, 70, 80), 5)
    d.line([(cx, top+224), (cx+16, top+244)], (214, 70, 80), 5)
    # escamas no fuste
    for y in range(int(top+300), int(base)-40, 52):
        for i in range(3):
            sx = x+14+i*(w-28)/2
            d.arc([sx-20, y, sx+20, y+40], 15, 165, fill=shade(col, 0.78), width=4)

def stage_camara():
    rng = random.Random(66)
    bg = _sky((14, 36, 40), (24, 58, 58), (36, 82, 74)).convert("RGBA")
    d = ImageDraw.Draw(bg)
    # parede de pedra ao fundo
    for row in range(9):
        for col_i in range(9):
            x = col_i*230 + (115 if row % 2 else 0) - 60
            y = 60+row*96
            d.rectangle([x, y, x+222, y+88], fill=shade((52, 84, 80), rng.uniform(0.85, 1.1)))
            d.rectangle([x, y, x+222, y+88], outline=(30, 54, 52), width=4)
    # estátua gigante ao fundo (silhueta)
    cx = SW//2
    d.rectangle([cx-210, 838, cx+210, 896], fill=(34, 62, 60))  # pedestal
    d.polygon([(cx-176, 842), (cx-104, 330), (cx+104, 330), (cx+176, 842)],
              fill=(38, 68, 66))
    d.polygon([(cx-62, 842), (cx-32, 366), (cx+42, 366), (cx+84, 842)], fill=(46, 80, 76))
    for i in range(5):  # dobras da túnica da estátua
        d.line([(cx-110+i*54, 420), (cx-140+i*68, 838)], (30, 56, 54), 7)
    d.ellipse([cx-104, 92, cx+104, 348], fill=(42, 74, 72))       # cabeça
    d.polygon([(cx-104, 200), (cx-64, 470), (cx-8, 540), (cx+44, 452),
               (cx+104, 210), (cx+60, 300), (cx, 352), (cx-58, 302)],
              fill=(36, 64, 62))                                   # barba longa
    for i in range(6):
        d.line([(cx-72+i*28, 330), (cx-52+i*22, 500)], (28, 52, 50), 6)
    d.ellipse([cx-104, 92, cx+104, 250], fill=(48, 82, 80))       # cabelo
    for sgn in (-1, 1):
        d.ellipse([cx+sgn*46-15, 212, cx+sgn*46+15, 240], fill=(120, 220, 200))
        d.line([(cx+sgn*72, 198), (cx+sgn*24, 206)], (28, 52, 50), 11)  # sobrancelhas
        d.line([(cx+sgn*100, 430), (cx+sgn*198, 648)], (38, 68, 66), 54)
    d.line([(cx-34, 306), (cx+34, 306)], (26, 50, 48), 9)
    # pilares-serpente
    for x in (120, 520, 1300, 1700):
        _serpent_pillar(d, x, 130, 896, 104, (104, 132, 124))
    _floor(d, rng, (66, 98, 92), style="stone")
    d = ImageDraw.Draw(bg)
    # poça central com reflexo
    d.ellipse([560, FY+58, SW-560, SH-26], fill=(44, 128, 134))
    d.ellipse([640, FY+76, SW-640, SH-52], fill=(58, 152, 156))
    for _ in range(70):
        x, y = rng.randint(640, SW-760), rng.randint(FY+84, SH-60)
        d.line([(x, y), (x+rng.randint(26, 90), y)], (168, 236, 228), 3)
    for _ in range(12):
        _candle(bg, rng.choice([rng.randint(60, 420), rng.randint(SW-420, SW-60)]),
                rng.randint(760, 850), rng.uniform(0.9, 1.3))
    _fog(bg, rng, [820, 900], 44, col=(190, 232, 220))
    _vignette(bg, 84)
    mid = _layer(); d = ImageDraw.Draw(mid)
    _serpent_pillar(d, -34, 60, 1010, 150, (92, 120, 112))
    _serpent_pillar(d, SW-116, 60, 1010, 150, (92, 120, 112))
    _fog(mid, rng, [950], 36, col=(190, 232, 220))
    fg = _layer(); d = ImageDraw.Draw(fg)
    _grass_fg(d, rng, (26, 54, 52, 255), n=170, hmax=70)
    # serpentes de pedra rastejando nos cantos
    for x0, sgn in [(60, 1), (SW-60, -1)]:
        pts = [(x0+sgn*i*46, SH-26-math.sin(i*1.15)*34) for i in range(7)]
        d.line(pts, (34, 66, 62, 255), 40, joint="curve")
        d.line([(x, y-13) for x, y in pts], (52, 92, 86, 255), 13, joint="curve")
        hx, hy = pts[-1]
        d.ellipse([hx-34, hy-30, hx+34, hy+22], fill=(40, 76, 72, 255))
        d.ellipse([hx+sgn*8-8, hy-20, hx+sgn*8+8, hy-2], fill=(255, 84, 70, 255))
        d.line([(hx+sgn*30, hy+4), (hx+sgn*62, hy+10)], (214, 70, 80, 255), 6)
    return bg, mid, fg

def stage_ministerio():
    rng = random.Random(77)
    bg = _sky((26, 44, 66), (44, 70, 92), (74, 104, 120)).convert("RGBA")
    d = ImageDraw.Draw(bg)
    # parede de lareiras/janelas em grade
    for row in range(6):
        for col_i in range(10):
            x, y = 70+col_i*184, 84+row*128
            d.rectangle([x, y, x+138, y+104], fill=shade((58, 86, 100), rng.uniform(0.9, 1.12)))
            d.rectangle([x, y, x+138, y+104], outline=(36, 56, 68), width=5)
            if rng.random() < 0.72:
                d.rectangle([x+16, y+16, x+122, y+88],
                            fill=rng.choice([(255, 222, 150), (255, 205, 120),
                                             (240, 248, 255)]))
                d.line([(x+69, y+16), (x+69, y+88)], (90, 80, 70), 5)
                d.line([(x+16, y+52), (x+122, y+52)], (90, 80, 70), 5)
            else:
                d.rectangle([x+16, y+16, x+122, y+88], fill=(34, 52, 68))
    # emblema dourado central
    cx, cy = SW//2, 392
    glow = Image.new("RGBA", (SW, SH), (0, 0, 0, 0))
    ImageDraw.Draw(glow).ellipse([cx-230, cy-230, cx+230, cy+230],
                                 fill=(255, 220, 140, 80))
    bg.alpha_composite(glow.filter(ImageFilter.GaussianBlur(50)))
    d = ImageDraw.Draw(bg)
    d.ellipse([cx-138, cy-138, cx+138, cy+138], fill=(40, 62, 80))
    d.ellipse([cx-138, cy-138, cx+138, cy+138], outline=(226, 190, 100), width=13)
    d.ellipse([cx-112, cy-112, cx+112, cy+112], outline=(226, 190, 100), width=4)
    d.polygon([(cx, cy-84), (cx+58, cy+52), (cx-58, cy+52)], fill=(226, 190, 100))
    d.polygon([(cx, cy-84), (cx+58, cy+52), (cx, cy+52)], fill=(196, 158, 76))
    d.line([(cx, cy-84), (cx, cy+52)], (120, 92, 44), 6)
    d.ellipse([cx-13, cy-30, cx+13, cy-4], fill=(40, 62, 80))
    for sgn in (-1, 1):  # asas do emblema
        for i in range(4):
            d.polygon([(cx+sgn*128, cy-30+i*34), (cx+sgn*(238-i*26), cy-66+i*40),
                       (cx+sgn*128, cy+2+i*34)], fill=shade((226, 190, 100), 0.92-i*0.08))
    # fonte dos irmãos mágicos (silhuetas douradas)
    d.ellipse([cx-300, 806, cx+300, 896], fill=(52, 78, 94))
    d.ellipse([cx-300, 806, cx+300, 896], outline=(226, 190, 100), width=7)
    d.ellipse([cx-262, 822, cx+262, 884], fill=(86, 150, 178))
    for dx, h in [(-70, 240), (10, 300), (86, 210)]:
        d.ellipse([cx+dx-26, 812-h, cx+dx+26, 812-h+56], fill=(206, 172, 96))
        d.polygon([(cx+dx-40, 820), (cx+dx-22, 812-h+48), (cx+dx+22, 812-h+48),
                   (cx+dx+40, 820)], fill=(196, 160, 88))
        d.line([(cx+dx+30, 812-h+70), (cx+dx+74, 812-h+16)], (206, 172, 96), 15)
    for _ in range(60):  # jatos d'água
        x = cx+rng.randint(-240, 240)
        d.arc([x-70, 700+rng.randint(0, 60), x+70, 880], 200, 340,
              fill=(190, 228, 244, 150), width=4)
    _floor(d, rng, (52, 72, 86), style="marble")
    _fog(bg, rng, [860], 30, col=(220, 238, 248))
    _vignette(bg, 62)
    mid = _layer(); d = ImageDraw.Draw(mid)
    _column(d, 18, 90, 1000, 104, (74, 102, 118))
    _column(d, SW-122, 90, 1000, 104, (74, 102, 118))
    for x in (220, SW-220):  # lareiras verdes laterais
        d.rectangle([x-86, 560, x+86, 940], fill=(46, 68, 82, 255))
        d.rectangle([x-86, 560, x+86, 940], outline=(226, 190, 100, 255), width=6)
        d.pieslice([x-56, 640, x+56, 752], 180, 360, fill=(70, 220, 150, 255))
        d.rectangle([x-56, 696, x+56, 900], fill=(70, 220, 150, 255))
        d.pieslice([x-34, 672, x+34, 740], 180, 360, fill=(190, 255, 222, 255))
        d.rectangle([x-34, 706, x+34, 900], fill=(190, 255, 222, 255))
    fg = _layer(); d = ImageDraw.Draw(fg)
    _grass_fg(d, rng, (30, 48, 60, 255), n=130, hmax=56)
    for x in (150, SW-150):  # estátuas escuras nos cantos
        d.rectangle([x-58, 940, x+58, SH], fill=(36, 54, 68, 255))
        d.ellipse([x-34, 742, x+34, 816], fill=(44, 64, 80, 255))
        d.polygon([(x-52, 946), (x-30, 806), (x+30, 806), (x+52, 946)],
                  fill=(42, 62, 78, 255))
        d.line([(x+34, 830), (x+88*(1 if x < SW/2 else -1), 762)],
               (44, 64, 80, 255), 24)
    return bg, mid, fg

def stage_lago():
    rng = random.Random(88)
    bg = _sky((14, 24, 66), (34, 54, 110), (70, 96, 140)).convert("RGBA")
    d = ImageDraw.Draw(bg)
    _stars(d, rng, 380, ymax=560)
    _moon(bg, 1500, 168, 72)
    d = ImageDraw.Draw(bg)
    _mountains(d, rng, 700, (38, 56, 96), snow=(220, 232, 248), hmin=220, hmax=420)
    _castle(d, 420, 788, 0.78, (86, 92, 122), (48, 50, 86), rng, flag=(150, 35, 45))
    for x in range(900, SW+60, 150):
        _tree(d, x+rng.randint(-26, 26), 812, rng.uniform(0.85, 1.2),
              (30, 72, 66), rng, pine=rng.random() < 0.5, trunk=(40, 36, 38))
    # margem
    d.rectangle([0, 780, SW, FY], fill=(66, 84, 78))
    for _ in range(300):
        x, y = rng.randint(0, SW), rng.randint(784, FY)
        d.line([(x, y), (x+rng.randint(-4, 4), y-rng.randint(6, 18))],
               (96, 140, 104), 2)
    # água do lago = chão da arena
    _floor(d, rng, (36, 88, 132), style="water", top=FY)
    d = ImageDraw.Draw(bg)
    # reflexo da lua
    for i in range(46):
        y = FY+12+i*4.2
        w = 26+i*3.4+rng.randint(-16, 16)
        d.line([(1500-w/2+rng.randint(-24, 24), y), (1500+w/2+rng.randint(-24, 24), y)],
               (226, 240, 252, max(50, 215-i*4)), 4)
    # reflexo do castelo
    for i in range(30):
        y = FY+10+i*6
        d.line([(420-rng.randint(120, 240), y), (420+rng.randint(120, 240), y)],
               (255, 214, 140, max(36, 130-i*4)), 3)
    # barco com lampião
    bx, by = 1180, 838
    d.polygon([(bx-96, by), (bx+96, by), (bx+58, by+34), (bx-58, by+34)],
              fill=(74, 52, 40))
    d.line([(bx, by), (bx, by-104)], (60, 44, 34), 7)
    _lamp(bg, bx+34, by-6, 96)
    for _ in range(70):  # vaga-lumes sobre a água
        x, y = rng.randint(0, SW), rng.randint(700, 1020)
        d.ellipse([x-3, y-3, x+3, y+3], fill=(200, 244, 180, rng.randint(80, 220)))
    _fog(bg, rng, [796, 880], 50, col=(206, 226, 246))
    _vignette(bg, 72)
    mid = _layer(); d = ImageDraw.Draw(mid)
    _tree(d, 84, 962, 1.7, (28, 78, 64), rng)
    _tree(d, 1846, 968, 1.8, (26, 74, 62), rng, pine=True)
    _lamp(mid, 360, 952, 300); _lamp(mid, SW-360, 952, 300)
    _fog(mid, rng, [936], 38, col=(206, 226, 246))
    fg = _layer(); d = ImageDraw.Draw(fg)
    # juncos e pedras nas bordas
    for _ in range(300):
        x = rng.choice([rng.randint(-8, 400), rng.randint(SW-400, SW+8),
                        rng.randint(0, SW)])
        h = rng.randint(50, 170) * (1.2 if x < 300 or x > SW-300 else 0.5)
        lean = rng.randint(-20, 20)
        d.line([(x, SH+4), (x+lean, SH-h)], (24, 62, 58, 255), 6)
        if rng.random() < 0.3:
            d.ellipse([x+lean-7, SH-h-30, x+lean+7, SH-h+6], fill=(96, 66, 44, 255))
    _grass_fg(d, rng, (22, 54, 56, 255), n=120, hmax=60)
    return bg, mid, fg

STAGE_FN = {"patio": stage_patio, "salao": stage_salao, "floresta": stage_floresta,
            "quadribol": stage_quadribol, "hogsmeade": stage_hogsmeade,
            "camara": stage_camara, "ministerio": stage_ministerio, "lago": stage_lago}

def make_stages():
    os.makedirs(os.path.join(ROOT, "assets/stages"), exist_ok=True)
    for st in STAGES:
        bg, mid, fg = STAGE_FN[st]()
        bg.convert("RGB").save(os.path.join(ROOT, "assets/stages", st + ".png"),
                               optimize=True)
        mid.save(os.path.join(ROOT, "assets/stages", st + "_mid.png"), optimize=True)
        fg.save(os.path.join(ROOT, "assets/stages", st + "_fg.png"), optimize=True)

# ------------------------------------------------- áudio sintetizado
SR = 22050
def write_wav(name, samples):
    path = os.path.join(ROOT, "assets/audio", name)
    if os.path.exists(path):
        return  # preserva áudio já gerado (script continua completo do zero)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with wave.open(path, "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        frames = b"".join(struct.pack("<h", max(-32767, min(32767, int(s*32767))))
                           for s in samples)
        w.writeframes(frames)
def tone(freq, dur, vol=0.4, kind="sine", slide=0.0):
    n = int(SR*dur); out = []
    for i in range(n):
        t = i/SR; f = freq+slide*t; ph = 2*math.pi*f*t
        v = math.sin(ph)
        if kind == "tri": v = 2/math.pi*math.asin(v)
        elif kind == "saw": v = 2*((f*t) % 1)-1
        elif kind == "square": v = 1 if v >= 0 else -1
        env = min(1, i/(SR*0.01))*max(0, 1-i/n)**0.7
        out.append(v*vol*env)
    return out
def mix(*tracks):
    n = max(len(t) for t in tracks); out = [0.0]*n
    for tr in tracks:
        for i, v in enumerate(tr): out[i] += v
    peak = max(0.001, max(abs(v) for v in out))
    if peak > 0.92: out = [v*0.92/peak for v in out]
    return out
def place(base, seg, at):
    i0 = int(at*SR)
    if i0+len(seg) > len(base): base += [0.0]*(i0+len(seg)-len(base))
    for i, v in enumerate(seg): base[i0+i] += v
    return base
def music(name, chords, tempo, arp_vol=0.16, bass_vol=0.22):
    if os.path.exists(os.path.join(ROOT, "assets/audio", name)):
        return
    beat = 60/tempo; total = beat*4*len(chords)*2
    out = [0.0]*int(SR*total)
    for rep in range(2):
        for ci, chord in enumerate(chords):
            t0 = (rep*len(chords)+ci)*beat*4
            for f in chord: place(out, tone(f, beat*4, 0.10, "tri"), t0)
            place(out, tone(chord[0]/2, beat*4, bass_vol, "sine"), t0)
            notes = [chord[1]*2, chord[2]*2, chord[1]*2, chord[0]*4,
                     chord[2]*2, chord[1]*2, chord[2]*2, chord[0]*2]
            for i, f in enumerate(notes):
                place(out, tone(f, beat*0.55, arp_vol, "sine"), t0+i*beat*0.5)
    fade = int(SR*0.4)
    for i in range(fade):
        out[i] *= i/fade; out[-1-i] *= i/fade
    write_wav(name, out)

def make_audio():
    # Lá menor mágico / batalha mais tensa
    music("musica_menu.wav", [[220,261.6,329.6],[174.6,220,261.6],
                              [196,246.9,293.7],[164.8,220,261.6]], 92)
    music("musica_batalha.wav", [[146.8,220,293.7],[138.6,207.7,277.2],
                                 [164.8,246.9,329.6],[130.8,196,261.6]], 132, 0.20, 0.30)
    write_wav("feitico.wav", mix(tone(900,0.28,0.35,"sine",-1400),
                                 tone(1500,0.2,0.15,"tri",-2200)))
    write_wav("feitico_pesado.wav", mix(tone(300,0.45,0.45,"saw",-350),
                                        tone(90,0.45,0.4,"sine",-60)))
    write_wav("impacto.wav", mix(tone(140,0.22,0.55,"sine",-220),
              [random.uniform(-0.25,0.25)*(1-i/(SR*0.18)) for i in range(int(SR*0.18))]))
    write_wav("defesa.wav", tone(520,0.3,0.3,"tri",500))
    write_wav("dash.wav", [random.uniform(-0.3,0.3)*math.sin(math.pi*i/(SR*0.22))
                           for i in range(int(SR*0.22))])
    write_wav("carregar.wav", tone(220,0.8,0.25,"sine",660))
    write_wav("ultimate.wav", mix(tone(110,1.1,0.5,"saw",440),
                                  tone(880,0.9,0.25,"tri",880),
                                  tone(55,1.1,0.45,"sine",40)))
    write_wav("ko.wav", mix(tone(392,0.5,0.35,"tri"),
                            place([0.0]*int(SR*0.9), tone(311,0.5,0.35,"tri"), 0.28),
                            place([0.0]*int(SR*1.3), tone(233,0.7,0.4,"tri"), 0.56)))
    write_wav("moeda.wav", mix(tone(1320,0.12,0.3),
                               place([0.0]*int(SR*0.3), tone(1760,0.22,0.3), 0.09)))
    write_wav("clique.wav", tone(700,0.07,0.25,"tri"))
    write_wav("pulo.wav", tone(350,0.18,0.25,"sine",500))
    write_wav("grito.wav", tone(620,0.22,0.3,"saw",-500))
    write_wav("cura.wav", mix(tone(659,0.5,0.25), tone(988,0.5,0.18)))
    write_wav("vitoria.wav", mix(*[place([0.0]*int(SR*1.6), tone(f,0.55,0.3,"tri"),
                                         i*0.16)
                                   for i, f in enumerate([523,659,784,1047])]))

if __name__ == "__main__":
    make_sprites_and_portraits()
    make_stages()
    make_audio()
    print("assets gerados:", len(CHARS), "personagens (19 poses),",
          len(STAGES), "cenários x3 camadas")
