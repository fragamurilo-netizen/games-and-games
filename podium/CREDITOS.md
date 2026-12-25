# Créditos e licenças do Podium

O código do Podium fica neste repositório. A marca "Jogos Mundiais 2028", os atletas,
os nomes e os uniformes são inventados, e o jogo não tem ligação com nenhuma entidade esportiva.

| O que | De onde vem | Licença |
| --- | --- | --- |
| Motor | [Godot Engine](https://godotengine.org) 4.7.2 | MIT |
| Corpos, cabelos e roupas de base | Ativos do [MakeHuman / MPFB 2](https://github.com/makehumancommunity/mpfb2). Só os ativos entram; o código do MPFB 2 não é usado | CC0 1.0 |
| Anatomia dos corpos e dos rostos | [Human Base Meshes](https://www.blender.org/download/demo-files/#assets) 1.4.1, corpos esculpidos por Dan Ulrich (Blender Studio), levados para a malha do jogo por `tools/content/gerar_anatomia.py` | CC0 1.0 |
| Expressões do rosto | Alvos de expressão do MPFB 2, convertidos por `tools/content/gerar_expressoes.py` | CC0 1.0 |
| Pele, dentes e penteados em fios | Gerados por `tools/content/gerar_pele.py`, `gerar_boca.py` e `gerar_cabelo.py`; a base dos penteados e a textura dos fios vêm do Swellborn, do mesmo dono | Própria |
| Movimentos captados | [CMU Graphics Lab Motion Capture Database](http://mocap.cs.cmu.edu) | Uso livre, inclusive comercial |
| Movimentos de apoio | Universal Animation Library, de Quaternius | CC0 1.0 |
| Bandeiras | [flag-icons](https://github.com/lipis/flag-icons), de Panayiotis Lipiridis | MIT |
| Letras | [Archivo](https://github.com/Omnibus-Type/Archivo), de Omnibus-Type, recortada em seis cortes por `tools/content/gerar_fontes.py` | SIL Open Font License 1.1 |
| Marca e ícones | Desenhados para o jogo por `tools/content/gerar_marca.py` | Própria |
| Texturas de foto de terra, rocha e casca (`foto_*`) | [Poly Haven](https://polyhaven.com), pelo pacote npm aframe-enviropacks 0.10.0 | CC0 1.0 |
| Água | Pacote de água do jogo Maré da Ilha, do mesmo dono | Própria |
| Sons, texturas, placas, céus, cavalos, equipamentos e arenas | Gerados pelos programas em `tools/content/` e pelos scripts do jogo | Própria |

A base de captura de movimentos da CMU pede este aviso: os dados usados neste projeto foram obtidos de mocap.cs.cmu.edu,
banco criado com financiamento da NSF EIA-0196217.

Como cada material é gerado está em `tools/content/` e em `assets/humanos/makehuman/LEIAME.md`.
