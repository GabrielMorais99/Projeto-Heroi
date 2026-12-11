# 058 — Desvio que faz errar e corpo arremessado

**Complexidade:** alta (combate e estados do inimigo). É a quarta tarefa de sensação do Gabriel (06/12), depois da locomoção (054 e 055), do golpe que conecta (056) e da reação dos inimigos (057). Depois dela vêm os poderes.

## Objetivo
Dois buracos do diagnóstico de 06/12 (Cérebro, `Pesquisa/Diagnostico de sensacao - movimento, poderes e inimigos (2026-12-06).md`):
- **Desvio sem efeito:** a Presciência (Ctrl) e o desvio perfeito (dash na hora) só recusam o golpe. O atacante termina o golpe e se recupera como se tivesse acertado, e emenda o resto da sequência.
- **Sem corpo:** herói e inimigos não colidem. Um capanga arremessado pelo pesado, ou o corpo empurrado pelo golpe final (057), atravessa os outros como fantasma.

## Decisões de design
- **Errar tem custo.** Quando o herói desvia de um golpe corpo a corpo, o atacante:
  - **passa do ponto:** é jogado para a frente, na direção do golpe, a `whiff_lunge_speed` (3,5 m/s), e desliza freando;
  - **perde a sequência:** não emenda o próximo golpe;
  - **desequilibra:** ao fim do golpe, cambaleia (o mesmo estado e animação de cambaleio da 057, sem o lampejo branco de acerto):
    - desvio perfeito: `whiff_stagger_time`, 0,8 s, maior que a janela de contra-ataque do herói (`counter_window`, 0,5 s);
    - desvio da Presciência: `whiff_stumble_time`, 0,4 s.
  Ao fim do cambaleio, volta a caçar.
- **A chefe não cambaleia.** Sem `full_reactions`, o erro só alonga a recuperação dela pelos mesmos tempos (`boss_stats.tres`: 0,6 s no perfeito, 0,25 s na Presciência). O resto do combo de cortes também é cancelado. Ela não é jogada para a frente (`whiff_lunge_speed` 0).
- **Projétil não conta.** Desviar do recorte da chefe (o `HitData.attacker` é o `Projectile`) não faz ninguém errar.
- **Corpo que derruba.** Um inimigo que voa (`LAUNCHED`), desliza deitado (`KNOCKDOWN`) ou é um corpo empurrado (`DEAD`), a pelo menos `body_hit_min_speed` (5 m/s) na horizontal, derruba os inimigos vivos em que encostar:
  - **contato:** distância horizontal entre os centros ≤ `body_hit_radius` (0,8 m; dois raios de cápsula e folga) e diferença de altura ≤ 1,2 m;
  - **quem leva:** `body_hit_damage` (5) e **cai sempre** (sobe `knockdown_lift` e entra em `LAUNCHED`). Vai na direção do corpo que bateu, a `max(velocidade do corpo × body_hit_transfer, 4 m/s)`, com `body_hit_transfer` = 0,6. Recebe a pancada pela `Hurtbox` (`receive_hit`), então tem dobra, lampejo, som e animação como um golpe, e encara o corpo que veio;
  - **quem bate:** perde velocidade (× `body_hit_keep`, 0,7) e segue. Cada alvo só leva uma vez por voo; a lista zera quando o corpo começa um novo voo ou morre;
  - **cadeia:** a perda de velocidade limita a cadeia sozinha. Com o pesado (9 m/s), quem leva sai a 5,4 m/s e ainda derruba um terceiro, que sai a 4 m/s e para ali;
  - **câmera:** cada contato dá um tranco curto (`CameraRig.shake`, 0,12 por 0,15 s, na direção do corpo). Sem congelamento de impacto, porque numa cadeia ele travaria o jogo;
  - **não leva:** inimigo morto, preso na parede, exilado, invisível (o Intruso fora de cena) ou noutra camada (`PlaneLock.layer`). Congelado no Parar o Tempo, leva como um golpe guardado (o caminho normal do `_react_to_hit` já guarda);
  - **chefe:** como alvo, leva o dano, mas sem `full_reactions` não cai (fica com a armadura e o atordoamento dela). Lançada na fase 3, derruba os capangas como qualquer corpo.
- O herói continua apelão: as duas mecânicas são recompensa, não punição.

## Contexto (o que já existe)
- `scripts/player/player_controller.gd`:
  - `_can_receive_hit(hit)` decide o desvio: dash recém-iniciado (`is_invulnerable` dentro de `perfect_dodge_window`) dá desvio perfeito; segurar Ctrl dá o desvio da Presciência;
  - `_prescience_dodge(hit, perfect)` emite `dodged_attacker(attacker)` e depois `prescience_dodged(perfect)`;
  - o desvio perfeito abre `_counter_left = counter_window`.
