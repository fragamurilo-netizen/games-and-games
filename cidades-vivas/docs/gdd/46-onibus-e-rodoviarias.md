# 46. Ônibus, terminais e rodoviárias

Pedido do dono: ônibus com itinerário, ônibus intermunicipais, baias. Este capítulo detalha
o transporte por ônibus do cap. 10.2 no nível de uma empresa de verdade. Cada linha tem:
- número, nome e trajeto;
- pontos e quadro de horários;
- frota, garagem e motoristas que são moradores reais.

Cada passageiro é alguém indo a algum lugar por um motivo (cap. 21.11).

## 46.1 A linha de ônibus

| Campo | O que guarda |
|---|---|
| **Número e nome** | número por cidade (100 a 199 em Porto Aurora, 200 a 499 em Nova Paulânia etc.) e nome com as pontas: "112 Morro do Farol – Centro Velho" |
| **Itinerário** | lista de ruas na ida e na volta (que pode ser diferente por causa de mão única), pontos de parada em ordem e terminal de cada ponta |
| **Quadro de horários** | dia útil, sábado, domingo e feriado; primeira e última viagem; intervalo por faixa de hora |
| **Frota** | quantos ônibus, de que tipo, de qual garagem |
| **Empresa** | operadora com cor, logotipo próprio e garagem |
| **Tarifa** | preço, integração com outras linhas, gratuidade de idoso, meia de estudante |
| **Tipo de serviço** | comum, alimentadora, troncal, expressa, noturna, circular, seletiva com ar e poltrona |

**Letreiro**: o ônibus mostra número e destino no letreiro eletrônico da frente, do lado e
atrás. Ele troca na ponta final ("112 CENTRO VELHO" na ida, "112 MORRO DO FAROL" na volta) e
mostra "RECOLHENDO" quando vai para a garagem ou "RESERVA" quando está fora de serviço.

**Os ônibus** (dentro dos 150 modelos do cap. 17), todos com interior completo:
- **Por tamanho**: micro-ônibus, convencional, padron de piso baixo, articulado (Nova
  Paulânia e o BRT de Planalto) e rodoviário.
- **Por serviço**: executivo, semileito e leito.
- **Detalhes de dentro**: catraca, banco preferencial, barra de apoio, campainha,
  elevador para cadeira de rodas, ar-condicionado ou janela aberta.

## 46.2 A rede de cada cidade

A rede é desenhada pela demanda real: de onde as pessoas saem e para onde vão (cap. 33.3).
As linhas ligam bairros residenciais a centros de emprego, escolas, hospitais e terminais.

| Cidade | Linhas urbanas | Noturnas | Terminais urbanos | Frota | Empresas |
|---|---|---|---|---|---|
| Porto Aurora | 12 | 2 | Largo do Rosário, Vila Ferroviária | ~110 | Viação Atlântica, Auto Viação Rosário |
| Nova Paulânia | 34 + 3 troncais | 4 | Centro Histórico, Vila Esperança Leste, Capão dos Ipês, Várzea dos Trilhos | ~520 | quatro consórcios por zona |
| Serra Azul | 5 + 1 turística | — | Centro Alpino | ~30 | Viação Serrana |
| Ribeira do Norte | 12 | 1 | Cais do Porto, Conjunto Novo Norte | ~120 | Transportes Rio Jaraqui |
| Planalto Central | 18 + BRT (3 linhas) | 2 | Rodoviária do Eixo, Buritizal, Cidade dos Candangos | ~260 | Viação Cerrado Novo, Expresso Candango |
| **Total** | **~88** | **9** | **14** | **~1.040** | |

**Exemplo de linha: 112 Morro do Farol – Centro Velho** (Porto Aurora, Viação Atlântica)
- **Ida**: sai do ponto final no pé do Morro do Farol, passa por Vila Progresso e pela
  Av. Almirante Saldanha da Gama na orla, sobe a Rua do Comércio e chega ao Terminal Largo do Rosário.
  São 23 pontos e 7,8 km.
- **Volta**: sai do terminal e desce pela Rua Direita (mão única). O trajeto muda em quatro
  quadras.
- **Horários**: primeira viagem às 4h40 e última às 23h30. O intervalo é de 8 min no pico
  da manhã, 15 min fora do pico e 25 min no domingo.
