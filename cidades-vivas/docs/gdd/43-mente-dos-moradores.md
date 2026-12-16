# 43. A mente dos moradores

Pedido do dono: ampliar e caprichar muito na IA e na vida dos NPCs. Os cap. 2 e 33 já dizem
**o que** cada morador tem (ficha, necessidades, emoções, memória, relações) e **como** ele
escolhe uma ação. Este capítulo vai mais fundo:
- o que ele sabe e o que ele acha que sabe;
- como resolve problemas;
- como conversa, mente e guarda segredo;
- como aprende e muda ao longo dos anos;
- como age em grupo, com medo e no trânsito;
- como tudo isso aparece no corpo.

O cap. 44 continua daqui: emoção, moral, negócios, idades, bichos e linguagem.

## 43.1 Princípios

1. **Todo gesto tem motivo.** Nenhum morador faz algo que não saberia explicar se alguém
   perguntasse. A explicação existe nos dados e aparece na ferramenta "Por quê?" (cap. 43.16).
2. **Ninguém sabe tudo.** Cada morador age pelo que *acha* que é verdade, não pela verdade do
   jogo. É daí que nascem engano, suspeita injusta, fofoca e surpresa.
3. **Ninguém é igual.** Duas pessoas na mesma situação fazem coisas diferentes, e a mesma
   pessoa faz coisas diferentes em dias diferentes.
4. **Ninguém é aleatório.** O ruído é pequeno e só desempata. Quem conhece um morador consegue
   prever o que ele vai fazer, quase sempre.
5. **A vida continua sem o jogador.** O que acontece longe tem as mesmas causas e as mesmas
   consequências do que acontece perto (cap. 33.9).
6. **Criança é criança e está protegida.** Crianças e adolescentes têm IA própria (brincar,
   estudar, aprontar, chorar, obedecer ou não) e ficam fora de sexo e de romance adulto.
   Crianças não podem ser atacadas; adolescentes entram em briga, mas nunca morrem
   (cap. 4.5), e só namoram entre eles (cap. 42.0). Os adultos em volta protegem os
   menores no perigo.

## 43.2 O ciclo de cada morador

```
perceber → atualizar crenças → sentir → querer → planejar → agir → lembrar e aprender
```

| Etapa | O que faz | Técnica |
|---|---|---|
| **Perceber** | visão, audição, cheiro social, mensagens, notícias (cap. 2.5) | sensores com custo por camada |
| **Crer** | transforma o que percebeu em crenças com grau de certeza | modelo de mundo por pessoa (43.3) |
| **Sentir** | avalia o que mudou contra seus valores e metas, e gera emoção | avaliação emocional com 12 emoções (cap. 2.3) |
| **Querer** | atualiza metas e projeto de vida | camadas do cap. 33.1 |
| **Planejar** | monta e conserta planos para chegar às metas | planejador hierárquico de tarefas (43.4) |
| **Agir** | escolhe a ação do momento e executa com o corpo | utilidade (cap. 33.2) + objetos inteligentes (cap. 20) |
| **Lembrar** | registra o que viveu e o que aprendeu | memória (cap. 33.5) + aprendizado (43.8) |

Os planos longos são montados pelo planejador e a escolha do instante usa a pontuação de
utilidade. Assim o morador segue um plano coerente e ainda reage ao que aparece no caminho.

## 43.3 O que cada um sabe: crenças e modelo de mundo

Cada morador tem um **modelo de mundo** próprio, guardado como uma lista de crenças. Cada
crença tem conteúdo, grau de certeza, fonte e data.

**Lugares.** Ele conhece o bairro dele, o caminho do trabalho, os lugares que frequenta e os
que ouviu falar. Não conhece a cidade inteira:
- Quem mudou de bairro se perde e pergunta o caminho.
- Quem é de fora não sabe que aquela rua é perigosa à noite.
- Quem não sabe que a padaria fechou vai até lá, encontra a porta baixada e reclama.

**Pessoas.** Ele sabe o que viu e o que ouviu, e isso pode estar errado:
- A vizinha "sabe" que o rapaz do 302 é traficante porque ouviu da filha; não é.
- O dono do bar sabe quem paga fiado e quem some.

**Coisas.** Sabe onde guardou a chave (ou esquece), quanto tem na conta (mais ou menos) e o
que tem na geladeira.

