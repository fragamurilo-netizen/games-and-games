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
| Contorno dos países (`data/mapa.json`), simplificado por `tools/mapa_mundi.py` | [Natural Earth](https://www.naturalearthdata.com), pelo pacote npm [world-atlas](https://github.com/topojson/world-atlas), de Mike Bostock | Domínio público; pacote ISC |
| Mapas de controles (`data/controles.txt`, só as linhas de Windows e Linux, sem outra mudança) | [SDL_GameControllerDB](https://github.com/mdqinc/SDL_GameControllerDB), copyright 1997-2025 Sam Lantinga | zlib |
| Letras | [Archivo](https://github.com/Omnibus-Type/Archivo), de Omnibus-Type, recortada em seis cortes por `tools/content/gerar_fontes.py` | SIL Open Font License 1.1 |
| Marca e ícones | Desenhados para o jogo por `tools/content/gerar_marca.py` | Própria |
| Texturas de foto de terra, rocha e casca (`foto_terra`, `foto_rocha`, `foto_casca`) | [Poly Haven](https://polyhaven.com), pelo pacote npm aframe-enviropacks 0.10.0 | CC0 1.0 |
| Água | Pacote de água do jogo Maré da Ilha, do mesmo dono | Própria |
| Sons de lance, passos e ambientes | Montados em `tools/content/sons/efeitos.py` com gravações do pacote npm [game-sound-effects](https://www.npmjs.com/package/game-sound-effects) 0.2.6 (Kenney, OpenGameArt e FSD50K) | CC0 1.0 |
| Pancadas e sopros das vinhetas | Pacote npm [@fastmotion/sfx](https://www.npmjs.com/package/@fastmotion/sfx) 0.7.0 | CC0 1.0 |
| Vozes que formam a torcida | Montadas em `tools/content/sons/torcida.py` com gravações do [Speech Commands v0.02](https://arxiv.org/abs/1804.03209), de Pete Warden (Google), sobrepostas e alteradas | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) |
| Quadras e pistas | Poly Haven · [Wooden Floor 02](https://polyhaven.com/a/wooden_floor_02) e [Concrete Floor 01](https://polyhaven.com/a/concrete_floor_01), mapas de cor, normal OpenGL e rugosidade em 1K. Canais combinados por `tools/content/pack_surfaces.py` | [CC0 1.0](https://polyhaven.com/license) |
| Entrada da premiação | Assinatura instrumental original gerada para o Podium com o Sound, normalizada e convertida em Vorbis (`vinheta_medalhas.ogg`) | Material produzido para o jogo |
| Costa do Pacífico e Reta final | Instrumentais originais para o menu, gerados com o Sound da OpenAI, normalizados e convertidos em Vorbis (`pacifico.ogg` e `retas.ogg`) | Material produzido para o jogo |
| Demais músicas e vinhetas | Composições próprias (`tools/content/sons/musica.py`), tocadas pelo banco [GeneralUser GS](https://schristiancollins.com/generaluser.php) 1.471, de S. Christian Collins. O banco não vai no jogo | Composição própria; a licença do banco libera o uso em música, inclusive comercial |
| Comentários de lance em português brasileiro | 141 chamadas de narração e 9 respostas de comentarista com vozes sintéticas originais criadas no Sound da OpenAI. Textos em `data/comentarios.json` e gravações em `assets/sons/voz/lance_*.ogg` e `assets/sons/voz/analise_*.ogg` | Conteúdo gerado para o jogo, sujeito aos [termos da OpenAI](https://openai.com/policies/terms-of-use/) |
| Voz do locutor | Sintetizada com o modelo [Kokoro-82M](https://huggingface.co/hexgrad/Kokoro-82M), voz pm_alex (`tools/content/sons/locucao.py`). O modelo não vai no jogo | Apache 2.0 |
| Texturas, placas, céus, cavalos, equipamentos e arenas | Gerados pelos programas em `tools/content/` e pelos scripts do jogo | Própria |

A base de captura de movimentos da CMU pede este aviso: os dados usados neste projeto foram obtidos de mocap.cs.cmu.edu,
banco criado com financiamento da NSF EIA-0196217.

Como cada material é gerado está em `tools/content/` e em `assets/humanos/makehuman/LEIAME.md`.

### Medidas agregadas dos atletas

[120 years of Olympic history, athletes and results](https://www.kaggle.com/datasets/heesoo37/120-years-of-olympic-history-athletes-and-results), R. Griffin, CC0. A geração de personagens usa apenas estatísticas de grupos adultos. O cálculo e as referências de modelagem estão em docs/medidas-atletas.md e docs/uniformes.md.
