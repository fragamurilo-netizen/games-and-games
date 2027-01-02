extends RefCounted
## A vida de quem ainda luta de graça: a passagem que custa um mês de trabalho, o chefe e a escala, a mãe que não
## consegue olhar, o rival que aparece em toda chave e as primeiras pessoas de fora que reparam nele. O formato é o de
## athlete_story_book.gd; quem faz andar é athlete_story.gd, e uma história daqui só começa enquanto ele é amador.
##
## Só daqui: "cup" [com medalha, sem medalha] espera o campeonato acabar; "pro_vem" espera a assinatura como
## profissional; "arquibancada" leva a pessoa ao campeonato; "emprego" troca de trabalho; "gancho" semanas de punição;
## "mensalidade" semanas sem pagar a academia; "contrata" [tipo, comissão] faz de quem escreve o empresário.
## Marcas a mais: #camp (nome do campeonato) e #riv (o rival).
const Am := preload("res://scripts/systems/amateur_circuit.gd")
const People := preload("res://scripts/systems/athlete_people.gd")
const Day := preload("res://scripts/systems/gym_day.gd")
const RT := "res://scripts/systems/athlete_camp.gd"
const KEYS := ["amador", "inscrito", "am_perto", "am_longe", "am_medalha", "am_grande", "am_ko", "am_duro", "am_convoca", "am_corte", "am_quase", "trabalha", "sem_aula", "jovem", "salao"]

