# Tarefa 002b — Correções aceitas da revisão da 002

Complexidade: baixa (gpt-6.2-sol medium)

## Arquivos permitidos
- `scripts/player/player_controller.gd`
- `scripts/player/camera_rig.gd`
- `scripts/world/dimension_stats.gd`
- `data/world/default_dimension_stats.tres` (se tiver valores explícitos)

## Correções
1. **Teleporte interpolado no estalo** (`player_controller.gd`, `_on_dimension_changed`): depois de projetar a posição no plano, chamar `reset_physics_interpolation()` no player, para o frame seguinte não mostrar o "arrasto" da posição antiga e para a câmera (que se posiciona logo depois, no mesmo sinal) ler a posição nova.
2. **Giro de 180° interpolado no 2D** (`player_controller.gd`, `_face`): no ramo 2D, depois de setar `_visual.rotation.y`, chamar `_visual.reset_physics_interpolation()` se o ângulo mudou.
3. **Dash quase frontal vira dash lateral máximo** (`player_controller.gd`, `_on_dimension_changed`): se `absf(_dash_direction.dot(axis)) < 0.35`, o dash continua na direção `facing` (já calculada); só usa `axis * signf(along)` quando a componente no eixo for ≥ 0.35.
4. **Parede tapando o herói no 2D**: `foreground_clip` padrão de 4.0 para **1.2** (em `dimension_stats.gd` e no `.tres`, se o valor estiver lá).
5. **Chão invisível de perfil**: novo `@export var camera_pitch_2d_degrees: float = -8.0` em `DimensionStats` (grupo "Câmera lateral"). Em `camera_rig.gd`, no modo 2D, usar `_arm.rotation.x = deg_to_rad(Dimension.stats.camera_pitch_2d_degrees)` em vez de `0.0`.

## Critérios de pronto
- Não mudar mais nada. Não fazer commit. O orquestrador valida no Godot.
