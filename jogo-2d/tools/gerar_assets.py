#!/usr/bin/env python3
"""Gera sprites, retratos, cenários e áudios 100% originais do Sumarius 2D.
Arte pixel-art desenhada por código (nenhum asset oficial)."""
import math, os, random, struct, wave
from PIL import Image, ImageDraw, ImageFilter

ROOT = os.path.join(os.path.dirname(__file__), "..")
random.seed(42)

# id, pele, cabelo, estilo_cabelo, roupa, detalhe, acessório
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

def shade(c, f):
    return tuple(max(0, min(255, int(v*f))) for v in c)

def draw_char(d, cid, pose, ox=0, oy=0, s=1.0):
    skin, hair, style, robe, accent, acc = CHARS[cid]
    def R(x,y,w,h,c): d.rectangle([ox+x*s, oy+y*s, ox+(x+w)*s-1, oy+(y+h)*s-1], fill=c)
    def E(x,y,w,h,c): d.ellipse([ox+x*s, oy+y*s, ox+(x+w)*s-1, oy+(y+h)*s-1], fill=c)
    def P(pts,c): d.polygon([(ox+x*s, oy+y*s) for x,y in pts], fill=c)
    def L(x1,y1,x2,y2,c,w=3): d.line([ox+x1*s,oy+y1*s,ox+x2*s,oy+y2*s], fill=c, width=max(1,int(w*s)))
    bob = {"idle":0,"walk1":-2,"walk2":0,"jump":-4,"attack":1,"cast":-1,"hurt":2,"ko":10}[pose]
    lean = {"attack":4,"cast":2,"hurt":-5}.get(pose,0)
    cx = 48+lean; top = 8+bob
    # capa
    P([(cx-16,top+34),(cx+14,top+34),(cx+20,top+96),(cx-22,top+96)], shade(robe,0.65))
    # pernas/botas
    if pose=="walk1": legs=[(cx-13,top+78,cx-20,top+112),(cx+4,top+78,cx+14,top+108)]
    elif pose=="walk2": legs=[(cx-13,top+78,cx-6,top+112),(cx+4,top+78,cx+2,top+104)]
    elif pose=="jump": legs=[(cx-13,top+76,cx-18,top+102),(cx+4,top+76,cx+16,top+98)]
    elif pose=="ko": legs=[(cx-13,top+80,cx-24,top+104),(cx+4,top+80,cx+20,top+106)]
    else: legs=[(cx-13,top+78,cx-15,top+112),(cx+4,top+78,cx+8,top+112)]
    for x1,y1,x2,y2 in legs:
        L(x1,y1,x2,y2,shade(robe,0.8),9); R(x2-6,y2-4,15,7,(35,28,25))
    # tronco/túnica
    P([(cx-17,top+32),(cx+17,top+32),(cx+13,top+84),(cx-13,top+84)], robe)
    P([(cx-17,top+32),(cx,top+32),(cx-3,top+84),(cx-13,top+84)], shade(robe,1.18))
    R(cx-14,top+58,28,6,shade(accent,0.8)); R(cx-4,top+57,8,8,(225,190,90))  # cinto
    P([(cx-8,top+32),(cx+8,top+32),(cx,top+48)], accent)  # gola/cachecol
    R(cx-2,top+48,4,12,shade(accent,0.75))
    # braço esquerdo
    if pose in ("attack","cast"): L(cx-15,top+38,cx-26,top+58,robe,9); E(cx-31,top+54,10,10,skin)
    elif pose=="hurt": L(cx-15,top+38,cx-28,top+28,robe,9); E(cx-33,top+23,10,10,skin)
    else: L(cx-15,top+38,cx-22,top+66,robe,9); E(cx-27,top+63,10,10,skin)
    # braço direito + varinha
    if pose=="attack": hx,hy=cx+34,top+30
    elif pose=="cast": hx,hy=cx+30,top+14
    elif pose=="hurt": hx,hy=cx+24,top+58
    else: hx,hy=cx+24,top+64
    L(cx+15,top+38,hx,hy,robe,9); E(hx-5,hy-5,11,11,skin)
    L(hx,hy,hx+20,hy-16,(95,60,35),4); E(hx+18,hy-20,7,7,(255,240,170))
    if pose in ("attack","cast"):
        for i in range(6):
            a=i*1.05; E(hx+20+math.cos(a)*9-2,hy-17+math.sin(a)*9-2,4,4,(255,225,130))
    # cabeça
    E(cx-15,top,30,34,skin)
    E(cx-15,top+18,7,10,shade(skin,0.92)); E(cx+9,top+18,7,10,shade(skin,0.92))  # orelhas
    if style=="ears":
        P([(cx-14,top+8),(cx-34,top-4),(cx-16,top+20)],skin); P([(cx+14,top+8),(cx+34,top-4),(cx+16,top+20)],skin)
    # cabelo
    if style in ("messy","short","slick","wild","bushy"):
        E(cx-17,top-4,34,20,hair)
        for i in range(7):
            x=cx-16+i*5; P([(x,top+4),(x+4,top-8-(i%3)*3),(x+8,top+5)],hair)
        if style=="bushy": E(cx-21,top+2,12,30,hair); E(cx+10,top+2,12,30,hair)
        if style=="wild":
            for i in range(8):
                x=cx-18+i*5; P([(x,top+8),(x-4,top+30+(i%2)*8),(x+6,top+10)],hair)
    elif style in ("long","beard","beard2","beard3"):
        E(cx-17,top-4,34,20,hair); R(cx-19,top+6,9,38,hair); R(cx+11,top+6,9,38,hair)
    elif style=="bun":
        E(cx-16,top-4,32,17,hair); E(cx-8,top-14,16,14,hair)
    # barba
    if style in ("beard","beard2"):
        P([(cx-13,top+20),(cx+13,top+20),(cx+7,top+62),(cx,top+70),(cx-7,top+62)],hair)
    elif style=="beard3":
        P([(cx-12,top+21),(cx+12,top+21),(cx+5,top+46),(cx-5,top+46)],hair)
    # rosto
    if pose=="ko":
        L(cx-9,top+15,cx-3,top+21,(40,30,30),2); L(cx-3,top+15,cx-9,top+21,(40,30,30),2)
        L(cx+4,top+15,cx+10,top+21,(40,30,30),2); L(cx+10,top+15,cx+4,top+21,(40,30,30),2)
    else:
        E(cx-9,top+15,5,6,(35,60,45) if cid.startswith("harry") else (40,32,28))
        E(cx+5,top+15,5,6,(35,60,45) if cid.startswith("harry") else (40,32,28))
        E(cx-8,top+16,2,2,(255,255,255)); E(cx+6,top+16,2,2,(255,255,255))
    L(cx-10,top+12,cx-3,top+11,shade(hair,0.8),2); L(cx+4,top+11,cx+11,top+12,shade(hair,0.8),2)
    R(cx-1,top+20,3,5,shade(skin,0.88))
    if style not in ("beard","beard2","beard3"):
        if pose=="hurt": E(cx-4,top+27,9,6,(120,60,55))
        else: d.arc([ox+(cx-6)*s,oy+(top+23)*s,ox+(cx+6)*s,oy+(top+31)*s],15,165,fill=(140,80,70),width=max(1,int(2*s)))
    E(cx-14,top+23,6,4,(245,170,160)); E(cx+9,top+23,6,4,(245,170,160))
    # acessórios
    if acc in ("glasses","glasses2"):
        col=(40,35,35) if acc=="glasses" else (220,120,180)
        d.ellipse([ox+(cx-13)*s,oy+(top+12)*s,ox+(cx-1)*s,oy+(top+24)*s],outline=col,width=max(1,int(2*s)))
        d.ellipse([ox+(cx+2)*s,oy+(top+12)*s,ox+(cx+14)*s,oy+(top+24)*s],outline=col,width=max(1,int(2*s)))
        L(cx-1,top+17,cx+2,top+17,col,2)
        if cid.startswith("harry"): L(cx-3,top+2,cx,top+8,(190,90,80),2); L(cx,top+8,cx+3,top+2,(190,90,80),2)
    if acc in ("hat","hat2"):
        P([(cx-20,top+2),(cx+20,top+2),(cx+4,top-26),(cx-6,top-30)],shade(robe,0.9)); R(cx-21,top,42,5,accent)
    if acc=="bow": E(cx+8,top-12,10,8,(255,120,180)); E(cx+16,top-12,10,8,(255,120,180))
    if acc=="eye": E(cx+3,top+13,9,9,(120,190,230)); E(cx+6,top+16,3,3,(20,30,60))
    if acc=="scar": L(cx-10,top+10,cx-4,top+24,(200,140,130),2)
    if acc=="freckles":
        for x,y in [(-11,23),(-7,25),(7,25),(11,23)]: R(cx+x,top+y,2,2,(190,120,80))
    if acc=="snake": E(cx-4,top+24,9,3,(120,90,90))
    if acc=="book": R(cx-34,top+52,16,20,(120,50,60)); R(cx-32,top+54,12,16,(240,230,200))
    if acc=="plant": E(cx-32,top+48,16,12,(70,160,80)); R(cx-29,top+58,10,10,(160,100,60))
    if acc=="cane": L(cx-26,top+58,cx-26,top+108,(40,35,35),4); E(cx-30,top+50,9,9,(210,210,220))

