# 048 — Telão ao vivo

**Complexidade:** alta. O custo de desempenho é a parte difícil: é uma segunda renderização do mundo 3D. Segunda tarefa da Fase 3 ("Cidade ao vivo") de `docs/plano-anime.md`. Depende da 047, os drones-câmera.

## Objetivo
O telão "AO VIVO / PRAÇA DO ÍNDICE" da praça passa a mostrar a luta **ao vivo**, pela câmera de um dos drones, com cara de transmissão:
- tag "● AO VIVO";
- tarja embaixo com a posição do herói no Índice (ele é o nº 1);
- mini placar com os três primeiros.

## Como está hoje
- **O telão:** sai do gerador `tools/build_hero_city.gd`, em `_build_screens`, lado 2 (praça oeste). É `_build_ad(screens, Vector3(-2.0, 11.6, 0.2), Vector2(12.0, 5.0), "AO VIVO\nPRAÇA DO ÍNDICE", …)`. A cena é regenerada com `godot_console --headless --path . -s tools/build_hero_city.gd`, que grava `scenes/world/hero_city.tscn`.
  - `_build_ad`, `_frame`, `_panel` e `_text` não usam os geradores aleatórios. Trocar esse anúncio não pode mudar mais nada da cidade.
- **Os drones:** `CameraDrone` voa em volta da luta; `DroneSwarm` é filho da `Arena` em `scenes/main.tscn` (tarefa 047).
- **O Índice:**
  - `HeroRanking` (`data/world/hero_ranking.tres`): `standings(player_trust)` devolve `[nome, confiança, é_o_jogador]` em ordem;
  - `Trust` (autoload): `value` e o sinal `trust_changed(value, delta, reason)`;
  - `scripts/world/trust_billboard.gd` é o placar 3D do lado norte e serve de exemplo.
- **Silhueta:** `global uniform float silhouette_mode`. O cenário vira papel (`paper_color` 0,70 / 0,67 / 1,0, veja o `toon.gdshader`).

## Regras

### 1. Gerador
No lado 2, troque esse `_build_ad` por `_build_live_screen(screens, Vector3(-2.0, 11.6, 0.2), Vector2(12.0, 5.0))`, que cria:
- um grupo `LiveScreen` na mesma posição, com o mesmo `_frame` (moldura e suportes) do anúncio;
- um nó `Feed` (`Node3D`, script `scripts/world/live_screen.gd`), com `size` = (12, 5).

O resto da cidade fica idêntico. Confira com um diff do `.tscn`: só esse trecho muda.

### 2. `scripts/world/live_screen.gd` (novo, `class_name LiveScreen`, `extends Node3D`)
**Exports:**
- `size` = Vector2(12, 5);
- `resolution` = Vector2i(480, 200);
- `fps` = 24,0;
- `max_distance` = 110,0;
- `cut_every` = 7,0 s;
- `screen_layer` = 20 (camada visual, 1..20).

**No `_ready`, monte por código:**
- **`SubViewport`:**
  - tamanho `resolution`, mesmo mundo do jogo (`own_world_3d = false`);
  - MSAA e `screen_space_aa` desligados; `positional_shadow_atlas_size = 0`;
  - `render_target_update_mode = UPDATE_DISABLED`; o script decide quando atualizar.
- **`Camera3D` dentro dele:**
  - fov 50, near 0,1, far 260;
  - `cull_mask` sem a `screen_layer`, para o telão não se filmar.
- **Quad `Screen`** (`MeshInstance3D` + `QuadMesh` do tamanho `size`, 0,02 m à frente do grupo):
  - só na `screen_layer` (`layers`);
  - sem sombra;
  - shader novo `shaders/live_screen.gdshader`, com a `ViewportTexture` do SubViewport.
- **Sobreposição** (`Control`s filhos do SubViewport; saem por cima do 3D na própria textura):
  - "● AO VIVO" no canto superior esquerdo, em vermelho; a bolinha pisca a 1 Hz;
  - "PRAÇA DO ÍNDICE" no canto superior direito;
  - tarja inferior "Nº {posição}  {nome}  ·  ÍNDICE {confiança inteira}", com o `player_name` do `HeroRanking`;
  - mini placar dos três primeiros à direita, com o herói em amarelo;
  - tudo atualiza no `trust_changed`;
  - fontes do tema padrão em tamanhos legíveis a 200 px de altura (14–22 px).

**Câmera da transmissão:**
- A cada quadro, copia `lens_transform()` do drone ativo.
  - Acrescente em `camera_drone.gd` `func lens_transform() -> Transform3D`: a transformação global da lente, com −Z olhando para onde o casulo aponta.
