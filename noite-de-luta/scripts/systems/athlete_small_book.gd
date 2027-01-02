extends RefCounted
## O papo sem motivo e as datas. O que cada pessoa responde quando o atleta puxa assunto depende do que está
## acontecendo na vida dele (ganhou, perdeu, está cortando peso, sumiu); às vezes ela devolve com uma pergunta, e a
## resposta vale. Aniversário da casa não avisa na tela: alguém comenta antes, e quem esquece escuta depois.
##
## Texto cru, traduzido só na tela. {o|a} concorda com o atleta, [o|a] com quem escreve.
const People := preload("res://scripts/systems/athlete_people.gd")
const Am := preload("res://scripts/systems/amateur_circuit.gd")
const RT := preload("res://scripts/systems/athlete_camp.gd")

# --- O atleta puxa assunto -------------------------------------------------------------------
const ASK := {
	"": ["Passei para dar um oi.", "Tudo bem por aí?", "Lembrei de você hoje.", "Me conta alguma coisa que não seja luta.", "Sobrevivi ao treino. E você?", "Sentei agora. Fala comigo."],
	"mae": ["Oi, mãe. Estou viv{o|a}.", "Comi, mãe. Antes que você pergunte.", "Liguei só para ouvir você reclamar do tempo."],
	"pai": ["E aí, pai.", "Oi, pai. Como está o serviço?", "Pai, viu o jogo ontem?"],
	"irmao": ["Ainda está viv[o|a]?", "Fala, praga.", "O que você aprontou hoje?"],
	"par": ["Estou com saudade.", "Como foi o seu dia?", "Estou pensando em você e no jantar. Nessa ordem."],
	"filho": ["E aí, campe[ão|ã]?", "O que você aprendeu hoje?", "Adivinha quem está com saudade."],
	"amigo": ["Fala, sumid[o|a].", "Qual é a boa?", "Conta uma besteira. Estou precisando."],
	"casa": ["Como vocês estão?", "Saudade de casa."],
}
const WISH := {"natal": "Feliz Natal!", "virada": "Feliz ano-novo!"}

## Por vínculo: perto (≥ 62), morno e longe (≤ 34).
const SMALL := {
	"mae": {"perto": ["Hoje sonhei que você lutava de chinelo. Ganhava.", "Comprei uma planta e pus o seu nome. Ela também não atende.", "Comi, dormi, rezei por você. Nessa ordem.", "O vizinho consertou o portão de graça. Falei que você mandou.",
			"Estou aprendendo o nome dos golpes. Guilhotina eu já sabia, de quando você chegava tarde.", "A moça da farmácia pediu um autógrafo seu. Assinei eu.", "Fiz arroz demais de novo. Ainda cozinho para você sem querer.",
			"Troquei a sua foto da estante. A outra tinha um olho roxo e a visita perguntava.", "Hoje ninguém me perguntou de você. Estranhei.", "Sua tia quer saber quanto você ganha. Eu disse: saúde."],
		"morno": ["Tudo certo por aqui. E você, comendo direito?", "Trabalhando. Seu quarto virou depósito, mas a cama está lá.", "Na luta de sempre. A minha, não a sua.", "Choveu três dias. A roupa não seca e ninguém me ajuda.", "Fui ao médico. Está tudo bem. Não ia te contar.", "Estou com uma panela no fogo. Fala rápido ou fala depois."],
		"longe": ["Olha. Achei que tinha trocado de número.", "Tudo bem. Você quer alguma coisa?", "Estou bem. Já me acostumei.", "Que bom que ligou. Seu pai achou que era engano."]},
	"pai": {"perto": ["Consertei o rádio. Agora só pega a sua luta. Brincadeira.", "Vi um menino chutando poste na rua. Lembrei de você.", "Aqui tudo em ordem. Essa mão aí, sarou?", "Pus um prego na parede. É para o cinturão. Por enquanto seguro o calendário.",
			"Comecei a caminhar. Um quarteirão. Não conta para a sua mãe que eu paro no bar.", "No serviço me chamam de sogro do nocaute. Não entendi, mas gostei.", "Aprendi a mexer no celular. Te mandei um joinha. Chegou?",
			"Estou vendo as suas lutas antigas. Você piscava muito.", "Guardei o recorte do jornal na carteira. Atrás da identidade.", "Está tudo caro. Menos conversa. Fala mais um pouco."],
		"morno": ["Tudo certo.", "Trabalhando. Você?", "Aqui chove. Aí chove?", "Na mesma. Joelho reclamando.", "Assisti ao jogo. Empate. Perda de tempo.", "Sua mãe está mandando um beijo. Eu também, mas fala que foi ela."],
		"longe": ["Tudo.", "Fala com a sua mãe, ela está do lado.", "Aconteceu alguma coisa?", "Estou no serviço. Depois."]},
	"irmao": {"perto": ["Aprendi a imitar o seu técnico. Um dia eu mostro.", "Usei a sua foto no crachá da academia e funcionou.", "Estou com fome. Sempre com fome. É a minha personalidade.", "Briguei com a impressora. Perdi por decisão unânime.",
			"Falei para todo mundo que te ensinei a lutar. Se perguntarem, confirma.", "A mãe me comparou com você hoje. Três vezes. Antes do café.", "Estou usando a sua camisa. Você não precisava dela.", "Descobri que você tem um fã-clube de onze pessoas. Cinco são da nossa família.",
			"Tentei fazer a sua dieta. Durei até as nove e quarenta.", "Vi um cara com a sua camiseta no ônibus. Fiquei olhando até ficar estranho."],
		"morno": ["Na mesma. E aí?", "Sobrevivendo. Me chama para alguma coisa.", "Correria. Amanhã eu conto.", "Nada de novo. A mãe reclamou, o pai concordou.", "Estou de saída. Manda áudio."],
		"longe": ["Fala.", "Lembrou que tem irm[ão|ã]?", "Ocupad[o|a].", "Achei que você só respondia a jornalista."]},
	"par": {"perto": ["Comprei o café que você gosta. Está escondido, porque eu também gosto.", "Estou usando o seu moletom. Não devolvo.", "Hoje alguém no mercado perguntou se eu era famos[o|a]. Falei que sim.", "Achei três faixas de mão na máquina de lavar. Uma delas ainda estava amarrada.",
			"Sonhei que você dormia até tarde. Foi lindo.", "Coloquei a sua medalha no gato. Ele aceitou a responsabilidade.", "Estou no ônibus sorrindo sozinh[o|a]. A culpa é sua.", "Queimei o feijão. Abri a janela e pus a sua música de entrada. Melhorou.",
			"Fiz a conta: este mês você me beijou mais que o protetor bucal. Por pouco.", "Se você chegar antes das oito, eu finjo que a janta fui eu que fiz."],
		"morno": ["Cansad[o|a]. Você chega que horas?", "Tudo bem. A pia pingou o dia inteiro.", "Trabalho, mercado, trabalho. Sobrou um iogurte para você.", "Estou aqui. Você é que some.", "Nada de mais. Me conta você."],
		"longe": ["Agora você pergunta.", "Estou bem. Jantei sem te esperar.", "Deixei um bilhete na geladeira. Segunda.", "Depois a gente fala. Hoje não."]},
	"filho": {"perto": ["Fiz um golpe novo. Chama tornado.", "Aprendi a fazer conta de dividir. Dividi o seu chocolate.", "O gato arranhou o sofá. Não fui eu.", "Guardei um brigadeiro para você. Comi, mas guardei.", "Eu sei contar até mil. Quer ouvir? Um. Dois. Três.",
			"Hoje eu caí e não chorei. Chorei depois.", "Por que você usa o short por cima do short?", "Minha mochila pesa mais que você.", "Eu e o meu boneco ganhamos de doze. Ele ajudou pouco."],
		"morno": ["Oi.", "Estou vendo desenho.", "Espera, está na parte boa.", "Tá."],
		"longe": ["Quem é?", "Oi. Você vem hoje ou não?", "A mamãe disse para eu falar oi.", "Você está na televisão?"]},
	"amigo": {"perto": ["Vi um cara igual a você vendendo pamonha. Comprei três.", "Arrumei a moto. Sobrou peça. Está andando.", "O pessoal da rua perguntou de você. Falei que você ficou metid{o|a}.", "Fiz aula experimental na sua academia. Vomitei no aquecimento. Volto quinta.",
			"Inventei um apelido para você. Não pegou. Ainda bem.", "Lembra do muro que a gente pulava? Derrubaram. Fiquei triste por causa de um muro.", "Estou aprendendo a cozinhar. Hoje foi água.", "Uma senhora me parou na rua achando que eu era você. Dei conselho e tudo.",
			"Apostei que você responderia antes das dez. Ganhei um refrigerante.", "O campinho pôs refletor. Agora a gente ia perder à noite também."],
		"morno": ["Na correria. Some não.", "De boa. E aí, campe{ão|ã}?", "Trampo, casa, trampo.", "Estou na fila do banco desde o governo passado.", "Nada. Me chama que eu vou."],
		"longe": ["Ressuscitou?", "Opa. Quem é vivo aparece.", "Achei que era cobrança.", "Fala rápido que o meu pacote está no fim."]},
	"casa": {"perto": ["Estamos todos bem. Volta logo.", "Com saudade. Como está o treino?", "Falamos de você no almoço. Só coisa boa.", "Seu lugar na mesa continua aí.", "A casa ficou quieta demais sem você."],
		"morno": ["Tudo certo por aqui.", "Na rotina. E você?", "Trabalhando. Se cuida."], "longe": ["Faz tempo, hein.", "Que bom ter notícia."]},
}

