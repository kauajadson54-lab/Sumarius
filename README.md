# Sumarius — RPG de Ação de Magia (Godot 4 / Vulkan no Android)

RPG de ação em terceira pessoa para celular, mundo aberto 3D, magia elemental,
sistema de Honra (-100 a +100), grimório com 120 magias, 5 áreas de dominação,
facções rivais, multiplayer ENet e painel admin do desenvolvedor.

> **Sobre "engine própria Vulkan":** este repositório entrega o jogo **jogável
> hoje** em Godot 4 com o renderizador **Mobile**, que no Android roda sobre
> **Vulkan** nativo do aparelho. O projeto da engine própria em C++/NDK
> (command buffers, descriptor sets, compute shaders etc.) está projetado em
> [`docs/ARQUITETURA_VULKAN.md`](docs/ARQUITETURA_VULKAN.md), com roadmap de
> migração. Não é honesto chamar o protótipo de engine própria — ele é a base
> jogável e testável da qual a engine própria pode nascer.

## O que já funciona no jogo

- **Mundo aberto 3D procedural** (sem assets externos): Escola de Magia
  (alvos de treino de XP + altares morais de Luz/Sombra), Castelo da Aurora,
  Cidadela de Merlin, Forja de Vulcan, Porto das Brumas, vilarejo, lago,
  floresta e montanhas.
- **5 áreas disputadas** com portões que ficam dourados ao conquistar.
  Guardiões ficam **presos dentro das áreas** — nenhum inimigo vagando.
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
- **HUD touch completo**: joystick virtual, arrastar para olhar, mira,
  botões Conjurar/Pular/Interagir/Trocar magia, barras de vida, mana, XP,
  domínio de área e honra reativa. No PC: WASD + Q/E giram a câmera,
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

## Vulkan: como garantir que está ativo

- O projeto já vem com **renderizador Mobile**
  (`rendering/renderer/rendering_method="mobile"` no `project.godot`).
  No Android, o renderizador Mobile usa **Vulkan**; o "Compatibility"
  usaria OpenGL ES. Não troque para Compatibility se quer Vulkan.
- Aparelhos muito antigos sem Vulkan 1.1 podem não abrir o renderizador
  Mobile; nesse caso, em Project Settings → Rendering → Renderer, mude
  para Compatibility só para testar (perde o Vulkan).
- Qualidade **Ultra** no Menu aumenta MSAA/sombras/glow. Vulkan ajuda no
  desempenho, mas Ultra em aparelho fraco esquenta — ajuste no Menu.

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
project.godot          # Mobile (Vulkan), paisagem, cena principal
main.tscn              # cena mínima que carrega o script principal
scripts/main.gd        # jogo inteiro: mundo, jogador, HUD, combate,
                       # honra, zonas, multiplayer, admin, save
scripts/spells.gd      # catálogo de 120 magias + varinhas + títulos
scripts/world.gd       # construtores procedurais (castelos, árvores...)
docs/ARQUITETURA_VULKAN.md  # projeto da engine própria Vulkan + roadmap
icon.svg
```

## Limites conhecidos

- Visual 3D estilizado procedural (primitivas com materiais/luz/sombra),
  não fotorrealista. Realismo exigiria modelos/texturas de artista e,
  no limite, a engine própria projetada no doc.
- Sem servidor dedicado: multiplayer é P2P com anfitrião (ver acima).
- Save é local (JSON no aparelho), sem conta/nuvem.
- Não testado em aparelho físico pela equipe do protótipo: teste no seu
  celular e ajuste a qualidade gráfica se necessário.
