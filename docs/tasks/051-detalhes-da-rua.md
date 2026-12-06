# 051 — Detalhes da rua

**Complexidade:** média. Quarta tarefa da Fase 3 ("Cidade ao vivo") de `docs/plano-anime.md`, depois dos drones (047), do telão ao vivo (048) e do público (050).

## Objetivo
A praça parece viva mesmo sem luta:
- **letreiros de neon que piscam:** de vez em quando um tubo engasga, e um letreiro está quase queimado;
- **anúncios que trocam:** os painéis de anúncio da praça passam por uma fila de propagandas inventadas, com uma "troca de canal" rápida;
- **vapor saindo do chão:** bueiros na avenida e nos cantos da praça soltam fumaça branca;
- **folhetos voando** com o vento, sempre poucos;
- **papel picado:** quando a nota de estilo chega a S, chove papel colorido sobre a praça e o público solta canhões de confete. A cada nota acima (SS, SSS), sai outra rajada maior.

O som de tudo isso fica para a tarefa de som ambiente.

## Decisões de arte (do orquestrador)
- **Tudo em tempo de jogo**, num nó só da Arena. **Não regenerar a cidade:** `tools/build_hero_city.gd` e `scenes/world/hero_city.tscn` ficam como estão.
- **Neon:**
  - Os letreiros verticais da cidade são grupos `BladeSign*`, com dois `MeshInstance3D` "Glow*" (material `toon.gdshader` com `unlit = true`, **compartilhado** pelo cache do gerador) e dois `Label3D` "Text*".
  - Para piscar um letreiro, **duplicar** o `material_override` dos Glow dele, uma cópia por letreiro, e mexer só nela. Nunca alterar o material compartilhado, senão a cidade inteira pisca junto.
  - **Apagado** = `albedo` × 0,22 e `modulate` do texto × 0,3, nunca preto: o tubo frio ainda aparece.
  - **Engasgo:** de 3 a 7 trocas liga/desliga de 30 a 90 ms, depois aceso de 6 a 16 s.
  - **Quase queimado:** um letreiro passa mais tempo engasgado, a cada 1 a 3 s, e às vezes fica apagado até 0,8 s.
  - Se houver uma `OmniLight3D` "NeonLight*" a menos de 4 m do letreiro, ela acompanha (`light_energy` × 0,2 apagada).
  - Também piscam 2 ou 3 faixas de loja (`ShopBand*`, mesmo esquema de material duplicado), com engasgo mais raro.
  - Escolher, por semente fixa, uns **6 letreiros** e 1 quase queimado entre os que ficam a até 70 m do centro da praça.
- **Anúncios:**
  - Os painéis são os grupos `Ad*` dentro de `Plaza*/Screens` (4 no total), cada um com um `MeshInstance3D` "Screen" (`screen.gdshader`, `color_top`/`color_bottom`) e um `Label3D` "Text".
  - **Não tocar** no `LiveScreen` nem no `RankingBoard`.
  - Cada painel começa com o próprio anúncio de hoje e troca a cada 9 s. Os painéis ficam defasados, para não trocarem juntos.
  - **Troca de canal:** de 0,12 a 0,18 s com o texto escondido e a tela clara (`color_top`/`color_bottom` perto do branco). Depois vem o próximo anúncio, com cores novas.
  - Duplicar o material da tela, um por painel.
  - O texto novo precisa caber na caixa da tela, como o gerador faz: `pixel_size` = mínimo entre a largura e a altura que cabem, com caixa = tamanho da tela × (0,86, 0,66). A fonte vem do próprio `Label3D` ou de `ThemeDB.fallback_font`.
  - **Fila de anúncios** inventados, satirizando o ranking de heróis e a TV. São originais, nada do anime. Além dos 4 que já existem:
    - "SEGURO ANTIVILÃO\nsua casa de pé amanhã"
    - "VOTE NO SEU HERÓI\nligue 0800-ÍNDICE"
    - "CAPA LAVADA EM 1 HORA\nLavanderia Relâmpago"
    - "ENERGÉTICO SUBIDA\npara quem quer o topo"
    - "ÓCULOS ANTIFLASH\nveja a luta sem piscar"
    - "BONECO OFICIAL DO Nº 1\nnas bancas"
    - "PLANTÃO 24H\nchame um herói"
  - Cada anúncio tem um par de cores próprio, no espírito dos que já existem: topo mais claro, base escura.
