# Reforma do combate (sobre a 4.43.0) — nota de passagem viva

Atualizada em 31/12/2026, 13h10 (Brasília). **Leia este arquivo primeiro se for continuar esta frente.**

| Item | Valor |
|---|---|
| Ramo | `claude/project-thread-54vgoq`, saído da `main` em `00c325a` (4.43.0, código 306) |
| Versão no projeto | ainda 4.43.0 (306). Subir só na entrega |
| PR | ainda não aberto. Abrir para a `main` quando as provas passarem |
| Entregue ao dono | nada ainda: nem filme, nem build |
| Situação | **em obra, não juntar**: cinco provas da verificação que passavam na 4.43.0 falham aqui (abaixo) |

## O pedido do dono

"CAGE PULSE 4.43.0 — COMBAT REALISM OVERHAUL", com UFC Undisputed 3 de referência. Prioridade absoluta: naturalidade,
biomecânica, contato físico e jogabilidade. Pede, nesta ordem de base para acabamento:

1. corpo em pé (joelho, quadril, equilíbrio, pé que não patina) e passos;
2. transições sem salto; braços, ombros e mãos com limite de junta e pegada de verdade;
3. clinch refeito: entradas, esgrima dividida, colar simples e duplo, cinturada, thai, cabeça e braço, grade, joelhada,
   cotovelada, queda e defesa, separação;
4. chão: guarda fechada, aberta e borboleta, meia, cem quilos, norte-sul, montada, costas, tartaruga; passagens,
   raspagens, finalização e defesa, levantar técnico e explosivo;
5. golpes com preparação, giro de quadril, transferência de peso, extensão e volta; diferença por altura, peso, alcance,
   cansaço e estilo; reação por região, knockdown contextual, queda controlada;
6. espaço e grade, passos de lado, pivô, círculo e corte de caminho;
7. rosto, olhar, piscada, respiração; camisa e bandeira da pré-luta sem nome torto, tremor ou atravessamento;
8. provas automáticas para 14 situações e um visualizador interno de esqueleto, juntas, colisões, contato e estados;
9. desempenho; tudo integrado na luta principal e testado.

Regras dele: não fingir correção, não esconder defeito com animação improvisada, evoluir a arquitetura que existe em vez
de criar sistema paralelo, nada de braço ou perna deformado, atleta patinando, contato sem coerência ou teletransporte,
e não terminar só com relatório.

## Feito

**Corpo em pé** (`e78abef`). `biomech_3d.gd` é uma etapa do `Steady.settle`:

- o pé que está na lona fica preso onde pisou e só sai com um passo (`Foot`: HELD, STEP, FREE);
- ombro e cotovelo com limite anatômico (`strain`, `hand`, `elbow`). O `Apart` roda depois e quebrava o limite de novo,
  por isso `Apart._straight` termina com `_arms`;
- bacia e pescoço com aceleração máxima (`PUSH`) e centro de massa de volta para cima dos apoios (`balance`);
- base própria por escola em `capture_layer.gd` (`BASES`) e `Footwork.settle_base`.
- `CAGEPULSE_SEM_BIOMECANICA=1` desliga tudo, para comparar.

**Clinch em volume.** `clinch_3d.gd` estende o `mat_3d.gd` (mesmo encaixe e mesma separação de corpos do chão), com as
fichas em `clinch_positions.gd`: `dividida`, `cintura`, `cabeca_braco`, `nuca`, `colar`, `grade_dupla`, `grade_cabeca`.

- Quem manda, a pegada, a grade e o golpe vêm do motor (`_tie_owner`, `_grip`, `_plum`, `_wall_load`). `Sheets.options`
  escolhe a ficha pela pegada e pela escola; troca a cada 1,7 a 4,2 s ou no lance `clinch`.
- As fichas usam o comprimento da perna e do tronco de cada um: o mais alto dobra mais o joelho.
- `_room` aprende quanto espaço os dois corpos pedem; sem isso o tronco era empurrado depois e as mãos ficavam no ar.
- `touch` dobra o punho para a palma deitar nas costas ou na nuca (`WRIST_CURL` em `fight_view_3d.gd`, vale no chão também).
- Joelhada, cotovelada e soco curto saem da pegada em `_hit_short`. O boxe continua com o clinch antigo.
- Entra em `FightView3D._stage_cast` (`_tie.step`) e `_let_go` (`_tied`). Os pontos vão na faixa 4 da fita.
- A entrada espera os dois ficarem ao alcance do braço (`ARMS_LENGTH`).

