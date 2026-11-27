# Tarefa 014 — Metrópole noturna em volta da praça

Complexidade: média · Estado: **implementado, sem commit** (2026-11-27)

Pedido do Gabriel: "aumenta essa cidade, coloque igual uma cidade do japão do anime" / "ou coreia" / "não lembro onde se passa". Leitura: ampliar bastante a Praça do Índice (tarefa 011) para uma metrópole do leste asiático à noite, sem copiar locais, letreiros ou marcas do anime nem usar marcas reais.

Leia antes: `docs/tasks/011-cidade-dos-herois.md`, `tools/build_hero_city.gd`, `scenes/main.tscn`.

## O que mudou
- **Tamanho:** a área andável passou de 60 × 60 m para **140 × 140 m**. A praça continua no centro, igual (chão, blocos, rampas, corredor em z = 20): os testes dependem dela.
- **Planta** (`BLOCKS`, `FIXED_LOTS` e `ALLEYS` no gerador): 30 lotes de prédio com colisão em volta da praça, separados por:
  - avenida leste-oeste (a do corredor, agora atravessa a cidade), avenidas norte e sul (10 m), anel externo (8 m);
  - três **becos** de 3 m (norte, oeste e sul) com varais de lanternas, canos, ar-condicionado e letreiros pequenos.
- **Telhados andáveis:** dois conjuntos de escada metálica + passarela sobre a rua, até telhados de 6 m (norte) e 7 m (sul). Inclinação abaixo de 30°, o limite de piso do herói.
- **Fachadas por vão de 6 m**, escolhidas pelo tipo de rua: lojas com toldo, botecos com cortina e lanternas, loja de conveniência toda acesa ("MERCADINHO 25H"), fundos de prédio, postes com transformador e fios, máquinas de bebida.
- **Letreiros verticais de neon** perpendiculares às fachadas, com palavras **genéricas** em japonês e coreano (lámen, karaokê, farmácia, livros, herói, confiança, ranking…). Não há marca real nem letreiro do anime. O texto usa as fontes do sistema (no Windows funciona; em máquina sem fonte CJK aparecem quadrados).
- **Noite:** céu azul-escuro, sol virou luar azulado, janelas acesas por shader, 26 luzes de neon (`OmniLight3D` sem sombra), horizonte de torres com faróis vermelhos e uma torre de transmissão genérica ao longe.
- A praça manteve telões, ranking ao vivo, pódio, palco e bandeirolas; o telão do ranking e o anúncio do sul viraram **pórticos** sobre as bocas das avenidas.

## Arquivos
- `tools/build_hero_city.gd` (reescrito) → `scenes/world/hero_city.tscn` (5,2 mil nós).
- `scenes/main.tscn`: removidas as quatro paredes (`NorthWall`, `SouthWall`, `WestWall`, `EastWall`), `Environment` com céu noturno, `Sun` com cor e energia de luar. O `ext_resource` do material `wall.tres` ficou sem uso.
- `data/world/styles/silhouette.tres`: `sky_sample` acompanha a cor nova do céu.
- `data/materials/floor.tres`: cor.
- `docs/capturas/014-*.png`.

## Verificado
- Import headless sem erro.
- Em jogo, andando com o herói: sobe a escada norte até 6 m, atravessa a passarela até o outro telhado, sobe a escada do beco sul, e vai da praça ao limite leste pela avenida (parou em x = 69,6).
- 1920 × 1080: ~280 qps, ~1,1 mil draw calls na máquina do Gabriel.
- Testes: ver o relatório da sessão (outra sessão estava editando `hero_visual.gd` e `controls_panel.gd` durante a validação).
- Capturas no Real e nas camadas 2D (Neon, Mangá, Pop, Silhueta, Pixel) na praça, na avenida, no beco e no anel.

## Não verificado / pendências
- **Os inimigos continuam nascendo só na praça.** A cidade nova é espaço para andar e lutar, mas ainda não tem encontros próprios.
- **"Herói na parede" (tarefa 009):** as paredes da praça saíram; agora as paredes são as faces dos prédios (colisão em caixa). Conferir se a mecânica continua valendo nelas.
- Câmera 3D em beco de 3 m: o braço da câmera encurta contra os prédios; sensação a testar.
- No 2D, o que fica entre a câmera e o plano do herói é cortado; em ruas estreitas o fundo é a fachada do outro lado. Rabisco e Mangá em rua escura ficam bem carregados de preto.
- Mistura de japonês e coreano nos letreiros é provisória, até decidir onde a história se passa.
- Texto CJK depende de fonte do sistema; para distribuir o jogo será preciso embutir uma fonte livre (ex.: Noto Sans CJK, licença OFL).

## Como testar
```bash
godot_console --headless --path . -s tools/build_hero_city.gd   # regenera a cidade
godot_console --headless --path . --import --quit
sh tests/run_all.sh
godot --path .   # da praça: avenida norte (escada à esquerda), becos a noroeste, oeste e sudeste
```