- `scripts/enemies/enemy_grunt.gd` (estado depois da 057):
  - **golpe:** `ATTACK` roda `_tick_attack`: passo da preparação (`lunge_speed`) ou `_steer(ZERO)`, e no fim `_continue_combo()` ou `RECOVER`;
  - **ligação com o herói:** `_watch_hero()` conecta `attack_started` do `AttackRunner` do herói (só para a esquiva, hoje com a condição `stats.evade_chance > 0`);
  - **reação:** `_apply_knockback(knockback, hitstun)` escolhe a reação; `staggered` marca o cambaleio; `stats.full_reactions` desliga cambaleio e tombo horizontal (chefe);
  - **física:** `_apply_drag` freia no `HITSTUN`, `KNOCKDOWN`, `LAUNCHED` e `DEAD`. O corpo (`DEAD`) já sai do grupo `enemies` na morte e continua com física até se desfazer.
- `scripts/enemies/enemy_boss.gd`: `_tick_attack` próprio (investida, combo de cortes que emenda por `_cut_index`, recorte com projéteis) e `_recover()`.
- `scripts/enemies/enemy_look.gd`: toca `stagger_animation` quando o inimigo cambaleia depois de um acerto (`_play_hit_reaction`, chamado pelo `hit_received`). No cambaleio do erro não há acerto, então precisa de outra entrada.
- `scripts/combat/hurtbox.gd`: `receive_hit(hit)` checa a camada (`hit.layer`) e `accepts_hit`, e emite `hit_received`.

## O que fazer
1. **Sinal do desvio** (`player_controller.gd`, só isto): novo `signal attack_dodged(attacker: Node3D, perfect: bool)`, emitido em `_prescience_dodge` logo depois de `dodged_attacker`. Os sinais antigos continuam iguais.
2. **Erro no `EnemyGrunt`:**
   - conectar ao `attack_dodged` do herói para todo inimigo, sem depender da esquiva;
   - **quando reage:** se `attacker == self` e ele está em `ATTACK`, marca o erro (perfeito vence o comum). Ao marcar, joga o corpo para a frente a `whiff_lunge_speed` (sem reduzir uma velocidade maior que já tenha) e, até o fim do golpe, troca o passo e o `_steer(ZERO)` por atrito (`whiff_friction`, 8 m/s²);
   - **fim do golpe com erro:** sem `_continue_combo`, entra em `HITSTUN` com `staggered = true` pelo tempo do erro. Com `full_reactions` desligado, vai para `RECOVER` com o tempo do erro somado à recarga;
   - **marca:** a marca de erro zera em qualquer troca de estado. Se o herói acertar o inimigo no meio do golpe, a reação ao acerto vale e o erro some;
   - **aviso ao visual:** um sinal `whiffed(perfect: bool)` para o visual.
3. **Erro na chefe** (`enemy_boss.gd`): o combo de cortes não emenda depois de um erro, e `_recover()` soma o tempo do erro. A investida errada também.
4. **Visual** (`enemy_look.gd`): no cambaleio do erro, toca `stagger_animation` com a velocidade ajustada ao tempo (como no cambaleio do acerto), sem lampejo e sem dobra.
5. **Corpo que derruba** (`enemy_grunt.gd`): depois do `move_and_slide`, nos estados e velocidades acima, procura alvos no grupo `enemies` e aplica a pancada:
   - **`HitData`:** `attacker` = o corpo que bateu, `layer` = a camada do alvo, `damage` = `body_hit_damage`, `hitstun` = 0,3 s, e `knockback_world` = direção × velocidade (regra acima) mais `knockdown_lift` para cima;
   - **queda garantida:** use um campo novo `force_knockdown: bool` em `HitData`. Com `full_reactions`, ele entra em `LAUNCHED` mesmo abaixo de `knockdown_speed`;
   - **entrega:** pelo `Hurtbox.receive_hit` do alvo, para o lampejo, a dobra e o som virem do caminho normal.
6. **Dados** (`EnemyStats`, grupo "Erro e corpo (tarefa 058)"):

   | Campo | Valor |
   |---|---|
   | `whiff_lunge_speed` | 3,5 |
   | `whiff_friction` | 8 |
   | `whiff_stagger_time` | 0,8 |
   | `whiff_stumble_time` | 0,4 |
   | `body_hit_min_speed` | 5 |
   | `body_hit_radius` | 0,8 |
   | `body_hit_damage` | 5 |
   | `body_hit_transfer` | 0,6 |
   | `body_hit_keep` | 0,7 |

   Na chefe (`boss_stats.tres`): `whiff_lunge_speed = 0`, `whiff_stagger_time = 0.6`, `whiff_stumble_time = 0.25`.
