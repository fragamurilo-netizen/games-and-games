# O mapa do mundo do jogo

`assets/ui/mundo/mapa.webp` e `data/world/atlas.json` saem daqui. Python com numpy, scipy e Pillow; DIR é uma pasta de trabalho.

1. `bake_map.py DIR/wa SAIDA.webp`: a costa e as fronteiras, de `land-50m.json` e `countries-50m.json` do pacote npm `world-atlas` 2.0.2 (ISC), que redistribui a [Natural Earth](https://www.naturalearthdata.com/) (domínio público). O vermelho guarda a distância até a costa e o verde a distância até a fronteira: o `mundo.gdshader` desenha o resto.
   `bake_paises.py DIR/wa SAIDA.png SAIDA.json`: de que país é cada pixel de terra, dos mesmos arquivos. Serve à popularidade por país e ao toque no mapa.
2. `places.py` e `iso2.py` leem os `.dbf` da Natural Earth 1:10m.
3. `casa_dados.py DIR` e `escreve_atlas.py DIR`: as cidades dos dados do jogo. O que a Natural Earth não tem vem da [GeoNames](https://www.geonames.org/) (CC BY 4.0), pelo pacote npm `cities.json` aberto em `DIR/gn`, ou de `alt.json`, à mão.
4. `casa_mundos.py DIR MUNDOS`: os nomes que só aparecem em carreiras salvas e no código. `hand3.json` guarda os feitos à mão.

Quem acrescentar uma liga ou uma cidade roda o passo 4; `tools/mapa_probe.gd` acusa cidade de evento ou de academia fora do atlas.
