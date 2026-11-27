# Tarefa 012 — Inimigos com cara própria

Complexidade: média · Pedido do Gabriel (2026-11-26): "inimigos parecidos" (com o tema da referência).

> **Substituída em parte pela tarefa 013** (mesmo dia): o Gabriel jogou e pediu inimigos humanoides que lutem. Ficaram desta tarefa o conceito dos três vilões, o nó `Look` nas cenas e a regra de copiar o piscar e a escala da cápsula `Body`. Os modelos de primitivas, a animação procedural e `tools/build_enemy_looks.gd` foram removidos.

Leia antes: `AGENTS.md`, `docs/GDD.md` (4.1, 4.4, 5), `docs/tasks/008-boss.md`, `docs/tasks/010-protagonista-modelo.md`, `scripts/enemies/enemy_grunt.gd`, `scripts/enemies/enemy_intruder.gd`, `scripts/enemies/enemy_boss.gd`, `scripts/world/stepped_visual.gd`, `scripts/world/plane_lock.gd`, `shaders/toon.gdshader`.

## Conceito (original)
Num mundo onde o poder vem da confiança do público, os vilões são quem vive de **derrubar** essa confiança. Nomes e desenhos são nossos; nada do anime.

| Inimigo | Cena | Quem é | Silhueta |
|---|---|---|---|
| **Vaia** (capanga) | `enemy_grunt.tscn` | torcida paga para vaiar o herói | cabeça de megafone, ombros largos, punhos enormes, pernas curtas; vinho e amarelo, X no peito |
| **Paparazzo** (Intruso) | `enemy_intruder.tscn` | invade a dimensão atrás do flagra | alto e magro, cabeça de câmera com lente e flash, casaco longo, braços compridos; preto e magenta |
| **A Montadora** (chefe) | `enemy_boss.tscn` | editora que recorta a cena | 2,4 m, casaco em sino com faixas de película, cabeça de claquete com olho ciano, braços de lâmina de tesoura, dois rolos de filme girando nas costas; branco, preto e ciano (a paleta que a tarefa 008 já definiu) |

## Restrições que definem a solução
- **A lógica não muda.** `enemy_grunt.gd` usa `$Visual/Model/Body` (`MeshInstance3D`) para piscar (`material_override`) e crescer no aviso (`scale`); o chefe herda a cena do Intruso. Esses scripts e cenas têm trabalho não commitado de outra sessão.
- Mesmo padrão da tarefa 010: a cápsula `Body` continua existindo, **invisível**, e um nó de visual copia dela o piscar e a escala.
- Os modelos usam o `toon.gdshader` + contorno (não MToon nem `StandardMaterial3D`), para responder ao estilo Silhueta, ao `highlight` do `SteppedVisual` e à transparência de "fantasma" do `PlaneLock`.
- Caixas de colisão e hurtboxes não mudam; os modelos cabem nelas (capanga 1,6 m; Intruso 1,6 m × 1,15; chefe 2,4 m).

## O que fazer
1. **`scripts/enemies/enemy_look.gd`** (`class_name EnemyLook extends Node3D`):
   - `@export var model_scene: PackedScene` — instancia o modelo como filho no `_ready`;
   - esconde os outros `GeometryInstance3D` irmãos (a cápsula, o visor e as faixas do chefe);
   - copia `Body.material_override` para todas as malhas do modelo e `Body.scale` para a raiz;
   - **animação procedural** lendo o `EnemyGrunt` dono (estado e velocidade): parado, andando (pernas e braços), aviso (braço para trás), golpe (braço à frente), hitstun (tronco para trás), lançado (membros abertos), caído (deitado, compensando o achatamento do `Visual`);
   - articulações achadas por nome, todas opcionais: `Torso`, `Head`, `ArmL`, `ArmR`, `LegL`, `LegR`, `Jaw` (abre no aviso) e nós com prefixo `Spin` (giram sempre);
   - numa camada 2D a pose atualiza a 12 qps (animação "em 2s"), como pede o GDD.
2. **`tools/build_enemy_looks.gd`** — gerador (`extends SceneTree`) que monta os três modelos com primitivas e grava `scenes/enemies/looks/{vaia,paparazzo,montadora}_look.tscn` e os materiais em `data/materials/enemies/*.tres`.
3. **Cenas dos inimigos** (alteração mínima):
   - `enemy_grunt.tscn` e `enemy_intruder.tscn`: novo nó `Look` em `Visual/Model` com o script e o `model_scene`;
   - `enemy_boss.tscn`: sobrescrever só `model_scene` do `Look` herdado.

## Arquivos permitidos
- criar: `scripts/enemies/enemy_look.gd`, `tools/build_enemy_looks.gd`, `scenes/enemies/looks/*.tscn`, `data/materials/enemies/*.tres`, `docs/capturas/012-*.png`
- alterar: `scenes/enemies/enemy_grunt.tscn`, `scenes/enemies/enemy_intruder.tscn`, `scenes/enemies/enemy_boss.tscn` (só o que está acima)
- não tocar: `scripts/enemies/enemy_*.gd`, `data/enemies/*`, combate, jogador, testes, `docs/GDD.md`

## Critérios de pronto
1. `godot_console --headless --path . --import --quit` sem erro.
2. `sh tests/run_all.sh` com o mesmo número de `OK` de antes e nenhum `FALHOU`/`ERROR`.
3. Os três inimigos aparecem com modelo, piscam ao apanhar, ficam laranja no aviso, viram fantasma fora da camada do herói e somem ao morrer.
4. Capturas dos três no jogo (Real e 2D).

## Pendências conhecidas (fora do escopo)
- A Edição "Achatar" da tarefa 009 mexe no visual do alvo: conferir com o `Look` quando ela entrar.
- Modelos são primitivas; trocar por malhas esculpidas é só trocar o `model_scene`.

## Como testar
```bash
godot_console --headless --path . -s tools/build_enemy_looks.gd   # regenera os modelos
godot_console --headless --path . --import --quit
sh tests/run_all.sh
godot --path .   # Q até Mangá (camada 2) chama o Paparazzo; Pop ou Silhueta chamam a Montadora
```
