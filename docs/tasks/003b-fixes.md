# Tarefa 003b — Correções aceitas da revisão da 003

Complexidade: alta (gpt-6.2-astra) — sistema de combate.

## Arquivos permitidos
`scripts/combat/*`, `scripts/player/player_controller.gd`, `data/combat/*.tres`, `scenes/combat/training_dummy.tscn`, `scenes/player/player.tscn`.

## Correções
1. **Flutuar para sempre repetindo o leve aéreo.** Cada rota aérea só pode ser iniciada uma vez por tempo no ar: ao iniciar um golpe a partir de `move_set.air_light`/`air_heavy` (golpe inicial, não continuação de rota), marque `_air_route_used = true`. Enquanto estiver marcado, novos inícios aéreos são ignorados (o input é descartado). Zera ao tocar o chão e ao pular (inclui o pulo duplo e o pulo de cancelamento) — o player chama `AttackRunner.reset_air_route()`.
2. **Pular/dash/Estalo no mesmo tick do ataque perde o movimento.** Se pulo, dash ou Estalo forem pressionados no mesmo tick em que um ataque começaria a partir do estado livre, o movimento tem prioridade e o ataque continua no buffer (sai no tick seguinte, já no ar se for o caso).
3. **Virar e atacar no mesmo tick.** Ao iniciar qualquer golpe, se houver input de direção, vire o `$Visual` instantaneamente para essa direção (no 2D, ±`plane_axis`; no 3D, a direção relativa à câmera) **antes** de travar a orientação e criar lunge/hitbox.
4. **Cancelamento de dash perdido por cooldown.** O `AttackRunner` não consome `dash`/`jump`/`dimension_shift` do buffer até o player confirmar que executou: troque o consumo automático por `func consume_cancel(action: StringName) -> void`, chamada pelo player só quando a ação realmente aconteceu. Se não acontecer, o comando continua no buffer até expirar.
5. **Estalo coloca o boneco dentro do jogador.** No `TrainingDummy._on_dimension_changed`, ao projetar no plano: se a distância ao longo do plano até o player (nó no grupo `player`; adicione o Player ao grupo na cena) for menor que 1.2 m, empurre o boneco ao longo de `plane_axis` para ficar a 1.2 m do player, do lado em que ele já estava (se estava exatamente alinhado, para a frente do player).
6. **Golpe sem leitura visual.** Debug de hitbox: `AttackRunner` ganha `@export var show_hitboxes: bool = true`; quando ligado, a hitbox ativa tem um `MeshInstance3D` de caixa do mesmo tamanho com material sem sombra, laranja translúcido (alpha 0.35). Além disso, no `attack_started`, um "punch" de escala no `$Visual/Body`: 1.0 → (1.12, 0.92, 1.12) → 1.0 em ~0.1 s (tween), para todo golpe ter um sinal.
7. **Juggle aéreo não conecta o pisão** (teste automatizado do orquestrador: o boneco fica a 2,2 m e acima; o herói despenca antes da hitbox).
   - `air_light_1` knockback → (0, 2, 0.3); `air_light_2` → (0, 2.5, 0.4); ambos `lunge_speed` 2.
   - `air_heavy`: `lunge_speed` 4; hitbox size (2.0, 2.6, 2.0), offset (0, 1.2, 1.0).
   - Regra nova: golpe com `downward_speed > 0` mantém o player parado no ar (vy = 0) durante o **startup**; o mergulho começa no primeiro frame ativo (comportamento atual).

## Critérios de pronto
- Não mudar mais nada. Não fazer commit. O orquestrador valida no Godot com um teste automatizado de combo (L, L, H → pulo → L, L, H aéreo deve acertar 6 vezes).
