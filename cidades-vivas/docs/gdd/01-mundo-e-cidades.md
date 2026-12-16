# 1. Mundo e cidades

## 1.1 O território: Estado de Costa Verde

Um estado brasileiro inventado, **Costa Verde**, que junta num só mapa contínuo o litoral, a
metrópole, a serra, a floresta e o planalto. É licença poética (no Brasil real essas paisagens
ficam a milhares de km), e o jogo assume isso: o estado é um "Brasil compacto".

```
                    N
        RIBEIRA DO NORTE ~~~~ rio Jaraqui ~~~~
         (rio, porto, mata)        \
              |  BR-417 (balsa e ponte)   \  mata fechada, comunidades ribeirinhas
              |                            \
   PLANALTO CENTRAL ---- BR-090 ---- cerrado, soja, garimpo velho
     (capital, lago)                    |
              |  rodovia dos Bandeirantes Novos (pista dupla, pedágio)
              |                         |
        NOVA PAULÂNIA ------------- canaviais, polo industrial, aeroporto regional
       (metrópole)  \                   |
              |       \ Estrada da Serra (sinuosa, neblina)
              |        SERRA AZUL (chalés, cavernas, cachoeiras)
              |                         /
        Rodovia Litorânea (beira-mar, túneis, mirantes)
              |
        PORTO AURORA (praia, porto, morros)  ~~~ oceano, ilhas, plataforma ~~~
```

### Mapa contínuo, sem fim

- **Sem tela de carregamento** entre cidades, bairros ou interiores. O mundo é dividido em
  células de 256 × 256 m que entram e saem da memória conforme a câmera anda (cap. 7).
- **Sem parede invisível**: a borda do estado é natural (oceano aberto com corrente forte, serra
  intransponível, fronteira com posto policial federal). Dá para ver além da borda: ilhas no
  horizonte, serras ao longe, luzes de outra cidade à noite.
- **Ligações**: 3 rodovias principais, 1 ferrovia de carga (dá para pegar carona no vagão),
  linhas de ônibus intermunicipais com rodoviária em cada cidade, balsa no rio, voos entre os
  aeroportos, helicóptero, barco pela costa.

### Zona rural e entre-cidades (~260 km²)

Não é "enchimento". Cada trecho tem motivo para parar:

| Região | Fica entre | O que tem |
|---|---|---|
| **Vale do Capim-Santo** | Porto Aurora e Serra Azul | sítios de banana, pesque-pague, alambique de cachaça, festa junina na vila, Motel Estrela da Serra, na beira da rodovia |
| **Canaviais de Santa Edwiges** | Nova Paulânia e Planalto | usina de etanol, boias-frias, rodeio, caminhões bitrem, pista de pouso clandestina |
| **Cerrado do Buriti** | Planalto e Ribeira | fazendas de soja, garimpo abandonado, assentamento, igrejinha, posto 24 h "Rei da Estrada" |
| **Mata do Jaraqui** | ao redor de Ribeira | trilhas, comunidade ribeirinha, madeireira ilegal, pista de caça, flutuantes |
| **Litoral Sul** | depois de Porto Aurora | praias desertas, vila de pescadores, camping, farol isolado, enseada de contrabando |

Elementos espalhados por todo o campo: vendinha com orelhão, borracharia, ponto de ônibus
de concreto, capela, cemitério de vila, cerca de arame farpado com porteira, gado solto,
cachorro de sítio, trator na estrada, radar móvel, blitz da rodoviária, quebra-molas,
placa de "olha o buraco" pintada à mão, lombada eletrônica, vendedor de pamonha no acostamento.

## 1.2 Bairros com identidade

Cada bairro é um registro de dados (`data/districts/*.json`, a criar) que define:

- **Classe** (A a E), densidade, altura dos prédios, mistura de usos.
- **Estilo de fachada** (lista de plantas e fachadas permitidas), cor dominante, calçada
  (pedra portuguesa, cimento, terra), poste, árvore, lixo e pichação.
- **População**: renda, idade, profissões, religião, times, gírias e sotaque.
- **Regras sociais**: quem manda (associação, milícia, facção, síndico, ninguém), como a
  polícia age ali, quanto tempo a polícia demora, quão rápido a fofoca corre.
