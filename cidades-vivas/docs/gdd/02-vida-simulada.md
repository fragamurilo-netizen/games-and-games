# 2. Vida simulada

O coração do jogo. Cada morador é uma pessoa completa, simulada o tempo todo, em qualquer
lugar do mapa. A base já existe (`sim/person.gd`, `needs.json`, `traits.json`,
`activities.json`); este capítulo diz até onde ela vai. O como fica no cap. 33, e a mente a
fundo (crenças, planos, conversa, segredos, aprendizado, vida em anos) no cap. 43.

## 2.1 A ficha de cada morador

| Bloco | Conteúdo |
|---|---|
| Identidade | nome completo (geração, pai e mãe), apelidos, data de nascimento, naturalidade, CPF de jogo, religião, time, orientação sexual, estado civil |
| Corpo | altura, peso, gordura, músculo, proporções, pele, cabelo, pelos, cicatrizes, tatuagens, piercings, deficiências, gravidez |
| Saúde | 14 regiões do corpo com ferimentos, doenças, vícios, sono acumulado, condicionamento, dentes, visão |
| Mente | 5 eixos de personalidade, 3–5 traços, 1–2 medos, sonho de vida, valores (família, dinheiro, fé, prazer, poder, justiça) |
| Emoção | humor atual + 12 emoções (cap. 2.3) |
| Necessidades | fome, sede, energia, higiene, bexiga, conforto, diversão, social, desejo, segurança, autoestima, propósito |
| Vida | casa, emprego, escola, renda, dívidas, conta no banco, carro, bens, rotina semanal |
| Relações | grafo com todo mundo que conhece: afeto, confiança, atração, respeito, medo, rancor, dívida |
| Memória | diário de fatos vividos e ouvidos (cap. 2.6) |
| Fama | reputação no bairro, na cidade e por grupo (polícia, facção, igreja, trabalho) |

## 2.2 Personalidade

**Cinco eixos** de 0 a 100, herdados em parte dos pais e moldados pelo que a pessoa vive:
abertura, disciplina, extroversão, gentileza e nervosismo.

**Traços** (hoje 15, meta 60). Exemplos novos: ciumento, mulherengo/namoradeira, fiel,
religioso, ambicioso, preguiçoso, vingativo, generoso, mentiroso, fofoqueiro, viciado em
apostas, hipocondríaco, vaidoso, pão-duro, festeiro, workaholic, violento, pacifista,
preconceituoso (mostrado como defeito, com consequência social),
solidário, desconfiado, sedutor, tímido, galanteador, exibicionista, careta.

**Sonho de vida** dirige escolhas de longo prazo: casar e ter filhos, ficar rico, ser famoso,
virar MC, abrir o próprio negócio, ser pastor, sair do morro, chefiar a facção, viajar o mundo,
ter muitos amores, ser campeão.

## 2.3 Emoções e humor

12 emoções com intensidade e decaimento: alegria, tristeza, raiva, medo, nojo, surpresa,
vergonha, culpa, ciúme, tesão, tédio, orgulho. O humor é a soma ponderada e muda:

- **Postura e animação** (ombros caídos, passo duro, sorriso, choro, tremor).
- **Escolha de atividade** (triste come mais e sai menos; com raiva briga no trânsito).
- **Fala e voz** (frases do `lines.json` por emoção, tom de voz).
- **Rosto**: 30 controles faciais (sobrancelha, pálpebra, boca, bochecha) animados pela emoção.

## 2.4 Necessidades e rotina

- 12 necessidades (as atuais + **desejo**, **segurança**, **autoestima**, **propósito**).
- Agenda semanal gerada pela vida da pessoa: trabalho, escola, culto no domingo, futebol de
  quarta, academia, happy hour de sexta, visita à mãe no domingo, baile no sábado.
- **Escolha por utilidade** (já existe) com três camadas novas:
  1. **Plano do dia**: ao acordar, a pessoa monta um plano com compromissos e vontades.
  2. **Desvio**: o que acontece no caminho (encontra amigo, vê briga, começa a chover) pode
     mudar o plano.
  3. **Hábito**: o que a pessoa faz muito vira costume (sempre o mesmo bar, mesmo banco
     da praça), e é assim que o jogador "conhece" um morador.
- Dinheiro real: quem não tem dinheiro não come fora, atrasa aluguel, pede emprestado,
  rouba, ou é despejado.

## 2.5 Percepção: NPCs cientes do contexto

Cada morador tem visão (cone de 120°, alcance por luz e clima), audição (raio por volume) e
"cheiro social" (sabe quem é estranho no bairro). O que percebe vira **estímulo** avaliado por:

