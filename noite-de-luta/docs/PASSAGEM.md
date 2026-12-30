# Passagem do CagePulse MMA para quem continuar

Atualizada em 29/12/2026, 23h30 (Brasília). Este é o único arquivo de passagem da 4.22. Leia primeiro. As regras do jogo estão em [../AGENTS.md](../AGENTS.md) e o histórico por versão no [HANDOFF.md](HANDOFF.md).

## Resumo

- A última versão entregue ao dono é a **4.21.2, código 283**, no PR [#336](https://github.com/fragamurilo-netizen/games-and-games/pull/336) (branch `claude/project-thread-luhy0v`, commit `9a74c49a`).
- A 4.22 foi feita em quatro frentes, cada uma na sua branch, todas a partir desse commit.
- Três delas já estão juntas no PR [#341](https://github.com/fragamurilo-netizen/games-and-games/pull/341) (branch `claude/project-thread-ujz6ex`, commit `fb4e7fe8`). **Continue desse PR.**
- Faltam: a frente dos rostos, a versão e o APK assinado.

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
| O prompt "PROJETO FACEGEN AAA" | 4 | Pela metade |

## As quatro frentes

| Frente | Branch e commit | PR | Documento | No PR 341 |
|---|---|---|---|---|
| 1. Pontos fortes e fracos, curiosidades, silhueta | `claude/project-thread-uu7gw5`, código em `2ad57f47` | não tem | [LEITURA_ATLETA_4_22.md](LEITURA_ATLETA_4_22.md) | Sim |
| 2. Carreiras, pedidos e notícias | `claude/project-thread-hlvr69`, `9f4baef9` | [#339](https://github.com/fragamurilo-netizen/games-and-games/pull/339) | `HANDOFF_CARREIRAS_NOTICIAS.md` e `FASES_CARREIRA.md` | Sim |
| 3. Lutas | `claude/project-thread-vz0whn`, `c3486376` | [#340](https://github.com/fragamurilo-netizen/games-and-games/pull/340) | `LUTAS_4_22_0.md` | Sim |
| 4. Rostos | fechando agora, ainda sem branch no GitHub | não tem | a chegar | **Não** |

Os documentos das frentes 2, 3 e 4 estão na branch de cada uma.

## O que o PR 341 já tem além da junção

Lido nos commits dele, para as duas pontas não refazerem o mesmo trabalho:

- **Placar de golpes** (`0b0401aa`): acaba com placares como 128 a 2, que a frente 2 tinha anotado. `tests/mundo_26sem.txt` foi regravado por causa disso.
- **Rostos por banco de pessoas** (`fa52647e` a `71994c59`): cada atleta gerado usa a foto inteira de uma pessoa fictícia. O código está em `person_bank.gd`, `person_cast.gd`, `studio_person.gd` e `pessoa.gdshader`. As imagens (`data/retratos/gente.json`, `gente_formas.bin` e `gente_N.bin`) ainda não estão no commit. Sem elas o jogo usa o retrato montado de antes.
- **Animação** (`fb4e7fe8`): o quadril não pula mais na passada larga. Isso corrigiu a reprova da `quadril_probe` no commit anterior.

A frente dos rostos do dono e a do PR 341 são duas soluções para o mesmo pedido. Escolha a base antes de juntar.

A branch `claude/project-thread-raxd2y` (`05e30457`) parte da mesma junção e traz a tela da luta limpa e os momentos decisivos, no octógono e no boxe. O código a chama de 4.23. Ela não tem PR e não foi pedida nesta lista da 4.22.

## Ordem sugerida

1. Continue na `claude/project-thread-ujz6ex`.
2. Junte `claude/project-thread-uu7gw5`. Só chegam este arquivo e o `PEDIDO_4_22.md`, porque o código já está lá.
3. Junte `claude/project-thread-hlvr69` (`9f4baef9`). Só o documento dela mudou depois da junção. Faça o mesmo com `claude/project-thread-vz0whn` se houver commit depois de `c3486376`.
4. Junte a frente dos rostos.
5. Decida se a `claude/project-thread-raxd2y` entra na 4.22 ou fica para a 4.23. Numa cópia, ela juntou sem conflito com o `fb4e7fe8`.
6. Depois de cada junção, gere de novo `scripts/ui/screen_warmup.gd`. Ele é gerado e sempre dá conflito: aceite qualquer lado, rode `godot --headless --path . --import` e depois `python3 tools/gen_screen_warmup.py`, dentro de `noite-de-luta`.
7. Se a impressão do mundo mudar de propósito, regrave com `world_fingerprint.gd -- --write` e confira que `--sequencial` e `--paralelo` dão o mesmo código.

## Testes

| Onde | Resultado |
|---|---|
| PR 341, `fb4e7fe8`, no GitHub | `transmissao`, `atletas`, `carreira` e `dez-anos` passaram. `verificar` foi interrompido no limite de 45 minutos, no passo "Fotos do Mundo real", sem reprovar nenhum passo antes. Divida o trabalho ou aumente o `timeout-minutes` |
| PRs 339 e 340, no GitHub | Só `transmissao` reprovou, na prova `distancia-soco` |
| Cópia local com o PR 341 e a `raxd2y` juntos | `check_scripts` com 1178 scripts e 0 erros, `world_fingerprint` igual à referência, `carreira_viva_test`, `leitura_atleta_runner`, `foto_salva_runner`, `placar_golpes_probe` e todas as provas de foto que o `verificar` não chegou a rodar: passaram |

**A prova `distancia-soco` reprova às vezes, em qualquer branch.** O defeito é do jogo e já existia na 4.21.2: o soco reto no corpo pode chegar com o cotovelo perto de 110 graus, e o mínimo é 118. A sonda depende do tempo da máquina, por isso ora passa, ora reprova. A causa e a forma de repetir sempre estão no `HANDOFF_CARREIRAS_NOTICIAS.md`. Corrija o braço do `direto_corpo`. Não afrouxe o limite.

Nada foi medido em celular de verdade, em nenhuma frente.

## O que falta até o APK 4.22

1. Fechar os rostos e juntar tudo numa branch só, com a bateria do GitHub verde.
2. Conferir em imagem: ficha do atleta, proposta, plano de luta, Caixa de entrada com pedido, matéria do Combate, uma luta 3D com nocaute e retratos em lista e em tamanho grande.
3. Abrir um save antigo, da 4.21.2, e avançar algumas semanas (`release_compat_probe`). A 4.22 mexe em retrato e em fase da carreira, que ficam no save.
4. Subir a versão: `config/version` em `project.godot` para `4.22.0`, e `version/name` e `version/code` em `export_presets.cfg`. O código precisa ser **284 ou maior**, porque o 283 já está no celular do dono.
5. Escrever a rodada 250 no topo do `HANDOFF.md`.
6. Exportar e assinar com a **chave atual do dono**. Entregue apenas se `apksigner verify --print-certs` mostrar `353de71e…`.
7. Na entrega, peça ao dono para abrir um atleta que estava com silhueta e dizer se a foto apareceu.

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
