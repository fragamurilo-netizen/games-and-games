# Estilo visual

Meta do dono: detalhe de verdade, no nível de The Sims 1, The Precinct e Project Zomboid,
sem cara de "low-poly" nem de jogo feito às pressas. Tudo com identidade própria.

## Mundo

- Câmera isométrica ortográfica (38°), gira de 90 em 90°, zoom na rodinha.
- Malhas procedurais com quinas arredondadas e normais suaves (`MeshBatch.rbox`, `loft`,
  `tube`, `extrude` com chanfro). Nada de caixa crua à vista.
- Materiais por padrão procedural no shader `surface` (azulejo, tijolo, reboco, madeira,
  pedra portuguesa, piso, carpete, telha…), com bump, variação e sujeira leve; cores em
  `data/surfaces.json`.
- Rua brasileira de verdade: asfalto com trilha de pneu, mancha de óleo, remendo e trinca
  selada, sarjeta de concreto com folha e limo; tinta das faixas gasta pela idade da rua.
  Calçada que muda de lote em lote (cimento velho, ladrilho hidráulico, pedra portuguesa,
  granito, intertravado, calçada verde), meio-fio caiado ou de granito, amarelo nas esquinas,
  rampa rebaixada com piso tátil, boca de lobo, gola de árvore com tronco caiado, capim nas
  juntas. Poste de concreto duplo T com transformador e o emaranhado de fios e cabos,
  padrão de energia nas casas, lixeira de grade, orelhão, banca, frades e placas.
- Contorno fino de "maquete" (`outline.gdshader`) e oclusão de ambiente.
- Interiores só aparecem depois de abertos (porta, janela, buraco). Recorte do prédio onde o
  jogador está (andar de cima some) e raio-x curto em volta dele só dentro desse prédio.
- Dia e noite com sol, lua, céu procedural, postes e janelas acesas.

## Gente e veículos

- Corpo com proporções reais por idade, sexo, peso e músculo; pele e cabelo herdados dos pais;
  roupas com padrão de tecido no shader `character`.
- Carros com carroceria por seções (planta arredondada, capô, cabine, colunas, para-choques
  envolventes), vidro escuro reflexivo, faróis e lanternas que acendem, placa Mercosul.

## Interface

- Painéis escuros translúcidos com cantos de 8–14 px, sombra suave, Barlow e Barlow Condensed
  (OFL), números grandes condensados, acento coral `#ff6b4a` (pôr do sol de Porto Aurora) e
  verde-água `#3cc8c0`.
- Minimapa arredondado que gira com a câmera; avisos com barra colorida à esquerda; teclas em
  "keycap"; balões de fala brancos sobre as pessoas; dossiê com barras de necessidade.

## Retratos

Retratos de diálogo dos personagens da história (cap. 20.2, "Retrato e caixa de fala"):

- **Busto semi-realista pintado**, pinceladas visíveis mas rosto legível; vista 3/4, olhar
  levemente para fora do quadro; do meio do peito para cima.
- **Luz quente** de fim de tarde vindo de um lado, sombra fria do outro; fundo da cidade do
  personagem bem desfocado (orla, torre, serra, rio, capital), sem texto nem marca legível.
- Figurino e detalhes da ficha (`docs/gdd/historia/mare-alta-elenco.md`, "Em cena" e cores de
  figurino). Idade e corpo como na ficha; nada de embelezar nem caricaturar.
- **Expressões**: `neutra`, `feliz`, `brava`, `triste` (mínimo); mesma pose e luz entre elas,
  muda só rosto e ombros.
- **Formato**: 512×512 PNG, sem moldura (a moldura é da interface), sem transparência,
  `assets/retratos/<id_personagem>_<expressao>.png`.
- Arte 100% original. Retrato gerado por ferramenta ou encomendado entra aqui na tabela de
  assets com origem e licença.

## Assets externos

Só CC0. O ambiente de nuvem "games-and-games" libera Poly Haven, ambientCG, Quaternius e
OpenGameArt para uma passada futura de texturas (PBR) e sons. Cada asset usado entra aqui
com origem e licença.

| Asset | Origem | Licença |
|---|---|---|
| Fontes Barlow / Barlow Condensed | Google Fonts | OFL (`assets/fonts/OFL.txt`) |
