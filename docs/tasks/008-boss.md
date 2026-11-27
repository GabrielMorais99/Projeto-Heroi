# Tarefa 008 — Chefe: "A Montadora" (3 fases, duas dimensões-lar)

Complexidade: alta (gpt-6.2-astra) — IA de chefe.

Leia antes: `AGENTS.md`, `docs/GDD.md` (4.1 "Dimensões como camadas", "Presciência", 4.3, 4.4), `scripts/enemies/enemy_grunt.gd`, `scripts/enemies/enemy_intruder.gd`, `scripts/world/plane_lock.gd`, `scripts/world/dimension.gd`, `scripts/combat/*`, `scripts/edits/edit_target.gd`, `scripts/ui/hud.gd`.

## Conceito (original)
**A Montadora** é uma "editora" rival: ela recorta e cola a cena como numa ilha de edição. Vive em **duas** dimensões-lar, **Pop (camada 3)** e **Silhueta (camada 4)**. Se o herói entra em qualquer uma delas, ela rasga a tela e entra (como o Intruso). Para escapar, ele precisa ir para uma terceira camada ou para o Real. Na fase 3 ela aprende a **puxar o herói de volta**.
Visual placeholder: cápsula alta (2.4 m) branca com faixas pretas (fita de filme), "olho" retangular ciano. Nada do anime de referência.

## Arquitetura (decidida pelo orquestrador)
1. **Generalizar o Intruso:** `PlaneLock` ganha `@export var extra_home_layers: Array[int] = []`, e `func is_home(layer: int) -> bool` (`home_layer` ou extras). `EnemyIntruder` passa a entrar em **qualquer** camada-lar: ao entrar, `PlaneLock.layer` vira a camada do herói (`move_to_layer`), e o rasgo/entrada funcionam igual. O Intruso atual mantém só a camada 2 (regressão do `layer_test` não pode quebrar).
2. **`scripts/enemies/boss_stats.gd`** (`class_name BossStats extends EnemyStats`): `phase_thresholds: PackedFloat32Array = [0.66, 0.33]` (fração de vida), `phase_speed_multiplier: PackedFloat32Array = [1.0, 1.15, 1.35]`, `poise_per_phase: PackedFloat32Array = [30.0, 30.0, 0.0]` (dano acumulado que causa um flinch curto; 0 = sem armadura), `launchable_from_phase: int = 3`, `pull_cooldown: float = 8.0`, `pull_warning: float = 1.0`.
3. **`scripts/enemies/enemy_boss.gd`** (`class_name EnemyBoss extends EnemyIntruder`): máquina de estados própria por cima da do capanga (enum de **ações** do chefe, escolha por peso/distância, sem lógica espalhada):
   - **Fase 1:** `combo_corte` (3 golpes em sequência, cada um um `AttackData`) e `investida` (dash telegrafado ao longo do plano, 10 m, para atrás do herói).
   - **Fase 2:** + `recorte` — lança 2 "recortes" (projéteis retangulares) pelo chão ao longo do plano, um para cada lado. Projétil = `scripts/combat/projectile.gd` (`class_name Projectile extends Area3D`) com `ProjectileData` Resource (`speed`, `lifetime`, `size`, `attack: AttackData`); cria `HitData` com `layer` da camada da chefe.
   - **Fase 3:** + `corte_seco` — a cada `pull_cooldown`, se o herói estiver **fora** das camadas-lar dela, alerta "CORTE SECO" no HUD por `pull_warning`; se o herói não mudar de camada nesse tempo... ela puxa: `Dimension.force_layer(<camada-lar mais recente>)` e entra pelo rasgo atrás dele. Se o herói trocar de camada durante o aviso, o puxão falha (janela de reação). A Presciência continua valendo nos golpes.
   - Armadura: fases 1–2 não entram em LAUNCHED/KNOCKDOWN por golpes; acumulam `poise` e, ao estourar, flinch de 0.4 s (HITSTUN curto) e zera. Fase 3 é lançável normalmente (juggle possível).
   - Telegrafia: todo ataque tem windup visível (material de aviso + crescimento) ≥ 0.35 s; `investida` mostra uma linha no chão na direção.
   - Transição de fase: 0.8 s invulnerável, flash, `TimeControl.hitstop(0.2)`, alerta "FASE 2"/"FASE 3".
   - Ignora as fichas de ataque dos capangas.
   - Inverter: imune (`EditTarget.immune_to_invert`). Pausa: funciona, mas dura metade.
4. **Dados** em `data/enemies/boss/`: `boss_stats.tres` (vida 420, `move_speed` 5, `attack_range` 2.6, `preferred_distance` 3.2), um `.tres` por golpe (corte 1–3, investida, recorte do projétil) com hitstop/shake maiores que os do capanga, e `cut_projectile.tres`.
5. **HUD:** barra de chefe no topo central (nome "A MONTADORA", vida, 3 marcadores de fase) quando ela estiver visível; some quando ela some ou morre. Conecte por grupo `boss` (ela entra no grupo) — o HUD não pode depender de ela existir.
6. **Arena:** `scenes/enemies/enemy_boss.tscn` + um `BossSpawner` (reuse `EnemySpawner`) em `scenes/main.tscn`. Ela só "existe" quando o herói entra em Pop ou Silhueta (igual ao Intruso). Ao morrer: Confiança +15 (`TrustRules.boss_defeat_bonus`), alerta "MONTAGEM DESFEITA", respawn só após 20 s.

## Testes (obrigatório)
Crie `tests/boss_test.gd` (mesmo estilo dos outros: carrega `scenes/main.tscn`, remove `EnemySpawner` e `IntruderSpawner`, injeta inputs e imprime medições):
- herói vai para a camada 3 → chefe aparece em ≤ 1.3 s; herói vai para a camada 1 → ela some;
- vida dela cai com combos; as transições de fase acontecem nas frações certas (pode forçar dano direto via `Health.damage` para chegar nas fases);
- na fase 3, com o herói parado no Real, o puxão leva o herói para 3 ou 4 depois do aviso; se o herói trocar de camada durante o aviso, não puxa;
- `Engine.time_scale` volta a 1.
E inclua o teste em `tests/run_all.sh`.

## Arquivos permitidos
- criar: `scripts/enemies/boss_stats.gd`, `scripts/enemies/enemy_boss.gd`, `scripts/combat/projectile.gd`, `scripts/combat/projectile_data.gd`, `data/enemies/boss/*`, `scenes/enemies/enemy_boss.tscn`, `tests/boss_test.gd`
- alterar: `scripts/world/plane_lock.gd`, `scripts/enemies/enemy_intruder.gd`, `scripts/enemies/enemy_grunt.gd` (só ganchos virtuais necessários), `scripts/world/trust_rules.gd`, `scripts/world/trust.gd` (bônus do chefe), `scripts/ui/hud.gd`, `scenes/main.tscn`, `tests/run_all.sh`

## Critérios de pronto
1. Validação headless sem erro; regressão completa (`sh tests/run_all.sh`, `tests/selector_test.gd`) e `tests/boss_test.gd` passando.
2. Fases, armadura, projéteis, puxão e barra de chefe funcionando no 2D (Pop e Silhueta).
3. GDScript tipado, sem `print` (fora dos testes), sem editar `.godot/`/`.import`. **Não fazer commit.**
