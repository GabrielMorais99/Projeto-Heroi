# Projeto Herói — Game Design Document (v0.3)

> Nome provisório. Inspirado no *tema* de To Be Hero X (o herói nº 1 que altera a realidade num mundo que alterna entre 2D e 3D).
> **Regra de originalidade:** nenhum personagem, nome, visual, música ou cena do anime é copiado. Protagonista, mundo e elenco são originais. Aproveitamos técnicas e mecânicas, não conteúdo.

> **O que mudou da v0.2 para a v0.3 (27/11/2026):** o herói deixou de depender da Confiança para ter poder. A direção do Gabriel é um protagonista **apelão de propósito**: intocável, sem custo nem carga nos poderes. O desafio saiu de "sobreviver e administrar recurso" e foi para "combar com estilo".

## 1. Pitch
Um herói que **reescreve a realidade** e não tem limite de poder: ninguém o toca, e com um estalar de dedos ele troca a dimensão da luta, teleporta os inimigos, congela o tempo e transforma lixo em arma. O jogo não pergunta se você vai vencer. Pergunta **com quanto estilo**.

## 2. Pilares
1. **Fantasia de poder sem culpa** — o herói é o mais forte do mundo e o jogo deixa isso claro o tempo todo. Não há barra para encher antes de usar um poder.
2. **Estilo como objetivo** — a nota de estilo (D a SSS) mede variedade de chutes, estalos e esquivas. É o que o jogador persegue.
3. **Postura** — ele luta só com as pernas, de mãos nos bolsos, ereto e despreocupado. Nunca entra em guarda.
4. **Realidade como brinquedo** — trocar entre 3D e 2D, entrar em paredes, jogar inimigos em outra dimensão e transformar objetos são ferramentas do combo, não cenas.

## 3. Protagonista (original — nome a definir)
- Arquétipo: o herói nº 1, distante e calmo; o poder dele é "editar" o mundo.
- Assinatura: o **Estalo** de dedos, gatilho de todo poder de realidade.
- Corpo: modelo humanoide com captura de movimento. Chutes altos e longos, giros, esquiva com o mínimo de movimento.
- Manias: joga uma **moeda dourada** quando está parado, ajeita o colarinho depois de um combo longo, provoca os inimigos chamando com os dedos e se agacha à vontade quando ninguém o ameaça.
- **Transformação:** estalo com o mesmo efeito de tela da Pausa (sem parar o tempo) e o cabelo fica branco. Por enquanto é só visual.

## 4. Sistemas centrais

### 4.1 Dimensões
O mundo tem camadas sobrepostas no mesmo espaço 3D: o **Real** e seis **dimensões 2D**, cada uma com um Estilo de Realidade (Neon chapado, Mangá, Pop, Silhueta, Rabisco e Pixel). Golpes só conectam entre quem está na mesma camada; quem está em outra aparece como fantasma.

O Estalo de dimensão tem dois usos:

| Entrada | O que faz |
|---|---|
| **Toque** | **Modo Desenho.** A câmera e o cenário continuam em 3D; só o herói vira um desenho chapado e fica intocável. Andando contra uma parede, ele **entra nela** e passa a andar pela superfície, para os lados e para cima. |
| **Segurar** | Abre a **roda de dimensões** em câmera lenta; o mouse escolhe. O mundo **vira uma página de quadrinho**: a página vira, a luta passa a ser um quadro com borda de nanquim, câmera lateral e movimento travado num plano, com um quadrinho de close do herói (ou do Intruso que rasgou a tela), título do capítulo, número da página e onomatopeias nos golpes. Cada dimensão é um estilo de desenho da página. Voltar ao Real **rasga a página**. |

- Ao estalar para outra dimensão, os inimigos a até 7 m **vão junto**. A luta continua lá.
- **Intruso (perseguidor):** luta no Real com os outros e, quando o herói estala para outra dimensão, vai atrás rasgando a tela, mas só alcança **uma** (a dele). Se o herói for para outra, ele fica para trás; se o herói voltar ao Real, ele fica preso 2 s na dimensão dele antes de voltar. A fuga é trocar de dimensão.
- O chefe tem duas dimensões-lar e só entra nelas, rasgando a tela depois de um aviso.
- Implementação: um único mundo 3D. O "2D" é câmera ortográfica, trava de eixo e filtro de tela. Nunca dois jogos separados.

### 4.2 Estalo de realidade
Oito poderes numa roda (segurar E, câmera lenta, mouse escolhe); o toque em E lança o escolhido. **Atalhos 1–4** lançam quatro poderes na hora, sem roda e até no meio do combo (padrão: Teleporte, Antigravidade, Parar o Tempo, Tele Push); com a roda aberta, apertar 1–4 põe o poder apontado naquele atalho. Nenhum tem custo; cada um tem recarga própria e curta, então dá para encadear poderes diferentes em sequência.

