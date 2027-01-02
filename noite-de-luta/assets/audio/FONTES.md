# De onde vem cada som e cada música

O áudio do jogo é gerado neste repositório, com uma exceção desde a 4.63: **a torcida é gravação de torcida
de verdade**, toda em CC0 (domínio público), listada em [Torcida](#torcida-luta). Nenhuma música é de terceiros.

O resto tem duas origens, sempre misturadas pelos scripts de `tools/`:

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
| `flash_*` | Baqueta e clave do FluidR3_GM |
| `resvala_*`, `contato_couro_*`, `contato_apoio_*`, `vento_*`, `sopro_*`, `grade_*`, `passo_*`, `bate` | Síntese própria (`tools/gera_sons_mma.py`) |

Na 4.63 entraram, também por síntese ou mistura feitas neste repositório e sem som de fora:

- `ar_dentro_*`, `ar_fora_*` e `arrasto_*`, por `tools/audio/gera_respiro.py`;
- `zunido` e `coracao`, por `tools/audio/gera_tontura.py`;
- as tomadas novas de cada golpe (por exemplo `golpe_jab_7` a `golpe_jab_14`), por `tools/audio/mistura_golpes.py`, feitas só com as tomadas que já existiam.

## Torcida (`luta/`)

`torcida_*`, `aplauso_*` e `vaia_*` são cortes e misturas destas 32 gravações do Freesound, feitos por
`tools/audio/gera_torcida.py` (4.63). Todas estão em **Creative Commons 0**: uso comercial livre, sem obrigação de crédito. A licença
foi lida na página de cada uma em 02/01/2027, e o script só baixa o que a página ainda disser que é CC0. As gravações originais não
ficam no repositório.

| Freesound | Título | Autor | O que é |
|---|---|---|---|
| [141704](https://freesound.org/s/141704/) | Mexican "Lucha Libre": Crowd yelling, whistling and screaming during a match in Mexico City. | felix.blume | lucha libre no México, torcida gritando e assobiando |
| [438404](https://freesound.org/s/438404/) | G29-44-Fight Crowd Yelling.wav | craigsmith | torcida gritando numa luta |
| [706497](https://freesound.org/s/706497/) | Rogers Arena - NHL game atmosphere | SEF7 | ambiente de arena de hóquei |
| [461254](https://freesound.org/s/461254/) | Gymnasium Ambience, Walla | Kinoton | burburinho de ginásio |
| [486214](https://freesound.org/s/486214/) | R07-27-Sporting Event with Steady Cheers.wav | craigsmith | evento esportivo, gritos constantes |
| [264291](https://freesound.org/s/264291/) | basketball_crowd_noise_01.wav | joedeshon | torcida de basquete |
| [611816](https://freesound.org/s/611816/) | Soccer game in Brazil, goals and crowd shouting | felix.blume | futebol no Brasil, gol e gritos |
| [829455](https://freesound.org/s/829455/) | CRWDReac-SOCCER_Millerntor Stadium Crowd Reaction Goal 01_PHILIPP FEIT_FCSP 29.546_Sound Of Sankt Pauli | itmightgetloud | gol no estádio |
| [324897](https://freesound.org/s/324897/) | Crowd Ouch.wav | deleted_user_2104797 | grupo sentindo a pancada |
| [528799](https://freesound.org/s/528799/) | 19 Football Crowd - Reaction To Goal.flac | D.jones | futebol, reação ao gol |
| [241630](https://freesound.org/s/241630/) | Crowd screaming GOAL during the soccer game Mexico-Holland (Fifa world cup 2014) | felix.blume | multidão gritando gol, México |
| [324756](https://freesound.org/s/324756/) | Sports Crowd Various Sounds | FlatHill | torcida de esporte, vários momentos |
| [353418](https://freesound.org/s/353418/) | football game in a big arena | ckater | futebol numa arena grande |
| [268932](https://freesound.org/s/268932/) | Crowd reaction at ice hockey match | icmusic | reação no hóquei no gelo |
| [161996](https://freesound.org/s/161996/) | Hockey - Huge Body Check Hit Into Boards | producerdan | pancada na tabela e a torcida do hóquei |
| [577098](https://freesound.org/s/577098/) | Crowd, large outrage then booing reaction, hockey game, 2011.wav | TRP | indignação e vaia no hóquei |
| [619065](https://freesound.org/s/619065/) | soccer crowds.mp3 | mrrap4food | torcidas de futebol |
| [706732](https://freesound.org/s/706732/) | Hockey arena pregame applause.wav | SEF7 | aplauso antes do jogo, hóquei |
| [130568](https://freesound.org/s/130568/) | RoaringCrowd.wav | benfree | multidão rugindo |
| [397434](https://freesound.org/s/397434/) | Crowd Cheer | FoolBoyMedia | multidão comemorando |
| [397435](https://freesound.org/s/397435/) | Crowd Cheer II | FoolBoyMedia | multidão comemorando, tomada 2 |
| [678541](https://freesound.org/s/678541/) | AF Crowd Cheer Natural Ending.wav | mglennsound | multidão comemorando |
| [678540](https://freesound.org/s/678540/) | AF Crowd Boo Hiss Nat end 2.wav | mglennsound | multidão vaiando |
| [678539](https://freesound.org/s/678539/) | AF Crowd Boo Hiss Nat end .wav | mglennsound | multidão vaiando, tomada 1 |
| [504621](https://freesound.org/s/504621/) | Booing Crowd | NeoSpica | multidão vaiando |
| [557189](https://freesound.org/s/557189/) | JM_AMB_INT_Crowd Sport 01 - Booing.wav | Julien_Matthey | vaia em ginásio |
| [264378](https://freesound.org/s/264378/) | crowd booing | HowardV | vaia |
| [160493](https://freesound.org/s/160493/) | Large crowd applause.wav | Bansemer | aplauso de multidão |
| [480689](https://freesound.org/s/480689/) | R07-08-Applause and Whistles.wav | craigsmith | aplauso e assobios |
| [885693](https://freesound.org/s/885693/) | Large Concert Room Crowd Heavy Cheering and Applauding | lunaphilip77 | aplauso e gritos em casa grande |
| [488472](https://freesound.org/s/488472/) | Small crowd reactions | IENBA | reações de grupo pequeno |
| [187673](https://freesound.org/s/187673/) | applause_and_whistle.flac | ondrosik | aplauso e assobio |

Ficaram de fora trechos com música, locutor do estádio, buzina e canto de time.

`torcida_morrer_*` é o "Uh, vai morrer!" das noites no Brasil. Não há gravação livre dele: o coro é feito por
`tools/audio/gera_coro.py` com 190 vozes sintéticas (Piper `cadu` e vozes do Kokoro-82M, as licenças da cabine, abaixo), recolocadas em
compasso e altura pelo vocoder WORLD (licença BSD, só na geração), sobre o rugido das gravações acima. Nenhuma voz imita uma pessoa.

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
