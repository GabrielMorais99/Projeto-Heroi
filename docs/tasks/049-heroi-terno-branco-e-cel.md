# 049 — Herói anime: terno branco de nº 1 e sombra de anime

**Complexidade:** alta (sombreamento e textura do personagem). Pedido direto do Gabriel em 06/12: "o personagem ainda não tá com a textura que eu quero". Ele escolheu **"Terno branco de nº 1"** e **"cel de anime"**.

**Originalidade:** o traje é **original**. Nada de copiar a roupa, o emblema ou as cores de personagem do To Be Hero X.

## Objetivo
O herói passa a ter cara de série 3D de anime:
- **Traje:** jaqueta branca com detalhes dourados, forro azul-marinho, calça escura, tênis branco e emblema próprio "[1]" em dourado nas costas e no peito. É o herói mais famoso da cidade, com cara de garoto-propaganda.
- **Sombra dura de anime:** dois tons de corte seco, com a sombra numa cor própria (não cinza).
- **Contorno grosso de nanquim** e **brilho em faixa no cabelo**.
- **Dobras da roupa** pintadas como traço, no lugar do degradê realista.

## Como está hoje
- **Modelo:** é o VRoid do Gabriel, `assets/models/protagonista/protagonista.vrm` (autor Gabriel). As texturas vêm embutidas, e os materiais são MToon (`addons/Godot-MToon-Shader`).
- **Materiais de roupa:** `N00_007_03_Tops_01_CLOTH_01` (jaqueta creme, com colchetes "[ ]" ciano nas costas), `..._CLOTH_02` (forro ciano), `N00_001_02_Bottoms_01_CLOTH` (calça cargo preta, com dobras realistas em degradê) e `N00_006_01_Shoes_01_CLOTH` (tênis cinza-escuro, com um triângulo).
- **Por que não parece anime:**
  - `shadingToonyFactor` 0,05–0,35 em todos os materiais faz a sombra virar degradê suave;
  - `shadeColorFactor` branco, ou cinza 0,56 na jaqueta, deixa a sombra sem cor;
  - o contorno do próprio MToon tem 1,2 mm (o do cabelo, 0,6 mm).
- **Parâmetros do MToon nesta versão:** `_MainTex`, `_ShadeTexture`, `_Color`, `_ShadeColor`, `_ShadeToony`, `_ShadeShift`, `_RimColor`, `_RimFresnelPower`, `_RimLift`, `_RimLightingMix`, `_SphereAdd` (matcap aditivo), `_MatcapColor` e `_IndirectLightIntensity`.
  - O contorno é o `next_pass` (`mtoon_outline*.gdshader`), com `_OutlineWidth`, `_OutlineWidthMode`, `_OutlineColor` e `_OutlineColorMode`.
- **Onde o modelo entra:** `HeroVisual` (`scripts/player/hero_visual.gd`, nó `Player/Visual/Model/Hero`) instancia o `model_scene` no `_ready`. No mesmo `_ready`, cria `_white_hair` duplicando o material do cabelo (o cabelo fica branco na transformação).
  - O `hero_visual.gd` tem trabalho não commitado de outra sessão: **não edite**.

## Regras

### 1. `tools/paint_hero_suit.py` (novo)
Gerador determinístico, em Python com PIL + numpy:
- lê as texturas de cor (`baseColorTexture`) dos quatro materiais de roupa direto do `.vrm` (glTF binário);
- grava `assets/textures/hero/{tops_01,tops_02,bottoms,shoes}_{base,shade}.png`, no mesmo tamanho e com a mesma transparência das originais.

**Estilo:**
- **Preenchimento chapado:** cada região vira uma cor da paleta, sem degradê.
  - Onde a original é bem mais escura (sombra grande pintada), use um 2º tom, no máximo.
- **Dobras:**
  - tire da luminância da original os vales, isto é, a diferença entre borrões gaussianos pequeno e grande abaixo de um limiar;
  - só os mais fortes e mais longos viram traço fino e nítido (1–2 px a 2048), num tom mais escuro da cor da região;
  - na calça, poucos traços longos, não uma trama;
  - costuras, bolso, alça e fivela continuam como linhas.

