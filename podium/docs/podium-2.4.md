# Podium 2.4 · Guia da edição de 2028

## Como experimentar

1. Na tela **Almanaque**, escolha a prova, a delegação e o atleta. Entre em **Editar elenco e uniforme**. Escolha um atributo, mude a nota e confira a roupa no modelo ao lado. Em **Editar aparência**, altere corte, cor, barba, sobrancelhas, sardas e medidas. As modalidades com limite de peso protegem altura e musculatura. A ficha só muda ao salvar. Voltar descarta o rascunho.
2. Abra uma **Prova livre** com o mesmo país e o formato padrão. No futebol, confira titulares e reservas na escalação. Uma alteração de nota muda a base do atleta. A forma do dia, o cansaço e os pesos de cada posição continuam participando do cálculo.
3. Mude **Sede da arena** nas opções da partida. Compare a linha lateral em Pasadena com a arquibancada de Long Beach. Os percursos ao ar livre, a praia e a quadra de rua usam seus ambientes próprios.
4. Em **Acessibilidade**, ative **Ritmo com um botão** e experimente os 100 m. Toque uma vez a cada passada. A largada e a chegada continuam manuais.
5. Em **Opções**, escolha **Música do menu** para ouvir as novas faixas instrumentais Costa do Pacífico e Reta final. O rodízio inclui o tema original.

## O que fica salvo

O editor grava diferenças em `elencos`, com uma chave estável por delegação, prova e semente do atleta. Vale para a prova livre padrão da edição 2028, inclusive para o rival selecionado. A carreira e as outras edições conservam suas fichas. O titular criado pelo jogador mantém o visual. A edição explícita de nome, mão ou pé na ficha da prova tem prioridade. A restauração de um atleta preserva os demais e a escolha de roupa da seleção.

O conjunto escolhido fica em `colecoes` por país e esporte. Feminino e masculino compartilham a escolha e usam cortes próprios conforme a prova. Um modelo personalizado no ateliê tem precedência. A partida pode escolher cores de visitante para manter os dois lados distinguíveis. Durante o duelo de rede o jogo ignora as duas coleções de alterações locais.

## Como os conjuntos são produzidos

`data/colecoes.json` define uma linha visual para cada uma das 206 delegações e um repertório para cada um dos 53 esportes. Cada par também tem uma escolha explícita de corte e acabamento, cadastrada nas tabelas abaixo. O jogo combina as três entradas nas variantes Competição, Alternativo e Clássico.

| Tabela | Modalidades em ordem | Escolhas |
| --- | --- | ---: |
| `estilos_provas.json` | Do atletismo ao nado artístico | 3.502 |
| `estilos_quadras.json` | Do boxe ao basquete 3×3 | 3.708 |
| `estilos_campos.json` | Do rugby 7 ao snowboard | 3.708 |

A chave da delegação identifica a linha. Cada posição da linha corresponde ao esporte na mesma posição da lista `esportes`. L indica liso, T tom sobre tom, F faixa, V chevron, R recorte, D diagonal, G grafismo, B barras e C clássico. Para trocar o estilo de uma equipe, altere uma letra e execute `roster24_test`. A ordem de leitura de `esportes.json` não altera a escolha.

Em `scripts/core/collection.gd`, a tabela `CUTS` define os três acabamentos de cada família. Os desenhos do futebol admitem exceções por seleção. As roupas regulamentadas preservam suas cores e limitam a variação ao ajuste, à manga ou ao acabamento. Detalhes podem ficar ocultos em peças sem mangas, sob coletes ou em acessórios.

O teste percorre os 10.918 pares e compara as três receitas de cada um. Também monta as roupas em todas as 166 provas para uma delegação. Cada par recebeu direção de estilo manual. Os moldes, texturas e detalhes são compartilhados. Não há 32.754 peças autorais independentes nem inspeção visual de todas as variações. Os estudos de cor, recorte e unidade da delegação usaram como referências as [coleções esportivas de Paris](https://news.adidas.com/teams/adidas-unveils-official-team-wear-for-paris-2024/S/07b7f570-0a5a-4f21-99a3-2f8b752a9d37) e os [uniformes de seleções de 2024](https://nmp.about.nike.com/originals/about/prod/85ecb7ab-6787-40e6-8a0f-14c9e6d296f2/A-First-Look-at-the-2024-National-and-Federation-Kits-FINAL-CAPTIONS_.pdf?s=4e3fa174ef43689878ca9749dad989f7595b615ff40991ff59cb1e44f7a527c8#page=1). As peças e os símbolos do jogo são fictícios.

## Hipismo

O corpo do cavalo passou de 64.772 para 113.736 triângulos. A malha de pelos passou de 3.376 para 7.184. O gerador continua em `tools/content/gerar_cavalo.py`. A pele acompanha o esqueleto animado e o material usa coordenadas da pose de repouso para a íris e o focinho.

A marca de impulsão varia com a velocidade e o obstáculo. A elevação do centro de massa determina o tempo no ar sob gravidade de 9,81 m/s². Enquanto os cascos estão no ar, mudar o ritmo prepara a próxima passada. O pouso dissipa velocidade. Na recusa, a dupla recua antes de tentar de novo. Na segunda recusa, passa ao lado com a penalidade. O percurso ainda é guiado pela linha da pista.

## Nomes

As 206 delegações têm repertórios próprios. A seleção de nomes e sobrenomes usa a mesma sequência de sorteios das fichas anteriores. A mudança dos repertórios pode mudar o nome exibido em fichas regeneradas. O identificador e o restante dos sorteios independem do texto do nome. Não há biografias ou fotos de atletas reais. É possível haver homônimos por coincidência.

## Som de transmissão

O locutor encaixa o país na mesma chamada de gol, abre espaço para a torcida e respeita um intervalo na troca de voz com o comentarista. A intensidade da partida afeta a pausa e o nível da cabine. Provas de precisão têm períodos de silêncio maiores. A edição reaproveita as gravações em português brasileiro, sem alterar velocidade ou afinação das falas.

## Detalhes técnicos

- [Controles, lutas e física](controles-2.4.md)
- [Rosto, corpo, mãos, pés e aterrissagem](atletas-2.4.md)
- [Sedes, gramado, luz e torcida](arenas-2.4.md)
- As verificações integradas à rotina de CI ficam em `tools/horse24_test.gd`, `tools/roster24_test.gd`, `tools/atleta24_test.gd`, `tools/controle24_test.gd` e `tools/arena24_test.gd`.
