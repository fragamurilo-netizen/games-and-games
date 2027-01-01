# Vídeos de divulgação do Filmdom

Trailer em 16:9 e três shorts em 9:16, em inglês. Grave sempre na cópia feita por `tools/loja/edicao_loja.sh`, que tem os nomes fictícios. Os caminhos dos scripts são `/tmp/vd` (a cópia do jogo) e `/tmp/vv` (a pasta de trabalho, com estes scripts dentro).

1. `g.sh tr "" CENA` grava uma cena do trailer. `g.sh mu --mudo CENA` grava sem letras, para os shorts.
2. `cf.sh CENA` grava uma tela do celular (`promo_cel.gd`: casa, capas, elenco, marca, lugares, aberto, estreia, filmes, titulos).
3. `tools/promo.sh` tem a receita da trilha. `DUR=19 python3 bed.py sons base.wav abbccbbcx` faz a base de um short.
4. `python3 monta.py short1 folha` mostra a montagem em uma imagem. Troque `folha` por `video` para montar.
5. `som.sh video saida filtro audios...` junta o som e ajusta o volume.
6. `peq.sh` faz a cópia com menos de 10 MB. Para o trailer, `libsvtav1` a 675 kb/s fica bem melhor que H.264 e o YouTube aceita.

Ordem do trailer: abre, visao, corpo, marca, lote, elenco, set, tomadas, seculo, capas, estreia, mae, premio, trio e fim.
