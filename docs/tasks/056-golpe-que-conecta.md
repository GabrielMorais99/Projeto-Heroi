# 056 — Golpe que conecta

**Complexidade:** alta (sistema de combate e frame data). É a segunda das três tarefas de sensação pedidas pelo Gabriel em 06/12: locomoção (054 e 055, prontas), **golpe que conecta** (esta) e reação dos inimigos (057), depois poderes. Esta tarefa cuida do golpe chegar no inimigo e do **instante do contato**. O que o inimigo faz depois da pancada (recuo com atrito, tombo, morte com peso, giro suave, desvio que faz errar) é a 057.

## Objetivo
Diagnóstico de 06/12 (captura quadro a quadro, `Pesquisa/Diagnostico de sensacao - movimento, poderes e inimigos (2026-12-06).md` no Cérebro):
- **Chute no vazio:** o golpe não procura o alvo. O `light_1` avança 0,35 m na preparação (`lunge_speed` 3 × 7 quadros) e alcança 1,86 m, mas o capanga rodeia a 2,4 m (`preferred_distance`). Na captura, depois do pesado, o herói chutou o ar três vezes.
- **Giro de uma vez:** `_on_attack_started` vira o corpo para o direcional num quadro (`_face(direction, 0.0)`). Sem direcional ele chuta para onde estiver olhando, mesmo com um inimigo do lado.
- **Embalo some:** durante o golpe a velocidade é `direction * move_speed * move_multiplier + facing * lunge`. Correndo a 8 m/s, ele para no quadro em que o chute começa.
- **A dor não aparece:** no acerto, o `EnemyLook` troca para `Hit_Chest`/`Hit_Head` com mistura de 0,2 s **adiada** (`call_deferred`), e o congelamento de impacto (`TimeControl.hitstop`, `Engine.time_scale = 0` por 4 a 9 quadros) segura tudo. Durante o congelamento o capanga está na pose de antes da pancada, só piscando branco. Os clipes também são fracos (medido na cabeça): `Hit_Chest` dura 0,33 s e move 16 cm; `Hit_Head` dura 0,43 s e move 5,6 cm.
- **Tremor sem direção:** `CameraRig.shake` é ruído aleatório (0,04 m nos leves). Não diz de onde veio o golpe.

Queremos: o chute **acha o alvo e chega nele**, o corpo **vira rápido mas não num quadro**, o **embalo da corrida entra no golpe**, e no **quadro do contato** o inimigo **já está dobrado pela pancada**, tremendo durante o congelamento, com a câmera dando um tranco **na direção do golpe**.

## Decisões de design
- **Herói apelão, anime de ação:** o ímã é generoso (alcance de 4 m) e o herói pode deslizar até o alvo na preparação. É o "fluxo livre" de anime: cada chute emenda no próximo inimigo.
- **Desvio do inimigo continua valendo:** o passo do ímã é calculado **no início do golpe**. Se o inimigo recuar depois (o `evade` do capanga), o herói não persegue e erra. Só o giro do corpo acompanha o alvo durante a preparação.
- **Frame data não muda:** preparação, ativo e recuperação ficam como estão nos `.tres`. O ímã só muda a velocidade da preparação.
- **Mãos no bolso:** o herói luta só com as pernas (GDD). Nada desta tarefa mexe nos braços.

## Contexto (o que já existe)
- `scripts/combat/attack_runner.gd`:
  - `AttackRunner` serve herói e inimigos. `attack_started(attack)` sai em `start_attack`; o hitbox nasce no fim da preparação, filho do `facing_node`, em `_visual_vector(hitbox_offset)`;
  - `_on_attack_hit` chama `TimeControl.hitstop(hitstop_frames / 60)` e `CameraRig.shake(screen_shake, 0.15)`;
  - `get_lunge_speed()` devolve `lunge_speed` só na preparação.
- `scripts/player/player_controller.gd`:
  - `_move_horizontal`: o ramo `if _attacks.is_attacking()` monta a velocidade do golpe e retorna, sem girar o corpo;
  - `_on_attack_started`: vira para o direcional na hora e dá o "soco" de escala no `_body`;
  - `aimed_enemy()` e `face_target()` já procuram e encaram inimigos (usados pelos poderes). Podem servir de modelo; **não mude o comportamento deles**;
  - `hero_combos.gd` (combo pronto) chama `start_attack` depois de `blink_behind` + `face_target`. O ímã vale para ele também e precisa continuar acertando (`ready_combo_test`).
