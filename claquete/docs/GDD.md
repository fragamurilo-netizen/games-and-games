# Filmdom: documento de design

Nome provisório. Simulador do mundo do cinema para PC, em Godot 4.7.2, um jogador, em português do Brasil.
Revisão 1.10.0 de 31/12/2026. As seções iniciais abaixo descrevem as regras atuais. Onde houver diferença, elas substituem o desenho original da versão 0.1.

## 1.10 · Aprender jogando: a campanha Sete Latas

O Cine Aurora fechou e deixou na cabine sete latas, cada uma com um filme pela metade. O seu Nicanor, projecionista, guarda as latas; a Lia toca a produção. Cada lata é uma carreira curta, com casa, cidade e época próprias, e ensina um pedaço do jogo:

| Lata | Onde e quando | O que ensina | Herança |
|---|---|---|---|
| 1. O Primeiro Rolo | Rio de Janeiro, 1958 | Um filme inteiro, do roteiro à estreia | Caderno da Aurora |
| 2. Silêncio no Set | Los Angeles, 1947 | Filmagem, imprevistos, montagem e sessão-teste | Seguro de set |
| 3. A Fila na Porta | Hong Kong, 1978 | Capa, trailer, data, circuito e bilheteria | Cartazista da casa |
| 4. Eu Vi Primeiro | Roma, 1955 | Olheiros, teste de câmera e revelações | Faro de olheiro |
| 5. Tapete Vermelho | Paris, 1966 | Festivais, viagens e prêmios | Convite permanente |
| 6. Horário Nobre | Nova York, 1999 | Séries: piloto, canal, temporada e renovação | Antena ligada |
| 7. Casa Cheia | São Paulo, 2027 | Selo, diretoria e casas rivais | Bênção do Aurora |

Cada lata tem objetivos principais, que a fecham, e dois de bônus: uma estrela por fechar e uma por bônus. Fechar dá a herança, uma vantagem pequena que a pessoa pode ligar nas carreiras livres, e pendura na cabine o cartaz do filme que ela fez. O prazo é folgado: o robô fecha cada lata com menos de 85% dele. Perder o prazo não pune; a fita "enrosca" e a lata recomeça. Com as sete fechadas, o Aurora reabre.

A história é contada em sessões de cinejornal: pintura em tela larga, legenda datilografada e a fala do Nicanor ou da Lia. Dá para pular e para rever na cabine.

O mesmo motor de objetivos guia o primeiro filme de quem prefere a carreira livre, sem prazo e sem prêmio. O manual "Como jogar" fica no menu e na pausa.

Quem cria a carreira escolhe as regras da casa: Matinê, Sessão das oito, Sessão da meia-noite ou Ensaio livre, e pode mexer em cada ajuste (dinheiro de abertura, prestígio, departamentos, paciência do banco, imprevistos, fatia das salas, custo da estrutura e humor da crítica). A Sessão das oito é o jogo de sempre.

Os lugares do estúdio passam a cinco grupos, na ordem em que um filme anda: Estúdio, Gente, Criar, Lançar e Mundo.

## 1.3 · Um mercado vivo e uma casa com cara própria

A partida começa em Los Angeles, a menos que o jogador escolha ou sorteie outra cidade. Seis casas rivais nascem com ela: o tubarão, a esteta, a linha de montagem, o garimpo, a herdeira e a que copia. Cada uma tem chefe, cofre, filmes em produção e memória do que o jogador fez. Elas marcam datas, disputam roteiros e intérpretes, propõem sociedade, aceitam apostas e podem falir. Rixa e respeito mudam os lances seguintes. A tela de rivais mostra o mercado da semana, o ranking, o calendário de todos e o placar das disputas.

O jogador pode dar um manifesto ao estúdio. O selo ganha fãs quando os filmes têm a cara prometida e perde quando não têm. Fãs pesam mais nas estreias pequenas. Ele também compra filmes prontos em festival, mantém diretores da casa e vende produtos.

Um filme encerrado pode virar franquia: sequência, capítulo final, prelúdio, spin-off, volta depois de anos, encontro de sagas, recomeço ou refilmagem. A saga guarda força e cansaço. Prometer uma trilogia anima agora e cobra depois.

