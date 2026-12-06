# 035 — Prédios pintados

**Complexidade:** média. Amplia o `building.gdshader` e acrescenta peças em relevo no gerador da cidade. É a segunda tarefa da Fase 2 de `docs/plano-anime.md`; a primeira foi a 032, o chão.

## Objetivo
As fachadas deixam de ser parede lisa com grade uniforme de janelas e ganham **pintura de fundo de anime**. Tudo nasce no shader, em coordenadas de mundo e **sem arquivos de textura**, como no chão.

| O quê | Como fica |
|---|---|
| Janelas | Colunas inteiras centradas na face, sem janela cortada na quina. Moldura fina e peitoril claro |
| Janelas apagadas | Vidro com reflexo diagonal, cortina dos lados, persiana meio baixada ou vidro escuro |
| Janelas acesas | Luz quente ou fria (de TV), algumas vistas através da cortina ou da persiana |
| Andares | Friso em cada andar: aresta clara em cima e sombra pintada embaixo |
| Painéis | Tom que varia um pouco por par de colunas, com junta fina entre os painéis |
| Sujeira | Escorrida sob as janelas e descendo da cobertura, mais um manchado largo |
| Base | Escurecimento pintado nos primeiros metros, no lugar da oclusão de ambiente. A fachada clareia de leve para cima |
| Relevo | Aparelhos de ar-condicionado sob algumas janelas; varandas em alguns prédios |

## Como está hoje
- **`shaders/building.gdshader`** (70 linhas):
  - cel shading de 3 faixas, copiado do toon;
  - grade de janelas em coordenadas de mundo: `along` = z na face ±x, x na face ±z; linhas a partir de `base_height`;
  - `lit_ratio` sorteia as acesas pela célula;
  - de longe, a grade vira média (`blur` por `fwidth`);
  - na Silhueta, papel claro com o cinza da cor.
  - A grade começa em `along = 0` do mundo: a janela da quina sai cortada.
- **`tools/build_hero_city.gd`:** `_building_material(color, lit_ratio, cell, base)` cria o material, guardado em cache pela chave. Ele é usado em três lugares:
  - `_build_blocks`: os 8 `CORNER_LOTS`, com `base = minf(6.8, height)` e célula (2,4, 3,2). As lojas (`_build_face`) ficam abaixo da base;
  - `_build_outskirts`: a fileira de prédios das quatro bordas, com `base` 5,0 e célula (2,4, 3,2);
  - `_build_outskirts`: o horizonte (`Skyline`), com `base` 0 e célula (3,2, 4,2).
- **Malha:** cada prédio é o `BoxMesh` 1×1×1 compartilhado, escalado pelo tamanho e girado só em múltiplos de 90° em Y.
- A cena `HeroCity` está na origem de `main.tscn`.

## Regras

### 1. Grade de janelas alinhada à face (shader e gerador usam a mesma conta)
Para cada face de parede do prédio:
- **Eixo `along`:** z do mundo se a normal da face for ±x; x do mundo se for ±z.
- **Extensão da face `[a0, a1]`:** o AABB de mundo da caixa nesse eixo. No vertex, use o centro `MODEL_MATRIX[3].xyz` e as meias-extensões `0.5 * (abs(M[0].x) + abs(M[1].x) + abs(M[2].x))`, e o mesmo para z.
- **Topo:** `top` = o y de mundo do topo da caixa.
- **Colunas:**
  - `n = max(0, floor((a1 − a0 − 2·edge_margin) / cell.x))`;
  - a primeira começa em `a0 + (a1 − a0 − n·cell.x) / 2`;
  - a coluna `k` tem centro em `início + (k + 0,5)·cell.x`.
  - Assim a grade fica centrada e simétrica, igual em qualquer rotação.
- **Linhas:** `m = max(0, floor((top − top_margin − base_height) / cell.y))`. A linha `r` vai de `base + r·cell.y` a `base + (r + 1)·cell.y`.
- **Janela:** ocupa `window_fill` da célula, centrada.
- **Uniforms novos:** `edge_margin` (0,6 m) e `top_margin` (0,8 m).
- **Fora das colunas e linhas** só há parede, ainda com friso e sujeira.
- **Semente por prédio:** o hash das janelas usa (k, r), a normal da face e o centro do prédio. Dois prédios iguais não repetem o mesmo padrão.

