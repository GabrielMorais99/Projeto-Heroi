# Tarefa 015 — Vilões humanos, movimento menos robótico

Complexidade: média · Estado: **implementado, sem commit** (2026-11-27)

Pedido do Gabriel: "os inimigos tão mais robóticos, agora deixe eles humanos, como aparência de vilões". Dois problemas: (1) o manequim com cabeça de megafone/câmera/claquete parece robô; (2) o movimento é duro.

Leia antes: `docs/tasks/013-inimigos-humanoides.md`, `scripts/enemies/enemy_look.gd`, `scripts/player/hero_visual.gd`.

## Decisões
- **Corpo humano sem baixar nada:** os vilões usam o mesmo corpo humano do protagonista (`assets/models/protagonista/protagonista.vrm`), com outra pele, cabelo, roupa, expressão e adereços. Trocar por personagens próprios depois é só trocar a cena instanciada no `*_look.tscn`.
- **Mesmo esqueleto do herói**, então as animações dele servem direto: `protagonista_anims.res` (biblioteca `p/`) e `hero_mixamo.res` (captura de movimento, biblioteca `m/`).
- **Sem texturas novas:** `shaders/toon_character.gdshader` (cel shading do `toon.gdshader` + textura) recolore por parâmetro: separa pele de tecido pela cor, tinge cada um, e pinta uma máscara por retângulo de UV. O material é montado quando o modelo entra em cena, a partir das texturas do próprio VRM. Responde a Silhueta, `highlight`, fantasma e piscar de dano como antes.
- A aparência é **dado**: lista de `CharacterSurfaceStyle` na raiz de cada `*_look.tscn`.

## Elenco (original; nada do anime)
| Inimigo | Aparência |
|---|---|
| **Vaia** (capanga) | cabeça raspada, jaqueta vinho com forro amarelo, bandana amarela no rosto, olhos vermelhos, megafone nas costas. Tom de pele e altura variam por indivíduo. |
| **Paparazzo** (Intruso) | cabelo descolorido, casaco preto com forro magenta, óculos escuros, câmera pendurada no peito, monopé com flash na mão. |
| **A Montadora** (chefe) | cabelo branco, casaco branco com forro preto, olhos ciano, uma lâmina de tesoura em cada mão. |

## Movimento
- **Golpes em velocidade natural:** antes a animação inteira era espremida na duração do golpe (o cruzado tocava 2,4× mais rápido). Agora cada animação tem o instante do impacto (`EnemyLookModel.attack_impacts`); ela começa do ponto em que o impacto cai no quadro ativo e segue em velocidade natural.
- Terceiro golpe do Vaia vira **chute lateral capturado** (`m/side_kick`).
- **Rodear/recuar:** andando de lado o corpo vira para onde anda (até 60°); recuando, o ciclo toca de trás para a frente. Antes o ciclo de andar para a frente tocava deslizando de lado.
- **Dessincronia:** cada inimigo começa o ciclo num ponto diferente e com velocidade levemente diferente.
- Misturas mais longas entre animações (0,12 → 0,2 s).

## Arquivos
- criar: `shaders/toon_character.gdshader`, `scripts/enemies/character_surface_style.gd`, `scripts/enemies/villain_look_model.gd`, `tools/build_enemy_villains.gd`, `docs/capturas/015-*.png`
- alterar: `scripts/enemies/enemy_look.gd`, `scripts/enemies/enemy_look_model.gd`, `scenes/enemies/looks/*.tscn` (geradas), `data/materials/enemies/*.tres` (geradas)
- remover: `tools/build_enemy_humanoids.gd`, `assets/models/enemies/mannequin_*.res` e a licença do manequim, materiais de inimigo sem uso
- não tocar: lógica de inimigo/combate, dados de golpe, cenas dos inimigos, herói, testes, `docs/GDD.md`

## Critérios de pronto
1. `godot_console --headless --path . --import --quit` sem erro.
2. `sh tests/run_all.sh`: 49 `OK`, nenhum `FALHOU`/`ERROR`.
3. Os três vilões aparecem humanos, piscam ao apanhar, ficam laranja no aviso, viram fantasma fora da camada do herói.
4. Capturas no Real e em 2D.

## Verificado
- Import headless sem erro; `sh tests/run_all.sh`: 49 `OK`, nenhum `FALHOU`/`ERROR`.
- Capturas em estúdio e em jogo (Real, Pop, Silhueta) em `docs/capturas/015-*.png`.

## Não verificado / pendências
- **Sensação do movimento em jogo** (só vi quadros parados): golpes alinhados pelo impacto, rodear e recuar.
- Os três vilões têm o **mesmo rosto e corpo do herói** por baixo da pintura. Personagens próprios pedem modelos novos.
- Parado, o inimigo usa a postura relaxada (`p/Idle`); não há guarda de luta nem passo lateral nas bibliotecas atuais. Dá para baixar do Mixamo com o OK do Gabriel.
- A Montadora tem corpo masculino (é o do herói) com 2,3 m.
- Fantasma (inimigo fora da camada do herói) e a Edição "Achatar" não foram conferidos com os corpos novos.
- Sem revisão cruzada (Codex/Gemini).

## Como testar
```bash
godot_console --headless --path . -s tools/build_enemy_villains.gd   # regenera os modelos
godot_console --headless --path . --import --quit
sh tests/run_all.sh
godot --path .
```
