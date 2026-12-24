# Arquitetura — Engine Própria Vulkan de Sumarius (projeto)

Este documento projeta a **engine própria baseada em Vulkan** para Android
que o jogo pede. Ele separa com honestidade:

- **O que já roda hoje**: o protótipo jogável em Godot 4 com renderizador
  Mobile, que no Android usa **Vulkan nativo** por baixo (a engine do Godot
  gerencia command buffers, descriptor sets, render passes etc.).
- **O que é projeto futuro**: a engine própria em C++/NDK descrita aqui.
  Escrever, compilar e depurar uma engine Vulkan do zero exige PC com
  Android Studio/NDK, aparelho de teste e semanas de trabalho — não é
  entregável nem editável só pelo celular. Este doc é o mapa para isso.

## 1. Visão e metas

- RPG de ação em terceira pessoa, magia elemental de alto impacto visual.
- Android intermediário como alvo (GPU Adreno/Mali de 2019+), Vulkan 1.1+.
- Orçamento: 60 FPS em qualidade Alta, 30 FPS estáveis em Ultra,
  sem superaquecer: teto térmico com redução dinâmica de resolução/efeitos.
- Mundo aberto em regiões com streaming (Escola de Magia, Castelo da
  Aurora, Cidadela de Merlin, Forja de Vulcan, Porto das Brumas e
  expansões), facções, honra, grimório 100+ magias, multiplayer e admin.

## 2. Por que Vulkan (e o que aproveitar)

| Recurso Vulkan | Uso em Sumarius |
|---|---|
| Command buffers pré-gravados e reutilizáveis | Cena estática das regiões gravada uma vez por frame-in-flight; só objetos dinâmicos regravam |
| Descriptor sets reutilizáveis / bindless | Materiais e texturas das magias sem rebinding por draw; um pool por região |
| Compute shaders | Partículas de magia (milhares) simuladas na GPU; culling de instâncias (árvores, velas, projéteis) |
| Render passes leves / subpasses | Forward+ simplificado para mobile: profundidade, cor, pós (bloom leve) com poucos attachments |
| Pipeline cache | Shaders compilados uma vez e cacheados no aparelho; sem travadas ao conjurar magia nova |
| Semáforos/fences finos | 2–3 frames in flight, apresentação sem espera desnecessária |
| Memória explícita (VMA) | Orçamento por região, streaming sem fragmentar, texturas ASTC |

## 3. Estrutura de módulos (C++ / NDK)

```
engine/
  core/        # janela (ANativeWindow), loop, tempo, input touch, logs
  rhi/         # abstração Vulkan: device, swapchain, pipelines, descriptors
  renderer/    # forward+, sombras CSM, pós-processamento, partículas GPU
  world/       # regiões, streaming, LOD, colisão simples, entidades (ECS leve)
  gameplay/    # honra, facções, grimório, zonas de dominação, missões
  net/         # cliente-servidor UDP confiável, replicação, anti-cheat básico
  ui/          # HUD touch (joystick, mira, barras), menus, painel admin
  platform/    # Android: billing (Play), save, permissões, ciclo de vida
game/          # dados: magias (JSON), regiões, varinhas, cosméticos
tools/         # conversor de assets, empacotador, validador de dados
```

- Linguagem: C++20 no núcleo; dados de jogo em JSON (mesmo espírito do
  `scripts/spells.gd` atual, que já gera o catálogo de 120 magias).
- Build: CMake + Android NDK, Gradle só como casca do APK/AAB.
- Shaders: GLSL → SPIR-V em build-time, com variantes por qualidade.

## 4. Renderização mobile sem superaquecer

1. **Resolução dinâmica**: escala 0.6–1.0 conforme tempo de frame e
   temperatura (via Android Thermal API); Ultra fixa 1.0 só se houver folga.
2. **LOD dinâmico**: distância e tamanho na tela decidem malha/textura;
   árvores e castelos têm 3 LODs + impostores ao longe.
3. **Streaming de regiões**: carrega a região atual + vizinhas; descarrega
   o resto. Texturas ASTC, geometria comprimida, orçamento de VRAM por região.
4. **Partículas de magia em compute**: buffer de partículas na GPU,
   simulação e ordenação em compute shader, draw indireto — CPU quase livre.
5. **Sombras econômicas**: 1 cascata perto do jogador (2048 no Ultra,
   1024 no Alto, desligada no Baixo), sombras falsas (blob) para NPCs.
6. **Pós leve**: bloom de meia resolução, tonemap ACES, FXAA/MSAA conforme
   qualidade (MSAA 4x no Ultra em GPUs que suportam bem).
7. **Frame pacing**: Swappy/Android Frame Pacing para ritmo estável e
   menos calor que FPS oscilante.

## 5. Gameplay (espelho do protótipo atual)

- Honra -100..+100, títulos (Arquimago da Luz / Conjurador de Vulcan /
  Merlin — Sombra Ancestral), multiplicador de dano, aura por shader.
- Grimório 100+ magias por categoria/elemento, desbloqueio por nível,
  treino, missão, domínio e honra, exclusivas de alinhamento.
- Zonas de dominação com portões reativos, guardiões locais, missões
  contínuas de defesa; facções com relações.
- HUD touch completo; save JSON local com migração para nuvem depois.
- Loja de cosméticos/expansões com Play Billing validado em servidor.

## 6. Multiplayer e admin (evolução)

- Hoje (protótipo): ENet P2P com anfitrião, sincronização de avatares.
- Engine própria: servidor autoritativo (headless, mesma simulação),
  replicação por interesse (só entidades próximas), compensação de latência
  simples para magias, contas e progresso no servidor.
- Painel admin autenticado **no servidor** (papel de desenvolvedor),
  com auditoria: cura, XP, honra, teleporte, assistência remota.
  Senha no cliente (como no protótipo) é só para desenvolvimento.

## 7. Roadmap de migração Godot → engine própria

1. **Fase 0 (feita)**: protótipo Godot jogável validando design, honra,
   grimório, zonas, HUD, multiplayer base e admin.
2. **Fase 1**: extrair dados (magias, regiões, varinhas) para JSON
   compartilhado entre protótipo e engine.
3. **Fase 2**: esqueleto Vulkan no NDK — janela, swapchain, triângulo,
   depois cena estática de uma região com command buffers e pipeline cache.
4. **Fase 3**: renderer forward+ mobile, LOD, streaming, partículas compute.
5. **Fase 4**: gameplay portado (personagem, magias, zonas, HUD touch).
6. **Fase 5**: rede autoritativa, contas, billing, admin no servidor.
7. **Fase 6**: polimento, otimização térmica em aparelhos reais, Play Store.

Cada fase mantém o protótipo Godot jogável como referência de design —
nada de reescrever tudo no escuro.

## 8. Riscos e custos honestos

- Engine própria = meses de trabalho e manutenção contínua (drivers Vulkan
  variam muito entre GPUs; testes em vários aparelhos são obrigatórios).
- Godot já entrega Vulkan, editor no celular, exportação e comunidade.
  Só vale migrar se o jogo crescer a ponto de o Godot limitar (mundo muito
  maior, partículas extremas, rede autoritativa pesada).
- Fotorrealismo em celular é limitado por GPU/bateria: o alvo realista é
  "estilizado de alta qualidade com iluminação convincente", como o
  protótipo já busca.
