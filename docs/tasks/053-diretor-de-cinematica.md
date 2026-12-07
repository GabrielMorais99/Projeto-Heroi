# 053 — Diretor de cinemática e abertura

**Complexidade:** alta. Primeira tarefa da Fase 4 ("Cinemáticas") de `docs/plano-anime.md`. As próximas usam o mesmo diretor: cartões de round e entrada da Montadora (054), golpe final do round (055) e capa de fim de jogo (056).

## Objetivo
Um **diretor de cinemática** que toca planos de câmera definidos em dados, e a **abertura** do jogo feita com ele:
1. **plano geral da cidade à noite**, do alto, abrindo de um preto;
2. **o telão do Índice** (o `RankingBoard` da praça norte, com o herói em nº 1), visto de baixo;
3. **o herói entrando a pé, mãos no bolso**, em plano longo de teleobjetiva: ele vem andando na direção da câmera até o ponto onde o jogo começa;
4. **cartão de apresentação congelado:** a imagem congela num plano de 3/4 do herói parado e entra o cartão, com nome, "Nº 1 DO ÍNDICE" e uma frase.

Depois do cartão, corte seco para a câmera de jogo atrás do herói, e o round 1 começa a contar. **Enter pula** a cinemática a qualquer momento.

## Contexto (o que já existe)
- O jogo roda `scenes/survival.tscn`, que instancia `scenes/main.tscn` (a Arena) e põe o `SurvivalDirector` e as telas de plantão. Os testes usam `main.tscn` direto; o `survival_test` usa `survival.tscn`.
- O `SurvivalDirector` começa em `BREAK` no `_ready` (`_prepare(data.warning_time)`), cria o `SurvivalLayer` (CanvasLayer com o `SurvivalPanel`) e usa Enter (`skip_key`) para pular o intervalo.
- Herói: `PlayerController` (grupo `player`), nascendo em `(0, 0.05, 8)`. A direção para onde ele olha é a do nó `Visual` (`facing_direction = -Visual.global_basis.z`; o jogo gira `Visual.rotation.y = atan2(-dir.x, -dir.z)`).
- O `HeroVisual` escolhe a animação pela `velocity` do corpo: até `walk_max_speed` (3 m/s), parado ou andando no chão, **as mãos vão para os bolsos sozinhas**; a caminhada (`p/Walk_Formal`) tem passada natural a `walk_reference_speed` (1,5 m/s). Mover o corpo com `move_and_slide()` e a `velocity` certa já dá a caminhada de mãos no bolso.
- Câmera de jogo: `CameraRig` (grupo `camera_rig`, filho do Player, `top_level`), com a `Camera3D` em `SpringArm3D/Camera3D`. Olha para −z no começo.
- O telão do Índice: `HeroCity/PlazaNorth/Screens/RankingBoard`, centro em `(0, 13.4, −29.8)`, moldura de 16,6 × 10,6 m virada para +z.
- Interface: `HUD` (instância em `main.tscn`), `Player/ControlsPanel` e o `SurvivalLayer` do `SurvivalDirector`.
- Física de interpolação está ligada: teleporte precisa de `reset_physics_interpolation()`.

## Estrutura
- **`scripts/cinematics/cinematic_shot.gd`** (`class_name CinematicShot`, Resource), um plano:
  - `duration` (s);
  - entrada: `transition` (`CUT` ou `BLEND`) e `blend_time`. `BLEND` interpola posição, rotação e fov do fim do plano anterior para o começo deste;
  - **trilho:** `rail_from` e `rail_to` (posição da câmera no começo e no fim) e `rail_space`: `WORLD` ou `HERO` (deslocamento a partir da posição atual do herói, nos eixos do mundo);
  - **alvo:** `look_from` e `look_to`, com `look_space` (`WORLD` ou `HERO`). A câmera olha para o alvo interpolado a cada quadro;
  - **lente:** `fov_from` e `fov_to` (graus);
  - `ease_in_out` (smoothstep no tempo do plano, ligado por padrão);
  - **herói:** `hero_walk` (bool), `hero_from` e `hero_to` (mundo). Com `hero_walk`, o herói é posto em `hero_from` no começo do plano e anda em linha reta até `hero_to`, chegando no fim do plano. Sem `hero_walk`, ele fica onde está, parado;
  - `card` (`CinematicCard`, opcional): o plano congela no primeiro quadro desenhado e mostra o cartão durante o plano inteiro.