- **Vapor:**
  - 4 bueiros:
    - 2 na avenida ao sul, por exemplo (−14, 0, 17) e (12, 0, 22), longe da faixa central;
    - 2 nos cantos norte da praça, perto das pontas do público, sem nascer em cima de figurante nem de sólido.
  - Cada bueiro é uma grade escura no chão: caixa fina de 1,0 × 0,6 m, com `toon.gdshader` `scenery = true` na cor de metal escuro do gerador (0,13 / 0,14 / 0,19), sem colisão e sem sombra.
  - O vapor sai de um `GPUParticles3D` com billboard:
    - de 12 a 20 baforadas vivas;
    - sobem de 2,5 a 4 m em 3 a 4 s, crescem de 0,4 a 1,6 m e somem no fim;
    - deriva lateral com o vento.
  - **Visual:** nuvem chapada de anime, não fumaça realista. Um blob claro (branco lavanda, fator noite) com borda macia mas curta (`smoothstep` estreito), parte de cima um tom mais clara e alpha caindo com a vida. Shader `spatial` `unshaded`, `blend_mix`, sem sombra.
  - Na Silhueta (`global uniform float silhouette_mode`), papel claro (`paper_color` do cenário).
  - De vez em quando, de 6 a 12 s por bueiro, uma baforada mais forte por 1 s: subir `amount_ratio` ou `speed_scale`.
- **Folhetos:**
  - Um `GPUParticles3D` que cobre a praça, a uns 60 × 6 × 50 m, entre 0,3 e 6 m de altura, com no máximo 14 folhetos vivos.
  - Vida longa, de 10 a 14 s. Andam a favor do vento e descem devagar, **girando** em 3D.
  - O giro sai do shader do papel, no `vertex()`: eixo e velocidade sorteados por `INSTANCE_ID`, ângulo pela fase em `INSTANCE_CUSTOM`.
  - Folheto = quad de 0,21 × 0,30 m, papel claro com 3 ou 4 linhas de "texto" e um bloco de cor, tudo desenhado no shader.
- **Papel picado:**
  - Chuva sobre a praça: um `GPUParticles3D` `one_shot` com emissão em caixa de ~50 × 1 × 40 m a 14 m de altura e uns 400 papéis.
  - Os papéis caem em 5 a 7 s, balançando e girando como os folhetos, mas menores, de 0,06 × 0,10 m, e em cores chapadas da paleta `ACCENTS` do gerador, mais branco e dourado.
  - **Canhões:** um `GPUParticles3D` `one_shot` em cada `CrowdStand`, uns 60 papéis disparados para cima e para a praça.
  - **Gatilho:** o sinal `roared` de qualquer `CrowdStand` da cena. Achar por `find_children` com o script, como o telão acha os drones, ou pelo `node_added`.
  - Cada trecho emite o seu `roared` (três na Arena, no mesmo quadro): cada canhão dispara pelo seu trecho, mas a chuva sai **uma vez** por subida (deduplicar com uma janela de 0,5 s, e `bursts` conta rajadas de chuva, não sinais).
  - Para as notas acima de S, ler o `StyleRank` (`find_children("*", "StyleRank", true, false)`) e o `rank()` a cada 0,25 s. Cada subida acima de `cheer_rank` dispara outra rajada, com `amount_ratio` maior.
  - Rajada nova durante uma rajada: reiniciar (`restart()`) sem cortar a anterior de forma visível. Se não der, ignorar a nova por 1,5 s.
- **Relógio:** o neon e os anúncios usam tempo real (`Time.get_ticks_usec`), como o telão e o público, para não travarem no hitstop. As partículas podem congelar no hitstop: ele é curto e combina com o quadro de impacto.
- **Modo 2D:** câmera ortográfica. Nada aqui depende de perspectiva, e os billboards funcionam igual.
- **Desempenho:**
  - Nada de `_process` pesado. O neon só escreve no material quando muda de estado; os anúncios, só na troca.
  - Sem nós por papel ou baforada.
  - Alvo: menos de 0,1 ms de CPU por quadro no `_process` do nó.

## Estrutura

