# 42. Amor, relacionamentos e traição

Pedido do dono: os moradores têm vida amorosa de verdade. Eles se conhecem, namoram, casam,
enjoam, brigam, fazem as pazes, **traem**, são pegos ou não, se separam e recomeçam. Nada disso
é roteiro: é sistema rodando em ~315 mil pessoas, e cada caso tem gente real dos dois lados
(cap. 21.11).

Este capítulo aprofunda o que os cap. 2.7, 5 e 33.4 já definem. Onde algum deles for mais
raso, vale este.

**Regras que não mudam**
- **Romance adulto, atração, sedução e sexo só entre adultos (18+).** Crianças e
  adolescentes ficam fora deste sistema inteiro: nunca são alvo, participante nem tema de
  desejo. O `ActionGate` (cap. 7.5) barra e o teste do CI confere que nenhum par do sistema
  adulto tem alguém com menos de 18 anos.
- A única exceção é o **namoro adolescente** (42.0), um sistema à parte e inocente.

## 42.0 Namoro adolescente (só entre eles)

Decisão do dono (dez/2026): adolescentes podem ter romance **entre eles**, no tom de uma
novela teen ou de um simulador de vida, nunca adulto.

- **Quem**: só dois moradores de 13 a 17 anos, com no máximo 2 anos de diferença. Nenhum
  adulto participa, e **o jogador nunca é parte** (nem paquera, nem é alvo).
- **O que existe**: paquera na escola, bilhete e mensagem no celular, "ficar a fim", pedir
  em namoro, andar de mão dada, abraço, dividir um sorvete, ir juntos à praia ou ao
  cinema com a turma, selinho no máximo, ciúme, briguinha, terminar e chorar com os amigos.
- **O que não existe**: nada de nudez, cama, cena íntima, motel, festa adulta, bebida,
  "noite fora" ou qualquer coisa do cap. 5. Não usa animação, fala nem lugar do sistema
  adulto; tem catálogo próprio (`romance_jovem` em `data/actions.json`).
- **Família**: pais podem gostar, implicar ou proibir; irmão mais velho zoa; vira fofoca
  na escola e no bairro.
- **Aos 18**: se os dois continuam juntos, o namoro passa para o sistema adulto deste
  capítulo só a partir do aniversário de 18 dos dois.
- **Testes**: nenhum par `romance_jovem` com adulto, com o jogador ou com diferença maior que
  2 anos; nenhuma ação adulta em adolescente (falha o CI na hora).
- Consentimento simulado em todo passo (cap. 5). Sem violência sexual, nunca.
- Traição, ciúme e separação são tratados com o peso que têm na vida real, sem piada. Ninguém
  é "o corno" ou "a destruidora de lares" para o jogo: as pessoas é que falam isso umas das
  outras, na fofoca, e quem ouve sente.

## 42.1 O perfil afetivo de cada morador

Além dos traços do cap. 2.2, todo adulto tem um perfil afetivo na ficha. Ele sai da criação,
da família e da história de vida, e muda devagar com o que acontece.

| Campo | Valores | O que muda |
|---|---|---|
| **Orientação** | hétero, gay, lésbica, bi | quem pode atrair essa pessoa |
| **Apego** | seguro, ansioso, evitativo, desorganizado | como reage a distância, briga e ciúme |
| **Modelo de relação** | monogâmico tradicional, monogâmico flexível, aberto por acordo, poliamor | o que conta como traição para ela |
| **Valor da fidelidade** | 0 a 100 | o peso moral de trair e de perdoar |
| **Ciúme** | 0 a 100 | quanto sinal precisa para desconfiar |
| **Libido** | 0 a 100, muda com idade, saúde, remédio e estresse | desejo, frequência, tentação |
| **Romantismo** | 0 a 100 | gestos, datas lembradas, presente, declaração |
| **Discrição** | 0 a 100 | quanto esconde bem um segredo |
| **Pressões** | família, religião, dinheiro, filhos, fama | o que segura alguém numa relação ruim |
| **Histórico** | ex, traições feitas e sofridas, divórcios | desconfiança aprendida, medo de repetir |

Exemplo: uma mulher de 38 anos com apego ansioso, ciúme 80 e um ex que a traiu desconfia de
mensagem tarde da noite. Um homem evitativo, com discrição alta e casamento morno, é o perfil
clássico do caso longo.