- **`scripts/cinematics/cinematic_card.gd`** (`class_name CinematicCard`, Resource): `title`, `subtitle` e `phrase`.
- **`scripts/cinematics/cinematic.gd`** (`class_name Cinematic`, Resource): `shots: Array[CinematicShot]`, `fade_in` (s, abre de preto no começo; 0 = sem), `letterbox` (fração da altura de cada faixa preta de cinema; 0 = sem) e `skippable` (true).
- **`scripts/cinematics/cinematic_director.gd`** (`class_name CinematicDirector`, Node):
  - `@export var opening: Cinematic`;
  - `@export var hold: Array[NodePath]`: nós que ficam com `process_mode = DISABLED` durante a cinemática (o `SurvivalDirector`; assim o intervalo do round 1 só começa a contar depois e o Enter dele não dispara);
  - `@export var hide_during: Array[NodePath]`: nós com `visible` que somem durante a cinemática. Resolver na hora de tocar, porque o `SurvivalLayer` só existe depois do `_ready` do `SurvivalDirector`;
  - `play(cinematic)`, `skip()`, `is_playing()`, `current_shot()` (índice) e os sinais `cinematic_started(cinematic)` e `cinematic_finished(cinematic, skipped: bool)`;
  - **câmera própria:** uma `Camera3D` filha, que vira a atual durante a cinemática. Copia da câmera de jogo `cull_mask`, `near`, `far`, `environment`, `attributes` e `compositor`. No fim, devolve a câmera que era a atual;
  - **segura o herói:** desliga `_physics_process` e a entrada do `PlayerController`, e o diretor mesmo move o corpo nos planos com `hero_walk` (`velocity` horizontal na direção do trecho, gravidade, `move_and_slide()` no `_physics_process` do diretor, `Visual` virado para onde ele anda). No fim (ou ao pular), o herói fica no `hero_to` do último plano com caminhada, parado, virado para o lado em que andava, e tudo é religado;
  - **engole a entrada:** enquanto toca, `_input` marca todo evento como tratado (o herói não ataca, a câmera não gira, o Esc não abre a pausa). Enter (`KEY_ENTER` e `KEY_KP_ENTER`, sem eco) pula quando `skippable`. O nó fica por último na cena, para receber `_input` antes dos outros;
  - **câmera de jogo no fim:** guardar a rotação do `CameraRig` no começo e devolvê-la no fim, e encaixar o rig na posição do herói (`posição + UP * stats.camera_height`) para o primeiro quadro de jogo não deslizar até lá;
  - **abertura sozinha:** no `_ready`, se `opening` existe, toca a abertura (adiada um quadro, depois dos `_ready` da cena) **uma vez por execução** (variável `static`; o "Reiniciar" da pausa recarrega a cena e não deve repetir) e **só fora dos testes**: com `Engine.get_main_loop().get_script() != null` (teste rodando com `-s`), não toca sozinha;
  - em 2D a abertura não toca (se `Dimension.is_2d()`, nada a fazer).
- **Interface da cinemática** (CanvasLayer próprio, acima do resto, criado ao tocar e liberado no fim):
  - faixas pretas de cinema, que entram em 0,4 s no começo e saem no fim;
  - preto do `fade_in`;
  - dica discreta "Enter · pular" no canto de baixo à direita, depois de 0,5 s;
  - **cartão congelado:**
    - congela: espera o quadro ser desenhado (`RenderingServer.frame_post_draw`), copia a imagem da tela (`get_viewport().get_texture().get_image()`) e a mostra em tela cheia por cima de tudo, meio dessaturada e um pouco escura. **Não pausa a árvore**: o mundo segue por trás, escondido, e o som ambiente continua. Sem imagem (headless), um fundo azul-marinho no lugar;
    - um clarão branco de 0,08 s no congelamento, como o flash de uma foto;
    - uma faixa diagonal azul-marinho (cor da camiseta do herói, perto de `Color(0.07, 0.09, 0.2)`) entra pela esquerda em ~0,15 s no terço de baixo, com um fio dourado (`Color(1.0, 0.86, 0.2)`, o dourado do nº 1 no telão);
    - em cima dela, `subtitle` pequeno em dourado, `title` enorme em branco (≈ 15 % da altura da tela) e `phrase` menor embaixo. Tamanhos proporcionais à altura da tela. Fonte: `SystemFont` com nomes de fonte pesada ("Impact", "Arial Black", "Segoe UI Black") e peso alto, como o `ComicPage` faz;
    - tudo nosso: nada de layout, fonte ou cartão copiado de anime.
