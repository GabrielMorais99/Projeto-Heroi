# Tarefa 006 — Edições de Realidade (Pausa, Inverter, Eco)

Complexidade: alta (gpt-6.2-astra) — interage com combate, tempo e física.

Leia antes: `AGENTS.md`, `docs/GDD.md` (4.1 Estilos de Realidade, 4.2, 4.3) e o código atual de `scripts/`.

## Objetivo
Três habilidades de "editar a realidade", em dados, com custo e teto ligados à Confiança, cada uma com um Estilo de Realidade próprio no momento do uso. Elas são a "variedade de demonstração de poder" do pilar 2.

## Arquitetura (decidida pelo orquestrador)
- `scripts/edits/reality_edit.gd` — `class_name RealityEdit extends Resource`: `id`, `display_name`, `min_tier: int` (tier de Confiança mínimo), `trust_cost: float`, `cooldown: float`, `style: RealityStyle` (aplicado por `style_duration` segundos e depois volta ao estilo anterior do modo), `style_duration: float`, e parâmetros próprios em subclasses (`PauseEdit`, `InvertEdit`, `EchoEdit`).
- `scripts/edits/edit_caster.gd` — `class_name EditCaster extends Node`, filho do Player: lista de 3 slots (`@export var slots: Array[RealityEdit]`), ação `edit_cast` + seleção. Checa tier/custo/cooldown, desconta via `Trust.add(-cost, &"edit")`, aplica o estilo via `Dimension.set_style` (e restaura depois), chama `edit.execute(context)`. Sinais `edit_cast(edit)`, `edit_failed(edit, reason)`.
- Cada edição implementa `func execute(caster: Node3D) -> void` na própria subclasse (dados + comportamento juntos, mas números em `@export`).
- **Pode ser usada durante ataques** a partir do `cancel_frame` (mesma regra do pulo/dash/Estalo). Usar uma edição durante um combo que acertou conta como "variedade" (+2 Confiança, `TrustRules.edit_in_combo_bonus`).

## Camadas de dimensão (obrigatório — mudou depois deste briefing)
Leia `docs/GDD.md` 4.1 "Dimensões como camadas" e "Presciência", `scripts/world/dimension.gd` (`layer`, `layer_changed`), `scripts/world/plane_lock.gd` (camada de cada inimigo) e `scripts/combat/hurtbox.gd`.
- Toda edição só afeta alvos **na mesma camada do herói** (`PlaneLock.is_with_hero()`).
- Todo `HitData` criado fora do `AttackRunner` (fantasma do Eco, dano de queda do Inverter) **precisa** preencher `hit.layer` (camada atual do herói / do alvo); senão o golpe é descartado pelo `Hurtbox`.
- O estilo temporário da edição volta para `Dimension.layer_style(Dimension.layer)` (o estilo da camada atual), não para "o estilo do modo".
- O Intruso (`scripts/enemies/enemy_intruder.gd`) é alvo válido de Pausa e Eco; Inverter não o afeta (armadura).

## As três edições
1. **Pausa** (`data/edits/pause.tres`, tier 1, custo 10, cooldown 6 s, estilo Silhueta 1.0 s): congela inimigos e bonecos num raio de 10 m por 1.2 s — eles param (velocidade guardada, sem física, sem IA, sem AttackRunner avançando), mas **continuam recebendo golpes**: o knockback acumulado é somado e aplicado todo de uma vez quando a pausa acaba. Contador de combo dos alvos continua. Implementar via método `set_frozen(frozen: bool)` nos alvos (grupo `freezable`), não por `process_mode` global.
2. **Inverter** (tier 2, custo 15, cooldown 8 s, estilo Mangá 0.8 s): inimigos num cone de 6 m à frente (no 2D, um retângulo ao longo do plano) têm a gravidade invertida por 1.5 s — sobem e grudam no "teto" invisível de 5 m acima do chão; ao acabar, caem e tomam dano de queda 8 e ficam em KNOCKDOWN. Método `set_gravity_scale(scale: float)` nos alvos.
3. **Eco** (tier 1, custo 8, cooldown 4 s, estilo Rabisco 0.6 s): o **próximo** golpe que o player acertar em até 3 s se repete 0.35 s depois como um "fantasma" (mesmo `AttackData`, mesma posição/orientação de quando foi dado, sem mover o player), com 60% do dano. Visual: cópia translúcida do `$Visual` do player no lugar do fantasma.

## Input (`project.godot`)
| Ação | Teclado | Controle |
|---|---|---|
| `edit_cast` | E | RB (10) — **o dash perde o RB e fica só no B (1)** |
| `edit_next` / `edit_prev` | R / F | D-pad direita (14) / esquerda (13) |

## HUD
Adicionar ao `scripts/ui/hud.gd`: os 3 slots no canto inferior direito (nome curto, selecionado em destaque, cinza se tier insuficiente, barra de cooldown), e o motivo de falha ("Confiança insuficiente", "Recarregando") por 0.8 s.

## Arquivos permitidos
- criar: `scripts/edits/*`, `data/edits/*`
- alterar: `scripts/player/player_controller.gd`, `scenes/player/player.tscn`, `scripts/enemies/enemy_grunt.gd`, `scripts/combat/training_dummy.gd`, `scripts/world/plane_lock.gd` (se precisar para gravidade invertida), `scripts/world/trust_rules.gd`, `data/world/default_trust_rules.tres`, `scripts/ui/hud.gd`, `scenes/ui/hud.tscn`, `project.godot` (só `[input]`)

## Critérios de pronto
1. As três edições funcionam no 3D e no 2D, com o estilo certo no frame do uso e retorno ao estilo do modo depois.
2. Pausa + combo: o knockback acumulado "estoura" ao fim, de forma legível.
3. Inverter + juggle: dá para continuar o combo nos inimigos no teto.
4. Eco repete o golpe certo, no lugar certo, uma única vez.
5. Custos, tiers e cooldowns respeitados e visíveis no HUD.
6. GDScript tipado, sem `print`, sem editar `.godot/`/`.import`. **Não fazer commit.**