As notas têm duas medidas: a parcela de críticas favoráveis e a parcela do público que gostou. As críticas chegam em semanas, não todas na estreia. Filmes reais mostram só números, sem frase inventada.

A sala divide o ingresso com o distribuidor em parte decrescente, a janela até a casa muda com a época e as plataformas compram por preço ou por exclusividade. Na era dos estúdios a fatia da casa é maior, porque não havia outra janela. No Brasil a cota de tela favorece o filme nacional entre 1946 e 1990.

A assistente lê o estado da casa, ordena o que é urgente, executa quando o jogador pede e cuida de áreas inteiras quando ele deixa. Tudo o que faz fica no diário dela.

Crianças e adolescentes são sempre personagens inventados. Trabalham com horário, responsável e escola. Romance, escândalo, assédio, favores e temas adultos só existem para quem já fez 18 anos.

## 1.2 · Corpo, figurino e efeitos de cena

O intérprete tem uma estrutura física que o acompanha ao longo da carreira. Além de altura, peso, musculatura e envelhecimento, o desenho leva em conta a largura dos ombros, o volume do tórax, a cintura, os quadris e as pernas. O provador ilustra os trajes em corpo inteiro, com seis combinações de cores e cinco alternativas de calçado além do original. Os tecidos, os acessórios e as peças são desenhados pelo motor 2D do jogo.

O jogador escolhe entre Natural, Mais leve, Resistência, Força, Mais volume e Potência para cada papel de um adulto fictício. O corpo muda a cada semana da pré-produção. O jogador decide se o intérprete conserva o novo porte depois da filmagem ou retorna ao habitual em 40 semanas ou dois anos. O envelhecimento continua nos três casos. Cancelar a produção inicia o retorno a partir do ponto alcançado. O retrato do papel fica registrado com a idade e o porte da época. O plano de preparação faz parte do histórico profissional.

O corte permite um evento visual e uma camada de clima por cena. No modo automático, o gênero e o momento dramático orientam a escolha de efeitos. O editor oferece aparição, fantasma, espírito de luz, sangue, gore de criatura, super-herói, portal, explosão, descarga elétrica e nudez artística. Os planos de ação especiais são inserções ilustradas originais. O usuário pode acrescentar chuva, cinzas, vagalumes, neve ou tempestade. O filme conta a história em uma sessão condensada, com duração diferente da metragem comercial simulada.

Sangue requer classificação 16 ou 18. Gore de criatura e nudez artística exigem classificação 18 e a opção de temas adultos. A cena de nudez mostra de costas uma figura adulta fictícia desenhada junto ao lago. Essas duas inserções dependem de escolha explícita para cada montagem. O trailer automático as omite. Durante a reprodução é possível suavizar os efeitos.

## 1.1 · O elenco dentro e fora de cena

**Identidade.** A semente de cada artista fictício orienta a anatomia do rosto e as proporções corporais. As camadas do desenho 2D respondem à idade, à expressão, à luz e ao ponto de vista. A prova no Camarim permite comparar o mesmo rosto em três idades, sem avançar o calendário. O jogo desenha os intérpretes diretamente, sem retratos gerados por IA.

**Carreira.** A companhia inicial reúne 24 intérpretes. Quem já trabalhou pode trazer um histórico fictício compatível com a época, com filmes, séries e papéis. A crítica e a recepção popular afetam indicadores distintos do artista e o valor da negociação. A ficha reúne também indicações, vitórias e uma cronologia. O memorial preserva o legado. A mortalidade simulada se restringe aos artistas fictícios elegíveis e poupa o fundador e os que estão em produção. Para o elenco histórico, o calendário respeita o ano registrado.

**Conversa.** O jogador escuta ambições, conversa sobre papéis e decide que compromisso pode assumir. Uma promessa vale por 16 semanas para entrar no elenco e por 26 para protagonizar. O início de um filme ou piloto com o papel combinado cumpre a promessa. Uma simples reserva de agenda é insuficiente. A relação e o histórico guardam as consequências.

