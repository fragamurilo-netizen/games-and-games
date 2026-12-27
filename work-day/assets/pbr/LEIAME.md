# Superfícies de escritório

Os dez conjuntos são da [Poly Haven](https://polyhaven.com), distribuídos sob [CC0](https://polyhaven.com/license). Os arquivos JPEG têm resolução de 1K. A imagem de cor do couro foi renomeada de `albedo` para `diff` para seguir a convenção dos demais arquivos.

| Material e fonte | Autoria |
|---|---|
| [American Walnut Veneer](https://polyhaven.com/a/american_walnut_veneer) | Jenelle van Heerden |
| [Oak Veneer 01](https://polyhaven.com/a/oak_veneer_01) | Jenelle van Heerden |
| [Laminate Floor 02](https://polyhaven.com/a/laminate_floor_02) | Dario Barresi, Charlotte Baglioni |
| [Poly Wool Herringbone](https://polyhaven.com/a/poly_wool_herringbone) | colormass, Rico Cilliers |
| [Rough Linen](https://polyhaven.com/a/rough_linen) | colormass, Rico Cilliers |
| [Brown Leather](https://polyhaven.com/a/brown_leather) | Rob Tuytel |
| [Grey Plaster](https://polyhaven.com/a/grey_plaster) | Rob Tuytel |
| [Interior Tiles](https://polyhaven.com/a/interior_tiles) | Charlotte Baglioni |
| [Marble 01](https://polyhaven.com/a/marble_01) | Rob Tuytel |
| [Metal Plate](https://polyhaven.com/a/metal_plate) | Rob Tuytel |

O shader lê a cor em sRGB, a normal em convenção OpenGL e os canais de oclusão, rugosidade e metalicidade em `arm`. Os quatro números por material em `data/materiais_pbr.json` são o tamanho da repetição em metros, a luminância linear de referência, a contribuição da cor e a intensidade da normal. Os acabamentos que usam a mesma fonte compartilham a textura e os níveis de mipmap.