| Pergunta | Exemplos de reação |
|---|---|
| **Onde estou?** | na igreja, fala baixo; no baile, dança; no trabalho, finge que não viu |
| **Que horas são?** | às 3 h da manhã, um estranho na rua dá medo; ao meio-dia, não |
| **Quem é?** | amigo é cumprimentado pelo nome; o cara que matou o vizinho, evitado; policial, respeitado ou temido conforme o bairro |
| **O que está fazendo?** | jogador de arma na mão → pânico; de uniforme de entregador → ignorado; pelado → escândalo, risada ou foto |
| **O que eu sinto?** | corajoso enfrenta; medroso foge; fofoqueiro filma e espalha |
| **O que eu ganho?** | malandro aproveita a confusão para furtar; ambicioso tenta tirar vantagem |

Reações concretas que a base precisa ganhar:
- Olhar e virar a cabeça para barulho, carro em alta velocidade, gente bonita, briga.
- Comentar o que vê ("Olha a roupa desse aí", "Nossa, que carrão", "Vai chover").
- Reagir à aparência do jogador: sangue na roupa, roupa rasgada, sujeira, uniforme, roupa de
  festa, nudez, arma à mostra.
- Reagir ao carro: buzinar no trânsito parado, xingar quem fecha, anotar placa de quem fugiu.
- Ajudar: chamar ambulância, dar primeiros socorros, separar briga, emprestar celular.
- Lembrar: a mesma pessoa reage diferente amanhã pelo que viu hoje.

## 2.6 Memória e fofoca

- Cada morador guarda até ~200 memórias com peso emocional; as fracas somem, as fortes
  (trauma, paixão, traição) ficam para sempre.
- Memória tem **fonte**: vi, ouvi de alguém, vi no jornal, vi no celular. Fonte fraca
  deforma o fato ("disseram que ele matou dois" vira "matou cinco").
- **Fofoca** passa por conversas: o que um vê chega à família, aos vizinhos e ao trabalho.
  Velocidade depende do bairro (rápida na comunidade, lenta no condomínio).
- **Redes sociais do jogo** (app "Rolê"): moradores postam fotos e vídeos do que viram; o
  jogador pode viralizar (fama boa ou ruim) e a polícia usa como prova.
- **Jornal e TV locais** noticiam crimes, casamentos, mortes, eventos e escândalos, citando
  nomes reais da simulação.

## 2.7 Relações

Cada par de pessoas que se conhecem guarda: **afeto, confiança, atração, respeito, medo,
rancor** e **intimidade** (o quanto se conhecem). Tipos que surgem sozinhos: conhecido,
colega, amigo, melhor amigo, ficante, namorado, noivo, cônjuge, amante, ex, inimigo,
rival, chefe, cliente, cúmplice, credor.

Eventos sociais com animação e fala própria: cumprimentar (aperto de mão, abraço, beijo no
rosto, toque de mão), conversar sobre assunto (futebol, novela, fofoca, política, trabalho,
religião), contar piada, elogiar, paquerar, pedir dinheiro, emprestar, discutir, xingar,
empurrar, dar tapa, chorar no ombro, pedir desculpa, terminar namoro, pedir em casamento.

**Ciúme e traição**: quem tem companheiro e flerta com outro arrisca ser visto; a fofoca
pode chegar ao parceiro; consequências vão de briga a término, separação com divisão de bens,
vingança, ou, em quem é violento, crime passional (o jogo trata com peso). O sistema completo
de amor, vida a dois, traição, descoberta e separação está no cap. 42.

## 2.8 Ciclo da vida e gerações

- **Fases**: bebê, criança, adolescente, jovem adulto, adulto, idoso. Envelhecimento
  configurável (realista: 1 ano de jogo = 1 ano; ou acelerado).
- **Família**: namoro → casamento (cerimônia civil, na igreja ou no terreiro, festa) →
  gravidez (barriga cresce, consultas, enjoo) → parto no hospital → criação (escola,
  birra, adolescência rebelde) → filhos saem de casa.
- **Genética**: rosto, corpo, cor de pele e cabelo, altura e alguns traços herdados de
  pai e mãe com mistura e mutação.
- **Morte**: velhice, doença, acidente, crime. Velório (casa ou capela), enterro (cemitério
  com túmulo e nome), luto de quem ficou, herança e briga por herança.
- **Mudança**: gente se muda de bairro e de cidade, chega gente nova pela rodoviária, imigração
  entre cidades mantém a população estável.