### `scripts/world/street_life.gd` (novo, `class_name StreetLife`, `extends Node3D`)
Fica na Arena, `scenes/main.tscn`, como irmão do `HeroCity`. No `_ready`, acha o `HeroCity` (export `city_path`, padrão `../HeroCity`) e monta tudo por código.

**Exports:**
- `random_seed` = 7, `sign_radius` = 70,0, `flicker_signs` = 6 e `ad_every` = 9,0;
- `vents: Array[Vector3]` com os 4 bueiros;
- `wind` = Vector3(1,2, 0, 0,5) m/s;
- `cheer_rank` = 5 (S, em `StyleRank.RANKS`).

**Para o teste** (públicos e documentados):
- `flicker_count() -> int` e `is_lit(i) -> bool`;
- `sign_lit_at(i, t_usec) -> bool`: o padrão é determinístico e puro, para testar sem esperar;
- `ad_count() -> int`, `ad_text(i) -> String` e `advance_ad(i)`: força a próxima troca, sem a pausa da troca de canal;
- `vent_count() -> int`;
- `bursts: int`, que conta as rajadas de papel picado disparadas.

### `shaders/street_paper.gdshader` (novo)
Folheto e papel picado. Uniform `kind`: 0 folheto, 1 papel picado.
- **Papel picado:** a cor vem de `COLOR`. Usar o `color_initial_ramp` ou o `color` do `ParticleProcessMaterial` com `hue_variation` não basta para a paleta fixa; preferir sortear a cor no shader por `INSTANCE_ID`, numa paleta constante.
- `unshaded`, `cull_disabled`, recorte por `ALPHA_SCISSOR_THRESHOLD`, fator noite.
- Na Silhueta, papel com tinta clara, como o público.

### `shaders/street_steam.gdshader` (novo)
A baforada, como descrita acima.

### `scenes/main.tscn`
Só um `ext_resource` e um nó `StreetLife` filho da raiz. Nada mais nesse arquivo.

### `tests/street_life_test.gd` (novo) e `tests/run_all.sh`
Carregar `main.tscn`, como o `crowd_test`, e checar:
1. **Neon:** o `StreetLife` acha `flicker_signs` letreiros, todos a até `sign_radius` do centro da praça.
   - Cada um tem material **próprio**: não é o mesmo objeto de nenhum Glow fora da lista.
   - Um Glow que não pisca segue com o material compartilhado original.
2. **Padrão:** numa janela de 60 s, com `sign_lit_at` a cada 10 ms:
   - cada letreiro apaga ao menos uma vez e fica aceso pelo menos 90% do tempo;
   - o quase queimado fica aceso menos que os outros.
   - Aceso, a cor do material volta a ser exatamente a original.
3. **Anúncios:**
   - acha 4 painéis;
   - `advance_ad` troca o texto;
   - em uma volta inteira da fila, nenhum painel repete anúncio antes de passar por todos;
   - o texto cabe na caixa (`pixel_size` × tamanho medido ≤ caixa + 1%).
   - O material da tela do `LiveScreen` e o do `RankingBoard` continuam os mesmos objetos de antes.
4. **Vapor:**
   - 4 bueiros, cada um com a grade e um `GPUParticles3D` emitindo;
   - a grade fica no chão (y < 0,1);
   - nenhum bueiro a menos de 1,5 m de um figurante (`CrowdStand.home_position`).
5. **Folhetos:** um `GPUParticles3D` emitindo, com `amount` ≤ 14.
6. **Papel picado:**
   - parado no começo (`bursts` = 0, sem emitir);
   - emitir `roared` num `CrowdStand` → `bursts` = 1 e a chuva disparada;
   - forçar o `StyleRank` acima de S (como o `crowd_test` faz) → mais uma rajada.
7. **Orçamento:** o `StreetLife` adiciona no máximo 40 nós.

**Testes que mudam:**
- os testes que contam nós da Arena (`live_screen_test`, `graffiti_test` e outros que falharem por contagem) recebem o número novo, com comentário;
- **sem afrouxar** o que eles checam.

## Arquivos permitidos
- **Novos:**
  - `scripts/world/street_life.gd`;
  - `shaders/street_paper.gdshader` e `shaders/street_steam.gdshader`;
  - `tests/street_life_test.gd`;
  - os `.uid` deles.
