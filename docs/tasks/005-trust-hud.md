# Tarefa 005 — Medidor de Confiança + HUD

Complexidade: média (gpt-6.2-sol medium) — regras em dados e UI; sem física nova.

Leia antes: `AGENTS.md`, `docs/GDD.md` (seções 4.1 "Estilos de Realidade" e 4.3) e o código de `scripts/combat/`, `scripts/world/`, `scripts/enemies/`.

## Objetivo
A **Confiança** (0–100) é o recurso central: sobe com combate variado e estiloso, desce com dano e repetição, e define o teto de poder. O HUD mostra vida, Confiança, combo e o estilo atual.

## Arquitetura (decidida pelo orquestrador)
- **Autoload `Trust`** (`scripts/world/trust.gd`): `var value: float`, `signal trust_changed(value: float, delta: float, reason: StringName)`, `signal tier_changed(tier: int)`, `func add(amount: float, reason: StringName) -> void`, `func get_tier() -> int`. Valores e regras vêm de `TrustRules` (`scripts/world/trust_rules.gd`, `class_name TrustRules extends Resource`, `data/world/default_trust_rules.tres`). Começa em `start_value`.
- **Tiers** (teto de poder): `tier_thresholds: PackedFloat32Array = [0, 25, 50, 75, 100]` → tier 0..4. Tier 4 = "Manifestação disponível" (só o estado e o sinal; a Manifestação em si é tarefa futura).
- O `Trust` **escuta sinais**, não é chamado por dentro de outros sistemas: o player expõe/encaminha `AttackRunner.attack_hit`; o `Dimension` tem `dimension_changed` e `style_changed`; `Health.changed`/`died` do player e dos inimigos. Conecte no `_ready` do player/inimigo (`Trust.watch_...`) ou faça o `Trust` procurar o grupo `player` e conectar — escolha **um** padrão e documente no topo do arquivo.

## Regras (em `TrustRules`, todos `@export`)
| Evento | Efeito padrão |
|---|---|
| acerto com golpe **diferente** dos últimos 3 golpes que acertaram | +1.5 |
| acerto repetindo um dos últimos 3 golpes | −0.5 (`repeat_penalty`) |
| a cada 5 de combo (contador do player: zera 1.2 s sem acertar ou ao levar dano) | +3 |
| **Dimension Cancel**: Estalo durante um ataque que acertou alguém | +5 |
| troca de Estilo de Realidade com combo ≥ 3 | +2 |
| inimigo derrotado | +4; se derrotado no ar (estado LAUNCHED) +2 extra |
| levar dano | −(dano × 0.6) |
| sem acertar nada por 6 s | decai −1 por segundo até `idle_floor` (20) |

## Efeito do tier (só o necessário agora)
- `AttackData` **não** muda. O player ganha `damage_multiplier` lido do tier: `[0.8, 0.9, 1.0, 1.15, 1.3]` (em `TrustRules.damage_by_tier`), aplicado ao `HitData.damage`.
- O Estalo (Dimension Cancel) custa Confiança se for usado **fora** de combo: −2 (`shift_cost_idle`). Se a Confiança estiver abaixo de 2, o Estalo ainda funciona (nunca travar a mecânica principal).

## HUD (`scenes/ui/hud.tscn`, `scripts/ui/hud.gd`)
`CanvasLayer` **acima** do filtro de estilo (layer 5), para os filtros não estragarem a leitura. Visual próprio, chapado e gráfico (combina com os estilos):
- canto superior esquerdo: barra de vida do player.
- canto inferior esquerdo: **Medidor de Confiança** — anel/arco segmentado em 4 tiers, número 0–100, cor do tier; pulso rápido de escala ao subir, tremor vermelho ao descer. Texto curto do motivo da última mudança ("Variedade +1.5", "Repetição −0.5", "Dimension Cancel +5") que some em 1 s.
- lado direito: contador de combo grande (some quando zera) e nome do estilo atual (`RealityStyle.display_name`) por 1.2 s após cada troca.
- tier 4: o anel brilha e aparece "MANIFESTAÇÃO" (ainda sem ação).
- Desenho por `Control` + `_draw()` ou nós simples; sem assets externos. Fonte padrão.

## Arquivos permitidos
- criar: `scripts/world/trust.gd`, `scripts/world/trust_rules.gd`, `data/world/default_trust_rules.tres`, `scripts/ui/*`, `scenes/ui/*`
- alterar: `scripts/player/player_controller.gd`, `scripts/combat/attack_runner.gd` (só o multiplicador de dano), `scripts/enemies/enemy_grunt.gd` (só emitir/expor o que o Trust precisa), `scripts/world/dimension.gd` (só sinais/consulta, sem mudar comportamento), `scenes/main.tscn` (instanciar o HUD), `project.godot` (só `[autoload]`)

## Critérios de pronto
1. Combo variado sobe a Confiança visivelmente; spam do mesmo golpe desce; levar dano desce.
2. Dimension Cancel dá o bônus e aparece no HUD.
3. Tier muda o dano (verificável pelo contador de vida do inimigo).
4. HUD legível em **todos** os estilos (inclusive Mangá e Silhueta), sem ser afetado pelo filtro.
5. GDScript tipado, sem `print`, sem editar `.godot/`/`.import`. **Não fazer commit.**