## O que muda a resposta, na ordem em que pesa. Cada frase sai uma vez e só volta muitos meses depois.
const MOMENTS := {
	"mae": {
		"machucado": ["Fica com esse pé para cima. Ou o braço. O que for, para cima.", "Repouso é ficar quiet{o|a}, não é treinar devagar.", "Estou rezando para o santo certo. Tem um só de osso."],
		"peso": ["Você está com voz de fome.", "Não me fala quantos quilos faltam. Eu já sofro daqui.", "Quando acabar esse corte, tem bolo. Já está batido na minha cabeça."],
		"venceu": ["Ainda estou com a voz rouca da sua luta.", "A vizinha bateu aqui para dar parabéns. Para mim.", "Vi a luta de novo. Desta vez com os dois olhos."],
		"perdeu": ["Está dormindo direito?", "Não olha o que escrevem. Eu olhei e respondi todos.", "Ninguém aqui te ama por vitória. Só estou lembrando."],
		"medalha": ["A medalha está na sala. Já passei pano duas vezes.", "Pesei a medalha na balança da cozinha. Duzentas e poucas gramas de orgulho."],
		"liso": ["Pus um pacote na sua bolsa. Não abre no ônibus.", "Se faltar, fala. Eu também já comi arroz com arroz."],
		"cinturao": ["Passei a mão no cinturão achando que era pesado. É. Cuida das costas.", "Agora a feira inteira me chama de mãe d{o campeão|a campeã}."],
		"natal": ["Feliz Natal, meu amor. Abriu o pacote? Era meia. É sempre meia.", "Feliz Natal. Seu prato está coberto na geladeira."],
		"virada": ["Feliz ano-novo. Pulei sete ondas na bacia, todas por você."]},
	"pai": {
		"machucado": ["Já fiquei três meses com o braço parado. Aprendi a fazer barba com a esquerda.", "Osso volta. Paciência é que dá trabalho."],
		"peso": ["Cortei o refrigerante junto com você. Não conta para ninguém.", "Está com fome? Eu também estou, por solidariedade."],
		"venceu": ["Paguei uma rodada no bar. Depois me arrependi.", "Estão me cumprimentando na rua. Eu aceno."],
		"perdeu": ["Perder cansa mais do que apanhar. Dorme.", "Passei aí na frente. Não quis incomodar."],
		"medalha": ["Mostrei a medalha para o pessoal. Não deixei ninguém pegar.", "Você subiu na caixa reta. Coluna reta. Gostei."],
		"liso": ["Estou com um troco sobrando. Vou deixar com a sua mãe.", "Dinheiro curto passa. Dívida é que fica."],
		"cinturao": ["Troquei o prego da parede por um parafuso. Cinturão pesa."],
		"natal": ["Feliz Natal. Estou com a camisa que você me deu.", "Feliz Natal. O rádio falhou, então cantei eu."],
		"virada": ["Ano-novo. Mesma esperança, joelho pior."]},
	"irmao": {
		"machucado": ["Posso ficar com o seu lugar no treino enquanto você sara? Brincadeira. Quase.", "Já assinei o seu gesso em pensamento."],
		"peso": ["Comi um hambúrguer e pensei em você. Pensei rápido.", "Quer que eu descreva a minha pizza ou é maldade?"],
		"venceu": ["Estou andando de óculos escuros na rua. É o parentesco.", "Cinco pessoas que nunca falaram comigo falaram comigo."],
		"perdeu": ["Bloqueei dois caras por você. Um era meu chefe.", "Você apanhou bonito, se ajuda."],
		"medalha": ["Experimentei a sua medalha. Fica melhor em mim.", "Morde a medalha, eu quero ver se é de chocolate."],
		"liso": ["Achei dez reais na sua calça. Gastei. Devo dez reais.", "Estou vendendo pulseira do seu fã-clube. Meio a meio."],
		"cinturao": ["Dormi abraçad[o|a] com o cinturão. Ele ronca menos que você."],
		"natal": ["Feliz Natal. Seu presente ficou sem pilha. É isso, é uma pilha.", "Feliz Natal! A mãe chorou no brinde. Recorde: quatro segundos."],
		"virada": ["Feliz ano-novo! Minha meta é ter meta."]},
	"par": {
		"machucado": ["Para de testar se ainda dói. Dói.", "Pus os travesseiros do jeito que o médico mandou. Não mexe."],
		"peso": ["Estou comendo no banheiro para você não ver. Isso é amor.", "Você brigou com o micro-ondas hoje. Falta pouco."],
		"venceu": ["Você sorriu dormindo. Filmei.", "Lavei o seu short da luta. Não saiu tudo. Deixei assim."],
		"perdeu": ["Você não precisa ser forte aqui dentro.", "Não falei nada hoje de propósito. Estou do lado."],
		"medalha": ["Pendurei a medalha na maçaneta. Toda vez que eu entro, ganho.", "Você dormiu com a medalha. Ficou a marca no peito."],
		"liso": ["Fiz as contas. Dá, se ninguém quiser comer fora até março.", "Vendi aquela bicicleta. Era minha, mas era nossa."],
		"cinturao": ["Tem um cinturão no meu lado da cama. A gente precisa conversar."],
		"natal": ["Feliz Natal, amor. Seu presente não cabe na caixa. Sou eu sem despertador amanhã."],
		"virada": ["Feliz ano-novo. Fiz um pedido. Não é sobre luta."]},
	"filho": {
		"machucado": ["Eu pus curativo no meu boneco no mesmo lugar.", "Quer que eu sopre?"],
		"peso": ["Por que você não pode comer bala? Eu deixo."],
		"venceu": ["Na escola eu fui você e o Caio foi o outro.", "Você ganhou quantos pontos? Eu ganho dez na de matemática."],
		"perdeu": ["Da próxima vez corre mais rápido.", "Eu te dou a minha medalha da natação."],
		"medalha": ["Ela é de verdade? Posso lamber?", "Levei a medalha na escola. A professora tirou foto com ela."],
		"cinturao": ["O cinturão serve de ponte para os meus carrinhos."],
		"natal": ["FELIZ NATAL! Ganhei uma luva! De boxe! Roxa!"],
		"virada": ["Eu fiquei acordad[o|a] até dez e vinte!"]},
	"amigo": {
		"machucado": ["Passo aí com videogame e nenhuma pena.", "Você de muleta vai ser a minha melhor chance de ganhar na corrida."],
		"peso": ["Estou num rodízio. Não te conto com quem. É sozinho.", "Aguenta. Quando acabar eu pago o pastel que você está imaginando."],
		"venceu": ["Me pagaram almoço por ter ido na escola com você.", "Revi a luta no telão do bar. Gritei no mesmo lugar."],
		"perdeu": ["Ninguém no bar falou mal. Um tentou. A cadeira dele caiu.", "Bora andar sem destino? Sem conselho, eu prometo."],
		"medalha": ["Falei para o bairro inteiro que a medalha é minha também. Metade.", "Agora tem uma criança aqui dizendo que vai lutar por sua causa. A mãe dela quer falar com você."],
		"liso": ["Estou dur[o|a] também. A gente divide a dureza.", "Tem um bico sábado, carregar mudança. Você ia ser bom nisso."],
		"cinturao": ["Posso contar como eu conheci você? Já contei vinte vezes hoje."],
		"natal": ["Feliz Natal! Comprei um presente para você e abri. Você ia amar."],
		"virada": ["Feliz ano-novo! Este é o nosso. Falei isso ano passado, mas agora é sério."]},
	"casa": {
		"machucado": ["Descansa. Aqui todo mundo está torcendo pela sua recuperação."],
		"venceu": ["A casa ainda está em festa."], "perdeu": ["A gente está com você do mesmo jeito."],
		"natal": ["Feliz Natal. Estamos com você."], "virada": ["Feliz ano-novo. Que venha o melhor."]},
}
const AGAIN := 46

