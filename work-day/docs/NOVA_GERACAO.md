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

## Testes e fotos

- `--tool=nova_geracao_test --empresa=...`: 55 checagens (expressões, rosto, postura, apoio, passada,
  luz do dia, níveis, NPCs no jogo a 60 fps sem salto de quadril, câmeras novas e transição).
- `--tool=perf_npc_test --empresa=atendimento`: CPU da animação por quadro em cada nível.
- `--tool=expr_shot`: folha de expressões. `--tool=nova_geracao_shot`: dia/noite, níveis, câmeras.

## Ficou para depois

- Corpo base anatômico de verdade (MakeHuman/MPFB, ativos CC0): a regra "sem modelos importados" do
  AGENTS.md impede; precisa da decisão do Eduardo.
- Cabelo com mechas e física; roupas com física simplificada; mais peças (blazer, vestido, terno).
- Animações próprias de puxar a cadeira (as cadeiras são malha estática do escritório), apontar
  documento, entregar papel, abrir gaveta, apresentar.
- Reflexo nos vidros por captura atualizada (hoje é captura estática + SSR no alto/ultra).
