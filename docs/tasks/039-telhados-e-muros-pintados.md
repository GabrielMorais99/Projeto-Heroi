# 039 — Telhados e muros pintados

**Complexidade:** média-baixa. Usa os shaders da Fase 2 (`building.gdshader` e `painted_surface.gdshader`) em peças que ainda são cor chapada. Terceira tarefa da Fase 2 de `docs/plano-anime.md`, depois do chão (032) e dos prédios (035). Grafite e pôsteres rasgados ficam na 040.

## Objetivo
Telhados e muros ganham **concreto manchado**, pintado no shader, como o chão e as fachadas. Visto de cima (câmera alta, saltos, teleporte), a cidade deixa de ter tampas lisas.

| Peça | Como fica |
|---|---|
| Laje do telhado (topo da caixa do prédio) | Placas de concreto com junta, manchas largas, poças escuras e borda mais suja junto à mureta |
| Mureta (`Parapet`) e casa de máquinas (`RoofHouse`) | Concreto pintado, com escorrido nas faces verticais |
| Muro de cartazes da Rua das Bancas (`Wall` e `Coping`) | Concreto escuro manchado atrás dos cartazes; capa de concreto claro |
| Sapata da Torre do Sinal (`ConcreteFooting`) | Concreto pintado |

## Como está hoje
- **`building.gdshader`:** o topo da caixa (`abs(normal.y) >= 0.5`) sai com a cor chapada do `albedo`.
- **Telhado** (`tools/build_hero_city.gd`, `_build_roof`):
  - `Parapet` e `RoofHouse` usam `_paint(color.darkened(...))`, ou seja, toon chapado;
  - `WaterTank` é cilindro toon e fica como está.
- **Muro de cartazes** (`_build_poster_wall`): `Wall` em `INK`, sólido, e `Coping` em `PAPER`.
  - A caixa precisa continuar uma caixa lisa e sólida, porque o Modo Desenho e o Exílio dependem disso. Só o material muda.
- **Sapata** (`_build_signal_district`): `ConcreteFooting`, sólida.
- **`painted_surface.gdshader`, superfície 3 (Concreto):** manchas, pingos e escorrido vertical nas faces de parede. Use via `_surface(SURFACE_CONCRETE, cor, params)`.

## Regras

### 1. Laje do telhado no `building.gdshader`
Só no topo da caixa (`normal.y > 0.5`). O fundo continua liso.

| Camada | Uniforms (padrão sugerido) | Regra |
|---|---|---|
| Placas | `roof_tile` 3,0 m · `roof_joint` 0,04 m | Juntas finas e escuras em x e z, em coordenadas de mundo |
| Tom por placa | `roof_tile_variation` 0,05 | Hash por placa |
| Manchas largas | `roof_stain_strength` 0,25 · `roof_stain_scale` 6,0 m | Multiplica por 1 ± força |
| Poças | `roof_puddle_amount` 0,12 · `roof_puddle_scale` 4,0 m | Fração da área (como `spot_amount` do chão) puxada para um tom mais escuro e frio, com borda suave |
| Borda suja | `roof_edge_dirt` 0,35 · `roof_edge_width` 1,2 m | Escurece junto à borda da caixa (água escorrendo para a mureta), a partir das meias-extensões do `MODEL_MATRIX`, que já estão nos varyings |

- **Ao longe:** as juntas e as bordas das poças viram média por `fwidth`, sem cintilar. Use `band()`/`fade()`.
- **Silhueta:** papel liso a partir do `albedo`, sem textura.
- **Luz e emissão:** como as paredes (`cor * shadow_tint`).

### 2. Gerador
- **Mureta de verdade:** hoje o `Parapet` dos quarteirões é **uma laje inteira** (tamanho do prédio + 0,3 m, 0,3 m de espessura) que cobre o topo e esconde a laje do telhado. Ele vira uma borda de quatro peças `Parapet`, com 0,3 m de espessura, 0,6 m de altura (de `top − 0,05` a `top + 0,55`) e o mesmo contorno externo de hoje. Assim a laje pintada da regra 1 aparece. Continua sem colisão.
- **`Parapet` e `RoofHouse`:** `_surface(SURFACE_CONCRETE, <a mesma cor de hoje>, {spot_color: <a cor escurecida 0,25>, spot_amount: 0.15, streak_strength: 0.14})`. O nome, o tamanho e a posição não mudam.
- **Muro de cartazes:**
  - `Wall`: `_surface(SURFACE_CONCRETE, INK.lightened(0.08), {spot_color: INK.darkened(0.3), spot_amount: 0.2, streak_strength: 0.12})`;
  - `Coping`: `_surface(SURFACE_CONCRETE, PAPER.darkened(0.12), {spot_color: PAPER.darkened(0.35), spot_amount: 0.12})`;
  - continuam `solid` como hoje.
