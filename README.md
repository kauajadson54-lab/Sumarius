# Sumarius v2.0 — RPG de Ação de Magia (Godot 4 / OpenGL no Android)

RPG de ação em terceira pessoa para celular, mundo aberto 3D expandido,
magia elemental, sistema de Honra (-100 a +100), grimório com 120 magias,
5 áreas de dominação, facções rivais, zonas seguras, NPCs, chefe dragão,
trilha sonora completa, multiplayer ENet e painel admin do desenvolvedor.
O APK passa de 100 MB de conteúdo real: texturas de alta resolução
(2048px + normal maps em `assets/textures/`) e áudio sintetizado
(músicas, ambientes e efeitos em `assets/audio/`), gerados pelos scripts
`gerar_texturas.py` e `gerar_audio.py` que acompanham os assets.

> **OpenGL (troca pedida pelo desenvolvedor):** a partir da v1.1 o jogo usa o
> renderizador **GL Compatibility**, que no Android roda sobre **OpenGL ES 3.0**
> (antes era Mobile/Vulkan). OpenGL ES funciona em mais aparelhos e o visual foi
> reforçado com texturas procedurais, iluminação, névoa e partículas. O documento
> [`docs/ARQUITETURA_VULKAN.md`](docs/ARQUITETURA_VULKAN.md) fica como registro
> histórico/projeto futuro de engine própria — não é o renderizador atual.

## Expansão v2.0

- **Zonas seguras** (cúpula verde + pilares de luz + indicador no HUD e no
  minimapa): **Cidade Principal**, **Aldeia do Lago** e **Santuário dos
  Viajantes**. Nenhum inimigo nasce, entra, persegue ou ataca dentro delas;
  quem chega à borda para e desiste. Dentro, vida e mana regeneram rápido.
- **Inimigos só nas terras selvagens**: acampamentos e zonas de caça na
  Floresta Sombria, Deserto de Vulcan, Montanhas Nevadas, Pântano das
  Brumas, Praia das Conchas e Ruínas Antigas. Novos tipos: **Lobo Sombrio**
  (rápido, em matilha) e **Cultista Arqueiro** (flechas mágicas), além de
  Magos Sombrios, Golens e Espectros refinados.
- **CHEFE — Dragão Ancestral** nas Ruínas Antigas: barra de vida grande no
  HUD, rugido ao despertar, leque de bolas de fogo, sopro de fogo em área,
  asas articuladas e recompensa alta (950 XP / 420 cristais).
- **Mundo muito maior** (640×640) com biomas novos: Floresta Sombria,
  Deserto com pirâmide e oásis, Montanhas Nevadas com cachoeira, Pântano
  das Brumas, Ruínas Antigas com rio de lava, Praia das Conchas com barcos,
  estradas com placas, pontes, mercado, estátuas, cristais gigantes e
  cogumelos luminosos.
- **14 NPCs pacíficos** com nomes e falas (diretor, estudantes, mercadora,
  guardas, curandeira, barda...) andando pelas zonas seguras; chegue perto
  para ver o balão de fala e aperte **Usar** para conversar.
- **Personagens refinados**: dedos, cílios, mechas de cabelo, roupas em
  camadas, bolsas e frasco no cinto, forro da capa, varinha com cabo
  entalhado e gema; aura mágica com shader fresnel que muda com a honra.
- **Texturas 2048px + normal maps** (pedra, tijolo, mármore, madeira,
  casca, telha, grama, caminho, areia, neve, rocha, folhagem, tecido,
  couro, metal, lava e mais), água com shader de ondas/espuma, ciclo
  dia/noite com lanternas acendendo e chuva ocasional com trovão.
- **Áudio completo**: 3 músicas que mudam conforme o lugar (cidade segura /
  exploração / combate), ambientes de dia e de noite, chuva e efeitos de
  conjuração por elemento, impacto, cristal, passos, nível, conquista e
  rugido do chefe. Volumes ajustáveis no Menu.

## O que já funciona no jogo

- **Mundo aberto 3D procedural** (sem assets externos) com texturas de ruído
  (pedra, madeira, telha, grama), céu com nuvens à deriva, névoa de distância,
  lago animado, fonte mágica, lanternas, grama/flores/pedras em MultiMesh e
  poeira mágica ambiente: Escola de Magia (alvos de treino de XP + altares
  morais de Luz/Sombra), Castelo da Aurora, Cidadela de Merlin, Forja de
  Vulcan, Porto das Brumas, vilarejo, lago, floresta e montanhas nevadas.
