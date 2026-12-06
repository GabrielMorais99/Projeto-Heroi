# Tarefa 043 — Ocorrências e telão de plantão

Complexidade: média · Estado: **implementada** (2026-12-06); não foi jogada

## Contexto
Direção fechada pelo Gabriel em 2026-12-06: cidade aberta pequena, em bairros ligados, com
ocorrências anunciadas no telão no lugar de "rounds na praça". A cidade já era aberta e os rounds
já iam de um lugar a outro (tarefa 024, seis lugares em `data/survival/vitrine.tres`). Faltava o
round ser um **caso** com cara própria e o anúncio existir **no mundo**, não só no letreiro.

## O que mudou
- `scripts/enemies/survival_occurrence.gd` (`SurvivalOccurrence`): manchete (com `%s` para o
  lugar), linha de apoio, round mínimo, peso, se é de chefe, inimigo que ela traz em maior número
  (`favored` × `favor`) e lugares em que pode acontecer.
- `SurvivalData.occurrences` e nove casos em `vitrine.tres`: dois gerais de Vaia, dois de
  Paparazzo e Puxador, um próprio de cada bairro (Bancas, Galeria, Fliper, Fundos) e o da chefe.
- `SurvivalDirector`: sorteia o caso junto com o lugar (por peso, sem repetir o anterior), emite
  `occurrence_announced`, usa a manchete no letreiro e no alerta do round, e multiplica o peso do
  inimigo do caso no sorteio do round. Sem ocorrências nos dados, tudo fica como antes.
- `scripts/world/occurrence_screen.gd` (`OccurrenceScreen`): telão de plantão que se monta
  sozinho (painel, faixa, poste e textos) e mostra manchete, apoio e lugar; a faixa diz PLANTÃO no
  intervalo, AO VIVO na luta e FORA DO AR no fim. Quatro deles em `scenes/survival.tscn`: praça,
  saída para a Rua das Bancas, saída para a Galeria e saída para Os Fundos.

## Fora do escopo
- Mais de uma ocorrência ao mesmo tempo, com escolha do jogador.
- Bairros novos ou mudança no mapa (`tools/build_hero_city.gd` é de outra sessão).
- Texto do GDD (seção 4.6 ainda fala só em rounds).

## Como testar
- `godot_console --headless --path . -s tests/occurrence_test.gd` (13 verificações).
- `sh tests/run_all.sh`.
- Capturas: `docs/capturas/043-*.png`.