Medido em 40 s da mesma luta nas duas versões, wrestling contra karatê, semente 18 (4.43.0 → agora), no clinch: cotovelo
impossível 27,3% → 0% dos quadros, ombro fora da faixa 11,3% → 0%, pé apoiado que desliza 27,5% → 5,4%. **A distância da
mão até a pele não melhorou: 1,8 → 2,7 cm.** O diagnóstico inicial falava em 7 cm, mas era erro da régua (raio médio de um
corpo); com as cápsulas de verdade a 4.43.0 já ficava perto. O que mudou nas mãos foi o lugar: escápula, lombar e nuca.
Em pé, na guarda: pé que desliza 7 a 8,5% → até 0,2%.

## Falha agora e passava na 4.43.0 (primeira coisa a resolver)

Rodadas nas duas árvores com `tools/provas_movimento.sh`:

| Prova | O que diz | Pista |
|---|---|---|
| `contato-3d` | gancho, overhand e direto param de 0,13 a 0,29 U da pele (o limite é 0,10); braço do direto variou 16% | lê `f.spots`, antes do `Steady`: olhar primeiro a base nova (`capture_layer`, `footwork_3d`) e a mistura de pontos |
| `movimento-chute` | apoio de 0,12 a 0,26 U fora da lona no chute alto, lateral e frontal | o pé de apoio não pode dar passo nem subir com a outra perna no ar (`Biomech.feet`: `tight` e `STRIDE_WAIT`) |
| `transferencia-peso` | "Antepé sem apoio" em jab, direto e chutes | mesma origem do pé de apoio |
| `corpos` | chute frontal ao corpo: o peito de quem recebe entra 1,0 no pé | não investigado |
| `rebolado` | parado na guarda: quadril 0,52 U/s (limite 0,40) e giro do peito 40,02 °/s (limite 40,0) | `balance` e `PUSH` mexem na bacia |

Passam: apoio, quedas, juntas, encarada-3d, costas-3d, cadeia-soco, disputa-clinch, reprise-mistura, passos,
pernas-tremor, defeitos (sementes 11 e 18). As demais provas da verificação ainda não rodaram neste ramo.

## Falta, em ordem

1. Consertar as provas acima, sem afrouxar limite de prova.
2. Clinch: conferir com alturas e pesos diferentes (`--div=M57 --div2=M93`), olhar cotovelada e uppercut de perto, a
   saída (`solta`) e a reprise. `cabeca_braco` ainda tem braços muito esticados.
3. Chão: as posições do motor são só `guarda, meia, lateral, montada, costas`. As variações entram como fichas em
   `mat_positions.gd` (norte-sul, borboleta, joelho na barriga, tartaruga defensiva), com passagem apoiada.
   Cotovelo ainda salta de 30 a 47 cm num quadro na disputa da guarda e no cem quilos (`defeitos_probe`, semente 11 e 18).
4. Queda: pé ainda desliza em 13 a 32% dos quadros.
5. Golpes, reações por região e diferença visível de estilo.
6. Olhar, rosto, camisa e bandeira da pré-luta (`walkout.gd`, `walk_set_3d.gd`, `human_cloth.gdshader`): ainda não lidos.
7. `biomecanica_probe.gd`: `TETO` está vazio e a prova sempre sai com 0. Pôr limites, cobrir as 14 situações, entrar no
   `verificar-noite-de-luta.yml`. Visualizador interno de esqueleto e contato: não começado.
8. Entrega: `check_scripts`, lista da verificação inteira, `.gd.uid`, versão em `project.godot` e `export_presets.cfg`,
   rodada 273 no `HANDOFF.md`, `LUTA_3D.md`, PR, filmes de antes e depois. O APK precisa da chave do dono, que fica só no
   PC dele: chave, senha e APK não entram no repositório.

## Como medir

```bash
bash tools/biomecanica_pares.sh /tmp/bio 40                 # quatro lutas, medidas por situação
bash tools/provas_movimento.sh /tmp/provas                  # provas de movimento da verificação
bash tools/filme_luta.sh /tmp/f1 19 20.7 perto wrestling,karate 18 6   # quadros de uma luta
xvfb-run godot --fixed-fps 60 --path . --script res://tools/clinch_sheet.gd -- --pegada=nuca --lance=joelhada --t=0.3,0.5 --out=/tmp/k.png
```

`clinch_sheet.gd` imprime distância dos pescoços, braço esticado, palma até a pele e joelhos de cada pegada; a primeira
foto de cada pegada ainda pode sair preta (`--detalhe` mostra pedido e resposta de cada braço).

## Armadilhas

- Ordem do quadro: chão → clinch → pose → `Steady` → `Apart` → fita. O que muda a pose precisa ir na fita.
- Estado novo com `Array` tipado: ternário entre listas literais devolve `Array` sem tipo e dá erro só em execução.
- `Mat3D.over` desloca a pose para o centro do chão; em pé o clinch usa a versão dele, sem deslocar.
- O tornozelo com a sola na lona fica a 0,07 U; a ponta, a 0. Acima de `GROUNDED` (0,075) o pé não prende.
