# Plano — ambientação, cinemática e poderes de anime (v1, 05/12/2026)

Objetivo: o jogo **parecer e se comportar como um anime de herói de ação**, no espírito do tema de To Be Hero X: cidade que vive de transmissão e fama, troca de estilo a cada estalo, lutas em plano longo e um herói intocável de mãos no bolso. Sem copiar personagens, nomes, emblema, roupa, planos ou músicas.

## Onde estamos (05/12)
- **Cidade:** gerada por `tools/build_hero_city.gd` (1500 linhas) em `scenes/world/hero_city.tscn`, com cores chapadas nos shaders `toon` e `building`. A pasta `assets/textures/` está vazia.
- **Iluminação:** o `Environment` de `scenes/main.tscn` usa fundo de cor sólida e luz ambiente. Não tem céu, brilho (glow), tonemap nem névoa.
- **Já existe:** estilos de tela por camada, ruptura do estalo, letreiros de "sistema", página de quadrinho, moeda, toureiro, aparar, dissolver em pixel, objeto transformado, transformação e provocação.
- **Não existe:**
  - contorno no cenário;
  - cinemáticas e planos de câmera;
  - quadros de impacto e linhas de velocidade;
  - público na rua e transmissão ao vivo da luta;
  - som ambiente e música.

## O que a pesquisa trouxe
- O anime mistura cenários 3D dinâmicos com personagens e momentos 2D. Os arcos alternam 3D e 2D, e os clímax viram ilustração de quadrinho, arte "corporativa" e 2D com quadros de impacto fortes.
- As lutas usam **planos longos**, sem câmera tremida para esconder a animação.
- Técnicas de jogos de anime que servem aqui:
  - sombreamento em 3 faixas, que já temos;
  - linha e sombra levemente "tremidas", como pintura à mão;
  - pós-processo de filme no fim: grão, halo de luz e leve aberração cromática;
  - quadros de impacto: um instante em preto e branco invertido, com linhas radiais;
  - linhas de velocidade como vinheta procedural.
- Detalhes e fontes: Cérebro, `Pesquisa/Ambientacao de anime - plano (2026-12-05).md`.

## Fases

Cada fase vira tarefas `docs/tasks/025+` no ciclo do AGENTS.md: o Codex implementa e Codex e Gemini revisam.

### Fase 1 — Luz e atmosfera (rápida, muda a cara do jogo)

**Status:** feito.

- **Environment:** tonemap linear (o AgX, testado, desbotava as cores chapadas) e glow forte só no que emite (neon, telões, janelas acesas, efeitos de estalo). A pintura de chão não brilha.
- **Céu:** shader próprio de céu pintado, com gradiente, nuvens chapadas em 2–3 tons e lua ou sol estilizado.
- **Névoa:** névoa de profundidade em azul ou violeta, que separa os planos como fundo de anime. Névoa volumétrica leve nos refletores e luzes da rua.
- **Contorno do mundo:** passe de tela que lê profundidade e normais. Traço grosso perto e fino longe; personagens com traço mais forte que o cenário.
- **Acabamento de filme:** grão sutil, halo nas luzes e vinheta. Tudo desligável no menu.
- **Complexidade:** média. O contorno por profundidade é alta.

### Fase 2 — Texturas pintadas (o pedido original)

**Status:** feita. Chão (tarefa 032), prédios (tarefa 035), telhados e muros (tarefa 039) e grafite e pôsteres rasgados (tarefa 041). Fora do plano original, o herói ganhou o terno branco de nº 1 pintado e a sombra dura de anime (tarefa 049).

- **Sem baixar arquivos:** as texturas nascem nos próprios shaders, em coordenadas de mundo, no estilo "fundo de anime" (gradientes suaves e manchas grandes, quase sem ruído fino).
- **Chão:**
  - asfalto com granulado largo e manchas;
  - faixas de pedestre e pintura gastas;
  - calçada em placas com junta;
  - meio-fio com desgaste.
- **Prédios:**
  - painéis e frisos por andar;
  - sujeira escorrida sob as janelas;
  - escurecimento pintado na base, no lugar de oclusão de ambiente;
  - janelas com cortina e persiana, além das acesas;
  - aparelhos de ar-condicionado e varandas em relevo simples.
- **Telhados e muros:** concreto manchado, grafite próprio e pôsteres rasgados nas colunas da Rua das Bancas.
- **Nas outras camadas:** no Silhueta e nos estilos 2D, as texturas somem ou viram retícula, para manter a leitura do filtro.
- **Complexidade:** média.

