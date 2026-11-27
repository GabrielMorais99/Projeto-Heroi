# Tarefa 008b — Correções aceitas da revisão da 008

Complexidade: alta (gpt-6.2-astra) — IA de chefe.

## Arquivos permitidos
`scripts/enemies/enemy_boss.gd`, `scripts/enemies/enemy_intruder.gd`, `scripts/combat/projectile.gd`, `scripts/combat/attack_runner.gd` (só o necessário para o item 2), `data/enemies/boss/*.tres`, `scenes/enemies/enemy_boss.tscn`, `tests/boss_test.gd`.

## Correções
1. **Alternar entre Pop e Silhueta neutraliza a chefe** (`enemy_intruder.gd:26`). Na chefe, se ela já estiver presente (visível, viva) e o herói for para **outra camada-lar dela**, ela vai junto **na hora**, sem novo rasgo: `move_to_layer`, posição projetada no plano e mantida (ou reposicionada perto do herói se ficar a mais de 8 m), e o estado atual é preservado. O rasgo de 1 s só existe quando ela vem de "fora". O Intruso comum (uma camada-lar) não muda.
2. **Hitbox ativa durante a Pausa** (`attack_runner.gd:191`). Ao ser congelado (`EditTarget.freeze`), o dono cancela o ataque em andamento: a hitbox some e a chefe vai para RECOVER curto ao descongelar. Vale para capanga e chefe.
3. **Recorte atravessa obstáculos e flutua** (`projectile.gd:23/50`). O projétil detecta o mundo (camada física 1) e some ao bater numa parede ou caixa. A cada tick ele procura chão com um raycast para baixo (até 1,5 m) e acompanha a altura do chão; sem chão, some.
4. **Ataque no vazio com o herói acima** (`enemy_boss.gd:81`). Escolha de ação usa distância **horizontal** e diferença de altura. Se o herói estiver mais de 1,5 m acima, nada de corpo a corpo: na fase ≥ 2 usa `recorte`; senão, reposiciona e espera.
5. **Investida dá dano depois da parada** (`enemy_boss.gd:129`, `investida.tres:8`). A hitbox da investida termina quando o deslocamento termina (cancelar a hitbox ao parar), não pela contagem de frames ativos.
6. **Recorte duplo à queima-roupa** (`enemy_boss.gd:121`). Os dois projéteis nascem deslocados ±0,9 m ao longo do plano, um para cada lado. Um alvo só pode ser atingido por **um** recorte do mesmo disparo: grupo de disparo compartilhado ou janela de 0,2 s por alvo.
7. **Aviso do Corte Seco preso** (`enemy_boss.gd:172`, `hud.gd:175`). Se o aviso vencer com o herói morto, já numa camada-lar ou com a chefe sem condição de puxar, limpe a ação e o aviso do HUD e reinicie a recarga normalmente. Todo puxão precisa de um aviso novo de `pull_warning`.

## Testes
Adicione checagens ao `tests/boss_test.gd` para os itens 1, 3, 5 e 6:
- trocar Pop↔Silhueta mantém a chefe presente;
- o recorte some numa caixa;
- não há dano depois da parada da investida;
- um disparo de recorte causa no máximo um acerto no mesmo alvo.

A regressão completa precisa continuar passando. **Não fazer commit.**
