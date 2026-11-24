# Tarefa 007 — Visual: cel shading, contorno, animação stepped e Silhueta correta

Complexidade: alta (gpt-6.2-astra) — shaders.

Leia antes: `AGENTS.md`, `docs/GDD.md` (4.1 "Estilos de Realidade", 5), `scripts/world/dimension.gd`, `scripts/world/plane_lock.gd`, `shaders/styles/silhouette.gdshader` e as cenas `scenes/player/player.tscn`, `scenes/enemies/*.tscn`, `scenes/combat/training_dummy.tscn`, `scenes/main.tscn`.

## Objetivo
Os placeholders (cápsulas e caixas) ganham a direção de arte do jogo: **cel shading** em faixas, **contorno** grosso nos personagens, **animação stepped** (12 fps) no 2D e o estilo **Silhueta** destacando só o que importa. Quando o modelo do protagonista chegar (outra branch, pasta `art/` — não mexa nela), ele só troca a malha e reaproveita tudo.

## Arquitetura (decidida pelo orquestrador)
1. **`shaders/toon.gdshader`** (spatial): difuso em faixas (`bands`: 2–4, padrão 3) com `light()` próprio, cor base `albedo`, `shadow_tint` (cor da faixa mais escura, multiplicativa), brilho de borda opcional (`rim_amount`, `rim_color`). Recebe sombra. Uniform de instância `instance uniform float highlight = 0.0;` (1 = herói, Intruso, efeitos).
   - Uniform **global** `silhouette_mode` (registrado em `project.godot` em `[shader_globals]`, float 0/1). Quando 1: se `highlight < 0.5` a superfície sai preta chapada (ALBEDO 0, sem luz); senão, a cor original saturada e sem sombra.
2. **`shaders/outline.gdshader`** (spatial, `cull_front`, `unshaded`): inverted hull — empurra o vértice pela normal em `outline_width` (em metros, padrão 0.03; mais grosso no modo 2D via uniform global `outline_scale`, padrão 1.0, que o `Dimension` põe em 1.6 nas camadas 2D). Cor `outline_color` (preto). Em `silhouette_mode`, o contorno dos destacados fica branco.
   - Usado como `next_pass` do material toon **só nos personagens** (herói, capanga, Intruso, boneco). A arena não tem contorno.
3. **Materiais como dados** em `data/materials/`: um `.tres` `ShaderMaterial` toon por cor (herói, nariz, capanga, visor, Intruso, visor do Intruso, boneco, piso, caixas, rampas, paredes, plataformas do corredor) e um `outline.tres`. As cenas trocam os `StandardMaterial3D` atuais por esses. Os materiais de **flash/aviso** (branco, laranja do windup, vermelho de dano) continuam `material_override` e também viram toon (sem sombra) para não destoar.
4. **Silhueta correta**: `RealityStyle` ganha `@export var silhouette_mode: bool = false`. O `Dimension.set_style()` aplica `RenderingServer.global_shader_parameter_set("silhouette_mode", 1.0 ou 0.0)`. `data/world/styles/silhouette.tres` liga a flag; o `silhouette.gdshader` de tela passa a só colorir o fundo/céu chapado (ou vira passthrough) — o destaque agora vem do material. Marque `highlight = 1` no herói, no Intruso e na imagem residual/fantasma do Eco (via `set_instance_shader_parameter` nas `GeometryInstance3D`).
5. **Animação stepped no 2D** — componente `scripts/world/stepped_visual.gd` (`class_name SteppedVisual extends Node`, filho de cada personagem, `@export var visual: Node3D`, `@export var fps: float = 12.0`): quando o dono está numa camada 2D (herói: `Dimension.is_2d()`; outros: `PlaneLock.on_plane`), o visual passa a `top_level` e só copia a transformada global interpolada do corpo a cada `1/fps` segundos (tempo de jogo); fora do 2D volta ao normal (`top_level = false`, transform local original). Não pode quebrar: o `facing_node` do `AttackRunner` é o `Visual` — a hitbox **não** pode ficar atrasada. Solução obrigatória: o `AttackRunner` usa a **orientação do corpo** (guarde a yaw lógica no player/inimigo, ou use um `Node3D` "Facing" invisível não-stepped como `facing_node`), e o stepped afeta só a parte desenhada.
6. Legibilidade: rode a captura dos 6 estilos (Real, Neon, Mangá, Pop, Silhueta, Rabisco) e garanta que herói, inimigos e plataformas continuam legíveis em todos.

## Arquivos permitidos
- criar: `shaders/toon.gdshader`, `shaders/outline.gdshader`, `data/materials/*`, `scripts/world/stepped_visual.gd`
- alterar: `scenes/player/player.tscn`, `scenes/enemies/enemy_grunt.tscn`, `scenes/enemies/enemy_intruder.tscn`, `scenes/combat/training_dummy.tscn`, `scenes/main.tscn` (só materiais e nós de visual), `scripts/world/reality_style.gd`, `scripts/world/dimension.gd` (só o global do estilo e o `outline_scale`), `data/world/styles/silhouette.tres`, `shaders/styles/silhouette.gdshader`, `scripts/combat/attack_runner.gd`, `scripts/player/player_controller.gd`, `scripts/enemies/enemy_grunt.gd`, `scripts/combat/training_dummy.gd` (só o necessário para o `facing_node`/stepped/highlight), `project.godot` (só `[shader_globals]`)

## Critérios de pronto
1. Validação headless sem erro e **regressão completa passando**: `sh tests/run_all.sh` e `godot --headless --path . -s tests/selector_test.gd` (combo aéreo com 6 acertos, IA, camadas, tier 0, seletor).
2. Cel shading e contorno visíveis no Real; contorno mais grosso no 2D; stepped perceptível no 2D, sem atrasar hitbox.
3. Silhueta: tudo preto, exceto herói/Intruso/efeitos.
4. GDScript tipado, sem `print`, sem editar `.godot/`/`.import`. **Não fazer commit.** O orquestrador valida no Godot com capturas de tela.
