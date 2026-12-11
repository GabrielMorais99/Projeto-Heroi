# 057 — Reação dos inimigos

**Complexidade:** alta (combate e estados do inimigo). É a terceira tarefa de sensação do Gabriel (06/12). Antes vieram a locomoção (054 e 055) e o golpe que conecta (056). Depois vêm o desvio que faz errar e o corpo arremessado (058), e então os poderes. A 056 já faz o inimigo dobrar no contato (`EnemyFlinch`, impulso na hora, tremor no congelamento). Esta tarefa cuida do que ele faz **depois** da pancada.

## Objetivo
O que o diagnóstico de 06/12 (Cérebro, `Pesquisa/Diagnostico de sensacao - movimento, poderes e inimigos (2026-12-06).md`) e as medições de 11/12 mostraram:
- **Empurrão sem atrito:** no `HITSTUN`, nada freia a velocidade. O pesado (recuo de 9 m/s, 22 quadros) leva o capanga 3,3 m de pé, deslizando, e ele volta correndo. O terceiro leve (7 m/s) o deixa a mais de 4 m, fora do ímã da 056. Por isso o pesado seguinte erra, e o `hit_connect_test` hoje só pede três leves.
- **Toda pancada é igual:** leve, terceiro leve e pesado tocam a mesma reação (`Hit_Chest`/`Hit_Head`), e ela é fraca: a cabeça anda 16 cm e 5,6 cm.
- **Tombo duro:** o `KNOCKDOWN` toca `Death01` a 2,5× e, no fim, volta ao idle com mistura de 0,2 s. O capanga "pula" de deitado para de pé.
- **Giro instantâneo:** `EnemyGrunt._face` gira num quadro. Na recuperação e no atordoamento ele não vira, e no fim estala até 180°.
- **Morte sem peso:** `_on_died` zera a velocidade e encolhe o corpo em 0,25 s. A queda mal começa, e os blocos de pixel saem no quadro da morte.

As animações certas já estão nos visuais dos inimigos. Conferi nas capturas de 11/12, quadro a quadro:
- `p/Hit_Knockback` (0,83 s): encolhe, voa para trás e cai deitado (deitado a partir de cerca de 0,35 s);
- `p/Death01` (2,4 s): cambaleia para trás e cai de costas (no chão a partir de cerca de 0,95 s);
- `p/LayToIdle` (1,53 s): levanta do chão até ficar de pé;
- `p/Idle_Shield_Break` (1,07 s): cambaleia para trás com os braços para cima.

## Decisões de design
- **Três forças de pancada**, pela velocidade horizontal do recuo:
  - **leve** (abaixo de `stagger_speed`, 5 m/s): a dobra da 056 e a reação curta de hoje, quase sem sair do lugar;
  - **cambaleio** (de `stagger_speed` até `knockdown_speed`): recua arrastando os pés (`Idle_Shield_Break`) e freia com atrito. É o caso do terceiro leve;
  - **derrubada** (a partir de `knockdown_speed`, 8,5 m/s, no chão): voa para trás (`Hit_Knockback`), cai, desliza um pouco e levanta (`LayToIdle`). É o caso do pesado;
  - o lançador (recuo para cima acima de `knockdown_threshold_y`) continua lançando como hoje.
- **Encarar quem bateu:** atordoado ou cambaleando, ele vira para o atacante em 0,1 s. Derrubado, vira de frente para o atacante, para cair de costas.
- **Morte com peso:** o golpe final empurra o corpo, ele cai (`Hit_Knockback` se o golpe foi forte, `Death01` se não), fica deitado um instante e só então se desfaz em blocos de pixel.
- O herói continua apelão. As reações dão leitura e espetáculo, não punição.

## Contexto (o que já existe)
- `scripts/enemies/enemy_grunt.gd`:
  - **estados:** `IDLE, CHASE, WINDUP, ATTACK, RECOVER, HITSTUN, LAUNCHED, KNOCKDOWN, DEAD`. `_react_to_hit(hit)` decide entre `HITSTUN` e `LAUNCHED` pela subida do recuo. Caído (`KNOCKDOWN`), ele só estica o tempo;
  - **`HITSTUN`:** só a gravidade age;
  - **`LAUNCHED`:** vira `KNOCKDOWN` ao tocar o chão. O `KNOCKDOWN` dura `stats.getup_time` (0,6 s), freia com `_steer(ZERO)` e chama `_set_knockdown_visual`, que põe a cápsula da hurtbox pela metade;
  - **morte:** `_on_died` zera a velocidade, encolhe o corpo até zero em 0,25 s e chama `queue_free`. `died` e `defeated` saem na hora, e placar e rounds contam com isso. Hoje `_physics_process` retorna logo no `DEAD`;
  - **cartaz:** `_try_wall_splat` olha a velocidade antes do `move_and_slide` no `HITSTUN` e no `LAUNCHED`, acima de `wall_splat_speed` (6,5 m/s);
  - **outras entradas no tombo:** a queda do Estalo (`consume_fall_damage`) e o tropeço no 2D (`_tick_trip`) também levam ao `KNOCKDOWN`;
  - **giro:** `_face(direction)` é instantâneo e é usado na perseguição, entre golpes da sequência e no rodeio.
