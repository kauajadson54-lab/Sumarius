#!/usr/bin/env python3
"""
Sumarius - gerador de audio sintetizado (Python puro + numpy).

Tudo e sintetizado do zero: nenhum sample externo.
- Piano/harpa: serie harmonica com decay exponencial por parcial.
- Pad/cordas: harmonicos tipo serra suavizada (1/k^1.6), ataque lento, vibrato.
- Sino: parciais inarmonicas (1, 2.76, 5.40, 8.93...).
- Flauta: seno + 2o harmonico fraco, vibrato tardio.
- Percussao: bumbo = seno com pitch-drop; caixa/chapeu = ruido filtrado via FFT.
- Vento/chuva/trovao: ruido moldado espectralmente via FFT.
- Reverb: convolucao circular (FFT) com impulso de ruido decrescente;
  circular = a cauda do fim volta para o inicio, mantendo o loop perfeito.
- Notas que passam do fim do arquivo dao a volta (wrap) -> loop sem clique.

Saida: WAV 44100 Hz, 16-bit, estereo, pico normalizado em ~0.85.
Tambem gera os arquivos .import no formato do Godot 4.3.
"""
import hashlib
import math
import os
import wave

import numpy as np

SR = 44100
OUT = os.path.dirname(os.path.abspath(__file__))
PEAK = 0.85


# ---------------------------------------------------------------- utilidades
def freq(midi):
    return 440.0 * 2.0 ** ((midi - 69) / 12.0)


def t_axis(n):
    return np.arange(n, dtype=np.float64) / SR


def env_adsr(n, attack, decay_tau, release=0.0):
    """Envelope: ataque suave + decay exponencial (+ release no fim)."""
    t = t_axis(n)
    e = 1.0 - np.exp(-t / max(attack, 1e-4))
    if decay_tau:
        e = e * np.exp(-t / decay_tau)
    if release > 0:
        r = int(release * SR)
        if r > 1:
            e[-r:] *= np.linspace(1.0, 0.0, r) ** 1.5
    return e


def add(buf, seg, start_s, pan=0.0, gain=1.0):
    """Soma um segmento mono no buffer estereo, com wrap (loop perfeito)."""
    if seg is None or len(seg) == 0:
        return
    n = len(buf)
    pos = int(round(start_s * SR)) % n
    ang = (pan + 1.0) * math.pi / 4.0
    gl, gr = math.cos(ang) * gain, math.sin(ang) * gain
    seg = np.asarray(seg, dtype=np.float32)
    first = min(len(seg), n - pos)
    buf[pos:pos + first, 0] += seg[:first] * gl
    buf[pos:pos + first, 1] += seg[:first] * gr
    rest = len(seg) - first
    if rest > 0:  # cauda volta para o inicio: loop sem costura
        buf[:rest, 0] += seg[first:] * gl
        buf[:rest, 1] += seg[first:] * gr


def add_stereo(buf, seg, start_s=0.0, gain=1.0):
    n = len(buf)
    pos = int(round(start_s * SR)) % n
    first = min(len(seg), n - pos)
    buf[pos:pos + first] += seg[:first] * gain
    rest = len(seg) - first
    if rest > 0:
        buf[:rest] += seg[first:] * gain


def shaped_noise(n, rng, lo=None, hi=None, slope=0.0):
    """Ruido branco moldado no dominio da frequencia (passa-banda suave)."""
    x = rng.standard_normal(n)
    spec = np.fft.rfft(x)
    f = np.fft.rfftfreq(n, 1.0 / SR)
    f[0] = f[1]
    resp = (f / 1000.0) ** slope
    if lo:
        resp *= 1.0 / (1.0 + (lo / f) ** 4)
    if hi:
        resp *= 1.0 / (1.0 + (f / hi) ** 4)
    y = np.fft.irfft(spec * resp, n)
    m = np.max(np.abs(y)) or 1.0
    return (y / m).astype(np.float32)


def circular_reverb(buf, seconds=1.9, wet=0.16, seed=7, damp_hz=4200.0):
    """Reverb por convolucao circular: preserva o loop."""
    rng = np.random.default_rng(seed)
    n = len(buf)
    m = int(seconds * SR)
    t = t_axis(m)
    ir = np.empty((m, 2), dtype=np.float64)
    for ch in range(2):
        noise = shaped_noise(m, rng, lo=180.0, hi=damp_hz).astype(np.float64)
        ir[:, ch] = noise * np.exp(-t / (seconds * 0.32))
    out = buf.astype(np.float64).copy()
    for ch in range(2):
        conv = np.fft.irfft(np.fft.rfft(buf[:, ch]) * np.fft.rfft(ir[:, ch], n), n)
        out[:, ch] += wet * conv / (np.max(np.abs(conv)) or 1.0) * np.max(np.abs(buf))
    return out.astype(np.float32)


def finish(buf, loop=True):
    """Remove DC, normaliza pico ~0.85 e (efeitos) aplica fades nas pontas."""
    buf = buf.astype(np.float64)
    buf -= buf.mean(axis=0, keepdims=True)
    peak = np.max(np.abs(buf)) or 1.0
    buf *= PEAK / peak
    if not loop:
        f = int(0.008 * SR)
        ramp = np.linspace(0.0, 1.0, f)[:, None]
        buf[:f] *= ramp
        buf[-f:] *= ramp[::-1]
    return buf


def save_wav(name, buf):
    path = os.path.join(OUT, name + ".wav")
    pcm = np.clip(np.round(buf * 32767.0), -32768, 32767).astype("<i2")
    with wave.open(path, "wb") as w:
        w.setnchannels(2)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(pcm.tobytes())
    return path


# ---------------------------------------------------------------- instrumentos
def piano(midi, dur=2.2, vel=1.0, bright=1.0):
    n = int(dur * SR)
    t = t_axis(n)
    f = freq(midi)
    partials = [(1, 1.0, 1.15), (2, 0.55, 0.55), (3, 0.32, 0.32),
                (4, 0.18, 0.20), (5, 0.10, 0.13), (6, 0.055, 0.09)]
    y = np.zeros(n)
    for k, amp, tau in partials:
        y += amp * (bright ** (k - 1)) * np.sin(2 * np.pi * f * k * t + 0.01 * k) \
            * np.exp(-t / tau)
    y *= env_adsr(n, 0.003, None, release=0.12)
    return (y * vel * 0.55).astype(np.float32)


