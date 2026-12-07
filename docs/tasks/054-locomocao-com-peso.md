# 054 — Locomoção com peso

**Complexidade:** alta. É a primeira das três tarefas de sensação pedidas pelo Gabriel em 06/12. A ordem é locomoção (esta), depois golpe que conecta com reação dos inimigos, depois poderes com causa e consequência. As cinemáticas da Fase 4 esperam.

## Objetivo
Hoje o herói se move como um robô. Medido no jogo:
- **velocidade sem curva:** de parado a 8 m/s em linha reta em 0,2 s, parada em 0,15 s; no teclado ele **sempre corre** (`get_vector` dá 1);
- **reversão pela origem:** a velocidade é um `move_toward` vetorial, que passa por zero. O corpo vira em 0,24 s e a velocidade em 0,44 s, então ele corre de costas com a passada para a frente;
- **animação atrasada:** a mistura segue a velocidade com atraso (fator 9). A escala só passa de 1 acima de 7 m/s, e as referências de passada estão erradas, então o pé patina;
- **passadas fora de fase:** `loco.sync = true` está obsoleto e equivale a independente, então caminhada, trote e corrida se misturam fora de fase;
- **paletó e cabelo parados:** as molas do VRM estão com gravidade 0;
- **sem peso:** não há inclinação em curva, arranque ou freada, e a aterrissagem quase não aparece.

Queremos um herói que **anda de mãos no bolso, sem pressa**, e **corre segurando uma tecla**, com aceleração, curva, pivô, freada e aterrissagem com peso, a passada casando com o chão e roupa e cabelo reagindo.

## Decisões de design (do Gabriel)
- **Andar por padrão, de mãos no bolso.** A velocidade de caminhada é 1,4 m/s com direcional cheio. No controle, o analógico dosa de 0 a 1,4.
- **Correr segurando Shift** (a ação `dash` que já existe; **não criar ação nova**, o `project.godot` não pode ser editado):
  - apertar Shift continua dando o dash de hoje (0,18 s a 24 m/s, "some e reaparece");
  - se Shift continuar apertado quando o dash acabar, ele **sai do dash correndo** a 8 m/s na direção do dash e segue correndo enquanto Shift e o direcional estiverem apertados;
  - soltar Shift volta para caminhada, desacelerando;
  - no controle, segurar o botão de dash faz o mesmo.
- O herói continua apelão: a corrida chega a 8 m/s como hoje.
- Postura do GDD: "luta só com as pernas, de mãos nos bolsos, ereto e despreocupado". As mãos ficam no bolso parado e andando, e saem na corrida e no ar, como hoje.

## Contexto (o que já existe)
- `scripts/player/player_controller.gd`:
  - `_move_horizontal(direction, grounded, delta)` faz `move_toward` vetorial;
  - `_face(direction, delta)` gira `_facing` (o nó `Visual`) com `lerp_angle` e `stats.turn_speed`. É instantâneo no 2D e no Modo Desenho de chão;
  - `get_move_direction()` usa `Input.get_vector` em relação à câmera; no 2D projeta no `Dimension.plane_axis`;
  - o dash fica em `_physics_process` (procure `dash_pressed`, `_dash_left`, `_dash_direction`);
  - durante golpes, `_move_horizontal` usa o multiplicador e o avanço do golpe. **Não mexer nisso nesta tarefa:** vai para a tarefa de golpes.
- `scripts/player/movement_stats.gd` (Resource) e `data/player/default_movement_stats.tres` (sobrescreve: aceleração 36, freio 44, giro 12, `move_speed` 8).
- `scripts/player/hero_visual.gd`:
  - `_build_tree` monta um `BlendSpace1D` com idle (`m/stand_idle`, Mixamo, ciclo de 6 s) em 0, `p/Walk_Formal` em `walk_reference_speed` (1,5), `p/Jog_Fwd` em `jog_reference_speed` (3,6) e `p/Sprint` em `sprint_reference_speed` (7,0);
  - em `_process`: `_loco_speed = lerpf(_loco_speed, speed, 1 - exp(-9 * delta))` e `loco_scale = clamp(speed / 7, 1.0, 1.8)`;
  - as mãos no bolso são `_pockets` (`HeroHandPose` com `POCKET_ARM`, peso `pocket_weight` 0,8), ligadas quando `calm`;
  - pouso em `_on_landed` (`p/Jump_Land` a partir de 0,25 s, 0,22 s, escala 1,6).
