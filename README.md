# Projeto Herói

Jogo de ação em terceira pessoa feito em Godot 4.7. O protagonista é o herói mais forte
da cidade e ninguém consegue encostar nele: a graça não é sobreviver, é fechar o combo
com estilo. Ele luta só com as pernas, de mãos no bolso, e com um estalo de dedos troca
a dimensão da luta, teleporta inimigos, congela o tempo ou transforma uma lata de lixo
em arma.

É um projeto pessoal, ainda em desenvolvimento. O nome é provisório.

![Exílio: inimigos jogados para outra camada viram desenho congelado](docs/capturas/023-efeito-exilio.png)

## A ideia

A cidade se chama Vitrine e vive sendo transmitida ao vivo. Cada mídia que mostra a
cidade criou uma versão dela, e essas versões existem de verdade, empilhadas no mesmo
lugar: o Real e oito camadas 2D (Mangá, Neon, Pop, Pixel, Rabisco, Silhueta, Glitch e
Blocos). Golpe só pega em quem está na mesma camada, então trocar de dimensão faz parte
do combo.

Por baixo é um mundo 3D só. O "2D" é câmera ortográfica, eixo travado e filtro de tela;
não são dois jogos separados.

O design completo está em [docs/GDD.md](docs/GDD.md).

## O que já tem

- Combate com chute rápido, chute pesado, combos no chão e no ar, e uma nota de estilo de D a SSS.
- Troca de dimensão: o toque em Q vira o herói num desenho que anda pelas paredes; segurar Q
  transforma a luta numa página de quadrinho, com quadro, onomatopeia e página virando.
- Roda com nove poderes sem custo, só com recarga curta: Parar o Tempo, Antigravidade,
  Golpe Eco, Tele Push, Teleporte, Troca de Lugar, Âncora, Estalo Apontado e Exílio.
- Combo pronto, objetos do cenário que viram feixe, lâmina ou explosão, e Presciência
  (segurando Ctrl, ele desvia de tudo).
- Modo sobrevivência em levas, com inimigos comuns, um perseguidor que rasga a tela para
  ir atrás do herói em outra dimensão e uma chefe.

## Como rodar

Precisa do [Godot 4.7](https://godotengine.org/) (versão padrão, sem .NET).

1. Clone o repositório.
2. Abra o Godot, clique em **Importar** e escolha o `project.godot`.
3. Aperte F5. A cena inicial é `scenes/survival.tscn`.

## Controles

| Tecla | Ação |
|---|---|
| W A S D / mouse | andar / câmera |
| Espaço | pular (no ar, cambalhota) |
| Shift | dash |
| J ou clique esquerdo | chute rápido (segurar: combo automático) |
| K ou clique direito | chute pesado |
| Q | toque: modo desenho · segurar: escolher a dimensão |
| E | toque: lança o poder escolhido · segurar: roda de poderes |
| 1 2 3 4 | atalhos de poder |
| C | combo pronto |
| G | pegar objeto (de novo: transformar) |
| Ctrl (segurar) | Presciência |
| Tab | mostra ou esconde a lista de controles na tela |
| Esc | pausa e modo treino |

## Testes

Os testes de regressão abrem a cena, simulam entradas e conferem o resultado. Com o
executável `godot` no PATH, na raiz do projeto:

```sh
sh tests/run_all.sh
```

## Estrutura

```
scenes/    cenas do jogo (herói, inimigos, mundo, interface)
scripts/   código em GDScript, separado do mesmo jeito
shaders/   filtros de cada camada
data/      recursos .tres (poderes, inimigos, levas, estilos das camadas)
tools/     scripts de editor que montam animações, cidade e inimigos
tests/     testes de regressão
docs/      GDD e capturas
```

## Créditos

- [godot-vrm e Godot-MToon-Shader](https://github.com/V-Sekai/godot-vrm) (MIT), para o modelo do protagonista.
- Animações de [Quaternius](https://quaternius.com/) (CC0) e do Mixamo.
