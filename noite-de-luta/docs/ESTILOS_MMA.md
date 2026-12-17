# Estilos e leitura de luta

A escola define repertório, combinações e respostas. O arquétipo traduz o que o atleta faz melhor hoje em três tendências do motor, a iniciativa, a busca de quedas e a pressão territorial. O plano do córner continua definindo o objetivo. A execução muda conforme o adversário reage.

- **Pressão e distância.** Um atleta de volume tende a retomar a troca logo depois de uma pausa curta. Quem luta de longe ganha tempo para sair da linha. O cansaço e a massa recuperada na noite da luta alongam a retomada. A simulação usa os segundos do round e registra a cadência de cada golpe na transmissão.
- **Resposta do rival.** Um contragolpe limpo faz o atacante moderar o avanço. Quando há margem no plano e mobilidade nas pernas, ele abre distância ou encurta a série seguinte. Um brigador em postura agressiva aceita mais risco.
- **Alvos e combinações.** Ao encontrar repetidamente a guarda, o atleta dá menos peso a repetir a linha bloqueada. A leitura também afeta a escolha entre sequências com a mesma abertura. Uma vez escolhida, a combinação treinada mantém sua ordem. O plano de golpes soltos impede o encaixe automático de uma série. Na improvisação, repetir de imediato a mesma técnica fica menos provável, com exceção do jab.
- **Quedas.** O atleta varia entradas reconhecidas pelo rival. Depois de uma defesa, perde interesse na repetição sem preparo. Uma transição a partir de uma combinação ou uma reação a um erro sofre menos essa penalidade. O adversário, diante da ameaça, reduz o uso de chutes e giros enquanto recupera a distância.

A memória perde força com o tempo e no intervalo. O motor descarta essas informações e os pesos de golpes ao iniciar outra luta. O cálculo ocorre com ou sem narração.

## O que serviu de referência

