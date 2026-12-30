# Arenas, luz, tempo e som da 2.0

O que esta etapa acrescenta à 2.6. Todos os arquivos novos de imagem são do Poly Haven (CC0); a lista está em `CREDITOS.md`.

- **Céu de foto** (Média para cima): 14 céus em `assets/ceu/foto_*`, gerados por `tools/content/gerar_ceu_foto.py`. `Stage.CEUS` escolhe pela hora, pelo tempo de `Clima` e pela semente da prova. O sol da cena tem a altura do sol da foto.
- **Paisagem de foto**: 10 horizontes recortados em `assets/ceu/terra_*` (`tools/content/gerar_horizonte.py`). `Stage.paisagem(lugar, giro, corte)` põe a faixa no `sky.gdshader`; com ela ligada, morro e prédio modelados de longe não entram.
- **Árvores escaneadas**: `tools/impostor_bake.gd` fotografa a árvore de 8 lados e 2 alturas; `planta_foto.gdshader` mostra a vista certa. `Arvores.troca` solta os quadros quando a prova muda.
- **Pisos**: cor de foto em `assets/texturas/cor_*` e `Stage.CORES`; poças e anéis de chuva no `floor.gdshader`, desgaste e escorrido no `prop.gdshader`.
- **Tempo**: chuva em mais 12 esportes (`FieldWeather.NA_CHUVA`). Dia nublado tem sol difuso e sombra suave. Na chuva não há rastro de sol, a serra some de baixo para cima e a névoa tem a cor do céu. `chuva.gdshaderinc` faz os anéis de gota na água aberta e na corredeira.
- **Foto de chegada** (Alta para cima, provas de pista): `scripts/cine/foto_chegada.gd` grava a linha de chegada em tiras de um instante cada, como a câmera de verdade. Não toca na simulação. Para ver: `bash tools/run.sh --foto foto_chegada_shot --ev=100m --out=/tmp/fc`.
- **Som**: som próprio por esporte; trovão na chuva forte, respiro do cavalo e do nadador (`Continuo._de_vez`, sem usar o sorteio da prova).
- **Locução**: 11 falas sobre chuva, calor, frio e vento, uma por prova e só quando o dia foge do comum (`LiveCommentary.tempo`).

Memória na Alta, sem tela, contra a 2.6: golfe 1.035 MB e 880, mountain bike 1.068 e 902, remo 1.202 e 1.037. Em sequência ela estabiliza, sem crescer a cada prova.
