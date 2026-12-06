# 028 — Preso na parede

**Complexidade:** média-alta (reação de combate e várias interações entre poderes). Fase 6 de `docs/plano-anime.md`. Fecha o item "Inimigos presos como desenho na parede" do GDD (seção 7).

## Objetivo
Um inimigo arremessado com força contra um muro **vira desenho colado nele**, como um cartaz: sai da luta, não anda, não ataca e fica ali até o herói soltar. **Um golpe do herói o descola**: ele sai lançado para cima e para longe do muro, pronto para o combo aéreo. Sem o herói, ele descola sozinho depois de um tempo e cai.

O Tele Push na parede passa a fazer o mesmo: hoje ele só segura o inimigo no ar por 1,5 s, sem virar desenho.

O ciclo que queremos: chute pesado → o inimigo bate no muro e vira cartaz → chute → ele sai lançado → chute pesado de volta para o muro → cartaz de novo.

## Regras

### 1. Dados
Em `EnemyStats` (`scripts/enemies/enemy_stats.gd`), três campos novos:
- `wall_splat_speed: float = 6.5`: a velocidade horizontal mínima contra o muro para colar, em m/s. Com `0`, nunca cola.
- `poster_duration: float = 8.0`: o tempo máximo colado. Depois disso, descola sozinho.
- `peel_launch: Vector3 = Vector3(0, 8, 3)`: o impulso ao ser descolado por um golpe. `y` é para cima e `z` é para fora do muro.

A Montadora fica imune: `wall_splat_speed = 0` no `EnemyStats` dela, em `data/enemies/boss/boss_stats.tres`.

Como referência, o `heavy_1` empurra a 9 m/s, o `light_3` a 7 e o feixe do objeto a 11. Os chutes leves (1,5) não colam ninguém.

### 2. Quando cola
Só um `EnemyGrunt` (e as subclasses dele), e só se todas estas condições valerem:
- Está em `HITSTUN` ou `LAUNCHED`, ou seja, foi arremessado por um golpe, pela soltura da Pausa ou pela do Estalo Apontado.
- Está na camada do herói, não está exilado, não está `EditTarget.frozen` e não está morto.
- Depois do `move_and_slide()`, alguma colisão do deslize é com:
  - uma superfície vertical (`absf(normal.y) < 0.3`);
  - do mundo (camada física 1), não o corpo de outro personagem;
  - e a velocidade do impacto, `-velocidade_antes.dot(normal_horizontal)`, é pelo menos `wall_splat_speed`. `velocidade_antes` é a velocidade guardada **antes** do `move_and_slide()`, porque depois dele ela já deslizou pela parede.
- **É parede de verdade.** Um raio a ~1,5 m acima dos pés, na direção `-normal`, até o raio da cápsula + 0,4 m, também acerta. Caixa baixa, banco e mureta não contam.
- **Não colou de novo há pouco.** Depois de descolar, há uma pausa de `SPLAT_COOLDOWN` = 0,35 s, para o descolar não grudar na hora.

### 3. Colado (o "cartaz")
**Corpo**
- Fica parado onde bateu, mesmo no ar: sem gravidade e com velocidade zero.
- Não persegue, não ataca e a máquina de estados não anda. Fica em `HITSTUN`, então `is_stunned()` vale true.
- Não trava (Glitch) e não tropeça (Blocos). Essas checagens hoje olham `wall_pin_left`.
- Continua podendo ser acertado normalmente: a hurtbox não muda.

**Visual**
- Transforme o nó `Visual`, **não** `Visual/Model`. O Exílio guarda e mexe no `transform` de `Visual/Model`, e os dois não podem brigar.
- O `Visual` vira de frente para fora do muro, achatado na direção da normal, encostado na superfície do muro com um recuo pequeno.
- Leva a sobreposição de papel (`shaders/paper_hero.gdshader`), o mesmo traço do Exílio.
- **Espessura:**
  - no 3D, a mesma do Exílio (0,06);
  - numa camada 2D, 0,35. A câmera lateral vê o muro de perfil: com 0,06, o desenho viraria um risco; com 0,35, parece um boneco amassado contra a parede, como em desenho animado.
