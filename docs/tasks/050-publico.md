# 050 — Público na praça

**Complexidade:** média. Terceira tarefa da Fase 3 ("Cidade ao vivo") de `docs/plano-anime.md`, depois dos drones (047) e do telão ao vivo (048).

## Objetivo
Figurantes nas bordas da praça, atrás de faixas de isolamento, reagindo à luta:
- aplaudem e balançam parados;
- **fotografam** com o celular nos golpes fortes (brilho de flash na tela do celular);
- **fogem** quando a luta chega perto e voltam depois;
- com **nota de estilo S ou mais**, a torcida inteira pula de braços para cima ("grita").

O som da torcida fica para a tarefa de som ambiente. Aqui sai só o sinal `roared`.

## Decisões de arte (do orquestrador)
- **Recorte 2D de "mob" de anime**, não boneco 3D. Cada figurante é um quad que gira só no eixo Y para a câmera, com a figura desenhada no shader por SDF:
  - cabeça redonda com tampa de cabelo, sem rosto;
  - tronco arredondado com a roupa, braços e pernas;
  - contorno de nanquim de 2 a 3 px de tela, filtrado por `fwidth`.
  - O público de fundo de anime é desenhado assim, chapado. Custa uma draw call por grupo.
- **Variação** sorteada por figurante: cor da roupa numa paleta noturna (azul, vinho, mostarda, verde-petróleo, cinza, branco), tom de pele, cor e formato do cabelo (curto, comprido, boné), altura entre 1,55 e 1,85 m e largura.
  - **Adereço** em 1 de cada 4: celular (retângulo escuro com tela clara) ou cartaz branco com **"[1]"** (o emblema do herói, só retângulos).
- **Luz:** `unshaded`, com cores já escurecidas para a noite (fator `night` ~0,55), e névoa ligada para sumir com a cidade. A tela do celular e o flash ficam acima de 1 para o glow pegar.
- **Silhueta** (`global uniform float silhouette_mode`): papel como o cenário (`paper_color` 0,70 / 0,67 / 1,0 × 0,82 a 1,0), com o contorno em tinta clara.
- **Faixa de isolamento:**
  - postes finos de 1,1 m a cada 3 m;
  - fita amarela de 0,1 m a 1,0 m de altura, com o texto "ÁREA DA TRANSMISSÃO" em `Label3D` preto a cada 6 m, dos dois lados;
  - material `toon.gdshader` com `scenery = true`, sem colisão e sem sombra.

## Estrutura

### `scripts/world/crowd_stand.gd` (novo, `class_name CrowdStand`, `extends Node3D`)
Um trecho de público ao longo do eixo X local. O público fica atrás da faixa, no Z local negativo, e olha para +Z (a praça).

**Exports:**
- `length` = 20,0, `rows` = 2, `spacing` = 1,2, `row_gap` = 1,1 e `random_seed` = 0;
- `tape_offset` = 1,0: a faixa fica em z = +`tape_offset`, e a primeira fila em z = 0;
- `flee_radius` = 6,0, `flee_distance` = 3,0, `flee_time` = 2,5 s e `personal_space` = 2,0;
- `cheer_rank` = 5 (S, em `StyleRank.RANKS`);
- `photo_share` = 0,25, a fração que fotografa num golpe forte;
- `heavy_shake` = 0,10, o mesmo corte de golpe forte dos drones.

**No `_ready`, por código:**
- `MultiMeshInstance3D` "Figures": um `QuadMesh` de 1 × 2 m com centro a 1 m do chão, um por figurante. O jitter de ±0,25 m em X/Z sai do `random_seed`, determinístico. `INSTANCE_CUSTOM` leva:
  - `r`: semente do visual;
  - `g`: fase da animação;
  - `b`: estado;
  - `a`: instante em que o estado começou (`Time.get_ticks_msec()/1000` com `fmod` de 1000).
- A faixa: postes e fita, como acima.

