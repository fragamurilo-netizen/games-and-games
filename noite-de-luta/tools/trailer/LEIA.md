# Trailer

1. Grave as duas partes com `tools/trailer_runner.gd` (comando no topo do arquivo). O Movie Maker usa o tamanho de janela do projeto: para gravar em 780x1688, crie um `override.cfg` local (fora do git) com `window/size/window_width_override=780` e `window_height_override=1688` em `[display]`, e apague depois.
2. Ponha `a.avi`, `a.log`, `b.avi`, `b.log` numa pasta `hd/` ao lado destes scripts.
3. `python3 trilha.py trilha.wav 53` (trilha sintetizada, sem direitos de terceiros), `python3 cartelas.py cart`, `python3 monta.py trailer.mp4`.

## Versão do Reddit (4:5, 1080x1350, 31 s)

Depois de gravar as duas partes como acima, numa pasta com `hd/`: `python3 cartelas_reddit.py PASTA/cart` (`TR_LANG=en` para os letreiros em inglês), `TR_DROP=1.2 TR_SWITCH=17.4 TR_END=27.6 python3 trilha.py PASTA/trilha.wav 31.4`, `python3 monta_reddit.py PASTA saida.mp4`. Os cortes e enquadramentos estão na lista `SEG` de `monta_reddit.py`.

## Trailers da loja

`loja.py ROTEIRO.json SAIDA.mp4` monta o vídeo com os quadros gravados na edição da loja por
`tools/loja_shots_runner.gd --video`. Roteiros: `loja_cenas.json` (30 s, 1920×1080) e `loja_cenas_em_pe.json`
(15 s, 1080×1920). Troque `GRAVACAO` pela pasta dos quadros.

Trilhas: `TR_DROP=2.4 TR_SWITCH=13.2 TR_END=26.4 python3 trilha.py trilha30.wav 30` e
`TR_DROP=2.4 TR_SWITCH=7.2 TR_END=12.0 python3 trilha.py trilha15.wav 15`.

As lutas foram achadas com `--busca=12` e saem iguais com o mesmo `--luta` e `--semente`: 5616/11
(quadros 176-256), 5616/3 (505-582) e 5615/9 (690-786). As pastas em pé têm `v` na frente do nome.

`loja_cenas_carreira.json` (43 s) segue um atleta fictício e sai de `tools/loja_carreira_runner.gd`: `k2` são as telas,
`k1` as lutas 1 e 2 (`--j1=1196-1262,1312-1392 --j2=2060-2170`) e `k4` a luta 3 (`--j3=4905-5032`).
Trilha: `TR_DROP=9.0 TR_SWITCH=25.8 TR_END=39.0 python3 trilha.py trilha43.wav 43.2`.