- **Corte seco** para o drone seguinte a cada `cut_every` s.
- **Golpe forte:** no flash de um drone, corte para ele, se o último corte foi há mais de 1,5 s.
  - Exponha em `CameraDrone` o sinal `flashed`, emitido em `flash()`.
- **Sem drone** (cena sem `DroneSwarm`): plano fixo do próprio telão olhando para o centro da praça, de cima.

**Desempenho:**
- Atualize o SubViewport com `UPDATE_ONCE` no máximo `fps` vezes por segundo, em tempo real (`Time.get_ticks_usec`). Assim o hitstop congela a imagem, mas não a TV.
- **Só atualize se:**
  - o quad estiver na tela (`VisibleOnScreenNotifier3D` do tamanho do quad); **e**
  - a câmera atual do jogo estiver a menos de `max_distance`.
  - Fora disso, nada é renderizado: a textura fica com a última imagem.
- **Teste de custo:** registre num comentário, no fim do briefing, o tempo de GPU do SubViewport. Use `RenderingServer.viewport_set_measure_render_time` / `viewport_get_measured_render_time_gpu`, numa captura em janela na praça.
  - Meta: ≤ 1,5 ms por quadro renderizado.
  - Se passar disso, abaixe primeiro a resolução para 400×166.

### 3. `shaders/live_screen.gdshader` (novo)
- **Imagem:** a textura da transmissão como emissão (energia ~1,6, a tela brilha à noite), com leve vinheta.
- **Linhas de varredura e grade de LED:**
  - aparecem de perto e somem de longe;
  - filtre por `fwidth` das coordenadas em pixels da textura;
  - longe, use a média, sem moiré.
- **Silhueta:** papel claro chapado (`paper_color` × 0,9), como o cenário.
- Sem luz própria: `unshaded`, ou `light()` vazio.

### 4. Teste `tests/live_screen_test.gd` (+ `tests/run_all.sh`)
- **Cidade (`hero_city.tscn`):**
  - existe um `LiveScreen` com `Feed` (`LiveScreen`) de `size` (12, 5) no grupo de telões do lado 2;
  - não sobrou anúncio "AO VIVO\nPRAÇA DO ÍNDICE";
  - o total de nós do resto da cidade não mudou. Conte como no `graffiti_test`, antes de entrar na árvore.
- **Com `scenes/main.tscn` rodando:**
  - o `Feed` tem SubViewport do tamanho `resolution`, com update mode diferente de `UPDATE_ALWAYS`;
  - o quad `Screen` está só na `screen_layer`, e a câmera do SubViewport não vê essa camada;
  - o material do quad usa `live_screen.gdshader`, com uma `ViewportTexture`;
  - depois de ~1 s, a câmera do SubViewport bate com `lens_transform()` de algum drone (erro < 1e-3);
  - a tarja mostra "Nº 1" e o `player_name`;
  - o mini placar tem 3 linhas;
  - com a câmera do jogo a 300 m, o telão não pede atualização por 1 s. Exponha um contador `renders` só para o teste.
- Atualize o número de nós esperado no `graffiti_test`, se precisar, explicando no comentário.

### 5. Documentação
- `docs/GDD.md`, seção 5: o telão da praça transmite a luta ao vivo.
- `docs/plano-anime.md`, Fase 3: "telão ao vivo feito (tarefa 048)".

## Arquivos permitidos
- `tools/build_hero_city.gd` (só o lado 2 e a nova `_build_live_screen`) e `scenes/world/hero_city.tscn` (regenerado)
- `scripts/world/live_screen.gd` e `shaders/live_screen.gdshader` (novos)
- `scripts/world/camera_drone.gd` (só `lens_transform()` e o sinal `flashed`)
- `tests/live_screen_test.gd` (novo), `tests/run_all.sh` e `tests/graffiti_test.gd` (só a constante de nós, se preciso)
- `docs/GDD.md`, `docs/plano-anime.md` e este briefing

**Não mexa:** `scripts/player/**`, `scripts/enemies/**`, `scripts/combat/**`, `scripts/edits/**`, `scripts/ui/**`, `project.godot`, nem nos shaders existentes. Há trabalho em andamento de outras sessões nesses arquivos.

## Critérios de pronto
- `godot_console --headless --path . --import --quit` sem erro.
- `godot_console --headless --path . -s tests/live_screen_test.gd` passa.
- A suíte completa passa numa cópia limpa.
- **Capturas:**
  - o telão de longe, com a luta visível;
  - o telão de perto (linhas de varredura);
  - um corte de câmera;
  - Silhueta;
  - custo de GPU anotado.

