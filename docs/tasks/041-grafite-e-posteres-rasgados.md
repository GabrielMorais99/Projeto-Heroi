# 041 — Grafite e pôsteres rasgados

**Complexidade:** alta (dois shaders novos com SDF). Última tarefa da Fase 2 de `docs/plano-anime.md`, depois do chão (032), dos prédios (035) e dos telhados e muros (039).

## Objetivo
A cidade ganha marcas de uso:
- **pôsteres rasgados** nas colunas da Rua das Bancas e em parte dos muros de cartazes, com a camada antiga aparecendo por baixo;
- **grafite próprio** nas paredes de fundo, nas casas de máquinas dos telhados e no avesso dos cenários d'Os Fundos.

Tudo é desenhado no shader, sem textura e sem baixar arquivos. O grafite não tem letra legível: são letras inventadas, num "alfabeto" de traços, no estilo de grafite de fundo de anime (letras de bolha com contorno, sombra 3D, respingo e escorrido). Nada copiado do anime.

## Como está hoje
- **Colunas de cartazes** (`_build_poster_column`):
  - tambor `INK` com 12 `PosterPanel` em volta;
  - cada `PosterPanel` tem 2 `Print` (0,61 × 1,4 m).
- **`_build_print`:** cria um grupo `Print` com:
  - `Paper`, caixa de 2 cm, face da frente em z = 0,01;
  - `Masthead` (frente em z ≈ 0,016), `Text` (Label3D em z = 0,019) e `Rule`.
- **Muro de cartazes** (`_build_poster_wall`): 10 `Print` (2,12 × 1,49 m) na frente.
- **Vão de fundos** (`_build_back`), eixos locais: +X ao longo da parede, +Z para a rua, parede em z = 0. Ocupado assim:
  - `ServiceDoor` em x = −half·0,5 (±0,5), y de 0 a 2,2;
  - `AirUnit` em x = half·0,6 (±0,45), y de 2,55 a 3,25;
  - `Pipe` em x = half;
  - `LitWindow` em y ≈ 4,05–4,75;
  - `Crate` no chão.
- **Casa de máquinas** (`RoofHouse`, uma das quatro opções de `_build_roof`): caixa de (size.x·0,4, 2,6, size.y·0,4), de concreto pintado desde a 039.
- **Cenário falso d'Os Fundos** (`_build_set_wall`):
  - compensado de 0,30 m, com a face de trás em z = −0,15;
  - montantes `BackStud` em x = ±1,12 e ±3,35;
  - texto "CENÁRIO NN" em x ∈ [−1,5, 1,5], y ≈ 1,8–2,2;
  - escoras saindo de x = ±2,95.
- **Iluminação dos shaders de cenário** (`toon.gdshader`, `building.gdshader`):
  - `EMISSION = cor * shadow_tint` e luz em 3 degraus no `light()`;
  - na Silhueta (`global uniform float silhouette_mode`), papel liso.

## Regras

### 1. `shaders/torn_poster.gdshader` (novo)
Quad por cima de um cartaz. Fora do rasgo, `ALPHA` = 0 e o cartaz de baixo aparece inteiro.

- **Render:** `blend_mix`, `cull_back`, `ambient_light_disabled`, `specular_disabled`, sem escrever profundidade.
- **Luz:** a mesma do `building.gdshader`, copiada (não usar include e não mexer no `toon.gdshader`):
  - `EMISSION = cor * shadow_tint`;
  - `ALBEDO = cor`;
  - `light()` em 3 degraus;
  - `shadow_tint` padrão (0,50, 0,55, 0,64).
- **Medidas e semente:**
  - tamanho em metros: `vec2(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz))`, num varying `flat`;
  - semente: hash da origem do `MODEL_MATRIX`. Um só material serve todos os cartazes.
- **Ponto local:** `p = (UV − 0,5) · tamanho`, com y para cima.
- **Tipos de rasgo,** sorteados pela semente:
  - quina arrancada (uma das 4);
  - faixa de baixo arrancada;
  - faixa diagonal no meio;
  - lateral arrancada.
  - Cada tipo dá um campo `t(p)`, negativo dentro do rasgo. A profundidade é sorteada entre 20% e 55% do lado menor.
