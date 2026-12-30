# CagePulse MMA 4.7.0 • Distância e contato

A base da comparação é a 4.6.0, commit `8b801c71`. A ficha, a edição manual das proporções, o escaneamento de rosto e o formato do save continuam os mesmos. No jogo, abra **Noite de lutas → Demonstração · Lessa × Brook**. Use velocidade 1× e a câmera aberta para observar os dois apoios. A pausa e a troca de vista durante uma queda servem para conferir o mesmo lance nos dois modos.

## Observação de movimento

| Filmagem pública | Trecho observado | Decisão para o jogo |
| --- | --- | --- |
| [Van Klaveren e Christoforides, boxe](https://commons.wikimedia.org/wiki/File:BEP_VAN_KLAVEREN_ONTTROONT_CHRISTOFORIDES_-_BOKSEN-PGM4011545.webm) | 45,5–48,8 s, amostras a 6 Hz | Separar a entrada do pé dianteiro, a extensão, a volta da mão e a recomposição da base. A mão de trás protege a linha da mandíbula. |
| [Muay Thai in Lamai](https://commons.wikimedia.org/wiki/File:Muay_Thai_in_Lamai.webm) | 6,75–8,25 s, amostras a 4 Hz | Elevar o joelho antes de abrir a perna. Usar a mão adiantada para manter espaço, girar no apoio e considerar o chute quando o adversário recua. |
| [Rothberg e Mendonça, Mundial de judô de 2011](https://commons.wikimedia.org/wiki/File:Judo_2011_World_Championships_Paris-Rothberg_EST_Vs_Mendonca_BRA_-73kg.webm) | 169–174 s, amostras a 4 Hz | Preservar a base desencontrada, a descida da bacia e a transferência de peso para os apoios antes de completar o giro. |
| [Demonstração de ground and pound, Atlantic City, 2006](https://commons.wikimedia.org/wiki/File:Ground-and-Pound_from_Fedor_Emelianenko_(Atlantic_City,_New_Jersey,_2006).ogv) | 17,1–20,4 s, amostras a 6 Hz | Distribuir a carga entre os joelhos, descer o ombro com o golpe e deixar o tronco recuperar a postura depois. |

São três lutas de modalidades diferentes e uma demonstração técnica com aparador. A leitura dos trechos é qualitativa. As taxas acima indicam a amostragem de revisão. O jogo usa os próprios atletas, movimentos, sons e materiais. Nenhum arquivo dessas filmagens faz parte da distribuição.

## Do motor à imagem

- `fight_adjustments.gd` e `fight_engine.gd` combinam envergadura, jab, base, aptidão para o clinch, mobilidade, cansaço e respostas recentes do rival. A mão da frente pode medir sem pontuar (`finta` com `measure`). Repetir a extensão aumenta a chance de leitura pelo oponente. Um passo defensivo efetivo fica registrado em `step_back`. O motor também decide acerto, defesa, zona, posição, controle e dano. Os modos com ajustes incluem Noite de lutas e carreiras expandidas. A carreira clássica conserva a lógica de resultados anterior.
- `duel_space.gd`, `guard_read.gd` e `combat_motion.gd` levam o mesmo lance à câmera lateral e à espacial. A passada leva em conta o alcance que falta. A finta evita o contato da luva, o jab estende o braço e a outra mão volta à face. Um golpe que errou no registro não ganha dano por passar perto do modelo. Fitas antigas sem os dois novos campos continuam aceitas.
- `strike_contact_3d.gd`, `kick_layer_3d.gd` e `shin_contact.gd` distinguem o contato da luva, a intercepção pelo braço, o apoio da planta e a superfície da canela. A coxa do defensor usa a articulação do lado atingido. A medição dos alvos usa U, unidade proporcional à cabeça do atleta.
- `fight_stage_2d.gd`, `close_contact_3d.gd`, `mat_motion_2d.gd` e `mat_3d.gd` tratam o espaço até o painel, o apoio na entrada nas pernas e a guarda no chão. A perna de baixo precisa contornar o tronco de cima. A mão e o joelho de apoio participam do golpe no chão. A passagem de guarda depende também do espaço aberto pela ponte e da carga sobre o adversário.
- `athlete_build.gd`, `human_shape.gd` e `human_3d.gd` distribuem a largura do flanco, recuperam seção na rotação lombar e deslocam o volume do ombro com o braço. O cós e a pele compartilham a correção de coluna. Em `rig2d.gd`, o antebraço afina até a fita, o cotovelo muda de contorno ao estender, e a altura do calcanhar acompanha o apoio do antepé.
- `human_skin.gdshader` usa a mesma depressão temporal da malha para inclinar o reflexo da pele sob pressão. O relevo da escápula e do serrátil reage à projeção do braço. A partir do Equilibrado, dois planos próximos modulam a luz da pele e do uniforme. A grade em 3D cede localmente entre as amarras quando os volumes dos atletas se aproximam. A deformação é visual e quase estática, desativada com movimento reduzido. O nível Desempenho dispensa a subdivisão dos painéis e a oclusão entre atletas.

## Como testar

Na raiz de `noite-de-luta`, com Godot 4.7.2 e perfil de teste separado, execute os comandos abaixo. As imagens requerem uma tela com OpenGL. Os testes de geometria também rodam sem tela.

```bash
godot --headless --import
godot --headless -s res://tools/check_scripts.gd
godot --headless -s res://tools/octagon_style_probe.gd -- --cases --sample --n=48
godot --headless -s res://tools/range_hand_probe.gd
godot --headless -s res://tools/angle_contact_probe.gd
godot --headless -s res://tools/wall_grapple_probe.gd
godot --headless -s res://tools/step_drag_probe.gd
godot --headless -s res://tools/guard_flow_probe.gd
godot --headless -s res://tools/strike_chain_probe.gd
godot --headless -s res://tools/kick_motion_3d_probe.gd
godot --headless -s res://tools/sole_contact_probe.gd
godot --headless -s res://tools/anatomy_3d_probe.gd
godot --headless -s res://tools/kit_fit_3d_probe.gd
godot --headless -s res://tools/bout_recording_probe.gd
godot --headless -s res://tools/world_fingerprint.gd -- --sequencial
godot --headless -s res://tools/world_fingerprint.gd -- --paralelo
```

O pacote de provas contém as cenas de captura. `Provas/Filme` compara as duas versões com a mesma sequência controlada de seis ações. `Provas/Chao` começa junto à grade para isolar a entrada, queda, defesa e postura. `Provas/Corpos` usa a mesma luz e a mesma dupla de cada categoria no quadro 48. O ensaio de suor fixa o desgaste. `Provas/Luta` reproduz um trecho da simulação com seus intervalos ociosos encurtados. O vídeo usa passos fixos de animação para poder comparar quadros. A velocidade de renderização é medida à parte.

## O que as sondas encontraram

**Leitura da luta.** A demonstração com a semente 412 produz 354 eventos e termina por nocaute técnico no terceiro round. No primeiro round, o relógio decorrido da simulação marca 66,29 s na primeira medição, 86,54 s na entrada no clinch, 113,30 s na primeira queda e 150,39 s na primeira volta de pé. A montagem encurta os intervalos, então esses instantes pertencem à luta completa. A numeração interna dos eventos começa em zero. Na primeira medição a mão sai sem pontuar, o jab seguinte não entra e o chute brasileiro encontra a guarda.

**Estilo.** Repetimos os mesmos 288 confrontos em cada versão com seis escolas, 48 lutas por escola. Todos os atletas são fictícios, M77, com altura e envergadura padronizadas. A base de MMA e as aptidões de cada escola mudam. Na tabela, longa, jabs e chutes usam como denominador as tentativas em pé fora do clinch. As outras colunas são taxas por 15 minutos de luta. Quedas e finalizações contam tentativas.

| Escola | Longa | Jabs | Chutes | Medições | Clinches | Quedas | Golpes no chão | Finalizações |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Karatê | 70,76% | 22,22% | 34,50% | 10,66 | 3,66 | 0,41 | 2,41 | 0,09 |
| Boxe | 28,88% | 37,92% | 0,75% | 11,26 | 3,78 | 0,31 | 3,56 | 0,11 |
| Muay thai | 14,93% | 10,40% | 27,64% | 1,12 | 12,38 | 2,11 | 18,04 | 0,22 |
| Greco-romana | 25,25% | 17,41% | 8,93% | 1,15 | 14,08 | 11,07 | 62,37 | 0,14 |
| Wrestling | 7,11% | 24,97% | 5,69% | 2,33 | 8,54 | 10,27 | 82,55 | 1,00 |
| Jiu-jítsu | 27,61% | 39,87% | 12,56% | 4,44 | 9,37 | 3,72 | 0,13 | 2,02 |

Em 350 recuos efetivos diante do jab, o oponente seguiu com chute na longa em 40 casos. Apenas dois tiveram a sequência completa de medição, jab, recuo e chute. Na sonda isolada a tendência de medir subiu de 0,119 para 0,155 com o aumento da envergadura de 171 para 192 cm. A repetição baixou a tendência para 0,028. Na meia-guarda, pontes sucessivas reduziram a chance de passagem de 0,374 para 0,280.

**Grade.** Na 4.6.0, 2.849 dos 4.746 eventos classificados como grade ocorriam fora da faixa física. Na 4.7.0, os 16.050 registros respeitaram a posição do motor. As 246 levantadas livres junto à cerca abriram distância. O volume de tempo nessa faixa ainda exige calibração. Num extremo houve 267,7 s do mesmo lado, com 21,0 s de clinch e 246,7 s de chão. Em pé o maior período contínuo foi 166,9 s. A consistência do registro não valida por si só a frequência do domínio numa luta real.

**Contato.** Em 18 contatos de luva, bloqueio, canela e planta com mudança de ângulo, o erro absoluto médio às superfícies de teste caiu de 0,0384 U para 0,0067 U e o máximo de 0,2327 U para 0,0458 U. Uma U corresponde a cerca de 21,5 cm na escala do palco. Houve sobreposição no recolhimento de um chute baixo 83 ms depois do contato. Nos quatro casos 3D de medição a extensão chegou a 89–93% e voltou para 31–52%. O ensaio de passadas cobriu 96 cenários e o de grade percorreu 684 quadros em arenas de 6, 8, 10 e 24 lados. Nenhum ponto medido passou do piso ou da tolerância da cerca. A checagem usa volumes aproximados e permite a flexão do painel. Pode haver interseções entre triângulos de pele, tecido e cabelo.

**Chute brasileiro.** A revisão quadro a quadro do lance 43 revelou um contrapeso duplicado. A correção preserva a virada da bacia, limita o ângulo do tronco e aproxima o peito da vertical enquanto se dobra o joelho. Em oito testes com as duas pernas, dois lados e defesas por recuo ou bloqueio, o pior ângulo entre quadril e nuca passou de 52,44° para 32,20° em relação à vertical. A folha `Provas/Luta/Chute.jpg` compara duas tomadas da própria 4.7.0, antes e depois dessa correção.

**Anatomia e apoio.** O erro médio em relação às metas do modelo para os 32 corpos foi de 0,45% na massa, 2,11% no braço e 0,40% na panturrilha. Os testes de roupa passaram em 4.118 verificações de 162 moldes. Também passaram os ensaios de 20 trajetórias no corpo, 80 quadros de apoio, 3.795 verificações no clinch, 3.836 quadros de clinch e solo e 6.680 verificações de controle direto. A geometria, a textura e a animação continuam procedurais.

## Tempo de quadro e memória

Linux x86-64 com Mesa llvmpipe, OpenGL Compatibility, janela virtual de 640 × 360 e um processador lógico reservado ao Godot durante a medição. A mesma fita da 4.6.0 alimenta as duas versões. Seis quadros de aquecimento, 18 intervalos de relógio por perfil, passo de simulação de 50 ms e sincronização vertical desligada. A tabela apresenta a 4.6.0 à esquerda e a 4.7.0 à direita de cada seta. As colunas de memória são os máximos observados no processo e no alocador estático do Godot, respectivamente. A memória estática já faz parte da residente.

| Modo | Perfil | Resolução interna | FPS | Residente em MiB | Estática em MiB |
| --- | --- | ---: | ---: | ---: | ---: |
| 2D | Desempenho | 640 × 360 | 7,87 → 7,89 | 943,9 → 941,8 | 297,1 → 299,2 |
| 2D | Equilibrado | 640 × 360 | 7,85 → 7,51 | 941,9 → 942,0 | 296,8 → 299,0 |
| 2D | Alto | 640 × 360 | 6,0 → 6,86 | 941,9 → 942,1 | 296,9 → 299,0 |
| 2D | Ultra | 640 × 360 | 6,85 → 6,93 | 941,9 → 942,1 | 296,9 → 299,0 |
| 3D | Desempenho | 474 × 266 | 5,48 → 5,29 | 1304,5 → 1310,8 | 340,0 → 342,1 |
| 3D | Equilibrado | 589 × 331 | 1,11 → 1,13 | 1391,0 → 1397,8 | 340,5 → 342,6 |
| 3D | Alto | 717 × 403 | 0,77 → 0,76 | 1500,8 → 1569,5 | 341,6 → 343,7 |
| 3D | Ultra | 909 × 511 | 0,4 → 0,51 | 1599,7 → 1609,6 | 341,8 → 343,9 |

A tabela usa a rodada com afinidade de CPU. A pasta `Medidas/concorrente` preserva o ensaio preliminar com disputa de processador. No perfil Alto em 3D, o maior aumento de memória residente medido foi de 68,7 MiB. A memória estática subiu perto de 2 MiB em todos os níveis. Diferenças pequenas de FPS são inconclusivas com uma amostra curta. Os valores refletem renderização por software nesta máquina. O ajuste final de inclinação do chute brasileiro ocorreu depois da medição. Os executáveis e os recursos de Android e Windows ainda precisam de validação de velocidade e consumo em hardware nativo.

## Reprodução e regressões

A reprodução livre dos mesmos 25 eventos de Lessa e Brook, com envio do próximo lance assim que o palco fica disponível, gerou 265 imagens na lateral e 307 no 3D a 20 amostras por segundo. A sequência, os lados, as ações e os resultados coincidem. A lateral pode terminar a recuperação mais cedo. Na segunda captura, o roteiro envia ao 2D cada ação no instante de entrada registrado pelo 3D. O ensaio original permanece em `Provas/Luta/ensaio-livre-2D.log`. A câmera lenta a 0,5× usa legendas editoriais baseadas nessa fita. Elas ficam fora do jogo.

Os 1.062 scripts carregaram sem erros. O teste de 1.200 lutas cobriu 12 categorias com a semente 7. Os dois papéis avançaram 52 semanas. O modo sequencial e o paralelo repetiram a impressão de referência `b98d3530451348ba` nas 616 lutas de 26 semanas. Os saves de empresário das versões 4.1.1 e 4.3.0 abriram, avançaram quatro semanas e foram regravados. As 90 verificações de controle direto passaram.

Nas sondas clássicas curtas, as seis escolas conservaram as 21 tendências verificadas e o plano com leitura completa venceu 72,3% das vezes, acima da referência de 65%. É uma amostra de 48 duplas com uma semente por dupla. A calibração do técnico e a duração do controle junto à cerca merecem séries maiores.

O APK arm64-v8a e armeabi-v7a foi verificado com assinatura v2 e v3. A impressão SHA-256 do certificado coincide com a fornecida. No Godot para Linux, os recursos extraídos do Android e o PCK de Windows reproduziram os 354 eventos, a vitória por TKO e a leitura da reprise 3D. Ao encerrar a cena, permanece um aviso do Godot de dois objetos pendentes. As capturas GL usam esses pacotes no ambiente de teste Linux.

As rotas com controle passaram nas 26 verificações do pacote Android em 450 × 900 e nas 29 do pacote Windows em 1280 × 720. A varredura de pés encontrou zero inversões em 36.524 quadros. A comparação de vídeo usa os 303 quadros comuns aos dois modos após alinhar a entrada dos eventos. Os quatro quadros de repouso restantes do 3D foram descartados. A posição do impacto dentro de cada ação pode diferir entre as vistas.

**Falha conhecida.** Em dez anos com a semente 2027, a carreira de presidente passou. A de empresário reprovou somente no nível médio do top 5, que foi de 82,9 no primeiro ano para 79,3 no décimo. A queda supera o limite de três pontos. É a mesma divergência registrada na [4.5.0](NOITE_4_5_0.md). O teste e o limite continuam intactos.