POSES = ["idle","walk1","walk2","jump","attack","cast","hurt","ko"]
for cid in CHARS:
    sheet = Image.new("RGBA",(96*len(POSES),128),(0,0,0,0))
    d = ImageDraw.Draw(sheet)
    for i,pose in enumerate(POSES):
        draw_char(d,cid,pose,ox=i*96)
    sheet.save(os.path.join(ROOT,"assets/sprites",cid+".png"))
    # retrato
    port = Image.new("RGBA",(160,160),(0,0,0,0))
    pd = ImageDraw.Draw(port)
    robe = CHARS[cid][3]
    for y in range(160):
        f=y/160; pd.line([(0,y),(160,y)],fill=(int(30+50*f),int(25+35*f),int(70+60*f),255))
    pd.ellipse([-30,90,190,230],fill=shade(robe,0.8)+(255,))
    draw_char(pd,cid,"idle",ox=8,oy=6,s=1.5)
    port.save(os.path.join(ROOT,"assets/portraits",cid+".png"))

# ---------- cenários ----------
def grad(d,w,h,top,bottom):
    for y in range(h):
        f=y/h; d.line([(0,y),(w,y)],fill=tuple(int(top[i]+(bottom[i]-top[i])*f) for i in range(3)))
def castle(d,x,y,s,col,roof):
    d.rectangle([x,y,x+220*s,y+180*s],fill=col)
    for i,tx in enumerate([0,80,160]):
        th=[240,300,220][i]*s
        d.rectangle([x+tx*s,y+180*s-th,x+(tx+55)*s,y+180*s],fill=shade(col,0.92))
        d.polygon([(x+(tx-8)*s,y+180*s-th),(x+(tx+63)*s,y+180*s-th),(x+(tx+27)*s,y+180*s-th-80*s)],fill=roof)
        for wy in range(3):
            d.rectangle([x+(tx+18)*s,y+180*s-th+(30+wy*55)*s,x+(tx+37)*s,y+180*s-th+(58+wy*55)*s],fill=(255,215,130))
    for wx in range(5):
        d.rectangle([x+(25+wx*40)*s,y+70*s,x+(48+wx*40)*s,y+110*s],fill=(255,215,130))
