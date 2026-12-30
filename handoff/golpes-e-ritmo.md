# Golpes e ritmo: nenhum corpo atravessa o outro

Atualizado em 30/12/2026, 16h30 UTC (13h30 de Brasília). Escrito para quem não viu a conversa.

## O que é
O jogo é o CagePulse MMA, em `noite-de-luta/` (Godot 4.7.2, GDScript). Leia antes `AGENTS.md`, `noite-de-luta/CLAUDE.md` e `noite-de-luta/AGENTS.md`.

O Eduardo pediu: "pé sem atravessar o peito, os lutadores nao podem se atravessar". Esta frente cuida da luta em pé, do clinch e das quedas até as costas encostarem na lona. O chão é da conversa "Refazer controles e finalizações da luta" (branch `claude/project-thread-53v9o9`), dona de `mat_3d.gd`, `mat_fins.gd` e `mat_positions.gd`.

## Onde está
- Repositório `fragamurilo-netizen/games-and-games`, branch `claude/project-thread-frshpk`, commit `55dd79c`. Tudo está enviado.
- Parte do commit `d7cd0c8`, a cabeça do PR 349 (versão 4.23.0) quando comecei. O PR 349 está pronto e não leva este trabalho, que vai para a versão seguinte. Ainda não há PR desta branch.

Para começar:

    git fetch origin claude/project-thread-frshpk
    git checkout claude/project-thread-frshpk
    cd noite-de-luta && godot --headless --path . --import

## Como funciona
1. `fight_view_3d.gd` monta a pose dos dois atletas e chama `_part_bodies()`, no fim de `_stage_cast`.
2. `_part_bodies` chama `apart_3d.gd` (`solve`). Ele tira da malha de cada atleta o volume do corpo: elipsoides para tronco e cabeça, raios para braços e pernas. Onde dois volumes se cruzam, afasta: primeiro os troncos (só no clinch e na queda), depois os membros, que dobram sem mudar de comprimento. No fim refaz a pose.
3. No clinch e na queda a conta parte do quadro anterior (`_resume`, `_pull`) e tem velocidade máxima (`EASE`). Em pé ela é exata a cada quadro.
4. A mão que soca não é desviada, porque `strike_contact_3d.gd` já a coloca na pele do alvo. Quem cede é o braço do outro.
5. No fim da queda a correção some aos poucos e a pose do chão assume.
6. `shin_contact.gd`: o chute circular chega pelo lado do corpo e o pé passa por trás.

Só muda a pose mostrada. Motor da luta, resultado e carreira não foram tocados. `view.apart = false` desliga a correção, para comparar.

## Como medir
Medidor em centímetros, na pele (os dois comandos rodam dentro de `noite-de-luta`):

    godot --headless --path . --script res://tools/corpos_probe.gd -- --so=golpes

- `--so=` aceita `golpes`, `clinch` ou `quedas`; `--dupla=0` mede só a M77; `--golpe=chute_corpo:body` mede um lance; `--ver` detalha; `--sem` desliga a correção.
- Folga aceita: 3 cm em pé, 5 cm no clinch e nas quedas. Não aumentei esses limites.
- A coluna da direita é o tranco: a maior mudança de passada de uma junta em um quadro, em cm.

Prancha de imagens, sem a correção em cima e com ela embaixo:

    xvfb-run -a -s "-screen 0 1400x1000x24" godot --audio-driver Dummy --path . --resolution 480x480 --script res://tools/corpos_sheet.gd -- --out=/tmp/x.png --lance=golpe:chute_corpo:body --quadros=20,22,24,28 --giro=18,150

O primeiro quadro da prancha às vezes sai preto. É defeito da ferramenta, não do jogo. `--lance` também aceita `clinch:cintura` e `queda:duas_pernas`.

As 36 provas de contato que uso estão em `golpes-e-ritmo/provas-de-contato.txt`, ao lado desta nota (nome, script e opções).

## Resultado medido (pior caso nas quatro duplas: M77, M57, F57, M120)
| | antes | agora |
|---|---|---|
| Chutes, socos e joelhadas | 12,6 cm | 4,8 cm |
| Clinch | 13,5 cm | 6,5 cm |
| Quedas | 14,1 cm | 8,3 cm |

- Acima da folga ficaram 16 de 68 golpes, 5 de 12 clinches e 22 de 24 quedas. Os golpes foram medidos antes do último commit, que só muda clinch e queda.
- No teste de troca, a perna que chuta fica a no máximo 2 cm da pele do alvo.
- Vi na imagem os chutes no corpo, frontal, baixo e alto. Clinch e quedas ainda não vi na imagem.

## Provas
- Na última rodada, 35 das 36 passaram. A que falhou, `exchange_motion_probe`, passa depois que troquei a régua: `3D_perna` media da canela até uma esfera no lugar do tronco e aceitava a perna por dentro do corpo; agora mede na pele, com o mesmo limite de 0,085. A conta antiga segue impressa, sem limite.
- Essa rodada foi antes do último commit (`55dd79c`). Repita ao menos as de clinch, queda e reprise.
- A lista completa de provas do jogo não foi rodada com esta mudança.

## Falta
1. Quedas: quase sempre é a perna de quem cai contra a coxa ou o peito de quem derruba, entre 35% e 65% da queda.
2. Saltos de junta. Novo, do último commit: um braço na `duas_pernas` da F57 (60,7 cm no quadro 78). Antigos: cotovelo na `cotovelada` (64,7 cm) e na entrada do clinch (uns 35 cm).
3. Chute no corpo e chute baixo da F57 (4,8 e 4,3 cm), acima da folga de 3.
4. Conferir clinch e quedas na imagem e a reprise.
5. Medir o custo por quadro. Não foi medido; a bancada está em `docs/BANCADA.md`, da conversa de desempenho.
6. Rodar a lista completa, gravar o antes e depois, abrir o PR para a versão seguinte e avisar as conversas das finalizações e do visual (`claude/project-thread-raxd2y`).
7. Depois disso: o resto da animação do plano gráfico (quedas, clinch, transições, cansaço, comemorações e entradas).

## Cuidados
- Não mexa no PR 349 nem envie para a branch de outra conversa. Não aumente limite de prova sem dizer.
- Chave de assinatura, senha e APK nunca vão para o git. O número da versão não é desta frente.
- Nada disto foi testado em celular.
