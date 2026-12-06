# Tarefa 042 — Vilões claros no Pop

Complexidade: baixa · Estado: **implementada** (2026-12-06); não foi jogada

## Objetivo
No Pop os vilões continuavam escuros contra o fundo azul-escuro, mesmo com o piso de brilho da
tarefa 037: o piso subia a cor da peça, mas a sombra da cena (`shadow_tint`) a apagava de novo, e
roupa muito escura batia no teto de 4× antes de chegar ao piso.

## O que mudou
- `shaders/toon_character.gdshader`: com `lift_color` ligado a peça vira tinta chapada (sem
  sombra nem luz da cena), e o teto de ampliação da cor foi de 4× para 12×.
- `data/world/styles/pop.tres`: piso de 0,45 para 0,62.

Só o Pop liga o piso; nas outras camadas e no 3D nada muda.

## Verificado
- Capturas `docs/capturas/042-pop-antes.png` e `042-pop-viloes-claros.png`: os quatro se
  destacam do fundo; calça, saia e vestido saem em lilás.
- `sh tests/run_all.sh`.

## Limites
- Colete do Vaia e blusa do Paparazzo ainda saem quase pretos: o filtro do Pop escurece de novo
  o que fica perto do traço.
- O herói não recebe o piso (outro shader, outra sessão).
