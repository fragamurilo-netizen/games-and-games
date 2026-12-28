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
| Som próprio de cada esporte (cravo, barreira, anilha, vela, remo, golpes, bolas por piso e outros) | Modelagem física e as mesmas gravações acima, em `tools/content/sons/materiais.py` | Própria; gravações CC0 1.0 |
| Vozes dos árbitros (hajime, matte, sijak, kalyeo, allez, contagem) | Sintetizadas com o Kokoro-82M por `tools/content/sons/juiz.py` | Apache 2.0 |
| Pancadas e sopros das vinhetas | Pacote npm [@fastmotion/sfx](https://www.npmjs.com/package/@fastmotion/sfx) 0.7.0 | CC0 1.0 |
| Vozes que formam a torcida | Montadas em `tools/content/sons/torcida.py` com gravações do [Speech Commands v0.02](https://arxiv.org/abs/1804.03209), de Pete Warden (Google), sobrepostas e alteradas | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) |
| Quadras e pistas | Poly Haven · [Wooden Floor 02](https://polyhaven.com/a/wooden_floor_02) e [Concrete Floor 01](https://polyhaven.com/a/concrete_floor_01), mapas de cor, normal OpenGL e rugosidade em 1K. Canais combinados por `tools/content/pack_surfaces.py` | [CC0 1.0](https://polyhaven.com/license) |
| Céus fotográficos (`assets/ceu/foto_*`) | Poly Haven · [kloofendal_48d_partly_cloudy_puresky](https://polyhaven.com/a/kloofendal_48d_partly_cloudy_puresky), [sunflowers_puresky](https://polyhaven.com/a/sunflowers_puresky), [kloofendal_38d_partly_cloudy_puresky](https://polyhaven.com/a/kloofendal_38d_partly_cloudy_puresky), [kloofendal_43d_clear_puresky](https://polyhaven.com/a/kloofendal_43d_clear_puresky), [aristea_wreck_puresky](https://polyhaven.com/a/aristea_wreck_puresky), [farm_field_puresky](https://polyhaven.com/a/farm_field_puresky), [rustig_koppie_puresky](https://polyhaven.com/a/rustig_koppie_puresky), [kloofendal_28d_misty_puresky](https://polyhaven.com/a/kloofendal_28d_misty_puresky), [qwantani_morning_puresky](https://polyhaven.com/a/qwantani_morning_puresky), [qwantani_late_afternoon_puresky](https://polyhaven.com/a/qwantani_late_afternoon_puresky), [syferfontein_18d_clear_puresky](https://polyhaven.com/a/syferfontein_18d_clear_puresky), [evening_road_01_puresky](https://polyhaven.com/a/evening_road_01_puresky), [overcast_soil_puresky](https://polyhaven.com/a/overcast_soil_puresky), [kloofendal_overcast_puresky](https://polyhaven.com/a/kloofendal_overcast_puresky), [mud_road_puresky](https://polyhaven.com/a/mud_road_puresky). Panoramas em 8K, tratados por `tools/content/gerar_ceu_foto.py` | [CC0 1.0](https://polyhaven.com/license) |
| Horizontes fotográficos (`assets/ceu/terra_*`) | Poly Haven · [kloofendal_48d_partly_cloudy](https://polyhaven.com/a/kloofendal_48d_partly_cloudy), [je_gray_park](https://polyhaven.com/a/je_gray_park), [alps_field](https://polyhaven.com/a/alps_field), [rooitou_park](https://polyhaven.com/a/rooitou_park), [autumn_hilly_field](https://polyhaven.com/a/autumn_hilly_field), [hilly_terrain_01](https://polyhaven.com/a/hilly_terrain_01), [green_point_park](https://polyhaven.com/a/green_point_park), [champagne_castle_1](https://polyhaven.com/a/champagne_castle_1), [klippad_sunrise_1](https://polyhaven.com/a/klippad_sunrise_1), [simons_town_rocks](https://polyhaven.com/a/simons_town_rocks). Paisagem recortada do céu por `tools/content/gerar_horizonte.py` | [CC0 1.0](https://polyhaven.com/license) |
| Árvores e arbustos (`assets/plantas/arv_*`) | Poly Haven · [jacaranda_tree](https://polyhaven.com/a/jacaranda_tree), [tree_small_02](https://polyhaven.com/a/tree_small_02), [island_tree_01](https://polyhaven.com/a/island_tree_01), [island_tree_02](https://polyhaven.com/a/island_tree_02), [fir_tree_01](https://polyhaven.com/a/fir_tree_01), [searsia_burchellii](https://polyhaven.com/a/searsia_burchellii). Modelos escaneados, fotografados de 16 lados por `tools/impostor_bake.gd` e juntados por `tools/content/pack_impostor.py` | [CC0 1.0](https://polyhaven.com/license) |
| Cor dos pisos externos (`assets/texturas/cor_*`) | Poly Haven · [coast_sand_02](https://polyhaven.com/a/coast_sand_02), [dirt](https://polyhaven.com/a/dirt), [forrest_ground_01](https://polyhaven.com/a/forrest_ground_01), [asphalt_04](https://polyhaven.com/a/asphalt_04), [brushed_concrete](https://polyhaven.com/a/brushed_concrete). Só a variação de cor, por `tools/content/pack_cor.py` | [CC0 1.0](https://polyhaven.com/license) |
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
