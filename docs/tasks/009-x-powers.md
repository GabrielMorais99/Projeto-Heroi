# Tarefa 009 — Poderes vistos nos vídeos: estalo à distância, Achatar, herói na parede e glitch

Complexidade: alta (gpt-6.2-astra) — combate, edições, movimento e shader.

Leia antes: `AGENTS.md`, `docs/GDD.md` (4.1, 4.2, 4.4), a nota de pesquisa "Combate do X — análise de vídeos" (resumo abaixo) e o código de `scripts/player/`, `scripts/combat/`, `scripts/edits/`, `scripts/world/`.

**Resumo da pesquisa:** o herói da referência quase não se move. O estalo acerta de longe, os inimigos viram desenhos colados na parede, ele mesmo às vezes vira desenho andando numa parede, e cada estalo vem com um glitch de tela. Use só essas **técnicas**. Não copie planos, personagens ou letreiros.

## 1. Estalo à distância (combate)
- Nova ação `attack_snap`: tecla **L**, botão do meio do mouse (com o cursor capturado) e **RT** (eixo 5 do controle).
- `MoveSet` ganha `snap: AttackData` (chão e ar usam o mesmo). Crie `data/combat/snap_shot.tres`: startup 6, active 1, recovery 14, cancel 10, dano 5, hitstun 16, knockback (0, 1, 2), hitstop 5, shake 0.06.
- **Mira automática:** o inimigo mais próximo, na **mesma camada**, até 12 m, dentro de um cone de 50° à frente (no 2D, na faixa ao longo do plano, para o lado que o herói encara). Sem alvo, o estalo sai "no vazio" (só visual).
- O acerto é **direto**: no frame ativo, cria um `HitData` (com `layer`) e chama `receive_hit` na hurtbox do alvo. Não usa hitbox de área.
- O herói **não se move**: sem lunge, e o visual gira para o alvo.
- Visual: um traço de luz do herói até o alvo (`MeshInstance3D` fino, unshaded, `highlight = 1` para aparecer na Silhueta), que some em 0,12 s, mais um flash curto no ponto de impacto.
- Entra nas rotas de combo: `snap` pode cancelar e ser cancelado pelos golpes leves e pesados a partir do `cancel_frame`. A variedade conta para a Confiança (id diferente).

## 2. Achatar / Pichação (nova Edição de Realidade)
- `scripts/edits/flatten_edit.gd` (`class_name FlattenEdit extends RealityEdit`) + `data/edits/flatten.tres`: tier 2, custo 14, recarga 9 s, estilo Pop por 0,8 s, raio 7 m, duração 4 s.
- Entra como **4º slot** do `EditCaster` no `player.tscn`. O HUD já desenha N slots; confira se cabe.
- `EditTarget.flatten(duration)`: o alvo fica fora da luta e congelado, sem IA, sem física e sem atacar. O visual é **achatado** contra a direção da câmera: escala ~0,06 no eixo que aponta para a câmera; no 2D, ao longo da normal do plano. Ganha um `material_override` de "tinta" preta chapada com contorno branco.
- Golpe no alvo achatado: ele **descola**. Leva dano ×1,5 e é lançado (LAUNCHED no capanga). Se o tempo acabar, ele só descola, sem dano.
- O Intruso e o chefe são **imunes** (`immune_to_flatten`).
- Combina com o Eco e a Pausa sem travar estado. Pense na ordem: achatado tem prioridade sobre congelado.

## 3. Herói na parede (movimento, só nas camadas 2D)
- Nova ação `wall_merge`: tecla **C** e botão **R3** (8).
- Numa camada 2D, com o herói encostado numa parede vertical (`is_on_wall()`), apertar `wall_merge` o "entra" nela: ele vira desenho na superfície. Visual achatado contra a parede, com material de tinta e `highlight` mantido.
- Na parede: `move_left`/`move_right` andam ao longo dela, e `move_forward`/`move_back` sobem e descem (velocidade 5 m/s). Sem gravidade.
- Inimigos (inclusive o Intruso) **não** o atingem: as hurtboxes ficam em outra "subcamada". O jeito simples é desligar o `monitorable` da hurtbox do herói enquanto ele estiver na parede.
- Custa Confiança: −2 por segundo, motivo `wall`. Sai com pulo (salto para longe da parede), com `wall_merge` de novo, ou automaticamente se a Confiança cair abaixo de 5.
- Não pode atacar na parede, mas pode estalar de dimensão. Ao trocar de camada, ele sai da parede.
- Tudo em dados: `MovementStats` ganha `wall_speed`, `wall_trust_cost_per_second` e `wall_jump_speed`.

## 4. Glitch na transição
- `shaders/glitch.gdshader` (canvas_item, lê a tela) num `ColorRect` próprio do `Dimension`, **acima** do filtro de estilo e abaixo do HUD. Usa `intensity` 0–1 para:
  - aberração cromática (deslocar R e B horizontalmente);
  - fatias horizontais deslocadas (ruído em faixas);
  - estouro para branco no começo.
- No `_play_feedback` do `Dimension`, `intensity` vai de 1 a 0 em 0,25 s (tween que ignora o `time_scale`). Os valores ficam em `DimensionStats`: `glitch_duration` e `glitch_strength`.

## Testes (obrigatório)
Crie `tests/powers_test.gd` (no estilo dos outros, removendo os spawners quando atrapalharem):
- estalo à distância acerta um boneco a 8 m sem o herói se mover (posição do herói igual antes e depois, combo +1);
- não acerta um boneco em outra camada;
- Achatar deixa o boneco achatado/congelado; um golpe o descola com dano ×1,5;
- herói na parede: no 2D, encostado numa parede, entra, sobe 2 m e gasta Confiança; um capanga não o acerta; o pulo o tira da parede;
- `Engine.time_scale` volta a 1 depois do glitch.

Inclua o novo teste em `tests/run_all.sh`.

## Arquivos permitidos
- criar: `scripts/edits/flatten_edit.gd`, `data/edits/flatten.tres`, `data/combat/snap_shot.tres`, `shaders/glitch.gdshader`, `tests/powers_test.gd`, e materiais em `data/materials/` se precisar
- alterar: `scripts/player/*`, `scenes/player/player.tscn`, `scripts/combat/*`, `data/combat/player_move_set.tres`, `scripts/edits/*`, `scripts/enemies/*` (só imunidade/descolar), `scripts/combat/training_dummy.gd`, `scripts/world/dimension.gd`, `scripts/world/dimension_stats.gd`, `scripts/world/trust_rules.gd`, `scripts/ui/hud.gd`, `project.godot` (só `[input]`), `tests/run_all.sh`

## Critérios de pronto
1. Validação headless sem erro.
2. Regressão completa e `tests/powers_test.gd` passando.
3. GDScript tipado, sem `print` fora dos testes, sem editar `.godot/` ou `.import`.
4. **Não fazer commit.**
