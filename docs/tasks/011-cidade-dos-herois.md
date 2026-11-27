# Tarefa 011 — Arena urbana: "Praça do Índice"

Complexidade: média · Pedido do Gabriel (2026-11-26): "crie um mundo semelhante ao do to be hero também".

> **Ampliada pela tarefa 014** (2026-11-27): a praça virou o centro de uma metrópole noturna de 140 × 140 m. As restrições "paredes em ±30", "sem luzes novas" e "o `Environment` não muda" deste briefing deixaram de valer; o resto continua.

Leia antes: `AGENTS.md`, `docs/GDD.md` (4.1, 5, 6), `scenes/main.tscn`, `shaders/toon.gdshader`, `scripts/world/dimension.gd`, `scripts/world/dimension_stats.gd`, `scripts/world/trust.gd`.

## Conceito (original)
Uma praça no centro de uma cidade tomada por mídia de heróis. O **Índice** é o instituto fictício que mede a confiança do público e publica o ranking ao vivo. Tudo em volta vende, anuncia ou transmite heróis: telões, outdoors, lojas, pódio de premiação, palco de transmissão, bandeirolas.
Só o **tema** vem da referência (heróis ranqueados pela confiança, cidade de mídia). Nomes, marcas, símbolos e letreiros são nossos: Índice, Vértice, Dama Íon, Colosso, Farol, Trovoada, Senhorita Zero, Marreta, Café Pedestal etc. Nada do anime.

## Restrições que definem a solução
- **Os testes dependem da geometria atual** (`tests/*.gd` carregam `scenes/main.tscn` e usam as posições dos blocos, bonecos, capangas e do corredor em z = 20). A colisão existente **não muda**: chão 60×60, paredes em ±30, blocos, rampas e plataformas ficam onde estão.
- `scenes/main.tscn` tem trabalho não commitado de outra sessão: a única alteração permitida nele é **instanciar a cena nova** (1 `ext_resource` + 1 nó).
- **2D:** a câmera lateral é ortográfica (`ortho_size` 11, altura 1,6, inclinação −8°, distância 30). Ela enxerga cerca de 7 m acima do chão no plano do herói e, por causa da inclinação, quase só o **chão** e a base do que está atrás. Por isso o cenário precisa de leitura no chão (faixas, calçada, emblema pintado) e em objetos baixos; os prédios e telões altos servem ao 3D.
- **Silhueta:** o estilo amostra a cor do céu (`sky_sample`), então o `Environment` de `main.tscn` não muda. Todo material de cenário usa o `toon.gdshader` com `scenery = true` (ou um shader novo que trate `silhouette_mode` do mesmo jeito).
- Sem luzes novas (cel shading com um só sol).

## O que fazer
1. **`tools/build_hero_city.gd`** — gerador (`extends SceneTree`) que monta a árvore de nós e grava `scenes/world/hero_city.tscn` com `ResourceSaver`. A cena gerada é um `.tscn` normal, editável no editor; o gerador fica no repositório para refazer a cidade. Semente fixa (resultado determinístico).
2. **`scenes/world/hero_city.tscn`** (gerada), raiz `HeroCity`:
   - **Rua:** faixas, faixas de pedestre, calçada em volta, emblema do Índice pintado no centro (placas finas sem colisão, y ≈ 0,01–0,03).
   - **Prédios** atrás das quatro paredes (duas fileiras, alturas variadas) com janelas por shader.
   - **Fachadas** na face interna das paredes (até 6 m): vitrines, toldos, letreiros (`Label3D`), cartazes.
   - **Telões e outdoors** nos prédios: ranking ao vivo, retratos de ranking (número + nome + %), anúncios.
   - **Mobiliário** na borda (com colisão, só a menos de ~3 m das paredes): postes, totens de ranking, bancos, lixeiras, van de transmissão, quiosque.
   - **Aéreo** (sem colisão): varais de bandeirolas, dirigível com faixa.
   - **Vestir os blocos existentes** (sem colisão nova no caminho dos testes): os três blocos viram **pódio** (3, 2, 1), as rampas e decks viram **palco de transmissão** com telão no fundo, as plataformas do corredor ganham pernas de andaime e placas.
3. **`shaders/building.gdshader`** — cel shading do `toon.gdshader` + grade de janelas procedural em coordenadas de mundo; no estilo Silhueta se comporta como cenário ("papel").
4. **`shaders/screen.gdshader`** — telão sem iluminação com varredura animada; no estilo Silhueta vira papel escurecido.
5. **Ranking ao vivo ligado à Confiança:**
   - `scripts/world/hero_ranking.gd` (`class_name HeroRanking extends Resource`): `player_name`, `rivals: Array[String]`, `rival_trust: PackedFloat32Array`.
   - `data/world/hero_ranking.tres` com os rivais.
   - `scripts/world/trust_billboard.gd` (`class_name TrustBillboard extends Node3D`): escuta `Trust.trust_changed`, ordena herói + rivais e mostra o top N; a linha do herói fica destacada. O herói sobe e desce no telão conforme a Confiança.
6. **Materiais dos blocos** (`data/materials/floor.tres`, `box.tres`, `ramp.tres`, `wall.tres`, `platform.tres`): só trocar as cores para asfalto, concreto e fachada.
7. **`scenes/main.tscn`:** instanciar `hero_city.tscn` como filho `HeroCity` da raiz.

## Arquivos permitidos
- criar: `tools/build_hero_city.gd`, `scenes/world/hero_city.tscn`, `shaders/building.gdshader`, `shaders/screen.gdshader`, `scripts/world/hero_ranking.gd`, `scripts/world/trust_billboard.gd`, `data/world/hero_ranking.tres`, `docs/capturas/011-*.png`
- alterar: `scenes/main.tscn` (só a instância), `data/materials/{floor,box,ramp,wall,platform}.tres` (só cor)
- não tocar: scripts de jogador, combate, inimigos, HUD, `Dimension`, `Trust`, testes, `docs/GDD.md`

## Critérios de pronto
1. `godot_console --headless --path . --import --quit` sem erro.
2. `sh tests/run_all.sh` com o mesmo número de `OK` de antes e nenhum `FALHOU`/`ERROR`.
3. O jogo abre com a cidade; nada novo bloqueia o caminho entre o herói, os capangas, os bonecos e o corredor.
4. O telão de ranking muda quando a Confiança muda.
5. Capturas no Real (3D) e em pelo menos duas camadas 2D mostrando o cenário legível.

## Como testar
```bash
godot_console --headless --path . -s tools/build_hero_city.gd   # regenera a cena
godot_console --headless --path . --import --quit
sh tests/run_all.sh
godot --path .   # jogar: WASD, Q (Estalo), J/K
```
