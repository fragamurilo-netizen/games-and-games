# Estilo visual

Meta do dono: detalhe de verdade, no nível de The Sims 1, The Precinct e Project Zomboid,
sem cara de "low-poly" nem de jogo feito às pressas. Tudo com identidade própria.

## Mundo

- Câmera isométrica ortográfica, inclinação padrão de 38°. O giro é contínuo. Home volta à diagonal mais próxima. A velocidade e o sentido do carro mudam o enquadramento.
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
- Contorno fino e oclusão de ambiente. A névoa de `outline.gdshader` usa a distância de cada ponto à câmera. Uma parede perto da lente conserva a cor local mesmo com o horizonte coberto.
- Na rua, as paredes ficam sólidas. Só a silhueta do jogador encoberto é destacada. No hall, os apartamentos permanecem fechados. A câmera faz o recorte interno conforme o andar e a unidade em que o personagem entrou.
- Os dez padrões de calçamento e as paletas de fachada seguem o bairro. O atlas de `revestimentos.dat` distribui poeira, maresia, umidade e fuligem na escala da cidade. Na praia, a areia junto ao mar escurece e o avanço da água apaga as pegadas.
- Grama, folhas, terra, pedra, casca e ramos usam texturas próprias, desenhadas por `tools/content/texturas_natureza.py` em `assets/textures/natureza/`. O chão tem parallax perto da câmera.
- Árvore tem tronco com casca, galhos e ramos de folha. Copa em bola lisa não entra mais. Pedra tem faces quebradas e relevo, nunca um domo.
- Perto da câmera cresce capim 3D (`grass_field.gd`). Além das células montadas, a mata continua em moitas desenhadas (`far_forest.gd`) e em copas no relevo.
- Asfalto e calçada envelhecem de perto: tinta em lascas, trinca, remendo, tampa de bueiro, sarjeta suja e beirada quebrada na estrada (`road_wear.gdshaderinc`).
- Objeto do catálogo se monta com a construção real: pé, travessa, parafuso, dobradiça, letreiro. A malha de longe sai da mesma receita, sem as peças miúdas.
- Dia e noite com sol, lua, céu procedural, postes e janelas acesas.

## Gente e veículos

- O corpo parte da malha HM08 do MakeHuman. Os adultos preservam proporções naturais. Maçãs do rosto, queixo, nariz, sobrancelhas, cabelo e material da pele ajudam a reconhecer cada pessoa à distância.
- O guarda-roupa de `data/life/figurino.json` combina a ocasião, o trabalho, o clima e os recursos do morador. Manter rosto, corpo e óculos de grau nas trocas de roupa. Para conferir, rode `--tool=preview_figurino --out=/tmp/figurino` com tela.
- Carros com carroceria por seções (planta arredondada, capô, cabine, colunas, para-choques
  envolventes), vidro escuro reflexivo, faróis e lanternas que acendem, placa Mercosul.
- A carga das picapes, pranchas e bagagens de teto usa o ponto de montagem da carroceria. Para revisar os modelos de transporte e animais lado a lado, rode `--tool=preview_catalogo --out=/tmp/catalogo` com tela.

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

As malhas e texturas externas são CC0. Os materiais de via usam a escala física da
captura e filtragem com mipmaps. A sinalização, o mosaico e o desgaste variam
por trecho no shader do jogo. As fontes seguem a licença OFL.

