# Regras para agentes (Claude/Fable e Codex)

## Projeto
Jogo de ação em **Godot 4.7** com **GDScript** (tipado). Design em `docs/GDD.md` — leia antes de qualquer tarefa.

## Papéis
- **Orquestrador (Claude Fable 5.2):** quebra o roadmap em tarefas pequenas, escreve o briefing, delega, revisa o diff e testa no Godot. Decide arquitetura.
- **Executor (Codex CLI):** implementa uma tarefa fechada por vez, sem mudar arquitetura nem arquivos fora do escopo do briefing.
- **Humano (Gabriel):** decide design, aprova commits, testa a sensação do combate.

- **Revisor (Gemini CLI):** revisão independente do diff, pesquisa de referências (combate, shaders, animação). Só sugere — não edita.

## Ciclo de uma tarefa
1. Orquestrador escreve o briefing em `docs/tasks/NNN-nome.md` (objetivo, arquivos permitidos, critérios de pronto, como testar).
2. **Codex implementa:**
   ```bash
   codex exec -m gpt-6.2-sol -c model_reasoning_effort=medium --sandbox workspace-write --cd "D:/Projetos/Projeto-Heroi" "Implemente docs/tasks/NNN-nome.md. Siga AGENTS.md. Nao faca commit."
   ```
3. **Revisão cruzada:** orquestrador revisa o `git diff` e roda a validação; Codex (Sol high) e Gemini revisam o mesmo diff em paralelo:
   ```bash
   codex exec -m gpt-6.2-sol -c model_reasoning_effort=high --sandbox read-only "Revise o git diff atual contra docs/tasks/NNN-nome.md. Liste bugs com arquivo:linha. Nao edite."
   { git diff HEAD; git ls-files --others --exclude-standard | xargs -I{} sh -c 'echo "=== NOVO: {}"; cat "{}"'; } | gemini -p "Revise este diff de Godot 4.7/GDScript contra docs/tasks/NNN-nome.md. Liste bugs e problemas de game feel com arquivo:linha. Nao reescreva o codigo."
   ```
4. **Triagem:** o orquestrador junta as sugestões (dele, do Gemini e do Codex), descarta as que não se confirmam e manda só as **aceitas** de volta ao Codex como correção (`codex exec resume --last "<correções aceitas>"`).
5. Validação final + teste de sensação pelo Gabriel → commit aprovado.

### Modelos
- **Orquestração:** modelos topo de linha — Claude Fable 5.2 ou `gpt-6.2-astra`. O Astra é o mais caro: em implementação/revisão, só para tarefas **complexas** (ver abaixo).
  - **Reserva:** quando o limite de uso do Astra estiver baixo, orquestrar com `gpt-reserve` (rápido e barato).
- **Implementação:** `gpt-6.2-sol` medium.
- **Revisão:** `gpt-6.2-sol` high + Gemini Neon (quando houver `GEMINI_API_KEY`).
- **Gemini Neon** tem duas variantes, segundo o Gabriel: uma de **orquestração** (candidata a orquestrador, ao lado do Astra) e a **normal** (revisão/pesquisa). Nomes exatos a confirmar na CLI quando a chave de API estiver configurada.
- **Tarefas complexas** → trocar Sol por `gpt-6.2-astra` (implementação e revisão). Complexo = shaders, troca de dimensão 2D/3D, sistema de combate/frame data, IA de chefe, bugs que o Sol não resolveu, mudanças de arquitetura. O briefing marca `Complexidade: alta` quando for o caso.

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
