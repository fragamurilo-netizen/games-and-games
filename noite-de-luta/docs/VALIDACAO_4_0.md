# CagePulse MMA 4.0.0 • Ensaios de luta

O controle direto e a simulação automática usam o mesmo `FightEngine`. A origem e a cadência das decisões mudam. Os ensaios abaixo separam os dois casos para que um resultado de lutas automáticas não vire uma conclusão sobre a experiência de quem joga.

## Controle direto

O ensaio `direct_play_probe.gd` usou 48 duplas, quatro estratégias por dupla, um round e semente 19. O comando vem de um roteiro a cada 200 ms. A cada nova estratégia, a sonda repete os atletas da dupla, o canto, o plano rival e o estado inicial do sorteio. O confronto pode terminar antes do gongo. As três últimas colunas contam tentativas do atleta controlado por luta.

| Estratégia | Vitórias | Duração média | Fôlego final | Golpes | Quedas | Chaves |
|---|---:|---:|---:|---:|---:|---:|
| Insistir no jab | 2/48 | 234,4 s | 30,7% | 156,4 | 0 | 0 |
| Variar ações | 30/48 | 201,1 s | 37,7% | 56,7 | 13,1 | 3,2 |
| Agarrar | 34/48 | 99,0 s | 71,3% | 0 | 8,6 | 3,2 |
| Só defender | 0/48 | 263,9 s | 43,9% | 0 | 0 | 0 |

As 192 lutas respeitaram os limites de tempo, posição, arena, distância e fôlego. As contagens de acertos não superaram as tentativas. O roteiro de guarda não atacou sozinho.

**Ponto de atenção.** Agarrar ainda vence com frequência e gasta pouco fôlego. Na primeira passagem com essas mesmas 48 duplas, a estratégia ganhou 39 vezes e tentou 4,9 chaves por luta. A versão final dá espaço para o defensor após uma chave neutralizada, cobra a recomposição da postura após a defesa de queda e permite ao rival reagir à repetição de entradas. As 34 vitórias finais justificam mais testes com outras sementes e pessoas jogando. As quatro estratégias diferem em esforço e repertório. Não há meta de 50% de vitórias para cada uma.

## Simulação automática

O `fight_soak.gd` usou 100 lutas por categoria, semente 7. As 1.200 lutas tiveram as mesmas distribuições da 3.99.0 no relatório por categoria e motivo de encerramento. No total, 13,9% terminaram em KO, 17,2% em TKO, 16,8% em finalização, 51,7% em decisão e 0,3% em empate. Houve um combate sem resultado. Os percentuais são arredondados.

| Divisão | KO ou TKO | Finalização | Decisão | Empate |
|---|---:|---:|---:|---:|
| M57 | 36% | 16% | 47% | 1% |
| M61 | 36% | 15% | 49% | 0% |
| M66 | 30% | 18% | 51% | 1% |
| M70 | 30% | 25% | 44% | 1% |
| M77 | 32% | 23% | 45% | 0% |
| M84 | 47% | 13% | 40% | 0% |
| M93 | 55% | 9% | 36% | 0% |
| M120 | 49% | 12% | 38% | 1% |
| F52 | 16% | 15% | 68% | 0% |
| F57 | 10% | 19% | 71% | 0% |
| F61 | 22% | 17% | 61% | 0% |
| F66 | 10% | 20% | 70% | 0% |

Uma segunda amostra de 1.200 lutas, com semente 11, passou nos critérios de `incident_probe.gd`. A tabela compara as médias dessa amostra aos valores históricos que já estavam no código do projeto.

| Medida | Simulação | Referência |
|---|---:|---:|
| Golpes significativos certos por minuto e atleta | 4,02 | 3,93 |
| Golpes significativos tentados por minuto e atleta | 8,98 | 8,50 |
| Knockdowns por luta | 0,41 | 0,44 |
| Quedas certas por luta | 2,41 | 2,04 |
| Tentativas de finalização por luta | 0,81 | 0,59 |
| Fração de tempo em controle | 32% | 37% |

