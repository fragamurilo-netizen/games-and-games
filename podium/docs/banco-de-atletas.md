# Consultar o atlas do PODIUM em SQLite

O banco é uma cópia para consulta das fichas fictícias que o jogo exporta. O conversor lê o NDJSON linha por linha, sem sortear novos atletas. Alterações no SQLite não modificam os Jogos nem o arquivo salvo. Só a conversão requer Python 3 com o módulo padrão `sqlite3`. O jogo continua independente dessa ferramenta.

## Gerar o arquivo

Na raiz de `podium`, o exportador `tools/atlas_test.gd` usa o elenco da edição de referência. Se precisar gerar o NDJSON, defina `$godot` com o caminho do Godot 4.7.2 e execute no projeto já importado.

```powershell
New-Item -ItemType Directory -Force build | Out-Null
& $godot --headless --path . -- --tool=atlas_test --out=res://build/atlas.ndjson
```

Depois de a exportação terminar, converta o arquivo com Python.

```powershell
python tools/atlas_sqlite.py --out build/Podium-2028.sqlite build/atlas.ndjson
```

Para dividir a exportação, acrescente `--start=0 --end=83` na primeira chamada ao Godot e `--start=83 --end=166` na segunda, com arquivos de saída distintos. O limite final de cada trecho fica de fora. Para combinar as partes em PowerShell, selecione os arquivos da mesma geração.

```powershell
$partes = (Get-ChildItem -File build/atlas-*.ndjson | Sort-Object Name).FullName
python tools/atlas_sqlite.py --out build/Podium-2028.sqlite @partes
```

Cada linha contém uma ficha JSON completa em UTF-8. O programa compara os códigos com `data/paises.json` e `data/esportes.json`. A versão completa exige ao menos um atleta para cada uma das **34.196 combinações** de 206 delegações e 166 provas. Um time pode fornecer vários atletas para a mesma combinação. Um ID duplicado interrompe a conversão, mesmo quando o nome é igual.

A importação usa uma transação num arquivo temporário ao lado do destino. A troca do arquivo só ocorre após as verificações de cobertura, chaves estrangeiras e integridade. Em caso de erro nos dados, confira a parte e a linha indicadas no terminal. Para validar um trecho, use `--parcial` com uma saída separada, como `build/amostra.sqlite`. Essa opção permite faltar combinações e mantém as demais verificações.

## Como ler as fichas

| Tabela | Conteúdo |
| --- | --- |
| `paises` | Código e nome da delegação |
| `provas` | Modalidade, nome da prova e unidade da marca. Com `menor = 1`, um valor menor é melhor |
| `atletas` | Uma ficha por ID do atlas, com nome, delegação, prova, clube, biografia, características e melhor marca |
| `clubes` | Pares de país e nome do clube, mantendo separados os homônimos de países diferentes |
| `atributos` | Uma linha por atleta e atributo da modalidade, com o valor exportado |
| `historico` | Eventos da carreira, com ano, descrição, medalha, categoria e posição na sequência original |
| `recordes` | Uma referência mundial e uma dos Jogos por prova, quando disponíveis, e até uma nacional por prova e país |

O campo `nome` mantém a grafia original. A chave `nome_busca` facilita buscas por prefixo em minúsculas sem acentos. Em `historico`, medalha 1 significa ouro, 2 prata, 3 bronze e 0 sem medalha. Conforme `Historico._linha`, a categoria ordena eventos dentro do ano. Os demais eventos têm peso 0, o Mundial adulto tem peso 1 e os Jogos têm peso 2. O Mundial júnior entra no grupo 0. A coluna `ordem` começa em zero e preserva a sequência original inclusive nos empates.

A melhor marca da ficha usa o texto formatado pelo jogo. A marca vazia e o ano zero ficam como `NULL`. Os recordes usam valores numéricos. A referência nacional pode ser uma estimativa do jogo, identificada por `estimado = 1`. Registros mundiais e dos Jogos têm `pais` nulo. Um recorde ausente não gera linha, e um recorde sem ano mantém `ano` nulo. A base não atribui um recorde ao atleta só porque apareceu na exportação da sua ficha.

## Consultas

Em um leitor de SQLite, procure atletas pelo prefixo do nome.

```sql
SELECT id, nome, pais, prova_id, clube
FROM atletas
WHERE nome_busca LIKE 'jo%'
ORDER BY nome_busca LIMIT 20;
```

Consulte a seleção brasileira de futebol masculino e seus clubes.

```sql
SELECT a.nome, a.funcao, a.clube, p.prova, a.forca
FROM atletas AS a JOIN provas AS p ON p.id = a.prova_id
WHERE a.pais = 'BRA' AND a.prova_id = 'fut_m'
ORDER BY a.funcao, a.nome;
```

Veja o histórico de uma ficha. Use o ID retornado pela busca.

```sql
SELECT ano, descricao, medalha, categoria
FROM historico WHERE atleta_id = 'BRA:fut_m:0'
ORDER BY ordem;
```

Compare as referências dos 100 m com a brasileira.

```sql
SELECT r.tipo, r.pais, r.valor, p.unidade, r.ano, r.estimado
FROM recordes AS r JOIN provas AS p ON p.id = r.prova_id
WHERE r.prova_id = '100m' AND (r.pais IS NULL OR r.pais = 'BRA')
ORDER BY r.valor;
```

Confira a cobertura sem contar cada integrante de um time como uma prova diferente.

```sql
SELECT count(*) AS combinacoes
FROM (SELECT DISTINCT pais, prova_id FROM atletas);
```