# --- Convite, jantar, rua, ajuda -----------------------------------------------------------------
const INVITE := "Vem me ver lutar?"
const INVITE_YES := {
	"mae": ["Vou. Mas sento na ponta, para poder sair.", "Vou. Levo o terço e o casaco. Nessa ordem.", "Você pediu, eu vou. Não olha para mim lá de dentro, senão eu choro."],
	"pai": ["Vou. Não precisa de lugar bom.", "Pedi folga semana passada. Estava esperando você falar.", "Vou. Alguém tem que bater palma na hora certa."],
	"irmao": ["Óbvio. Quero ficar perto o suficiente para gritar besteira.", "Já vou levar cartaz. Não vou dizer o que está escrito.", "Vou. Se você ganhar, eu entro na foto."],
	"par": ["Já comprei a roupa.", "Vou. Segurando a respiração, como sempre.", "Onde você estiver olhando quando acabar, é onde eu vou estar."],
	"filho": ["VOU! Posso gritar?", "Vou! E vou levar o meu boneco. Ele quer ver."],
	"amigo": ["Vou levar uma faixa. Você vai odiar.", "Já aluguei a van. Somos doze. Você conhece três.", "Vou. E aviso: eu xingo juiz."],
	"casa": ["Estaremos lá.", "Vamos todos. Guarda um abraço."]}
const INVITE_NO := {
	"mae": ["Não consigo, filh{o|a}. Meu coração não aguenta.", "Desta vez eu fico com a minha vela acesa aqui.", "Não me pede isso. Eu te espero com a janta."],
	"pai": ["Vou trabalhar. Me liga quando acabar.", "Não dá. Mas deixa o rádio do caminhão avisado.", "Essa eu não consigo. Entra como se eu estivesse lá."],
	"irmao": ["Tenho prova. Quer dizer, tenho. Juro.", "Não dá. Mas grita o meu nome se ganhar."],
	"par": ["Desta vez eu fico.", "Ainda não consigo ver isso de novo.", "Hoje eu não consigo. Só hoje."],
	"filho": ["Não deixaram.", "É de noite. Eu durmo."],
	"amigo": ["Desta vez não dá.", "Estou de plantão. Vou escutar escondid[o|a]."],
	"casa": ["Desta vez não conseguimos.", "Não vamos poder. Estamos torcendo daqui."]}
const DINNER := {"t": ["Janta comigo hoje?", "Hoje eu cozinho. Ou a gente pede.", "Me arruma. Vou te levar para jantar."],
	"r": ["Janto. Você paga e eu escolho o filme.", "Só se for naquele lugar do pastel.", "Hoje e em todos os outros dias em que você lembrar.", "Sem celular na mesa. Nem o meu.", "Vou de sapato bonito. Não corre na rua.", "Se você dormir no prato eu tiro foto."]}
const OUT := {"t": ["Bora dar uma volta sábado?", "Campinho sábado?", "Me tira de casa sábado. Qualquer lugar."],
	"r": ["Bora. Sem falar de peso, por favor.", "Passo aí às nove. Leva casaco.", "Finalmente. Achei que você morava na academia.", "Conheço um lugar que tem sinuca e zero lutador.", "Bora. Você dirige, eu erro o caminho.", "Vou chamar o pessoal. Os que ainda falam com você."]}