**Os outros.** O morador também tem um palpite sobre o que os outros sabem, a chamada
teoria da mente:
- "Minha mulher não sabe do empréstimo."
- "O gerente desconfia de mim."
- "Ele sabe que eu vi."

Sem isso não existe mentira, segredo, surpresa, chantagem nem fofoca bem feita.

**Crenças grandes**, que mudam devagar:
- Fé, opinião política, ideia sobre a polícia, sobre os ricos, sobre a favela e sobre
  cada time.
- Saem da criação, do bairro, da igreja, da TV e do que a pessoa viveu.
- Mudam com experiência forte: quem foi salvo pela polícia passa a confiar nela, e quem
  apanhou da polícia nunca mais confia.

**Regra de jogo**: ninguém lê a ficha do jogador por telepatia. A polícia só sabe o nome do
jogador se alguém contou, se viu um documento ou se a câmera pegou (cap. 4.8). O mesmo vale
para traição (cap. 42), dívida e passado.

## 43.4 Planejar e resolver problemas

O planejador quebra uma meta em tarefas usando **métodos** guardados em JSON. Exemplo:
"chegar ao trabalho às 8h" vira acordar, banho, café, pegar a marmita, ir ao ponto, pegar
o ônibus, descer, andar até a porta.

Quando algo dá errado, o morador **conserta o plano** em vez de travar:

| Obstáculo | Saídas possíveis (escolhidas por perfil, dinheiro e humor) |
|---|---|
| Ônibus não vem | esperar mais, pedir carro no app, pedir carona, ir a pé, ligar para o chefe e avisar |
| Porta trancada, esqueceu a chave | ligar para quem tem cópia, esperar no vizinho, chamar chaveiro, pular a janela |
| Sem dinheiro para o almoço | marmita, fiado, pedir emprestado, pular a refeição, pegar sem pagar |
| Chuva forte | esperar debaixo da marquise, comprar guarda-chuva do ambulante, correr, desistir do programa |
| Carro quebrou | ligar para o mecânico, empurrar com ajuda, chamar guincho, largar e voltar de ônibus |
| Filho doente no dia de trabalho | levar à avó, faltar, levar junto, deixar com a vizinha |
| Rua bloqueada pela polícia | dar a volta, perguntar o que houve, ficar olhando, filmar |
| Fila enorme | esperar, ir em outro lugar, furar a fila, voltar mais tarde |

Meta: **~600 métodos** e **~150 obstáculos** catalogados em `data/methods.json`. Cada solução
tem animação e fala próprias. O jogador vê pessoas resolvendo a vida, não andando em loop.

## 43.5 Conversa de verdade

Moradores conversam entre si o tempo todo, e a conversa **muda as coisas**.

**De onde vem o assunto**: interesses (futebol, novela, igreja, carro, música), memórias
recentes (a briga de ontem, o assalto na esquina), notícias, a relação entre os dois (cobrar
a dívida, pedir desculpas, flertar) e o lugar (preço no mercado, calor no ponto de ônibus).

**Estrutura de uma conversa**: abrir (cumprimento conforme a intimidade), trocar dois a seis
assuntos, fechar ("bora, que eu tô atrasado"). Em cada assunto:
- pode passar uma memória adiante (fofoca, cap. 33.6);
- pode concordar ou discordar, o que muda o afeto e o respeito;
- pode pedir ou oferecer algo, como dinheiro, favor, emprego ou indicação;
- pode marcar alguma coisa ("sábado tem churrasco lá em casa").

Uma conversa no bar entre Josué e Teco, em Bela Vista:

> Josué: — Viu o que aconteceu com o Sandro da oficina?
> Teco: — Fiquei sabendo que roubaram a moto dele.
> Josué: — Roubaram nada, ele vendeu pra pagar o agiota. A mulher dele que contou pra minha.
> Teco: — Rapaz... Por isso que ele tá sumido do futebol.

Teco tinha uma crença errada, que veio da fofoca da padaria. Josué tem uma fonte melhor,
a mulher de Sandro contou à mulher dele. Depois dessa conversa:
- a crença de Teco muda;
- o respeito dos dois por Sandro cai um pouco;
- o segredo de Sandro (cap. 43.6) agora tem quatro pessoas sabendo.

**Falas**:
- **Perto da câmera**, a conversa é falada. As frases são montadas de modelos com variantes
  por sotaque, idade, classe, escolaridade e emoção (cap. 9 e 38). Meta: ~40 mil
  falas gravadas e combinadas.
