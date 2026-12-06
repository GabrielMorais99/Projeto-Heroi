# Tarefa 018 — Revisão cruzada das tarefas 015 a 017 e conferência dos estados visuais

Complexidade: baixa · Estado: **implementado** (2026-12-05)

As tarefas 015 (vilões humanos), 016 (onda da praça) e 017 (rostos próprios) tinham sido commitadas sem revisão cruzada e com estados visuais por conferir.

## Estados visuais conferidos em jogo (corpos novos)
Piscar de dano, aviso de golpe, fantasma fora da camada do herói, Pausa, encolhido pela transmutação e as oito camadas 2D (incluindo Glitch e Blocos): todos funcionam. "Achatar" não existe mais como Edição. O cartaz na parede segue coberto pelo `wall_poster_test`.

## Revisão
Codex (`gpt-6.2-sol`, high, só leitura): 12 achados. Gemini 4 Hydrogen: 14 achados. Cada um foi conferido no código antes de aceitar.

### Corrigido
- **Peça escondida reaparecia** no piscar de dano e no aviso (o charuto do Puxador): malha toda escondida agora sai de cena. *(Codex e Gemini)*
- **Primeiro golpe sofrido não contava** no "dano sofrido" nem ligava o relógio. *(os dois)*
- **Golpe final ficava fora da nota:** o quadro fechava antes de o golpe render estilo. *(os dois)*
- **Aviso de leva ia só para a página de quadrinho**, que vem antes do HUD no grupo `hud`; agora vai para o grupo todo. *(Codex)*
- **Bater no boneco de treino ligava o relógio** da onda. *(Codex)*
- **Primeira leva só por `spawn_points` não nascia.** *(Codex)*
- **Cortes da Montadora ignoravam o instante do impacto** (golpes sem preparação própria): agora começam no ponto do impacto. *(Codex)*
- **Golpe absorvido pela armadura da chefe cortava a animação do ataque** que continuava valendo; a reação de pancada agora espera o inimigo decidir como reage. *(Codex)*
- **Atordoado pelo Teleporte continuava a animação do golpe cancelado.** *(Codex)*
- **Morrer já caído fazia levantar e cair de novo; apanhar caído travava na pose de lançado.** *(Gemini)*
- **Tranco de até 120° ao rodear** perto do limite entre andar de frente e de costas (e a conta do ângulo de costas estava errada): agora há folga entre entrar e sair do "de costas". *(Gemini)*
- **Mistura de 0,2 s encobria a preparação dos golpes rápidos:** a mistura encurta com a preparação. *(Gemini)*
- **Tempo morto entre levas puxava a nota para baixo.** *(Gemini)*
- **Enter do teclado numérico não reiniciava; Enter no instante do último golpe fechava o quadro** (agora espera 1 s). *(Gemini)*

### Não corrigido
- ~~O Recorte da Montadora dispara sem a animação de arremesso~~ — **corrigido em 2026-12-06:** `enemy_boss.gd` emite `shot_fired` ao soltar os projéteis; o `EnemyLook` toca o arremesso a partir do ponto da soltura e o deixa terminar durante a recuperação. Coberto pelo `boss_test`. *(Codex)*
- **Na Silhueta, o aviso laranja e o piscar de dano não aparecem em inimigo comum:** é o comportamento do `toon.gdshader` desde a tarefa 007 (só quem tem `highlight` ganha cor), não veio destas tarefas. *(Codex)* — decisão de design em aberto.
- Imprecisão de um passo de 12 qps no instante do impacto em 2D, giro das mãos continuando com a pose congelada, timer inicial do aviso e reinício sem cena configurada: desprezíveis ou fora da configuração atual.
- `highlight` não espelhado da cápsula: não procede, o realce já é aplicado nas malhas do modelo.

## Verificado
- Import sem erro; `sh tests/run_all.sh` limpo em duas rodadas seguidas.
- Simulação da onda: 5 → 5 → Puxador → quadro final, com o primeiro dano sofrido contado.

## Não verificado
- As correções de animação (reação de pancada adiada, rodear, mistura curta) só foram conferidas por compilação, suíte e captura, não jogando.