const HELP := {"t": "Estou apertad{o|a}. Consegue me ajudar este mês?",
	"yes": ["Tenho um pouco guardado. Não precisa devolver correndo.", "Caiu aí? Não fala para ninguém.", "Mandei. Você faria igual.", "Era para a geladeira nova. A velha aguenta."],
	"no": ["Queria muito. Este mês não tem de onde tirar.", "Se eu tivesse, já estava aí.", "Estou pior que você, acredita?"]}
const SEEN := {"": ["Vi que você leu.", "Tudo bem. Não precisa responder.", "Esquece. Já resolvi.", "Ok então.", "Era só isso mesmo.", "Depois você vê."],
	"mae": ["Está vivo esse telefone?", "Você leu às dez e quarenta. Eu também sei ver isso.", "Não precisa responder. Só não me deixa pensar besteira."],
	"par": ["Tá bom.", "Um 'oi' já servia.", "Vou parar de olhar para a tela."],
	"filho": ["Você esqueceu de mim?", "Oi? Oi? Oi?"],
	"amigo": ["Visualizou e não respondeu. Clássico.", "Estou falando com a parede, a parede responde mais."]}

# --- Pergunta que volta ---------------------------------------------------------------------------
## Conversas curtas que nascem de um "oi". Mesmo formato das histórias; "b" é a faixa de vínculo.
const STORIES := {
	"pp_marmita": {"who": "mae", "when": ["no_camp"], "b": [40, 101], "cool": 40, "s": {"a": {"t": ["Você está comendo?", "Comida. Não pó."], "o": [
		["Estou seguindo a dieta, mãe.", {"v": 1}, "Dieta. No meu tempo chamava fome."],
		["Manda uma marmita sua.", {"v": 5, "cond": 2, "rt": {"kg": 0.35}}, "Amanhã cedo. Arroz, feijão e um ovo escondido."],
		["Você não precisa se preocupar.", {"v": -1}, "Preciso. É o que eu faço da vida."]]}}},
	"pp_luva": {"who": "mae", "when": [], "b": [40, 101], "cool": 0, "s": {"a": {"t": ["Achei a sua primeira luva no armário.", "Cabe na mão de um gato. Jogo fora?"], "o": [
		["Nunca. Guarda.", {"v": 4}, "Já estava guardada. Eu só queria ouvir."],
		["Me manda uma foto.", {"v": 2, "moral": 3}, "Mandei. Repara na mancha: é molho de domingo."],
		["Pode jogar.", {"v": -3}, "Não vou jogar. Você está cansad{o|a}, eu perdoo."]]}}},
	"pp_foto_feia": {"who": "mae", "when": ["lutou"], "b": [35, 101], "cool": 60, "s": {"a": {"t": ["A moça do mercado me mostrou uma foto sua com o olho fechado.", "É velha ou é nova?"], "o": [
		["É nova. Está sarando. Juro.", {"v": 5}, "Obrigada por não mentir. Agora eu não durmo, mas obrigada."],
		["É velha.", {"v": -1, "em": ["b", 2]}, "Engraçado. Eu não conheço essa blusa."],
		["Não acredita em tudo que te mostram.", {"v": -3}, "Eu acredito na moça do mercado."]]},
		"b": {"t": ["Era nova. Seu técnico me contou.", "Pode falar a verdade para mim. Eu pari você, aguento um olho roxo."], "fx": {"v": -3}}}},
	"pp_concurso": {"who": "mae", "when": ["comeco"], "b": [30, 101], "cool": 0, "s": {"a": {"t": ["Sua prima passou num concurso.", "Não estou falando nada. Estou contando."], "o": [
		["Este ano vai ser o meu.", {"v": 3, "moral": 2}, "Então ganha, que eu já contei para a sua tia."],
		["Se der errado eu faço também.", {"v": 2, "moral": -1}, "Não vai dar errado. Mas eu imprimi o edital."],
		["Eu sei o que você está contando.", {"v": 1}, "É que concurso não dá soco na cara de ninguém."]]}}},
	"pp_carro": {"who": "pai", "when": ["sem_semana"], "b": [30, 101], "cool": 70, "s": {"a": {"t": ["O carro está fazendo um barulho.", "Tem tempo de ouvir ou está treinando?"], "o": [
		["Liga aí. Deixa eu ouvir.", {"v": 6, "moral": 1}, "Ouviu? É esse. Também não sei o que é. Mas gostei da companhia."],
		["Domingo eu vejo com você.", {"v": 2, "marca": ["ok", "furo"]}, "Vou deixar o capô aberto."],
		["Leva no mecânico, pai.", {"v": -2}, "Mecânico cobra para ouvir."]]},
		"ok": {"t": ["Era o escapamento.", "Levou quatro horas porque você segurou a lanterna errado. Igual quando tinha oito anos."], "fx": {"v": 9, "moral": 5}},
		"furo": {"t": ["Arrumei sozinho.", "Era besteira. Deixa."], "fx": {"v": -7}}}},
	"pp_guardar": {"who": "pai", "when": [], "b": [30, 101], "cool": 90, "s": {"a": {"t": ["Você está guardando dinheiro?", "Não precisa dizer quanto. Só se está."], "o": [
		["Estou. Um pouco por mês.", {"v": 3}, "Pouco por mês vira muito. Demora, mas vira."],
		["Ainda não sobra.", {"v": 3}, "Então anota para onde vai. Foi assim que eu descobri o café."],
		["Isso é problema meu.", {"v": -5}, "É. Só perguntei."]]}}},
	"pp_medo": {"who": "pai", "when": ["perto"], "b": [45, 101], "cool": 0, "s": {"a": {"t": ["Você tem medo antes de entrar?", "Nunca te perguntei."], "o": [
		["Todas as vezes.", {"v": 8, "moral": 4}, "Eu tinha antes de cada entrevista de emprego. Nunca contei para ninguém."],
		["Medo, não. Pressa.", {"v": 3, "moral": 1}, "Pressa também serve."],
		["Não penso nisso.", {"v": -1}, "Está certo. Esquece."]]}}},
	"pp_foto_sono": {"who": "irmao", "when": [], "b": [40, 101], "cool": 0, "s": {"a": {"t": ["Posso postar aquela foto sua dormindo de boca aberta?", "Ia dar muita curtida."], "o": [
		["Posta.", {"v": 5, "img": 2, "pop": 0.3}, "Já tinha postado."],
		["Se postar, eu conto da bicicleta.", {"v": 4}, "Tá bom, tá bom. Ninguém precisa saber da bicicleta."],
		["Nem pensar.", {"v": -1}, "Sem graça."]]}}},
	"pp_emprestimo": {"who": "irmao", "when": ["irmao_novo"], "b": [40, 101], "cool": 0, "s": {"a": {"t": ["Me empresta #val? É rápido.", "Não posso contar para quê."], "val": 120, "o": [
		["Toma. Não pergunto.", {"cash": -120, "v": 5, "em": ["b", 3]}, "Você é a minha pessoa favorita. Hoje."],
		["Só se contar.", {"v": 1, "em": ["c", 1]}, "Então deixa. Você vai ver depois."],
		["Não tenho.", {"v": -2}, "Tranquilo. Eu vendo o videogame."]]},
		"b": {"t": ["Era para o presente da mãe.", "Pus o seu nome no cartão junto com o meu. Ela chorou nos dois."], "fx": {"v": 5, "kin": 3, "moral": 3}},
		"c": {"t": ["Era presente para a mãe. Vendi o videogame.", "Assinei só eu. Da próxima vez confia."], "fx": {"v": -3}}}},
	"pp_fora": {"who": "irmao", "when": ["irmao_novo"], "b": [45, 101], "cool": 0, "s": {"a": {"t": ["Levei um fora.", "Fala alguma coisa que não seja 'levanta a guarda'."], "o": [
		["Vem dormir aqui hoje.", {"v": 8, "cond": -1}, "Levo o colchão e nenhuma dignidade."],
		["Dói uma semana. Depois dói só às vezes.", {"v": 4}, "Isso foi quase bonito."],
		["Levanta a guarda.", {"v": 5, "moral": 2}, "Eu te odeio. Valeu."]]}}},
	"pp_filme": {"who": "par", "when": [], "b": [45, 101], "cool": 60, "s": {"a": {"t": ["Hoje eu escolho o filme.", "A pergunta é se você vê o final."], "o": [
		["Vejo. Prometo.", {"v": 4, "cond": -1}, "Dezessete minutos. Novo recorde."],
		["Me acorda na parte boa.", {"v": 4}, "Acordei. Você disse 'um, dois, sai' e voltou a dormir."],
		["Preciso dormir cedo.", {"v": -2, "cond": 2}, "Eu sei. Assisto baixinho."]]}}},
	"pp_outra_vida": {"who": "par", "when": [], "b": [60, 101], "cool": 0, "s": {"a": {"t": ["Se não fosse a luta, você seria o quê?"], "o": [
		["Insuportável.", {"v": 5, "moral": 1}, "Mais?"],
		["Alguém que dorme até as dez.", {"v": 4}, "Eu ia amar essa pessoa."],
		["Não sei ser outra coisa.", {"v": 2, "moral": -1, "em": ["b", 8]}, "Sabe, sim. Eu moro com ela."]]},
		"b": {"t": ["Fiz uma lista das coisas que você sabe ser.", "Deu duas folhas. Está na geladeira."], "fx": {"v": 6, "moral": 6}}}},
	"pp_olho": {"who": "par", "when": ["lutou"], "b": [40, 101], "cool": 60, "s": {"a": {"t": ["Você passou a mão no olho três vezes hoje.", "Está doendo ou é mania?"], "o": [
		["Está doendo.", {"v": 6, "cond": 3}, "Amanhã a gente vai ver isso. A gente."],
		["É mania.", {"v": -1}, "Tá. Estou contando as próximas."]]}}},
	"pp_sogra": {"who": "par", "when": ["tem_mae"], "b": [45, 101], "cool": 0, "s": {"a": {"t": ["Sua mãe me ligou. Quarenta minutos.", "Ela acha que você está magr{o|a}."], "o": [
		["O que você falou?", {"v": 3, "kin": 2}, "Que está mesmo. Agora somos do mesmo time."],
		["Desculpa por isso.", {"v": 3, "kin": 1}, "Não, eu gostei. Ganhei a receita do bolo."],
		["Não atende da próxima.", {"v": -4, "kin": -2}, "Você não quis dizer isso."]]}}},
	"pp_empurra": {"who": "filho", "when": ["filho_escola"], "b": [30, 101], "cool": 0, "s": {"a": {"t": ["Tem um menino na escola que me empurra.", "Posso bater?"], "o": [
		["Fala com a professora. E comigo, sempre.", {"v": 6, "moral": 1, "em": ["b", 2]}, "Tá. Mas eu sei onde é o queixo."],
		["Segura ele e não bate.", {"v": 4, "em": ["c", 2]}, "Igual você faz no chão?"],
		["Ignora.", {"v": -4}, "Já ignorei."]]},
		"b": {"t": ["A professora pôs nós dois na mesma mesa.", "Ele também gosta de dinossauro."], "fx": {"v": 4, "moral": 4}},
		"c": {"t": ["Segurei. Ele chorou, eu soltei, a gente dividiu o lanche.", "A diretora quer falar com você."], "fx": {"v": 4, "moral": 2, "img": -1}}}},
	"pp_leao": {"who": "filho", "when": ["filho_escola"], "b": [25, 101], "cool": 0, "s": {"a": {"t": ["Quem ganha: você ou um leão?"], "o": [
		["Depende. Ele bateu o peso?", {"v": 5, "moral": 2}, "Vou perguntar."],
		["Eu, no terceiro round.", {"v": 4, "moral": 1}, "EU SABIA."],
		["O leão.", {"v": 1}, "Nossa. Que triste."]]}}},
	"pp_dente": {"who": "filho", "when": ["filho_pequeno"], "b": [25, 101], "cool": 0, "s": {"a": {"t": ["Meu dente caiu.", "Igual ao seu."], "o": [
		["Vem cá mostrar.", {"v": 6, "moral": 2}, "Olha. Dá para passar a língua no buraco."],
		["Põe debaixo do travesseiro.", {"v": 4, "cash": -5}, "E o seu? Você pôs?"]]}}},
	"pp_demitido": {"who": "amigo", "when": [], "b": [45, 101], "cool": 0, "s": {"a": {"t": ["Me mandaram embora.", "Não conta para a minha mãe. Ela fala com a sua."], "o": [
		["Te mando um dinheiro hoje.", {"cash": -200, "v": 7, "em": ["b", 9]}, "Odeio dizer isso. Preciso."],
		["Vem ajudar na academia enquanto isso.", {"v": 8, "em": ["c", 5]}, "Segurar balde? Eu nasci para balde."],
		["Você sempre se virou.", {"v": -3}, "É. Sempre."]]},
		"b": {"t": ["Caiu aí? São os seus duzentos.", "E vinte de juros, porque agora eu sou empregad[o|a]."], "fx": {"cash": 220, "v": 4, "moral": 3}},
		"c": {"t": ["Seu técnico me deu uma chave. DA PORTA.", "Estou abrindo a academia às seis. Eu, que nunca vi seis da manhã de pé."], "fx": {"v": 6, "moral": 4, "tec": 3}}}},
	"pp_mudou": {"who": "amigo", "when": ["rodado"], "b": [35, 101], "cool": 0, "s": {"a": {"t": ["Estavam falando de você no campinho.", "Disseram que você mudou."], "o": [
		["Mudei?", {"v": 5}, "De horário. O resto é igual."],
		["Quem falou?", {"v": 1}, "Ninguém importante. Por isso eu contei."],
		["Ainda bem que mudei.", {"v": -2, "moral": 1}, "Eita. Tá bom."]]}}},
	"pp_chinelo": {"who": "amigo", "when": [], "b": [45, 101], "cool": 0, "s": {"a": {"t": ["Achei um vídeo nosso de quando a gente tinha doze anos.", "Você apanha de um guri de chinelo."], "o": [
		["Posta. O povo vai gostar.", {"v": 5, "img": 3, "pop": 0.4}, "Trezentos comentários. O guri do chinelo apareceu. Virou dentista."],
		["Me manda agora.", {"v": 4, "moral": 3}, "Olha a sua guarda. Não mudou nada."],
		["Apaga isso.", {"v": 1}, "Já mandei para quatro grupos."]]}}},
	"pp_corner": {"who": "amigo", "when": ["luta"], "b": [66, 101], "cool": 0, "s": {"a": {"t": ["Posso entrar com você na luta?", "Levo balde, banquinho, garrafa. Não falo nada. Talvez um pouco."], "o": [
		["Convence o técnico e é seu.", {"v": 5, "sorte": [0.6, "b", "c", 1]}, "Vou levar um bolo para ele."],
		["Corner é trabalho. Melhor não.", {"v": -4}, "Entendi. Compro ingresso."]]},
		"b": {"t": ["Ele deixou.", "Vou ter crachá. CRACHÁ."], "fx": {"v": 7, "moral": 5, "torce": true}},
		"c": {"t": ["Ele comeu o bolo e disse não.", "Vou de arquibancada. Com uma buzina."], "fx": {"v": 2, "moral": 2, "torce": true}}}},
	"pp_casa_treino": {"who": "casa", "real": true, "when": [], "b": [20, 101], "cool": 50, "s": {"a": {"t": ["A gente acompanha daqui.", "Como estão os treinos?"], "o": [
		["Pesados. Mas bons.", {"v": 2}, "Pesado e bom costumam andar juntos."],
		["Senti falta de vocês hoje.", {"v": 4, "moral": 3}, "Volta quando puder. Tem lugar na mesa."]]}}},
	# --- Datas (abertas pelo calendário) -------------------------------------------------------
	"dt_natal": {"who": "mae", "when": ["natal"], "cool": 40, "s": {
		"a": {"t": ["Vinte e quatro, oito da noite.", "Tem prato para você. Com nome e tudo."], "o": [
			["Estarei aí.", {"v": 4, "kin": 3, "marca": ["ok", "furo"]}, "Traz gelo e apetite. O técnico não precisa saber."],
			["Vou, mas dia 25 eu corro cedo.", {"v": 3, "kin": 2, "moral": 3, "tec": 2, "cond": -1}, "No dia 25 nem o saco de pancada trabalha, filh{o|a}."],
			["Este ano eu fico treinando, mãe.", {"v": -5, "kin": -3, "tec": 2, "camp": 2, "moral": -2}, "Eu ponho o prato do mesmo jeito. É costume."]]},
		"ok": {"t": ["Você dormiu no sofá com a televisão ligada.", "Alguém pôs um cobertor em você e ninguém assumiu."], "fx": {"v": 8, "kin": 4, "moral": 7, "cond": 4, "rt": {"kg": 0.5}}},
		"furo": {"t": ["Esperamos até dez e meia.", "O peru estava bom. Não vou mentir."], "fx": {"v": -10, "kin": -4, "moral": -4}}}},
	"dt_natal_casa": {"who": "casa", "real": true, "when": ["natal"], "cool": 40, "s": {
		"a": {"t": ["Natal com a mesa cheia este ano. Consegue vir?"], "o": [
			["Consigo. Estou indo.", {"v": 6, "moral": 6, "cond": 3, "rt": {"kg": 0.4}}, "Então agora é Natal."],
			["Este ano fico no camp.", {"v": -3, "camp": 2, "tec": 2}, "A gente guarda um prato."]]}}},
	"dt_virada": {"who": "amigo", "when": ["virada"], "cool": 40, "s": {
		"a": {"t": ["Meia-noite vou fazer o meu pedido de sempre: você com um cinturão.", "Pede outra coisa, que esse já é meu."], "o": [
			["Peço saúde.", {"v": 3, "moral": 3}, "Tá. Saúde e cinturão. A gente soma."],
			["Peço uma luta grande.", {"v": 3, "moral": 4}, "Pediu para a pessoa certa. Ninguém. Mas pediu bonito."],
			["Às dez eu estou dormindo.", {"v": 1, "cond": 3}, "Ridícul{o|a}. Feliz ano-novo, campe{ão|ã}."]]}}},
	"dt_ausente_mae": {"who": "mae", "when": ["nunca"], "cool": 0, "s": {
		"a": {"t": ["Fiz bolo no sábado. Sobrou um pedaço com o seu nome.", "Era meu aniversário. Não tem problema."], "fx": {"v": -7, "kin": -2}, "o": [
			["Mãe. Eu esqueci. Desculpa.", {"v": 3}, "Eu sei que você treina muito. Treina lembrar também."],
			["Domingo estou aí. Guarda esse pedaço.", {"v": 2, "marca": ["ok", "furo"]}, "Guardo. Mas bolo não espera muito."],
			["A semana foi uma loucura.", {"v": -4}, "Foi. A minha também."]]},
		"ok": {"t": ["O bolo estava duro e você comeu tudo.", "Ano que vem eu marco no seu celular."], "fx": {"v": 8, "kin": 2, "moral": 3}},
		"furo": {"t": ["Joguei o bolo fora.", "Deu dó do bolo."], "fx": {"v": -9, "moral": -3}}}},
	"dt_ausente_pai": {"who": "pai", "when": ["nunca"], "cool": 0, "s": {
		"a": {"t": ["Sua mãe mandou avisar que sobrou bolo.", "De aniversário. Meu. Não foi nada."], "fx": {"v": -6}, "o": [
			["Pai, eu esqueci. Me perdoa.", {"v": 4}, "Eu já esqueci o meu também. Uns três."],
			["Te mando um presente hoje.", {"v": 3, "cash": -120}, "Não precisa. Mas se for boné, é azul."],
			["Nem percebi que dia era.", {"v": -3}, "Acontece."]]}}},
	"dt_ausente_irmao": {"who": "irmao", "when": ["nunca"], "cool": 0, "s": {
		"a": {"t": ["Sábado foi meu aniversário.", "A mãe lembrou. O dentista lembrou. A operadora de celular lembrou."], "fx": {"v": -5}, "o": [
			["Sou pior que a operadora.", {"v": 4}, "É. Ela me deu dois gigas."],
			["Pede o que quiser. Eu pago.", {"v": 5, "cash": -150}, "Você vai se arrepender muito. Obrigad[o|a]."],
			["Estou em camp.", {"v": -4}, "Você está sempre em camp."]]}}},
	"dt_ausente_par": {"who": "par", "when": ["nunca"], "cool": 0, "s": {
		"a": {"t": ["Passei o dia esperando para ver a que horas você ia lembrar.", "Foi meu aniversário."], "fx": {"v": -11, "moral": -2}, "o": [
			["Não tem desculpa. Me deixa consertar hoje.", {"v": 6, "cash": -180}, "Hoje. E eu escolho, e você não olha o relógio."],
			["Esta semana é sua. Inteira.", {"v": 4, "marca": ["ok", "furo"]}, "Vou contar os dias. Fiquei bo[m|a] nisso."],
			["Eu estava com a cabeça na luta.", {"v": -7}, "Eu sei onde a sua cabeça estava."]]},
		"ok": {"t": ["Tá. Está perdoad{o|a}.", "Mas eu contei para todo mundo."], "fx": {"v": 11, "moral": 4}},
		"furo": {"t": ["Você esqueceu duas vezes.", "Uma eu entendo."], "fx": {"v": -13, "moral": -5}}}},
	"dt_ausente_filho": {"who": "filho", "when": ["nunca"], "cool": 0, "s": {
		"a": {"t": ["Eu fiz #anos anos.", "Guardei um chapéu para você. Ninguém usou."], "fx": {"v": -10, "moral": -3}, "o": [
			["Estou indo aí agora. Põe o chapéu na mesa.", {"v": 12, "cond": -3, "moral": 3}, "VOCÊ VEM? Vou acender a vela de novo!"],
			["Te compro o que você quiser.", {"v": 2, "cash": -100}, "Eu queria que você visse o mágico."]]}}},
	"dt_ausente_amigo": {"who": "amigo", "when": ["nunca"], "cool": 0, "s": {
		"a": {"t": ["Fiz aniversário sábado.", "Tudo bem. Eu já esqueci o seu uma vez. Faz onze anos e eu ainda peço desculpa."], "fx": {"v": -5}, "o": [
			["Te devo um churrasco.", {"v": 4, "cash": -90}, "Deve dois. Com juros."],
			["Foi mal. De verdade.", {"v": 3}, "Foi. Passou."]]}}},
}