**Exibição.** A interpretação articula ombros, cotovelos, mãos, cabeça e tronco. A expressão acompanha as falas e a escuta. A cobertura automática intercala reações e detalhes na cena. Em Montagem, o jogador pode manter os planos originais. O trailer reaproveita trechos da obra e preserva a revelação.

## 1.0 · A vida fora do próprio estúdio

**Convites.** Uma agência apresenta trabalho de atuação ou produção executiva. É possível pedir mais dinheiro, negociar bônus, adiar a rodagem ou rejeitar. Um papel concorre com o tempo necessário ao próprio projeto. O método escolhido altera a avaliação e os contatos. A entrega paga o profissional e a estreia liquida o bônus se a meta for alcançada. Uma extensão do set procura outra janela livre sem empurrar o contrato seguinte. A ficha dos trabalhos externos registra o crédito pessoal, a nota e o valor recebido. Essas obras usam uma simulação resumida, sem renda de salas.

**A produtora que ficou para trás.** Ao mudar de empresa, a casa anterior recebe seu catálogo e mantém o histórico que a levou a escolher novos projetos. Pode retomar uma franquia, contratar equipes, financiar filmes, mudar datas para evitar a concorrência e disputar sessões e prêmios. A transferência separa contas mesmo com nomes iguais. A nova empresa não pode explorar direitos que ficaram com a antiga.

**Uma segunda estreia.** F2 abre a coleção pessoal. O jogador pode deixar notas e voltar à obra pela ficha de cada intérprete. Uma exibição de repertório usa salas culturais separadas do circuito de estreia. Cinema de bairro, mostra regional e circuito nacional oferecem 420, 4.440 e 32.200 lugares por programação. A sessão popular privilegia a nota do público, o debate privilegia a crítica e a sessão restaurada exige a nova cópia. A previsão considera a história local, aniversários, prêmios e o pessoal de imprensa e distribuição. Os ingressos da reprise não alteram a curva original. O caixa registra o resultado após participações.

**Distribuição.** Muitas estreias internacionais em 52 semanas consomem a capacidade de distribuição da casa. Espaçar estreias, negociar uma pré-venda local, estabelecer parceiros ou filiais e contratar uma chefia ajudam em mercados diferentes. Estreias domésticas de baixo orçamento têm incentivo de proximidade para independentes em circuitos limitados ou itinerantes. O efeito é de procura, sem garantia de lucro.

**Direção de arte.** A prancheta permite comparar estudos de cinema e TV no cartaz do próprio filme. A correção de título respeita os elementos bloqueados e permite comparar a leitura antes de aplicar. Nas 24 provas com semente 741, as regras detectaram 20 problemas de leitura antes do ajuste e nenhum depois. O teste é geométrico e de contraste.

## A carreira do fundador

O jogador é uma pessoa que pode continuar a trabalhar depois de deixar de controlar uma empresa. Sua primeira escolha é onde colocar o tempo e o dinheiro. Um salário reduz a reserva da produtora e vira renda pessoal. Uma participação altera dividendos e votos. A sede, a residência, a origem do artista, a língua da obra e o país de estreia são campos separados. Mudar a sede ou abrir uma filial altera os custos e a rede de distribuição.

**Primeira hora.** A sala alugada pode ficar sem nenhum projeto. Há 14 funções na seleção. O mesmo roteiro pode ser apresentado aos finalistas, com nova pergunta sobre uma redução de 20% no orçamento. A mesa compara três planos antes do compromisso e conserva os rascunhos. No ensaio com semente 713, contratar desenvolvimento reduziu o prazo do tratamento de quatro para duas semanas. Contratar produção fez a preparação começar mais cedo. A consulta a uma proposta não muda a data nem consome dinheiro.

**Produzir e atuar.** Uma mesma identidade pode assinar roteiro, produção e atuação. Um papel reserva agenda até a montagem. O cachê do longa vai ao patrimônio ao fim da filmagem. O jogador pode abrir mão do valor ou receber metade. Uma série registra produção e personagem por temporada. Assumir a atuação e a produção reserva uma única agenda e acrescenta uma ou duas semanas conforme o papel. O jogador vê o reflexo dessas decisões na filmografia.

