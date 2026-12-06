# 030 — Contorno do cenário

**Complexidade:** alta (shader de tela que lê profundidade e normais, perspectiva e ortográfica). Última parte da Fase 1 de `docs/plano-anime.md`.

## Objetivo
O cenário ganha **traço de desenho**, como fundo de anime. Os traços aparecem:
- nas silhuetas dos prédios contra o céu;
- nas quinas das caixas, do palco, das escadas e dos postes;
- nas bordas de letreiros e bandeirolas.

Como o traço se comporta:
- **largura:** grosso perto e fino longe;
- **distância:** some na névoa;
- **personagens:** continuam com o contorno próprio (casca invertida em `shaders/outline.gdshader`), que fica mais forte que o do cenário.

## Como está hoje
- **Renderizador:** Forward+ (padrão do `project.godot`), com MSAA 3D 2x. Dá para ler `hint_depth_texture` e `hint_normal_roughness_texture` num shader `spatial`.
- **Personagens:** têm contorno por casca invertida (`next_pass` com `outline.gdshader`, largura de 0,008 a 0,03 m). A global `outline_scale` vale 1,6 no 2D.
- **Cenário:**
  - toons `shaders/toon.gdshader` e `shaders/building.gdshader`, em geral caixas;
  - as janelas dos prédios são procedurais (superfície plana);
  - a pintura de chão são peças finas 1–2 cm acima do piso.
- **Atmosfera:** `scripts/world/atmosphere.gd`, com névoa de profundidade de 25 a 150 m.
- **Câmera:** `scripts/player/camera_rig.gd`.
  - No 3D, perspectiva.
  - No 2D, **ortográfica**, longe do herói, com o filtro de estilo por cima numa `CanvasLayer` (`scripts/world/dimension.gd`).
  - Vários estilos 2D já desenham borda própria sobre a cor da tela.
- **Página de quadrinho:** tem um `SubViewport` que mostra o mesmo mundo 3D.

## Regras

### 1. Dados
Novo `Resource`: `scripts/world/outline_settings.gd` (`class_name OutlineSettings`). Instância em `data/world/world_outline.tres`. Use `@export`, comentário curto e `@export_range` onde fizer sentido.

**Cor**
- `line_color`: ≈ `#16112a`, um violeta quase preto, para combinar com a noite.
- `opacity`: ≈ 0,85.
- `silhouette_line_color`: tom de "lápis" sobre o papel do estilo Silhueta, ≈ `#6b6499`. No Silhueta o cenário é papel claro e os personagens são pretos; o traço do cenário não pode competir com eles.

**Largura**
- `width_near_px` ≈ 2,0 até `width_near_distance` ≈ 8 m.
- `width_far_px` ≈ 1,0 a partir de `width_far_distance` ≈ 45 m.
- Os valores em px valem para uma tela de 1080 de altura (`reference_height` = 1080) e escalam com a altura real do viewport.

**Sumir ao longe**
- `fade_begin` ≈ 60 m e `fade_end` ≈ 140 m. Depois disso não há traço, porque a névoa já separa os planos.

**Sensibilidade**
- `depth_sensitivity`: perspectiva, razão relativa de profundidade (veja a seção 2), ≈ 0,04.
- `ortho_depth_threshold`: ortográfica, em metros, ≈ 0,4.
- `crease_angle_deg`: ângulo de quina para o traço de normal, ≈ 40.

**2D**
- `enabled_in_2d`: padrão `false`. Os filtros 2D já desenham a própria borda; o orquestrador vai comparar por captura de tela com `true`.

### 2. Shader `shaders/world_outline.gdshader`
`shader_type spatial`. É um quadro de tela cheia desenhado no passe transparente.

**render_mode:** `unshaded, fog_disabled, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled`.

**Vértice:** `POSITION = vec4(VERTEX.xy, 1.0, 1.0);`. O Godot 4.3+ usa Z reverso; `QuadMesh` de 2 × 2.

**Texturas:** `hint_depth_texture` e `hint_normal_roughness_texture`, ambas com `filter_nearest`.

**Profundidade linear de cada amostra:**
- `ndc = vec3(uv * 2.0 - 1.0, depth)`, `view = INV_PROJECTION_MATRIX * vec4(ndc, 1.0)` e `z = -view.z / view.w`.
- Isso serve para perspectiva **e** ortográfica.
- É ortográfica se `PROJECTION_MATRIX[3][3] == 1.0`.

**Traço de profundidade:** cruz de 4 vizinhos a `w` px, com o laplaciano de uma grandeza **linear no espaço de tela para planos**:
- na perspectiva, `q = 1.0 / z` (piso visto de raspão **não** desenha linha);
- na ortográfica, `q = z`.

O traço fica **só do lado mais perto** da descontinuidade, para o contorno pertencer ao objeto da frente e não engrossar o fundo:
- **perspectiva:** `edge = smoothstep(s, 2.0 * s, -(Σq_viz − 4·q_c) / (4·q_c))`, com `s = depth_sensitivity`;
- **ortográfica:** `edge = smoothstep(t, 2.0 * t, (Σz_viz − 4·z_c) / 4)`, com `t = ortho_depth_threshold`.

