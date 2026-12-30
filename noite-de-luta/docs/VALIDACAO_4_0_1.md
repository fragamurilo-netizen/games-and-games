# CagePulse 4.0.1 • Resultados da versão de teste

Rodada 216, código 248. Use o [guia do jogador](CONTROLE.md) para encontrar os recursos no jogo. A [rodada anterior](VALIDACAO_4_0.md) registra as duplas de referência e as limitações da comparação com dados esportivos.

## As defesas mudam o combate?

Cada cenário foi repetido com 256 pares por canto. Em cada par, uma tentativa ocorreu sem a nova resposta e outra com a resposta na janela adequada. As colunas somam os êxitos de quem atacou em 512 tentativas por condição.

| Ação do atacante | Resposta | Sem resposta | Com resposta |
|---|---|---:|---:|
| Queda em pé | Sprawl | 174 | 59 |
| Queda no clinch | Sprawl | 224 | 102 |
| Entrada de clinch | Sprawl | 512 | 60 |
| Levantar | Peso | 72 | 27 |
| Passagem | Espaço | 145 | 41 |

A entrada de clinch é um caso particularmente favorável à defesa. O teste controla o instante da resposta. Falta medir se jogadores em telas de tamanhos diferentes conseguem ler a entrada e reagir com consistência. O sprawl expõe a cabeça, o apoio de antebraço expõe o rosto e os dois apoios de solo podem dar margem à finalização.

## O equilíbrio mudou em luta inteira?

Repetimos o roteiro de um round com a semente 19 e as mesmas 48 duplas por estratégia. Os tempos e o fôlego final são médias da 4.0.1. A amostra usa comandos sintéticos, sem jogadores humanos.

| Estratégia | Vitórias na 4.0.0 | Vitórias na 4.0.1 | Duração | Fôlego final |
|---|---:|---:|---:|---:|
| Só jab | 2 | 2 | 240,5 s | 28,9% |
| Variar ataques | 30 | 29 | 181,9 s | 44,2% |
| Insistir nas quedas | 34 | 28 | 119,1 s | 62,2% |
| Só guarda | 0 | 0 | 263,9 s | 43,9% |

As 192 lutas terminaram sem falhas de integridade. Um resultado de diferença entre variar e agarrar ainda é insuficiente para ordenar as estratégias. São necessários outros estilos, durações, controles e sementes. A página Escola passou em 1.468 verificações com 31 bases e 47 golpes distintos nos perfis da sonda. Cada atleta recebe no máximo oito opções adicionais por vez.

Os ensaios automáticos usam o motor da carreira. Em 1.200 lutas com a semente 7, o relatório coincidiu com a 4.0.0 em todos os resultados impressos. Os percentuais arredondados foram 13,9% de KO, 17,2% de TKO, 16,8% de finalização, 51,7% de decisão e 0,3% de empate. Em outras 1.200 lutas com a semente 11, passaram os limites da sonda de incidentes. Ela encontrou 2,41 quedas e 0,81 tentativa de finalização por luta, acima das referências internas de 2,04 e 0,59. O tempo em controle ficou em 32%, ante 37% na referência.

## Eventos, carreira e comunicação

- O fluxo completo de Noite de lutas passou em 390 × 844 e 1280 × 720 no Linux. O ensaio montou uma noite de três lutas em Tóquio, editou uma dupla, entrou pelo canto azul, simulou os outros confrontos, comparou os resultados após recarregar e abriu uma reprise. Um card de sete lutas permaneceu intacto ao consultar a noite arquivada.
- O teste detectou pequenas diferenças de precisão na primeira leitura e a inclusão indevida de atletas de ligas ao usar a rotina de carreira. A geração passou a usar a mesma precisão do arquivo e a exibição passou a restaurar somente seus atletas, evento e lutas.
- O estudo da abertura chegou ao plano do primeiro round. O teste cobre as quatro escolhas, o efeito de um substituto e a retomada da preparação. O relatório por divisões passou em 21 verificações de mercado. A sonda da tela de talentos também passou.
- Os comentários usam eventos que já chegaram à transmissão. Passaram 32 verificações de cabine em PC, inclusive ao pular o round, trocar a câmera e esconder o placar. A narração nova é escrita. O áudio foi testado com driver simulado.
- Coleções de modelos passaram em 44 verificações de importação, dependências, ciclo, atualização, falhas de arquivo e isolamento. O teste de interface incluiu o exemplo instalado pelo menu. O [formato de coleção](MODS.md) cobre atletas e suas personalizações. Ainda faltam extensões para novas organizações, arenas, cinturões e regulamentos.

