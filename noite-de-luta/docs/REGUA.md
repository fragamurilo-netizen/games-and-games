# Régua de qualidade 0 a 100

Dezessete itens, cinco perguntas cada um (`docs/regua/criterios.json`). A resposta é 0 (não), 1 (em parte) ou
2 (sim, em todas as cenas pedidas). A nota é a soma sobre o máximo possível.

- Julga-se a imagem que sai do jogo, nunca a técnica usada. Ter shader de pele não dá ponto.
- Pergunta sem evidência fica `null` e sai da conta. Com menos de três respostas o item fica **sem nota**.
- Toda nota tem justificativa apontando o quadro. `tools/regua.py` recusa nota sem ela.
- 100 quer dizer: ao lado de um quadro de transmissão real do mesmo plano, ninguém aponta diferença naquele item.
  Use como referência fotos e vídeos de eventos reais, com o mesmo enquadramento. Não guarde essas imagens no
  repositório: são de terceiros.
- Desempenho e estabilidade só recebem nota com relatório de um celular (Opções > Laboratório).

## Como avaliar

```
SO=imagens PARES="medio pesado mulheres" bash tools/bancada.sh /tmp/agora
# movimento: sequência curta
godot ... --script res://tools/bancada.gd -- --out=/tmp/mov --imagens --cenas=trocacao --fotos=0,5,10,15,20,25,30
cp docs/regua/2026-12-30-partida.json docs/regua/AAAA-MM-DD-nome.json   # e responda de novo as cinco perguntas
python3 tools/regua.py docs/regua/AAAA-MM-DD-nome.json docs/regua/2026-12-30-partida.json
```

Quem fez a mudança não deve ser o único a dar a nota: olhe antes e depois sem saber qual é qual
(`tools/bancada_compara.py` monta as folhas) ou peça a outra pessoa.

## Ponto de partida

Versão 4.22.0 (3a42acfe), nível Equilibrado · 2026-12-30 · Claude, olhando as imagens da bancada

| Item | Nota | Respostas | Por quê |
|---|---|---|---|
| Realismo facial | 38 | 4 de 5 | Traços próprios nos dois homens; no par médio o olho de trás e a boca aparecem deformados na pose de guarda (medio_rosto_14). Expressão não foi avaliada. |
| Pele | 62 | 4 de 5 | Poros e sardas bons de perto. O hematoma do par médio lê como mancha amarela pintada. Faltou comparar tons lado a lado em close. |
| Anatomia | 70 | 5 de 5 | Pesado, médio e feminino bem diferentes. No chão a canela e o pé do atleta de cima afinam e ficam retos (medio_chao_14). |
| Deformação muscular | 50 | 4 de 5 | Braço e coxa mudam de volume, mas pouco à distância da câmera de luta. Tremor no impacto não dá para julgar em quadro parado. |
| Cabelo e barba | 33 | 3 de 5 | Curto convence de longe. O comprido é feito de fitas largas e chapadas (mulheres_rosto_14) e a franja nasce num degrau. |
| Roupas | 62 | 4 de 5 | Bermuda estampada boa. No chão o tecido do quadril vira um bloco liso e estufado (pesado_chao). |
| Equipamentos | 62 | 4 de 5 | A luva é um dos melhores itens do close. Não há protetor bucal visível. |
| Iluminação | 50 | 4 de 5 | Contraste de arena presente, mas a lona é clara e uniforme e o fundo se perde no preto. |
| Sombras | 50 | 4 de 5 | Há sombra projetada na lona. De cima, no chão, quase não há escurecimento onde os corpos se encostam. |
| Reflexos | 50 | 4 de 5 | Brilho no olho pequeno, luva e tubo da grade com reflexo próprio. |
| Movimentação | 50 | 4 de 5 | Golpes com giro de quadril legível. Sequência de 16 quadros; falta julgar em vídeo e comparar pesos. |
| Naturalidade das poses | 40 | 5 de 5 | Em pé a guarda é boa. No clinch a mão às vezes fica aberta no ar. No chão o atleta de cima apoia nas pontas dos pés, com as pernas retas e o quadril alto, em vez de deitar o peso. |
| Contato físico | 50 | 5 de 5 | Joelhada e soco do clinch chegam ao alvo. Na meia-guarda as pernas dos dois não se entrelaçam. |
| Arena | 50 | 5 de 5 | Octógono e patrocínios corretos; a plateia do fundo é escura e repetida, e a lona tem pouco uso. |
| Transmissão | sem nota | 2 de 5 | Em pé (celular) a cena usa só o miolo da tela. Cortes, reprise e placar não foram avaliados pela bancada. |
| Desempenho | sem nota | 0 de 5 | Sem nota até sair o primeiro relatório de um celular. O servidor não tem placa de vídeo. |
| Estabilidade | sem nota | 0 de 5 | Sem nota até a medição no celular. |

Média dos 14 itens com nota: 51. Itens sem nota: 3.
