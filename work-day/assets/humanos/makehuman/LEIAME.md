# Corpo base MakeHuman

Arquivos gerados por `tools/content/gerar_makehuman.py` a partir dos dados do MPFB 2
(https://github.com/makehumancommunity/mpfb2, commit 232321450cb8). Só entram os ativos
(malha base, alvos de forma, pesos e esqueleto padrão), que são CC0 1.0 (texto em
`LICENSE.ASSETS.md` do MPFB 2). O código do MPFB 2 (GPLv3) não é copiado nem usado pelo jogo.

- `base.bin`: posições da malha base em metros (float32 xyz).
- `pesos.bin`: 4 ossos do nosso esqueleto de 60 ossos + 4 pesos por vértice.
- `malha.json`: partes (pele, olhos, dentes, língua, roupa justa, saia, cabelo, cílios), juntas,
  vértices de referência e máscaras (lábios, unhas, pálpebras, orelhas, rosto).
- `alvos.bin` e `alvos.json`: alvos de forma só de adultos (idade, gênero, peso, músculo, altura,
  etnia, busto) e os do rosto e corpo usados pelos genes de `data/makehuman.json`.

Para gerar de novo: clonar o MPFB 2 e rodar
`python3 tools/content/gerar_makehuman.py <mpfb2>/src/mpfb/data`.

## Pele, cabelo, sobrancelha e cílios

`tools/content/gerar_makehuman_texturas.py <pasta assets>` lê o pacote de ativos de sistema do
MakeHuman (hm08-mh_system_CC0, https://github.com/Makehuman-2/MH2_Asset_Repository_CCO, CC0 1.0):

- `pele_<idade>_<sexo>.png`: detalhe das peles do MakeHuman (poros, rugas, barba rala, rubor), como
  razão sobre a média da região; o tom continua o de cada personagem.
- `cartao_*.png` e `cartoes.json`: cabelos (short01 a 04, bob01/02, long01, ponytail01, afro01,
  braid01), sobrancelhas e cílios, presos à malha base do mesmo jeito que o MakeHuman faz (.mhclo).

## Roupas modeladas e mais cabelos

- `roupa_*.png`, `roupa_*_n.png` e `roupas.json`: roupas e sapatos do mesmo pacote de sistema (casual,
  social, jaqueta, saia, sapatos). Cada roupa tem a parte de cima e a de baixo como malhas separadas, e
  o jogo combina a de cima de uma com a de baixo de outra. A textura guarda só dobras, relevo e desenho
  do tecido; a cor vem de cada personagem. `apaga` lista a pele escondida por baixo.
- Cabelos extras do pacote da comunidade (legacy-community_hair_pack1_CC0, mesmo repositório, CC0):
  blunt_bob, bob com franja, bob curvo, bob invertido, coque solto, trança francesa, hair_05, curto
  bagunçado. Gerar: `python3 tools/content/gerar_makehuman_texturas.py <assets do sistema> <pacote de cabelos>`.

## Cabeça fina, expressões, boca e cabelos em fitas

Vieram do jogo Podium, deste mesmo repositório (mesma malha base): `alvos.*` (com `realista/*` e `musculos/*`, esculpidos a
partir do Human Base Meshes da Blender Studio, CC0), `rosto_fino.*`, `expressoes.*`, `boca.*`, `cabelos.*`, `cabelos_afro.*` e
`cartao_fios.png`. Todos são gerados por scripts de lá (`tools/content/`), sobre ativos CC0 do MakeHuman.

`pele_relevo_*.png`, `pele_zonas.png`, `musculos.png` e `pele_fina.png` também vêm do Podium: são mapas calculados pelos scripts
de lá (`gerar_pele.py`, `gerar_musculos.py`) sobre a mesma malha CC0, sem nenhuma foto.

## Relevo do elenco de Vigiados

Os seis mapas `relevo_*.png` usam os difusos de pele por faixa etária do pacote [hm08-mh_system_CC0.zip](https://github.com/Makehuman-2/MH2_Asset_Repository_CCO/releases/download/CC0/hm08-mh_system_CC0.zip) do MakeHuman, com licença CC0. SHA-256 do pacote `344e7caee49f3b39d4c5474f32157ea819ff10a40edebd65c259e7d7e8cc3986`.

Para reproduzir, extraia o pacote e rode `godot --headless --script tools/content/relevo_pele.gd -- /caminho/assets/skins` na raiz do jogo. O gerador retira a luminância de baixa frequência e limita descontinuidades. O material usa um canal de 8 bits por texel, na resolução nativa de 2048 × 2048, com mipmaps. As seis camadas ocupam cerca de 32 MiB juntas na GPU. Os mapas de pigmento e o editor de cor permanecem independentes.
