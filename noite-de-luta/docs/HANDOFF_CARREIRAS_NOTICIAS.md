# Handoff: carreiras, pedidos e notícias (frente da 4.22)

Escrito em 29/12/2026, 19h15 (Brasília). As regras do que foi feito estão em [FASES_CARREIRA.md](FASES_CARREIRA.md). Este arquivo diz onde a frente parou.

| Item | Valor |
|---|---|
| Branch | `claude/project-thread-hlvr69` |
| PR | [#339](https://github.com/fragamurilo-netizen/games-and-games/pull/339), aberto sobre `claude/project-thread-luhy0v` (#336) |
| Base | `9a74c49a`, 4.21.2 / código 283 |
| Versão e código do APK | Não mudaram. A junção das quatro frentes escolhe a versão |

## Pedido do dono (29/12), nas palavras dele

- "melhor subida, descida, sensações, ertc... realsita de acordo com o mundo real"
- "atletas podem fazer pedidos, queixas, reclamações"
- "noticias mais refinadas, mais capricho, mais detalhes"

## Feito

- **Fases da carreira e sensações:** `scripts/systems/fase.gd`, ligado a treino, idade, balança, pós-luta, troca de equipe e casamento de lutas do UFC.
- **Pedidos e queixas:** `scripts/systems/pedidos.gd`, com 13 pedidos para o empresário, 8 para o presidente e as queixas dos outros atletas do UFC.
- **Notícias:** `scripts/systems/pauta.gd` (fatos e frases) e `scripts/systems/materias.gd` (textos), usados por `combate.gd` e `noticiario.gd`.
- **Telas:** cartão Momento na ficha (`career_moment.gd`), fase na lista da equipe, pedido na Caixa de entrada e na folha de decisão, viradas na linha do tempo, três matérias novas no Combate.
- **Provas novas:** `carreira_viva_test` (entrou na Action), `arcos_carreira_probe`, `arcos_carreira_resumo.py`, `materias_probe`, `carreira_viva_shots_runner`.

## Pela metade

Nenhum código ficou pela metade. O que ficou sem medir ou sem olhar:

- **Pedidos do presidente.** Passam no teste sem tela. Não foram vistos em captura.
- **Tempo da semana.** Com a máquina carregada, o trecho Combate foi de 90 para 192 ms por semana. Depois `_streak` caiu de 30 para 7 ms, e o total não foi medido de novo. `Fase.month` leva cerca de 45 ms, uma vez por mês.
- **Ânimo da equipe.** Com um jogador automático que não responde a nada, a média ficou entre 34 e 52 em cinco anos, contra 48 a 57 antes. É uma semente só, com seis atletas. No primeiro ano os pedidos somaram ânimo, e a diferença veio das derrotas e lesões. Ninguém saiu da equipe nas duas versões.

## Falta

1. Juntar com as outras três frentes e escolher a versão.
2. Depois da junção, rodar `python3 tools/gen_screen_warmup.py`. `scripts/ui/screen_warmup.gd` é gerado e vai dar conflito.
3. Regravar `tests/mundo_26sem.txt` com `world_fingerprint.gd -- --write` se outra frente mexer na simulação, e conferir `--sequencial` e `--paralelo`.
4. Escrever a rodada da 4.22 no `HANDOFF.md` e atualizar a `PASSAGEM.md`. Não mexi nos dois para evitar conflito.
5. Ver os pedidos do presidente na tela.

## Simulações

Três anos, sementes 2027 e 77, com as fases finais:

| Medida | Antes (6 anos, 2027) | Agora, 2027 | Agora, 77 | UFC real |
|---|---|---|---|---|
| Vence, 25 a 27 anos | 62% | 63% | 65% | 55% |
| Vence, 31 a 33 | 51% | 49% | 50% | 48% |
| Vence, 37 ou mais | 32% | 32% | 34% | 38% |
| Derrota por nocaute, 37 ou mais | 32% | 30% | 32% | 25% |
| Vence depois de três derrotas seguidas | 43% | 44% | 40% | 48% ou mais |
| Continua no top 15 um ano depois | 85% | 85% | 87% | sem fonte |
| Estreantes de até 26 anos no top 15, por ano | 2,0 | 2,7 | 2,0 | sem fonte |
| Cinturões que mudam de dono, por ano | 8,7 | 11,0 | 11,0 | sem fonte |

O top 15 ainda envelhece, de 33,2 para cerca de 34 anos em três anos. Isso já acontecia antes e melhorou pouco. Os botões são `Fase.reach`, `Fase.pull` e o envelhecimento em `development.gd`.

Portão de dez anos, semente 2027: passou nos dois papéis. O top 5 foi de 83,8 para 81,9 no empresário e de 83,0 para 81,3 no presidente. O limite é 3,0 pontos.

## Testes

Passaram no código final: `check_scripts` (1153 scripts, 0 com erro), `carreira_viva_test` (0 falhas) e `world_fingerprint` (igual a `tests/mundo_26sem.txt`, que foi regravado de propósito).

Passaram antes dos últimos ajustes em `pedidos.gd` e `decisions.gd`: portão de dez anos, um ano de mundo nos dois papéis, 15 saves antigos, impressão sequencial igual à paralela, e as provas de mundo real, cinturões, ranking, casas, plano, troca de papel, liga rival, três espaços, cenários, rivalidades, reality, mídia, balança, contratos do UFC, carreira direta, comissão, caixa, históricos, cards, TV, mercado por divisão, Combate, redação, vida e personalidade.

- **Falhou e foi corrigida:** `press_probe` parava quando um atleta infeliz saía da equipe na mesma semana da luta. O erro era da sonda, que agora guarda o atleta antes da luta. A sonda corrigida não rodou os seis anos inteiros.
- **Falhou e foi corrigida:** o pedido de categoria respondia vazio quando o atleta já estava na categoria pedida.
- **Action do PR #339**, no commit `80d2892c`: `verificar`, `carreira`, `dez-anos` e `atletas` passaram. `transmissao` reprovou em `distancia-soco` e parou ali. As provas que vêm depois nesse grupo não rodaram. Veja abaixo.
- Nada foi testado em celular de verdade.

## Prova que reprova às vezes: `distancia-soco`

O defeito é da luta e já existia na 4.21.2. Esta frente não mexe em luta nem em animação.

- **O que acontece:** o soco reto no corpo chega com o cotovelo perto de 110 graus. O mínimo da prova é 118.
- **Por que só às vezes:** `distancia_soco_probe.gd` deixa a luta andar um quadro com o tempo real da máquina antes de começar. A pose de partida muda, e a mediana de seis golpes fica ora em 110, ora em 159. No código da 4.21.2, sem nada desta frente, reprovou uma vez em quatro.
- **Como repetir sempre:** na sonda, passe `await process_frame` para depois de `view.set_process(false)` e `stage.set_process(false)`. Com isso ela dá o mesmo resultado em toda rodada e reprova: 109 graus aqui e 113 na branch das lutas, `claude/project-thread-vz0whn`.
- **O que falta:** corrigir o braço do `direto_corpo` na animação e só então enviar essa mudança da sonda. Não afrouxe o limite. Não enviei a mudança porque a Action passaria a reprovar sempre.

## Cuidados

- Os sistemas novos têm sorteio próprio e não tocam em `w.rng`. Mantenha assim, ou a luta em paralelo deixa de dar o mesmo mundo.
- Tudo que entra na luta passa por `Career.weigh_in`. Não mexi em `fight_engine.gd`.
- `Pauta.at(evento)` escolhe "no UFC 341" ou "na Noite…". Use isso em vez de escrever "na %s".
- Fala nova com gênero usa `{o|a}`. O teste reprova texto com `{`, `%s` ou ponto dobrado.
- **Para a frente das lutas:** as matérias mostraram placares como 128 a 2 em golpes significativos numa luta encerrada no terceiro round. Vale conferir no motor.
- Em algumas capturas o retrato apareceu como silhueta na folha de decisão, na Caixa e na lista da equipe. Pode ser só o carregamento, e a frente dos atletas cuida do defeito das silhuetas.
