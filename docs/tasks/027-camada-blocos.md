# 027 — Camada Blocos

**Complexidade:** média. Fase 6 de `docs/plano-anime.md`.

## Objetivo
Uma nova dimensão 2D, a **Blocos**: a cidade vira a **maquete** do cenário, montada com blocos grandes, como uma obra ou um brinquedo de montar. É a camada dos Fundos, o cenário por trás do cenário. Os blocos não se alinham direito, e as fileiras desencontradas formam **escadas tortas**. Ela também muda o jogo: quem corre na Blocos **tropeça nos degraus** e cai por um instante.

**Originalidade:** nada de amarelo nem do visual de cubos de outra obra. A Blocos tem identidade própria: maquete de argila lilás e branca, com sombras violeta e uma grade fina de planta baixa (GDD seção 5: a paleta dos efeitos de realidade é roxo e azul).

## Regras
1. **Estilo.** Novo `RealityStyle` em `data/world/styles/blocks.tres`:
   - id `blocks`, nome "Blocos", shader novo `shaders/styles/blocks.gdshader` (`canvas_item` que lê a tela, no padrão de `shaders/styles/glitch.gdshader`);
   - `tint_flash` lilás claro; `page_paper` branco-lilás e `page_ink` violeta escuro.
2. **Shader.** Todos os números como `uniform` com `hint_range`, preenchidos em `parameters`.
   - **Blocos grandes** (`block_size` ≈ 28 px). Cada bloco pega uma cor só, amostrada no centro dele.
   - **Relevo:** borda clara em cima e à esquerda, escura embaixo e à direita, para cada bloco parecer um cubo saltado. Uma junta fina e escura entre os blocos.
   - **Paleta de maquete:** a luminância vira 3–4 tons de argila, do violeta escuro (sombra) ao lilás e ao branco-gelo (luz). Um pouco da cor original (`tint_amount` ≈ 0,15) para letreiros e personagens não sumirem.
   - **Escadas tortas:** as colunas de blocos ficam desencontradas na vertical, num padrão de degraus. O deslocamento é `fract(coluna / degraus_por_lance) * altura_do_lance`, ou outra conta que dê lances de escada inclinados. Nada aleatório quadro a quadro: a escada é estável.
   - **Remontagem:** a cada ~0,5 s, poucos blocos (2–4 na tela) "saltam" meio bloco para cima e voltam. Use tempo picado, como na Glitch.
   - **Grade de planta:** linhas finas lilás a cada 4 blocos, bem fracas.
   - **Legibilidade:** o herói é pequeno na tela. Blocos de 28 px num boneco de ~120 px ainda deixam ver a pose? Se não, reduza o padrão e explique a escolha no relatório.
3. **Na lista de camadas.**
   - `blocks` **no fim** de `styles_2d` em `data/world/default_style_set.tres`, depois da `glitch`. As camadas existentes não mudam de número.
   - Também no `style_cycle` do Exílio (`data/edits/banish.tres`).
4. **Tropeços dos inimigos (efeito de jogo, por dados).**
   - Em `RealityStyle`, dois campos novos:
     - `enemy_trip_interval: Vector2 = Vector2.ZERO`, o intervalo mínimo e máximo, em segundos, entre tropeços de quem está correndo (`ZERO` desliga);
     - `enemy_trip_length: float = 0.0`, o tempo caído.
   - No `blocks.tres`: intervalo `Vector2(1.2, 2.6)` e tempo caído `0.7`.
   - **Quem tropeça:**
     - só o `EnemyGrunt` em `State.CHASE`, no chão e andando de fato (velocidade horizontal acima de 1 m/s), na mesma camada do herói;
     - só quando essa camada é 2D e o estilo **da camada** (`Dimension.layer_style(Dimension.layer)`) tem tropeço ligado;
     - cada inimigo sorteia o próprio ritmo; o relógio só corre enquanto ele está correndo.
   - **O tropeço:**
     - o inimigo entra em `State.KNOCKDOWN` por `enemy_trip_length`;
     - leva um impulso curto para a frente, na direção em que corria (≈ 3 m/s, respeitando `PlaneLock.constrain_velocity`);
     - levanta pelo caminho normal do `KNOCKDOWN`;
     - pode ser acertado caído, como em qualquer queda.
   - **Não tropeça:** morto, exilado, `EditTarget.frozen`, colado na parede, atacando, atordoado ou no ar.
   - **Imunidade única para os dois efeitos de camada.** Renomeie `immune_to_hiccup` para `immune_to_layer_effects`: um só `@export` que vale para a travada da Glitch e o tropeço da Blocos. Atualize `scenes/enemies/enemy_boss.tscn` (a Montadora continua imune) e `tests/glitch_layer_test.gd` se ele usar o nome antigo.
