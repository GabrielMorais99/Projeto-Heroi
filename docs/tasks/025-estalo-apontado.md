# 025 — Estalo Apontado

**Complexidade:** média. Fase 6 de `docs/plano-anime.md` (poderes mais perto do X).

## Objetivo
Um novo poder na roda de Edições (E): o herói estala apontando para longe, e **todo o bando à frente dele sobe de uma vez e fica congelado no ar**. Enquanto estão suspensos, os golpes que eles levam ficam guardados, como na Pausa. No fim, **todos despencam juntos**, batem no chão, tomam dano e ficam atordoados. É o "estalo que acerta de longe" do GDD (seção 7, em aberto).

A diferença para a Antigravidade (`invert`): ela levanta devagar, só em volta do herói. O Estalo Apontado alcança longe, num cone à frente; a subida é seca, em 0,25 s; o corpo fica parado no ar, sem flutuar; e a queda é sincronizada, como um golpe.

## Regras
1. **Id e nome:** id `point_snap`, nome "Estalo Apontado". Custo de confiança 0, `min_tier` 0, recarga 1,2 s (o herói é apelão: ver `AGENTS.md` e o GDD).
2. **Alvos:**
   - são os `EditTarget` válidos (`is_valid_target()`) a até `reach` = 22 m do herói;
   - no 3D, ficam dentro de um cone de `cone_degrees` = 55° (ângulo total) em volta da frente da câmera, projetada no chão (use `caster.get_node("CameraRig").global_basis`, como em `PlayerController.aimed_enemy`);
   - no 2D, são os que estão do lado para onde o herói olha (`caster.facing_direction`) ao longo de `Dimension.plane_axis`, sem cone;
   - **se não houver alvo, o poder não é lançado** (`can_execute` devolve false), e então não gasta recarga nem toca o estalo.
3. **Suspensão** (`EditTarget.suspend(height, rise_time, hold, slam_speed, slam_damage)`):
   - o alvo fica `frozen = true` desde o início, guardando golpes como na Pausa;
   - o corpo sobe `height` = 3,0 m em `rise_time` = 0,25 s, com tween de `global_position`, ease out;
   - antes de subir, um raycast para cima limita a altura ao teto (deixe 0,3 m de folga);
   - fica parado lá por `hold` = 1,6 s;
   - **depois todos soltam no mesmo instante:** use um único timer no poder, não um por alvo;
   - ao soltar, chama o `_release()` normal com o knockback guardado mais uma velocidade para baixo de `slam_speed` = 18 m/s, e marca `pending_fall_damage = slam_damage` (14), que o inimigo já consome ao tocar o chão;
   - quem tem `immune_to_invert` (o chefe) também fica imune ao Estalo Apontado;
   - `clear_effects()` (Exílio) e um novo `freeze`/`unfreeze` precisam cancelar a suspensão sem deixar tween vivo. Use um serial, como `_freeze_serial`.
4. **Visual da ruptura:**
   - nova forma `RINGS` em `RealityRift` e em `shaders/reality_rift.gdshader`;
   - são três anéis concêntricos finos em volta do ponto de origem, girando em sentidos alternados;
   - cada anel é um arco aberto (não um círculo fechado), na paleta roxo, azul e ciano do GDD (seção 5);
   - dura cerca de 0,6 s;
   - registre `&"point_snap": [Shape.RINGS, 0.6, 1.0]` em `KINDS`.
5. **Interface:**
   - ícone próprio em `scripts/ui/edit_icons.gd`: mão com dois dedos apontando, ou uma seta com dois anéis (siga o padrão dos outros);
   - cor de destaque azul-violeta;
   - nome curto "Apontar";
   - em `controls_panel.gd`, entrada em `SNAP_NAMES` ("ESTALO APONTADO") e em `BANNERS` ("SUSPENDER").
6. **Som:**
   - em `hero_sounds.gd`, `SNAP_SOUNDS[&"point_snap"] = ["snap", "freeze"]`;
   - na queda sincronizada, tocar um `hit_heavy` só uma vez para todo o bando, não um por alvo. O poder pode emitir um sinal ou chamar o som pelo grupo; escolha o jeito mais simples sem mexer nos arquivos proibidos.
7. **Dados:** `data/edits/point_snap.tres`, com os números exportados em `PointSnapEdit` (`reach`, `cone_degrees`, `height`, `rise_time`, `hold`, `slam_speed`, `slam_damage`) e `style_duration` curto (0,4) com o estilo `manga` ou nenhum. Siga `invert.tres`.
8. **Na roda:** adicione o recurso como **nono slot** do `EditCaster` em `scenes/player/player.tscn`, no fim da lista. A roda já desenha qualquer quantidade.

## Arquivos permitidos
- Novos:
  - `scripts/edits/point_snap_edit.gd` (`class_name PointSnapEdit extends RealityEdit`);
  - `data/edits/point_snap.tres`;
  - `tests/point_snap_test.gd`.
- Editar:
  - `scripts/edits/edit_target.gd`;
  - `scripts/ui/reality_rift.gd` e `shaders/reality_rift.gdshader`;
  - `scripts/ui/edit_icons.gd`;
  - `scripts/ui/controls_panel.gd`;
  - `scripts/player/hero_sounds.gd`;
  - `scenes/player/player.tscn` (só a lista `slots` do EditCaster e o `ext_resource` novo);
  - `tests/run_all.sh` (pôr `point_snap_test` na lista);
  - `docs/GDD.md` (uma linha na lista de poderes e tirar "Estalo que acerta de longe" de "Em aberto").

**PROIBIDO editar:** `player_controller.gd`, `hero_visual.gd`, `hero_fx.gd`, `hero_transmute.gd`, `attack_runner.gd`, `banish_edit.gd`, `survival_*`, `project.godot`. Esses arquivos têm trabalho sem commit de outra sessão. Se achar que precisa mexer num deles, pare e explique no relatório.

## Critérios de pronto
- `godot_console --headless --path . --import --quit` roda sem erros de script.
- **Teste novo `tests/point_snap_test.gd`**, no padrão de `tests/teleport_test.gd`: sem nomes de classe no script do teste, porque ele compila antes dos autoloads; arena própria; capangas com `set_physics_process(false)` quando precisar.
  1. Três capangas a 15 m à frente, dentro do cone, e um atrás do herói. Lançar `point_snap` (selecionar o slot e `try_cast`, como `_cast` do teste de teleporte).
  2. Em até 0,4 s, os três da frente estão pelo menos 2,5 m mais altos. O de trás não se mexeu.
  3. Enquanto suspensos, a altura varia menos de 0,1 m.
  4. Um golpe aplicado num suspenso durante o `hold` fica guardado e é solto na queda (veja `_on_attack_hit` no teste de teleporte).
  5. Depois do `hold`, os três tocam o chão com no máximo 0,15 s de diferença entre o primeiro e o último, perdem vida pelo `slam_damage` e entram em `HITSTUN`.
  6. Sem nenhum capanga no cone, `try_cast` devolve false.
  7. Exílio, ou `clear_effects()`, num suspenso o solta na hora e não deixa nada pendurado.
- `sh tests/run_all.sh` passa inteiro, sem `ERROR:` e sem `FALHOU`.
- Não fazer commit.

## Como testar à mão
Rodar o jogo, segurar E, escolher "Apontar", mirar um grupo a uns 15 m e soltar. O bando sobe seco, fica parado no ar, dá tempo de bater em um e todos caem juntos com um baque.
