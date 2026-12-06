# 032 — Chão pintado

**Complexidade:** média. Shader de superfície novo e uso dele no gerador da cidade. Primeira tarefa da Fase 2 de `docs/plano-anime.md`.

## Objetivo
O chão ganha **textura pintada**, no estilo fundo de anime: gradientes suaves, manchas grandes e quase nada de ruído fino. Tudo nasce no shader, em coordenadas de mundo, **sem arquivos de textura**.

| Superfície | Como fica |
|---|---|
| Asfalto | Manchas largas, granulado graúdo e manchas de óleo |
| Faixas e pintura | Gastas, deixando ver o asfalto por baixo |
| Calçada | Placas com junta e meio-fio gasto na borda |
| Praça e pisos dos bairros | Variação de tom por placa e algumas manchas |

## Como está hoje
- **Cidade:** gerada por `tools/build_hero_city.gd` em `scenes/world/hero_city.tscn`.
  - Cada peça é um `MeshInstance3D` com o `BoxMesh` compartilhado, escalado pelo tamanho (`node.scale = size`).
  - O material vem de `_paint(color)`: `toon.gdshader` com `scenery = true`, uma cor chapada.
- **Chão da cidade** (`_build_ground`):
  - lajes `GroundNorth`, `GroundSouth`, `GroundWest` e `GroundEast`, mais `Avenue`, em `ASPHALT`;
  - `AvenueEdge`, `LaneDash`, `Crosswalk` e `RingDash` em `PAINT_WHITE` ou `PAINT_YELLOW`, 1 cm acima do asfalto;
  - `Sidewalk` em `SIDEWALK`.
  - A constante `CURB` existe, mas ninguém a usa.
- **Pisos dos bairros:**
  - `_build_news_floor`: `Stone` em `PAPER`, com juntas em geometria a cada 4 m em x e 3,7 m em z;
  - `_build_signal_floor`: `Concrete` em `CONCRETE`;
  - `_build_signal_district`: `ConcretePad` em `CONCRETE`.
- **Praça:** o chão é o `Floor` de `scenes/main.tscn`, com `data/materials/floor.tres`. Ele usa `toon.gdshader` com albedo (0,2, 0,22, 0,3) e tem juntas em geometria a cada 4 m, em x e z ≡ 2 (mod 4).
- **`toon.gdshader`:** é usado também por personagens e inimigos. **Não mexa nele.**

## Regras

### 1. Shader novo `shaders/painted_surface.gdshader`
`shader_type spatial`, com `render_mode ambient_light_disabled, specular_disabled;`.

**Luz igual à do `toon.gdshader`**, copiando o `light()`:
- 3 faixas de luz;
- `EMISSION = cor * shadow_tint`;
- no estilo Silhueta (`global uniform float silhouette_mode`), o mesmo papel claro do toon com `scenery`.
- Na Silhueta, use a cor **base** (`albedo`), sem textura: o papel fica liso, para os personagens pretos continuarem legíveis.

**Uniform `surface`:** `int` com `hint_enum("Asfalto", "Piso", "Pintura", "Concreto")`.

**Coordenadas:**
- `world_position` e `world_normal`, por varying, como no `building.gdshader`;
- plano da textura pela normal dominante: `xz` no chão, `xy` ou `zy` nas paredes;
- para o meio-fio, a posição **local** do vértice (−0,5 a 0,5 no `BoxMesh`) e a escala do objeto, tirada do `MODEL_MATRIX`.

**Ruído:** value noise 2D suave (hash + interpolação suave), sempre em metros e em escalas de **0,25 m para cima**.

**Sumir ao longe:** as camadas finas (grão, junta e lascas) se misturam à média quando `fwidth` da coordenada passa de uma fração da escala, como na grade de janelas do `building.gdshader`. Não pode haver cintilação nem moiré de longe.

**Camadas comuns a todas as superfícies:**

| Camada | Uniforms (padrão) | O que faz |
|---|---|---|
| Manchas largas | `stain_strength` 0,10 · `stain_scale` 6,0 m | multiplica a cor por 1 ± força |
| Manchado médio | `mottle_strength` 0,06 · `mottle_scale` 1,8 m | idem |
| Manchas escuras | `spot_color` · `spot_amount` 0,10 (cobertura) · `spot_scale` 4,0 m | ruído acima de `1 − spot_amount` puxa para `spot_color`, com borda suave |