- A animação congela: `EnemyLook` com `speed_scale` 0, como na travada da Glitch.

**Ao colar**
- Um lampejo curto (`flash_material`).
- O som `hit_heavy`, pelo nó `Sounds` do herói, do mesmo jeito que `scripts/edits/point_snap_edit.gd` faz.

**Refatoração**
- A conta do achatamento e a sobreposição de papel, hoje privadas em `PlaneLock` (`_flatten`, `_set_paper`), vão para um helper estático pequeno: `scripts/world/paper_flatten.gd` (`class_name PaperFlatten`).
- `PlaneLock` e o cartaz usam o helper.
- **O comportamento do Exílio não muda.**

### 4. Como sai
**Golpe do herói** (qualquer golpe que acerte)
- O dano entra normalmente.
- O cartaz descola:
  1. o visual volta ao normal;
  2. a velocidade vira `normal_do_muro * peel_launch.z + UP * peel_launch.y`, ignorando o recuo do golpe, que aponta para dentro do muro;
  3. o estado vira `LAUNCHED`.
- Toca `whoosh`.

**Pausa (tempo parado)**
- Golpes num cartaz congelado são guardados como sempre (`store_hit`), e o cartaz fica.
- No `released` com recuo diferente de zero, descola como num golpe. Com recuo zero, continua colado.
- O relógio do cartaz não corre enquanto ele está congelado.

**Fim do tempo** (`poster_duration`)
- Descola sozinho: o visual volta e ele leva um empurrão de 1 m/s para fora do muro.
- Fica `LAUNCHED`, cai e vira `KNOCKDOWN` pelo caminho normal.

**Sem impulso** (o visual volta e a física segue)
- Estalo Apontado (`EditTarget.suspend`): sai do muro e sobe.
- Teleportes (`TeleportSpace.move`).
- Antigravidade: com `gravity_scale < 0`, flutua como os outros.
- Qualquer troca de camada: Exílio, ou arrastado para o 2D.
- Morte: o visual volta **antes** do tween de morte, que escala o `Visual`.

**API**
- Troque toda escrita direta em `wall_pin_left` (em `edit_target.gd`, `teleport_space.gd`, `paste_aim.gd` e `enemy_grunt.gd`) por métodos:
  - `pin_to_wall(normal: Vector3, duration: float) -> bool`: devolve false se não pegou, por exemplo pela armadura da chefe via `stun()`;
  - `unpin_from_wall()`: sem impulso;
  - o descolar interno, com impulso.
- Exponha a leitura `wall_pinned: bool` para o `EnemyLook` e para as checagens da travada e do tropeço.

### 5. Tele Push na parede
- Usa `pin_to_wall`, com a normal da parede mirada: o inimigo vira cartaz a 1,6 m de altura, como hoje.
- A duração passa a ser o `poster_duration` do inimigo. Remova `wall_duration` de `TeleportEdit`; nenhum `.tres` o define.
- **Cuidado:** `PasteAim._restore()`, chamado por `cancel()`, regrava o `material_overlay` que guardou no começo da mira. Isso apaga a sobreposição de papel de um cartaz recém-colado. Cole os alvos de parede **depois** do `_restore()`, ou garanta de outro jeito que a sobreposição sobreviva. O teste precisa pegar isso.

### 6. GDD e plano
**`docs/GDD.md`**
- **Na tabela da seção 4.2**, a linha do Tele Push termina em: "...ou numa parede (viram cartaz colado nela até um golpe descolar)."
- **Na seção 4.5**, um item novo: "**Preso na parede:** um chute forte contra um muro deixa o inimigo colado nele como desenho, fora da luta. Um golpe o descola lançado para o alto, pronto para o combo aéreo; sozinho, ele descola em 8 s. A Montadora não cola."
- **Na seção 7**, tire "Inimigos presos como desenho na parede." de "Em aberto".

**`docs/plano-anime.md`**
- Na tabela da Fase 6, marque **Preso na parede** como "feito".

## Arquivos permitidos
**Novos**
- `scripts/world/paper_flatten.gd`
- `tests/wall_poster_test.gd`

