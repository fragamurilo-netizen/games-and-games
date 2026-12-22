# Luta 3D

`FightView3D` mostra em 3D a luta que o `FightStage2D` conduz. O palco 2D decide golpes, distância e
tempo; a vista 3D lê as juntas dele, soma a captura de movimento e veste o corpo.

## Medidas

- 1 U = 21,5 cm, ou 4,66 U por metro. Um atleta de 1,78 m tem cerca de 8,3 U.
- Mundo: X ao longo da dupla, Y para cima, Z para a câmera. O lutador olha para `rig.dir * X`.
- Molde da cabeça em decímetros: olhos em (1,245, 7,283, ±0,308), topo 8,49, queixo 6,19.

## Arquivos (`scripts/ui/fight2d/`)

| Assunto | Arquivo |
| --- | --- |
| Cena, câmeras, luz, árbitro, poses | `fight_view_3d.gd`, `arena_light.gd` |
| Arena, público, LED | `arena_bowl.gd`, `arena_set.gd`, `bowl_3d.gdshader`, `led_3d.gdshader` |
| Captura na guarda e nos socos, guarda por atleta (`OWN`) | `capture_layer.gd` |
| Entrada: passada, corredor, câmeras | `gait_3d.gd`, `walk_set_3d.gd`, `walkout.gd` |
| Malha, medidas do corpo, rosto medido | `human_3d.gd`, `human_fit.gd`, `human_scan.gd` |
| Pele, cabelo, roupa, luva | `human_dress.gd`, `human_locks.gd`, `human_*.gdshader` |
| Sangue no ar e na lona | `arena_effects_3d.gd` |

## Cuidados

- O esqueleto anda com o nó raiz. Osso longe da raiz some da tela, porque a malha é cortada pela caixa.
- `coat` afina o corpo sob a camisa e precisa parar na gola.
- `peles3d.bin` e `rostos3d.bin` guardam só números. Foto nunca entra no repositório, no save ou no APK.
- `captura.bin` sai de `tools/captura/assar.py` com os BVH da CMU, que ficam fora do repositório.
- Classe nova: importe o projeto e rode `python3 tools/gen_screen_warmup.py`.
- A captura muda o ombro, então todo golpe novo precisa passar por `strike_chain`, `exchange_motion`,
  `impact_sequence` e `drape_motion` (`tools/ci_transmission.sh`). Elas medem o contato da luva, a mão
  livre, a emenda de dois golpes e a igualdade da reprise.
- Estado novo que muda a pose do 3D entra em `Capture.tape`; sem isso a reprise diverge.
- Na vista 3D a dupla guarda de 0,85 a 1,15 U a mais que no 2D quando ninguém bate
  (`FightStage2D._idle_gap`). O giro, a guarda e a leitura do lance são os mesmos.
- `lean` em `STYLES` e `OWN` soma aos 7 graus de `PLUMB`: a inclinação de quem foi gravado é tirada antes.
