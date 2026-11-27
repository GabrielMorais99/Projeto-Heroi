# Tarefa 018 — Família de teleportes

Complexidade: **alta** (sistema de combate + mira) · Estado: **implementado** (2026-11-27, Codex Astra + correções do orquestrador após revisão; `teleport_test` 37 OK)

Pedido do Gabriel: o Teleporte de hoje (`TeleportEdit`) só joga os inimigos longe e para o alto, sem controle. Ele quer quatro teleportes, todos na roda de poderes (segurar E), cada um um `RealityEdit` próprio:

1. **Recortar e colar mirando** (substitui o Teleporte atual, mantém `id = &"teleport"`).
2. **Piscar até o alvo** (herói some e reaparece atrás do inimigo mirado).
3. **Trocar de lugar** (herói e inimigo trocam de posição).
4. **Marcar e voltar** (um uso marca o lugar, o próximo traz o herói de volta).

Leia antes: `docs/GDD.md` (4.2 e 4.3), `AGENTS.md`, `scripts/edits/*.gd`, `scripts/player/player_controller.gd` (`reality_targets`, `banish_target`, `teleport_target`, `_cast_edit`/roda), `scripts/player/hero_combos.gd` (`_blink_to` já faz o reaparecer atrás do alvo — **reaproveite a lógica**, movendo-a para o `PlayerController` como função pública `blink_behind(target)` e fazendo o `hero_combos.gd` chamar essa função).

O herói é apelão de propósito (memória do projeto): nada de custo de Confiança (`trust_cost = 0`, `min_tier = 0`). Sem equilibrar.

## Regras comuns
- **Alvo mirado** (`PlayerController.aimed_enemy(max_distance := 12.0) -> Node3D`): o inimigo vivo, na mesma camada do herói (`PlaneLock.is_with_hero()`), dentro de `max_distance`, com menor ângulo em relação à direção da câmera (`CameraRig`, eixo -Z horizontal) dentro de um cone de 35°; se nenhum no cone, o mais próximo a até 6 m; senão `null`. No 2D, o cone é trocado por "o mais próximo no lado para onde o herói olha, senão o mais próximo".
- Todos os efeitos usam o rastro de fantasmas que o herói já tem: emitir `dashed` antes e `dash_ended` depois do salto de posição (o `HeroVisual` cuida do visual). `reset_physics_interpolation()` depois de mover qualquer corpo.
- No 2D, toda posição final é projetada no plano (`Dimension.project_to_plane`).
- Nunca colocar o herói ou o inimigo dentro de parede: antes de mover, testar com `PhysicsShapeQueryParameters3D`/`move_and_collide(..., true)` ou raycast; se bloqueado, encurtar a distância até caber (passos de 0,25 m); se não couber, não teleporta (sem gastar recarga — `execute` devolve sem efeito e o caster não aplica cooldown; se o `EditCaster` hoje não permite isso, adicionar `func can_execute(caster) -> bool` em `RealityEdit` com default `true` e respeitar no caster).
- Inimigo atingido por qualquer teleporte fica atordoado: adicionar em `EnemyGrunt` a função pública `stun(duration: float)` que leva ao estado `HITSTUN` pelo tempo dado (não atordoa morto nem `LAUNCHED`; a chefe e o Intruso herdam — para a chefe, respeitar a armadura existente: se ela tiver poise/armadura ativa, ignorar o stun).

## 1. Recortar e colar (`scripts/edits/teleport_edit.gd`, `data/edits/teleport.tres`, nome "Recortar e colar")
- Ao usar: pega os alvos de `reality_targets()` (até 3). Se não houver, nada acontece (sem recarga).
- Entra em **modo mira**: `TimeControl.set_slowmo(0.2)`, os alvos ficam "recortados" (sem IA e sem gravidade, como `EditTarget.frozen`; pode usar `freeze` e `unfreeze` se servir) e com o contorno destacado (`SteppedVisual.highlight_model`).
- Um **marcador de cola** aparece no mundo: anel/retângulo tracejado ciano no ponto mirado. Ponto mirado = raycast do centro da tela (câmera atual) até 18 m contra a camada 1 (mundo) e contra inimigos. No 2D, o ponto é projetado no plano.
- Confirma com **E de novo** (mesma ação do estalo), **chute leve** ou **clique esquerdo**; cancela com **Q** (volta os alvos ao lugar, sem recarga). Se passar 2,5 s reais, confirma sozinho.
- Ao colar:
  - mirando o **chão**: os alvos aparecem 2,5 m acima do ponto, espalhados 1 m entre si, e caem (atordoados 0,6 s);
  - mirando **outro inimigo**: os alvos aparecem em cima dele; todos (alvos e o inimigo de baixo) levam 10 de dano e ficam atordoados 0,8 s;
  - mirando uma **parede** (normal com |y| < 0,3): os alvos ficam "colados" na parede a 1,6 m de altura, sem gravidade, atordoados 1,5 s, depois caem.