- Inimigos: grupo `enemies` (`EnemyGrunt` e filhas: intruso, chefe). Cápsula do capanga com raio 0,36. `PERSONAL_SPACE` = 1,0 m: mais perto que isso o capanga é empurrado para fora. `EnemyGrunt.calm` (estático) desliga a IA, útil nos testes.
- `PlaneLock` do inimigo: `is_with_hero()` (mesma camada), `is_exiled()`. No 2D, o deslocamento fica no `Dimension.plane_axis` (`_constrain_velocity`).
- `scripts/enemies/enemy_look.gd`: o visual do inimigo. Avança o `AnimationPlayer` à mão (`_anim.advance(delta)` em `_process`) e **retorna cedo com `delta <= 0`**, isto é, durante o congelamento. No plano 2D ele anima em degraus (`stepped_fps`).
- Os quatro visuais (`scenes/enemies/looks/*.tscn`) são `VillainLookModel` com o esqueleto humanoide padrão do Godot (`Hips`, `Spine`, `Chest`, `UpperChest`, `Neck`, `Head`). O `VillainLookModel` já põe um `SkeletonModifier3D` (`HeroBoneOffset`) para as mãos: o mesmo mecanismo serve aqui.
- `scripts/player/camera_rig.gd`: `shake(strength, duration)` desloca `h_offset`/`v_offset` do `Camera3D` em tempo real (`Time.get_ticks_usec`), então já anda durante o congelamento.
- Física a 120 Hz. O congelamento zera o `delta` de `_process` e `_physics_process`.

## O que fazer

### 1. Ímã do golpe (`attack_data.gd`, `player_controller.gd`, `movement_stats.gd`, `.tres`)
- **Dados novos no `AttackData`** (grupo "Ímã"):
  - `magnet_range: float = 4.0`: distância horizontal (centro a centro) até onde o golpe procura alvo; 0 desliga;
  - `magnet_max_speed: float = 18.0`: teto da velocidade de aproximação na preparação.
  - Nos golpes aéreos (`air_light_1`, `air_light_2`, `air_heavy`), `magnet_range = 3.0`.
- **Dados novos no `MovementStats`** (grupo "Golpe"):
  - `attack_aim_cone = 60.0` (graus, meio ângulo, com direcional);
  - `attack_aim_cone_idle = 80.0` (sem direcional, em volta da frente);
  - `attack_aim_behind_range = 2.0` (sem direcional e sem ninguém no cone: o mais perto até essa distância, em qualquer direção);
  - `attack_aim_height = 1.6` (diferença de altura máxima até o alvo);
  - `attack_min_gap = 1.1` (folga mínima até o centro do alvo; acima do `PERSONAL_SPACE`);
  - `attack_turn_time = 0.07` (s);
  - `attack_brake = 40.0` (m/s²).
- **Escolha do alvo**, no início de cada golpe do herói (sinal `attack_started`, inclusive no meio de uma sequência e no combo pronto):
  - candidatos: grupo `enemies`, vivos, visíveis, `is_with_hero()`, não exilados, a até `magnet_range` na horizontal e `attack_aim_height` na vertical;
  - referência: o direcional se houver, senão a frente do corpo. Fora do cone da referência não conta;
  - nota: distância × (1 + ângulo / cone). Menor nota ganha;
  - sem direcional e ninguém no cone: o mais perto a até `attack_aim_behind_range`, em qualquer direção;
  - no 2D: só no eixo do plano, do lado da referência;
  - **sem ímã** no Modo Desenho (`paper_mode`) e na parede (`wall_mode`), e com `magnet_range <= 0`.
- **Passo do ímã**, calculado uma vez no início:
  - `folga = max(hitbox_offset.z, attack_min_gap) + max(0, raio_do_alvo − 0,36)` (raio pela cápsula do `CollisionShape3D`, como `blink_destination` faz);
  - `passo = clamp(distância − folga, 0, magnet_max_speed × tempo_de_preparação)`, na direção horizontal do alvo (projetada no eixo no 2D);
  - na preparação, a velocidade horizontal é `passo / tempo_de_preparação` nessa direção, no lugar do `lunge_speed`. Com o alvo já mais perto que a folga, o passo é 0 (ele não recua);
  - golpe sem preparação (0 quadros): sem passo, só o giro;
  - **o passo não acompanha o alvo**: se ele se mexer depois, o herói vai até onde o alvo estava.