## Desempenho e persistência

O Godot 4.7.2 compilou 945 scripts sem erro. O modo de controle direto passou nos testes de motor e tática. A sonda de entrada executou 87 verificações, incluindo analógicos, teclado e toque. O contato do jab ocorreu no nono quadro em ambos os palcos. A varredura de 36.614 quadros não encontrou pés virados para trás. Isso não caracteriza contato físico completo nem exclui interpenetração ou deslizamento.

Os dois papéis de gestão passaram por 52 semanas. Após os ajustes de geração, a carreira de referência de 26 semanas, com 613 lutas, produziu a impressão `6485df4094777e06` em série e em paralelo.

### Dez temporadas

O primeiro teste local completou as duas décadas simuladas em paralelo e reprovou pelo tempo médio da semana, único critério fora dos limites. Nos anos 1 e 10, os tempos foram 1.190 e 2.017 ms para empresário e 1.182 e 1.910 ms para presidente. A repetição manteve as regras, a semente 2027 e o limite de crescimento de 1,6 vez. Cada processo recebeu afinidade com dois núcleos diferentes. Outros processos continuaram concorrendo por CPU, portanto não há garantia de ganho de velocidade.

Os dois papéis passaram na repetição. A tabela traz os dados da segunda execução. As lutas incluem o mundo todo. O tamanho medido é o JSON de referência no último ano.

| Papel | Semana média no ano 1 | Semana média no ano 10 | Lutas em dez anos | Ativos ao fim | JSON |
|---|---:|---:|---:|---:|---:|
| Empresário | 1787 ms | 900 ms | 12.279 | 976 | 13.894 KB |
| Presidente | 1935 ms | 881 ms | 12.869 | 979 | 14.948 KB |

As 13 carreiras de teste das versões 1.23.1 a 3.99.0 abriram, avançaram quatro semanas e foram regravadas. A abertura ensaiada usa o campo opcional do camp já existente. O arquivo das noites é independente das carreiras.

### Escala das fichas

O primeiro processo foi interrompido após registrar 10.000 atletas em 300,49 s. Na versão otimizada, o mesmo marco veio em 79,43 s. A comparação de rostos usa uma distância parcial para descartar vizinhos distantes antes de calcular os 11 componentes na ordem original. As opções de textura de uma pessoa reutilizam os custos fixos, mantendo os sorteios. O ensaio dos retratos passou em 23.412 verificações, incluindo 6.600 comparações contra a busca anterior. A carga da máquina variou entre as execuções.

A sonda final gerou **50.000 atletas fictícios no mesmo mundo de dados** em 433,83 s com semente 2027. As 12 divisões receberam entre 4.166 e 4.167 pessoas cada. O índice contabilizou 50.000 identidades e 50.000 combinações de peças de estúdio distintas. O processo atingiu 1.752,6 MB de memória residente. O ensaio completou 250.391 verificações sem falhas.

| Consulta ou verificação | Tempo local |
|---|---:|
| Procurar um sobrenome em todo o elenco, 22 resultados | 150,25 ms |
| Percorrer as divisões e conferir os identificadores | 688,37 ms |
| Montar o relatório de mercado para 50 mil candidatos | 650,41 ms |
| Restaurar 120 fichas por amostragem via JSON | 24,42 ms |

Esse ensaio não renderizou todos os retratos nem simulou semanas. A combinação de peças ser única não garante que toda dupla seja visualmente distinguível. A simulação de dez anos usou as populações normais do jogo. Falta validar uma carreira jogável com 50 mil ativos e a persistência por 50 anos.

## Plataformas

A exportação de teste usa o mesmo projeto, dados e código de simulação em todas as plataformas. Os perfis gráficos passaram em 41 verificações e a qualidade adaptativa passou no ensaio dos quatro níveis. A janela de PC reduz o limite em segundo plano. O ajuste de resolução afeta a cena 3D e preserva o tamanho da interface.

- **Windows** recebe o executável x64 e o arquivo de dados juntos. Extraia a pasta inteira antes de abrir o jogo.
- **Android** usa o pacote de teste `com.noitedeluta.mma.controle`, com arm64-v8a e armeabi-v7a. A assinatura de teste é a mesma da 4.0.0. Esse aplicativo tem armazenamento separado do pacote principal.
- **iOS** recebe o projeto Xcode sem assinatura. No Mac, escolha uma equipe de desenvolvimento no destino CagePulse ou defina a configuração de compilação `CAGE_TEAM_ID`. Confirme o identificador do aplicativo e os perfis de provisionamento. O código de compilação é 248. A exportação no Linux não gerou um IPA.

