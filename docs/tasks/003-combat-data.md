# Tarefa 003 — Combate data-driven (golpes como Resources)

Complexidade: alta (gpt-6.2-astra)

Leia antes: `AGENTS.md`, `docs/GDD.md` (seção 4.4) e o código atual em `scripts/player/` e `scripts/world/`.

## Objetivo
O personagem ataca com **leve** e **pesado**, encadeando combos no chão e no ar. Todo golpe é um `Resource` (`.tres`): timing em frames, hitbox, dano, knockback e para onde ele pode cancelar. Um **boneco de treino** recebe os golpes para dar para testar. Hitstop, reações elaboradas e IA de inimigo ficam para a 004.

## Arquitetura (decidida pelo orquestrador — não mudar)
- **Frames a 60 fps** nos dados (convenção de jogo de luta); converta para segundos com `frames / 60.0`. A física roda a 120 Hz, então conte o tempo em segundos, não em ticks.
- `scripts/combat/attack_data.gd` — `class_name AttackData extends Resource`:
  - `id: StringName`
  - `startup_frames: int`, `active_frames: int`, `recovery_frames: int`
  - `damage: float`, `hitstun_frames: int`
  - `knockback: Vector3` — no espaço local do atacante: `x` = direita, `y` = cima, `z` = **para frente** (positivo afasta o alvo).
  - `hitbox_size: Vector3`, `hitbox_offset: Vector3` (local; `z` positivo = à frente)
  - `lunge_speed: float` (impulso para frente durante o startup), `move_multiplier: float = 0.0` (quanto do movimento normal o player mantém atacando)
  - `air_hang: bool` (no ar, zera a velocidade vertical durante o golpe), `downward_speed: float` (golpe de "pisão" no ar: velocidade para baixo ao ativar)
  - `cancel_frame: int` — a partir deste frame (contado desde o início do golpe), o golpe pode cancelar em `next_light`, `next_heavy`, dash, pulo ou Estalo. Antes disso, só o input fica no buffer.
  - `next_light: AttackData`, `next_heavy: AttackData` — rotas do combo (árvore de dados; `null` = fim).
- `scripts/combat/move_set.gd` — `class_name MoveSet extends Resource`: `ground_light`, `ground_heavy`, `air_light`, `air_heavy` (o primeiro golpe de cada rota) e `input_buffer_time: float = 0.15`.
- `scripts/combat/hit_data.gd` — `class_name HitData extends RefCounted`: `attack: AttackData`, `attacker: Node3D`, `knockback_world: Vector3`, `damage: float`, `hitstun: float` (segundos).
- `scripts/combat/hurtbox.gd` — `class_name Hurtbox extends Area3D`: `signal hit_received(hit: HitData)`; `func receive_hit(hit: HitData) -> void`.
- `scripts/combat/attack_runner.gd` — `class_name AttackRunner extends Node`, filho do Player. Controla fases (startup/active/recovery), buffer de input, rotas, e cria/remove **uma** `Area3D` de hitbox durante os frames ativos (posicionada pelo `$Visual` do player, ou seja, pela direção que ele encara). Cada alvo é atingido no máximo uma vez por golpe. Sinais: `attack_started(attack: AttackData)`, `attack_hit(attack: AttackData, target: Hurtbox)`, `attack_ended`.
  - API usada pelo player: `is_attacking() -> bool`, `can_cancel() -> bool`, `get_move_multiplier() -> float`, `cancel() -> void`, `process_attack(delta: float, grounded: bool) -> void`.
- `scripts/player/player_controller.gd`: integra o runner sem duplicar o movimento:
  - Enquanto ataca: movimento horizontal multiplicado por `get_move_multiplier()`, lunge aplicado, `air_hang`/`downward_speed` respeitados, o visual não gira.
  - Pulo, dash e Estalo durante o golpe só se `can_cancel()` (chamando `cancel()`); dash cancela golpe e golpe não interrompe dash ativo (golpe pressionado no dash entra no buffer).
  - Leve/pesado escolhem a rota de chão ou de ar conforme `is_on_floor()`.
  - Tudo no plano 2D continua valendo (a hitbox usa a direção do `$Visual`, que no 2D já está travado em ±`plane_axis`).

## Dados (`data/combat/`)
Crie os `.tres` com estes valores iniciais (ajustáveis depois):

