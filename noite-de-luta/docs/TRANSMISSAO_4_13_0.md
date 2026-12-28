# CagePulse MMA 4.13.0 — esquiva, transmissão e perfil Máximo

## Como testar a luta

Em **Jogar → Luta rápida**, escolha a grade e controle o canto vermelho ou azul. Para ver a encarada com os novos modelos, use dois atletas fictícios sem fotos, com os bonecos habilitados. Pesagem e Guarda usam a altura de cada lutador na mesma escala. Veja a câmera 3D com a entrada ligada antes de começar.

| Ação | Teclado | Controle padrão Xbox | Toque |
| --- | --- | --- | --- |
| Recuar com esquiva | Afaste-se do rival e pressione E | Para trás + RT | Arraste para trás e toque em Esquiva |
| Sair de lado | W ou S + E | Para cima ou baixo + RT | Direcional para cima ou baixo e Esquiva |
| Ameaçar uma entrada baixa | Avance e pressione L | Para a frente + LB + B | Avance e toque em Finta |

A frente depende do canto. No vermelho, D avança e A recua. No azul, A avança e D recua. Também funcionam as setas. O jogo registra a direção no instante do comando, inclusive durante a espera pela recuperação.

- Contra uma reta, inicie o passo pouco antes do contato. A esquiva dura 0,34 s. O apoio da perna, o fôlego e o espaço até a grade limitam o deslocamento. Sem espaço, ainda cabe esquiva de tronco.
- Se o ataque passar, procure a indicação de resposta. Há até 0,6 s depois da recuperação para aproveitar a brecha. No recuo, tente uma reta. Com o pivô, procure o corpo, o gancho ou a queda na distância adequada. O defensor ainda pode neutralizar a entrada.
- A indicação **Saída lida** avisa que o rival viu a mesma saída em ataques anteriores. A leitura perde força com o tempo. A IA do controle direto escolhe a perseguição de acordo com estilo, distância, apoio e cansaço. A simulação automática de carreira conserva o comportamento anterior.

## Imagem

Em **Opções → Gráficos**, escolha **Máximo** no perfil do aparelho antes de abrir a próxima luta. Ative a apresentação cinematográfica para usar o desfoque por profundidade. O jogo guarda a preferência do PC separada da do celular. O padrão continua automático.

No Máximo, o palco 3D usa Ultra fixo, MSAA 4× e até duas amostras por eixo de tela antes de reduzir a imagem para a janela. Numa área de luta de 1920 × 1080, o palco interno chega a 3840 × 2160. Em 16:9, o limite de área equivale a 5120 × 2880 no PC e 3840 × 2160 no celular. O painel e o placar continuam na resolução de exibição. A meta de 60 quadros por segundo depende do aparelho. Se houver aquecimento ou perda de fluidez, use o perfil adaptativo.

- Alto e Ultra habilitam nos dois sistemas a subdivisão do corpo, cabelo, barba, luz de contato, sombras da pose e lente. No Ultra há 16 amostras no desfoque da arquibancada e oito na exposição seletiva do membro em movimento. O mapa de reflexos passa a 512 × 256 com grupos de refletores. A exposição respeita o instante do contato.
- No atleta da prova, o corpo passou de 10.286 vértices em Equilibrado a 14.356 em Alto e Ultra. O penteado preso usou 759, 1.593 e 3.471 vértices, respectivamente. No modelo com barba, o Ultra chegou a 507 fitas soltas de cabelo e 1.040 de barba. Essas quantidades variam por penteado. Os retratos de encarada usam 1536 × 1536 e os de corpo inteiro chegam a 2048 de altura no Ultra.
- Entrada com parada na marca, gesto do atleta, contracampo, luz refletida e vapor junto ao portal. A apresentadora de round apoia a passada, gira e exibe a placa com as cores do evento. No visor lateral o gesto permanece em perfil.
- A lona poligonal ganha pintura dupla em perspectiva nos dois visores. O octógono 3D tem acolchoamento, presilhas e portão com ferragens externas. Ringues e arenas circulares conservam o desenho anterior.
- O árbitro muda o passo, a direção do olhar e a inclinação quando percebe risco, acompanha o golpe conectado e observa o lutador por baixo na finalização. Na reprise, a mesma reação acompanha o contracampo. A contagem do boxe permanece separada.
- A névoa usa o evento de suor, a direção do golpe, o tempo, a umidade e a potência. Uma defesa pode desviar gotas. Um golpe no vazio não cria contato. A batida na lona não recebe a névoa fina da trocação. O lote 3D comporta 64 instâncias. Movimento reduzido e Desempenho dispensam essa camada.

