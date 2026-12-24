# Sumarius 2D — Lendas de Hogwarts (v3.4)

Jogo de **luta 2D** estilo *Z Legends* com personagens de Harry Potter batalháveis,
feito em Godot 4.3 (OpenGL Compatibility) para Android.

> **Aviso:** jogo de fã, **não comercial e não oficial**, sem nenhuma ligação com
> os detentores dos direitos de Harry Potter. Toda a arte (sprites, retratos,
> cenários) e todos os sons são **originais, gerados por código** — nenhum
> sprite, áudio ou texto oficial foi copiado. As falas da história e as frases
> de entrada/vitória foram escritas para este projeto.

## Novidades da v3.4

- **Menus refinados no estilo arcade da série Z Legends** (referência de
  estilo/layout; arte 100% original, sem copiar UI/sprites de nenhum jogo):
  menu principal com fundo vivo (faixas diagonais, faíscas flutuantes, auras
  atrás dos bruxos em idle), logo em camadas com sombra, painel central,
  moedas/vitórias com ícones desenhados e hierarquia clara de modos.
- **Botões novos** (`tools/gerar_ui_graficos_v34.py` gera `assets/ui/`):
  placas com degradê vivo, brilho superior, borda clara/dourada e sombra,
  texto em caixa alta com contorno e **ícone desenhado** por modo (espadas,
  livro, troféu, alvo, loja, engrenagem, globo, chave inglesa do ADMIN);
  efeito de apertar (escala + brilho) e som. Seleção/loja/configurações/
  história/lobby/chave no mesmo padrão: faixas de título, painéis com moldura
  e gloss, grade de retratos com foco pulsante, prévia com pedestal e aura da
  cor do personagem, barras de atributos segmentadas com brilho, moldura em
  todas as miniaturas de cenário, sliders e campos de texto estilizados e
  **transição rápida** ao trocar de tela.
- **HUD de luta estilo Z Legends**: botões circulares com degradê, anel claro
  e **ícones desenhados** (punho, explosão, escudo, energia, raio, setas) no
  lugar dos emojis, mantendo o HUD limpo (essenciais + gestos); barras de
  vida/mana chanfradas com divisões de segmento, brilho e gema na ponta;
  timer central em medalhão; combo "N HITS!" sobre placa arcade.
- **Gráficos com acabamento mais vibrante**: sprites/retratos/cenários
  regenerados com saturação/contraste maiores, contorno reforçado e luz
  ambiente/vinheta nos cenários (pixel nítido *nearest*, personagens no mesmo
  tamanho da v3.3); partículas ambientes em duas camadas, aura mais densa e
  clarão de estrela nas explosões.
- Mantém: tela cheia imersiva, botão ADMIN visível (senha), 25 lutadores,
  modos, história, loja, save, torneio multiplayer e sons/vozes pt-BR.

## Novidades da v3.3

- **Tela cheia de verdade**: em telas 19.5:9/20:9 o jogo usa a largura toda
  (sem bordas pretas): menus centralizados, cenário cobrindo tudo, HUD de luta
  ancorado nas bordas reais e arena mais larga.
- **Botão 🛠️ ADMIN visível** já na tela inicial (as funções continuam atrás da
  senha do desenvolvedor).
- **Personagens menores** (proporção de jogo de luta 2D) com mais cenário
  visível; alcance, velocidades e IA reajustados.
- **Gráficos refeitos** (`tools/gerar_graficos_v33.py`): pixel art mais fina e
  detalhada, olhos anime maiores, cabelo em pontas, cel-shading, cenários
  vibrantes e VFX de aura/feixe/explosão reforçados.
