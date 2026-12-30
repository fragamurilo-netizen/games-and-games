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
