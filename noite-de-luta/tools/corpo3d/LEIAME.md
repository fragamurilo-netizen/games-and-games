# Ferramentas do corpo 3D

Os arquivos prontos já estão em `data/corpo3d` e `assets/corpo3d`. Só é preciso rodar isto para **mudar** a forma do corpo, a pele, os fios, o sangue ou as dobras do calção.

## Preparo

Python 3.11 ou mais novo, com `pip install numpy scipy pillow trimesh embreex`. Para a escultura e o calção, Blender 5.2 e o pacote "Human Base Meshes" do Blender Studio (licença CC0), de <https://www.blender.org/download/demo-files/>.

```sh
export CORPO3D_DIR=/tmp/corpo3d            # pasta de trabalho, fora do repositório
export BASES_BLEND=/caminho/human_base_meshes_bundle.blend
```

## Escultura e relevo do músculo (`escultura/`)

```sh
blender -b -P tools/corpo3d/escultura/exporta.py          # tira as bases do pacote
for s in male female; do
  python3 tools/corpo3d/escultura/ajuste2.py $s             # põe o molde na pose da escultura
  python3 tools/corpo3d/escultura/naorigido.py $s           # veste o molde na superfície
  python3 tools/corpo3d/escultura/assa.py $s                # assa inclinação e sulco no mapa
done
python3 tools/corpo3d/escultura/gravar.py                   # grava humano.bin e relevo_*.png
```

`gravar.py` parte do `humano.bin` do commit `05e30457` e **desfaz** o que foi gravado depois. Por isso, rode em seguida, nesta ordem:

1. `poses_luta.gd`: uma vez para cada nome de `ge_a` a `ge_h` (sem `ge_f`), com lutas de estilos e categorias diferentes.
2. `pesos_novo.py` e `grava_pesos.py`: pesos do ombro sem beliscão.
3. `alca.py`: prende o alto do top à pele.

`pose_mao.gd`, `punho_fit.py` e `polegar_fit.py` procuram o ângulo dos dedos no punho fechado. O resultado foi copiado à mão para `scripts/ui/fight2d/human_3d.gd`.

## Dobras do calção (`calcao/`)

```sh
python3 tools/corpo3d/calcao/molde.py 0.34 $CORPO3D_DIR/entrada.npz 96
blender -b -P tools/corpo3d/calcao/sim.py -- $CORPO3D_DIR/entrada.npz $CORPO3D_DIR/sim.npz   # cerca de 5 minutos
python3 tools/corpo3d/calcao/dobras.py $CORPO3D_DIR/entrada.npz $CORPO3D_DIR/sim.npz $CORPO3D_DIR/dobras.npz
python3 tools/corpo3d/calcao/grava.py $CORPO3D_DIR/dobras.npz assets/corpo3d
```

As dobras que estão no jogo saíram de uma simulação com grade 96 e 120 quadros no total. Refazer `dobras.py` e `grava.py` a partir dela dá os mesmos arquivos, byte a byte. O relevo do músculo refeito do zero fica a menos de 1 nível de cor do que está no jogo, em média.

## O resto

| Muda | Rode |
|---|---|
| Fios e cachos do cabelo | `assar_fios.py`, `assar_cachos.py` |
| Cor base da pele | `aplainar_pele.py` |
| Caminho do sangue | `sangue/assar.py` |
| Tatuagens | `../tinta/baixar.py`, depois `../tinta/prepara.py` |
| Frases da coletiva | `../coletiva/monta_coletiva.py data/world/coletiva.json` |

## Olhar o resultado

`tools/bancada_viva.sh` deixa a luta aberta e tira fotos de perto em segundos (o uso está no começo do arquivo). `tools/rosto_mapas.gd` grava em PNG o que foi lido do retrato. `tools/provas_lote.sh` roda as provas em paralelo.

Boneco sem roupa e prévia de escultura são só para conferência interna. Não entram em mensagem, PR nem loja.