- `scripts/player/hero_root_lock.gd`: sobe o quadril para o pé não afundar. Só vale com o herói de pé no chão.
- Molas do VRM: nó de `VRMSecondary` dentro do modelo (`addons/vrm/vrm_secondary.gd`), com recursos `VRMSpringBone` (`addons/vrm/vrm_spring_bone.gd`): `stiffness_force`, `gravity_power`, `drag_force` (por junta) e `*_scale`. São 18 cadeias na aba do paletó e 7 no cabelo; todas com gravidade 0, e as do paletó também com resistência 0.
- **Passada natural medida pelo orquestrador** (velocidade do pé apoiado no clipe "no lugar", pelos ossos dos dedos, já na escala 1,1 do modelo):

  | Clipe | Velocidade natural | Duração do ciclo |
  |---|---|---|
  | `p/Walk_Formal` | 1,07 m/s | 1,33 s |
  | `p/Jog_Fwd` | 5,9 m/s | 0,93 s |
  | `p/Sprint` | 8,3 m/s | 0,67 s |

  Ou seja, as referências atuais (1,5 / 3,6 / 7,0) estão erradas, sobretudo a do trote.

## O que fazer

### 1. Deslocamento (`player_controller.gd`, `movement_stats.gd`, `.tres`)
- **Novos dados em `MovementStats`** (com padrão no script e valores no `.tres`):
  - `walk_speed` 1,4;
  - `move_speed` passa a ser a velocidade de corrida, 8;
  - acelerações separadas da faixa de caminhada e da de corrida: parado → 1,4 em cerca de 0,12 s; 1,4 → 8 em cerca de 0,45 s, aliviando perto do topo;
  - freios: corrida → parado em cerca de 0,3 s; caminhada → parado em cerca de 0,12 s;
  - `walk_turn_rate` 12 rad/s e `run_turn_rate` 6 rad/s, interpolados pela velocidade;
  - `pivot_angle` 135°, `pivot_min_speed` 5 m/s e `pivot_brake` 50 m/s².
- **Estado de corrida:** `running` liga quando o dash acaba com Shift apertado, e também ao segurar Shift (mais de 0,2 s) com o direcional apertado. Desliga ao soltar Shift ou o direcional. Expor `is_running()` e um sinal se precisar.
- **No chão, a velocidade é módulo + direção, não um vetor que passa por zero:**
  - **alvo:** `move_speed` se correndo, senão `walk_speed × intensidade do direcional`;
  - **parado** (abaixo de cerca de 0,3 m/s): a direção é a do direcional;
  - **giro:** a direção da velocidade gira em direção ao direcional a no máximo `turn_rate(velocidade) × delta`, e o módulo vai ao alvo com a aceleração ou o freio da faixa. Em curva acima de 60°, um freio extra leve (cerca de 10 m/s²) faz a curva "morder" sem passar por zero;
  - **pivô:** com ângulo acima de `pivot_angle` e velocidade acima de `pivot_min_speed`, entra em pivô. Freia a `pivot_brake` na direção antiga até cerca de 1 m/s, com o corpo já virando rápido (cerca de 25 rad/s) para o lado novo, e só então acelera na direção nova. Expor `is_pivoting()`;
  - **sem direcional:** o módulo cai com o freio da faixa e mantém a direção.
- **Ar:** manter o controle aéreo de hoje (o mesmo `move_toward` com `air_acceleration`), com alvo `walk_speed` ou `move_speed` conforme a corrida. Não mexer no pulo.
- **2D** (`Dimension.is_2d()`): mesma lógica de módulo no eixo do plano, com pivô na reversão; o giro do corpo continua instantâneo. **Modo Desenho** (`paper_mode` e `wall_mode`): manter o comportamento atual, sem pivô.
- **Corpo segue a velocidade:** acima de 0,5 m/s, `_face` aponta para a direção da velocidade, não para o direcional; no pivô, para o direcional. Parado com direcional, vira para ele a cerca de 15 rad/s. Golpes, 2D e Modo Desenho de chão mantêm o giro como hoje.
- **Dash:** apertar continua igual. Ao terminar com Shift apertado, a velocidade de saída é `move_speed` na direção do dash, e `running` liga.