- **Personagem principal humano e articulado**: rosto (olhos, sobrancelhas,
  nariz, boca), cabelo, diadema, túnica com cinto/faixa/emblema, capa,
  braços e pernas segmentados com botas e varinha na mão. Animação procedural
  de andar/correr, respiração, balanço da capa e gesto ao conjurar. Avatares
  do multiplayer usam o mesmo modelo com cores diferentes.
- **Inimigos pelo mundo** (21, além dos guardiões das áreas): **Magos
  Sombrios** que atiram projéteis roxos, **Golens de Pedra** pesados de corpo
  a corpo e **Espectros** voadores rápidos. Eles patrulham, perseguem quem
  chega perto, atacam com recarga, têm barra de vida sobre a cabeça, dão
  XP/cristais ao morrer e renascem depois de 45s. Todas as magias (projétil,
  área, invocação, ilusão) funcionam contra eles.
- **5 áreas disputadas** com portões que ficam dourados ao conquistar.
  Guardiões ficam **presos dentro das áreas** (os monstros comuns vagam
  pelas estradas e arredores).
  Para dominar: derrote os guardiões e fique dentro da área até 100%.
  Missão contínua: após 90s os guardiões voltam e a área pode ser perdida.
- **Facções**: Ordem da Luz, Cabala de Merlin e Terras de Vulcan, com
  relações que mudam conforme sua honra e conquistas.
- **Honra -100..+100** com títulos: **Arquimago da Luz** (+75..+100),
  **Conjurador de Vulcan** (-25..+74) e **Merlin (Sombra Ancestral)**
  (-100..-26). A honra muda multiplicador de dano (extremos batem mais
  forte), cor da aura e magias exclusivas de alinhamento.
- **Grimório com 120 magias** em 8 categorias (Ataque, Defesa, Cura, Ilusão,
  Invocação, Controle de Área, Mobilidade e Supremo), geradas em
  `scripts/spells.gd` com custo, cooldown, dano e requisito de desbloqueio
  (nível, treino, missão, domínio ou honra). Tela de grimório navegável;
  dezenas são conjuráveis com efeito real (projétil com mira assistida,
  escudo, cura, teleporte curto, distração, invocação que ataca, dano em
  área e supremos).
- **Varinhas especiais** (madeira + núcleo) desbloqueáveis por honra/cristais.
- **HUD touch novo**: cartão do jogador com barras em gradiente (vida, mana,
  XP, honra, domínio), faixa de anúncios, missão atual, **minimapa** com
  áreas e inimigos, joystick desenhado com botão central, mira elegante e
  botões de ação circulares (Conjurar em destaque, Pular, Usar, Magia).
  Arrastar na tela olha ao redor. No PC: WASD + Q/E giram a câmera,
  botão direito do mouse arrasta para olhar, **F** conjura, **R** troca
  magia, **T** interage, **G** grimório, **M** menu, Shift corre, Espaço pula.
- **Progressão**: XP/nível, regeneração natural, save local em JSON
  (`user://sumarius_save.json`), loja de cosméticos com cristais do jogo e
  expansão preparada (ver "Billing" abaixo).