- **Borda irregular:**
  - `t += ruído`, com amplitude `tear_rough` 0,035 m;
  - duas oitavas de value noise, de períodos ~0,08 m e ~0,025 m.
- **Camadas, de fora para dentro:**
  - **fibra branca:** faixa de `tear_edge` 0,018 m do lado de fora do rasgo (`0 ≤ t < tear_edge`), cor `fiber_color` (0,93, 0,90, 0,82). É o verso de papel do cartaz rasgado;
  - **sombra fina:** escurece em 25% o lado de dentro, nos primeiros 0,02 m;
  - **cartaz antigo:** uma de três cores de `old_a`, `old_b` e `old_c` (vermelho desbotado, papel amarelado e azul desbotado), sorteada pela semente. Tem um "cabeçalho" escuro e 2–3 linhas, deslocados em relação ao cartaz novo, para não alinhar;
  - **fundo nu** (só nos tipos quina e diagonal, onde `t < −profundidade·0,6`): `bare_color` (o `INK` da coluna), com a sua própria fibra branca na borda.
- **Antisserrilhado:** cobertura por `fwidth` de `t`, sem cintilar ao longe. Os detalhes finos (linhas do cartaz antigo e oitava fina do ruído) somem com `fade()` quando o pixel fica maior que eles, como no `building.gdshader`.
- **Silhueta:** `discard`. O cartaz volta a ser papel liso.

### 2. `shaders/graffiti.gdshader` (novo)
Quad na parede, com a mesma luz, a mesma semente e a mesma medida da regra 1. Fora da tinta, `ALPHA` = 0.

- **Uniform `kind`:**
  - 0 = **peça** (letras de bolha);
  - 1 = **tag** (traço fino de uma cor).
- **Letras:** área de cima do quad, com altura `H` = 62% da altura do quad (peça) ou 45% (tag). O resto é para o escorrido.
  - `n = clamp(floor(largura / (H · 0,6)), 2, 6)` letras, com avanço de 0,85 da largura da letra, para as bolhas encostarem.
  - Por letra, sorteados pela semente:
    - um padrão entre 11;
    - inclinação de ±0,12 rad;
    - pulo vertical de ±8% de H;
    - escala de 0,9 a 1,1.
  - Os padrões são uniões de até 3 cápsulas, em coordenadas normalizadas da célula (x de −0,5 a 0,5, y de 0 a 1):
    - I, L, O (anel), A, Z, E, T, N, V, H, K.
  - Raio do traço: 16% de H na peça, 0,035 m na tag.
- **Peça,** de trás para a frente:
  - **halo claro:** `halo_color`, de `outline_width` até `outline_width + halo_width` (0,05 e 0,05 m);
  - **sombra 3D:** a mesma SDF deslocada por (0,07, −0,07) m, em `outline_color`;
  - **contorno:** `outline_color`, até `outline_width`;
  - **miolo:** degradê vertical de `fill_a` para `fill_b`, com um brilho branco curto na parte de cima de cada letra.
- **Tag:**
  - só o traço, em `fill_a`;
  - mais um sublinhado em arco, que sai da última letra.
- **Escorrido:**
  - cada letra tem 60% de chance de escorrer, a partir de um ponto do pé dela, que é uma tabela por padrão (onde o traço toca a base), girado junto com a letra;
  - é um filete de 0,022 m que desce de 0,1 a `drip_length` (0,45 m), com uma gota de 0,035 m na ponta;
  - cor do miolo, por cima do contorno.
- **Desgaste:** `ALPHA *= 1 − wear · máscara`. A máscara é value noise largo, `wear` 0,25, e a tinta parece velha em partes.
- **Antisserrilhado:** cobertura por `fwidth` da SDF.
- **Silhueta:** `discard`.
- **Uniforms de cor:** `fill_a`, `fill_b`, `outline_color`, `halo_color` e `shadow_tint`.
  - O gerador cria poucas paletas, com cache em `_materials` como `_paint`/`_surface`.
  - A variedade de forma vem da semente.

