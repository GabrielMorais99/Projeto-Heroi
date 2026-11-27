# Tarefa 017 — Rosto próprio para os vilões

Complexidade: média · Estado: **implementado** (2026-11-27)

Pedido do Gabriel (pacote de 8 itens): os vilões usavam o corpo e o rosto do protagonista repintados (tarefa 015). Trocar por personagens diferentes entre si e do herói. Ele autorizou baixar personagens do Mixamo com a conta dele.

## O que mudou
| Inimigo | Personagem do Mixamo | No jogo |
|---|---|---|
| **Vaia** (capanga) | Adam | barba, agasalho tingido de vinho, tênis amarelo, megafone nas costas; tom de pele e altura variam |
| **Paparazzo** (Intruso) | James | boné e fone, todo de preto, câmera no peito, monopé com flash |
| **A Montadora** (chefe) | Louise | terno claro, cabelo grisalho, camisa ciano, lâmina de tesoura em cada mão; 2,3 m |
| **Puxador** (fim da onda) | The Boss | chapéu, colete, megafone dourado na mão (o charuto do modelo foi escondido) |

- Corpos em `assets/models/enemies/*.scn` (6,6 MB no total): esqueleto humanoide padrão do Godot, malhas e texturas de cor a 1024 px. Origem, conversão e licença em `assets/models/enemies/ORIGEM_PERSONAGENS_MIXAMO.txt`. Os FBX originais (200 MB) ficam fora do repositório.
- Como o esqueleto tem os mesmos nomes de osso do herói, as bibliotecas `protagonista_anims.res` e `hero_mixamo.res` servem sem conversão.
- `scripts/enemies/hips_fit.gd` (`HipsFit`): reescala a altura do quadril das animações para o corpo de cada vilão (senão ele flutua ou afunda) e limita o deslocamento horizontal.
- `VillainLookModel` aceita material padrão além do MToon e casa estilos por "malha/material"; `CharacterSurfaceStyle.toned` aplica o tom de pele sorteado.
- `tools/build_enemy_villains.gd` instancia um corpo por vilão.

## Verificado
- Import sem erro; `sh tests/run_all.sh`: 49 `OK`, duas rodadas seguidas.
- Capturas em estúdio (frente, costas, rostos, golpes) e em jogo: `docs/capturas/017-*.png`.

## Não verificado / pendências
- **Estilo:** os personagens do Mixamo são realistas e o herói é de anime. O cel shading aproxima, mas a diferença aparece de perto. São personagens genéricos, usados em muitos jogos: resolvem o protótipo, não a identidade final.
- Sensação do movimento em jogo com os corpos novos (proporções diferentes das do herói).
- Sem expressão de raiva (esses modelos não têm blend shapes de rosto) e sem bandana no Vaia.
- Fantasma fora da camada do herói e a Edição "Achatar" não foram conferidos.
- Sem revisão cruzada (Codex/Gemini).

## Como testar
```bash
godot_console --headless --path . -s tools/build_enemy_villains.gd   # regenera os modelos
godot_console --headless --path . --import --quit
sh tests/run_all.sh
godot --path .
```