### 2. Detalhes da fachada (shader)
Só nas faces de parede (`abs(normal.y) < 0.5`). Cada camada tem um uniform de força, para ajuste fino.

| Camada | Uniforms (padrão sugerido) | Regra |
|---|---|---|
| Friso de andar | `ledge_height` 0,22 m · `ledge_light` 0,22 · `ledge_shadow` 0,25 | Em cada linha de andar `base + r·cell.y`, `r` de 0 a `m`, em toda a largura da face. Em cima, aresta clara de ~0,05 m; no resto, faixa um pouco mais escura; embaixo, sombra suave de ~0,35 m |
| Painéis | `panel_variation` 0,04 | Tom ± por par de colunas (hash). Junta fina e escura entre os pares, acima da base |
| Moldura e peitoril | — | Moldura escura fina em volta do vidro; peitoril claro logo abaixo |
| Escorrido das janelas | `grime_strength` 0,30 · `grime_length` 1,6 m | Do peitoril para baixo, com largura ~70% da janela e borda ondulada por ruído. Fica mais fraco com a distância e tem comprimento sorteado por janela. Pode passar por cima do friso de baixo |
| Escorrido da cobertura | `roof_grime` 0,22 · `roof_grime_length` 6,0 m | Faixas verticais irregulares (ruído alongado em y) que descem do `top` e somem até o comprimento sorteado |
| Manchado largo | `mottle_strength` 0,07 · `mottle_scale` 5,0 m | Multiplica a cor por 1 ± força |
| Base e altura | `base_shade` 0,35 · `base_shade_height` 2,5 m · `height_light` 0,10 | Escurece até `base_shade` junto do chão (y de baixo da caixa), com transição suave. A fachada clareia `height_light` do pé ao topo |

**Janelas apagadas**, sorteadas por janela:
- **Cortina** (`curtain_ratio` 0,30): dois panos laterais, cada um com 25 a 40% da largura, na cor entre `curtain_a` e `curtain_b`, apagada e mais clara que o vidro. O meio continua vidro.
- **Persiana** (`blind_ratio` 0,25): lâminas horizontais de ~0,12 m, em `blind_color`, descendo do alto até uma altura sorteada.
- **Vidro:** o resto. Metade delas tem uma faixa diagonal clara de reflexo, no estilo anime.

**Janelas acesas:**
- `lit_cool_ratio` 0,25 delas usam `lit_cool_color` (azulado, luz de TV); as outras usam `lit_color`.
- Cortina e persiana também saem nas acesas, com o mesmo sorteio. A luz aparece mais fraca e tingida através do pano, e as lâminas da persiana ficam escuras sobre a luz.

**Ao longe:**
- os detalhes finos (lâminas, moldura, junta, borda do escorrido) se misturam à média por `fwidth`, sem cintilar;
- a grade continua virando média, como hoje.
- Mantenha as transições com borda filtrada (smoothstep pela largura do pixel), e não `step` puro.

**Silhueta:** papel claro como hoje, a partir da cor base mais a máscara de vidro. **Sem** sujeira, cortina ou persiana: o papel fica limpo para os personagens pretos.

**Luz:** mantenha o `light()` e a emissão de hoje (`cor * shadow_tint`, mais a luz das janelas acesas).

**Ruído:**
- copie `hash` e `value_noise` do `painted_surface.gdshader`, o hash deslocado da origem;
- não mexa no `painted_surface.gdshader`;
- sem textura de ruído.

### 3. Relevo no gerador (`tools/build_hero_city.gd`)
**Onde:** nos `CORNER_LOTS`, só nas faces voltadas para a rua (o mesmo teste `_in_any_lot` de `_build_face`), e na fileira das bordas, só na face virada para dentro da cidade. O horizonte fica sem relevo.

**Ar-condicionado:**
- em ~12% das janelas da grade da regra 1;
- caixa de 0,9 × 0,55 × 0,5 m (largura, altura, profundidade) em `AC_COLOR` (cinza claro, ~(0,52, 0,55, 0,60));
- fica na parede entre o friso e o peitoril, deslocada para um lado da janela, encostada na parede e saindo para fora.

