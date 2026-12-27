# Medidas dos atletas do Podium

O elenco adulto combina estatura, alcance e composição corporal com um perfil de volume muscular por prova. Dois atletas com o mesmo peso podem ter ombros, costas e panturrilhas diferentes. Cada perfil usa a semente da pessoa e a distribuição de esforço entre tronco e pernas. Nenhum retrato ou corpo individual foi copiado.

## Dados usados

| Fonte pública | Observação | Aplicação |
| --- | --- | --- |
| [Somatotypes in skiing, tabela 1](https://ojs.utlib.ee/index.php/PoA/article/download/poa.2019.28.2.08/11402#page=5) | No slalom, as médias de estatura e os desvios foram 178,8 ± 5,1 cm em 17 homens e 167,7 ± 5,2 cm em 11 mulheres. | Centros e dispersões do esqui alpino. A prova de velocidade em descida tem outro perfil. |
| [Anaerobic and Aerobic Performance of Elite Female and Male Snowboarders, tabela 1](https://doi.org/10.2478/v10078-012-0066-9) | A amostra treinada teve 179,8 ± 6,3 cm entre homens e 168,8 ± 6,6 cm entre mulheres. | Referência para o snowboard. A amostra inclui o esporte de maneira geral e serve como aproximação para o gigante paralelo. |
| [Cullen e colaboradores, Anthropometric profiles of elite athletes, tabela 3](https://rua.ua.es/dspace/bitstream/10045/108416/1/JHSE_17-1_InPress_14.pdf#page=6) | Os perímetros médios de coxa nas amostras de boxe, natação e hóquei foram 52,1, 54,5 e 57,4 cm. Os perímetros dos braços mostraram diferenças menores. | Diferencia a distribuição de volume entre braços e pernas, com sobreposição entre modalidades. |
| [Discriminant musculo-skeletal leg characteristics between sprint and endurance elite Caucasian runners](https://pubmed.ncbi.nlm.nih.gov/26864613/) | Na comparação por ressonância, velocistas apresentaram maior volume de reto femoral, vasto lateral e posteriores de coxa. | O contorno posterior muda mais na coxa do que na parte inferior da perna ao comparar velocidade e resistência. |
| [Reference Values for Body Composition and Anthropometric Measurements in Athletes](https://journals.plos.org/plosone/article?id=10.1371/journal.pone.0097846) | O estudo distingue perímetros externos de medidas corrigidas por dobras de pele. Examinou 798 atletas com antropometria. | O modelo mantém controles separados de massa, reserva e relevo local. |

As amostras têm países, idades e níveis competitivos próprios. As médias descrevem grupos e admitem variação individual. Os parâmetros de relevo são escolhas artísticas em frações do raio local da malha. Os centímetros das tabelas de perímetro e os volumes obtidos por ressonância têm unidades diferentes e serviram para orientar tendências. Os demais esportes receberam ajustes por semelhança de movimentos. As alturas fora do inverno seguem a tabela anterior.

## Integração

- Em `scripts/core/physique.gd`, `HEIGHTS` define as distribuições de altura e `contours()` combina o perfil da modalidade com as variações individuais que já foram sorteadas. Os mesmos valores de força, tipo de corpo e semente continuam disponíveis para a simulação.
- Em `scripts/core/person.gd`, a nova ficha guarda os ajustes locais em `spec.porte.contornos`. A geração utiliza os mesmos sorteios. Os atributos de jogo e o cálculo de massa ignoram esses seis campos visuais. A altura de um novo atleta de inverno entra normalmente no cálculo de massa e alcance.
- Em `scripts/athlete/mh_base.gd`, a deformação ocorre em repouso, antes das medidas para os uniformes e dos volumes de contato. Ombro, cotovelo, quadril, joelho, tornozelo e punho preservam seus eixos. O dorso cresce abaixo da escápula, o ombro se arredonda pelo lado externo e o relevo dos braços e pernas se reduz junto aos tendões.
- Perfis salvos sem o grupo `contornos` usam o molde anterior. O jogo mantém a ficha personalizada quando se troca de prova.

## Perímetros por prova

A malha masculina saía grossa demais: um maratonista de 60 kg tinha 103 cm de peito e 60 cm de coxa. `scripts/core/silhouette.gd` guarda, para 58 modalidades e os dois sexos, os alvos de peito, cintura, quadril, saliência do glúteo, coxa, panturrilha e braço. `tools/perimetros.sh` mede a pele de oito atletas por grupo, como uma fita métrica, e grava em `silhouette_fit.gd` os fatores que levam a média do grupo ao alvo. A diferença entre pessoas e os controles do editor continuam valendo por cima.

| Fonte pública | O que informa | Aplicação |
| --- | --- | --- |
| [Miller e colaboradores, Sex differences in muscle morphology between male and female sprinters](https://pmc.ncbi.nlm.nih.gov/articles/PMC11365543/) | Entre velocistas de elite, o glúteo máximo tem em média 17,2 cm³ por kg nas mulheres e 20,8 cm³ por kg nos homens. | Velocistas, barreiristas, saltadores, ciclistas de pista e levantadores têm a maior saliência de glúteo e coxas mais cheias. |
| [Cullen e colaboradores, tabela 3](https://core.ac.uk/download/328881616.pdf) | Médias masculinas de braço, cintura, quadril, coxa e panturrilha no boxe, críquete, natação, hóquei e hipismo. | Ordem de grandeza dos alvos masculinos. |
| [Role of intensive training in the growth and maturation of artistic gymnasts](https://pmc.ncbi.nlm.nih.gov/articles/PMC3751410) | Em campeonatos mundiais, homens ficam perto de 167 cm e mulheres perto de 154 cm. | Confirma a baixa estatura da ginástica artística, já usada em `HEIGHTS`. |

Os demais alvos são estimativas por semelhança de treino, estatura e massa, sem medida publicada para cada prova. Não foram usadas fotos nem corpos de pessoas específicas. Fichas salvas sem o grupo `silhueta` mantêm o corpo que tinham até a pessoa escolher de novo o porte por prova.

## Como conferir

Execute no diretório do projeto com Godot 4.7.2.

```sh
godot --headless --path . -- --tool=proportions_test
godot --headless --path . -- --tool=proportions_test --contornos
godot --headless --path . -- --tool=antropo
```

O teste curto mantém a mesma base e troca apenas o perfil muscular entre oito modalidades. Compara vértices, ossos, articulações, massa e multiplicadores de desempenho. Os deslocamentos máximos são distâncias entre vértices em repouso, medidos em milímetros. A amostra de estatura usa 128 sementes por prova de inverno. O teste completo também verifica o elenco de todas as provas, os limites das categorias de peso e a consistência dos uniformes.

## Medidas por disciplina

A base [120 Years of Olympic History, de R. Griffin](https://www.kaggle.com/datasets/heesoo37/120-years-of-olympic-history-athletes-and-results) é distribuída sob CC0. O arquivo de origem traz 271.116 participações. O corte desta versão abrange os anos de 2000 a 2016, com idade mínima de 18 anos e ambas as medidas preenchidas. O gerador conserva uma entrada por atleta dentro de cada disciplina e categoria, dando preferência à edição mais recente. O mesmo competidor pode aparecer em duas disciplinas. Há 33.785 observações distribuídas por 96 grupos em 50 disciplinas e especialidades. Alguns esportes, como o atletismo, têm mais de um grupo. Os números representam o recorte histórico, com as limitações do cadastro original.

Para reproduzir a tabela, rode `python3 tools/medidas.py caminho/athlete_events.csv` na pasta do Podium. O programa também lê o ZIP da fonte. Cada linha de `scripts/core/anthropometry.gd` contém contagem, altura em centímetros e peso em quilos nas respectivas medianas, seguidos dos percentis 10, 50 e 90 da relação massa/estatura². Somente grupos com 24 ou mais atletas entram na tabela. Nenhuma linha individual é distribuída.

Na criação, primeiro sorteamos porte, altura, massa, proporções e treino. Depois da pesagem das lutas e do levantamento, `Physique.calibrate` usa o afastamento da mediana da disciplina. A função considera separadamente a dispersão abaixo e acima do centro. A correção máxima do contorno local varia de 1,2% nas costas a 2,2% nos braços, com limites adicionais do modelo. A técnica não permite deduzir musculatura, percentual de gordura ou desempenho a partir do IMC. O ajuste só altera a superfície, mantendo as medidas físicas e os controles do editor. Modalidades sem amostra própria usam os perfis artísticos e as referências complementares. Cada pessoa continua sendo uma criação original.

| Grupo | Sexo | Observações | Altura mediana (cm) | Massa mediana (kg) | IMC P10 / P50 / P90 |
| --- | --- | ---: | ---: | ---: | --- |
| aguas | F | 52 | 170 | 60 | 19,27 / 20,81 / 23,04 |
| aguas | M | 53 | 183 | 78 | 21,1 / 23,12 / 24,91 |
| altura | F | 115 | 180 | 61 | 17,5 / 19,02 / 20,42 |
| altura | M | 141 | 192 | 77 | 18,94 / 20,82 / 22,55 |
| arco | F | 224 | 168 | 62 | 19,36 / 22,01 / 26,29 |
| arco | M | 222 | 180 | 77 | 20,52 / 23,86 / 28,33 |
| arremesso | F | 322 | 178 | 89 | 24,23 / 27,76 / 33,14 |
| arremesso | M | 347 | 191 | 120 | 27,77 / 32,05 / 36,74 |
| artistico | F | 362 | 168 | 56 | 18,08 / 19,53 / 21,26 |
| atletismo | F | 449 | 168 | 58 | 19,16 / 20,81 / 23,03 |
| atletismo | M | 518 | 178 | 74 | 20,97 / 23,45 / 26,0 |
| badminton | F | 294 | 168 | 60 | 19,84 / 21,38 / 23,36 |
| badminton | M | 273 | 180 | 74 | 21,26 / 22,92 / 24,97 |
| barreiras | F | 147 | 170 | 61 | 19,32 / 21,16 / 22,65 |
| barreiras | M | 153 | 186 | 80 | 21,48 / 23,08 / 25,03 |
| basquete | F | 531 | 183 | 74 | 20,34 / 22,15 / 24,14 |
| basquete | M | 527 | 201 | 98 | 22,6 / 24,5 / 26,95 |
| beisebol | M | 492 | 183 | 86 | 23,1 / 25,77 / 29,01 |
| bmx | F | 37 | 165 | 65 | 21,56 / 23,18 / 25,53 |
| bmx | M | 73 | 180 | 83 | 23,59 / 25,34 / 27,74 |
| boxe | F | 52 | 167,5 | 60 | 18,98 / 21,39 / 24,49 |
| boxe | M | 1023 | 175 | 64 | 18,29 / 21,23 / 25,73 |
| canoagem | F | 252 | 170,5 | 66 | 21,26 / 22,67 / 24,61 |
| canoagem | M | 564 | 184 | 85 | 23,24 / 24,97 / 26,86 |
| ciclismo | F | 233 | 168 | 57 | 18,42 / 20,2 / 22,4 |
| ciclismo | M | 540 | 179 | 69 | 19,88 / 21,46 / 23,29 |
| dardo | F | 126 | 174 | 73 | 22,0 / 24,16 / 26,55 |
| dardo | M | 135 | 188 | 95 | 24,83 / 27,14 / 29,22 |
| esgrima | F | 356 | 170 | 62 | 19,26 / 21,09 / 23,53 |
| esgrima | M | 411 | 183 | 78 | 21,22 / 23,33 / 25,51 |
| esqui | F | 192 | 168 | 63 | 20,76 / 22,47 / 24,33 |
| esqui | M | 260 | 180 | 80 | 22,72 / 24,86 / 26,87 |
| futebol | F | 642 | 168 | 60 | 19,94 / 21,63 / 23,72 |
| futebol | M | 1248 | 180 | 75 | 21,22 / 23,04 / 24,86 |
| ginastica | F | 222 | 156 | 48 | 17,64 / 19,86 / 21,92 |
| ginastica | M | 329 | 167 | 62 | 20,75 / 22,49 / 24,26 |
| golfe | F | 55 | 168 | 63 | 19,62 / 22,41 / 24,66 |
| golfe | M | 53 | 180 | 78 | 21,9 / 24,49 / 27,4 |
| handebol | F | 582 | 175 | 69 | 20,44 / 22,28 / 24,52 |
| handebol | M | 643 | 191 | 93 | 23,43 / 25,31 / 27,76 |
| hipismo | F | 237 | 168 | 59 | 18,58 / 20,76 / 23,16 |
| hipismo | M | 433 | 178 | 72 | 20,78 / 22,72 / 25,18 |
| hoquei | F | 598 | 166 | 60 | 20,02 / 21,83 / 23,88 |
| hoquei | M | 647 | 179 | 76 | 21,76 / 23,85 / 25,84 |
| judo | F | 539 | 165 | 63 | 19,47 / 22,59 / 30,47 |
| judo | M | 822 | 178 | 81 | 22,04 / 25,26 / 32,42 |
| keirin | F | 35 | 167 | 65 | 21,87 / 23,71 / 25,75 |
| keirin | M | 82 | 180 | 85 | 23,92 / 26,25 / 28,64 |
| luta | F | 221 | 163 | 61 | 19,47 / 22,23 / 25,61 |
| luta | M | 519 | 174 | 74 | 20,76 / 24,82 / 32,69 |
| maratona | F | 375 | 163 | 49 | 16,99 / 18,37 / 20,28 |
| maratona | M | 429 | 173 | 60 | 18,49 / 19,84 / 21,75 |
| meio_fundo | F | 164 | 168,5 | 55,5 | 17,92 / 19,49 / 21,26 |
| meio_fundo | M | 216 | 180 | 68 | 19,24 / 20,9 / 22,57 |
| mesa | F | 246 | 165 | 58 | 19,13 / 21,16 / 23,45 |
| mesa | M | 249 | 178 | 72 | 20,74 / 22,72 / 25,05 |
| mtb | F | 103 | 167 | 56 | 18,22 / 19,84 / 21,72 |
| mtb | M | 156 | 177 | 68 | 19,84 / 21,3 / 22,78 |
| natacao | F | 1172 | 173 | 63 | 19,25 / 20,9 / 22,84 |
| natacao | M | 1663 | 186 | 80 | 20,99 / 22,98 / 24,93 |
| pentatlo | F | 111 | 170 | 58 | 18,73 / 20,05 / 21,51 |
| pentatlo | M | 118 | 181 | 74 | 21,12 / 22,37 / 23,79 |
| peso | F | 344 | 160 | 63 | 21,21 / 24,53 / 32,58 |
| peso | M | 569 | 170 | 80 | 23,31 / 27,61 / 36,52 |
| polo | F | 333 | 175 | 69 | 20,38 / 22,23 / 25,32 |
| polo | M | 488 | 191 | 93 | 23,35 / 25,48 / 28,22 |
| remo | F | 682 | 179 | 72 | 19,71 / 22,28 / 24,11 |
| remo | M | 1193 | 190 | 89 | 20,81 / 24,02 / 26,04 |
| ritmica | F | 280 | 169,5 | 50 | 16,2 / 17,58 / 19,01 |
| rugby | F | 146 | 168 | 66 | 21,36 / 23,44 / 25,89 |
| rugby | M | 151 | 184 | 90 | 25,26 / 27,16 / 29,07 |
| saltos | F | 185 | 162 | 55 | 18,67 / 20,7 / 22,85 |
| saltos | M | 211 | 170 | 67 | 20,28 / 22,72 / 24,44 |
| saltos_pista | F | 350 | 172 | 60 | 18,46 / 20,24 / 21,85 |
| saltos_pista | M | 396 | 185 | 77 | 20,89 / 22,61 / 24,57 |
| slalom | F | 65 | 168 | 60 | 19,83 / 21,22 / 23,08 |
| slalom | M | 210 | 177 | 73,5 | 21,56 / 23,2 / 24,91 |
| snowboard | F | 78 | 167 | 61 | 19,83 / 21,96 / 25,17 |
| snowboard | M | 78 | 180 | 82 | 23,43 / 25,05 / 27,17 |
| softbol | F | 279 | 169 | 66 | 21,0 / 23,23 / 26,46 |
| taekwondo | F | 214 | 171 | 57 | 17,89 / 20,59 / 23,49 |
| taekwondo | M | 238 | 182 | 68 | 18,72 / 21,85 / 25,53 |
| tenis | F | 278 | 173 | 62 | 19,33 / 20,99 / 22,79 |
| tenis | M | 303 | 185 | 80 | 21,18 / 23,08 / 24,84 |
| tiro | F | 473 | 165 | 60 | 19,29 / 22,03 / 27,09 |
| tiro | M | 737 | 178 | 80 | 21,74 / 25,0 / 29,73 |
| trampolim | F | 43 | 162 | 53 | 19,12 / 20,08 / 21,82 |
| trampolim | M | 47 | 170 | 64 | 20,55 / 22,23 / 24,19 |
| triatlo | F | 173 | 167 | 55 | 18,48 / 19,49 / 21,1 |
| triatlo | M | 179 | 180 | 69 | 19,94 / 21,16 / 22,53 |
| vela | F | 463 | 170 | 63 | 19,93 / 21,95 / 24,09 |
| vela | M | 810 | 181 | 77 | 21,01 / 23,49 / 27,76 |
| volei | F | 516 | 183 | 71 | 19,25 / 21,05 / 23,55 |
| volei | M | 559 | 197 | 90 | 21,0 / 23,12 / 25,24 |
| volei_praia | F | 164 | 180 | 68 | 20,06 / 21,38 / 22,96 |
| volei_praia | M | 165 | 193 | 89 | 22,11 / 23,82 / 25,51 |
