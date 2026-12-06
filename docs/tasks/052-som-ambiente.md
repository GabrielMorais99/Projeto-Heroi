# 052 — Som ambiente

**Complexidade:** média. Última tarefa da Fase 3 ("Cidade ao vivo") de `docs/plano-anime.md`, depois dos drones (047), do telão ao vivo (048), do público (050) e dos detalhes da rua (051).

## Objetivo
A praça soa viva, por baixo dos sons do herói:
- **trânsito distante:** um rumor grave contínuo de cidade, com passagens de carro e buzinas abafadas de vez em quando, vindo das avenidas;
- **multidão:**
  - murmúrio de cada trecho do público, que cresce quando a luta chega perto ou a nota de estilo sobe;
  - aplauso nos golpes fortes;
  - cliques de celular junto das fotos;
  - **grito da torcida** quando a nota chega a S (sinal `roared` do `CrowdStand`);
- **locutor do telão:** frases em **sílabas inventadas**, sem palavra de língua nenhuma, numa voz sintetizada e passada por um "alto-falante de praça". A voz sai do telão ao vivo. Ele fala de tempos em tempos e se empolga no grito da torcida.

Tudo por **síntese própria**, sem amostras de terceiros, como os efeitos do herói (`tools/make_sounds.py`).

## Decisões de som (do orquestrador)
- **Gerador offline:** um script novo, `tools/make_ambience.py`, em numpy, no estilo do `tools/make_sounds.py` (pode importar as funções dele ou copiar as que precisar). A saída vai para `assets/audio/ambience/`, em 44,1 kHz, mono, 16 bits.
  - Semente fixa: rodar de novo gera os mesmos arquivos.
  - Pico de cada arquivo ≤ −1 dBFS.
  - Total da pasta ≤ 6 MB de WAV. Na importação, o Godot comprime em QOA.
- **Arquivos:**

  | Arquivo | Duração | O que é |
  |---|---|---|
  | `traffic_loop.wav` | ~20 s | rumor grave de cidade: ruído marrom filtrado, com ondulação lenta. Emenda sem clique: o fim faz crossfade com o começo |
  | `car_pass_1..2.wav` | 2–3 s | carro passando longe: ruído com passa-banda que sobe e desce, com Doppler leve |
  | `horn_1..2.wav` | 0,3–0,6 s | buzina distante e abafada (duas notas, passa-baixa) |
  | `crowd_loop.wav` | ~12 s | murmúrio de muitas vozes sem palavras: dezenas de "vozes" de formantes com vogais sorteadas, em ruído filtrado. Emenda sem clique |
  | `crowd_cheer_1..2.wav` | 2,5–3,5 s | grito da torcida: o murmúrio sobe rápido, vira "uôô" agudo e cai |
  | `crowd_applause.wav` | ~1,5 s | aplauso: centenas de estalos curtos de ruído, com densidade que sobe e cai |
  | `shutter_1..3.wav` | <0,15 s | clique de câmera de celular, duas batidas curtas |
  | `announcer_1..6.wav` | 1,2–3 s | frases do locutor em tom normal |
  | `announcer_hype_1..2.wav` | 1,5–3 s | frases empolgadas: mais agudas, mais rápidas, com a última sílaba esticada |

- **Locutor:**
  - Síntese por formantes: um pulso glotal com vibrato leve, filtrado pelos formantes da vogal de cada sílaba, mais consoantes de ruído curto (plosivas e fricativas). As sílabas são CV ou CVC, sorteadas de um inventário próprio, sem formar palavras.
  - Entonação de locutor: a frase sobe e desce e acentua a penúltima sílaba.
  - "Alto-falante de praça": passa-banda entre 300 Hz e 3,5 kHz, saturação leve (tanh) e um eco curto (~90 ms) com cauda de reverb simples.
  - **Original:** não imitar nenhum locutor nem bordão real.