## Referências consultadas

A [apresentação oficial de EA Sports UFC 6](https://www.ea.com/games/ufc/ufc-6/features) trata de captura sem marcadores, identidade, janelas de contato e reação. As [notas de setembro](https://www.ea.com/games/ufc/ufc-6/news/ufc-6-september-2026-gameplay-updates) discutem resposta no solo e posturas individuais. A [atualização de novembro](https://www.ea.com/games/ufc/ufc-6/news/ufc-6-gameplay-update) distingue problemas de detecção e de legibilidade. O [boletim de dezembro](https://www.ea.com/games/ufc/ufc-6/news/ufc-6-335-patch-update) descreve, em particular, golpes registrados em recuos, o lado exposto durante esquivas e combinações depois de bloquear. Foram critérios para escolher os ensaios de direção e tempo de resposta.

O [canal oficial de UFC Undisputed Forever](https://linktr.ee/UFCUndisputedForever) identifica o projeto como uma reformulação de Undisputed 3. O [The Forever Team](https://discord.com/servers/ufc-undisputed-forever-1133007456826564608) apresenta a atualização de atletas, campeonatos e modos. Aqui a aplicação foi reforçar a identidade dos atletas e de cada evento. A documentação pública acessível não detalha a física, os materiais ou os tempos de animação do mod.

Estudo de fontes públicas escritas. Não houve acesso ao código desses jogos, sessões jogadas ou análise quadro a quadro dos vídeos externos. As escolhas de tempo, malhas, luz e efeitos são próprias do CagePulse. Os quadros de comparação foram renderizados no Godot com atletas fictícios.

## Verificação e limites

No Godot 4.7.2, execute a importação e depois cada sonda com `godot --headless -s res://tools/NOME.gd`.

- `direct_footwork_probe`, `direct_engine_test`, `direct_gamepad_test`, `direct_grapple_probe`, `direct_openings_probe`, `direct_school_test`, `direct_striking_probe` e `direct_tactics_test` somaram 13.045 verificações. Em 144 pares de ensaios, 117 recuos e 117 pivôs abriram janela. Houve 25 quedas com ângulo e 22 no controle. É uma amostra pequena. O caso da semente 88 já terminava em finalização na 4.12 e foi mantido. A semente 89 cobre a decisão em 300 s.
- `platform_quality_test`, `fight_quality_test`, `groom_3d_probe`, `presentation_motion_test` e `official_spray_probe` cobrem persistência, perfis, fios, cadência, arbitragem e replay.
- `technique_probe` e `technique_probe -- --spatial` cobriram 188 sequências e 137 impactos marcados em cada visor. A varredura `feet_scan` cobriu 36.516 quadros sem inversão do pé de apoio. `wall_grapple_probe` e `grapple_motion_probe` verificaram a grade, o clinch e o chão.
- 52 semanas em cada carreira, leitura dos saves 4.1.1 e 4.3.0, 1.440 lutas com semente 7. A impressão digital em 26 semanas e 616 lutas permaneceu `b98d3530451348ba`, em série e em paralelo.
- As capturas usaram Linux e Mesa llvmpipe. A leitura de quadros em tempo fixo não mede desempenho em hardware real. Não houve teste nativo de Windows, Android ou controle físico. A barba longa pode revelar camadas nas pontas. Ainda há risco de sobreposição no chão e nas dobras de roupa. Os testes da interface exportada avisaram sobre duas instâncias restantes ao encerrar. Os textos novos estão em português.
