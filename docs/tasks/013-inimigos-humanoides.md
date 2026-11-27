# Tarefa 013 — Inimigos humanoides que lutam

Complexidade: alta (combate) · Estado: **implementado, sem commit** (2026-11-26)

Motivo: o Gabriel jogou a versão da tarefa 012 (modelos de primitivas) e disse: "esses inimigos são muito ruim para testar contra o x pois não tem luta, eles são simples e não são humanoides". Esta tarefa **substitui** os modelos e a animação procedural da 012; a cidade (011) não muda.

Leia antes: `AGENTS.md`, `docs/GDD.md` (4.1, 4.4), `docs/tasks/012-inimigos-visual.md`, `scripts/enemies/enemy_grunt.gd`, `scripts/combat/attack_runner.gd`, `scripts/combat/attack_data.gd`.

## 1. Modelo humanoide com animações de luta
- Base: o **manequim** da Universal Animation Library 1 e 2 (Quaternius, **CC0**), o mesmo pacote das animações do protagonista. Os `.glb` já estavam em `D:\Projetos\Protagonista-Teste\assets\anim_src` e continuam **fora** do repositório.
- Os dois arquivos trazem a mesma malha e o mesmo esqueleto em repouso, só com nomes de osso diferentes. Por isso as animações do segundo entram só **renomeando as trilhas** (sem conversão de pose).
- `tools/build_enemy_humanoids.gd` grava:
  - `assets/models/enemies/mannequin_mesh.res`, `mannequin_skin.res`, `mannequin_anims.res` (81 animações, ~3 MB) e `LICENCA_MANEQUIM_CC0.txt`;
  - `scenes/enemies/looks/{vaia,paparazzo,montadora}_look.tscn`: manequim + materiais toon + adereços presos aos ossos (`BoneAttachment3D`);
  - `data/materials/enemies/*.tres`.
- `scripts/enemies/enemy_look_model.gd` (`EnemyLookModel`): raiz de cada modelo, com a **tabela de animações** (golpe → animação, aviso, parado, andar, correr, pancadas, lançado, caído). É dado do modelo.
- `scripts/enemies/enemy_look.gd` (`EnemyLook`) foi reescrito: toca o `AnimationPlayer` do modelo conforme o estado do `EnemyGrunt`, o sinal `AttackRunner.attack_started` (cada golpe estica a animação para caber em startup + ativo + recuperação) e `Hurtbox.hit_received` (reações alternadas a cada pancada do combo). Continua copiando da cápsula `Body` o piscar e a escala. Nas camadas 2D a animação avança a 12 qps; na Pausa ela congela.

| Inimigo | Corpo | Adereços | Luta |
|---|---|---|---|
| **Vaia** | vinho, juntas pretas, 1,68 m | capuz, megafone no rosto, X no peito, luvas amarelas | boxe: `Punch_Enter` (aviso), `Punch_Jab`, `Punch_Cross`, `Melee_Hook` |
| **Paparazzo** | roxo, juntas pretas, 1,9 m | cabeça de câmera com lente e flash, alça, casaco, **monopé** na mão | três golpes de monopé: `Sword_Regular_A`, `Sword_Regular_B`, `Sword_Attack` |
| **A Montadora** | branca, juntas pretas, 2,35 m | cabeça de claquete, olho ciano, rolos girando nas costas, saia com película, **lâmina de tesoura em cada mão** | `corte_1/2/3`, `investida` e `recorte` mapeados para `Sword_*` e `OverhandThrow` |

## 2. IA que pressiona (dados + três ganchos pequenos)
- `EnemyStats` ganhou `combo: Array[AttackData]`, `combo_reach` e `circle_speed`.
- `enemy_grunt.gd`:
  - `_continue_combo()`: ao fim de um golpe, emenda o próximo da sequência se o herói ainda estiver a até `combo_reach`, virando para ele;
  - `_tick_attack()`: aplica `AttackData.lunge_speed` na preparação do golpe (passo à frente);
  - `_space_from_target()`: na distância certa, **rodeia** o herói (`circle_speed`) em vez de ficar parado esperando a vez.
- O chefe sobrescreve `_begin_attack`, `_tick_attack` e `_chase`: a lógica dele não mudou.
- Dados novos em `data/enemies/`: `vaia_jab`, `vaia_cross`, `vaia_hook`, `paparazzo_flash_1/2/3`; `grunt_stats.tres` e `intruder_stats.tres` apontam para eles (Vaia mais rápido, recarga 1,0 s; Paparazzo com alcance maior). `grunt_attack.tres` e `intruder_attack.tres` ficaram no repositório, sem uso.

## Arquivos
- criados: `tools/build_enemy_humanoids.gd`, `scripts/enemies/enemy_look_model.gd`, `assets/models/enemies/*`, `scenes/enemies/looks/*`, `data/materials/enemies/*`, `data/enemies/vaia_*.tres`, `data/enemies/paparazzo_flash_*.tres`
- alterados: `scripts/enemies/enemy_look.gd` (reescrito), `scripts/enemies/enemy_stats.gd` (3 campos), `scripts/enemies/enemy_grunt.gd` (os três ganchos acima), `data/enemies/grunt_stats.tres`, `data/enemies/intruder_stats.tres`
- removidos: `tools/build_enemy_looks.gd` e os modelos de primitivas da 012

## Verificado
- Import headless sem erro; `sh tests/run_all.sh` (ver resultado no relatório da sessão).
- Medição em jogo, 7,5 s parado: os Vaias iniciaram 5 jabs, 5 cruzados e 4 ganchos, e o primeiro Vaia passou por `Jog_Fwd_Loop`, `Walk_Loop`, `Punch_Enter`, `Punch_Jab`, `Punch_Cross`, `Melee_Hook`.
- Capturas em `docs/capturas/013-*.png`.

## Não verificado / pendências
- **Sensação da luta** (ritmo, dano, legibilidade dos avisos, dificuldade com a Presciência): teste do Gabriel. Os números dos golpes são um primeiro chute.
- Inimigo **não defende nem esquiva**; reage ao combo só com animação de pancada. Bloqueio e contra-ataque seriam o próximo passo.
- A animação do golpe é esticada no tempo total; o instante do impacto não está alinhado quadro a quadro com a hitbox.
- Sem animação própria de levantar (usa a transição para parado) e sem `Death` completo (o inimigo encolhe e some, como antes).
- `Recorte` da Montadora passa de ATTACK a RECOVER no mesmo tick; conferir se o `OverhandThrow` aparece.
- Os três usam o mesmo corpo (manequim) com cores e adereços diferentes; corpos próprios ficam para quando houver modelos.
- **Achatar** (tarefa 009): conferir com o modelo novo.

## Como testar
```bash
godot_console --headless --path . -s tools/build_enemy_humanoids.gd   # regenera (precisa dos .glb da UAL)
godot_console --headless --path . --import --quit
sh tests/run_all.sh
godot --path .   # Q até Mangá chama o Paparazzo; Pop ou Silhueta chamam a Montadora
```