## 42.2 Como um casal nasce

**Onde as pessoas se conhecem.** Proporções calibradas por idade e classe:

- No trabalho, na faculdade e no curso.
- Por amigos em comum, em churrasco, aniversário ou casamento dos outros.
- Na balada, no bar, no pagode ou no baile.
- No aplicativo **Match** (cap. 31), entre adultos solteiros, ou nem tão solteiros.
- Na igreja, no grupo de jovens adultos ou no coral.
- Na academia, no clube ou na praia.
- Como vizinhos de prédio ou de rua.
- Reencontrando um ex ou um amor antigo da escola, já adultos.

**Etapas**, cada uma com um evento que o jogador pode ver:

| Etapa | Duração típica | O que se vê |
|---|---|---|
| Interesse | dias | olhares, puxar assunto, rir alto da piada |
| Troca de contato | 1 encontro | celular na mão, nome salvo com apelido |
| Conversa | dias a semanas | mensagens à noite, áudio longo, "bom dia" |
| Primeiros encontros | semanas | barzinho, cinema, praia, pastel na feira, show |
| Ficar | semanas | beijo na saída do bar, dormir junto às vezes |
| Namoro | meses | pedido (formal ou não), foto no Rolê, "minha namorada" |
| Conhecer a família | meses | almoço de domingo, a sogra avalia, o cunhado testa |
| Morar junto | 1–3 anos | mudança com caminhão e amigos, conta dividida |
| Casar ou união estável | anos | noivado, cartório, igreja ou terreiro, festa (cap. 36) |
| Filhos | anos | gravidez, enxoval, chá de bebê, noites sem dormir |

Nem todo casal passa por tudo, e muitos param no meio. Tem o namoro que acaba em três
semanas, o casal que mora junto há 15 anos sem casar e o noivado que nunca vira casamento.

## 42.3 A vida a dois no dia a dia

Cada casal tem uma **saúde da relação** com seis medidas, que sobem e descem com a rotina:

| Medida | Sobe com | Cai com |
|---|---|---|
| **Satisfação** | tempo junto, carinho, sexo bom, projetos comuns | rotina, crítica, distância |
| **Compromisso** | filhos, casa, anos, família apoiando | brigas sem solução, tentação |
| **Confiança** | coerência, transparência, promessa cumprida | mentira descoberta, sinais de traição |
| **Desejo** | novidade, cuidado com o corpo, viagem, ciúme leve | cansaço, filho pequeno, mágoa |
| **Conflito** | dinheiro curto, sogra, louça, ciúme, vício | conversa franca, terapia de casal |
| **Tédio** | mesma rotina por meses | programa novo, festa, viagem |

Coisas que o casal faz e que dão para ver:
- Dividir tarefas (ou não): quem lava a louça, quem leva o filho na escola, quem paga o quê.
- Cuidar um do outro: café na cama, buscar no trabalho, mensagem no almoço, cafuné no sofá,
  rir junto da novela.
- Brigar pelos motivos de sempre: dinheiro, família, celular na mesa, ciúme, bebida,
  bagunça, futebol. Briga tem volume e vizinho que ouve, e alguém pode sair batendo a porta
  e dormir no sofá ou na casa da mãe.
- Fazer as pazes: pedido de desculpa, flor, sexo de reconciliação (com o tratamento do cap.
  5), "vamos esquecer isso".
- Datas: aniversário de namoro, **Dia dos Namorados (12 de junho)** com restaurante lotado e
  motel com fila, aniversário de casamento. Esquecer a data custa caro.
- Crises que a vida traz: desemprego, filho doente, dívida, mudança de cidade, vício,
  depressão (cap. 35), morte de um pai. Casal com saúde boa atravessa. Casal com saúde ruim
  quebra.

## 42.4 Traição: por que alguém trai

A decisão de trair passa pelo mesmo motor do cap. 33.2. Nada é sorteado: cada fator vem
da ficha e do momento.

**Vontade de trair** = insatisfação na relação + tentação (atração por alguém disponível) +
oportunidade (tempo e lugar sem o parceiro) + estado do momento (bebida, festa, briga recente,
vaidade ferida) − valor da fidelidade − medo de ser pego − o que se tem a perder (filhos,
casa, fama, religião).

O tipo de traição sai do perfil e da situação:

