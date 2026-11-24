# Projeto Herói — Game Design Document (v0.1)

> Nome provisório. Inspirado no *tema* de To Be Hero X (poder vindo da confiança do público, mundo que alterna entre 2D e 3D).
> **Regra de originalidade:** nenhum personagem, nome, visual, música ou cena do anime é copiado. Protagonista, mundo e elenco são originais.

## 1. Pitch
Um herói cujo poder é praticamente ilimitado — ele **reescreve a realidade** — mas cujo teto de poder depende de quanto o público confia nele. Com um estalar de dedos ele muda a própria "dimensão" da luta: de uma arena 3D livre para um plano 2D estilo jogo de luta, e de volta, no meio do combo.

## 2. Pilares
1. **Combate rápido e expressivo** — cancelamentos, combos aéreos, golpes legíveis; nada de câmera tremida para esconder animação.
2. **Variedade de demonstração de poder** — cada luta deve mostrar formas diferentes de usar o poder.
3. **Confiança como recurso** — estilo, resgates e precisão aumentam o teto de poder; falhas o reduzem.
4. **Troca de dimensão como mecânica, não só visual** — cada modo muda câmera, movimento, golpes e ritmo.

## 3. Protagonista (original — nome a definir)
- Arquétipo: o herói nº 1, distante, quase divino; o poder dele é "editar" o mundo.
- Assinatura: o **Estalo** (snap) — gatilho da troca de dimensão e das edições de realidade.
- Visual: silhueta limpa e reconhecível nos dois modos (3D cel-shaded / 2D chapado com traço).

## 4. Sistemas centrais

### 4.1 Estalo de Dimensão
| | Modo 3D (Arena) | Modo 2D (Plano) |
|---|---|---|
| Câmera | Perspectiva, 3ª pessoa de ação | Ortográfica, lateral |
| Movimento | Livre em 3 eixos, dash omnidirecional | Travado num plano, pulos/dashes estilo luta |
| Golpes | Varreduras amplas, lançadores, multi-alvo | Combos rápidos, cancelamentos, frame-data apertado |
| Animação | Fluida (60 fps) | "Em 2s/3s" (stepped) estilo anime |
| Shader | Cel shading + outline | Flat + traço grosso, paleta reduzida |

- Trocar de modo **no meio do combo** = técnica de cancelamento (Dimension Cancel), custa confiança, dá dano/hitstun bônus.
- Implementação: **um único mundo 3D**. O "2D" é câmera ortográfica + travamento de eixo + troca de shader + animação stepped. Nunca dois jogos separados.

#### Dimensões como camadas (v0.2)
O herói não "muda a câmera": ele **entra em outra dimensão**. O mundo tem várias camadas sobrepostas no mesmo espaço:
- **Real** (3D, render limpo) e várias **dimensões 2D**, cada uma com seu Estilo de Realidade (Neon, Mangá, Pop, Silhueta, Rabisco…).
- Cada personagem pertence a **uma** dimensão. **Golpes só conectam entre quem está na mesma dimensão.** Quem está em outra camada aparece como "fantasma" (desbotado, translúcido) e não toca nem é tocado.
- O **Estalo** leva o herói para a próxima dimensão do ciclo. Capangas comuns vivem só na Real: entrar numa dimensão 2D deixa o herói **fora do alcance** deles.
- **Arrastar (Dimension Cancel):** estalar durante um combo que acertou leva junto as vítimas em hitstun. O juggle continua a sós, na dimensão nova.
- **Intrusos:** inimigos especiais (e chefes) têm uma **dimensão-lar** e só conseguem entrar nela. Se o herói estiver lá, o Intruso "rasga" a tela e entra depois de um aviso (~1 s). Fugir para outra dimensão é a resposta, e é aí que a luta vira um jogo de posicionamento entre camadas.
- **Limite natural:** se esconder não gera acertos. Sem acertos a Confiança decai, e com Confiança baixa o herói perde a Presciência (abaixo).

#### Presciência (desvio automático)
O herói é o nº 1 porque **vê o golpe antes de acontecer**: quase nada o acerta.
- Com Confiança no **tier 1 ou maior**, todo golpe que o acertaria é **desviado automaticamente**: passo lateral instantâneo deixando uma imagem residual, com um micro-slowmo. Cada desvio automático custa Confiança (padrão −3).
- **Desvio perfeito:** apertar dash até ~0,15 s antes do impacto desvia **sem custo**, ganha Confiança (+4) e abre uma janela de contra-ataque (0,5 s com dano +25%).
- No **tier 0** a Presciência apaga e os golpes acertam normalmente. Perder a confiança do público tira literalmente o poder dele.
- Fantasia: o jogador se sente intocável, e o desafio é **manter a Confiança** (variedade, estilo, não se esconder) para continuar intocável.

