# Tarefa 002 — Estalo de Dimensão (troca 3D ↔ 2D)

Complexidade: alta (gpt-6.2-astra)

Leia antes: `AGENTS.md`, `docs/GDD.md` (seções 4.1 e 5) e o código atual em `scripts/player/`.

## Objetivo
Um botão (o **Estalo**) troca a luta entre o **modo 3D** (arena livre, câmera orbital em perspectiva) e o **modo 2D** (plano lateral, câmera ortográfica, movimento travado num eixo, visual chapado). É **um único mundo 3D**: nada de cena ou lógica duplicada por modo. A troca precisa ser instantânea e ter impacto (flash + micro-pausa), porque mais tarde vira técnica de cancelamento de combo.

## Arquitetura (decidida pelo orquestrador — não mudar)
- **Autoload `Dimension`** (`scripts/world/dimension.gd`, sem `class_name`, registrado em `project.godot` como `Dimension`):
  - `enum Mode { THREE_D, TWO_D }`, `var mode: Mode`, `var stats: DimensionStats` (carrega `res://data/world/default_dimension_stats.tres`).
  - `signal dimension_changed(new_mode: Mode)`.
  - Dados do plano 2D, definidos no momento do estalo: `var plane_axis: Vector3` (eixo horizontal **unitário** do movimento 2D) e `var plane_origin: Vector3` (ponto pelo qual o plano passa). Funções utilitárias: `func project_to_plane(p: Vector3) -> Vector3` (remove o deslocamento perpendicular ao plano, mantendo Y) e `func is_2d() -> bool`.
  - `func request_shift(anchor: Vector3, view_right: Vector3) -> bool`: respeita cooldown (`stats.shift_cooldown`); ao entrar no 2D, `plane_axis` = `view_right` projetado no horizontal e **arredondado para o eixo do mundo mais próximo** (±X ou ±Z), `plane_origin` = `anchor`. Emite o sinal e devolve `true` se trocou.
  - Feedback do estalo (no próprio autoload): micro-pausa `Engine.time_scale = stats.hitstop_scale` por `stats.hitstop_duration` segundos reais (use `get_tree().create_timer(..., true, false, true)` para ignorar o time_scale) e um flash branco em tela cheia (`CanvasLayer` + `ColorRect` criados por código, alpha de `stats.flash_alpha` até 0 em `stats.flash_duration`).
  - Filtro visual 2D: um segundo `ColorRect` de tela cheia com `shaders/flat_2d.gdshader`, visível só no modo 2D, **abaixo** do flash.
- **Quem dispara:** o `PlayerController` lê a ação `dimension_shift` e chama `Dimension.request_shift(global_position, <direita da câmera>)`.
- **Quem reage:** `PlayerController` e `CameraRig` conectam em `Dimension.dimension_changed`. Nenhum dos dois consulta o outro para isso.

## Dados
- `scripts/world/dimension_stats.gd`: `class_name DimensionStats extends Resource`, tudo `@export` com padrões:
  - `shift_cooldown: float = 0.25`
  - `hitstop_duration: float = 0.06`, `hitstop_scale: float = 0.05`
  - `flash_duration: float = 0.12`, `flash_alpha: float = 0.6`
  - `ortho_size: float = 11.0` (altura visível em metros)
  - `camera_distance_2d: float = 30.0`
  - `foreground_clip: float = 4.0` (geometria a mais de 4 m **na frente** do plano, entre câmera e personagem, não é desenhada: `near = camera_distance_2d - foreground_clip`)
  - `camera_height_2d: float = 1.6`, `camera_lead_2d: float = 1.5` (câmera olha um pouco à frente do lado para onde o personagem está virado), `follow_speed_2d: float = 10.0`
  - `posterize_levels: int = 5`, `saturation_2d: float = 1.25`
- `data/world/default_dimension_stats.tres` com os padrões.