- **Trilha sonora ambiente**: funk, pagode, sertanejo, gospel, MPB, silêncio de condomínio.
- **Eventos** próprios (baile, feira, culto, churrasco de laje, festa de condomínio).

O mesmo ato tem peso diferente: atirar no condomínio de luxo traz a PM em 1 minuto; no
morro, a polícia demora, mas o "dono" do morro manda alguém primeiro.

## 1.3 A favela (comunidade) realista

Presente em Porto Aurora (Morro do Farol), Nova Paulânia (Jardim Esperança e Vila Ipê),
Planalto (Cidade Estrutural do Sol, a "Estrutural") e Ribeira (palafitas do Igarapé Seco).
Feita com o mesmo cuidado que o bairro rico, sem caricatura.

**Espaço**
- Geração própria de "crescimento orgânico": lotes irregulares de 3 a 6 m, casas de 1 a 4
  andares que sobem com o tempo (o jogo mostra lajes novas sendo batidas), tijolo baiano
  aparente, reboco parcial, caixa d'água azul, antena, varal, laje com churrasqueira e piscina
  de plástico.
- Becos de 0,8 a 2 m, escadarias de concreto, corrimão de cano, rampa improvisada, valão,
  pinguela. Uma rua principal onde passa carro e o resto só a pé ou de moto.
- Fiação emaranhada nos postes (gatos de luz) que pode dar curto e apagar o beco.
- Vista: do alto do morro se vê o mar e o bairro rico ao lado. Contraste é parte do desenho.

**Vida**
- Comércio intenso: mercadinho, salão de beleza na garagem, oficina de moto, açougue,
  lan house, igreja evangélica em porta de garagem, terreiro, bar com sinuca, barbearia,
  costureira, ponto de mototáxi, kombi de lotação.
- Associação de moradores, ONG com aula de dança e reforço escolar, campo de terra,
  quadra coberta onde rola o baile de sexta.
- Moradores com profissões variadas: porteiro do prédio da orla, diarista, pedreiro, motoboy,
  enfermeira, estudante de universidade, dona de salão, MC, pastor.
- Vizinho conhece vizinho: fofoca corre 3× mais rápido, e estranho é notado na hora.

**Poder**
- Território de uma facção (cap. 4) com olheiros, fogos de aviso, barricadas, "contenção"
  nas entradas. O jogador pode fazer amizade com o morro, trabalhar para a facção, ou
  enfrentá-la. A polícia faz operações com caveirão e helicóptero, e os moradores sofrem.
- A maioria dos moradores **não** é do crime, e o jogo mostra isso: o tiroteio fecha a escola,
  a mãe corre com as crianças, o comércio baixa a porta.

## 1.4 As cinco cidades

### Porto Aurora — litoral (cidade 1, base já feita)

> Resumo. A cidade inteira, com todas as zonas e bairros, está no dossiê
> [`cidades/porto-aurora.md`](cidades/porto-aurora.md); o mesmo vale para as outras quatro.

Área 34 km² · 48.300 moradores · 22 bairros · clima quente e úmido, chuva de verão no fim da tarde.
Inspiração: orlas de Santos e do Rio, sem copiar traçado.

| Bairro | Classe | Cara | Destaques |
|---|---|---|---|
| **Orla da Aurora** | A/B | prédios de 12–20 andares, calçadão ondulado | quiosques, ciclovia, posto de salva-vidas, quadra de vôlei, hotel Atlântico Palace |
| **Centro Velho** | C | sobrados coloniais, ruas de paralelepípedo | prefeitura, catedral, mercado municipal, sebo, camelôs, cortiços |
| **Porto e Armazéns** | C/D | galpões, guindastes, contêineres | terminal de cargas, alfândega, boate no armazém, contrabando |
| **Morro do Farol** | D/E | favela em encosta | farol, mirante, baile, escadarias, vista do mar |
| **Jardim Marapé** | B | casas com quintal, ruas arborizadas | escola, igreja, padaria, praça com coreto |
| **Ilha do Coral** | A | condomínios fechados, marina | lanchas, iates, clube náutico, **mansão de festas** (cap. 5) |
| **Vila dos Pescadores** | D | casas baixas, barcos na areia | colônia Z-3, peixaria, festa de Iemanjá |

