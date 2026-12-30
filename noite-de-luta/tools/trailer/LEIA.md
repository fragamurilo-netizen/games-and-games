# Trailer

1. Grave as duas partes com `tools/trailer_runner.gd` (comando no topo do arquivo). O Movie Maker usa o tamanho de janela do projeto: para gravar em 780x1688, crie um `override.cfg` local (fora do git) com `window/size/window_width_override=780` e `window_height_override=1688` em `[display]`, e apague depois.
2. Ponha `a.avi`, `a.log`, `b.avi`, `b.log` numa pasta `hd/` ao lado destes scripts.
3. `python3 trilha.py trilha.wav 53` (trilha sintetizada, sem direitos de terceiros), `python3 cartelas.py cart`, `python3 monta.py trailer.mp4`.

## Versão do Reddit (4:5, 1080x1350, 31 s)

Depois de gravar as duas partes como acima, numa pasta com `hd/`: `python3 cartelas_reddit.py PASTA/cart` (`TR_LANG=en` para os letreiros em inglês), `TR_DROP=1.2 TR_SWITCH=17.4 TR_END=27.6 python3 trilha.py PASTA/trilha.wav 31.4`, `python3 monta_reddit.py PASTA saida.mp4`. Os cortes e enquadramentos estão na lista `SEG` de `monta_reddit.py`.

## Vídeos de lançamento (dezembro de 2026, edição da loja)

Trailer de 60 s (16:9 e 9:16) e três shorts de 22,5 s, em português e inglês. São gravados na **edição da
loja** (liga fictícia VANTA), nunca na licenciada: `bash tools/edicao_loja.sh PASTA`, importar no Godot e
rodar os runners de dentro dessa pasta, cada um com o seu `XDG_DATA_HOME` vazio.

1. `mundo_anos_runner.gd --anos=4`: joga como presidente e guarda um save por ano. A subida da Alana Peres
   (#13 a #1) e a queda do Mirian Davitadze saíram dessa simulação, semente 2027, sem retoque.
2. `telas_video_runner.gd --parte=carreira|anos|modos|mods --lang=pt|en`, em 1080x1920.
   `--parte=mods` monta na hora um pacote de brincadeira com as máscaras de `gera_mascaras.py`
   (saída em `/tmp/mascaras`), para mostrar os mods sem usar gente de verdade.
   No inglês, `SOLTOS` troca os rótulos que o jogo ainda deixa em português ("LEVE", "VANTA NUMERADO").
3. `luta_trailer_runner.gd`: luta assistida em 3D. `--janelas=a-b,...` grava só os quadros pedidos;
   `acha_nocaute_runner.gd` procura sementes com nocaute cedo. Lutas usadas:
   `M77 19,13 semente 93`, `M93 19,4 semente 56 --sem-abertura`, `F57 12,13 semente 14 --sem-abertura`.
4. `luta_jogada_runner.gd --parte=toque|anel`: luta jogada, com os toques e o analógico entrando pela tela.
5. `trilha_lancamento.py`: trilha sintetizada, 128 BPM, uma letra por compasso (1,875 s).
6. `monta_lancamento.py roteiro_lancamento.py trailer|short1|short2|short3 pt|en h|v SAIDA.mp4`.
   As pastas de gravação esperadas estão no roteiro (`REC`, padrão `/tmp/rec`): `Ah Av Bh Bv Ch Cv Kh Kv`,
   `Th_pt Tv_en Nh_pt…`, `ui_car_pt ui_modos_en ui_anos_pt ui_mods_en…`. `SO=3,4` refaz só essas cenas.

Decisões do Murilo: não citar outra marca nem pessoa real ("controles no estilo dos clássicos do MMA") e
destacar a carreira de presidente por anos e os mods.
