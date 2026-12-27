# CagePulse 4.0.6 · Modele seu atleta

No **MMA**, abra **Visual** na ficha do atleta que você pode editar. No **Boxe → Carreira**, toque em **Personalizar atleta** na escolha inicial. Depois da contratação, o botão fica na tela da carreira e na ficha dos atletas da sua academia enquanto não houver luta marcada.

## Do rosto ao uniforme

1. Abra **Corpo → Porte → Modelar em 3D**. Arraste um dos seis pontos laterais. Cada ponto controla duas medidas. Nos ombros, mova na horizontal para alterar a largura e na vertical para ajustar o volume dos deltoides. Para afinar o resultado, use as duas barras.
2. Arraste fora dos pontos para girar o modelo. Confira a silhueta de frente, de lado e de costas. Para comparar sem mexer nos valores, mantenha **Ver antes** pressionado. **Restaurar** devolve as duas medidas da região selecionada ao estado em que você abriu a modelagem.
3. Troque para **Rosto** na mesma janela ou abra **Rosto → Forma → Modelar em 3D**. Confira o espaço entre os olhos de frente. Gire para o perfil ao mudar a ponte do nariz ou o queixo.
4. Use **Aplicar** na modelagem. No editor, **Desfazer** reverte o conjunto desses ajustes de uma vez. O botão **Aplicar** do editor confirma as mudanças na ficha.
5. Em **Roupa → Detalhes**, escolha recorte, acabamento da barra, identificação e cor das luvas. No boxe também há cor das botas. Veja o conjunto nas vistas **Corpo**, **Guarda** e **3D**. Em **Roupa → Kits**, escolha uma das três vagas e toque em **Guardar** ou **Substituir**. Use **Vestir** para recuperar o conjunto e **Aplicar** para terminar.

| Região do rosto | Ajustes | Região do corpo | Ajustes |
| --- | --- | --- | --- |
| Crânio | Largura e comprimento | Ombros | Largura e deltoides |
| Olhos | Distância e abertura | Tórax | Caixa torácica e peitorais |
| Maçãs | Volume e profundidade da órbita | Braços | Bíceps e antebraços |
| Nariz | Largura e ponte | Cintura | Largura e altura |
| Boca | Largura e volume dos lábios | Coxas | Quadríceps e posteriores |
| Maxilar | Mandíbula e queixo | Pernas | Volume e inserção das panturrilhas |

No boxe, ajuste altura, envergadura e peso habitual em **Corpo → Medidas** antes de escolher o primeiro atleta. A categoria limita o peso. Depois da escolha, você pode mudar a aparência sem mexer nessas medidas, nas habilidades ou no cartel. Se houver luta marcada, conclua o compromisso antes de editar de novo. As reprises guardam o visual usado naquela noite.

## Como se aproximar de uma referência

Em **Ajustar rosto por foto** ou **Ajustar corpo por foto**, escolha até quatro fotos suas ou autorizadas do mesmo adulto. Prefira luz uniforme e distância suficiente para evitar distorção da lente. Para o rosto, combine uma imagem de frente e outra de perfil a 90° com a orelha e a ponta do queixo visíveis. Para o corpo, use uma imagem dos pés à cabeça em postura neutra, com roupa esportiva ajustada.

Alinhe os pontos de cada foto e confira as medidas antes de aceitar. As imagens ficam no aparelho. O editor recebe os ajustes aceitos. Compare as vistas de frente e de perfil e termine na modelagem manual. Cabelo, barba, marcas e peças de roupa têm controles próprios.

As demonstrações usam atletas adultos fictícios. A modelagem estima proporções. Uma foto sem escala não determina todas as dimensões nem reproduz automaticamente a identidade de alguém. O 2D desenha o atleta e o 3D usa uma malha articulada. As duas vistas compartilham os ajustes, mas usam luz e materiais diferentes.

## O que mudou na imagem

- O físico distribui volume pelos ombros, peito, dorso, cintura, braços e pernas. A forma acompanha o porte, a musculatura e a gordura corporal.
- O rosto ganhou relevo nas órbitas, nariz, maçãs, boca, mandíbula e orelhas. O estúdio tem três luzes e permite conferir os traços sob ângulos diferentes.
- As luvas fechadas e as botas do boxe acompanham os punhos e os pés. No MMA, as luvas deixam os dedos livres e os pés ficam descalços. Os recortes incluem clássico, diagonal, duplo e espinha.
- Para comparar a 4.0.5 com a 4.0.6, baixe **Comparar.html** e abra em um navegador. Escolha o atleta e a vista, arraste a divisão e use o zoom. As 24 imagens estão no próprio arquivo. A comparação inclui as mudanças de iluminação do estúdio.
- O vídeo **Estudio-3D.mp4** mostra duas câmeras lado a lado. A órbita e as expressões foram preparadas para a demonstração. As capturas **Boxe-3D.png** e **MMA-3D.png** mostram o enquadramento das lutas.

## Verificação da versão 253

| Ensaio local | Resultado |
| --- | --- |
| Carga de scripts no Godot 4.7.2 | 980 scripts, nenhum erro |
| Anatomia da malha de 32 atletas | Diferença média de 0,89% entre a massa estimada pelo teste e a ficha. Maior diferença de 3,21% |
| Variação de físico e equipamento | 68 verificações do físico e 78 do uniforme. Nenhuma falha |
| Rosto no estúdio e na luta | Proporções comparadas em dois adultos fictícios |
| Editor com imagem | 34 verificações em 1440 × 900 e outras 34 em 390 × 844. Estúdio de fotografia com 31 verificações |
| Pés em movimento | 36.614 quadros sem inversão detectada pelo teste |
| Boxe | 32 noites, 512 lutas paralelas e 120 reprises. Uma carreira da 4.0.4 repetiu os resultados das 19 gravações e retomou o intervalo |
| MMA | 1.200 lutas, 52 semanas por papel e a mesma referência em 26 semanas com execução sequencial e paralela |

O teste de massa verifica a consistência interna do modelo. Ele não mede semelhança com uma pessoa real. Ainda podem aparecer sombras fortes sob os peitorais em corpos muito definidos e sobreposições de roupa em poses extremas. A vista frontal monta o retrato em segundo plano e pode mostrar a cabeça lisa por alguns instantes.

## Pacotes de teste

O APK de teste usa o identificador `com.noitedeluta.mma.controle`, versão 253, com assinatura de teste v2 e v3 para ARM de 32 e 64 bits. No Windows x64, extraia a pasta inteira e mantenha o executável e o arquivo PCK juntos. O projeto de iOS precisa de um Mac com Xcode e assinatura para gerar o IPA. O arquivo Godot contém o projeto com os identificadores originais.

No Godot para Linux, as 21 verificações de cada exportação passaram sobre os dados do APK, do Windows e do projeto de iOS. Entre elas estão personalização do boxeador, retomada da luta, controle em 2D e troca para 3D. As capturas usam o renderizador de compatibilidade. As dimensões de tela são simuladas. Desempenho e toque em aparelho físico e a execução nativa no Windows e no iOS ainda precisam de conferência. O Godot apontou objetos pendentes ao sair de alguns testes e avisou sobre uma propriedade da tela de abertura do iOS.