## Player (`scripts/player/player_controller.gd`)
Use os ganchos que já existem; **não duplique** o código de movimento por modo.
- `get_move_direction()`: no 2D, só `input.x` conta, ao longo de `Dimension.plane_axis` (direita da tela = `+plane_axis`). Frente/trás são ignorados.
- `_constrain_velocity(v)`: no 2D, remove a componente da velocidade perpendicular ao plano. Depois do `move_and_slide()`, no 2D, corrija a deriva com `global_position = Dimension.project_to_plane(global_position)`.
- Ao entrar no 2D: projetar a posição no plano imediatamente e zerar a velocidade perpendicular; virar o visual para `+plane_axis` ou `-plane_axis`, o que estiver mais perto da direção atual. Velocidade vertical e estado de pulo/dash **continuam** (trocar no ar ou no meio do dash tem que funcionar).
- Dash sem input no 2D: na direção para onde o visual está virado, projetada no eixo do plano.
- No 2D o visual vira instantaneamente (sem lerp) para a esquerda/direita do plano.
- Novo sinal no player: nenhum. O sinal oficial é o do autoload.

## Câmera (`scripts/player/camera_rig.gd`)
- Ao entrar no 2D: guardar yaw/pitch do 3D; `Camera3D.projection = PROJECTION_ORTHOGONAL`, `size = stats.ortho_size`; rig com yaw perpendicular ao plano (câmera olhando de lado, a direita da tela = `+plane_axis`), pitch 0, `spring_length = camera_distance_2d`, colisão do `SpringArm3D` desligada (`collision_mask = 0`), `near = camera_distance_2d - foreground_clip`. Mouse e analógico **não** orbitam no 2D.
- Seguir no 2D: foco = posição interpolada do player + `camera_height_2d` para cima + `camera_lead_2d` na direção que o personagem encara (ao longo do plano), suavizado com `follow_speed_2d`.
- Ao voltar para o 3D: perspectiva, FOV normal, restaurar yaw/pitch guardados, `spring_length`/near/máscara de colisão originais. O tween de FOV do dash não pode quebrar o modo ortográfico (no 2D, ignore `set_dash_fov`).
- A troca de câmera é **instantânea** (é um estalo, não uma transição).

## Shader (`shaders/flat_2d.gdshader`)
`shader_type canvas_item;` lendo a tela (`hint_screen_texture`). Posteriza as cores em `levels` níveis e aumenta a saturação (`saturation`). Uniforms alimentados pelo `DimensionStats`. O cel shading e o contorno de verdade ficam para a etapa 7; aqui é só para o 2D ter cara diferente já.

## Input (`project.godot`)
| Ação | Teclado | Controle |
|---|---|---|
| `dimension_shift` | **Q** | botão Y (3) |

## Arena (`scenes/main.tscn`)
Adicionar um **corredor 2D** de teste ao longo do eixo X em `z = 14` (perto do spawn do player em `z = 8`): 5–6 plataformas em alturas e distâncias variadas (alcançáveis com pulo, pulo duplo e dash), estreitas em Z (~2 m) para ficar claro que é uma "fase lateral". Cor diferente das caixas atuais. Não mexer no resto da arena.

## Arquivos permitidos
- criar: `scripts/world/dimension.gd`, `scripts/world/dimension_stats.gd`, `data/world/default_dimension_stats.tres`, `shaders/flat_2d.gdshader`
- alterar: `scripts/player/player_controller.gd`, `scripts/player/camera_rig.gd`, `scenes/main.tscn`, `project.godot` (só `[autoload]` e a nova ação em `[input]`)

## Critérios de pronto
1. Q troca 3D → 2D → 3D quantas vezes quiser (respeitando o cooldown), no chão, no ar e durante o dash, sem erro e sem o personagem "teleportar" para longe.
2. No 2D: só esquerda/direita move; o personagem não sai do plano mesmo empurrado por rampas/caixas; pulo, pulo duplo e dash funcionam iguais ao 3D; câmera ortográfica lateral, mouse não gira; o filtro chapado aparece.
3. Voltando ao 3D: câmera e controles exatamente como antes do estalo.
4. Flash + micro-pausa a cada troca; `Engine.time_scale` sempre volta para 1.
5. GDScript tipado, sem `print` sobrando, sem editar `.godot/` nem `.import`. **Não fazer commit.**
6. O sandbox não roda o Godot: o orquestrador valida com `godot --headless --path . --import --quit` e `--quit-after 300`. Liste ao final os arquivos alterados e qualquer decisão que você precisou tomar.