- **Um pouco mais longe**, vira murmúrio com tom de voz e gestos.
- **Na camada Cidade**, a conversa acontece só nos dados: as memórias passam de um para o
  outro e as relações mudam, sem som.

O jogador pode **ouvir** conversas ao chegar perto: é assim que descobre segredo, pista,
oportunidade e fofoca sobre si mesmo.

## 43.6 Segredos, mentiras e reputação

**Segredos.** Cada adulto guarda de zero a cinco segredos. Exemplos:
- traição (cap. 42) ou um filho fora do casamento;
- dívida com agiota ou aposta perdida;
- crime antigo;
- doença escondida, vício;
- orientação sexual escondida da família;
- desvio no caixa da empresa;
- passado na facção.

Cada segredo guarda quem sabe, o que acontece se vazar e quanto a pessoa paga para
escondê-lo.

**Mentir.** O morador mente quando o custo da verdade é alto e a chance de ser pego é baixa,
pesado pelos traços (mentiroso, honesto, religioso). A mentira vira uma crença plantada na
cabeça do outro, e pode cair:
- a desculpa não bate com o que outra pessoa viu;
- o extrato do banco desmente;
- o cúmplice abre a boca.

**Perceber mentira.** Quem tem empatia alta, intimidade com o mentiroso ou treino
(investigador, detetive, mãe) nota sinais: olhar que foge, resposta rápida demais, detalhe
que muda. O jogador também vê esses sinais no corpo do NPC (cap. 43.13).

**Reputação** é o que os outros acreditam sobre alguém. Fica separada por grupo (vizinhos,
trabalho, igreja, polícia, facção) e muda conforme o que se espalha, não conforme a verdade.

## 43.7 Jeito de ser: hábitos, manias e gostos

O que faz alguém ser *alguém* e não "um NPC".

- **Manias** (~300 no catálogo, de 1 a 3 por pessoa): assobia andando, estala os dedos,
  confere o bolso antes de sair, ajeita o cabelo no reflexo da vitrine, fala com o
  cachorro de rua, bate na madeira, benze-se ao passar pela igreja, conta moedas, cantarola
  a mesma música, roe unha quando está nervoso.
- **Gostos**: comida preferida e a que odeia, time, música, programa de TV, bebida, cigarro
  ou não, lugar preferido do bairro, roupa de sair, cor do carro.
- **Costumes**: o mesmo banco da praça, o mesmo pedido na padaria ("o de sempre"), o
  mesmo lado da cama, o caminho preferido mesmo que seja mais longo.
- **Jeito de falar**: bordões próprios, palavrão ou não, gíria do bairro, fala rápida ou
  devagar, interrompe ou espera.
- **Variação**: o morador segue os costumes com uma folga. Às vezes muda de padaria porque
  o pão piorou ou experimenta o bar novo. A semana dele nunca se repete igual (meta do
  `sim_test --dias=7`, README).

## 43.8 Aprender e mudar

**Habilidades** (0 a 100, cerca de 40 no catálogo): cozinhar, dirigir, pilotar moto, nadar,
lutar, atirar, consertar, costurar, ler e escrever, matemática, falar em público, seduzir,
negociar, mentir, dançar, tocar instrumento, jogar bola, surfar, cuidar de criança, primeiros
socorros. Sobem com prática e aula e caem devagar sem uso. Mudam o resultado das ações: quem
cozinha mal queima o arroz.

**Aprendizado por experiência**:
- Foi assaltado naquela rua e passa a evitá-la à noite.
- Foi mal atendido naquela loja e não volta, além de falar mal dela.
- Levou mordida de cachorro e tem medo de cachorro por anos.
- O atalho deu certo e vira o caminho de sempre.
- Ganhou dinheiro na aposta e aposta mais. Perdeu muito e, conforme o perfil, para ou dobra.
- Apanhou do pai e repete ou jura nunca repetir com o filho, conforme o perfil.

**Personalidade que muda devagar**: os cinco eixos (cap. 2.2) mexem pouco por ano, mais
na juventude e depois de eventos fortes. Exemplos:
- o luto deixa alguém mais fechado;
- a conversão religiosa muda os valores;
- a prisão endurece;
- ter um filho deixa mais disciplinado.

## 43.9 A vida em anos