- **Laços em tempo de jogo:** sem editar `.import`. No script, cada `AudioStreamWAV` de laço recebe `loop_mode = LOOP_FORWARD`, `loop_begin = 0` e `loop_end` = número de amostras. Se a importação já tratar o laço pelo próprio WAV, também serve.
- **Volumes:** os sons do herói tocam a −10 dB. A cama ambiente fica bem abaixo:
  - trânsito em torno de −22 dB no centro da praça;
  - murmúrio em torno de −18 dB perto de um trecho;
  - grito e aplauso podem chegar a −8 dB por um instante.
- **Hitstop:** o áudio do Godot não segue o `Engine.time_scale`. Os temporizadores do script usam tempo real (`Time.get_ticks_usec`), sem as pausas, como o `CrowdStand`.
- **Pausa:** os players param junto com a árvore (`process_mode` herdado), e os temporizadores descontam o tempo pausado.
- **Silhueta e 2D:** nesta tarefa o som não muda.

## Estrutura

### `scripts/world/plaza_ambience.gd` (novo, `class_name PlazaAmbience`, `extends Node3D`)
Fica em `scenes/main.tscn`, filho da raiz. No `_ready` cria os players por código e acha o público, o telão e o herói. Use o `node_added` e uma busca adiada, como o `StreetLife` faz.

- **Trânsito:**
  - dois `AudioStreamPlayer3D` com `traffic_loop` nas bocas da avenida sul, por exemplo (±45, 1, 19). Atenuação suave e `unit_size` grande: é cama, não ponto.
  - De 4 a 10 s, uma passagem de carro ou uma buzina num ponto sorteado da avenida, sempre a mais de 25 m do centro da praça.
- **Multidão:**
  - um `AudioStreamPlayer3D` com `crowd_loop` no centro de cada `CrowdStand`, em pontos diferentes do laço para não somarem em fase;
  - **intensidade:** o volume-alvo sobe até +8 dB com o herói a menos de 15 m do trecho, e até +4 dB com a nota de estilo em A ou mais. O volume real segue o alvo em ~1,5 s, em dB;
  - **golpe forte** do herói (`attack_hit` com `screen_shake >= 0.10`, o mesmo corte dos drones e do público):
    - aplauso no trecho mais perto, 0,15 s depois, no máximo um a cada 1,5 s;
    - de 3 a 6 cliques de celular espalhados em 0,4 s pelos trechos a até 30 m;
  - **`roared`** de qualquer trecho: um grito por trecho, com dedupe por trecho dentro de 0,5 s (são três trechos no mesmo quadro), e depois uma frase empolgada do locutor.
    - Depois de um grito, 12 s sem outro, como o papel picado do `StreetLife`: a nota oscilando em volta de S não repete.
- **Locutor:**
  - um `AudioStreamPlayer3D` no telão ao vivo (o nó `LiveScreen` da cidade), com atenuação fraca para ser ouvido da praça inteira;
  - uma frase normal a cada 18 a 35 s, nunca a mesma duas vezes seguidas;
  - frase empolgada no grito;
  - enquanto ele fala, o murmúrio baixa 3 dB.
- **Vozes:** cada tipo de som tem os próprios players; one-shots usam um rodízio pequeno. Sem nós criados por som tocado.
- **Para o teste** (públicos e documentados):
  - contadores `cheers`, `applause`, `shutters`, `lines` e `hype_lines`;
  - `crowd_target_db(i)`;
  - `speak(hype: bool)`, que força uma frase;
  - `last_line() -> String`, com o nome do arquivo.

### `tests/ambience_test.gd` (novo) e `tests/run_all.sh`
1. **Arquivos:**
   - todos os WAV da tabela existem, abrem como `AudioStreamWAV` e são 44,1 kHz mono;
   - lendo o PCM do `.wav` com `FileAccess` (o projeto roda com os arquivos fonte), o pico fica ≤ −1 dBFS;
   - nos laços, a emenda não estala: a diferença entre a última e a primeira amostra é pequena, e o RMS dos 50 ms finais é parecido com o dos 50 ms iniciais;
   - a pasta tem no máximo 6 MB.
2. **Montagem**, carregando `main.tscn`:
   - um player de murmúrio por `CrowdStand`, a menos de 2 m do centro dele, tocando e em laço;
   - dois de trânsito tocando;
   - o do locutor a menos de 3 m do `LiveScreen`.
