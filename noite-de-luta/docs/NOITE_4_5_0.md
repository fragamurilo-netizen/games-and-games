# CagePulse MMA 4.5.0 · A noite da luta

## Como conferir no jogo

Em **Noite de lutas → 3D → Demonstração · Lessa × Brook**, deixe a transmissão em 1× e os efeitos sonoros ligados. O confronto de exibição usa a semente 412. A entrada completa da luta principal inclui o portal, a equipe, o locutor e os dois cantos. A partida com comando direto já começa em combate. As preliminares curtas continuam sem o corredor completo.

Durante a abertura, **Pular** ou **LB** na transmissão encerra a cerimônia e preserva o primeiro lance. Depois do sino, o botão de tela simula o restante do round. A pausa segura a voz junto com a cena. No mudo o locutor mantém o gesto e a expressão. Os locutores são personagens fictícios do CagePulse. As dez chamadas curtas em inglês usam uma voz de catálogo gerada com Sound, com reverberação de arena. Os nomes dos atletas aparecem por escrito. O cadastro de profissionais no programa da competição real é apenas textual.

Em **Leitura da luta**, selecione uma mudança de alvo e volte à defesa indicada. Na demonstração testada, a escolha de Brook no lance 51 vem depois da defesa de Lessa no 50. A tela mostra a amostra até aquele momento, o risco da resposta e os acertos sobre tentativas por alvo. Na preparação, **Aplicar ao plano** altera o alvo do primeiro round. No caso de teste foram 83 golpes na cabeça, 32 no corpo e 3 nas pernas. A escolha manual do alvo prevalece.

## Como as mudanças funcionam

- A memória de defesa em `defense_read.gd` considera as últimas 12 tentativas em pé e expira aos 75 segundos do round. Exige repetições fora de uma única rajada. O grau de confiança depende da leitura do lutador e do desgaste. O motor pondera a escolha de sequências, fintas e entradas de queda nas lutas com ajustes táticos ativos. A exibição habilita esse modo. A carreira segue a opção `Promotions.expanded`.
- `tape_patterns.gd` reconstitui os padrões de uma fita sem chamar o motor de novo. As recomendações do córner usam a amostra antes do reinício do round. `FightStudy.targets` consulta até quatro lutas em 104 semanas quando há estatísticas disponíveis. A abertura de uma gravação antiga dispensa converter o save.
- `combat_motion.gd` coordena a rotação de bacia e ombros, o apoio depois do chute e a recomposição da guarda de acordo com o alvo atingido. A distância dos diretos é resolvida com os comprimentos do braço e antebraço. A inclinação do tronco considera o apoio do pé. A queda em 2D e o corpo solto em 3D limitam o cruzamento dos braços e a flexão dos joelhos.
- `body_wear.gd`, `skin_flow.gdshaderinc` e `rig2d.gd` usam a lesão da simulação para mostrar edema, corte, pigmentos, pressão de luva e trilhas de sangue. A postura afeta o escoamento. A transferência para pele e lona, o arrasto e a secagem são aproximações visuais. A imagem mantém o resultado esportivo da fita.
- `walk_set_3d.gd` usa instâncias de faíscas com trajetória balística, luzes e piso do corredor. `arena_titles.gd` formata as cartelas em 2D e 3D. `ring_voice.gd` usa níveis de áudio em janelas de 40 ms para mover a mandíbula. A decisão unânime exige três cartões válidos a favor do mesmo vencedor.

## Ensaios reproduzíveis

Execute na pasta do projeto com Godot 4.7.2. As capturas precisam de uma sessão gráfica. Use diretórios vazios para os resultados.

```bash
godot --headless --import
godot --headless -s res://tools/check_scripts.gd
godot --headless -s res://tools/arena_voice_probe.gd
godot --headless -s res://tools/defense_read_probe.gd -- --n=48
godot --headless -s res://tools/recovery_motion_probe.gd
godot --headless -s res://tools/broadcast_contact_probe.gd
godot --headless -s res://tools/grapple_motion_probe.gd
godot --headless -s res://tools/ragdoll_probe.gd
godot --resolution 736x488 -s res://tools/impact_chain_sheet.gd -- /tmp/apoio
godot --resolution 450x900 -s res://tools/design_shots.gd -- --runner=defense_review_runner --out=/tmp/estudo
```