| Asset | Origem | Licença |
|---|---|---|
| Asfalto, cor, normais e rugosidade | [Clean Asphalt](https://polyhaven.com/a/clean_asphalt), Dimitrios Savva | [CC0 1.0](https://polyhaven.com/license) |
| Asfalto envelhecido, cor | [Asphalt 04](https://polyhaven.com/a/asphalt_04), Jenelle van Heerden e Sergej Majboroda | [CC0 1.0](https://polyhaven.com/license) |
| Concreto das calçadas e vielas, cor, normais e rugosidade | [Concrete Pavement 02](https://polyhaven.com/a/concrete_pavement_02), Charlotte Baglioni | [CC0 1.0](https://polyhaven.com/license) |
| Cascalho das vicinais e estradas de terra, cor, normais e rugosidade | [Gravel Road](https://polyhaven.com/a/gravel_road), Amal Kumar | [CC0 1.0](https://polyhaven.com/license) |
| Areia seca (2 m), cor, normais OpenGL, ARM e altura em 2K | [Sand 03](https://polyhaven.com/a/sand_03), Charlotte Baglioni | [CC0 1.0](https://polyhaven.com/license) |
| Areia úmida (1,87 m), cor, normais OpenGL, ARM e altura em 2K | [Damp Beach Sand 02](https://polyhaven.com/a/damp_beach_sand_02), Dimitrios Savva | [CC0 1.0](https://polyhaven.com/license) |
| Reboco (4 m), cor, normais OpenGL e ARM em 2K | [Plastered Wall 03](https://polyhaven.com/a/plastered_wall_03), Rob Tuytel | [CC0 1.0](https://polyhaven.com/license) |
| Concreto envelhecido (3 m), cor, normais OpenGL e ARM em 2K | [Dirty Concrete](https://polyhaven.com/a/dirty_concrete), Rob Tuytel | [CC0 1.0](https://polyhaven.com/license) |
| Fontes Barlow / Barlow Condensed | Google Fonts | OFL (`assets/fonts/OFL.txt`) |
| Malha `assets/characters/hm08.tres` e perfis `assets/characters/makehuman.tres` | [MakeHuman HM08, base.obj](https://github.com/makehumancommunity/makehuman/blob/a8bc2d54ff0ac92e78ff71431b1023eda42bf482/makehuman/data/3dobjs/base.obj) e [24 alvos de idade e sexo](https://github.com/makehumancommunity/makehuman/tree/a8bc2d54ff0ac92e78ff71431b1023eda42bf482/makehuman/data/targets/macrodetails) | [CC0 1.0](https://github.com/makehumancommunity/makehuman/blob/a8bc2d54ff0ac92e78ff71431b1023eda42bf482/LICENSE.ASSETS.md), Data Collection AB, Joel Palmius, Jonas Hauquier |
| Vozes dos moradores, `assets/vozes/*.voz` | Gravadas para o jogo por `tools/content/vozes.py` com o sintetizador [Kokoro-82M](https://github.com/hexgrad/kokoro) (não imita ninguém real) | O modelo é Apache 2.0 e não vai no jogo; as gravações são próprias |
| Pesos da malha HM08 | [default_weights.mhw do MakeHuman](https://github.com/makehumancommunity/makehuman/blob/a8bc2d54ff0ac92e78ff71431b1023eda42bf482/makehuman/data/rigs/default_weights.mhw) | CC0, Data Collection AB, Joel Palmius, Jonas Hauquier |
| Pele dos moradores, `assets/textures/gente/pele/` (8 camadas: jovem e idoso, pele clara e escura, mulher e homem) | Pacote oficial `makehuman_system_assets_cc0.zip` do MakeHuman Community (files.makehumancommunity.org), SHA-256 `b542127a8e25547c7c29c19f2d1d2adb9a664c80396ecd694095dbc8028a0107`: peles `young_` e `old_` `caucasian` e `african`, `female` e `male` | CC0 1.0 (declarada no cabeçalho de cada arquivo do pacote), Data Collection AB, Joel Palmius, Jonas Hauquier |
| Cabelos em mechas, dentes e língua, `assets/characters/hm08_pecas.tres` e `assets/textures/gente/fios/` | Mesmo pacote: cabelos `afro01`, `bob01`, `bob02`, `braid01`, `long01`, `ponytail01` e `short01` a `short04`; sobrancelhas `eyebrow001`, `005`, `009` e `012`; `teeth_base`; `tongue01` | CC0 1.0, Data Collection AB, Joel Palmius, Jonas Hauquier |
| Íris e veias do olho, `assets/textures/gente/olho.png` | Mesmo pacote: `eyes/materials/brown_eye.png`, recortado em volta da íris e guardado só como detalhe (a cor do olho é a da ficha) | CC0 1.0, Data Collection AB, Joel Palmius, Jonas Hauquier |
| Movimentos gravados `assets/animation/movimentos.tres` | 39 animações humanas do [Mesh2Motion](https://github.com/scottpetrovic/mesh2motion-app/tree/342da14956893dab0d2a4687588c2ce09f423e01/static/assets/human/animations), convertidas para os 19 ossos do jogo por `tools/content/movimentos.mjs` | [CC0 1.0](https://github.com/scottpetrovic/mesh2motion-app/blob/342da14956893dab0d2a4687588c2ce09f423e01/LICENSE-CC0.MD), Scott Petrovic e colaboradores |


### Personagens e retratos

O `HumanBuilder` monta a pele de todos os personagens humanos com a malha oficial
MakeHuman HM08. O grupo `body` contém 13.380 vértices e 13.378 quadriláteros. O conversor
mantém os índices originais dos vértices e divide cada quadrilátero em dois triângulos.
Os níveis de detalhe reduzem os 26.756 triângulos para 11.772 e 4.280 por colapso de
arestas, antes da remoção das faces ocultas pelas roupas e pelo calçado fechado.

A adaptação leva a pose de referência do MakeHuman aos 60 ossos do jogo e transfere os
pesos do molde de roupa para que as peças acompanhem a pele. As falanges usam os pesos
do MakeHuman. Os globos oculares, as bordas das pálpebras, os acessórios, o
guarda-roupa, as animações e os materiais PBR são do jogo. A malha do corpo, inclusive
rosto, mãos e pés, mantém a topologia HM08 nas diferentes idades. O molde de controle
fica fora da cena e interpola os volumes por idade, sexo e genes.

Para reproduzir a conversão, reúna em `/tmp/mh` o `base.obj`, o `default_weights.mhw`
e os 24 arquivos `{african,asian,caucasian}-{female,male}-{baby,child,young,old}.target`
da revisão indicada nos links. Use Python com NumPy, SciPy e fast-simplification 0.2.0.
Execute na raiz do jogo já importado.

```bash
godot --headless --path . -- --tool=check_makehuman --referencia=/tmp/ref.json
python3 tools/content/makehuman.py /tmp/ref.json /tmp/mh
godot --headless --path . -- --tool=check_makehuman --molde=/tmp/molde.json
python3 tools/content/makehuman_mesh.py /tmp/molde.json /tmp/mh assets/characters/hm08.tres
godot --headless --path . -- --tool=check_makehuman
```

A pele, o cabelo, as sobrancelhas, os dentes e a língua vêm do pacote de sistema do
MakeHuman (tabela acima), aberto em `/tmp/mh/pacote`. A pele entra como textura de detalhe:
cada camada é a textura do acervo dividida pelo tom médio do tronco, então a cor continua
sendo a da ficha de cada morador e a textura só acrescenta poros, lábios, dobras e rugas. O
rosto usa a ilha da cabeça na resolução original; o corpo, o atlas inteiro em 1024. O
conversor apaga o cabelo pintado no couro cabeludo e a região íntima; em menores de 18 anos
o shader ainda deixa o tronco liso, só com a cor da pessoa. Cada cabelo é preso de novo à
pele HM08 do jogo e acompanha a cabeça, a idade e o crescimento do fio de cada pessoa; a
textura dele guarda só luminância e recorte, e a cor é a do cabelo do morador. As
sobrancelhas são desenhos aplicados na pele pelo shader do rosto. Os cílios são desenhados
pelo próprio conversor. O olho usa uma só imagem do acervo, `olho.png`: o desenho das fibras
da íris e as veias do branco, em volta de 0,5; a cor continua sendo a da ficha.
`pelos.png` não vem do acervo: `makehuman_pele.py` desenha esse mapa (onde nascem os pelos
do corpo e para que lado deitam) a partir da malha e dos ossos da pessoa de referência; com
`--so-pelos` ele refaz só esse arquivo. Para a boca abrir ao falar, `makehuman_mesh.py` separa os pesos do
lábio de cima e do de baixo pela costura entre o rosto e o interior da boca.

```bash
godot --headless --path . -- --tool=check_makehuman --pele=/tmp/pele.json
python3 tools/content/makehuman_pele.py /tmp/pele.json /tmp/mh /tmp/mh/pacote/skins
python3 tools/content/makehuman_pecas.py /tmp/pele.json /tmp/mh /tmp/mh/pacote
godot --headless --path . --import
```

Esses dois conversores pedem também Pillow. Rode `makehuman_mesh.py` antes deles sempre
que a malha mudar, porque as peças são presas à pele pronta.

Os 192 retratos são ilustrações originais geradas com `tools/content/retratos.cjs`
a partir de `data/personagens.json`. As quatro expressões usam os mesmos atributos de
aparência do personagem em 3D e as cores de figurino do dossiê. O protagonista tem uma
imagem de referência para o elenco. Com Node.js e sharp instalados, rode
`node tools/content/retratos.cjs` e importe novamente os PNGs pelo Godot.
