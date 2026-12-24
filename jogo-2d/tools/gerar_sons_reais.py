#!/usr/bin/env python3
"""Sons reais do Sumarius 2D v3.3 — SFX/musica por sintese fisica original
(numpy) e vozes pt-BR inteligiveis com Piper TTS (vozes CC0 faber/cadu).

Uso:
  pip install piper-tts numpy   (ffmpeg nao e necessario)
  # baixe as vozes (CC0) de huggingface.co/rhasspy/piper-voices:
  #   pt/pt_BR/faber/medium/pt_BR-faber-medium.onnx(.json)
  #   pt/pt_BR/cadu/medium/pt_BR-cadu-medium.onnx(.json)
  PIPER_VOICES_DIR=/tmp/piper python3 tools/gerar_sons_reais.py [--so-sfx|--so-vozes|--so-musica]

Sem material protegido: nenhum som/voz de filme ou jogo; tudo sintetizado
ou gerado por TTS de voz CC0. Ver tools/SONS_LICENCAS.md.
"""
import io, os, re, sys, wave
import numpy as np

SR = 44100
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
AUDIO = os.path.join(ROOT, "assets", "audio")
VOZES = os.path.join(ROOT, "assets", "vozes")
rng = np.random.default_rng(20261224)

# ---------------------------------------------------------------- DSP base
def t(dur): return np.arange(int(dur * SR)) / SR
def noise(dur): return rng.standard_normal(int(dur * SR))
def sine(freq, dur, phase=0.0):
    tt = t(dur)
    f = np.full_like(tt, float(freq)) if np.isscalar(freq) else freq(tt)
    return np.sin(2 * np.pi * np.cumsum(f) / SR + phase)
def env_exp(dur, tau, attack=0.003):
    tt = t(dur); e = np.exp(-tt / tau)
    a = int(attack * SR)
    if a > 1: e[:a] *= np.linspace(0, 1, a)
    return e