- `scripts/enemies/enemy_boss.gd` (a chefe, que é `EnemyIntruder` → `EnemyGrunt`): sobrescreve `_react_to_hit` (armadura por fase), `_set_state`, `stun` e `_on_died`. **O comportamento dela não muda nesta tarefa.**
- `scripts/enemies/enemy_look.gd`:
  - escolhe a animação pelo estado. `KNOCKDOWN`/`DEAD` tocam `down_animation` a 2,5×; ao sair, volta para a locomoção com mistura de 0,2 s;
  - tem o `EnemyFlinch` da 056 e o tremor no congelamento;
  - os nomes das animações vêm do `EnemyLookModel` de cada visual (`scenes/enemies/looks/*.tscn`, com prefixo `p/`).
- `scripts/player/hero_fx.gd`: `_dissolve` (blocos de pixel e sinal `dissolved`) está ligado ao `health.died` de cada inimigo, em `_watch`.
- Física a 120 Hz. `EnemyGrunt.calm` (estático) desliga a IA nos testes. Veja `tests/hit_connect_test.gd` para montar a arena com capangas.

## O que fazer

### 1. Dados (`enemy_stats.gd`, grupo "Reação (tarefa 057)")
- `hit_friction = 20.0`: m/s², no chão, para quem está atordoado, caído ou morto;
- `air_drag = 1.5`: m/s², horizontal, no ar;
- `stagger_speed = 5.0` e `knockdown_speed = 8.5`: limites da força, em m/s de recuo horizontal;
- `stagger_time = 0.45`: duração mínima do cambaleio (s);
- `knockdown_lift = 3.5`: subida mínima (m/s) da derrubada no chão, para ele sair do chão e cair;
- `getup_duration = 0.9`: tempo para levantar (s), depois do `getup_time` deitado;
- `turn_rate = 12.0`: rad/s, giro normal;
- `face_attacker_time = 0.1`: s, giro para o atacante;
- `corpse_time = 0.8`: s, deitado morto antes de se desfazer.

Os `.tres` dos inimigos só mudam se precisar, com o motivo anotado.

### 2. Recuo, força e tombo (`enemy_grunt.gd`)
- **Atrito:** no `HITSTUN`, `KNOCKDOWN` e `DEAD`, a velocidade horizontal cai com `hit_friction` no chão e com `air_drag` no ar. O `LAUNCHED` só tem `air_drag`. O `KNOCKDOWN` deixa de usar `_steer(ZERO)`.
- **Força** em `_react_to_hit`, fora do congelamento e da parede:
  - caído (`KNOCKDOWN`): como hoje, mas a pancada recomeça o tempo deitado: `_state_left = max(getup_time, hitstun) + getup_duration`. Se ele estava levantando, volta a deitar;
  - subida acima de `knockdown_threshold_y` ou já lançado: `LAUNCHED`, como hoje;
  - no chão e com recuo horizontal a partir de `knockdown_speed`: `LAUNCHED` com `velocity.y = max(velocity.y, knockdown_lift)`. Ele cai e vira `KNOCKDOWN` ao tocar o chão, pelo caminho que já existe;
  - recuo horizontal a partir de `stagger_speed`: `HITSTUN` por `max(hitstun, stagger_time)`, com uma marca pública de cambaleio (por exemplo `staggered: bool`) para o visual;
  - senão: `HITSTUN` leve, como hoje.
- **Levantar:** o `KNOCKDOWN` dura `getup_time + getup_duration`. Exponha `is_getting_up() -> bool` (verdadeiro nos últimos `getup_duration`). Ele só volta a agir quando o `KNOCKDOWN` acaba. Isso vale para todas as entradas no tombo (lançado, queda do Estalo e tropeço). No tropeço do 2D, o tempo deitado é o `enemy_trip_length` do estilo, mais o `getup_duration`.
- **Cartaz:** o `_try_wall_splat` continua com a velocidade de antes do `move_and_slide`. Com atrito, o terceiro leve só cola se o muro estiver bem perto. O pesado, que agora voa, continua colando. Anote em "Decisões do implementador" o que mudou no `wall_poster_test`, se mudar.

