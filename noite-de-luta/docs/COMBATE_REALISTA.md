# Reforma do combate (sobre a 4.43.0) — nota de passagem

Atualizada em 31/12/2026, 16h (Brasília). **Quem vai continuar esta frente começa por aqui.** O pedido do dono, na
íntegra, está em [COMBATE_REALISTA_PEDIDO.md](COMBATE_REALISTA_PEDIDO.md).

| Item | Valor |
|---|---|
| Repositório | `fragamurilo-netizen/games-and-games`, pasta `noite-de-luta/`, Godot 4.7.2 |
| Ramo | `claude/project-thread-h5e50s`, continuação de `claude/project-thread-54vgoq`, saído da `main` em `00c325a` (4.43.0, código 306) |
| Versão no projeto | ainda 4.43.0 (306). Na entrega vira 4.45.0 (308): a 4.44.0 (307) é a da biografia, PR 378 |
| PR | ainda não aberto. Abrir para a `main` quando as provas passarem |
| Entregue ao dono | nada ainda: nem filme, nem build |
| Situação | **em obra, não juntar** até a lista de "Falta, em ordem" acabar |
| Quem mexe agora | a conversa "Reformar o combate do Cage Pulse" |

## Começar em cinco minutos

```bash
git fetch origin claude/project-thread-h5e50s && git switch claude/project-thread-h5e50s
git worktree add /tmp/base 00c325a          # a 4.43.0 ao lado, para comparar
cd noite-de-luta && godot --headless --path . --import   # e o mesmo em /tmp/base/noite-de-luta
```

1. Ler `AGENTS.md`, `noite-de-luta/AGENTS.md` e esta nota.
2. Seguir "Falta, em ordem". Trabalhar neste ramo ou num novo saído dele; não refazer da `main`.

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

## Impacto e contato dos golpes (pedido de 31/12/2026)

- O golpe atravessa o alvo em vez de encostar e voltar: `through` em `combat_motion.gd`, e `pushing` em `fight_view_3d.gd`
  mantém punho, cotovelo e ombro atrás da luva enquanto o corpo de quem recebe cede. O braço não estica: ele é resolvido
  de novo depois que o peso sai (`strike_contact_3d.gd::punch`), e a variação de comprimento fica em 0,3%.
- `solid_bodies_3d.gd` (`knee`, `knee_in`, `DENT`) dá volume ao joelho que entra; no clinch o quadril acompanha (`HIPS_IN`).
- `tools/impacto_luta_probe.gd` mede e `tools/impacto_sheet.gd` fotografa golpe por golpe, com e sem defesa.

## Guarda e defesa (pedido de 31/12/2026)

- **Chute na perna e na panturrilha**: quem lê o chute levanta o joelho até a cintura, com a canela em pé e a ponta para
  cima (`cue.check_side`, `cue.check_lift`). Quem apanha na perna aprende (`_seen_kick`) e trava mais.
- **A defesa machuca quem chuta** (`FightEngine._stop_shin`): perna, dor, base e abertura para o contra-ataque. O campo
  `chk` (0 a 1) vai no lance; no palco o som é mais seco, quem chutou sente e recolhe a perna. Medido em 120 lutas do M70:
  1,5 trava por luta e 0,6 forte.
- **Corpo**: o cotovelo do lado do golpe cola na costela e o tronco fecha por cima (`cover_arm`, `ribs`). Pode ser o braço
  de trás. A canela que bate no cotovelo também sente.
- **Queda**: cinco defesas com pose e custo próprios (`_stuff`, `how` no lance): `sprawl`, `whizzer` (gancho no braço),
  `esgrima`, `quadril` e `grade`. As poses estão em `stuff_positions.gd` e passam pelo mesmo encaixe do clinch.
- Equilíbrio em 2 × 720 lutas, contra a 4.43.0: nocaute 12,7% (11,3%), técnico 15,7% (16,2%), finalização 14,8% (15,3%),
  decisão 55,9% (56,7%), quedas por luta 2,17 (2,36).

## Melhores momentos de transmissão (pedido de 31/12/2026)

- `replay_plan.gd` decide o corte: o mesmo lance passa aberto quase na velocidade da luta e volta de perto, em câmera
  lenta funda no contato. O lance da luta ganha ainda a volta em torno da imagem parada (`giro`) e o nocaute, a queda de
  perto e de cima. Entre ângulos do mesmo lance o corte é seco; entre lances passa a vinheta da organização.
- `replay_camera.gd` filma: `impacto` corre colada no contato, do lado do membro que bate; `rasteira` fica rente à lona no
  chute na perna e na queda; `giro` dá a volta. As outras (`aberta`, `rosto`, `oposta`, `topo`, `solo`) já existiam.
- `replay_graphics.gd` escreve: etiqueta com o que está no ar e placa com o canto, o nome, o golpe e o tempo do round.
  As tarjas pretas e o filtro sépia saíram.
- Em volta do contato a fita guarda todos os quadros da tela (`_near_contact`), para a câmera lenta não andar aos trancos.
- O som do golpe toca de novo na reprise, mais grave quanto mais lenta a imagem, inclusive no nocaute.
- Trava forte de chute e queda bem defendida também entram na seleção (`round_broadcast.gd::worth`).
- Ver: `xvfb-run -a godot --fixed-fps 30 --path . --script res://tools/design_shots.gd -- --runner=replay_fim_runner
  --vista=octagon3d --passo=24 --golpes=chute_alto,direto --out=/tmp/r` (`--final=FIN` termina em finalização).

## Falta, em ordem

1. `corpos`, M77 `kimura:t:lateral`: 10,3 cm no peito (limite 10). `estilo-proprio-luta`: muay thai fica no limite do acaso, também na 4.43.0.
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
