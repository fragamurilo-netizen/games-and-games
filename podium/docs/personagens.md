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
cortes curtos os lados são de máquina, fio por fio (`AthleteBody.SIDES`). De longe ficam só as fitas de baixo, e nos níveis
Baixa e Média isso vale também de perto. Penteado novo: uma função em `tools/content/gerar_cabelo.py` e uma linha em `FIOS`.

**Balanço.** `scripts/athlete/hair_sim.gd` (`HairSim`) move uma corrente de 3 a 6 pontos (três correntes no cabelo solto) presa
à cabeça, com inércia, ar, peso e batida no crânio, na nuca e nas costas. O shader dobra as fitas pela corrente. Quais
penteados balançam e como: `HairCards.SWING`. Lê a pose que está no esqueleto, então vale no replay. O tempo é o que o corpo
andou (`Athlete.moved(dt)`); quem põe a pose por fora tem de chamar `moved`. Se a cabeça pula de lugar, recomeça do repouso.
Ligado do nível Alta para cima, até 15 m (já contando a lente) e 6 atletas; mais nos níveis de cima.

**Afro.** Cachos em mola, gerados por `tools/content/gerar_afro.py` (só numpy) em `cabelos_afro.bin` e `.json`.

## Barba e cabelo de máquina

`scripts/athlete/strands.gd` e `assets/shaders/barba.gdshader`. Tufos de quatro fios presos à cabeça subdividida, com a mesma
textura das expressões: acompanham boca e bochecha. A máscara da pele (`COLOR`) diz onde nasce; comprimento, queda e curva
são do shader. Substituiu as camadas de `pelo.gdshader`.

Para a barba por fazer, a textura da pele distribui os fios curtos ao redor do maxilar.
A máscara termina sob o queixo. Barbas compridas e cabelos raspados ainda usam tufos.
O rubor do rosto reage ao esforço independentemente do suor. Os olhos convergem ao
acompanhar um objeto próximo, com limite de 3,5 graus de cada lado.

## Músculo

`musculo()` em `athlete.gdshaderinc`, com os valores de `AthleteBody.flex()`. Bíceps, coxa e panturrilha incham quando a junta
dobra, com o mesmo desvio na pele e no uniforme. Tamanho pelo `musculo` da pessoa. Do nível Alta para cima, até 24 m.

## Roupa solta

`garment.gd` (corte), `cloth.gd` e `cloth.glsl` (física). A coxa erguida leva a grossura do calção (`Cloth._pack`) e empurra a
camisa sempre para o lado de fora; o calção fica rente à pele por baixo dela. A pele continua um pedaço para dentro da boca
da manga e da perna (`folgas` em `athlete_skin.gdshader`), para não se ver o avesso da camisa ali.

## Gerar de novo

Precisa de Blender 4.5, numpy, scipy, pillow, trimesh e embreex, do Human Base Meshes 1.4.1 e do MPFB 2. Nesta ordem, em
`tools/content/`: `exporta_esculpido.py` (dentro do Blender), `gerar_anatomia.py`, `gerar_rosto_fino.py`, `gerar_pele.py`,
`gerar_expressoes.py`, `gerar_boca.py`, `gerar_cabelo.py` e `gerar_afro.py` (este último só precisa de numpy). O uso de cada um está no começo do arquivo.

## Conferir

```
bash tools/run.sh --foto face_shot --paises=BRA,JPN --cabelos=curto1,rabo --canais="boca:0.6,sorriso_e:1;sorriso_d:1" --suor=0.6 --lente=5
bash tools/run.sh --foto body_shot --kits=sunga,luta,atletismo:f
bash tools/run.sh build_cost
bash tools/run.sh cabelo_test                    # física do cabelo sem tela: câmera lenta, quadro alternado, salto, giro
bash tools/run.sh --foto balanco_shot --cabelos=rabo_alto,tranca,longo --giro=110            # --rigido desliga a física
bash tools/run.sh --foto balanco_shot --cabelos=-,- --kit=futebol --sexo=m --foco=quadril --giro=50 --v=7
```

Custo de montar um atleta (ms, malha + nós), antes e depois: careca 139+130 e 138+134; curto 155+8 e 157+10; rabo alto 164+10
e 163+11; afro 141+24 e 160+10; careca com barba cheia 162+9 e 149+8. O preparo, uma vez por jogo, subiu de 578 para 648 ms.
Por quadro, no processador: cabelo 32 a 50 µs e músculo 4 µs por atleta de perto.

## O que falta

- O calção largo do basquete ainda fura a barra da camisa com o joelho alto. Engrossar mais a coxa não serve: a camisa vira aba.
- Curto e afro têm mais vértices que antes (102 mil contra 71 mil; 91 mil contra 54 mil). Falta medir em placa de vídeo real.
- Cabelo solto não bate nos braços nem nos ombros de lado, e os penteados em cartão (franja, bob2) não balançam.