const STORIES := {
	# --- O dinheiro e o caminho ------------------------------------------------------------------
	"am_rifa": {"who": "amigo", "when": ["am_duro"], "min": 2, "cool": 34, "w": 2.6, "s": {
		"a": {"t": ["Vi quanto custa a viagem: #camp. Em pizza dá umas noventa.", "Deixa comigo, vou fazer uma rifa. Já tenho até o prêmio: a cesta que a minha tia ganhou em outra rifa."], "o": [
			["Faz. Eu vendo na academia.", {"v": 4, "cond": -1, "em": ["deu", 2]}, "O número um já é meu."],
			["Quem comprar escolhe a minha música de entrada.", {"v": 5, "em": ["musica", 2]}, "Isso é genial. Péssimo, mas genial."],
			["Não quero pedir dinheiro para ninguém.", {"v": -1, "resp": 1}, "Ninguém pede nada, eu vendo número. Mas tá, você que sabe."]]},
		"deu": {"t": ["Vendi cento e doze números. Quem ganhou foi o açougueiro.", "Sobraram #val e uma linguiça. A linguiça eu já comi."], "val": "meia_viagem", "fx": {"cash": "val", "moral": 3, "v": 2}},
		"musica": {"t": ["Acabaram os números em dois dias. Quem ganhou foi a moça da lotérica.", "Você vai entrar com música de casamento. Em compensação, entraram #val."], "val": "meia_viagem", "fx": {"cash": "val", "moral": 4, "pop": 0.4, "v": 2}}}},
	"am_van": {"who": "colega", "when": ["inscrito", "am_perto", "am_longe"], "min": 3, "cool": 30, "w": 2.2, "s": {
		"a": {"t": ["A equipe vai de van. Onze horas, oito pessoas e um motorista que canta.", "Sobrou um lugar. Dá para devolver a sua passagem e guardar o dinheiro."], "o": [
			["Guarda a janela para mim.", {"v": 8, "cash": "van", "cond": -4, "cup": ["volta_m", "volta_n"]}, "Janela é de quem chega primeiro. Cinco da manhã."],
			["Vou por conta própria. Preciso chegar inteir{o|a}.", {"v": -3, "cond": 2}, "Justo. Eu te mando foto da van quebrada."]]},
		"volta_m": {"t": ["Você dormiu a volta inteira com a medalha no pescoço e a boca aberta.", "Tenho foto. Tenho várias."], "fx": {"v": 6, "moral": 4}},
		"volta_n": {"t": ["Ninguém falou nada nas primeiras quatro horas.", "Na quinta o motorista errou a entrada e a van inteira riu até chorar. Você também. Eu vi."], "fx": {"v": 6, "moral": 5}}}},
	"am_exame": {"who": "novo:federacao", "when": ["inscrito"], "min": 3, "cool": 44, "w": 1.5, "s": {
		"a": {"t": ["Aqui é da secretaria da federação. Os seus exames venceram.", "Sem papel novo não tem balança."], "o": [
			["Faço no laboratório hoje.", {"cash": -140, "em": ["ok", 1]}, "Manda a foto do laudo. Legível, por favor."],
			["Vou no posto de saúde.", {"cond": -2, "sorte": [0.72, "ok", "tarde", 1]}, "Boa sorte com a fila."]]},
		"ok": {"t": ["Laudo recebido. Coração, olho e cabeça em ordem.", "Da cabeça eu tenho as minhas dúvidas, mas está assinado."], "fx": {"v": 4, "moral": 1}},
		"tarde": {"t": ["O prazo era cinco da tarde. O seu papel chegou às cinco e vinte.", "Paga a taxa de atraso e eu não vi o relógio."], "fx": {"cash": -90, "v": 1}}}},
	"am_turno": {"who": "novo:patrao", "when": ["inscrito", "am_perto", "trabalha"], "min": 4, "cool": 34, "w": 2.4, "s": {
		"a": {"t": ["O turno de sábado é seu.", "Eu sei do campeonato. Também sei da escala."], "o": [
			["Troco com alguém e faço os dois domingos seguintes.", {"v": 8, "cond": -4, "cup": ["m", "n"]}, "Os dois. Vou cobrar os dois."],
			["Sábado eu luto. Pode descontar.", {"v": -6, "cash": -110, "sorte": [0.3, "rua", "passou", 1]}, "Vou descontar mesmo."],
			["Vem ver. Eu consigo um lugar.", {"v": 12, "cup": ["m", "n"]}, "Lugar onde, na arquibancada de cimento? Que horas?"]]},
		"m": {"t": ["Pendurei a sua foto do lado do relógio de ponto.", "Atraso continua sendo atraso. Mas agora todo mundo sabe de quem."], "fx": {"v": 10, "moral": 4, "cash": 120}},
		"n": {"t": ["Não ganhou. E ninguém aqui aguentava um round daquilo, nem eu.", "Segunda, sete e meia."], "fx": {"v": 6, "moral": 3}},
		"rua": {"t": ["Arrumei outra pessoa para a sua vaga.", "Não é pessoal. É escala."], "fx": {"emprego": "nada", "moral": -5, "v": -10}},
		"passou": {"t": ["Passou. Da próxima vez me avisa com um mês."], "fx": {"v": 2}}}},
	# --- Casa --------------------------------------------------------------------------------------
	"am_estudo": {"who": "mae", "when": ["jovem"], "min": 5, "cool": 0, "w": 1.5, "s": {
		"a": {"t": ["A matrícula do curso vence sexta.", "Não estou pressionando. Estou avisando que vence sexta."], "o": [
			["Vou estudar à noite.", {"v": 7, "cond": -4, "em": ["prova", 12]}, "Então eu passo o uniforme. Tem uniforme? Se tiver, eu passo."],
			["Este ano eu tranco. Só este.", {"v": -3, "em": ["cobra", 24]}, "Anotei no calendário. De caneta."],
			["Mãe, eu vou viver disso.", {"v": -5, "moral": 3, "em": ["cobra", 24]}, "Seu tio também ia viver de bola. Hoje ele vende pneu e é feliz. Só estou contando."]]},
		"prova": {"t": ["Chegou a sua nota. Oito, com o olho roxo.", "A professora perguntou se estava tudo bem em casa. Eu disse que em casa estava. O problema era o sábado."], "fx": {"v": 7, "moral": 4, "kin": 2}},
		"cobra": {"t": ["O calendário me avisou hoje.", "E aí? Volta para o curso ou eu compro mais prego para pendurar medalha?"], "o": [
			["Compra prego.", {"v": 5, "moral": 4}, "Comprei de aço. Não me faz passar vergonha com o prego."],
			["Volto, meio período.", {"v": 8, "cond": -3, "em": ["prova", 12]}, "Eu sabia que aquela caneta era boa."]]}}},
	"am_medo": {"who": "mae", "when": ["inscrito"], "min": 2, "cool": 40, "w": 2.4, "s": {
		"a": {"t": ["Não vou conseguir olhar.", "Mas também não vou conseguir ficar em casa."], "o": [
			["Vem. Fica de costas, se precisar.", {"v": 5, "arquibancada": true, "cup": ["m", "n"]}, "De costas eu escuto pior ainda. Que horas começa?"],
			["Fica em casa, mãe. Eu ligo entre uma luta e outra.", {"v": 2, "cup": ["cm", "cn"]}, "Liga mesmo. Nem que seja para respirar no telefone."]]},
		"m": {"t": ["Fiquei de olho fechado em quase tudo. Abri na hora da medalha.", "Pus ela no pescoço do santo da sala. Depois eu devolvo."], "fx": {"v": 9, "moral": 5, "kin": 2}},
		"n": {"t": ["Você perdeu e foi abraçar {o outro|a outra}.", "Eu não entendo vocês. Mas eu entendi você."], "fx": {"v": 9, "moral": 6}},
		"cm": {"t": ["Atendi com a panela na mão e gritei tanto que queimou o arroz.", "Traz a medalha domingo. Arroz eu faço outro."], "fx": {"v": 7, "moral": 4}},
		"cn": {"t": ["Pelo jeito que você falou alô eu já sabia.", "Vem jantar. Não precisa explicar nada."], "fx": {"v": 7, "moral": 4}}}},
	"am_luva": {"who": "pai", "when": ["tem_pai"], "min": 6, "cool": 0, "w": 1.5, "s": {
		"a": {"t": ["Achei uma caixa no armário.", "Tem uma luva de couro rachado. É minha. Nunca te contei porque foram duas lutas e eu perdi as duas."], "o": [
			["Você lutou, pai?", {"v": 11, "em": ["b", 1]}, "Lutei é uma palavra forte."],
			["Leva ela no próximo campeonato.", {"v": 8, "arquibancada": true, "cup": ["m", "n"]}, "Levo na sacola. Sem mostrar para ninguém."]]},
		"b": {"t": ["A segunda valia um engradado de refrigerante. Perdi por pontos e o outro dividiu comigo na calçada.", "Você já foi mais longe do que eu. Queria que você soubesse que eu sei disso."], "fx": {"v": 6, "moral": 7}},
		"m": {"t": ["Levei a luva e não tive coragem de tirar da sacola.", "Mas ela viu você no pódio. Para ela está bom."], "fx": {"v": 10, "moral": 6, "kin": 2}},
		"n": {"t": ["Agora são três derrotas na família, contando as minhas duas.", "A sua foi a mais bonita de ver."], "fx": {"v": 9, "moral": 5}}}},
	"am_dieta": {"who": "par", "when": ["inscrito", "am_perto"], "min": 3, "cool": 36, "w": 1.7, "s": {
		"a": {"t": ["Faz quatro dias que você senta na mesa e não janta.", "Eu mastigo, você olha. Está ficando estranho."], "o": [
			["Come. Eu gosto de ver.", {"v": 4, "moral": 1, "cup": ["m", "n"]}, "Vou comer lasanha olhando nos seus olhos. Depois não reclama."],
			["Troca o jantar por uma caminhada?", {"v": 9, "rt": {"kg": -0.4}}, "Já estou de tênis."],
			["Janta na sala esta semana. Por favor.", {"v": -6}, "Tá. Avisa quando eu puder voltar para a minha cozinha."]]},
		"m": {"t": ["Reservei uma mesa. Duas sobremesas para cada um.", "A medalha senta na cadeira do lado."], "fx": {"v": 8, "moral": 4}},
		"n": {"t": ["Pus a lasanha no forno.", "Hoje você mastiga e eu olho."], "fx": {"v": 9, "moral": 5}}}},
	"am_video": {"who": "irmao", "when": ["am_medalha"], "min": 2, "cool": 40, "w": 2.2, "s": {
		"a": {"t": ["Fiz um vídeo das suas lutas com a pior música que eu achei.", "Posto?"], "o": [
			["Posta.", {"v": 5, "em": ["b", 1]}, "Já postei faz uma hora. Era só educação."],
			["Troca a música antes.", {"v": 2, "em": ["c", 1]}, "Você não entende de arte."]]},
		"b": {"t": ["Doze mil pessoas viram. Onze mil reclamaram da música.", "As outras mil querem saber quando você luta de novo."], "fx": {"pop": 1.3, "v": 3, "moral": 2}},
		"c": {"t": ["Troquei. Três mil pessoas e um elogio da nossa avó.", "Com a outra música dava o dobro. Só estou falando."], "fx": {"pop": 0.5, "img": 1, "v": 2}}}},
	# --- Academia ----------------------------------------------------------------------------------
	"am_professor": {"who": "tecnico", "when": ["sem_aula"], "min": 4, "cool": 0, "w": 1.6, "s": {
		"a": {"t": ["Preciso de alguém para a turma das quatro. Quinze crianças e um apito.", "Paga pouco. Ensina mais do que paga."], "o": [
			["Pode contar comigo.", {"v": 7, "emprego": "aula", "em": ["b", 7]}, "Regra um: ninguém sobe na grade. Inclusive você."],
			["Não levo jeito com criança.", {"v": -1}, "Nem eu. Faz vinte anos."]]},
		"b": {"t": ["A menina de trança da sua turma ganhou a primeira luta dela.", "Perguntaram com quem ela treina. Ela apontou para você."], "fx": {"v": 5, "moral": 7, "img": 1}}}},
	"am_aluguel": {"who": "tecnico", "when": ["salao"], "min": 12, "cool": 0, "w": 1.4, "s": {
		"a": {"t": ["Subiram o aluguel da academia.", "Se não der para pagar, eu ponho o tatame no meu quintal. Lá em casa ainda não sabem disso."], "o": [
			["Faz um treino aberto. Eu chamo a rua inteira.", {"v": 6, "cond": -3, "em": ["aberto", 2]}, "Põe som. Gente vem quando tem som."],
			["Tenho cento e cinquenta guardados. São seus.", {"cash": -150, "v": 9, "em": ["pagou", 3]}, "Não vou esquecer. E vou te cobrar flexão do mesmo jeito."],
			["Vai dar certo.", {"v": -2}, "Vai. Alguma coisa sempre dá."]]},
		"aberto": {"t": ["Vieram sessenta e três pessoas. Onze se matricularam. Uma quebrou o banco.", "O aluguel está pago. A sua mensalidade, até o fim do trimestre, também."], "fx": {"mensalidade": 13, "v": 8, "moral": 5, "img": 2, "pop": 0.4}},
		"pagou": {"t": ["Fechei o mês no azul por um fio. O fio era você.", "Até o fim do trimestre você não paga mensalidade. Não discute."], "fx": {"mensalidade": 13, "v": 4, "moral": 3}}}},
	"am_nocaute": {"who": "tecnico", "when": ["am_ko"], "cool": 12, "w": 9.0, "s": {
		"a": {"t": ["O médico mandou parar. Está no papel, com carimbo, e não adianta fazer essa cara.", "Tranquei a sua luva no meu armário."], "o": [
			["Estou bem. Quero treinar.", {"v": -3, "em": ["b", 4]}, "Todo mundo que apagou me disse essa frase."],
			["E o que eu faço até lá?", {"v": 6, "rt": {"gas": 4, "read": 4}, "em": ["b", 4]}, "Bicicleta, vídeo e cama. A cabeça sara na cama."]]},
		"b": {"t": ["Abri o armário.", "A luva está aqui. Você pode pegar quando me disser por que ela ficou trancada."], "fx": {"v": 4, "moral": 6}}}},
	"am_comprimido": {"who": "colega", "when": ["am_corte"], "min": 2, "cool": 40, "w": 2.6, "s": {
		"a": {"t": ["Tenho um comprimido que seca três quilos numa noite.", "Todo mundo usa. Ninguém fala."], "o": [
			["Joga isso fora.", {"v": 2, "resp": 2, "em": ["b", 2]}, "Tá, tá. Não conta para #tec."],
			["Me dá um.", {"v": 2, "rt": {"kg": -2.0, "gas": -4}, "cond": -6, "sorte": [0.4, "mal", "nada", 1]}, "Não fui eu que te dei."]]},
		"b": {"t": ["Fui parar no pronto-socorro com aquilo.", "Joguei o resto na privada. Você estava {certo|certa} e eu estava azul."], "fx": {"v": 8, "moral": 1}},
		"mal": {"t": ["Você apagou no chuveiro. Fui eu que te achei.", "Não vou contar para ninguém. Mas nunca mais, entendeu? Nunca mais."], "fx": {"cond": -14, "moral": -5, "rt": {"gas": -8}, "v": 3}},
		"nada": {"t": ["Secou?", "Não faz disso um costume. Eu fiz."], "fx": {"cond": -3}}}},
	"am_colega": {"who": "colega", "when": [], "min": 16, "cool": 0, "w": 1.0, "s": {
		"a": {"t": ["Hoje foi o meu último treino.", "Arrumei emprego com horário. O nenê está chegando e ele não come medalha."], "o": [
			["Vem uma vez por semana. Pela cabeça.", {"v": 8, "em": ["volta", 7]}, "Vou tentar. Não apaga o meu nome do quadro."],
			["Deixa a sua luva comigo. Ela vai lutar por você.", {"v": 11, "moral": 3, "cup": ["m", "n"]}, "Ela tem cheiro de derrota. Mas leva."]]},
		"volta": {"t": ["Apareci na terça. Ninguém comentou nada, só me jogaram a corda.", "Durmo três horas por noite e foi a melhor hora da semana."], "fx": {"v": 6, "moral": 4}},
		"m": {"t": ["Vi a foto do pódio. Aquela pendurada no seu ombro é a minha luva.", "Mostrei para o nenê. Ele babou em cima."], "fx": {"v": 9, "moral": 6}},
		"n": {"t": ["Minha luva continua invicta em fazer gente boa perder.", "Treina. Ela merece outra chance. Você também."], "fx": {"v": 7, "moral": 4}}}},
	# --- Quem aparece ------------------------------------------------------------------------------
	"am_tatuagem": {"who": "amigo", "when": ["inscrito"], "min": 8, "cool": 0, "w": 1.5, "s": {
		"a": {"t": ["Se você subir nesse pódio eu tatuo o seu nome.", "Já paguei o sinal. Não é brincadeira."], "o": [
			["Então separa o dinheiro do resto.", {"v": 5, "moral": 2, "cup": ["m", "n"]}, "Separei. Parcelado."],
			["Você vai se arrepender.", {"v": 4, "cup": ["m", "n"]}, "Você sabe quantas vezes eu já ouvi isso e quantas vezes eu parei."]]},
		"m": {"t": ["Está feito. No pé, para a minha mãe não ver.", "Escreveram com uma letra a mais. Fica valendo."], "fx": {"v": 9, "moral": 6}},
		"n": {"t": ["O tatuador me devolveu o sinal.", "Fiquei triste, olha que coisa. Ganha logo, que o meu pé está vazio."], "fx": {"v": 6, "moral": 4}}}},
	"am_jornal": {"who": "novo:jornalista", "when": ["am_medalha"], "cool": 60, "w": 1.7, "s": {
		"a": {"t": ["Sou do jornal da cidade. A foto da sua medalha sai na página catorze, embaixo do horóscopo.", "Uma frase para a legenda?"], "o": [
			["Ainda não ganhei nada.", {"v": 6, "img": 2, "resp": 1}, "Modéstia dá duas linhas. Serve."],
			["Daqui a três anos vocês me põem na capa.", {"v": 8, "pop": 0.9, "moral": 2, "pro_vem": "capa"}, "Vou guardar essa. Com data."],
			["O que diz o horóscopo?", {"v": 11, "pop": 0.6, "img": 1}, "“Evite conflitos.” Vou publicar a sua cara lendo isso."]]},
		"capa": {"t": ["Lembra da página catorze? O seu contrato saiu na primeira.", "Usei a mesma frase. Você só adiantou a data."], "fx": {"v": 8, "moral": 6, "pop": 1.6}}}},
	"am_rival": {"who": "am_rival", "when": [], "min": 6, "cool": 40, "w": 2.6, "s": {
		"a": {"t": ["Achei o seu perfil.", "A gente vai se cruzar de novo, não vai? Já sei até a cor da sua bandagem."], "o": [
			["Traz dois joelhos bons desta vez.", {"v": -8, "img": -1, "pop": 0.4, "em": ["post", 1]}, "Anotado. Os dois vão na sua direção."],
			["Você me obriga a treinar. Boa sorte até lá.", {"v": 16, "resp": 1, "em": ["dica", 4]}, "Não devia ter dito isso. Agora vou ter que gostar de você."],
			["Quer treinar junto um sábado?", {"v": 12, "tec": -2, "em": ["treino", 2]}, "Sério? Na minha academia vão me chamar de traidor[|a]. Sábado, dez horas."]]},
		"post": {"t": ["Postei a nossa foto da encarada. Pus uma legenda.", "Está rendendo."], "fx": {"pop": 0.7, "pro_vem": "pro"}},
		"dica": {"t": ["Só falo porque eu quero ganhar de você inteir{o|a}.", "Todo mundo do circuito já percebeu que você pisa fundo antes da mão direita. Conserta isso antes da nossa."], "fx": {"rt": {"sharp": 2, "read": 4}, "v": 6, "pro_vem": "pro"}},
		"treino": {"t": ["Não falaram comigo a semana inteira na academia.", "Valeu cada soco. Da próxima eu levo o gelo."], "fx": {"rt": {"gas": 3, "sharp": 4}, "cond": -3, "v": 8, "moral": 3, "pro_vem": "pro"}},
		"pro": {"t": ["Vi a foto do contrato. Bonita a caneta.", "Vou assinar também. Alguém tem que ir atrás de você."], "fx": {"v": 5, "moral": 4}}}},
	"am_agente": {"who": "novo:agente", "when": ["am_grande"], "cool": 0, "w": 3.4, "s": {
		"a": {"t": ["#camp, quarta fila, de boné. Era eu.", "Amador é amador. Mas, quando você assinar, quero ser a segunda ligação."], "o": [
			["Quem é a primeira?", {"v": 12, "pro_vem": "b"}, "A sua mãe. Sempre é."],
			["Manda por escrito o que você consegue.", {"v": 8, "resp": 1, "em": ["papel", 2]}, "Gostei. Quase ninguém pede por escrito."],
			["Não assino nada antes da hora.", {"v": 3, "resp": 1}, "Guarda o meu cartão assim mesmo."]]},
		"papel": {"t": ["Mandei três páginas. Lê com alguém que não goste de mim.", "Os eventos que me devem favor estão na terceira."], "fx": {"v": 4, "pro_vem": "b"}},
		"b": {"t": ["Soube que você assinou.", "Tenho três eventos querendo um nome novo no seu peso. Trabalha comigo? Fico com quinze por cento."], "o": [
			["Fechado. Atende o telefone por mim.", {"contrata": ["tubarao", 0.15]}, ""],
			["Doze.", {"sorte": [0.55, "doze", "treze", 1]}, "Você aprendeu isso no amador? Me dá uma semana."],
			["Por enquanto eu me viro sozinh{o|a}.", {"v": -4}, "Todo mundo começa dizendo isso. Não perde o cartão."]]},
		"doze": {"t": ["Doze. E eu pago o café.", "Já estou ligando para o primeiro."], "fx": {"contrata": ["tubarao", 0.12]}},
		"treze": {"t": ["Fiz as contas de novo e deu quinze.", "É pegar ou largar."], "o": [
			["Pego.", {"contrata": ["tubarao", 0.15]}, ""],
			["Largo.", {"v": -6, "resp": 1, "fim": true}, "Respeito. Erradíssim{o|a}, mas respeito."]]}}},
	"am_selecao": {"who": "novo:federacao", "when": ["am_convoca"], "cool": 44, "w": 4.5, "s": {
		"a": {"t": ["Aqui é da federação. Saiu a lista da seleção: #camp. O seu nome está nela.", "Pagamos metade da passagem. Qual é o número do agasalho?"], "val": "meia_viagem", "o": [
			["Médio. E obrigad{o|a}. De verdade.", {"v": 8, "cash": "val", "moral": 8, "kin": 2}, "Todo mundo pede grande. Sobra médio, então dei sorte com você."],
			["Preciso da passagem inteira para conseguir ir.", {"v": 3, "moral": 6, "sorte": [0.5, "tudo", "metade", 1]}, "Vou bater em umas portas. Não prometo nada."]]},
		"tudo": {"t": ["Consegui o resto com uma loja de colchão.", "Você vai ter que tirar uma foto deitad{o|a}."], "val": "viagem", "fx": {"cash": "val", "moral": 4, "pop": 0.4}},
		"metade": {"t": ["Não deu. Metade é metade.", "O agasalho é bonito, pelo menos."], "val": "meia_viagem", "fx": {"cash": "val"}}}},
	"am_estreia": {"who": "novo:promotor", "when": ["am_quase"], "min": 8, "cool": 40, "w": 1.9, "s": {
		"a": {"t": ["Perdi um atleta do card da semana que vem. Luta profissional, dinheiro na mão.", "Sei que você ainda é amador{|a}. Isso se resolve com uma assinatura."], "o": [
			["Tenho um campeonato para ganhar primeiro.", {"v": 4, "resp": 1, "tec": 3, "pro_vem": "lembra"}, "Alguém te ensinou essa frase. Guarda o meu número."],
			["Quem está do outro lado?", {"v": 2, "em": ["nome", 1]}, "Ninguém que você conheça. Para falar a verdade, nem eu."],
			["Isso quem decide comigo é #tec.", {"v": 1, "tec": 6}, "Então me passa o telefone de quem manda."]]},
		"nome": {"t": ["Levantei a ficha. Dezenove vitórias, catorze no primeiro round.", "Ainda quer? Porque eu fiz as contas e não dormi."], "o": [
			["Não. E obrigad{o|a} por avisar.", {"v": 14, "resp": 1, "pro_vem": "lembra"}, "Quem faz evento também tem mãe. Ganha esse campeonato."],
			["Quero.", {"v": -3, "tec": -8, "moral": 1}, "Não quer, não. Vou dizer que o seu telefone estava desligado."]]},
		"lembra": {"t": ["Agora sim. Com contrato e com alguém do seu lado.", "Tem vaga nos meus próximos cards. E desta vez eu olhei a ficha antes."], "fx": {"v": 6, "moral": 2}}}},
	"am_galpao": {"who": "novo:galpao", "when": ["inteiro"], "min": 10, "cool": 0, "w": 1.1, "s": {
		"a": {"t": ["Sábado, galpão atrás do mercado. Dois mil na mão, sem médico, sem balança e sem pergunta.", "Me disseram que você aguenta."], "o": [
			["Não. E não me liga mais.", {"resp": 2, "fim": true}, "Tem quem queira."],
			["Manda o endereço.", {"sorte": [0.5, "ganhou", "quebrou", 1]}, "Vem de boné."]]},
		"ganhou": {"t": ["Dois mil, como combinado. O pessoal gostou."], "fx": {"cash": 2000, "cond": -24, "rt": {"sore": 4}, "em": ["soube", 2]}},
		"quebrou": {"t": ["Toma mil. Para o gelo."], "fx": {"cash": 1000, "cond": -20, "machuca_ja": "mao_leve", "em": ["soube", 2]}},
		"soube": {"quem": "tecnico", "t": ["Me mostraram um vídeo de um galpão.", "A federação viu também. São doze semanas fora. E eu ainda não decidi quantas comigo."], "o": [
			["Eu precisava do dinheiro.", {"v": -8, "gancho": 12, "moral": -4, "img": -2}, "Eu também já precisei. Por isso eu sei o que vem depois."],
			["Errei. Não vai ter outra.", {"v": -5, "gancho": 12, "moral": -3, "img": -2}, "Segunda, sete horas. Você limpa o tatame até eu esquecer."]]}}},
	# --- De onde ele veio --------------------------------------------------------------------------
	"am_projeto": {"who": "novo:projeto", "when": ["orig_projeto"], "min": 5, "cool": 0, "w": 2.2, "s": {
		"a": {"t": ["Aqui é do projeto. Tem uma luva sua pendurada na nossa parede.", "As crianças chamam de relíquia. Uma delas perguntou se você já morreu."], "o": [
			["Sábado eu passo aí e provo que não.", {"v": 8, "marca": ["ok", "furo"]}, "Vou servir o lanche mais tarde, então. Senão ninguém presta atenção em você."],
			["Não consigo agora.", {"v": -8}, "Tudo bem. Vou dizer que você está ocupad{o|a} vivendo."]]},
		"ok": {"t": ["Você ensinou o jab para vinte e dois. Vinte e um acertaram a manopla.", "O outro acertou a lâmpada. Ninguém foi embora antes do fim."], "fx": {"v": 14, "moral": 8, "img": 3}},
		"furo": {"t": ["Eles ficaram sentados na calçada até as cinco.", "Eu disse que você tinha luta. Foi a primeira vez que menti para eles."], "fx": {"v": -16, "moral": -5}}}},
	"am_bairro": {"who": "amigo", "when": ["orig_bairro"], "min": 5, "cool": 0, "w": 2.2, "s": {
		"a": {"t": ["Puseram uma faixa com o seu nome na rua de baixo.", "Escreveram errado. Ficou bonito mesmo assim."], "o": [
			["Quem pagou isso?", {"v": 5, "moral": 3, "em": ["quem", 3]}, "Todo mundo deu um pouco. Até o Tonho, que te deve desde os doze anos."],
			["Manda foto.", {"v": 4, "moral": 3, "pop": 0.3, "em": ["quem", 4]}, "Mandei. O cachorro na frente não quis sair."]]},
		"quem": {"t": ["O Tonho perguntou se pode treinar aí com você.", "Ele bate forte e não tem onde gastar isso. Você sabe como termina."], "o": [
			["Traz ele segunda. Sem atraso.", {"v": 9, "resp": 1, "em": ["tonho", 10]}, "Eu busco ele em casa. Por garantia."],
			["Ele dá trabalho.", {"v": -4}, "Você também dava."]]},
		"tonho": {"t": ["Faz dez semanas que o Tonho não falta.", "A mãe dele me parou na rua e não conseguiu falar. Só apertou a minha mão."], "fx": {"v": 9, "moral": 8, "img": 2}}}},
	"am_base": {"who": "novo:selecao", "when": ["orig_selecao"], "min": 5, "cool": 0, "w": 2.2, "s": {
		"a": {"t": ["Aqui é da seleção. A sua vaga ainda está aberta, se enjoou de levar soco.", "Tem cama, comida e fisioterapeuta. Você lembra."], "o": [
			["Já escolhi. Mas obrigad{o|a}.", {"v": 5, "resp": 1, "tec": 5}, "Então ganha. Fica feio para mim se você perder."],
			["Posso passar duas semanas aí?", {"v": 9, "tec": -3, "cond": -4, "rt": {"gas": 6, "pow": 5}, "em": ["volta", 3]}, "Segunda, cinco e meia. O horário você não esqueceu."]]},
		"volta": {"t": ["Você desaprendeu a cair e aprendeu a levantar.", "Diz para #tec que está de parabéns. Só não diz que fui eu."], "fx": {"v": 5, "tec": 5, "moral": 4}}}},
	"am_dono": {"who": "pai", "fora": "mae", "when": ["orig_dono"], "min": 5, "cool": 0, "w": 2.2, "s": {
		"a": {"t": ["Ouvi no vestiário que você só compete porque a academia é nossa.", "Eu podia mandar embora quem falou. Prefiro que você resolva."], "o": [
			["Amanhã eu treino com eles.", {"v": 4, "cond": -4, "resp": 1, "em": ["treinou", 1]}, "Com calma. Eles pagam mensalidade."],
			["Deixa falar.", {"v": 2, "cup": ["m", "n"]}, "Seu avô dizia isso. Com ele também não funcionava."],
			["E não é verdade?", {"v": 2, "moral": -2, "em": ["conversa", 1]}, "Fecha tudo hoje e me espera no tatame."]]},
		"treinou": {"t": ["Os dois perguntaram se você treina na quinta de novo.", "Um deles está com gelo. Feliz, mas com gelo."], "fx": {"v": 5, "moral": 5}},
		"m": {"t": ["Os mesmos dois estavam embaixo da sua foto hoje.", "Contavam para um aluno novo que treinam com você."], "fx": {"v": 6, "moral": 7}},
		"n": {"t": ["Ninguém falou nada no vestiário hoje.", "Deixaram uma fruta no seu armário. Não perguntei quem."], "fx": {"v": 5, "moral": 5}},
		"conversa": {"t": ["Eu dei a chave. Quem acorda às cinco é você.", "{Filho|Filha} de dono tem aos montes. Com calo na mão, eu só conheço {um|uma}."], "fx": {"v": 8, "moral": 7}}}},
	"am_tarde": {"who": "pai", "fora": "mae", "when": ["orig_tarde"], "min": 5, "cool": 0, "w": 2.4, "s": {
		"a": {"t": ["Passei no seu antigo serviço. A mesa continua vazia.", "Não estou mandando. Estou contando."], "o": [
			["Eu não volto.", {"v": -2, "cup": ["m", "n"]}, "Está certo. Está certo nada, mas está certo."],
			["Vem ver um treino antes de falar.", {"v": 5, "em": ["viu", 2]}, "Que horas? Da manhã?"]]},
		"viu": {"t": ["Fiquei perto da porta para poder ir embora. Saí por último.", "Ainda acho loucura. Agora acho uma loucura organizada."], "fx": {"v": 14, "moral": 7}},
		"m": {"t": ["Levei a medalha para mostrar no serviço.", "Falei que a ideia foi minha. Ninguém acreditou."], "fx": {"v": 14, "moral": 7}},
		"n": {"t": ["A mesa continua vazia. Desta vez não fui eu que perguntei, me contaram.", "Come alguma coisa e descansa."], "fx": {"v": 6, "moral": 3}}}},
	"am_nome": {"who": "novo:jornalista", "when": ["orig_nome"], "min": 5, "cool": 0, "w": 2.2, "s": {
		"a": {"t": ["Escrevo sobre luta há vinte anos. Já publiquei o seu sobrenome três vezes.", "A pergunta é chata e eu vou fazer: pesa?"], "o": [
			["Pesa. Eu treino com ele nas costas.", {"v": 9, "pop": 1.0, "img": 2, "em": ["saiu", 1]}, "Já tenho o título."],
			["Pergunta de mim, não da parede de casa.", {"v": 4, "resp": 2, "pop": 0.6, "em": ["sem", 1]}, "Justo. Começo de novo: quem é você?"],
			["Sem entrevista.", {"v": -6}, "Poucas palavras. Isso também é de família."]]},
		"saiu": {"t": ["Saiu hoje. A sua família comprou seis exemplares.", "Quem me contou foi o jornaleiro."], "fx": {"v": 4, "moral": 3, "kin": 3}},
		"sem": {"t": ["Saiu sem citar o seu sobrenome nenhuma vez.", "Quase perdi o emprego. Valeu a pena."], "fx": {"v": 8, "moral": 6, "resp": 1}}}},
}

