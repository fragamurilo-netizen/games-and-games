# Imagem e desempenho em PC

## Auditoria do renderizador

O teste de futebol abriu o Godot 4.7.2 oficial no Windows em Forward+ com Vulkan 1.4.357. O executável do motor reconheceu a GeForce RTX 3060. O driver reportou 12 GiB de memória de vídeo. O PC tem um Ryzen 7 5700X com 16 processadores lógicos e aproximadamente 32 GiB de RAM.

| Sistema | Avaliação | Decisão |
| --- | --- | --- |
| Simulação e resolução de interface independentes da escala 3D | Excelente | Preservar o passo esportivo e o placar em resolução de saída. |
| Geometria e visibilidade | Funcional | Manter instâncias, malhas progressivas e poses distantes. A distância de detalhe afeta somente malhas com níveis de detalhe. |
| Luz, contato e sombras | Funcional | Manter sombra direcional, decalques de apoio, sondas e luz por ambiente. Aplicar a escolha do atlas sem esperar outro comando. |
| Estabilidade em movimento | Funcional | Ampliar a cobertura de linhas estreitas também com FSR 2. Permanecem sob avaliação cabelos, redes, contatos e giros rápidos. |
| Pós-processamento | Funcional | Compartilhar a lente entre perfis. Só o Cinema pede os níveis reduzidos da imagem para o halo. |
| Desempenho nativo | Insuficiente para 60 fps no trecho medido | Repetir em mais estádios e resoluções. Verificar separadamente inicialização, tempo de CPU e custo de GPU. |
| Diagnóstico de travadas | Insuficiente na base | Medir de um fim de desenho ao seguinte, registrar P99 e média do 1% mais lento. |
| DLSS, DLAA, XeSS e interpolação de quadros | Inexistentes nesta compilação | Evitar opções sem implementação. Avaliar integração nativa depois de estabilizar a taxa real. |

## Opções e compatibilidade

Em **Opções → Imagem**, a escala manual limita a dimensão de cada eixo. Por exemplo, 75% desenha 56,25% dos pixels. Com resolução automática desligada, o valor fica fixo. Ligada, a meta permite reduzir o custo da GPU até o piso de 50% sem mudar a frequência das decisões esportivas. F3 mostra o tamanho efetivo. A janela respeita o espaço útil do monitor e a tela cheia mantém a resolução da área de trabalho.