3. **Reações:**
   - `roared` nos três trechos no mesmo quadro → `cheers` = 3 e `hype_lines` = 1;
   - grito de novo 0,7 s depois → nada novo;
   - golpe forte → `applause` +1 e `shutters` ≥ 3, em tempo real e com `Engine.time_scale = 0`;
   - golpe leve → nada.
4. **Intensidade:**
   - herói a 5 m do trecho norte → o alvo dele fica ≥ 6 dB acima do alvo do trecho leste;
   - herói no centro e nota zerada → todos no volume base.
5. **Locutor:** dez `speak(false)` seguidos, sem repetir a mesma frase duas vezes seguidas.
6. **Orçamento:** o `PlazaAmbience` adiciona no máximo 20 nós.

## Arquivos permitidos
- **Novos:**
  - `tools/make_ambience.py`;
  - `assets/audio/ambience/*.wav` e os `.import` que a importação do Godot gera para eles (gerados, não editados);
  - `scripts/world/plaza_ambience.gd` e `tests/ambience_test.gd`, com os `.uid`.
- **Alterados:**
  - `scenes/main.tscn`, só o nó novo e o `ext_resource`;
  - `tests/run_all.sh`;
  - a linha de `docs/GDD.md` sobre som;
  - o status da Fase 3 em `docs/plano-anime.md`;
  - a seção "Decisões do implementador" no fim deste briefing.
- **Proibido:**
  - `tools/make_sounds.py` (pode importar dele, não alterar) e os WAV existentes;
  - `project.godot`; um layout de bus novo também fica para depois;
  - `scripts/player/*`, `scripts/combat/*`, `scripts/edits/*`, `scripts/enemies/*` e `scripts/ui/*`;
  - `scripts/world/crowd_stand.gd`, `scripts/world/street_life.gd` e os shaders;
  - `.godot/` e os `.import` que já existem.

## Critérios de pronto
- `python tools/make_ambience.py` gera os arquivos.
- `godot_console --headless --path . --import --quit` sem erro.
- `ambience_test` passa, e `crowd_test` e `street_life_test` continuam passando.
- Sem `ERROR` nem `WARNING` novos no log da Arena.
- Ouvir não é possível aqui, então descreva cada som gerado: o que tem em cada faixa de frequência e o envelope. Gere também um espectrograma PNG de `announcer_1`, `crowd_loop` e `crowd_cheer_1` na pasta de rascunho, para o orquestrador conferir a forma.

## Como testar
```bash
python tools/make_ambience.py
godot_console --headless --path . --import --quit
godot_console --headless --path . -s tests/ambience_test.gd
```
No jogo, ficar parado na praça: trânsito ao fundo, murmúrio do público e o locutor de vez em quando. Depois, lutar perto da faixa e subir a nota até S.

## Decisões do implementador
- **Gerador (`tools/make_ambience.py`):**
  - não importa o `make_sounds.py`, porque aquele script grava os sons do herói ao ser importado; copia o estilo (numpy puro, 44,1 kHz, mono, 16 bits);
  - um gerador aleatório por som (semente 52 mais o CRC do nome): mudar um som não muda os outros;
  - filtros sem scipy: de fase zero pela FFT do arquivo inteiro e, quando o filtro anda no tempo (formantes, passa-banda do carro), STFT com Hann na análise e na síntese;
  - pico normalizado em −1,5 dBFS, com folga sobre o −1 do critério;
  - `--spectrograms PASTA` grava um PNG por arquivo (Pillow, colormap feito à mão).
