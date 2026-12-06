# Tarefa 044 — Duas ocorrências por vez

Complexidade: média · Estado: **implementada** (2026-12-06); não foi jogada

## Objetivo
Na tarefa 043 cada round virou um caso, mas o jogo ainda escolhia sozinho para onde o herói ia.
Aqui o plantão anuncia **dois casos em lugares diferentes** e o jogador escolhe indo até um deles.

## Regras
- No intervalo o diretor sorteia o caso principal (como antes) e uma **segunda oferta**: outro
  lugar (nem o do round anterior, nem o da primeira oferta, nem a arena da chefe) com outro caso
  que sirva a esse lugar.
- Só há uma oferta no round 1, em round de chefe, quando os dados não têm ocorrências ou quando
  nenhum caso serve ao segundo lugar.
- O round começa no lugar em que o herói chegar primeiro. A oferta recusada some.
- Se o tempo de caminho acabar, a Produção vem até ele com o caso principal (regra da 024).
- O marcador da tela aponta para a oferta mais perto do herói; o letreiro diz as duas.
- O telão de plantão mostra as duas manchetes ("A ou B"); escolhido o caso, fica só ele.

## O que mudou
- `scripts/enemies/survival_director.gd`: `alternative_district`, `alternative_occurrence`,
  `guide()`, `_hero_at()`, `_pick_alternative()`, `_take_alternative()`; `_pick_occurrence`
  aceita lugar e lista de casos a evitar.
- `scripts/world/occurrence_screen.gd`: modo de duas ofertas (textos menores) e `second_text()`.
- `tests/occurrence_test.gd`: mais nove verificações (22 no total).

## Fora do escopo
- Diferença de recompensa entre as ofertas (as duas valem o mesmo).
- Dois marcadores na tela ao mesmo tempo (o `SurvivalPanel` é de outra sessão e só tem um).
- Texto do GDD (seção 4.6).

## Como testar
- `godot_console --headless --path . -s tests/occurrence_test.gd`
- `sh tests/run_all.sh`
- Captura: `docs/capturas/044-plantao-duas-ofertas.png`.
