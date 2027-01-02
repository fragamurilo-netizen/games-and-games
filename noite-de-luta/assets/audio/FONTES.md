# De onde vem cada som e cada música

Todo o áudio do jogo é gerado neste repositório. Nenhum arquivo foi baixado pronto de banco de
sons, de loja ou de outro jogo, e nenhuma música é de terceiros.

Há duas origens, sempre misturadas pelos scripts de `tools/`:

1. **Síntese própria.** Ruído filtrado, senoides, modos ressonantes e vozes com formantes, feitos
   em `tools/som_base.py`, `tools/gera_sons_mma.py` e `tools/gera_musica.py`. É obra deste projeto.
2. **Instrumentos gravados do banco FluidR3_GM**, de Frank Wen, sob a **licença MIT**
   ([LICENCA_FLUIDR3.txt](LICENCA_FLUIDR3.txt)). O banco veio do pacote `fluid-soundfont-gm` do
   Ubuntu e é tocado pelo FluidSynth em `tools/audio/sf.py`. O banco em si não entra no jogo: só
   o áudio já mixado. A licença MIT permite uso comercial e pede que o aviso de direitos acompanhe
   o produto, por isso o texto fica nesta pasta e entra no pacote do jogo.

As composições (notas, ritmos e arranjos) são originais, escritas em `tools/audio/gera_trilha.py`.

## Música (`musica/`) e vinhetas (`efeitos/win`, `lose`, `title`, `achievement`)

| Arquivo | O que é | Origem |
|---|---|---|
| `tema` | Abertura e menus, 140 BPM | Composição própria. Bateria, cordas, coro, metais, piano, sino e taiko do FluidR3_GM; 808, estrondos e subidas de síntese |
| `gestao` | Telas de gestão, 96 BPM | Composição própria. Bateria, baixo, piano elétrico, vibrafone, trompete e cordas do FluidR3_GM |
| `academia` | Telas de gestão, 110 BPM | Composição própria. Bateria, percussão, baixo, guitarra, órgão, metais e sax do FluidR3_GM |
| `noite` | Telas da noite de luta, 150 BPM | Composição própria. Bateria, baixo, guitarras, cordas, coro, metais e sino do FluidR3_GM; estrondos e subidas de síntese |
| `entrada` | Entrada no octógono, 120 BPM | Composição própria. Tímpano, taiko, cordas, tuba, trompas, metais, coro e sino do FluidR3_GM |
| `entrada_rock`, `entrada_rua`, `entrada_latina`, `entrada_pista`, `entrada_cordas` | Entrada de cada gênero | Composições próprias. Instrumentos do FluidR3_GM; 808 e subidas de síntese |
| `win`, `lose`, `title`, `achievement` | Vinhetas | Composições próprias. Metais, tímpano, coro, cordas, harpa e sino do FluidR3_GM; estrondo e subida de síntese |

## Luta (`luta/`), por `tools/audio/gera_luta.py`

| Arquivos | Origem |
|---|---|
| `golpe_*`, `chute_*`, `joelhada_*`, `cotovelada_*`, `gnp_*`, `defesa_*` | Síntese própria (base) mais camadas gravadas do FluidR3_GM: palma de mão, baqueta, aro, bumbo, surdo e tom |
| `contato_pele_*`, `peso_*`, `impacto_grave_*` | Palma, surdo, bumbo e taiko do FluidR3_GM, com síntese própria |
| `queda_*` | Síntese própria mais surdo, taiko e palma do FluidR3_GM |
| `sino_round`, `sino_fim` | Síntese própria mais sino tubular do FluidR3_GM |
| `batida_10s` | Síntese própria mais clave e bloco de madeira do FluidR3_GM |
| `torcida_calma`, `torcida_viva`, `torcida_quente`, `torcida_uuuh_*`, `torcida_grito_*`, `torcida_explode_*`, `torcida_suspense_*`, `vaia_*` | Vozes sintetizadas (formantes) mais vozes de coro e aplauso do FluidR3_GM |
| `aplauso_*`, `torcida_canto_*`, `torcida_voz_*` | Aplauso, palma e surdo do FluidR3_GM, com vozes e assobios de síntese |
| `flash_*` | Baqueta e clave do FluidR3_GM |
| `resvala_*`, `contato_couro_*`, `contato_apoio_*`, `vento_*`, `sopro_*`, `grade_*`, `passo_*`, `bate` | Síntese própria (`tools/gera_sons_mma.py`) |

Na 4.63 entraram, também por síntese ou mistura feitas neste repositório e sem som de fora:

- `ar_dentro_*`, `ar_fora_*` e `arrasto_*`, por `tools/audio/gera_respiro.py`;
- `zunido` e `coracao`, por `tools/audio/gera_tontura.py`;
- as tomadas novas de cada golpe (por exemplo `golpe_jab_7` a `golpe_jab_14`), por `tools/audio/mistura_golpes.py`, feitas só com as tomadas que já existiam.

## Interface (`efeitos/`, menos as vinhetas)

Não mudou na 4.25. É síntese própria (`tools/gera_sons_mma.py --so=ui`).

## Locutor (`voz/`)

Não mudou na 4.25 e não foi gerado por estes scripts. As dez chamadas entraram na 4.5.0, e o
registro daquela versão ([docs/NOITE_4_5_0.md](../../docs/NOITE_4_5_0.md)) diz: "voz de catálogo
gerada com Sound, com reverberação de arena". A licença de uso dessa voz não está registrada no
repositório. Vale conferir antes de uma nova publicação na loja.

## Cabine da transmissão (`voz/cabine/`), por `tools/audio/locucao/grava.py` (4.46)

Narrador e comentarista fictícios, com vozes sintéticas geradas neste repositório. Nenhuma imita uma pessoa conhecida.

| Vozes | Modelo | Licença |
|---|---|---|
| Inglês (`am_fenrir`, `am_michael`) e narrador em espanhol (`em_alex`) | Kokoro-82M v1.0, de hexgrad | Apache 2.0 ([LICENCA_KOKORO.txt](LICENCA_KOKORO.txt)) |
| Português (`faber`, `cadu`) e comentarista em espanhol (`davefx`) | Piper, do projeto rhasspy/piper-voices | Vozes treinadas em gravações CC0, segundo a ficha de cada modelo |

O programa e os modelos não entram no jogo: só o áudio gerado.
