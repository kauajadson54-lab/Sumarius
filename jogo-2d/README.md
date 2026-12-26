# Sumarius 2D — Lendas de Hogwarts (v3.7)

Jogo de **luta 2D** estilo *Z Legends* com personagens de Harry Potter batalháveis,
feito em Godot 4.3 (OpenGL Compatibility) para Android.

> **Aviso:** jogo de fã, **não comercial e não oficial**, sem nenhuma ligação com
> os detentores dos direitos de Harry Potter. Toda a arte (sprites, retratos,
> cenários) e todos os sons são **originais, gerados por código** — nenhum
> sprite, áudio ou texto oficial foi copiado. As falas da história e as frases
> de entrada/vitória foram escritas para este projeto.

## Novidades da v3.7 — sprites novos, Rei Arthur, diálogos e Codex

- **Sprites novos do zero para todos os 26 lutadores**
  (`tools/gerar_sprites_v37.py`, arte original por código): folha de
  **42 frames** de 192×256 por personagem — idle respirando (4), andar (6),
  dash (2), pulo subindo/caindo, **ataques leves 1–5 distintos** (preparação
  + golpe), pesado, especial, ultimate, defesa, defesa perfeita, apanhando
  leve/forte, caído, levantando, K.O., vitória, entrada e **falando**
  (boca e gesto). Pixel art nítida (grade 96×128 ampliada com NEAREST),
  identidade forte de cada um (cachecol, óculos, barba, chapéu, orelhas do
  Dobby, olho mágico do Moody, cobra do Voldemort...) e **retratos refeitos**
  com fundo temático e moldura dourada.
