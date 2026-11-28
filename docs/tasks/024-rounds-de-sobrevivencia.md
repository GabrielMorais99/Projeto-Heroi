# 024 — Rounds de sobrevivência

**Complexidade:** média. Implementado pelo orquestrador.

## Objetivo
Trocar a luta fixa de três levas na praça pelo formato do jogo: rounds sem fim pela cidade
inteira. O objetivo é sobreviver o maior número de rounds.

## Regras
1. **Intervalo:** o letreiro anuncia o próximo round e o lugar; um marcador na tela aponta o
   caminho. Enter pula o intervalo.
2. **Caminho:** o round começa quando o herói chega ao lugar. Se ele não for, depois de um
   tempo a Produção vai até onde ele estiver.
3. **Luta:** os inimigos nascem em grupos, a alguns metros do herói e à vista dele, e o caçam
   a qualquer distância. O round acaba quando todos caem.
4. **Entre rounds:** a nota de estilo do round vira vida (10% por nota: D = 10%, SSS = 70%).
5. **Escalada:** orçamento do round N = 4 + 2·N. Vaia custa 1; Paparazzo custa 2 e entra no
   round 2; Puxador custa 3 e entra no round 3. A cada 5 rounds, a Montadora na Torre do
   Sinal, com escolta de meio orçamento.
6. **Fim:** a vida do herói chega a zero. O quadro mostra rounds vencidos, derrotados, tempo,
   melhor nota e o recorde, que fica salvo em `user://sobrevivencia.cfg`. Enter recomeça.

## Arquivos
- `scripts/enemies/survival_director.gd`, `survival_data.gd`, `survival_district.gd`,
  `survival_enemy.gd`; `scripts/ui/survival_panel.gd`.
- `data/survival/vitrine.tres`: lugares, inimigos e números. Tudo ajustável sem código.
- `scenes/survival.tscn`: herda `scenes/main.tscn` e troca os spawners antigos pelo diretor.
  É a cena principal do jogo. `scenes/main.tscn` continua sendo a cena de treino dos testes.
- `scripts/enemies/enemy_grunt.gd`: `hunting` (persegue a qualquer distância).
- `scripts/combat/health.gd`: `heal`.

## Como testar
- `bash tests/run_all.sh` (inclui `tests/survival_test.gd`).
- No jogo: vencer o round 1 na praça, seguir o marcador até o lugar do round 2, morrer e
  conferir o quadro e o recorde.

## Fora desta versão
- Dois lugares ao mesmo tempo.
- Inimigos que atravessam a cidade sozinhos (não há malha de navegação; por isso nascem
  perto do herói).
- Recompensas ou escolhas no intervalo.
