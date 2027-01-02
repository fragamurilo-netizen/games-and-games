# A transmissão da luta (4.46)

Leia antes de mexer em narração, comentário, tela de confronto ou placas. As cenas com câmera própria e o locutor da arena estão em [CENAS_DE_TV.md](CENAS_DE_TV.md). O que cada placa antiga faz está em [TRANSMISSAO_4_13_0.md](TRANSMISSAO_4_13_0.md) e a noite de boxe em [NOITE_DE_BOXE.md](NOITE_DE_BOXE.md).

Pedidos do dono (31/12/2026): "melhore muito a transmissao" e, com oito imagens do UFC Undisputed 3, "Introduçoes oficiais tbm + isso aqui com fotos de vdd e tal, 3d ou retratos".

## A cabine

Dois narradores fictícios, iguais em todas as ligas: Téo Brandão narra, Davi Serrano comenta. Falam português, inglês ou espanhol, conforme o idioma do jogo; nos outros idiomas a voz e a legenda são em inglês.

| Arquivo | Papel |
|---|---|
| `scripts/ui/fight2d/broadcast_booth.gd` | `BroadcastBooth`: escuta o palco e decide o que dizer, quando e por quem |
| `scripts/ui/fight2d/booth_voices.gd` | Lê os bancos de voz |
| `assets/audio/voz/cabine/{pt,en,es}.bin/.json` | As falas e os sobrenomes gerados do idioma |
| `assets/audio/voz/cabine/reais_*.bin/.json` | Sobrenomes de atletas reais. **Não vão para a edição da loja** |
| `tools/audio/locucao/` | Texto das falas e gravação. Ver o LEIAME de lá |

Regras:

- A cabine só lê o que o palco já mostrou (`impact_shown`, `event_shown`, placar, reprise, resultado). Não toca no motor, não gasta sorteio da carreira e não grava nada no save.
- Uma voz por vez. Cada fala tem um peso (`HEAD`); a bem mais pesada corta a que está no ar, a parecida espera e some se envelhecer.
- O locutor da arena manda: quando ele fala, a cabine cala (`RingVoice.booth`).
- O nome é dito quando o sobrenome está gravado; sem ele, a frase usa "o canto vermelho".
- Frase no masculino fica fora de luta de mulheres (`MASC` em `grava.py`).
- A voz sai no canal `Locucao` e abaixa a torcida (`VOICE_DUCK`).
- Lance novo sem fala gravada não quebra nada: a cabine só não comenta. Para comentar, escreva a chave em `falas.txt`, grave e chame `say`.
- O palco pode emitir `luvas` (`side`, `ok`), `socorro` (`side`, `up`) e `comemora` (`side`) por `event_shown`: as falas já existem.

Opções em Opções > Som (narração e volume) e na folha da transmissão durante a luta: desligada, só voz, voz e legenda.

## As placas novas

| Placa | Quando | Onde |
|---|---|---|
| Últimas lutas | Enquanto o atleta sobe à jaula | `BoothGfx._form` |
| Apresentação oficial: nome, apelido, cartel, altura, peso, cidade e equipe | Câmera no atleta, dentro do octógono ou do ringue | `BoothGfx.athlete` |
| Tela de confronto | Na encarada, em todas as ligas e no boxe | `VersusCard` |
| Knockdown e queda, com a conta do round | No lance | `BoothGfx._flash` |
| Placar da cabine | Intervalo, depois dos números do round. É opinião da cabine, não é a papeleta | `BoothGfx.card` |

A tela de confronto usa a foto quando os dois atletas têm foto no aparelho, o modelo 3D na vista 3D e o retrato na vista 2D. O jogador pode fixar em Opções > Luta. O modelo 3D sai do mesmo boneco que está na luta (`AthleteStudio3D.build(..., seen)`), é fotografado uma vez durante a entrada e sai da memória.

Ela substituiu a ficha técnica antiga (`UfcTv.tale` e `CompetitionTV.tape`), cujos retratos não apareciam na vista 3D: ficavam atrás da imagem. O palco guarda a camada certa em `_air`.

## Pacotes de TV da Oficina (4.63)

O jogador monta a própria transmissão em Oficina > Transmissão ([OFICINA.md](OFICINA.md)). Com um pacote no ar (`TvSkin.now().own`), cada gráfico de `essential_tv.gd` passa a vez a `TvBoards` numa linha, e `VersusCard` desenha com as cores e as letras dele. Gráfico novo precisa dessa mesma linha e de tirar as cores de `TvSkin.now()`. Um pacote no ar desliga os gráficos completos: pergunte a `TvSkin.complete()`, não a `AppSettings.tv_full`.

## Provas e filme

```bash
bash tools/ci_run.sh cabine res://tools/cabine_probe.gd -- --semente=42            # ritmo, bancos e chaves
bash tools/ci_run.sh cabine res://tools/cabine_probe.gd -- --semente=11 --roteiro  # escreve o que foi dito
```

`tools/noite_filme.gd` filma a noite em 3D; `--cabine --legenda` liga a transmissão, `--som` com `--write-movie` grava o áudio da mesma noite.

## Limites

- Ninguém ouviu as vozes: são sintéticas e foram conferidas por um programa que transcreve a fala, mais duração e volume. Os sobrenomes nem isso, só foram gerados. O dono precisa ouvir.
- Palavras curtas que o programa não entendeu bem: "Triângulo!", "Guilhotina!", "Cotovelada!", "Uppercut!" (pt), "Hook!" (en).
- Alemão, francês, russo e chinês ouvem e leem a cabine em inglês.
- Sem teste em celular nem APK. As falas somam 13 MB ao jogo.