- **`ConcreteFooting`:** `_surface(SURFACE_CONCRETE, CONCRETE, {spot_color: CONCRETE.darkened(0.25), spot_amount: 0.15})`.
- **Ajuste:** os valores acima são ponto de partida. O orquestrador ajusta pelas capturas, como na 032 e na 035.

### 3. Teste `tests/painted_roofs_test.gd` (+ entrada em `tests/run_all.sh`)
- Todo `Parapet` e `RoofHouse` usa o `painted_surface.gdshader` com `surface` 3.
- Todo `Wall` e `Coping` dos `PosterWall` usa o `painted_surface.gdshader` com `surface` 3, e o `Wall` continua com corpo sólido (`WallBody`).
- O `ConcreteFooting` usa o `painted_surface.gdshader` com `surface` 3.
- O código do `building.gdshader` tem `roof_tile`, `roof_puddle_amount` e `roof_edge_dirt`, e o ramo do topo usa `fwidth` (a derivada está fora do desvio).

### 4. Documentação
- `docs/GDD.md`, seção 5: estender a frase das fachadas com telhados e muros.
- `docs/plano-anime.md`: status da Fase 2.

## Arquivos permitidos
- `shaders/building.gdshader`
- `tools/build_hero_city.gd` e `scenes/world/hero_city.tscn` (regenerada)
- `tests/painted_roofs_test.gd` (novo) e `tests/run_all.sh`
- `docs/GDD.md`, `docs/plano-anime.md` e este briefing

**Não mexa:** `toon.gdshader`, `painted_surface.gdshader`, nem nos arquivos em andamento de outras sessões (`scripts/**`, `data/enemies/**`, `data/materials/enemies/**`, `scenes/enemies/**`, `project.godot`, `tests/survival_test.gd`, `tools/build_enemy_villains.gd`).

## Critérios de pronto
- `godot_console --headless --path . -s tools/build_hero_city.gd` regenera a cidade.
- O teste novo e o `painted_buildings_test` passam.
- A suíte completa passa numa cópia limpa (HEAD + só estes arquivos). Na pasta de trabalho, falhas vindas do trabalho em andamento de outra sessão não contam.
- **Capturas:** telhados de cima, de perto e de longe, muro de cartazes e Silhueta:
  - concreto visível, sem cintilação de longe;
  - a Silhueta continua papel liso.

## Decisões do orquestrador
- **Implementação:** feita pelo orquestrador, porque o Codex estava no limite de uso.
- **Poças:** puxadas para um tom frio a 80% (o sugerido era 60%). Com 60% viravam buracos pretos na laje noturna.
- **Grade das placas:** centrada na laje, como a grade de janelas da 035. As placas cortadas junto à mureta ficam iguais nos dois lados.
- **Mureta sem colisão,** como pedido. Agora ela sobe 0,55 m acima da laje (a laje antiga subia 0,17), então o herói e a câmera atravessam a beirada. Fica como ponto de sensação para o Gabriel. Depois do teste, o Gabriel pediu a mureta **sólida**: cada peça ganhou corpo com a mesma caixa, e o `painted_roofs_test` confere isso.

## Revisão
O Gemini (Hydrogen e Flash) estava sem cota no dia, e o Codex no limite de uso. Revisou um subagente Claude, que mediu em Python as médias de perto e de longe, com o `hash` e o `value_noise` do shader.

**Aceitos:**
1. As poças inflavam ao longe, com até +41% de área a 1 m de pixel e a laje mais escura e azulada. Agora viram a fração média com `fade`.
2. As manchas largas não tinham `fade` e chuviscavam com pixel acima de ~1,5 m.
3. A cor das manchas da mureta e da casa de máquinas estava fora do briefing. Agora é `.darkened(0.25)` sobre a cor de hoje.
4. O teste passava sem conferir. Agora:
   - a derivada é comparada com o primeiro desvio;
   - os tokens são procurados dentro do ramo do telhado, que não pode ter `fwidth`;
   - a mureta é conferida contra a caixa do prédio, pela forma e pela área do anel.
5. Placas estreitas junto à mureta: grade centrada.

**Confirmados sem problema pelo revisor:** juntas e tom por placa (média estável e sem moiré), borda suja nos quatro lados, geometria da mureta (sem buraco nem z-fighting nos 8 lotes), fundo e Silhueta.
