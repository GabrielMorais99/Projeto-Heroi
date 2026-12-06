# 029 — Luz e atmosfera

**Complexidade:** média (shader de céu, pós-processo, troca por modo 3D/2D). Fase 1 de `docs/plano-anime.md`.

## Objetivo
A cidade fica com cara de fundo de anime noturno:
- **céu:** pintado, com lua e nuvens chapadas;
- **brilho só no que emite:** neon, telões, janelas acesas e postes;
- **névoa:** violeta, separando os planos de profundidade;
- **acabamento de filme:** grão, vinheta e uma leve aberração nas bordas.

O horário continua **noite com neon**. Tudo isso vira **dados**: um entardecer, depois, será só outro `.tres`.

O **contorno do cenário por profundidade fica fora**, para uma tarefa própria.

## Como está hoje
- **Ambiente:** o `Environment` de `scenes/main.tscn` tem fundo de cor sólida, luz ambiente em cor e mais nada: sem céu, brilho, tonemap ou névoa.
- **Luz:** a `DirectionalLight3D` "Sun" faz o papel de luar.
- **Sombreamento:** os toons (`shaders/toon.gdshader`, `shaders/building.gdshader`) escrevem a cor em `EMISSION`, com valores ≤ 1.
- **O que vai brilhar:**
  - painéis de neon da cidade: toon com `unlit = true` e `scenery = true`, feitos por `_paint(color, true)` em `tools/build_hero_city.gd`;
  - telões: `shaders/screen.gdshader`;
  - janelas acesas: `lit_color` em `building.gdshader`;
  - lâmpadas: `StandardMaterial3D` com `emission_energy_multiplier = 1.6`;
  - a cidade ainda tem até 32 `OmniLight3D` e alguns `SpotLight3D`.
- **Camadas de tela:**
  - o filtro de estilo 2D é um `ColorRect` que lê a tela, numa `CanvasLayer` de `layer = 1` (`scripts/world/dimension.gd`);
  - a página de quadrinho usa as layers 0, 2 e 6;
  - o HUD fica na 5 e o menu de pausa na 20.
- **Câmera:** no 2D é ortográfica e fica longe do herói (`scripts/player/camera_rig.gd`).

## Regras

### 1. Dados
Novo `Resource`: `scripts/world/atmosphere_settings.gd` (`class_name AtmosphereSettings`). Instância em `data/world/night_atmosphere.tres`. Todos os números ficam nele, com `@export`, comentário curto e faixa (`@export_range`) onde fizer sentido.

**Tonemap**
- modo (`Environment.ToneMapper`), exposição e branco;
- padrão: AgX, com exposição e branco escolhidos para as cores chapadas dos toons ficarem **perto das de hoje**.
- O orquestrador vai comparar por captura de tela e pode trocar o modo no `.tres`.
- **Decisão após as capturas:** Linear. O AgX e o Filmic deixavam neon e letreiros pastel; no Linear o excesso do neon vira halo pelo brilho.

**Brilho (glow)**
- ligado, `glow_hdr_threshold` = 1,0, `glow_bloom` = 0;
- níveis de 2 a 5, intensidade ≈ 0,8, mistura `screen` ou `additive` (diga qual escolheu).
- Só o que passa de 1,0 brilha.

**Névoa de profundidade**
- `fog_mode` de profundidade;
- cor violeta-azulada (≈ `#2a2350`);
- começa a ~25 m e satura a ~150 m, com densidade e curva moderadas;
- `fog_sky_affect` baixo (≈ 0,25), para o céu continuar visível.

**Névoa volumétrica**
- leve, com densidade baixa e albedo violeta claro;
- os postes e refletores ganham "cone" de luz no ar.
- Flag própria para ligar ou desligar.

**Céu (para o shader)**
- gradiente em 3 cores: topo violeta quase preto, meio azul-violeta, horizonte magenta-rosado como reflexo da cidade;
- 2 tons de nuvem;
- lua: cor, tamanho e halo;
- estrelas: quantidade e brilho.

**Acabamento de filme**
- grão (≈ 0,035), vinheta (≈ 0,3) e aberração cromática nas bordas (≈ 1,5 px).