### 2. Animação da locomoção (`hero_visual.gd`)
- **Fora da mistura, o idle:** o `m/stand_idle` (6 s) não pode ficar no espaço de mistura sincronizado.
  - Use um `AnimationNodeTransition` (ou equivalente) entre `idle` e `loco`, com cerca de 0,15 s.
  - `loco` é um `BlendSpace1D` só com caminhada, trote e corrida, nos pontos da **velocidade natural** (1,07 / 5,9 / 8,3), com `sync_mode = SYNC_MODE_CYCLIC_MUTABLE` (não usar `sync`).
  - Exporte os três números para o Inspetor.
- **Sem atraso:** `blend_position` recebe a velocidade horizontal real (no máximo um filtro de cerca de 30 ms).
- **Passada que casa com o chão:**
  - abaixo da caminhada natural, a escala é `velocidade / 1,07`, com piso de cerca de 0,45;
  - dentro da faixa, a escala é cerca de 1 (os pontos já são as velocidades naturais);
  - acima de 8,3, a escala é `velocidade / 8,3`;
  - limites de 0,45 a 1,4.
  - Volta para o idle quando a velocidade cai abaixo de cerca de 0,15 m/s.
- **Mãos no bolso:** continuam ligadas andando e parado, e saem na corrida e no ar. A transição dos bolsos é rápida, cerca de 0,15 s, para não ficar meio-termo no arranque da corrida.
- **Pivô:** enquanto `is_pivoting()`, o corpo inclina para trás (ver item 3) e a passada desacelera junto com a velocidade. Sem clipe novo.
- **Aterrissagem:**
  - parado, `p/Jump_Land` a partir de cerca de 0,08 s, com duração de 0,18 a 0,35 s conforme a velocidade de queda e escala de cerca de 1,2;
  - andando ou correndo, sem clipe: o quadril afunda de 6 a 10 cm (conforme a queda) e volta com uma mola em cerca de 0,25 s (item 3).

### 3. Peso no corpo (novo `scripts/player/hero_lean.gd`)
Um `SkeletonModifier3D` próprio, criado pelo `HeroVisual` no esqueleto do herói, **depois** do `RootLock` e **antes** das poses de mão, para ser só visual (as hitboxes seguem o pivô `Visual` e não podem mudar).
- **Inclinação na curva (roll):** proporcional à taxa de giro × velocidade (cerca de `giro × velocidade × 0,02` rad), limitada a ±14° e suavizada (fator cerca de 10). Gire em volta da linha dos pés (quadril e coluna juntos), de modo que o corpo deite para dentro da curva sem tirar os pés do chão.
- **Inclinação no arranque e na freada (pitch):** pela aceleração no sentido do movimento, para a frente até cerca de 6° acelerando e para trás até cerca de −10° freando ou no pivô. Distribua entre `Spine` e `Chest` e suavize (fator cerca de 8).
- **Afundo do pouso:** deslocamento vertical do `Hips` com mola amortecida (item 2).
- **Desligado** (vai a zero suave) no ar, no 2D, no Modo Desenho e durante golpes e gestos (`_action_playing()`, estalo).
- Valores no Inspetor.

### 4. Roupa e cabelo
- Em tempo de execução (sem tocar no asset nem em `.import`), o `HeroVisual` acha os `VRMSpringBone` do modelo e ajusta:
  - **aba do paletó:** gravidade cerca de 0,3, resistência cerca de 0,35, rigidez cerca de 0,5;
  - **cabelo:** gravidade cerca de 0,1, rigidez cerca de 0,55.
- Separe as cadeias pelo `comment` ou pelos nomes das juntas.
- Garanta que a mudança vale de fato (o `VRMSecondary` reinicia quando os arrays mudam?). Confira no código do addon e documente.
- Valores no Inspetor do `HeroVisual`.

### 5. Textos
- `scripts/ui/controls_panel.gd`: Shift vira "dash; segurando, corre".
- `docs/GDD.md`: na seção de controle e movimento, uma linha sobre andar de mãos no bolso e correr segurando Shift.

