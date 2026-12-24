# Sons do Sumarius 2D v3.3 — origens, método e licenças

Nenhum som, voz ou música de filme/jogo foi usado. Tudo é síntese original
ou TTS com voz de licença livre, gerado por `tools/gerar_sons_reais.py`.

## Vozes (`assets/vozes/*.wav`, 150 arquivos)
- Ferramenta: **Piper TTS** via `pip install piper-tts` (o binário antigo
  2023.11.14-2 do GitHub não lê as vozes atuais — erro de fonema; o pacote
  pip atual lê). Piper é **MIT** (github.com/rhasspy/piper).
- Vozes base (repositório oficial huggingface.co/rhasspy/piper-voices):
  - `pt_BR-faber-medium` — dataset OHF-Voice, licença **CC0**
    (MODEL_CARD da voz: "License: CC0").
  - `pt_BR-cadu-medium` — dataset OHF-Voice, licença **CC0** (idem).
  - Não há voz feminina pt-BR no repositório (só cadu/edresson/faber/jeff,
    masculinas); personagens femininas usam pitch +4 a +8 semitons +
    equalização, o que aproxima timbre feminino sem ser uma atriz real.
- Textos: frases de `FRASES`/`FRASES_PADRAO` de `scripts/data.gd`
  (entrada/vitória), nome do especial (índice 8) e do ultimate (índice 10)
  gritados, frase de derrota inventada por personagem e interjeição de dor.
- Variação por personagem: voz base (faber/cadu), pitch (−6 a +9 semitons),
  velocidade (time-stretch WSOLA), EQ de brilho/grave, compressão suave
  (tanh), reverb de sala gerado por convolução, pico normalizado a −1 dB,
  44100 Hz mono 16-bit. Tabela completa em `PERFIL` no gerador.
- Limite honesto: são 2 vozes base variadas por pitch/EQ, não 25 dubladores;
  a pronúncia de nomes em inglês (ex.: "Expelliarmus", "Bat-Bogey Hex") segue
  a fonética pt-BR do Piper.

## Efeitos (`assets/audio/*.wav`, 20 SFX)
Síntese física original em numpy/scipy: ruído filtrado em camadas,
transientes, subgrave com pitch-drop, parciais inarmônicos (sinos/metal),
formantes (grito), convolução com IR de sala gerada, saturação suave.
Sem samples externos. Licença: código e sons originais do projeto.

## Música (`musica_menu.wav`, `musica_batalha.wav`)
Composição original (Ré menor; menu lento com cordas em naipe com vibrato,
coro com formantes e arpejo de piano; batalha com ostinato de cordas,
metais, percussão orquestral). Não copia trilha de filme. Loops com
crossfade nas pontas.

## Regenerar
```bash
pip install piper-tts numpy scipy
# baixar as vozes CC0 para /tmp/piper (ou PIPER_VOICES_DIR):
#   https://huggingface.co/rhasspy/piper-voices/resolve/main/pt/pt_BR/faber/medium/pt_BR-faber-medium.onnx (+ .json)
#   https://huggingface.co/rhasspy/piper-voices/resolve/main/pt/pt_BR/cadu/medium/pt_BR-cadu-medium.onnx (+ .json)
PIPER_VOICES_DIR=/tmp/piper python3 tools/gerar_sons_reais.py
# opcoes: --so-sfx | --so-musica | --so-vozes
```