### 3. Gerador (`tools/build_hero_city.gd`)
- **Sorteio próprio:** `_graffiti_rng`, com semente fixa (por exemplo 20261207), como o `_relief_rng` da 035.
  - **Não use `_rng`:** um sorteio a mais nele muda o resto da cidade.
- **Pôster rasgado:** quad `Tear` filho do grupo `Print`, em z = 0,026 (na frente do `Text`), do tamanho do papel e com o material único da regra 1.
  - colunas: 35% dos `Print`;
  - muros de cartazes: 20%;
  - bancas: nenhum.
- **Grafite nos vãos de fundos** (`_build_back`): quad `Graffiti` em z = 0,015.
  - Área livre:
    - x de `−half·0,5 + 0,65` a `half − 0,21`;
    - y de 0,75 a 2,4.
  - Largura `min(área, 2,4)`, centrada na área livre. Altura 1,5 (peça) ou 1,1 (tag).
  - Pule se a área tiver menos de 1,2 m.
  - Chance de 55%. Destes, 70% são peça e 30% são tag.
- **Casa de máquinas:** um `Graffiti` (peça) numa das 4 faces, sorteada.
  - Fica a 0,015 m da face, com base 0,5 m acima da laje.
  - Largura `min(face − 1,0, 4,0)` e altura 1,6.
- **Cenário falso:** um `Graffiti` no avesso, num dos vãos laterais entre montantes, de lado sorteado:
  - centro em x = ±2,24, y = 1,25 e z = −0,165;
  - girado PI no eixo Y;
  - largura 1,8 e altura 1,3;
  - 60% peça.
- **Paletas** (peça: `fill_a`, `fill_b`, `outline_color`, `halo_color`): 4 a 5, saturadas e próprias (por exemplo, rosa e laranja, ciano e verde-limão, amarelo e vermelho, violeta e azul), com contorno quase preto e halo claro. Tag: 2 cores (branco sujo e ciano, por exemplo).
- O resto da cidade não muda: mesmos nós, mesmas posições e mesmo `_rng`.

### 4. Teste `tests/graffiti_test.gd` (+ entrada em `tests/run_all.sh`)
- **Rasgos:**
  - todo `Tear` usa o `torn_poster.gdshader`, é filho de um `Print` e tem a escala igual ao `Paper` irmão (x e y);
  - fica na frente do `Text` (z maior);
  - as colunas têm de 25% a 45% dos `Print` rasgados.
- **Grafite:**
  - todo `Graffiti` usa o `graffiti.gdshader`, com `kind` 0 ou 1;
  - nos vãos de fundos, o retângulo do quad não cruza o `ServiceDoor`, o `AirUnit` nem o `Pipe` do mesmo vão, e fica entre 0,005 e 0,03 m na frente da parede;
  - há `Graffiti` nos três lugares: vãos, casas de máquinas e cenários.
- **Shaders:** os dois têm `silhouette_mode` com `discard`, `fwidth` e `light()`.
- **O resto da cidade não mudou:** o número de nós que não são `Tear` nem `Graffiti` é o mesmo de antes da tarefa: **6175**, contando a raiz, depois da 039.
  - Hoje há 32 vãos de fundos (`ServiceDoor`), 3 `RoofHouse`, 7 `FalseFront`, 96 `Print` em colunas e 80 em muros de cartazes.

### 5. Documentação
- `docs/GDD.md`, seção 5: na frase das texturas pintadas, acrescentar grafite e pôsteres rasgados.
- `docs/plano-anime.md`: Fase 2 feita.

## Arquivos permitidos
- `shaders/torn_poster.gdshader` e `shaders/graffiti.gdshader` (novos)
- `tools/build_hero_city.gd` e `scenes/world/hero_city.tscn` (regenerada)
- `tests/graffiti_test.gd` (novo) e `tests/run_all.sh` (só acrescentar `graffiti_test` na lista)
- `docs/GDD.md`, `docs/plano-anime.md` e este briefing

