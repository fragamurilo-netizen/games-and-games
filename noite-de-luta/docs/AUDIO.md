# Som e música do CagePulse (4.25)

Leia antes de mexer em som. De onde vem cada arquivo e com que licença: [assets/audio/FONTES.md](../assets/audio/FONTES.md).

## O que mudou na 4.25

Pedido do dono (31/12/2026): "crie músicas melhores também, e melhore também o sistema de som das lutas, de impacto, de torcida e muito mais", para a versão pessoal e a da loja.

O estudo mediu a 4.24 antes de mexer:

- **Tudo era síntese.** Guitarra de corda dedilhada por conta, metais de dente de serra, torcida de vozes com formantes. Três rodadas já tinham refeito os sons do mesmo jeito (1.57, 1.99 e 3.2), sem ninguém ouvir.
- **A música tinha de 37% a 66% da energia abaixo de 120 Hz**, onde o alto-falante do celular não toca. O tema durava 55 s e tocava em todas as telas de gestão.
- **A torcida eram dois laços de 32 s** e oito reações, três delas com uma tomada só.
- **Todo golpe durava 0,23 s**, sem cauda.

A saída foi trazer **instrumentos gravados** para dentro da geração. O banco FluidR3_GM (licença MIT) vem do pacote `fluid-soundfont-gm` do Ubuntu e é tocado pelo FluidSynth. Bancos de sons da internet (Freesound, OpenGameArt, Kenney) não estavam ao alcance da máquina que fez este trabalho, e o repositório é público: só entra o que tem licença clara.

O aviso da licença MIT acompanha o jogo: o texto está em `assets/audio/LICENCA_FLUIDR3.txt`, entra no pacote e abre em Créditos, na linha FluidR3_GM (`credits_screen.gd` e `licenses_screen.gd`).

## Como gerar

```bash
sudo apt install fluidsynth fluid-soundfont-gm ffmpeg
pip install numpy scipy
cd noite-de-luta
python3 tools/audio/gera_luta.py            # golpes, quedas e sinos (a torcida é de gera_torcida.py)
python3 tools/audio/gera_luta.py --so=golpes   # ou quedas, sinos
python3 tools/audio/gera_trilha.py          # as dez faixas e as quatro vinhetas (uns 2 minutos)
python3 tools/audio/gera_trilha.py --so=tema,noite
CAGEPULSE_PISTAS=1 python3 tools/audio/gera_trilha.py --so=tema   # lista as pistas da faixa
godot --headless --path . --import          # depois de gerar, para o jogo ver os arquivos
```

As notas tocadas ficam guardadas em `/tmp/cagepulse_sf`, então a segunda geração é mais rápida. Cada script imprime duração, pico, sonoridade (LUFS) e as quatro faixas de energia de cada arquivo.

| Arquivo | Papel |
|---|---|
| `tools/audio/sf.py` | Escreve o MIDI, chama o FluidSynth e devolve o áudio |
| `tools/audio/gera_luta.py` | Sons da luta. A base de cada golpe ainda é `tools/gera_sons_mma.py` |
| `tools/audio/trilha.py` | Mesa de mixagem da música: pistas, salão, bombeio, equilíbrio e laço |
| `tools/audio/gera_trilha.py` | As composições |

`tools/gera_sons_mma.py` e `tools/gera_musica.py` só regravam os arquivos antigos com `--antigo`. A interface segue em `gera_sons_mma.py --so=ui`.

## Golpes

Cada golpe é a base sintetizada mais as camadas de `RECEITA`: palma de mão gravada (o tapa de pele), baqueta e aro (o osso), bumbo, surdo e tom (o peso). O peso entra de 1,5 a 4,5 ms depois do estalo. `BANDAS` dá o equilíbrio de cada família e `TOMADAS` quantas variações saem (de 4 a 6).

`encorpa()` copia o grave para 250 a 900 Hz. É o que sobra do peso num celular: sem isso `peso` e `impacto_grave` somem.

`impacto_grave` é novo. O `AudioManager.play` toca por cima do golpe quando a força passa de 0,72 e a qualidade de 0,6. O jab nunca leva.

## Torcida

Desde a 4.63 a torcida é **gravação de torcida de verdade** (32 gravações CC0, lista em
[FONTES.md](../assets/audio/FONTES.md)), montada por `tools/audio/gera_torcida.py`. Pedido do dono (02/01/2027): "Sons de torcida mais
realistas no octógono, no Brasil adicionar o UH VAI MORRER".

