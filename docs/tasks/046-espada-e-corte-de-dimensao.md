# Tarefa 046 — Espada de objeto e Corte de Dimensão

Complexidade: alta · Estado: **implementada** (2026-12-06) · Não foi jogada pelo Gabriel ainda

## Pedido (Gabriel, 2026-12-06, depois de jogar)
- "itens que dá para pegar deveria ter uma tecla atalho que o boneco pega e um poder que
  transforma em uma espada esses itens"
- "e você consegue usar combos com a espada"
- "e quando transformado o X com a espada ele corta a dimensão" / "efeito de cortar dimensão"

## O que mudou
### Pegar (era descoberta, não falta de função)
O G já pegava o objeto mais perto, mas nada na tela dizia isso perto do objeto, e ele ficava
flutuando na cintura. Agora:
- o objeto ao alcance (`pickup_reach`) mostra o cartaz **"G pegar · B espada"** (`PickupProp.set_prompt`);
- o objeto pego vai para a mão direita (`HeroVisual.hand_position`);
- o painel de controles ganhou as linhas do G, do B e dos combos de espada.

### Poder: objeto vira espada (tecla B)
- `SwordData` (`scripts/combat/sword_data.gd`, recurso `data/combat/sword/hero_sword.tres`):
  golpes, golpes quando transformado, duração, aviso de fim, tamanho e cores da lâmina.
- B com objeto na mão: estalo, o objeto some e vira espada. B sem objeto na mão mas com um ao
  alcance: pega e transforma de uma vez. B com espada e outro objeto: renova o tempo.
- G continua igual (pegar; de novo: ataque único sorteado).
- **Duração: 30 s.** Nos últimos 3 s a lâmina pisca; ao fim ela se desfaz em blocos e os chutes
  voltam. Morrer também tira a espada. **Transformado (V), o tempo não corre.**
- `PlayerController`: `equip_sword(data)`, `set_transformed(active)`, `sword`, `sword_left`,
  sinais `sword_changed` e `dimension_cut`. A troca de golpes é só trocar o `MoveSet` do
  `AttackRunner`.

### Combos de espada (dados em `data/combat/sword/`)
- J J J: `sword_light_1 → 2 → 3` (`p/Sword_Regular_A/B/C`).
- K (ou K emendado depois de qualquer J): `sword_heavy` (`p/Sword_Attack`).
- No ar continuam os chutes aéreos.
- Parado, a espada fica abaixada ao lado do corpo (`sword_rest_tilt`) para aparecer com a
  câmera atrás; nos golpes volta a seguir a mão.

### Corte de Dimensão (espada + Transformação)
- `MoveSet.heavy_override`: com ele preenchido, todo golpe forte no chão vira esse golpe. O
  conjunto `sword_transformed_move_set.tres` usa `dimension_cut.tres`.
- `AttackData.cuts_dimensions`: o golpe acerta alvos de qualquer camada e acorda o exilado
  desenhado. Vale também para a repetição do Golpe Eco.
- `dimension_cut`: faixa de 5 × 3 × 16 m à frente, dano 40.
- Efeito: `reality_rift.gdshader` modo 8 (`Shape.SLASH`, 0,72 s). Um risco branco percorre uma
  reta diagonal, as duas metades da tela escorregam, a fresta mostra o outro lado em retícula
  fria e fecha. O ângulo alterna de sinal a cada corte. No mundo: arco maior e uma lâmina de luz
  de 16 m no chão.

## Arquivos
Novos: `scripts/combat/sword_data.gd`, `data/combat/sword/*.tres`, `tests/sword_test.gd`.
Alterados (só acréscimos): `attack_data.gd`, `attack_runner.gd`, `move_set.gd`,
`player_controller.gd`, `hero_visual.gd`, `hero_fx.gd`, `hero_sounds.gd`, `hero_transmute.gd`,
`pickup_prop.gd`, `reality_rift.gd`, `reality_rift.gdshader`, `controls_panel.gd`,
`player.tscn`, `tests/run_all.sh`.

## Verificado
- `godot_console --headless --path . --import --quit` sem erro.
- `tests/sword_test.gd` (29 verificações): aviso, G, B, renovar, três cortes acertando,
  forte comum não atinge exilado, Corte de Dimensão a 10 m e entre camadas, rasgo liga e
  desliga, tempo parado quando transformado, espada expira e os chutes voltam.
- Capturas: `docs/capturas/046-aviso-de-pegar.png`, `046-espada-na-mao.png`,
  `046-corte-de-dimensao.png`.

## Revisão cruzada
Implementação: Codex (`gpt-6.2-astra`, duas passadas). Revisão: Codex Astra high, 6 achados.
Aceitos e corrigidos: Eco perdia o alcance entre camadas; objeto que já estava na cena podia
ficar fora da lista de pegáveis. Descartados: `run_all.sh` (estava alterado), duração do rasgo
(0,72 s é proposital). Em aberto: apertar V entre o B e o clique dos dedos ainda converte o
objeto; a espada ao acabar soma pontos de estilo como um estalo. Gemini sem cota em 06/12.

Achado pelo orquestrador: o tween da lâmina de luz dava erro por parâmetro de shader não
iniciado; a espada parada ficava escondida atrás do corpo; o aviso estava ilegível; o teste
falhava de vez em quando porque o Intruso da arena batia no herói.

## Limites
- O `HeroVisual._make_white_hair` não refaz a textura em modo sem tela (só afeta teste).
- A animação parada com espada é a mesma de mãos vazias; só a lâmina muda de pose.
- No Modo Desenho a espada some (continua equipada).
