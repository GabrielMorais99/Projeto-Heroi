# Tarefa 020 — Vitrine: a cidade refeita em cinco lugares

Complexidade: média · Estado: **implementado** (2026-11-28). Acréscimo do orquestrador: Pátio do Fliper no leste.

Leia antes: `docs/GDD.md` seção 3.1 (ambientação nova), `docs/tasks/014-metropole-noturna.md`, `tools/build_hero_city.gd`.

## Objetivo
Refazer a cidade gerada por `tools/build_hero_city.gd` para que ela seja **Vitrine, a cidade ao vivo** (GDD 3.1): a Praça do Índice no centro e quatro bairros com identidade própria, um em cada lado. Hoje os quatro lados são iguais (metrópole genérica do leste asiático). Ao fim, andando da praça para qualquer lado, o jogador deve reconhecer em poucos segundos onde está.

## Não mexer
- A praça central (60 × 60 m, de −30 a 30 em x e z): chão, pódio, palco, telão do ranking, e o corredor de plataformas em z = 20 de `scenes/main.tscn`. Os testes e os pontos de nascimento dos inimigos dependem dela.
- O tamanho andável total (140 × 140 m) e o chão com colisão em toda a área.
- As bocas das avenidas que saem da praça para os quatro lados: precisam continuar abertas (um corredor livre de pelo menos 8 m de largura da praça até cada bairro).
- `scenes/main.tscn`, scripts de jogo, shaders, testes. Só o gerador muda (e a cena gerada).

## Mudanças gerais
1. **Letreiros só em português**, com nomes inventados. Remover `NEON_WORDS` e `BAR_WORDS` em japonês/coreano e trocar por palavras em português (ex.: "AO VIVO", "ÍNDICE", "CONFIE", "REPLAY", "BIS", "FLIPER", "JORNAL", "CORTA!", "NO AR", "FAMA", "AUDIÊNCIA"). Nada de marcas reais nem nomes do anime. Isso também elimina a dependência de fonte CJK.
2. Trocar os botecos de lanterna e a loja de conveniência por fachadas dos bairros abaixo. Lojas genéricas (`SHOPS`, `POSTERS`) podem continuar onde couberem.
3. Manter o horizonte de torres, a noite, o limite de luzes (hoje 26 `OmniLight3D` sem sombra; não passar de 32) e o custo: a cena não deve passar de ~6 mil nós.

## Os quatro bairros
Planta: cada bairro ocupa o lado indicado, da borda da praça (30 m) até o anel externo (62 m). O gerador hoje usa `BLOCKS`, `FIXED_LOTS` e `ALLEYS`; pode reorganizá-los à vontade, desde que os prédios tenham colisão e as bocas das avenidas fiquem livres.

### Oeste — Rua das Bancas (Camadas Mangá e Pop)
- Uma rua de pedestre norte–sul com **bancas de jornal** (caixa baixa com toldo listrado, pilhas de jornal, revistas penduradas), **colunas de cartaz** (cilindros de ~1,2 m de raio e 3,5 m de altura, forrados de pôster) e **muros de pôster**: muros lisos de 3 a 4 m de altura e 8 a 14 m de comprimento, com colisão, cobertos por cartazes grandes em grade.
- Paleta: papel creme, preto e vermelho de manchete. Pouco neon.
- Os muros lisos são o ponto do bairro: servem ao Modo Desenho (o herói entra na parede) e ao Exílio (inimigo perto de parede vira desenho nela). Deixe ao menos seis muros assim, com 2 m de chão livre na frente.
- Objetos pegáveis (`_pickup`): pelo menos 4.

### Leste — Galeria Luminosa (Camadas Neon e Pixel)
- Uma **galeria coberta**: corredor leste–oeste de 8 m de largura e ~30 m de comprimento, com arcos metálicos e uma cobertura de vidro a ~7 m (sem colisão na cobertura). Fachadas dos dois lados com vitrines acesas, letreiros de neon em português e um **fliperama** (fachada com gabinetes de arcade na calçada: caixas com tela emissiva).
- Paleta: ciano, magenta e amarelo emissivos sobre fachada escura. É o bairro mais claro.
- Corredor comprido e reto, sem obstáculo no meio: é o lugar do combate em 2D.
- Objetos pegáveis: pelo menos 3.

### Sul — Os Fundos (Camada Rabisco)
- O avesso do cenário: **fachadas falsas** (painéis finos de 0,3 m de espessura e 6 a 9 m de altura, pintados na frente e com madeira crua e **escoras diagonais** atrás), **andaimes** andáveis em dois níveis (plataformas a ~2,5 m e ~5 m ligadas por rampas com inclinação abaixo de 30°), **refletores** em tripé apontados para a praça, **trilho de câmera** no chão (dois trilhos e um carrinho), caixas de equipamento empilhadas e rolos de cabo.
- Paleta: madeira, lona, metal cru, fita amarela e preta.
- Alturas variadas para pular e muito objeto solto: pelo menos 8 pegáveis.
- A escada/rampa existente para os telhados do sul pode ser reaproveitada como parte dos andaimes.

### Norte — Torre do Sinal (Camada Silhueta)
- Uma **laje aberta** de pelo menos 30 × 22 m no pé de uma **torre de transmissão** treliçada (base de ~10 × 10 m com colisão, altura visual de 60 m ou mais, luzes vermelhas piscantes podem ser só emissivas), com antenas parabólicas, um caminhão de externa (reaproveite `_build_van`) e cercas baixas nas bordas.
- É a arena da chefe: chão plano e livre, sem obstáculo no meio da laje.
- Paleta: concreto, aço e vermelho de sinal. Um letreiro grande "NO AR" na base da torre.
- Objetos pegáveis: pelo menos 3.

## Critérios de pronto
- `godot_console --headless --path . -s tools/build_hero_city.gd` roda sem erro e grava `scenes/world/hero_city.tscn`.
- `godot_console --headless --path . --import --quit` sem erro.
- `bash tests/run_all.sh` continua com 98 OK.
- Nenhum texto em japonês ou coreano na cena gerada.
- Cada bairro tem os elementos marcados acima; as quatro bocas de avenida estão livres.
- Código GDScript tipado, no estilo do gerador atual (funções `_build_*` pequenas, dados em constantes no topo).

## Como testar
```bash
godot_console --headless --path . -s tools/build_hero_city.gd
godot_console --headless --path . --import --quit
bash tests/run_all.sh
```
O orquestrador faz as capturas de tela e a revisão visual depois.