## Depois do campeonato. "O" ouro, "M" prata ou bronze, "N" sem medalha, "K" quando acabou em nocaute.
const AFTER := {
	"mae": {"O": ["É ouro mesmo? Morde e me conta.", "Arrumei um prego na sala. Estava guardado para hoje.", "Campe{ão|ã}. Escrevi a palavra e fiquei olhando."],
		"M": ["Medalha é medalha. Vou dizer que é de ouro e ninguém confere.", "Você subiu no pódio com uma cara de brav{o|a}. Sorri da próxima, filh{o|a}.", "Já contei para a rua. A rua inteira."],
		"N": ["Você voltou andando. O resto me conta depois.", "Tem comida no fogão. Aqui ninguém pergunta.", "Quantas vezes eu cheguei em casa e falei que não deu? No dia seguinte eu ia de novo."],
		"K": ["Me ligaram da federação. Quase morri antes de falarem que você estava bem.", "Deixa a luz do quarto acesa. Vou olhar de hora em hora."]},
	"pai": {"O": ["Ouro. Está certo.", "Falei no serviço. Me fizeram falar de novo.", "Vem com ela no pescoço. Quero ver de perto."],
		"M": ["Pódio é pódio.", "Quem ganhou de você saiu de lá mancando.", "Bonita. Pesa?"],
		"N": ["Perdeu hoje. E daí? Amanhã levanta cedo.", "O outro lado era bom. Você também é."],
		"K": ["Já estou na estrada.", "Não precisa ser valente comigo. Como está a cabeça?"]},
	"irmao": {"O": ["VOU USAR ESSA MEDALHA NA FESTA DE SÁBADO", "Sou irm[ão|ã] de gente importante. Já mudei o meu perfil.", "Me empresta para uma foto? Eu devolvo. Talvez."],
		"M": ["Contei para todo mundo que foi ouro, então me ajuda.", "Você e a medalha na mesma foto. Fiquei até com ciúme."],
		"N": ["Videogame hoje. Deixo você bater em alguém.", "Foi roubado. Não vi a luta, mas foi roubado."],
		"K": ["Responde. Um ponto já serve.", "Fiquei olhando para o telefone até acabar a bateria."]},
	"par": {"O": ["Campe{ão|ã} e atrasad{o|a} para o jantar. As duas coisas ao mesmo tempo.", "Quero ouvir tudo. Do começo. Sem pular a parte em que você chorou.", "Pode dormir com ela no pescoço. Hoje eu deixo."],
		"M": ["Combina com os seus olhos. Com o roxo também.", "Essa fica do meu lado da cama."],
		"N": ["Vem. Prometo que não vou falar nada. Já falei três coisas, mas agora eu paro.", "Deixa a mala na porta e deita."],
		"K": ["Fica na linha comigo. Não precisa falar.", "Hoje eu te acordo de duas em duas horas. Reclama amanhã."]},
	"filho": {"O": ["Posso dormir com ela?", "Ganhou de quantos?"], "M": ["É de chocolate?", "Essa cor é mais bonita que a amarela."], "N": ["Você deixou ganhar?", "Eu tenho uma medalha de papel. Quer?"], "K": ["Dói?", "Volta logo para casa."]},
	"amigo": {"O": ["Abri a janela e gritei. O vizinho gritou de volta.", "Eu te vi perder corrida para ônibus parado. E agora isso.", "Hoje ninguém paga nada na rua de baixo."],
		"M": ["Pódio! Já falei para todo mundo que eu te ensinei a cair.", "Cabe certinho na minha estante. Só estou avisando."],
		"N": ["Passo aí com pizza e nenhum conselho.", "Quem estava lá viu que foi por pouco. Quem não estava eu já convenci."],
		"K": ["Que susto. Depois a gente ri. Agora não.", "Estou na porta com o seu chinelo e o carregador. Me deixa entrar."]},
	"tecnico": {"O": ["Segunda é folga. Terça a gente vê o que quase deu errado.", "Tantos anos de tatame e eu ainda tremo nessa hora. Não conta.", "Pus a sua foto do lado do extintor, que é para onde todo mundo olha."],
		"M": ["Guarda essa medalha numa gaveta que range. Para lembrar do que faltou.", "Pódio. E você sabe qual foi o erro, não sabe? Então está ótimo."],
		"N": ["Amador serve para isso: errar de graça. Terça, sete horas.", "Assisti de novo na volta. Tem conserto."],
		"K": ["Luva guardada até o médico liberar. Não discute.", "Eu vi que você estava cansad{o|a} e deixei voltar. Essa é minha."]},
}

