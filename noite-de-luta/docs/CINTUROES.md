# Cinturões de campeão

O cinturão do jogo é uma peça em 3D: couro que dobra, placas rígidas em relevo, pedras, rebites, a marca da casa e o
nome do campeão gravados. A mesma peça aparece na luta 3D, nas cenas da campanha, na vitrine da tela Cinturões e, em
foto, no resto do jogo. Nada é foto de cinturão de verdade nem imagem de gerador.

## Onde aparece

| Lugar | Como | Arquivo |
|---|---|---|
| Luta 3D: entrega, cintura, duas mãos, ombro, uma mão | peça 3D | `fight_view_3d.gd`, `belt_prop.gd` |
| Campanha: conquista do título | peça 3D | `campaign_stage_*.gd` |
| Tela Cinturões, categoria escolhida | peça 3D que gira (`BeltStage`) | `titles_screen.gd` |
| Ombro dos campeões nos retratos | foto `ombro` | `champ_belt.gd` |
| Listas, competição, faixa de reinado, boxe | fotos `frente` e `placa` | `belt_art.gd` |
| Fundo da ficha do campeão (quadro largo) | foto `capa` | `arena_art.gd` |
| Luta 2D e pose Cinturão do estúdio | fotos `cintura*` e `frente` | `rig2d.gd`, `fight_stage_2d.gd`, `studio_pose.gd` |

Sem placa de vídeo (testes, servidor) vale o desenho simples de `BeltArt` e `ChampBelt`.

## Qual cinturão cada casa entrega

`BeltDesigns.of(look, kind)` responde com desenho, dois metais, esmalte, pedra e couro. `REAL` é a tabela da edição
pessoal e `STORE` a da loja, com a mesma chave (código em `competicoes_reais.json`). `HOUSES` cobre o mundo clássico,
`BOXING` as quatro entidades do boxe e `TOUGHEST` o desafio do mais duro. Casa sem linha escrita recebe um desenho pelo
formato de placa do pacote.

São 21 desenhos. `legado`, `pesado` e `real` lembram peças que existem e **só vão na edição pessoal**:
`tools/edicao_loja.gd` apaga os três e `tools/cinturoes/legado.py`. Os outros 18 são originais.

**Editor e mods.** Na ficha da casa:

- `cinturao`: `[couro, metal, pedra, formato]`, como sempre.
- `cinturao_modelo`: um id de `BeltDesigns.models()`. Com ele a ficha manda em tudo, inclusive nas cores de `cinturao`.
  Grave-o em qualquer edição do cinturão, mesmo que só a cor mude.
- `cinturao_metal2` e `cinturao_esmalte`: opcionais, em `#RRGGBB`.

O emblema é `OrgLook.mark(look, 512, true)`, branco com fundo transparente: o branco sobe do metal e o preto afunda.
Nome, categoria, bandeira e as pedras que viram rubi a cada defesa são gravados sozinhos.

## Usar numa cena ou num menu

```gdscript
# Cena 3D: quem dirige escolhe o jeito a cada quadro. O couro nunca estica.
var prop := BeltProp.make(figura.root, {"look": visual_da_casa, "info": {"name": "Silva", "wins": 2}})
prop.put(prop.waist(corpo))                                        # wrap, hands, shoulder, dangle
prop.put(prop.mix(prop.hands(a, b, cima, frente), prop.shoulder(corpo, 1), k))

# Menu, peça que gira: lista.add_child(BeltStage.make(look, 240.0, {"info": {...}})); palco.change(outro_look)
# Menu, foto: BeltArt.make(look, 150.0) ou, num _draw próprio:
var foto := BeltStudio.photo(look, {"shot": "frente", "px": 640})
if foto == null:
	BeltStudio.wait(self)      # redesenha quando sair
```

Quem desenha uma foto guarda a textura numa variável sua. O estúdio só segura até 24 MB de fotos no celular (96 MB no
computador) e devolve a mesma enquanto alguém a tiver.

## Como um desenho é feito

`tools/cinturoes/` desenha cada placa em milímetros, com Python (numpy, opencv-python, pillow, scipy e
fast_simplification), e assa a malha e o relevo:

- `forja.py` perfis, cordas, chanfros e letras; `pecas.py` louros, asas, globo, pedras; `couro.py` a correia.
- `casas.py` e `heroi.py` os 18 desenhos originais; `legado.py` os três da edição pessoal; `desenhos.py` a lista.
- `assar.py` grava; `luz.py` faz os ambientes de reflexo; `prova.py` desenha uma prévia sem abrir o jogo.

```
python3 tools/cinturoes/assar.py                 # todos, para data/modelagem/cinturoes (7,7 MB)
python3 tools/cinturoes/assar.py eclipse jaula   # só estes
python3 tools/cinturoes/assar.py eclipse --pc    # para pc/cinturoes (25 MB no total; só o Windows leva)
```

O mesmo desenho sempre dá o mesmo arquivo. Desenho novo: escreva a função, some a `desenhos.py`, asse com e sem `--pc`,
dê um nome em `BeltDesigns.NAMES` (e nos seis idiomas) e rode a sonda.

O arquivo (`CINT`) traz a malha e um atlas de seis camadas em cinza: inclinação x e y, sombra, segundo metal, esmalte e
fosco. `BeltForge` lê numa linha de trabalho. `Belt3D` veste com um material só, com a luz dele (`belt_3d.gdshader`): o
couro segue uma linha de 33 pontos e as placas ficam rígidas. `BeltEngrave` grava o que muda de uma casa para outra.

Limites do celular: até 13 mil triângulos, atlas de 1536, 5 texturas por cinturão e nenhuma luz a mais na cena. No
computador são cerca de 60 mil triângulos e atlas de 3072.

## Conferir

```
godot --headless --path . --script res://tools/cinturoes_3d_probe.gd          # casas, arquivos e linhas do couro
xvfb-run -a -s "-screen 0 2000x1400x24" godot --audio-driver Dummy --path . --resolution 1560x1000 \
  --script res://tools/design_shots.gd -- --runner=cinturoes_folha_runner --out=DIR --ate=24   # folha das 45 casas
#   --runner=cinturao_prova_runner --org=UFC [--loja] [--jeito=capa] [--tipo=duro] [--vago] [--modelo=asas --cores=...]
#   --runner=cinturao_luta_runner [--2d] [--loja] [--t=1.8,2.8,5.2]                            # a entrega
#   --runner=cinturoes_palco_runner [--vitrine | --tela | --ficha] [--loja] [--pc]             # menus e gestos
```

No renderizador do computador: `VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json godot --rendering-method forward_plus ... --pc`.

## De onde veio cada coisa

- Formas, relevo, couro, metal e luz: feitos por código neste repositório. Fotos de cinturões foram só estudo de
  proporção e acabamento; nenhuma entrou no jogo nem aqui.
- Letras gravadas: fontes do jogo e, na oficina, Cinzel e Michroma (SIL OFL 1.1, licenças em `tools/cinturoes/oficina`).
- Continentes do globo: Natural Earth 1:110m, domínio público.
- Marcas das casas: as mesmas de `OrgLook.mark`, com as regras de cada edição.