**A obra.** Na sala de elenco, a leitura em dupla complementa o relatório de olheiro. A posição da câmera, o objeto relevante, o ritmo e as reações são preservados nas tomadas. Uma montagem pode entregar uma pista cedo ou perder a preparação do desfecho. A cópia de exibição retém o corte, os capítulos e a identidade da época. É possível restaurá-la cinco anos depois sem substituir o original. As campanhas selecionam material liberado. A promessa afeta a adesão. O ateliê admite revisões e bloqueios. Cartazes históricos recebem direção visual de uma biblioteca de 512 estudos, complementada por desenho procedural e pelo título.

**Público e memória.** A grade semanal distribui sessões por território, com concorrência, preço, horário, ocupação e retorno dos espectadores. O lançamento amplo inclui cópias e entrega internacional. Uma campanha local de pequeno orçamento ganha concentração. Os créditos de uma estreia, os números semanais e as escolhas da partida alimentam o anuário e a investigação. A temporada de um rival a partir de 2027 tem renda construída semana a semana. O arquivo histórico e a linha alternativa da partida permanecem distinguíveis.

**Equilíbrio observado.** Uma carreira automatizada de 2012 a 2042 no Brasil lançou 163 filmes. A dos EUA, de 2027 a 2057, lançou 114. A parcela de filmes encerrados com lucro foi de 88% e 57%, respectivamente. São portes e épocas diferentes, com uma única semente por cenário. A seleção do robô ainda favorece franquias e excesso de caixa no fim de algumas partidas. Ver [medições](DESEMPENHO.md), [cobertura](COBERTURA.md) e [handoff](HANDOFF.md).

## Desenho original da versão 0.1 e metas históricas


## 1. A ideia

Você comanda um estúdio. Compra ou encomenda roteiros, convence gente de verdade do cinema mundial a
entrar no filme, decide onde gastar, enfrenta os imprevistos e escolhe o dia da estreia. O mercado não
espera: oito estúdios rivais disputam os mesmos nomes, as mesmas datas e os mesmos prêmios.

A fantasia é a conversa de bar sobre cinema: "e se esse diretor filmasse terror com aquela atriz?".
O jogo leva a pergunta a sério e responde com crítica, público e bilheteria.

### Pilares

1. **Gente de verdade no centro.** O elenco é o coração do jogo. Cada nome tem ficha, história e um motivo
   para dizer sim ou não.
2. **Toda decisão custa alguma coisa.** Dinheiro, tempo, qualidade ou relação. Não há botão de "melhorar".
3. **O resultado se explica.** Depois da estreia, o jogador vê quanto pesaram roteiro, direção, elenco e produção.
4. **O mundo anda sozinho.** Rivais lançam, modas mudam, carreiras sobem e caem, com ou sem você.
5. **Conteúdo é dado.** Mais atores, eventos ou gêneros entram por arquivo, sem mexer em código.

### Referências e espaço no mercado

*The Movies* ainda é a comparação que os jogadores fazem. No resumo de avaliações de *Movies Tycoon*, as
queixas são profundidade menor que a de *The Movies*, interface confusa e acabamento. *Studio Sim* (lançado
em novembro de 2026 na Steam) aposta em cinema e TV nos anos 1980, com banco de dados que a comunidade
edita. O espaço do Filmdom é o cinema mundial de hoje, com Brasil, Índia, Coreia e Nigéria ao lado de
Hollywood, negociação legível e interface limpa em português.

## 2. O ciclo

| Escala | O que o jogador faz |
|---|---|
| Uma semana | Resolve um imprevisto, avança um filme, lê o mercado |
| Um filme (8 a 14 meses) | Roteiro, elenco, verba, produção, teste, campanha, estreia, venda dos direitos |
| Um ano | Equilibra dois ou três filmes, temporada de prêmios, investe em departamentos |
| Uma partida | Sai de produtora pequena a estúdio que vence o Prêmio Lumen e passa de US$ 1 bilhão |

Perde quem fica 16 semanas seguidas com o caixa negativo. Não há final obrigatório.

## 3. Sistemas