**Estados**, como `enum`:
- `IDLE`: balança e às vezes aplaude;
- `CLAP`: aplauso, 1,2 s;
- `PHOTO`: celular erguido, 1,5 s, com flash de 0,15 s no começo;
- `FLEE`: corre para longe, braços erguidos;
- `RETURN`: anda de volta;
- `CHEER`: pula com os braços para cima, enquanto a nota estiver alta.

**Reações:**
- **`attack_hit(attack, target)` do herói** (achar pelo grupo `player`): o ponto do golpe é o `target.global_position`, ou o do herói se `target` for nulo.
  - Quem estiver a menos de `flee_radius` do ponto foge `flee_distance` m para longe dele, só no plano XZ e **sem passar da faixa** (z local ≤ 0). Depois de `flee_time`, volta para o lugar.
  - **Golpe forte** (`attack.screen_shake >= heavy_shake`): `photo_share` dos figurantes a menos de 30 m fotografa. Atraso de 0 a 0,2 s em tempo real, como os drones. Outros 30% aplaudem.
- **Herói** a menos de `personal_space` de um figurante: ele foge, como num golpe.
- **Nota de estilo:** procurar o `StyleRank` como o `survival_director` faz (`find_children("*", "StyleRank", true, false)`) e ler `rank()` a cada 0,25 s.
  - Com `rank() >= cheer_rank`, todo mundo que não está fugindo entra em `CHEER`, com fases diferentes. Quando cai, volta para `IDLE`.
  - Na subida, emitir `signal roared` uma vez.

**Desempenho:**
- Toda a animação (balanço, pulo, braços, flash) roda no shader, por `TIME` e `INSTANCE_CUSTOM`.
- O script só escreve no `MultiMesh` quando um estado muda. A cada quadro, só mexe nas posições de quem está fugindo ou voltando.
- Sem nós por figurante.

**Para o teste** (públicos e documentados):
- `figure_count() -> int`;
- `figure_state(i) -> int`;
- `figure_position(i) -> Vector3` (global, nos pés);
- `home_position(i) -> Vector3`.

### `shaders/crowd_figure.gdshader` (novo)
- `spatial`, `unshaded`, `cull_disabled`, `depth_draw_opaque`, recorte por `ALPHA_SCISSOR_THRESHOLD`.
- **Vértice:** billboard só em Y. Cada instância tem a base no chão; a largura segue o vetor direito da câmera projetado no plano XZ. Na ortográfica (modo 2D), o mesmo vetor serve.
  - O pulo do `CHEER` e o passo do `FLEE` e do `RETURN` sobem e descem o quad.
- **Fragmento:** desenha a figura por SDF no espaço do quad, com braços conforme o estado:
  - baixos no `IDLE`;
  - batendo no `CLAP`;
  - um erguido segurando o celular no `PHOTO`;
  - os dois para cima no `CHEER` e no `FLEE`.
  - O flash do `PHOTO` é um brilho na ponta do celular, acima de 1, que apaga em 0,15 s.
- **De longe:** o contorno não pode serrilhar nem sumir; use `fwidth` nas distâncias.

### `scenes/main.tscn`
Um `Node3D` "Crowd" com três `CrowdStand`:
- **Norte:** posição (0, 0, −23,5), olhando para +Z, `length` 40;
- **Oeste:** (−23,5, 0, −6), girado +90° em Y para olhar o centro, `length` 28;
- **Leste:** (23,5, 0, −6), girado −90°, `length` 28.

Não ponha público no lado sul: a avenida corta a praça ali (z de 13 a 26), e a câmera do jogo fica atrás do herói. Confira os trechos contra os objetos da praça (postes, bancos, quiosques, palco) e ajuste posição e comprimento para nenhum figurante nascer dentro de um sólido.

### `tests/crowd_test.gd` (novo; e acrescentar `crowd_test` no `tests/run_all.sh`)
Com `scenes/main.tscn`:
- **Montagem:**
  - existem 3 `CrowdStand`, e cada um tem `figure_count()` coerente com `length / spacing × rows`;
  - nenhum figurante está dentro de sólido: consulta de esfera de 0,3 m a 1 m do chão, máscara 1;
  - todos estão atrás da faixa: z local ≤ 0,3.