- **Frota**: 9 ônibus padron com cobrador.
- **Quem pega**: diaristas e porteiros do morro indo para a Orla de manhã, estudantes do
  Centro, gente indo ao posto de saúde.
- **O que acontece**: pico lotado com gente na porta, assalto ocasional à noite na orla e
  ônibus que não sobe quando tem tiroteio no morro. Nesses dias o ponto final muda para
  baixo, por ordem da empresa.

## 46.3 Pontos, baias e corredores

| Tipo | Onde | Como é |
|---|---|---|
| **Placa** | ruas de bairro | poste com a placa "ÔNIBUS" e os números das linhas, sem abrigo |
| **Abrigo** | avenidas | cobertura, banco, mapa da rede, anúncio, às vezes painel com a chegada prevista |
| **Baia** | avenidas movimentadas e rodovias | recuo da calçada para o ônibus parar sem travar o trânsito, com faixa pintada e meio-fio rebaixado |
| **Corredor** | faixa exclusiva do meio (Nova Paulânia) | plataformas no canteiro central, travessia por faixa de pedestre com semáforo |
| **Estação de BRT** | Planalto | estação fechada com catraca, embarque no nível do piso, portas de vidro |
| **Ponto informal** | campo e vilarejos | árvore, porteira, a venda; o motorista para onde a pessoa acena |

**Regras do gerador**:
- Todo lote residencial em área urbana fica a até 500 m de um ponto. Em favela, o ponto
  fica no pé do morro, e o mototáxi e a van fazem o resto (cap. 10.2).
- Ponto não fica em curva, nem a menos de 30 m do semáforo do lado errado, nem em frente a
  garagem.
- Avenida com mais de duas faixas e mais de 6 linhas passando ganha baia.
- Ponto de muito movimento atrai ambulante, banca e lanchonete (cap. 14.8).

**Vida no ponto**:
- As pessoas esperam olhando a rua e conferem o letreiro de longe.
- Correm quando o ônibus aparece e fazem sinal com o braço. Se ninguém acena e ninguém
  toca a campainha, o ônibus não para.
- Reclamam do atraso e puxam conversa.
- O ambulante vende água e bala, e à noite o ponto vazio dá medo.

## 46.4 Terminais urbanos

Cada terminal tem:
- **Plataformas** cobertas e numeradas, uma baia por linha ou por grupo de linhas. A
  placa indica a linha e o destino.
- **Entrada controlada**: catraca na entrada e integração gratuita lá dentro.
- **Serviço**: guichê de recarga do cartão, banheiro, lanchonete, banca e painel de
  partidas.
- **Gente da empresa**: o fiscal com prancheta ou tablet controla o intervalo e manda o
  ônibus sair. A sala dos motoristas tem café e banheiro.
- **Movimento**: ônibus parados esperando o horário, motorista fazendo a troca de turno
  e filas que se formam por plataforma no pico.

O terminal é lugar de vida: o pregador, o vendedor de chip, o pedinte, o casal se
despedindo, o segurança, o batedor de carteira.

## 46.5 Quem trabalha no ônibus

Tudo isso é feito por moradores com ficha (cap. 25):
- **Motorista**: escala de 7 h com folga, sai da garagem, faz as viagens e é rendido no
  terminal. Tem jeito próprio de dirigir (cap. 43.12) e conhece os passageiros de
  sempre.
- **Cobrador**: onde ainda existe, faz o troco, conversa e controla quem passa por baixo
  da catraca.
- **Fiscal**: anota horários e segura ou adianta o ônibus para não formar comboio.
- **Garagem**: manobrista, mecânico, lavador, despachante e plantão noturno. Os ônibus
  dormem lá, e a garagem tem pátio, oficina, lava-jato e bomba de diesel.

**Problemas reais**:
- **Comboio**: três ônibus da mesma linha juntos depois de meia hora sem nenhum.
- **Ônibus quebrado**: os passageiros descem e esperam o próximo, que chega lotado.
- **Desvio**: obra, acidente ou alagamento tiram o ônibus do itinerário.
- **Greve**: os pontos lotam e as vans e os carros de aplicativo cobram mais (cap. 37).
- **Assalto e calote**: assalto dentro do ônibus (cap. 4.8) e gente que pula a catraca.
- **Ônibus queimado**: em protesto ou por ordem de facção depois de uma morte no morro
  (cap. 19).

## 46.6 Como o morador usa o ônibus