- **Combate** • 1.200 lutas de resistência. Em 120 pares, com e sem apresentação, foram 21.791 tentativas e zero falhas. No ensaio de adaptação, em 2.048 escolhas comparáveis por cenário, os ataques ao corpo passaram de 119 para 247 contra guarda alta. As escolhas de ataque às pernas caíram de 484 para 220 após defesa de canela. Em 48 pares com ajustes táticos houve 2.766 leituras aplicadas na escolha e 982 trechos com resposta após a defesa.
- **Movimento** • 3.836 quadros de clinch e solo, 60 quedas e 55 verificações de recuperação. Na transmissão, 2.340 quadros a 1× e 0,25×, com 887 apoios. No teste com diferença de altura de 19 cm, o erro do jab em 1× foi de 0,0000 unidade do rig. O máximo deslizamento medido de pé foi de 0,0015 unidade. A sonda detectou até 0,023 unidade de sobreposição estimada das cabeças em câmera lenta, dentro da tolerância.
- **Dano** • 335 verificações de impacto regional, gotas, transferência e estado. Com pose fixa a reprise coincidiu pixel a pixel com o dano acumulado. Na segunda luta de `Night.create(0,2,11)`, o motor gerou 355 eventos. A cotovelada do evento 143 elevou o corte de 0,414 para 0,887. No 161 havia dez manchas, quatro arrastos e duas marcas no torso do oponente. A fita e o estado do sorteio foram preservados.
- **Transmissão** • 32 verificações de voz e 13 da cerimônia. A comparação do corredor usa as mesmas fichas e marcas de tempo em 4.4.0 e 4.5.0. As pranchas de movimento são ensaios prescritos. Os vídeos são capturas do Godot com cortes de tempo e câmeras de inspeção. O vídeo da entrada foi gravado antes do ajuste final da pegada da bandeira, da camiseta, do bolso do paletó e do alcance de jab. A comparação fotográfica da entrada inclui os ajustes de figurino.
- **Carreira** • Em 26 semanas a impressão do mundo continuou `b98d3530451348ba` nas execuções sequencial e paralela, com 616 lutas. O teste de 52 semanas recarregou as duas carreiras.

## Desempenho durante a luta

Linux em GL Compatibility com Mesa llvmpipe, renderização por software, Godot fixado em um núcleo, janela 640 × 360. A mesma fita sem apresentação foi executada nos dois projetos com seis quadros de aquecimento e 18 desenhados por nível. Cada célula de memória mostra o pico de RSS do processo durante a amostra e inclui o renderizador. A sequência reutiliza o processo entre níveis. O restante da máquina executava outros ensaios, com carga variável. Os números permitem inspecionar a execução local e têm alta variabilidade. Ainda faltam medições nativas em celular e PC com GPU.

| Vista | Qualidade | Resolução interna | FPS 4.4 | FPS 4.5 | MiB 4.4 | MiB 4.5 |
|---|---|---|---:|---:|---:|---:|
| 2D | Desempenho | 640x360 | 5,23 | 2,19 | 970,8 | 953,6 |
| 2D | Equilibrado | 640x360 | 3,40 | 2,94 | 967,0 | 949,8 |
| 2D | Alto | 640x360 | 3,27 | 3,12 | 967,0 | 949,8 |
| 2D | Ultra | 640x360 | 4,24 | 4,50 | 967,0 | 949,8 |
| 3D | Desempenho | 474x266 | 1,61 | 2,25 | 1618,3 | 1290,1 |
| 3D | Equilibrado | 589x331 | 0,60 | 0,57 | 1850,9 | 1461,2 |
| 3D | Alto | 717x403 | 0,46 | 0,39 | 2076,6 | 1635,9 |
| 3D | Ultra | 909x511 | 0,27 | 0,29 | 2299,0 | 1812,3 |

A planilha de medições e os tempos brutos ficam em `Medidas` no pacote de provas. A comparação é da etapa de integração, anterior ao último acerto de alcance dos diretos. O perfil 3D Alto e o 2D Desempenho registraram quedas que precisam ser repetidas com GPU dedicada.

## Validação dos pacotes

- Android ARMv7 e ARM64, identificador `com.noitedeluta.mma`, código 264. A assinatura v2 e v3 confere com o certificado fornecido e o da compilação 4.4.0. Windows x64 com o EXE e o PCK na mesma pasta.
- No Linux, o Godot carregou os dados extraídos do APK e o PCK do Windows. Nas duas execuções a demonstração de 312 eventos terminou por decisão, abriu a reprise 3D e a leitura. Os dez áudios foram localizados, a abertura tocou a chamada dos três rounds e o comando LB preservou o primeiro lance.
- A rota gráfica passou com 26 verificações na janela vertical e 29 na horizontal. O teste de comando direto passou em 90 verificações. A varredura de pés registrou 36.524 quadros e zero inversões. As carreiras 4.1.1 e 4.3.0 avançaram quatro semanas e foram regravadas.
- A sala de vídeo fora do jogo inclui 88 pares de capturas. Testada em larguras de 390 e 1.200 pixels. A sequência com dano no clinch usa câmera de inspeção e atualização contínua do 3D. As fotos de inspeção da mesma luta atualizam a câmera por evento. Os depósitos superficiais podem variar com a amostragem de poses.
- Os registros incluem avisos de dois objetos residuais ao encerrar algumas cenas de teste. As duas gravações diretas da cena apontaram seis recursos ainda em uso ao sair. Falta investigar o encerramento em hardware nativo. A verificação de idiomas também registra a cobertura parcial dos seis catálogos de tradução. A interface em português é a referência dos testes.

### Limite de equilíbrio da carreira

Em dez anos com a semente 2027 o presidente passou. O empresário repetiu a queda de nível do top 5 vista na 4.4.0, de 82,87 para 79,30. A perda de 3,57 passa do limite de três pontos. Os demais critérios passaram. O resultado fica aberto para investigação, com as mesmas regras de treino e a mesma tolerância.