def harp(midi, dur=1.4, vel=1.0):
    n = int(dur * SR)
    t = t_axis(n)
    f = freq(midi)
    y = np.zeros(n)
    for k, amp, tau in [(1, 1.0, 0.55), (2, 0.45, 0.30), (3, 0.20, 0.17), (4, 0.08, 0.10)]:
        y += amp * np.sin(2 * np.pi * f * k * t) * np.exp(-t / tau)
    y *= env_adsr(n, 0.002, None, release=0.08)
    return (y * vel * 0.42).astype(np.float32)


def bell(midi, dur=2.6, vel=1.0):
    n = int(dur * SR)
    t = t_axis(n)
    f = freq(midi)
    y = np.zeros(n)
    for ratio, amp, tau in [(1.0, 1.0, 1.5), (2.76, 0.42, 0.7), (5.40, 0.18, 0.35),
                            (8.93, 0.07, 0.18), (0.5, 0.35, 1.9)]:
        y += amp * np.sin(2 * np.pi * f * ratio * t) * np.exp(-t / tau)
    y *= env_adsr(n, 0.002, None, release=0.15)
    return (y * vel * 0.34).astype(np.float32)


def pad_note(midi, dur, vel=1.0, detune_cents=6.0):
    """Cordas/pad: harmonicos suaves, ataque e release longos, vibrato leve."""
    n = int(dur * SR)
    t = t_axis(n)
    f = freq(midi)
    y = np.zeros(n)
    for cents in (-detune_cents, 0.0, detune_cents):
        fd = f * 2.0 ** (cents / 1200.0)
        vib = 1.0 + 0.0016 * np.sin(2 * np.pi * 4.6 * t + cents)
        phase = 2 * np.pi * fd * np.cumsum(vib) / SR
        for k in range(1, 7):
            y += (1.0 / k ** 1.7) * np.sin(k * phase + 0.3 * k)
    attack = min(0.55, dur * 0.3)
    e = env_adsr(n, attack, None, release=min(0.7, dur * 0.35))
    return (y * e * vel * 0.11).astype(np.float32)


def string_short(midi, dur=0.34, vel=1.0):
    n = int(dur * SR)
    t = t_axis(n)
    f = freq(midi)
    y = np.zeros(n)
    for cents in (-5.0, 5.0):
        fd = f * 2.0 ** (cents / 1200.0)
        for k in range(1, 8):
            y += (1.0 / k ** 1.45) * np.sin(2 * np.pi * fd * k * t)
    e = env_adsr(n, 0.018, 0.16, release=0.05)
    return (y * e * vel * 0.16).astype(np.float32)


def flute(midi, dur=1.0, vel=1.0):
    n = int(dur * SR)
    t = t_axis(n)
    f = freq(midi)
    vib_depth = 0.004 * np.clip((t - 0.18) / 0.35, 0.0, 1.0)
    phase = 2 * np.pi * f * np.cumsum(1.0 + vib_depth * np.sin(2 * np.pi * 5.2 * t)) / SR
    y = np.sin(phase) + 0.18 * np.sin(2 * phase) + 0.04 * np.sin(3 * phase)
    e = env_adsr(n, 0.07, None, release=min(0.16, dur * 0.4))
    return (y * e * vel * 0.30).astype(np.float32)


def bass_note(midi, dur=1.6, vel=1.0):
    n = int(dur * SR)
    t = t_axis(n)
    f = freq(midi)
    y = np.sin(2 * np.pi * f * t) + 0.35 * np.sin(2 * np.pi * 2 * f * t) \
        + 0.12 * np.sin(2 * np.pi * 3 * f * t)
    e = env_adsr(n, 0.012, dur * 0.55, release=0.08)
    return (y * e * vel * 0.42).astype(np.float32)


def brass(midi, dur=0.8, vel=1.0):
    n = int(dur * SR)
    t = t_axis(n)
    f = freq(midi)
    y = np.zeros(n)
    for k in range(1, 9):
        y += (1.0 / k ** 1.25) * np.sin(2 * np.pi * f * k * t)
    e = env_adsr(n, 0.045, None, release=min(0.18, dur * 0.4))
    return (y * e * vel * 0.20).astype(np.float32)


def kick(dur=0.42, vel=1.0, f0=118.0, f1=46.0):
    n = int(dur * SR)
    t = t_axis(n)
    f = f1 + (f0 - f1) * np.exp(-t / 0.045)
    phase = 2 * np.pi * np.cumsum(f) / SR
    y = np.sin(phase) * np.exp(-t / 0.16)
    return (y * vel * 0.85).astype(np.float32)


def drum_noise(dur, rng, lo, hi, tau, vel=1.0):
    n = int(dur * SR)
    t = t_axis(n)
    y = shaped_noise(n, rng, lo=lo, hi=hi).astype(np.float64)
    y *= np.exp(-t / tau) * env_adsr(n, 0.001, None)
    return (y * vel * 0.5).astype(np.float32)


def tom(midi, dur=0.5, vel=1.0):
    n = int(dur * SR)
    t = t_axis(n)
    f0 = freq(midi)
    f = f0 * (0.72 + 0.28 * np.exp(-t / 0.05))
    phase = 2 * np.pi * np.cumsum(f) / SR
    y = (np.sin(phase) + 0.3 * np.sin(2 * phase)) * np.exp(-t / 0.18)
    return (y * vel * 0.55).astype(np.float32)


