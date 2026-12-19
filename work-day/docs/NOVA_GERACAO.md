# Work Day — nova geração (gráficos, personagens e animação)

O que mudou nesta frente, onde mora e como testar. Nada foi refeito do zero: tudo roda em cima do
corpo procedural (`HumanBuilder`, 60 ossos), do `HumanAnimator`, do `OfficeBuilder` e da `CameraRig`.

## Auditoria (dezembro de 2026)

| Sistema | Como estava | O que faltava |
|---|---|---|
| Modelo humano | Malha procedural única (gaiola subdividida), cabeça com olhos, pálpebras, lábios; roupa como região do corpo; LOD 0/1/2. | Rosto ainda de boneco (cabelo em capacete, pouca forma), sem base anatômica de verdade. Ver "Ficou para depois". |
| Esqueleto | 19 ossos de corpo + rosto (mandíbula, olhos, pálpebras, sobrancelhas, cantos da boca) + dedos. | — |
| Animação | Procedural por pose, transição por mistura, passo ligado à velocidade, IK de perna no assento. | Rosto com um "sorriso" só; de pé parado como estátua; passo sem aceleração; `lod` da animação nunca era ligado. |
| Interações | Digitar, celular, comer, reunião, conversa com olhar para o outro, café. | Sentar/levantar rápidos (0,65 s). |
| Render | Forward+, Filmic, SSAO, SSIL, glow, fog, TAA, sol com 2 cascatas. | Sem níveis de qualidade; dia e noite só mudavam a força do sol. |
| Câmera | Gerencial, terceira e primeira pessoa com colisão por caixas. | Sem câmera de mostrar, troca com corte seco. |
| Escritório | Muito detalhe de mesa e parede. | Sem cabos, teto liso. |

## Expressões e linguagem corporal

- `scripts/actors/expression.gd` (`NpcExpression`) e `data/expressoes.json`.
- Emoções: neutro, feliz, cansado, irritado, ansioso, concentrado, preocupado, entusiasmado,
  frustrado, confiante, desinteressado.
- Cada emoção tem rosto (sobrancelha, franzir, inclinação da sobrancelha, pálpebra, olhar baixo,
  quanto o olhar passeia, boca aberta e larga, sorriso), postura (coluna, peito, ombros, cabeça,
  inclinação, respiração, inquietação) e jeito de andar (braço, balanço, passada).
- A escolha é por fórmulas (Expression do Godot) sobre o estado do funcionário, os traços, o que ele
  está fazendo e a bronca ou o elogio recente do chefe (somem em ~90 min de jogo). Ganha a maior; o
  peso é a intensidade. O rosto muda em ~0,5 s e o corpo em ~1,5 s.
- O chefe usa `chefe` do mesmo arquivo.

## Animação

- De pé: troca de apoio entre as pernas a cada 6–14 s (joelho livre dobra, quadril cai do lado livre,
  tronco compensa), balanço de equilíbrio, pé batendo quando inquieto.
- Respiração com ritmo e profundidade da emoção, ombros subindo na inspiração.
- Andar: passada pela velocidade (devagar = passo curto), aceleração e frenagem do passo no Worker,
  inclinação para dentro da curva e cabeça virando antes do corpo; braço e balanço pela emoção.
- Sentar leva ~1,15 s e levantar ~1 s (antes 0,65 s).
- Quem está parado olha o chefe que passa perto (medo e sociabilidade aumentam, disciplina concentrada
  diminui).
- LOD: o Worker liga `anim.lod` pela distância da câmera e pelo quadro (fora da tela anima menos);
  o rosto só anima até `npc_rosto_m`.

## Gráficos

- `scripts/fx/graphics_quality.gd` e `data/graficos.json`: baixa, média, alta, ultra. Menu inicial
  ("Gráficos") e F8 no jogo. Liga resolução 3D (FSR abaixo de 1), AA (FXAA, MSAA, TAA), tamanho e
  suavidade da sombra, alcance da sombra, SSAO, SSIL, SSR, brilho, névoa volumétrica (raios de luz
  pela janela), sombra de até 8 luminárias (ultra), detalhe de malha e distâncias de LOD dos NPCs.
