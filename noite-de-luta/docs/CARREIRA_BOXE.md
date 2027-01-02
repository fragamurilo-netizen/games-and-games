# Carreiras de boxe: boxeador e empresário

Pedido do dono (02/01/2027): "Carreira do boxe mais ampla, realista, igual é na vida real a carreira de um boxeador. Permitir tbm ser empresario, igual vida real, inspire-se em Leather, jogo de android".

Leather serviu de ideia de gênero. Nenhum texto, arte, nome ou número veio de lá.

## Onde fica

**Boxe → Carreira** abre a porta com dois cartazes, **Boxeador** e **Empresário**. Cada um tem o próprio arquivo e continua de onde parou. A carreira antiga, de academia, segue no mesmo lugar como **Carreira rápida**.

| Carreira | Tela | Arquivo |
| --- | --- | --- |
| Boxeador | `box_life` | `user://boxe_boxeador.cpb` |
| Empresário | `box_office` | `user://boxe_empresario.cpb` |
| Rápida (a de antes) | `boxing` | `user://boxe.cpb` |

As duas valem na edição pessoal e na da loja. Todo mundo do boxe é fictício nas duas.

## O mundo

`BoxingLife` (`scripts/systems/boxing_life/world.gd`) simula umas 850 pessoas em 21 categorias, semana a semana, com promotoras, quatro entidades, ranking, desafiante obrigatório, eliminatória, leilão de bolsas e cinturões nacional, continental e internacional. Antes de o jogador entrar, o mundo anda 14 anos sozinho: os cartéis, as rivalidades e os campeões que aparecem aconteceram de verdade ali dentro.

## Boxeador

1. **De onde você vem.** Seis origens (projeto social, família de boxe, seleção amadora, outro ringue, começo tardio, longe de casa). Mudam idade, dinheiro, emprego, cartel amador e o que já se sabe fazer.
2. **Amador.** Torneios de bairro até os Jogos, em três rounds. Medalha vira bônus na hora de assinar. Dá para pular esta fase.
3. **Profissional.** Propostas com adversário, cidade, bolsa e prazo conhecidos antes de aceitar. Na mesa dá para pedir bolsa, bônus por vitória, luta em casa, prazo, revanche, limite de hidratação e tamanho do ringue. Cada pedido gasta a paciência do outro lado.
4. **Camp.** Uma decisão por semana: físico, técnica, sparring, estudo ou descanso. A tela mostra gás, ritmo, leitura do rival, desgaste e peso projetado até a balança.
5. **Balança e coletiva.** Quem estoura paga multa. Campeão que estoura perde o cinturão ali.
6. **A luta.** No controle ou simulada, com o canto e o médico que o boxe já tinha. Sair no meio guarda os rounds lutados.
7. **Contracheque.** Treinador, empresário, cutman, taxa da entidade, exames. Depois vêm o laudo, as semanas de descanso médico e o que a luta ensinou.
8. **Vida.** Emprego, moradia, família, amigos, compras, vinte sonhos e 88 histórias com escolhas e consequências.
9. **Fim.** O corpo cobra, a comissão pode negar a licença, e parar bem também é um sonho. Aposentado, o boxeador pode virar empresário no mesmo mundo.

## Empresário

1. **De onde você vem.** Ex-boxeador, mesa de contratos, academia de bairro ou voz da televisão. Mudam caixa, olho para talento, negociação, cuidado com gente e contatos.
2. **Garimpo.** Academia, torneio amador, noitada e viagem custam tardes e dinheiro. O teto de cada um aparece como palpite em faixa, que estreita ao assistir de novo.
3. **Contrato.** Percentual, luvas, ajuda por mês, duração e promessa. Promessa quebrada custa confiança. Um empresário rival pode fechar antes.
4. **Mesa.** Propostas juntas por boxeador, da maior bolsa para a menor. Ligar atrás de luta gasta uma tarde.
5. **Gente.** Uma conversa por mês com cada um, treinador, renovação, assédio dos rivais e 54 histórias.
6. **Escritório.** Da mesa da cozinha à agência: vagas, equipe e aluguel.
7. **A sua noite.** Alugar um salão, pôr a casa para lutar e viver da bilheteria.
8. **No canto.** A luta de quem é da casa pode ser jogada, assistida ou simulada.