```bash
python3 tools/audio/gera_torcida.py --baixa       # traz as gravações para /tmp/cagepulse_torcida
python3 tools/audio/gera_torcida.py --so=uuuh     # ou lacos, grito, explode, suspense, aplauso, vaia, voz, palmas
pip install pyworld piper-tts kokoro-onnx         # só para o coro
python3 tools/audio/gera_coro.py --modelos=PASTA --guarda=/tmp/gente.npy   # `--guarda` deixa mudar a mistura sem refazer as vozes
```

- **Três laços de 48 s**: `torcida_calma`, `torcida_viva` e `torcida_quente`. `_mix_crowd` cruza os três pelo nível que o palco pede em `Sfx.crowd`. A quente entra acima de 0,62 e toma metade do lugar da viva.
- **Reações**: `uuuh` 7 tomadas, `grito` 7, `explode` 5, `aplauso` 4, `vaia` 4, `suspense` 3, gente solta 14. Cada uma é uma tomada inteira de arena com o ataque alinhado e outra gravação por trás. `grava()` mantém a sonoridade (LUFS) dos arquivos antigos, então a mistura não mudou.
- **A casa responde à luta** (`scripts/ui/fight2d/crowd_mood.gd`, o `mood` do palco). Pedido do dono (02/01/2027): "a torcida tem que reagir de acordo com a luta, se tá ruim, vaiam, se tá boa comemora, ou se acontece algo se agita mais".
  - Parada: depois de 32 s sem nada que preste (26 s com um amarrando o outro) vem um resmungo, e a vaia cresce a cada 13 s. Três vaias e a casa descansa 70 s. Quem agir de verdade ouve o alívio.
  - Boa: a ação recente (`heat`) segura o burburinho alto entre um golpe e outro, e a troca franca levanta a casa. O atleta da casa ganha um grito a cada golpe bom.
  - Susto: cambaleio, finalização que encaixa ou aperta e chute que passa raspando agitam na hora. Se quem balançou é o da casa, sai "uuuh" em vez de grito.
  - Cada round tem uma nota (pontos de ação por minuto): abaixo de 3,6 vaia, acima de 9 a casa de pé, no meio palmas. Na decisão, a leitura do resultado ouve a média.
  - Prova: `tools/humor_torcida_probe.gd`. Com `-- --medir=16` joga 16 lutas do motor em cerca de 20 s e conta o que a casa fez, para afinar os limites.
- **"Uh, vai morrer!"** (`torcida_morrer`, 3 tomadas): `FightStage2D._home_chant` pede e `AudioManager.death_chant` canta. Só em evento no Brasil (`house_nation()`), com alguém cambaleando, com um por cima há mais de 9 s, acuado no fim do round ou na abertura de um brasileiro contra alguém de fora. A casa não canta contra brasileiro. Um coro por vez, com 45 a 80 s de descanso, e o nocaute cala. Prova: `tools/coro_torcida_probe.gd`.
- **Vida própria** (`_stand_life`), sem o palco pedir:
  - `torcida_voz`: alguém grita, assobia ou bate palma, de um lado ou do outro (`TorcidaE`, `TorcidaD`). Quanto mais quente a luta, mais vezes.
  - `torcida_canto`: palmas em coro, só em casa grande (`_crowd_size` acima de 0,8), com a luta morna, a cada 34 a 62 s.
  - `torcida_suspense`: uma vez por sequência, quando `_combination` passa de 0,86 (`_sense_finish`).
  - `flash`: duas rajadas de fotógrafos depois de `react("explode")`, e a arena fica de pé por 3,2 s (`_hold`).

Cuidados da geração:

- **Laço sem momento que se destaque.** `nivela` e `amansa` seguram o grito isolado, e a geração escreve o `salto` (quanto o trecho mais alto passa do típico). Um grito mais alto voltaria igual a cada 48 s. Hoje: 0,6 a 1,2 dB.
- **Grave que não é torcida** (pancada na tabela, surdo, caixa do ginásio) sai em `CORTA`.
- **No coro, a palavra vem de 26 vozes juntas perto do microfone (`PUXA`), e o "rr" de todas cai na mesma hora (`erres`).** Com cada voz no seu tempo, uma tapava o "rr" da outra: sobrava o ritmo, e a transcrição automática ouvia "tudo bem".
- **O "ê" de "morrer" não pode soar "i".** O dono ouviu "morir" (02/01/2027). Três causas: o "r" final no texto fazia a voz sintética fechar a vogal, a nota aguda cobria o primeiro formante e o realce de grito subia de 1 a 4 kHz. Agora o texto é "morrê", a boca abre no fim (`ABRE`, `BOCA`) e só entra a voz cuja vogal medida é "ê" (`E_F1`, `E_F2`), além das brasileiras (`NATIVAS`). Confira as três tomadas com uma transcrição antes de trocar.