- **`data/cinematics/opening.tres`**, a abertura, com estes valores de partida (ajuste pelas capturas):
  - `fade_in` 0,8 s, `letterbox` 0,1;
  - **plano 1**, cidade: 4,5 s, trilho no mundo de `(−70, 38, 75)` a `(−52, 34, 80)`, olhando de `(0, 6, −10)` a `(0, 5, −14)`, fov 50 → 46;
  - **plano 2**, telão: corte, 3,5 s, trilho de `(6, 1.7, −8)` a `(4, 1.9, −12)`, olhando de `(0, 12.0, −29.8)` a `(0, 12.8, −29.8)`, fov 40 → 34;
  - **plano 3**, entrada: corte, 6 s, herói de `(0, 0.05, 17)` a `(0, 0.05, 8)` (1,5 m/s), câmera no mundo de `(0.8, 1.4, −6)` a `(0.8, 1.4, −4)`, alvo no herói `(0, 1.0, 0)`, fov 18 → 16;
  - **plano 4**, cartão: corte, 3,2 s, câmera no herói `(1.6, 1.25, −2.6)`, alvo no herói `(0, 1.15, 0)`, fov 38, sem caminhada, `card` com `title` "VOCÊ" (o nome do herói ainda não foi decidido; "VOCÊ" é o mesmo do `HeroRanking`), `subtitle` "Nº 1 DO ÍNDICE" e `phrase` "Pode vir todo mundo. Um de cada vez, se preferirem.";
  - os dois planos sem caminhada antes do plano 3 deixam o herói parado em `hero_from` do plano 3 (o diretor o põe lá no começo da cinemática). Os planos 1 e 2 não podem mostrar o herói parado de perto.
- **Cena:** nó `CinematicDirector` no fim de `scenes/survival.tscn`, com `opening`, `hold = [../SurvivalDirector]` e `hide_during = [../HUD, ../Player/ControlsPanel, ../SurvivalDirector/SurvivalLayer]`.

## Arquivos permitidos
- **Novos:** `scripts/cinematics/cinematic.gd`, `cinematic_shot.gd`, `cinematic_card.gd` e `cinematic_director.gd`; `data/cinematics/opening.tres`; `tests/cinematic_test.gd`; os `.uid` gerados.
- **Alterados:** `scenes/survival.tscn` (só o nó novo e os `ext_resource`), `tests/run_all.sh` (acrescentar `cinematic_test` no fim da lista) e a seção "Decisões do implementador" no fim deste briefing.
- **Proibido (há trabalho de outra sessão nesses arquivos, sem commit):** `project.godot`, `scripts/player/*`, `scripts/combat/*`, `scripts/edits/*`, `scripts/enemies/*`, `scripts/ui/*` e `tests/survival_test.gd`. Também: `scenes/main.tscn`, os shaders existentes, `.godot/` e os `.import`. Nada de autoload novo.

## Critérios de pronto
- `godot_console --headless --path . --import --quit` sem erro.
- `cinematic_test` passa, conferindo pelo menos:
  - com `survival.tscn` carregada pelo teste, a abertura **não** toca sozinha;
  - os dados da abertura: 4 planos; o primeiro com `fade_in`; um plano com caminhada a 1,2–2,0 m/s; o último com cartão de `title`, `subtitle` e `phrase` não vazios; o herói termina em `(0, 0.05, 8)` (±0,1); duração total entre 12 e 20 s;
  - **nenhum plano com a câmera atrás de parede:** em cada plano, no começo e no fim, um raio da câmera até o alvo (máscara 1, sem o herói) não bate em nada. Alvos `HERO` calculados com a posição que o herói terá naquele instante;
  - tocando uma cinemática curta montada no teste (planos de ~0,3 s, com caminhada e cartão): durante, o `SurvivalDirector` desligado, o `HUD` escondido, a câmera do diretor como atual e o `_physics_process` do herói desligado; na caminhada, velocidade horizontal perto da pedida e as mãos nos bolsos (influência dos `_pockets` do `HeroVisual` acima de 0,5); no fim, `cinematic_finished(..., false)`, tudo religado e visível como estava, a câmera de jogo de volta e o herói no fim do trecho;
  - **pular:** tocando a abertura, Enter depois de ~1 s (`Input.parse_input_event`) termina em até 2 quadros com `skipped = true`, o herói em `(0, 0.05, 8)` virado para −z, a câmera de jogo de volta, a interface da cinemática liberada e o `SurvivalDirector` contando de novo;
  - um evento de ataque durante a cinemática não começa golpe nenhum;
  - a abertura não toca de novo na mesma execução;
  - a cinemática não deixa nós para trás (contagem antes e depois).
- `survival_test` e os outros da suíte continuam passando (`sh tests/run_all.sh`).
- Sem `ERROR` nem `WARNING` novos no log.
- **Capturas:** rode o jogo com janela (não headless) e salve uma captura do meio de cada plano e uma do cartão (pasta fora do repo ou ignorada pelo git; diga onde ficaram). O orquestrador ajusta os enquadramentos por elas: o plano 1 tem de mostrar a cidade e a praça, o 2 o telão inteiro com o "VOCÊ" em nº 1, o 3 o herói inteiro andando, e o 4 o herói de 3/4 com o cartão sem cobrir o rosto.

