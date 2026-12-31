# Reforma do combate (sobre a 4.43.0) — nota de passagem

Atualizada em 31/12/2026, 14h (Brasília). **Quem vai continuar esta frente começa por aqui.** O pedido do dono, na
íntegra, está em [COMBATE_REALISTA_PEDIDO.md](COMBATE_REALISTA_PEDIDO.md).

| Item | Valor |
|---|---|
| Repositório | `fragamurilo-netizen/games-and-games`, pasta `noite-de-luta/`, Godot 4.7.2 |
| Ramo | `claude/project-thread-54vgoq`, saído da `main` em `00c325a` (4.43.0, código 306). Tudo está enviado |
| Versão no projeto | ainda 4.43.0 (306). Subir só na entrega |
| PR | ainda não aberto. Abrir para a `main` quando as provas passarem |
| Entregue ao dono | nada ainda: nem filme, nem build |
| Situação | **em obra, não juntar**: três provas que passavam na 4.43.0 falham aqui (abaixo) |
| Quem mexe agora | ninguém: a conversa que fez isto parou para o colega assumir |

## Começar em cinco minutos

```bash
git fetch origin claude/project-thread-54vgoq && git switch claude/project-thread-54vgoq
git worktree add /tmp/base 00c325a          # a 4.43.0 ao lado, para comparar
cd noite-de-luta && godot --headless --path . --import   # e o mesmo em /tmp/base/noite-de-luta
```

1. Ler `AGENTS.md`, `noite-de-luta/AGENTS.md` e esta nota.
2. Resolver "Falha agora", logo abaixo: a causa já está achada nas provas do chão.
3. Seguir "Falta, em ordem". Trabalhar neste ramo ou num novo saído dele; não refazer da `main`.

Regras do dono que valem sempre: português do Brasil; corpo em proporção real em cada categoria (nada de braço enorme
com cabeça pequena); **foto de atleta não entra no repositório, no save nem no APK**; chave de assinatura, senha e APK
não entram no repositório; não afrouxar limite de prova para passar; manter esta nota em dia a cada etapa.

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

**Provas que o corpo em pé tinha quebrado** (`eaeed29`), todas de volta: o golpe que chega vai soltando o quadril e o pé
de apoio (`sent` e `firm` em `steady_3d.gd` e `Biomech.feet`), o braço não estica mais que 0,3% (`ARM_STRETCH`) e o peito
tem inércia na guarda (`CHEST_S`).

**Chão** (`07b64a3`).

- Seis posturas novas em `mat_positions.gd`, no fim de cada lista para não mudar os números antigos: guarda 6 (borboleta)
  e 7 (em pé dentro da guarda), lateral 4 (norte-sul) e 5 (joelho na barriga), montada 4 (alta), costas 4 (montada nas
  costas, de bruços). Vistas de perto em fotos do M77, parecem naturais. **São variações visuais de `guarda`, `lateral`,
  `montada` e `costas`: o motor da luta não sabe delas.**
- `_striking` agora sorteia entre as posturas de bater da posição; antes usava sempre a primeira.
- `solid_bodies_3d.gd`: `fit` ajusta os raios à barriga, bacia, antebraço e panturrilha reais de cada atleta, medidos na
  malha por `Apart.volumes_of`. No peso-pesado o antebraço entrava 7,1 cm no peito do clinch na grade; agora 5,8.
- `Mat3D._shoulders`: depois de separar os corpos, o cotovelo procura uma volta que a junta aceite sem entrar no outro
  (`_sunk`), e `SWEEP_V` limita quanto ele roda por segundo. Fica desligado nas costas com gancho (`_solid.grab >= 0`).
- `Steady` e `Apart._arms` não mexem no braço quando o chão ou o clinch passam de 60% (`f.locked`).

## Falha agora e passava na 4.43.0 (primeira coisa a resolver)

