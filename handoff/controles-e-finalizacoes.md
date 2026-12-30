# Handoff: controles, finalizações e reprise da luta

Atualizado em 30/12/2026, 13:15 (São Paulo). Escrito para quem não acompanhou a conversa.

## O que o Eduardo pediu
1. Luta mais parecida com o UFC Undisputed 3: controles 1:1, finalização igual na mecânica e na sensação (arte, nomes e telas próprias), DualSense e outros controles no PC e no celular, replay e melhores momentos gostosos de ver. **Entregue no PR #348.**
2. Pernas do mata-leão ao contrário ("curupira") e pernas que se cruzavam. **Entregue no PR #348.**
3. Em aberto, das 12:01: "pé sem atravessar o peito, os lutadores não podem se atravessar", com um print da chave de joelho. Vale para o corpo inteiro.

Esta frente cuida do chão inteiro, das finalizações e das reprises. Em pé, chutes, clinch e quedas são da frente de golpes (`golpes-e-ritmo.md`).

## Onde está o código
- Repositório `fragamurilo-netizen/games-and-games`, pasta `noite-de-luta`, Godot 4.7.2.
- Branch `claude/project-thread-53v9o9`, PR #348, base `claude/project-thread-raxd2y`. Última ponta no GitHub: `d60ddda`.
- O pedido 3 ainda não foi enviado: não passou por todas as provas e o PR 351 depende do 348. Está em `controles-e-finalizacoes.patch`, ao lado desta nota, com todos os commits depois de `d60ddda`.

Para continuar em outra máquina:
```
git fetch origin claude/project-thread-53v9o9
git checkout -B claude/project-thread-53v9o9 d60ddda
git am controles-e-finalizacoes.patch
cd noite-de-luta && godot --headless --path . --import
```
Se a branch no GitHub já estiver além de `d60ddda` com "Corpo inteiro no chão", o patch já foi enviado e não precisa ser aplicado.

## O que o patch faz
- `scripts/ui/fight2d/solid_bodies_3d.gd` (novo): cada corpo vira 20 cápsulas (`CAPS`, raios em `GIRTH`, em U; 1 U é cerca de 21,5 cm). `part()` afasta os dois corpos a cada quadro, mantém o comprimento dos ossos e guarda o desvio de um quadro para o outro (`_shift` no tronco, `_turn` em cada osso).
- `_orbit()`, no mesmo arquivo: quando a ficha troca quem está por cima, o tronco roda em volta do outro. **É a parte que ainda não ficou boa.**
- `touch`, no mesmo arquivo, e `_lay()` em `fight_view_3d.gd`: a mão que encosta no outro vira a palma e deita na pele. Vai junto na fita da reprise (dois pontos a mais no fim).
- `mat_3d.gd`, em `_solve`: o freio de movimento (`_calm`) vem antes da separação. Se vier depois, a perna corta caminho por dentro do outro.
- `mat_fins.gd`: ficha `guilhotina_t` refeita.
- `tools/bodies_dump.gd` (novo): grava a malha para as medidas abaixo.

## Como está medido (M77 contra M77, na malha de verdade)
- Posições paradas: média perto de 3 cm, que é aperto de pele. Sobram `guarda3` (mão no peito, 7) e `montada3` (coxa na barriga, 8).
- Finalizações: média de 2 a 4 cm. Sobram `darce` (10) e picos rápidos na entrada de `kimura` e `botinha`.
- Golpes no chão: média de 1 a 5 cm, picos de até 8, fora a joelhada nas costas (10).
- Trocas de posição: ainda há tronco passando por dentro de tronco por 0,2 s em `passa_costas_*`, `passa_lateral_costas`, `passa_montada_costas` e `raspa_lateral`. As outras trocas têm mão, braço e coxa entrando até 9 cm.
- Imagens da chave de joelho conferidas antes da mão nova: o pé do print ficou por fora.

## Próximos passos, em ordem
1. Trocas de posição: acertar `_orbit()`. As fichas levam um corpo pelo mesmo lugar do outro; a separação precisa desviar mais cedo ou a troca precisa de um caminho em volta.
2. Rodar `sonda.sh`. Na última rodada só a omoplata por baixo falhou (joelho de B em −0,47, limite −0,2), antes da mão nova.
3. Medir com M57, M120, F57 e pares de tamanhos diferentes (`M57xM77`).
4. Conferir em imagem a chave de joelho e mais quatro ou cinco golpes, com atenção às mãos.
5. Pôr uma trava no CI (`ground_legs_probe.gd` ou prova nova, com `.uid` e linha no workflow) e atualizar `docs/LUTA_JOGO.md`.
6. Juntar a ponta nova de `claude/project-thread-raxd2y`, rodar as provas e enviar no #348. Provas: `check_scripts`, `tranco`, `strike_contact_3d`, `back_control_3d_probe`, `pelvis`, `quadril`, `kinetic_chain`, `direct_stage`, `replay_fim_runner`, `play_pad_runner`, `direct_fight_runner`, `ground_legs_probe`, `world_fingerprint`, `broadcast_contact`. A lista oficial está em `.github/workflows/verificar-noite-de-luta.yml`.
7. Avisar a frente de golpes: `solid_bodies_3d.gd` também serve para clinch e quedas.

## Regras que valem aqui
Ler `CLAUDE.md`, `AGENTS.md` e `noite-de-luta/AGENTS.md`. Textos em pt-BR por `I18n.t`, tipos estáticos, tabs. Não mudar a versão. A luta da CPU não pode mudar: a impressão digital do mundo é `d0a1932f5c235d91`, com 619 lutas. Nada foi testado em celular nem com controle físico, e a entrega precisa dizer isso.

## Ferramentas (`ferramentas-corpos/`)
Precisa de Linux, Godot 4.7.2 no PATH como `godot`, 4 núcleos e Python 3. Para as fotos, também `xvfb-run`. O resultado sai em `/tmp`.
```
python3 -m venv /tmp/venv && /tmp/venv/bin/pip install numpy scipy trimesh embreex pillow
export JOGO=/caminho/games-and-games/noite-de-luta
export PY=/tmp/venv/bin/python
cd ferramentas-corpos
```
| Para | Comando |
|---|---|
| Medir quanto um corpo entra no outro (cm) | `bash dump.sh /tmp/d1 fin M77` (tipos `fin`, `pos`, `golpe`, `troca`; um filtro: `--so=chave_joelho_t`; sem a separação: `--solto=1`) |
| Ver as cápsulas quadro a quadro numa troca | `bash fino.sh saida raspa_lateral troca` |
| Saber onde a malha entra | `$PY loc.py /tmp/d1/pos_montada3_M77.json 1.5` |
| Medir tremor | `bash v.sh /tmp/v1 darce_t+omoplata_b` |
| Achar corpos que trocaram de lado | `$PY ordem.py /tmp/separado /tmp/solto` |
| Provar pernas e joelhos | `bash sonda.sh /tmp/s.txt` e depois `$PY res.py /tmp/s.txt` |
| Fotografar | `bash foto.sh 1 "chave_joelho:t:guarda" 1.7`, que grava `/tmp/ml1.png` |

Cada medida leva de 40 a 115 segundos. `dump.sh` e `v.sh` apagam o que houver na pasta de saída: use uma pasta só para isso. No resultado, `T` é quem está por cima e `B` quem está por baixo.
