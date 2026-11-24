# Tarefa 004 — Inimigo básico, reações e hitstop

Complexidade: alta (gpt-6.2-astra) — combate e IA.

Leia antes: `AGENTS.md`, `docs/GDD.md` (seção 4.4) e o código atual de `scripts/combat/`, `scripts/world/` e `scripts/player/`.

## Objetivo
O combate ganha **peso** (hitstop e tremor de câmera por golpe) e um **inimigo de verdade**: o "Capanga", fraco e em grupo, que persegue, avisa antes de atacar, ataca, reage a golpes (hitstun, launch, knockdown) e morre. O player também pode ser atingido.

## Arquitetura (decidida pelo orquestrador — não mudar)
1. **Autoload `TimeControl`** (`scripts/world/time_control.gd`): `func hitstop(duration: float, scale: float = 0.0) -> void`. Pedidos sobrepostos usam o **maior tempo restante** e o **menor scale**; sempre restaura `Engine.time_scale = 1.0` (timer em tempo real, ignorando time_scale). O `Dimension` passa a usar `TimeControl.hitstop(...)` em vez do timer próprio (remova a lógica duplicada dele).
2. **`AttackData`** ganha: `hitstop_frames: int` (padrão 0) e `screen_shake: float` (padrão 0.0, em metros). Valores: leves 4 / 0.04; `light_3` 6 / 0.08; `heavy_1` 9 / 0.15; `launcher` 7 / 0.10; leves aéreos 4 / 0.04; `air_heavy` 10 / 0.18.
3. Ao acertar (`AttackRunner.attack_hit`): `TimeControl.hitstop(hitstop_frames / 60.0)` e `CameraRig.shake(screen_shake, 0.15)` (novo método no rig: deslocamento aleatório decrescente do `Camera3D` local, no `_process`; funciona em 2D e 3D).
4. **`Health`** (`scripts/combat/health.gd`, `class_name Health extends Node`): `@export var max_health: float`, `var current: float`, `signal changed(current: float, max_health: float)`, `signal died`, `func damage(amount: float) -> void`, `func is_dead() -> bool`.
5. **`PlaneLock`** (`scripts/world/plane_lock.gd`, `class_name PlaneLock extends Node`): componente filho de um `CharacterBody3D` que contém a lógica de prender ao plano 2D hoje duplicada no `TrainingDummy` (projeção ao entrar, `constrain_velocity(v)`, correção de deriva pós-`move_and_slide`, regra dos 6 m, regra de não nascer dentro do player). O `TrainingDummy` passa a usar o componente; o inimigo também. O player continua com a lógica própria dele (não mexer).
6. **Generalizar o `AttackRunner`** para não depender de `PlayerController`: ele precisa de um `Node3D` de orientação (`@export var facing_node: Node3D`), da camada de hurtbox alvo (`@export_flags_3d_physics var target_mask: int`) e do "dono" para ignorar a própria hurtbox. O player e o inimigo usam o mesmo runner. Mantenha a API atual que o player usa.
   - Camadas físicas: 1 = mundo, 2 = hurtbox de inimigos/bonecos, 3 = hurtbox do player. Hitbox do player procura a 2; do inimigo, a 3.

