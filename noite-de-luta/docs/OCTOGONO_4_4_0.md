# CagePulse MMA 4.4.0 · Octógono e controle

O pacote para Windows x64 contém `CagePulse.exe` e `CagePulse.pck`. Extraia os dois na mesma pasta e abra o executável. No Android, o pacote usa o identificador `com.noitedeluta.mma` e o código 263, com suporte a ARM de 32 e 64 bits. Para fazer uma cópia antes de atualizar, use a exportação em **Opções**.

Base de comparação em `e5866019`, a 4.3.0. No PC, **Lessa × Brook** abre a demonstração pela tela inicial. No celular, use **Noite de lutas → Demonstração**. A semente 412 fixa as fichas e os planos de abertura. Em **Luta rápida** você pode escolher o córner, jogar com controle ou assistir à simulação.

## O que muda na luta

- **Trocação.** O defensor registra o alvo que costuma vir depois de cada família de golpes. A confiança depende de evidência, energia, temperamento e condição do lutador. Repetir uma combinação facilita a leitura. Variar o alvo pode aproveitar uma defesa antecipada. A guarda começa a se mover pela previsão gravada, inclusive quando ela erra. A animação reage ao resultado do contato. O motor cobra trabalho defensivo e considera apoio, esquiva, absorção e fadiga na resposta.
- **Clinch e chão.** O computador disputa o braço por dentro e tenta quebrar a postura. O ajuste de uma finalização consome tempo e força de pegada. A disputa pode terminar no gongo. Ponte, fuga e aperto têm movimentos próprios. Os eventos levam o autor e a posição para a transmissão.
- **Base e impacto.** O circular combina carga, giro da pelve, extensão do joelho, pivô e retorno. Uma resposta já na fila encurta a retração. Ao trocar a câmera, os apoios, a mão e a trajetória seguem o lado anatômico correto. O controle recebe vibração no instante exibido do impacto conforme a preferência do jogador e a capacidade do dispositivo. Um erro no ar não dispara o efeito.
- **Aparência.** O refinamento de braços e pernas segue a curvatura da superfície e interpola as influências do esqueleto. No PC em Alto e Ultra, a superfície do corpo de MMA passou de 10.286 para 14.356 vértices e de 18.572 para 26.528 triângulos. Cabeça, cabelo e uniforme ficam fora da conta. A malha específica do boxe não compartilha essa tabela. A lente usa profundidade para separar o público dos atletas. A versão móvel conserva o orçamento de geometria anterior. A resposta à luz muda na pele, olhos, cabelo e lona. O enquadramento de encarada considera a diferença de altura e ajusta a direção do olhar.
- **Retrato.** A fonte lateral agora modela a órbita, o nariz e o malar. Cortes na arcada, lesão no nariz e hematoma orbital mudam de cor e relevo durante a recuperação. O prontuário determina o tipo e a semana. Como o histórico médico não registra o lado atingido, o estúdio mantém um lado estável por ocorrência. As fotos reais não recebem essas marcas. O cache dos retratos usa a versão 108.
- **Reprise.** O botão de câmera alterna transmissão, lateral, vista de cima e detalhe. É possível girar a câmera durante uma pausa. A tela de leitura mostra o alvo previsto e o compromisso da defesa quando existem na gravação. O formato de gravação anterior continua aceito. Uma luta já encerrada conserva o resultado. Lutas futuras podem mudar com o motor novo.

## Controle

Use USB ou Bluetooth conforme o aparelho. A nomenclatura dos botões segue o padrão Xbox. Em **Opções → Controle** ficam o dispositivo detectado e os atalhos. A opção **Vibração** permite testar o motor do controle.

