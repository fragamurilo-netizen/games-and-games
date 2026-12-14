# Mundo real na versão 1.99.0

## Elenco de 14 de dezembro de 2026

A lista de início de carreira em `data/world/mundo_real.json` preserva os 241 nomes e a ordem da versão anterior. A ampliação acrescenta 427 atletas às 11 categorias que já tinham elenco real. São 668 no total, além de 72 nomes da história. O jogo usa as vagas existentes de profissionais e mantém os campeões do elenco. Uma carreira já iniciada mantém os seus atletas. Um elenco importado continua a prevalecer sobre o arquivo do jogo.

A [lista de atletas do UFC na Wikipédia, revisão de 13 de dezembro](https://en.wikipedia.org/w/index.php?oldid=1391240526) serviu de referência para localizar os novos nomes, categorias, países representados, nascimentos e cartéis. Conferimos as entradas com o [diretório oficial](https://www.ufc.com.br/athletes) e as fichas individuais do UFC Brasil. O campo `ufc` indica o final do endereço `https://www.ufc.com.br/athlete/<ufc>`. O cruzamento com o [card do UFC 335](https://www.ufc.com.br/event/ufc-335) cobre os 26 participantes. Junior Tafa tem dois endereços oficiais, `junior-tafa` e `shiyunia-tafua`.

O elenco é uma interpretação para o jogo. O estado dos contratos, países representados, medidas e cartéis pode divergir entre fontes. Os nomes novos estão ordenados por uma combinação aproximada de aproveitamento no UFC, experiência e cartel profissional. Essa ordem não representa um ranking oficial. Quando disponíveis, estilo, equipe cadastrada, cidade, altura e alcance usam informações das fichas. As especialidades do UFC foram agrupadas nas artes disponíveis no jogo. O jogo preenche os campos sem dados, inclusive com equipes fictícias quando faltam vínculos seguros. O campo opcional `sem_resultado` distingue lutas anuladas de empates.

## Amostras estatísticas

A revisão [9622cb8 do espelho dos CSVs do UFCStats](https://github.com/Greco1899/scrape_ufc_stats/tree/9622cb8390d6ea4c33bce1b8a04139c9b72f220d) cobre os combates até 5 de dezembro de 2026. O arquivo contém 663 vínculos com ficha individual e 645 amostras válidas, somando 5.541 participações. Um confronto pode contribuir para a amostra dos dois atletas. A opção de deixar uma amostra vazia evita misturar homônimos ou deduzir números de lutas incompletas. A ausência de amostra não significa que a pessoa nunca lutou.

Para conferir a geração, execute `python3 tools/ufc_sample.py PASTA_DOS_CSVS` na raiz do jogo com os arquivos `ufc_fighter_tott.csv`, `ufc_event_details.csv`, `ufc_fight_results.csv` e `ufc_fight_stats.csv` da revisão indicada. O comando regrava o elenco e a amostra, preservando medidas e datas conferidas.

## Fotos opcionais no aparelho

Em `data/world/fotos_ufc.json` há 723 caminhos individuais distintos, conferidos pelo nome no cabeçalho e pelo campo de retrato da página correspondente. São 668 atletas do elenco e 55 da história. Há 16 fichas históricas sem uma imagem individual segura e uma ficha indisponível na consulta, a de Junior dos Santos. A validação se refere aos endereços e metadados da ficha. O site pode alterar imagens, bloquear downloads ou retirar fichas.

O repositório não incorpora essas fotos. Em **Opções → Mundo real**, o jogador pode pedir as imagens que faltam. A fila começa pelos campeões e alterna as categorias. As fotos ficam em `user://fotos_reais/`. Uma imagem escolhida na galeria durante o download tem prioridade. O botão **Foto** da ficha permite reenquadrar a foto e voltar ao desenho. As ilustrações sem foto usam ajustes locais ou um desenho provisório individual. O retrato fotográfico é estático e fica separado do boneco da luta.

Para conferir sem acessar a rede, rode `tools/real_world_test.gd` e `tools/real_photos_test.gd` no Godot com um diretório de dados de teste. A segunda verificação cria e apaga fotos sintéticas nesse diretório.
