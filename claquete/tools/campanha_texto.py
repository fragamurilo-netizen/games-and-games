#!/usr/bin/env python3
"""Escreve data/campanha.json a partir do texto abaixo. Edite aqui e rode: python3 tools/campanha_texto.py
Cada lata: onde e quando, a casa, o que já vem andando (preparo), os objetivos e as duas sessões (abre e fecha).
Um quadro de sessão é [pintura de assets/vida, texto, quem fala]. Quem fala: "" narração, "nicanor", "lia"."""
import json, os

def obj(id, tipo, txt, dica, lugar="", aba="", **mais):
    d = {"id": id, "tipo": tipo, "txt": txt, "dica": dica}
    if lugar: d["lugar"] = lugar
    if aba: d["aba"] = aba
    d.update(mais)
    return d

def q(arte, txt, quem=""):
    return {"arte": arte, "txt": txt, "quem": quem}

PRIMEIRO_FILME = [
    obj("roteiros", "evento", "Entre na Casa dos roteiros", "Todo filme começa por uma história. Abra Criar e escolha Roteiros.", "roteiros", chave="visita:roteiros"),
    obj("compra", "compra", "Compre um roteiro", "Em À venda, cada texto traz a leitura da casa e o preço. Roteiro melhor custa mais e rende crítica. Escolha um e compre.", "roteiros", "venda", botao=["Comprar por"]),
    obj("equipe", "equipe", "Monte a equipe e o elenco", "Em Meus filmes, cada cargo vazio trava a produção. O botão de contratar todo mundo propõe um nome para cada vaga. Ninguém recebe antes do sinal verde.", "filmes", botao=["Contratar todo mundo", "Contratar todos"]),
    obj("sinal", "sinal", "Dê o sinal verde", "Com todos contratados, o botão Dar sinal verde fica aceso na mesa do filme. Dali em diante o dinheiro sai toda semana.", "filmes", botao=["Dar sinal verde"]),
    obj("tempo", "tempo", "Solte o tempo", "O relógio fica parado até você mandar. Avançar corre até acontecer algo que peça a sua atenção.", botao=["@tempo"]),
    obj("pronto", "pronto", "Leve o filme até o fim da pós-produção", "São três fases: pré-produção, filmagem e pós. Quando o set tem um imprevisto, o tempo para e a decisão vem para a sua mesa, com o preço de cada saída.", botao=["@tempo"]),
    obj("data", "data", "Marque a estreia", "Em Bilheteria, escolha a data, o tamanho do circuito e a campanha. A previsão muda a cada escolha: olhe antes de confirmar.", "mercado", "estreias", botao=["Marcar estreia", "Marcar a estreia"]),
    obj("estreia", "estreia", "Estreie o filme", "Solte o tempo até a noite de estreia. Depois, a renda entra semana a semana enquanto o filme estiver em cartaz.", botao=["@tempo"]),
]

