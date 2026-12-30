# FaceGen 5: das fotos geradas ao banco do jogo

Estado, pendências e testes: [docs/ROSTOS_FACEGEN_4_22.md](../../docs/ROSTOS_FACEGEN_4_22.md).

Os scripts usam caminhos fixos: `/opt/w` (obra), `/opt/m` (modelos) e `/opt/venv` (Python). Em `tools/facegen/`, a obra muda com `FACEGEN_OBRA`. `ciclo.sh`, `galeria.sh`, `poses.sh` e `monta_fila.py` esperam o repositório em `/home/user/games-and-games`.

## Retomar

```
bash tools/facegen/geracao/prepara.sh modelos   # Python, modelos (uns 16 GB), fotos prontas e banco antigo
cd /opt/w
/opt/venv/bin/python velhos.py todo                         # recompõe as 165 pessoas antigas, para refotografar
/opt/venv/bin/python emb.py prod/todos.json prod/emb.pt     # texto em números: uns 35 min
nohup /opt/venv/bin/python fila.py >> prod/fila.log 2>&1 &  # gera na ordem de prod/fila.json
bash ciclo.sh pac                                           # lê as fotos novas e refaz data/retratos/
```

- `prepara.sh` sem argumento só remonta a pasta. Testei numa pasta vazia, e a leitura, a pele e o movimento rodaram a partir dela. A instalação com `modelos` foi escrita a partir do que usei e **não foi testada do zero**.
- Para parar a fila, crie `prod/pare`. Apague o arquivo para voltar.
- O `ciclo.sh` pode rodar com a fila andando. Ele só lê o que ainda não leu.
- Foto ruim: ponha o identificador em `prod/fora.txt` **antes** de empacotar. Depois disso o número já pode estar num save.
- No fim, copie `prod/img/` novo para `geracao/fotos/` (WebP) e `prod/ordem.json` para `geracao/listas/`.

## Passos

| Arquivo | O que faz |
|---|---|
| `geracao/pedidos.py`, `cabelos.py`, `expr.py` | escrevem os textos de pessoas, cabelos e expressões |
| `geracao/monta_fila.py` | monta a fila. Conta as pessoas de `data/retratos/rostos.json`; use só com o banco de 165 |
| `geracao/fila.py`, `int8.py` | geram as fotos (FLUX.2 klein 4B), com conta em int8 no processador |
| `1_ler.py` | marcos do rosto, segmentação e recorte |
| `2_molde.py` | malha do crânio ao ombro |
| `3_camadas.py pele`, `fios` | pele na malha; cabelo e barba pela diferença entre a pessoa careca e com cabelo |
| `6_movimento.py` | deslocamento e mapa de cor de cada expressão e idade |
| `5_dna.py` | medidas humanas em `data/retratos/dna.json` |
| `4_empacota.py` | grava `rostos.json`, `rostos_0.bin` e `molde.bin` |

Identificadores: `v` pessoa antiga, `nm`/`nw` homem e mulher novos, `tm`/`tw` os de prova, `hm`/`hw` cabelo, `x_pessoa_nome` expressão ou idade.

Conferir em imagem: `geracao/galeria.sh --n=40 --cols=8 --cell=200 --seed=5 --nome=final` grava em `/tmp/fg`. Opções: `--fem`, `--idade=70`, `--nac=BRA`, `--cara=riso,raiva`, `--mesmo`.