Marcos: farol, pier de pesca, teleférico ao morro do mirante, estádio do Aurora F.C.
(acanhado, 15 mil lugares), aquário municipal, plataforma de petróleo no horizonte.

### Nova Paulânia — metrópole (cidade 2)

Área 72 km² · 143.700 moradores · 32 bairros · garoa, céu cinza, trânsito pesado das 7 às 10 e das 17 às 20.

| Bairro | Classe | Cara | Destaques |
|---|---|---|---|
| **Avenida Imperial** | A | torres de vidro, sedes de banco | bolsa de valores, edifício Coroa (o mais alto do estado, 58 andares), heliponto |
| **Centro Histórico** | C/D | prédios art déco, galerias | Viaduto Imperador, Theatro Municipal, a "Boca do Centro" (cena aberta de uso de drogas, tratada com seriedade), mercadão |
| **Vila Hikari** | B/C | comércio oriental, lanternas | feira de domingo, karaokê, restaurantes |
| **Vila Bonita** | B | boêmio, bares e grafite | baladas, estúdios de tatuagem, **casa noturna Velvet 22** |
| **Jardim Esperança** | E | favela enorme em vale | maior comunidade do estado, baile de rua de 2 mil pessoas |
| **Alto do Jequitibá** | A | mansões com muro, seguranças | condomínio Reserva Jequitibá, helipontos particulares |
| **Zona Industrial Leste** | D | fábricas, linha de trem | desmanche, galpões, rachas noturnos |
| **Parque Ibirá-Mirim** | — | parque urbano gigante | lagos, museu, pista de corrida, encontros noturnos |

Marcos: aeroporto internacional, estádio Paulânia Arena (60 mil), metrô com 2 linhas
(elevada e subterrânea, entráveis), shopping de 4 andares, hospital-escola, marginal com
rio poluído, autódromo.

### Serra Azul — montanha (cidade 3)

Área 30 km² (60% mata) · 14.500 moradores · 12 bairros · frio, neblina de manhã, geada no inverno.

| Bairro | Cara | Destaques |
|---|---|---|
| **Centro Alpino** | chalés enxaimel, rua de pedra | fondue, chocolate artesanal, festival de inverno |
| **Vale das Hortênsias** | pousadas, sítios | hotel Palácio das Hortênsias (cassino clandestino no subsolo) |
| **Alto da Neblina** | casas de veraneio caríssimas | **retiro de luxo** para festas privadas |
| **Vila Operária** | casas de madeira, ex-fábrica de tecidos | trabalhadores do turismo, bar do Tonho |
| **Parque Estadual** | mata atlântica | cachoeira Véu da Noiva, **cavernas** (entráveis, escuras), trilhas, teleférico |

Marcos: estrada da serra com curvas e precipícios (acidente é sério), mosteiro, observatório,
represa com usina.

### Ribeira do Norte — rio e floresta (cidade 4)

Área 36 km² · 37.400 moradores · 16 bairros · calor, chuva torrencial diária, cheia e vazante (o nível do
rio muda ao longo do ano e redesenha ruas).

| Bairro | Cara | Destaques |
|---|---|---|
| **Cais do Porto** | barcos-recreio, redes | mercado do peixe, embarques, malandragem do porto |
| **Centro do Ciclo da Borracha** | casarões antigos | teatro de ópera, palacete, praça |
| **Igarapé Seco** | palafitas | pontes de madeira, canoas como transporte, favela sobre água |
| **Distrito Industrial** | fábricas de eletrônicos | turnos, ônibus fretados |
| **Flutuantes do Lago** | casas e bares que boiam | festas no rio, lancha, **balsa-boate** |

Marcos: encontro de águas de duas cores, porto de balsas, hidroavião, aldeia indígena
(retratada com respeito, área protegida: entrada só como visitante convidado), festival
de bois.

### Planalto Central — capital (cidade 5)