## Convite recusado em dia de campeonato: não passa na televisão.
const INVITE_NO := {"pai": ["Estou de serviço nesse dia. Me liga na hora.", "Ginásio de manhã eu não consigo. Me manda o resultado de cada uma."],
	"mae": ["Não consigo, filh{o|a}. Meu coração não aguenta.", "São quantas lutas no mesmo dia? Não. Eu fico aqui com a novena."]}
## Longe de casa a passagem também pesa para eles.
const INVITE_FAR := ["É longe e a passagem está cara. Me liga assim que acabar.", "Olhei o preço do ônibus. Não este mês. Grita por mim aí.", "Tão longe assim eu só chego no pódio. Então chega no pódio."]


# --- Quando pode acontecer -----------------------------------------------------------------------

static func last_row(w: GameWorld) -> Dictionary:
	var log: Array = Am.state(w).get("log", [])
	return log.back() if not log.is_empty() else {}


## O próximo campeonato grande em que ele já tem direito de entrar.
static func big_next(w: GameWorld, f: Fighter, weeks: int, kinds: Array) -> Dictionary:
	for ev: Dictionary in Am.calendar(w, f, w.week + 1, w.week + weeks):
		if String(ev.k) in kinds and not (Am.state(w).done as Array).has(int(ev.id)) and Am.earned(w, f, String(ev.k)):
			return ev
	return {}