| Tipo | Como é | Quem costuma |
|---|---|---|
| **Uma noite** | festa, viagem de trabalho, bebida, arrependimento no dia seguinte | impulsivos, jovens, quem brigou com o parceiro |
| **Caso longo** | encontros regulares por meses ou anos, logística montada | evitativos, casamento morno com muito a perder |
| **Traição emocional** | confidência, mensagens íntimas, sem sexo (por enquanto) | carentes, quem se sente invisível em casa |
| **Com colega de trabalho** | almoço que se estende, hora extra que não existe, viagem a dois | gente com rotina longa no trabalho |
| **Com o ex** | reencontro no velório, no casamento de amigo ou no Rolê | quem terminou mal resolvido |
| **Amante sustentado** | apartamento, mesada, presentes, carro | ricos e poderosos (cap. 11) |
| **Vida dupla** | duas casas e duas famílias, às vezes em cidades diferentes | caminhoneiro, representante, piloto, político |
| **Vingança** | trair de volta depois de descobrir | quem foi traído e tem orgulho ferido |

**Quem é o amante.** Também é morador com vida própria, e a história dele importa tanto
quanto a do traidor. Pode estar apaixonado e esperando uma separação que nunca vem, ou só se
divertindo. Pode ser casado também, querer dinheiro, ou não saber que o outro é casado.

**O mapa contínuo ajuda a vida dupla**: o caminhoneiro tem mulher e filhos em Planalto
Central e outra família em Ribeira do Norte. A estrada (cap. 10) é onde ele vive a mentira,
e o celular com dois chips é o que pode derrubá-la.

## 42.5 A logística da mentira

Trair dá trabalho, e o jogo simula esse trabalho. É ele que gera os sinais.

- **Tempo**: o traidor cria buracos na agenda com desculpas: hora extra, futebol com os
  amigos, curso à noite, plantão, viagem de trabalho, "fui ver minha mãe". O planejador do
  dia (cap. 33.3) guarda a desculpa e a verdade separadas.
- **Lugar**: motel (cap. 21), hotel no centro, carro em rua escura, apartamento do amante,
  a própria casa quando o parceiro viaja, casa de praia emprestada. Cada lugar deixa rastro
  diferente.
- **Dinheiro**: gasto que não aparece no extrato conjunto. Saque em dinheiro, cartão
  separado, presente comprado longe de casa. O extrato do **Banco Sol** é real, e uma fatura
  com motel ou joalheria pode cair na mão errada.
- **Celular**: senha nova, celular sempre virado para baixo, conversa apagada, contato
  salvo com nome falso ("Carlos Elétrica"), segundo chip, modo silencioso.
- **Corpo e hábitos**: começa a malhar, compra roupa nova, muda o perfume, toma banho ao
  chegar em casa, chega com cheiro diferente, perde ou ganha desejo em casa.
- **Cúmplices**: o amigo que confirma o álibi, a irmã que sabe e não conta, o porteiro que
  vê tudo e fica calado (ou não).

## 42.6 Desconfiar e descobrir

Cada parceiro tem uma **suspeita** de 0 a 100. Ela sobe com sinais, mais rápido em quem tem
ciúme alto ou já foi traído, e cai com tempo e explicações que convencem.

**Sinais e quanto pesam** (tabela em `data/infidelity_signals.json`):

| Sinal | Peso | Como chega |
|---|---|---|
| Horário que não bate com a desculpa | médio | o parceiro ligou para o trabalho, o jogo de futebol foi cancelado |
| Cheiro de perfume estranho, fio de cabelo, marca na pele | médio | ao chegar em casa |
| Celular escondido, senha trocada | baixo, acumula | convivência |
| Mensagem que aparece na tela | alto | notificação no momento errado |
| Fatura do cartão ou extrato | alto | conta que chega pelo correio ou pelo app |
| Fofoca | conforme a fonte | vizinha, colega, amigo do amigo (cap. 33.6) |
| Foto ou vídeo no Rolê | alto | alguém postou a festa e o casal aparece no fundo |
| Flagrante | total | viu com os próprios olhos |

**O que a pessoa faz com a suspeita** depende do perfil:
- Pergunta direto, e a resposta convence ou não.
- Fica quieta e passa a observar: chega mais cedo, liga a mais.
- Mexe no celular enquanto o outro dorme.
- Segue o carro, ou pede ao irmão que siga.
- **Contrata detetive particular**: profissão real (cap. 25), com campana, foto de longe
  e relatório. O jogador pode ser o detetive.