- Tonemap AgX, sol com 4 cascatas e penumbra.
- Dia: chaves por hora em `graficos.json` (sol, cor do sol, céu, ambiente, luminárias, cidade).
  Manhã de sol baixo e sombra comprida, tarde dourada, fim de tarde alaranjado, noite azul com a luz
  de dentro quente e forte. Luzes acesas das 7h às 21h30.

## Câmeras

- Cinema (C): órbita lenta com raio e altura respirando, troca de pessoa a cada 12 s se ninguém
  estiver na ficha, desfoque de fundo no alto e no ultra.
- Observar (O): por cima do ombro de quem está na ficha (ou do chefe).
- Todas as trocas deslizam em 0,7 s. As câmeras de mostrar usam as mesmas caixas de colisão.

## Escritório

- Mesas com cabo do monitor e do teclado (curva Catmull-Rom), amarra-cabos, régua com LED e tomada
  de piso.
- Teto com sprinklers em grade de 3 m, detector de fumaça e difusor linear de ar. Some no nível baixo.

## Corpo MakeHuman (fase 2)

O Eduardo escolheu usar o MakeHuman como corpo base. O Blender não baixa do ambiente de nuvem, então os
dados do MPFB 2 (malha, alvos, pesos e esqueleto, todos CC0) são convertidos direto por
`tools/content/gerar_makehuman.py` para `assets/humanos/makehuman/` (7,6 MB).

- `MhBody` aplica os alvos de adulto (idade 25 a 90 pela idade do funcionário, gênero, peso, músculo,
  altura, etnia pela ancestralidade ou pelo tom de pele, busto) e os genes do rosto e do corpo de
  `data/makehuman.json` (nariz, boca, olhos, queixo, mandíbula, maçãs, orelhas, ombros, quadril...).
- A pose A do MakeHuman é levada para a pose de descanso do nosso esqueleto de 60 ossos; os pesos do
  MakeHuman são somados nos nossos ossos (rosto: mandíbula, olho, pálpebra, sobrancelha, cantos da boca).
  Todas as animações e expressões da fase 1 funcionam sem mudança.
- Pele com lábios, unhas e pálpebras pelas máscaras das texturas do MakeHuman e sobrancelha pintada.
- Roupa como casca sobre a malha justa do MakeHuman, cortada por pixel na gola, manga e barra; calça
  cai reta a partir do joelho (`reto` da peça) e manga solta (`caimento`); saia, calçado com sola.
- Cabelo: casca rente ao crânio com linha da testa, das têmporas e da nuca por penteado; cabelo
  comprido usa o molde de cabelo do MakeHuman só no que cai abaixo da orelha; rabo e coque.
- Acessórios do corpo antigo (crachá, gravata, relógio, pulseira, aliança, brincos, colar, headset)
  apoiados nos pontos deste corpo (função comum `HumanBuilder.accessories_on`).
- Níveis de detalhe gerados pelo simplificador do Godot (até 7 níveis por superfície).
- Braços cruzados refeitos (antes as mãos se cruzavam em X na frente do peito).
- Foto: `--tool=mh_shot --empresa=... [--n=6] [--pose=digitar] [--ids=a,b] [--rot=70] [--procedural=1]`.

## Pesquisa e o que entrou dela (fase 3)

O Eduardo autorizou buscar na internet técnicas, ferramentas e material de usuários e aplicar.

- **Captura de movimento real** (Universal Animation Library do Quaternius, CC0; cópia em glTF no
  GitHub, porque o itch.io e o OpenGameArt não abrem daqui): `tools/content/gerar_mocap.py` passa 13
  clipes para o nosso esqueleto (336 KB). O encaixe acha, por personagem, o giro que leva a direção de
  cada osso de origem para a do nosso osso, então serve para qualquer altura e proporção.
  - Andar: corpo inteiro do clipe, no compasso da passada; 30% andam no passo "formal". O balanço do
    quadril diminui em quem anda rápido e a mistura parado/andar é suavizada no tempo.
  - De pé e conversando: tronco, braços, cabeça e dedos do clipe parado ou falando; as pernas e a troca
    de apoio continuam as nossas; cruzar os braços, mãos para trás e olhar o relógio entram por cima.
  - Emoção, olhar, xícara, gestos de conversa e rosto continuam por cima de tudo.