O palco não mudou: `FightStage2D` chama os mesmos nomes de som de antes.

## Música

`screen_changed` decide a faixa:

- luta e replay: sem trilha;
- noite de luta (`NIGHT_SCREENS`): `noite`;
- menu de abertura: `tema`;
- gestão: `tema`, `gestao` e `academia` se revezam (`MENU_TRACKS`). Cada uma dá duas voltas (`MENU_LOOPS`) e cruza para a próxima em 3,5 s. Trocar de tela não recomeça a faixa.

Os BPM das entradas seguem `Walkout.BPM`, que marca os passos. Se mudar um, mude o outro. `LOOP_AT` guarda onde `tema` e `noite` voltam depois da introdução.

Para uma faixa nova: escreva a função em `gera_trilha.py`, ponha em `FAIXAS` e, se for de menu, em `MENU_TRACKS`. Cada pista tem sonoridade própria (LUFS), então a mistura não depende do volume com que o banco gravou cada instrumento.

## Medidas da 4.25

| | 4.24 | 4.25 |
|---|---|---|
| Lances da sonda com arena (`som_luta_probe --filme --arena`) | -19,2 LUFS, 4% acima de 4 kHz | -17,4 LUFS, 11% acima de 4 kHz |
| `tema` | 55 s, 46% abaixo de 120 Hz | 89 s, 26% abaixo de 120 Hz |
| Música ao todo | 3,6 min em 8 faixas | 8,5 min em 10 faixas |
| Pasta `assets/audio` | 8,1 MB | 18 MB |

## Provas

`bash tools/ci_run.sh som res://tools/som_luta_probe.gd` roda no CI. `_daze_checks` cobre o abafado de quem ficou tonto e a quantidade de tomadas. `_stand_checks` cobre o terceiro laço, o impacto grave, a gente solta, o suspense, os fotógrafos e a fila de faixas dos menus.

Para ouvir a luta sem abrir o jogo:

```bash
xvfb-run -a godot --path . --fixed-fps 60 --write-movie /tmp/som.png --script res://tools/som_luta_probe.gd -- --filme --arena
# o som fica em /tmp/som.wav
```

## A cabine da 4.46

Canal `Locucao`, com volume próprio, que abaixa a torcida enquanto fala. Ver [TRANSMISSAO.md](TRANSMISSAO.md).

## Luta mais viva da 4.63

- **Golpe que não se repete.** `tools/audio/mistura_golpes.py` junta a frente de uma tomada com o corpo de outra, em outra velocidade e com outro brilho. Jab e golpe forte passam de 6 para 14 tomadas, e as 14 famílias dobram. A distância entre tomadas (24 faixas por 6 instantes) ficou igual ou maior do que a das gravadas.
- **Fôlego.** `tools/audio/gera_respiro.py`: quem cansou puxa e solta o ar no ritmo do peito que se vê (`FightStage2D._pant`), do lado em que está na tela.
- **Passo arrastado.** Quatro em cada dez passos calmos raspam a sola em vez de bater.
- **Dentro da cabeça.** Quando o atleta que a pessoa comanda é sacudido (`rock`) ou cai, `Sfx.daze` corta o agudo da arena e dos golpes, toca o coração e um zunido baixo (`tools/audio/gera_tontura.py`) e devolve o som em uns dois segundos. A narração continua limpa. Vendo a luta dos outros, nada abafa.
- **Luva de boxe** soa mais grave e não estala na pele.

## O que falta

- **Ninguém ouviu.** Quem fez não tem ouvido: conferiu sonoridade, pico, espectro, emenda do laço e se cada pista toca. O dono precisa ouvir no celular e dizer o que soa errado.
- O banco FluidR3_GM é de 2002. Guitarra distorcida e metais soam a teclado em trecho exposto. Uma gravação de verdade (ou um banco melhor com licença clara) melhora mais do que qualquer ajuste.
- A torcida nova foi conferida por medida, espectro e transcrição. Ninguém a ouviu antes da entrega.
- A voz antiga do locutor, sem licença registrada, saiu na 4.63. A nova é sintética (Kokoro, Apache 2.0): ver [CENAS_DE_TV.md](CENAS_DE_TV.md).