# --- Aniversários ---------------------------------------------------------------------------------
## Quem avisa antes: {de quem é: [[quem conta, frase, frase], ...]}.
const HINTS := {
	"mae": [["irmao", "Semana que vem a mãe faz aniversário.", "Ela vai dizer que não quer nada. É mentira."], ["pai", "Sua mãe faz aniversário semana que vem.", "Eu dou flor desde sempre. Você podia ligar."], ["par", "O aniversário da sua mãe é semana que vem.", "Estou avisando porque eu te amo e porque ela me ligou."]],
	"pai": [["mae", "Seu pai faz aniversário semana que vem.", "Ele não vai contar. Então conto eu."], ["irmao", "Aniversário do pai semana que vem.", "Ano passado a gente deu meia. Este ano não pode ser meia."]],
	"irmao": [["mae", "Semana que vem tem aniversário aqui em casa. Não é o meu.", "Liga cedo. Finge que não espera, mas espera."]],
	"par": [["amigo", "Semana que vem é aniversário de quem mora com você.", "Estou te salvando. De nada."], ["mae", "Não esquece o aniversário do seu amor, semana que vem.", "Eu anotei por você. Anota você também."]],
	"filho": [["par", "Semana que vem a festinha é às quatro.", "Se você faltar, eu não vou explicar por você."], ["mae", "Semana que vem tem aniversário de gente pequena!", "Já comprei o presente. Ponho o seu nome?"]],
	"amigo": [["mae", "A mãe do seu amigo me lembrou: aniversário semana que vem.", "Vocês dois não lembram nem do próprio."]],
}
const CHEER := {"oi": {"mae": "Parabéns, mãe!", "pai": "Parabéns, pai!", "filho": "FELIZ ANIVERSÁRIO!", "": "Parabéns! Muitos anos de vida!"},
	"presente": {"mae": "Parabéns, mãe! Chega uma coisa aí hoje.", "pai": "Parabéns, pai. Mandei um presente.", "filho": "FELIZ ANIVERSÁRIO! Olha debaixo da cama!", "": "Parabéns! Chega uma coisa aí hoje."}}
