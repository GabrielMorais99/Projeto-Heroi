# Tarefa 010 — Modelo animado do protagonista

Complexidade: média · Estado: **implementado, sem commit** (2026-11-26, sessão do protagonista, a pedido do Gabriel)

## Objetivo
Trocar a cápsula do jogador pelo modelo 3D do protagonista (VRM feito no VRoid) com animações, **sem mudar a lógica de jogo**: movimento, combate, Estalo, Edições e Confiança continuam no `PlayerController`.

## O que entrou
| Arquivo | Papel |
|---|---|
| `addons/vrm`, `addons/Godot-MToon-Shader` | godot-vrm (V-Sekai, MIT), master `e15199f` — importa `.vrm` no Godot 4.7 |
| `project.godot` | seção `[editor_plugins]` habilitando os dois add-ons (necessário para importar o `.vrm`) |
| `assets/models/protagonista/protagonista.vrm` | modelo v0.3.2 (VRM 1.0, 32 mil tris, MToon, esqueleto humanoide) |
| `assets/models/protagonista/protagonista_anims.res` | `AnimationLibrary` com 81 animações já no esqueleto do VRM |
| `assets/models/protagonista/LICENCA_ANIMACOES_CC0.txt` | licença das animações (Quaternius, CC0) |
| `scripts/player/hero_visual.gd` | `HeroVisual`: instancia o modelo e escolhe a animação observando o jogador |
| `scenes/player/player.tscn` | nó `Visual/Model/Hero` (girado 180°, escala 1,1); `Body` e `Nose` ficam invisíveis |

`player_controller.gd` **não foi alterado**. A cápsula `Body` continua existindo (invisível) porque o controlador ainda pisca o dano e faz o "soco de escala" nela; o `HeroVisual` copia o piscar para o modelo via `material_overlay`.

## Como o HeroVisual decide a animação
- parado → `Idle`; andando → `Jog_Fwd`; acima de 60% da velocidade máxima ou em dash → `Sprint` (velocidade da animação proporcional à do corpo);
- no ar → `Jump`; sinal `jumped` → `Jump_Start`;
- `AttackRunner.attack_started` → animação do dicionário `attack_animations` (por `AttackData.id`), esticada para caber em startup+active+recovery;
- `Hurtbox.hit_received` → `Hit_Chest` pelo tempo de hitstun;
- `EditCaster.edit_cast` e `Dimension.shift_performed` → `Spell_Simple_Shoot` (estalo provisório), só se o herói estiver livre e no chão.

## Verificado
- `godot_console --headless --path . --import --quit`: sem erros.
- `sh tests/run_all.sh`: 49 `OK`, igual ao antes da mudança.
- Capturas do jogo real (parado, correndo, golpe leve, golpe pesado, pulo, Estalo para o 2D, correndo no 2D): modelo aparece, anima e recebe o estilo da camada 2D.

## Não verificado / pendências
- **Sensação de jogo** (peso dos golpes, transições, câmera): teste do Gabriel.
- **Imagem residual** (`_spawn_afterimage` duplica `Visual/Model`): agora duplica o VRM inteiro; conferir pose e custo.
- **Realce/contorno** (`SteppedVisual.highlight_model`, shader toon da tarefa 007): o modelo usa MToon, não o `toon.gdshader`; o parâmetro `highlight` não tem efeito nele.
- **Soco de escala** do golpe e **morte**: o controlador anima a cápsula invisível e esconde o jogador ao morrer; falta levar isso ao modelo (ex.: `Death01`).
- **Dash**: usa `Sprint` acelerado; uma animação própria de esquiva ficaria melhor.
- **Estalo**: gesto de magia provisório; falta animação de estalar os dedos.
- **Tamanho no repositório**: `.vrm` 15 MB + animações 5 MB (binários). Avaliar Git LFS antes do commit.
- As fontes das animações (`ual1.glb`, `ual2.glb`) e o conversor `retarget_bake.gd` ficaram **fora** do repositório, em `D:\Projetos\Protagonista-Teste` e no Cérebro (`Design/Arquivos/vroid/godot_teste`).

## Como testar
1. `godot --path .` e jogar: WASD, Espaço, Shift (dash), J/K (golpes), Q (Estalo), E (Edição).
2. `sh tests/run_all.sh`.