**Editar**
- `scripts/enemies/enemy_grunt.gd`, `scripts/enemies/enemy_stats.gd`, `scripts/enemies/enemy_look.gd`
- `data/enemies/boss/boss_stats.tres`
- `scripts/world/plane_lock.gd`: só para usar o helper, sem mudar comportamento
- `scripts/edits/edit_target.gd`, `scripts/edits/teleport_space.gd`, `scripts/edits/paste_aim.gd`, `scripts/edits/teleport_edit.gd`
- `tests/teleport_test.gd`: só o trecho da parede; `tests/run_all.sh`: pôr `wall_poster_test` no fim
- `docs/GDD.md`, `docs/plano-anime.md`

**PROIBIDO editar:** `player_controller.gd`, `hero_visual.gd`, `hero_fx.gd`, `hero_transmute.gd`, `attack_runner.gd`, `banish_edit.gd`, `survival_*`, `project.godot`, `hud.gd`. Alguns têm trabalho sem commit de outra sessão. Se precisar de um deles, pare e explique.

## Critérios de pronto
`godot_console --headless --path . --import --quit` roda sem erros de script.

**Teste novo `tests/wall_poster_test.gd`**, no padrão de `tests/blocks_layer_test.gd`: sem nomes de classe no script, com arena própria (chão e caixas `StaticBody3D`) e `seed()` fixo.

**Colar**
1. Um capanga em `HITSTUN`, arremessado a 9 m/s contra um muro de 4 m de altura a 2 m dele, **cola**:
   - `wall_pinned` fica true;
   - a velocidade é zero e a posição não muda por 1 s;
   - o `Visual` está achatado, com comprimento do eixo da normal abaixo de 0,1 no 3D;
   - as malhas do modelo têm a sobreposição de papel.
2. O mesmo, mas 1 m acima do chão (`LAUNCHED`): cola no ar e não cai por 1 s.
3. A 4 m/s contra o mesmo muro, **não** cola.
4. A 9 m/s contra uma caixa de 0,6 m de altura, **não** cola.
5. Colado, com o herói encostado nele por 2 s: não entra em `WINDUP` nem em `ATTACK`, e o herói não leva dano.
6. Numa camada 2D (arrastado com `drag_to`), o cartaz usa a espessura de 2D: o eixo da normal fica entre 0,25 e 0,45.
7. A Montadora arremessada a 9 m/s contra o muro **não** cola.

**Descolar**
8. Um golpe do herói no cartaz:
   - causa dano e deixa `wall_pinned` false;
   - o estado vira `LAUNCHED`, com velocidade para fora do muro (`dot(normal) > 0`) e para cima;
   - o `transform` do `Visual` volta ao original.
9. Com `poster_duration` curto (cópia do `EnemyStats` com 1 s), descola sozinho, cai e passa por `KNOCKDOWN`.
10. Pausa: um golpe no cartaz congelado o mantém colado; ao soltar o tempo, ele descola lançado.
11. Estalo Apontado (`suspend`) num cartaz: descola, sobe, e o `Visual` volta ao original.
12. Exílio de um cartaz:
    - descola, e o Exílio funciona;
    - depois do `recall`, os `transform` de `Visual` e de `Visual/Model` são os originais.
13. Logo depois de descolar, uma batida no muro antes de 0,35 s não cola; depois disso, cola de novo.

**Tele Push**
14. Em `tests/teleport_test.gd`, o Tele Push na parede:
    - cola a 1,6 m por pelo menos 1 s;
    - **continua colado** a 1,7 s, porque não cai mais em 1,5 s;
    - tem a sobreposição de papel depois da mira fechar;
    - descola com um golpe do herói.

**Suíte**
- `sh tests/run_all.sh` passa inteiro, sem `ERROR:` e sem `FALHOU`.
- Não fazer commit.

## Como testar à mão
1. Leve um inimigo para perto de um muro; a Rua das Bancas tem vários.
2. Dê um chute pesado na direção do muro: ele bate e vira desenho colado, parado.
3. Chute o cartaz: ele descola e sai voando para cima, na sua direção. Emende no ar ou mande de volta ao muro com outro chute pesado.
4. Num cartaz que você deixar em paz, ele descola sozinho em 8 s.
5. O Tele Push na parede agora também deixa cartaz.
