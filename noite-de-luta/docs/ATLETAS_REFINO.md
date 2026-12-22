# A ficha esportiva de cada atleta real

Desde a 3.67.0, todo atleta real do Mundo real chega à carreira nova com a carreira inteira dele, luta a luta, e com uma ficha calculada a partir dela. Antes, 43% das lutas dos cartéis eram de verdade. Agora são 97%.

## Arquivos

| Arquivo | O que tem | Quem gera |
| --- | --- | --- |
| `data/world/carreiras.json` | 38.123 lutas de 2.133 atletas, da estreia à última, com data, adversário, método, golpe, round, tempo e evento | `tools/carreiras_montar.py` |
| `data/world/atletas_refino.json` | nível, 18 atributos, arte de formação, segunda arte, dois traços, potencial, base e repertório | `tools/atletas_refino.py` |
| `tools/atletas_curadoria.tsv` | artes e traços escritos à mão para 563 nomes conhecidos | à mão |

A chave é o `ufcstats` do atleta. Quem não tem usa a chave das ligas (`Nome|Sobrenome` ou `chave_ligas`). `RealBouts.career` abre a lista de um atleta só quando alguém olha para ela. `RealRefino` entra em `RealWorld._put`. Nenhum dos dois mexe em `mundo_real.json` nem em `elenco_regional.json`.

## Como o nível sai

Cada resultado conta contra a força de quem estava do outro lado (`tools/carreiras_forca.py`), com todas as ligas na mesma régua. Luta recente pesa mais, decisão dividida pesa quase metade. Para conferir, `--testar` prevê as lutas do UFC de 2025 e de 2026 só com o que veio antes de cada ano: acerta cerca de 63% de 1.077 lutas.

No UFC a escada de níveis de cada categoria é a de antes, e o ranking oficial decide junto com a força quem fica em cada degrau. Fora do UFC, quem tem força de UFC fica na mesma reta e o atleta do meio dos circuitos fica em 59.

## Como os atributos saem

- Quem lutou no UFC tem os números de cada luta comparados com o que aquele adversário costuma ceder ou fazer: volume, pontaria, alvo, quedas, controle, knockdowns e fôlego do terceiro round em diante.
- Todos têm a prova da carreira: como venceram e perderam, com que golpe, em que round, reação depois de derrota, lutas de cinco rounds e disputas de cinturão.
- Escola, idade, altura e envergadura completam a conta. Amostra curta pesa pouco.
- A média e a variação de cada atributo por categoria ficam as mesmas da 3.60, para não desequilibrar as lutas.

## Artes e personalidade

A arte vem, nesta ordem, do que está escrito à mão, da ficha publicada (UFC e Wikipedia), dos números e do modo de vencer, dita na arte da terra de cada um. Carreira curta fica formada no MMA. Os traços saem do que a carreira mostra em público: matador, guerreiro, frio em cinturão, estrategista, ativo o ano todo, fiel à casa. Só traços neutros ou bons saem dos dados. Os outros são só os que já estavam escritos no elenco ou na curadoria.

## O que prevalece

`atributos`, `tracos`, a dupla `estilo` e `estilo2`, medidas e base escritos no elenco vencem a ficha. No UFC, o cartel publicado no site continua valendo quando cobre a lista de lutas inteira. Onde a lista passa dele, vale a soma das lutas. Num elenco importado, só recebe a ficha quem continua igual ao do jogo nos campos esportivos. Uma carreira já aberta mantém nível, atributos e traços. O histórico dela ganha as lutas de verdade.

## Refazer

```sh
python3 tools/carreiras_baixar.py CACHE --wikidata=ARQUIVO   # continua de onde parou
python3 tools/carreiras_montar.py CACHE
python3 tools/carreiras_forca.py CACHE PASTA_DOS_CSVS --testar
python3 tools/atletas_refino.py CACHE PASTA_DOS_CSVS REFERENCIA.json --wiki=ARQUIVO --ver="Max Holloway"
python3 tools/academias_build.py
python3 tools/carreiras_test.py
```

`REFERENCIA.json` é o retrato da 3.60 gravado por `tools/atletas_dump.gd`. Dá a escada de níveis e a régua dos atributos. `tools/atletas_auditoria.py ANTES.json DEPOIS.json` compara dois retratos. O cache das páginas fica fora do repositório.

Faltam 54 atletas sem página encontrada ou com homônimo não resolvido. Eles seguem com a leitura anterior.