**Por superfície:**
- **Asfalto:** granulado graúdo, com `grain_strength` 0,05 e `grain_scale` 0,35 m. Em ~15% das células de `grain_scale`, um pingo mais claro e arredondado.
- **Piso:**
  - placas com `tile_size` (`vec2`, padrão 1,0 × 1,0 m) e `tile_offset` (`vec2`, em metros de mundo);
  - variação de tom por placa: `tile_variation` 0,05;
  - junta escura: `joint_width` 0,03 m (0 = sem junta) e `joint_darkness` 0,3;
  - **meio-fio:** `curb_width` (0 = sem; em metros) e `curb_color`. Ocupa uma faixa nas **duas bordas longas** da peça, medida na posição local × escala. Tem lascas mais escuras (ruído a 0,25 m, cobertura ~25%).
- **Pintura:**
  - `under_color` é a cor por baixo (o asfalto);
  - desgaste: `wear_amount` 0,35 e `wear_scale` 0,9 m. Dois ruídos (escala e 0,3 × escala) acima do limite deixam ver o `under_color` em 85%, com borda suave.
- **Concreto:**
  - só as camadas comuns;
  - em face vertical, escorrido: ruído esticado em y, com `streak_strength` 0,08 e `streak_scale` 0,6 m. Vai servir para os muros na tarefa 034.

Comentário curto em português no topo.

### 2. Gerador `tools/build_hero_city.gd`
- **Helper novo** `_surface(kind: int, color: Color, params: Dictionary = {}) -> ShaderMaterial`:
  - guarda em `_materials`, com a chave da cor, do tipo e dos parâmetros;
  - põe `albedo`, `surface` e os parâmetros.
- **`_block`:** ganha a variante `_surface_block(parent, node_name, at, size, material, solid := false, rot := Vector3.ZERO)`, ou um parâmetro opcional de material. Escolha o mais simples e sem duplicar código.

**Onde aplicar:**

| Peça | Superfície | Parâmetros |
|---|---|---|
| Lajes `Ground*` e `Avenue` | Asfalto | `spot_color` = `ASPHALT.darkened(0.35)` |
| `AvenueEdge`, `LaneDash`, `Crosswalk`, `RingDash` | Pintura | `under_color` = `ASPHALT`; um material para o branco e outro para o amarelo |
| `Sidewalk` | Piso | `tile_size` (0,8, 0,8); `curb_width` 0,22; `curb_color` = `CURB` |
| `Stone` da Rua das Bancas | Piso | `tile_size` (4,0, 3,7); `tile_offset` alinhado às juntas de geometria; `joint_width` 0 |
| `Concrete` da Torre do Sinal e `ConcretePad` | Concreto | — |

Mexa **só** nessas peças e no helper. Posições, tamanhos, nomes e colisões ficam iguais.

**Não regenere a cena**: o sandbox não roda o Godot. O orquestrador roda o gerador e confere.

### 3. Praça `data/materials/floor.tres`
Troque para o `painted_surface.gdshader`:
- Piso, com o mesmo albedo;
- `tile_size` (4, 4) e `tile_offset` (2, 2), alinhado às juntas de geometria;
- `joint_width` 0 e `tile_variation` 0,04;
- `spot_amount` 0,06, com `spot_color` um pouco mais escuro que o albedo (chiclete e mancha).

### 4. Teste novo `tests/painted_ground_test.gd`
`extends SceneTree`, no padrão de `tests/manga_layer_test.gd` (`_check`, `OK`/`FALHOU`, timeout de 60 s).

1. **`scenes/world/hero_city.tscn`** instanciado:
   - `GroundNorth`, `GroundSouth`, `GroundWest`, `GroundEast` e `Avenue` usam o shader novo com `surface` 0;
   - toda `LaneDash` e toda `Crosswalk` usam `surface` 2 com `under_color` igual ao asfalto;
   - toda `Sidewalk` usa `surface` 1 com `curb_width` > 0;
   - o `Concrete` da Torre do Sinal usa `surface` 3.
2. **Colisões iguais:** `GroundNorthBody` e as outras lajes continuam com `StaticBody3D`.
3. **Praça:** `scenes/main.tscn` → `Floor` usa o shader novo, com `surface` 1 e `tile_size` (4, 4).
4. **Código do shader:** contém `silhouette_mode`, `hint_enum` e `fwidth`.
5. **Faixas:** todo material com o shader novo na cidade tem `surface` entre 0 e 3.

Acrescente `painted_ground_test` no fim da lista em `tests/run_all.sh`.