- Arma uma armadilha: diz que vai viajar e volta antes.
- Prefere não saber e afunda na tristeza, na bebida ou no trabalho.

## 42.7 Depois da descoberta

A reação sai do perfil, do tipo de traição e de quanto ainda existe de amor e de dependência.

**Na hora**: choro, grito, silêncio gelado, quebrar coisas, malas na calçada, trocar a
fechadura, ligar para a mãe, ir atrás do amante, postar tudo no Rolê. A vizinhança ouve,
e a fofoca tem material para semanas.

**Caminhos depois**:

| Caminho | O que acontece |
|---|---|
| **Perdão** | período de prova, confiança baixa por meses, celular vigiado, recaída possível; terapia de casal (profissional real, cap. 35) ajuda |
| **Separação** | um sai de casa, divisão de bens, guarda, pensão, advogados e audiência (cap. 36); filhos sentem (humor, notas na escola, comportamento) |
| **Ficar por conveniência** | o casal continua junto por dinheiro, filhos ou religião e vive em quartos separados; muitas vezes os dois passam a ter casos |
| **Vingança** | trair de volta, contar ao cônjuge do amante, expor nas redes, arruinar no trabalho; vira briga entre famílias |
| **Recomeço** | o traidor fica com o amante, e às vezes dá certo; ou fica sozinho e o amante some |

**Efeito em volta**: família e amigos tomam partido, o grupo de amigos racha, o amante é
cobrado pela própria família, o filho adulto deixa de falar com o pai, a igreja comenta, o
chefe fica sabendo se foi com a colega. A reputação no bairro muda por anos (cap. 2.6).

**Quando vira violência.** Em quem tem traços violentos, a descoberta pode virar agressão,
ameaça ou crime passional (cap. 2.7). O jogo trata isso como crime grave, nunca como
desfecho natural:
- Os vizinhos ouvem e chamam a polícia.
- A vítima pode ir à delegacia e pedir medida protetiva, e o agressor que descumpre é preso.
- A família da vítima reage, e o caso aparece no jornal (cap. 33.6).
- Quem bateu carrega processo, ficha e fama.

## 42.8 Outras histórias de amor que o sistema gera

- **Amor não correspondido**: um sente, o outro não. Ele insiste, desiste ou fica amigo e
  sofre calado.
- **Triângulo**: dois amigos gostam da mesma pessoa, e a amizade não sobrevive.
- **O ex que não aceita o fim**: mensagens, aparições na porta, ameaça. Perseguição é crime,
  com medida protetiva, polícia e prisão.
- **Casamento por interesse**: dinheiro, visto ou herança, com o golpe do baú e o contrato de
  bens.
- **Golpe do amor**: golpista seduz viúva ou viúvo rico pelo Match ou na igreja e some com o
  dinheiro. É crime investigável (cap. 4.8).
- **Namoro à distância** entre cidades: rodoviária toda sexta, ciúme pelo celular, alguém se
  muda ou termina.
- **Amor na terceira idade**: viúva de 70 anos namora o vizinho, e os filhos se preocupam
  com a herança.
- **Casal gay ou lésbico** e o preconceito na família (traço "preconceituoso", cap. 2.2):
  aceitação, rompimento, reaproximação anos depois.
- **Família recomposta**: segundo casamento, enteados, ex que ainda liga, pensão que atrasa.
- **Casamento de fachada** e **casamento arranjado** em famílias tradicionais e ricas, como os
  Brandt (cap. 11).
- **Separados que viram amigos**, ou que continuam dormindo juntos às escondidas depois do
  divórcio.

## 42.9 O jogador no meio disso tudo

Tudo vale para o protagonista, nos dois sentidos.

- **Namorar e casar** com moradores, morar junto, ter filhos, separar (cap. 2.8 e 36).
- **Trair**: o jogador monta a própria logística, com desculpas, motel, celular e dinheiro,
  e o parceiro dele desconfia pelos mesmos sinais do cap. 42.6.
- **Ser traído**: parceiros do jogador também são moradores com perfil afetivo e podem trair
  se a relação estiver ruim. Os sinais aparecem para o jogador como apareceriam para
  qualquer um: a desculpa que não fecha, a mensagem na tela, o perfume, o amigo que avisa.