**No 2D** (`Dimension.is_2d()`)
- névoa e névoa volumétrica **desligadas**: a câmera ortográfica fica longe e a névoa cobriria o primeiro plano;
- o brilho é multiplicado por `glow_2d_scale` (≈ 0,5);
- o filme continua, com o grão multiplicado por `grain_2d_scale` (≈ 0,5).

### 2. Céu
Novo `shaders/night_sky.gdshader` (`shader_type sky`), sem texturas de arquivo: ruído por hash, no padrão dos shaders do projeto.
- **Gradiente** pela altura de `EYEDIR`, com o brilho de cidade no horizonte.
- **Nuvens:**
  - em faixas largas e chapadas, de 2 tons, como fundo de anime;
  - bordas limpas com `smoothstep` estreito, sem ruído fino;
  - deriva lenta no tempo;
  - abaixo do horizonte, nada.
- **Lua:**
  - disco chapado, com um halo suave em volta;
  - **na direção da luz direcional** (`LIGHT0_DIRECTION`), para o luar vir de onde a lua está;
  - se a direção atual da "Sun" deixar a lua baixa demais ou fora de quadro na câmera de jogo, **ajuste a rotação da "Sun"** em `main.tscn` e explique no relatório.
- **Estrelas:** pontos pequenos e esparsos, só na metade de cima; algumas piscam devagar.
- **Silhueta:** no estilo Silhueta (`global uniform float silhouette_mode`), o céu vira o mesmo "papel" claro do cenário (`paper_color`, como nos outros shaders).

### 3. Brilho só no que emite
Sem regerar a cidade, só pelos padrões dos shaders.
- **`toon.gdshader`:** `uniform float glow_energy = 2.2;` multiplica a cor **só quando `unlit` e `scenery`**, fora do modo Silhueta. Os materiais de lampejo e aviso dos personagens (toon `unlit` sem `scenery`) **não mudam**.
- **`building.gdshader`:** `uniform float lit_energy = 1.5;` multiplica `lit_color` nas janelas acesas, fora do modo Silhueta.
- **`screen.gdshader`:** `uniform float energy = 1.6;` multiplica a cor do telão, fora do modo Silhueta. (Revisão: subiu para 2,2, porque com 1,6 o telão do ranking não passava do limiar.)
- No relatório, liste que peças da cidade usam `_paint(..., true)`. Se alguma não for luz (pintura de chão, por exemplo) e ficar estranha brilhando, diga qual.

### 4. Atmosfera em cena
Novo `scripts/world/atmosphere.gd` (`class_name Atmosphere extends WorldEnvironment`). Em `scenes/main.tscn`, o nó `WorldEnvironment` usa o script, com `settings = night_atmosphere.tres`.
- **No `_ready`:**
  - monta o `Environment` a partir dos dados: céu com `ShaderMaterial` do `night_sky`, tonemap, brilho e névoas;
  - mantém a luz ambiente que existe hoje (os toons a ignoram).
- **Troca 3D/2D:** escuta a troca de modo do `Dimension` e aplica as regras de 2D da seção 1. Ao voltar ao 3D, restaura tudo.
- **Acabamento de filme:**
  - cria em código uma `CanvasLayer` com `layer = 4`: acima do filtro de estilo e da página, abaixo do HUD;
  - dentro dela, um `BackBufferCopy` (`COPY_MODE_VIEWPORT`) e depois um `ColorRect` de tela cheia com `shaders/film_finish.gdshader` (canvas_item, lê a tela);
  - **o `BackBufferCopy` é obrigatório:** sem ele, o filme leria a cópia de tela feita para o filtro de estilo e **apagaria o filtro 2D**;
  - o `ColorRect` ignora o mouse (`MOUSE_FILTER_IGNORE`).
- **Liga e desliga:**
  - `set_effects_enabled(on: bool)` liga ou desliga, juntos, brilho, névoa, névoa volumétrica e filme. O céu e o tonemap ficam.
  - O estado é salvo num `ConfigFile` em `settings_path` (export, padrão `user://config.cfg`, seção `video`, chave `effects`) e lido no `_ready`.
- Fica no grupo `&"atmosphere"`.

### 5. Menu de pausa
Em `scripts/ui/pause_menu.gd`, um botão novo, logo abaixo do Modo treino: **"Efeitos de luz: ligados"** / **"Efeitos de luz: desligados"**.
- Alterna pelo `Atmosphere` do grupo.
- Se não houver `Atmosphere` na cena, o botão some.