static func holds(w: GameWorld, f: Fighter, key: String) -> bool:
	if not Am.on(w):
		return false
	var s := Am.state(w)
	var e := Am.entry(w)
	var left := int(e.week) - w.week if not e.is_empty() else 99
	var last := last_row(w)
	var since := w.week - int(last.get("w", -99))
	match key:
		"amador":
			return true
		"inscrito":
			return not e.is_empty() and String(e.k) != "inter" and left >= 1
		"am_perto":
			return left <= 3
		"am_longe":
			return not e.is_empty() and float(Am.KINDS[String(e.k)].trip) >= 200.0
		"am_medalha":
			return since <= 3 and int(last.place) <= 3 and String(last.k) != "inter"
		"am_grande":
			return since <= 6 and int(last.place) <= 3 and String(last.k) in ["nac", "cont", "mun"]
		"am_ko":
			if since > 2 or (last.f as Array).is_empty():
				return false
			var end: Array = (last.f as Array).back()
			return not bool(end[3]) and String(end[4]) in ["KO", "TKO"]
		"am_duro":
			var ev := big_next(w, f, 12, ["est", "nac", "cont", "mun"])
			return not ev.is_empty() and e.is_empty() and Am.price(ev) > Am.wallet(w, f) * 0.8
		"am_convoca":
			var call := big_next(w, f, 12, ["cont", "mun"])
			return not call.is_empty() and (e.is_empty() or int(e.id) == int(call.id))
		"am_corte":
			return left <= 2 and float(load(RT).state(w, f).kg) >= Am.limit(f) * 1.035
		"am_quase":
			return Am.stage(w, f) != "cedo" and left > 1
		"trabalha":
			return String(s.get("job", "nada")) != "nada" and String(s.get("job", "nada")) != "aula"
		"sem_aula":
			return String(s.get("job", "nada")) != "aula"
		"jovem":
			return w.age_of(f) <= 23
		"salao":
			return Day.tier(w) == 0
	if key.begins_with("orig_"):
		return String(f.vida.get("origem", "")) == key.substr(5)
	return false


