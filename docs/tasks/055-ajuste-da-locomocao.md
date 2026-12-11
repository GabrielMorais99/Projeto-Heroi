# Tarefa 055 — Ajuste da locomoção depois do teste do Gabriel

Complexidade: alta (locomoção e sensação). Feita pelo orquestrador, com medição no jogo; revisão independente depois.

## Retorno do Gabriel (10/12)
- Marcou como estranho: caminhada lenta, correr com Shift, pivô e freada, pulo andando curto, inclinação exagerada, passada, pouso e paletó/cabelo.
- "O Shift já tem um dash de poder, não seria ideal usar ele para correr."
- "O personagem tá melhor, mas quando ele caminha às vezes fica esquisito andando. Correndo tá legal."
- Escolheu: **corre sozinho** (anda e, segurando o direcional, passa a correr) e **sem pivô** (vira na hora).

## Diagnóstico da caminhada (captura quadro a quadro, `probe_walk.gd`)
- **Tranco de inclinação:** andando, a direção da velocidade gira a 12 rad/s. A cada troca de direção (curva, zigue-zague), o HeroLean deitava o corpo 10° em poucos quadros e voltava em 0,2 s. É o "às vezes fica esquisito".
- **Pouso:** no ar a subida do RootLock ia a zero, e no pouso voltava aos poucos (`settle_time`). O pé ficava até 13 cm dentro do chão por cerca de 0,1 s, e o quadril caía na saída do pulo.
- **Passada:** os dois clipes de caminhada (`p/Walk` e `p/Walk_Formal`) têm a mesma passada natural (1,07 m/s, passo de 0,71 m). A 1,4 m/s, a cadência já é a de uma pessoa (cerca de 2 passos/s).

## Decisões
1. **Correr:** a corrida liga sozinha depois de `run_after` (0,5 s) com o direcional cheio (`run_min_input` 0,9; no analógico, meio caminho continua andando) e só no chão. Soltar o direcional para. Shift é só o dash; com o direcional, o dash emenda na corrida.
2. **Sem pivô:**
   - na reversão (mais de 135°), a velocidade troca de lado na hora, sem frear, e o corpo vira a 60 rad/s (cerca de 0,05 s);
   - o pivô continua no código, desligado (`pivot_enabled`);
   - freios mais curtos (corrida 50, caminhada 16 m/s²): a parada correndo cai de 0,30 para 0,22 s.
3. **Caminhada:** 1,4 → 1,6 m/s, com o limite da escala da passada em 1,5. O pé escorrega 12%.
4. **Pulo andando:** no ar, sem correr, o direcional leva a `air_walk_speed` (4 m/s), não à caminhada.
5. **Inclinação:**
   - a de curva só aparece correndo: nada até 3 m/s e inteira a partir de 6 m/s;
   - correndo, continua até 14°, porque o Gabriel gostou da corrida.
6. **RootLock:**
   - no ar, a subida fica a do último apoio, porque o quadril baixo vem da conversão e vale para todas as animações;
   - no chão, sobe na hora;
   - no Modo Desenho, sai aos poucos;
   - sem `settle_time`.
7. **Paletó e cabelo:** sem direção do Gabriel (a pergunta foi fechada antes da resposta). Ficam como na 054 até ele dizer se balançam pouco, demais ou estranho.

## Arquivos
- `scripts/player/player_controller.gd`, `scripts/player/movement_stats.gd` e `data/player/default_movement_stats.tres`
- `scripts/player/hero_lean.gd`, `scripts/player/hero_root_lock.gd` e `scripts/player/hero_visual.gd`
- `scripts/ui/controls_panel.gd` e `docs/GDD.md`
- `tests/locomotion_test.gd` e `tests/feet_test.gd`

## Critérios de pronto
1. Segurando o direcional, anda a 1,6 m/s e, depois de 0,5 s, corre a 8 m/s sem Shift. Soltar Shift não muda nada.
2. A reversão correndo fica no lado novo em menos de 0,03 s, sem cair abaixo de 7 m/s, e o corpo vira em até 0,1 s. Vale também no 2D.
3. Andando em zigue-zague, a inclinação fica abaixo de 1°; correndo em círculo, passa de 4°.
4. Desde o primeiro quadro do pouso andando, nenhum pé fica abaixo da folga do chão. No ar, a subida do RootLock não muda.
5. No pulo andando, o herói chega a 4 m/s no ar.
6. A suíte inteira passa.

## Revisão
Revisor: Codex (`gpt-6.2-sol`, high). O orquestrador conferiu cada achado no código.

**Aceitos e corrigidos:**
- **Analógico pela metade:** o tempo da corrida contava com ele. Agora conta só com o direcional cheio (`run_min_input`).
- **Analógico de volta à metade:** a corrida seguia a 8 m/s. Agora para abaixo de 80% de `run_min_input`.
- **Virar e pular no mesmo passo:** o giro rápido era cortado no ar (0,175 s para virar). Agora continua (0,05 s).
- **Testes:**
  - a corrida automática é amostrada a ±0,05 s de `run_after`;
  - novos casos: analógico pela metade e de volta, toque em Shift emendando a corrida, e virar pulando;
  - a medida dos pés no pouso é armada já no passo do contato.
  - O `locomotion_test` tem 43 verificações.

**Descartado:**
- "A inclinação de 14° decai por suavização quando a velocidade cai abaixo de 3 m/s": ela some em cerca de 0,1 s, que é a transição desejada.