- **Pele com espalhamento de luz** (`sss_mode_skin`), a mesma base do projeto HumanShaders (MIT).
- Saia e vestido com forro da mesma cor e peso dividido entre as pernas: não rasgam nem mostram pele
  ao andar.
- Levantar da cadeira leva 1,25 s (antes 1 s).
- Pesquisado e deixado para depois: cabelo por fios (TressFX, pago), shader de olho com refração
  (HumanShaders), clipes de sentar/levantar da biblioteca (precisam casar com a altura das cadeiras).

## Cabelo, pele e texturas (fase 4)

- Ativos de sistema do MakeHuman (CC0, pacote hm08 no GitHub): `tools/content/gerar_makehuman_texturas.py`.
- **Pele**: seis camadas de detalhe (jovem, meia-idade e idoso, mulher e homem) com poros, rugas,
  barba rala e rubor tirados das peles do MakeHuman. A média de cada região é calculada só com pixels de
  pele, então o tom escolhido para cada personagem continua igual. Relevo fino vem do canal alfa.
- **Cabelo em cartões**: mechas com transparência cortada por pixel, cor do personagem e brilho
  esticado ao longo do fio (`character_cards.gdshader`). Cada cartão é preso à malha base como no
  MakeHuman, então acompanha o formato de cada cabeça. Penteado do jogo -> cabelo em `MhBody.HAIR_CARDS`.
  O couro cabeludo continua por baixo.
- **Sobrancelhas e cílios** em cartões, com o peso dos ossos do rosto (sobem e piscam com a expressão).
- Olho com esclera creme e cantos rosados; malha de camiseta mais fina (jérsei).

## Roupas modeladas e cabelo melhor (fase 5)

- Camiseta, camisa, polo, blusa social, moletom (jaqueta), jeans, calça social, bermuda, saia social,
  sapato, tênis e bota usam roupas modeladas do MakeHuman (`MhBody.TOPS`, `BOTTOMS`), presas à malha
  base: dobras, gola, bolsos, costuras e caimento de verdade, na cor de cada personagem
  (`character_cloth.gdshader`; jeans mantém o desbotado). Regata, vestido, legging e as outras saias
  continuam em casca. A pele por baixo some pela lista da própria roupa.
- Camisa para dentro (ou por cima de casca) some abaixo da cintura; calça por baixo de camiseta solta
  encosta no corpo onde a barra passa.
- Cabelo: corte mais alto (mechas finas) e uma segunda passada macia para as pontas; coque solto,
  trança francesa, bobs e curtos da comunidade.

## Testes e fotos

- `--tool=nova_geracao_test --empresa=...`: 55 checagens (expressões, rosto, postura, apoio, passada,
  luz do dia, níveis, NPCs no jogo a 60 fps sem salto de quadril, câmeras novas e transição).
- `--tool=perf_npc_test --empresa=atendimento`: CPU da animação por quadro em cada nível.
- `--tool=expr_shot`: folha de expressões. `--tool=nova_geracao_shot`: dia/noite, níveis, câmeras.

## Ficou para depois

- No corpo MakeHuman: colarinho, botões e cinto (o corpo antigo tem), barba, cílios, chapéu e gola
  mais lisa (a borda segue os triângulos da malha justa).
- Cabelo com mechas e física; roupas com física simplificada; mais peças (blazer, vestido, terno).
- Animações próprias de puxar a cadeira (as cadeiras são malha estática do escritório), apontar
  documento, entregar papel, abrir gaveta, apresentar.
- Reflexo nos vidros por captura atualizada (hoje é captura estática + SSR no alto/ultra).