- **Fuga:** emita `attack_hit` com um alvo falso, um `Node3D` posicionado (ou `null`) e o herói teleportado para perto do trecho norte.
  - Quem estava no raio entra em `FLEE`, e em 0,5 s a distância até o golpe cresceu;
  - ninguém passa da faixa;
  - depois de `flee_time` + 3 s, todos estão de volta a menos de 0,3 m de casa.
- **Foto:** um golpe forte põe pelo menos 1 figurante em `PHOTO` em até 0,3 s, e um golpe leve nenhum.
- **Torcida:** dê pontos ao `StyleRank` até `rank() >= 5`.
  - Em até 0,5 s, todos os que não fogem estão em `CHEER`, e `roared` saiu uma vez.
  - Zerando os pontos, voltam do `CHEER`.
- **Escrita no MultiMesh:** um contador de chamadas, só para o teste, mostra que nada foi escrito em 1 s parado e sem eventos.

Lembrete: scripts de teste compilam antes dos autoloads. Não use o tipo `CrowdStand` se ele depender de autoload; use `get()` e `call()`.

### Documentação
- `docs/GDD.md`, seção 5: uma frase sobre o público.
- `docs/plano-anime.md`, Fase 3: status "drones (047), telão ao vivo (048) e público (050) feitos".

## Arquivos permitidos
- `scripts/world/crowd_stand.gd` e `shaders/crowd_figure.gdshader` (novos)
- `scenes/main.tscn` (só os nós `Crowd`)
- `tests/crowd_test.gd` (novo) e `tests/run_all.sh` (só acrescentar `crowd_test`)
- `docs/GDD.md`, `docs/plano-anime.md` e este briefing (seção de decisões no fim)

**Não mexa:** `scripts/player/**`, `scripts/enemies/**`, `scripts/combat/**`, `scripts/ui/**`, `scripts/edits/**`, `project.godot`, a cidade (`tools/build_hero_city.gd`, `hero_city.tscn`) nem os shaders existentes. Há trabalho em andamento de outras sessões nesses arquivos.

## Critérios de pronto
- `godot_console --headless --path . --import --quit` sem erro.
- `godot_console --headless --path . -s tests/crowd_test.gd` passa.
- A suíte completa passa numa cópia limpa.
- **Capturas** (o orquestrador faz):
  - o público ao fundo da luta na visão do jogo;
  - de perto: variação, celulares, cartaz "[1]" e contorno;
  - fuga;
  - torcida com nota S;
  - Silhueta;
  - modo 2D.

## Decisões
Tomadas pelo executor; o orquestrador revisa.

- **Quad de 1,2 × 2,4 m**, base no chão, em vez de 1 × 2 m: os braços erguidos e o cartaz acima da cabeça de quem tem 1,85 m chegam a 2,3 m.
- **Relógio:** tempo real sem as pausas (`Time.get_ticks_usec()` menos o tempo pausado, por `NOTIFICATION_PAUSED`/`UNPAUSED`).
  - O `TIME` do shader não é o mesmo relógio dos ticks, então o script manda o relógio no uniform `clock` (fmod 1000) a cada quadro. É um parâmetro de material, não escrita no MultiMesh.
  - Estados, fuga e atraso das fotos usam esse relógio: seguem no hitstop, como o flash dos drones, e param na pausa.
