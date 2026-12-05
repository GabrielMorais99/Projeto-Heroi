# 026 — Camada Glitch

**Complexidade:** média. Fase 6 de `docs/plano-anime.md`. Fecha o item "Estilo de glitch entre as dimensões" do GDD (seção 7).

## Objetivo
Uma nova dimensão 2D, a **Glitch**: a cidade como transmissão com defeito. A tela fica em magenta e ciano, com canais de cor desencontrados e faixas horizontais da imagem fora de registro. Diferente das outras camadas, ela também **muda o jogo**: nela, os inimigos "travam" como vídeo com sinal ruim, parando por um instante em intervalos irregulares. O herói não trava nunca.

## Regras
1. **Estilo.** Novo `RealityStyle` em `data/world/styles/glitch.tres`:
   - id `glitch`, nome "Glitch";
   - shader novo `shaders/styles/glitch.gdshader`, `canvas_item` que lê a tela, no padrão de `shaders/styles/pixel.gdshader`;
   - `tint_flash` magenta;
   - `page_paper` violeta bem escuro e `page_ink` ciano, para a página de quadrinho.
2. **Shader.** Tudo exposto como `uniform` com `hint_range` e preenchido em `parameters` no `.tres`:
   - **Paleta em dois tons:** sombras em violeta quase preto (por volta de `#1a0830`), meios-tons em magenta (`#ff2bd6`) e luzes em ciano (`#4ff7ff`). Faça por luminância posterizada em 3–4 degraus, para manter o ar de desenho.
   - **Canais separados:** magenta deslocado para um lado e ciano para o outro, de 3 a 8 px na horizontal.
   - **Fatias fora de registro:**
     - faixas horizontais de altura variada se deslocam até ~24 px para os lados;
     - mudam em tempo "picado", cerca de 12 vezes por segundo (`floor(TIME * 12.0)` como semente), não suave;
     - a maior parte das faixas fica parada, e só algumas se mexem a cada passo.
   - **Blocos corrompidos:** de vez em quando, poucos retângulos pequenos repetem um pedaço vizinho da tela.
   - **Linhas de varredura** fracas.
   - **Legibilidade primeiro:** o herói e os inimigos precisam continuar fáceis de seguir. Os valores padrão são moderados; o exagero fica para quem ajustar o `.tres`.
3. **Na lista de camadas.**
   - Adicione `glitch` **no fim** de `styles_2d` em `data/world/default_style_set.tres`. As camadas existentes não mudam de número.
   - Adicione também o estilo ao `style_cycle` do Exílio em `data/edits/banish.tres`, no efeito colorido que alterna filtros.
4. **Travadas dos inimigos (efeito de jogo, por dados).**
   - Em `RealityStyle`, dois campos novos:
     - `enemy_hiccup_interval: Vector2 = Vector2.ZERO`, o intervalo mínimo e máximo entre travadas, em segundos (`ZERO` desliga);
     - `enemy_hiccup_length: float = 0.0`, a duração da travada.
   - No `glitch.tres`: intervalo `Vector2(0.7, 1.4)` e duração `0.22`. Nos outros estilos, desligado (padrão).
   - Em `EnemyGrunt`, com o inimigo na mesma camada do herói e essa camada sendo 2D: se o estilo **da camada** tem travada ligada, ele trava de tempos em tempos.
     - Use o estilo da camada (`Dimension.stats.style_set.styles_2d[Dimension.layer - 1]`, ou um helper em `Dimension` se já existir), **não** o `current_style`. O `current_style` muda por um instante quando um poder pisca outro filtro.
   - **Durante a travada, o inimigo:**
     - para de andar e de decidir: velocidade horizontal zero e o estado não avança;
     - mantém a gravidade;
     - pausa a animação do modelo (`EnemyLook`: `speed_scale` 0 durante a travada);
     - **continua podendo ser acertado normalmente.** Diferente da Pausa, nada fica guardado.
   - **Um golpe que ele já estava dando** continua de onde parou depois da travada. O tempo do ataque não corre durante a travada.
   - Cada inimigo sorteia o próprio ritmo, para que não travem todos juntos.
   - Não trava se estiver morto, exilado, congelado ou suspenso (`EditTarget.frozen`), nem colado na parede.
   - O chefe (`EnemyBoss`) herda de `EnemyGrunt`? Se herdar, deixe o chefe imune por padrão (um `@export var immune_to_hiccup` que o chefe liga, ou a checagem por `immune_to_invert` do `EditTarget`). Explique a escolha no relatório.
5. **GDD.**
   - Na tabela de Camadas da seção 3.1, uma linha nova: **Glitch**, "A cidade das transmissões com defeito: o sinal cai e quem está nela trava", vazando na **Torre do Sinal**.
   - Na seção 7, tirar "Estilo de glitch entre as dimensões" de "Em aberto".

## Arquivos permitidos
- **Novos:**
  - `shaders/styles/glitch.gdshader`
  - `data/world/styles/glitch.tres`
  - `tests/glitch_layer_test.gd`
- **Editar:**
  - `data/world/default_style_set.tres`
  - `data/edits/banish.tres`
  - `scripts/world/reality_style.gd`
  - `scripts/world/dimension.gd` (só um helper de leitura do estilo da camada, se precisar)
  - `scripts/enemies/enemy_grunt.gd`
  - `scripts/enemies/enemy_look.gd`
  - `scripts/enemies/enemy_boss.gd` ou `scenes/enemies/enemy_boss.tscn` (só para a imunidade)
  - `tests/run_all.sh` (pôr `glitch_layer_test` na lista)
  - `docs/GDD.md`

**PROIBIDO editar:** `player_controller.gd`, `hero_visual.gd`, `hero_fx.gd`, `hero_transmute.gd`, `attack_runner.gd`, `banish_edit.gd`, `survival_*`, `project.godot`, `hud.gd`. Os primeiros têm trabalho sem commit de outra sessão. O seletor de dimensões do HUD já lista qualquer quantidade de camadas pelo nome. Se precisar mexer num proibido, pare e explique.

## Critérios de pronto
- `godot_console --headless --path . --import --quit` sem erros de script.
- **Teste novo `tests/glitch_layer_test.gd`**, no padrão de `tests/teleport_test.gd`: sem nomes de classe no script do teste, arena própria.
  1. A lista de estilos 2D termina em `glitch`. `Dimension.layer_count()` cresceu em 1 e a camada nova mostra o nome "Glitch" (`layer_name`).
  2. Ao forçar a camada Glitch, o filtro de tela ativo usa `glitch.gdshader`.
  3. Um capanga caçando o herói (física ligada) na camada Glitch, observado por 4 s, tem **pelo menos 2 travadas**. Uma travada é um trecho de ≥ 0,15 s com velocidade horizontal zero e o estado sem avançar. A animação do modelo fica com `speed_scale` 0 nesse trecho, se o modelo tiver `AnimationPlayer` no teste.
  4. O mesmo capanga no Real, por 4 s, não trava nenhuma vez.
  5. Um golpe no capanga durante uma travada causa dano na hora: nada fica guardado.
  6. Dois capangas na Glitch não começam todos as travadas no mesmo quadro (ritmos diferentes).
  7. O chefe não trava.
- `sh tests/run_all.sh` passa inteiro, sem `ERROR:` e sem `FALHOU`.
- Não fazer commit.

## Como testar à mão
Segure Q, escolha "Glitch" na roda de dimensões e lute. A tela fica magenta e ciano, com faixas pulando de lado, mas dá para seguir a luta. Os inimigos param por um instante de vez em quando, como vídeo travando; dá para bater neles enquanto travam.
