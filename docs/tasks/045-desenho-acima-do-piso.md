# Tarefa 045 — Desenho deitado acima do piso dos bairros

Complexidade: baixa · Estado: **implementada** (2026-12-06)

## Problema (relato do Gabriel jogando, 2026-12-06)
No Modo Desenho, com o herói deitado no chão, só sobravam pedaços dele à vista no Pátio do
Fliper e em outros bairros: "fica ruim de ver o personagem nesse piso".

## Causa
O chão de colisão fica em y = 0, mas cada bairro tem uma capa de piso só visual por cima:
ladrilho, pedra, compensado e concreto a 4,5 cm, juntas a 5,4 cm e o brilho do Fliper a 6,5 cm.
O desenho deitado ficava a 3 cm, dentro da capa. Na praça não há capa, por isso lá aparecia.

## O que mudou
- `scenes/player/player.tscn`: `floor_lift = 0.08` no visual do herói (o script não mudou).
- `scripts/world/plane_lock.gd`: `GAP_FLOOR_LIFT` de 0,03 para 0,08, para o inimigo exilado
  deitado no chão não afundar do mesmo jeito.

## Verificado
- Captura `docs/capturas/045-desenho-sobre-o-piso.png`: herói inteiro no Fliper, nas Bancas e
  na praça.
- `sh tests/run_all.sh`.

## Limites
- Na praça o desenho passa a flutuar 8 cm; de cima não se nota.
- Se uma capa de piso nova passar de 7 cm, o problema volta. O certo, mais adiante, é medir a
  altura do piso visível em vez de usar um número fixo.
- O exilado deitado não foi capturado, só o herói.