O jogo é longo e o tempo passa (cap. 2.8). Cada morador tem uma **linha da vida** que anda
sozinha, com eventos que dependem da ficha e do mundo, nunca de sorteio puro.

| Área | Eventos possíveis |
|---|---|
| **Estudo** | terminar a escola, supletivo, faculdade à noite, curso técnico, largar no meio, concurso público |
| **Trabalho** | primeiro emprego, promoção, demissão, trocar de área, abrir negócio, falir, virar autônomo, aposentar |
| **Casa** | sair da casa dos pais, alugar, financiar, ser despejado, construir a laje, mudar de bairro ou de cidade |
| **Dinheiro** | juntar, endividar, herdar, ganhar na loteria, perder tudo, ser vítima de golpe |
| **Amor e família** | cap. 42 e 2.8: namoros, casamentos, filhos, separações, netos |
| **Amizades** | amizade que nasce no trabalho, esfria com a distância, renasce no velório |
| **Corpo e saúde** | engordar, emagrecer, doença crônica, acidente, cirurgia, envelhecer (cap. 27 e 35) |
| **Fé** | conversão, afastamento, virar obreiro, sair da igreja depois de escândalo |
| **Política** | mudar de voto, entrar no sindicato, virar cabo eleitoral, candidatar-se a vereador |
| **Lazer** | começar a pescar, largar o futebol, entrar no grupo de corrida, aprender violão |
| **Crime** | primeiro delito, prisão, sair da cadeia, largar o crime, subir na facção (cap. 4.10) |

**Mobilidade social de verdade**: o filho do porteiro que vira engenheiro e compra
apartamento na Orla; o comerciante que quebra e volta para o morro. As taxas são calibradas
com dados reais (cap. 41.8), e o jogador pode mudar a vida de alguém (dar emprego, pagar a
faculdade, emprestar dinheiro, arruinar).

**Um morador em dez anos de jogo**:
- Aos 17, Kauã Ribeiro, do Conjunto Mar Azul, mora com a mãe diarista e o irmão. Joga bola
  na várzea e trabalha de entregador nas férias.
- Aos 19, passa no curso técnico de mecânica naval e consegue estágio no estaleiro do
  Distrito Naval.
- Aos 22, é efetivado. Namora Bianca, da igreja da mãe.
- Aos 24, o irmão é preso. Kauã gasta as economias com advogado.
- Aos 25, casa. Financia um apartamento de dois quartos em Bela Vista.
- Aos 26, nasce a filha.
- Aos 27, o estaleiro demite metade da equipe numa crise, e ele entra na lista. Vira motorista de aplicativo à
  noite e conserta barco na colônia de pesca durante o dia.
- Ao fim dos dez anos, tem uma pequena oficina náutica na Vila dos Pescadores, com o irmão,
  que saiu da cadeia, como ajudante.
- Nenhuma dessas etapas foi escrita à mão. Todas vieram de causas na simulação.

## 43.10 Em grupo

**Famílias decidem juntas**:
- o orçamento do mês, a mudança, as férias, o que fazer com a avó doente;
- quem manda e quem cede depende das relações e dos traços;
- a briga do almoço de domingo é a mesma decisão vista de perto.

**Amigos combinam pelo grupo de mensagens**: alguém propõe, os outros respondem conforme a
agenda e a vontade, e o churrasco de sábado acontece com quem confirmou, mais os dois que
apareceram sem avisar. O jogador, se está no grupo, recebe as mensagens (cap. 31).

**Grupos com hierarquia**:
- **Trabalho**: chefe, colegas, panelinha.
- **Igreja**: pastor, obreiros, fiéis.
- **Torcida organizada**: diretoria e linha de frente.
- **Facção**: dono do morro, gerente, soldados, vapores, olheiros.
- **Associação de moradores** e **condomínio**: síndico, conselho, o morador que reclama de
  tudo.

Ordens descem, informações sobem, e quem descumpre sofre a consequência do grupo.

**Na rua**:
- Grupos andam juntos no passo do mais lento, conversam em roda e param para quem ficou
  para trás.
- Casais andam de mão dada ou não, conforme a relação e o bairro.
- Mãe segura a mão da criança ao atravessar.

**Multidão** (estádio, show, praia, procissão, protesto, pânico): cada pessoa continua sendo
ela, mas o movimento usa um modelo de fluxo para centenas de pessoas. Existem líderes e
seguidores, a fila se forma e se desfaz, e o empurra-empurra aparece quando o portão
estreita. No pânico, a direção da fuga se espalha de pessoa a pessoa (cap. 19).