- **Planejar a viagem**: o morador escolhe a linha pelo que sabe (cap. 43.3). Quem é do
  bairro sabe de cor, quem é de fora consulta o app Mapa ou pergunta no ponto. A viagem pode
  ter baldeação no terminal.
- **Esperar**: chega ao ponto com folga ou atrasado e corre se vê o ônibus.
- **Embarcar**: faz sinal, sobe pela frente, passa o cartão ou paga em dinheiro. Idoso,
  estudante e criança de colo seguem as regras de cada um.
- **Viajar**:
  - Senta ou vai em pé segurando a barra, conforme a lotação.
  - Dá ou não o lugar ao idoso e à grávida, conforme o perfil.
  - Mexe no celular, dorme encostado na janela, conversa, ouve música no fone (ou sem fone).
- **Descer**: toca a campainha um ponto antes e desce pela porta de trás.
- **Lotação**: quando o ônibus está cheio, o motorista passa direto. O morador perde o
  horário, chega atrasado ao trabalho e o chefe reclama (cap. 25). Uma causa pequena vira
  consequência real.

## 46.7 O jogador no ônibus

- **Pegar qualquer linha**: o app **Mapa** (cap. 31) mostra as linhas, a chegada prevista
  e o itinerário. O jogador senta, olha pela janela, ouve as conversas dos outros
  passageiros (cap. 43.5) e pode acelerar o tempo da viagem.
- **Câmera**: isométrica de fora ou primeira pessoa no banco (cap. 13), vendo a cidade
  passar pela janela.
- **Trabalhar**: motorista, cobrador, fiscal ou mecânico de garagem (cap. 25). O motorista
  cumpre o itinerário e o horário, para nos pontos e lida com o passageiro sem dinheiro.
- **Usar mal**: pular a catraca, assaltar o ônibus, roubar o ônibus. A polícia, a
  empresa e o bairro reagem.

## 46.8 Rodoviárias e ônibus intermunicipais

**Rodoviárias** (uma por cidade, com tamanho e cara próprios):

| Rodoviária | Onde | Plataformas | Cara |
|---|---|---|---|
| Rodoviária de Porto Aurora | Vila Ferroviária, junto ao antigo pátio do trem | 8 | prédio dos anos 70, ventiladores no teto, pastel e caldo de cana |
| Terminal Rodoviário dos Trilhos | Várzea dos Trilhos, Nova Paulânia | 40 (2 pisos: embarque em cima, desembarque embaixo) | grande e movimentado, ligado à estação de trem, praça de alimentação, guarda-volumes |
| Rodoviária de Serra Azul | Centro Alpino | 6 | estilo chalé, chocolate e malhas na lanchonete, fila de turistas na sexta à noite |
| Rodoviária de Ribeira do Norte | ao lado do Cais do Porto | 10 + terminal fluvial | integrada aos barcos-recreio, redes à venda, calor |
| Rodoviária do Eixo | Setor Comercial e Bancário, Planalto Central | 24 | concreto aparente, integrada ao metrô e ao BRT, pastel famoso |

**Dentro de cada rodoviária**:
- **Guichês das empresas**: fila, atendente, passagem com poltrona e horário. A venda
  pelo app é para quem tem cartão.
- **Painel de partidas**: horário, destino, empresa, plataforma e situação (embarque,
  atrasado, cancelado).
- **Plataformas numeradas** com baia para cada ônibus. A bagagem vai no bagageiro com
  etiqueta.
- **Espera**: sala de espera, lanchonetes, banheiro pago, guarda-volumes, farmácia,
  lotérica e banca.
- **Segurança e transporte**: posto da polícia, juizado de menores (só fiscaliza criança
  viajando sem responsável), táxi e mototáxi na saída.
- **Gente**: o vendedor de passagem informal (golpe), o carregador de mala, a família que
  chora na despedida, o soldado voltando de folga, o migrante com saco de roupa.

**Linhas intermunicipais** (pelas estradas do dossiê do campo):

