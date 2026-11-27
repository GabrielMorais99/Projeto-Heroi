# Tarefa 019 — O 2D como página de quadrinho

Complexidade: **alta** (shader de tela + transição de dimensão) · Estado: **implementado** pelo orquestrador (2026-11-27). `scripts/ui/comic_page.gd`, `shaders/comic_page.gdshader`, `shaders/comic_turn.gdshader`, cores de página nos estilos; `tests/comic_page_test.gd` 12 OK; capturas `docs/capturas/019-*.png`. A cena da página é montada em código (sem `.tscn` próprio).

Pedido do Gabriel: o modo 2D (segurar Q, escolher uma dimensão na roda) "não tem contexto": o mundo só vira câmera lateral com um filtro. Direção escolhida: **página de quadrinho**. Ao estalar para uma dimensão 2D o mundo se dobra numa página de HQ: a luta vira quadros com bordas, com onomatopeias, e cada dimensão é um estilo de desenho da página. Voltar ao 3D **rasga a página**.

Leia antes: `docs/GDD.md` (4.1), `AGENTS.md`, `scripts/world/dimension.gd` (`layer_changed`, `shift_performed`, `set_style`, `layer_style`), `scripts/world/reality_style.gd`, `shaders/screen.gdshader` e `shaders/styles/`, `scripts/ui/hud.gd`, `scripts/player/camera_rig.gd`.

Regra de arquitetura (AGENTS.md): um mundo 3D só; o 2D é câmera ortográfica + trava de eixo + shader. **Não** duplicar lógica por modo. Tudo aqui é apresentação (shader/UI/tween), sem mexer em combate.

## O que fazer
1. **Moldura de página** (`scripts/ui/comic_page.gd`, `CanvasLayer` acima do filtro de estilo e abaixo do HUD; cena instanciada em `scenes/main.tscn`):
   - Só aparece enquanto `Dimension.layer != 0`.
   - Margem de papel em volta da tela (cor de papel levemente amarelada, 3–4% da largura) com sombra interna, como a borda de uma página impressa.
   - A área de jogo fica dentro de um **quadro** com contorno preto grosso (6–8 px a 1080p) e cantos levemente irregulares (traço de nanquim, pode ser shader com ruído no SDF do retângulo).
   - Um **quadro secundário pequeno** no canto superior (cerca de 22% da largura) mostra o rosto do herói em close: usar um `SubViewport` com uma `Camera3D` que segue a cabeça do herói (osso `Head` do esqueleto, se existir; senão posição + 1,6 m) olhando de frente, com o mesmo filtro da dimensão. Esse quadro troca para o close do inimigo mais perto quando um intruso rasga a tela (`show_alert` do HUD) por 1,5 s.
   - Número de página no rodapé (ex.: "Nº 1 · p. 3", a página sobe a cada entrada no 2D) e o nome da dimensão como título do capítulo no topo, em letra de HQ.
2. **Transição de entrada** (no `Dimension.layer_changed` de 0 para 2D): a imagem do 3D (captura da viewport do frame anterior) **dobra como página virando**: shader de page curl de 0,35 s em tempo real (ignora `time_scale`), revelando a página 2D por baixo. Som: usar o som de troca de dimensão existente.
3. **Transição de saída** (2D → 0): a página **rasga** de cima a baixo: shader com uma linha de rasgo serrilhada que se abre em 0,3 s, as duas metades caem/afastam e revelam o 3D. Rápido: não pode atrasar a fuga para o 3D (a entrada do jogador já foi processada; é só visual).
4. **Troca entre duas dimensões 2D**: página vira de novo (mesmo curl, mais curto, 0,25 s) e o título muda.
5. **Onomatopeias**: nos golpes do herói que acertam enquanto no 2D, desenhar uma onomatopeia de HQ (texto próprio, nada copiado: "PÁ!", "TUM!", "VUSH!", "KRAK!" para pesado/lançador) perto do ponto de impacto, com contorno, inclinada, que cresce e some em 0,4 s. Se já existir um sistema de onomatopeias no projeto, reaproveitar e só garantir o estilo de HQ no 2D.
6. Tudo respeita o estilo de cada dimensão: cor do papel e do traço vêm do `RealityStyle` da camada (adicionar `@export var page_paper: Color` e `@export var page_ink: Color` em `reality_style.gd` com padrões neutros; preencher nos `.tres` das 6 dimensões com tons que combinem com o filtro de cada uma).

## Arquivos permitidos
`scripts/ui/comic_page.gd` (novo), `scenes/ui/comic_page.tscn` (novo), `shaders/comic_*.gdshader` (novos), `scripts/world/reality_style.gd`, `data/world/styles/*.tres`, `scenes/main.tscn` (só instanciar a página), `scripts/ui/hud.gd` (só se precisar expor um sinal de alerta), `tests/comic_page_test.gd` (novo), `tests/run_all.sh`.
Não mexer em combate, `player_controller.gd`, `plane_lock.gd`, `.godot/`, `.import`.

## Teste (`tests/comic_page_test.gd`, linhas `OK | …`)
- No Real a página está oculta; ao estalar para uma camada 2D ela aparece, com o título igual a `Dimension.layer_name(layer)`.
- O contador de página sobe a cada entrada no 2D.
- Ao voltar ao Real, a transição de rasgo termina em ≤ 0,35 s de tempo real e a página some.
- `Engine.time_scale` não é alterado pela página.
- A suíte inteira (`sh tests/run_all.sh`) continua passando.

## Pronto quando
- `godot_console --headless --path . --import --quit` sem erro e a suíte passa.
- Capturas em `docs/capturas/019-*.png`: página no Neon, no Mangá e no meio do rasgo (use `godot_console --path . --resolution 1280x720 -s <script>`).
- Não fazer commit.