| Contexto | Comandos principais |
|---|---|
| Menu | Direcional ou analógico esquerdo para navegar, A para selecionar, B para voltar, Back para consultar o guia, Start para abrir opções na tela inicial |
| Luta rápida | LB e RB escolhem o atleta, X compara, Y muda a pose quando o estúdio está disponível, Start começa a luta |
| Luta | Analógico esquerdo move, X/Y/A/B acionam a primeira fileira, LB com esses botões aciona a segunda, LT troca as ações, RB defende, RT esquiva, LB + RT checa, R3 faz o sprawl, L3 muda a base |
| Luta e transmissão | Back alterna 2D e 3D, Start pausa. Ao assistir, Y permite assumir um atleta, X alterna tela cheia e RB muda o ritmo |
| Reprise | LB e RB trocam de lance, Start pausa, X alterna tela cheia, Y muda o ritmo, Back ou a tecla C troca o ângulo 3D |

## Ensaios

| Ensaio | Resultado |
|---|---|
| 120 pares com as mesmas sementes em cada versão | 82 ajustes instantâneos de finalização na 4.3.0 e zero na 4.4.0. Eventos de chão sem dono ou posição passaram de 8 para zero. O primeiro ajuste levou 0,8 segundo em média |
| Modos rápido e narrado, incluindo captura | Zero divergências de desfecho, placar ou estado aleatório nos 120 pares da 4.4.0 |
| Defesa em sequência | 974 acertos do atacante em 3.514 previsões corretas do defensor e 698 em 1.505 incorretas. Amostras de combinações e adversários diferentes |
| Estilos | 53 dos 54 critérios atendidos em 1.860 lutas com 31 bases. O wrestling passou 29,5% do tempo no chão na amostra de 60, abaixo do alvo de 30%. Na repetição com 600 lutas, atingiu 38% e passou nos três critérios |
| Contato e movimento | 12 contatos de chute a 60 passos por segundo, 3.795 verificações de clinch e 3.836 quadros de agarramento. Troca de câmera com deslocamento zero nos marcadores dos pés |
| Interface | 29 verificações de controle no PC, 26 na janela vertical, 18 na reprise e 90 na camada de entrada. Eventos sintéticos enviados ao Godot |
| Continuidade | Carreiras da 4.1.1 com 1.326 atletas e da 4.3.0 com 1.331, ambas avançadas por quatro semanas e regravadas. Simulação de 26 semanas com 616 lutas e impressão `b98d3530451348ba` nas execuções sequencial e paralela |
| Compilação e regressão | 1.046 scripts compilados sem erros, 1.200 lutas em lote, 52 semanas como empresário e como presidente. A varredura de orientação dos pés passou em 36.524 quadros |
| Retratos | 24 atletas distintos em retrato, 2D, 3D e pesagem, por comparação de recortes. A sonda de detalhe verificou 448 cortes, 276 barbas, 90 combinações de relevo e 168 de olhos |
| Córner | Em 300 pares, o primeiro round foi idêntico. Trocando apenas o plano de manter a luta em pé por buscar a queda, as tentativas de queda no segundo round passaram de 0,03 para 2,00 nos 30 pares desse grupo. A instrução para quem estava por baixo teve efeito pequeno. Em 24 dos 30 pares, nenhum indicador do segundo round mudou |
| Pegada | O mesmo mata-leão, alterando apenas o esforço prévio dos antebraços do atacante, terminou em finalização 184 vezes em 400 tentativas com a pegada descansada e 126 em 400 com sobrecarga |
| Pacotes | Dados de jogo extraídos do APK e do pacote Windows executados no Godot 4.7.2 para Linux. Os dois concluíram Lessa × Brook em 307 lances por decisão e abriram a leitura da reprise 3D |

A bateria de 1.200 lutas registrou 11,2% de nocautes, 17,1% de nocautes técnicos, 16,4% de finalizações, 54,8% de decisões e 0,3% de empates. Houve dois combates sem resultado. Os percentuais são arredondados.

## Carreiras e cópias

