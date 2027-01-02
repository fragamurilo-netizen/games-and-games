# Capas e cenários de CagePulse

Os quatro JPEG vêm do Wikimedia Commons. As páginas abaixo identificam as fotos como obras do governo federal dos EUA em domínio público nos EUA. A presença dos atletas nas capas não representa patrocínio ou endosso. Antes de distribuir comercialmente o jogo, confira os direitos de imagem e de marca em cada território.

| Arquivo | Foto | Crédito |
| --- | --- | --- |
| `alex-pereira.jpg` | [Alex Pereira na pesagem](https://commons.wikimedia.org/wiki/File:UFC_Freedom_250_Ceremonial_Weigh_In_%289748623%29_%28cropped%29.jpg) | Sgt. 1st Class Brittany Primavera, U.S. Army |
| `ilia-topuria.jpg` | [Ilia Topuria na pesagem](https://commons.wikimedia.org/wiki/File:UFC_Freedom_250_Ceremonial_Weigh_In_%289748627%29%28cropped%29.jpg) | Sgt. 1st Class Brittany Primavera, U.S. Army |
| `kayla-harrison.jpg` | [Kayla Harrison após o UFC 316](https://commons.wikimedia.org/wiki/File:President_Donald_Trump_congratulates_Kayla_Harrison_after_her_victory_during_UFC_316_%2854577590491%29_%28cropped%29.jpg) | Daniel Torok, White House |
| `alex-cinturoes.jpg` | [Alex Pereira com os cinturões](https://commons.wikimedia.org/wiki/File:Freedom_250_press_conference_at_the_Lincoln_Memorial_on_June_12%2C_2026_-_26%28cropped%29.jpg) | U.S. Department of the Interior |

Os JPEG preservam os recortes publicados no Commons e servem só aos testes de retratos e de foto do menu: nenhuma tela os mostra e eles não entram no APK nem no Windows (`exclude_filter`). A foto que o jogador escolher para abrir o menu fica em `user://capas/`, neste aparelho. Voltar às fotos do jogo apaga essa cópia.

## Fotos do próprio jogo

Nenhum fundo de tela é imagem gerada. Todos são capturas do 3D do CagePulse, feitas por `tools/capas_menu.gd` e impressas em uma ou duas tintas na hora de mostrar:

| Pasta | O que é | Quem mostra |
| --- | --- | --- |
| `../capas/` e `pc/menus/` | lutas encenadas para a capa de cada modo | `MenuShots` |
| `../cenarios/` e `pc/menus/cenarios/` | arena, octógono, grade, passarela e academia vazios, em cinza | `ArenaArt` |

As pranchas geradas por imagem das versões antigas (`bastidores`, `octogono`, `noites`, `estrelas`, `campeoes`, `disputa`, `modalidades`) e os fundos de `ui/eventos`, `ui/profile` e `ui/atributos` saíram do jogo na 4.63.0.
