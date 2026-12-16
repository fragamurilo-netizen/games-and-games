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
- Tela de mapa (M): relevo sombreado, cidades em Barlow Condensed maiúscula com contorno
  escuro, bairros só de perto, rios e lagos em azul claro, marcador coral do jogador.

## Mundo aberto

- O estado é contínuo: litoral recortado, serra, rios com meandro e várzea, nada de "quadradão".
- Rios e lagos quase sem onda (`water_calm`), mar com ondas (`water`); neblina leve de
  distância que muda de cor com a hora.
- Fachadas geradas com janelas em todas as paredes, luz acesa à noite em parte delas.

## Assets externos

Só CC0. O ambiente de nuvem "games-and-games" libera Poly Haven, ambientCG, Quaternius e
OpenGameArt para uma passada futura de texturas (PBR) e sons. Cada asset usado entra aqui
com origem e licença.

| Asset | Origem | Licença |
|---|---|---|
| Fontes Barlow / Barlow Condensed | Google Fonts | OFL (`assets/fonts/OFL.txt`) |