### 6. GDD
Na seção 5 (Direção de arte), um item novo:
> **Noite de anime:** céu pintado com lua e nuvens chapadas, névoa violeta que separa os planos, brilho só no que emite luz (neon, telões, janelas, postes) e acabamento de filme (grão, vinheta, aberração leve). Desligável no menu de pausa.

Na Fase 1 de `docs/plano-anime.md`, anote: "feito, exceto o contorno do cenário (tarefa própria)".

## Arquivos permitidos
- **Novos:**
  - `scripts/world/atmosphere_settings.gd`, `scripts/world/atmosphere.gd`
  - `data/world/night_atmosphere.tres`
  - `shaders/night_sky.gdshader`, `shaders/film_finish.gdshader`
  - `tests/atmosphere_test.gd`
- **Editar:**
  - `scenes/main.tscn`: só o `WorldEnvironment`, o sub-resource `Environment` e a rotação da "Sun", se precisar
  - `shaders/toon.gdshader`, `shaders/building.gdshader`, `shaders/screen.gdshader`
  - `scripts/ui/pause_menu.gd`
  - `tests/run_all.sh`
  - `docs/GDD.md`, `docs/plano-anime.md`

**PROIBIDO editar:** `project.godot`, `player_controller.gd`, `hero_visual.gd`, `hero_fx.gd`, `hero_transmute.gd`, `attack_runner.gd`, `banish_edit.gd`, `survival_*`, `hud.gd`, `camera_rig.gd`, `dimension.gd`, `scenes/world/hero_city.tscn`, `tools/build_hero_city.gd`. Alguns têm trabalho sem commit de outra sessão.

Nada de `global uniform` novo: isso exigiria mexer no `project.godot`. Se precisar de um proibido, pare e explique.

## Critérios de pronto
- `godot_console --headless --path . --import --quit` sem erros de script.

**Teste novo `tests/atmosphere_test.gd`**, sem nomes de classe no script:
- monta uma arena mínima com um `WorldEnvironment` com o script `atmosphere.gd` e o `night_atmosphere.tres`;
- usa `settings_path` de teste (`user://atmosphere_test.cfg`) e apaga o arquivo no fim.

**Montagem do ambiente**
1. Fundo de céu com o shader `night_sky`.
2. Tonemap do `.tres`.
3. Brilho ligado com limiar 1,0 e `glow_bloom` 0.
4. Névoa de profundidade ligada.

**Troca de modo**
5. Ao forçar uma camada 2D, as névoas desligam e o brilho cai pelo `glow_2d_scale`.
6. Ao voltar ao Real, tudo volta ao valor do 3D.

**Filme**
7. A layer do filme existe, na `layer` 4.
8. Tem um `BackBufferCopy` antes do `ColorRect`.
9. O `ColorRect` usa `film_finish.gdshader` e ignora o mouse.

**Desligar e salvar**
10. `set_effects_enabled(false)` desliga brilho, névoas e filme e grava `effects = false` no arquivo.
11. Um `Atmosphere` novo, lendo o mesmo arquivo, já começa desligado.
12. Religar volta tudo.

**Shaders e menu**
13. Os padrões novos dos shaders existem e valem:
    - `toon` com `glow_energy` 2,2;
    - `building` com `lit_energy` 1,5;
    - `screen` com `energy` 2,2 (era 1,6; ver seção 3).
    - Use `RenderingServer.shader_get_parameter_default` ou leia o `Shader`.
14. O menu de pausa mostra o botão novo quando há `Atmosphere`, e clicar alterna o texto e o estado.

**Suíte**
- `sh tests/run_all.sh` passa inteiro, sem `ERROR:` e sem `FALHOU`, com o `atmosphere_test` no fim.
- Não fazer commit.

## Como testar à mão
1. Abra o jogo e olhe para cima: céu violeta com lua, nuvens chapadas e estrelas.
2. O neon, os telões, as janelas acesas e os postes brilham com halo; o resto não.
3. Ao longe, os prédios somem numa névoa violeta.
4. Há um grão leve e as bordas escurecem.
5. No 2D, o filtro continua aparecendo, sem névoa no primeiro plano.
6. Esc → "Efeitos de luz" desliga e liga tudo isso.
