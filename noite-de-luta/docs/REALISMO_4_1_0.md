# CagePulse MMA 4.1.0 · Luta 3D no rumo dos jogos de transmissão

Godot 4.7.2 com GL Compatibility. A referência visual foi o UFC Undisputed 3: corpo com músculo definido e suado, luz dura vinda de cima, plateia na penumbra e guarda baixa. Mudam só a imagem e a pose. Fichas, resultados das lutas e formato dos saves continuam os mesmos.

## O que mudou

- **Corpo.** `tools/corpo3d/desenhar_musculos.py` redesenha o relevo a partir da origem e da inserção de cada músculo: peitoral, deltoide, bíceps, tríceps, dorsal, serrátil, gomos do abdome, quadríceps e panturrilha. `tools/corpo3d/costurar_perfis.py` tira a emenda que riscava as costas. `athlete_build.gd` alarga ombro, peito, braço e pescoço dos homens e dá um mínimo de definição a quem luta profissionalmente, sem apagar a barriga dos pesados.
- **Pele.** Em `human_skin.gdshader` o atleta já entra aquecido, com um filme fino de suor no ombro, no peito e nas costas. O sulco entre os músculos escurece mais, a pele clara ganhou manchas de sangue nas juntas, no pescoço e no peito, e o contraluz recorta a silhueta.
- **Luz.** Em `fight_view_3d.gd` o refletor principal (`KEY`) desce quase na vertical, o preenchimento (`FILL`) caiu e a plateia recebe menos luz (`HOUSE`). Os celulares da torcida ficaram do tamanho de celulares.
- **Guarda e golpes.** Em `capture_layer.gd`, `HUNCH` curva o tronco mais 6 graus à frente enquanto ninguém bate, fora do boxe (na 4.1.1; a 4.1.0 curvava também no golpe e encurtava o direto), `STAND`, `SETTLE_TALL` e `SETTLE_LOW` dobram mais o joelho e `TUCK` avança a cabeça e a encaixa entre os ombros. O tronco de quem apanha vai mais longe (`ROCK`).
- **Retratos.** `rosto.gdshader` e `corpo.gdshader` ganharam luz de um lado só, poros, brilho de pele, lábio perto do tom da pele e cor menos saturada. `Portraits.VERSION` passou a 105, então os retratos gerados são refeitos na primeira abertura. As fotos reais não mudam.

## Como conferir

```bash
godot --headless --path . --import
xvfb-run -a -s "-screen 0 1400x1000x24" godot --audio-driver Dummy --path . --resolution 960x600 --script res://tools/realismo_sheet.gd -- --out=/tmp/luta.png --cams=tv,inteiro,a,b --em=6,9
xvfb-run -a -s "-screen 0 1800x1800x24" godot --path . --resolution 1500x1400 --script res://tools/design_shots.gd -- --runner=retratos_gerados_runner --out=/tmp/retratos
```

Para refazer o relevo, rode `desenhar_musculos.py ORIGEM DESTINO male|female` sempre sobre o mapa da 4.0.11 (`git show 0e8341f3:noite-de-luta/assets/corpo3d/relevo_male.png`), nunca sobre o resultado.

## Limites

- As imagens foram conferidas com renderização por software. Falta ver brilho, contraste e quadros por segundo em um celular Android.
- As costas dos atletas mais pesados ainda têm um risco horizontal fraco perto da escápula.
- O corpo é uma malha só para todos os homens e outra para todas as mulheres. Rosto escaneado e captura de movimento própria, como nos jogos de console, não entram nesta versão.