### Fase 3 — Cidade ao vivo (a "Vitrine" de verdade)
**Status:** feita. Drones (tarefa 047), telão ao vivo (tarefa 048), público (tarefa 050), detalhes da rua (tarefa 051) e som ambiente (tarefa 052).

- **Telão da praça:** mostra a luta **ao vivo** por uma câmera de drone (SubViewport), com o placar do Índice e o herói em nº 1.
- **Drones-câmera:** voam em volta da luta. Os flashes de foto disparam nos golpes fortes.
- **Público:**
  - figurantes simples nas bordas da arena, atrás de faixas;
  - aplaudem, fotografam e fogem dos golpes;
  - a nota de estilo alta faz a torcida gritar.
- **Detalhes da rua:** papel picado e folhetos voando; letreiros que piscam e trocam de anúncio; vapor saindo do chão.
- **Som ambiente:** trânsito distante, multidão e locutor do telão em sílabas inventadas, por síntese própria.
- **Complexidade:** média. O telão ao vivo é alta, pelo custo de desempenho.

### Fase 4 — Cinemáticas
**Status:** em andamento, diretor de cinemática e abertura (tarefa 053) feitos.

- **Diretor de cinemática:** planos de câmera definidos em dados (`CinematicShot`: trilho, alvo, lente, duração, corte ou transição). Enter pula qualquer cinemática.
- **Abertura:**
  1. plano geral da cidade à noite;
  2. o telão do Índice;
  3. o herói entrando a pé, mãos no bolso, em plano longo;
  4. cartão de apresentação congelado: nome, "Nº 1 do Índice" e uma frase.
- **Cartões de round:** o lugar e a onda em letreiro de TV. **Entrada da Montadora:** corte de câmera para a Torre do Sinal, com a tela "editada".
- **Golpe final do round:** faixas pretas de cinema, câmera lenta, quadro de impacto e corte para o plano do drone mostrando todos no chão.
- **Fim de jogo:** capa de revista ou manchete de jornal com rounds, nota e recorde.
- **Complexidade:** alta.

### Fase 5 — Linguagem de luta de anime
- **Quadro de impacto:** 2–3 quadros em preto e branco invertido, com linhas radiais, nos golpes pesados e finalizações.
- **Linhas de velocidade:** no dash, no teleporte e na corrida.
- **Rastros (smear):** nos chutes, com zoom curto de câmera junto do hitstop.
- **Câmera de plano longo:** enquadra o herói e o bando juntos, com pouco tremor (o tremor fica só para impactos grandes).
- **Onomatopeias próprias:** em português, desenhadas em 3D no ponto do impacto.
- **Animação em "2s":** opcional, a 12 quadros por segundo nos estilos 2D, como desenho animado.
- **Complexidade:** média.

### Fase 6 — Poderes mais perto do X (mecânica, não visual)
| Poder | O que faz | Situação |
|---|---|---|
| Estalo apontado | Aponta com dois dedos e estala de longe: anéis giram em volta, o bando sobe e congela no ar, e cai todo junto ao soltar | novo |
| Chute esticado | Golpe carregado no 2D: a perna atravessa o quadro em perspectiva exagerada, a cena pausa, e todos na linha caem juntos | em aberto no GDD |
| Torcer o espaço | O cenário gira em espiral em volta de um inimigo e o arremessa | novo |
| Preso na parede | O inimigo vira desenho colado no muro até o herói soltar | feito |
| Camada Glitch | Nova dimensão 2D em magenta e ciano, com fatias fora de registro | em aberto no GDD |
| Camada Blocos | O mundo se desfaz em cubos e escadas tortas, e os inimigos tropeçam | feito |
| Gestos | Ajeitar o punho ao limpar o round, sorriso leve na finalização e pose de descanso no telhado | parte existe |
- **Complexidade:** alta (troca de dimensão e shaders).

## Ordem sugerida
1 → 2 → 5 → 6 → 3 → 4. Luz e textura mudam a cara do jogo rápido. Luta e poderes são o que se joga. Cidade viva e cinemáticas fecham a ambientação.

## Decisões do Gabriel
1. **Horário:** noite com neon, como hoje, ou entardecer saturado? Dá para ter os dois por round.
2. **Música:** trilha épica própria por síntese, em camadas que sobem com a nota de estilo, ou ficar só com som ambiente por enquanto?
3. **Nome do herói** para o cartão de apresentação, que ainda está em aberto no GDD.
