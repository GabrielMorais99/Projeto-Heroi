# Tarefa 040 — Vilões de anime

Complexidade: média · Estado: **implementada** (2026-12-06); não foi jogada

## Objetivo
O Gabriel fechou a direção em 2026-12-06: o jogo continua 3D, mas tem de parecer um anime sendo
jogado. Os vilões eram personagens realistas do Mixamo pintados em traço de desenho (tarefa 033),
e a pintura não mudava as feições. Aqui os quatro vilões trocam de corpo para personagens de
anime, do mesmo tipo do herói.

## O que mudou
- **Corpos novos** em `assets/models/enemies/anime_*.scn` (11 MB no total), convertidos de quatro
  modelos CC0 do VRoid. Origem, conversão e licença em
  `assets/models/enemies/ORIGEM_PERSONAGENS_ANIME.txt`.
  | Vilão | Corpo | Pintura |
  |---|---|---|
  | Vaia | `anime_rapaz` | colete vinho, gravata e tênis amarelos, cabelo castanho, tom de pele sorteado |
  | Paparazzo | `anime_moca` | uniforme preto, laço magenta, cabelo roxo |
  | Puxador | `anime_alto` | colete vinho escuro, gravata e sapatos dourados, cabelo loiro |
  | A Montadora | `anime_gotica` | vestido preto como veio, cabelo branco |
- **Gerador** (`tools/build_enemy_villains.gd`): estilos pelos nomes de material do VRoid
  (`Tops`, `Bottoms`, `Shoes`, `_HAIR`, `_SKIN`). `_face_styles()` trata o rosto: olhos, boca,
  sobrancelha e cílios sem contorno e sem luz da cena, e a pele do rosto também sem luz, para a
  sombra em degraus não riscar a cara. `flatten` foi a zero: a textura de anime já é chapada.
- Os adereços (megafone, câmera, monopé, lâminas) e as tabelas de golpe não mudaram.
- A expressão de bravo do VRM vai fixada na malha na conversão.
- Saíram do repositório os corpos do Mixamo e o `ORIGEM_PERSONAGENS_MIXAMO.txt`.

## Fora do escopo / limites conhecidos
- Cabelo e saia não balançam: as molas do VRM não foram convertidas.
- A Montadora deixou de ter roupa branca: o vestido é preto e tingir de branco estourava a
  textura. As lâminas ficam em parte escondidas pelas mangas e pela saia.
- São modelos de exemplo do VRoid, conhecidos; identidade visual final pede personagens próprios.
- Camadas 2D conferidas por captura (`docs/capturas/040-camadas-*.png`): os quatro se leem em
  Neon, Mangá, Silhueta, Rabisco, Pixel, Glitch e Blocos. No Pop continuam escuros (Vaia e
  Paparazzo os mais apagados), como já era antes da troca de corpo (tarefa 037).

## Como testar
- `godot_console --headless --path . -s tools/build_enemy_villains.gd` regenera os looks.
- `sh tests/run_all.sh`.
- Capturas: `docs/capturas/040-*.png` (elenco parado, em ação, e de perto).
