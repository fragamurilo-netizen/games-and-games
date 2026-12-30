# Handoff do Cage Pulse

> Cópia pública. A parte da loja fica só nos arquivos do projeto.


Retrato de 30/12/2026, 13:08 (Brasília), montado a partir do que cada frente relatou. Feito para um colega assumir sem ter visto as conversas.

O Cage Pulse é um simulador de MMA feito em Godot, na pasta `noite-de-luta/` do repositório. Há duas versões: a **licenciada**, com nomes, fotos e ligas reais, que é o projeto principal e a que o Eduardo joga; e a **fictícia**, gerada à parte, para a loja.

## Por onde começar
1. `COMO-COMECAR.md`, nesta pasta: preparar a máquina, abrir, testar e gerar cada versão.
2. Este arquivo: o que está pronto, o que falta e o que o Eduardo decidiu.
3. A nota da frente que for continuar: `cara-propria.md`, `controles-e-finalizacoes.md` ou `golpes-e-ritmo.md`. Onde a nota for mais antiga que este retrato, vale o que está aqui.

## Acessos
O Eduardo informou às 13:10 que o colega já tem acesso. O que o trabalho usa:
- Repositório: https://github.com/fragamurilo-netizen/games-and-games
- Arquivos do projeto no Claude, que não estão aqui: a nota da loja (`handoff/play-test.md`), `loja/`, `edicao-loja/` e `apk-4.22/`.
- **Chave de assinatura do jogo do Eduardo** (certificado 353de71e…): existe só no PC dele, em `Downloads\cagepulse-signing.zip`. Só ela gera APK que instala por cima do jogo atual e mantém a carreira. Pedir a ele por canal seguro. Nunca pôr no GitHub, que é público.
- **Não usar a chave de `cagepulse-chave/`** (certificado 419a5764…): é do app antigo "CagePulse Novo". Um APK assinado com ela obriga a desinstalar o jogo, e a carreira se perde.

## Autorizado e em andamento: levar a 4.23 à main
O Eduardo autorizou às 12:59 juntar os PRs 349, 347 e 350 e levar tudo à main.
**Condição dele:** manter a versão licenciada e a carreira. O 350 só entra depois de confirmar que não muda nada nela.
Situação: conferindo base, ordem e testes; sem notícia de junção até este retrato, então confira o estado dos PRs no GitHub. Os PRs 346, 348 e 351 não fazem parte deste ok.
Depois: confirmar os testes na main e o "Baixar tudo" da aba Mods.

## PRs abertos
| PR | O que é | Situação |
|---|---|---|
| 349 | 4.23.0: visual e golpes novos | Testes aprovados, autorizado |
| 347 | Luta 3D mais leve | Testes aprovados, autorizado |
| 350 | Versão fictícia, aba Mods, liga VANTA | Testes aprovados no 00267c9, autorizado com a condição acima |
| 346 | Arena e transmissão | Pronto, entra depois da 4.23, ainda sem ok |
| 348 | Controles e finalizações do Undisputed 3 | Em andamento |
| 351 | Luta rápida, Competição, Noite e Arcade | Testes aprovados, entra depois do 348, ainda sem ok |
| 341 | 4.22.1 | APK entregue em `apk-4.22/`; é a base do 349 |

## Em andamento
- **Corpo e rosto** (`cara-propria.md`, versão depois da 4.23): barba ruiva, dedão, dedos e nuca prontos; 18 provas do corpo aprovadas. Agora: barba escura na lateral do rosto e dinheiro da luta. Falta suor, expressão, roupa, primeira hora e identidade própria.
- **Controles e finalizações** (`controles-e-finalizacoes.md`, PR 348): no chão, posições paradas com cerca de 3 cm de aperto, e as mãos já deitam na pele. Falta medir golpes de chão, trocas e finalizações, conferir a chave de joelho em imagem, repetir as provas e enviar.
- **Golpes em pé, clinch e quedas** (`golpes-e-ritmo.md`): as 36 provas foram rodadas e o contato do chute, confirmado. Agora: quatro duplas de categorias e o que sobra nas quedas. Falta conferir em imagem, medir o custo por quadro, gravar o antes e depois e abrir o PR.

O código dessas frentes que não está no PR está na branch, no patch ou no pacote git que cada nota indica.

## Decisões do Eduardo
- Duas versões separadas, a licenciada e a fictícia.
- Nome: Cage Pulse. Logo novo, sem as iniciais "CP" em lugar nenhum.
- App da loja só com atletas e ligas fictícios. A aba Mods baixa num toque o pacote oficial fictício; outros pacotes entram por link. Lista de nomes aprovada em `edicao-loja/`.
- Nenhum lutador pode atravessar o outro.
- Controle físico 1:1 com o UFC Undisputed 3 e finalização no mesmo sistema. Arte, marca e telas próprias.
- Preservar combate, simulação, carreira e inteligência artificial. Meta de 60 FPS.
- Nada vai para a loja sem o ok dele.

## Ainda sem confirmação
- Nada foi testado em celular nem com controle físico; os 60 FPS não estão confirmados. O Eduardo dispensou o teste de desempenho no celular dele.

## Ordem para retomar
1. Terminar a junção da 4.23 na main e conferir as duas versões.
2. Com o ok dele, PRs 346, 348 e 351, nesta ordem.
3. Fechar as frentes de corpo e de golpes para a versão seguinte.