| Linha | Empresa | Via | Duração em jogo | Partidas por dia | Paradas |
|---|---|---|---|---|---|
| Porto Aurora – Nova Paulânia | Expresso Litoral Paulano | Rodovia Litorânea (CV-101) | ~25 min | 18 | Itaúna, Posto Mirante |
| Porto Aurora – Serra Azul | Viação Serrana | estrada pelo Capim-Santo | ~20 min | 6 | Capim-Santo |
| Nova Paulânia – Serra Azul | Viação Serrana | Estrada da Serra (CV-230) | ~15 min | 12 + extras no inverno | Cascata |
| Nova Paulânia – Planalto Central | Rápido Cerrado | Rodovia dos Tropeiros (CV-050) | ~35 min | 14 (leito à noite) | Posto Rei da Estrada, Santa Edwiges |
| Planalto Central – Ribeira do Norte | Transportes Rio Jaraqui | BR-090 e BR-417 | ~50 min | 3 | Buriti Alto, Terra Nova, Porto da Balsa (o ônibus atravessa de balsa) |
| Porto Aurora – Planalto Central | Rápido Cerrado | Litorânea e Tropeiros | ~55 min | 4 (leito noturno) | Nova Paulânia, Posto Rei da Estrada |
| Linhas rurais | Viação Serrana, Expresso Candango | estradas vicinais | variável | 2 a 4 | vilarejos e sítios, parada em qualquer porteira |

As durações são em tempo de jogo, na escala do mapa (cap. 1). A viagem pode ser feita
inteira, sentado à janela, ou acelerada.

**Na estrada**:
- **Paradas**: parada de 20 min no posto, com o passageiro correndo para o banheiro e o
  salgado. Alguém fica para trás e o motorista buzina.
- **Fiscalização**: blitz da polícia rodoviária, com revista de bagagem e de documento.
- **Problemas**: pneu furado no acostamento e quebra à noite, com espera pelo ônibus de
  socorro. Assalto na estrada é raro e grave (cap. 4.8).
- **A bordo**: o vizinho de poltrona que conta a vida inteira e o filme passando na TV do
  ônibus.
- **Vida dupla**: o caminhoneiro e o representante com família em duas cidades usam essas
  linhas também (cap. 42.4).

**Outros ônibus da cidade**: fretado de empresa (a usina leva os boias-frias às 4h), escolar,
ônibus de excursão da igreja para Serra Azul, ônibus da torcida para o clássico, ônibus de
turismo, van de agência e ônibus de time de futebol.

## 46.9 Simulação e desempenho

- **Na camada Cidade** (cap. 7.3), o ônibus é uma posição calculada pelo quadro de horários
  e pelo trânsito previsto. Os passageiros sobem e descem como eventos.
- **Perto do jogador**, vira veículo com física, motorista, passageiros sentados e em pé
  e portas que abrem.
- **Sem salto entre as camadas**: o ônibus que aparece na esquina estava ali no plano. O
  atraso de agora é o atraso calculado antes (cap. 33.9).
- **Passageiros reais**: cada um é morador com destino, motivo e lugar no ônibus. Ninguém
  "aparece" dentro dele.

## 46.10 Testes e dados

| Teste | Confere | Falha se |
|---|---|---|
| Cobertura | distância de cada lote urbano ao ponto mais próximo | algum lote a mais de 500 m |
| Itinerário | toda linha percorre ruas que existem, na mão certa, e cabe nas curvas | ônibus em rua estreita demais, contramão ou beco sem saída |
| Ponto | todo ponto fica em calçada, fora de curva, com baia onde a regra pede | ponto no meio do nada ou em lugar proibido |
| Horário | o quadro é possível com o trânsito do horário | viagem mais rápida do que a rua permite |
| Lotação | ônibus no pico cheio e fora do pico vazio, conforme o destino dos moradores | ônibus sempre igual |
| Passageiros | todo passageiro tem destino e motivo | alguém sem motivo dentro do ônibus |

**Dados novos**:

| Arquivo | Conteúdo |
|---|---|
| `data/bus_lines.json` | linhas, itinerários, tipo de serviço, empresa, tarifa |
| `data/bus_stops.json` | pontos, baias, abrigos, terminais, plataformas |
| `data/timetables.json` | quadros de horário por dia e por faixa |
| `data/bus_companies.json` | empresas, cores, garagens, frota |
| `data/intercity.json` | linhas intermunicipais e rurais, paradas, partidas |
| `data/bus_stations.json` | rodoviárias, guichês, plataformas, serviços |

Gerador: `world/transit_gen.gd` (a criar) propõe linhas a partir da demanda e do mapa de
ruas. Linhas importantes são ajustadas à mão e salvas no JSON.