O levantamento de 2.577 lutas de 2021 a 2025, a partir do [espelho público do UFCStats](https://github.com/Greco1899/scrape_ufc_stats), registrou por atleta **8,52 tentativas e 4,04 acertos significativos por minuto**, além de **3,90 quedas tentadas por 15 minutos**. Entre atletas com 30 minutos ou mais e pelo menos três lutas, o grupo com menos de uma tentativa de queda por 15 minutos tentou 10,03 golpes significativos por minuto. O grupo com quatro ou mais tentou 7,51.

Essas diferenças orientaram o equilíbrio entre trocação e disputa por controle. O levantamento agrupa atletas pelo comportamento observado. Os arquétipos, os pesos de escolha e os tempos de memória são hipóteses de jogo. O registro estatístico do jogo também inclui ações como a devolução à lona após uma tentativa de levantar. Para reproduzir o levantamento, execute `python3 tools/perfis_mma.py PASTA_DOS_CSV` com os arquivos de eventos, resultados e estatísticas do espelho.

## Comparação reproduzível

```sh
godot --headless --path . --script res://tools/style_match_probe.gd -- --seed=270 --n=20
```

A sonda mede o atleta de teste em 360 lutas M77 de até três rounds. Cada uma das seis escolas enfrenta boxe, caratê e wrestling 20 vezes por rival. Os cantos se alternam. As fichas usam 180 cm, 182 cm de alcance e atributos de 67 mais a especialidade da escola. Cada confronto tem semente própria. A sonda verifica as proibições de cotovelo e repete o primeiro confronto de cada par sem narração para comparar o resultado e o estado do gerador aleatório.

| Medida | 2.6.0 | 2.7.0 |
|---|---:|---:|
| Golpes significativos tentados por minuto | 7,23 | 8,43 |
| Golpes significativos acertados por minuto | 3,54 | 4,13 |
| Quedas tentadas por 15 minutos | 7,08 | 4,71 |
| Repetição imediata da técnica, exceto jab | 4,4% | 1,3% |
| Retomada em menos de 3,2 segundos | 0,5% | 8,2% |
| Mudança de alvo após defesa com contato | 50,9% | 52,5% |

As taxas por minuto usam todo o tempo de luta. As três últimas linhas consideram as ações em pé do mesmo atleta no mesmo round. A repetição usa como denominador as continuações de série. O intervalo compara lances em tempos distintos, excluindo golpes internos à combinação. A mudança de alvo observa a primeira tentativa após bloqueio, cobertura, desvio com a mão ou defesa com a canela.

| Escola na 2.7.0 | Tentativas/min | Quedas tentadas/15 min | Jabs em pé | Chutes em pé | Contragolpes em pé |
|---|---:|---:|---:|---:|---:|
| Boxe | 10,45 | 1,43 | 39,2% | 1,0% | 15,6% |
| Muay thai | 7,47 | 5,55 | 8,1% | 39,6% | 10,1% |
| Kickboxing holandês | 9,69 | 0,15 | 18,4% | 44,6% | 8,6% |
| Caratê | 8,81 | 0,87 | 17,0% | 47,7% | 20,2% |
| Wrestling | 8,41 | 15,21 | 28,9% | 8,9% | 9,4% |
| Jiu-jítsu | 6,12 | 4,62 | 36,0% | 16,4% | 10,4% |

Cada escola tem só 60 lutas nesse ensaio. Os adversários e as proporções de estilos foram escolhidos para expor diferenças. O wrestling ainda tenta muitas quedas, com 15,21 por 15 minutos, ante 21,53 na versão anterior. A amostra de carreiras tem outra composição.

## Repetição na 3.0.0

Com os mesmos parâmetros do ensaio de 360 lutas de 77 kg, houve 8,44 tentativas de golpe e 4,17 acertos por minuto, além de 4,73 tentativas de queda por 15 minutos. O intervalo médio com um atleta exausto subiu de 4,72 para 6,38 segundos no teste de fadiga. No conjunto de referência, o UFCStats registrou 8,52 tentativas significativas, 4,04 acertos e 3,90 entradas de queda nos mesmos intervalos. O jogo ainda produz mais tentativas de queda. O critério para contar ações e a distribuição de categorias diferem entre os dois conjuntos.

No ensaio separado de 1.200 lutas em doze divisões com a semente 7, a 3.0.0 deu 20,9% de nocautes, 13,0% de nocautes técnicos, 16,2% de finalizações, 48,2% de decisões e 1,7% de empates. A proporção combinada de KO e TKO foi alta em algumas divisões, com 49% em M77 e 50% em M120. Cada divisão teve apenas cem lutas. Para avaliar diferenças pequenas é preciso testar várias sementes. O reforço de inchaço e sangue é visual e não aumenta automaticamente a chance de nocaute.

## Testes de resposta

Para isolar uma mudança, a sonda também repete 1.600 escolhas de golpe avulso à média distância com o mesmo atleta de kickboxing holandês, plano e sequência aleatória. A ameaça de queda reduz os chutes de 50,8% para 41,2%. Em outro cenário, o histórico de defesas na perna reduz as tentativas nesse alvo de 40,2% para 21,8%. Em 240 sorteios pareados de intervalo, esgotar um dos atletas aumenta a pausa média entre ações em pé de 4,72 para 6,38 segundos. Esses são cenários controlados do motor.

Para verificar as outras escolas, a leitura do córner e os resultados por categoria, use as sondas complementares.

```sh
godot --headless --path . --script res://tools/style_dna_probe.gd -- --seed=7 --n=60
godot --headless --path . --script res://tools/plan_read_probe.gd
godot --headless --path . --script res://tools/fight_soak.gd -- --seed=7 --n=100
```

Com a semente 7, a verificação de escolas M77 passou em 54 de 54 marcas. A sonda de resultados, com os atletas do gerador e 100 confrontos por categoria, registrou 400 nocautes ou nocautes técnicos em 1.200 lutas (33,3%), 18,2% de finalizações, 46,8% de decisões e 1,7% de empates. A variação entre categorias é grande. Em 77, 84 e 93 kg masculinos, os nocautes e nocautes técnicos ficaram em 44%, 50% e 55%, acima do recorte histórico. No pesado ficaram em 47%. A sonda reúne pares com nível próximo e muda a sequência de atletas conforme cada luta consome sorteios. A comparação entre versões com fichas e sementes pareadas fica a cargo de `style_match_probe.gd`.