- **Alterados:**
  - `scenes/main.tscn`, só o nó novo;
  - `tests/run_all.sh`, para adicionar o teste;
  - os testes de contagem de nós, só a constante;
  - a linha de `docs/GDD.md` §5 sobre a cidade ao vivo;
  - o status da Fase 3 em `docs/plano-anime.md`;
  - a seção "Decisões do implementador" no fim deste briefing.
- **Proibido:**
  - `tools/build_hero_city.gd` e `scenes/world/hero_city.tscn`;
  - shaders existentes;
  - `project.godot`;
  - `scripts/player/*`, `scripts/combat/*`, `scripts/edits/*`, `scripts/enemies/*` e `scripts/ui/*`, que têm trabalho de outra sessão;
  - `.godot/` e `.import`.

## Critérios de pronto
- `godot_console --headless --path . --import --quit` sem erro.
- `street_life_test` passa. `crowd_test`, `live_screen_test`, `drone_test` e `graffiti_test` continuam passando.
- Sem `ERROR` nem `WARNING` novos no log da Arena.
- **Capturas** da janela do jogo mostrando:
  - um letreiro apagado no meio do engasgo;
  - dois anúncios diferentes no mesmo painel;
  - o vapor de um bueiro;
  - folhetos no ar;
  - a chuva de papel picado com nota S;
  - a Silhueta com vapor e papel.
- Medir o custo de CPU do `_process` do `StreetLife` e anotar.

## Como testar
```bash
godot_console --headless --path . --import --quit
godot_console --headless --path . -s tests/street_life_test.gd
```
No jogo, ficar parado na praça uns 20 s para ver o neon e os anúncios. Depois subir a nota até S com combos e ver o papel picado.

## Decisões do implementador
- **Raio dos letreiros: 75 m, não 70 m.** Os `BladeSign` só existem nos Arredores, a uns 70 m da praça, e a 70 m do centro só 3 entram na conta. Com 75 m entram os 10 que aparecem no fim das quatro avenidas. O `flicker_signs` = 6 inclui o quase queimado (5 normais + 1), sorteados pela semente 7 (embaralhamento de Fisher–Yates com `RandomNumberGenerator`). Além deles, piscam 3 faixas de loja (`randi_range(2, 3)` deu 3).
- **Material:** cada tubo duplica o material do Glow uma vez, e a cópia vai para os Glow do próprio letreiro. Os outros 40 Glow seguem com o material compartilhado. Apagado = `albedo` × 0,22, texto × 0,3 e `NeonLight` × 0,2, se houver uma a até 4 m. O `_process` só escreve no material quando o estado muda.
- **Padrão do engasgo:** função pura de `(tubo, t_usec)`. O tempo é dividido em fatias, e um hash inteiro de 32 bits da fatia sorteia o início, o número de trocas (3 a 7), as durações (30 a 90 ms) e a pausa longa. `sign_lit_at` olha a fatia atual e a anterior, para um engasgo que atravessa a borda da fatia não ser cortado.
  - Letreiro normal: fatia de 11,5 s ± 4,6 s, o que dá aceso de 6 a 16 s entre engasgos.
  - Quase queimado: fatia de 2 s ± 1 s, com 30% de chance de ficar apagado de 0,3 a 0,8 s.
  - Faixa de loja: fatia de 22 s ± 8 s, engasgo mais raro.
  - Medido em 60 s: o quase queimado fica aceso 88,4% do tempo, os outros de 98,4% a 99,5%. O teste exige pelo menos 90% dos normais e pelo menos 75% do quase queimado, além de o quase queimado ficar abaixo do mais apagado dos normais.
- **Fila de anúncios:** 11 no total, os 4 de hoje e os 7 novos. Cada painel tem a mesma fila, com o próprio anúncio numa posição espaçada (`round(i × 11 / 4)`) e os novos preenchendo os vãos. Cada painel começa no próprio anúncio. Como os quatro andam pela mesma fila com deslocamentos diferentes, dois painéis nunca mostram o mesmo anúncio ao mesmo tempo.
  - As primeiras trocas ficam escalonadas em `ad_every × (i + 1) / 4`. Os quatro painéis nunca trocam juntos.
  - Troca de canal: de 120 a 180 ms sorteados. A tela vai para (0,94; 0,96; 1,0) no alto e (0,78; 0,82; 0,92) embaixo, com o texto escondido. O `pixel_size` refaz o ajuste do gerador com `Font.get_multiline_string_size` e a caixa (0,86; 0,66). O teste mediu 100,0% da caixa no pior caso.
  - Cores dos anúncios novos: o topo fica em no máximo ~0,86 por canal. Mais claro que isso, o texto branco sumia na captura (o `screen.gdshader` multiplica a cor por 2,2). O "VOTE NO SEU HERÓI" ficou com o topo laranja escuro (0,72; 0,50; 0,10) pelo mesmo motivo.