DADOS = {
    "titulo": "Sete Latas",
    "frase": "Sete filmes pela metade, em sete épocas. Termine todos e o Cine Aurora abre de novo.",
    "abertura": [
        q("q_fachada", "O Cine Aurora fechou numa terça-feira, sem aviso na porta. Quarenta anos de sessão dupla e, de um dia para o outro, só a marquise sem letras."),
        q("heranca", "Uma semana depois chegou um envelope com o seu nome. Dentro, uma chave e um bilhete escrito à mão: \"A cabine agora é sua. Procure o Nicanor.\""),
        q("q_cabine", "Cinquenta e um anos passando filme nesta cabine. A dona Aurora produziu, quebrou e levantou três vezes. Antes de ir embora, deixou uma coisa para quem viesse depois.", "nicanor"),
        q("q_latas", "Sete latas sem rótulo. Cada uma guarda o começo de um filme que alguém, em algum canto do mundo, não conseguiu terminar.", "nicanor"),
        q("q_feixe", "O projetor desta casa tem um defeito antigo: quem fica na frente da luz entra na história. Termine as sete e o Aurora abre de novo. Eu seguro o foco.", "nicanor"),
    ],
    "final": [
        q("q_latas", "Sete latas, sete rótulos. Fazia trinta anos que essa prateleira não ficava completa.", "nicanor"),
        q("multidao", "A notícia correu o bairro antes de a tinta da marquise secar. Na sexta, a fila dobrava a esquina."),
        q("q_reabre", "O Cine Aurora reabriu com uma mostra de sete filmes. Todos produzidos por você, cada um numa época, cada um com um pedaço do ofício."),
        q("premio", "A dona Aurora dizia que cinema é uma coisa que se aprende fazendo o próximo. Agora a casa é sua. O próximo filme também.", "nicanor"),
    ],
    "guia": {
        "id": "guia", "titulo": "O primeiro filme", "em_ordem": True, "objetivos": PRIMEIRO_FILME,
    },
    "latas": [
        {
            "id": "rolo", "titulo": "O Primeiro Rolo", "sub": "Um filme inteiro, do roteiro à estreia.",
            "cidade": "rio", "ano": 1958, "casa": "Lapa Filmes", "quem": "Dinorá Pacheco", "pronomes": "ela/dela", "porte": "independente", "semente": 1958,
            "lema": "Do bairro para o mundo", "editorial": "Comédias de bairro com música",
            "historia": "Saiu do balcão da loja do pai com as economias de seis anos e a certeza de um filme.",
            "regras": {"caixa": 150, "banco": 32, "imprevistos": 50, "custos": 50},
            "prazo": 96, "heranca": "caderno", "arte": "primeiro", "em_ordem": True,
            "sistemas": ["Roteiros", "Elenco e equipe", "Meus filmes", "O relógio", "Bilheteria"],
            "abre": [
                q("q_rio", "Rio de Janeiro, 1958. O Brasil acaba de ganhar a Copa e todo mundo quer se ver na tela. Dinorá Pacheco aluga uma sala em cima de uma alfaiataria, na Lapa, e pendura a placa: Lapa Filmes."),
                q("caderno", "As economias dão para um filme. Um só. Se der errado, ela volta para o balcão da loja do pai."),
                q("primeiro", "Eu sou a Lia, produtora da casa em qualquer época. Hoje você faz um filme do começo ao fim e eu vou do seu lado: roteiro, equipe, sinal verde e estreia.", "lia"),
            ],
            "fecha": [
                q("porta", "O filme da Lapa Filmes entrou em cartaz numa sala de bairro. No sábado, a dona da alfaiataria fechou mais cedo para pegar a sessão das quatro."),
                q("q_rotulo", "Primeira lata com rótulo. O caminho inteiro de um filme você já sabe: história, gente, sinal verde, estreia. As outras seis são sobre fazer cada parte melhor.", "nicanor"),
            ],
            "objetivos": PRIMEIRO_FILME + [
                obj("critica", "critica", "Crítica 55 ou mais", "A nota da crítica sai na estreia. Roteiro bem lido, direção de talento e verba perto do que a história pede ajudam.", alvo=55, bonus=True),
                obj("renda", "renda", "Bilheteria maior que o custo do filme", "Filme barato em circuito do tamanho certo se paga. A renda soma semana a semana até o filme sair de cartaz.", "mercado", alvo=1.0, bonus=True),
            ],
        },
        {
            "id": "set", "titulo": "Silêncio no Set", "sub": "Filmagem, imprevistos e a mesa de montagem.",
            "cidade": "la", "ano": 1947, "casa": "Meridian Pictures", "quem": "Evelyn Marsh", "pronomes": "ela/dela", "porte": "medio", "semente": 1947,
            "lema": "Grandes emoções, sempre", "editorial": "Dramas de estúdio com estrela no cartaz",
            "historia": "Herdou o cargo do chefe na véspera da filmagem mais cara do ano.",
            "regras": {"imprevistos": 200, "banco": 32},
            "preparo": [{"o": "filme", "ate": "pre"}],
            "prazo": 70, "heranca": "seguro", "arte": "m_mais_uma",
            "sistemas": ["O set", "Imprevistos", "Montagem", "Sessão-teste"],
            "abre": [
                q("q_la", "Los Angeles, 1947. A Meridian Pictures tem dois galpões, um contrato com os cinemas do centro e um filme que começa a rodar em poucas semanas."),
                q("m_mais_uma", "Evelyn Marsh assumiu a produção ontem. O elenco está contratado, o cenário está de pé e ninguém combinou com a chuva, com o astro nem com a censura."),
                q("e_corte", "Filme se faz três vezes: no papel, no set e na tesoura. Hoje você cuida das duas últimas. Quando der problema, e vai dar, o tempo para e a escolha é sua.", "lia"),
            ],
            "fecha": [
                q("e_sessao_amiga", "Na primeira sessão da Meridian, ninguém na plateia soube da chuva, do atraso nem da cena refeita. Viram um filme."),
                q("q_rotulo", "Segunda lata. Imprevisto não é azar: é a parte do orçamento que ninguém escreveu. Quem decide rápido filma mais barato.", "nicanor"),
            ],
            "objetivos": [
                obj("set", "evento", "Visite o set", "Meus filmes mostra o set em miniatura, com o elenco no cenário. O filme já está com sinal verde: solte o tempo para a pré-produção andar.", "filmes", chave="visita:filmes"),
                obj("decisoes", "decisoes", "Resolva dois imprevistos da produção", "Na filmagem e na pós, o tempo para quando algo sai do plano. Cada saída cobra em dinheiro, em semanas ou em qualidade. Leia o que cada ingresso custa antes de escolher.", alvo=2, botao=["@tempo"]),
                obj("teste", "teste", "Faça uma sessão-teste", "Com o filme na pós-produção ou pronto, abra Montagem, Ritmo e teste. A plateia responde por grupo e aponta a cena que incomodou.", "montagem", "ritmo", botao=["Fazer sessão-teste", "Fazer uma sessão-teste"]),
                obj("corte", "corte", "Escolha o final na montagem", "Na mesa de Montagem ficam o ritmo, a duração e o final. Final feliz agrada a plateia, final aberto agrada a crítica. A sessão-teste ajuda a decidir.", "montagem", "corte"),
                obj("estreia", "estreia", "Estreie o filme", "Marque a data em Bilheteria e solte o tempo. A Lia pode planejar a estreia por você, se preferir.", "mercado", "estreias", botao=["Marcar estreia", "Marcar a estreia"]),
                obj("critica", "critica", "Crítica 62 ou mais", "Cena refeita com outra abordagem e montagem no ritmo do gênero sobem a nota.", alvo=62, bonus=True),
                obj("publico", "publico", "Público 66 ou mais", "A plateia perdoa menos o filme longo e o final sem resposta. Ouça a sessão-teste.", alvo=66, bonus=True),
            ],
        },
        {
            "id": "fila", "titulo": "A Fila na Porta", "sub": "Capa, trailer, data de estreia e bilheteria.",
            "cidade": "hongkong", "ano": 1978, "casa": "Lanterna Dourada", "quem": "Lau Mei-ling", "pronomes": "ela/dela", "porte": "medio", "semente": 1978,
            "lema": "Feito para a tela grande", "editorial": "Ação e aventura para a sala cheia",
            "historia": "Vendia ingresso na porta. Sabe de cor o que faz alguém parar na calçada.",
            "regras": {"banco": 32},
            "preparo": [{"o": "filme", "ate": "pronto", "por": "comercial", "generos": ["acao", "aventura", "policial", "comedia"]}],
            "prazo": 60, "heranca": "cartazista", "arte": "c_cartaz",
            "sistemas": ["Ateliê de capas", "Trailer", "Data de estreia", "Bilheteria", "Depois das salas"],
            "abre": [
                q("q_hk", "Hong Kong, 1978. A rua Nathan tem um cinema por quarteirão e um cartaz novo por semana. A Lanterna Dourada terminou um filme e ninguém sabe que ele existe."),
                q("c_cartaz", "Lau Mei-ling vendia ingresso antes de produzir. Ela sabe que a fila se forma na calçada, olhando a capa, três semanas antes da estreia."),
                q("r_data", "O filme está pronto, e filme na lata não paga aluguel. Capa, trailer, data, circuito e campanha: é isso que põe gente na porta.", "lia"),
            ],
            "fecha": [
                q("multidao", "Na segunda semana, o gerente do cinema da rua Nathan pendurou a placa que todo produtor quer ler: lotado."),
                q("q_rotulo", "Terceira lata. Filme bom que ninguém vê é só um segredo caro. Agora você sabe fazer barulho.", "nicanor"),
            ],
            "objetivos": [
                obj("capa", "capa", "Chegue a uma capa de nota 70", "No Ateliê de capas, o gerador tira provas de várias escolas. Compare as notas, escolha a melhor e aplique no filme.", "atelie", alvo=70),
                obj("trailer", "trailer", "Publique um trailer", "Em Montagem, Trailer: escolha o jeito de montar e quanto da história entregar. Trailer publicado antes da data aumenta a procura.", "montagem", "trailer"),
                obj("data", "data", "Marque a estreia", "Em Bilheteria, cada semana do calendário tem um público diferente e rivais diferentes. Circuito grande pede campanha grande.", "mercado", "estreias", botao=["Marcar estreia", "Marcar a estreia"]),
                obj("estreia", "estreia", "Estreie o filme", "Solte o tempo até a noite de estreia.", botao=["@tempo"]),
                obj("renda", "renda", "Faça a bilheteria passar do custo", "A renda da primeira semana depende da procura. Das outras, do boca a boca. Acompanhe em Bilheteria.", alvo=1.0, botao=["@tempo"]),
                obj("renda2", "renda", "Bilheteria de duas vezes o custo", "Data sem rival do mesmo gênero e campanha nos canais certos fazem a diferença.", alvo=2.0, bonus=True),
                obj("janela", "janela", "Venda o filme para depois das salas", "Quando o filme sai de cartaz, chegam as propostas das janelas da época: reprise, televisão, vídeo. Compare o que cada uma paga.", bonus=True),
            ],
        },
        {
            "id": "faro", "titulo": "Eu Vi Primeiro", "sub": "Olheiros, teste de câmera e contrato de revelação.",
            "cidade": "roma", "ano": 1955, "casa": "Aventino Film", "quem": "Carla Benedetti", "pronomes": "ela/dela", "porte": "medio", "semente": 1955,
            "lema": "Todo mundo tem um filme", "editorial": "Revelar talentos locais",
            "historia": "Achou o protagonista do primeiro filme num teatro de paróquia.",
            "regras": {"banco": 32, "prestigio": 20},
            "preparo": [{"o": "olheiro"}],
            "prazo": 90, "heranca": "faro", "arte": "revelar",
            "sistemas": ["Casa de talentos", "Caderno de relatórios", "Teste de câmera", "Contrato de revelação", "Estrelato"],
            "abre": [
                q("q_roma", "Roma, 1955. Os estúdios cobram caro e as estrelas, mais ainda. A Aventino Film não tem como pagar um nome de cartaz."),
                q("estrada", "Carla Benedetti resolveu de outro jeito: se não dá para contratar a estrela, a casa encontra a pessoa antes de ela virar uma."),
                q("d_teste", "Olheiro viaja, assiste e escreve. O relatório sempre vem com margem de erro. O teste de câmera diminui a dúvida e o contrato segura quem é bom antes da fama.", "lia"),
            ],
            "fecha": [
                q("revelar", "O nome que ninguém conhecia subiu no cartaz da Aventino. Em dois anos, os estúdios grandes estariam ligando para pedir emprestado."),
                q("q_rotulo", "Quarta lata. Estrela cara qualquer um contrata. Achar antes é outro ofício, e agora ele é seu.", "nicanor"),
            ],
            "objetivos": [
                obj("olheiro", "olheiro", "Mande um olheiro viajar", "Em Talentos, no Mapa das buscas, escolha o país, onde procurar e por quanto tempo. Olheiro parado é salário sem retorno.", "olheiros", "buscas", botao=["Mandar"]),
                obj("relatorio", "relatorio", "Receba o primeiro relatório", "Solte o tempo. Os relatórios chegam ao Caderno de talentos com a nota prevista e a margem de erro de quem viu.", botao=["@tempo"]),
                obj("teste_camera", "teste_camera", "Faça um teste de câmera", "No Caderno de talentos, o teste de câmera custa pouco e encolhe a margem do relatório. É o que separa palpite de aposta.", "olheiros", "caderno", botao=["Teste de câmera"]),
                obj("revelacao", "revelacao", "Assine um contrato de revelação", "Proponha anos de casa e salário. Quem ainda não tem fama costuma aceitar a primeira chance. Não demore: os rivais também leem jornal.", "olheiros", "caderno", botao=["Assinar"]),
                obj("cria_no_filme", "cria_no_filme", "Dê um papel à revelação num filme com sinal verde", "Compre um roteiro, escale a pessoa da casa num papel e dê o sinal verde. Gente da casa tem cachê combinado em contrato.", "filmes"),
                obj("revelacao2", "revelacao", "Tenha duas revelações na casa", "Mais olheiros e mais países aumentam a chance de um achado.", "olheiros", alvo=2, bonus=True),
                obj("cria_estreou", "cria_estreou", "Estreie um filme com a revelação no elenco", "A fama de quem é da casa sobe a cada estreia. Em Estrelato dá para acompanhar a subida.", "estrelato", bonus=True),
            ],
        },
        {
            "id": "tapete", "titulo": "Tapete Vermelho", "sub": "Festivais, comitiva e temporada de prêmios.",
            "cidade": "paris", "ano": 1966, "casa": "Les Films du Quai", "quem": "Hélène Aubry", "pronomes": "ela/dela", "porte": "medio", "semente": 1966,
            "lema": "Sem final fácil", "editorial": "Cinema de autor com orçamento curto", "selo": "autor",
            "historia": "Programou cineclube por dez anos antes de produzir o primeiro filme.",
            "regras": {"banco": 32, "prestigio": 20, "critica": 6},
            "preparo": [{"o": "filme", "ate": "pronto", "generos": ["drama", "romance", "historico"]}],
            "prazo": 80, "heranca": "convite", "arte": "palma",
            "sistemas": ["Festivais", "Comitiva e viagens", "Sala de prêmios", "Temporada"],
            "abre": [
                q("q_paris", "Paris, 1966. A Les Films du Quai faz filme pequeno, de sala pequena. Hélène Aubry acaba de terminar o melhor que a casa já fez."),
                q("viagem", "Filme pequeno não tem dinheiro para campanha. Tem outro caminho: uma sala de festival, um júri e a manchete do dia seguinte."),
                q("t_outono", "Festival grande quer ser a primeira exibição: a inscrição vem antes da estreia. Seleção não é sorte só. Pesam a nota, o prestígio da casa e a cara de cada festival.", "lia"),
            ],
            "fecha": [
                q("palma", "A sessão acabou de pé. Na saída, três distribuidores esperavam Hélène Aubry com o cartão na mão."),
                q("q_rotulo", "Quinta lata. Prêmio não paga a conta do mês, mas abre a porta do filme seguinte.", "nicanor"),
            ],
            "objetivos": [
                obj("festival", "festival", "Inscreva o filme num festival", "Em Festivais e viagens, cada festival aberto mostra a chance de seleção. Os grandes exigem a primeira exibição: inscreva antes de marcar a estreia.", "viagens", "festivais", botao=["Inscrever"]),
                obj("comitiva", "evento", "Leve uma comitiva", "Na ficha do festival, escolha quem viaja com o filme. Direção e elenco na plateia rendem imprensa e contratos de distribuição.", "viagens", "festivais", chave="comitiva"),
                obj("selecao", "selecao", "Entre na seleção oficial", "A resposta chega algumas semanas antes do festival. Se vier um não, ainda dá para tentar outro.", botao=["@tempo"]),
                obj("estreia", "estreia", "Estreie nos cinemas", "Depois do festival, marque a estreia em Bilheteria. Filme premiado estreia com mais procura.", "mercado", "estreias", botao=["Marcar estreia", "Marcar a estreia"]),
                obj("palmas", "palmas", "Cinco minutos de aplauso na sessão", "Quem viaja com o filme muda a recepção. Comitiva maior custa mais e rende mais palmas, imprensa e contratos.", "viagens", "festivais", alvo=5, bonus=True),
                obj("critica", "critica", "Crítica 72 ou mais", "A crítica do festival sai antes da estreia e puxa a nota final.", alvo=72, bonus=True),
            ],
        },
        {
            "id": "nobre", "titulo": "Horário Nobre", "sub": "Séries: piloto, canal, audiência e renovação.",
            "cidade": "ny", "ano": 1999, "casa": "Hudson Line", "quem": "Dana Whitfield", "pronomes": "ela/dela", "porte": "medio", "semente": 1999,
            "lema": "Uma história por vez", "editorial": "Dramas de gente comum",
            "historia": "Escreveu doze pilotos que nenhum canal comprou. O décimo terceiro é dela.",
            "regras": {"banco": 32, "caixa": 150},
            "prazo": 100, "heranca": "antena", "arte": "g_vender",
            "sistemas": ["Séries", "Piloto", "Canais e contratos", "Audiência", "Renovação"],
            "abre": [
                q("q_ny", "Nova York, 1999. A televisão a cabo descobriu que a mesma pessoa volta toda semana se a história for boa. A Hudson Line quer um horário para chamar de seu."),
                q("g_vender", "Dana Whitfield tem a ideia, o elenco na cabeça e dinheiro para um piloto. Se nenhum canal comprar, a casa fecha a conta da televisão."),
                q("g_renovar", "Série é outro bicho: você grava o piloto, os canais fazem a oferta e a audiência decide, capítulo por capítulo, se existe segunda temporada.", "lia"),
            ],
            "fecha": [
                q("folhetim", "Domingo, nove da noite. Em milhares de salas, alguém pediu silêncio porque ia começar."),
                q("q_rotulo", "Sexta lata. Filme é um encontro. Série é um casamento: precisa dar certo toda semana.", "nicanor"),
            ],
            "objetivos": [
                obj("serie", "serie", "Crie uma série", "Em Séries, Criar série: gênero, formato e verba por episódio. Formato semanal custa menos por capítulo e dura mais.", "series", "criar", botao=["Criar série"]),
                obj("piloto", "piloto", "Grave o piloto", "Na ficha da série, preencha os papéis e grave o piloto. São cinco semanas, pelo custo de dois episódios.", "series", "minhas", botao=["Gravar o piloto"]),
                obj("serie_vendida", "serie_vendida", "Feche com um canal", "Piloto pronto, os canais mandam propostas: licença por episódio, alcance e o que cada um espera em troca. O tempo para até você responder.", botao=["@tempo"]),
                obj("no_ar", "no_ar", "Ponha a série no ar", "A temporada é gravada e depois exibida. A cada capítulo a audiência sobe ou desce, e dá para mexer no rumo da história.", botao=["@tempo"]),
                obj("renovada", "renovada", "Consiga a segunda temporada", "No fim da exibição, o canal decide. Audiência acima do combinado e crítica boa pesam a favor.", "series", "minhas", bonus=True),
                obj("estreia", "estreia", "Lance também um filme", "Cinema e televisão dividem o mesmo caixa e a mesma agenda de elenco. Quem equilibra os dois não depende de um só.", "roteiros", bonus=True),
            ],
        },
        {
            "id": "casa", "titulo": "Casa Cheia", "sub": "Selo, diretoria, rivais e o estúdio inteiro.",
            "cidade": "saopaulo", "ano": 2027, "casa": "Aurora Filmes", "quem": "Você", "porte": "medio", "semente": 2027,
            "lema": "O próximo rolo é nosso", "editorial": "Filmes que enchem sala de rua", "rivais": True,
            "historia": "Recebeu uma chave, sete latas e a última casa que a dona Aurora abriu.",
            "regras": {"banco": 32},
            "prazo": 104, "heranca": "aurora", "arte": "lider",
            "sistemas": ["Meu selo", "Diretoria", "Rivais e mercado", "Escritório e contas", "Franquias"],
            "abre": [
                q("q_sampa", "São Paulo, 2027. A última lata não tem filme dentro. Tem um contrato social em branco e o nome de uma empresa: Aurora Filmes."),
                q("r_parceria", "Do outro lado da rua há seis casas rivais, com chefe, cofre e calendário. Elas compram o roteiro que você demorou a ler e marcam a estreia em cima da sua."),
                q("lider", "Agora é o estúdio inteiro. A casa precisa de uma cara, de gente para decidir sem você e de um filme que leve o nome dela. Tudo o que as seis latas ensinaram vale aqui.", "lia"),
            ],
            "fecha": [
                q("f_salas", "O letreiro da Aurora Filmes acendeu em salas de cinco cidades na mesma noite."),
                q("q_rotulo", "Sétima lata. A prateleira está completa. Desce comigo: tem gente na calçada esperando a porta abrir.", "nicanor"),
            ],
            "objetivos": [
                obj("selo", "selo", "Funde o selo da casa", "Em Meu selo, escolha o que a casa defende. Filme com a cara do selo ganha fãs antes mesmo do título.", "selo", "cara"),
                obj("executivo", "executivo", "Contrate alguém para a diretoria", "Em Diretoria, Contratar: abra a vaga, entreviste e faça a proposta. Executivo bom sobe o nível do setor e resolve sem você.", "diretoria", "selecao"),
                obj("rivais", "evento", "Olhe o calendário dos rivais", "Em Rivais ficam as casas concorrentes e as estreias de todo mundo. Antes de marcar a sua data, veja quem estreia junto.", "rivais", "agenda", chave="visita:rivais"),
                obj("estreia", "estreia", "Lance um filme com a marca da casa", "Do roteiro à estreia, do jeito que você já sabe. A Lia pode cuidar das áreas que você entregar a ela.", "roteiros"),
                obj("lucro", "lucro", "Feche um filme com lucro", "Lucro é o que entra das salas e das janelas menos tudo o que o filme gastou. As contas ficam no Escritório.", "escritorio", "contas"),
                obj("critica", "critica", "Crítica 70 ou mais", "Selo, diretoria e roteiro revisado empurram a nota para cima.", alvo=70, bonus=True),
                obj("prestigio", "prestigio", "Chegue a prestígio 42", "Crítica boa, prêmio e meta do conselho cumprida sobem o prestígio. Ele abre elenco, crédito e festival.", "escritorio", "mesa", alvo=42, bonus=True),
            ],
        },
    ],
}

if __name__ == "__main__":
    aqui = os.path.dirname(os.path.abspath(__file__))
    with open(os.path.join(aqui, "..", "data", "campanha.json"), "w", encoding="utf-8") as a:
        json.dump(DADOS, a, ensure_ascii=False, indent=1)
        a.write("\n")
    print("data/campanha.json:", len(DADOS["latas"]), "latas")
