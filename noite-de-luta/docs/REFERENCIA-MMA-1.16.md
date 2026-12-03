# Referência empírica de resultados

O objetivo é comparar a distribuição do simulador com uma amostra de MMA profissional, sem escolher o resultado de uma luta para preencher uma cota.

Fonte: [UFC Historical Fight Dataset](https://github.com/larissapavan/ufc-historical-fight-dataset), espelho que declara coletar UFCStats. Usamos o [CSV de lutas no commit 320ecd5](https://github.com/larissapavan/ufc-historical-fight-dataset/blob/320ecd525c448eec22df97db1923b9bb72d4593d/fights.csv), de 17/05/2026, consultado em 03/12/2026. É uma compilação de terceiro, não uma base oficial certificada. O arquivo bruto fica fora do jogo e do repositório; o elenco permanece fictício.

Recorte: eventos de 01/01/2015 a 31/12/2025 e as doze categorias existentes no jogo. São **5.313 lutas**, sem URLs duplicadas. Agrupamos KO e TKO, finalizações e métodos de decisão; excluímos 70 resultados anulados, sem resultado ou por desclassificação. Peso casado, aberto e superpesado não entram. O CSV não diferencia empates dentro dos métodos de decisão; na comparação do simulador, DEC e EMP devem ser somados.

| Categoria | N | KO/TKO | Finalização | Decisão |
|---|---:|---:|---:|---:|
| M57 | 329 | 23,4% | 22,8% | 53,8% |
| M61 | 571 | 27,5% | 17,5% | 55,0% |
| M66 | 620 | 30,2% | 16,0% | 53,9% |
| M70 | 792 | 33,2% | 18,1% | 48,7% |
| M77 | 761 | 34,3% | 17,3% | 48,4% |
| M84 | 607 | 40,2% | 17,8% | 42,0% |
| M93 | 398 | 45,5% | 17,3% | 37,2% |
| M120 | 393 | 47,6% | 13,7% | 38,7% |
| F52 | 343 | 13,7% | 19,5% | 66,8% |
| F57 | 266 | 16,5% | 19,9% | 63,5% |
| F61 | 203 | 20,2% | 17,2% | 62,6% |
| F66 | 30 | 23,3% | 20,0% | 56,7% |

São tendências para calibrar dano, defesa, desgaste e oportunidades. A amostra mistura lutas de três e cinco rounds, atletas de elite e diferentes épocas; o mundo do jogo também tem amadores e circuitos regionais. F66 tem apenas 30 lutas e não sustenta um alvo preciso. Uma maioria de decisões no agregado não deve apagar o maior número de interrupções entre os pesados.

Reprodução após obter o CSV fixado:

```sh
python3 tools/mma_reference.py --csv=/tmp/ufc-fights-20260517.csv --out=imagens/1.16.0/validacao/referencia-ufc-2015-2025.json
```

O script confere SHA-256, unicidade e datas antes de agregar. Os contadores e percentuais estão no JSON; nenhuma imagem ou identidade de atleta real é incorporada ao jogo.