- **Vapor:** bueiros em (−14, 0, 17) e (12, 0, 22) na avenida, e (−20,5, 0, −20,5) e (20,5, 0, −20,5) nos cantos norte da praça.
  - Os cantos ficam a 3,16 m do figurante mais próximo. O teste também checa que nenhum sólido ocupa a grade (`intersect_shape`).
  - A grade tem 6 barras num `MultiMeshInstance3D` (cor `STEEL`), um extra para ler como bueiro. Cada bueiro usa 3 nós: grade, barras e vapor.
  - 20 baforadas no máximo e `amount_ratio` 0,65 no normal (13 vivas). A baforada forte sobe o `amount_ratio` para 1,0 e o `speed_scale` para 1,35 por 1 s, a cada 6 a 12 s por bueiro.
  - A escala da partícula vai de 0,25 a 1,0 de 1,45–1,75 m. O blob ocupa ~80% do quad, então nasce com ~0,35 m e chega a ~1,3 m.
  - O blob são cinco círculos unidos e sorteados por `INSTANCE_ID`, com sombra embaixo e topo mais claro. O fim da vida corrói a borda, além do alpha.
- **Folhetos:** 12 vivos (o máximo é 14). Vida de 14 s com 28% de aleatoriedade (10 a 14 s) e `preprocess` = 14 s, para a praça já começar com folhetos.
  - A caixa de 60 × 5,7 × 50 m (de 0,3 a 6 m de altura) foi deslocada contra o vento em 40% do caminho de uma vida. Assim os folhetos cruzam a praça em vez de se juntarem do lado para onde o vento sopra.
  - Escala com curva de "pop": entram em 4% da vida e somem nos últimos 8%.
  - O shader deita o papel quando ele chega a menos de meio metro do chão.
- **Papel picado: mais papel que o briefing.** Com uns 400 papéis numa caixa de 50 × 40 m, a chuva não aparecia na captura: dava um papel a cada 5 m². Ficou assim:
  - Chuva: `RAIN_AMOUNT` = 2500 e `amount_ratio` de 0,6 em S (~1500 papéis), 0,8 em SS e 1,0 em SSS. São 3 emissores em rodízio.
  - Canhões: 150 papéis por canhão, 2 canhões em rodízio por trecho de público, com 3 bocas por trecho (textura de pontos de emissão).
  - Os papéis têm 0,06 × 0,10 m com escala de 1,0 a 1,6. O `confetti_night` = 1,1 e o brilho de frente de até 1,45 fazem o papel cintilar ao girar.
  - O custo é só de GPU, num `draw` instanciado por emissor.
- **Rajadas e rodízio:** cada rajada pega um emissor livre do rodízio e chama `restart()`, sem cortar a anterior. Se todos estão ocupados, usa o mais antigo, a menos que o mais novo tenha menos de 1,5 s; nesse caso ignora.
  - O `roared` de cada trecho dispara o canhão daquele trecho. A chuva sai uma vez por janela de 0,5 s.
  - Em SS e SSS, a rajada nova também dispara os canhões de todos os trechos. Assim cada nota acima de S tem rajada de chuva e de canhão.
  - `bursts` conta só a chuva. O `StyleRank` é lido a cada 0,25 s. Se a nota cai abaixo de `cheer_rank`, o pico é zerado, para a próxima subida comemorar de novo.
- **Silhueta:** papel claro sobre o cenário que também é papel não se lê sem traço. Por isso:
  - o vapor ganhou contorno de tinta clara (`silhouette_ink`) e preenchimento mais claro que o `paper_color`;
  - o confete fica com a frente clara e o verso em tinta;
  - o folheto ganhou borda de tinta.