- **Rei Arthur, personagem novo (#26)**: armadura prateada/dourada, capa
  vermelha, coroa e a Excalibur na mão. Stats fortes e equilibrados
  (625 de vida, poder 69, magia 76), especiais **Corte Sagrado** (onda de
  luz) e **Julgamento do Rei** (estocada luminosa que avança), ultimate
  **Excalibur, Liberte-se** com a fala dela. Entrada própria: portal de luz
  com a Excalibur voando até ele. **8.000 moedas** na Loja ou pelo ADMIN.
- **Excalibur EXCLUSIVA do Arthur**: nenhum outro lutador a empunha, seja
  jogador ou IA em qualquer dificuldade. Com o Arthur ela flutua ao lado,
  corta no finalizador/pesado, gira no parry, avança na perseguição, entra
  no ultimate (+18% e corte de luz) e fala com voz/balão. No menu ela segue
  como mascote (toque = apresentação).
- **Excalibur chata e superior com outras armas**: necessidade constante de
  se achar melhor que varinhas/espadas/cajados — debocha no diálogo
  ("um graveto com pretensão"), quando o oponente usa especial ("trouxe um
  brinquedo para enfrentar uma lenda"), se gaba ao cortar, fica emburrada
  e cobra ser lembrada como a maior. Engraçada de tão chata, leal ao
  Arthur acima de tudo, com cooldown anti-spam.
- **Diálogos em turnos antes de cada luta**: os dois lutadores conversam
  (2–4 falas alternadas, balão + voz + animação de falar; toque avança,
  botão pula; ligue/desligue na seleção ou nas Configurações).
  **Rivalidades** têm falas próprias (Harry×Draco, Harry×Voldemort,
  Dumbledore×Voldemort, Snape×Harry, Arthur×Excalibur se metendo,
  Arthur×Dumbledore, Dobby×Lucius, Neville×Bellatrix e mais); os demais
  pares usam as provocações do Codex. **História** com diálogos melhorados
  e voz em todas as falas dos 6 capítulos.
- **📖 CODEX** no menu principal: enciclopédia detalhada com página de cada
  um dos 26 lutadores (retrato, título, história, stats, especiais/ultimate
  descritos, falas marcantes, rivalidades), página especial do **Rei
  Arthur e da Excalibur** (personalidade, assinatura, lenda), **cenários**
  com descrição (toque para escolher) e lista de **golpes/feitiços**.
- **Botões novos e organizados**: menu com hierarquia clara (Batalha em
  destaque, grade de modos, Multiplayer/Configurações, ADMIN visível),
  seleção/loja/história/configurações consistentes (voltar, diálogos
  ligar/desligar) e **HUD de luta agrupado** (MOVER à esquerda; grade 3×2
  à direita: mana/especial/pesado e ultimate/defesa/ataque, com legendas),
  mantendo o HUD limpo e os gestos da v3.5.
- Vozes novas geradas com Piper TTS pt-BR (CC0): Arthur, diálogos,
  rivalidades, História e falas novas da Excalibur
  (`tools/gerar_vozes_v37.py`, `tools/gerar_vozes_excalibur.py`).

## Novidades da v3.6 — Excalibur, a lâmina que escolhe reis

- **Companheira realista e falante**: a Excalibur (folha de sprites realista
  em `assets/excalibur/`, frames 384×384, 6 animações) flutua ao lado do
  seu bruxo em todas as lutas — **já vem desbloqueada e ligada** ("ela
  escolheu você"); ligue/desligue no botão **🗡️ EXCALIBUR** da tela de
  seleção, no card dela na **Loja** ou no painel **ADMIN**. A preferência
  fica salva.
- **Ela luta junto**: corta com dano bônus no finalizador do combo de 5
  golpes e no golpe pesado, gira e empurra o oponente na **defesa
  perfeita**, avança na **perseguição** (estocada) e entra no **ultimate**
  com animação de carga, corte de luz atravessando a tela e +18% de dano.
  Tem cooldown próprio para não quebrar o equilíbrio. Nas dificuldades
  **Difícil/Lendário**, o oponente também tem a Excalibur dele (violeta).
- **Ela fala** (balão + voz feminina grave com eco metálico, gerada com
  Piper TTS de voz CC0 — `tools/gerar_vozes_excalibur.py`; personalidade e
  falas em `assets/excalibur/personalidade.md`): ao despertar, no início
  da batalha, em combo ÓTIMO+, no parry ("Previsível."), ao apanhar forte,
  no especial (com ciúme ocasional da varinha), no ultimate, na vitória,
  na derrota e se você ficar parado. Sem spam: cooldown entre falas e o
  volume segue o ajuste de Vozes. No **menu**, ela flutua ao lado do logo:
  toque nela para ouvir a apresentação ("Eu sou Excalibur. E eu escolhi
  você.").

## Novidades da v3.5 — combate refeito

- **Responsividade**: buffer de inputs (apertar um pouco antes guarda o
  comando), cancelamentos (combo conectado cancela em especial/dash/
  teleporte), startup/recuperação mais rápidos, virar de lado instantâneo,
  dash com i-frames curtos e dash aéreo, pulo duplo com controle aéreo,
  queda rápida (🛡/⬇ no ar) e perseguição (dash de longe ataca ao chegar).
- **Combos de verdade**: cadeia de 5 golpes leves com finalizador que lança,
  pesado que quebra a defesa parcialmente, ataque aéreo (descendo vira
  spike), levantar atacando (👊 caído), juggle com dano decrescente,
  wall bounce nas bordas, contador com dano total e ranking de combo
  (BOM/ÓTIMO/INSANO/LENDÁRIO) com bônus de moedas.
- **Defesa e contra-ataque**: chip damage pequeno e empurrão ao defender,
  **defesa perfeita** (🛡 no instante do golpe: sem dano, câmera lenta e
  janela de contra-ataque), contra-ataque ao acertar durante o startup ou
  a carga de mana do oponente, **agarrão** (🛡+👊, ignora defesa) e
  **teleporte/Aparição** (direção+🛡, 12 de mana, i-frames).
- **Magia melhor**: projéteis com velocidade/trajetória próprias (reto,
  seno, arco, perseguidor leve), **feitiços opostos se anulam** no meio,
  ultimate atravessa especial perdendo força e **ult × ult vira duelo de
  feixes** (aperte 👊 para empurrar). Especiais com funções distintas:
  dano, controle (atordoa/lentidão/desarma/levita/drena), cura, buff de
  poder e rajada múltipla. Ultimate tem mira no ponto atual — dá para
  esquivar com dash/pulo/teleporte durante a cutscene. Mana ganha ao
  acertar, apanhar e defender; carregar é rápido, mas vulnerável.
- **Impacto**: hitstop proporcional, flash no atingido, números de dano
  legíveis, câmera suave que aproxima e segue a ação, câmera lenta no
  K.O./defesa perfeita/contra-ataque, poeira e marcas de impacto no chão.
- **IA mais inteligente e justa**: defende com parry, esquiva/teleporta de
  projéteis, emenda combos e cancela em especial, pune quem carrega mana
  parado, agarra quem só defende, recua para carregar e usa ultimate com
  critério; dano da IA calibrado por dificuldade (Fácil acessível,
  Lendário desafiador sem trapaça). Assistência do aliado só em momento
  oportuno. Equilíbrio dos 25 lutadores revisado.
- **Treino melhor**: pausa ⏸ mostra a lista completa de comandos/combos,
  boneco configurável (parado/defende/ataca), dano do combo no HUD e
  contador de FPS opcional na pausa.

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

Celular (touch), HUD limpo estilo Z Legends:
- Esquerda: **◀ ▶** mover (2 toques = dash/perseguição), **⬆** pulo duplo.
- Direita: **👊** combo ×5 (segurar ou ⬆+👊 = sopro), **💥** pesado,
  **Z** especial 1 (segurar = rajada, ⬆+Z = especial 2), **Z⚡** ultimate,
  **🛡️** defesa (no instante certo = defesa perfeita; no ar = queda rápida),
  **🔋** carregar mana. **🛡+👊** = agarrão, **direção+🛡** = teleporte,
  tocar no ícone do banco = trocar de personagem, **⏸** pausa com comandos.

PC (teste): setas/WASD movem e pulam, J ataque, K/X pesado, L/C dash,
F/G sopro, R/H rajada (segurar), U/V carregar, I/B especial 1, O/N especial 2,
P/M ultimate, S/Shift defesa, E/Q agarrão, direção+S teleporte, T trocar.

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
versão **3.5 (code 9)**. Para teste, exporte APK debug assinado com sua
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
