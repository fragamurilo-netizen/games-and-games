# 9. Sociedade e cultura

O que faz o mundo parecer Brasil e não "cidade genérica com placa em português". Cada item
abaixo é sistema, com dados em JSON e efeito na vida dos moradores.

## 9.1 Fala, sotaque e gíria

- **Sete sotaques** (carioca, paulistano, nordestino, gaúcho, mineiro, nortista, caipira) e
  a mistura de quem migrou. Cada cidade tem o seu, e o bairro puxa para um lado.
- **Gírias por grupo e geração** (`data/slang.json`): o idoso diz "rapaz", o jovem do morro
  diz "papo reto", o executivo diz "alinhar", o surfista diz "brother". Gíria de facção
  revela afiliação para quem entende.
- **Falas geradas por modelo de frases**: sujeito, assunto, emoção e relação montam a frase
  a partir de peças (`lines.json` passa a ter moldes com lacunas: "{apelido}, tu viu o
  {time} ontem?"). Meta: 40 mil combinações por sotaque sem repetir em uma hora de jogo.
- **Vozes**: banco de sílabas e frases gravadas por dubladores (ou voluntários) por sotaque,
  com variação de timbre por personagem. Moradores conversam em "simlish brasileiro" em
  segundo plano e falam frases reais quando o jogador está perto.
- **Xingamento e conflito**: discussões escalam pelo vocabulário (de "ô meu" a ofensa
  pesada), e a escalada é lida pelo sistema de emoções.

## 9.2 Religião e fé

| Fé | Onde é forte | No jogo |
|---|---|---|
| Católica | Centro Velho, Serra Azul, campo | missa, procissão, festa do padroeiro, quermesse, batizado, casamento |
| Evangélica | periferias, Ribeira, Planalto | culto 3× por semana, louvor, dízimo, igreja de garagem e templo gigante, pastor com influência política |
| Matriz africana | Porto Aurora, Vila dos Pescadores | terreiro, gira, festa de Iemanjá na praia (oferendas no mar em 2 de fevereiro), preconceito que o jogo mostra como problema |
| Espírita | classe média | centro espírita, passe, caridade |
| Sem religião | jovens de bairro A/B | — |

- Fé muda comportamento: culpa, consolo no luto, rede de ajuda, recusa de bebida, pressão
  sobre a vida amorosa, voto.
- Líder religioso é NPC com poder: recruta, aconselha, esconde segredo, faz campanha.
- Conversão acontece (crise, perda, prisão) e ex-criminoso convertido é arco recorrente.

## 9.3 Futebol

- **Campeonato Estadual de Costa Verde** com 12 clubes inventados (ex.: Aurora F.C.,
  Paulânia Esporte Clube, Ferroviário Paulano, Serrano, Rio Negro dos Barqueiros, Planalto
  Capital), tabela, rodadas no fim de semana e quarta à noite, rebaixamento.
- Jogadores são moradores com atributos, salário, vida pessoal, festa e escândalo.
- **Torcida** é traço de identidade: camisa no corpo, bandeira na janela, briga no bar,
  provocação no trabalho na segunda, carreata de título, depressão de rebaixamento.
- **Torcidas organizadas** com sede, bateria, rivalidade e briga marcada (sistema de
  facções leve).
- **Várzea**: campo de terra em todo bairro pobre, pelada de domingo, campeonato de
  várzea com churrasco. O jogador pode jogar (minijogo de futebol com controle direto).
- **Pelada de praia**, futevôlei, altinha.

## 9.4 Música e festa

- Gêneros como sistema: funk, pagode, samba, sertanejo, forró, axé, MPB, rock, rap, trap,
  gospel, brega, tecnobrega, música eletrônica. Cada NPC tem gosto; música certa no lugar
  certo enche a festa.
- **Carreira musical** (cap. 6): compor (minijogo de montar batida e letra com moldes),
  gravar em estúdio caseiro ou profissional, postar, viralizar, show no baile, festival.
- **Carnaval**: blocos de rua por bairro, escola de samba com quadra, ensaio técnico,
  barracão (carros alegóricos sendo construídos durante meses), **desfile** no sambódromo
  de Nova Paulânia com notas de jurados e apuração na TV. O jogador pode desfilar,
  financiar a escola (bicheiro) ou ser passista.
- **Festa junina**: quadrilha, fogueira, quentão, correio elegante, casamento caipira.
- **Réveillon**: praia de branco, fogos, oferenda, pular sete ondas.

## 9.5 Comida

- Culinária regional: pão de queijo, coxinha, pastel de feira, açaí, tacacá, churrasco,
  moqueca, feijoada de sábado, acarajé, PF de restaurante por quilo, marmita, cachorro-quente
  de carrinho, milho na praia, fondue na serra.
- Cozinhar em casa com receitas (habilidade de culinária), comer na rua, delivery por moto.
- Comida afeta humor, saúde e relação ("o almoço da mãe" é evento social).

## 9.6 Mídia

- **TV Aurora** e **Rede Paulânia**: telejornal ao meio-dia e à noite com reportagens
  geradas da simulação (crimes, acidentes, eleições, futebol, celebridades), programa
  policial sensacionalista, novela das nove (com trama própria que os NPCs comentam),
  programa de auditório.
- **Rádios**: cap. 7.6.
- **Jornais e portais**: manchetes do dia em banca e no celular.
- **Celebridades**: moradores ficam famosos (atleta, MC, influenciador, político); paparazzi
  seguem; o jogador pode virar celebridade e ser perseguido também.

## 9.7 Política e Estado

- Prefeito em cada cidade, governador do estado (no Planalto), vereadores e deputados.
- **Eleições** de 2 em 2 anos de jogo alternando municipal e estadual: candidatos NPCs com
  partido, proposta, caixa dois, debate na TV, horário eleitoral, santinho, compra de voto,
  boca de urna, apuração.
- **Orçamento** público: o que o governo decide gastar muda a cidade (mais viaturas, mais
  ônibus, escola reformada, asfalto ou buraco).
- **Corrupção** visível e investigável: licitação, propina, laranja, delação.
- **Protestos e greves**: professores, motoristas de ônibus (cidade para), caminhoneiros
  (falta combustível), estudantes. Polícia reage conforme governo.

## 9.8 Desigualdade como sistema

- Renda, acesso e tratamento diferem por bairro e aparência: a polícia aborda mais na
  periferia, o segurança da loja segue quem parece pobre, o porteiro do condomínio
  barra. O jogo **mostra** isso para que o jogador sinta, sem fazer disso piada.
- Mobilidade social existe: estudar, empreender, ganhar no futebol ou na música, casar
  com rico, entrar no crime. Cada caminho tem custo.