- **Canal `r`:** a parte inteira é o adereço (0 nada, 1 celular, 2 cartaz) e a fração, a semente do visual. O script precisa saber quem segura cartaz (não fotografa), e o shader precisa desenhar.
- **Adereços:** exatamente 1 de cada 4, sorteados pelo `random_seed`, metade celular e metade cartaz.
- **Filas:** `floori(length / spacing)` por fila (66 no norte, 46 no oeste e 46 no leste). As filas ficam desencontradas em ±`spacing`/4 para as cabeças não alinharem. O jitter da primeira fila só vai para trás (z ≤ 0 desde o começo).
- **`random_seed`** 1, 2 e 3 nos três trechos, para não repetirem o mesmo padrão.
- **"Às vezes aplaude" fica no shader:** rajadas de 1,3 s a cada 9 a 16 s, em 45% dos ciclos, só para quem não tem adereço. O estado `CLAP` do script é só a reação ao golpe forte; parado, nada é escrito no MultiMesh.
- **Adereços nas reações:**
  - quem segura cartaz não fotografa: no `CLAP` ergue e balança o cartaz; no `CHEER` o cartaz vai acima da cabeça;
  - quem tem celular, no `CLAP`, ergue e balança o celular;
  - no `PHOTO`, qualquer um aparece com celular;
  - na fuga, larga tudo.
- **`PHOTO`:** o celular sobe em 0,06 s, e o flash de 0,15 s começa com ele no alto (antes, saía na altura da cintura). O flash é uma estrela de quatro pontas, como a dos drones, opaca onde é forte e acima de 1 para o glow.
- **Golpe forte:**
  - uma leva por janela de 150 ms, como os drones (o `attack_hit` sai uma vez por alvo);
  - fotos: `max(1, round(photo_share × n))` entre quem está a menos de 30 m e não segura cartaz, com atraso de 0 a 0,2 s;
  - palmas: 30% de n entre os parados, com atraso de 0,05 a 0,35 s.
- **Fuga:**
  - corre a 5,5 m/s e volta andando a 1,8 m/s (3 m em ~1,7 s depois de `flee_time`);
  - o destino fica preso a z ≤ 0, a até 3 m das pontas do trecho e a no máximo 4,35 m para trás;
  - um raio (máscara 1) antes de correr para 0,45 m antes de um sólido. Lá atrás há postes, bancos e a banca: a 4,35 m do trecho oeste ou leste, x chega a ±27,85, e os postes estão em ±27,5;
  - golpe atrás do público (a faixa barra a fuga para a frente): corre de lado.
- **Espaço pessoal:** conferido no `_physics_process`, com saída rápida pela caixa do trecho. Refaz a fuga no máximo a cada 0,3 s por figurante (sem raio todo quadro) e ignora o herói mais de 2,5 m acima.
- **`StyleRank`:**
  - procurado primeiro dentro do herói (o `controls_panel` o cria lá); senão, na árvore inteira, só a cada 2 s, porque a cidade tem uns 6 mil nós;
  - lido a cada 0,25 s;
  - na subida, `roared` sai uma vez por trecho, e as palmas marcadas são descartadas. As fotos continuam durante a torcida, e quem volta de uma fuga com a nota alta volta para o `CHEER`.
- **Cores:**
  - paletas em sRGB × `night` (0,55), convertidas para linear (como uma Color no inspetor). O cartaz branco leva ×1,6 para ler à noite;
  - tinta do contorno: a `line_color` do world_outline (0,086 / 0,067 / 0,165);
  - Silhueta: papel como o toon de cenário, e a "tinta clara" é a `silhouette_line_color` do world_outline (0,42 / 0,39 / 0,60).
- **Contorno:**
  - 2,2 px × mix(1, `outline_scale`, 0,5): 2,2 px no 3D e 2,9 px no 2D;
  - traços internos (braço sobre o tronco, pulso, gola) com 55% disso;
  - o pixel em metros sai do `fwidth` das coordenadas do quad.
- **Billboard:** `skip_vertex_transform`. O `VERTEX.xy` do modelo é a tela do desenho em metros, e a posição no mundo sai de `MODEL_MATRIX[3]` e do vetor direito da câmera no plano XZ.
- **MultiMesh:** `custom_aabb` cobre o trecho e a folga da fuga, porque o quad gira no shader. Interpolação de física desligada em `Figures`, porque as posições mudam no `_process`.
- **Faixa:**
  - postes a cada `length / ceil(length / 3)` m (2,86 m no norte, 2,8 m nas laterais), num MultiMesh, mais outro para as bases: duas draw calls;
  - a fita é um BoxMesh só;
  - o texto fica no meio de um vão sim, outro não (~5,7 m), dos dois lados: 14 `Label3D` no norte e 10 em cada lateral, com `ALPHA_CUT_DISCARD` como os textos da cidade;
  - toon de cenário iluminado (sem `unlit`, para não brilhar).