### 3.1 Pessoas

Dados fixos: nome, nascimento, país, biografia, filmes marcantes, prêmios. O retrato é sempre desenhado.

Atributos de atuação (1 a 99): atuação, carisma, versatilidade, humor, preparo físico, voz. De direção:
visão, direção de elenco, ritmo, técnica, apelo de público. Todos têm afinidade com cada um dos 12 gêneros.

Estado que muda na partida: fama, relação com o seu estúdio, agenda, prêmios e filmes feitos no jogo.

- **Fama** sobe com sucesso e boa crítica, e fica mais difícil de subir perto do topo.
- **Cachê base** cresce em curva: fama 70 custa perto de US$ 2 milhões; fama 95, US$ 20 milhões.
- **Aposentadoria** pode acontecer depois dos 80. O jogo não simula morte, doença, crime, vício ou
  escândalo de gente real. Conflitos de produção são profissionais e sem culpado.
- **Novatos fictícios** chegam todo ano e renovam o mercado. A ficha avisa que foram criados pelo jogo.

### 3.2 Roteiros

Gênero, segundo gênero, tema, enredo, papéis com perfil e idade, originalidade e apelo comercial. A
qualidade verdadeira fica escondida: a equipe entrega uma **leitura** com margem de erro, que diminui com
o departamento. Dá para comprar pronto, encomendar com a sua ideia, reescrever até três vezes ou
continuar uma franquia. Tema e gênero combinam, são neutros ou brigam.

### 3.3 Negociação

O interesse vai de 0 a 100 e soma roteiro, afinidade com o gênero, prestígio do estúdio diante da fama da
pessoa, tamanho do papel, quem dirige e relação. Os motivos aparecem escritos. Abaixo de 24 não há conversa.
O jogador oferece cachê e percentual da receita, com três tentativas. Oferta ofensiva queima tentativa e relação.

### 3.4 Produção

Pré-produção, filmagem e pós têm prazo conforme o orçamento, e o gasto sai semana a semana. A verba se
divide entre cenários, efeitos, fotografia, música e ação, e cada gênero tem o seu ideal. Imprevistos param
o relógio e pedem escolha. O dinheiro tem retorno decrescente: drama barato pode ser ótimo, fantasia barata aparece na tela.

**Nota do filme** = roteiro 33%, direção 25%, elenco 24%, produção 18%, mais química do par principal,
decisões e acaso. A curva final abre as pontas, para existirem o desastre e o clássico. Dela saem crítica
(puxada por originalidade) e público (puxado por apelo comercial).

### 3.5 Lançamento e bilheteria

Sessão de teste dá uma estimativa e permite uma refilmagem. A campanha tem quatro canais, com rendimento por
gênero. São três circuitos: limitado, amplo e massivo.

Abertura = alcance do gênero × escala do orçamento × apelo × elenco × franquia × moda do gênero × conhecimento
× temporada ÷ concorrência. A cada semana a retenção depende do boca a boca. A renda se divide em cinco regiões,
e um nome vende mais na sua. O estúdio fica com 25% a 52% do ingresso, conforme a região. Depois das salas há
três caminhos: exclusividade em streaming (menos, na hora), aluguel e TV, ou catálogo próprio (mais, em três anos).

### 3.6 Estúdio, rivais e prêmios

Cinco departamentos de nível 1 a 5, crédito bancário limitado pelo prestígio e despesa fixa semanal. Os rivais têm
caixa, prestígio, gêneros preferidos e usam as mesmas regras de elenco, produção e bilheteria. O **Prêmio
Lumen** é fictício: indica na semana 8, premia na 11, em seis categorias, e aceita campanha.

## 4. Equilíbrio

Um robô de decisões medianas joga partidas inteiras (`bash tools/dev.sh balanco`). Alvos e medida de 28/12/2026,
com seis partidas de oito anos por início:

| Início | Alvo de filmes com lucro | Medido | Retorno mediano | Falências |
|---|---|---|---|---|
| Independente | 35% a 45% | 39% | 0,84 | 1 de 6 |
| Médio | 50% a 65% | 56% | 1,04 | 0 de 6 |
| Grande | até 70% | 80% | 1,45 | 0 de 6 |

