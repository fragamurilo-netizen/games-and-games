# Gravar as falas da cabine

`falas.txt` tem todas as falas: `chave voz energia` (N narrador, C comentarista; 0 a 2) e uma linha por idioma, com as variações separadas por `|`. `@` é o lugar do nome; quando ele faz falta na frase, a gravação ganha uma versão com o canto.

```bash
python3 -m venv v && v/bin/pip install piper-tts kokoro-onnx faster-whisper scipy numpy
# modelos numa pasta: pt_BR-faber-medium, pt_BR-cadu-medium e es_ES-davefx-medium (rhasspy/piper-voices, .onnx e .onnx.json),
# kokoro.onnx e voices.bin (kokoro-onnx v1.0)
v/bin/python grava.py --lingua=pt --modelos=MODELOS --tmp=TMP          # só o que falta; confere cada fala por transcrição
v/bin/python grava.py --lingua=pt --modelos=MODELOS --tmp=TMP --nomes  # sobrenomes, sem conferência
v/bin/python grava.py --lingua=pt --tmp=TMP --junta                    # monta assets/audio/voz/cabine/
```

O TMP não vai para o repositório. Para gravar só uma fala nova, `--semeia` antes: ele tira do banco do jogo as falas que já existem e as põe no TMP, e a gravação faz só o que falta. `--nucleos=N` limita os núcleos.

`--motor=qwen` grava com o Qwen3-TTS (Apache 2.0) a partir das vozes de referência de `vozes/`, que são sintéticas e fictícias; `--modelos` aponta a pasta do modelo e `--ouvido` a do Whisper que confere. Ainda não é a voz que está no jogo.

`nomes_reais.txt` e os bancos `reais_*` não entram na edição da loja (`tools/edicao_loja.gd`). Mudou uma chave, rode `cabine_probe`.

# Gravar o locutor da arena

`falas_arena.txt` tem as chamadas (`a_*` na apresentação, `r_*` no resultado) com a energia de cada uma; notas e cartéis saem de `arena.py`. `nomes_arena_gerados.txt` e `nomes_arena_reais.txt` têm `p Nome` e `s Sobrenome`.

```bash
v/bin/python arena.py --modelos=MODELOS --tmp=TMP --so=falas,numeros,cartel --parte=0/3   # só o que falta; três processos
v/bin/python arena.py --modelos=MODELOS --tmp=TMP --so=nomes --parte=0/2                 # uns 4.300 nomes, mais de uma hora
v/bin/python arena.py --modelos=MODELOS --tmp=TMP --confere --so=falas                   # transcreve e mostra o que soou errado
python3 arena.py --tmp=TMP --junta                                                       # monta assets/audio/voz/arena e pc/audio
```

Depois rode `arena_voice_probe`.