- **Posições:** as do briefing, sem ajuste. O mobiliário da praça fica em |x| ou |z| ≥ 27,4, e o público vai até 24,85; o teste de esfera passou nos 158 figurantes.
- **Teste:**
  - o alvo falso é um `Hurtbox` de verdade, não um `Node3D` puro: outros ouvintes do `attack_hit` (StyleRank, HeroFx, Trust) têm o tipo `Hurtbox` na assinatura e dariam erro. O `CrowdStand` aceita qualquer `Node3D`;
  - a foto é conferida com `Engine.time_scale = 0`, para provar o tempo real.

## Revisão
O Codex estava no limite de uso e o Gemini sem cota (Hydrogen e Flash). Revisou um subagente Claude (`godot-code-reviewer`), e o orquestrador conferiu cada achado no código e nas capturas.

**Aceitos e corrigidos:**
- **Vaivém perto da faixa** (reproduzido: herói parado a 0,4 m da fita fazia 3 figurantes fugirem 3 vezes em 12 s, com 2.660 escritas no MultiMesh). No fim da fuga, se o herói ou um inimigo ainda está a menos de `personal_space` + 1 m de casa, o figurante espera mais 0,5 s em vez de voltar. Teste novo: 8 s parado na faixa, ninguém foge mais de uma vez.
- **Inimigos também espantam o público:** o espaço pessoal vale para o herói e para o grupo `enemies`. A lista de inimigos é refeita a cada 0,25 s; as posições, a cada passo de física. Teste novo com um capanga colado na fita.
- **A subida para S não corta mais a foto em andamento:** o `PHOTO` termina, e o `_base_state()` já devolve `CHEER`.
- **Travas antes da corrida de lado:** o destino é travado primeiro e só depois decide correr de lado. Se esse lado também está barrado (figurante na ponta), corre para o outro.
- **Dois raios na fuga**, a 0,45 m (banco e lixeira) e 1,2 m (paredes). Personagens no caminho são excluídos pelo RID e o raio segue, em vez de liberar o destino inteiro.
- **Relógio do shader com período de 3.600 s** (era 1.000): a virada salta as senoides uma vez por hora, não a cada 16 min.
- **Sola cortada:** o quad desce 0,1 m abaixo do chão, e o contorno de baixo do sapato aparece no pulo e na fuga.
- `_busy.keys()` só quando há alguém ocupado (sem alocação por quadro parado).
- **Teste de escritas com controle positivo:** a fuga incrementa `multimesh_writes`.

**Descartados:**
- **Contorno externo serrilhado (alpha to coverage):** nas capturas a 1280×720, inclusive na Silhueta, a borda está limpa o bastante. Com MSAA 2×, o ganho seria pequeno.
- **Contorno engolindo a figura de longe:** a captura a 35 m mostra a torcida colorida, não uma mancha escura.
- **Cores por figurante no vértice para poupar GPU:** são 158 quads pequenos na tela, então seria otimização sem medida que peça.
- **Público se mexendo no hitstop:** é a decisão do briefing (tempo real, como os flashes). Fica para o teste de sensação do Gabriel.
- **~38 flashes por golpe forte no centro:** é a cena de anime pedida, limitada pela janela de rajada. Também fica para o teste de sensação.

**Anotado para a próxima tarefa:** o `roared` sai uma vez por trecho, três por subida. Quem ouve (som, papel picado) deduplica.

**Verificado:** `crowd_test` com 42 verificações; capturas de perto, da fuga, da Silhueta e de longe refeitas depois das correções.
