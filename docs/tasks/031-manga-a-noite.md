# 031 — Mangá legível à noite

**Complexidade:** média. Filtro de tela (`canvas_item`) com protótipo pronto do orquestrador; o trabalho é levar para o repositório, com dados e teste.

## Problema
O filtro da camada Mangá (`shaders/styles/manga.gdshader`) usa limites **fixos** de brilho:
- abaixo de 0,25 vira tinta preta;
- de 0,25 a 0,60 vira hachura;
- acima disso, papel.

Com a noite da Fase 1, a cena crua no 2D mede assim (luminância, centro da tela):

| Onde | Brilho |
|---|---|
| Chão | ≈ 0,09 |
| Parede | ≈ 0,17 |
| Coisas claras (p90) | 0,26–0,43 |

Quase tudo cai abaixo de 0,25, e a página fica preta. Com os efeitos de luz desligados, também.

A mesma coisa acontece no 3D: a Antigravidade (`data/edits/invert.tres`) liga o Mangá por 0,8 s.

## Objetivo
A página do Mangá fica legível em qualquer hora do dia: tinta, retícula, hachura e papel. A hora do dia é uma decisão em aberto, então o filtro **se ajusta ao brilho médio da tela** em vez de depender de valores absolutos.

## Regras

### 1. Shader `shaders/styles/manga.gdshader`
Continua `canvas_item`, `unshaded`.

**Textura de tela:** `hint_screen_texture, repeat_disable, filter_linear_mipmap`. O mipmap dá a média borrada da tela; o orquestrador já conferiu que o Godot gera a cadeia.
- Toda leitura de cor usa `textureLod(..., 0.0)`.
- A leitura da média usa `textureLod(..., adapt_lod)`.

**Ganho adaptativo:**
- `scene_average()` é a média da luminância de **9 amostras** numa grade 3 × 3 em UV 0,2 / 0,5 / 0,8, lidas no mip `adapt_lod`.
- `gain = clamp(adapt_key / max(media, 0.001), adapt_min_gain, adapt_max_gain)`.
- `tone = luminância(SCREEN_UV) * gain`.

**Quatro tons, do escuro ao claro:**
1. `tone < shadow_limit` → **tinta** (preto).
2. `shadow_limit ≤ tone < dots_limit` → **retícula** de pontos pretos:
   - grade girada 45°, com `dot_spacing` px entre pontos;
   - o ponto tem raio `dot_size` (fração da célula), com borda suave de ±0,06.
3. `dots_limit ≤ tone < paper_limit` → **hachura** diagonal, a mesma de hoje: `(x + y) / hatch_spacing` e `smoothstep(0.08, 0.23, ...)`.
4. `tone ≥ paper_limit` → **papel** (branco).

**Borda (Sobel):**
- igual à de hoje, mas o gradiente é **multiplicado por `gain`**, para as quinas aparecerem à noite;
- a borda escurece o resultado como antes, com `edge_threshold` e `edge_threshold + 0.08`.

**Escala de tela:**
- `hatch_spacing`, `dot_spacing` e `edge_width` valem para uma tela de **1080** de altura;
- multiplique-os por `(1.0 / SCREEN_PIXEL_SIZE.y) / 1080.0`, como no contorno do cenário;
- a constante 1080 fica no shader (`const`), não vira uniform.

**Uniforms**, todos com `hint_range` e os padrões abaixo:

| Uniform | Padrão | Faixa |
|---|---|---|
| `shadow_limit` | 0,12 | 0–1 |
| `dots_limit` | 0,30 | 0–1 |
| `paper_limit` | 0,55 | 0–1 |
| `hatch_spacing` | 8 | 3–24 |
| `dot_spacing` | 6 | 3–24 |
| `dot_size` | 0,36 | 0,1–0,5 |
| `edge_width` | 2 | 1–5 |
| `edge_threshold` | 0,19 | 0,01–1 |
| `adapt_key` | 0,45 | 0,05–1 |
| `adapt_min_gain` | 0,8 | 0,1–4 |
| `adapt_max_gain` | 4,0 | 1–8 |
| `adapt_lod` | 6 | 0–10 |

Comentário curto em português no topo, explicando os quatro tons e o ganho.

O protótipo do orquestrador serve de referência (tem só três dos ajustes acima: falta a escala de tela): `C:/Users/gabri/AppData/Local/Temp/claude/aac177f1dccfca22/f28958b2-1160-4a58-9eaa-b9b45e556633/scratchpad/shot/manga_v2.gdshader`. Nele, `cross_limit` é o `dots_limit` do briefing.