- **Giro:** com alvo, o corpo vira para ele durante a preparação, acompanhando a posição atual dele, a uma taxa que termina o giro em `min(attack_turn_time, 60% da preparação)`, contado do ângulo que havia no início. Sem alvo e com direcional, o mesmo giro rápido para o direcional (hoje é instantâneo). No 2D e no Modo Desenho de chão o giro continua instantâneo, como o `_face` já faz.
- **Embalo:** sem alvo, a velocidade horizontal do herói quando o golpe começa não some. Ela cai com `attack_brake` até zero ao longo do golpe; na preparação, a velocidade para a frente é pelo menos o `lunge_speed` (o maior dos dois, sem somar). Com alvo, o passo do ímã manda na preparação e o embalo é descartado. O `move_multiplier` com direcional continua valendo como hoje.
- O hitbox continua nascendo no fim da preparação, filho do `facing_node`. Por isso o giro tem de terminar antes.

### 2. Contato: o inimigo dobra na pancada (novo `scripts/enemies/enemy_flinch.gd`, `enemy_look.gd`)
- **`EnemyFlinch`** (`class_name`, `extends SkeletonModifier3D`): dobra a coluna para longe do golpe com uma mola.
  - ossos e pesos (exports): `Hips` 0,1, `Spine` 0,25, `Chest` 0,25, `UpperChest` 0,2, `Neck` 0,1, `Head` 0,1. Osso que não existir é ignorado;
  - `impulse(direction_world: Vector3, strength: float)`: soma ao ângulo atual `lerp(light_angle, heavy_angle, strength)` (exports 14° e 28°), até `max_angle` (38°). O eixo é horizontal: `Vector3.UP.cross(direção)`, guardado no mundo e convertido para o esqueleto a cada quadro, para o corpo dobrar a favor do golpe mesmo se o inimigo girar. Direção sem parte horizontal (lançador puro): usa a frente do atacante;
  - o ângulo **aparece no mesmo quadro do impulso**, sem esperar o tempo andar, para a dobra estar lá durante o congelamento;
  - volta com mola amortecida: `frequency` 16 rad/s, `damping` 0,45 (um leve rebote), integrada com o `delta` com escala de tempo, então ela **fica parada no congelamento** e volta depois. Some em cerca de 0,4 s;
  - cada impulso alterna um pequeno giro de tronco de ±6° (`twist_angle`), para pancadas seguidas não ficarem iguais;
  - zera de vez abaixo de 0,05° e não mexe na pose quando está zerado.
- **`EnemyLook`:**
  - cria o `EnemyFlinch` no `Skeleton3D` do modelo ao montar o visual, depois do que o `VillainLookModel` já põe;
  - no `hit_received`: impulso na direção do `hit.knockback_world` com força `clamp(hitstop_frames / 9, 0.3, 1.0)` (0,5 sem `attack`). Leve dá cerca de 0,44 e pesado 1,0. O impulso é **na hora**, não adiado. A troca de animação continua esperando o estado do inimigo (`_react_to_hit` adiado);
  - mistura da reação: `hit_blend` 0,05 s (export no `EnemyLookModel`), no lugar dos 0,2 s;
  - **tremor durante o congelamento:** por `hitstop_frames / 60` s em **tempo real**, o visual treme na direção do golpe, `0,02 + 0,05 × força` m, a 30 Hz, caindo até zero. Rode isso **antes** do retorno de `delta <= 0` em `_process`. Use um deslocamento somado a uma base guardada, num nó cuja posição ninguém mais controla, e devolva a base exata ao fim;
  - congelado pelo Parar o Tempo (`_edit.frozen`): sem impulso e sem tremor (o golpe fica guardado, como hoje).
- **Sem mexer em `enemy_grunt.gd`** (recuo, estados e morte são da 057).

### 3. Câmera: tranco na direção do golpe (`camera_rig.gd`, `attack_runner.gd`)
- `shake(strength, duration, direction := Vector3.ZERO)`:
  - sem direção, como hoje;
  - com direção: a direção é projetada na tela (base da câmera) e o deslocamento é `dir_tela × strength × (1 − t / duração) × cos(2π × 16 × t)`. No primeiro quadro o tranco está todo para o lado do golpe.