**Paleta** (base / sombra no `_shade`):
| Região | Base | Sombra |
|---|---|---|
| Jaqueta (creme do CLOTH_01) | branco frio `#F4F6FB` | lavanda `#B7BEDD` |
| Debrum dourado | `#E2B33C` | `#A5772B` |
| Forro (ciano do CLOTH_02) | azul-marinho `#1C2652` | `#10163A` |
| Calça | grafite-azulado `#23273D` | `#14172A` |
| Tênis | branco `#F2F2F4`, sola azul-marinho `#1C2652` | `#B9BCCF` |

- **Debrum dourado:** fio de ~8 px a 2048 nas bordas de cada peça da jaqueta.
- **Partes cinza do CLOTH_01** (gola ou camisa por baixo): azul-marinho, como o forro.
- **Triângulo do tênis:** dourado.
- **Emblema "[1]":**
  - nas costas, os colchetes viram dourados, com o numeral "1" dourado contornado de azul-marinho entre eles, centrado na coluna, na altura das omoplatas;
  - no peito esquerdo, um "[1]" pequeno, de uns 7 cm.
  - **Calcule pela malha onde fica cada ponto em UV:** leia posições e UVs da primitiva da jaqueta no glTF. Não chute. Se o centro das costas cair numa costura de UV, desenhe o "1" das duas metades de modo que feche contínuo no 3D.
- O script imprime onde pôs cada emblema, em UV e em posição 3D.

### 2. `scripts/player/hero_look.gd` (novo, `class_name HeroLook`, `extends Node`)
- **Nó `HeroLook` em `scenes/player/player.tscn`,** filho de `Visual/Model` e **antes** de `Hero`.
  - Assim o `_ready` dele roda antes do `_ready` do `HeroVisual`, e o `_white_hair` nasce já com o visual novo.
  - **Export:** `model_scene`, o mesmo `.vrm`.
- **No `_ready`:**
  - instancia o modelo temporariamente e acha as malhas;
  - ajusta **no próprio material da malha** (`mesh.surface_get_material`, recurso compartilhado do import), e não por override, para não brigar com os overrides do `HeroVisual` (piscar de dano, Desenho, cabelo branco);
  - libera a instância.
  - O ajuste tem de ser idempotente: rodar duas vezes dá o mesmo resultado.
- **Roupa:** `_MainTex` e `_ShadeTexture` com as texturas novas, e `_ShadeColor` branco, porque a cor da sombra já está na textura `_shade`.
- **Sombra dura em todos os materiais MToon do herói:**
  - `_ShadeToony` 0,95;
  - `_ShadeShift`: −0,1 na roupa e no cabelo;
  - pele e rosto: `_ShadeShift` −0,35 e `_ShadeColor` rosado quente `#E9B7B4`. O rosto fica quase sempre claro: sombra dura feia na cara é pior que nenhuma.
- **Borda de luz:** `_RimColor` lavanda-ciano suave `#9FB6FF` a ~0,35, `_RimFresnelPower` 4, `_RimLift` 0,1 e `_RimLightingMix` 0,5.
- **Contorno** (`next_pass`):
  - largura em coordenadas de mundo: 3,2 mm na roupa e na pele, 2,2 mm no cabelo;
  - cor nanquim azulado `#11132A`, sem misturar com a luz;
  - olhos, boca, cílios e sobrancelha continuam sem contorno.
- **Cabelo:** brilho em faixa ("anel"):
  - gere `assets/textures/hero/hair_matcap.png` no `paint_hero_suit.py`: faixa clara horizontal no terço de cima e o resto preto;
  - use como `_SphereAdd`, com `_MatcapColor` ~0,35;
  - no cabelo branco da transformação, a faixa continua.
- Nada disso vale para os vilões (`toon_character.gdshader`).

