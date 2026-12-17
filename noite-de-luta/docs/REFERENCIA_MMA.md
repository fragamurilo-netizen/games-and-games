# O que medimos no MMA

Para orientar o ritmo das lutas na versão 2.7.0, levantamos os eventos de 2021 a 2025 do [UFCStats](http://ufcstats.com/statistics/events/completed?page=all) disponíveis no [espelho de Greco1899](https://github.com/Greco1899/scrape_ufc_stats). O período reúne 212 eventos, 2.577 lutas, 6.325 rounds e 1.098 nomes distintos. O jogo usa parâmetros agregados. Não há consulta ao site durante a partida.

## Quanto muda o ritmo com as quedas

As taxas por minuto usam o tempo total em que os atletas lutaram. Um round completo entre duas pessoas contribui com dez minutos de exposição. O controle é a fração desse tempo atribuída à pessoa que controlou o adversário. Golpes são os significativos registrados em SIG.STR. A coluna de finalizações mede tentativas.

| Tentativas de queda por 15 min | Atletas | Golpes tentados/min | Acertos/min | Controle | Finalizações tentadas/15 min |
| --- | ---: | ---: | ---: | ---: | ---: |
| Todas as participações | 1.098 | 8,52 | 4,04 | 19,1% | 0,39 |
| Menos de 1 | 116 | 10,03 | 4,85 | 6,3% | 0,17 |
| De 1 a menos de 4 | 294 | 9,03 | 4,27 | 14,3% | 0,32 |
| 4 ou mais | 278 | 7,51 | 3,57 | 30,4% | 0,58 |

Os três grupos exigem pelo menos três lutas e 30 minutos de atividade, um total de 688 atletas. Entre eles, os percentis 10, 50 e 90 foram 5,13, 8,12 e 12,07 golpes tentados por minuto. Nas tentativas de queda por 15 minutos foram 0,55, 3,12 e 8,29. Cada perfil tem o mesmo peso nos percentis. Na tabela, quem lutou mais tempo contribui mais para as taxas.

No conjunto completo, houve 3,90 tentativas de queda por 15 minutos. Das tentativas de golpe, 76,3% miraram a cabeça, 14,4% o corpo e 9,4% as pernas. Quanto à posição, foram 87,6% à distância, 6,2% no clinch e 6,2% no chão. O arredondamento pode levar a uma soma diferente de 100%. Os métodos incluíram 1.280 decisões, 799 KO/TKO, 18 interrupções médicas classificadas separadamente e 447 finalizações.

## Aplicação ao jogo

Os dados orientaram a diferença de ritmo entre quem troca golpes e quem passa tempo em disputa de posição. Eles também motivaram a pausa após uma entrada frustrada. O tempo dessa pausa, a leitura do rival e a reação a um bloqueio são decisões de design. Essas médias não demonstram que uma ação causa a outra. O número de golpes significativos é uma aproximação para o repertório do simulador, que usa critérios próprios para registrar golpes e quedas.

[Estilos e testes](ESTILOS_MMA.md) descreve os confrontos controlados de 77 kg e as diferenças que ainda existem. [Geração de atletas](GERACAO_MMA.md) detalha o recorte de 2.550 lutas identificadas nas doze divisões para estimar medidas. Os dados de uma liga de elite têm aplicação limitada a amadores, categorias pequenas e organizações com outras regras.

## Reprodução

Salve os três CSVs na mesma pasta e rode `python3 tools/perfis_mma.py PASTA_DOS_CSV`. O script retira espaços externos e cruza evento, luta e round. Confere se cada round tem duas linhas e conta a duração registrada do último round. Os perfis são agrupados por grafia do nome, sujeita a homônimos e variações. Atualizações no espelho podem mudar os arquivos. Os hashes SHA-256 do levantamento estão abaixo.

```
26f83e0199b52aaa3c3b2ee2fc48b001c03518d5bbed4cb8b8bb3f59755f5b5e  ufc_event_details.csv
c6c09dc847d34088dfad8d764be534463b1cd25bfacdf1a7841b40a7613befba  ufc_fight_results.csv
78f88dd2fb475884c442d0135ad3d05e4d570caa47c3c2b3ba0205e00c9c7073  ufc_fight_stats.csv
```