## Arquivos permitidos
- `scripts/player/player_controller.gd`, **só** a parte de deslocamento, giro, dash e corrida.
- `scripts/player/movement_stats.gd` e `data/player/default_movement_stats.tres`.
- `scripts/player/hero_visual.gd`, **só** a locomoção, os bolsos, o pouso, as molas e a criação do `HeroLean`.
- `scripts/player/hero_lean.gd` (novo).
- `scripts/ui/controls_panel.gd`.
- `tests/locomotion_test.gd` (novo) e `tests/run_all.sh` (acrescentar `locomotion_test` no fim da lista).
- `docs/GDD.md` e esta tarefa (seção "Decisões do implementador").

**Atenção:**
- Edite só os trechos da tarefa em `player_controller.gd` e `hero_visual.gd`. Os golpes, poderes, Modo Desenho e efeitos ficam como estão.
- Não editar `.godot/`, `.import`, shaders existentes nem `project.godot`.
- GDScript tipado. Números no Inspetor ou no Resource, não fixos no meio do código.

## Critérios de pronto
1. Andar: com o direcional cheio, a velocidade estabiliza em 1,4 m/s (±5%) e os bolsos ficam com influência de pelo menos 0,7.
2. Correr: Shift apertado com o direcional chega a 8 m/s (±5%) depois do dash, com bolsos em no máximo 0,1. Ao soltar Shift, volta para 1,4 m/s em até 0,8 s.
3. Curva de 90° correndo: a velocidade não cai abaixo de 70% de 8 m/s e a direção da velocidade chega ao lado novo em até 0,5 s, sem passar por zero.
4. Reversão correndo: entra em pivô; o corpo aponta para o lado novo em até 0,15 s; a velocidade cai abaixo de 1 m/s em até 0,35 s; e 0,9 s depois do comando já passa de 7 m/s no lado novo.
5. Parada correndo: chega a zero entre 0,2 e 0,4 s.
6. **Pé não patina:** na pose final (ler dentro de `skeleton_updated`), andando a 1,4 m/s e correndo a 8 m/s, a velocidade horizontal no mundo do osso de dedo mais baixo, nos quadros em que ele está a até 2,5 cm do chão, fica abaixo de 30% da velocidade do corpo (mediana).
7. O `BlendSpace1D` da locomoção usa `SYNC_MODE_CYCLIC_MUTABLE`, e o idle não está nele.
8. Inclinação: correndo em círculo, o roll passa de 4°; parado, fica abaixo de 0,5°; no 2D e no Modo Desenho, fica em 0.
9. Molas: no jogo, as cadeias do paletó têm gravidade maior que 0.
10. 2D: o herói anda só no eixo do plano, e a reversão funciona.
11. A suíte inteira passa (`sh tests/run_all.sh`), incluindo `cinematic_test` (a abertura anda o herói a 1,5 m/s pela `velocity`) e `feet_test`.

## Como testar
- `tests/locomotion_test.gd` (SceneTree, como os outros), com `main.tscn`, inimigos desligados (veja `tests/feet_test.gd`) e o herói num trecho livre da praça:
  - direcional: `Input.action_press` (o deslocamento lê por consulta);
  - dash: veja como o `PlayerController` lê (`is_action_just_pressed` funciona com `Input.action_press`);
  - golpes e poderes: lidos por evento, precisariam de `Input.parse_input_event`, mas não entram aqui.
- O Godot **não roda no sandbox do Codex**: o orquestrador roda a importação, os testes e as capturas.