## Inimigo "Capanga"
- `scripts/enemies/enemy_stats.gd` — `class_name EnemyStats extends Resource`: `max_health = 40`, `move_speed = 4.5`, `acceleration = 30`, `aggro_range = 14`, `attack_range = 1.8`, `preferred_distance = 2.5`, `windup_time = 0.45`, `attack: AttackData`, `attack_cooldown = 1.4`, `gravity = 28`, `knockdown_threshold_y = 8.0` (knockback vertical acima disso → estado lançado), `getup_time = 0.6`.
- `data/enemies/grunt_stats.tres` e `data/enemies/grunt_attack.tres` (startup 18, active 4, recovery 20, dano 8, hitstun 18, knockback (0,2,6), hitbox (1.4,1.2,1.2)/(0,1,0.9), hitstop 6, shake 0.12).
- `scripts/enemies/enemy_grunt.gd` (`class_name EnemyGrunt extends CharacterBody3D`) + `scenes/enemies/enemy_grunt.tscn`: cápsula **vermelho-escura** um pouco menor que o player, com "visor" claro indicando a frente, `Hurtbox` (camada 2), `Health`, `PlaneLock`, `AttackRunner` próprio.
- **Máquina de estados** (enum + `match`, sem lógica espalhada): `IDLE → CHASE → WINDUP → ATTACK → RECOVER`, e `HITSTUN`, `LAUNCHED`, `KNOCKDOWN`, `DEAD`.
  - CHASE: anda até `preferred_distance` do player (no 2D, ao longo do plano), vira para ele.
  - Só 2 capangas podem estar em WINDUP/ATTACK ao mesmo tempo (fichas de ataque: grupo `enemies` + contador estático na classe). Quem não tem ficha circula/espera a 2.5–3.5 m.
  - WINDUP: telegrafia — corpo fica laranja-brilhante e cresce levemente durante `windup_time`; não se move. Depois ATTACK usa o `AttackRunner` com `stats.attack`.
  - Golpe recebido interrompe WINDUP/ATTACK (sem armadura) → HITSTUN pelo tempo do golpe; se `knockback.y > knockdown_threshold_y` → LAUNCHED (sem controle até tocar o chão) → KNOCKDOWN por `getup_time` (invulnerável a novos launchs? não: pode ser atingido no chão, mas não relançado) → CHASE.
  - DEAD: ao zerar a vida, pisca, encolhe para 0 em 0.25 s e `queue_free()`. Emite `died`.
- Reações visuais: flash branco 0.08 s (como o boneco).

## Player atingível
- Player ganha `Hurtbox` (camada 3) e `Health` (100). Ao ser atingido: se `is_invulnerable` (dash), ignora; senão cancela ataque, aplica knockback, fica sem controle por `hitstun` (input ignorado), flash vermelho. Ao morrer: por enquanto renasce no spawn com vida cheia após 1 s (sem tela de game over).

## Arena
- `scenes/main.tscn`: 3 capangas na arena 3D (a 8–12 m do spawn) e 2 no corredor 2D. Um nó `EnemySpawner` simples (`scripts/enemies/enemy_spawner.gd`): quando todos os capangas filhos morrem, respawna a mesma formação após 3 s. Mantenha os bonecos de treino.

## Arquivos permitidos
- criar: `scripts/world/time_control.gd`, `scripts/world/plane_lock.gd`, `scripts/combat/health.gd`, `scripts/enemies/*`, `scenes/enemies/*`, `data/enemies/*`
- alterar: `scripts/world/dimension.gd`, `scripts/combat/*`, `data/combat/*.tres`, `scripts/player/player_controller.gd`, `scripts/player/camera_rig.gd`, `scenes/player/player.tscn`, `scenes/combat/training_dummy.tscn`, `scenes/main.tscn`, `project.godot` (só `[autoload]` e nomes de camadas físicas em `[layer_names]`)

## Critérios de pronto
1. Todo acerto tem hitstop e tremor proporcionais ao golpe; `Engine.time_scale` sempre volta para 1.
2. Capangas perseguem, no máximo 2 atacam por vez, o aviso é legível, o golpe deles acerta o player e o dash atravessa sem dano.
3. Combo L, L, H lança o capanga; juggle aéreo funciona; ele cai, levanta e volta a lutar; morre com 40 de dano.
4. Tudo funciona no 2D (capangas presos ao plano, perseguição ao longo do eixo).
5. O spawner repõe a formação.
6. GDScript tipado, sem `print`, sem editar `.godot/`/`.import`. **Não fazer commit.** O orquestrador valida no Godot com testes automatizados.