## 2.9 Trabalho e escola

- Todo prédio comercial e público tem vagas de emprego reais (já existe); meta: **160 profissões**
  com turno, salário, uniforme, animações próprias e carreira (estagiário → gerente).
- Desemprego existe. Quem perde emprego procura outro (vai a entrevistas), faz bico ou
  entra no crime.
- Escola com turmas por idade, professor dando aula, recreio, briga de criança (empurrão,
  nunca violência grave), reunião de pais, formatura.

## 2.10 A cidade como organismo

- **Economia local**: lojas compram estoque, vendem, lucram ou quebram. Loja que vive sendo
  roubada fecha, o ponto fica para alugar, abre outra coisa.
- **Serviços**: lixo recolhido pelo caminhão (bairro sem coleta acumula lixo), entrega de
  gás, carteiro, leitura de luz, obras na rua, poda de árvore.
- **Emergências**: ambulância, bombeiros, Defesa Civil em enchente e deslizamento.
- **Política**: prefeito eleito a cada 4 anos de jogo, com propostas que mudam a cidade
  (mais polícia, mais escola, obras). O jogador pode financiar campanha, se candidatar, ou
  chantagear.

## 2.11 Laços e família de verdade

- **Árvore genealógica** gerada para toda a população, três gerações para trás: avós vivos
  ou mortos, tios, primos, sobrinhos, padrinhos, compadres e comadres. Parentes espalhados
  pelas cinco cidades e pelo campo (a avó no sítio, o primo em Nova Paulânia).
- **Laços que pesam nas decisões**: a mãe visita o filho preso; o irmão empresta dinheiro (ou
  não, por rancor antigo); o padrinho arruma emprego; a família inteira vai ao aniversário,
  ao casamento, ao velório. Almoço de domingo na casa da avó, com briga de política na mesa.
- **Histórias de família** geradas no começo: irmãos que não se falam, filho fora do
  casamento, herança disputada, dívida de honra, segredo guardado pela tia.
- **Amizades longas**: colegas de escola que continuam amigos, turma do futebol, grupo da
  igreja, galera do bar. Amizade esfria sem contato e esquenta com favor.
- **Animais de estimação**: cachorro e gato com rotina, que latem, brincam, fogem, são
  levados ao veterinário e são lembrados quando morrem. (Animal pode ser ferido? Não pelo
  jogador: regra igual à das crianças, para evitar crueldade gratuita.)

## 2.12 Gente de todo tipo

A população tem a diversidade real do Brasil, sorteada com coerência genética e de vida:

- **Idade**: bebês, crianças, adolescentes, jovens adultos, adultos, idosos, com
  proporções corretas para cada fase (criança tem cabeça proporcionalmente maior,
  idoso perde altura e curva a coluna).
- **Corpo**: altos, baixos, magros, gordos, musculosos, flácidos, barrigudos, curvilíneos,
  retos, com toda a gama entre eles; gente bonita, gente comum e gente feia (beleza é
  um valor da ficha, que afeta atração e reação dos outros, não uma regra visual única).
- **Pele, cabelo e rosto** de todas as origens que formam o Brasil.
- **Marcas da vida**: rugas, calvície, cabelo branco, barriga de cerveja, cicatriz de
  cesárea, braço de pedreiro queimado de sol, mãos calejadas, dentes estragados ou de
  porcelana, conforme renda e profissão.
- **Deficiências**: cadeira de rodas, muleta, prótese, cegueira com bengala, surdez com
  Libras. O mundo tem rampas (ou falta delas, que vira problema real para quem precisa).
- **Estilo pelo bairro e personalidade**: o mesmo corpo se veste diferente no condomínio,
  no morro, na igreja e no baile.

## 2.13 Movimento realista

- **Andar e correr** com variação pessoal: passo pela altura e peso, ginga, pressa, humor,
  idade, salto alto, chinelo, carregando sacola, bêbado, ferido, com criança no colo.
- **Desvio natural** na calçada (as pessoas se esquivam de ombro, param para deixar passar,
  andam em dupla lado a lado, formam fila), atravessam a rua olhando para os lados,
  correm do sinal fechando.
- **Microações**: olhar o celular andando, coçar a cabeça, ajeitar a roupa, acenar para
  conhecido, fumar, cuspir, carregar guarda-chuva na chuva, cobrir a cabeça com bolsa.
- **Grupos**: família anda junta com a criança pela mão; turma de amigos para na esquina em
  roda; casal anda de mãos dadas ou abraçado.
- Técnica no cap. 7.