### 3. Giro (`enemy_grunt.gd`)
- `_face(direction, delta)`: gira o `_visual` até a direção a `turn_rate` (`rotate_toward` no yaw). É **instantâneo** no 2D (`Dimension.is_2d()`) e com o inimigo desenhado (`PlaneLock.is_drawn()`).
- **Aviso (`WINDUP`):** termina o giro para a direção que ele tinha ao começar o aviso, sem acompanhar o herói depois (o aviso continua lido como hoje).
- **Entre golpes da sequência:** gira com a taxa normal.
- **Pancada:** no `HITSTUN` (leve ou cambaleio) e na derrubada, gira até ficar de frente para o atacante (`hit.attacker`) em `face_attacker_time`, com taxa = ângulo / tempo. No `LAUNCHED` e no `KNOCKDOWN`, depois disso, não gira.
- **Recuperação e atordoamento:** sem estalo no fim. A volta para a perseguição gira com a taxa normal.

### 4. Morte com peso (`enemy_grunt.gd`, `hero_fx.gd`)
- **Recuo do golpe final:** no `_on_hit_received`, quando o golpe mata, aplique o recuo (restrito ao plano) antes de entrar no `DEAD`. A partir de `knockdown_speed` no chão, use `velocity.y = max(velocity.y, knockdown_lift)`. Guarde se a morte foi forte (`died_hard: bool`) para o visual.
- **Morte por outra causa** (queda, poder): fica com a velocidade que tinha.
- **`_on_died`:** não zera mais a velocidade. Entra no `DEAD`, solta da parede como hoje, pisca e emite `defeated` e `died` **na hora**, como hoje.
- **Depois de `corpse_time`:**
  - emite o sinal novo `dissolving`;
  - encolhe o visual até zero em 0,15 s;
  - chama `queue_free`.
- **`_physics_process` no `DEAD`:** só gravidade, atrito, restrição ao plano e `move_and_slide`. Sem IA, sem espaço pessoal, sem cartaz e sem tropeço. Congelado pelo Parar o Tempo, continua parado como hoje.
- **`hero_fx.gd`:** em `_watch`, ligue o `_dissolve` ao `dissolving` do inimigo, se ele tiver o sinal, senão ao `health.died`. A posição dos blocos é a do corpo **na hora de se desfazer**.

### 5. Visual (`enemy_look.gd`, `enemy_look_model.gd`, `scenes/enemies/looks/*.tscn`)
- **`EnemyLookModel`, campos novos:**
  - `stagger_animation` (padrão `Idle_Shield_Break`);
  - `getup_animation` (padrão `LayToIdle`);
  - `death_speed = 1.3`.
  - Nos quatro visuais, os nomes com o prefixo `p/`: `p/Idle_Shield_Break` e `p/LayToIdle`. Só acrescente essas linhas aos `.tscn`.
- **Cambaleio:** no `HITSTUN` com `staggered`, toca `stagger_animation`, ajustada ao tempo do atordoamento (velocidade de 0,8 a 2,0), com `hit_blend`.
- **Derrubada:** `LAUNCHED` toca `launched_animation` (`Hit_Knockback`) e segura deitado no fim.
- **`KNOCKDOWN`:**
  - vindo do `LAUNCHED`: continua a pose deitada, sem tocar nada por cima;
  - vindo de pé (tropeço, queda): toca `down_animation` como hoje até deitar;
  - quando `is_getting_up()` fica verdadeiro: toca `getup_animation` ajustada a `getup_duration` e segura de pé. A saída para a locomoção mistura a partir da pose de pé.
- **`DEAD`:**
  - com `died_hard` ou vindo do `LAUNCHED`/`KNOCKDOWN`: `launched_animation`, sem recomeçar se já estiver deitado;
  - senão: `down_animation` a `death_speed`. Fica deitado até se desfazer.
- **Dobra e tremor:** o `EnemyFlinch` da 056 continua no contato de todas as forças. Morto e deitado, sem novo impulso.

### 6. Testes
- Novo `tests/enemy_reaction_test.gd`, mais `run_all.sh` (no fim da lista).
- No `tests/hit_connect_test.gd`, a sequência volta a ser leve, leve, leve, pesado, com 4 acertos, e o critério 9 da 056 fica anotado como cumprido aqui.