Área 42 km² · 59.200 moradores · 16 bairros · seca de junho a setembro (ar seco, queimadas), chuva no verão.

| Bairro | Cara | Destaques |
|---|---|---|
| **Eixo Cívico** | prédios modernistas | palácios, congresso, ministérios, catedral de concreto |
| **Ala Sul e Ala Norte** | superquadras com pilotis | comércio de quadra, tesourinhas, blocos de 6 andares |
| **Margem Sul do Lago** | mansões à beira do lago | festas de políticos e lobistas, lanchas, segurança pesada |
| **Estrutural do Sol** | cidade-satélite e favela | lixão desativado, cooperativa de reciclagem, forró |
| **Setor de Clubes** | clubes à beira do lago | eventos, casamento de rico, cassino de fachada |

Marcos: arena esportiva, torre de TV com mirante, aeroporto, quartel, ponte estaiada.

## 1.5 Clima, tempo e calendário

- **Ciclo do dia** (1 s real = 1 min de jogo) com luz, sombra e céu realistas; tempo varia por
  região (neblina na serra, temporal no norte, seca no planalto).
- **Calendário** com dias da semana, feriados e estações. Eventos que mudam a cidade:
  carnaval (blocos, desfile, ruas fechadas), festa junina (quadrilha, fogueira), Copa do
  Estado (futebol de verdade no estádio, bar lotado em dia de jogo), réveillon na praia,
  eleição (santinhos no chão, carreata), Natal (luzes, shopping cheio).
- **Clima afeta a vida**: chuva forte alaga rua, deixa trânsito lento, esvazia praia, enche
  bar; calor aumenta briga; frio aumenta intimidade e consumo de bebida.

## 1.6 Colisão e física do mundo

- **Tudo que se vê, bate.** Poste, árvore, banca, lixeira, hidrante, cerca, muro, mesa de
  bar, cadeira de praia, barraca de feira. Objetos leves (cadeira, lixeira, cone, caixa)
  voam e rolam; médios (moto estacionada, carrinho de mercado) tombam; pesados (poste, muro)
  param o carro e deformam a lataria.
- **Destrutível com regra**: vidro quebra (vitrine, janela, para-brisa), porta pode ser
  arrombada, cerca de madeira quebra, hidrante esguicha, poste de madeira inclina. Paredes,
  móveis, barracos e estruturas leves quebram e desabam; fogo se alastra (detalhes no cap. 4.7).
- **Pessoas têm corpo**: não se atravessa gente. Quem é empurrado cambaleia, quem é
  atropelado vira ragdoll ativo (cap. 7).
- **Água, areia e lama** mudam como se anda e dirige; pegadas e marcas de pneu ficam por
  um tempo (servem de pista para a polícia, cap. 4).

## 1.7 Interiores: só se vê o que se abre

- De fora, todo prédio é **fechado**: fachada, janelas com reflexo e cortina, luz acesa ou
  apagada, silhueta de gente atrás da cortina. **Não existe raio-x nem corte de teto em
  prédio onde o jogador não entrou.**
- O interior só aparece quando uma passagem é aberta: porta, janela, portão, porta de garagem,
  buraco na parede. Ao abrir a porta, a câmera revela primeiro o que está no campo de visão
  pela fresta; ao entrar, o andar em que o jogador está é revelado e o de cima some.
- Janela aberta deixa ver um pedaço do cômodo de fora (com zoom). Vidro de vitrine mostra a
  loja inteira.
- O que fica atrás de porta fechada é **desconhecido** para o jogador e para a câmera: pode ter
  gente, cachorro, arma, festa ou casal. Isso sustenta a furtividade e as surpresas.
- Muda o `ESTILO.md`: o raio-x curto passa a valer só **dentro** do prédio onde o jogador está.

## 1.8 Lugares grandes funcionais

**Aeroportos** (Nova Paulânia internacional; Planalto, Porto Aurora e Ribeira regionais)
- Terminal entrável: check-in, raio-x com detector (arma é pega), embarque, free shop,
  praça de alimentação, banheiros, polícia federal, achados e perdidos.