O jogo agrupa os históricos com quatro ou mais lutas em um bloco de JSON comprimido com Zstd, indexado pelo identificador da ficha. O agrupamento do salvamento automático ocorre na tarefa de fundo. A marca interna NDL2 evita que uma versão antiga aceite uma ficha sem o histórico correspondente. A exportação em **Opções** expande todos os históricos e usa NDL1. O carregamento admite também os formatos anteriores. O limite do bloco é 32 MiB antes da compressão. Acima dele os históricos ficam nas fichas. O arquivo do mundo admite até 128 MiB descomprimidos.

O teste usou uma carreira gerada na 4.3.0 com 1.250 registros e uma cópia com registros repetidos para atingir 6.969. As duas foram exportadas pela 4.4.0 e reabertas na 4.3.0 e na 4.4.0 sem mudança nos históricos ou no estado do gerador aleatório. No ensaio ampliado, o tamanho binário passou de 1.219.275 a 1.215.837 bytes. O limite do teste de dez anos mede o tamanho do JSON da carreira, que já era comprimido no disco.

### Dez anos com a semente 2027

| Papel | Lutas | Crescimento médio do JSON | Maior taxa anual de finalização | Nível médio dos cinco primeiros | Resultado |
|---|---:|---:|---:|---:|---|
| Empresário | 12.104 | 661 KB/ano | 19,29% | 82,87 → 79,30 | Falhou no nível do top 5 |
| Presidente | 12.808 | 735 KB/ano | 19,52% | 82,12 → 81,58 | Passou |

O primeiro ensaio durante o desenvolvimento ultrapassou o limite de 900 KB por ano e chegou a 24,24% de finalizações no décimo ano do empresário. Agrupar os históricos e cobrar o desgaste de pegada resolveu esses dois problemas na amostra. As réguas do projeto permaneceram iguais. No empresário, a queda de 3,57 pontos entre o primeiro e o último ano excedeu o limite de 3. O nível médio dos profissionais subiu de 62,5 para 67,7 e o dos campeões passou de 85,8 para 84,2. Em uma cópia isolada, diminuir o freio do treino técnico perto do teto também falhou nesse critério, com queda de 83,0 para 79,6. A curva de treino original foi preservada.

## Desempenho

Godot 4.7.2, GL Compatibility, Linux, Mesa llvmpipe, um núcleo lógico para cada execução, sem VSync. Janela de 640 × 360 com escala interna do jogo. As duas versões usam a mesma gravação. O ensaio coleta 18 intervalos entre desenhos por configuração depois do aquecimento. RSS é o pico observado do processo em MiB e inclui o motor, o renderizador por software e alocações de níveis anteriores. A memória estática é a medida pelo Godot. O PC com placa gráfica e o Android físico podem apresentar resultados muito diferentes.

| Modo | Qualidade | FPS 4.3 → 4.4 | RSS 4.3 → 4.4 | Memória estática em MiB 4.3 → 4.4 |
|---|---|---:|---:|---:|
| 2D | Desempenho | 5,75 → 5,05 | 969 → 950 | 292,2 → 293,2 |
| 2D | Equilibrado | 5,24 → 5,77 | 965 → 948 | 292,0 → 293,1 |
| 2D | Alto | 6,03 → 5,38 | 965 → 948 | 292,0 → 293,1 |
| 2D | Ultra | 5,13 → 6,06 | 965 → 948 | 292,0 → 293,1 |
| 3D | Desempenho | 5,02 → 5,25 | 1.611 → 1.326 | 335,1 → 336,1 |
| 3D | Equilibrado | 0,86 → 1,21 | 1.842 → 1.502 | 335,6 → 336,6 |
| 3D | Alto | 0,65 → 0,85 | 2.041 → 1.690 | 335,8 → 337,8 |
| 3D | Ultra | 0,44 → 0,51 | 2.262 → 1.873 | 335,9 → 337,9 |

As quatro amostras em 3D renderizaram mais quadros por segundo. No 2D os níveis Desempenho e Alto perderam velocidade. A memória estática subiu entre 1 e 2 MiB. Há variação de carga no servidor e o ensaio é curto. Os 60 passos por segundo dos testes de movimento correspondem à frequência da simulação.

