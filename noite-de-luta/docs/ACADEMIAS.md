# Academias e carreira

O recorte de 19 de dezembro de 2026 registra 729 academias e 1.322 vínculos em 2.146 linhas dos elencos principais e regionais, mais o arquivo histórico. Há 1.019 vínculos de base, 37 associações adicionais, 9 camps e 257 registros históricos. A quantidade de fontes disponíveis varia por liga e nem todo atleta tem equipe conhecida.

Na geração de teste com semente 2027 entraram 1.013 atletas em 581 academias. O diretório inclui ainda equipes históricas e pessoas que podem ser apenas consultadas. A Fighting Nerds abre com Caio Borralho, Carlos Prates, Jean Silva, Cezary Oleksiejczuk e Natália Alves. Bruna Brasil tem vínculo no perfil. A passagem de Maurício Ruffy pela equipe e seu camp na City Kickboxing ficam separados da base Freestyle MMA.

## Evidências

O gerador cruza 460 bases registradas no UFC, 289 na ESPN, 170 no Sherdog, 63 na PFL e 22 no ONE. Outras 15 são indicações já existentes no elenco original, identificadas separadamente. Os campos internos de origem, data e URL permitem conferir cada associação. As datas se referem ao recorte e não definem quando um contrato começou.

- Perfis de [Borralho](https://www.ufc.com.br/athlete/caio-borralho), [Prates](https://www.ufc.com.br/athlete/carlos-prates), [Oleksiejczuk](https://www.ufc.com.br/athlete/cezary-oleksiejczuk) e [Brasil](https://www.ufc.com.br/athlete/bruna-brasil), além do [relato do UFC sobre a equipe](https://www.ufc.com/news/carlos-prates-right-where-he-expected-to-be-ufc-336).
- Perfis de outras ligas vinculados aos IDs da ESPN e do Sherdog ou às páginas oficiais PFL e ONE. O histórico utiliza as associações listadas em 222 de 224 perfis do Sherdog.
- Endereços de [SBG Ireland](https://www.sbgireland.com/), [Tiger Muay Thai](https://www.tigermuaythai.com/), [Soma Fight Club](https://www.somafightclub.com/), [Evolve MMA](https://evolve-mma.com/) e [Bangtao](https://www.bangtaomuaythai.com/), além das localidades já presentes nos dados de origem.

## Comportamento

Quando um perfil lista várias academias, a primeira orienta a vaga inicial do jogo e as demais ficam como associações. O catálogo editorial prevalece nas passagens documentadas. As instalações de desempenho do UFC entram como camp. Os campos de sede desconhecidos ficam vazios. A carreira usa o país do primeiro atleta como referência simulada quando precisa criar uma equipe sem sede informada. Orçamento e reputação são parâmetros de jogo.

A geração ocorre uma única vez antes das edições. Não migra saves existentes nem altera listas importadas. Transferências posteriores permanecem na carreira. No mundo espelhado, nomes alternativos são aplicados depois de resolver os vínculos, preservando os IDs e o estado do gerador.

## Reprodução

Execute na pasta do projeto com dados de usuário de teste vazios.

```sh
python3 tools/academias_build.py --check
godot --headless --script res://tools/academias_test.gd
```

O arquivo `tools/academias_historicas.json` contém as associações extraídas dos perfis arquivados. Para refazer a extração, use `python3 tools/academias_build.py --sherdog PASTA` com os HTML locais nomeados conforme o campo `path` de `arquivo_mma.json`. A geração normal e a conferência funcionam offline.