- **Por qualidade** permite ajustar MSAA. FXAA é a escolha do nível Baixa quando o MSAA também está em Por qualidade. A filtragem anisotrópica afeta materiais que solicitam esse filtro.
- **TAA** e **FSR 2** usam histórico. MSAA fica suspenso e volta ao sair do modo temporal. FSR 2 Qualidade e Equilibrado limitam a escala a 66,7% e 58,8%. Para suavização temporal em resolução nativa, use FSR 2 Ajustável, escala 100% e resolução automática desligada. FSR 2 já contém seu próprio antisserrilhado. A superamostragem usa TAA e limita a ampliação a 2× por eixo e ao orçamento de 3840 × 2160 pixels. [Godot, antisserrilhado](https://docs.godotengine.org/en/stable/tutorials/3d/3d_antialiasing.html)
- O jogo usa FSR 1 para ampliar resoluções reduzidas em Forward+ quando FSR 2 não está em uso. Em outros renderizadores, a seleção temporal volta ao perfil e o redimensionamento é bilinear. [Godot, escala 3D](https://docs.godotengine.org/en/stable/tutorials/3d/resolution_scaling.html)
- O motor permite escolher a GPU de inicialização com `--gpu-index N` em Forward+ ou Mobile. Consulte `godot --verbose` para descobrir os índices. O menu não troca de adaptador durante uma prova.
- A RTX 3060 não cobre a geração de quadros DLSS das RTX 40 e 50 nem a geração múltipla das RTX 50. Super Resolution e DLAA exigem uma integração que o jogo não inclui. [NVIDIA, integração do Streamline](https://developer.nvidia.com/blog/how-to-integrate-nvidia-dlss-4-into-your-game-with-nvidia-streamline/)
- A geração de quadros da AMD requer integrar a apresentação de imagens do Vulkan e testar o ritmo dos quadros e a interface. O FSR 2 integrado ao Godot não fornece esse recurso. [AMD, APIs de FSR 3.1](https://gpuopen.com/manuals/fidelityfx_sdk/getting-started/migrating-to-fsr-3-1/)
- O XeSS-SR tem uma API Vulkan própria. O projeto ainda precisa de uma ponte nativa e da validação dos recursos do dispositivo. [Intel, versões do XeSS SDK](https://github.com/intel/xess/releases)

## Como reproduzir

```sh
godot --path . --rendering-driver vulkan --disable-vsync --resolution 1280x720 --audio-driver Dummy -- --tool=frame_profile --ev=fut_m --q=2 --frames=300 --warm=60 --start=8
godot --path . --rendering-driver vulkan --audio-driver Dummy -- --tool=graphics_budget_test
godot --headless --path . -- --tool=broadcast_test
```

O perfil pula oito segundos de simulação a 60 Hz, aquece por 60 quadros renderizados e mede os 300 seguintes. Semente 420 e partida 78. A coleta padrão não aplica resolução dinâmica. Para avaliá-la separadamente, acrescente `--meta=60`. Use `--aa=1` para TAA, `--aa=2` para FSR 2 Qualidade e `--aa=3` para Equilibrado. Sem janela o teste reporta apenas os custos do motor sem desenho. Não use `--fixed-fps` para aferir a taxa de quadros.

FPS médio corresponde a 1000 dividido pela média dos intervalos em milissegundos. Para o 1% low, a média considera apenas o 1% de intervalos mais longos, arredondado para cima. Na amostra de 300 quadros entram os três piores. O painel F3 usa até 300 intervalos reais de processamento. O perfil usa a cadência de desenho do motor. Essas leituras não medem latência de entrada ou tempo de exibição física no monitor.

| Base 2.1.0, futebol masculino em qualidade Alta nativa | Resultado |
| --- | --- |
| Taxa média e 1% low | 31,50 e 10,91 fps |
| Tempo médio, P95, P99 e máximo | 31,75, 39,12, 60,74 e 140,02 ms |
| Simulação e HUD, CPU de renderização e GPU, médias | 13,66, 4,13 e 20,38 ms |
| Chamadas de desenho e primitivas, médias | 909 e 3,47 milhões |
| Pico estático do motor durante a coleta | 964 MiB |
| Pico de memória de vídeo e de texturas do motor | 1647 e 720 MiB |

O teste usa a cópia extraída do commit `95d3e723` com o mesmo medidor da nova versão. Outros testes sem desenho estavam ativos no computador. É uma amostra curta, sujeita a variação por carga e compilação de shaders. CPU e GPU podem trabalhar em paralelo. Os tempos não são aditivos. As medidas de memória pertencem ao motor e não incluem todo o consumo do processo ou do sistema. A base emitiu um aviso de sete identificadores de textura ainda vivos ao sair. Uma execução não permite inferir crescimento contínuo de memória.

## Comparação com 600 quadros

A segunda bateria usou o mesmo medidor em ambas as árvores, 90 quadros de aquecimento e 600 de coleta. A janela de 1280 × 720 ficou na qualidade Alta, escala 100%, sem V-Sync e sem meta dinâmica. Começo aos 8 s, uma atualização de 1/60 s por desenho, partida 78, semente 420. Rodaram em sequência no Windows. Havia processos concorrentes e as decisões de campo geraram enquadramentos diferentes. A medição da 2.2 precede a última correção de aceleração do receptor.

| Medida | 2.1.0 | 2.2.0 em integração |
| --- | ---: | ---: |
| FPS médio | 29,71 | 29,25 |
| FPS do 1% mais lento | 19,37 | 21,02 |
| Tempo médio do quadro (ms) | 33,65 | 34,19 |
| P95 / P99 (ms) | 40,35 / 46,26 | 41,80 / 45,54 |
| Pior quadro (ms) | 61,51 | 50,04 |
| Simulação, pose e HUD (ms) | 15,02 | 15,18 |
| Renderização na CPU (ms) | 3,80 | 4,08 |
| Renderização na GPU (ms) | 19,85 | 22,99 |
| Chamadas de desenho por quadro | 833 | 853 |
| Primitivas por quadro (milhões) | 3,12 | 3,13 |
| Memória estática do motor, pico amostrado (MiB) | 963 | 966 |
| Memória de vídeo, média (MiB) | 1649 | 1644 |
| Texturas, média (MiB) | 720 | 720 |
| Montagem da partida (s) | 21,72 | 23,28 |

Nos dois casos, todos os intervalos ultrapassaram 16,67 ms. O 1% mais lento melhorou nessa rodada, com piora na média e no tempo de GPU. A amostra não isola o custo de cada mudança. Nenhuma dessas leituras mede uso percentual da CPU, da GPU ou o conjunto residente do processo no Windows. Os dois processos avisaram sobre sete recursos de textura ao sair. A próxima verificação precisa repetir partidas na mesma sessão e medir a memória depois de voltar ao menu.

```sh
godot --path . --rendering-driver vulkan --disable-vsync --resolution 1280x720 --audio-driver Dummy -- --tool=frame_profile --ev=fut_m --q=2 --frames=600 --warm=90 --start=8
```

### Acionamento do executável para Windows

O executável x86-64 do pacote, com a correção de recepção, rodou o mesmo cenário de 600 quadros. Na primeira passagem em Alta registrou 16,44 FPS e 9,48 no 1% mais lento. A repetição abaixo monitorou também o conjunto residente do processo e se havia outro Godot com janela, a cada 2,5 segundos aproximadamente. A contagem de janelas inclui a montagem e o aquecimento. As amostras indicam concorrência, sem atribuir a ela toda a diferença de desempenho.

| Qualidade | Escala | FPS / 1% low | CPU de simulação / GPU (ms) | Pico residente do processo (MiB) | VRAM média do motor (MiB) | Amostras com outro Godot gráfico |
| --- | --- | --- | --- | --- | --- | --- |
| Alta | 100% | 16,41 / 10,55 | 13,48 / 25,54 | 3296 | 1644 | 15 de 26 |
| Média | 77% | 19,75 / 4,74 | 12,30 / 17,80 | 2399 | 1125 | 23 de 25 |

A Média reduziu o consumo e o tempo médio de GPU. Teve uma cauda de quadros lentos pior nessas condições. A memória estática reportada pelo Godot de distribuição retornou zero, por isso a tabela usa o conjunto residente medido no Windows. Uma janela iniciada para teste automatizado, a concorrência pela GPU e o estado do driver podem alterar a entrega de quadros.

Em uma terceira medição em Alta, não havia outro processo gráfico do executável do Godot nas 23 consultas. O pacote entregou **18,77 FPS de média e 11,81 no 1% mais lento**, com quadro médio de 53,27 ms, P99 de 78,44 ms, simulação de 11,86 ms, CPU de desenho de 3,27 ms e GPU de 23,55 ms. O pico residente observado foi de 3314 MiB e a média de vídeo do motor foi de 1644 MiB. Ainda havia uso de GPU por outros aplicativos. O resultado representa essa execução local do pacote com a janela iniciada em segundo plano. A diferença entre tempo de quadro e custo das etapas instrumentadas pede medir a espera de apresentação numa sessão em primeiro plano.
