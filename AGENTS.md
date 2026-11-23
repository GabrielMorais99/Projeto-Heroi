# Regras para agentes (Claude/Fable e Codex)

## Projeto
Jogo de ação em **Godot 4.7** com **GDScript** (tipado). Design em `docs/GDD.md` — leia antes de qualquer tarefa.

## Papéis
- **Orquestrador (Claude Fable 5.2):** quebra o roadmap em tarefas pequenas, escreve o briefing, delega, revisa o diff e testa no Godot. Decide arquitetura.
- **Executor (Codex CLI):** implementa uma tarefa fechada por vez, sem mudar arquitetura nem arquivos fora do escopo do briefing.
- **Humano (Gabriel):** decide design, aprova commits, testa a sensação do combate.

## Como delegar ao Codex
```bash
codex exec --cd "D:/Projetos/Projeto-Heroi" "<briefing>"
```
Briefing deve conter: objetivo, arquivos permitidos, critérios de pronto, como testar.
Depois: orquestrador revisa `git diff`, roda `godot --headless --check-only` / testes e aceita ou pede ajuste.

## Convenções
- Pastas: `scenes/`, `scripts/<area>/`, `shaders/`, `assets/`, `docs/`.
- `snake_case` para arquivos e funções; `PascalCase` para `class_name`.
- GDScript com tipos estáticos (`var speed: float = 8.0`).
- Golpes, inimigos e habilidades são **dados** (`Resource`/`.tres`), não lógica hardcoded.
- Um só mundo 3D; o modo 2D é câmera ortográfica + trava de eixo + shader. Nunca duplicar lógica por modo.
- Sinais para comunicação entre sistemas (ex.: `trust_changed`, `dimension_changed`).
- Não editar `.godot/` nem arquivos `.import`.

## Originalidade
Inspirado no *tema* de To Be Hero X, mas sem copiar personagens, nomes, visuais, músicas ou cenas do anime.

## Documentação (Cérebro / Obsidian)
Vault em `D:\Cerebro`; hub do projeto em `D:\Cerebro\Projetos\Projeto-Heroi\Projeto-Heroi.md`.
- O **orquestrador** documenta (o Codex não escreve no vault).
- Ao fim de cada sessão: nova entrada no topo de `Devlog.md` e atualizar "Status atual" no hub.
- Decisão de arquitetura/design → novo ADR em `Decisoes/` (template em `D:\Cerebro\Templates\ADR.md`).
- Pesquisas → `Pesquisa/`. Use `[[wikilinks]]` entre notas.
- `docs/GDD.md` no repo continua sendo a fonte da verdade do design; o Cérebro guarda o porquê e o histórico.

## Ferramentas
- `godot` (editor) e `godot_console` (CLI/headless) estão no PATH.
- Validar: `godot_console --headless --path . --import --quit`

## Git
Uma tarefa = um commit pequeno. Não fazer commit/push sem aprovação do humano.