- Voos reais da simulação com horário, passageiros que são moradores viajando, aviões que
  taxiam, decolam e pousam. O jogador viaja comprando passagem (corte curto em voo) ou
  pilotando avião pequeno a partir do hangar da aviação geral.
- Pátio, pista, torre de controle, hangar de carga (contrabando), cerca e segurança.

**Estádios** (Aurora F.C., Paulânia Arena, Arena do Planalto)
- Calendário de campeonato estadual com times inventados e jogadores que são moradores.
- Dia de jogo: torcida chega de ônibus e a pé, ambulantes, cambistas, revista na entrada,
  arquibancada cheia (público simulado em LOD, cap. 7), partida simulada com resultado,
  gol que faz o estádio explodir, briga de torcida, comemoração ou choro no bar depois.
- O jogador pode assistir, trabalhar (segurança, ambulante, repórter), jogar (carreira de
  jogador) ou ser dono do clube.

**Outros funcionais**: hospital (cap. 4.6), shopping (lojas, cinema com sessões, praça de
alimentação), metrô (trens com horário, catracas, plataformas), rodoviária (ônibus para
outras cidades), porto (navios carregando contêiner), presídio, escola de samba (ensaio e
desfile), igreja e terreiro (cultos com horário), praia (salva-vidas, ambulantes, maré).

## 1.9 Um mundão só, orgânico e inteligente

**Tamanho**: meta de **~474 km² de terra contínua** (mais mar e rio navegáveis em volta),
acima do que os maiores mundos abertos urbanos lançados até hoje oferecem. Se for preciso
crescer, o modelo abaixo deixa acrescentar território sem refazer o que existe.

**Como o mapa é feito**: não é desenho de lote a lote à mão. Cada cidade e cada trecho rural
nasce de um **gerador de território** (`tools/gen_territory.gd`, a criar), que o designer
guia com poucos traços e depois retoca à mão:

1. **Relevo e água** primeiro: serras, morros, vales, rios, lagos, litoral, mangue.
2. **Eixos**: rodovias e ferrovia ligam as cidades pelo caminho de menor custo (curva de
   nível, ponte, túnel). Avenidas nascem dos eixos; ruas locais preenchem as quadras.
3. **Valor da terra** calculado por: distância ao centro, à praia/lago, à vista, ao metrô,
   ao barulho (aeroporto, fábrica, rodovia), à inclinação, à enchente e à violência.
4. **Zoneamento orgânico** a partir do valor:
   - **Rico**: vista, praia, lago, colina suave, longe do barulho; muros, condomínios, mansões.
   - **Médio**: perto de avenidas e transporte; casas com quintal e prédios de 4–8 andares.
   - **Pobre**: terrenos baratos (encosta íngreme, beira de rio, periferia, perto da linha
     do trem). **Favelas surgem perto dos bairros ricos e dos empregos**, como no Brasil real.
   - **Comércio**: ao longo das avenidas e em volta das praças, estações e rodoviárias.
   - **Industrial**: junto do porto, da ferrovia e da rodovia, longe do bairro nobre.
   - **Serviços**: escola, posto de saúde, delegacia e igreja distribuídos pela população
     de cada bairro (uma escola por tantos alunos, um posto por tantos moradores).
   - **Rural**: anel de chácaras e sítios na saída da cidade, depois fazenda, depois mata.
5. **Transições suaves**: entre o condomínio e o morro há um muro e uma avenida; entre a
   cidade e o campo há um bairro de chácaras, um posto, um motel, um ferro-velho. Nenhuma
   fronteira seca entre zonas.
6. **Plantas e fachadas** escolhidas pelo bairro (cap. 1.2), com variação para nada se
   repetir lado a lado. Lojas escolhidas pela demanda da população que mora perto.

**O mapa muda com o tempo**: a simulação de economia (cap. 2.10) faz bairros subirem e
descerem. Rua que vira ponto de balada atrai bar e encarece aluguel (gentrificação); bairro
dominado pelo crime perde comércio e se degrada; obra da prefeitura abre avenida; favela
cresce em lajes. Mudanças lentas, ao longo de meses de jogo, e sempre visíveis.