| Poder | Efeito |
|---|---|
| **Parar o Tempo** | Congela os inimigos em volta. Estalar de novo solta o tempo; os golpes dados nesse intervalo estouram juntos. |
| **Antigravidade** | Todos os inimigos a até 12 m sobem devagar e ficam flutuando por 4 s, prontos para o combo aéreo; depois despencam. |
| **Golpe Eco** | Fica armado até o próximo golpe acertar; esse golpe se repete sozinho logo depois, como um fantasma do herói. |
| **Tele Push** | Recorta os inimigos atingidos; em câmera lenta, a mira escolhe onde colar: no chão (caem do alto), em cima de outro inimigo (os dois se machucam) ou numa parede (ficam presos). E confirma, Q cancela. |
| **Teleporte** | Some e reaparece atrás do inimigo mirado. Recarga de 0,35 s, para encadear de um em um. |
| **Troca de Lugar** | Herói e inimigo mirado trocam de lugar. |
| **Âncora / Retorno** | Um uso marca o lugar; o próximo traz o herói de volta. |
| **Exílio** | Joga todos os inimigos a até 14 m, a chefe inclusive, (o raio do Parar o Tempo) para uma camada onde o herói não está, com estalo e um efeito colorido que alterna entre os filtros Pop, Neon, Pixel e Rabisco por 1 s: caem e viram desenho congelado, com o mesmo traço do herói no modo Desenho, na superfície mais perto (na parede, se houver uma colada; senão deitados no chão). Intocáveis até o herói usar de novo, que os traz de volta lançados no ar. |

- **Combo pronto:** uma tecla executa a sequência inteira num alvo: reaparecer atrás dele, lançar, estalar para o 2D levando-o junto, chutar, voltar ao Real, teleportar e fechar com um chute pesado.
- **Objeto transformado:** o herói pega uma lata, um saco de lixo ou uma placa do cenário e o estalo transforma em **feixe**, **lâmina**, **explosão** ou em **bonequinhos** (os inimigos encolhem e ficam parados).
- Poderes fortes mostram letreiros de "sistema" enormes na tela, com textos próprios.

### 4.3 Presciência (intocável)
O herói vê o golpe antes de acontecer: **todo golpe é desviado sozinho, sempre, sem custo**. Ele não sai do lugar. As reações variam: inclinar o tronco, sumir para o lado e voltar, aparar com as costas da mão e o **toureiro**, que conduz o atacante para passar direto.
- **Desvio perfeito:** apertar o dash logo antes do impacto abre uma janela de contra-ataque com dano maior.

### 4.4 Confiança e nota de estilo
- **Confiança:** continua existindo como número do ranking de heróis, mas não limita nada. Começa em 100, não cai abaixo disso e não tem teto. O herói é o primeiro colocado, e o telão da cidade mostra isso.
- **Nota de estilo (D a SSS):** é o que o jogador persegue. Sobe com chutes variados, estalos e esquivas; repetir o mesmo golpe rende cada vez menos; cai com o tempo sem agir. Não libera nem bloqueia poder nenhum.

### 4.5 Combate — base
- Chute leve, chute pesado, lançador, dash, pulo com cambalhota no segundo pulo, Estalo de dimensão e Estalo de realidade.
- Segurar o botão de chute faz o combo sozinho.
- Golpes, inimigos e poderes são dados (`Resource`), não lógica fixa.
- Inimigos derrotados se desfazem em blocos de pixel.
- Inimigos: capanga (Vaia), Intruso (Paparazzo) e chefe (A Montadora), todos humanoides.

## 5. Direção de arte
- 3D estilizado, personagens humanoides com captura de movimento.
- Cidade noturna de heróis: telões de ranking, letreiros de neon, becos, passarelas e escadas metálicas.
- Dimensões 2D como filtros de tela definidos em dados. Onomatopeias, letreiros e símbolos são nossos.
- Som por síntese própria: estalo, chutes, impactos, troca de dimensão e formas do objeto.

## 6. Escopo — fatia vertical
- 1 protagonista, 1 cidade com praça central, 3 tipos de inimigo, 1 chefe.
- Uma onda curta com começo, meio e fim, fechando com a nota de estilo.
- Modo Desenho, roda de dimensões, cinco poderes, combo pronto e objeto transformado.

## 7. Estado do roadmap
Feito: movimento e câmera; troca de dimensão; combate por dados; inimigos e chefe; Confiança e HUD; Edições de Realidade; estilos de tela; modelo animado do protagonista; cidade; vilões humanoides.

Em aberto:
- Rosto próprio para os vilões (hoje usam o corpo do herói repintado).
- Onda com começo e fim.
- Chute esticado: golpe carregado no 2D, com pausa dramática.
- Estalo que acerta de longe e inimigos presos como desenho na parede.
- Estilo de glitch entre as dimensões.
- Efeito de jogo para a Transformação.

## 8. Questões em aberto
- Nome do jogo e do protagonista.
- Plataforma alvo (PC primeiro? controle obrigatório?).
- Tom: sátira de mídia e fama, como no tema, ou mais épico?
- As animações capturadas vieram do Mixamo: uso em jogo é permitido, redistribuir os arquivos soltos não. Decidir como guardar esses arquivos antes de tornar o repositório público.