## Como testar
```bash
godot_console --headless --path . --import --quit
godot_console --headless --path . -s tests/cinematic_test.gd
sh tests/run_all.sh
```
No jogo (`godot --path .`): a abertura toca sozinha ao iniciar; Enter pula. Depois do cartão, o jogo começa com o herói onde a caminhada terminou e o letreiro do round 1 aparece.

## Decisões do implementador
- O trilho da cidade vai de `(-40, 46, 62)` a `(-30, 42, 65)`. As caixas de colisão dos prédios nos lotes 5 e 6 interceptavam a visada original. Foram conferidos 101 pontos do novo trilho contra as caixas da cidade.
- O zoom do telão termina em 38°. A projeção dos cantos da moldura em 16:9 mostrou que a faixa preta superior cobriria o canto direito no fim do trilho a 34°.
- O tempo de entrada de um plano com `BLEND` faz parte da duração dele. Terminado o blend, a câmera percorre o trilho no tempo restante.
- O cartão corta direto para a pose inicial do plano, inclusive quando a transição é `BLEND`. As faixas e a dica continuam visíveis no quadro fotografado.
- O diretor antecipa a posição inicial da caminhada somente quando todos os planos anteriores usam trilho e alvo em `WORLD`. Um plano anterior em `HERO` mostra o personagem onde ele estava ao chamar `play()`.
- No plano da caminhada, a câmera fica a 0,7 m e mira 1,25 m acima da posição do herói. O ângulo mais baixo reduz a área ocupada pelo emblema do chão. A lente continua em 18° → 16°.
- Ao terminar ou pular, o diretor retira a câmera e a camada de interface da árvore antes de emitir `cinematic_finished`. A rotação do rig é restaurada nos dois modos. O encaixe à altura da câmera de jogo se aplica só ao 3D. Passos de física com delta menor ou igual a zero são ignorados.
- O teste envia Enter com os códigos lógico e físico, verifica o caminho a 0,5 m e 1,2 m e confere a posição do herói no retrato inicial e a da câmera no primeiro quadro do cartão com `BLEND`.
- O teste aceita `-- --capturas=PASTA` ao rodar com janela e grava um PNG no meio de cada plano, incluindo o cartão. Na revisão anterior a estas correções, o orquestrador confirmou a importação e as capturas e encontrou uma falha intermitente na contagem de filhos após pular. A validação desta revisão no Godot fica com o orquestrador.

## Revisão
O Codex (Astra, high) revisou; o Gemini estava sem cota. O sandbox do Codex não abre o Godot, então o orquestrador rodou a importação, o teste e as capturas, e conferiu cada achado no código e nas capturas.

**Aceitos e corrigidos:**
- **Teste de pular falhava de vez em quando:** a câmera e a interface só saíam da árvore no fim do quadro. Agora saem na hora.
- **Faixas pretas sumiam por um quadro na entrada do cartão:** o `Overlay` era escondido para a foto. A foto agora sai com as faixas, que o `Overlay` redesenha no mesmo lugar.
- **Cartão com `BLEND` congelava o enquadramento do plano anterior:** plano com cartão vai direto para a própria pose.
- **Herói teleportado antes do primeiro plano em qualquer cinemática com caminhada:** só acontece quando os planos anteriores não mostram o herói (trilho e alvo em `WORLD`), como na abertura.
- **Câmera deslizando ao devolver o controle em 2D:** o encaixe do rig na altura de jogo só vale no 3D.
- **Trajeto da caminhada:** caso novo no teste, com raios de `hero_from` a `hero_to` a 0,5 e a 1,2 m (antes só a visada da câmera era conferida).
- **Enter de teste:** com `keycode` e `physical_keycode`, para pegar vazamento do Enter para o intervalo do `SurvivalDirector`.
- **Do orquestrador:** proteção contra `delta` zero na caminhada, e câmera do plano 3 mais baixa (0,7 m), porque o emblema "ÍNDICE" do chão aparecia de cabeça para baixo em primeiro plano. Na captura nova, ele virou uma faixa fina.

**Fica para depois:** a caminhada não mostra as **mãos no bolso** de verdade. A influência da pose chega a 0,8 (e foi testada em 1,0), mas a `POCKET_ARM` do `HeroVisual` deixa os punhos fechados ao lado do quadril, fora dos bolsos, em jogo também. Ajustar a pose no `HeroVisual` quando o trabalho da outra sessão nesse arquivo entrar.

**Verificado:** `cinematic_test` com 31 verificações; capturas dos quatro planos e uma de perto da caminhada.