- **Sons reais** (`tools/gerar_sons_reais.py`, detalhes em
  `tools/SONS_LICENCAS.md`): falas inteligíveis em pt-BR geradas com
  **Piper TTS** (MIT) e vozes **pt_BR-faber-medium**/**pt_BR-cadu-medium**
  (**CC0**), com pitch/timbre/velocidade variados por personagem; efeitos
  refeitos por síntese física (impacto com peso, explosão com subgrave,
  whoosh, sino de bronze, torcida) e música orquestral original em camadas.
  Nenhum som ou voz de filme/jogo foi usado.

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
- **Sons**: falas reais em pt-BR (Piper TTS, vozes CC0), música orquestral
  de menu e de batalha em loop, feitiços,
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
tools/gerar_ui_graficos_v34.py  # UI arcade (assets/ui) + acabamento gráfico v3.4
assets/sprites/        # spritesheets 19 frames de 192x256 por personagem
assets/portraits/      # retratos 320x320 para seleção, VS e cutscenes
assets/stages/         # 8 cenários 1920x1080 em 3 camadas (_mid/_fg p/ parallax)
assets/audio/          # músicas e efeitos sintetizados (.wav)
assets/ui/             # placas, botões circulares e ícones desenhados (v3.4)
```

Para regenerar os assets: `python3 tools/gerar_assets.py` (requer Pillow).
Depois abra o projeto no Godot para importar.

## Exportar APK

Godot 4.3 → Project → Export → Android (preset em `export_presets.cfg`,
coberto pelo `.gitignore`): package `com.jadsom.sumarius`, arm64-v8a,
versão **3.4 (code 8)**. Para teste, exporte APK debug assinado com sua
keystore de debug; nunca commite keystores.

## Novidades da v3.2

- **HUD limpo**: só os botões essenciais, menores e transparentes, só com
  ícone. Esquerda: **◀ ▶** (toque duplo = dash) e **⬆** pulo. Direita:
  **👊** ataque (segurar ou ⬆+👊 = sopro), **💥** pesado, **Z** especial
  (segurar = rajada, ⬆+Z = especial 2), **Z⚡** ultimate, **🛡️** defesa,
  **🔋** carregar mana. Trocar de personagem = tocar no ícone do banco no
  topo. Barras mais finas, combo só aparece com 3+ hits e os botões
  esmaecem durante entrada/cutscene/K.O.
- **Pixel art de verdade**: sprites, retratos e cenários em grade de pixels
  baixa ampliada com filtro *nearest* (sem borrão), paleta limitada e
  contorno preto — visual pixelado nítido estilo Z Legends 3.
- **Falas nos personagens**: cada lutador tem voz sintetizada própria
  (grave/aguda conforme o personagem) na entrada, ao conjurar especial e
  ultimate, ao apanhar forte, na vitória e na derrota, com balão/legenda.
  Volume das vozes nas Configurações.
- **VFX**: círculos mágicos girando ao carregar/ultimate, anéis de choque,
  linhas de velocidade, rastro de varinha, explosão de luz no K.O. e sons
  novos (sino de torneio, torcida, carga crescente, explosão, feixe).
- **Painel do desenvolvedor** (só para o dono do jogo): segure o logo no
  menu por 2 segundos ou toque no ⚙ discreto do canto e digite a senha
  (constante `SENHA_DEV` em `scripts/main.gd`, troque pela sua). Tem
  desbloquear todos, +10.000 moedas, zerar save, modo deus, mana infinita,
  dano x5, qualquer personagem/cenário, velocidade do jogo, FPS, pular
  capítulo da história e testar VFX/sons/falas.
- **Torneio Multiplayer**: crie uma sala (você vira anfitrião, porta UDP
  7777) ou entre pelo IP do anfitrião. Lobby com jogadores, personagem de
  cada um e chat (texto + mensagens rápidas); chaveamento automático de
  4 ou 8 vagas (completa com IA se faltar gente), resultados sincronizados
  e **duelos humano × humano com netplay host-autoritativo** (o cliente
  envia os comandos, o anfitrião simula e sincroniza posição/vida/mana/
  poses/projéteis). Lutas humano × IA acontecem no aparelho do humano e o
  resultado volta para a chave.
  **Limites de rede:** pensado para a **mesma Wi-Fi**; pela internet é
  preciso redirecionar a porta **UDP 7777** no roteador do anfitrião (ou
  usar VPN). O netplay é simples (sem rollback): em rede lenta pode haver
  atraso visual no cliente.