### 3. Teste `tests/hero_look_test.gd` (novo)
Instancia `scenes/player/player.tscn` e confere:
- Tops, Bottoms e Shoes usam texturas de `res://assets/textures/hero/` em `_MainTex` e `_ShadeTexture`;
- todo material MToon do herói tem `_ShadeToony` ≥ 0,9;
- o contorno de roupa e pele é ≥ 3 mm e o do cabelo ≥ 2 mm; olhos e boca seguem sem contorno;
- o cabelo tem `_SphereAdd`;
- `get("_white_hair")` do `HeroVisual` também tem `_ShadeToony` ≥ 0,9 e `_SphereAdd`;
- aplicar o `HeroLook` duas vezes não muda nada.

**Não edite `tests/run_all.sh` nem `docs/GDD.md`:** outra tarefa está mexendo neles agora. O orquestrador acrescenta depois.

## Arquivos permitidos
- `tools/paint_hero_suit.py` (novo) e `assets/textures/hero/*.png` (gerados; os `.import` saem do import do Godot)
- `scripts/player/hero_look.gd` (novo)
- `scenes/player/player.tscn` (só o nó `HeroLook`)
- `tests/hero_look_test.gd` (novo)
- este briefing (seção de decisões no fim)

**Não mexa:** `scripts/player/hero_visual.gd` e os outros scripts já existentes, `project.godot`, `tests/run_all.sh`, `docs/GDD.md`, `scenes/main.tscn`, `scripts/world/**`, os shaders e o addon do MToon.

## Critérios de pronto
- `python tools/paint_hero_suit.py` roda e é determinístico: rodando duas vezes, sai o mesmo md5.
- `godot_console --headless --path . --import --quit` sem erro.
- `godot_console --headless --path . -s tests/hero_look_test.gd` passa.
- **Capturas** (o orquestrador faz): herói de frente, de costas (emblema), de perto e na luta da praça, à noite.

---

## Decisões
- O Codex (`gpt-6.2-astra`) escreveu a base do `paint_hero_suit.py`. O orquestrador fez o resto: `HeroLook`, teste e ajustes da pintura.
- **Camiseta:** fica na textura do corpo (`Body_00_SKIN`), que também passou a ser pintada. A pele continua como estava, e a camiseta cinza com estampa ciano virou azul-marinho com dobras em traço.
- **"[1]" do peito:** foi para o meio da camiseta, porque na jaqueta aberta ele ficava cortado pela lapela. O das costas é dourado com colchetes, na altura das escápulas, posicionado pela malha para fechar sobre a costura de UV.
- **Mipmaps:** o `.import` das texturas novas vem sem mipmaps, e a regra é não editar `.import`. O `HeroLook.painted_texture()` gera a cadeia na hora, uma vez por caminho, o que custa uns 0,3 s no carregamento. Sem tela (testes), fica a textura importada. A meta `source_path` guarda de onde a textura veio.
- **Cores em luz linear:** `_RimColor` e `_MatcapColor` são `source_color`, então a intensidade escala em luz linear e volta para sRGB, e o tom não muda. `rim_strength` e `hair_shine` passaram para 0,1, o mesmo brilho percebido de antes.
- **Olhos, boca, cílios e sobrancelha:** ficam sempre no claro (`_ShadeShift` −1). A sombra dura cortava a boca ao meio.

## Verificado
- `python tools/paint_hero_suit.py` determinístico (mesmo md5 nas duas rodadas, ~4 s).
- `tests/hero_look_test.gd`: 9 verificações, entre elas os detalhes do rosto sempre no claro.
- Capturas com tela: de frente, costas, três quartos, rosto, peito e na luta da praça à noite. O branco fica levemente lavanda sob a lua, de propósito.

## Revisão cruzada
O Codex estava no limite de uso, e o Gemini sem cota. A revisão foi de um subagente Claude (`godot-code-reviewer`), e o orquestrador conferiu cada achado.
- **Aceitos e corrigidos:**
  - texturas sem mipmaps (serrilhado de longe);
  - rim e matcap escalados em sRGB;
  - sombra dura cortando a boca;
  - variável local `name` escondendo `Node.name`.
- **Descartados:**
  - sombra da camiseta diferente da roupa: o material é o mesmo da pele e não dá para separar;
  - posição dos emblemas: decisão de design aceita;
  - falhas no fio dourado da gola e dourado solto: não aparecem nas capturas.