**Varandas:**
- em ~35% dos prédios, numa coluna sim e outra não, da linha 1 para cima;
- laje de `0,85·cell.x` × 0,14 × 0,9 m no nível do andar, mais um peitoril maciço de 0,95 m de altura na frente e nos dois lados;
- material: concreto pintado (`_surface(SURFACE_CONCRETE, cor do prédio clareada ~0,12)`).

**Uma `MultiMeshInstance3D` por grupo, não um nó por peça:**
- `AirConditioners`: uma em `Blocks` e uma em cada moldura das bordas;
- `Balconies`: uma em cada prédio com varanda.
- As instâncias usam o `BoxMesh` unitário, escalado pela transformação da instância, nas coordenadas do pai.

**Sem colisão:** é decoração, e sai no máximo 0,9 m da parede.

**A conta das colunas e linhas** tem de ser **a mesma** da regra 1: centrada na face, com `edge_margin`, `top_margin`, `base` e `cell` do material daquele prédio. Uma função `_window_grid(...)` compartilhada no gerador.

### 4. Teste `tests/painted_buildings_test.gd` (+ entrada em `tests/run_all.sh`)
- **Materiais:** todo `Building` e `Skyline` usa o `building.gdshader`, e o código dele tem `edge_margin`, `curtain_ratio`, `blind_ratio`, `grime_strength`, `silhouette_mode` e `fwidth`.
- **Ar-condicionado:**
  - `Blocks/AirConditioners` é `MultiMeshInstance3D` com instâncias, e cada moldura das bordas tem o seu;
  - cada instância fica encostada numa face de prédio voltada para a rua, a até 0,6 m da parede, acima de `base` e abaixo de `top − top_margin`;
  - a posição ao longo da face cai dentro de uma coluna válida, pela mesma conta da regra 1, refeita no teste.
- **Varandas:** existe ao menos uma `Balconies`, e as instâncias ficam dentro da largura da face.
- **Sem nó solto:** nenhum `MeshInstance3D` chamado `AirConditioner*` ou `Balcony*`.

### 5. Documentação
- `docs/GDD.md`, seção 5 (Direção de arte): uma frase sobre as fachadas pintadas.
- `docs/plano-anime.md`: status da Fase 2.

## Arquivos permitidos
- `shaders/building.gdshader`
- `tools/build_hero_city.gd`
- `scenes/world/hero_city.tscn` (regenerada pelo gerador)
- `tests/painted_buildings_test.gd` (novo) e `tests/run_all.sh`
- `docs/GDD.md`, `docs/plano-anime.md` e este briefing

**Não mexa:** `toon.gdshader`, `painted_surface.gdshader`, nem nos arquivos em andamento de outras sessões (`project.godot`, `scripts/**`, `tests/survival_test.gd`, `data/materials/hit_flash.tres` e `windup.tres`).

## Critérios de pronto
- `godot_console --headless --path . --import --quit` sem erro de shader.
- `godot_console --headless --path . -s tools/build_hero_city.gd` regenera a cidade.
- `sh tests/run_all.sh` verde, com o teste novo.
- **Capturas:** quina, fachada de perto, de baixo para cima, periferia e visão alta:
  - nenhuma janela cortada na quina;
  - de longe, sem cintilação nem moiré;
  - o ar-condicionado e a varanda batem com a grade;
  - a Silhueta continua papel limpo.

## Como foi feito
- **Implementação:** o orquestrador escreveu o shader, o gerador e o teste, porque o Codex estava sem uso até as 2:33.
- **Revisão:** o Codex estava sem uso. Revisaram um subagente Claude (`godot-shader-author`), que conferiu as médias de perto e de longe por Monte Carlo, e o Gemini 4 Hydrogen. Ver "Decisões depois da revisão".

## Decisões depois das capturas
- **Parede à noite:** com os valores sugeridos, a fachada continuava lisa, porque a parede noturna fica perto de 0,1 e uma linha clara de 5 cm some nela.
  - A cornija passou a ser uma **faixa clara** de 22 cm, com aresta mais clara em cima e sombra embaixo: `ledge_light` 0,45 e `ledge_shadow` 0,35.
  - A sujeira subiu para `grime_strength` 0,6 e `roof_grime` 0,4; o manchado, para 0,10; a luz de altura, para 0,18; a variação dos painéis, para 0,06.