- `AttackRunner._on_attack_hit` passa a direção: `facing_node.global_basis * _visual_vector(attack.knockback)` na horizontal, ou a frente do `facing_node` se o recuo for só para cima. Vale para os golpes dos inimigos no herói também.
- Os valores de `screen_shake` dos `.tres` ficam como estão.

### 4. Textos
- `docs/GDD.md` §4.5, depois da linha dos chutes: "O chute procura o inimigo mais perto na direção do direcional (ou da frente) a até 4 m e o herói desliza até ele na preparação; o embalo da corrida entra no golpe. No acerto, o inimigo dobra na hora e treme no congelamento, e a câmera dá um tranco na direção do golpe."

## Arquivos permitidos
- `scripts/combat/attack_data.gd` (campos do ímã) e `data/combat/air_light_1.tres`, `air_light_2.tres`, `air_heavy.tres` (só `magnet_range`).
- `scripts/combat/attack_runner.gd`, **só** a direção do tremor em `_on_attack_hit`.
- `scripts/player/player_controller.gd`, **só** o ramo de golpe de `_move_horizontal`, `_on_attack_started` e funções novas de alvo do golpe.
- `scripts/player/movement_stats.gd` e `data/player/default_movement_stats.tres`.
- `scripts/player/camera_rig.gd`, **só** o `shake`.
- `scripts/enemies/enemy_flinch.gd` (novo), `scripts/enemies/enemy_look.gd` e `scripts/enemies/enemy_look_model.gd`.
- `tests/hit_connect_test.gd` (novo) e `tests/run_all.sh` (acrescentar `hit_connect_test` no fim da lista).
- Testes existentes **só** para ajustar uma medida que o ímã muda de propósito. Cada ajuste vai explicado em "Decisões do implementador".
- `docs/GDD.md` e esta tarefa (seção "Decisões do implementador").

**Atenção:**
- Não editar `enemy_grunt.gd`, `hero_visual.gd`, `.godot/`, `.import`, shaders existentes, cenas `.tscn` nem `project.godot`. Sem autoload novo.
- GDScript tipado. Números no Inspetor ou no Resource, não fixos no meio do código.
- Os poderes, o Modo Desenho, a Presciência e o combo pronto ficam como estão.

## Critérios de pronto
1. Capanga parado a 2,6 m à frente: o leve conecta; no primeiro quadro ativo, a distância até ele é a folga (1,1 m) ± 0,15 m.
2. Capanga a 45° à direita, sem direcional: o herói vira e acerta. No primeiro quadro ativo o ângulo até o alvo é < 8°; um passo de física depois do início ele girou menos de 50% do ângulo (não é num quadro).
3. Dois capangas, um à esquerda e um à direita: o direcional escolhe o lado.
4. Capanga a 5 m: sem ímã, o herói avança só o `lunge_speed` (0,35 m ± 0,05 no `light_1`).
5. Sem direcional: capanga atrás a 1,5 m é acertado; capanga atrás a 3 m não (o herói não vira).
6. Alvo que se afasta 1,5 m logo depois do início: o herói não persegue (deslocamento ≤ passo inicial + 0,05 m).
7. Correndo a 8 m/s sem alvo: o golpe desliza de 0,6 a 1,0 m e a velocidade horizontal chega a zero antes do fim do golpe.
8. 2D: alvo no eixo a 2,5 m: conecta, e o herói não sai do eixo (< 0,001 m).
9. Sequência leve, leve, leve num capanga parado a 2,4 m (a distância em que ele rodeia): os três acertam. O pesado depois do terceiro leve depende do atrito no recuo e fica para a 057.
10. Contato: com o tempo congelado (`Engine.time_scale == 0`) logo depois do leve, o tronco do capanga está dobrado ≥ 8° para longe do herói (medido pela cabeça ou `UpperChest` em relação aos quadris, contra a pose de antes) e o visual treme (deslocamento ≠ 0). No pesado, ≥ 18°. 0,6 s depois, a dobra está < 2° e o deslocamento do tremor é exatamente zero.
11. Câmera: no primeiro quadro do congelamento, o deslocamento do `Camera3D` aponta para o lado do golpe na tela (cosseno > 0,8).
12. A suíte inteira (`sh tests/run_all.sh`) continua passando.