| Prova | O que diz | Causa e saída |
|---|---|---|
| `corpos` | `chave_joelho:t:guarda`: a canela de quem recebe entra 11,7 cm no peito (limite 10,0), q288 | **Causa confirmada**: a finalização sai de uma das duas posturas novas da guarda (6 ou 7). Sem elas dá 6,5 cm. Raio e cotovelo não têm culpa. Saída: em `Mat3D._grip`, passar por uma postura antiga da posição antes da ficha da finalização, ou dar uma etapa `pre` própria |
| `pernas-no-chao` | `mata_leao` por cima, nas costas: pernas atravessando (-0,15) | Provável mesma origem: o golpe sai da postura nova de bruços (costas 4). Não confirmado |
| `costas-3d` | "luva e antebraço" 0,534 e "gancho e coxa" nos limites (0,52 e 0,78): 2 quadros de 2.896 | Provável efeito do raio novo da F57 em `Solid.fit`. Não confirmado |

Passam, rodadas nesta versão do código: apoio, quedas, gestos, encarada-3d, reprise-mistura, contato-3d,
contato-boxe-3d, movimento-chute, transferencia-peso, rebolado (0,40 no limite de 0,40) e disputa-clinch.
Passaram antes das últimas mudanças do chão e precisam rodar de novo: contato-3d-30, contato-boxe-3d-30,
transferencia-boxe, juntas, cadeia-soco, passos, pernas-tremor, corpos-quedas, luta-agarrada, defeitos (11 e 18).
As demais provas da verificação ainda não rodaram neste ramo.

`posturas_probe` (nova, fora da verificação por enquanto) roda as 28 posturas em sequência. Na última rodada, M77 em todas
e M120 em montada e costas, sobram duas falhas, as duas na troca de costas 1 para costas 2: coxa entra 13,8 cm no peito no
M120 (limite 13,5) e ombro de quem controla torce 1,22 rad no M77 (limite 0,95). Vêm de desligar `_shoulders` quando
`_solid.grab >= 0`, que foi o que consertou quase toda a `costas-3d`: falta um meio-termo. **Os limites desta prova são
frouxos (9 cm parado, salto de 37 cm por quadro), para travar regressão, não prova de que está bom**: falta baixar e
rodar as outras duplas.

## Pés de curupira (pedido de 31/12/2026)

Medido por `tools/defeitos_probe.gd` (tabela "PÉS"): quanto a ponta do pé vira da frente da canela que está na malha.
Antes, no chão, 23% dos quadros passavam de 45° e o pior chegava a 132°. Agora nenhum quadro passa de 45° em três lutas
medidas, em nenhuma situação (pior: 41°). O teto `curupira` entrou na prova.

- `Steady3D`: `ANKLE_TWIST`, `LEG_TWIST`, `SHIN_TWIST` e `SHIN_BENT` dizem quanto tornozelo, canela e quadril giram somados.
  `_foot_way` limita a ponta, `_fronts` vira a coxa e a canela junto com o pé, `_laid` tomba o pé da perna deitada e, de
  joelhos, o calcanhar sobe (`HEEL_UP`) em vez de o pé virar. A ponta na lona não sai do lugar: gira o calcanhar.
- `Human3D.pose_foot` tira o peito do pé da canela da malha. `Apart3D._apply` repete o limite depois de separar os corpos.
- `Mat3D._limbs_round`: na troca de postura, a mão e o pé que passam para o outro lado do tronco do rival dão a volta por
  fora. Antes cortavam em linha reta por dentro do peito (12,5 cm no pior caso; agora 9,8).

## Falta, em ordem

1. As três provas acima, sem afrouxar limite.
2. Chão: passagem com apoio de verdade entre as posturas, raspagem, levantar técnico e explosivo, e decidir se o motor
   passa a conhecer norte-sul, joelho na barriga e borboleta (`FightStage2D.st.g` só tem `guarda, meia, lateral, montada,
   costas`). Ombro ainda torce até 1,6 rad por instantes na troca. Pior salto: cotovelo do M120 em costas 2 para 3, 35 cm.
