# Tarefa 001b — Correções aceitas da revisão da 001

Complexidade: baixa (gpt-6.2-sol medium)

## Arquivos permitidos
- `scripts/player/camera_rig.gd`
- `project.godot` (só a chave abaixo)

## Correções
1. **Roda do mouse recaptura o cursor** (`camera_rig.gd`, `_unhandled_input`): ao receber um `InputEventMouseButton`, só recapturar o cursor quando o botão for `MOUSE_BUTTON_LEFT` ou `MOUSE_BUTTON_RIGHT`. Ignorar a roda (`MOUSE_BUTTON_WHEEL_*`).
2. **Câmera tremendo** (física a 120 Hz e monitor em outra taxa):
   - Em `project.godot`, na seção `[physics]`, adicionar `common/physics_interpolation=true`.
   - Em `camera_rig.gd`, mover o "seguir o alvo" de `_physics_process` para `_process`, usando `_target.get_global_transform_interpolated().origin` (mais `camera_height`) como ponto de foco. A órbita pelo analógico também vai para `_process`.
   - No `setup()`, desligar a interpolação do próprio rig com `physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF`, porque agora ele é movido no `_process`. O player continua interpolado.

## Critérios de pronto
- Não mudar mais nada. Não fazer commit.
- O orquestrador roda a validação no Godot, porque o sandbox não consegue executar o Godot.