7. **GDD (§4.5):** uma linha para o erro e uma para o corpo que derruba.

## Arquivos permitidos
- `scripts/player/player_controller.gd`: **só** o sinal novo e o `emit`.
- `scripts/enemies/enemy_grunt.gd`, `scripts/enemies/enemy_stats.gd`, `scripts/enemies/enemy_boss.gd`, `data/enemies/boss/boss_stats.tres` e outros `data/enemies/*_stats.tres` só se precisar.
- `scripts/combat/hit_data.gd`: **só** o campo `force_knockdown`.
- `scripts/enemies/enemy_look.gd`.
- `tests/whiff_body_test.gd` (novo) e `tests/run_all.sh`.
- Outros testes existentes **só** para ajustar uma medida que esta tarefa muda de propósito, com o motivo em "Decisões do implementador".
- `docs/GDD.md` (§4.5) e esta tarefa ("Decisões do implementador").

**Atenção:**
- Não editar `hero_visual.gd`, `.godot/`, `.import`, shaders nem `project.godot`. Sem autoload novo.
- GDScript tipado. Números no Resource.
- Não mudar o comportamento da 057 fora dos casos acima.

## Critérios de pronto
1. **Desvio perfeito:** o capanga que ataca o herói, desviado por um dash no começo da janela:
   - anda pelo menos 0,4 m a mais que o mesmo golpe acertando;
   - não emenda o segundo golpe da sequência;
   - fica `HITSTUN` com `staggered` por 0,8 s (±1 passo) depois do fim do golpe, com o visual tocando `stagger_animation`, sem lampejo;
   - depois volta a `CHASE`.
2. **Presciência (Ctrl):** igual, mas com 0,4 s de cambaleio.
3. **Acerto no meio do golpe errado:** a reação ao acerto vale (057), e o cambaleio do erro não vem depois.
4. **Chefe:** um corte desviado com o dash cancela o resto do combo, e a recuperação seguinte dura a recarga mais 0,6 s, sem cambaleio. Desviar do recorte (projétil) não muda nada.
5. **Corpo que derruba:** um capanga atingido pelo pesado na direção de outro, parado a 1,5 m atrás dele:
   - o segundo leva 5 de dano, sai do chão e cai (`LAUNCHED` e depois `KNOCKDOWN`);
   - o primeiro perde velocidade (× 0,7 no contato);
   - o segundo não leva duas vezes do mesmo voo.
6. **Corpo morto:** o golpe final que empurra um capanga para cima de outro derruba o outro.
7. **Cadeia:** três capangas em fila atrás do primeiro, a 1,2 m um do outro. O pesado derruba o primeiro, e no máximo dois dos três de trás caem por contato. O último, que recebe menos de 5 m/s, não derruba ninguém.
8. **Filtros:** um capanga noutra camada, exilado ou preso na parede no caminho não leva.
9. **2D:** o corpo e quem leva só se movem no eixo do plano (menos de 0,001 m fora dele).
10. **Suíte inteira passando.**

## Como testar
- **Arena:** como no `tests/enemy_reaction_test.gd`, isto é, `main.tscn` sem `EnemySpawner` e sem os inimigos, e capangas de `scenes/enemies/enemy_grunt.tscn`.
  - Para o erro, o capanga precisa atacar: deixe `EnemyGrunt.calm = false` só nesse trecho, com um capanga só, perto do herói. Ou chame o início do golpe dele diretamente, se for mais estável, e explique nas Decisões.
- **Desvio perfeito:** pelo caminho real (dash do herói no começo do ativo do golpe do capanga). Ou montando o estado do herói (`is_invulnerable` e `_dash_started_at` dentro da janela) e entregando o `HitData` ao `_can_receive_hit`. Os testes `tier0_test`, `layer_test` e `boss_test` já fazem desvios, e servem de referência.
- **Presciência:** `Input.action_press(&"prescience")`. O nível mínimo está em 0 nos dados.
- O Godot **não roda no sandbox do Codex**: o orquestrador roda a importação e os testes e devolve as falhas.