### 2. Dados `data/world/styles/manga.tres`
`parameters` passa a ter **todas** as 12 chaves acima, com os mesmos valores padrão. Tire os valores antigos (0,25 e 0,60). Não mexa em `tint_flash`, `page_paper` e `page_ink`.

### 3. Teste novo `tests/manga_layer_test.gd`
`extends SceneTree`, no padrão dos outros (`_check`, `OK`/`FALHOU`, timeout de 60 s), sem nomes de classe no script.

1. O shader do `manga.tres` declara cada chave de `parameters` como uniform. Use `Shader.get_shader_uniform_list()`.
2. **Para todos os estilos** de `data/world/default_style_set.tres`: cada chave de `parameters` existe como uniform no shader do estilo. Isso pega erro de digitação em qualquer camada.
3. O código do shader do Mangá usa `filter_linear_mipmap`, `textureLod` e `SCREEN_PIXEL_SIZE`. Leia o `Shader.code`.
4. **Ordem e faixas:**
   - `0 < shadow_limit < dots_limit < paper_limit < 1`;
   - `adapt_min_gain ≤ 1 ≤ adapt_max_gain`.
5. **Noite medida**, com média 0,20: um espelho em GDScript da conta de ganho e tom (mesma fórmula do shader, com os valores do `.tres`) põe:
   - 0,03 (cabelo e sombra) em **tinta**;
   - 0,09 (chão) em **retícula**;
   - 0,17 (parede) em **hachura**;
   - 0,40 (letreiro) em **papel**.
6. **Dia hipotético**, com média 0,50 e os valores escalados por 2,5: as mesmas quatro coisas caem nos **mesmos** tons. Isso prova que o ajuste não depende da hora.
7. **Aplicação em jogo:** carregue `scenes/main.tscn` e chame `Dimension.force_layer(2)`.
   - O material do filtro de tela tem os uniforms iguais ao `.tres`. Para achar o filtro, use o `ColorRect` com `material.shader == manga.gdshader` sob o `CanvasLayer` do `Dimension`; não leia variável privada.
   - Volte com `force_layer(0)` no fim.

Acrescente `manga_layer_test` no fim da lista em `tests/run_all.sh`.

## Arquivos permitidos
**Editar:**
- `shaders/styles/manga.gdshader`
- `data/world/styles/manga.tres`
- `tests/run_all.sh`: só acrescentar o teste

**Novo:**
- `tests/manga_layer_test.gd`

**PROIBIDO:**
- qualquer outro shader ou estilo;
- `dimension.gd`, `project.godot`, cenas, `hero_*`, `enemy_*`, `survival_*`, `attack_runner.gd`, `banish_edit.gd`, `player_controller.gd`;
- `docs/GDD.md` (já diz "preto, branco e retícula").

Há trabalho sem commit de outras sessões em vários desses. Se precisar de um arquivo proibido, pare e explique.

## Critérios de pronto
- `godot_console --headless --path . --import --quit` sem erro de shader nem de script.
- `godot_console --headless --path . -s tests/manga_layer_test.gd -- --classic-snap` só com `OK`.
- `sh tests/run_all.sh` sem `FALHOU`. Um `ERROR:` vindo de arquivo de outra sessão (por exemplo `enemy_look.gd` em edição) não é desta tarefa: anote e siga.
- Não fazer commit.

O headless não renderiza. A aparência é conferida pelo orquestrador por captura de tela.

## Decisões depois da revisão
Valores finais, que substituem os da tabela acima:

| O quê | Final | Por quê |
|---|---|---|
| Média da tela | **geométrica** (média dos `log`) | pontos muito claros pesam menos |
| `adapt_lod` | **8** | o mip cobre quase a tela toda, e a média fica estável quando um letreiro passa |
| `adapt_max_gain` | **6** | cobre cenas mais escuras que a noite atual |
| Escala de tela | piso de **0,75** (`MIN_SCREEN_SCALE`) | a hachura e a retícula não serrilham em janela pequena |

**Rejeitados:**
- **Perder o preto com os efeitos desligados:** sem efeitos, a cena fica mais clara, não mais escura.
- **Bordas falsas do Sobel com ganho:** não aparecem nas capturas.
- **Retícula presa à tela, e não ao mundo:** é o visual de retícula impressa.
- **Comparação exata de float no teste:** o material guarda o mesmo `Variant`.

## Como testar à mão
1. **Camada Mangá à noite:**
   - o chão vira retícula de pontos;
   - a parede vira hachura;
   - letreiros e luzes viram papel;
   - cabelo, calça e sombras viram tinta;
   - as quinas têm traço.
2. **Efeitos de luz desligados no menu:** a página continua legível.
3. **Antigravidade no 3D:** o lampejo de Mangá de 0,8 s não fica preto.
4. **Personagens:** continuam legíveis sobre a retícula.