- **Orçamento:** o `StreetLife` soma 23 nós contando ele mesmo: 12 dos bueiros, 1 de folhetos, 3 de chuva e 6 de canhões; nada dentro do `HeroCity`. Os testes de contagem (`live_screen_test`, `graffiti_test`) contam só os nós do `hero_city.tscn` e não mudaram.
- **Custo medido** do `_process`, com janela, na Arena: em média 14 µs em chamada direta (5000 seguidas) e 28 µs por quadro real (600 quadros). O pior quadro deu 0,28 ms, e foi um quadro isolado: a troca de anúncio sozinha custa 5 µs.
- **Observação:** os `BladeSign` ficam a ~70 m e quase de perfil para quem está na praça, então o engasgo do neon é sutil visto do centro, ficando mais visível no fim das avenidas e com câmera de lado. Os `Sign*` das lojas dos quarteirões (mais perto) seriam bons candidatos numa próxima tarefa.

## Revisão
O Codex estava no limite de uso e o Gemini sem cota. Revisou um subagente Claude (`godot-code-reviewer`), e o orquestrador conferiu cada achado no código, numa sondagem e nas capturas.

**Aceitos e corrigidos:**
- **Rajada nova apagava papel da anterior.** Um emissor `one_shot` tem papel no ar até `lifetime × (2 − explosiveness)` em tempo de jogo, 9,8 s na chuva. O código o dava como livre aos 7 s, em tempo real, e pegava o primeiro da lista.
  - Agora o emissor só fica livre no sinal `finished`, que respeita hitstop e pausa. Sondado: a chuva volta a ficar livre em 9,7 s.
  - A escolha é o livre usado há mais tempo, e com todos ocupados a rajada é ignorada, como o briefing pedia.
- **Pausa juntava os painéis de anúncio para sempre** (e os bueiros, e a idade das rajadas). O relógio do `StreetLife` agora desconta o tempo pausado, como o do público.
- **Papel que pousava sumia embaixo do chão pintado:** avenida a 0,018 m, calçada a 0,022 m, emblema do Índice a 0,024 m. O papel deitado fica entre 0,03 e 0,04 m.
- **Cor convertida de sRGB para linear duas vezes** nos uniforms `source_color` do vapor e do papel. A conversão saiu, e os valores padrão foram recalculados para manter a cor das capturas (conferido nas capturas novas).
- **Chuva repetida com a nota oscilando em volta de S.** Depois de uma comemoração, 12 s sem chuva nem canhões no grito; o pico só zera com a nota abaixo de S e a comemoração já longe. As subidas acima do pico (SS, SSS) continuam valendo.
- **Vapor na cara da câmera:** some entre 2,5 m e 0,6 m da câmera, então a coluna não enche a tela quando a câmera a atravessa.
- **Flash da troca de canal estourava no bloom:** a tela clara baixou para ~1 depois do `energy` do `screen.gdshader`.
- **Folhetos que chegavam ao chão deslizavam deitados atravessando bancos.** Agora não têm espalhamento vertical (`flatness` 1), descem mais devagar e saem entre 1,5 e 6,5 m.
- **Testes:**
  - o "texto cabe" agora compara, no anúncio de hoje, o `pixel_size` calculado com o que o gerador gravou, o que é uma medida independente;
  - o determinismo do neon é consultado de trás para a frente;
  - o "anúncio de hoje" é lido logo depois do `_ready`, sem depender do tempo do teste do neon;
  - casos novos para o grito repetido, o rodízio dos três emissores, a rajada ignorada com todos ocupados, a pausa e os folhetos.

**Descartados:**
- **Círculos do vapor calculados no vértice para poupar GPU:** o fade de perto já tira o pior caso (vapor cobrindo a tela), e o custo não foi medido como problema.
- **Código da `NeonLight` que nunca roda nesta cidade:** nenhum tubo tem lâmpada a menos de 4 m. Fica, porque é o que o briefing pede se houver.

**Fica para depois:** o neon visto do centro da praça é sutil, porque os letreiros escolhidos ficam a ~74 m e de perfil. As placas das lojas (`Slot*/Sign`, a 47–52 m) e as faixas da própria praça são candidatas.

**Verificado:** `street_life_test` com 66 verificações; capturas de vapor, confete e Silhueta refeitas depois das correções.