## Decisões do implementador
- **Deslocamento (feito pelo Codex, revisado):** confere com o briefing. Com o `.tres`: parado → 1,4 em 0,12 s; 1,4 → 8 em cerca de 0,43 s (22 → 10 m/s² perto do topo); corrida → parado em 0,30 s (34 m/s² até 1,4, depois 12); caminhada → parado em 0,12 s. Corrigido só o texto: a linha do GDD tinha os acentos quebrados ("her?i") e os campos novos ganharam comentário para o Inspetor. Sem mudança no desenho.
- **Mistura:** `ground` é um `AnimationNodeTransition` (`idle` / `loco`, 0,15 s) entre o idle e o `BlendSpace1D`; o `BlendSpace1D` tem só caminhada, trote e corrida em 1,07 / 5,9 / 8,3, com `SYNC_MODE_CYCLIC_MUTABLE`. Volta ao idle abaixo de 0,15 m/s e volta a andar acima de 0,225 m/s (folga para não piscar). A velocidade da mistura tem um filtro de 30 ms. O giro corretivo das mãos (`HandTwist`) segue a troca idle/andando.
- **Escala da passada (desvio medido do "≈ 1 dentro da faixa"):** medindo o pé apoiado com escala 1, a mistura caminhada-trote não alonga a passada até o trote dominar: velocidade natural de 1,04 m/s na posição 1,4, de 1,05 em 1,7 e de 1,10 em 2,0. O apoio da caminhada dura 60% do ciclo e o do trote 20%, então o pé apoiado é o da caminhada. Já trote e corrida casam pela média dos pesos. Com escala 1, o pé patinava 26% a 1,4 m/s. Por isso a velocidade natural entre dois pontos é `lerp(a, b, peso^potência)`, com `stride_blend_power` = [2, 1] (caminhada-trote, trote-corrida), e a escala é velocidade / natural, de 0,45 a 1,4. O pé escorrega 3% a 0,6 m/s, 6% a 1,07, 7% a 1,4, 9% a 1,5 (abertura), 3% a 7 e 7% a 8. **Efeito colateral:** a 1,4 m/s o clipe de caminhada roda a 1,28× (ciclo de 1,04 s em vez de 1,33). É a cadência de uma caminhada normal, não lenta. Entre 2,5 e 5 m/s ainda escorrega de 15% a 40%, mas o herói só passa por essa faixa na aceleração (0,4 s) e na freada.
- **Bolsos:** ligados com o herói calmo, isto é, sem correr e abaixo de `walk_max_speed` (3 m/s), e no chão. Entram ou saem em 0,15 s.
- **Pouso:** parado (abaixo de 0,5 m/s), `p/Jump_Land` começa em 0,08 s, dura de 0,18 a 0,35 s (para quedas de 4 a 14 m/s), com ritmo 1,2, e depois se desfaz no idle. Antes, parado, o clipe ia até o fim, cerca de 0,7 s a mais. Andando ou correndo, o quadril afunda de 6 a 10 cm.
- **HeroLean:**
  - **Curva (roll):** giro da direção da velocidade × velocidade × 0,02, medido nos passos da física. Não contam os giros acima de 14 rad/s (saída do pivô, arranque parado) nem os feitos abaixo de 0,5 m/s, e o dash e a saída dele não contam como aceleração. Gira o `Hips` (com coluna e pernas) em volta de uma linha no chão sob o quadril, na direção da frente. Se um pé passar a afundar, o quadril sobe o que faltar.
  - **Arranque e freada (pitch):** 0,4° por m/s² de aceleração no sentido da velocidade, de +6° a −10°, metade na `Spine` e metade no `Chest`.
  - **Pivô (desvio consciente):** −10° contra a velocidade antiga. Como o corpo já vira para o lado novo a 25 rad/s, a inclinação é um vetor no mundo convertido para o corpo. Ele inclina para trás enquanto ainda olha o lado antigo e de lado no meio do giro. Fazer "para trás no corpo" com o corpo já virado o deitaria a favor do escorregão.
  - **Afundo:** mola crítica (18 rad/s; pico em 0,06 s, volta em cerca de 0,25 s) com IK analítico de duas juntas nas pernas, para os pés ficarem onde a animação os pôs. Sem o IK, o pé entraria no chão os mesmos 6 a 10 cm.
  - **Desligado:** os alvos vão a zero suavemente e zeram de vez abaixo de 0,0002 rad; o afundo que sobrou sai a 0,5 m/s.
  - **Pose:** conferida na pose final. Em círculo para a esquerda a cabeça vai 28 cm para a esquerda (contra −1 cm sem o HeroLean), e freando ela recua 2,6 cm.
