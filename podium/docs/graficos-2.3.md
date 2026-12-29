# Imagem e transmissão na 2.3

## Câmera e iluminação

Na TV, a lente acompanha a chegada a partir dos 23 metros finais da pista e dos 11 metros finais da piscina. O operador fecha o plano se o jogador estiver isolado e abre para incluir rivais próximos nas raias laterais. A mudança é contínua, preserva a câmera do foto-finish e não adiciona tempo à prova. A câmera estável, a redução de movimento e as outras vistas preservam o enquadramento solicitado pela modalidade. O tripé estima a velocidade em função do tempo decorrido para manter a antecipação em diferentes taxas de quadros.

O tratamento anterior ao placar separa a nitidez de Natural, Transmissão e Cinema. O contraste local segue o eixo de menor variação e respeita os limites da vizinhança. TAA e FSR 2 já reúnem amostras de vários instantes e por isso recebem menos suavização espacial. A opção Sem filtro continua pulando o passe no jogo.

A luz do céu diferencia a sombra dentro das nuvens da borda iluminada. Chuva diurna em Alta ou acima amplia a fonte solar e reduz o destaque especular. A direção das gotas vem da integral da velocidade do vento. Isso evita que o deslocamento durante as rajadas cresça com o tempo da sessão. Respingos reaproveitam a mesma instância no fim da queda, com altura e duração ligadas à velocidade vertical de saída.

## Custo da cena

- As faixas do guarda-corpo são agrupadas por delegação, com uma malha subdividida para pregas e um material por lote. Ao mudar o visitante, uma troca de textura atualiza o setor.
- O público conserva as poses e as reações. O shader evita misturar pares de poses sem contribuição. As cadeiras simplificam a ferragem primeiro. Os celulares usam os limites do próprio setor com margem para girar.
- No gramado, as marcas de roda e as normais acompanham a direção de corte. A cobertura do pixel reduz o contraste à distância. As cascas em planos horizontais calculam uma estimativa conservadora da menor área de piso visível por pixel. Camadas sem folhas resolvíveis saem antes da rasterização. Em encostas e malhas arbitrárias a decisão continua por fragmento.
- Nenhum desses ajustes altera o relógio, a semente, a frequência de decisão, o resultado esportivo ou o atrito da partida.

## Validação

A ferramenta `--tool=visual23_test` monta 40 faixas para duas delegações, troca o adversário e verifica os lotes. Também ensaia a lente na chegada das duas modalidades, com e sem rivais e com redução de movimento. Em Vulkan confere largura, posição e imagens do gramado com o recorte antecipado ligado e desligado. No ensaio a 1280 × 720, as diferenças médias nas alturas de 7, 26 e 74 metros foram 0,000563, 0,000025 e zero, respectivamente, na escala de 0 a 255 do Godot. A maior diferença foi um nível por canal.

Para repetir o perfil, execute com Godot 4.7.2 em Windows, na raiz do jogo.

```powershell
& $godot --path . --rendering-driver vulkan --disable-vsync --resolution 1280x720 --audio-driver Dummy -- --tool=frame_profile --ev=fut_m --q=2 --frames=600 --warm=90 --start=8
```

Ryzen 7 5700X, RTX 3060, Forward+, qualidade Alta, escala de 100%, simulação a 60 Hz, partida 78 e semente 420. As colunas registram duas execuções do jogo durante o desenvolvimento.

| Medida | Base 2.2 | Integração 2.3 |
|---|---:|---:|
| FPS médio | 26,62 | 25,44 |
| FPS dos 1% mais lentos | 14,37 | 15,95 |
| Quadro médio, ms | 37,57 | 39,31 |
| Quadro p95, ms | 46,13 | 52,00 |
| Simulação média, ms | 16,23 | 15,95 |
| Renderização na CPU, ms | 4,82 | 4,08 |
| Renderização na GPU, ms | 23,08 | 29,40 |
| Chamadas médias | 853,64 | 843,41 |
| Primitivas médias | 3.128.700 | 3.058.172 |
| Pico de memória do Godot, MiB | 981,37 | 1.019,27 |
| Vídeo médio estimado pelo Godot, MiB | 1.643,96 | 1.648,63 |
| Texturas, MiB | 719,69 | 719,69 |

Houve processos concorrentes e a ocupação global da placa passou de 11 GB nos dois ensaios. A versão integrada inclui outras mudanças de elenco e de jogo. As contagens médias de chamadas e primitivas caíram, mas a taxa média também caiu e os dois ensaios ficaram acima de 16,67 ms nos 600 quadros. A base ainda registrou um erro de leitura do cache do shader.