def env_adsr(dur, attack=0.01, decay=0.1, sustain=0.7, release=0.15):
    n = int(dur * SR); e = np.ones(n) * sustain
    a = min(int(attack*SR), n//3); d = min(int(decay*SR), n//3); r = min(int(release*SR), n//3)
    if a: e[:a] = np.linspace(0, 1, a)
    if d: e[a:a+d] = np.linspace(1, sustain, d)
    if r: e[-r:] *= np.linspace(1, 0, r)
    return e
def lp(x, cutoff):  # one-pole passa-baixa (cutoff pode ser funcao do tempo)
    from scipy.signal import lfilter
    if np.isscalar(cutoff):
        a = 1 - np.exp(-2 * np.pi * min(max(cutoff, 20), 18000) / SR)
        return lfilter([a], [1, -(1 - a)], x)
    y = np.empty_like(x); B = 4096; zi = np.zeros(1)
    for i in range(0, len(x), B):
        c = float(cutoff(np.array([(i + B / 2) / SR]))[0])
        a = 1 - np.exp(-2 * np.pi * min(max(c, 20), 18000) / SR)
        seg, zi = lfilter([a], [1, -(1 - a)], x[i:i+B], zi=zi)
        y[i:i+B] = seg
    return y
def hp(x, cutoff): return x - lp(x, cutoff)
def bp_fft(x, lo, hi, order=2):
    X = np.fft.rfft(x); f = np.fft.rfftfreq(len(x), 1 / SR)
    g = (1 / (1 + (lo / np.maximum(f, 1))**order)) * (1 / (1 + (f / hi)**order))
    return np.fft.irfft(X * g, len(x))
def shelf(x, freq, gain_db, high=True):
    X = np.fft.rfft(x); f = np.fft.rfftfreq(len(x), 1 / SR)
    w = 1 / (1 + np.exp(-(np.log2(np.maximum(f, 1) / freq)) * 3))
    if not high: w = 1 - w
    return np.fft.irfft(X * (1 + w * (10**(gain_db/20) - 1)), len(x))
def softclip(x, drive=1.6): return np.tanh(x * drive) / np.tanh(drive)
def mix(*layers):  # (sinal, ganho, atraso_s)
    n = max(len(s) + int(d * SR) for s, g, d in layers)
    y = np.zeros(n)
    for s, g, d in layers:
        i = int(d * SR); y[i:i+len(s)] += s * g
    return y
def ir_sala(dur=0.9, decay=4.5, bright=0.5):
    n = int(dur * SR); x = rng.standard_normal(n) * np.exp(-np.arange(n)/SR*decay)
    return lp(x, 2500 + 6000 * bright) / (np.sqrt(n) * 0.14)
IR = ir_sala()
def reverb(x, amount=0.25, ir=None):
    ir = IR if ir is None else ir
    wet = np.convolve(x, ir)[:len(x)]
    return x + wet * amount
def normalize(x, peak=0.89):
    m = np.max(np.abs(x)) or 1.0
    return x * (peak / m)
def fade_edges(x, ms=4):
    n = int(ms / 1000 * SR)
    if len(x) > 2 * n:
        x[:n] *= np.linspace(0, 1, n); x[-n:] *= np.linspace(1, 0, n)
    return x
def save(path, x, peak=0.89):
    x = fade_edges(normalize(np.asarray(x, dtype=np.float64), peak))
    pcm = (np.clip(x, -1, 1) * 32767).astype(np.int16)
    with wave.open(path, "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes(pcm.tobytes())
    return len(x) / SR

# ------------------------------------------------------- instrumentos
def sino(freq, dur, parciais=((1,1),(2.02,.6),(2.74,.4),(3.76,.25),(5.4,.12)), tau=0.6):
    y = np.zeros(int(dur*SR))
    for r, g in parciais:
        y += g * sine(freq*r, dur) * env_exp(dur, tau/(r**0.7), 0.001)
    y += 0.22 * np.pad(hp(noise(0.03), 4000), (0, len(y) - int(0.03 * SR)))
    return y
def piano(freq, dur, vel=1.0):
    y = np.zeros(int(dur*SR))
    for k in range(1, 9):
        g = vel / k**1.6
        y += g * sine(freq*k*np.sqrt(1+0.0004*k*k), dur) * env_exp(dur, 1.4/k**0.8, 0.002)
    y += 0.12 * vel * np.pad(hp(noise(0.02), 2500), (0, len(y)-int(0.02*SR)))
    return lp(y, 5200)
def corda(freq, dur, vel=1.0, vibrato=0.004):
    tt = t(dur); vib = 1 + vibrato*np.sin(2*np.pi*5.2*tt)*np.minimum(1, tt*2)
    y = np.zeros(len(tt))
    for det in (-0.0018, 0.0, 0.0018):           # naipe: 3 vozes desafinadas
        ph = rng.uniform(0, 6.28)
        for k in range(1, 11):
            y += (vel/k**1.35) * np.sin(2*np.pi*freq*(1+det)*k*np.cumsum(vib)/SR + ph)
    return lp(y * env_adsr(dur, 0.28, 0.3, 0.82, 0.35), 3400)
def coro(freq, dur, vel=1.0, vogal="a"):
    form = {"a": (730, 1090, 2440), "o": (570, 840, 2410), "u": (440, 1020, 2240)}[vogal]
    tt = t(dur); vib = 1 + 0.005*np.sin(2*np.pi*4.6*tt)*np.minimum(1, tt*1.5)
    y = np.zeros(len(tt))
    for det in (-0.0025, 0.0, 0.0025):
        for k in range(1, 26):
            fk = freq * k
            g = sum(np.exp(-((np.log2(fk/f0))**2)/0.16) for f0 in form) + 0.06
            y += vel * g / k * np.sin(2*np.pi*freq*(1+det)*k*np.cumsum(vib)/SR + rng.uniform(0,6.28))
    return lp(y * env_adsr(dur, 0.4, 0.3, 0.85, 0.45), 4200)
def metal(freq, dur, vel=1.0):  # sopro metalico (fanfarra)
    tt = t(dur); y = np.zeros(len(tt))
    for k in range(1, 13):
        y += (vel/k**0.9) * np.sin(2*np.pi*freq*k*tt + 0.4*np.sin(2*np.pi*freq*tt)*k)
    return lp(softclip(y, 1.25) * env_adsr(dur, 0.045, 0.12, 0.8, 0.14), 4600)
def tambor_grave(dur=0.7, freq=68, vel=1.0):
    f = lambda tt: freq * (1 + 0.9*np.exp(-tt*28))
    y = sine(f, dur) * env_exp(dur, 0.16, 0.002)
    y += 0.5 * lp(noise(dur), 900) * env_exp(dur, 0.07, 0.001)
    return softclip(y * vel, 1.5)
def prato(dur=1.2, vel=0.5):
    y = hp(noise(dur), 5200) * env_exp(dur, 0.5, 0.004)
    return y * vel

# ---------------------------------------------------------------- SFX
def whoosh(dur, f0=500, f1=2600, q_lo=0.6):
    tt = t(dur); fc = f0 * (f1/f0) ** (tt/dur)
    x = noise(dur)
    # bandpass varrido por blocos FFT
    y = np.zeros_like(x); B = 2048
    for i in range(0, len(x)-B, B//2):
        seg = x[i:i+B] * np.hanning(B)
        X = np.fft.rfft(seg); fr = np.fft.rfftfreq(B, 1/SR)
        c = fc[min(i+B//2, len(fc)-1)]
        g = np.exp(-((np.log2(np.maximum(fr,1)/c))**2) / (2*q_lo**2))
        y[i:i+B] += np.fft.irfft(X*g, B) * np.hanning(B)
    return y * np.sin(np.pi*tt/dur)**1.4

def sfx_impacto():
    d = 0.34
    estalo = hp(noise(0.05), 1800) * env_exp(0.05, 0.008, 0.0005)
    corpo = sine(lambda tt: 150*np.exp(-tt*16)+52, d) * env_exp(d, 0.055, 0.001)
    carne = lp(noise(d), 700) * env_exp(d, 0.04, 0.001)
    return reverb(softclip(mix((estalo,1.0,0),(corpo,1.5,0),(carne,0.9,0)), 1.8), 0.12)
def sfx_feitico(pesado=False):
    d = 0.62 if pesado else 0.42
    base = whoosh(d, 700, 3400 if pesado else 4200)
    brilho = sine(lambda tt: (900 if pesado else 1300)*(1+tt*2.2), d) * env_adsr(d,0.02,0.1,0.5,0.2)*0.25
    estrelas = sum(sino(f, d, tau=0.16)*0.16 for f in (2637, 3520, 4699))
    sub = sine(lambda tt: 220*np.exp(-tt*6)+60, d)*env_exp(d,0.14)* (0.9 if pesado else 0.35)
    y = mix((base,1.1,0),(brilho,1,0.02),(estrelas,1,0.05),(sub,1,0))
    return reverb(softclip(y, 1.5 if pesado else 1.2), 0.3)
def sfx_explosao():
    d = 1.7
    sub = sine(lambda tt: 130*np.exp(-tt*5.5)+34, d) * env_exp(d, 0.34, 0.002)
    estrondo = lp(noise(d), lambda tt: 3800*np.exp(-tt*2.6)+160) * env_exp(d, 0.3, 0.001)
    detritos = hp(noise(d), 2600) * env_exp(d, 0.55, 0.01) * (0.4+0.6*np.abs(np.sin(2*np.pi*13*t(d))))
    y = mix((sub,1.7,0),(estrondo,1.5,0),(detritos,0.4,0.03))
    return reverb(softclip(y, 2.1), 0.35, ir_sala(1.6, 2.8, 0.35))
def sfx_dash():
    return reverb(whoosh(0.34, 900, 300, 0.75) * 1.4 + hp(noise(0.34),3000)*env_adsr(0.34,0.05,0.1,0.4,0.15)*0.25, 0.1)
def sfx_defesa():
    d = 0.5
    clang = sino(1180, d, ((1,1),(2.76,.7),(5.4,.45),(8.9,.25)), tau=0.13)
    clang2 = sino(740, d, ((1,1),(3.4,.5),(6.1,.3)), tau=0.1)
    golpe = sine(lambda tt: 200*np.exp(-tt*22)+70, d)*env_exp(d,0.05)
    rasp = bp_fft(noise(d), 2000, 7000)*env_exp(d,0.05,0.001)
    return reverb(mix((clang,0.9,0),(clang2,0.6,0),(golpe,1.1,0),(rasp,0.7,0)), 0.22)
def sfx_pulo():
    d = 0.3
    roupa = whoosh(d, 420, 1500, 0.8)
    impulso = lp(noise(0.08), 500)*env_exp(0.08,0.02,0.001)
    return mix((roupa,1.0,0),(impulso,0.7,0))
def sfx_ko():
    d = 2.2
    gigante = sine(lambda tt: 110*np.exp(-tt*4)+30, d)*env_exp(d,0.5,0.002)
    estrondo = lp(noise(d), lambda tt: 3000*np.exp(-tt*3)+140)*env_exp(d,0.4,0.001)
    sino_g = sino(196, d, tau=1.1)*0.9
    queda = whoosh(0.8, 1800, 240, 0.7)
    chao = tambor_grave(0.9, 55, 1.2)
    y = mix((gigante,1.6,0),(estrondo,1.3,0),(sino_g,1,0.02),(queda,0.8,0.05),(chao,1,0.55))
    return reverb(softclip(y,2.0), 0.4, ir_sala(2.0,2.4,0.3))
def sfx_moeda():
    d = 0.55
    a = sino(2093, d, ((1,1),(2.99,.5),(5.1,.22)), tau=0.14)
    b = sino(2637, d, ((1,1),(2.99,.5),(5.1,.22)), tau=0.18)
    return reverb(mix((a,0.8,0),(b,0.9,0.07)), 0.18)
def sfx_clique():
    d = 0.14
    click = hp(noise(d), 1500)*env_exp(d,0.008,0.0003)
    corpo = sine(2400, d)*env_exp(d,0.014,0.0003)*0.5
    return mix((click,1.2,0.006),(corpo,1,0.006))
def sfx_carregar(crescente=False):
    d = 1.5 if crescente else 1.0
    tt = t(d); f = 160*( (880/160)**(tt/d) ) if crescente else 220*(1+tt*1.6)
    y = np.zeros(len(tt))
    for k in range(1, 7):
        y += (0.55/k) * np.sin(2*np.pi*k*np.cumsum(f)/SR) * (0.5+0.5*np.sin(2*np.pi*(3+9*tt/d)*tt))
    ar = whoosh(d, 500, 3800, 0.9)*0.55
    pulso = sine(lambda x: 90+40*x/d, d)*env_adsr(d,0.1,0.2,0.6,0.2)*0.7
    return reverb((y*env_adsr(d,0.15,0.2,0.85,0.12)+ar+pulso), 0.3)
def sfx_circulo():
    d = 1.6
    notas = [1046.5, 1318.5, 1568, 2093, 2637]
    y = sum(sino(f, d, tau=0.5)*0.32 for f in notas)
    y = y * (0.75 + 0.25*np.sin(2*np.pi*0.9*t(d)))
    coro_y = coro(523.25, d, 0.5, "o") + coro(783.99, d, 0.35, "o")
    return reverb(y + coro_y*0.5, 0.55, ir_sala(1.8, 2.6, 0.7))
def sfx_cura():
    d = 1.1
    y = np.zeros(int(d*SR))
    for i, f in enumerate([659.3, 830.6, 987.8, 1318.5]):
        s = sino(f, d-i*0.13, tau=0.4)*0.5
        y[int(i*0.13*SR):int(i*0.13*SR)+len(s)] += s
    return reverb(y + coro(329.6, d, 0.35, "u")*0.6, 0.5)
def formante_grito(dur, f0_ini, f0_fim, vogais=((730,1090),(570,840))):
    tt = t(dur); f0 = np.linspace(f0_ini, f0_fim, len(tt))*(1+0.02*np.sin(2*np.pi*11*tt))
    src = np.zeros(len(tt)); ph = np.cumsum(f0)/SR
    for k in range(1, 40):
        src += np.sin(2*np.pi*k*ph)/k**0.85
    y = np.zeros(len(tt))
    for i, (f1, f2) in enumerate(vogais):
        seg = bp_fft(src, f1*0.72, f1*1.4)*1.0 + bp_fft(src, f2*0.75, f2*1.35)*0.7
        w = np.clip(1-np.abs(tt/dur - (i+0.5)/len(vogais))*len(vogais), 0, 1)
        y += seg*w
    y += hp(noise(dur), 3000)*0.06  # sopro
    return softclip(y*env_adsr(dur,0.03,0.08,0.85,0.12), 1.7)
def sfx_grito():
    return reverb(formante_grito(0.55, 210, 150), 0.18)
def sfx_sino_torneio():
    d = 3.2
    y = sino(392, d, ((0.5,0.8),(1,1),(1.19,0.65),(1.5,0.5),(2.0,0.55),(2.74,0.3),(3.36,0.2),(4.07,0.12)), tau=1.5)
    batida = lp(noise(0.06), 2500)*env_exp(0.06,0.012,0.0005)
    return reverb(mix((y,1.2,0),(batida,0.8,0)), 0.35, ir_sala(2.2,2.2,0.5))
def sfx_torcida():
    d = 3.4; tt = t(d)
    mult = bp_fft(noise(d), 350, 3200)
    mult *= (0.45 + 0.55*np.clip(np.sin(2*np.pi*0.35*tt-0.6),0,1)) * env_adsr(d,0.5,0.4,0.9,0.7)
    palmas = np.zeros(int(d*SR))
    for _ in range(260):
        i = rng.integers(0, len(palmas)-3000)
        p = bp_fft(noise(0.05), 1200, 4500)*env_exp(0.05,0.008,0.0005)
        palmas[i:i+len(p)] += p*rng.uniform(0.1,0.4)
    assobio = sine(lambda x: 2350+180*np.sin(2*np.pi*7*x), 0.7)*env_adsr(0.7,0.05,0.1,0.8,0.15)*0.12
    return reverb(mix((mult,1.5,0),(palmas,1.0,0),(assobio,1,1.1)), 0.3, ir_sala(1.6,2.8,0.6))
def sfx_ultimate():
    d = 1.9
    carga = sfx_carregar(True)[:int(0.7*SR)]*env_adsr(0.7,0.05,0.1,0.9,0.05)
    expl = sfx_explosao()
    feixe = sfx_feixe(1.0)
    sino_y = sino(1568, 1.2, tau=0.5)*0.4
    return mix((carga,0.9,0),(expl,1.15,0.62),(feixe,0.8,0.7),(sino_y,1,0.62))
def sfx_feixe(dur=0.95):
    tt = t(dur)
    zumb = np.zeros(len(tt))
    for k, g in [(1,1),(2,0.55),(3,0.4),(5,0.25),(8,0.14)]:
        zumb += g*np.sin(2*np.pi*118*k*tt + 2.2*np.sin(2*np.pi*23*tt)*k)
    crep = hp(noise(dur), 2800)*(0.3+0.7*np.abs(rng.standard_normal(len(tt)).cumsum()%1))
    ar = whoosh(dur, 2400, 900, 0.8)*0.5
    y = (zumb*0.5 + bp_fft(crep,2000,9000)*0.55 + ar) * env_adsr(dur,0.03,0.08,0.85,0.14)
    return reverb(softclip(y,1.6), 0.22)
def sfx_vitoria():
    # fanfarra original curta em Do maior
    notas = [(523.25,0,0.22),(659.25,0.16,0.22),(783.99,0.32,0.24),(1046.5,0.5,0.85),
             (783.99,0.5,0.85),(659.25,0.5,0.85),(523.25,0.5,0.85)]
    layers = [(metal(f, dur, 0.8), 1, ini) for f, ini, dur in notas]
    layers += [(tambor_grave(0.6, 72, 0.9),1,0.5),(prato(1.1,0.35),1,0.5),
               (sino(2093,1.0,tau=0.4)*0.3,1,0.5)]
    return reverb(mix(*layers), 0.3)

SFX = {
    "impacto": sfx_impacto, "feitico": lambda: sfx_feitico(False),
    "feitico_pesado": lambda: sfx_feitico(True), "explosao": sfx_explosao,
    "dash": sfx_dash, "defesa": sfx_defesa, "pulo": sfx_pulo, "ko": sfx_ko,
    "moeda": sfx_moeda, "clique": sfx_clique,
    "carregar": lambda: sfx_carregar(False),
    "carga_crescente": lambda: sfx_carregar(True),
    "circulo_magico": sfx_circulo, "cura": sfx_cura, "grito": sfx_grito,
    "sino_torneio": sfx_sino_torneio, "torcida": sfx_torcida,
    "ultimate": sfx_ultimate, "vfx_feixe": lambda: sfx_feixe(0.95),
    "vitoria": sfx_vitoria,
}

# ---------------------------------------------------------------- musica
def nota_midi(m): return 440 * 2**((m-69)/12)
def loop_limpo(x, fade=1.2):
    """Crossfade da cauda sobre o inicio p/ loop sem clique."""
    n = int(fade*SR); y = x[:-n].copy()
    w = np.linspace(0, 1, n)
    y[:n] = y[:n]*w + x[-n:]*(1-w)
    return y
def musica_menu():
    # Original: Re menor, cordas + coro + piano, 4 compassos lentos (loop)
    bpm, comp = 62, 4
    beat = 60/bpm; dur_comp = beat*4
    acordes = [[50,57,62,65],[46,53,58,62],[48,55,60,64],[45,52,57,61],[50,57,62,65],[46,53,58,62]]  # Dm Bb C A Dm Bb
    melodia = [(74,0,1.5),(72,1.5,0.5),(70,2,2),(69,4,1.5),(70,5.5,0.5),(74,6,2),
               (72,8,1.5),(70,9.5,0.5),(69,10,1),(67,11,1),(69,12,3),(66,15,1)]
    layers = []
    for i, ac in enumerate(acordes):
        ini = i*dur_comp
        for m in ac:
            layers.append((corda(nota_midi(m), dur_comp+0.5, 0.30), 1, ini))
            layers.append((corda(nota_midi(m-12), dur_comp+0.5, 0.20), 1, ini))
        layers.append((coro(nota_midi(ac[2]), dur_comp+0.5, 0.20, "o"), 1, ini))
        for b in range(8):  # arpejo de piano
            m = ac[b % len(ac)] + 12
            layers.append((piano(nota_midi(m), 1.4, 0.34), 1, ini + b*beat/2))
        layers.append((tambor_grave(1.2, 55, 0.35), 1, ini))
    for m, b, d in melodia:
        layers.append((corda(nota_midi(m), d*beat+0.3, 0.42), 1, b*beat))
    y = reverb(mix(*layers), 0.4, ir_sala(2.0, 2.2, 0.55))
    return loop_limpo(y[:int((dur_comp*len(acordes)+1.2)*SR)])
def musica_batalha():
    # Original: Re menor rapido, ostinato de cordas, metais, percussao
    bpm = 132; beat = 60/bpm; dur_comp = beat*4
    raizes = [50,50,46,48,50,50,53,45,50,48]           # Dm Dm Bb C Dm Dm F A Dm C
    ncomp = len(raizes)
    menor = {50,53,57,45,49}
    layers = []
    for i, r in enumerate(raizes):
        ini = i*dur_comp
        terc = r + (3 if r in menor else 4)
        for s in range(16):                        # ostinato colcheias
            m = [r, r, terc, r, r+7, r, terc, r][s % 8] + 12
            layers.append((corda(nota_midi(m), beat/2+0.06, 0.30, 0.001), 1, ini+s*beat/4))
        for b in range(4):                         # percussao
            layers.append((tambor_grave(0.5, 62, 0.85), 1, ini+b*beat))
            layers.append((bp_fft(noise(0.16),900,5200)*env_exp(0.16,0.045,0.001)*0.5, 1, ini+b*beat+beat/2))
        if i % 2 == 1:                             # stab de metais+coro
            for m in (r+12, terc+12, r+19):
                layers.append((metal(nota_midi(m), beat*1.4, 0.5), 1, ini+beat*2))
            layers.append((coro(nota_midi(r+24), beat*1.6, 0.22, "a"), 1, ini+beat*2))
        layers.append((piano(nota_midi(r-12), dur_comp, 0.5), 1, ini))
    layers.append((prato(1.4, 0.4), 1, 0))
    y = reverb(mix(*layers), 0.28, ir_sala(1.4, 3.0, 0.5))
    return loop_limpo(y[:int((dur_comp*ncomp+1.2)*SR)])

# ---------------------------------------------------------------- vozes
# id: (voz base, pitch semitons, velocidade, brilho dB, grave dB)
PERFIL = {
 "harry":("faber",2,1.05,2,0), "ron":("cadu",1,1.0,1,1), "hermione":("cadu",6,1.08,4,-3),
 "ginny":("faber",7,1.12,4,-3), "luna":("cadu",6,0.92,3,-2), "neville":("faber",0,0.98,0,1),
 "draco":("cadu",2,1.02,3,-1), "cedric":("faber",1,1.0,2,0), "fred":("cadu",3,1.14,3,0),
 "george":("faber",3,1.1,3,0), "dobby":("cadu",9,1.22,6,-6), "sirius":("faber",-2,1.04,1,2),
 "lupin":("cadu",-2,0.95,0,2), "mcgonagall":("faber",4,0.96,2,-1), "hagrid":("faber",-6,0.88,-2,6),
 "moody":("cadu",-4,1.0,-1,4), "umbridge":("cadu",8,1.05,5,-4), "lucius":("faber",-3,0.94,2,2),
 "bellatrix":("faber",5,1.12,4,-2), "snape":("cadu",-5,0.9,-1,4), "tom":("faber",0,0.97,2,1),
 "albus_jovem":("cadu",-1,0.98,1,1), "dumbledore":("faber",-4,0.9,0,3),
 "voldemort":("cadu",-6,0.92,3,3), "harry_mestre":("faber",0,1.0,2,1),
}
DERROTA = {
 "harry":"Não... eu não posso cair agora...", "ron":"Ai... tá bom, você venceu...",
 "hermione":"Impossível... eu estudei tudo...", "ginny":"Não acredito... perdi...",
 "luna":"Oh... os nargles ficaram tristes...", "neville":"Eu tentei... de verdade...",
 "draco":"Isso não vai ficar assim, ouviu?!", "cedric":"Perdi... com honra, mas perdi...",
 "fred":"A piada acabou pra mim...", "george":"Fred... vingue seu irmão...",
 "dobby":"Dobby... Dobby fez o melhor que pôde...", "sirius":"Não... outra vez não...",
 "lupin":"O controle... escapou...", "mcgonagall":"Inaceitável... absolutamente inaceitável...",
 "hagrid":"Oxe... caí igual um saco de batata...", "moody":"Baixei a guarda... erro fatal...",
 "umbridge":"Isso é um ultraje! Um ultraje!", "lucius":"Um Malfoy... derrotado?!",
 "bellatrix":"Não! Não, não, não!", "snape":"Sempre... foi sempre por ela...",
 "tom":"Eu sou o futuro... como pode...", "albus_jovem":"A chama... se apagou...",
 "dumbledore":"Então... chegou a minha hora...", "voldemort":"Não... como pode...",
 "harry_mestre":"Nem as Relíquias... me salvaram...",
}
DOR = ["Ai!", "Argh!", "Uh!", "Ah!", "Ugh!"]
def ler_dados():
    src = open(os.path.join(ROOT, "scripts", "data.gd"), encoding="utf-8").read()
    lut, frases = {}, {}
    for m in re.finditer(r'"(\w+)": \["[^"]+", [^]]*?"([^"]+)", "([^"]+)", "([^"]+)"\]', src):
        lut[m.group(1)] = (m.group(2), m.group(4))   # esp1, ultimate
    bloco = src.split("const FRASES :=")[1].split("const FRASES_PADRAO")[0]
    for m in re.finditer(r'"(\w+)": \["([^"]+)", "([^"]+)"\]', bloco):
        frases[m.group(1)] = (m.group(2), m.group(3))
    pad = re.search(r'FRASES_PADRAO := \["([^"]+)", "([^"]+)"\]', src)
    return lut, frases, (pad.group(1), pad.group(2))
def pitch_shift(x, semitons):
    if abs(semitons) < 0.01: return x
    fator = 2**(semitons/12)
    idx = np.arange(0, len(x), fator)
    return np.interp(idx, np.arange(len(x)), x)
def time_stretch(x, fator):  # WSOLA simples (fator>1 = mais rapido)
    if abs(fator-1) < 0.01: return x
    win, hop = 1024, 256
    out_len = int(len(x)/fator); y = np.zeros(out_len+win); wsum = np.zeros_like(y)
    w = np.hanning(win); pos_out = 0; pos_in = 0.0
    while pos_out + win < len(y) and int(pos_in) + win < len(x):
        seg = x[int(pos_in):int(pos_in)+win] * w
        y[pos_out:pos_out+win] += seg; wsum[pos_out:pos_out+win] += w
        pos_out += hop; pos_in += hop * fator
    y = y[:out_len]; wsum = wsum[:out_len]
    return y / np.maximum(wsum, 0.3)
def pos_voz(x, sr_in, perfil, gritado=True):
    base, semis, vel, brilho, grave = perfil
    if sr_in != SR:  # upsample 22050 -> 44100
        x = np.interp(np.arange(0, len(x), sr_in/SR), np.arange(len(x)), x)
    x = x - np.mean(x)
    # apara silencio das pontas
    env = np.abs(x); idx = np.where(env > 0.02*np.max(env))[0]
    if len(idx): x = x[max(0,idx[0]-800):idx[-1]+1200]
    x = pitch_shift(x, semis)
    x = time_stretch(x, vel * (1.06 if gritado else 1.0))
    x = shelf(shelf(x, 3200, brilho, True), 220, grave, False)
    x = hp(x, 70)
    x = softclip(x*1.5, 1.9) if gritado else softclip(x*1.2, 1.4)  # compressao
    x = reverb(x, 0.16, ir_sala(0.7, 5.5, 0.6))
    return x
def gerar_vozes():
    from piper import PiperVoice
    from piper.config import SynthesisConfig
    vdir = os.environ.get("PIPER_VOICES_DIR", "/tmp/piper")
    vozes = {n: PiperVoice.load(os.path.join(vdir, f"pt_BR-{n}-medium.onnx"))
             for n in ("faber", "cadu")}
    lut, frases, padrao = ler_dados()
    ids = sorted(PERFIL)
    assert set(ids) == set(lut), (set(ids) ^ set(lut))
    for i, cid in enumerate(ids):
        esp1, ult = lut[cid]
        entrada, vitoria = frases.get(cid, padrao)
        textos = {"entrada": entrada, "vitoria": vitoria,
                  "especial": esp1 + "!", "ultimate": ult + "!",
                  "derrota": DERROTA[cid], "dor": DOR[i % len(DOR)]}
        perfil = PERFIL[cid]
        for tipo, texto in textos.items():
            cfg = SynthesisConfig(length_scale=0.92 if tipo in ("especial","ultimate","dor") else 1.0,
                                  noise_scale=0.62, noise_w_scale=0.85, sentence_silence=0.12)
            buf = io.BytesIO()
            with wave.open(buf, "wb") as wf:
                vozes[perfil[0]].synthesize_wav(texto, wf, syn_config=cfg)
            buf.seek(0)
            with wave.open(buf, "rb") as wf:
                sr_in, n = wf.getframerate(), wf.getnframes()
                x = np.frombuffer(wf.readframes(n), dtype=np.int16).astype(np.float64)/32768
            y = pos_voz(x, sr_in, perfil, gritado=tipo not in ("derrota",))
            save(os.path.join(VOZES, f"{cid}_{tipo}.wav"), y, peak=0.89)
        print("voz", cid, "ok")

def main():
    args = sys.argv[1:]
    if "--so-vozes" not in args and "--so-musica" not in args:
        for nome, fn in SFX.items():
            d = save(os.path.join(AUDIO, nome + ".wav"), fn())
            print("sfx", nome, round(d, 2), "s")
    if "--so-sfx" not in args and "--so-vozes" not in args:
        print("musica_menu", round(save(os.path.join(AUDIO, "musica_menu.wav"), musica_menu(), 0.82), 2), "s")
        print("musica_batalha", round(save(os.path.join(AUDIO, "musica_batalha.wav"), musica_batalha(), 0.85), 2), "s")
    if "--so-sfx" not in args and "--so-musica" not in args:
        gerar_vozes()
if __name__ == "__main__":
    main()