## De onde saíram os números

| No jogo | Na vida real |
| --- | --- |
| Bolsa de 1.500 dólares em 4 rounds, 3.600 em 6, 7.200 em 8, 19.000 em 10 (país grande; em país pequeno cai muito) | Medianas da Califórnia em 2021: 1.500, 4.000, 7.000 e 20.000. [UCLA, Down but Not Out](https://latino.ucla.edu/wp-content/uploads/2024/05/Down-but-Not-Out-Labor-Struggles-for-Professional-Boxers-in-Californias-Ring.pdf) |
| Emprego ao lado do boxe no começo, ajuda de custo mensal do empresário | [Ed Latimore, Why I quit boxing](https://edlatimore.com/why-i-quit-boxing) |
| Treinador 10%, cutman 2%, empresário 10% a 33% | Teto de um terço em comissões americanas e 25% no Reino Unido |
| Taxa de 3%, obrigatório a cada nove meses, leilão 65/35, 85/15 ou 50/50, título perdido na balança | [Regras de campeonato da IBF, 2025](https://www.ibf-usba-boxing.com/wp-content/uploads/IBFChampionshipContestRules06_25.pdf) |
| Promessa enfrenta gente de cartel negativo no começo e a noite pequena vive de ingresso vendido pelo próprio boxeador | [Boxing News, The unfair fight](https://boxingnewsonline.net/news/the-unfair-fight-why-are-so-many-taking-place-in-british-rings/) |
| Lutar em casa pesa mais quando a luta vai para os juízes | [Balmer, Nevill e Lane, 2005](https://wlv.openrepository.com/items/c027fc97-0232-45df-bb77-a9d56839c88c) |

Medido no mundo simulado durante o ajuste: título decidido antes do fim perto de 49% das vezes, reinado médio perto de um ano e meio e primeira derrota de uma promessa por volta da 12ª luta.

Uma proposta fora de casa sobe no máximo um degrau de rounds (de 4 para 6). Ninguém pula de 4 para 10.

## Código

- `scripts/systems/boxing_life/`: `pug` (uma pessoa), `quick` (luta resumida), `atlas` (cidades e promotoras), `world`, `purse`, `clinic`, `prep` (camp), `deal`, `career` (o que as duas têm em comum), `boxer`, `office`, `story`.
- `scripts/ui/boxing/life/`: `doors` (a porta), `start_screen` e `maker` (criação), `life_screen` (base), `boxer_screen`, `office_screen`, `week_sheet`, `kit`.
- `data/boxing/vida_boxeador.json` e `vida_empresario.json`: as histórias, com as três línguas em `data/i18n`. Os geradores ficam em `tools/boxe_vida/`.
- A luta usa o motor e a tela do boxe que já existiam (`boxing_match`, `boxing_bout`, `boxing_fight_screen`).

## Verificação

| Prova | O que confere |
| --- | --- |
| `boxe_carreiras_probe -- --seed=7 --so=tudo --anos=8` | As duas carreiras no automático, todas as origens, as histórias nas três línguas, o ranking e os cinturões, o contracheque que fecha e o arquivo salvo |
| `boxe_carreira_jogada_runner --parte=boxeador,amador,empresario` | Lutar um round, sair, voltar no mesmo ponto, simular o resto e receber a conta |
| `boxe_vida_runner --so=porta,criar,boxeador,empresario,luta` | Fotos de cada parada (`--paradas=`, `--lingua=`, `--semente=`) |

As duas primeiras estão na automação. Conferido em retrato, deitado (844x390) e PC (1280x720), nas duas edições. Nada foi testado em celular de verdade nem em um PC com placa de vídeo.
