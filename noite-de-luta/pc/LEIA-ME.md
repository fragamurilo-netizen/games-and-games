# Material só do computador

Tudo o que estiver nesta pasta entra na edição Windows e **fica fora do APK, do App Bundle da Play Store e do iOS**
(`exclude_filter="pc/*"` nos presets Android e iOS de `export_presets.cfg`). No PC não há limite de tamanho.

- Organize por frente: `pc/imagem/`, `pc/animacao/`, `pc/audio/`, `pc/cinturoes/`, `pc/academias/`, `pc/menus/`.
- Nunca use `preload("res://pc/...")`, nem aponte uma cena (`.tscn`) ou um `.tres` de fora da pasta para dentro dela: no celular
  o arquivo não existe e o script deixa de compilar. Use `PcAssets`:

```gdscript
var tex: Texture2D = PcAssets.take("imagem/pele_8k.png", "res://assets/corpo3d/pele.png")  # no celular volta o segundo
var raw := PcAssets.bytes("animacao/capturas.bin")                                          # vazio fora do PC
if PcAssets.has("audio/torcida_48k.ogg"): ...
```

- O jogo precisa funcionar sem nenhum arquivo daqui. O que é do PC melhora, nunca é condição.
- `.bin`, `.json`, `.txt` e `.csv` já estão no `include_filter` do Windows. Outra extensão que o Godot não importa precisa
  ser somada lá.
- Foto de atleta, chave de assinatura, senha e APK continuam proibidos no git, aqui também. Arquivo acima de 95 MB o GitHub
  recusa: divida.