### Repetição após a integração do elenco

A geração paralela antes permitia que várias tarefas simplificassem a mesma peça, numa disputa para preencher o cache. Cada topologia agora usa seu próprio bloqueio. Uma peça já pronta pode ser reaproveitada enquanto outras são montadas. Repetimos o comando acima na ordem abaixo, com a base restaurada do arquivo da revisão `66278269`. Cada linha representa uma execução completa com 600 quadros.

| Versão | Montagem (s) | FPS | 1% low | Quadro médio (ms) | P95 (ms) | Simulação (ms) | CPU de renderização (ms) | GPU (ms) | Memória do motor (MiB) | Vídeo (MiB) |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| 2.2 | 20,80 | 24,37 | 13,85 | 41,03 | 50,71 | 16,70 | 4,90 | 27,93 | 974,67 | 1.643,87 |
| 2.3 | 17,67 | 39,30 | 23,11 | 25,44 | 30,29 | 11,11 | 2,66 | 21,10 | 1.012,39 | 1.653,54 |
| 2.3 | 16,80 | 23,06 | 12,73 | 43,37 | 64,20 | 14,10 | 3,83 | 36,79 | 989,38 | 1.653,54 |
| 2.2 | 19,86 | 24,12 | 14,89 | 41,46 | 55,78 | 14,86 | 4,21 | 33,84 | 984,81 | 1.643,89 |

A montagem foi mais curta nos dois ensaios novos. A simulação, o elenco e a câmera mudam a composição dos quadros. Nas repetições, a cena da 2.3 chegou a 863 chamadas e 3,31 milhões de primitivas em média, acima das 854 chamadas e 3,13 milhões da base. Os valores são de um cenário de futebol em 720p. A carga concorrente variou durante a medição e os resultados não demonstram melhora sustentada de FPS. Os 60 FPS continuam como meta.

No teste da cesta aos 10 e 15 segundos, a atualização das redes gerou 120 avisos de conversão de textura no modo detalhado da RTX 3060. O código agora reaproveita uma imagem e fornece os quatro canais de ponto flutuante antes do envio à placa. A repetição concluída com a mesma semente teve zero avisos de formato. O teste de redes conferiu as posições com sinal e fração antes e depois de um impacto. Essa mudança veio após as medições da tabela.

O Godot de desenvolvimento encerrou algumas inicializações Vulkan com o código Windows `0xC0000374`, inclusive uma tentativa de perfilamento antes do primeiro resultado da 2.3. As tentativas interrompidas não geraram amostras. Também houve aviso de sete texturas ainda alocadas ao encerrar o perfilador nas duas versões. A ferramenta agora libera a cena e aguarda a fila de renderização depois de medir. Esses avisos devem ser acompanhados separadamente dos testes da simulação.

### Inicialização no Windows

O problema de abertura também ocorreu no executável de teste com a configuração automática do pool de tarefas. A máquina expunha 16 threads ao Godot. Com o limite de quatro, seis aberturas sucessivas do mesmo executável concluíram sem erros. A versão de distribuição define `threading/worker_pool/max_threads.windows=4`. O limite afeta as tarefas paralelas do motor, inclusive a montagem dos corpos, sem mudar a frequência da simulação. A correlação ainda exige acompanhamento em outras máquinas. Os números da tabela acima antecedem esse limite.

Na repetição com a configuração já embutida no executável, as seis aberturas isoladas chegaram a 120 quadros e saíram normalmente. Com dois jogos de basquete sem janela sendo executados em paralelo, uma abertura terminou com `0xC0000374` e outra excedeu 180 segundos. Também houve uma falha no Godot de desenvolvimento ao fotografar o editor, seguida de uma execução completa. A causa permanece em investigação. O limite de tarefas, por si só, não garante a estabilidade da abertura.

Com o limite em vigor, um perfil adicional de futebol em 720p mediu 17,996 s de montagem, 38,63 FPS de média, 18,06 FPS no 1% mais lento, quadro médio de 25,89 ms e P95 de 36,06 ms. A GPU consumiu 20,92 ms em média, a CPU de renderização 2,81 ms e a simulação 10,87 ms. As filas podem trabalhar ao mesmo tempo. Não se devem somar esses tempos. A memória indicada pelo motor foi de 989,38 MiB e a de vídeo, 1.653,64 MiB. O aviso das sete texturas persistiu ao sair da ferramenta. A medição antecede o último ajuste do instante de contato na condução.
