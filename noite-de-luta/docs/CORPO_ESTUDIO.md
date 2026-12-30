# Corpo, pele, cabelo e dano da luta 3D (4.23.0)

## De onde vem cada coisa

| Parte | Origem | Onde fica |
|---|---|---|
| Malha e ossos | MakeHuman HM08 (CC0) | `data/corpo3d/humano.bin` |
| Anatomia e relevo do músculo | Bases humanas do Blender Studio (CC0), passadas para a malha do jogo | `assets/corpo3d/relevo_*.png`, `humano.bin` |
| Dobras do calção | Simulação de tecido própria no Blender | `assets/corpo3d/dobras*.png` |
| Fios do cabelo e cachos | `tools/corpo3d/assar_fios.py`, `assar_cachos.py` | `assets/corpo3d/fios.png`, `cachos.png` |
| Tatuagens | Desenho próprio | `data/tinta/chapas.bin` |
| Sangue e dano | `tools/corpo3d/sangue/assar.py` | `data/corpo3d/sangue.bin` |

Nada foi copiado de outro jogo. As imagens do UFC Undisputed 3 serviram só de referência visual.

## Sangue

Cada ponto do mapa guarda **quanto o filete precisa ter andado para molhar ali**: 0 na ferida, 1 no fim do caminho. O caminho sai de gotas soltas sobre a forma do rosto, em pé e deitado. Na luta, um número por ferida abre, escorre, seca e volta na reprise. Nada é sorteado no quadro.

- `blood_maps.gd` carrega os mapas (abaixo da qualidade equilibrada, um tamanho a menos).
- `skin_flow.gdshaderinc` tem o filme de sangue e o roxo; `human_skin.gdshader`, a ordem das camadas.
- `BodyWear.sides` fixa o lado de cada ferida no atleta. `run_film` faz o filete andar e `rub` esfrega no contato.
- `AppSettings.injuries`: 0 completo, 1 reduzido, 2 desligado.

## Conferir em imagem

```
xvfb-run -a -s "-screen 0 2000x2000x24" godot --audio-driver Dummy --path . --resolution 480x480 \
  --script res://tools/sangue_sheet.gd -- --out=/tmp/sangue.png --graus=leve,medio,pesado --cams=frente,lado,corpo
```

`cabelo_3d_sheet.gd` faz o mesmo com cabelo e barba, `contact_damage_sheet.gd` mostra um golpe do começo ao fim e `impacto_sheet.gd` compara o impacto.
