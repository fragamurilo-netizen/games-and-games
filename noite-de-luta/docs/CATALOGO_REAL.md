# Arquivo factual de atletas e equipes

O catálogo do Cage Pulse 3.49 usa o recorte de 19 de dezembro de 2026. A História e a ficha do atleta abrem a consulta tanto no modo empresário quanto na presidência. O arquivo de confrontos, com perfis navegáveis e favoritos, está descrito em [Arquivo do MMA](ARQUIVO_MMA.md).

## Cobertura da revisão 3.49

O catálogo tem 284 fichas, das quais 63 têm revisão factual. O jogo consegue ligar 50 dessas 63 pessoas a referências históricas ou UFCStats. As outras 13 permanecem disponíveis para consulta. A revisão cobre 14 das 41 equipes canônicas e registra 123 fontes.

| Situação documentada | Pessoas |
| --- | ---: |
| Aposentadoria do MMA | 55 |
| Atividade documentada | 4 |
| Inatividade na promoção | 3 |
| Memorial | 1 |

A saída de uma promoção, por si só, deixa a situação no MMA em aberto. Anderson Silva tem registro de inatividade na promoção e Chael Sonnen tem aposentadoria documentada. Ambos aparecem com os IDs históricos e UFCStats originais. As datas e os textos das fontes delimitam cada conclusão. Resultados de boxe, treinos isolados e anúncios de lutas futuras exigem interpretação separada.

## Evolução dos dados

| Etapa | Fichas revisadas acumuladas | Equipes revisadas acumuladas |
| --- | ---: | ---: |
| Primeiro corte | 15 | 4 |
| [Segunda coorte](CATALOGO_COORTE_NOITE_20261219.md) | 26 | 10 |
| [Triagem de aposentadorias](CATALOGO_TRIAGEM_20261219.md) | 49 | 10 |
| Perfis oficiais | 54 | 12 |
| [Veteranos](CATALOGO_VETERANOS_20261219.md) | 58 | 13 |
| [Rizin](CATALOGO_RIZIN_20261219.md) | 61 | 14 |
| Revisão 3.49 com Silva e Sonnen | 63 | 14 |

A terceira coorte identificou 23 lacunas factuais. Quinze tinham ID histórico, seis apareciam no Scout ou nos perfis das ligas e duas não constavam como entidades nas entradas daquela triagem. Os relatórios históricos descrevem o elenco da época.

## Identidades e pendências

O auditor reúne dados de lendas, aposentadorias, elencos e perfis. Um nome igual pode apontar para entidades distintas. O relatório em `tools/catalogo_real/identidade_pendencias.json` conserva as linhas candidatas para revisão.

| Medida do auditor | Base histórica | Revisão 3.49 |
| --- | ---: | ---: |
| Linhas de entrada | 3.007 | 3.369 |
| Chaves de nome | 2.076 | 2.410 |
| Grupos recorrentes | 886 | 905 |
| Grupos com referência compartilhada | 734 | 747 |
| Grupos ligados apenas pelo nome | 145 | 150 |
| Divergências de ID ou ano | 7 | 8 |
| Referências com grafias diferentes | 10 | 10 |

Magomed Magomedov é o oitavo grupo com divergência de ano. As linhas de 1991 e 1995 permanecem separadas. Os outros sete grupos têm análise em `tools/catalogo_real/triagem_20261219.json`. O gerador do catálogo usa uma normalização própria e conta 2.421 chaves na versão atual, incluindo 2.358 sem revisão. Essas contagens servem para medir cobertura entre fontes. Elas não medem o número de pessoas únicas no save.

## Reproduzir a auditoria offline

Execute na pasta `noite-de-luta`, com Python 3 sem a opção de otimização `-O`. Os comandos de conferência leem os dados em disco e preservam o save e as fontes do jogo.

```sh
python3 tools/catalogo_build.py --check
python3 tools/catalogo_audit.py --check
python3 tools/catalogo_cohort_check.py
python3 tools/catalogo_triagem_check.py
python3 tools/catalogo_oficial_check.py
python3 tools/catalogo_veteranos_check.py
python3 tools/catalogo_rizin_check.py
```

A revisão histórica `8d31d2d2bb5d6468343591ddffc7fd99c039e3b9` contém os arquivos que correspondem aos hashes dos cinco manifestos originais. O verificador lê esses objetos do Git sem trocar a branch. Em uma cópia sem histórico, exporte a base a partir de um clone que contenha essa revisão. Na raiz desse clone, use os comandos abaixo e mantenha a variável de ambiente ao executar as verificações na cópia atual.

```sh
base=$(mktemp -d)
git archive 8d31d2d2bb5d6468343591ddffc7fd99c039e3b9 noite-de-luta/data/world noite-de-luta/tools/catalogo_real noite-de-luta/tools/historia_real noite-de-luta/scripts/systems/real_catalog.gd | tar -x -C "$base"
export CATALOGO_348="$base/noite-de-luta"
```

Cada manifesto define quais registros existiam antes da respectiva etapa e quais ela acrescentou. O verificador exige que a saída de uma etapa corresponda exatamente à entrada da próxima. Compara as 61 fichas e 14 equipes resultantes com a base histórica, depois valida as duas fichas e seis fontes adicionais da revisão 3.49. O arquivo `tools/catalogo_real/revisao_349.json` fixa os hashes atuais e as adições permitidas. Uma mudança intencional pede uma revisão documentada dos dados e das expectativas. Preserve os manifestos dos cortes anteriores.

A triagem recalcula os grupos de identidade das duas bases usando o mesmo algoritmo e confere os vínculos das 23 fichas nas duas versões. Uma base ausente, uma mudança de hash ou uma alteração no conjunto de chaves interrompe a verificação.

## Uso na carreira

A fonte `tools/catalogo_real/revisados.json` guarda o identificador canônico de cada pessoa, referências externas, fontes e datas de conferência. A marca `verified` cobre os fatos revisados. Os atributos simulados, as relações pessoais geradas e as datas herdadas podem exigir verificação própria.

Os vínculos de equipe, academia e camp são independentes. Fighting Nerds e Freestyle MMA aparecem em fases diferentes da carreira de Maurício Ruffy. José Aldo conserva a mesma identidade durante as aposentadorias e o retorno. A ficha memorial de Kevin Randleman impede a marcação de lutas. A consulta ao catálogo preserva os contratos, as decisões do jogador e os identificadores do save.