---

## Decisões
- O Codex estava no limite de uso até 16:56, então o orquestrador implementou esta tarefa.
- **Enquadramento:** o fov ficou em 34° e não em 50°. A 50°, o herói sumia na praça. A lente dos drones também passou a mirar o herói (`hero.lerp(foco, 0,4)`, 0,6 m acima do chão): ele fica acima do meio do quadro, longe da tarja. Antes ela mirava o meio da luta, e o herói caía atrás da tarja.
- **`lens_transform()`:** fica 0,7 m à frente do centro do casulo, para a câmera não filmar o próprio drone nem a estrela do flash.
- **Drones encontrados pelo `SceneTree.node_added`:** o enxame cria os drones depois do `_ready` do telão. Assim não há busca repetida.
- **Drone ativo escondido** (sem espaço atrás da luta): corta para outro à vista, no máximo a cada 0,5 s. Sem nenhum à vista, entra o plano fixo do alto do telão, olhando para o centro da praça.
- O `.tscn` da cidade muda os IDs internos quando entra um recurso novo, e o diff fica enorme. A comparação nó a nó (nome, tipo, transformação, material e texto) mostrou só a troca do anúncio pelo LiveScreen. O anúncio do café, que se chamava `Ad2`, virou `Ad`, e nada usa esse nome.

## Custo (captura em janela, 1920×1080, praça)
- `viewport_get_measured_render_time_*` só mede o SubViewport com `UPDATE_ALWAYS`. Com `UPDATE_ONCE`, ele devolve 0. A medida foi feita ligando o modo contínuo só para isso.
- **Por imagem a 480×200:** GPU 0,52 ms (meta ≤ 1,5 ms) e CPU de renderização 1,35 ms.
- A 400×166 dá o mesmo: o custo é desenhar a cidade, não os pixels. A resolução ficou em 480×200.
- **Média no jogo:** 24 imagens/s com o telão na tela e a câmera a menos de 110 m; zero fora disso (conferido a 150 m e a 300 m).

## Verificado
- `tests/live_screen_test.gd`, 19 verificações:
  - na cidade: o telão novo existe, o anúncio antigo saiu e o resto ficou igual (6233 nós);
  - SubViewport, camadas e material;
  - a câmera na lente de um drone;
  - drone ativo sumiu: o telão corta na hora para outro; com todos escondidos, segura o quadro;
  - tarja e placar;
  - a conta do `wants_render`: de frente a 20 m sim; fora da tela, a 300 m, por trás e na Silhueta não.
  - Em janela, também confere que de perto saem 23 imagens por segundo.
- `graffiti_test`: a constante de nós foi de 6239 para 6238.
- Capturas: o telão de longe com a luta, de perto (grade de LED), a 16 m (sem moiré), um corte, a Silhueta (papel) e o enquadramento a 34°.

## Revisão cruzada
O Codex estava no limite de uso, e o Gemini (Hydrogen e Flash) sem cota no dia. Revisou um subagente Claude (`godot-code-reviewer`), e o orquestrador conferiu cada achado.
- **Aceitos e corrigidos:**
  - o teste da distância não provava nada sem tela: a conta virou `wants_render(on_screen, câmera)` e é testada direto;
  - com a câmera do jogo girada, os drones trocavam de lado e o telão caía no plano fixo da praça, às vezes com dois cortes seguidos. Agora ele corta já para outro drone à vista ou segura o último quadro; o plano fixo só aparece sem nenhum drone;
  - o telão renderizava visto por trás e na Silhueta;
  - a lente usava a transformação de física, fora de fase com o mundo interpolado (agora `get_global_transform_interpolated`);
  - a imagem serrilhava de longe, sem mipmaps: são 4 amostras dentro do pixel quando ele cobre mais de 1 texel.
- **Descartados:**
  - o brilho de perto satura nos tons claros: cosmético;
  - pausa longa faz o telão cortar ao voltar: inofensivo.
- **Processo:** o `drone_swarm.gd` mudou fora da lista do briefing (a mira da lente), por decisão do orquestrador; está anotado em Decisões.

## Limites
- **No modo 2D**, o telão continua 3D, mas o Environment e as uniformes globais são compartilhados: a transmissão perde o céu, a névoa e o traço do cenário, e o contorno engrossa. Na ortográfica, o corte por distância não vale (conta só se a câmera olha de frente).
- A transmissão filma o que os drones veem. Com o boneco de treino da arena entre o drone e o herói, ele tampa o herói em alguns planos.