def tree(d,x,y,s,leaf,trunk=(80,55,35)):
    d.rectangle([x-6*s,y-70*s,x+6*s,y],fill=trunk)
    for dx,dy,r in [(0,-110,55),(-38,-80,40),(38,-80,40),(0,-70,45)]:
        d.ellipse([x+(dx-r)*s,y+(dy-r)*s,x+(dx+r)*s,y+(dy+r)*s],fill=leaf)
def ground(d,w,y,col,path):
    d.rectangle([0,y,w,720],fill=col)
    d.polygon([(w*0.32,720),(w*0.44,y),(w*0.58,y),(w*0.72,720)],fill=path)
    for _ in range(260):
        x,y2=random.randint(0,w),random.randint(y,715)
        d.line([(x,y2),(x+random.randint(-3,3),y2-random.randint(4,11))],fill=shade(col,1.25),width=2)

STAGES = ["patio","salao","floresta","quadribol","hogsmeade","camara","ministerio","lago"]
for st in STAGES:
    img=Image.new("RGB",(1280,720)); d=ImageDraw.Draw(img)
    if st=="patio":
        grad(d,1280,720,(70,110,190),(210,190,160)); d.ellipse([1080,50,1180,150],fill=(255,240,190))
        castle(d,430,300,1.15,(150,145,155),(70,70,110)); castle(d,60,360,0.7,(140,135,145),(80,60,90))
        for x in range(60,1280,150): tree(d,x,560,0.9,(55,120,65))
        ground(d,1280,545,(80,140,75),(175,160,135))
    elif st=="salao":
        grad(d,1280,720,(45,35,60),(95,70,80))
        for x in range(90,1280,210):
            d.rectangle([x,60,x+120,430],fill=(35,45,95)); d.polygon([(x,60),(x+120,60),(x+60,10)],fill=(35,45,95))
            d.rectangle([x+8,68,x+112,422],outline=(150,120,80),width=6)
            for wy in range(4): d.line([(x,150+wy*75),(x+120,150+wy*75)],fill=(150,120,80),width=4)
        for _ in range(90):
            x,y=random.randint(20,1260),random.randint(30,300)
            d.rectangle([x,y,x+5,y+16],fill=(245,235,210)); d.ellipse([x-3,y-13,x+8,y-2],fill=(255,200,90))
        d.rectangle([0,540,1280,720],fill=(110,80,55))
        for x in range(0,1280,90): d.line([(x,720),(x+180,540)],fill=(85,60,40),width=4)
        for x in (180,640,1100):
            d.rectangle([x-190,500,x+190,545],fill=(130,90,55))
            for i in range(8): d.ellipse([x-170+i*45,488,x-140+i*45,508],fill=(230,225,215))
    elif st=="floresta":
        grad(d,1280,720,(25,40,55),(45,70,55)); d.ellipse([1050,45,1140,135],fill=(235,240,245))
        for x in range(-40,1320,95): tree(d,x,560,random.uniform(1.2,1.9),(25,70,45),(45,35,30))
        for x in range(30,1280,170): tree(d,x,600,1.0,(35,95,55))
        ground(d,1280,555,(40,85,50),(95,80,60))
        for _ in range(50):
            x,y=random.randint(0,1280),random.randint(560,700)
            d.ellipse([x,y,x+10,y+7],fill=(150,230,255))
    elif st=="quadribol":
        grad(d,1280,720,(80,140,220),(200,225,245))
        for x in range(0,1280,220): d.ellipse([x,60+(x%3)*25,x+230,130+(x%3)*25],fill=(250,252,255))
        for x,c in [(140,(160,40,50)),(430,(220,180,60)),(720,(50,90,170)),(1010,(50,140,80))]:
            d.rectangle([x,300,x+26,560],fill=(120,90,60)); d.polygon([(x-55,300),(x+80,300),(x+13,190)],fill=c)
            d.rectangle([x-55,300,x+80,345],fill=shade(c,0.8))
        for x in (330,640,950):
            d.rectangle([x-6,250,x+6,560],fill=(200,200,210)); d.ellipse([x-42,165,x+42,255],outline=(230,200,90),width=10)
        ground(d,1280,555,(70,155,80),(90,170,95))
    elif st=="hogsmeade":
        grad(d,1280,720,(240,170,120),(250,220,190)); d.ellipse([90,60,190,160],fill=(255,225,160))
        for i,x in enumerate(range(40,1240,240)):
            col=[(190,160,140),(170,150,170),(200,175,150),(160,170,190),(185,160,145)][i%5]
            d.rectangle([x,330,x+190,560],fill=col)
            d.polygon([(x-18,335),(x+208,335),(x+95,235)],fill=(105,70,80))
            d.rectangle([x+70,450,x+120,560],fill=(90,60,40))
            for wx in (25,130): d.rectangle([x+wx,375,x+wx+38,425],fill=(255,220,140))
            d.rectangle([x+55,300,x+135,330],fill=(90,60,45))
        ground(d,1280,555,(165,150,130),(190,175,155))
    elif st=="camara":
        grad(d,1280,720,(20,45,45),(35,70,65))
        for x in range(70,1280,215):
            d.rectangle([x,120,x+70,580],fill=(95,115,110))
            d.ellipse([x-8,55,x+78,150],fill=(80,105,95))
            d.ellipse([x+18,88,x+34,104],fill=(255,80,70)); d.ellipse([x+42,88,x+58,104],fill=(255,80,70))
            for y in range(170,560,55): d.line([(x,y),(x+70,y)],fill=(70,90,85),width=4)
        d.rectangle([0,565,1280,720],fill=(60,85,80))
        d.ellipse([430,600,850,700],fill=(40,110,115))
        for _ in range(40): d.ellipse([random.randint(450,820),random.randint(610,680)]*2,fill=(160,230,225))
    elif st=="ministerio":
        grad(d,1280,720,(35,55,75),(70,95,110))
        for x in range(40,1280,170):
            d.rectangle([x,90,x+80,570],fill=(60,85,95))
            for y in range(120,560,62):
                d.rectangle([x+14,y,x+66,y+38],fill=(255,225,150) if (x+y)%3 else (45,70,85))
        d.rectangle([0,560,1280,720],fill=(45,60,70))
        for x in range(0,1280,110): d.line([(x,720),(x+220,560)],fill=(70,95,105),width=5)
        d.ellipse([565,180,715,330],outline=(220,190,90),width=12)
        d.polygon([(640,215),(675,300),(605,300)],fill=(220,190,90))
    else:  # lago
        grad(d,1280,720,(18,28,70),(55,75,125))
        for _ in range(240):
            x,y=random.randint(0,1280),random.randint(0,380); d.ellipse([x,y,x+3,y+3],fill=(255,255,240))
        d.ellipse([1020,45,1130,155],fill=(240,244,250)); d.ellipse([1050,35,1145,140],fill=(30,42,88))
        castle(d,80,300,0.85,(70,75,100),(40,40,70))
        for x in range(760,1320,110): tree(d,x,520,1.15,(25,60,55),(40,35,35))
        d.rectangle([0,520,1280,720],fill=(30,75,115))
        for _ in range(90):
            x,y=random.randint(0,1240),random.randint(535,705)
            d.line([(x,y),(x+random.randint(25,80),y)],fill=(150,200,235),width=3)
        d.rectangle([0,505,1280,535],fill=(120,115,95))
    img = img.filter(ImageFilter.GaussianBlur(0.6))
    img.save(os.path.join(ROOT,"assets/stages",st+".png"))

