# Tarefa 034 — Aviso de golpe e dano em cor na Silhueta

Complexidade: baixa · Estado: **implementado** (2026-12-06)

## Objetivo
Na camada Silhueta, inimigo comum ficava todo preto ao preparar golpe ou apanhar: o aviso laranja e o piscar de dano não apareciam (só quem tem `highlight` ganhava cor). Pendência anotada na tarefa 018. A luta precisa continuar legível nessa camada.

## O que mudou
- `shaders/toon.gdshader`: novo `combat_signal`. Material marcado com ele aparece em cor na Silhueta mesmo em quem não tem `highlight`.
- `data/materials/windup.tres` e `data/materials/hit_flash.tres`: `combat_signal = true`.

Vale para tudo que usa esses dois materiais: capangas, Paparazzo, Montadora, Puxador e o boneco de treino. O resto da Silhueta não muda: fora desses instantes, o inimigo comum continua preto.

## Verificado
- Capturas `docs/capturas/034-silhueta-normal.png` e `034-silhueta-aviso-e-dano.png`: o Vaia com o aviso (laranja vivo) e a Montadora com o piscar de dano (branco), os dois sólidos na camada do herói. A primeira versão destas capturas mostrava inimigos em estado fantasma, com a cor lavada pela transparência; foi refeita.
- Import sem erro e `sh tests/run_all.sh`.

## Não verificado
- Não foi jogado: o piscar de dano dura poucos quadros e só a captura parada foi conferida.
