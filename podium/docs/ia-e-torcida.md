# Futebol de campo no Podium 2.2

## O que o time vê

O portador avalia a aproximação do marcador nos próximos 0,29 s. O passe considera o lugar em que o companheiro deve receber, o tempo de rolagem com o atrito do campo e a chegada do defensor ao mesmo ponto. A conta reaproveita `FootballRead.pass_target`, `FootballRead.arrival` e `TeamSport.ground_pass`. A previsão de chegada do marcador fica limitada a 1,65 s de voo da bola na avaliação da opção. A execução do passe continua no motor da partida.

O meia pode preferir o apoio que tem superioridade numérica perto da bola. O ponta corta em direção ao gol se o corredor estiver livre. O chute perde prioridade de costas para a meta ou se um companheiro está em condição melhor. O deslocamento do goleiro pesa a favor da finalização.

`Tatica.pensa` atende o adversário e o robô que joga pelos botões. O perfil lido de `Rival` considera o estilo competitivo e o temperamento da ficha. A confiança, a experiência, a visão, a frieza, o desgaste e a pressão no fim de jogo afetam quanto o atleta arrisca e por quanto tempo espera. Quem sai deixa sua vaga, mas o substituto toma decisões com o próprio perfil.

## O que o técnico muda

`Tatica.start_match` cria um `football_strategy.gd` por comissão usando o técnico gerado para a seleção. Cada comissão guarda por onde o rival entra no último terço, uma observação por ataque. Quando um corredor se repete, a cobertura se desloca para aquele lado. Uma sequência no lado oposto reduz o peso da leitura antiga. A memória sobrevive a reposições, gols e intervalo. O confronto seguinte começa sem esse histórico.

A revisão coletiva ocorre a cada 0,40 s, nas trocas de posse e quando surge uma nova observação. O número de atacantes centrais influencia a compactação. Fôlego, expulsões, tempo, placar e perfil do técnico alteram a pressão, a altura da linha e a frequência dos botes. A formação e a amplitude escolhidas pela pessoa continuam em vigor.

## Como a arquibancada responde

`Stage.nations` escolhe os dois países do confronto para a torcida do campo. Na mudança de adversário, `Stage.football_stands` atualiza camisas, bandeiras de mão e faixas no guarda-corpo. Os mastros de delegações continuam mostrando as cores de vários países.

A proximidade da bola ao gol de ataque move o volume da plateia e a agitação dos espectadores. O efeito é maior no fim de jogo equilibrado e diminui no preparo dos pênaltis. A bola na trave mobiliza os dois lados. Em gols e defesas, a torcida favorecida reage por setor enquanto parte da torcida rival se inclina e recolhe os braços. A reação usa a mesma escolha de país que colore a camisa em `crowd.gdshader`. Os oito materiais compartilhados recebem o sinal apenas quando ele muda. As instâncias, as poses e as gravações de som já existiam.

## Como conferir

```sh
bash tools/run.sh football_strategy_test
TMO=300 bash tools/run.sh football_strategy_test --matches
bash tools/run.sh football_crowd_test
```

O primeiro teste repete os cenários nos dois sentidos de ataque. Com `--matches`, o robô completa dois amistosos de duração rápida a 60 passos por segundo. A medição de tempo cobre a escolha do portador em `Tatica.pensa`. A verificação de ações identifica valores desconhecidos, passes incompletos no protocolo e alvos inválidos, ocupados, expulsos ou do outro time. Um passe interceptado em campo não caracteriza erro de protocolo. A contagem de chutes e defesas exclui o desempate por pênaltis.

Na primeira integração, os dois amistosos chegaram aos pênaltis sem uma única decisão de finalizar com bola rolando. A revisão passou a valorizar o avanço que deixa o time mais perto da meta, preservar a condução em corredor aberto e permitir a diagonal da ponta. A revisão de recepção também preserva o pique quando a enfiada segue na mesma direção do atleta, mesmo com distância lateral zero. O atleta reduz a velocidade quando se aproxima do alvo livre. A rodada com essa correção no Godot 4.7.2 para Windows concluiu 32 verificações sem falhas e registrou 291 decisões, todas válidas segundo os critérios acima.

| Amistoso e semente | Placar | Chutes | Defesas | Decisões | Tempo médio | P95 |
| --- | --- | --- | --- | --- | --- | --- |
| Brasil 4-3-3 × Egito 5-4-1, masculino, 13 | 0 × 0, pênaltis 3 × 4 | 3 × 0 | 0 × 1 | 148 | 1,655 ms | 2,286 ms |
| França 3-5-2 × Espanha 4-2-3-1, feminino, 57 | 0 × 0, pênaltis 3 × 4 | 1 × 0 | 0 × 1 | 143 | 1,663 ms | 4,136 ms |

O tempo inclui a concorrência de outros processos de teste no computador. Os amistosos rodaram sem desenho, com `Cast.stub` e sem o banco automático de substituições. A troca de perfil foi exercitada separadamente no teste de cenário. Houve poucas finalizações em duas partidas curtas. São necessários jogos mais longos e mais sementes para avaliar o equilíbrio entre ataque e defesa.

O teste da arquibancada verificou 29 condições sem falhas, entre elas a troca do adversário e de suas bandeiras, os oito materiais, a reação por lado, a tensão em lances decisivos e a preservação do gerador aleatório da partida. O teste mede as entradas de animação e som. A aparência em movimento e a mixagem no estádio ainda exigem avaliação com imagem e áudio.
