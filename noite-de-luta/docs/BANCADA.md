# Bancada da luta 3D

Mede e fotografa sempre as mesmas cinco cenas (rosto de perto, trocação, clinch, chão, arena inteira),
com os mesmos atletas, os mesmos lances e passo fixo. O quadro N tem a mesma pose em qualquer máquina:
duas rodadas da mesma versão dão imagens idênticas, ponto a ponto.

```
bash tools/bancada.sh /tmp/antes                 # na versão de antes
bash tools/bancada.sh /tmp/depois                # com a sua mudança
python3 tools/bancada_compara.py /tmp/antes /tmp/depois --out=/tmp/comparacao
```

Sai uma tabela (`comparacao.md`) e uma folha por cena com antes, depois e diferença. Só imagens:
`SO=imagens` (perto de um minuto). Só tempo: `SO=tempo`. `PARES="medio pesado mulheres"` troca os atletas,
`NIVEL=0..3` troca a qualidade (o 1 é o que o celular comum recebe).

## Como ler

- **Scripts** (`palco_ms`, `cena_ms`): GDScript por quadro. É o número mais estável do servidor.
- **Chamadas e triângulos**: não dependem da máquina. Servem de orçamento para o celular.
- **Quadro e placa no servidor**: desenho por software. Só vale para comparar antes e depois ali mesmo.
- Número de computador não é número de celular. O relatório guarda o aparelho e o comparador recusa
  (código 3) tempos de máquinas ou níveis diferentes.

## Ponto de partida (30/12/2026, base da 4.23.0 em 3a42acfe, nível 1)

Servidor de 4 núcleos (Xeon 2,1 GHz), sem placa de vídeo. **Não é número de celular.**

| Cena | Scripts (ms, mediana) | Chamadas | Triângulos |
|---|---|---|---|
| Rosto de perto | 2,6 + 3,3 | 77 | 392 mil |
| Trocação | 3,0 + 3,6 | 88 | 392 mil |
| Clinch | 3,5 + 2,2 | 105 | 393 mil |
| Chão | 3,2 + 2,8 | 91 | 399 mil |
| Arena inteira | 2,6 + 3,4 | 121 | 398 mil |

O cabelo das três cabeças soma 132 mil triângulos, e o árbitro sozinho custa tanto quanto um lutador.

## Primeira leva de otimização (30/12/2026)

Mesmas cenas, mesma máquina, imagens **idênticas ponto a ponto** nas cinco cenas (par médio) e em quatro
cenas dos pares pesado e feminino.

| Cena | Triângulos antes | Depois | Chamadas antes | Depois |
|---|---|---|---|---|
| Rosto de perto | 392 mil | 139 mil | 77 | 49 |
| Trocação | 392 mil | 257 mil | 88 | 75 |
| Clinch | 393 mil | 393 mil | 106 | 106 |
| Chão | 399 mil | 399 mil | 91 | 91 |
| Arena inteira | 398 mil | 350 mil | 121 | 116 |

- Cada corpo tem agora uma caixa que acompanha a pose (`Human3D.bound`). Quem está fora do quadro não é
  desenhado; a sombra dele continua.
- Scripts do palco: 2,6 para 2,2 ms na trocação, 3,0 para 2,5 no clinch, 2,9 para 2,4 no chão e 2,9 para 2,5
  numa luta do motor. Na cena 3D não houve ganho mensurável.

## Segunda leva: clinch e chão (30/12/2026)

Imagem 3D de 662x1433, nível 1, já com a 4.22.1. O "antes" inclui a primeira leva.

| Cena | Triângulos antes | Depois |
|---|---|---|
| Trocação | 257 mil | 209 mil |
| Clinch | 393 mil | 297 mil |
| Chão | 399 mil | 284 mil |
| Arena inteira | 350 mil | 221 mil |

- Cada malha do corpo leva versões com menos triângulos (`Human3D._layer`) e o motor escolhe pelo tamanho na
  tela. O desvio aceito por nível está em `FightQuality.MESH_ERROR`. Só a luta 3D usa; retratos não mudam.
- Aqui a imagem **não** é idêntica: menos de 0,5% dos pontos mudam de forma perceptível, em contornos.
  `CARE_CLOTH`, `CARE_HEAD` e `CARE_HAIR` seguram gola e linha do cabelo, que quebravam na primeira tentativa.
- No servidor, por software: chão 707 para 624 ms por quadro; no clinch a diferença (807 para 783 ms) está
  dentro da variação da máquina. **Nada disso é número de celular.**
- A bancada agora espera o retrato do atleta. Antes, a primeira cena podia sair com outro cabelo.

## Prova de pose idêntica

Quem otimiza conta de pose, contato ou passada precisa provar que nada mudou:

```
godot --headless --audio-driver Dummy --path . --script res://tools/pose_igual.gd -- --out=/tmp/antes   # versão de antes
godot --headless --audio-driver Dummy --path . --script res://tools/pose_igual.gd -- --out=/tmp/depois
python3 tools/pose_compara.py /tmp/antes /tmp/depois
```

Grava cada osso, as poses e a câmera em 2.700 quadros por par, incluindo uma luta do motor com intervalo.
A nota de qualidade da imagem fica em [REGUA.md](REGUA.md).