A diferença de cinco pontos percentuais no controle e o maior número de quedas e tentativas de finalização merecem investigação em conjunto. Nas decisões de três rounds, o tempo médio de controle por atleta foi de 39, 48 e 51 segundos. A referência é de 52, 57 e 61 segundos. A sonda registra o fôlego médio no gongo de cada round em 73%, 58%, 44%, 37% e 33%. Só as lutas que chegam ao respectivo gongo entram nessa média.

A fonte declarada em `tools/incident_probe.gd` para as decisões por round é um agregado do UFCStats de 5.058 lutas. Esta rodada não auditou a licença, a seleção ou os dados originais dessa base. O comparativo é uma referência interna. Uma validação independente com dados licenciados e amostras compatíveis ainda está pendente.

## O que os testes cobrem

- As 54 marcas de estilo verificadas por `style_dna_probe.gd` passaram. O plano de leitura completa venceu 67,4% dos confrontos com vencedor, contra 55,6% do técnico médio em `plan_read_probe.gd` com 120 duplas e duas sementes.
- A impressão digital das 26 semanas e 613 lutas foi `6485df4094777e06` na execução sequencial e paralela, igual à referência do projeto.
- As carreiras de empresário e presidente passaram por 52 semanas e por duas execuções de dez anos com semente 2027. Na primeira execução de dez anos, o tempo médio da semana final ultrapassou o limite de crescimento com outras cargas na mesma máquina. Na repetição, os dois papéis passaram com o limite original de 1,6 vez o tempo do ano inicial. A média do primeiro e do último ano foi de 1.207 e 758 ms para empresário e 1.235 e 760 ms para presidente. A carga concorrente variou, portanto esses tempos não demonstram uma aceleração.
- O save gerado na 3.99.0 com 1.326 lutadores e 832 lutas abriu, avançou quatro semanas e foi regravado sem falha. Não há como recuperar a distribuição por alvo de golpes que as versões antigas não escreveram.
- Em 36.614 quadros, `feet_scan.gd` não detectou pés virados para trás. Esse ensaio não mede todos os casos de deslizamento ou atravessamento de malhas.
- O jab chegou ao contato no nono quadro dos dois palcos em passos de 1/60 s. O motor manteve a sequência de lances com entradas equivalentes a 30, 60 e 120 atualizações por segundo. Não foi medido o desempenho gráfico em hardware de referência.

## Como repetir

Use o Godot 4.7.2 na pasta `noite-de-luta`. Os testes de interface da carreira usam dados temporários. A última linha executa mil combates diretos de um round caso se deseje ampliar a amostra.

```bash
godot --headless --path . --import
bash tools/ci_run.sh scripts res://tools/check_scripts.gd
bash tools/ci_run.sh motor res://tools/direct_engine_test.gd
bash tools/ci_run.sh tatica res://tools/direct_tactics_test.gd
bash tools/ci_run.sh palco res://tools/direct_stage_probe.gd
bash tools/ci_run.sh controle res://tools/direct_gamepad_test.gd
bash tools/ci_run.sh carreira res://tools/direct_career_test.gd
bash tools/ci_run.sh modelos res://tools/athlete_preset_test.gd
XDG_DATA_HOME="$(mktemp -d)" bash tools/ci_run.sh interface res://tools/design_shots.gd -- --runner=direct_fight_runner
XDG_DATA_HOME="$(mktemp -d)" bash tools/ci_run.sh cartaz res://tools/design_shots.gd -- --runner=quick_fight_runner
bash tools/ci_run.sh lutas res://tools/fight_soak.gd -- --n=100 --seed=7
bash tools/ci_run.sh incidentes res://tools/incident_probe.gd -- --n=100 --seed=11 --check
bash tools/ci_run.sh estilos res://tools/style_dna_probe.gd -- --n=60 --seed=7
bash tools/ci_run.sh planos res://tools/plan_read_probe.gd -- --n=120 --seeds=2
bash tools/ci_run.sh estrategias res://tools/direct_play_probe.gd -- --n=48 --seed=19
CI_TIMEOUT=3600 bash tools/ci_run.sh mil res://tools/direct_play_probe.gd -- --n=250 --seed=19
```
