# Tarefa 037 — Roupa dos vilões clareada no Pop

Complexidade: baixa · Estado: **implementado** (2026-12-06)

## Objetivo
No Pop, Vaia e Paparazzo (roupa escura) ficavam apagados no fundo escuro. O contorno claro da tarefa 036 não funciona ali: o filtro do Pop desenha o próprio traço preto por cima. Clarear a roupa deles só nessa camada, sem mexer no filtro.

## O que mudou
- `shaders/toon_character.gdshader`: `lift_color`. O alfa é um piso de brilho: o que está abaixo dele sobe até o piso mantendo a cor da peça; o que é preto de verdade (sem cor para ampliar) é preenchido com a cor de `lift_color`.
- `RealityStyle.character_lift` (alfa zero desliga) e `VillainLookModel` aplicando-o nas malhas quando o estilo da dimensão muda, junto com o contorno da 036.
- `data/world/styles/pop.tres`: `character_lift = Color(0.55, 0.6, 1, 0.45)` (piso 0,45; preto vira azul-lavanda).

Nas outras camadas e no Real nada muda (`character_lift` zerado).

## Verificado
- Capturas `docs/capturas/037-pop-antes.png` e `037-pop-roupa-clareada.png`: os quatro vilões legíveis, cada um com a cor da própria roupa.
- Pixel conferido: sem mudança.
- Import sem erro e `sh tests/run_all.sh`.

## Limites
- Vermelho escuro clareado puxa para o rosa (o moletom do Vaia e a camisa do Puxador); combina com o Pop, mas é diferente do Real.
- O herói não recebe o piso (outro shader, outra sessão).
- Não foi jogado.