| id | startup | active | recovery | cancel | dano | hitstun | knockback (x,y,z) | hitbox size / offset | extra | rotas |
|---|---|---|---|---|---|---|---|---|---|---|
| `light_1` | 4 | 3 | 10 | 9 | 4 | 14 | (0,0,1.5) | (1.4,1.2,1.2) / (0,1,0.9) | lunge 3 | L→`light_2`, H→`heavy_1` |
| `light_2` | 4 | 3 | 11 | 9 | 4 | 14 | (0,0,1.5) | igual | lunge 3 | L→`light_3`, H→`launcher` |
| `light_3` | 6 | 4 | 16 | 14 | 7 | 20 | (0,1.5,7) | (1.6,1.3,1.4) / (0,1,1.0) | lunge 5 | — |
| `heavy_1` | 10 | 4 | 18 | 18 | 10 | 22 | (0,2,9) | (1.8,1.4,1.6) / (0,1,1.1) | lunge 4 | — |
| `launcher` | 7 | 4 | 14 | 10 | 6 | 30 | (0,12,0.5) | (1.4,2.0,1.2) / (0,1.2,0.9) | — | — (pular cancela para perseguir no ar) |
| `air_light_1` | 4 | 3 | 9 | 8 | 4 | 16 | (0,2,1) | (1.4,1.4,1.2) / (0,1,0.9) | air_hang | L→`air_light_2`, H→`air_heavy` |
| `air_light_2` | 4 | 3 | 10 | 9 | 5 | 18 | (0,2.5,1.5) | igual | air_hang | H→`air_heavy` |
| `air_heavy` | 8 | 6 | 16 | 16 | 9 | 24 | (0,-14,3) | (1.6,1.6,1.6) / (0,0.6,0.8) | downward_speed 22 | — |

`data/combat/player_move_set.tres`: ground_light=`light_1`, ground_heavy=`heavy_1`, air_light=`air_light_1`, air_heavy=`air_heavy`. O player recebe `@export var move_set: MoveSet`.

## Boneco de treino
- `scripts/combat/training_dummy.gd` (`class_name TrainingDummy extends CharacterBody3D`) e `scenes/combat/training_dummy.tscn`: cápsula de cor diferente do player, com `Hurtbox`. Ao ser atingido: aplica `knockback_world` como velocidade, gravidade normal (28), fica em hitstun pelo tempo do golpe (sem gravidade extra, para dar para fazer juggle), pisca branco ~0.08 s e um `Label3D` acima mostra o contador de combo (zera 1 s depois do último acerto). Desacelera no chão. Sem IA.
- O boneco respeita o modo 2D: conecta em `Dimension.dimension_changed` e, no 2D, fica preso ao plano (mesma lógica do player: `Dimension.project_to_plane` e remover velocidade perpendicular). Se estiver a mais de 6 m do plano ao entrar no 2D, ele não é puxado (fica onde está, fora da luta).
- `scenes/main.tscn`: 3 bonecos — dois na arena 3D perto do spawn e um no corredor 2D (z = 14).

## Input (`project.godot`)
| Ação | Teclado/Mouse | Controle |
|---|---|---|
| `attack_light` | J e botão esquerdo do mouse (com o cursor capturado) | X (2) |
| `attack_heavy` | K e botão direito do mouse (com o cursor capturado) | Y (3) |
| `dimension_shift` | Q (mantém) | **mudar para LB (9)** — o Y passa a ser o pesado |

O clique que **recaptura** o cursor (quando ele está livre) não pode disparar ataque.

## Arquivos permitidos
- criar: tudo em `scripts/combat/`, `data/combat/`, `scenes/combat/`
- alterar: `scripts/player/player_controller.gd`, `scenes/player/player.tscn` (adicionar o `AttackRunner` e o `move_set`), `scripts/player/camera_rig.gd` (só o que for preciso para o clique de recaptura não virar ataque), `scenes/main.tscn` (bonecos), `project.godot` (só `[input]`)

## Critérios de pronto
1. L, L, L faz o combo de 3 no chão; L, H sai o pesado; L, L, H sai o launcher e o boneco sobe; pular depois do launcher e fazer L, L, H no ar completa o juggle com o pisão.
2. Apertar o próximo golpe cedo (antes do `cancel_frame`) entra no buffer e sai na hora certa; depois do fim da janela de buffer o combo reinicia.
3. Dash e pulo cancelam golpes só a partir do `cancel_frame`; o Estalo também (é o futuro Dimension Cancel).
4. Funciona igual no 2D (hitbox para o lado certo, boneco preso no plano).
5. Mudar um número num `.tres` muda o golpe sem tocar em código.
6. GDScript tipado, sem `print` sobrando, sem editar `.godot/` nem `.import`. **Não fazer commit.** O orquestrador valida no Godot. Liste ao final os arquivos e as decisões que precisou tomar.