- **Molas:**
  - **Como o addon lê:** `SpringBoneRuntimeState.update` lê `gravity_power`, `stiffness_force`, `drag_force` e as escalas direto do recurso a cada quadro. O `VRMSecondary` só reinicia (`_ready`) quando mudam as juntas, o centro, os colisores ou a lista `spring_bones`.
  - **Valores originais:** `gravity_power` vazio (vale 1) com `gravity_scale` 0; no paletó, resistência 0 × escala 0,5.
  - **O que foi feito:** o `HeroVisual` troca as cadeias por cópias ajustadas antes de o modelo entrar na árvore, com o valor em todas as juntas e escala 1. Assim o `VRMSecondary` já monta a simulação com elas, sem forçar reinício nem mexer no recurso importado.
  - **Separação:** pelos nomes das juntas (`CoatSkirt` / `HairJoint`), porque o `comment` do paletó é "TopsUpperArm". O cabelo mantém a resistência (0,4 efetiva).
  - **No jogo:** o teste lê a simulação em uso: 18 cadeias do paletó com gravidade 0,3 e resistência 0,35, e 7 do cabelo com gravidade 0,1.
- **Pontos para o Gabriel olhar:**
  - **Curva andando:** com o ganho do briefing, uma curva de 90° andando (12 rad/s × 1,4 m/s) pede 19°, limitado a 14°; com a suavização, o pico fica perto de 10°. `roll_gain` está no Inspetor do HeroLean.
  - **Centro das molas:** é o osso `Root_`, então a simulação não sente o herói andando no mundo, só o movimento dos ossos (inclusive a inclinação). Ficou fora desta tarefa.
- **Pouso e RootLock (comportamento anterior):** nos primeiros cerca de 0,1 s de um pouso andando, o RootLock ainda sobe o quadril aos poucos e o pé fica até 13 cm abaixo do chão, com ou sem afundo. O teste só confere os pés no afundo depois do `settle_time` do RootLock.
- **Teste:** `tests/locomotion_test.gd` roda num piso de teste a 300 m de altura, longe das caixas e paredes da cidade, com a câmera para −z. A passada é medida na pose final: velocidade do dedo no mundo = velocidade do corpo + velocidade do dedo em relação ao corpo, nos quadros em que ele está a até 2,5 cm do chão.

## Revisão
Revisor: subagente Claude independente (Codex e Gemini sem cota em 06–07/12). O orquestrador conferiu cada achado no código.

**Aceitos e corrigidos:**
- **Empurrão de golpe:** depois do golpe recebido, o herói virava de costas para o inimigo, seguindo a velocidade do empurrão. Agora o corpo só segue a velocidade com o direcional apertado (`player_controller.gd`, `_move_horizontal`).
- **Embalo no ar:** com o direcional, o freio ia à `air_acceleration` (32 m/s²) até a caminhada, e o dash no ar perdia o embalo em 0,2 s. Agora o embalo cai em `air_deceleration` (`_air_motion`).
- **Pulinho andando sem afundo:** o pulo ainda se desfazia no pouso e desligava o HeroLean. Agora só bloqueiam a ação que segura o controle e a que termina parada (`hero_visual.gd`, `busy`).
- **Pouso andando no 2D e no Modo Desenho:** ia para o afundo, que lá fica desligado, e não tinha retorno visual nenhum. Agora usa o clipe.
- **Chão piscando:** queda abaixo de 2 m/s não conta como pouso (`land_min_speed`).
- **Pivô:** dá para desfazer voltando o direcional a menos de 90° da velocidade antiga (`pivot_cancel_angle`). O golpe recebido também tira o pivô.
- **Curva:** o quadril sobe ou desce para o pé mais baixo ficar onde estava, e o pé de apoio de fora não sai mais do chão.
- **HeroLean:** os ossos são procurados uma vez, inclusive quando faltam.
- **Teste:** 5 verificações novas (pulinho, corrida com o dash em espera, empurrão, dash no ar, pivô desfeito). Agora são 41.

**Descartado:**
- "O botão 1 do controle é dash e chute leve": não confere. O dash é o botão 1 e o chute leve é o 2 (`project.godot`).

**Para depois:**
- **Pouso e RootLock:** nos primeiros cerca de 0,1 s do pouso andando, o pé ainda afunda até 13 cm. Vem da tarefa dos pés, não desta.
- **Rastro do dash:** perde a subida do quadril (`_spawn_ghost`).
- **Velocidade no ar:** pulando andando, ela fica em 1,4 m/s, como pede o desenho. Vale o Gabriel sentir.