- Ao sair do modo mira: `TimeControl.clear_slowmo()`, descongela, remove o marcador. Garantir a saída também se o herói morrer ou a camada mudar.

## 2. Piscar (`scripts/edits/blink_edit.gd`, `data/edits/blink.tres`, nome "Piscar")
- Usa `aimed_enemy()`. Herói reaparece atrás dele a `blink_gap` (o mesmo do combo) via `blink_behind`, virado para ele. O alvo fica atordoado 0,4 s.
- Recarga curta: **0,35 s** (para encadear de um inimigo para outro).
- Durante 0,2 s depois do piscar o herói fica invulnerável (já é intocável pela Presciência, mas evita que o golpe em andamento "conecte" no frame do teleporte).

## 3. Trocar de lugar (`scripts/edits/swap_edit.gd`, `data/edits/swap.tres`, nome "Trocar")
- Usa `aimed_enemy()`. Herói e alvo trocam de posição (cada um no ponto do outro, mantendo a altura do chão de cada ponto); o herói fica virado para o alvo. O alvo fica atordoado 0,5 s. Recarga 1,0 s.

## 4. Marcar e voltar (`scripts/edits/mark_edit.gd`, `data/edits/mark.tres`, nome "Marca")
- Sem marca: grava a posição do herói (e a camada atual) e deixa no chão um marcador visível (anel ciano que pulsa, `MeshInstance3D` com material sem sombra, filho da cena atual — não do herói). Recarga 0,3 s.
- Com marca: herói volta para a marca (rastro de fantasmas), a marca some. Se a camada atual for diferente da gravada, só a posição volta (projetada no plano se 2D). Recarga 1,0 s.
- A marca é apagada no respawn do herói.
- O HUD (`scripts/ui/hud.gd`, slot do poder) mostra "Marca" quando não há marca e "Voltar" quando há (usar uma função `display_label(caster)` em `RealityEdit` com default `display_name`, sobrescrita no `MarkEdit`).

## Roda e HUD
- `scenes/player/player.tscn`, `EditCaster.slots` em ordem: Pausa, Inverter, Eco, Recortar e colar, Piscar, Trocar, Marca, Outra dimensão.
- Conferir que a roda (`player_controller.gd`, seleção por ângulo) e o HUD (`hud.gd`, slots embaixo à direita) funcionam com 8 slots; se a fileira do HUD não couber em 1280 px de largura, reduzir a largura dos slots.
- `scripts/ui/controls_panel.gd`: atualizar o texto da roda.

## Arquivos permitidos
`scripts/edits/` (novos e `teleport_edit.gd`, `reality_edit.gd`, `edit_caster.gd`), `data/edits/` (novos e `teleport.tres`), `scripts/player/player_controller.gd`, `scripts/player/hero_combos.gd`, `scripts/enemies/enemy_grunt.gd`, `scripts/enemies/enemy_boss.gd` (só se precisar para o stun), `scenes/player/player.tscn` (só os slots e ext_resources), `scripts/ui/hud.gd`, `scripts/ui/controls_panel.gd`, `tests/teleport_test.gd` (novo), `tests/run_all.sh` (acrescentar o teste).
Não mexer em `.godot/`, `.import`, `hero_visual.gd`, `plane_lock.gd`.

## Teste automatizado (`tests/teleport_test.gd`, no padrão de `tests/boss_test.gd`, linhas `OK | ...`/`FALHOU | ...`)
1. Piscar: herói a 6 m de um capanga olhando para ele → depois do uso, herói a ≤ `blink_gap` + 0,2 do capanga, do lado oposto ao de antes, capanga em `HITSTUN`.
2. Piscar duas vezes seguidas em dois capangas com 0,4 s de intervalo → as duas funcionam.
3. Trocar: posições trocadas (erro ≤ 0,3 m), capanga em `HITSTUN`.
4. Marcar e voltar: marca, anda 8 m, volta → herói a ≤ 0,3 m da marca; o marcador some.
5. Recortar e colar: com um capanga atingido há pouco, usar → `Engine.time_scale` ≈ 0,2 e capanga congelado; forçar o ponto de mira (expor `debug_paste_point` ou função `paste_at(point, normal, hit_enemy)` testável) no chão a 6 m → capanga aparece ~2,5 m acima do ponto, time_scale volta a 1. Repetir mirando uma parede → capanga sem cair por 1 s.
6. Teleporte bloqueado: piscar com o alvo encostado numa parede de modo que "atrás" fica dentro dela → herói não entra na parede.
7. No fim, `Engine.time_scale` = 1.

## Pronto quando
- `godot_console --headless --path . --import --quit` sem erro.
- `sh tests/run_all.sh` passa (os 49 `OK` da chefe continuam) e o `teleport_test` todo `OK`.
- Não fazer commit.
