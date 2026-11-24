# Tarefa 001 — Personagem: movimento, pulo, dash e câmera

Leia antes: `AGENTS.md` e `docs/GDD.md` (seções 4.1, 4.4 e 7).

## Objetivo
Criar um personagem jogável numa arena de teste 3D. É a base do combate, então a **sensação** importa: o controle deve ser responsivo, com aceleração rápida e pulo e dash precisos.

## Entregáveis (só estes arquivos podem ser criados ou alterados)
- `project.godot`: apenas `[input]` (mapa de ações) e `application/run/main_scene`
- `scenes/main.tscn`: arena de teste com piso grande (~60×60), algumas caixas e rampas de alturas variadas para testar pulo e dash, `DirectionalLight3D` com sombra e `WorldEnvironment` simples. Instancia o player.
- `scenes/player/player.tscn`: `CharacterBody3D` com colisão de cápsula, um `MeshInstance3D` de cápsula como placeholder (com um "nariz" ou box indicando a frente) e o rig de câmera.
- `scripts/player/player_controller.gd`: `class_name PlayerController`
- `scripts/player/camera_rig.gd`: `class_name CameraRig`
- `scripts/player/movement_stats.gd`: `class_name MovementStats extends Resource`, com todos os valores ajustáveis como `@export`
- `data/player/default_movement_stats.tres`: instância com os valores padrão

## Requisitos de movimento
- Movimento relativo à câmera. Aceleração e desaceleração separadas no chão e no ar (controle aéreo menor).
- O personagem gira suavemente para a direção do movimento.
- Pulo: altura variável (soltar o botão corta a subida), **coyote time** (~0.1 s), **jump buffer** (~0.1 s) e gravidade maior na queda.
- Pulo duplo (1 no ar), configurável em `MovementStats.air_jumps`.
- Dash: rápido (~0.18 s), na direção do input ou para a frente se não houver input. Funciona no chão e no ar (1 dash aéreo até tocar o chão), com cooldown. Durante o dash a gravidade é ignorada e existe a flag `is_invulnerable` para uso futuro.
- Sinais: `jumped`, `landed`, `dashed`, `dash_ended`.
- **Preparar para o modo 2D (tarefa 002):** toda leitura de input de movimento passa por `func get_move_direction() -> Vector3`, e a velocidade final passa por `func _constrain_velocity(v: Vector3) -> Vector3`, que por enquanto só retorna `v`. Não implemente o modo 2D agora.

## Câmera
- Orbital em terceira pessoa: `SpringArm3D` + `Camera3D`. O rig segue o player com suavização, mas sem ser filho rotacionado dele.
- Mouse (com o cursor capturado) e analógico direito. Limitar o pitch. Esc libera o mouse; clicar recaptura.
- FOV levemente maior durante o dash (tween curto).

## Input map (adicionar em `project.godot`)
| Ação | Teclado/Mouse | Controle |
|---|---|---|
| move_left/right/forward/back | A/D/W/S | analógico esquerdo |
| jump | Espaço | botão A (0) |
| dash | Shift esquerdo | botão B (1) e RB (10) |
| cam_left/right/up/down | — (o mouse é tratado no script) | analógico direito |

## Convenções
GDScript com tipos estáticos, `snake_case`, sem `print` de debug sobrando. Não editar `.godot/` nem os arquivos `.import`. **Não fazer commit.**

## Critérios de pronto
1. `godot_console --headless --path . --import --quit` termina sem `ERROR` nem `SCRIPT ERROR`.
2. `godot_console --headless --path . --quit-after 300` (roda a cena principal) termina sem erros.
3. Ao final, liste os arquivos criados e um resumo dos valores padrão.

Se o comando `godot_console` não estiver no PATH, use:
`C:\Users\gabri\AppData\Local\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe\Godot_v4.7.2-stable_win64_console.exe`
