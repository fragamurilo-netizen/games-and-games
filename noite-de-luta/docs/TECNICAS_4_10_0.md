# CagePulse MMA 4.10.0 • Técnicas e movimento

## Como assistir

No menu principal, abra **CagePulse TV**. Escolha uma das três duplas e entre em **Técnicas**. A lista de cima escolhe a família. A segunda escolhe a demonstração. Teste **Direto**, depois **Chutes altos → Chute alto**. Selecione **Parar no contato** para reiniciar o lance e parar no quadro marcado. Use **Retomar** para observar a volta à guarda.

Há controles para alternar o atacante, reduzir a velocidade para metade ou um quarto, repetir e mudar de 2D para 3D. Os golpes em pé também podem ser vistos na defesa. A linha branca marca o ponto de contato do golpe na barra de tempo. Nos encadeamentos, as divisões separam ações e cada trecho da barra mostra a fase da sua ação. No 3D há câmera de TV, lateral, aérea e reversa.

| Grupo | Demonstrações |
| --- | ---: |
| Jabs e diretos | 23 |
| Ganchos, cruzados e uppercuts | 24 |
| Outros socos | 9 |
| Chutes baixos, no tronco e altos | 16 + 21 + 15 |
| Joelhadas e cotoveladas | 14 + 15 |
| Distância | 3 |
| Clinch | 6 |
| Quedas e puxada para a guarda | 15 |
| Chão | 10 |
| Finalizações | 17 |
| **Total** | **188** |

As demonstrações são roteirizadas. Por exemplo, para ver o triângulo por baixo, o adversário derruba, o atleta trabalha da guarda e o adversário tenta escapar. A tela monta eventos a partir das tabelas do motor e das posições permitidas por cada finalização. Usa a dupla de exibição em um mundo próprio. A carreira e a decisão dos combates continuam a cargo da simulação.

## O que muda na luta

- **Entrada.** Na apresentação agitada, em festa ou em esquiva, o atleta acelera, trota com fase aérea e desacelera antes da escada. A distância percorrida sincroniza os pés, a equipe e a câmera. A perna é medida no próprio modelo. A opção de reduzir movimento preserva a caminhada. O trote é procedural e a caminhada 3D usa as capturas já presentes no jogo.
- **Movimentação no octógono.** Na aceleração em guarda, o pé traseiro impulsiona o corpo e a perna dianteira recebe a carga. O tronco acompanha o deslocamento com atraso. O estudo prioriza o lado do evento ou quem se deslocou. A reação considera nível, estilo, espaço e fadiga. Em reprises antigas sem indicação de iniciativa, o relógio do evento desempata.
- **Trocação.** Os 137 golpes de FightEngine.STRIKES usam as curvas existentes, agora com tempos relativos diferentes para tronco, ombros, cotovelos, quadril e joelhos na ida e na volta. O desfecho só aumenta a rotação no vazio após o marco de contato. A troca entre a captura de guarda e o chute mantém o antepé com carga na lona.
- **Corpo a corpo.** A apresentação distingue pegadas e entradas em uma e duas pernas, tornozelo, quadril e projeções. A raspagem separa as trajetórias das bacias. Há correção de apoios para joelhos e cotovelos perto do piso e de punhos na kimura e americana espelhadas.
- **Aparência.** O retrato separa a projeção da íris da forma das pálpebras, ajusta orelhas, mandíbula, pescoço e ombros e muda a luz de estúdio. O cache passa para 111. No 3D há redistribuição do volume dos braços e tronco, suavização de peitoral, serrátil e escápulas e mudanças na resposta da pele e do suor à iluminação.

A observação de [boxe e muay thai](OCTOGONO_4_7_0.md#observação-de-movimento) ajudou a separar apoio e extensão e a atrasar a resposta ao sinal do adversário. O material de referência é qualitativo e não foi incorporado ao jogo. A biblioteca cobre o catálogo do CagePulse. Variações próximas compartilham curvas e soluções de contato. Não há captura individual para cada golpe do MMA.

## Verificação reproduzível

Use Godot 4.7.2 na pasta do jogo com perfil de usuário de teste. Para gerar imagens, use um monitor com OpenGL ou Xvfb e troque o caminho de saída se necessário.

```bash
godot --headless --import
godot --headless -s res://tools/check_scripts.gd
godot --headless -s res://tools/run_cycle_probe.gd
godot --headless -s res://tools/technique_probe.gd
godot --headless -s res://tools/technique_probe.gd -- --spatial
godot --headless -s res://tools/guard_flow_probe.gd -- --detail
godot --headless -s res://tools/strike_contact_3d_probe.gd
godot --headless -s res://tools/strike_contact_3d_probe.gd -- --hz=30
godot --headless -s res://tools/kick_motion_3d_probe.gd
godot --headless -s res://tools/kick_motion_3d_probe.gd -- --30 --south
godot --headless -s res://tools/angle_contact_probe.gd
godot --headless -s res://tools/grapple_motion_probe.gd
godot --headless -s res://tools/clinch_motion_probe.gd
godot --headless -s res://tools/wall_grapple_probe.gd
godot --headless -s res://tools/athlete_proportions_probe.gd
godot --headless -s res://tools/feet_scan.gd
godot --resolution 576x560 --rendering-method gl_compatibility --audio-driver Dummy -s res://tools/walkout_sheet.gd -- --out=/tmp/trote.png --w=576 --h=560 --ent=agitado --quem=0 --at=0.55,1.64,1.78,2.04,2.32,3.76,4.55,8.72,9.66
```

O teste do catálogo percorre os dois palcos em execuções separadas. Confere término, coordenadas finitas, presença dos marcos dos 137 golpes e preservação do estado aleatório do mundo. Os testes específicos de contato medem uma amostra de técnicas. A medição do trote considera a posição solicitada ao esqueleto, antes da solução final das articulações. As medidas não certificam a ausência de interseções em todas as poses ou a qualidade visual de toda combinação de peso, roupa e câmera.

Na validação da 4.10.0 passaram 9.297 quadros no palco lateral e 10.958 no espacial a 30 Hz. Nove entradas amostradas a 120 Hz incluíram 1.224 quadros de apoio e 353 de voo no trecho em trote. No teste de guarda, o pico de deslizamento 3D a 60 Hz caiu de 0,04964 para 0,03135 unidade do palco com a correção no início do chute. O limite do teste é 0,036. O valor inicial é de uma compilação intermediária. A 4.9.0 tinha 0,02371 na mesma medição a 60 Hz e 0,06323 a 30 Hz. A 4.10.0 teve 0,01153 a 30 Hz.

O teste dos pacotes abriu Técnicas, alternou entre os dois palcos, conferiu a pausa no chute alto e entrou na sequência do triângulo. Nos dados de cada exportação, o duelo de controle produziu os mesmos 354 eventos e terminou em nocaute técnico. O teste abriu a reprise 3D e a leitura do combate. A simulação separada cobriu 1.200 lutas, 52 semanas em cada papel e a retomada de saves 4.1.1 e 4.3.0.

## Limites conhecidos

O rosto do modelo em movimento ainda tem menos detalhe que o retrato de estúdio. Cabelo, dedos, tecido e sombras de contato continuam identificáveis como gráficos de jogo. Algumas descidas para a guarda ainda sobrepõem silhuetas. Há avisos de objetos na saída dos testes gráficos e traduções secundárias incompletas. Os testes locais usam Godot em Linux e renderização de compatibilidade por software. A instalação nativa e o desempenho em Windows e Android precisam de medição em hardware.
