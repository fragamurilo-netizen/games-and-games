# Elenco e competições do Mundo real

## Elenco de 14 de dezembro de 2026

A lista de início de carreira em `data/world/mundo_real.json` preserva os 668 nomes e a ordem da versão anterior. A ampliação acrescenta 74 atletas da PFL em oito categorias, chegando a 742 atletas na carreira e 182 nomes exclusivos do arquivo histórico. O jogo usa as vagas existentes de profissionais e mantém os campeões do elenco. Uma carreira já iniciada mantém os seus atletas. Um elenco importado continua a prevalecer sobre o arquivo do jogo.

A seleção da PFL usa os [rankings oficiais](https://pflmma.com/rankings) e a ficha individual indicada pelo campo `pfl` em `https://pflmma.com/wt-fighter/<pfl>`. As fichas fornecem o nome, o cartel, o nascimento e as medidas disponíveis. Por exemplo, veja [Dakota Ditcheva](https://pflmma.com/wt-fighter/dakota-ditcheva). Os 74 atletas começam com contrato da PFL nas carreiras novas. Os oito melhores elegíveis de cada divisão entram na chave. Os demais podem disputar lutas de apoio e substituir participantes. O nível e o estilo são estimativas de jogo. Os atletas adicionados pela PFL não recebem estatísticas de homônimos no UFC.

O arquivo reúne mais 110 fichas da [página oficial do UFC Brasil](https://www.ufc.com.br/athletes), como [Zabit Magomedsharipov](https://www.ufc.com.br/athlete/zabit-magomedsharipov). As chaves `arquivo_` em `tools/historia_real/lendas.py` usam o endereço oficial com sublinhados no lugar dos hífens. As datas, medidas e bases de luta usam UFCStats quando disponíveis. Estreia e fim delimitam a primeira e a última participação no recorte do UFC. Alguns ainda competiram em outras organizações. As fichas têm cartéis aproximados e não criam resultados nem reinados adicionais.

O vídeo fornecido serviu de referência para nove retratos da época das lutas. Entre eles estão Gustafsson e Teixeira aos 330 segundos, Johnson e Gaethje aos 1.663 e Magomedsharipov e Bochniak aos 3.663. Johnson e Gaethje recebem também ajustes no visual editável da carreira.

A [lista de atletas do UFC na Wikipédia, revisão de 13 de dezembro](https://en.wikipedia.org/w/index.php?oldid=1391240526) serviu de referência para localizar os novos nomes, categorias, países representados, nascimentos e cartéis. Conferimos as entradas com o [diretório oficial](https://www.ufc.com.br/athletes) e as fichas individuais do UFC Brasil. O campo `ufc` indica o final do endereço `https://www.ufc.com.br/athlete/<ufc>`. O cruzamento com o [card do UFC 335](https://www.ufc.com.br/event/ufc-335) cobre os 26 participantes. Junior Tafa tem dois endereços oficiais, `junior-tafa` e `shiyunia-tafua`.

O elenco é uma interpretação para o jogo. O estado dos contratos, países representados, medidas e cartéis pode divergir entre fontes. Os nomes novos estão ordenados por uma combinação aproximada de aproveitamento no UFC, experiência e cartel profissional. Essa ordem não representa um ranking oficial. Quando disponíveis, estilo, equipe cadastrada, cidade, altura e alcance usam informações das fichas. As especialidades do UFC foram agrupadas nas artes disponíveis no jogo. O jogo preenche os campos sem dados, inclusive com equipes fictícias quando faltam vínculos seguros. O campo opcional `sem_resultado` distingue lutas anuladas de empates.

## Medidas do elenco de carreira

O arquivo de início de carreira traz 742 alturas, 739 envergaduras e 740 referências de peso para 742 atletas. O recorte cobre os participantes ativos do Mundo real. Das lacunas anteriores, foram preenchidas 14 alturas e 36 envergaduras. Em outras 51 alturas e 88 envergaduras, a revisão das fontes e o arredondamento comum mudaram o número de centímetros. Os dados de uma carreira já salva continuam valendo.

| Campo | Significado |
| --- | --- |
| `altura` | Estatura em centímetros inteiros. |
| `envergadura` | Distância entre as pontas dos dedos com braços abertos, em centímetros. |
| `peso_ficha` | Referência de peso em kg publicada para a divisão. Em alguns casos é uma pesagem anterior. |
| `limit_kg` | Limite da divisão atual no jogo, lido de `data/world/mma.json`. |
| `peso_habitual` | Peso fora da competição, em kg. É estimado pela simulação ou editado pelo jogador. |

Exemplo de Alex Pereira nos pesados. A [ficha do UFC Brasil](https://www.ufc.com.br/athlete/alex-pereira) informa altura de 76 polegadas e envergadura de 79. O jogo mostra 193 cm e 201 cm. A [pesagem publicada no Tapology](https://www.tapology.com/fightcenter/fighters/117305-alex-pereira) era de 242,5 libras, equivalentes a 110,0 kg. O limite da divisão é 120,2 kg. O peso habitual é calculado separadamente.

As fontes consultadas em 14 de dezembro de 2026 estão em [medidas_reais.tsv](../tools/medidas_reais.tsv), com valor e unidade por campo. A coluna `ficha` completa o endereço do UFC Brasil ou da PFL acima. O identificador de UFCStats aponta para `http://ufcstats.com/fighter-details/<id_ufcstats>` e a coluna `ficha_tapology` completa `https://www.tapology.com/fightcenter/fighters/<ficha_tapology>`. A revisão dos CSVs do UFCStats é a indicada abaixo em Amostras estatísticas.

- Altura e envergadura usam primeiro a ficha do UFC ou da PFL. Na versão brasileira do UFC, os números dessas medidas são em polegadas, enquanto o peso é publicado em kg. Valores fora da faixa humana foram descartados. No caso de [Gilbert Urbina](https://www.ufc.com.br/athlete/gilbert-urbina), a marca de 175 cm divergia dos 6 pés e 3 polegadas publicados por UFCStats e Tapology. A revisão adotou 191 cm. Nas divergências sem consenso, priorizamos o valor já sustentado pelo UFCStats.
- O arquivo registra alturas em pés e polegadas convertidas primeiro para polegadas totais. Uma polegada equivale a 2,54 cm e uma libra equivale a 0,45359237 kg. A conversão usa aritmética decimal e arredonda só o resultado final, com o meio para cima, em centímetros inteiros ou décimos de kg.
- Para peso, usamos a referência em libras do UFCStats ou da PFL e, quando necessário, o valor em kg da ficha do UFC ou a última pesagem listada no Tapology. Evitamos atribuir a todos os pesados o valor genérico de 109 kg da página brasileira. Valores de outra divisão ficaram de fora. Bryce Mitchell e Nicolle Caliari estão sem peso publicado compatível com a vaga da carreira.
- A simulação estima apenas as envergaduras ausentes de Khabib Nabiev, Cam Nelson e Shoaib Yousaf. A ficha indica quais medidas são estimativas. `vida.medidas` marca altura, envergadura e peso habitual fornecidos com os bits 1, 2 e 4. `RealWorld.profile_kg` devolve zero quando o save não contém o peso da ficha.
- A importação aceita altura de 145 a 215 cm e envergadura de 15 cm abaixo a 25 cm acima da altura. [Puja Tomar](https://www.ufc.com.br/athlete/puja-tomar) tem 163 cm e 150 cm, respectivamente. O peso habitual pode ir de 87% a 120% do limite. Para pesados, o mínimo é 78%.
- O peso-pena [Anthony Romero de Los Angeles](https://www.ufc.com.br/athlete/anthony-romero-0) tem 165 cm de altura. O [perfil americano](https://www.tapology.com/fightcenter/fighters/116306-anthony-romero) informa 168 cm de envergadura. O retrato agora usa a ficha com sufixo `-0` para evitar o homônimo canadense. Fotos já salvas no aparelho permanecem intactas e podem ser atualizadas na ficha.

Execute `python3 tools/medidas_reais.py` para conferir a base sem rede. O argumento `--write` aplica ao elenco distribuído os valores da tabela, sem alterar o arquivo do jogador. Os testes `tools/real_world_test.gd` e `tools/real_photos_test.gd` cobrem a persistência, a edição, o uso de medidas parciais e os homônimos.

## Estilos editáveis e equipes

Em 250 fichas, `estilo` e `estilo2` definem a combinação inicial. Os 74 participantes da PFL e os primeiros 16 de cada uma das 11 categorias do elenco original receberam pares escolhidos para representar características esportivas. Por exemplo, Ilia Topuria combina boxe e jiu-jitsu, Kayla Harrison judô e jiu-jitsu e Dakota Ditcheva muay thai e boxe. São escolhas de simulação. A segunda arte pesa pela metade no repertório e influencia a formação dos atributos. Também cruzamos o campo Equipe das fichas do UFC com as academias já cadastradas, preenchendo 38 vínculos antes vazios.

Quando `estilo2` está ausente, o jogo compara o ritmo de golpes tentados, a parcela de ataques às pernas, o controle, as quedas e as tentativas de finalização. Exige no mínimo três lutas e 15 minutos de amostra. O cálculo em `UfcSample.complement` adiciona tempo de referência para conter valores extremos em amostras pequenas. Isso acrescentou 196 complementos de repertório. As outras 296 fichas mantêm apenas a base principal. Use `"estilo2": ""` para deixar só a base ou escolha uma das chaves em `data/world/styles.json`. As estimativas servem para o jogo e não comprovam formação formal em uma modalidade.

## Repertório individual

Cada atleta com lutas no UFC tem um repertório próprio em `data/world/repertorio_real.json`, gerado por `python3 tools/repertorio_real.py PASTA_DOS_CSVS --write` com a mesma revisão dos CSVs de Amostras estatísticas. O arquivo resume onde o atleta golpeia, de onde, em que ritmo, quanto derruba, controla e finaliza, e com que arma venceu. O jogo transforma isso em marcas de repertório, peso por golpe e por alvo, cadência, finalizações preferidas, estilo de jogo e jeito de se mover na luta 2D. São interpretações para a simulação.

O campo opcional `golpes` do elenco lista até três golpes marcantes, com as chaves do motor (por exemplo `gancho`, `chute_baixo`, `joelhada`). O primeiro vira o golpe da casa. Os 128 preenchidos foram escritos à mão a partir de lutas públicas. Quem não tinha `perfil` recebeu pontos fortes e fracos pelos percentis da amostra, com no mínimo quatro lutas, ou escritos à mão para quem não tem amostra no UFC.

## Lutas de verdade no histórico

Desde a 3.21.0, o passado de cada atleta com lutas no UFC vem de `data/world/lutas_ufc.json`, gerado por `python3 tools/lutas_ufc.py PASTA_DOS_CSVS` com a mesma revisão dos CSVs. São 5.541 lutas de 645 atletas, com data, adversário, evento, método, round e tempo. `RealBouts` entrega essas lutas a `PastFights`. O restante do cartel publicado continua sorteado em eventos regionais e continentais, sempre antes da estreia no UFC. Só quem saiu do UFC há mais de um ano ganha lutas fora depois da última no UFC. O adversário só abre ficha quando a mesma luta aparece nos dois lados, o que separa homônimos como os dois Bruno Silva. Quem segue no elenco começa o jogo com a última luta na data real. Confira com `tools/historico_real_probe.gd`.

O UFC desta edição não tem o peso-pena feminino. No Mundo real o ranking da categoria mostra só quem luta fora do UFC, sem cinturão nem disputa de título. Quem vence em sequência pode descer para o galo para entrar no UFC. `tools/transito_probe.gd` mede, em N semanas, quem entra, sai, se aposenta e troca de liga.

## Temporada e títulos

A PFL em carreiras novas usa o [formato anunciado para o World Tournament de 2025](https://pflmma.com/news/pfl-announces-2025-world-tournament). São oito categorias com até oito atletas cada, incluindo os galos e os médios. As quartas e semifinais duram até três rounds, as finais até cinco. O [bônus de campeão de US$ 500 mil](https://pflmma.com/news/pfl-announces-dates-and-locations-for-2025-world-tournament-finals) é separado das bolsas de luta. O jogo adapta o calendário e concentra as finais numa noite. Empates continuam como empates no cartel. Na chave, o jogo usa a soma dos cartões, a classificação original e, em último caso, sorteio determinístico. Carreiras anteriores mantêm o contrato da temporada com seis divisões e prêmio de US$ 1 milhão.

Na [ONE](https://www.onefc.com/martial-arts/), a defesa de título tem cinco rounds e a decisão avalia a luta inteira. O jogo reserva os campeões para as defesas, prioriza as divisões há mais tempo sem disputa e respeita um intervalo de 20 semanas. Esse intervalo é uma escolha de calendário da simulação. Os emblemas das duas ligas são desenhos originais com a sigla configurada.

## Amostras estatísticas

A revisão [9622cb8 do espelho dos CSVs do UFCStats](https://github.com/Greco1899/scrape_ufc_stats/tree/9622cb8390d6ea4c33bce1b8a04139c9b72f220d) cobre os combates até 5 de dezembro de 2026. O arquivo contém 663 vínculos com ficha individual e 645 amostras válidas, somando 5.541 participações. Um confronto pode contribuir para a amostra dos dois atletas. A opção de deixar uma amostra vazia evita misturar homônimos ou deduzir números de lutas incompletas. A ausência de amostra não significa que a pessoa nunca lutou.

Para conferir a geração, execute `python3 tools/ufc_sample.py PASTA_DOS_CSVS` na raiz do jogo com os arquivos `ufc_fighter_tott.csv`, `ufc_event_details.csv`, `ufc_fight_results.csv` e `ufc_fight_stats.csv` da revisão indicada. O comando regrava o elenco e a amostra, preservando medidas e datas conferidas.

## Fotos opcionais no aparelho

Em `data/world/fotos_ufc.json` há 833 caminhos individuais distintos, conferidos pelo nome no cabeçalho e pelo campo de retrato da página correspondente. São 668 atletas do elenco e 165 da história. Os outros 74 retratos usam a imagem de rosto das fichas oficiais em `data/world/fotos_pfl.json`, totalizando 907 endereços distintos. Há 16 fichas históricas sem uma imagem individual segura e uma ficha indisponível na consulta, a de Junior dos Santos. A validação se refere aos endereços e metadados da ficha. O site pode alterar imagens, bloquear downloads ou retirar fichas.

O repositório não incorpora essas fotos. Em **Opções → Mundo real**, o jogador pode pedir as imagens que faltam. A fila começa pelos campeões e alterna as categorias. As fotos ficam em `user://fotos_reais/`. Uma imagem escolhida na galeria durante o download tem prioridade. O botão **Foto** da ficha permite reenquadrar a foto e voltar ao desenho. As ilustrações sem foto usam ajustes locais ou um desenho provisório individual. O retrato fotográfico é estático e fica separado do boneco da luta.

Para conferir sem acessar a rede, rode `tools/real_world_test.gd` e `tools/real_photos_test.gd` no Godot com um diretório de dados de teste. A segunda verificação cria e apaga fotos sintéticas nesse diretório.
