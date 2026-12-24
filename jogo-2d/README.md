# Sumarius 2D — Lendas de Hogwarts (v3.1)

Jogo de **luta 2D** estilo *Z Legends 3* com personagens de Harry Potter batalháveis,
feito em Godot 4.3 (OpenGL Compatibility) para Android.

> **Aviso:** jogo de fã, **não comercial e não oficial**, sem nenhuma ligação com
> os detentores dos direitos de Harry Potter. Toda a arte (sprites, retratos,
> cenários) e todos os sons são **originais, gerados por código** — nenhum
> sprite, áudio ou texto oficial foi copiado. As falas da história e as frases
> de entrada/vitória foram escritas para este projeto.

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
- **8 cenários em 3 camadas com parallax** (fundo, meio e frente): Pátio de
  Hogwarts, Salão Principal, Floresta Proibida, Campo de Quadribol, Hogsmeade,
  Câmara Secreta, Ministério da Magia e Lago Negro — com partículas ambientes
  (velas, vaga-lumes, folhas, neve, poeira mágica).
- **Modos**: Batalha Livre 1v1/2v2/3v3 (equipes com troca/tag e assistência do
  aliado), Sobrevivência, Torneio (4 lutas), Treino e **História** com 6
  capítulos e cutscenes de diálogo antes/depois das lutas.
- **Apresentação estilo Z Legends 3**: menu arcade com logo animado e bruxos
  em idle dos lados; seleção com grade de retratos + prévia grande animada com
  stats e feitiços, miniaturas de cenário e popup de dificuldade; loja com o
  mesmo destaque; **tela VS** com retratos deslizando; **animação de entrada**
  por grupo (aparatação girando, voo de vassoura, chamas de fênix, fumaça
  negra, salto com poeira) com frase em balão, "PRONTOS..." e "LUTEM!";
  membro do banco entra rápido após K.O. (treino pula VS/entrada longa).
- **Luta**: andar, pulo duplo mágico, dash/perseguição com afterimages,
  **sopro** que empurra o oponente, **rajada mágica contínua** (segurar,
  gasta mana aos poucos), defesa com escudo, combo leve em 3 poses, ataque
  pesado, carregar mana segurando o botão (aura com partículas e tremor),
  especiais com custo de mana e **ultimate com cutscene** (tela escurece,
  retrato grande, feixe grosso + projétil gigante). HUD com barras de vida
  chanfradas e dano atrasado em branco, mana segmentada em blocos que brilha
  cheia, timer central, ícones do banco, combo "N HITS!" com pop e pausa de
  verdade (continuar/reiniciar/menu). K.O. com flash, câmera lenta, voo com
  quiques e poeira, pose deitado com estrelinhas, vencedor em pose de vitória
  com frase e tela de resultado com retrato grande e moedas.
- **IA** em 4 dificuldades (Fácil, Normal, Difícil, Lendário): aproxima,
  ataca, defende, carrega mana, usa sopro, rajada, especial e ultimate.
- **Sons sintetizados**: música de menu e de batalha em loop, feitiços,
  impactos, defesa, ultimate, K.O., moedas e vitória. Volumes nas Configurações.

## Controles

Celular (touch), layout estilo Z Legends 3:
- Esquerda: setas **◀ ▶** embaixo, **⬆ PULO** acima entre elas,
  **💨 SOPRO** (empurrão) e **🎯 DASH** (perseguição) acima do direcional.
- Direita: **👊 ATQ** grande no canto inferior, **✨ LEVE** (especial 1),
  **💥 PESADO**, **🔥 RAJADA** (segurar), **Z HAB.** (especial 2),
  **Z⚡ ULT** (mana cheia), **🛡️ DEFESA** (segurar), **🔋 CARREGAR** (segurar)
  e **🔄 TROCAR** (tag, nos modos de equipe). **⏸** no topo pausa a luta.

PC (teste): setas/WASD movem e pulam, J/Z ataque, K/X pesado, L/C dash,
F/G sopro, R/H rajada (segurar), U/V carregar, I/B especial 1, O/N especial 2,
P/M ultimate, S/Shift defesa, T trocar.

## Estrutura

```
project.godot          # Godot 4.3, OpenGL Compatibility, paisagem
main.tscn              # cena mínima
scripts/main.gd        # jogo inteiro: menus, VS/entradas, luta, IA, modos, loja, cutscenes
scripts/data.gd        # elenco (25), cenários, história, frases e tipos de entrada
tools/gerar_assets.py  # gera sprites, retratos, cenários e áudios originais
assets/sprites/        # spritesheets 19 frames de 192x256 por personagem
assets/portraits/      # retratos 320x320 para seleção, VS e cutscenes
assets/stages/         # 8 cenários 1920x1080 em 3 camadas (_mid/_fg p/ parallax)
assets/audio/          # músicas e efeitos sintetizados (.wav)
```

Para regenerar os assets: `python3 tools/gerar_assets.py` (requer Pillow).
Depois abra o projeto no Godot para importar.

## Exportar APK

Godot 4.3 → Project → Export → Android (preset em `export_presets.cfg`,
coberto pelo `.gitignore`): package `com.jadsom.sumarius`, arm64-v8a,
versão **3.1 (code 5)**. Para teste, exporte APK debug assinado com sua
keystore de debug; nunca commite keystores.