const GIFT := {"mae": 120, "pai": 110, "irmao": 100, "par": 180, "filho": 90, "amigo": 80, "casa": 100}
const GLAD := {
	"mae": [["Você lembrou! Estou de avental novo e a casa cheira a bolo.", "Era só isso que eu queria hoje. O resto é fermento."], ["Chegou! Não precisava. Já estou usando.", "Abri, chorei, mostrei para a rua inteira."]],
	"pai": [["Obrigado. Estou ficando novo.", "Lembrou, é? Está certo."], ["Serviu. Você lembrou o meu número.", "Sua mãe disse que não precisava. Eu achei que precisava."]],
	"irmao": [["Lembrou sozinh{o|a} ou a mãe avisou? Não responde.", "Valeu! Estou oficialmente mais velh[o|a] e igualzinh[o|a]."], ["É EXATAMENTE o que eu queria. Como você sabia?", "Vou usar hoje, amanhã e no seu aniversário."]],
	"par": [["Você lembrou antes do café. Estou anotando isso.", "Agora vem aqui falar de novo, de perto."], ["Eu disse que não queria nada. Ainda bem que você não me escuta.", "É lindo. Você escolheu sozinh{o|a}? É lindo mesmo assim."]],
	"filho": [["VOCÊ LEMBROU! Eu tenho #anos agora!", "Posso ficar acordad[o|a] até tarde?"], ["EU AMEI! É igual ao do desenho!", "Dormi com ele. Ele ronca."]],
	"amigo": [["Olha quem lembrou! Estou emocionad[o|a] e um pouco bêbad[o|a].", "Valeu. Hoje ninguém fala de trabalho."], ["Você não existe. Vou guardar a caixa também.", "Abri no meio do bar. Aplaudiram."]],
	"casa": [["Obrigado por lembrar."], ["Chegou. Que carinho."]],
}
const CAME := ["Você veio no dia certo. Isso não se compra.", "Ainda tem bolo. Você comeu metade, mas tem."]
## O dia do atleta.
const MINE := {
	"mae": ["Há #anos anos você chegou gritando. Nunca mais parou. Parabéns, meu amor.", "Parabéns! Nasceu às cinco da manhã. Você já tinha horário de treino.", "#anos anos e eu ainda passo no seu quarto para ver se está frio. Parabéns."],
	"pai": ["Parabéns. Cresceu.", "#anos anos. Passou rápido. Parabéns.", "Feliz aniversário. Comprei um refrigerante grande."],
	"irmao": ["PARABÉNS, VELH{O|A}! Comprei um presente para mim em sua homenagem.", "#anos anos e nenhum juízo. Parabéns!", "Feliz aniversário! A mãe chorou. Eu não. Quase."],
	"par": ["Acorda. Tem uma vela num ovo cozido. Foi o que a dieta deixou.", "Parabéns para a minha pessoa favorita de short curto.", "#anos anos. Quero ver todos os outros."],
	"filho": ["PARABÉNS! Você tem #anos! É MUITO!", "Fiz um cartão. Você está voando nele."],
	"amigo": ["Parabéns, lenda! Hoje você paga. Brincadeira. Mais ou menos.", "#anos anos de você e eu sobrevivi a quase todos. Parabéns!", "Feliz aniversário! Lembra do bolo que caiu no chão e a gente comeu? Saudade daquele chão."],
	"tecnico": ["Aniversário? #anos anos, #anos sprints. Traz água.", "Parabéns. Hoje o aquecimento é por minha conta.", "Parabéns. Amanhã você tem um ano a mais e a mesma guarda baixa."],
	"casa": ["Parabéns! Estamos todos com você hoje."],
	"empresario": ["Parabéns! Comecei a negociar a sua próxima idade."],
}


