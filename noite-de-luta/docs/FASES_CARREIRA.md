# Carreiras, pedidos e notícias (para a 4.22)

Pedido do dono em 29/12/2026: "melhor subida, descida, sensações, ertc... realsita de acordo com o mundo real", "atletas podem fazer pedidos, queixas, reclamações" e "noticias mais refinadas, mais capricho, mais detalhes". Base `9a74c49a` da 4.21.2. Estado para continuar: [HANDOFF_CARREIRAS_NOTICIAS.md](HANDOFF_CARREIRAS_NOTICIAS.md). Esta frente não muda a versão nem o código do APK: a junção das quatro frentes da 4.22 faz isso.

## O que testar no jogo

1. Abra a ficha de um atleta da equipe. O cartão **Momento** diz em que fase ele está e por quê. Sem fase, sem pedido e sem promessa, o cartão não aparece.
2. Avance algumas semanas. Um atleta pede alguma coisa. O pedido chega à Caixa de entrada com a fala dele, e o botão **Responder** também aparece no cartão Momento.
3. Prometa uma luta e deixe o prazo vencer. A cobrança vem a público e a moral cai.
4. Abra **Combate**. Leia um resultado, uma prévia e um perfil. As matérias novas são **A sensação**, **Carreira** e **Reclamação**.
5. Na aba **Carreira** da ficha, a linha do tempo mostra as viradas do atleta.

## Fases da carreira (`scripts/systems/fase.gd`)

| Fase | Como começa | Efeito |
|---|---|---|
| Em evolução | Garoto com talento de sobra, troca de academia, derrota bem digerida, amadurecimento depois dos 29 | Treino rende o dobro e o teto sobe um pouco |
| Voando | Três vitórias seguidas ou cinturão | Confiança na luta |
| Renascimento | Veterano que troca de equipe ou vence quem ninguém esperava | Envelhece devagar e recupera fôlego |
| Má fase | Fim de uma boa série ou derrotas seguidas | Rende menos na luta. Vencer costuma encerrar |
| Acomodado | Cinturão ou dinheiro, em quem tem pouca disciplina | Treina metade e chega sem fôlego |
| Estagnado | Meses sem novidade | Quase não evolui |
| Desgaste | Terceiro nocaute sofrido em diante, ou idade | O queixo e a velocidade caem de vez |
| Cabeça longe | Luto ou problema com a justiça | Rende menos por alguns meses |

A **sensação** é o nome novo de que todos falam: até 28 anos, em série e definindo as lutas. São no máximo sete ao mesmo tempo, um por categoria. Em um ano e meio ela confirma (cinturão ou vitória sobre um top 8), cai ou passa.

`Fase.pull` casa quem está subindo com adversários acima no ranking. Antes, garotos de nível 85 a 91 ficavam presos entre o 25º e o 70º lugar.

O sorteio é próprio (semente do mundo, semana e atleta). Nada aqui toca em `w.rng`.

## Comparação com o UFC

`tools/arcos_carreira_probe.gd`, três anos, sementes 2027 e 77. O UFC real vem das fontes abaixo.

| Idade | Vence, real | Vence, jogo | Cai por nocaute, real | Cai por nocaute, jogo |
|---|---|---|---|---|
| até 24 | 58% | 65 a 67% | 10% | 11 a 22% |
| 25 a 27 | 55% | 63 a 65% | 13% | 14% |
| 28 a 30 | 52% | 57 a 58% | 15% | 13 a 15% |
| 31 a 33 | 48% | 49 a 50% | 17% | 18 a 19% |
| 34 a 36 | 43% | 40 a 42% | 22% | 24 a 25% |
| 37 ou mais | 38% | 32 a 34% | 25% | 30 a 32% |

"Cai por nocaute" é a parte das derrotas que sai em nocaute. A faixa até 24 anos tem cerca de cem lutas por carreira, e o número varia muito.

- Quem sobe cinco ou mais pontos de nível em um ano: 29 a 32 atletas do UFC por ano, contra 20 antes.
- Estreantes de até 26 anos no top 15: 2,0 a 2,7 por ano, contra 2,0 antes.
- Cinturões que mudam de dono: 11 por ano, contra 8,7 antes.
- **Limite:** o top 15 ainda envelhece, de 33,2 para cerca de 34 anos em três anos. A vantagem dos mais novos e a queda depois dos 37 seguem maiores que no UFC.

Fontes: [vitória e nocaute por idade](https://www.ufcalendar.com/blog/when-do-ufc-fighters-get-washed), [idade do auge](https://agentmma.com/mma-lab/ufc-fighter-peak-age).

## Pedidos e queixas (`scripts/systems/pedidos.gd`)

- **Empresário:** luta parada, porcentagem, adversário, revanche, camp fora, comissão técnica, categoria, folga, adiantamento, colega de treino, cinturão, saída e contestação dos juízes.
- **Presidente:** contrato, cinturão, luta parada, lugar no card, revanche, juízes, luta em casa e liberação.
- Cada pedido nasce de um fato do mundo e sai na voz de quem pede (`Persona.voice`). No máximo dois ficam abertos na equipe e três na liga, com três a cinco semanas entre um e outro.
- A resposta fica guardada. Promessa tem prazo, aparece no cartão Momento e é cobrada em público.
- Sem resposta, vale a opção marcada como Padrão, e o ânimo perde metade do que perderia com um não.
- O mesmo atleta não volta com o mesmo assunto antes de 52 semanas (`Pedidos.SAME`).
- Os outros atletas do UFC também reclamam. A organização responde semanas depois e o Combate conta os dois capítulos.
- No papel de atleta não há pedidos.

## Notícias (`pauta.gd` e `materias.gd`)

- `Pauta` tira os fatos da carreira: quem ele venceu, como a luta acabou, o que está em jogo, o que um tem de melhor contra o outro. `Materias` monta resultado, prévia, perfil, sequência, despedida, rivalidade e as três matérias novas.
- A mesma edição não traz duas matérias sobre o mesmo atleta. As últimas 60 falas não se repetem.
- As notas de vida pessoal ficam para nomes conhecidos, até seis por semana. Havia semana com cerca de setenta.
- Matérias antigas do save continuam como foram escritas.

## Save

`f.vida.fase`, `f.vida.arco`, `f.vida.sens`, `f.vida.ped`, `f.vida.deve`, `w.site.queixas`, `w.site.falas`, `w.site.sens_new`, `w.site.ped_w` e `w.site.fase_w`. Save antigo abre sem essas chaves.

## Testes

```sh
godot --headless --path . --script res://tools/carreira_viva_test.gd -- --semanas=4
godot --headless --path . --script res://tools/arcos_carreira_probe.gd -- --anos=3 --semente=2027 --arq=/tmp/arcos.json
python3 tools/arcos_carreira_resumo.py /tmp/arcos.json
godot --headless --path . --script res://tools/materias_probe.gd -- --semanas=16 --guarda=/tmp/mundo.json
godot --headless --path . --script res://tools/materias_probe.gd -- --mundo=/tmp/mundo.json --voltas=6
```

`carreira_viva_shots_runner` tira as telas pelo `design_shots.gd`, com `--mundo=` e `--fixed-fps 60`.