## Arquivos permitidos
- `scripts/enemies/enemy_grunt.gd`, `scripts/enemies/enemy_stats.gd` e `data/enemies/*_stats.tres` (só se precisar).
- `scripts/enemies/enemy_look.gd`, `scripts/enemies/enemy_look_model.gd` e `scenes/enemies/looks/*.tscn` (só as linhas das animações novas).
- `scripts/player/hero_fx.gd`, **só** a ligação do `_dissolve`.
- `scripts/enemies/enemy_boss.gd` e `enemy_intruder.gd` **só** se for preciso para manter o comportamento atual deles (explique).
- `tests/enemy_reaction_test.gd` (novo), `tests/run_all.sh` e `tests/hit_connect_test.gd` (a sequência).
- Outros testes existentes **só** para ajustar uma medida que esta tarefa muda de propósito, com o motivo em "Decisões do implementador".
- `docs/GDD.md` (§4.5) e esta tarefa ("Decisões do implementador").

**Atenção:**
- Não editar `player_controller.gd`, `hero_visual.gd`, `.godot/`, `.import`, shaders nem `project.godot`. Sem autoload novo.
- GDScript tipado. Números no Resource ou no Inspetor.
- `died`/`defeated` continuam saindo no quadro do golpe.

## Critérios de pronto
1. **Leve:** o capanga parado sai menos de 0,3 m do lugar e volta a agir sem giro brusco.
2. **Terceiro leve (7 m/s):** cambaleia (o visual toca `stagger_animation`), para entre 0,8 e 1,6 m e fica atordoado pelo menos `stagger_time`.
3. **Pesado (9 m/s):** sai do chão, cai deitado, desliza e para entre 1,5 e 3,5 m do ponto do golpe. Fica deitado `getup_time`, levanta com `getup_animation` por `getup_duration` e só então volta a agir.
4. **Sequência leve, leve, leve, pesado** num capanga parado a 2,4 m: os quatro acertam (`hit_connect_test`).
5. **Depois do pesado,** um leve com o direcional para o capanga acerta, esteja ele deitado ou levantando, e o tempo deitado recomeça.
6. **Giro:** atordoado de costas para o herói, ele vira para o atacante em até 0,12 s. Fora do 2D, nenhum passo de física gira mais de 0,3 rad.
7. **Morte pelo pesado:**
   - o corpo anda pelo menos 1 m depois do golpe e toca a queda;
   - `died` sai no quadro do golpe, os blocos de pixel (`hero_fx.dissolved`) só depois de `corpse_time`, e o nó some logo depois.
8. **2D:** o pesado derruba e o capanga só se move no eixo do plano (menos de 0,001 m fora dele).
9. **Suíte inteira passando**, com o cartaz na parede (`wall_poster_test`) e a chefe (`boss_test`).

## Como testar
- Arena: como no `tests/hit_connect_test.gd`, isto é, `main.tscn` sem `EnemySpawner` e sem os inimigos, e capangas de `scenes/enemies/enemy_grunt.tscn` com `EnemyGrunt.calm = true`. Use vida alta, menos no teste de morte.
- **Entradas:** os golpes são lidos por evento (`Input.parse_input_event`). Para medir só o inimigo, também dá para chamar o `Hurtbox.receive_hit` com um `HitData` montado.
- O Godot **não roda no sandbox do Codex**: o orquestrador roda a importação e os testes e devolve as falhas.

## Decisões do implementador

- O Vaia usa atrito no chão de 30 m/s². O terceiro leve já dá 1,5 m/s de subida e o pesado agora dá 3,5 m/s. O ajuste compensa o trecho no ar e conserva os impulsos dos golpes. Os outros inimigos herdam o padrão de 20 m/s².
- O aviso guarda a direção escolhida na perseguição. Cada golpe emendado guarda sua própria direção e termina de girar na preparação. O giro de impacto usa a posição do atacante no contato.
- Na Montadora, a última fase continua aceitando o lançador vertical. O recuo horizontal por si só não dispara cambaleio ou lançamento nessa fase. A armadura das fases anteriores continua no script da chefe.
- O atordoamento diferido do Estalo Apontado respeita o tombo que o pouso acabou de iniciar. O `point_snap_test` confere o mesmo dano de 14 e agora exige `KNOCKDOWN`. O `blocks_layer_test` soma a levantada aos 0,7 s deitado e dá tempo para observar dois tropeços completos.
- No `wall_poster_test`, a pista começa com o centro da cápsula a 0,55 m da parede. Com os 0,36 m de raio, até o arremesso fraco de 4 m/s alcança a face. O arremesso horizontal de 9 m/s usado pelo teste ainda chega acima dos 6,5 m/s exigidos para colar mesmo freando no chão.
- O critério 9 da 056 está implementado no `hit_connect_test`: os três leves precisam acertar em ordem, seguidos do pesado após a recuperação do terceiro. O novo `enemy_reaction_test` mede deslocamento, giro, animações, tempo deitado e de levantada, acerto direcional nas duas fases, morte e desvio do plano.
- A importação, a execução da suíte e a avaliação da sensação do combate no Godot ficam para a validação local.

