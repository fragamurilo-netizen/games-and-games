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

## Anatomia esculpida, rosto, pele, boca e cabelo em fios

Tudo fica preso à malha base acima. Como cada peça funciona e como gerar de novo: `docs/personagens.md`.

- `alvos.bin`, alvos `realista/male` e `realista/female`: anatomia dos corpos do Human Base Meshes 1.4.1 (CC0 1.0, Dan
  Ulrich, Blender Studio). Valem sempre com peso 1. Mãos e pés continuam os do MakeHuman.
- `rosto_fino.*`: cabeça com uma subdivisão a mais. `expressoes.*`: 16 canais de expressão numa textura.
- `boca.*`: dentes e gengiva. `cabelos.*` e `cartao_fios.png`: penteados em fitas de fios.
- `pele_relevo_m.png`, `pele_relevo_f.png`, `pele_zonas.png` e `assets/texturas/pele_fina.png`: mapas da pele, sem foto.
- `pele_<idade>_<sexo>.png` só é usada por `tools/gen_crowd.gd`, que faz a torcida.