- **Laços:** crossfade de potência constante (1,5 s no trânsito, 1 s no murmúrio). O começo do laço anda de 10 em 10 ms até a emenda ter um passo comum e RMS parecido nos 50 ms das pontas. Os dois levam um bloco `smpl` com o laço inteiro, que o Godot importa como laço ("Detect From WAV"), e o script liga o laço de novo por código.
- **Locutor:**
  - pulso glotal de Rosenberg derivado, com f0 base de 128 Hz (normal) e 158 Hz (empolgado), vibrato de 5,6 Hz (±0,18 semitom, ±0,53 na última sílaba esticada) e tremor lento;
  - quatro formantes em ressonadores de dois polos em cascata, com as trilhas suavizadas em 40 ms (coarticulação);
  - consoantes: plosivas (oclusão, explosão de ruído com faixa pelo ponto de articulação, aspiração pelas formantes da vogal seguinte), fricativas (faixa de ruído), nasais, "l" e o "r" batido;
  - as oito frases são escritas à mão em sílabas CV/CVC inventadas (`LINES` e `HYPE_LINES`), conferidas para não formar palavra de língua nenhuma. O parser exige que a última tônica seja a penúltima sílaba;
  - empolgado: 18 % mais rápido, quase 4 semitons mais agudo, pico de 7,5 semitons na penúltima e a última sílaba esticada (×6) com subida e descida;
  - alto-falante: passa-banda de 300 Hz a 3,5 kHz (4ª ordem) com realce em 2,3 kHz, `tanh` com ganho 2, outro passa-banda (6ª ordem) para cortar o que a saturação criou, eco de 90, 180 e 270 ms (−9, −18 e −26 dB) e cauda de reverb (ruído com decaimento de 0,1 s) a −14 dB.
- **Multidão:**
  - murmúrio: 40 vozes (45 % femininas), sílabas de 130 a 270 ms em frases de 0,8 a 3,5 s com pausa entre elas, vogal sorteada por sílaba, consoante de ruído no começo de 55 % das sílabas e distância própria por voz (ganho e passa-baixa de 2,2 a 4,2 kHz), sobre um fundo de ruído rosa de 200 Hz a 2,5 kHz;
  - grito: 40 e 44 vozes gritando (f0 de 220 a 300 Hz e de 360 a 480 Hz) que entram entre 0,06 e 0,32 s, num "u" que abre em "ô" (15 % gritam "ê"), com F1 e F2 acima dos da fala, vibrato e queda de 6 semitons no fim; o murmúrio do começo some debaixo do grito, e há fôlego de ruído e assobios de torcedor.
- **Script (`PlazaAmbience`):**
  - 17 nós: 2 laços de trânsito, 2 vozes de rua (carro e buzina), 3 murmúrios e 3 gritos (um de cada por trecho), 2 aplausos, 4 cliques e 1 locutor;
  - volumes: o `volume_db` é o nível de perto e o `max_db` fica 2 dB acima dele, para a câmera colada numa fonte não estourar. Atenuação inversa à distância, com estes `unit_size`:
    - trânsito: 50 m, −25 dB cada (os dois somam uns −22 dB no centro);
    - rua: 20 m (carro a −20 dB, buzina a −23 dB);
    - murmúrio: 12 m, −18 dB;
    - grito: 15 m, −9 dB (os três juntos chegam a uns −8 dB no centro);
    - aplauso: 15 m, −10 dB;
    - cliques: 8 m, −14 dB;
    - locutor: 30 m, −13 dB;
  - aplauso e cliques ficam sem o passa-baixa de distância do Godot (`attenuation_filter_db = 0`). Esse filtro escurece conforme o volume final, que já inclui o `volume_db` baixo da cama, e os agudos deles sumiam;
  - intensidade:
    - o aumento por proximidade é um smoothstep entre 15 m e 4 m da área do trecho (das filas até a faixa);
    - o da nota é de +2 dB em A, +3 em S e +4 em SS e SSS;
    - o volume segue o alvo por exponencial em dB (95 % em 1,5 s);
  - carro e buzina tocam parados num ponto sorteado (o Doppler e o passa-banda que sobe e desce estão no arquivo). As avenidas são `AABB` exportadas (a leste-oeste, de z 14,5 a 24,5, e as avenidas norte e sul), sorteadas pela área, com rejeição a 25 m ou menos do centro;
  - golpe em grupo: janela de 150 ms, como o público. O aplauso sai no ponto mais perto do trecho mais perto; os cliques, em figurantes sorteados (`home_position`) a até 30 m do golpe, na altura da mão;
  - grito: o dedupe de 0,5 s e a espera de 12 s seguem o `StreetLife`. A frase empolgada saía 0,4 s depois do grito, no pico dele (a revisão mudou para 1,4 s);
  - locutor:
    - a primeira frase sai de 18 a 35 s depois do início, como as outras;
    - `speak` marca a próxima para depois do fim da frase;
    - "falando" usa o relógio do script (duração do arquivo), não o `playing` do player;
  - **saída:** o `_exit_tree` para todos os players e espera 50 ms. Parar só marca o som para sair; quem o tira do servidor de áudio é a thread de áudio, no ciclo seguinte. Com laços sempre tocando, o encerramento (`quit`) às vezes fechava o driver antes desse ciclo, e o laço vazava com o arquivo ("resources still in use at exit"), o que derrubaria qualquer teste da Arena no `run_all.sh`. Medido no `crowd_test` e no `ambience_test`: sem a espera, vazou em 3 de 6 rodadas; com ela, em nenhuma de 8. Sem o `PlazaAmbience`, o `crowd_test` não vaza;
  - API extra para o teste: `stand_count()`, `crowd_stand(i)`, `crowd_player(i)`, `is_speaking()` e `traffic_event()`, que força um carro ou buzina e devolve o ponto.