A assinatura do APK passou em v2 e v3 e o alinhamento foi verificado. Os dois ZIPs passaram pelo teste de integridade. O Godot no Linux carregou os pacotes de dados de Windows e iOS separadamente. Nos dois, o ensaio abriu um card de cinco lutas, simulou a primeira, recuperou o resultado, acionou um golpe pelo teclado e trocou de 2D para 3D em uma exibição. O mundo principal permaneceu intacto.

As capturas usaram Mesa llvmpipe via Xvfb. O vídeo usa passo fixo de 24 quadros por segundo e entradas roteirizadas. Não há medições de FPS ou temperatura em hardware de referência. Faltam testes em celulares físicos, Windows nativo, macOS, gamepad físico e seletores de arquivo dos sistemas. Algumas sondas de tela encerram com objetos ainda alocados no Godot. A validação de licenças de dados e do conteúdo pessoal para distribuição pública continua pendente.

## Alcance das 18 frentes

O trabalho ocorreu em grupos de até quatro agentes simultâneos. A numeração identifica responsabilidades. Os resultados abaixo se referem ao que foi integrado nesta rodada.

| Frentes | O que chegou ao jogador | O que continua em aberto |
|---|---|---|
| 01, 02 e 03 · integração, PC e celular | Mesmo motor e conteúdo de exibição em três exportações. Menu desktop e controles de toque | Instalação e paridade em equipamentos físicos |
| 04, 05, 06 e 13 · combate e IA | Golpes das escolas, respostas de queda, pressão de quadril e adaptação à repetição | Testes humanos de leitura e equilíbrio. A comparação com jogos comerciais ainda não foi feita |
| 07, 08 e 09 · física, animação e gráficos | Recuo de quadril, peso e antebraços nos dois palcos, resolução ajustável | Contato integral das articulações, captura de movimento e validação de 10 mil variações |
| 10, 11 e 12 · atletas, retratos e editor | Estúdio com a própria malha, luzes, ângulos, PNGs e coleções de modelos | Fotorrealismo, variedade perceptível e catálogo de mil itens |
| 14 e 15 · carreira e universo | Preparação do atleta, mercado por divisão e projeção financeira | Cinquenta temporadas, cem organizações configuráveis e expansão de todas as regras comerciais |
| 16 e 17 · apresentação e transmissão | Noites editáveis, comparativos, arquivo, reprises, comentários e reação do público | Renovação de todos os menus, 200 arenas e narração falada |
| 18 · desempenho e testes | Perfis independentes, busca de rostos mais rápida e ensaios reproduzíveis | Desempenho a 30, 60 e 120 FPS e aquecimento durante sessões prolongadas |

## Como repetir os testes principais

Use uma pasta de dados de teste vazia para evitar qualquer gravação no perfil de jogo.

```bash
export XDG_DATA_HOME="$(mktemp -d)"
export RUNNER_TEMP="$(mktemp -d)"
export CI_TIMEOUT=2400
godot --headless --import
bash tools/ci_run.sh compilar res://tools/check_scripts.gd
bash tools/ci_run.sh controle res://tools/direct_play_probe.gd -- --n=48 --seed=19
bash tools/ci_run.sh defesa res://tools/grapple_control_test.gd
bash tools/ci_run.sh escolas res://tools/direct_school_test.gd
bash tools/ci_run.sh evento res://tools/design_shots.gd -- --runner=fight_night_runner
bash tools/ci_run.sh motor res://tools/fight_soak.gd -- --n=100 --seed=7
bash tools/ci_run.sh incidentes res://tools/incident_probe.gd -- --n=100 --seed=11 --check
bash tools/ci_run.sh retratos res://tools/portrait_cast_probe.gd
bash tools/ci_run.sh escala res://tools/roster_scale_probe.gd -- --n=50000 --seed=2027 --samples=120 --limit-mb=4000
for role in empresario presidente; do
  bash tools/ci_run.sh "dez-$role" res://tools/decade_gate.gd -- --years=10 --role="$role"
done
```

Referências técnicas do Godot consultadas para esta rodada incluem [resolução da cena 3D](https://docs.godotengine.org/en/stable/tutorials/3d/resolution_scaling.html), [segurança das chamadas em múltiplas threads](https://docs.godotengine.org/en/stable/tutorials/performance/thread_safe_apis.html) e [exportação para iOS](https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_ios.html).