## Como testar
- `tests/hit_connect_test.gd` (SceneTree, como `tests/locomotion_test.gd`): `main.tscn` com o `EnemySpawner` e os inimigos tirados; instancie `scenes/enemies/enemy_grunt.tscn` onde precisar, com `EnemyGrunt.calm = true` e vida alta para não morrerem.
- Golpes são lidos por evento: `Input.parse_input_event(InputEventAction)`, como o `combo_test`. O direcional é por consulta: `Input.action_press`.
- Para medir no congelamento, espere quadros de processo (`process_frame`), não de física (o `delta` é zero).
- O Godot **não roda no sandbox do Codex**: o orquestrador roda a importação, os testes e as capturas e devolve as falhas.

## Decisões do implementador
- Cada chute guarda a velocidade do passo calculada no início. Durante a preparação, o giro usa o ângulo restante e o tempo que falta para completar a virada. Assim acompanha inclusive um alvo que começou alinhado e andou para o lado.
- No golpe sem alvo, a freada preserva a componente lateral do embalo. O avanço da preparação completa só o que falta para atingir o `lunge_speed` na direção da frente.
- O modificador da coluna vem depois dos ajustes de mãos e quadris. A mola usa a solução analítica amortecida com tempo de jogo. O tremor usa o relógio real e desloca o nó `Look` a partir de sua posição local de repouso.
- O teste mede a rotação final da cabeça relativa aos quadris, comparando a pose após `HipsFit` com a pose em `skeleton_updated` no mesmo quadro.
- Os testes existentes conservaram suas medidas. A importação, a suíte e a avaliação da sensação no Godot ficam para a validação local do Gabriel.
- O critério 9 e o teste exigem os três leves em ordem. O pesado após o terceiro leve volta na 057, com o atrito no recuo.
- Durante o combo pronto, a mira usa a frente definida pelo combo mesmo com o direcional pressionado.
- Entrar no Modo Desenho ou na parede descarta o alvo e o passo do ímã pelo restante do golpe.
- A escolha do alvo consulta `_can_receive_hit()`, inclusive durante a troca de fase da Montadora.
- O alcance considera a folga da cápsula, o passo máximo da preparação e meia profundidade da hitbox. O teste mede o avanço normal do leve a 4,0 m.
- O arco lê a orientação do Visual e recebe a inclinação do golpe quando aparece.
- Parar o Tempo, a travada e a cola na parede suspendem a integração da mola e mantêm a dobra. O teste mede a pose após 0,3 s de Pausa.
- O tranco da câmera usa a direção horizontal até o alvo. Se os centros coincidem na horizontal, usa o recuo horizontal e, em seguida, a frente do atacante.
- O teste guarda a primeira pose congelada e lê a câmera após o processamento do primeiro quadro de contato.

## Revisão
- **Validação no Godot (orquestrador):**
  - antes das correções: os 32 testes antigos passaram (842 OK). No `hit_connect_test` só falhou o pesado depois do terceiro leve. O recuo de 7 m/s, sem atrito, leva o capanga a mais de 4 m. Foi para a 057, e o critério 9 passou a pedir três leves;
  - depois: `hit_connect_test` com 26 OK.
- **Codex (`gpt-6.2-astra`, high, só leitura):** 7 achados, todos conferidos no código e aceitos:
  - ímã ativo depois de entrar no Modo Desenho no meio do golpe (o toque no estalo não cancela o golpe);
  - arco do chute com a orientação de antes do giro do ímã (`hero_fx.gd`);
  - mola da dobra andando no Parar o Tempo;
  - tranco da câmera ao contrário no projétil do Recorte que sai pelas costas da chefe;
  - chefe invulnerável na troca de fase puxando a mira;
  - alvo fora do alcance real: o `light_1` sai a 18 m/s por 7 quadros e chega a 3,96 m, menos que os 4 m do ímã;
  - dois critérios do teste que passavam lendo o quadro errado.
- **Orquestrador:** no combo pronto, segurar uma direção podia trocar o alvo. Aceito.
- **Gemini:** não respondeu. O `gemini-4-hydrogen` deu 503 (alta demanda) e o `gemini-3.8-flash` estourou a cota gratuita por minuto.
