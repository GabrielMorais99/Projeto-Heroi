# Tarefa 016 — Onda da praça ("Transmissão ao vivo") e objetos pegáveis

Complexidade: média · Estado: **implementado** (2026-11-27)

Pedido do Gabriel (pacote de 8 itens, dois deles aqui): dar um motivo para lutar, com uma onda curta com começo e fim na praça; e colocar os objetos pegáveis no cenário à mão.

## Onda
- `EncounterDirector` (`scripts/enemies/encounter_director.gd`, estende `EnemySpawner`) no nó `EnemySpawner` de `scenes/main.tscn`. Em vez de repor capangas para sempre, toca as levas de um `EncounterData` em ordem.
- Dados em `data/encounters/praca.tres` (`EncounterData` + `EncounterWave`):
  1. os 5 Vaias postos à mão na cena (formação de sempre; os testes dependem dela);
  2. mais 5 Vaias nas bordas da praça;
  3. **O Puxador** (`scenes/enemies/enemy_elite.tscn`): chefe da torcida, 180 de vida, sequência de quatro golpes terminando num chute baixo (`data/enemies/puxador_stats.tres`, `puxador_kick.tres`), visual próprio (`puxador_look.tscn`, gerado por `tools/build_enemy_villains.gd`).
- Letreiro no alto ("TRANSMISSÃO AO VIVO · leva 2/3 · restam 4") e aviso do HUD no começo de cada leva.
- **Quadro final** (`scripts/ui/encounter_panel.gd`): nota de estilo, tempo, derrotados, melhor momento e dano sofrido. Enter começa outra transmissão.
- **Nota:** o diretor lê `StyleRank.points` durante a luta; a nota final fica no meio do caminho entre a média da luta e o melhor momento (mínimo D). Não mexe em poder nem em Confiança.
- O relógio só anda depois do primeiro golpe (dado ou sofrido).
- Intruso e chefe (`IntruderSpawner`, `BossSpawner`) continuam como antes, fora da onda.

## Objetos pegáveis
- `tools/build_hero_city.gd` põe `PickupProp` ao lado de bancos (saco de lixo junto à lixeira), máquinas de bebida (lata), banca e van (placa, lata) e caixotes dos becos: 49 na cidade.
- `scenes/player/player.tscn`: `Transmute.prop_count = 0` (sem sorteio inicial). O respawn por sorteio depois de usar um objeto continua.

## Verificado
- Import sem erro; `sh tests/run_all.sh`: 49 `OK`.
- Simulação em jogo matando as levas pela vida: 5 → 5 → Puxador → quadro final com 11 derrotados.

## Não verificado
- Jogar a onda inteira de verdade (ritmo, dificuldade do Puxador, se a nota final parece justa).
- Os pegáveis não foram conferidos um a um; algum pode estar encostado demais num móvel.