- O sinal `dissolving` zera a mola antes do encolhimento. A dobra e o tremor verificam o determinante antes de inverter a base.
- O corpo encolhe até 1% da escala, oculta o visual e só então chama `queue_free`, para o esqueleto conservar uma base invertível até a remoção.
- No teste do alvo deitado, o herói simula a chegada do dash a 2,4 m quando a velocidade horizontal do capanga cai abaixo de 0,05 m/s. Se a levantada começar antes, o teste acusa a falha.

- O inimigo sai de `enemies` no quadro da morte. Os consumidores do grupo procuram combatentes, e o `HeroFx` já acompanha a dissolução pelo sinal ligado no nascimento.
- O prazo do corpo avança em passos de física descongelados. A dissolução espera o pouso, com até 2 s extras de queda. O teste segura a morte congelada por 1,2 s antes de soltar o tempo.
- O golpe imediato e o impulso acumulado pelo Parar o Tempo usam a mesma escolha de reação, inclusive quando o alvo já está caído.
- A Montadora leva 0,6 s para levantar. Com `full_reactions` desligado, golpes no chão preservam o maior tempo entre o restante do tombo e o atordoamento do golpe.
- A travessia do Intruso preserva o estado e o tempo restante do atordoamento, inclusive no retorno à camada Real.
- Quando o desenho exilado volta a dormir, a física do corpo morto zera o deslocamento horizontal e mantém a queda.
- O caso forte de `wall_poster_test` aplica o pesado de `heavy_1.tres` pela hurtbox e verifica o lançamento antes de conferir a cola no muro.

- Ao sair de cena, a Montadora volta a `IDLE` antes de suspender a física, para o `PullTimer` poder anunciar o puxão mesmo após um lançamento. O Paparazzo preserva o atordoamento ao atravessar por `_follow`.

## Revisão
- **Validação no Godot (orquestrador):**
  - primeira rodada: o `hit_connect_test` passou com os quatro acertos (L, L, L, H). No `enemy_reaction_test`, falharam o acerto no capanga deitado (o teste se aproximava andando e o tempo deitado acabava antes) e um `ERROR det == 0`: o corpo encolhia até a escala zero com a mola da dobra ainda viva;
  - suíte do diretório de trabalho: o `survival_test` reprovou porque os corpos continuavam no grupo `enemies`. Na rodada seguinte, o `boss_test` reprovou porque a chefe sumia de cena lançada no ar e o puxão travava.
- **Codex (`gpt-6.2-astra`, high, só leitura):** 7 achados. Conferi no código os sete e aceitei todos, o último só como ajuste de teste:
  - corpo se desfazendo durante o Parar o Tempo;
  - blocos saindo com o corpo ainda no ar;
  - golpe guardado pela Pausa sem derrubada, sem cambaleio e tirando o caído do chão;
  - chefe presa no chão (1,5 s e reinício a cada leve);
  - Intruso cancelando o tombo ao atravessar o rasgo;
  - desenho morto deslizando no Exílio;
  - teste do cartaz sem o pesado real.
- **Correções vindas da validação:** o corpo sai do grupo `enemies` na morte; a chefe volta a `IDLE` ao sair de cena (bug introduzido pela correção do Intruso e pego pelo `boss_test`); o corpo encolhe até 1% antes de sumir; o teste do caído simula a chegada do dash.
- **Gemini:** não revisou. O `gemini-4-hydrogen` esgotou a cota diária gratuita (20 pedidos).
- **Suíte limpa (HEAD + arquivos da tarefa):** importação 0, 34 testes, 902 OK, nenhuma falha.
- **Medidas:**

  | Situação | Deslocamento |
  |---|---|
  | Leve | 0,031 m |
  | Terceiro leve (cambaleio) | 1,370 m |
  | Pesado | 3,406 m |

  - Deitado 73 passos (0,6 s), levantando 108 (0,9 s).
  - Giro de reação em 0,100 s, passo máximo 0,262 rad.
  - Desvio do plano no 2D: 0.
