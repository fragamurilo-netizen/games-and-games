# Camiseta de pano

Gera `data/world/camiseta3d.bin`, lido por `scripts/ui/fight2d/shirt_3d.gd`: o molde costurado, a superfície lisa do
desenho, os sólidos do corpo que empurram o pano e a ruga fina.

1. `PANO=/tmp/pano MUNDO=mundo.bin godot --headless --path . --script res://tools/modelagem/roupa/exporta_corpo.gd` tira do
   jogo o corpo médio de homem e de mulher. `mundo.bin` é um `var_to_bytes(world.to_dict())`.
2. `PANO=/tmp/pano python3 gera.py` corta, costura e alisa as duas malhas de controle (celular e medio).
3. `PANO=/tmp/pano python3 ruga.py` faz a textura de ruga.
4. `PANO=/tmp/pano python3 empacota.py SAIDA.bin celular medio` junta tudo.
5. `caido_*.f32` é quanto cada ponto desce do corte até assentar no corpo parado. Sai do próprio simulador: depois de mudar o
   molde, apague os dois, empacote, deixe a camiseta cair em `tools/camiseta_sheet.gd` e guarde a diferença de novo.

`entra.py` mede, num arquivo de `camiseta_sheet.gd --dados=`, quanto o pano entra no corpo. Tudo em metros, com o quadril na
origem. As partes: frente, costas, mangas e gola, costuradas numa malha só, com UV em metros de tecido aberto.

Roupão do pugilista e moletom saem do mesmo molde, com outro corte (`PECAS` em `gera.py`):

    PANO=/tmp/pano python3 empacota.py data/world/roupao3d.bin roupao_celular roupao_medio
    PANO=/tmp/pano python3 empacota.py data/world/moletom3d.bin moletom_celular moletom_medio

Quem escolhe a peça é `Rig2D.cloth_piece()`: no boxe, roupão; `walk_top` 1 camiseta, 2 moletom, 3 moletom com o capuz erguido.
O capuz é `hood_3d.gd`. A manga comprida tem um sólido a mais no cotovelo e, na pele, o braço afina por dentro dela.