# ---------------------------------------------------------------- musicas
# Cada acorde: (baixo, [notas do pad], [notas do arpejo])
CIDADE_PROG = [  # Am - F - C - G (vi-IV-I-V, acolhedor com elevacao maior)
    (45, [57, 60, 64], [69, 72, 76, 79]),
    (41, [53, 57, 60], [65, 69, 72, 77]),
    (48, [55, 60, 64], [67, 72, 76, 79]),
    (43, [55, 59, 62], [67, 71, 74, 79]),
]
# Melodia da cidade: por compasso, lista de (beat, midi, duracao em beats).
# 6 frases de 4 compassos; a segunda metade repete com variacoes (oitava,
# ornamentos, respiros) para nao soar igual a cada 10 segundos.
CIDADE_MELODIA = [
    [[(0, 69, 1), (1, 72, 1), (2, 76, 1.5), (3.5, 74, 0.5)],
     [(0, 72, 2), (2, 69, 1), (3, 65, 1)],
     [(0, 67, 1), (1, 72, 1), (2, 76, 2)],
     [(0, 74, 1.5), (1.5, 71, 0.5), (2, 67, 1), (3, 71, 1)]],
    [[(0, 76, 2), (2, 74, 1), (3, 72, 1)],
     [(0, 69, 1), (1, 72, 1), (2, 77, 2)],
     [(0, 76, 1.5), (1.5, 74, 0.5), (2, 72, 2)],
     [(0, 71, 2), (2, 74, 1), (3, 79, 1)]],
    [[(0, 81, 1), (1, 79, 1), (2, 76, 2)],
     [(0, 77, 2), (2, 76, 1), (3, 72, 1)],
     [(0, 74, 1), (1, 76, 1), (2, 79, 2)],
     [(0, 78, 1.5), (1.5, 74, 0.5), (2, 71, 2)]],
]


