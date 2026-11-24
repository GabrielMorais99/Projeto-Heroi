# Tarefa 002c — Estilos de Realidade (filtros de tela data-driven)

Complexidade: alta (gpt-6.2-astra) — shaders.

Leia antes: `AGENTS.md`, `docs/GDD.md` seção 4.1 ("Estilos de Realidade") e o código da 002 em `scripts/world/dimension.gd` e `shaders/flat_2d.gdshader`.

## Objetivo
O estalo troca a linguagem visual da tela inteira. Transformar o filtro único da 002 num sistema de **estilos como dados**: cada estilo é um `Resource` com um shader de tela e seus parâmetros. Corte seco no frame do estalo.

## Arquitetura (decidida pelo orquestrador)
- `scripts/world/reality_style.gd` — `class_name RealityStyle extends Resource`: `id: StringName`, `display_name: String`, `shader: Shader` (canvas_item, lê `hint_screen_texture`), `parameters: Dictionary` (nome do uniform → valor), `tint_flash: Color` (cor do flash ao entrar neste estilo).
- `scripts/world/style_set.gd` — `class_name StyleSet extends Resource`: `style_3d: RealityStyle` (pode ser `null` = sem filtro), `styles_2d: Array[RealityStyle]` (o 2D percorre esta lista: cada entrada no 2D usa o próximo estilo, em ciclo).
- `DimensionStats` ganha `@export var style_set: StyleSet`. O autoload `Dimension`:
  - usa um único `ColorRect` de filtro; ao trocar de estilo atribui `material.shader` e os uniforms do `parameters`.
  - `signal style_changed(style: RealityStyle)`, `var current_style: RealityStyle`, `func set_style(style: RealityStyle) -> void` (público, para as Edições de Realidade usarem depois).
  - o flash usa `tint_flash` do estilo de destino.
  - Remove o filtro fixo da 002 (o `flat_2d` vira o estilo "Neon chapado").
- Tecla de debug **F1–F6** (ações `debug_style_1`..`debug_style_6` em `project.godot`) aplica cada estilo direto, para testar. Só funciona em build de debug (`OS.is_debug_build()`).

## Estilos (shaders em `shaders/styles/`, `.tres` em `data/world/styles/`)
Todos `shader_type canvas_item;` com `hint_screen_texture` e, onde fizer sentido, `hint_depth_texture` **não** está disponível em canvas — use só cor/luminância e detecção de borda por diferença de luminância (Sobel) na própria imagem.
1. `neon_flat` — posterização (levels 4) + saturação 1.4 + paleta de 4 cores vivas mapeadas por luminância (uniforms `color_a..color_d`).
2. `manga` — P&B: limiar de luminância em 3 faixas (branco, hachura diagonal procedural, preto), bordas Sobel em preto grosso.
3. `pop` — retícula (halftone) em grade rotacionada 45° com raio proporcional à escuridão, cores saturadas, bordas pretas.
4. `silhouette` — tudo preto chapado exceto pixels com saturação/brilho acima de um limiar (efeitos e acento), que ficam com a cor original intensificada; fundo com uma cor sólida (uniform).
5. `scribble` — "giz": deslocamento por ruído animado (TIME, passos de 1/8 s — stepped), hachura em traços, bordas trêmulas.
6. `real` — sem filtro (`style_3d` = `null` ou shader passthrough).

`data/world/default_style_set.tres`: `style_3d` = null; `styles_2d` = [neon_flat, manga, pop, silhouette, scribble].

## Arquivos permitidos
- criar: `scripts/world/reality_style.gd`, `scripts/world/style_set.gd`, `shaders/styles/*.gdshader`, `data/world/styles/*.tres`, `data/world/default_style_set.tres`
- alterar: `scripts/world/dimension.gd`, `scripts/world/dimension_stats.gd`, `data/world/default_dimension_stats.tres`, `project.godot` (só as ações de debug em `[input]`)
- pode remover `shaders/flat_2d.gdshader` se virar `shaders/styles/neon_flat.gdshader`

## Critérios de pronto
1. Cada entrada no 2D muda para o próximo estilo da lista; voltar ao 3D volta ao render limpo.
2. F1–F6 aplicam cada estilo na hora (debug).
3. Os 5 estilos são claramente diferentes entre si e legíveis (dá para ver o personagem e as plataformas em todos).
4. Trocar parâmetros no `.tres` muda o visual sem tocar em código.
5. Sem custo absurdo: um único passe de tela por estilo.
6. GDScript tipado, sem `print`, sem editar `.godot/`/`.import`. **Não fazer commit.** O orquestrador valida no Godot.
