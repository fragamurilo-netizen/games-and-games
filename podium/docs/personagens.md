# Personagens do Podium

O corpo é montado em código por `scripts/athlete/athlete_body.gd`: malha MakeHuman com a forma da pessoa, anatomia
esculpida por cima (`realista/male` e `realista/female`), cabeça subdividida, uniforme, cabelo e tênis.

## Expressões do rosto

`scripts/athlete/fine_head.gd` e `assets/shaders/rosto.gdshaderinc`. Não são blend shapes nem ossos: os deslocamentos
ficam numa textura só, igual para todos, e cada atleta liga os canais com parâmetros de instância do `MeshInstance3D`.
Pele, barba, sobrancelha, cílios, dentes e língua andam juntos.

| Canal | O que faz |
| --- | --- |
| `piscar_e`, `piscar_d` | fecha a pálpebra (0 relaxada, 1 fechada) |
| `olhos_abertos`, `aperta` | arregala; aperta as pálpebras |
| `testa_dentro`, `testa_fora`, `franzir` | ergue a sobrancelha por dentro e por fora; franze |
| `nariz`, `bochecha` | torce o nariz; enche a bochecha |
| `sorriso_e`, `sorriso_d`, `triste` | cantos da boca para cima e para baixo |
| `boca` | abre a mandíbula |
| `labios_apertados`, `labios_estica`, `bico` | aperta, estica e projeta os lábios |

```gdscript
FineHead.express(esqueleto, {"sorriso_e": 0.8, "boca": 0.3})   # os que faltam ficam em 0
FineHead.express_v(malha, valores)                             # 16 valores na ordem de FineHead.CHANNELS, a cada quadro
AthleteBody.dress(corpo, {"suor": 0.7, "esforco": 0.5})        # 0 a 1; suor também molha o cabelo
```

Não mova os ossos da mandíbula, da boca, da sobrancelha e das pálpebras: o movimento somaria duas vezes. Os ossos dos olhos
continuam valendo para o olhar. As rugas da testa, entre as sobrancelhas e do canto do olho aparecem com os canais e com a idade.

## Quem é quem

`scripts/core/person.gd` sorteia tudo e guarda em `spec`. As novidades: `cicatriz` (0 = sem; o resto é a semente do lugar),
`palpebra` (quanto a pálpebra cai em repouso) e os penteados `cacheado`, `rabo_alto`, `nago` e `longo`. O sorteio delas é
separado, então força e resultado das provas não mudam.

## Cabelo

`scripts/athlete/hair_cards.gd` e `assets/shaders/fios.gdshader`. `AthleteBody.FIOS` liga o nome do penteado ao desenho. Nos
cortes curtos os lados são pelo em camadas (`AthleteBody.SIDES`). De longe ficam só as fitas de baixo, e nos níveis Baixa e
Média isso vale também de perto. Penteado novo: uma função em `tools/content/gerar_cabelo.py` e uma linha em `FIOS`.

## Gerar de novo

Precisa de Blender 4.5, numpy, scipy, pillow, trimesh e embreex, do Human Base Meshes 1.4.1 e do MPFB 2. Nesta ordem, em
`tools/content/`: `exporta_esculpido.py` (dentro do Blender), `gerar_anatomia.py`, `gerar_rosto_fino.py`, `gerar_pele.py`,
`gerar_expressoes.py`, `gerar_boca.py` e `gerar_cabelo.py`. O uso de cada um está no começo do arquivo.

## Conferir

```
bash tools/run.sh --foto face_shot --paises=BRA,JPN --cabelos=curto1,rabo --canais="boca:0.6,sorriso_e:1;sorriso_d:1" --suor=0.6 --lente=5
bash tools/run.sh --foto body_shot --kits=sunga,luta,atletismo:f
bash tools/run.sh build_cost
```