## Revisão
O Codex estava no limite de uso e o Gemini sem cota. Revisou um subagente Claude (`godot-code-reviewer`), e o orquestrador conferiu cada achado no código, nos espectrogramas e nos picos medidos dos arquivos.

**Aceitos e corrigidos:**
- **Murmúrio no nível dos golpes com a luta na faixa.** O aumento por proximidade caiu de +8 para +5 dB, e um teto novo (`crowd_max_db`, −13 dB, antes de baixar para o locutor) segura a cama mesmo com o herói colado no trecho e a nota em SSS.
- **Frase empolgada sumia embaixo do grito.** Os dois ocupam a mesma faixa de frequência, e a 0,4 s a frase caía no pico do grito. Agora sai 1,4 s depois, quando o grito sustenta e cai, e 3 dB acima da frase normal (`hype_boost_db`); o `max_db` do locutor acompanha o volume.
- **Aplauso terminava cortado,** com palmas ainda a −20 dB do pico no último quadro. A densidade cai mais cedo e o fim apaga em 0,12 s; o último trecho ficou a −76 dB do pico.
- **"Clique-claque" do celular saía invertido:** a primeira batida caía dentro do fade de 4 ms do arquivo e a soma do toque com o corpo mudava o nível de cada uma. A primeira agora começa em 6 ms e cada batida é normalizada antes do nível; os picos medidos ficaram em 0,84 e 0,57 nos três arquivos.
- **Duas frases do locutor lembravam palavras reais** ("fê-lo", em português, e "gozan"). Trocadas por "na-'ru-vi ru-zin-'te-mo" e "'xe-vu ka-mO-'zu-re".
- **Testes:**
  - o laço é conferido contra o número de amostras lido do bloco `data` do próprio WAV, em vez de refazer a conta do script;
  - o dedupe é testado com o mesmo trecho gritando três vezes no mesmo quadro (sai um grito por trecho);
  - caso novo: luta na faixa com nota SSS, o murmúrio para no teto;
  - o limiar do aumento por proximidade foi para 4 dB e a espera da frase empolgada para 1,2 s, por causa dos valores novos.

**Descartados:**
- **Clique de celular alto demais visto de longe:** com `unit_size` de 8 m e atenuação inversa, a 30 m já fica uns 11 dB abaixo do nível de perto, e os cliques só saem a até 30 m do golpe.
- **Trocar a espera de 50 ms no `_exit_tree` por um autoload que pare o áudio antes do `quit`:** precisaria mexer no `project.godot`, que está com trabalho de outra sessão. A espera fica, com a medição registrada acima.
- **`_looped` muda o `loop_mode` do recurso carregado:** o recurso só é usado por este script e o valor é o mesmo que o `smpl` do arquivo já pede. Inofensivo.

**Verificado:** `ambience_test` com 40 verificações, `crowd_test` (42) e `street_life_test` (66) limpos depois das correções; espectrogramas do aplauso, dos cliques e das frases trocadas refeitos.
