# Uniformes de luta do UFC

A [tabela de conferência](INDUMENTARIA_UFC.tsv) relaciona cada uma das 706 chaves de `ufc_ativos.json` ao [conjunto do jogo](../data/world/indumentaria_ufc.json). Abra o TSV em UTF-8 com tabulação entre as colunas. A consulta em 20/12/2026 usou as páginas de [atletas do UFC](https://www.ufc.com.br/athletes/all) e o [catálogo da Venum](https://www.venum.com/products.json?limit=250&page=1). A planilha traz as páginas individuais, o endereço da foto consultada e, quando disponível, o nome e a página do produto.

## Cobertura

| Grupo | Pessoas | Cor pela foto | Cor pela coleção | Cor de reserva | Corte indicado pela coleção | Corte adaptado |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Em atividade | 685 | 452 | 30 | 203 | 28 | 657 |
| Das quais nas divisões femininas | 106 | 63 | 3 | 40 | 2 | 104 |
| Fora da lista ativa | 21 | 15 | 0 | 6 | 0 | 21 |
| Total | 706 | 467 | 30 | 209 | 28 | 678 |

A foto deixa ver a cor em 475 dos 685 perfis ativos. Há também 31 peças de coleção nominal. As duas fontes se sobrepõem. Para 30 atletas, o conjunto de luta da coleção define a cor pessoal. Para Alex Pereira, a foto de referência e o [perfil do UFC](https://www.ufc.com.br/athlete/alex-pereira) mostram amarelo. A [segunda edição vermelha](https://www.venum.com/products/ufc-unrivaled-by-venum-alex-pereira-2-0-men-s-fightshort-red) orienta só o corte vale-tudo. Uma peça vendida com o nome do atleta identifica uma opção de uniforme. A frequência de uso e a roupa do último evento podem variar.

Quando a imagem termina no cós ou a roupa de treino impede a leitura, a planilha registra `-` em `leitura_foto`. A primeira letra das leituras indica a cor aproximada. A segunda identifica um motivo próximo no repertório gráfico do jogo.

| Código | Cor | RGB | Código | Cor | RGB |
| --- | --- | --- | --- | --- | --- |
| K | Preto | 181921 | W | Branco | eeeff3 |
| B | Azul | 075396 | R | Vermelho | ce1329 |
| G | Verde | 12623c | Y | Amarelo | ffd109 |
| V | Vinho | 81112e | N | Marinho | 192953 |
| P | Rosa | ed468a | Q | Roxo | 53247f |
| A | Cinza | 737985 | O | Laranja | f37921 |
| T | Turquesa | 087c85 | | | |

Os motivos são liso ou sem ornamento equivalente (`v`), escamas (`s`), asa (`a`), ondas (`w`), corte diagonal (`d`), garras (`f`) e horizonte (`h`). Os índices finais obedecem a `Wardrobe.PRINTS`. Cores de acabamento, tintas, motivos, tecidos e formas são aproximações próprias do jogo. O pacote de uniformes inclui somente dados. Nenhuma imagem comercial ou marca gráfica foi reproduzida.

## Como os conjuntos foram definidos

- Quando o título do produto especifica Vale Tudo, Short Fit ou Long Fit, aplica-se o molde correspondente, de índice 6, 1 ou 3 em `Wardrobe.CUTS`. Os produtos de Charles Oliveira, Zhang Weili e Justin Gaethje sem corte específico usam o molde médio 0. As fotografias de perfil, em geral cortadas na cintura, só orientam a paleta e o motivo.
- Nos demais casos, a chave do perfil fixa a variação sem consumir sorteios da carreira. A tabela usa o inteiro hexadecimal dos primeiros oito dígitos do SHA-256 da chave em UTF-8, módulo o tamanho da lista. Para cores de reserva, a sequência é K, W, B, R. Para os cortes femininos, a sequência é 1, 2, 2, 6, 1, 2. As escolas de luta agarrada usam 6, 6, 1, 3. As outras usam 0, 1, 7, 3, 1, 6, 1. Esses valores representam escolhas de design.
- No Editor e na carreira, o campeão da categoria veste acabamento dourado. A versão preta é o padrão. As fotos com cinturão de Ciryl Gane, Joshua Van, Islam Makhachev e Alexander Volkanovski orientam os tons vinho, vermelho, branco e verde. A roupa pessoal volta quando o cinturão muda de mãos. Na luta, a fita é vermelha ou azul conforme o canto. A regra de contraste do palco continua separando os adversários.
- `Wardrobe.fight_kit` resolve o conjunto para ficha, retrato e palcos sem gravar no atleta. Ajustes de cor, corte, estampa, tinta, tecido, espessura e uniforme de título continuam disponíveis. Oito figuras tinham conjuntos preliminares incorporados a `mundo_real.json`. O resolvedor só desconsidera os conjuntos que ainda coincidam integralmente com as nove posições de `LEGACY` em `ufc_fightwear.gd` e não tenham banco de roupas salvo. Uma alteração em qualquer dessas posições mantém a seleção do jogador.
- A consulta exige o marcador `vida.real`, exclui o espelho e atletas vinculados a outras organizações. No início, 19 ex-UFC podem exibir a peça de arquivo. Os dois já transferidos seguem as novas organizações. A grafia usada para cruzar a tabela é a da ficha do jogo, como `weili-zhang` e `sean-omalley`.

Desde a 3.73.0, só as 30 peças de coleção usam a tinta da tabela. Nas outras a estampa sai tom sobre tom. O sobrenome e a bandeira aparecem na coxa, com letras próprias do jogo.

## Verificação

Na pasta do projeto, execute `godot --headless --script res://tools/ufc_fightwear_probe.gd`. A sonda confere os índices e as cores, abre o Editor com o mundo real selecionado, inicia uma carreira e testa controles manuais, campeões, transferências, isolamento do espelho e preservação do estado aleatório da carreira. O teste trabalha apenas com dados.
