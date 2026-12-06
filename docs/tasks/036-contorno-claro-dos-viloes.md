# Tarefa 036 — Contorno claro dos vilões em Glitch e Blocos

Complexidade: baixa · Estado: **implementado** (2026-12-06)

## Objetivo
Vaia e Paparazzo, de roupa escura, quase sumiam no fundo escuro das camadas Glitch e Blocos (visto na conferência das oito camadas, tarefa 033). Dar a eles um contorno claro nessas camadas.

## O que mudou
- `RealityStyle`: `character_outline` (cor; alfa zero mantém o preto de sempre) e `character_outline_width` (multiplica a largura do contorno do modelo).
- `VillainLookModel`: quando o estilo da dimensão muda, repinta o contorno das suas malhas com a cor e a largura do estilo.
- `data/world/styles/glitch.tres`: contorno ciano claro, largura 1,8×.
- `data/world/styles/blocks.tres`: contorno lilás quase branco, largura 3× (os blocos são grandes; traço fino some).
- **Correção achada no caminho:** peça de corpo sem estilo próprio ficava sem contorno nenhum. Por isso Paparazzo e Puxador estavam sem traço em todas as camadas, inclusive no Real, e não tinham recebido o contorno mais forte da tarefa 033. Agora toda peça leva contorno, salvo as marcadas `outline = false` (cabelo, cílios, olhos, dentes).

## Arquivos
`scripts/world/reality_style.gd`, `scripts/enemies/villain_look_model.gd`, `data/world/styles/glitch.tres`, `data/world/styles/blocks.tres`.

## Verificado
- Capturas: `docs/capturas/036-glitch-contorno-claro.png`, `036-blocos-contorno-claro.png` (os quatro vilões legíveis) e `036-real-paparazzo-puxador.png` (os dois agora com traço preto no Real).
- Mangá conferido de novo: sem mudança.
- Import sem erro e `sh tests/run_all.sh`.

## Não resolvido
- **Pop:** testei o mesmo contorno claro e não funciona. O filtro do Pop desenha o próprio traço preto por cima e engole o contorno; com largura maior aparecem manchas amarelas dentro do corpo. Tirei o ajuste do Pop. Vaia e Paparazzo continuam apagados ali; resolver pede mexer no filtro do Pop ou clarear a roupa nessa camada.
- O herói também quase some no Glitch; não mexi nele (fora do meu escopo).
- Não foi jogado.
