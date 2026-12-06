# Tarefa 033 — Vilões em traço de desenho

Complexidade: baixa · Estado: **implementado** (2026-12-06)

## Objetivo
Os corpos dos vilões vêm do Mixamo com textura realista (poros, rugas, trama de tecido) e destoavam do herói, que é de anime. Aproximar pela pintura, sem trocar modelos nem baixar nada.

## O que mudou
- `shaders/toon_character.gdshader`: novo controle de desenho.
  - `flatten` (0 a 1): quanto do detalhe fino some. A textura é borrada num raio de UV (`flatten_radius`) e a luz pintada nela cai em `tones` degraus, como sombra de anime.
  - `saturation`: cores mais cheias.
- `VillainLookModel`: `flatten`, `flatten_radius`, `tones`, `saturation` e `light_bands` valem para o corpo inteiro; `CharacterSurfaceStyle.flatten` troca o valor numa peça (negativo = usa o do corpo).
- `tools/build_enemy_villains.gd`: os quatro vilões saem com `flatten = 1`, 3 tons, saturação 1,15, luz da cena em 2 degraus (sombra dura) e contorno de 0,010 para 0,014.
- Cenas `scenes/enemies/looks/*_look.tscn` regeneradas.

## Arquivos
`shaders/toon_character.gdshader`, `scripts/enemies/villain_look_model.gd`, `scripts/enemies/character_surface_style.gd`, `tools/build_enemy_villains.gd`, `scenes/enemies/looks/`, `data/materials/enemies/` (regravados pelo gerador).

## Como ajustar
Mudar os valores em `_new_look` e rodar `godot_console --headless --path . -s tools/build_enemy_villains.gd`. `flatten = 0` volta à textura original.

## Verificado
- Capturas ao lado do herói em `docs/capturas/033-*.png` (antes e depois do Puxador, elenco, herói e Vaia, Montadora).
- Import sem erro e `sh tests/run_all.sh`.

## Limites
- A pintura não muda proporção nem feição: os rostos continuam de gente real (o herói tem olhos grandes e rosto liso). Para igualar de verdade, só trocando os modelos.
- De muito perto, o rosto mostra manchas onde a luz pintada na textura muda de degrau.
- Não foi jogado.

## Camadas 2D (conferido depois, 2026-12-06)
Os quatro vilões foram capturados nas oito camadas (`docs/capturas/033-camada-*.png`): nenhum defeito da pintura nova (sem mancha, sem cor errada, contorno e silhueta inteiros). Comparado com a pintura antiga em Pop, Glitch e Blocos: igual ou um pouco mais legível.

Problema que já existia e continua: Vaia e Paparazzo, de roupa escura, quase somem no fundo escuro de Glitch e Blocos e ficam apagados no Pop. É do filtro dessas camadas com roupa escura, não da pintura.
