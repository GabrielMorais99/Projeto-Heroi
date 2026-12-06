# 047 — Drones-câmera com flash

**Complexidade:** média. Primeira tarefa da Fase 3 ("Cidade ao vivo") de `docs/plano-anime.md`. O telão ao vivo, a próxima tarefa, vai usar a câmera de um destes drones.

## Objetivo
A luta é transmitida. Três drones de TV voam em volta dela, sempre do lado de lá da luta em relação à câmera do jogador: aparecem ao fundo e não tapam a visão. Nos golpes fortes do herói, um ou dois drones disparam um flash de foto.

## Como está hoje
- **Herói:** `PlayerController` (grupo `player`) emite `attack_hit(attack: AttackData, target: Hurtbox)` a cada acerto.
  - `AttackData.screen_shake` separa os golpes: os leves têm 0,04–0,08; `heavy_1` (0,15), `launcher` (0,10), `air_heavy` (0,18), `sword_heavy` (0,2) e `dimension_cut` (0,3) são os fortes.
- **Inimigos:** grupo `enemies`.
- **Câmera do jogador:** `CameraRig` (grupo `camera_rig`). No modo 2D, a câmera fica ortográfica e olha ao longo da normal do plano (`Dimension.is_2d()`, `Dimension.plane_axis`).
- **Tempo:** o hitstop e a câmera lenta mexem em `Engine.time_scale` (`TimeControl`).
- **Silhueta:** o `toon.gdshader` com `scenery = true` vira papel claro na Silhueta (`global uniform silhouette_mode`).
- **Cena:** `scenes/main.tscn` (raiz `Arena`) é instanciada por `scenes/survival.tscn`, a cena principal. O que for posto na `Arena` aparece nas duas.

## Regras

### 1. `scripts/world/camera_drone.gd` (novo, `class_name CameraDrone`, `extends Node3D`)
- **Malha montada no `_ready`,** sem arquivo de modelo, com o `toon.gdshader` e `scenery = true`:
  - corpo: caixa de 0,5 × 0,12 × 0,5 m;
  - quatro braços em X, cada um com um rotor (disco fino de 0,3 m de diâmetro) que gira;
  - casulo da câmera embaixo, na frente, com lente escura;
  - luz vermelha de "no ar" (toon `unlit`) que pisca a 1 Hz.
- **Flash:** um `OmniLight3D` filho (alcance 6 m, sem sombra, branco-azulado) e um quad de brilho (billboard, toon `unlit`) na lente.
  - Em repouso, os dois ficam invisíveis.
  - `flash()`: liga os dois. Energia da luz de 6 até 0 e escala do quad de 0 a 1,2 e de volta a 0, em **0,15 s de tempo real** (`Time.get_ticks_usec`). Assim o flash acaba mesmo com `Engine.time_scale` = 0; durante o hitstop ele aparece congelado no quadro do impacto, como uma foto.
  - Um drone não dispara de novo antes de 0,25 s.
- **Voo:** `fly_to(target: Vector3, look_at_point: Vector3, delta: float)`.
  - Vai até o alvo com velocidade máxima de 9 m/s e suavização exponencial.
  - Vira o casulo para o ponto olhado (só yaw e pitch).
  - Inclina o corpo até 15° na direção do movimento.

### 2. `scripts/world/drone_swarm.gd` (novo, `class_name DroneSwarm`, `extends Node3D`)
- **Exports:** `count` = 3, `radius_min` = 7,0, `radius_max` = 10,0, `height_min` = 4,0, `height_max` = 7,0, `orbit_speed` = 0,25 rad/s, `focus_radius` = 14,0, `far_arc` = 75° (graus), `heavy_shake` = 0,10 e `collision_mask` = 1.
- **Montagem:** no `_ready`, cria `count` filhos `CameraDrone`, acha o herói (grupo `player`) e conecta em `attack_hit`.
- **Foco da luta,** a cada quadro de física:
  - centro dos inimigos (grupo `enemies`) a até `focus_radius` do herói;
  - foco = herói puxado 35% para esse centro (só o herói, se não houver inimigo perto);
  - suavizado com meia-vida de ~0,4 s.
- **Lado de lá:**
  - direção horizontal da câmera atual (`get_viewport().get_camera_3d()`), do foco para longe da câmera;
  - os drones se espalham num arco de ±`far_arc` em volta dessa direção;
  - cada um oscila devagar no arco (`orbit_speed`, sentidos alternados), com raio e altura variando entre os limites (seno lento com fase própria).
  - Vale também no 2D, porque a câmera olha ao longo da normal do plano: os drones ficam atrás do plano da luta.
- **Sem atravessar prédio:**
  - raio (`intersect_ray`, `collision_mask`) do foco + 1,5 m para cima até o alvo de cada drone;
  - se bater, o alvo vira o ponto de batida recuado 0,8 m para o foco;
  - o raio exclui o herói e os inimigos.
- **Flash:** em `attack_hit` com `attack.screen_shake >= heavy_shake`, sorteie 1 ou 2 drones. Cada um dispara `flash()` com atraso de 0 a 0,08 s, também em tempo real.
- **Pausa:** com `get_tree().paused` (menu de pausa), os drones param. Use o `process_mode` padrão.