# --- Calendário -----------------------------------------------------------------------------------

## "natal", "virada" ou "": o que esta semana traz. As semanas começam na segunda.
static func season(week: int) -> String:
	for d in 7:
		var day := GameWorld.date_of(week, d)
		if int(day.month) == 12 and int(day.day) == 24:
			return "natal"
		if int(day.month) == 12 and int(day.day) == 31:
			return "virada"
	return ""


## Dia e mês de nascimento de alguém da casa, fixos para sempre.
static func born(p: Dictionary) -> Array:
	var h := absi(hash([int(p.get("face", 0)), String(p.get("name", "")), "niver"]))
	return [1 + (h / 31) % 28, 1 + h % 12]


static func own_day(f: Fighter) -> Array:
	return [1 + absi(hash([f.id, "niver"])) % 28, clampi(f.birth_month, 1, 12)]


static func falls(week: int, day: Array) -> bool:
	for d in 7:
		var t := GameWorld.date_of(week, d)
		if int(t.month) == int(day[1]) and int(t.day) == int(day[0]):
			return true
	return false


static func birthday(w: GameWorld, p: Dictionary) -> bool:
	return GIFT.has(String(p.k)) and String(p.k) != "casa" and not bool(p.get("gone", false)) and not p.has("fid") and falls(w.week, born(p))