### 5. GDD e plano
- **GDD, seção 5, item "Noite de anime":** acrescente "chão pintado à mão no shader (asfalto manchado, faixas gastas, calçada em placas com meio-fio)".
- **`docs/plano-anime.md`, Fase 2:** status "em andamento: chão feito (tarefa 032)".

## Arquivos permitidos
**Novos:**
- `shaders/painted_surface.gdshader`
- `tests/painted_ground_test.gd`

**Editar:**
- `tools/build_hero_city.gd`: só o helper e as peças da tabela
- `data/materials/floor.tres`
- `tests/run_all.sh`: só acrescentar o teste
- `docs/GDD.md`, `docs/plano-anime.md`

**PROIBIDO:**
- `toon.gdshader`, `building.gdshader` e outros shaders;
- `project.godot`, `scenes/main.tscn` e `scenes/world/hero_city.tscn` (o orquestrador regenera);
- scripts de herói, inimigo e combate.

Há trabalho sem commit de outras sessões em vários desses. Se precisar de um arquivo proibido, pare e explique.

## Critérios de pronto
- `godot_console --headless --path . --import --quit` sem erro de shader nem de script.
- O orquestrador regenera a cidade com `godot_console --headless --path . -s tools/build_hero_city.gd`.
- `tests/painted_ground_test.gd` só com `OK`.
- `sh tests/run_all.sh` sem `FALHOU` nem `ERROR:`.
- Não fazer commit.

## Como foi feito
- **Implementação:** o Codex escreveu o shader e bateu no limite de uso. O orquestrador fez o gerador, a praça, o teste e a documentação.
- **Revisão:** o Codex estava no limite e o Gemini Hydrogen, sem cota diária. Revisaram um subagente Claude (`godot-shader-author`) e o `gemini-3.8-flash`.

## Decisões depois das capturas
- **Asfalto:** `ASPHALT` passou de (0,09, 0,10, 0,14) para (0,13, 0,14, 0,19). No preto quase puro, ±40% de mancha não aparecia na tela.
  - Força das camadas: manchas largas 0,35, manchado médio 0,18, granulado 0,14.
  - Os remendos ficam **mais claros** (`ASPHALT.lightened(0.12)`, 30% da área), em vez de manchas de óleo escuras, que sumiam no escuro.
- **Pintura:**
  - `wear_depth` (novo, 0,6): a tinta gasta fica desbotada, sem buraco chapado, que parecia "mancha de vaca";
  - desgaste em 22% da área, com escala de 1,4 m;
  - onde gastou, aparece o asfalto com as mesmas manchas largas dele.
- **Cobertura calibrada por simulação do ruído:**
  - `spot_amount` passou a ser a fração da área: limite = 1 − 0,67·√a, que é a cauda medida do value noise;
  - no desgaste, o limite acompanha o desvio do campo (aproximação logística da normal inversa). A área gasta fica igual de perto e de longe, e a borda tem filtro por `fwidth`.
- **Quinas da praça:** as calçadas em x terminam em |x| = 26,8. Antes, duas peças no mesmo plano se sobrepunham nas quatro quinas, e o meio-fio de uma brigava com o da outra, piscando.
- **Pequenos acertos:**
  - os pingos do asfalto têm centro sorteado na célula, para não formarem fileiras;
  - o manchado médio e os pingos somem mais cedo com a distância;
  - o hash saiu da origem: a célula (0, 0) dava sempre 0.

**Rejeitados:**
- **Meio-fio na face vertical:** ela tem 2 cm e não aparece.
- **Meio-fio "vazando" de longe:** a transição tem sempre 1 pixel.
- **Voltar aos valores do briefing:** os valores do briefing não apareciam na tela.

**Fica para depois:** a calçada da Galeria Luminosa continua no toon (fora do escopo). O `ConcretePad` fica escondido dentro do `Concrete` desde antes desta tarefa.

## Como testar à mão
1. **Asfalto:** manchas largas e granulado graúdo, sem chiado fino. De longe, liso, sem cintilar.
2. **Faixas de pedestre e tracejado:** gastos, mostrando o asfalto em manchas.
3. **Calçada:** placas de 0,8 m com junta, e o meio-fio escuro e lascado nas bordas.
4. **Praça:** cada placa de 4 m com um tom levemente diferente, e algumas manchas.
5. **Silhueta:** o chão continua papel liso.
6. **2D e Mangá:** o chão não vira chuvisco no filtro.