### 3. Cena
`scenes/main.tscn`: um nó `DroneSwarm` filho da `Arena`, com os valores padrão.

### 4. Teste `tests/drone_test.gd` (+ entrada em `tests/run_all.sh`)
Carrega `scenes/main.tscn`, como os outros testes, e confere:
- 3 `CameraDrone`, cada um com malha de toon `scenery` e flash invisível em repouso;
- depois de ~2 s de física:
  - cada drone está entre `radius_min − 1` e `radius_max + 1` do foco, na horizontal, e entre `height_min − 1` e `height_max + 1` acima dele;
  - todos estão do lado de lá da câmera (produto escalar positivo com a direção para longe dela);
- nenhum drone está dentro de corpo estático (`intersect_point` ou consulta de esfera de 0,3 m);
- `attack_hit` com um golpe leve (`light_1.tres`) não dispara flash; com um forte (`heavy_1.tres`), pelo menos um flash fica visível em até 0,1 s;
- 0,5 s depois, todos os flashes estão invisíveis de novo.

Emita o sinal direto no herói (`player.attack_hit.emit(attack, null)`). O enxame não pode depender do `target`.

### 5. Documentação
- `docs/GDD.md`, seção 5: uma frase sobre os drones de TV com flash.
- `docs/plano-anime.md`, Fase 3: status "em andamento, drones feitos (tarefa 047)".

## Arquivos permitidos
- `scripts/world/camera_drone.gd` e `scripts/world/drone_swarm.gd` (novos)
- `scenes/main.tscn` (só o nó `DroneSwarm`)
- `tests/drone_test.gd` (novo) e `tests/run_all.sh` (só acrescentar `drone_test` na lista)
- `docs/GDD.md`, `docs/plano-anime.md` e este briefing

**Não mexa:** `scripts/player/**`, `scripts/enemies/**`, `scripts/combat/**`, `project.godot`, nem nos shaders. Há trabalho em andamento de outras sessões nesses arquivos.

## Critérios de pronto
- `godot_console --headless --path . --import --quit` sem erro.
- `godot_console --headless --path . -s tests/drone_test.gd` passa.
- A suíte completa passa numa cópia limpa (HEAD + só estes arquivos).
- **Capturas:** luta na praça com os drones ao fundo, um flash num golpe forte, modo 2D e Silhueta.

---

## Decisões
- O Codex (`gpt-6.2-sol` medium) fez a primeira versão. O orquestrador ajustou depois que as capturas mostraram problemas:
  - o drone ficou 35% maior (`size` 1,35), porque ao fundo da luta ele sumia;
  - o flash agora estoura no máximo no primeiro quadro e apaga em 150 ms. Antes ele crescia do zero e mal aparecia;
  - o brilho virou uma estrela de quatro pontas num shader próprio, `shaders/flash_sparkle.gdshader` (somado à cena, acima de 1 para o glow espalhar), com giro aleatório a cada foto;
  - a luz do flash alcança 12 m, a distância em que o drone voa da luta.
- **Parede logo atrás da luta:** o enxame tenta outros ângulos, sem sair do arco do fundo (`far_arc`), e por fim subir. Sem espaço, o drone some em vez de cair na cara do herói. A visibilidade vale pela posição atual, e não pelo destino: voltando de perto do herói, ele só reaparece depois de se afastar.
- **Trajeto bloqueado** (a câmera trocou de lado e há um prédio no meio): o drone sobe e, se ainda estiver preso depois de 1 s, corta direto para o lugar certo.
- **Golpe em grupo:** o `attack_hit` sai uma vez por alvo, mas a rajada é uma só (janela de 150 ms, 1 ou 2 drones). Só drone à vista fotografa.
- O drone não usa `combat_signal`: na Silhueta esse canal é do aviso de golpe e do piscar de dano. Só o corpo projeta sombra.

## Verificado
- `tests/drone_test.gd`: 27 verificações. Cobrem posição ao fundo, fora dos sólidos, leve sem flash, forte com flash em até 0,1 s com o tempo parado, três acertos no mesmo quadro dando uma rajada só, e parede logo atrás da luta (nenhum drone à vista colado no herói, do lado da câmera ou atravessando a parede; todos voltam quando ela sai). Passou 5 vezes seguidas.
- Capturas: praça, flash em sequência de quadros e com teleobjetiva da posição da câmera do jogo, modo 2D com flash e Silhueta (drone cor de papel).

## Revisão cruzada
O Codex estava no limite de uso, e o Gemini sem cota (Hydrogen) ou fora do ar (Flash, 503). A revisão foi de um subagente Claude (`godot-code-reviewer`), e o orquestrador conferiu cada achado no código.
- **Aceitos e corrigidos:**
  - drone preso atrás de prédio;
  - drones colados no herói com parede atrás;
  - alcance curto da luz do flash;
  - rajada multiplicada em golpe de vários alvos;
  - flash disparado por drone escondido;
  - LED usando `combat_signal`;
  - interpolação de física no quad do flash;
  - sombras demais;
  - testes sem parede e sem rajada.
- **Descartado:** pausar no meio do flash. O flash anda em tempo real, e a pausa já compensa o relógio.