- **Qualidade gráfica** Baixo/Médio/Alto/**Ultra** no Menu (escala de
  resolução, MSAA, sombras, glow). Ultra é o máximo que o aparelho aguentar;
  se esquentar ou travar, baixe para Alto/Médio.
- **Multiplayer ENet** (cliente-servidor/P2P com anfitrião): hospedar ou
  entrar pelo IP, avatares remotos com nome/título sincronizados, anúncio
  global e cura admin via RPC. Limites na seção Multiplayer.
- **Painel admin** protegido por senha: curar, XP, cristais, honra,
  voar, velocidade, mana infinita/modo deus, dia/noite, teleporte às áreas,
  anúncio global e assistência (curar todos no multiplayer).

## Como abrir no Godot do celular (Android)

1. Instale o **Godot Engine** (editor oficial para Android) na Play Store.
2. Baixe/clone este repositório no aparelho (app do GitHub, Termux com
   `git clone`, ou baixe o ZIP e extraia).
3. No Godot, toque em **Importar** e selecione a pasta do projeto
   (a que contém `project.godot`).
4. Abra o projeto e aperte **Play** (▶). O jogo roda em paisagem.
5. Dica: teclado/mouse Bluetooth facilitam muito editar no celular.

No PC é o mesmo: Godot 4.2+ → Importar → Play.

## OpenGL: como garantir que está ativo

- O projeto vem com **renderizador GL Compatibility**
  (`rendering/renderer/rendering_method="gl_compatibility"` no
  `project.godot`). No Android isso usa **OpenGL ES 3.0**, que funciona em
  praticamente qualquer celular atual — foi a troca pedida pelo
  desenvolvedor na v1.1 (antes: Mobile/Vulkan).
- Qualidade **Ultra** no Menu aumenta MSAA/sombras/glow e a distância da
  névoa. Se o aparelho esquentar ou travar, baixe para Alto/Médio — o
  seletor também reduz resolução e desliga sombras/vegetação no Baixo.

## Exportar APK (Android)

1. No Godot (PC ou Android): **Project → Export → Add → Android**.
2. Instale os **export templates** da mesma versão do Godot quando pedido.
3. Configure: package único (ex.: `com.seunome.sumarius`), versão, ícone.
4. Para testar no próprio celular: exporte **APK debug** e instale.
5. Para publicar: gere uma **keystore** sua, exporte **AAB** assinado e
   envie ao Google Play Console. **Nunca** commite a keystore (o
   `.gitignore` já bloqueia `*.keystore`/`*.jks`).
6. `export_presets.cfg` está no `.gitignore` porque pode conter caminhos
   locais da sua keystore; cada desenvolvedor cria o seu preset.

## Multiplayer: como jogar e limites

- Um jogador toca **Menu → Hospedar partida** (porta UDP **7777**).
- Os outros tocam **Menu → Entrar na partida** com o **IP do anfitrião**
  (na mesma rede Wi-Fi, é o IP local, ex.: `192.168.0.10`).
- Pela internet, o anfitrião precisa liberar/redirecionar a porta UDP 7777
  no roteador, ou usar uma VPN de rede virtual entre os aparelhos.
- **Limites honestos desta base**: sincroniza posição/nome/título dos
  avatares e mensagens admin; combate, zonas e progresso ainda são locais
  de cada jogador (não há servidor autoritativo nem anti-cheat). É a base
  cliente-servidor/P2P para evoluir — ver roadmap no doc de arquitetura.

## Painel admin e senha

- Botão **Admin** no HUD → digite a senha do desenvolvedor.
- A senha fica na constante `SENHA_ADMIN` no topo de `scripts/main.gd`,
  marcada como placeholder: **`troque-esta-senha`**.
- **Troque antes de publicar** e não compartilhe a senha real em repositório
  público. Para um jogo publicado de verdade, admin deve ser autenticado no
  servidor — senha no cliente é só para desenvolvimento/testes.

## Loja e billing (preparado, não ativo)

- A loja atual usa **cristais ganhos no jogo** para cosméticos (mantos).
- Para dinheiro real no Android: integrar **Google Play Billing** via plugin
  Android do Godot (GodotGooglePlayBilling) ou loja própria, validando
  recibos num servidor antes de entregar itens. Não coloque chaves de loja
  no repositório. Expansões seguem o mesmo caminho (produto pago → desbloqueio
  validado no servidor).

## Estrutura do projeto

```
project.godot          # GL Compatibility (OpenGL ES 3.0), paisagem
main.tscn              # cena mínima que carrega o script principal
scripts/main.gd        # jogo inteiro: mundo, jogador, HUD, combate,
                       # honra, zonas, multiplayer, admin, save
scripts/spells.gd      # catálogo de 120 magias + varinhas + títulos
scripts/world.gd       # texturas, humano, inimigos, castelos, natureza
docs/ARQUITETURA_VULKAN.md  # documento histórico/futuro (engine própria)
icon.svg
```

## Limites conhecidos

- Visual 3D procedural reforçado (texturas geradas por código, iluminação,
  névoa, partículas), mas ainda estilizado — não é fotorrealista nem usa
  modelos de artista. OpenGL ES 3.0 (Compatibility) não tem os efeitos
  avançados do renderizador Mobile/Vulkan (SSAO, reflexos de tela etc.).
- Sem servidor dedicado: multiplayer é P2P com anfitrião (ver acima).
- Save é local (JSON no aparelho), sem conta/nuvem.
- Não testado em aparelho físico pela equipe do protótipo: teste no seu
  celular e ajuste a qualidade gráfica se necessário.