3. Clinch: a saída (`solta`), a reprise e um olhar de perto na cotovelada e no uppercut. `cabeca_braco` ainda tem braços
   muito esticados. A mão fica a 2,7 cm da pele; na 4.43.0 era 1,8.
4. Queda: na última medida o pé deslizava em 3 a 17% dos quadros. Nos golpes, de 6 a 14% (era 28 a 44% na 4.43.0).
5. Golpes, reações por região e diferença visível de estilo: não começado.
6. Espaço, grade e passos (item 8 e 9 do pedido): não começado.
7. Olhar, rosto, respiração; nome e bandeira da pré-luta (`walkout.gd`, `walk_set_3d.gd`, `walkout_flag_3d.gd`,
   `human_cloth.gdshader`, `human_dress.gd`): ainda não lidos.
8. `biomecanica_probe.gd`: `TETO` está vazio e a prova sempre sai com 0. Pôr limites, cobrir as 14 situações do pedido e
   entrar com `posturas_probe` no `verificar-noite-de-luta.yml`. Visualizador interno de esqueleto, juntas, colisão e
   contato: não começado.
9. Desempenho: o custo de `_shoulders`, `Solid.fit` e do clinch novo não foi medido em celular nem em PC.
10. Entrega: `check_scripts`, lista da verificação inteira, `.gd.uid`, `python3 tools/gen_screen_warmup.py` se houver
    `class_name` novo, versão em `project.godot` e `export_presets.cfg` (código acima de 306), rodada 273 no `HANDOFF.md`,
    `PASSAGEM.md`, `LUTA_3D.md`, PR, filmes de antes e depois. O APK que atualiza o jogo do dono precisa da chave dele, que
    fica só no PC: o gerado pelo GitHub usa outra, e desinstalar apaga a carreira.

## Como medir

```bash
bash tools/provas_movimento.sh /tmp/provas ['regex']        # provas de movimento da verificação, quatro por vez
godot --headless --path . --script res://tools/posturas_probe.gd -- --pos=guarda,meia --dupla=0 [--ordem=0,6,7] [--bracos]
godot --headless --path . --script res://tools/corpos_probe.gd -- --dupla=0 --so=chao --golpe=chave_joelho:t:guarda
bash tools/biomecanica_pares.sh /tmp/bio 40                 # quatro lutas, medidas por situação
bash tools/filme_luta.sh /tmp/f1 19 20.7 perto wrestling,karate 18 6   # quadros de uma luta
xvfb-run -a godot --fixed-fps 60 --path . --script res://tools/clinch_sheet.gd -- --pegada=nuca --lance=joelhada --t=0.3,0.5 --out=/tmp/k.png
xvfb-run -a godot --fixed-fps 60 --path . --script res://tools/mat_sheet.gd -- --pos=guarda --postura=6,7 --cameras=2,3,4 --out=/tmp/g.png
```

Duplas: 0 é M77, 1 é M57, 2 é F57, 3 é M120. A primeira foto de cada folha pode sair preta. `posturas_probe --bracos`
mostra, braço por braço, junta, esticada, palma até a pele e o que cada volta do cotovelo custaria.

## Armadilhas

- Ordem do quadro: chão → clinch → pose → `Steady` → `Apart` → fita. O que muda a pose precisa ir na fita.
- Estado novo com `Array` tipado: ternário entre listas literais devolve `Array` sem tipo e dá erro só em execução.
- `Mat3D.over` desloca a pose para o centro do chão; em pé o clinch usa a versão dele, sem deslocar.
- O tornozelo com a sola na lona fica a 0,07 U; a ponta, a 0. Acima de `GROUNDED` (0,075) o pé não prende.
- As posturas do chão são chamadas por número em alguns lugares (`_change`, `ride` em `_solve`, provas): acrescentar
  sempre no fim da lista.
- Nas costas (`ride` e `mata_leao`) os braços têm encaixe próprio; girar o cotovelo ali solta a pegada.