## 43.11 Sob pressão

**Medo e coragem**. Diante do perigo (tiro, fogo, briga, assalto, enchente), cada morador
escolhe pela coragem, pela experiência e por quem está com ele:

| Reação | Quem tende a ter |
|---|---|
| Fugir correndo | a maioria, especialmente quem tem filhos longe do perigo |
| Esconder-se e ficar quieto | medrosos, quem está preso num lugar fechado |
| Proteger alguém | pais com filhos, namorados, quem é forte e gentil |
| Paralisar | nervosismo alto, primeira vez diante de violência |
| Enfrentar | coragem alta, violentos, policiais de folga, quem defende a família |
| Filmar | fofoqueiros, jovens, quem está a uma distância "segura" |
| Ajudar o ferido | profissionais de saúde, religiosos, solidários |
| Aproveitar | oportunistas: saque, furto no meio da confusão |

- **Durante**: respiração curta, mãos tremendo, visão em túnel (não ouve quem chama), erros
  de coordenação (deixa a chave cair, tropeça).
- **Depois**: choque, choro, raiva, necessidade de contar a história. Nos dias seguintes vêm
  insônia, medo de voltar ao lugar e mudança de caminho. Quem viveu algo grave pode ter
  trauma tratável (cap. 35).

**Gente armada** (policiais, seguranças, bandidos, caçadores) tem IA de combate própria:
procura cobertura, avisa os companheiros, cerca, recua quando perde, pede reforço, se rende
quando sem saída, faz refém quando desesperada, foge ferida. Cada um age conforme
treino e coragem: o policial novo atira cedo demais, o veterano espera, o assaltante
inexperiente entra em pânico (cap. 16).

## 43.12 No trânsito

Todo motorista é um morador com perfil (cap. 10):
- **Cauteloso**: anda abaixo do limite e para no amarelo.
- **Apressado**: costura, buzina, avança o sinal.
- **Distraído**: olha o celular e freia tarde.
- **Novato**: deixa o carro morrer na subida.
- **Bêbado**: anda em zigue-zague e erra a faixa.
- **Profissional**: ônibus, táxi e caminhão, cada um com seus vícios.

O humor do dia entra na conta, e o atrasado para o trabalho dirige pior. Erros humanos causam
os acidentes, nunca um sorteio. Há briga de trânsito e há gentileza: deixar entrar, dar
passagem para a ambulância, ajudar a empurrar o carro.

## 43.13 A mente aparece no corpo

O jogo não mostra balão de pensamento nem barra sobre a cabeça. O que o morador sente e
pensa aparece no corpo, como na vida.

- **Olhar**: para onde a pessoa olha mostra o que ela notou. O segurança acompanha o jogador
  com os olhos, a mulher olha duas vezes para o carro, o devedor desvia o olhar.
- **Rosto**: 30 controles faciais (cap. 2.3) com microexpressões que duram meio segundo:
  nojo contido, sorriso falso, susto.
- **Postura e passo**: cansado arrasta o pé, feliz anda leve, com medo encolhe os ombros,
  com raiva bate o pé.
- **Distância**: íntimos chegam perto, desconhecidos mantêm distância, quem está com raiva
  invade o espaço do outro.
- **Mãos**: brasileiro fala com as mãos, mais ou menos conforme a pessoa. Mãos no bolso ou
  braços cruzados quando desconfia.
- **Voz**: volume, velocidade e tom mudam com a emoção.
- **Gestos de hábito** (43.7) que mudam com o estado: quem rói unha rói mais quando está
  nervoso.

O jogador experiente aprende a **ler as pessoas**, sem ajuda da interface. A habilidade de
observação do protagonista só deixa os sinais um pouco mais visíveis com o tempo (cap. 13).

## 43.14 Quando o jogador não está olhando

- **Tudo continua.** As camadas Cidade e Mundo (cap. 7.3) resolvem o dia de todo mundo por
  plano e por evento.
- **O mundo muda enquanto ele está fora.** O jogador volta ao bairro depois de um mês e
  encontra:
  - a padaria com outro dono;
  - o casal do 201 separado;
  - o filho da vizinha nascido;
  - o bar com movimento maior porque o concorrente fechou.
- **Ninguém congela esperando o jogador.** O amigo que ele prometeu visitar fica chateado se
  ele não vai, e o encontro marcado acontece sem ele.
