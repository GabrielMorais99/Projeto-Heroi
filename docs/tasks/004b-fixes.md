# Tarefa 004b — Correções aceitas da revisão da 004

Complexidade: média (gpt-6.2-sol medium)

## Arquivos permitidos
`scripts/enemies/enemy_grunt.gd`, `scenes/enemies/enemy_grunt.tscn`, `scripts/player/player_controller.gd`, `scripts/world/dimension.gd`.

## Correções
1. **Aviso some antes do golpe** (`enemy_grunt.gd:158`): o material/tamanho de aviso (windup) continua durante o `ATTACK` até o primeiro frame ativo da hitbox; só então volta ao normal.
2. **Capangas empilhados** (`enemy_grunt.gd:124`): na perseguição e no espaçamento, somar uma força de separação dos outros nós do grupo `enemies` a menos de 1.3 m (empurra para longe, proporcional à proximidade; no 2D, só ao longo de `plane_axis`).
3. **Travar em obstáculo** (`enemy_grunt.gd:124`): se `is_on_wall()` durante CHASE, desviar pela tangente da parede (`get_wall_normal().cross(Vector3.UP)`, escolhendo o sentido que mais aproxima do player) por pelo menos 0.4 s antes de voltar a mirar direto.
4. **Renascer no lugar da morte no 2D** (`player_controller.gd:118`): ao renascer, se estiver no 2D, voltar ao 3D com um novo `Dimension.force_mode(mode: Mode) -> void` (sem cooldown, sem flash/hitstop, emitindo `dimension_changed` e aplicando o estilo do modo) e renascer no spawn original, **sem** projetar.
5. **Cooldown do dash congelado no hitstun** (`player_controller.gd:147`): decrementar `_cooldown_left` antes do retorno antecipado do hitstun.
6. **Knockdown flutuando** (`enemy_grunt.gd:173`, `enemy_grunt.tscn:64`): o encolhimento do knockdown escala um nó visual com origem nos **pés** (crie `Visual` com origem no chão como pai do corpo e do visor, se ainda não existir) e a forma da `Hurtbox` cai para metade da altura (centro também abaixado) durante o KNOCKDOWN, restaurando ao levantar.

## Critérios de pronto
- Não mudar mais nada. Não fazer commit. O orquestrador valida no Godot.