## Decisões do implementador
- **Quem implementou:** o Codex (`gpt-6.2-astra`) escreveu o código e parou no limite de uso da conta, antes do teste e destas notas. O orquestrador revisou o diff, escreveu o `tests/whiff_body_test.gd` e fez o ajuste abaixo.
- **Corpo que derruba:**
  - quem leva guarda o corpo que bateu, para não devolver a pancada no mesmo voo;
  - congelado no Parar o Tempo, guarda também a origem e cai ao soltar o tempo.
- **Dados:** os números do corpo ficaram todos em `EnemyStats`, inclusive altura (1,2 m), atordoamento (0,3 s), tranco da câmera e o piso de 4 m/s da transferência.
- **Erro sem atravessar o herói (orquestrador):** no código do Codex, o golpe errado desligava o espaço pessoal. Na Presciência o herói não sai do lugar (`prescience_step` = 0 nos dados), então o capanga entrava no corpo dele e, no início do cambaleio, era devolvido 0,5 m de uma vez. Agora ele para encostado (1,0 m). O "passar do ponto" aparece quando o herói sai do caminho, como no dash do desvio perfeito.
- **Critério 1 no teste:** o desvio perfeito é montado pelo estado do dash, renovado a cada passo da preparação. No contato, o dash tira o herói do caminho. Medida: 0,93 m de deslocamento, contra 0,36 m do mesmo golpe acertando.
- **Critério 2 no teste:** o capanga encosta no herói parado (1,00 m) sem tranco de posição (maior passo 0,029 m).
- **Critério 7 (cadeia):** a fila tem cinco capangas a 1,2 m. A medida é que a cadeia derruba pelo menos dois e para antes do último; derrubou 2 de 5.
- **Critério 8 (filtros):** o teste usa o Exílio (outra camada e desenho) e o cartaz na parede.
- **Critério 4 (chefe):** não tem teste próprio. A regra é a soma do tempo do erro em `_recover()` e o corte que não emenda; o `boss_test` cobre o resto do comportamento dela.

## Revisão
- **Revisores externos:** fora do ar hoje. O Codex atingiu o limite de uso da conta (todos os modelos, até as 18h08), e a cota diária gratuita do Gemini Hydrogen acabou. No lugar deles, um subagente revisor Claude (`godot-code-reviewer`) leu o diff sem ver as conclusões do orquestrador.
- **Achados do revisor:** 8, todos conferidos no código e aceitos.
  - **Alta:** dois capangas lançados juntos pelo mesmo pesado se derrubavam e se freavam, porque o contato só olhava a distância. Agora o corpo só derruba quem está à frente e se aproxima a pelo menos `body_hit_min_speed`.
  - **Média:** o corpo de quem morria pela pancada de corpo podia devolvê-la em quem o matou, e essa morte não contava como forte. Agora quem leva grava quem bateu antes de morrer, e `died_hard` inclui a pancada de corpo.
  - **Média:** um segundo atacante, dentro dos 0,3 s de invulnerabilidade depois de um desvio, era recusado sem errar. Agora `_can_receive_hit` também emite `attack_dodged` nesse caso. É uma linha a mais no `player_controller.gd`, além do sinal.
  - **Baixa:**
    - o Parar o Tempo logo depois do desvio apagava o erro. O RECOVER forçado pelo `AttackRunner` agora vira cambaleio;
    - a chefe deitada dobrava a coluna com a pancada de corpo;
    - corpos fora da camada do herói derrubavam outros, com câmera e som;
    - a lista de contatos zerava ou ficava velha conforme o estado. Agora cada par vale 1 s;
    - o corpo que já se desfazia ainda derrubava.
- **Validação no Godot (orquestrador):**
  - o `whiff_body_test` ganhou o caso dos lançados juntos;
  - o `boss_test` segurava a Presciência o tempo todo, então a chefe passou a errar o primeiro corte e largar o combo, que é a regra nova. O herói agora fica fora do alcance durante a medida do combo;
  - suíte limpa (HEAD mais os arquivos da tarefa): importação 0, 35 testes, 934 OK, nenhuma falha.
- **Medidas:**

  | Medida | Valor |
  |---|---|
  | Deslocamento: golpe acertando | 0,36 m |
  | Deslocamento: desvio perfeito | 0,93 m |
  | Deslocamento: Presciência | 0,40 m (encosta no herói parado a 1,00 m, sem tranco) |
  | Cambaleio: desvio perfeito | 97 passos (esperado 96) |
  | Cambaleio: Presciência | 48 passos |
  | Pancada de corpo | razão 0,70 a 8,89 m/s; 5 de dano uma vez só |
  | Cadeia | 2 de 5 derrubados |
  | Desvio do plano no 2D | 0 |

