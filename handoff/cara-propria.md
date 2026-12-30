# Corpo, rosto e melhorias do estudo: como continuar

Atualizado em 30/12/2026, 13:35 (Brasília). Escrito para quem não viu esta conversa.

Esta frente cuida de duas coisas no CagePulse: a **aparência dos lutadores na luta 3D** (pele, rosto, cabelo, barba, sangue, roupa) e as **propostas do estudo do jogo** (coletiva, dinheiro, primeira hora, identidade própria). Movimento e impacto ficam com a frente de golpes; arena e transmissão, com o PR 346; desempenho, com o PR 347.

## 1. Onde está o código

| Parte | Onde | Situação |
|---|---|---|
| Versão 4.23.0 | [PR 349](https://github.com/fragamurilo-netizen/games-and-games/pull/349), branch `claude/project-thread-raxd2y`, commit `d7cd0c84` | Testes aprovados. A junção na main foi autorizada e está em andamento: veja `HANDOFF.md` |
| Versão seguinte | Pacote git `handoff/cara-propria/proxima-versao.bundle`, sete commits em cima de `d7cd0c84` | **Não está no GitHub.** Vira PR novo depois que o 349 entrar |

Para abrir a versão seguinte, dentro de um clone do repositório:

```sh
git fetch origin claude/project-thread-raxd2y
git fetch /caminho/para/proxima-versao.bundle proxima-local:proxima-local
git checkout proxima-local
```

Se a 4.23.0 já estiver na main: `git checkout -b corpo-e-estudo origin/main` e `git cherry-pick d7cd0c84..proxima-local`. O ponto com mais chance de conflito é `human_3d.gd`, em `_layer`, `_lighter` e nas constantes `CARE_*`, que o PR 347 também muda.

O jogo fica em `noite-de-luta/` e abre no Godot 4.7.2. Leia antes `noite-de-luta/AGENTS.md` e `noite-de-luta/CLAUDE.md`. Texto do jogo, commit e PR são em português do Brasil.

## 2. O que a versão seguinte já tem

1. `3405c2fd` **Coletiva**: a pergunta do repórter nasce da frase que o adversário disse, nos modos empresário, atleta e presidente e no boxe. Textos em `data/world/coletiva.json`, gerados por `tools/coletiva/monta_coletiva.py`. Lógica em `scripts/systems/press.gd` e `boxing_press.gd`.
2. `b8918cef` **Boxe com o mesmo retrato** das outras telas. A receita única do retrato é `Portraits.spec_of(w, f)`: nenhuma tela monta a sua.
3. `6e789fa1` **Prova da mesma pessoa**: abre 51 telas e reprova se alguém aparecer com outro rosto.
4. `035cf3b3` **Corpo de perto**: crânio, ombro e dedos redondos, raiz do cabelo raspado, cor da pele por região, sardas, pelo de braço e perna, barba ruiva.
5. `26bb7d39` **Barba escura lateral** fio por fio, bochecha e testa sem a sombra da foto.
6. `645d429c` **Ferramentas** desta frente dentro do repositório, sem caminho fixo.

7. `ce55ed47` **Dinheiro preso à luta**, detalhado no passo C.

### Provas
- Coletiva, boxe e mesmo rosto: aprovadas nos commits 1 a 3.
- Corpo: 18 provas aprovadas no commit 4. No commit 5 repeti as sete de rosto e pele (`check_scripts`, `face_identity_3d`, `portrait_detail`, `skin_light`, `photo_calibration`, `groom_3d`, `rosto_medidas`), todas aprovadas.
- Imagem: conferido de perto em qualidade ultra, em sete pares de atletas, com mulheres.

### Ainda não conferido
- Qualidades mais baixas (desempenho e equilibrada) e boxe com a pele nova.
- Custo por quadro da pele nova. O combinado com a frente de desempenho é medir antes de juntar.
- `press_probe` e as telas de boxe que a coletiva mudou: `boxing_corner`, `camp_shots`, `voice`, `momentos_boxe`, `corner_board`.
- Coletiva do boxe em tablet.
- Nada foi visto em celular de verdade.
- `range_hand_probe` tem duas falhas antigas, da frente de movimento.

## 3. Próximos passos, em ordem

**A. Fechar a pele nova.** Conferir o que está em "Ainda não conferido". Depois, no workflow `verificar-noite-de-luta.yml`, incluir `coletiva_probe` e `mesmo_rosto_runner` (a conversa da 4.22 já sabe).

**B. Resto do plano gráfico do Eduardo, na minha parte:** suor que aumenta com o cansaço, rosto cansado e respirando pela boca, rugas de esforço, tecido molhado, desgaste de calção e luva. Tudo precisa responder ao estado real da luta, sem mancha sorteada. Olhar de perto em `human_skin.gdshader`, `human_dress.gd`, `body_wear.gd` e `skin_flow.gdshaderinc`.

**C. Dinheiro da luta (estudo).** Escrito no commit `ce55ed47`, falta calibrar atleta e presidente. Meta do estudo: luta e patrocínio com 40% da receita no terceiro ano para quem joga, e o jogador parado quebrando em até dois anos.

| Modo | Regra nova | Arquivo |
|---|---|---|
| Empresário | Dívida herdada em oito parcelas, com multa, perda de equipamento e sócio no terceiro atraso; aluguel que sobe 7% por ano; ingressos e marca no calção por luta (fixa ou só com vitória); alunos seguem os resultados | `scripts/systems/house_money.gd`, tela em `scripts/ui/house_kit.gd` (Negócios) |
| Atleta | Mensalidade da equipe, dívida com a academia, parte dos ingressos; atraso vira aula obrigatória e, no fim, perda da vaga | `scripts/systems/athlete_money.gd` |
| Presidente | Contrato de TV assinado daqui em diante tem meta de audiência: noite abaixo de 50 de hype paga 25% menos | `scripts/systems/tv_deal.gd` |
| Boxe | Sem mudança: a bolsa já é a única renda e o contrato já tem opção de risco | `scripts/systems/boxing_world.gd` |

Carreira salva antiga não ganha dívida nem contrato novo. Quem mexer em receita ou custo da academia precisa mudar `cash_plan.gd` junto.

Medido em carreira de empresário com US$ 250 mil iniciais, caixa no fim de cada ano:

| Carreira | Antes: 2027 / 2028 / 2029 | Agora: 2027 / 2028 | Luta e patrocínio agora |
|---|---|---|---|
| Ativo, semente 2027 | 142 / 129 / 147 mil | 115 / 67 mil | 38% e 39% |
| Parado, semente 2027 | 294 / 314 / 335 mil | 185 / 39 mil | não importa |
| Ativo, semente 7 | 109 / 182 / 274 mil | 195 / 183 mil | 38% e 42% |
| Parado, semente 7 | 309 / 324 / 376 mil | em medição | |

Na primeira calibragem, o parado quebrou na última parcela, em janeiro de 2029. Medir de novo, cerca de quatro minutos por carreira:

```sh
godot --headless --path . --script res://tools/economy_probe.gd -- --years=3 --seed=7 --funds=1 [--lazy] [--role=presidente]
godot --headless --path . --script res://tools/athlete_economy_probe.gd -- --years=2 --level=52 [--lazy]
```

Prova das regras: `tools/house_money_probe.gd` (aprovada). Falta rodar as outras provas de carreira do workflow com a mudança, e incluir esta nele.

**D. Resto do estudo:** dilemas com custo; o passado voltando (ex-atleta magoado, promessa quebrada); primeira hora com roteiro em cada modo; visual do UFC só no Mundo real; no Combate, primeira pessoa masculina em entrevista de mulher; `docs/vozes-do-combate.md` com os 90 textos para o Eduardo revisar. O estudo inteiro: https://claude.ai/artifact/UCABSaPp6q7xi4Pc8AZGsk

## 4. Mapa do código do lutador (`noite-de-luta/scripts/ui/fight2d/`)

| Arquivo | Faz |
|---|---|
| `human_3d.gd` | Monta o corpo e o esqueleto, escolhe a malha pela qualidade |
| `human_refine.gd` | Arredonda cabeça, ombro e dedos nas qualidades alta e ultra |
| `human_portrait.gd` | Lê o retrato e devolve pele, barba, cabelo e forma do rosto. Mudou aqui, suba `VERSION`, senão o jogo usa o que já guardou |
| `human_dress.gd` | Passa os parâmetros para os materiais |
| `human_skin.gdshader` | Pele, barba, raiz do cabelo, suor, sangue e roxo |
| `human_head.gdshaderinc` | Linha do cabelo e da barba |
| `body_wear.gd`, `blood_maps.gd`, `skin_flow.gdshaderinc` | Sangue e dano durante a luta |

`docs/CORPO_ESTUDIO.md` explica a origem de cada material. Tudo é próprio ou CC0; o UFC Undisputed 3 serve só de referência visual.

## 5. Ferramentas

Estão no commit `645d429c`, com o uso escrito no começo de cada arquivo. Precisam de Linux, Godot 4.7.2 no PATH e `xvfb`. Rode de dentro de `noite-de-luta/`.

| Para | Rode |
|---|---|
| Fotos de perto da luta em segundos | `tools/bancada.sh sobe 560 --sementes=5:3`, depois `tools/bancada.sh manda shader "cap /tmp/a.jpg 5 cara_b,mao_b"` |
| Várias provas ao mesmo tempo | `tools/provas_lote.sh check_scripts skin_light groom_3d` |
| Ver o que foi lido do retrato | `tools/rosto_mapas.gd` |
| Prova da mesma pessoa | `tools/design_shots.gd` com `--runner=mesmo_rosto_runner` |
| Refazer corpo, relevo, calção, fios ou sangue | `tools/corpo3d/LEIAME.md` |

A pasta `handoff/cara-propria/ferramentas/` tem as versões antigas, que apontavam para `/tmp/cp`. Use as do repositório.

## 6. Armadilhas

- Campo novo em carreira salva precisa de valor padrão. As carreiras antigas em `tests/saves/` têm de continuar abrindo.
- Sorteio de sistema novo não usa `w.rng`: isso mudaria o mundo inteiro da mesma semente.
- Tela ou classe nova: importe o projeto, rode `python3 tools/gen_screen_warmup.py` e inclua o `.gd.uid` no commit.
- Mudou o desenho do retrato nas telas: suba `Portraits.VERSION` e avise a frente da 4.22.
- Os retratos não são lidos em `--headless`; as fotos precisam de `xvfb`.
- Na 3D, o primeiro corpo pode aparecer sem o rosto da foto por alguns quadros, porque a leitura é feita em segundo plano.
- Chave de assinatura, senha, APK e fotos reais de atletas nunca vão para o GitHub, que é público.