## Quantos anos a pessoa faz neste aniversário.
static func turns(w: GameWorld, p: Dictionary) -> int:
	return maxi(1, People.age(w, p))


# --- Conversa -------------------------------------------------------------------------------------

static func band(p: Dictionary) -> String:
	return "perto" if float(p.bond) >= 62.0 else ("morno" if float(p.bond) > 34.0 else "longe")


static func opener(w: GameWorld, _f: Fighter, p: Dictionary) -> String:
	var when := season(w.week)
	if when != "":
		return String(WISH[when])
	var rows: Array = (ASK.get(String(p.k), []) as Array) + (ASK[""] as Array)
	return String(rows[absi(hash([w.week, int(p.id), "oi"])) % rows.size()])


## O que está acontecendo na vida dele agora, do que mais pesa ao que menos pesa.
static func moments(w: GameWorld, f: Fighter) -> Array:
	var out: Array = []
	var when := season(w.week)
	if when != "":
		out.append(when)
	if not f.injury.is_empty():
		out.append("machucado")
	var b := RT.bout(w, f)
	if b != null and b.week - w.week <= 2:
		out.append("peso")
	if Am.on(w):
		var log: Array = Am.state(w).get("log", [])
		if not log.is_empty() and w.week - int((log.back() as Dictionary).w) <= 3:
			out.append("medalha" if int((log.back() as Dictionary).place) <= 3 and String((log.back() as Dictionary).k) != "inter" else "")
	elif not f.history.is_empty():
		var h: Dictionary = f.history.back()
		if w.week - int(h.week) <= 3:
			out.append("venceu" if String(h.res) == "V" else ("perdeu" if String(h.res) == "D" else ""))
	if w.rank_of(f) == 0:
		out.append("cinturao")
	if maxf(0.0, Fortuna.cash(f)) + maxf(0.0, w.user_team().balance) < 350.0:
		out.append("liso")
	return out.filter(func(k: String) -> bool: return k != "")


## A resposta a um "oi": [chave da memória, frases]. A da hora vem primeiro; cada uma descansa muitos meses.
static func reply(w: GameWorld, f: Fighter, p: Dictionary) -> Array:
	var k := String(p.k)
	var near := band(p)
	var mine: Dictionary = MOMENTS.get(k, {})
	if near != "longe":
		var used: Dictionary = w.athlete.get("falas", {})
		var clock: Dictionary = w.athlete.get("falas_w", {})
		for m: String in moments(w, f):
			if not mine.has(m):
				continue
			var key := "mom_%s_%s" % [k, m]
			var rows: Array = mine[m]
			if (used.get(key, []) as Array).size() >= rows.size():
				if w.week - int(clock.get(key, -999)) < AGAIN:
					continue
				used.erase(key)
			clock[key] = w.week
			w.athlete["falas_w"] = clock
			return [key, rows]
	return ["papo_" + k + near, (SMALL[k] as Dictionary)[near]]


static func seen(p: Dictionary) -> Array:
	return (SEEN.get(String(p.k), []) as Array) + (SEEN[""] as Array)


static func cheer(p: Dictionary, gift: bool) -> String:
	var rows: Dictionary = CHEER["presente" if gift else "oi"]
	return String(rows.get(String(p.k), rows[""]))


## Condições que só estas conversas usam. null = não é comigo.
static func holds(w: GameWorld, f: Fighter, key: String) -> Variant:
	match key:
		"nunca":
			return false
		"natal", "virada":
			return season(w.week) == key
		"no_camp":
			return RT.bout(w, f) != null
		"comeco":
			return w.week - int(w.athlete.get("start", 0)) <= 50
		"rodado":
			return w.week - int(w.athlete.get("start", 0)) >= 40
		"tem_mae":
			return not People.one(w, "mae").is_empty()
		"lutou":
			if Am.on(w):
				var log: Array = Am.state(w).get("log", [])
				return not log.is_empty() and w.week - int((log.back() as Dictionary).w) <= 4
			return not f.history.is_empty() and w.week - int((f.history.back() as Dictionary).week) <= 5
		"filho_pequeno":
			var kid := People.one(w, "filho")
			return not kid.is_empty() and People.age(w, kid) >= 5 and People.age(w, kid) <= 9
	return null