**Não mexa:** `toon.gdshader`, `building.gdshader`, `painted_surface.gdshader`, nem nos arquivos em andamento de outras sessões (`scripts/**`, `data/enemies/**`, `data/materials/enemies/**`, `scenes/enemies/**`, `project.godot`, `tests/survival_test.gd`, `tools/build_enemy_villains.gd`, `docs/tasks/040-*`).

## Critérios de pronto
- `godot_console --headless --path . -s tools/build_hero_city.gd` regenera a cidade.
- O teste novo, o `painted_buildings_test` e o `painted_roofs_test` passam.
- A suíte completa passa numa cópia limpa (HEAD + só estes arquivos).
- **Capturas:**
  - coluna de perto e de longe;
  - muro de cartazes;
  - vão de fundos com grafite;
  - telhado com casa de máquinas;
  - avesso do cenário;
  - Silhueta.
- **Na captura:** rasgo com fibra branca, grafite legível como grafite (não como borrão), nada cintilando de longe e Silhueta lisa.

## Decisões do orquestrador
- **Implementação:** feita pelo orquestrador (shaders, gerador e teste), porque o Codex estava no limite de uso e o Gemini sem cota.
- **Letras:** os 11 padrões de traço lembram letras latinas (I, L, O, A, Z, F, T, N, V, H, K). Sorteadas, formam tags sem sentido ("TIK", "HLZ"), como grafite de verdade, e nenhuma palavra é escrita de propósito.
- **Brilho:** sai da SDF da sombra. Ela é a letra lida no vizinho de cima e da esquerda; onde ele cai fora da letra, a borda de cima e da esquerda está perto. Assim o brilho é um filete só nessa borda, e não um contorno inteiro (que parecia tubo de neon).
- **Rasgo em faixa diagonal:** o miolo nu tem meia largura de 0,15 da profundidade (0,6 só na quina). Com 0,6 na faixa, o fundo nu aparecia em furos soltos.
- **Sem sombra:** `Tear` e `Graffiti` têm `cast_shadow` desligado, porque são tinta e papel, não volume.
- **Névoa e respingos do spray:** névoa leve em volta do halo e respingos finos que somem ao longe (com `fade`).
- **Tag:** escorre com metade da chance da peça e tem filete mais fino (1,6 cm, gota de 2,6 cm). O traço da tag é fino, e o escorrido da peça, colocado nele, parecia mais grosso que a própria letra.

## Revisão
O Codex (`gpt-6.2-astra`, high) revisou. O Gemini estava sem cota e depois sobrecarregado (503), e o revisor Claude parou junto com a sessão.

**Aceitos:**
1. **Borda do rasgo:** a cobertura usava a derivada de `p`, mas o ruído deixa o gradiente do campo maior que 1, e a fibra podia piscar. Agora a cobertura usa `fwidth(tt)` (e `fwidth(t_deep)`), e as oitavas de 8 e 6 cm somem com `fade` ao longe.
2. **Traços finos:** o escorrido e a tag usavam `smoothstep` de uma borda só, o que dava 66% de opacidade para 22% de cobertura com pixel de 10 cm. Agora guardam a distância ao esqueleto, e a cobertura é a área do traço no pixel, com `band`.
3. **Anel do O:** usava o menor semieixo nos dois eixos e engrossava em célula estreita. Virou a distância aproximada à elipse.
4. **Topo da peça:** o pulo e a escala das letras podiam passar do topo do quad. Agora há uma folga de 14% da altura das letras.
5. **Sublinhado da tag:** a ponta caía na borda do quad. Agora a tag guarda 0,1 m.
6. **Teste:**
   - o cenário falso confere posição, vão, giro e um grafite por cenário;
   - a casa de máquinas confere a base exata e se é peça;
   - os fundos conferem também janelinha, caixa e pegável;
   - a Silhueta procura o `discard` dentro do bloco;
   - o `fwidth` não pode estar só em comentário.

**Recusado:** igualar o escorrido da tag ao da peça (ver as decisões acima).