#### Estilos de Realidade (efeitos dimensionais)
O estalo não muda só a câmera: muda a **linguagem visual inteira** da tela, como se o herói reescrevesse o "meio" em que a cena é desenhada. Cada estilo é um filtro de tela (pós-processo) definido em dados, e o jogo alterna entre eles nos estalos e nas Edições de Realidade:

| Estilo | Técnica | Uso sugerido |
|---|---|---|
| **Mangá** | P&B, tinta chapada, hachura nas sombras, linhas de velocidade | golpes pesados, momentos de tensão |
| **Pop** | retícula (halftone), cores saturadas, onomatopeias originais | combos longos, Manifestação |
| **Silhueta** | tudo preto chapado, só o acento do herói e os efeitos em cor | finalizadores, estalo decisivo |
| **Neon chapado** | posterização forte, paleta reduzida de 3–4 cores vivas | modo 2D padrão |
| **Rabisco** | traço de giz/lápis, cores vazando, tremor | Edição "Reescrever", poder instável (confiança baixa) |
| **Real** | o render 3D "limpo" (cel shading) | modo 3D padrão |

- Troca **instantânea** no frame do estalo (corte seco, não transição), com flash e micro-pausa.
- Regras: os estilos são técnicas genéricas de ilustração; onomatopeias, símbolos e composições são **nossos** (nada de copiar cenas ou letreiros do anime de referência).
- Mudar de estilo em sequência rápida durante um combo é recompensado (Confiança), reforçando o pilar "variedade de demonstração de poder".

### 4.2 Edições de Realidade (habilidades)
Primeiro conjunto candidato (escolher 3 para o vertical slice):
- **Pausa** — congela o tempo local por ~1s (inimigos e projéteis).
- **Inverter** — inverte a gravidade de um alvo/área.
- **Reescrever** — transforma um objeto do cenário em arma/projétil.
- **Eco** — o próximo golpe se repete como duplicata atrasada.
- **Recorte** — "apaga" um pedaço do cenário, abrindo caminho ou derrubando inimigos.

### 4.3 Medidor de Confiança
- Valor 0–100 visível no HUD (no pulso do personagem, estilo diegético — design próprio).
- **Sobe:** combos variados (não repetir o mesmo golpe), resgatar civis, finalizações estilosas, sem levar dano.
- **Desce:** levar dano, civis feridos, destruição excessiva, repetir golpes.
- **Efeito:** define o *teto* de poder — quais Edições estão disponíveis e a força delas. Confiança máxima libera uma **Manifestação** (super cinematográfica).

### 4.4 Combate — base
- Leve / Pesado / Lançador / Esquiva / Estalo / Edição.
- Hitstop, screen shake leve, partículas de impacto, cancel windows definidos em dados (não hardcoded).
- Inimigos: 3 arquétipos no slice (fraco em grupo, pesado com armadura, rápido aéreo) + 1 chefe.

## 5. Direção de arte
- 3D estilizado com cel shading + outline (inverted hull).
- Modo 2D: mesmos modelos, shader chapado, animação stepped, câmera ortográfica, efeitos 2D desenhados.
- Referências de *técnica* (não de conteúdo): jogos de luta 3D com visual anime, animação limitada estilo anime.

## 6. Escopo — Vertical Slice
- 1 protagonista, 1 arena urbana, 3 tipos de inimigo, 1 chefe.
- Estalo de Dimensão funcionando com Dimension Cancel.
- 3 Edições de Realidade.
- Medidor de Confiança completo com Manifestação.
- Meta: jogável em ~3–4 semanas.

## 7. Roadmap técnico
1. Personagem cápsula em 3D: movimento, dash, pulo, câmera.
2. Troca de dimensão: câmera ortográfica + trava de eixo + troca de shader.
3. Sistema de combate data-driven (golpes como Resources com hitbox/frames/cancels).
4. Inimigo básico + hit reactions + hitstop.
5. Medidor de Confiança + HUD.
6. Edições de Realidade (Pausa, Inverter, Eco).
7. Shaders cel/outline e animação stepped.
8. Chefe + polimento.

## 8. Questões em aberto
- Nome do jogo e do protagonista.
- Plataforma alvo (PC primeiro? controle obrigatório?).
- Tom: sátira de mídia/fama como no tema, ou mais épico?
- Modelos 3D: assets prontos (Mixamo/Kenney), modelagem própria ou geração por IA?
