# CagePulse MMA 4.15.0 — retratos de estúdio e cartéis de circuito

## Onde conferir

Abra **Buscar talentos → Em alta** e a ficha de qualquer atleta gerado pelo jogo. O corte, a luz e o fundo acompanham os das fotos oficiais que aparecem na mesma lista. O cache de retratos passou à versão 113, então os rostos são refeitos também nas carreiras já salvas. A identidade de cada atleta continua igual.

## Retratos

As medidas saíram de dez fotos oficiais de atletas em ufc.com.br, vistas no navegador. Nenhuma imagem foi copiada para o repositório.

| Medida | Nas fotos | Uso no jogo |
| --- | --- | --- |
| Altura dos olhos | cerca de 0,36 do quadro | `BodyBank.FRAMING`, um só enquadramento para cabeça, corpo e pose |
| Altura do queixo | cerca de 0,70 | idem |
| Largura do pescoço | cerca de 0,82 da largura das têmporas | `neck_half` e trapézio por porte e sexo |
| Luz na lateral do rosto | 0,75 da luz do centro | softbox frontal e duas faixas laterais neutras |
| Sombra sob o queixo | cerca de 0,3 da luz do rosto | `neck_light`, usada pela cabeça e pelo corpo |

- A pose ficou quase frontal, com olhar na câmera e um só reflexo por olho. A íris recolore a foto de base, sem desenho por cima.
- O pescoço da foto de base é mantido e encontra o trapézio na mesma cor e luz. Saíram o degrau sob a mandíbula, a faixa lateral e as pontas retas do ombro em corpos largos.
- O fundo da ficha gerada usa o mesmo grafite das fotos reais.
- Encarada, coletiva e capa mantêm a luz própria de imprensa.

## Cartéis

Vale para os atletas gerados em outras organizações, sem contrato e promessas. Os reais não mudam.

- `GenReal.road` dá o mínimo de lutas pela idade e pelo caminho até o MMA. Referências: card do LFA 231, prévias do Contender Series e listas de promessas de 2023 a 2026. Quem vem da luta olímpica, da faculdade ou de outro esporte estreia mais tarde.
- `GenReal.credible` recusa cartel incompatível com o nível e com a atividade, como 0-4 aos 30 anos. Resta uma exceção rara: o destaque de outro esporte com poucas lutas.
- Aos 25 anos a nova safra já entra como profissional. O amador sem equipe dessa idade tende a sair do esporte.

| Gerados fora do UFC, carreira nova | 4.14.0 | 4.15.0 |
| --- | --- | --- |
| 27 e 28 anos com até 5 lutas | 11% a 18% | 1% a 2% |
| Mediana aos 27 e 28 anos | variável | 12 a 13 lutas |

## Carreiras salvas

`circuit_records.gd` roda uma vez ao abrir um save anterior. Ele acrescenta lutas de circuito anteriores às já registradas a quem tem cartel curto para a idade. Nenhum resultado, sequência ou luta existente muda. Ficam de fora os atletas do jogador, os reais, os editados, os amadores, os aposentados e quem estreou dentro da carreira. O jogo guarda a cópia do save original na troca de versão.

## Reality da organização

Com cartéis mais longos, menos prospectos estavam descansados em fevereiro e **A Casa da Luta** podia não abrir. Agora ela tenta em todas as semanas do mês e aceita quem termina o descanso em até quatro semanas, que luta nos episódios seguintes. Resta um defeito anterior: na segunda temporada do ensaio, sem escolha do presidente, os técnicos podem ficar ocupados até o prazo e a edição é cancelada. São duas falhas de `reality_test`, a mesma quantidade da 4.14.0.

## Testes

```bash
godot --headless -s res://tools/design_shots.gd -- --runner=cartel_circuito_test
godot --headless -s res://tools/design_shots.gd -- --runner=cartel_circuito_test --ficticio
godot --headless -s res://tools/portrait_standard_test.gd
godot --headless -s res://tools/face_proportion_probe.gd
godot -s res://tools/design_shots.gd -- --runner=studio_pose_runner --out=/tmp/poses
```

`cartel_circuito_test` entrou na Action. A impressão de 26 semanas em `tests/mundo_26sem.txt` foi atualizada, porque os cartéis iniciais mudaram de propósito. `ufc_contract_probe` passou a aceitar como volta a contratação de quem já lutou no UFC. As capturas são de Linux com Mesa llvmpipe. Não houve teste em aparelho Android físico.
