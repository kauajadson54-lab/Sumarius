#!/usr/bin/env python3
"""Vozes v3.7 — Rei Arthur, diálogos em turnos, rivalidades e História.

Piper TTS pt-BR (vozes CC0 faber/cadu), mesmo método de gerar_sons_reais.py:
pitch/timbre por personagem. Textos lidos de scripts/data.gd (fonte única):
- Arthur: entrada/especial/ultimate/vitória/derrota/dor
- Todos: dialogo1 (provocação) e dialogo2 (resposta) de DIALOGO_GENERICO
- Rivalidades: falas de DIALOGOS_RIVAIS (sufixo da voz vem dos dados)
- História: falas dos 6 capítulos (sufixo histN_M dos dados)
Falas da Excalibur usam o perfil/eco metálico de gerar_vozes_excalibur.py.

Uso:
  pip install piper-tts numpy scipy
  PIPER_VOICES_DIR=/tmp/piper python3 tools/gerar_vozes_v37.py
"""
import io, os, re, sys, wave
import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from gerar_sons_reais import VOZES, PERFIL, pos_voz, save
from gerar_vozes_excalibur import PERFIL_EXCALIBUR, eco_metalico

PERFIL = dict(PERFIL)
PERFIL["arthur"] = ("faber", -2, 0.96, 2, 3)  # nobre, grave e solene

ROOT = os.path.join(os.path.dirname(__file__), "..")

def coletar_falas():
    """Retorna lista (id, sufixo, texto) a partir de scripts/data.gd."""
    src = open(os.path.join(ROOT, "scripts", "data.gd"), encoding="utf-8").read()
    falas = []
    # Arthur: frases + golpes
    m = re.search(r'"arthur": \["Rei Arthur"[^]]*?"([^"]+)", "([^"]+)", "([^"]+)"\]', src)
    esp1, _esp2, ult = m.group(1), m.group(2), m.group(3)
    frases = re.search(r'"arthur": \["([^"]+)", "([^"]+)"\]', src)
    falas += [("arthur", "entrada", frases.group(1)),
              ("arthur", "vitoria", frases.group(2)),
              ("arthur", "especial", esp1 + "!"),
              ("arthur", "ultimate", ult + "!"),
              ("arthur", "derrota", "Camelot... não pode cair assim... Excalibur, perdoe-me..."),
              ("arthur", "dor", "Argh!")]
    # diálogo genérico de todos
    bloco = src.split("const DIALOGO_GENERICO")[1].split("const DIALOGOS_RIVAIS")[0]
    for cid, prov, resp in re.findall(r'"(\w+)": \["([^"]+)", "([^"]+)"\]', bloco):
        falas.append((cid, "dialogo1", prov))
        falas.append((cid, "dialogo2", resp))
    # rivalidades: [quem, texto, sufixo]
    bloco = src.split("const DIALOGOS_RIVAIS")[1]
    for quem, texto, sufixo in re.findall(r'\["(\w+)", "([^"]+)", "(riv_\w+)"\]', bloco):
        falas.append((quem, sufixo, texto))
    # história: [quem, texto, histN_M]
    bloco = src.split("const HISTORIA")[1].split("const ENTRADAS")[0]
    for quem, texto, sufixo in re.findall(r'\["(\w+)","([^"]+)","(hist\d_\d)"\]', bloco):
        falas.append((quem, sufixo, texto))
    # sem duplicados (mesmo arquivo)
    vistos, unicas = set(), []
    for f in falas:
        if (f[0], f[1]) not in vistos:
            vistos.add((f[0], f[1])); unicas.append(f)
    return unicas

def main():
    from piper import PiperVoice
    from piper.config import SynthesisConfig
    vdir = os.environ.get("PIPER_VOICES_DIR", "/tmp/piper")
    vozes = {n: PiperVoice.load(os.path.join(vdir, f"pt_BR-{n}-medium.onnx"))
             for n in ("faber", "cadu")}
    falas = coletar_falas()
    if len(sys.argv) > 1:  # filtro opcional: só sufixos contendo o texto
        falas = [f for f in falas if any(a in f[1] for a in sys.argv[1:])]
    print(len(falas), "falas para gerar")
    for cid, sufixo, texto in falas:
        perfil = PERFIL_EXCALIBUR if cid == "excalibur" else PERFIL[cid]
        gritado = sufixo in ("especial", "ultimate", "dor", "dialogo1")
        cfg = SynthesisConfig(length_scale=0.92 if gritado else 1.0,
                              noise_scale=0.62, noise_w_scale=0.85,
                              sentence_silence=0.12)
        buf = io.BytesIO()
        with wave.open(buf, "wb") as wf:
            vozes[perfil[0]].synthesize_wav(texto, wf, syn_config=cfg)
        buf.seek(0)
        with wave.open(buf, "rb") as wf:
            sr_in, n = wf.getframerate(), wf.getnframes()
            x = np.frombuffer(wf.readframes(n), dtype=np.int16).astype(np.float64) / 32768
        y = pos_voz(x, sr_in, perfil, gritado=gritado)
        if cid == "excalibur":
            y = eco_metalico(y)
        dur = save(os.path.join(VOZES, f"{cid}_{sufixo}.wav"), y, peak=0.89)
        print("voz", cid, sufixo, round(dur, 2), "s")

if __name__ == "__main__":
    main()