- **As consequências chegam por canais reais**: mensagem no celular, fofoca, jornal ou a
  porta que alguém bate.

## 43.15 Desempenho

A mente roda em **C++ (GDExtension)**, com dados organizados em tabelas compactas e processamento
em várias threads. O orçamento é por camada:

| Camada | Pessoas | Mente | Conversa | Custo por quadro |
|---|---|---|---|---|
| Perto | até ~250 | ciclo completo, planejador, olhar, rosto | falada | até 3 ms |
| Bairro | ~6.000 | utilidade simples 4×/s, planos, percepção grosseira | murmúrio e troca de memória | até 2 ms |
| Cidade | até ~144 mil | só planos, recalculados por evento | troca de memória por sorteio calibrado | até 1 ms, espalhado |
| Mundo | o resto | resumo diário por pessoa | estatística | menos de 0,5 ms |

- **Divisão no tempo**: ninguém é recalculado todo de uma vez. O trabalho é espalhado
  pelos quadros.
- **Planos em cache**: dias comuns reaproveitam o plano da semana anterior, com
  ajustes pequenos.
- **Memória limitada**: crenças fracas viram resumo, como as memórias (cap. 33.5).
- **Meta**: 60 quadros por segundo com a cidade grande inteira simulada numa máquina
  média (cap. 8.3).

## 43.16 Ferramentas: "por que ele fez isso?"

- **Inspetor "Por quê?"**: ferramenta de desenvolvimento. Ao clicar num morador, mostra a cadeia de causas da
  ação atual. Exemplo: "Corre para a escola: ouviu tiros há 4 s (medo 82); a filha estuda a
  300 m; plano trocado de 'ir ao mercado' para 'buscar a filha'."
- **Linha do tempo do morador**: o dia inteiro de qualquer pessoa, com o que fez, com quem
  falou, o que aprendeu e em que acreditou, e uma reprodução em velocidade alta.
- **Mapa de crenças**: quem acredita no quê sobre um fato, para ver um boato se espalhando
  pelo bairro.
- **Diário no Modo Observador**: no jogo, o jogador pode anotar e acompanhar moradores que
  conhece pelo app Notas (cap. 31). Ele vê só o que o protagonista viu e ouviu, nunca a
  ficha completa.

## 43.17 Testes e métricas de qualidade

| Teste | O que confere | Falha se |
|---|---|---|
| `sim_test --dias=30` | variedade de rotina | alguém repete o mesmo dia 3 vezes seguidas |
| Travado | pessoas presas | alguém fica parado sem motivo por mais de 60 s |
| Causa | toda ação tem razão registrada | alguma ação sai sem cadeia de causas |
| Crença | ninguém age por informação que não tem | alguém reage a um fato que nunca percebeu nem ouviu |
| Conversa | repetição de falas | a mesma frase aparece mais de 2 vezes por hora no mesmo lugar |
| Vida em anos | linha da vida em 10 anos de jogo | taxas de emprego, mudança, casamento e crime fora da faixa calibrada |
| Proteção | criança fora de ataque; adolescente sem morte; menores fora de sexo e romance adulto | qualquer ocorrência (falha o CI) |
| Consistência | mesma semente, mesmos fatos | dois resultados diferentes com a mesma semente |

**Teste do sofá**: a cada marco, alguém que não fez o sistema assiste 20 minutos de uma rua
e anota todo momento em que um morador "pareceu robô". Cada anotação vira tarefa. A meta é
chegar a zero anotações por rua.

## 43.18 Dados novos

| Arquivo | Conteúdo | Meta |
|---|---|---|
| `data/methods.json` | métodos do planejador e soluções para obstáculos | ~600 métodos, ~150 obstáculos |
| `data/beliefs.json` | tipos de crença, fontes, grau de certeza, decaimento | ~120 tipos |
| `data/secrets.json` | tipos de segredo, custo de vazar, quem costuma saber | ~70 tipos |
| `data/quirks.json` | manias e gestos de hábito | ~300 |
| `data/skills.json` | habilidades, como sobem e caem, efeitos | ~40 |
| `data/life_events.json` | eventos da linha da vida e suas causas | ~400 |
| `data/topics.json` | assuntos de conversa e o que cada um muda | ~250 |
| `data/dialogue/` | falas combinadas por sotaque, idade, classe e emoção | ~40 mil |