O grande estúdio ainda está fácil demais e é o próximo ajuste.

## 5. Interface

Barra do topo com data, caixa, prestígio e avanço do tempo. Sete telas no menu, também nas teclas 1 a 7. Barra de
espaço avança uma semana. Vinho na moldura, amarelo só no comando principal, cor livre para cartazes e fotos.
Cartazes são tipográficos e gerados por gênero; nunca montam rosto de gente real em cena.

### Objetos em vez de painéis (1.5 e 1.6)

Cada lugar é um objeto do estúdio: a mesa da presidência, o quadro de cortiça com a folha do ano, o álbum da carreira, o prédio em corte, o passaporte. A pintura vem em branco e o jogo escreve nela. Amarelo aparece só no comando principal. Quem está longe de acontecer fica em sépia; o que aconteceu ganha cor e medalha.

O corpo recebe a mesma luz do rosto (1.7): roupa com volume, dobra e material, mãos que tocam o bolso, a cintura e o queixo.

O filme parece filme (1.8): o cenário tem espessura, lâmpadas que iluminam e fundo fora de foco; o ator se move como um corpo só, respira, gesticula e troca de semblante; a câmera e a película são da época. No lote, a sombra acompanha o sol e um prédio escurece o vizinho.

Todo retrato é uma foto de sessão: a pessoa tem giro, luz, fundo e semblante próprios, sempre iguais de uma tela para outra. Gente real descrita na base nunca recebe pinta, cicatriz ou covinha sorteada.

### Personagem, marca e fama (1.4)

- **Personagem principal**: 12 modelos, cabelo, barba, chapéu, óculos, marcas, maquiagem, roupa e cores livres, foto de perfil e até dois jeitos de ser, que mexem de leve nas competências. O visual muda no meio da carreira.
- **Marca do estúdio**: símbolo, moldura, letra, arranjo, material, fundo, entrada, efeitos e som. Abre trailers e filmes; o que já estreou guarda a marca da época. Sorteio com cadeado por grupo.
- **Estrelato**: gente inventada nasce desconhecida, sobe e desce uma escada de fama conforme os filmes e pode receber um plano de fama.
- **Atalhos**: em cada tela, botões que fazem a tarefa inteira (contratar a equipe, comprar e produzir, montar campanha), sempre com o preço à vista.

## 6. Dados e direitos

- Fatos e identificação: Wikidata (CC0). Textos: Wikipédia em português (CC BY-SA), com crédito na ficha.
- Sem fotografias: todas as pessoas são desenhadas pelo motor 2D, em cores: famosos têm ficha descrita um a um, os demais usam traços aproximados pelos registros. O arquivo guarda só traços de desenho, nunca etnia.
- Atributos são notas de jogo calculadas por regra, sem pretensão de julgar a pessoa.
- **Antes de vender o jogo**: desenhar alguém não é ter autorização de imagem. Usar nome e rosto de gente real num produto
  comercial pede consulta jurídica. O plano B é técnico e simples: trocar `data/gente.json` por um elenco fictício e
  deixar o real como pacote da comunidade.

## 7. Caminho

**0.1 (feito)**: ciclo completo, 261 atores e 65 diretores, 12 gêneros, 14 temas, 10 imprevistos, 8 rivais, prêmios,
franquias, streaming, salvamento automático, testes e executável de Windows.

**0.2, elenco do mundo**: coleta da Wikimedia com biografias, meta de mais de 1.000 pessoas; busca por país;
favoritos; comparação lado a lado.

**0.3, profundidade**: roteiristas, compositores e fotografia como pessoas contratáveis; contratos de vários filmes;
química entre elencos que já trabalharam juntos; 40 imprevistos; festivais com venda de direitos.

**0.4, mundo**: animação e documentário; streaming próprio; compra de rivais; coproduções por país; ajuste do grande estúdio.

**0.5, acabamento**: tutorial, som e música, tela cheia e escala de interface, várias partidas salvas, conquistas.

**1.0**: equilíbrio fino, textos variados, editor de banco de dados para a comunidade.