## O nome do campeonato de que a mensagem fala: o inscrito, o que vem ou o que acabou de passar.
static func cup_name(w: GameWorld, f: Fighter, id: String) -> String:
	if id == "am_agente":
		return String(last_row(w).get("name", ""))
	var ev := big_next(w, f, 14, ["cont", "mun"] if id == "am_selecao" else ["est", "nac", "cont", "mun"])
	if ev.is_empty():
		ev = Am.entry(w)
	return Am.title(ev) if not ev.is_empty() else String(last_row(w).get("name", I18n.t("campeonato")))


## Quanto custa a viagem de que a história fala.
static func trip(w: GameWorld, f: Fighter, id: String) -> float:
	var e := Am.entry(w)
	if id == "am_van" and not e.is_empty():
		return float(Am.KINDS[String(e.k)].trip)
	var ev := big_next(w, f, 14, ["cont", "mun"] if id == "am_selecao" else ["est", "nac", "cont", "mun"])
	return Am.price(ev if not ev.is_empty() else (e if not e.is_empty() else {"k": "est"}))


## O rival das chaves como pessoa: quem mais cruzou com ele, com preferência para quem ganhou.
static func rival(w: GameWorld, _f: Fighter) -> Dictionary:
	var best := {}
	var top := 1.5
	for row: Dictionary in Am.state(w).get("pool", []):
		if int(row.get("pro", -1)) >= 0:
			continue
		var v := float(int(row.met[0]) + int(row.met[1])) + 0.5 * int(row.met[1])
		if v > top:
			top = v
			best = row
	if best.is_empty():
		return {}
	for p: Dictionary in People.all(w):
		if String(p.k) == "rival" and int(p.get("am", -1)) == int(best.id):
			return p
	var o := Am.live(best)
	return People._add(w, {"k": "rival", "first": o.first, "last": o.last, "name": o.display_name(), "fem": 1 if o.is_female() else 0, "age": w.age_of(o), "eth": o.eth, "face": o.face_seed, "am": int(best.id), "nation": o.nation, "bond": 30.0})


## Quem escreve quando o campeonato acaba, e com que palavra.
static func mood(out: Dictionary) -> String:
	if bool(out.miss):
		return "N"
	if int(out.place) == 1:
		return "O"
	if int(out.place) <= 3 and String(out.k) != "inter":
		return "M"
	var end: Dictionary = (out.fights as Array).back() if not (out.fights as Array).is_empty() else {}
	return "K" if not end.is_empty() and not bool(end.won) and String(end.m) in ["KO", "TKO"] else "N"