5. **GDD.** Na tabela de Camadas da seção 3.1, uma linha nova: **Blocos**, "A maquete da cidade: tudo vira bloco de montar, as fileiras não se alinham e quem corre tropeça nos degraus", vazando nos **Fundos**. Na lista de poderes da Fase 6 em `docs/plano-anime.md`, marque Blocos como feita.

## Arquivos permitidos
- **Novos:** `shaders/styles/blocks.gdshader`, `data/world/styles/blocks.tres`, `tests/blocks_layer_test.gd`.
- **Editar:**
  - `data/world/default_style_set.tres`, `data/edits/banish.tres`;
  - `scripts/world/reality_style.gd`;
  - `scripts/enemies/enemy_grunt.gd`, `scripts/enemies/enemy_look.gd` (só se o tropeço precisar escolher a animação de queda);
  - `scenes/enemies/enemy_boss.tscn`;
  - `tests/glitch_layer_test.gd` (só a troca de nome), `tests/run_all.sh` (pôr `blocks_layer_test`);
  - `docs/GDD.md`, `docs/plano-anime.md`.

**PROIBIDO editar:** `player_controller.gd`, `hero_visual.gd`, `hero_fx.gd`, `hero_transmute.gd`, `attack_runner.gd`, `banish_edit.gd`, `survival_*`, `project.godot`, `hud.gd`. Alguns têm trabalho sem commit de outra sessão. Se precisar de um deles, pare e explique.

## Critérios de pronto
- `godot_console --headless --path . --import --quit` sem erros de script.
- **Teste novo `tests/blocks_layer_test.gd`**, no padrão de `tests/glitch_layer_test.gd`: sem nomes de classe, arena própria e `seed()` fixo.
  1. A lista de estilos 2D termina em `blocks`, depois da `glitch`; `layer_count()` vale 9; `layer_name` da última é "Blocos".
  2. Ao forçar a camada, o filtro ativo usa `blocks.gdshader`.
  3. Um capanga caçando o herói de longe (física ligada) na Blocos, por 6 s, tropeça **pelo menos 2 vezes**. Um tropeço é uma entrada em `KNOCKDOWN` sem ter levado golpe, e ele avança para a frente ao cair.
  4. Depois de cada tropeço, ele levanta e volta a caçar.
  5. O mesmo capanga parado (`IDLE`, sem correr) por 4 s não tropeça.
  6. O mesmo capanga caçando no Real por 6 s não tropeça, mesmo com o filtro Blocos aplicado só como efeito (`set_style`, como no teste da Glitch).
  7. Um golpe no capanga caído por tropeço causa dano.
  8. A Montadora caçando na Blocos não tropeça.
  9. A Glitch continua funcionando com o nome novo da imunidade: o `glitch_layer_test` passa.
- `sh tests/run_all.sh` passa inteiro, sem `ERROR:` e sem `FALHOU`.
- Não fazer commit.

## Como testar à mão
Segure Q e escolha "Blocos". A cidade vira maquete de blocos lilás, com as fileiras em degrau. Fuja dos inimigos: de vez em quando um tropeça, cai para a frente e fica no chão por um instante. É hora de chutar.