**Traço de normal:**
- normal da amostra: `normalize(tex.xyz * 2.0 - 1.0)`, em espaço de visão;
- `crease = 1 − min(dot(n_c, n_viz))` nos 4 vizinhos a `max(1.0, w * 0.5)` px;
- `edge_n = smoothstep(c, c + 0.15, crease)`, com `c = 1 − cos(crease_angle)`;
- **ignore** o traço de normal quando o centro ou o vizinho for céu.

**Céu:**
- profundidade bruta ≈ 0, ou `z` maior que `fade_end`;
- o céu não recebe traço, mas pode ser o "fundo" que gera o traço no prédio da frente.

**Largura:** `w = mix(width_near_px, width_far_px, smoothstep(width_near_distance, width_far_distance, z_c)) * VIEWPORT_SIZE.y / reference_height`.

**Opacidade:** `max(edge, edge_n) * opacity * (1 − smoothstep(fade_begin, fade_end, z_c))`.

**Cor:**
- `ALBEDO = line_color`;
- no estilo Silhueta (`global uniform float silhouette_mode`, já existe), `silhouette_line_color`;
- `ALPHA` = opacidade.

**Restrições:**
- Nada de `global uniform` novo: isso exigiria mexer no `project.godot`.
- Nada de texturas de arquivo.

### 3. Nó `scripts/world/world_outline.gd`
`class_name WorldOutline extends MeshInstance3D`, com `@export var settings: OutlineSettings`.

**No `_ready`:**
- cria o `QuadMesh` 2 × 2 e o `ShaderMaterial` com os uniforms dos dados;
- `material.render_priority` = `Material.RENDER_PRIORITY_MIN`: o traço é desenhado **antes** dos outros transparentes, e os efeitos translúcidos (fantasmas, anéis do estalo) ficam por cima dele;
- `cast_shadow` desligado, `gi_mode` desabilitado;
- `extra_cull_margin` no máximo e `custom_aabb` enorme, para nunca ser cortado;
- fica no grupo `&"world_outline"`.

**Troca 3D/2D:**
- escuta `Dimension.dimension_changed`;
- `visible = settings.enabled_in_2d or not Dimension.is_2d()`.

Em `scenes/main.tscn`, adicione um nó `WorldOutline` filho de `Arena`, com `settings = world_outline.tres`. Mexa só nisso nessa cena.

### 4. GDD e plano
- **GDD, seção 5:** no item "Noite de anime", acrescente "e traço de desenho no cenário (grosso perto, fino longe, some na névoa)".
- **`docs/plano-anime.md`, Fase 1:** troque o status para "feito".

## Arquivos permitidos
**Novos:**
- `scripts/world/outline_settings.gd`, `scripts/world/world_outline.gd`
- `data/world/world_outline.tres`
- `shaders/world_outline.gdshader`
- `tests/world_outline_test.gd`

**Editar:**
- `scenes/main.tscn`: só o nó novo e o `ext_resource` dele
- `tests/run_all.sh`: acrescente `world_outline_test` no fim
- `docs/GDD.md`, `docs/plano-anime.md`

**PROIBIDO editar:**
- `project.godot`;
- qualquer shader ou script de personagem: `outline.gdshader`, `toon_character.gdshader`, `paper_hero.gdshader`, `enemy_look.gd`, `villain_look_model.gd`, `encounter_director.gd`, `hero_*.gd`, `player_controller.gd`;
- `attack_runner.gd`, `banish_edit.gd`, `survival_*`, `dimension.gd`, `camera_rig.gd`, `atmosphere*.gd`, `scenes/world/hero_city.tscn` e `tools/*`.

Há trabalho sem commit de outras sessões em vários deles. Se precisar de um arquivo proibido, pare e explique.

## Critérios de pronto
- `godot_console --headless --path . --import --quit` sem erros de script nem de shader.

**Teste novo `tests/world_outline_test.gd`**, sem nomes de classe no script; carrega `scenes/main.tscn`:
1. Existe um `WorldOutline` no grupo, com `QuadMesh` 2 × 2 e o material com `world_outline.gdshader`.
2. Os uniforms do material batem com o `.tres`: cor, opacidade, larguras, distâncias, sensibilidades e ângulo.
3. `render_priority` é o mínimo, a sombra está desligada e a margem de corte é a máxima.
4. Ao forçar uma camada 2D com `enabled_in_2d = false`, o nó some; ao voltar ao Real, aparece.
5. Com `enabled_in_2d = true` (troque nos dados em tempo de teste), ele continua visível no 2D.
6. O código do shader usa `hint_depth_texture`, `hint_normal_roughness_texture` e `INV_PROJECTION_MATRIX`. Leia o `Shader.code`.

**Suíte**
- `sh tests/run_all.sh` passa inteiro, sem `ERROR:` e sem `FALHOU`.
- Não fazer commit.

O headless não renderiza. A aparência é conferida pelo orquestrador por captura de tela.

## Como testar à mão
1. **Praça:** as quinas do palco, das escadas e das caixas têm traço escuro; o chão liso, não.
2. **Ao longe:** os prédios perto têm traço na silhueta contra o céu, e os longe somem na névoa sem traço.
3. **Personagens:** continuam com o contorno próprio, sem riscos novos no rosto ou na roupa.
4. **Silhueta:** o traço do cenário fica num tom de lápis claro, e os personagens pretos continuam legíveis.
5. **2D:** o filtro continua como antes (com o padrão `enabled_in_2d = false`).
