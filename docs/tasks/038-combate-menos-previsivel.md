# Tarefa 038 — Combate menos previsível

Complexidade: alta (sistema de combate) · Estado: **implementada** (2026-12-06); revisão cruzada pendente (cotas do Codex e do Gemini esgotadas)

## Por quê
O Gabriel jogou e não curtiu o combate: "os inimigos dão muito predict". A IA confirma: todo capanga abre sempre com o mesmo golpe, com o mesmo tempo de aviso, emenda sempre a mesma sequência inteira, rodeia sempre para o mesmo lado e nunca reage ao herói. Depois da primeira luta já se sabe tudo o que vai acontecer.

O herói continua apelão (não é para equilibrar): a meta é a luta ter leitura variada, não ficar difícil.

## O que fazer
Tudo em dados (`EnemyStats`), desligado por padrão: quem não configura continua igual (chefe, testes).

1. **Jogadas sorteadas** — novo recurso `EnemyPattern` (golpe de abertura, sequência, tempo de aviso, alcance de início, peso). `EnemyStats.patterns` lista as jogadas; a cada ataque o inimigo sorteia uma pelo peso, sem repetir a anterior. Lista vazia = `attack`/`combo` de sempre.
2. **Tempo de aviso variável** — `windup_jitter` (fração para mais ou para menos).
3. **Finta** — `feint_chance`: no meio do aviso o inimigo desiste, dá um passo de lado (`feint_step_speed`, `feint_step_time`) e ataca de novo com aviso curto (`feint_windup`). No máximo uma finta por ataque.
4. **Sequência interrompida** — `combo_cut_chance`: chance de parar a sequência depois de cada golpe.
5. **Recuo** — `evade_chance`: quando o herói começa um golpe a até `evade_range` e o inimigo está livre (perseguindo, rodeando ou se recuperando), ele recua num salto curto (`evade_speed`, `evade_time`). Chance baixa: é tempero, não defesa.
6. **Rodear dos dois lados** — `circle_flip_interval`: troca o lado em que rodeia a intervalos sorteados.
7. **Pausa variável** — `cooldown_jitter` no intervalo entre ataques.

## Dados
- Vaia: três jogadas (jab-cruzado-chute; chute sozinho com aviso longo; chute de longe com avanço), finta, recuo raro.
- Paparazzo: três jogadas com os cortes, finta e recuo um pouco mais frequentes.
- Puxador: herda as jogadas do Vaia com a rasteira dele.
- Montadora: sem mudança (tem a própria lógica de fases).

## Arquivos permitidos
`scripts/enemies/enemy_grunt.gd`, `scripts/enemies/enemy_stats.gd`, `scripts/enemies/enemy_pattern.gd` (novo), `scripts/enemies/enemy_look.gd` (só o tempo do aviso), `data/enemies/*.tres`, `tools/build_enemy_villains.gd` e cenas geradas (se precisar mapear animação de golpe novo), `tests/enemy_pattern_test.gd` (novo) e `tests/run_all.sh` (só acrescentar o teste).

## Pronto quando
- Import sem erro; `sh tests/run_all.sh` limpo.
- Teste novo comprova: jogadas diferentes saem em ataques seguidos, a finta acontece e termina em golpe, o recuo afasta o inimigo, e com tudo zerado o comportamento é o antigo.
- Revisão cruzada (Codex e Gemini) triada.

## Como testar jogando
Lutar contra três ou quatro Vaias: as aberturas devem variar, alguns avisos devem ser falsos (passo de lado e golpe rápido), e de vez em quando um deles recua do seu chute.
