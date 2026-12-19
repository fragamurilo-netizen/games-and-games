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
