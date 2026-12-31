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

O TMP não vai para o repositório: sem ele, uma fala nova pede gravar o idioma inteiro de novo (uns 30 minutos por idioma em um núcleo). `nomes_reais.txt` e os bancos `reais_*` não entram na edição da loja (`tools/edicao_loja.gd`). Mudou uma chave, rode `cabine_probe`.