## Reprodução

Na pasta `noite-de-luta`, use Godot 4.7.2 e um perfil descartável para as telas. Os testes gráficos exigem uma janela em GL Compatibility. Omita `--pc` e use `--resolution 450x900` para a interface vertical.

```sh
godot --headless --import
godot --headless -s res://tools/check_scripts.gd
godot --headless -s res://tools/fight_continuity_probe.gd
godot --headless -s res://tools/career_archive_probe.gd
godot --headless -s res://tools/decade_gate.gd -- --role=empresario --years=10
godot --headless -s res://tools/decade_gate.gd -- --role=presidente --years=10
godot --headless -s res://tools/corner_pairs.gd -- --pairs=300 --out=/tmp/pares.csv
python3 tools/corner_summary.py /tmp/pares.csv
godot -s res://tools/design_shots.gd -- --runner=athlete_identity_sheet --out=/tmp/elenco
godot -s res://tools/design_shots.gd -- --runner=athlete_identity_sheet --out=/tmp/elenco --recuperacao
godot --headless -s res://tools/weight_chain_probe.gd
godot --headless -s res://tools/kick_motion_3d_probe.gd
godot --headless -s res://tools/direct_gamepad_test.gd
godot --resolution 720x480 -s res://tools/stance_switch_probe.gd -- "$PWD/../apoios"
godot --resolution 1280x720 -s res://tools/controller_route.gd -- --pc --out="$PWD/../controle"
godot --resolution 1280x720 -s res://tools/controller_route.gd -- --pc --reprise --out="$PWD/../reprise"
```

## Evidência e limites

O visualizador local `ABRIR.html` permite avançar de quadro em quadro e reproduzir o trecho a 0,25×. Em `Comparativo.mp4` os renderizadores das versões 4.3.0 e 4.4.0 usam os mesmos eventos gravados na 4.4.0. A sequência confere o movimento sob as mesmas decisões. A comparação entre os motores de decisão usa os 120 pares independentes.

O filme `Combate.mp4` usa 151 pares de quadros do mesmo combate e a cadência do palco 3D, com troca para a lateral. Quatro quadros do quinto lance foram recapturados após incluir a aproximação completa. O arquivo tem 15 quadros por segundo. As durações nativas da aproximação e de alguns ataques no chão diferem entre vistas. O ensaio de desgaste aplica estados controlados de suor, cansaço e cortes. A sequência técnica de chutes e kimura fornece eventos específicos ao palco. A correção da manga do árbitro e os testes finais de apoio têm capturas próprias posteriores ao início da gravação.

As capturas usam os personagens, materiais, ilustrações e trajes do projeto. Foram mantidas as fichas, as referências locais, as tatuagens e os dados faciais. O jogo ainda usa animação procedural e simulação aproximada de contato. Há oclusões, rigidez nas mãos e possível interseção entre malhas em enroscos. A verificação no Linux com Mesa llvmpipe não estabelece o desempenho de uma placa gráfica ou de um celular. O comportamento do controle físico, a vibração e a execução nativa de Windows e Android precisam de validação em hardware. O Godot ainda avisa sobre duas instâncias de ObjectDB ao encerrar algumas sondas de interface.

A sequência do chute considera [Gavagan e Sayers, 2017](https://doi.org/10.1371/journal.pone.0182645). A leitura defensiva considera a [meta-análise sobre antecipação em esportes de combate](https://doi.org/10.3389/fpsyg.2022.961960). A fadiga de pegada tem como referência o [estudo de Andreato e colegas](https://doi.org/10.1519/JSC.0000000000000819). São referências de movimento e comportamento. Os coeficientes são escolhas do jogo. Para os critérios esportivos, consulte as [regras da ABC](https://www.abcboxing.com/unified-rules/).
