# Sumarius 2D — Lendas de Hogwarts

Jogo de **luta 2D** estilo *Z Legends 3* com personagens de Harry Potter batalháveis,
feito em Godot 4.3 (OpenGL Compatibility) para Android.

> **Aviso:** jogo de fã, **não comercial e não oficial**, sem nenhuma ligação com
> os detentores dos direitos de Harry Potter. Toda a arte (sprites, retratos,
> cenários) e todos os sons são **originais, gerados por código** — nenhum
> sprite, áudio ou texto oficial foi copiado. As falas da história foram
> escritas para este projeto.

## O jogo

- **25 lutadores**: Harry, Ron, Hermione, Ginny, Luna, Neville, Draco, Cedric,
  Fred, George, Dobby, Sirius, Lupin, McGonagall, Hagrid (tanque), Moody,
  Umbridge, Lucius, Bellatrix, Snape, Tom Riddle jovem, Dumbledore jovem,
  Dumbledore, Voldemort e **Harry, Mestre da Morte** (forma suprema).
  Cada um tem vida/velocidade/poder/magia próprios, 2 feitiços especiais e
  1 ultimate nomeados (Expelliarmus, Expecto Patronum com cervo, Sectumsempra,
  Avada Kedavra só de Voldemort/Bellatrix etc.).
- Começa com **Harry e Ron**; o resto desbloqueia na **Loja** com moedas ganhas
  lutando. Save local em JSON (moedas, desbloqueios, história, configurações).
- **8 cenários**: Pátio de Hogwarts, Salão Principal, Floresta Proibida, Campo
  de Quadribol, Hogsmeade, Câmara Secreta, Ministério da Magia e Lago Negro.
- **Modos**: Batalha Livre 1v1/2v2/3v3 (equipes com troca/tag e assistência do
  aliado), Sobrevivência, Torneio (4 lutas), Treino e **História** com 6
  capítulos e cutscenes de diálogo antes/depois das lutas.
- **Luta**: andar, pulo duplo mágico, dash/perseguição, defesa com escudo,
  combo leve, ataque pesado, carregar mana segurando o botão (com aura),
  especiais com custo de mana e **ultimate com cutscene** (retrato grande +
  nome do feitiço). Projéteis com rastro, partículas, números de dano,
  contador de combo, timer, K.O. em câmera lenta e tela de vitória com moedas.
- **IA** em 4 dificuldades (Fácil, Normal, Difícil, Lendário): aproxima,
  ataca, defende, carrega mana e usa especial/ultimate.
- **Sons sintetizados**: música de menu e de batalha em loop, feitiços,
  impactos, defesa, ultimate, K.O., moedas e vitória. Volumes nas Configurações.

## Controles

Celular (touch): direcional ◀ ▶ ⬆ à esquerda; à direita ATQ, PESADO, DASH,
CARREGAR (segurar), ESP 1, ESP 2, DEFESA (segurar), ULTIMATE (mana cheia) e
TROCAR (tag, nos modos de equipe).

PC (teste): setas/WASD movem e pulam, J/Z ataque, K/X pesado, L/C dash,
U/V carregar, I/B especial 1, O/N especial 2, P/M ultimate, S/Shift defesa,
T trocar.

## Estrutura

```
project.godot          # Godot 4.3, OpenGL Compatibility, paisagem
main.tscn              # cena mínima
scripts/main.gd        # jogo inteiro: menus, luta, IA, modos, loja, cutscenes
scripts/data.gd        # elenco (25), cenários e capítulos da história
tools/gerar_assets.py  # gera sprites, retratos, cenários e áudios originais
assets/sprites/        # spritesheets pixel-art por personagem (8 poses)
assets/portraits/      # retratos para seleção e cutscenes
assets/stages/         # 8 cenários 2D
assets/audio/          # músicas e efeitos sintetizados (.wav)
```

Para regenerar os assets: `python3 tools/gerar_assets.py` (requer Pillow).
Depois abra o projeto no Godot para importar.

## Exportar APK

Godot 4.3 → Project → Export → Android (preset em `export_presets.cfg`,
coberto pelo `.gitignore`): package `com.jadsom.sumarius`, arm64-v8a,
versão 3.0 (code 4). Para teste, exporte APK debug assinado com sua keystore
de debug; nunca commite keystores.
