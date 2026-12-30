# Passagem do CagePulse MMA para quem continuar

Atualizada em 29/12/2026, 23h30 (Brasília), com as quatro frentes fechadas. Este é o único arquivo de passagem da 4.22. Leia primeiro. As regras do jogo estão em [../AGENTS.md](../AGENTS.md) e o histórico por versão no [HANDOFF.md](HANDOFF.md).

## Resumo

- A última versão entregue ao dono é a **4.21.2, código 283**, no PR [#336](https://github.com/fragamurilo-netizen/games-and-games/pull/336) (branch `claude/project-thread-luhy0v`, commit `9a74c49a`).
- A 4.22 foi feita em quatro frentes, cada uma na sua branch, todas a partir desse commit.
- Três delas já estão juntas no PR [#341](https://github.com/fragamurilo-netizen/games-and-games/pull/341) (branch `claude/project-thread-ujz6ex`). Li até o commit `5e5dcf9c`, das 23h18 de 29/12, e ele segue recebendo envios. **Continue desse PR.**
- Faltam: terminar os rostos, conferir em imagem, subir a versão e assinar o APK.

## Pedidos do dono

O texto completo, com o prompt dos retratos, está em [PEDIDO_4_22.md](PEDIDO_4_22.md).

| Pedido, nas palavras dele | Frente | Estado |
|---|---|---|
| "aparecer os prós e contras de TODO atleta, não somente os que vou assinar", depois "prós e contras não e sim pontos fortes e fracos e tal e deixa bem amplo e completo isso e contextual" | 1 | Pronto |
| "mais frivolities, curiosidades, recordes, informações" | 1 | Pronto |
| "corrigir bug que retratos ficam com silhueta mesmo com foto baixada no meu save" | 1 | Corrigido em teste. Falta o dono confirmar no save dele |
| "melhor subida, descida, sensações, ertc... realsita de acordo com o mundo real" | 2 | Pronto |
| "atletas podem fazer pedidos, queixas, reclamações" | 2 | Pronto. Falta ver na tela os pedidos do presidente |
| "noticias mais refinadas, mais capricho, mais detalhes" | 2 | Pronto |
| "Quero alcançar um novo padrão de simulação, animação, movimento, qualidade nas lutas", com o vídeo ZEx7yhoy3jQ | 3 | Pronto, com limites escritos no documento da frente |
| O prompt "PROJETO FACEGEN AAA" | 4 | **Pela metade.** É o maior trabalho que sobra |

## As quatro frentes

| Frente | Branch e commit | PR | Documento | No PR 341 |
|---|---|---|---|---|
| 1. Pontos fortes e fracos, curiosidades, silhueta | `claude/project-thread-uu7gw5`, código em `2ad57f47` | não tem | [LEITURA_ATLETA_4_22.md](LEITURA_ATLETA_4_22.md) | Sim |
| 2. Carreiras, pedidos e notícias | `claude/project-thread-hlvr69`, `9f4baef9` | [#339](https://github.com/fragamurilo-netizen/games-and-games/pull/339) | `HANDOFF_CARREIRAS_NOTICIAS.md` e `FASES_CARREIRA.md` | Sim |
| 3. Lutas | `claude/project-thread-vz0whn`, `ff0deacc` | [#340](https://github.com/fragamurilo-netizen/games-and-games/pull/340) | `PASSAGEM_LUTAS_4_22.md` e `LUTAS_4_22_0.md` | Sim |
| 4. Rostos | `claude/project-thread-cn8lce`, `67fdbbb1` | não tem | `ROSTOS_FACEGEN_4_22.md` e `tools/facegen/LEIAME.md` | **Não. Não junte como está** |

Os documentos das frentes 2, 3 e 4 estão na branch de cada uma. Os commits das frentes 1, 2 e 3 que ainda não estão no PR 341 trazem documentos, duas ferramentas de medir e arquivos `.uid`. Nenhum muda o código do jogo.

## O que o PR 341 já tem além da junção

Lido nos commits dele, para as duas pontas não refazerem o mesmo trabalho:

- **Placar de golpes** (`0b0401aa`): acaba com placares como 128 a 2, que a frente 2 tinha anotado. `tests/mundo_26sem.txt` foi regravado por causa disso.
- **Rostos por banco de pessoas** (`fa52647e` a `71994c59`): cada atleta gerado usa a foto inteira de uma pessoa fictícia. O código está em `person_bank.gd`, `person_cast.gd`, `studio_person.gd` e `pessoa.gdshader`. As imagens (`data/retratos/gente.json`, `gente_formas.bin` e `gente_N.bin`) ainda não estão no commit. Sem elas o jogo usa o retrato montado de antes. A Action "Gerar gente do CagePulse" ainda está gerando as fotos (execução 52661752673). Elas ficam guardadas só por 5 dias, e um envio novo que mude `gente_feitas.txt` cancela a execução.
- **Animação** (`fb4e7fe8`): o quadril não pula mais na passada larga. Isso corrigiu a reprova da `quadril_probe` no commit anterior.

## Rostos: duas soluções para o mesmo pedido

A frente 4 e o PR 341 resolveram os rostos em paralelo, com a mesma ideia: a foto de uma pessoa fictícia inteira. As malhas têm números de pontos diferentes, então **um merge não resolve**. Ele dá conflito em `rosto.gdshader`, `cabeca_estudio.gdshader`, `studio_portrait.gd`, `studio_pose.gd` e `FONTES.md`, e quebra o que juntar sozinho.

| | PR 341 | Frente 4 |
|---|---|---|
| Variedade | Listas de 1.200 e 710 pessoas, em geração | 24 pessoas, 2 cabelos e 2 barbas. Todo atleta gerado sai com o mesmo penteado |
| Expressões que movem o rosto | Não encontrei no desenho da pessoa | Riso, raiva, surpresa, grito e olhos fechados |
| Envelhecer a mesma pessoa | Fios brancos por cima da foto | Rugas, volume e pele, até os 70 anos |
| Face DNA e irmãos parecidos | Não encontrei | Tem |
| Cabelo e barba | Presos na foto | Camadas que trocam de rosto e de cor |

Recomendação: fique com o banco do PR 341 e traga da frente 4, nesta ordem, as expressões e idades (`face_motion.gd`, `tools/facegen/6_movimento.py`), o Face DNA (`face_dna.gd`, `data/retratos/dna.json`) e, se o editor precisar, o cabelo e a barba em camadas (`tools/facegen/3_camadas.py`). O `ROSTOS_FACEGEN_4_22.md` diz como adaptar cada parte.

Do prompt do dono, nenhuma das duas tem ainda o editor de rosto, os níveis de qualidade e a galeria com mais de 100 rostos avaliados.

## Outra branch em andamento

A `claude/project-thread-raxd2y` (`f0be38e1`) parte da mesma junção e não tem PR. O código a chama de 4.23. Ela traz a tela da luta limpa e os momentos decisivos no octógono e no boxe, já prontos. Os dois commits das 23h11 estão marcados como trabalho em andamento: corpo, luz e arena da luta 3D, e o Combate mais enxuto. O segundo mexe nas matérias que a frente 2 refez.

## Ordem sugerida

1. Continue na `claude/project-thread-ujz6ex`.
2. Junte `claude/project-thread-uu7gw5`. Chegam este arquivo e o `PEDIDO_4_22.md`. O código já está lá.
3. Junte `claude/project-thread-hlvr69` (`9f4baef9`) e `claude/project-thread-vz0whn` (`ff0deacc`). Chegam os documentos finais das duas.
4. Decida os rostos como está na seção acima. Traga partes da `claude/project-thread-cn8lce`, sem fazer merge dela.
5. Decida se a `claude/project-thread-raxd2y` entra na 4.22 ou fica para a 4.23, depois de terminar os dois commits em andamento.

Testei os passos 2, 3 e 5 numa cópia, com os commits citados aqui: nenhum conflito, e o jogo compila com 1189 scripts e 0 erros.

Depois de cada junção, gere de novo `scripts/ui/screen_warmup.gd`. Ele é gerado. Se der conflito, aceite qualquer lado, rode `godot --headless --path . --import` e depois `python3 tools/gen_screen_warmup.py`, dentro de `noite-de-luta`.

Se a impressão do mundo mudar de propósito, regrave com `world_fingerprint.gd -- --write` e confira que `--sequencial` e `--paralelo` dão o mesmo código.

## Testes

| Onde | Resultado |
|---|---|
| PR 341, `fb4e7fe8`, no GitHub | `transmissao`, `atletas`, `carreira` e `dez-anos` passaram inteiros, inclusive a prova nova da frente das lutas. `verificar` foi interrompido no limite de 45 minutos, no passo "Fotos do Mundo real", sem reprovar nenhum passo antes. O `5e5dcf9c` subiu o limite para 70 minutos, e a rodada dele ainda não tinha terminado |
| PRs 339 e 340, no GitHub | Só `transmissao` reprovou, na prova `distancia-soco` |
| Cópia local, PR 341 mais a `raxd2y` no commit `05e30457` | 15 provas passaram: impressão do mundo igual à referência, carreira viva, leitura do atleta, placar de golpes, momentos da luta (MMA e boxe) e todas as de foto que o `verificar` não chegou a rodar |
| Frente 4, só na branch dela | 14 provas de rosto passaram. `portrait_cast_probe` e `portrait_likeness_test` reprovam por falta de gente no banco |

**A prova `distancia-soco` reprova às vezes, em qualquer branch.** O defeito é do jogo e já existia na 4.21.2: o soco reto no corpo pode chegar com o cotovelo perto de 110 graus, e o mínimo é 118. A sonda depende do tempo da máquina, por isso ora passa, ora reprova. A causa e a forma de repetir sempre estão no `HANDOFF_CARREIRAS_NOTICIAS.md` e no `PASSAGEM_LUTAS_4_22.md`. Corrija o braço do `direto_corpo` em `fight_stage_2d.gd` e só depois fixe o tempo da sonda. Não afrouxe o limite.

**O Godot caiu uma vez montando um retrato (sinal 11).** Foi no GitHub, no PR 340 (`ff0deacc`), na prova `canais`. A queda aconteceu em `StudioPortrait._measures`, chamada por `Studio.recipe` numa das threads de `Portraits._worker`. A frente das lutas não mexeu nesses arquivos, que são os da 4.21.2, e não conseguiu repetir em seis rodadas. **Pode acontecer também no jogo do dono.** A causa não está confirmada. A suspeita é duas threads chamando `Studio.recipe` pela primeira vez ao mesmo tempo. Um teste é montar uma receita em `Portraits._ready()`, antes de criar as threads, como já se faz com `FaceGen.features`. O PR 341 mexe nos dois arquivos e mantém o mesmo desenho.

Nada foi medido em celular de verdade, em nenhuma frente.

## O que falta até o APK 4.22

1. Pôr as imagens do banco de pessoas no pacote, ou combinar com o dono que a 4.22 sai com os rostos de antes. Juntar tudo numa branch só, com a bateria do GitHub verde.
2. Olhar a queda do Godot nos retratos, descrita em Testes.
3. Conferir em imagem: ficha do atleta, proposta, plano de luta, Caixa de entrada com pedido, matéria do Combate, uma luta 3D com nocaute e retratos em lista e em tamanho grande.
4. Abrir um save antigo, da 4.21.2, e avançar algumas semanas (`release_compat_probe`). A prova de saves antigos do GitHub passou no `fb4e7fe8`, mas a 4.22 mexe em retrato e em fase da carreira, que ficam no save.
5. Subir a versão: `config/version` em `project.godot` para `4.22.0`, e `version/name` e `version/code` em `export_presets.cfg`. O código precisa ser **284 ou maior**, porque o 283 já está no celular do dono.
6. Escrever a rodada 250 no topo do `HANDOFF.md`.
7. Exportar e assinar com a **chave atual do dono**. Entregue apenas se `apksigner verify --print-certs` mostrar `353de71e…`.
8. Na entrega, peça ao dono para abrir um atleta que estava com silhueta e dizer se a foto apareceu.

## APK e chave

- A Action **APK do Noite de Luta** (`.github/workflows/apk-noite-de-luta.yml`) assina com chave de teste quando os segredos não existem. **Esse arquivo não instala por cima do jogo do dono, e desinstalar apaga a carreira.** Nunca o entregue. Ela também dispara sozinha quando a versão muda na `main`: cancele.
- A chave está só no PC do dono, em `Downloads\cagepulse-signing.zip`. Não apague esse arquivo. Ela não vai para o git, para log nem para conversa, e a senha também não. Se você não tem acesso a esse PC, combine a assinatura com o dono.
- Caminho usado na 4.21.1, direto no PC do dono: `export_presets.cfg` temporário com `package/signed=false` e os modelos Android de `AppData\Roaming\Godot\export_templates`, depois `zipalign` e `apksigner` com a senha lida do arquivo, sem mostrar. Apague a cópia temporária da chave no fim.
- Caminho usado na 4.20: calcular fora do PC os resumos SHA-512 do bloco de assinatura v2/v3, pedir ao PC só a assinatura deles (RSA PKCS#1 v1.5) e montar o APK final.

## Conferir em imagem

- `XDG_DATA_HOME` descartável, com tela (não `--headless`), `--script res://tools/design_shots.gd -- --runner=NOME --out=PASTA`.
- No Linux sem placa de vídeo, rode com `GALLIVM_DEBUG=nopt MESA_SHADER_CACHE_DISABLE=true`. A queda é defeito do driver, não do jogo.

## Cuidados

- O repositório é público. As fotos dos atletas ficam no PC do dono e não entram no git nem no APK.
- Sobre atleta real, só entram médias publicadas e fatos verdadeiros. Defeito de caráter, crime, saúde, religião, política e tragédia de família ficam de fora.
- Escreva "pontos fortes" e "pontos fracos". O dono recusou "prós e contras".
- Os sistemas novos da frente 2 têm sorteio próprio e não tocam em `w.rng`. Se tocarem, a luta em paralelo deixa de dar o mesmo mundo.
- O número de cada pessoa do banco de rostos vai para os saves. Gente nova entra no fim, e ninguém muda de lugar.
- Os cartazes são desenho próprio inspirado nas referências. Não copie peça oficial.
- O dono joga e trabalha no PC dele. Rode poucas provas por vez lá e não mexa nas pastas de outros jogos.

## Continua aberto de antes

- Da 4.20: as fotos de atletas que o dono citou não foram achadas no PC nem na biblioteca do projeto. Ele precisa reenviar.
- Atleta real sem foto salva e sem rosto medido, como Khabib, ainda mostra silhueta. É o comportamento combinado antes.
- Na folha de uma luta do evento, o título "X vs Y" sai escuro sobre fundo escuro. Já era assim na 4.21.2.
