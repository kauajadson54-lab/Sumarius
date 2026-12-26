#!/usr/bin/env python3
"""Vozes da Excalibur (v3.6) — Piper TTS pt-BR (voz CC0 faber) com pitch
feminino nobre, ritmo solene e eco metalico suave, como se a voz viesse
de dentro do aco. Falas oficiais de assets/excalibur/personalidade.md.

Uso:
  pip install piper-tts numpy scipy
  PIPER_VOICES_DIR=/tmp/piper python3 tools/gerar_vozes_excalibur.py
"""
import io, os, sys, wave
import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from gerar_sons_reais import SR, VOZES, pos_voz, save, bp_fft, reverb, ir_sala

# (voz base, pitch semitons, velocidade, brilho dB, grave dB):
# feminina grave e imponente a partir da voz masculina CC0
PERFIL_EXCALIBUR = ("faber", 4, 0.94, 2, 1)

FALAS = {
    "despertar": "Eis-me, meu portador. Não me decepcione.",
    "batalha": "Que venham. Eu já cortei coisas piores que isso.",
    "corte": "Corte limpo!",
    "combo": "Ótimo, meu rei. Continue assim.",
    "previsivel": "Previsível.",
    "dor": "Isso... foi um arranhão. Não se acostume.",
    "especial": "Luz da lâmina, guie meu fio!",
    "ultimate": "Pelo rei que um dia fui... EXCALIBUR, LIBERTE-SE!",
    "vitoria": "Como esperado. A lenda continua — com você.",
    "derrota": "Levante-se... um rei não termina assim. Eu espero.",
    "ociosa": "Está me admirando ou vai me usar? Não tenho pressa. Tenho séculos.",
    "ciume": "Outra arma? Veremos quem você chama quando o perigo chegar.",
    # traço chato/superior com outras armas (pedido do Jadsom)
    "chata_varinha": "Isso aí? Um graveto com pretensão. Eu já cortei dragões, querido.",
    "chata_brinquedo": "Que fofo. Ele trouxe um brinquedo para enfrentar uma lenda.",
    "chata_graveto": "Ah, claro. Use o graveto. Eu fico aqui, sendo eterna, esperando.",
    "chata_elogio": "Bonita? Bonita sou eu. Ela é... funcional. Como uma colher.",
    "chata_comparando": "Existem armas famosas. E existe eu. Não confundam as categorias.",
    "chata_cortou": "Viu? É assim que uma arma de verdade trabalha. Anotem.",
    "chata_emburrada": "Não estou com ciúme. Estou decepcionada. É diferente. É pior.",
}

def eco_metalico(x):
    """Eco curto filtrado (comb) + reverb de sala: voz dentro do aco."""
    y = x.copy()
    for atraso_ms, ganho in [(47, 0.20), (83, 0.13), (131, 0.08)]:
        d = int(atraso_ms / 1000 * SR)
        eco = np.zeros_like(x)
        eco[d:] = x[:-d] * ganho
        y = y + bp_fft(eco, 700, 5200)
    return reverb(y, 0.22, ir_sala(0.9, 4.2, 0.55))

def main():
    from piper import PiperVoice
    from piper.config import SynthesisConfig
    vdir = os.environ.get("PIPER_VOICES_DIR", "/tmp/piper")
    voz = PiperVoice.load(os.path.join(vdir, "pt_BR-faber-medium.onnx"))
    for tipo, texto in FALAS.items():
        cfg = SynthesisConfig(
            length_scale=0.9 if tipo in ("corte", "previsivel", "ultimate") else 1.02,
            noise_scale=0.6, noise_w_scale=0.85, sentence_silence=0.14)
        buf = io.BytesIO()
        with wave.open(buf, "wb") as wf:
            voz.synthesize_wav(texto, wf, syn_config=cfg)
        buf.seek(0)
        with wave.open(buf, "rb") as wf:
            sr_in, n = wf.getframerate(), wf.getnframes()
            x = np.frombuffer(wf.readframes(n), dtype=np.int16).astype(np.float64) / 32768
        y = pos_voz(x, sr_in, PERFIL_EXCALIBUR, gritado=tipo in ("ultimate", "corte"))
        y = eco_metalico(y)
        dur = save(os.path.join(VOZES, f"excalibur_{tipo}.wav"), y, peak=0.89)
        print("excalibur", tipo, round(dur, 2), "s")

if __name__ == "__main__":
    main()