# ---------- áudio sintetizado ----------
SR=22050
def write_wav(name, samples):
    path=os.path.join(ROOT,"assets/audio",name)
    with wave.open(path,"wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        frames=b"".join(struct.pack("<h",max(-32767,min(32767,int(s*32767)))) for s in samples)
        w.writeframes(frames)
def tone(freq,dur,vol=0.4,kind="sine",slide=0.0):
    n=int(SR*dur); out=[]
    for i in range(n):
        t=i/SR; f=freq+slide*t; ph=2*math.pi*f*t
        v=math.sin(ph)
        if kind=="tri": v=2/math.pi*math.asin(v)
        elif kind=="saw": v=2*((f*t)%1)-1
        elif kind=="square": v=1 if v>=0 else -1
        env=min(1,i/(SR*0.01))*max(0,1-i/n)**0.7
        out.append(v*vol*env)
    return out
def mix(*tracks):
    n=max(len(t) for t in tracks); out=[0.0]*n
    for tr in tracks:
        for i,v in enumerate(tr): out[i]+=v
    peak=max(0.001,max(abs(v) for v in out))
    if peak>0.92: out=[v*0.92/peak for v in out]
    return out
def place(base,seg,at):
    i0=int(at*SR)
    if i0+len(seg)>len(base): base+= [0.0]*(i0+len(seg)-len(base))
    for i,v in enumerate(seg): base[i0+i]+=v
    return base
def music(name,chords,tempo,arp_vol=0.16,bass_vol=0.22):
    beat=60/tempo; total=beat*4*len(chords)*2
    out=[0.0]*int(SR*total)
    for rep in range(2):
        for ci,chord in enumerate(chords):
            t0=(rep*len(chords)+ci)*beat*4
            for f in chord: place(out,tone(f,beat*4,0.10,"tri"),t0)
            place(out,tone(chord[0]/2,beat*4,bass_vol,"sine"),t0)
            notes=[chord[1]*2,chord[2]*2,chord[1]*2,chord[0]*4,chord[2]*2,chord[1]*2,chord[2]*2,chord[0]*2]
            for i,f in enumerate(notes): place(out,tone(f,beat*0.55,arp_vol,"sine"),t0+i*beat*0.5)
    # fade loop
    fade=int(SR*0.4)
    for i in range(fade):
        out[i]*=i/fade; out[-1-i]*=i/fade
    write_wav(name,out)
# Lá menor mágico / batalha mais tensa
music("musica_menu.wav",[[220,261.6,329.6],[174.6,220,261.6],[196,246.9,293.7],[164.8,220,261.6]],92)
music("musica_batalha.wav",[[146.8,220,293.7],[138.6,207.7,277.2],[164.8,246.9,329.6],[130.8,196,261.6]],132,0.20,0.30)
write_wav("feitico.wav",mix(tone(900,0.28,0.35,"sine",-1400),tone(1500,0.2,0.15,"tri",-2200)))
write_wav("feitico_pesado.wav",mix(tone(300,0.45,0.45,"saw",-350),tone(90,0.45,0.4,"sine",-60)))
write_wav("impacto.wav",mix(tone(140,0.22,0.55,"sine",-220),[random.uniform(-0.25,0.25)*(1-i/(SR*0.18)) for i in range(int(SR*0.18))]))
write_wav("defesa.wav",tone(520,0.3,0.3,"tri",500))
write_wav("dash.wav",[random.uniform(-0.3,0.3)*math.sin(math.pi*i/(SR*0.22)) for i in range(int(SR*0.22))])
write_wav("carregar.wav",tone(220,0.8,0.25,"sine",660))
write_wav("ultimate.wav",mix(tone(110,1.1,0.5,"saw",440),tone(880,0.9,0.25,"tri",880),tone(55,1.1,0.45,"sine",40)))
write_wav("ko.wav",mix(tone(392,0.5,0.35,"tri"),place([0.0]*int(SR*0.9),tone(311,0.5,0.35,"tri"),0.28),place([0.0]*int(SR*1.3),tone(233,0.7,0.4,"tri"),0.56)))
write_wav("moeda.wav",mix(tone(1320,0.12,0.3),place([0.0]*int(SR*0.3),tone(1760,0.22,0.3),0.09)))
write_wav("clique.wav",tone(700,0.07,0.25,"tri"))
write_wav("pulo.wav",tone(350,0.18,0.25,"sine",500))
write_wav("grito.wav",tone(620,0.22,0.3,"saw",-500))
write_wav("cura.wav",mix(tone(659,0.5,0.25),tone(988,0.5,0.18)))
write_wav("vitoria.wav",mix(*[place([0.0]*int(SR*1.6),tone(f,0.55,0.3,"tri"),i*0.16) for i,f in enumerate([523,659,784,1047])]))
print("assets gerados:", len(CHARS), "personagens,", len(STAGES), "cenários")