def musica_cidade():
    """150 s, 48 compassos a 76,8 bpm. Am-F-C-G, piano+pad+harpa+flauta+sino."""
    dur, bars = 150.0, 48
    bar = dur / bars
    beat = bar / 4.0
    buf = np.zeros((int(dur * SR), 2), dtype=np.float32)
    rng = np.random.default_rng(11)
    for b in range(bars):
        t0 = b * bar
        bass, pad, arp = CIDADE_PROG[b % 4]
        section = b // 8  # 0 intro, 1-2 tema, 3 respiro, 4-5 tema cheio
        vel = [0.55, 0.85, 1.0, 0.6, 1.0, 0.9][section]
        # pad de cordas (compasso inteiro, sobrepoe o seguinte -> legato)
        for i, m in enumerate(pad):
            add(buf, pad_note(m, bar + 0.8, vel=0.85 * vel), t0,
                pan=[-0.35, 0.0, 0.35][i])
        # baixo: tonica no 1, quinta no 3
        add(buf, bass_note(bass, beat * 2.2, vel=0.8 * vel), t0, pan=0.0)
        add(buf, bass_note(bass + 7, beat * 1.8, vel=0.55 * vel), t0 + 2 * beat)
        # piano: acorde quebrado suave nos tempos 1 e 3
        for i, m in enumerate(pad):
            add(buf, piano(m + 12, 2.4, vel=0.34 * vel), t0 + i * 0.02, pan=-0.2 + 0.2 * i)
        add(buf, piano(pad[1] + 12, 2.0, vel=0.22 * vel), t0 + 2 * beat, pan=0.15)
        # arpejo de harpa em colcheias (padrao sobe-e-desce, varia por secao)
        if section != 0 or b >= 4:
            pattern = [0, 1, 2, 3, 2, 1, 2, 3] if (b // 4) % 2 == 0 else [0, 2, 1, 3, 2, 3, 1, 2]
            for i, idx in enumerate(pattern):
                if section == 3 and i % 2 == 1:
                    continue  # respiro: metade das notas
                add(buf, harp(arp[idx], 1.3, vel=0.30 * vel),
                    t0 + i * beat / 2, pan=-0.45 + 0.13 * i)
        # melodia de flauta (entra apos a intro; frase varia a cada 4 compassos)
        if section >= 1:
            frase = CIDADE_MELODIA[(b // 4) % 3][b % 4]
            oitava = 12 if section == 5 and (b // 4) % 2 == 0 else 0
            for bt, midi, db in frase:
                if section == 3 and bt >= 2:
                    continue
                add(buf, flute(midi + oitava, db * beat + 0.25, vel=0.85 * vel),
                    t0 + bt * beat, pan=0.08)
                # eco de piano uma oitava acima, bem baixinho
                add(buf, piano(midi + 12, 1.6, vel=0.10 * vel),
                    t0 + bt * beat + beat / 2, pan=-0.3)
        # sino ocasional no inicio de cada frase de 8 compassos
        if b % 8 == 0:
            add(buf, bell(88 if section % 2 else 84, 3.2, vel=0.5), t0, pan=0.4)
        if b % 8 == 6:
            add(buf, bell(81, 2.6, vel=0.32), t0 + 2 * beat, pan=-0.4)
    buf = circular_reverb(buf, seconds=2.1, wet=0.15, seed=21)
    return finish(buf, loop=True)


EXPLORACAO_PROG = [  # Dm - Am - Bb - Gm (dorico sombrio, misterioso)
    (38, [50, 53, 57], [62, 65, 69, 72]),
    (33, [45, 52, 57], [57, 64, 69, 72]),
    (34, [46, 53, 58], [58, 65, 70, 74]),
    (31, [43, 50, 55], [55, 62, 67, 70]),
]
# Melodia esparsa em re dorico, com muitos respiros (None = silencio no compasso)
EXPLORACAO_MELODIA = [
    [[(0, 74, 2), (2.5, 72, 1)], None,
     [(0, 70, 2), (2, 69, 2)], [(0, 67, 3)]],
    [[(0, 69, 1.5), (2, 74, 2)], [(0, 76, 2), (2.5, 72, 1)],
     [(0, 74, 2)], [(0, 70, 1.5), (2, 67, 2)]],
    [[(0, 77, 2), (2.5, 74, 1)], [(0, 72, 3)],
     [(0, 70, 1), (1, 74, 1), (2, 77, 2)], [(0, 74, 3)]],
]


def musica_exploracao():
    """150 s, 48 compassos. Dm-Am-Bb-Gm, piano esparso, pad grave, harpa rara,
    sino distante e um fio de vento ao fundo."""
    dur, bars = 150.0, 48
    bar = dur / bars
    beat = bar / 4.0
    buf = np.zeros((int(dur * SR), 2), dtype=np.float32)
    rng = np.random.default_rng(23)
    # vento bem baixo ao fundo (loopavel: modulacao periodica)
    n = len(buf)
    t = t_axis(n)
    lfo = 0.55 + 0.45 * np.sin(2 * np.pi * 3 * t / dur) * np.sin(2 * np.pi * 7 * t / dur + 1.3)
    for ch in range(2):
        w = shaped_noise(n, rng, lo=120.0, hi=900.0, slope=-0.6).astype(np.float64)
        buf[:, ch] += (w * lfo * 0.045).astype(np.float32)
    for b in range(bars):
        t0 = b * bar
        bass, pad, arp = EXPLORACAO_PROG[b % 4]
        section = b // 8
        vel = [0.6, 0.85, 1.0, 0.65, 1.0, 0.8][section]
        for i, m in enumerate(pad):
            add(buf, pad_note(m, bar + 1.0, vel=0.95 * vel), t0,
                pan=[-0.4, 0.0, 0.4][i])
        add(buf, bass_note(bass + 12, beat * 3.4, vel=0.75 * vel), t0)
        if b % 2 == 1:
            add(buf, bass_note(bass + 19, beat * 1.6, vel=0.4 * vel), t0 + 2.5 * beat)
        # piano esparso: nota grave + quinta, fora do tempo de vez em quando
        add(buf, piano(pad[0] + 12, 3.0, vel=0.4 * vel), t0, pan=-0.25)
        if section in (1, 2, 4, 5):
            add(buf, piano(pad[2] + 12, 2.6, vel=0.26 * vel), t0 + 1.5 * beat, pan=0.3)
        # harpa: apenas alguns arpejos ascendentes lentos
        if b % 4 in (1, 3) and section != 3:
            for i, m in enumerate(arp):
                add(buf, harp(m, 1.8, vel=0.24 * vel),
                    t0 + i * beat * 0.75, pan=-0.5 + 0.3 * i)
        # melodia de flauta esparsa
        if section >= 1:
            frase = EXPLORACAO_MELODIA[(b // 4) % 3][b % 4]
            if frase:
                for bt, midi, db in frase:
                    add(buf, flute(midi, db * beat + 0.4, vel=0.7 * vel),
                        t0 + bt * beat, pan=0.1)
        # sino distante a cada 8 compassos
        if b % 8 == 4:
            add(buf, bell(86, 4.0, vel=0.38), t0 + beat, pan=-0.55)
        if b % 16 == 12:
            add(buf, bell(79, 3.4, vel=0.3), t0 + 3 * beat, pan=0.55)
    buf = circular_reverb(buf, seconds=2.6, wet=0.20, seed=31, damp_hz=3200.0)
    return finish(buf, loop=True)


COMBATE_PROG = [  # Dm - Dm - Bb - A (i-i-VI-V, tenso)
    (38, [50, 53, 57]),
    (38, [50, 53, 57]),
    (34, [46, 50, 53]),
    (33, [45, 49, 52]),
]


def musica_combate():
    """90 s, 48 compassos a 128 bpm. Ostinato de cordas em semicolcheias,
    tambores (bumbo/caixa/chapeu/toms), metais em stabs e pad tenso."""
    dur, bars = 90.0, 48
    bar = dur / bars
    beat = bar / 4.0
    sixteenth = beat / 4.0
    buf = np.zeros((int(dur * SR), 2), dtype=np.float32)
    rng = np.random.default_rng(41)
    snare = drum_noise(0.28, rng, 900.0, 6500.0, 0.07, vel=1.0)
    hat = drum_noise(0.09, rng, 6500.0, 14000.0, 0.025, vel=0.55)
    hat_open = drum_noise(0.4, rng, 6000.0, 13000.0, 0.14, vel=0.5)
    for b in range(bars):
        t0 = b * bar
        bass, chord = COMBATE_PROG[b % 4]
        section = b // 8  # intensidade sobe e desce
        vel = [0.65, 0.9, 1.0, 0.8, 1.0, 0.95][section]
        # pad tenso
        for i, m in enumerate(chord):
            add(buf, pad_note(m + 12, bar + 0.4, vel=0.55 * vel), t0,
                pan=[-0.35, 0.0, 0.35][i])
        # ostinato de cordas: padrao ritmico com acentos, notas do acorde
        ost = [chord[0] + 12, chord[0] + 12, chord[0] + 19, chord[0] + 12,
               chord[1] + 12, chord[0] + 12, chord[2] + 12, chord[0] + 12,
               chord[0] + 12, chord[0] + 12, chord[0] + 19, chord[0] + 12,
               chord[2] + 12, chord[1] + 12, chord[0] + 19, chord[0] + 24]
        for i, m in enumerate(ost):
            accent = 1.0 if i % 4 == 0 else (0.75 if i % 2 == 0 else 0.55)
            add(buf, string_short(m, 0.30, vel=accent * vel),
                t0 + i * sixteenth, pan=-0.25 if i % 2 == 0 else 0.25)
        # baixo em colcheias
        for i in range(8):
            m = bass + 12 + (12 if i in (3, 6) else 0)
            add(buf, bass_note(m, beat * 0.55, vel=(0.85 if i % 2 == 0 else 0.6) * vel),
                t0 + i * beat / 2)
        # tambores: bumbo sincopado, caixa nos tempos 2 e 4, chapeu em colcheias
        for bt in (0.0, 1.5, 2.0, 3.5):
            add(buf, kick(vel=0.95 * vel), t0 + bt * beat)
        for bt in (1.0, 3.0):
            add(buf, snare, t0 + bt * beat, gain=0.8 * vel)
            add(buf, tom(50, vel=0.35 * vel), t0 + bt * beat)
        for i in range(8):
            add(buf, hat, t0 + i * beat / 2, pan=0.3,
                gain=(0.5 if i % 2 == 0 else 0.32) * vel)
        if b % 4 == 3:
            add(buf, hat_open, t0 + 3.5 * beat, pan=0.3, gain=0.7 * vel)
        # virada de toms a cada 8 compassos
        if b % 8 == 7:
            for i, m in enumerate([55, 53, 50, 46, 43, 41]):
                add(buf, tom(m, vel=0.8 * vel), t0 + (2.0 + i / 3.0) * beat,
                    pan=-0.4 + 0.16 * i)
        # stabs de metais nos compassos pares das secoes fortes
        if section in (2, 4, 5) and b % 2 == 0:
            for m in chord:
                add(buf, brass(m + 12, beat * 0.9, vel=0.7 * vel), t0, pan=0.0)
                add(buf, brass(m + 12, beat * 0.6, vel=0.55 * vel),
                    t0 + 2.5 * beat, pan=0.0)
        # sino grave de guerra no inicio de cada secao
        if b % 8 == 0:
            add(buf, bell(62, 3.0, vel=0.55), t0, pan=0.0)
    buf = circular_reverb(buf, seconds=1.2, wet=0.10, seed=43, damp_hz=5000.0)
    return finish(buf, loop=True)


# ---------------------------------------------------------------- ambientes
def chirp(f_start, f_end, dur, vel=1.0, trills=1):
    """Pio de passaro: varredura de frequencia com vibrato rapido."""
    n = int(dur * SR)
    t = t_axis(n)
    f = np.linspace(f_start, f_end, n) * (1.0 + 0.03 * np.sin(2 * np.pi * 28 * trills * t))
    phase = 2 * np.pi * np.cumsum(f) / SR
    e = np.sin(np.pi * np.clip(t / dur, 0, 1)) ** 1.5
    y = (np.sin(phase) + 0.25 * np.sin(2 * phase)) * e
    return (y * vel * 0.30).astype(np.float32)


def ambiente_vento_passaros():
    """60 s loopavel: vento filtrado com rajadas + pios sintetizados."""
    dur = 60.0
    n = int(dur * SR)
    t = t_axis(n)
    rng = np.random.default_rng(51)
    buf = np.zeros((n, 2), dtype=np.float32)
    # rajadas periodicas (frequencias inteiras do loop -> sem costura)
    gust = (0.55 + 0.28 * np.sin(2 * np.pi * 2 * t / dur + 0.7)
            + 0.17 * np.sin(2 * np.pi * 5 * t / dur + 2.1)
            + 0.10 * np.sin(2 * np.pi * 11 * t / dur))
    for ch in range(2):
        w = shaped_noise(n, rng, lo=90.0, hi=1100.0, slope=-0.8).astype(np.float64)
        leaves = shaped_noise(n, rng, lo=2500.0, hi=9000.0).astype(np.float64)
        buf[:, ch] += (w * gust * 0.42 + leaves * gust ** 2 * 0.05).astype(np.float32)
    # passaros: frases curtas em posicoes/pans variados
    for i in range(26):
        t0 = rng.uniform(0.5, dur - 2.0)
        pan = rng.uniform(-0.8, 0.8)
        base = rng.uniform(2600.0, 4600.0)
        notes = int(rng.integers(2, 6))
        for j in range(notes):
            f0 = base * rng.uniform(0.92, 1.18)
            f1 = f0 * rng.uniform(0.78, 1.25)
            add(buf, chirp(f0, f1, rng.uniform(0.09, 0.22),
                           vel=rng.uniform(0.35, 0.8)),
                t0 + j * rng.uniform(0.16, 0.26), pan=pan)
    return finish(buf, loop=True)


def ambiente_noite():
    """60 s loopavel: grilos (dois ritmos), coruja ocasional, vento leve."""
    dur = 60.0
    n = int(dur * SR)
    t = t_axis(n)
    rng = np.random.default_rng(61)
    buf = np.zeros((n, 2), dtype=np.float32)
    gust = 0.6 + 0.4 * np.sin(2 * np.pi * 2 * t / dur + 1.9)
    for ch in range(2):
        w = shaped_noise(n, rng, lo=80.0, hi=700.0, slope=-0.8).astype(np.float64)
        buf[:, ch] += (w * gust * 0.16).astype(np.float32)
    # grilos: pulsos de seno agudo em tremolo; padrao repete a cada 4 s (divide 60)
    for freq_hz, rate, pan, vel, phase0 in [(4300.0, 13.0, -0.55, 0.16, 0.0),
                                            (5100.0, 17.0, 0.5, 0.11, 1.7),
                                            (3800.0, 11.0, 0.05, 0.09, 3.4)]:
        gate = np.clip((np.sin(2 * np.pi * 0.25 * t + phase0) + 0.35) / 0.7, 0.0, 1.0)
        pulse = np.clip(np.sin(2 * np.pi * rate * t + phase0), 0.0, 1.0) ** 3
        y = np.sin(2 * np.pi * freq_hz * t) * pulse * gate * vel
        ang = (pan + 1.0) * math.pi / 4.0
        buf[:, 0] += (y * math.cos(ang)).astype(np.float32)
        buf[:, 1] += (y * math.sin(ang)).astype(np.float32)
    # coruja: "hu-huu" grave com vibrato, 4 vezes no loop
    for t0 in (6.0, 21.5, 38.0, 52.5):
        for dt, dd, f0 in [(0.0, 0.32, 392.0), (0.48, 0.62, 370.0)]:
            m = int(dd * SR)
            tt = t_axis(m)
            f = f0 * (1.0 - 0.05 * tt / dd) * (1.0 + 0.008 * np.sin(2 * np.pi * 9 * tt))
            phase = 2 * np.pi * np.cumsum(f) / SR
            e = np.sin(np.pi * np.clip(tt / dd, 0, 1)) ** 1.2
            y = (np.sin(phase) + 0.22 * np.sin(2 * phase)) * e * 0.30
            add(buf, y.astype(np.float32), t0 + dt, pan=-0.3)
    buf = circular_reverb(buf, seconds=1.6, wet=0.10, seed=67, damp_hz=3000.0)
    return finish(buf, loop=True)


def chuva():
    """30 s loopavel: ruido de chuva + gotas/pingos esparsos."""
    dur = 30.0
    n = int(dur * SR)
    t = t_axis(n)
    rng = np.random.default_rng(71)
    buf = np.zeros((n, 2), dtype=np.float32)
    swell = 0.85 + 0.15 * np.sin(2 * np.pi * 2 * t / dur + 0.5)
    for ch in range(2):
        body = shaped_noise(n, rng, lo=350.0, hi=7500.0, slope=-0.25).astype(np.float64)
        hiss = shaped_noise(n, rng, lo=5000.0, hi=14000.0).astype(np.float64)
        buf[:, ch] += ((body * 0.55 + hiss * 0.16) * swell).astype(np.float32)
    # gotas: cliques curtos filtrados em posicoes aleatorias (wrap = loop)
    for _ in range(420):
        m = int(rng.uniform(0.015, 0.05) * SR)
        drop = shaped_noise(m, rng, lo=900.0, hi=6500.0).astype(np.float64)
        drop *= np.exp(-t_axis(m) / 0.008)
        add(buf, (drop * rng.uniform(0.10, 0.34)).astype(np.float32),
            rng.uniform(0.0, dur), pan=rng.uniform(-0.9, 0.9))
    return finish(buf, loop=True)


# ---------------------------------------------------------------- efeitos
def sweep_tone(f0, f1, dur, vel=1.0, harmonics=(1.0, 0.3), tau=None, attack=0.005):
    n = int(dur * SR)
    t = t_axis(n)
    f = f0 * (f1 / f0) ** (t / dur)
    phase = 2 * np.pi * np.cumsum(f) / SR
    y = np.zeros(n)
    for k, amp in enumerate(harmonics, start=1):
        y += amp * np.sin(k * phase)
    e = env_adsr(n, attack, tau, release=min(0.08, dur * 0.3))
    return (y * e * vel).astype(np.float32)


def fx_buf(dur):
    return np.zeros((int(dur * SR), 2), dtype=np.float32)


def conjurar_fogo():
    rng = np.random.default_rng(101)
    buf = fx_buf(1.4)
    n = len(buf)
    t = t_axis(n)
    for ch in range(2):
        w = shaped_noise(n, rng, lo=120.0, hi=2600.0, slope=-0.4).astype(np.float64)
        env = np.sin(np.pi * np.clip(t / 1.4, 0, 1)) ** 1.3
        buf[:, ch] += (w * env * 0.75).astype(np.float32)
    for _ in range(46):  # estalos de brasa
        m = int(rng.uniform(0.01, 0.04) * SR)
        crack = shaped_noise(m, rng, lo=700.0, hi=5000.0).astype(np.float64)
        crack *= np.exp(-t_axis(m) / 0.006)
        add(buf, (crack * rng.uniform(0.15, 0.5)).astype(np.float32),
            rng.uniform(0.05, 1.25), pan=rng.uniform(-0.7, 0.7))
    add(buf, sweep_tone(180.0, 520.0, 0.9, vel=0.16, harmonics=(1.0, 0.4), attack=0.12), 0.0)
    return finish(buf, loop=False)


def conjurar_gelo():
    rng = np.random.default_rng(103)
    buf = fx_buf(1.5)
    for i, m in enumerate([96, 93, 89, 86, 82]):  # cristais descendo
        add(buf, bell(m, 1.1, vel=0.75 - i * 0.09), i * 0.11, pan=-0.5 + 0.25 * i)
    n = len(buf)
    shimmer = shaped_noise(n, rng, lo=6000.0, hi=15000.0).astype(np.float64)
    shimmer *= np.exp(-t_axis(n) / 0.5)
    buf[:, 0] += (shimmer * 0.14).astype(np.float32)
    buf[:, 1] += (shimmer[::-1] * 0.14).astype(np.float32)
    add(buf, sweep_tone(2400.0, 900.0, 0.7, vel=0.10, harmonics=(1.0,)), 0.0)
    return finish(buf, loop=False)


def conjurar_raio():
    rng = np.random.default_rng(107)
    buf = fx_buf(1.1)
    n = len(buf)
    crack = shaped_noise(n, rng, lo=500.0, hi=16000.0).astype(np.float64)
    crack *= np.exp(-t_axis(n) / 0.10)
    buf[:, 0] += (crack * 0.85).astype(np.float32)
    buf[:, 1] += (crack * 0.7).astype(np.float32)
    for i in range(5):  # estalos secundarios
        m = int(0.12 * SR)
        z = shaped_noise(m, rng, lo=1200.0, hi=14000.0).astype(np.float64)
        z *= np.exp(-t_axis(m) / 0.025)
        add(buf, (z * rng.uniform(0.25, 0.55)).astype(np.float32),
            0.05 + i * rng.uniform(0.06, 0.13), pan=rng.uniform(-0.8, 0.8))
    add(buf, sweep_tone(3200.0, 240.0, 0.45, vel=0.28, harmonics=(1.0, 0.5, 0.25), tau=0.14), 0.0)
    add(buf, kick(dur=0.6, vel=0.55, f0=90.0, f1=38.0), 0.0)
    return finish(buf, loop=False)


def conjurar_luz():
    buf = fx_buf(1.6)
    for i, m in enumerate([72, 76, 79, 84, 88]):  # arpejo maior ascendente
        add(buf, bell(m, 1.4, vel=0.62), i * 0.13, pan=-0.4 + 0.2 * i)
        add(buf, harp(m + 12, 1.0, vel=0.35), i * 0.13, pan=0.4 - 0.2 * i)
    for m in (60, 64, 67):
        add(buf, pad_note(m, 1.55, vel=0.65), 0.25, pan=0.0)
    return finish(buf, loop=False)


def conjurar_sombra():
    buf = fx_buf(1.8)
    for i, m in enumerate([57, 56, 53, 50]):  # descida cromatica sombria
        add(buf, pad_note(m, 1.0, vel=0.95, detune_cents=14.0), i * 0.22,
            pan=-0.3 + 0.2 * i)
    add(buf, sweep_tone(620.0, 82.0, 1.6, vel=0.30, harmonics=(1.0, 0.45, 0.2),
                        attack=0.35), 0.0)
    rng = np.random.default_rng(109)
    n = len(buf)
    w = shaped_noise(n, rng, lo=90.0, hi=700.0, slope=-0.7).astype(np.float64)
    w *= np.sin(np.pi * np.clip(t_axis(n) / 1.8, 0, 1)) ** 1.5
    buf[:, 0] += (w * 0.5).astype(np.float32)
    buf[:, 1] += (w[::-1] * 0.5).astype(np.float32)
    return finish(buf, loop=False)


def cura():
    buf = fx_buf(1.8)
    for i, m in enumerate([65, 69, 72, 77, 81]):  # F maior quente
        add(buf, piano(m, 1.6, vel=0.55), i * 0.16, pan=-0.35 + 0.18 * i)
        add(buf, bell(m + 12, 1.5, vel=0.28), i * 0.16, pan=0.35 - 0.18 * i)
    for m in (53, 57, 60):
        add(buf, pad_note(m, 1.75, vel=0.7), 0.1, pan=0.0)
    return finish(buf, loop=False)


def escudo():
    buf = fx_buf(1.2)
    add(buf, bell(79, 1.15, vel=0.95), 0.0, pan=0.0)
    add(buf, bell(86, 0.9, vel=0.45), 0.02, pan=0.25)
    n = len(buf)
    t = t_axis(n)
    hum = np.sin(2 * np.pi * 523.25 * t) * (0.6 + 0.4 * np.sin(2 * np.pi * 6 * t))
    hum *= np.exp(-t / 0.55) * env_adsr(n, 0.01, None)
    buf[:, 0] += (hum * 0.16).astype(np.float32)
    buf[:, 1] += (hum * 0.16).astype(np.float32)
    return finish(buf, loop=False)


def impacto():
    rng = np.random.default_rng(113)
    buf = fx_buf(0.55)
    add(buf, kick(dur=0.5, vel=1.0, f0=150.0, f1=44.0), 0.0)
    n = len(buf)
    thud = shaped_noise(n, rng, lo=250.0, hi=3200.0).astype(np.float64)
    thud *= np.exp(-t_axis(n) / 0.055)
    buf[:, 0] += (thud * 0.65).astype(np.float32)
    buf[:, 1] += (thud * 0.6).astype(np.float32)
    return finish(buf, loop=False)


def explosao():
    rng = np.random.default_rng(127)
    buf = fx_buf(2.2)
    n = len(buf)
    t = t_axis(n)
    for ch in range(2):
        boom = shaped_noise(n, rng, lo=35.0, hi=900.0, slope=-1.1).astype(np.float64)
        boom *= np.exp(-t / 0.55) * env_adsr(n, 0.004, None)
        crack = shaped_noise(n, rng, lo=600.0, hi=9000.0).astype(np.float64)
        crack *= np.exp(-t / 0.09)
        buf[:, ch] += (boom * 1.0 + crack * 0.55).astype(np.float32)
    add(buf, kick(dur=1.1, vel=0.9, f0=95.0, f1=30.0), 0.0)
    for _ in range(26):  # detritos
        m = int(rng.uniform(0.02, 0.07) * SR)
        d = shaped_noise(m, rng, lo=300.0, hi=2600.0).astype(np.float64)
        d *= np.exp(-t_axis(m) / 0.02)
        add(buf, (d * rng.uniform(0.12, 0.4)).astype(np.float32),
            rng.uniform(0.15, 1.7), pan=rng.uniform(-0.85, 0.85))
    return finish(buf, loop=False)


def cristal():
    buf = fx_buf(1.0)
    for i, m in enumerate([88, 93, 96]):
        add(buf, bell(m, 0.9, vel=0.8 - i * 0.12), i * 0.07, pan=-0.3 + 0.3 * i)
    return finish(buf, loop=False)


def passo():
    rng = np.random.default_rng(131)
    buf = fx_buf(0.35)
    n = len(buf)
    y = shaped_noise(n, rng, lo=180.0, hi=1400.0, slope=-0.5).astype(np.float64)
    y *= np.exp(-t_axis(n) / 0.045) * env_adsr(n, 0.004, None)
    buf[:, 0] += (y * 0.75).astype(np.float32)
    buf[:, 1] += (y * 0.7).astype(np.float32)
    add(buf, kick(dur=0.22, vel=0.35, f0=95.0, f1=52.0), 0.0)
    return finish(buf, loop=False)


def pulo():
    rng = np.random.default_rng(137)
    buf = fx_buf(0.6)
    n = len(buf)
    t = t_axis(n)
    w = shaped_noise(n, rng, lo=500.0, hi=4200.0).astype(np.float64)
    w *= np.sin(np.pi * np.clip(t / 0.6, 0, 1)) ** 1.6
    buf[:, 0] += (w * 0.4).astype(np.float32)
    buf[:, 1] += (w[::-1] * 0.4).astype(np.float32)
    add(buf, sweep_tone(320.0, 880.0, 0.42, vel=0.22, harmonics=(1.0, 0.25),
                        attack=0.06), 0.03)
    return finish(buf, loop=False)


def nivel_up():
    buf = fx_buf(2.0)
    for i, m in enumerate([60, 64, 67, 72, 76, 79, 84]):
        add(buf, piano(m, 1.5, vel=0.6), i * 0.14, pan=-0.4 + 0.13 * i)
        add(buf, bell(m + 12, 1.4, vel=0.30), i * 0.14, pan=0.4 - 0.13 * i)
    for m in (60, 64, 67, 72):
        add(buf, brass(m, 0.95, vel=0.55), 0.98, pan=0.0)
    return finish(buf, loop=False)


def porta_zona():
    """Fanfarra curta de conquista: metais + sino + tambor."""
    buf = fx_buf(2.4)
    rng = np.random.default_rng(139)
    chords = [(0.0, [57, 60, 64]), (0.42, [53, 57, 60]),
              (0.84, [55, 60, 64]), (1.26, [60, 64, 67, 72])]
    for t0, chord in chords:
        dur = 1.05 if t0 > 1.2 else 0.48
        for m in chord:
            add(buf, brass(m, dur, vel=0.75), t0, pan=0.0)
        add(buf, kick(vel=0.7), t0)
        add(buf, drum_noise(0.3, rng, 900.0, 6000.0, 0.08), t0, gain=0.55)
    add(buf, bell(84, 1.1, vel=0.6), 1.26, pan=0.3)
    add(buf, bell(88, 1.0, vel=0.45), 1.47, pan=-0.3)
    return finish(buf, loop=False)


def trovao():
    rng = np.random.default_rng(149)
    buf = fx_buf(2.5)
    n = len(buf)
    t = t_axis(n)
    for ch in range(2):
        crack = shaped_noise(n, rng, lo=400.0, hi=9000.0).astype(np.float64)
        crack *= np.exp(-t / 0.16)
        rumble = shaped_noise(n, rng, lo=32.0, hi=320.0, slope=-1.2).astype(np.float64)
        rumble *= (np.exp(-t / 0.9) + 0.55 * np.exp(-((t - 0.85) / 0.4) ** 2)) \
            * env_adsr(n, 0.01, None)
        buf[:, ch] += (crack * 0.5 + rumble * 1.0).astype(np.float32)
    return finish(buf, loop=False)


def rugido_chefe():
    """Rugido grave: serra com formantes, tremolo de garganta e ruido."""
    rng = np.random.default_rng(151)
    dur = 2.4
    buf = fx_buf(dur)
    n = len(buf)
    t = t_axis(n)
    f = 68.0 + 46.0 * np.sin(np.pi * np.clip(t / dur, 0, 1)) ** 1.2 \
        + 7.0 * np.sin(2 * np.pi * 23 * t)
    phase = 2 * np.pi * np.cumsum(f) / SR
    y = np.zeros(n)
    for k in range(1, 26):
        # formantes aproximados em ~450 Hz e ~1100 Hz
        fk = 85.0 * k
        formant = np.exp(-((fk - 450.0) / 260.0) ** 2) \
            + 0.6 * np.exp(-((fk - 1100.0) / 420.0) ** 2) + 0.12
        y += formant / k ** 0.7 * np.sin(k * phase + 0.2 * k)
    growl = 0.72 + 0.28 * np.sin(2 * np.pi * 27 * t)
    env = np.sin(np.pi * np.clip(t / dur, 0, 1)) ** 0.8
    y = y * growl * env
    noise = shaped_noise(n, rng, lo=250.0, hi=2800.0).astype(np.float64)
    y = y * 0.55 + noise * env * growl * 0.30
    buf[:, 0] += y.astype(np.float32)
    buf[:, 1] += (y * 0.94).astype(np.float32)
    add(buf, kick(dur=0.8, vel=0.5, f0=72.0, f1=34.0), 0.15)
    return finish(buf, loop=False)


def fala_npc():
    """Blips de voz: formantes curtos com altura variando (estilo RPG)."""
    rng = np.random.default_rng(157)
    buf = fx_buf(0.9)
    t0 = 0.0
    for i in range(6):
        f0 = rng.uniform(150.0, 230.0)
        dur = rng.uniform(0.07, 0.12)
        n = int(dur * SR)
        t = t_axis(n)
        f = f0 * (1.0 + rng.uniform(-0.12, 0.18) * t / dur)
        phase = 2 * np.pi * np.cumsum(f) / SR
        y = np.zeros(n)
        for k in range(1, 14):
            fk = f0 * k
            formant = np.exp(-((fk - 700.0) / 320.0) ** 2) \
                + 0.7 * np.exp(-((fk - 1150.0) / 420.0) ** 2) + 0.08
            y += formant / k ** 0.8 * np.sin(k * phase)
        y *= np.sin(np.pi * np.clip(t / dur, 0, 1)) ** 1.3
        add(buf, (y * 0.5).astype(np.float32), t0, pan=rng.uniform(-0.15, 0.15))
        t0 += dur + rng.uniform(0.025, 0.06)
    return finish(buf, loop=False)


# ---------------------------------------------------------------- import Godot
def make_uid(name):
    """uid:// + 13 chars [a-z0-9], deterministico e unico por arquivo."""
    digest = hashlib.md5(("sumarius-audio:" + name).encode()).hexdigest()
    alphabet = "abcdefghijklmnopqrstuvwxyz0123456789"
    value = int(digest[:16], 16)
    chars = []
    for _ in range(13):
        chars.append(alphabet[value % 36])
        value //= 36
    return "uid://" + "".join(chars)


def write_import(name, loop):
    digest = hashlib.md5(("res://assets/audio/" + name + ".wav").encode()).hexdigest()
    imported = "res://.godot/imported/%s-%s.sample" % (name, digest)
    lines = [
        "[remap]",
        "",
        'importer="wav"',
        'type="AudioStreamWAV"',
        'uid="%s"' % make_uid(name),
        'path="%s"' % imported,
        "",
        "[deps]",
        "",
        'source_file="res://assets/audio/%s.wav"' % name,
        'dest_files=["%s"]' % imported,
        "",
        "[params]",
        "",
        "force/8_bit=false",
        "force/mono=false",
        "force/max_rate=false",
        "force/max_rate_hz=44100",
        "edit/trim=false",
        "edit/normalize=false",
        "edit/loop_mode=%d" % (1 if loop else 0),
        "edit/loop_begin=0",
        "edit/loop_end=-1",
        "compress/mode=0",
        "",
    ]
    with open(os.path.join(OUT, name + ".wav.import"), "w") as fh:
        fh.write("\n".join(lines))


TRACKS = [
    # (nome, funcao, loop)
    ("musica_cidade", musica_cidade, True),
    ("musica_exploracao", musica_exploracao, True),
    ("musica_combate", musica_combate, True),
    ("ambiente_vento_passaros", ambiente_vento_passaros, True),
    ("ambiente_noite", ambiente_noite, True),
    ("conjurar_fogo", conjurar_fogo, False),
    ("conjurar_gelo", conjurar_gelo, False),
    ("conjurar_raio", conjurar_raio, False),
    ("conjurar_luz", conjurar_luz, False),
    ("conjurar_sombra", conjurar_sombra, False),
    ("cura", cura, False),
    ("escudo", escudo, False),
    ("impacto", impacto, False),
    ("explosao", explosao, False),
    ("cristal", cristal, False),
    ("passo", passo, False),
    ("pulo", pulo, False),
    ("nivel_up", nivel_up, False),
    ("porta_zona", porta_zona, False),
    ("trovao", trovao, False),
    ("rugido_chefe", rugido_chefe, False),
    ("fala_npc", fala_npc, False),
    ("chuva", chuva, True),
]


def main():
    uids = set()
    total = 0
    for name, fn, loop in TRACKS:
        buf = fn()
        path = save_wav(name, buf)
        write_import(name, loop)
        uid = make_uid(name)
        assert uid not in uids, "uid duplicado: " + uid
        uids.add(uid)
        size = os.path.getsize(path)
        total += size
        rms = float(np.sqrt(np.mean(buf.astype(np.float64) ** 2)))
        peak = float(np.max(np.abs(buf)))
        print("%-28s %7.2f s  %8.2f MB  pico=%.3f rms=%.4f loop=%s"
              % (name + ".wav", len(buf) / SR, size / 1e6, peak, rms, loop))
    print("TOTAL: %.2f MB em %d arquivos" % (total / 1e6, len(TRACKS)))


if __name__ == "__main__":
    main()