- **Divisão exata:** a conta das colunas e linhas leva uma folga de 0,001 no shader, no gerador e no teste. Dois lotes dão divisão exata (face de 30 m: 12 colunas; prédio de 46 m: 12 linhas). Sem a folga, o float32 da GPU e o float64 do GDScript podem discordar em uma coluna.
- **MultiMesh no headless:** o gerador roda com `--headless`, em que o `set_instance_transform` não guarda nada (servidor de render de mentira). A cena saía com o `MultiMesh` sem instâncias. O gerador monta o `buffer` à mão, e o teste lê esse buffer.
- **Quinas da periferia:** as pontas de cada fileira da borda ficam atrás da fileira vizinha. O teste pegou ar-condicionado e varanda nascendo dentro do outro prédio. Na borda, o relevo para em |x| = `CITY`.
- **Letreiro vertical:** na fileira da borda com letreiro vertical no meio, a coluna central fica sem relevo.
- **Relevo a partir da linha 1:** os canos dos fundos das lojas sobem até 7 m. Começar acima evita cruzar com eles.
- **Custo:** medido a 1080p sem vsync, nas vistas da quina, alta e fachada: 3,2 a 4,2 ms por quadro com o shader novo ou o antigo, diferença dentro do ruído.

## Decisões depois da revisão
**Aceitos e corrigidos:**
- **Cornija cintilando:** o friso usava a linha *de cima* (`ceil`), e a aresta clara só era filtrada de um lado. A cornija pulava conforme a câmera andava. Agora usa a linha mais próxima, e de longe cada termo vira a média por andar. A lâmina da persiana tinha o mesmo defeito na volta do `fract`: a fase foi deslocada.
- **Média de longe diferente da de perto:**
  - escorrido 3x mais forte de longe e cobertura mais fraca;
  - a média do vidro ignorava persiana e moldura;
  - a luz das acesas brilhava ~15% a mais.
  - Os valores de longe agora saem das médias medidas, e a fachada não muda de tom ao se afastar. Conferido em 6 distâncias.
- **Varanda colada no letreiro vertical:** com número par de colunas, as duas centrais ficavam a 5 cm dele. Agora ficam livres as colunas a menos de uma célula do meio.
- **Sorteio:**
  - a semente de cada prédio virou `vec2`, porque o escalar repetia o padrão de outro prédio deslocado na diagonal;
  - a cortina, a persiana e o reflexo passaram a usar a face;
  - a cor da cortina tem hash próprio e não acompanha mais a temperatura da luz.
- **Borda do escorrido:** era reta; agora a largura ondula ao descer.
- **Degrau da base:** o tom dos painéis cortava seco em `base_height`; agora a borda é filtrada.
- **Comprimento zero:** `grime_length`, `roof_grime_length` e `base_shade_height` iguais a 0 davam divisão por zero.
- **Quinas internas da periferia:** o limite passou a `CITY − 1`, para a varanda de uma fileira não alcançar a da outra.
- **Teste:**
  - a checagem das varandas passava sem nenhuma peça lida; agora exige peças e buffer completo;
  - a posição era conferida só pela célula inteira; agora é exata em relação ao centro da coluna e à linha do andar, e conferi que ela falha com uma altura errada;
  - a fórmula da grade é procurada no código do shader.

**Rejeitados:**
- **Persiana acesa "invertida"** (faixa clara, fresta escura): nas capturas, ela lê bem como persiana.
- **Cortina acesa clara demais:** nas capturas há contraste com o vão do meio.
- **Cornija clara em vez de escura:** decisão das capturas, acima.
- **Borda da grade sem filtro de longe:** é uma aresta reta e estável, como a de uma geometria.
- **Sombra do ar-condicionado:** custo desprezível, um nó só.

## Como testar à mão
- Rode o jogo e olhe os prédios da praça de perto e de longe, girando a câmera.
- Troque para a Silhueta e para um estilo 2D e veja se a leitura continua boa.