- **Ser o amante** de alguém casado, com tudo que isso traz: esperar, esconder, cobrar, ser
  descoberto pelo cônjuge.
- **Trabalhar com isso**: detetive particular (seguir, fotografar, entregar o relatório);
  advogado de família; terapeuta de casal.
- **Usar isso**: descobrir o caso de um político e escolher entre ficar calado, contar à
  esposa, vender à imprensa ou chantagear (crime, com risco). Várias missões emergentes
  nascem daqui (cap. 6.3), e a história usa o sistema (cap. 30: Otto, Greta e o casamento de
  fachada).

**Opção no menu** (*Vida amorosa*): "parceiros do jogador podem trair" vem ligada por
padrão. Quem quiser pode desligar só para o próprio personagem; a cidade continua igual.

## 42.10 Três histórias vistas no Modo Observador

Exemplos do que a simulação deve produzir sozinha, sem script.

**Gaivotas, Porto Aurora, oito meses.** Rosângela Teixeira, 41 anos, gerente de farmácia,
casada há 17 anos com Ademir. Ele é taxista, tem discrição baixa e um casamento morno. No
ponto de táxi da rodoviária, Ademir começa a conversar com Kátia, cozinheira do restaurante
ao lado. Seis semanas de cafés viram encontros no carro, depois motel na estrada. A suspeita
de Rosângela sobe devagar com o celular virado para baixo, depois rápido quando a fatura do
cartão mostra um motel numa terça-feira. Ela contrata um detetive, e as fotos chegam numa
sexta. No sábado as roupas de Ademir estão na calçada, e o prédio inteiro está nas janelas.
Três meses depois ele mora com Kátia em Vila Nova do Porto. A filha de 19 anos não fala
com o pai até o Natal.

**Vila Bonita, Nova Paulânia, um ano.** Bruno e Larissa, 29 e 31 anos, moram juntos e têm
relação aberta por acordo. Funciona até ela se apaixonar por um dos encontros. O acordo
dizia "sem envolvimento", e o ciúme volta mesmo sem regra quebrada no papel. Os dois tentam
terapia de casal e se separam como amigos. Seis meses depois ele vai ao casamento dela.

**Estrada entre Planalto Central e Ribeira do Norte, doze anos.** Valdemar Pinto, 52 anos,
caminhoneiro, tem família em Planalto (Edileuza e dois filhos adultos) e outra em Ribeira
(Joelma e uma filha de 8 anos). Ele morre num acidente na BR (cap. 10). As duas mulheres se
conhecem no velório. A briga pela pensão e pela casa vai parar no fórum (cap. 36), e a
notícia sai no jornal da capital.

## 42.11 Dados, metas e testes

| Arquivo | Conteúdo | Meta |
|---|---|---|
| `data/romance.json` | etapas, eventos de cada etapa, durações | ~60 eventos de relação |
| `data/affection_profiles.json` | perfis afetivos e como surgem da história de vida | 4 apegos × 4 modelos |
| `data/infidelity.json` | tipos de traição, desculpas, lugares, rastros | ~80 desculpas, ~40 rastros |
| `data/infidelity_signals.json` | sinais e pesos | ~30 sinais |
| `data/breakup.json` | reações e caminhos depois da descoberta | ~50 reações |
| `data/dialogue/couple/*.json` | falas de casal: carinho, briga, desconfiança, confissão, término | ~1.200 falas, cada uma com variantes por perfil |

**Calibragem**: as taxas de namoro, casamento, separação e traição seguem pesquisas
públicas de comportamento e dados do registro civil (cap. 41.8). Ficam em JSON, ajustáveis,
e variam por idade, classe, religião e cidade.

**Testes** (`sim_test --dias=365`):
- Nenhum par romântico adulto ou sexual tem alguém com menos de 18 anos, e todo namoro
  adolescente é entre dois adolescentes (falha o CI na hora).
- Todo caso tem logística possível: os dois estavam livres na agenda, o lugar existe e
  estava aberto, e o trajeto cabe no tempo.
- Toda descoberta tem uma causa registrada (sinal, fofoca, flagrante); nada é sorteado.
- Em um ano de jogo, a cidade tem namoros novos, casamentos, separações e casos dentro das
  faixas calibradas. O teste falha se a cidade ficar sem amor ou se todo mundo trair.
- Separação com filhos sempre gera guarda e pensão no cap. 36; ninguém some do sistema.
