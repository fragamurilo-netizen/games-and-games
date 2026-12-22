# Perfis esportivos de MMA

A criação das carreiras Real e Espelho passa pela mesma leitura esportiva. O jogo guarda a contagem de combates, os anos, os desfechos e as técnicas recorrentes em `Fighter.vida.amostra_mma`. A transformação dos nomes ocorre depois disso. O resumo não guarda nomes de rivais, ligas ou eventos. As fichas de carreiras anteriores podem consultar as lutas existentes sem alterar os atributos do save.

## O que o jogo observa

| Código interno | Material usado | Limite |
| --- | --- | --- |
| 0 | Cartel, medidas e campos escritos no elenco | Sem lutas datadas, não se atribui uma série de resultados |
| 1 | UFCStats em `lutas_ufc.json` e `perfis_ufc.json` | Lutas de UFC e estatísticas de golpes por posição, vinculadas por ID |
| 2 | ESPN em `lutas_ligas.json` | Histórico por identidade da liga, às vezes parcial |
| 3 | Sherdog em `carreiras.json` (desde a 3.67) e em `lutas_ligas.json` | A carreira inteira, da estreia à última luta, com o UFCStats por cima nas noites de UFC |
| 4 | Últimos resultados da ficha de `ufc_ativos.json` | Somente na ausência das lutas do UFCStats |
| 5 | Sherdog em `arquivo_mma.json` | Veteranos e lendas identificados pela chave do arquivo histórico |

Os totais de métodos de vitória do ONE em `perfis_ligas.json` usam o número de vitórias do próprio ONE. Entram quando a série tem mais vitórias observadas e o elenco não especifica o método. Nunca se adicionam esses totais aos de outra organização. Um homônimo com chave própria é excluído dessa busca por nome.

A descrição da ficha cita técnicas que encerraram duas ou mais vitórias com detalhe identificável. Um resultado que informa somente socos não permite escolher entre jab e cruzado. Lesões, cortes médicos, desistências no córner e desclassificações não indicam potência. Reencontros só contam com identificador do adversário. Empates e lutas sem resultado ficam separados de vitórias e derrotas.

## O que o jogo calcula

Desde a 3.67 esta conta vale para quem não tem ficha refinada (elenco importado e mexido, atleta sem carreira encontrada). Os outros 2.133 chegam com nível, atributos, artes e traços prontos em `atletas_refino.json`, descritos em [ATLETAS_REFINO.md](ATLETAS_REFINO.md).

A leitura combina a escola, a ficha de atributos já existente, os últimos dez resultados e os padrões observados durante a carreira. O ajuste novo considera experiência, decisões, desempenho em confrontos longos, formas de derrota e armas recorrentes. Uma amostra de controle equivalente a cinco resultados modera os desvios de frequência. Para golpes por posição, a referência é de 220 acertos. O ajuste novo fica limitado a quatro pontos por atributo antes da leitura de forma recente e do equilíbrio da escola. Os parâmetros são decisões de design, sem pretensão de medir habilidade real com precisão clínica.

Uma segunda arte inferida das vitórias requer seis lutas, quatro vitórias e evidência repetida de uma técnica. Ela orienta as decisões do simulador. O cálculo usa somente os registros da ficha e as lutas observadas, sem realimentar as notas com métodos estimados pelo próprio jogo. Um nocaute no chão não implica que o vencedor tenha aplicado uma queda. A entrada escrita pelo jogador, mesmo uma segunda escola vazia, prevalece.

## Verificação

```sh
godot --headless --script res://tools/mma_evidence_test.gd -- --espelho
godot --headless --script res://tools/real_world_test.gd -- --semanas=1
```

O primeiro teste agrupa por organização e sexo, compara perfis entre as duas modalidades, verifica gravação, proteção de edições e o efeito de amostras pequenas. O segundo percorre a abertura da carreira, as duas funções do jogador, a primeira distribuição de cinturões e a abertura de uma carreira clássica. Não há mudanças nos arquivos de elencos e resultados.

### Mercado e movimentação semanal

```sh
godot --headless --script res://tools/ufc_start_probe.gd
godot --headless --script res://tools/ufc_card_probe.gd
godot --headless --script res://tools/ufc_contract_probe.gd
godot --headless --script res://tools/ranking_probe.gd -- --semanas=26 --exemplos=0
godot --headless --script res://tools/cinturoes_probe.gd -- --semanas=26
```

O radar de contratações do UFC exige uma vitória na última luta. O título continental mantém o bônus na avaliação e dispensa o mínimo de cartel. A verificação inclui o mesmo campeão com sequência negativa, neutra e positiva, além de testar a dispensa e o retorno ao elenco.

A medição do ranking compara duas posições de 1 a 15 na mesma divisão, antes e depois de cada semana. Uma vitória do 10º sobre o 4º que leve o vencedor à 6ª posição soma quatro lugares. Quem estava fora e apareceu em 6º entra na contagem de estreias ou retornos. As saídas e mudanças de campeão também têm contagens próprias. Sem luta, a média usa a distância absoluta entre as posições. A verificação dos cinturões lê cada nova publicação uma vez, inclusive quando a data muda durante a simulação da semana.

### Medição na semente 2027

As duas carreiras produziram perfis esportivos idênticos para 2.398 pessoas, com o mesmo estado do gerador aleatório. Foram 2.179 nomes de elenco e 219 do arquivo histórico. Houve 2.398 combinações distintas das 18 notas arredondadas, 483 atletas com uma técnica identificada em duas ou mais vitórias e 1.641 descrições individuais de padrões de vitória. O teste verifica diferenças, sem forçar unicidade por sorteio.

| Grupo | Atletas | Com lutas datadas | Resultados individuais | Técnica repetida |
| --- | ---: | ---: | ---: | ---: |
| UFC masculino | 590 | 567 | 4.678 | 86 |
| UFC feminino | 114 | 111 | 982 | 19 |
| PFL masculino | 225 | 193 | 3.235 | 90 |
| PFL feminino | 26 | 25 | 366 | 8 |
| ONE masculino | 60 | 25 | 436 | 11 |
| ONE feminino | 11 | 7 | 77 | 1 |
| Regionais masculinos | 1.048 | 502 | 6.150 | 118 |
| Regionais femininos | 72 | 46 | 389 | 6 |
| Promessas masculinas | 30 | 0 | 0 | 0 |
| Promessas femininas | 3 | 0 | 0 | 0 |
| Arquivo masculino | 188 | 188 | 6.704 | 127 |
| Arquivo feminino | 31 | 31 | 677 | 17 |
| Total | 2.398 | 1.695 | 23.694 | 483 |

A divisão da tabela representa o grupo de origem no jogo. O conjunto do UFC inclui inativos, e os grupos regionais incluem atletas fora de contrato. O mesmo confronto pode aparecer em duas fichas. Os 703 perfis sem lutas datadas conservam as informações disponíveis na ficha de entrada. Os históricos não são necessariamente completos. Apenas as linhas individuais confirmadas entram nas novas descrições da trajetória.
