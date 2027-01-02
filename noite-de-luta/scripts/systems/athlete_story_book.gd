extends RefCounted
## As histórias da vida do atleta. Só texto e efeito: quem conta, quando pode acontecer, o que dá para responder e o
## que volta semanas depois. Quem faz andar é athlete_story.gd.
##
## Cada história: "who" quem escreve (tipo de pessoa ou "novo:<papel>", que cria um contato), "when" condições (todas),
## "b" faixa de vínculo, "min" semanas de carreira, "cool" semanas até poder repetir (0 = uma vez só), "w" peso,
## "real" também serve para atleta real (não mexe com a família de ninguém).
## Passo: "t" balões na ordem, "o" respostas [fala, efeitos, réplica], "fx" efeitos do próprio passo.
## {o|a} concorda com o atleta, [o|a] com quem escreve. Marcas: #eu #opp #tec #emp #ac #par #cid #val.
const STORIES := {
	# --- Casa --------------------------------------------------------------------------------
	"almoco": {"who": "mae", "when": ["livre"], "b": [30, 101], "min": 2, "cool": 36, "w": 1.3, "s": {
		"a": {"t": ["Domingo tem almoço.", "Fiz a lista e o seu nome está no topo. Vem ou não vem?"], "o": [
			["Eu vou.", {"v": 1, "marca": ["ok", "furo"]}, "Vou avisar todo mundo. Não me deixa na mão."],
			["Vou, mas como pouco. Dieta.", {"v": 1, "marca": ["ok", "furo"]}, "Dieta na minha casa é repetir só uma vez."],
			["Este domingo não dá, mãe.", {"v": -3}, "Tá. Eu congelo um prato."]]},
		"ok": {"t": ["Você repetiu três vezes. Eu não conto para o seu técnico.", "Sua tia quer uma luva autografada. Eu disse que ia ver."], "fx": {"v": 6, "kin": 2, "moral": 4}},
		"furo": {"t": ["Guardei o seu prato até as quatro.", "Depois dei para o cachorro do vizinho."], "fx": {"v": -8, "moral": -2}}}},
	"luz": {"who": "mae", "when": ["cedo"], "min": 4, "cool": 0, "w": 1.1, "s": {
		"a": {"t": ["Não queria te pedir isso.", "A luz veio o dobro e este mês entrou menos dinheiro em casa. São #val.", "Se der, ajuda. Se não der, a gente se vira."], "val": 600, "o": [
			["Manda o boleto. Eu pago.", {"cash": -600, "v": 7, "kin": 2, "em": ["volta", 9]}, "Deus te pague. Ou Ele ou eu, um dos dois."],
			["Pago metade agora.", {"cash": -300, "v": 3, "em": ["volta", 9]}, "Metade já acende a geladeira."],
			["Estou sem dinheiro também.", {"v": -3}, "Eu sei, filh{o|a}. Esquece que eu falei."]]},
		"volta": {"t": ["Chegou uma caixa aí? É nossa.", "Seu pai voltou a pegar serviço. Ele não vai falar nada, então falo eu: a corda nova e a pomada foram ideia dele."], "fx": {"moral": 4, "v": 3, "pai": 4}}}},
	"irmao_luta": {"who": "irmao", "when": ["irmao_novo"], "min": 6, "cool": 0, "w": 1.4, "s": {
		"a": {"t": ["Não conta para a mãe.", "Estou treinando faz três semanas. Academia perto do mercado, escondid[o|a]."], "o": [
			["Conta você para ela. E treina sério.", {"v": 4, "em": ["contou", 5]}, "Você acha que ela me mata antes ou depois do jantar?"],
			["Vem treinar comigo.", {"v": 8, "tec": -1, "em": ["junto", 4]}, "Sério? Sério mesmo? Eu já estou com a mochila."],
			["Esquece isso. Eu sei quanto custa.", {"v": -7, "em": ["longe", 6]}, "Engraçado. Para você valeu a pena."]]},
		"contou": {"t": ["Contei. Ela ficou dois dias sem falar comigo e hoje lavou a minha bermuda de treino.", "Domingo tem campeonatinho. Você vai?"], "o": [
			["Vou estar na grade.", {"v": 2, "marca": ["foi", "nao_foi"]}, "Vou avisar o meu técnico. Ele vai surtar."],
			["Tenho treino. Me manda o vídeo.", {"v": -3, "em": ["video", 1]}, "Beleza. Eu mando."]]},
		"foi": {"t": ["Perdi no detalhe.", "Mas você gritou mais que o meu técnico. Nunca tinha olhado para o lado e visto você na grade."], "fx": {"v": 9, "moral": 4, "kin": 1}},
		"nao_foi": {"t": ["Você falou que vinha.", "Eu fiquei olhando para a porta até chamarem o meu nome."], "fx": {"v": -10, "moral": -3}},
		"video": {"t": ["Mandei o vídeo. Perdi por pontos.", "A mãe disse que eu puxei a sua guarda baixa."], "fx": {"v": 1}},
		"junto": {"t": ["Seu técnico me fez pular corda até ver estrela.", "Volto amanhã."], "fx": {"v": 5, "moral": 3, "em": ["junto2", 16]}},
		"junto2": {"t": ["Lutei hoje. Ganhei. Não te contei antes porque você ia querer dar palpite.", "Terminei com aquela mão que você me ensinou no estacionamento."], "fx": {"v": 6, "moral": 6}},
		"longe": {"t": ["Estou em outra academia.", "Sem palpite seu é até melhor."], "o": [
			["Posso ir ver um treino?", {"v": 9, "moral": 1}, "Quinta, sete da noite. Não traz conselho."],
			["Boa sorte então.", {"v": -2}, "Valeu."]]}}},
	"mae_ver": {"who": "mae", "when": ["perto"], "min": 3, "cool": 52, "w": 1.6, "s": {
		"a": {"t": ["Não vou assistir. Já estou avisando.", "Fico na cozinha com a torneira aberta e o pessoal grita da sala."], "o": [
			["Vem desta vez. Preciso de você lá.", {"v": 4, "torce": true, "luta": ["lav", "lad"]}, "Você não devia pedir assim. Qual é o ônibus?"],
			["Tudo bem. Ligo assim que acabar.", {"v": 2, "luta": ["cav", "cad"]}, "Liga mesmo. Antes de ligar para o mundo."],
			["É só uma luta, mãe.", {"v": -3}, "Para você é."]]},
		"lav": {"t": ["Eu vi. Com a mão no olho, mas vi.", "Fecha a boca quando ganha, que entra mosca."], "fx": {"v": 9, "moral": 6, "kin": 2}},
		"lad": {"t": ["Fui a primeira a levantar e a última a sentar.", "Passa em casa. Tem sopa e ninguém vai falar de luta."], "fx": {"v": 8, "moral": 5}},
		"cav": {"t": ["Você disse que ligava. Eu soube pelo vizinho, gritando no corredor."], "o": [
			["Foi uma loucura lá dentro. Desculpa.", {"v": 2}, "Eu sei. Estou brigando de alegria."],
			["Estou indo aí agora.", {"v": 6, "moral": 2, "cond": -2}, "Então compra pão."]]},
		"cad": {"t": ["O telefone não tocou e eu já entendi.", "Você está inteir{o|a}? É só isso que eu quero saber."], "o": [
			["Estou. Só o orgulho que não.", {"v": 5, "moral": 4}, "Orgulho desincha com gelo também."],
			["Depois a gente fala.", {"v": -2}, "Tá. Eu fico acordada mesmo."]]}}},
	"joelho_pai": {"who": "mae", "when": ["tem_pai", "sem_semana"], "min": 20, "cool": 0, "w": 1.0, "s": {
		"a": {"t": ["Seu pai vai operar o joelho semana que vem. Ele mandou não te contar.", "Então não fui eu."], "o": [
			["Vou ficar com vocês no hospital.", {"v": 3, "marca": ["ok", "furo"]}, "Ele vai fingir que não queria. Vem assim mesmo."],
			["Eu pago o quarto particular.", {"cash": -2200, "v": 5, "pai": 4, "em": ["quarto", 2]}, "Filh{o|a}, isso é dinheiro de camp. Obrigada."],
			["Não posso sair agora, mãe.", {"v": -6, "pai": -4}, "Eu avisei que ele falou para não contar."]]},
		"ok": {"t": ["Acordou da anestesia e perguntou quem ganhou.", "Achou que a luta era sua. Quando te viu na cadeira, disfarçou que estava com sono."], "fx": {"v": 5, "pai": 12, "moral": 5}},
		"furo": {"t": ["Ele perguntou de você na saída do centro cirúrgico.", "Eu disse que você estava treinando. Ele falou: então está certo. Não estava certo."], "fx": {"v": -9, "pai": -8, "moral": -4}},
		"quarto": {"t": ["Seu pai reclamou do preço da janela do quarto.", "E contou para a enfermeira, para o médico e para o homem do lanche quem pagou."], "fx": {"pai": 4, "moral": 3}}}},
	"pai_conselho": {"who": "pai", "when": ["crise"], "min": 8, "cool": 40, "w": 1.4, "s": {
		"a": {"t": ["Vi a luta.", "Não entendo desse negócio de chão. Mas eu entendo de chegar em casa depois de um dia ruim."], "o": [
			["Como você fazia?", {"v": 7, "moral": 5}, "Sentava no degrau da porta cinco minutos. Entrava só quando a cara já não era do serviço."],
			["Estou pensando em parar.", {"v": 4, "em": ["parar", 2]}, "Então pensa descansado. Cansado a gente só pensa besteira."],
			["Agora não, pai.", {"v": -4}, "Está certo."]]},
		"parar": {"t": ["Passei na frente da sua academia hoje.", "A luz estava acesa. Achei que você ia gostar de saber que eu olho."], "fx": {"v": 5, "moral": 4}}}},
	"aposta_pai": {"who": "pai", "when": ["luta"], "min": 10, "cool": 0, "w": 0.9, "s": {
		"a": {"t": ["Apostei um churrasco com o pessoal do serviço que você ganha de #opp.", "São catorze pessoas. Não quero te pressionar."], "o": [
			["Pode comprar a carne.", {"v": 4, "luta": ["ganhou", "perdeu"]}, "Já comprei."],
			["Pai, para de apostar em mim.", {"v": 1, "luta": ["ganhou", "perdeu"]}, "Em quem eu vou apostar, no outro?"]]},
		"ganhou": {"t": ["Sábado, na laje. Você corta a primeira fatia.", "O chefe pediu foto com você e eu disse que precisava ver a sua agenda."], "fx": {"v": 8, "moral": 5}},
		"perdeu": {"t": ["Paguei o churrasco. Ninguém riu de você.", "O Nelson tentou. Eu servi a dele queimada."], "fx": {"v": 7, "moral": 4, "cash": -150}}}},
	# --- Amor --------------------------------------------------------------------------------
	"namoro": {"who": "novo:paquera", "when": ["solteiro", "livre"], "min": 5, "cool": 50, "w": 1.3, "s": {
		"a": {"t": ["Oi. Você não me conhece, mas salvei o seu lugar na fila da padaria terça-feira.", "Peguei o seu número com a moça do caixa. Ela torce para você."], "o": [
			["Você era quem levou o último pão de queijo.", {"v": 12, "em": ["b", 2]}, "Levei. E faria de novo."],
			["Estou focad{o|a} na carreira agora.", {"v": -30, "fim": true}, "Entendi. Boa sorte na próxima. De verdade."]]},
		"b": {"t": ["Vi uma luta sua.", "Precisei pausar duas vezes. Você janta sexta ou só come frango de pote?"], "o": [
			["Janto. Escolhe o lugar.", {"cash": -120, "v": 14, "marca": ["c", "furo"]}, "Lugar com cadeira. Nada de tatame."],
			["Só depois da próxima luta.", {"v": -4, "em": ["d", 6]}, "Vou cobrar."]]},
		"c": {"t": ["Você passou a noite inteira com o celular virado para baixo.", "Foi a coisa mais bonita que fizeram por mim este ano."], "fx": {"v": 18, "vira": "par", "moral": 6}},
		"d": {"t": ["Passou a próxima luta e a seguinte. Vim cobrar."], "o": [
			["Hoje. Passo aí às oito.", {"cash": -120, "v": 16, "vira": "par", "moral": 5}, "Oito e um eu já fui embora."],
			["Não vai dar certo com a minha rotina.", {"fim": true}, "Pelo menos você avisa. Se cuida."]]},
		"furo": {"t": ["Esperei quarenta minutos. O garçom me trouxe uma sobremesa por pena.", "Boa sorte com tudo."], "fx": {"v": -40, "moral": -3, "fim": true}}}},
	"aniversario": {"who": "par", "when": ["perto"], "min": 20, "cool": 52, "w": 1.5, "s": {
		"a": {"t": ["Olhei o calendário.", "Nosso aniversário cai na semana da sua luta. De novo."], "o": [
			["Depois da luta eu sou {todo seu|toda sua}.", {"v": 1, "luta": ["v", "d"]}, "Vou guardar essa mensagem para usar contra você."],
			["Comemora comigo hoje. Sem bolo.", {"cond": -2, "v": 8, "moral": 4}, "Duas velas numa batata-doce. Eu aceito."],
			["Não consigo pensar nisso agora.", {"v": -8}, "Percebi."]]},
		"v": {"t": ["Ganhou, deu entrevista, tirou foto com meio ginásio.", "Agora é a minha vez. Desliga esse telefone."], "fx": {"v": 9, "moral": 4}},
		"d": {"t": ["Cancelei o restaurante.", "Comprei gelo, filme ruim e sorvete. O sorvete é para o olho. A gente divide."], "fx": {"v": 10, "moral": 7}}}},
	"apartamento": {"who": "par", "when": ["grana", "casa_sobe"], "b": [55, 101], "min": 26, "cool": 60, "w": 1.5, "s": {
		"a": {"t": ["Achei um lugar com janela de verdade.", "Dá para ouvir passarinho. Aqui a gente ouve o vizinho escovar o dente. Entrada de #val."], "val": "casa", "o": [
			["Marca a visita.", {"v": 4, "em": ["b", 1]}, "Sábado às dez. Vai de camisa."],
			["Ainda não. Uma lesão e a gente não paga.", {"v": -2, "moral": -1}, "Você tem razão. Odeio quando você tem razão."]]},
		"b": {"t": ["A corretora reconheceu você e baixou a taxa.", "É agora ou é de outra pessoa."], "val": "casa", "o": [
			["Assina.", {"casa": 1, "v": 10, "moral": 8, "kin": 2}, "Assinei. Estou chorando no elevador. Tem elevador!"],
			["Vamos esperar mais uma luta.", {"v": -4}, "Tá. A janela espera."]]}}},
	"pedido": {"who": "par", "when": ["namora", "livre"], "b": [78, 101], "min": 50, "cool": 50, "w": 1.6, "s": {
		"a": {"t": ["Minha avó perguntou se você é de verdade ou se eu inventei.", "O que eu falo para ela?"], "o": [
			["Fala que eu quero casar com você.", {"v": 15, "casa_com": true, "moral": 10, "kin": 4, "em": ["festa", 8]}, "Espera. Isso foi agora? Foi assim? SIM."],
			["Fala que eu levo um bolo domingo.", {"v": 3, "marca": ["bolo", "furo"]}, "Ela gosta de coco."]]},
		"bolo": {"t": ["Minha avó guardou a forma do bolo.", "Ela disse que é para você voltar. Ela não faz isso com ninguém."], "fx": {"v": 6, "moral": 3}},
		"furo": {"t": ["Ela arrumou a mesa para três.", "Não faz isso com ela de novo."], "fx": {"v": -9}},
		"festa": {"t": ["Achei o vídeo da festa.", "Seu técnico dançando. Eu vou guardar isso para quando ele te xingar."], "fx": {"v": 4, "tec": 3, "moral": 4, "cash": -2500}}}},
	"bebe": {"who": "par", "when": ["casado_ou_junto", "sem_bebe"], "b": [60, 101], "min": 60, "cool": 110, "w": 1.1, "s": {
		"a": {"t": ["Está sentad{o|a}?", "Senta.", "Vamos ser um a mais aqui em casa."], "o": [
			["Repete. Devagar.", {"v": 10, "moral": 10, "em": ["barriga", 14]}, "UM. A. MAIS."],
			["E a minha carreira?", {"v": -12, "moral": 3, "em": ["barriga", 14]}, "Ela vai ter plateia. Foi isso que você ouviu?"]]},
		"barriga": {"t": ["Chuta toda vez que eu ponho vídeo de luta sua.", "Acho que já tem lado favorito."], "fx": {"moral": 3, "v": 2, "em": ["nasce", 16]}},
		"nasce": {"t": ["Nasceu.", "Mão fechada, cara de brav[o|a]. Não sei de quem puxou."], "fx": {"bebe": true, "v": 8, "moral": 14, "kin": 5}}}},
	"ausente": {"who": "par", "when": [], "b": [0, 32], "min": 15, "cool": 30, "w": 3.0, "s": {
		"a": {"t": ["Não é a luta.", "É que mesmo quando você está, você não está."], "o": [
			["Me dá uma chance. Esta semana é nossa.", {"v": 3, "marca": ["ok", "furo"]}, "Uma semana. Eu vou contar os dias."],
			["Você sabia como era quando começou.", {"v": -10, "em": ["fim", 2]}, "Sabia. Achei que eu ia contar também."],
			["Você tem razão. É melhor assim.", {"moral": -8, "separa": true}, "Deixei a chave com o porteiro. Cuida dessa mão."]]},
		"ok": {"t": ["Sete dias sem você olhar o relógio.", "Eu tinha esquecido como você ri."], "fx": {"v": 22, "moral": 5}},
		"furo": {"t": ["Você remarcou a nossa semana para treinar.", "Estou na casa da minha irmã. Não liga hoje."], "fx": {"v": -12, "moral": -6, "em": ["fim", 2]}},
		"fim": {"t": ["Passei aí para pegar as minhas coisas.", "Deixei a chave com o porteiro. Ganha essa luta, tá? Pelo menos isso."], "fx": {"moral": -9, "separa": true}}}},
	"trabalho_par": {"who": "par", "when": ["livre"], "b": [45, 101], "min": 30, "cool": 0, "w": 0.9, "s": {
		"a": {"t": ["Passei na prova.", "A vaga é em outra cidade. Seis meses. Eu fiz a prova achando que não ia passar."], "o": [
			["Vai. Eu te levo na rodoviária.", {"v": 7, "moral": -3, "em": ["longe", 8]}, "Você falou rápido demais. Obrigad[o|a]."],
			["Fica. Eu pago as contas.", {"v": -5, "cash": -800, "em": ["ficou", 10]}, "Não era das contas que eu estava falando."],
			["E eu vou com você. Treino lá.", {"v": 12, "tec": -8, "moral": 2, "em": ["volta", 6]}, "Seu técnico vai me odiar."]]},
		"longe": {"t": ["Aqui o sinal é ruim, mas eu mostrei a sua luta no bar da esquina.", "Já tem três pessoas torcendo por minha causa."], "fx": {"v": 4, "moral": 2, "em": ["volta", 14]}},
		"ficou": {"t": ["A moça que ficou com a minha vaga postou foto do crachá.", "Curti. Fechei. Chorei um pouco. Passou."], "o": [
			["A próxima prova você faz, e eu vou junto.", {"v": 10, "moral": 2}, "Vou imprimir essa mensagem."],
			["Você escolheu ficar.", {"v": -12}, "Não. Eu escolhi você. É diferente."]]},
		"volta": {"t": ["Acabaram os seis meses.", "Trouxe queijo, saudade e um contrato melhor. Nessa ordem."], "fx": {"v": 8, "moral": 6, "cash": 900}}}},
	# --- Filhos ------------------------------------------------------------------------------
	"escola": {"who": "filho", "when": ["filho_escola", "sem_semana"], "min": 6, "cool": 60, "w": 1.3, "s": {
		"a": {"t": ["Hoje perguntaram na escola o que você faz.", "Eu falei que você apanha e ganha dinheiro."], "o": [
			["Explica que eu bato também.", {"v": 3}, "Falei. A professora pediu para eu sentar."],
			["Vou na escola falar com a sua turma.", {"v": 4, "marca": ["ok", "furo"]}, "DE LUVA? Vai de luva!"]]},
		"ok": {"t": ["A turma toda quer ser lutador agora. A diretora disse que era para falar de disciplina.", "Você falou de disciplina?"], "fx": {"v": 11, "moral": 6, "img": 3, "par": 3}},
		"furo": {"t": ["Você esqueceu a escola.", "Eu já tinha contado para todo mundo."], "fx": {"v": -14, "moral": -4, "par": -3}}}},
	"desenho": {"who": "filho", "when": ["filho_escola", "luta"], "min": 6, "cool": 60, "w": 1.0, "s": {
		"a": {"t": ["Fiz um desenho da sua luta. Você é o grandão.", "O outro é #opp. Ele está triste porque eu não tinha outra cor."], "o": [
			["Vou levar no bolso do calção.", {"v": 6, "moral": 4, "luta": ["v", "d"]}, "Não pode molhar!"],
			["Cadê a minha luva no desenho?", {"v": 4, "moral": 2}, "É invisível. Por isso ganha."]]},
		"v": {"t": ["O desenho deu sorte.", "Vou fazer um para toda luta. Cobro um sorvete."], "fx": {"v": 5, "moral": 3}},
		"d": {"t": ["A culpa não é do desenho, né?", "Eu posso fazer outro."], "fx": {"v": 6, "moral": 6}}}},
	# --- Amizade -----------------------------------------------------------------------------
	"festa": {"who": "amigo", "when": ["perto"], "min": 4, "cool": 44, "w": 1.5, "s": {
		"a": {"t": ["Sexta é aniversário do Beto. Todo mundo vai.", "Uma hora. Só uma hora. Eu te levo e te trago."], "o": [
			["Camp é camp. Dá um abraço nele.", {"v": -2, "tec": 2, "camp": 2}, "Chato. Mas campeão é chato mesmo."],
			["Uma hora. Só água.", {"v": 4, "cond": -4, "sorte": [0.35, "filmado", "limpo", 1]}, "Água com gelo e limão, para ninguém desconfiar."],
			["Vou, e saio quando eu quiser.", {"v": 7, "moral": 4, "cond": -11, "camp": -5, "sorte": [0.75, "filmado", "limpo", 1]}, "AGORA SIM."]]},
		"limpo": {"t": ["Ninguém filmou nada. Eu conferi todos os celulares.", "O Beto chorou no parabéns. Por sua causa."], "fx": {"v": 2}},
		"filmado": {"t": ["Então.", "Tem um vídeo seu dançando com um copo. Era água. O vídeo não sabe que era água."], "o": [
			["Era água. Quem acha outra coisa vai ver na balança.", {"img": -2, "pop": 1, "tec": -3, "luta": ["bal_v", "bal_d"]}, "Postei o seu recado. Está pegando fogo."],
			["Deixa passar.", {"img": -4, "tec": -5, "moral": -2}, "Seu técnico curtiu o vídeo. Não sei se é bom."]]},
		"bal_v": {"t": ["Ganhou e ninguém mais lembra do copo.", "O Beto quer fazer aniversário de novo."], "fx": {"img": 4, "v": 3, "pop": 1}},
		"bal_d": {"t": ["Estão usando o vídeo do copo em toda matéria.", "Foi mal. Eu que insisti."], "fx": {"img": -5, "moral": -3}}}},
	"emprego_amigo": {"who": "amigo", "when": [], "b": [45, 101], "min": 12, "cool": 0, "w": 1.1, "s": {
		"a": {"t": ["Me mandaram embora hoje.", "Você não precisa de ninguém? Seguro balde, filmo treino, carrego mala, espanto chato."], "o": [
			["Vem filmar os meus treinos.", {"v": 9, "fund": -350, "em": ["viral", 7]}, "Já estou carregando a bateria."],
			["Te empresto quinhentos para segurar o mês.", {"v": 5, "cash": -500, "em": ["paga", 15]}, "Vou anotar. Você sabe que eu anoto."],
			["Melhor não misturar as coisas.", {"v": -7}, "Justo. Doeu, mas é justo."]]},
		"viral": {"t": ["Lembra daquele vídeo do saco, em que você cai do banco?", "Passou de 200 mil. Tem gente fazendo versão."], "fx": {"v": 4, "pop": 2.5, "img": 3, "moral": 2}},
		"paga": {"t": ["Confere a sua conta.", "Quinhentos e vinte. Os vinte são da vergonha."], "fx": {"v": 6, "cash": 520, "moral": 3}}}},
	"lava_rapido": {"who": "amigo", "when": ["bolsa"], "min": 10, "cool": 0, "w": 1.4, "s": {
		"a": {"t": ["Vi o valor da sua bolsa no site. Parabéns, ric{o|a}.", "Olha só: lava-rápido. Ponto bom, água de poço. Falta #val e um sócio famoso."], "val": 4000, "o": [
			["Entro. Mas quero ver as contas todo mês.", {"cash": -4000, "v": 6, "sorte": [0.52, "deu", "nao_deu", 22]}, "Sócio! Vou pôr a sua foto na fachada."],
			["Te pago o curso de gestão primeiro.", {"cash": -700, "v": 4, "em": ["curso", 20]}, "Curso? Tá. Curso."],
			["Não ponho dinheiro em negócio de amigo.", {"v": -6}, "Depois não reclama quando eu for dono de rede."]]},
		"deu": {"t": ["Segura essa: fechamos o semestre no azul.", "Sua parte caiu agora. A foto da fachada eu não tiro mais."], "fx": {"cash": 7600, "v": 7, "moral": 4}},
		"nao_deu": {"t": ["O poço secou.", "Não é jeito de falar. Secou mesmo. Vendi a máquina e sobrou isto."], "fx": {"cash": 900, "v": -3, "moral": -2}},
		"curso": {"t": ["Terminei o curso.", "Sabe aquele lava-rápido? Fiz a conta. Ia quebrar em quatro meses. Obrigad[o|a]."], "fx": {"v": 8, "moral": 3}}}},
	# --- Academia ----------------------------------------------------------------------------
	"faltas": {"who": "tecnico", "when": ["sumido"], "min": 6, "cool": 16, "w": 2.6, "real": true, "s": {
		"a": {"t": ["Faz três semanas que o seu armário está fechado.", "Eu não pago aluguel de salão para guardar luva."], "o": [
			["Você tem razão. Volto esta semana.", {"v": 2, "treino": ["ok", "furo"]}, "Acredito vendo."],
			["Estou treinando por conta própria.", {"v": -8}, "Então pede para a sua conta própria ficar no seu córner."],
			["Precisei de um tempo.", {"v": -1, "moral": 3}, "Tempo eu entendo. Silêncio é que não."]]},
		"ok": {"t": ["Hoje você chegou antes de mim.", "Não fala nada. Só chega amanhã também."], "fx": {"v": 8, "moral": 3}},
		"furo": {"t": ["Deixei a luz acesa até as dez.", "Não vou deixar de novo."], "fx": {"v": -10}}}},
	"vista_tecnico": {"who": "tecnico", "when": ["luta"], "b": [58, 101], "min": 26, "cool": 0, "w": 1.2, "s": {
		"a": {"t": ["Não falei para ninguém do time.", "Vou operar a vista de novo. Se atrasar, quem sobe no seu córner é o auxiliar."], "o": [
			["Vai se cuidar. Eu seguro as pontas.", {"v": 9, "camp": -5, "em": ["volta", 5]}, "Não inventa guarda nova enquanto eu estiver fora."],
			["Quer companhia no hospital?", {"v": 14, "cond": -3, "camp": -3, "em": ["volta", 5]}, "Leva um baralho. E não me deixa ganhar."],
			["Preciso de alguém inteiro comigo.", {"v": -16, "em": ["volta_frio", 5]}, "É. Você precisa."]]},
		"volta": {"t": ["Tirei o curativo hoje.", "Primeira coisa que vi direito foi a sua guarda baixa no vídeo de segunda."], "fx": {"v": 5, "moral": 4, "camp": 4}},
		"volta_frio": {"t": ["Voltei. O treino é às sete, como sempre."], "o": [
			["Falei besteira naquele dia.", {"v": 9}, "Falou. Enrola a mão."],
			["Beleza. Sete horas.", {"v": -2}, "Sete horas."]]}}},
	"chave": {"who": "tecnico", "when": ["sem_semana"], "b": [78, 101], "min": 40, "cool": 0, "w": 1.8, "real": true, "s": {
		"a": {"t": ["Fiz uma cópia da chave da academia.", "É sua. Só duas pessoas têm. A outra sou eu."], "o": [
			["Vou ser {o primeiro|a primeira} a chegar.", {"v": 6, "moral": 6, "chave": true}, "Apaga a luz do vestiário quando sair. Ninguém apaga."],
			["E se eu perder?", {"v": 4, "moral": 5, "chave": true}, "Aí eu troco a fechadura e você paga."]]}}},
	"academia_grande": {"who": "novo:olheiro", "when": ["seq", "pro", "sem_semana"], "min": 18, "cool": 70, "w": 1.3, "real": true, "s": {
		"a": {"t": ["Vi a sua última luta duas vezes.", "Aqui na #grande tem mais gente do seu peso num salão do que na sua cidade inteira. Vem conhecer."], "o": [
			["Quero ver o lugar.", {"em": ["b", 1]}, "Passagem por nossa conta. Traz protetor bucal."],
			["A minha casa é aqui.", {"tec": 9, "moral": 2, "resp": 1}, "Respeito. O convite não tem validade."]]},
		"b": {"t": ["Já tem armário com o seu nome.", "É só assinar. Você decide até domingo."], "o": [
			["Assino.", {"academia": true, "moral": 3, "em": ["c", 2]}, "Bem-vind{o|a}. Segunda, oito horas, sparring."],
			["Fico com o #tec.", {"tec": 12, "moral": 3, "resp": 1}, "Ele tem sorte. Diz isso para ele."]]},
		"c": {"quem": "tecnico_velho", "t": ["Soube pelo grupo. Não precisava ser pelo grupo.", "Boa sorte lá. A porta daqui abre para dentro."], "o": [
			["Devia ter falado com você antes. Desculpa.", {"v": 10, "moral": 1}, "Devia. Mas ligou. Vai lá e ganha."],
			["Carreira é assim.", {"v": -15}, "É. Às vezes é."]]}}},
	"proposta_colega": {"who": "colega", "when": ["colega_cat"], "b": [30, 101], "min": 14, "cool": 60, "w": 1.0, "real": true, "s": {
		"a": {"t": ["Me ligaram hoje.", "Querem casar a nossa luta. Eu contra você. O dinheiro é bom."], "o": [
			["Nunca. Você é da casa.", {"v": 12, "tec": 3, "resp": 1}, "Foi o que eu respondi. Só queria ouvir de você."],
			["Se a bolsa for boa, eu topo.", {"v": -16, "tec": -6, "pop": 1, "em": ["saiu", 3]}, "Sério isso? Tá bom. Anotei."],
			["Pergunta para o #tec.", {"v": 1, "tec": 3}, "Ele já desligou na cara deles."]]},
		"saiu": {"t": ["Mudei de horário. Agora treino de manhã.", "Assim ninguém vê o que o outro está preparando, né?"], "o": [
			["Esquece aquilo. Volta para o nosso horário.", {"v": 9, "tec": 3}, "Semana que vem eu volto. Você paga o café."],
			["Melhor assim.", {"v": -6}, "É."]]}}},
	"mao_pesada": {"who": "colega", "when": ["treinou"], "min": 5, "cool": 40, "w": 1.0, "real": true, "s": {
		"a": {"t": ["Foi mal pela sessão de ontem.", "Passei da mão. Seu olho está como?"], "o": [
			["Faz parte. Bora de novo quinta.", {"v": 5, "resp": 0.5}, "Quinta. Prometo mais leve. Um pouco mais leve."],
			["Da próxima vez eu respondo igual.", {"v": -5, "moral": 1}, "Justo. Traz o capacete."],
			["Combinado é combinado. Assim eu não treino.", {"v": -1, "tec": 3}, "Está certo. Conversei com o #tec e ele me deu uma bronca também."]]}}},
	"novato": {"who": "colega_novo", "when": [], "min": 16, "cool": 52, "w": 1.2, "real": true, "s": {
		"a": {"t": ["Oi. Sou nov[o|a] no treino das seis.", "Posso perguntar uma coisa? Como você faz para não ter medo?"], "o": [
			["Eu tenho. Aprendi a andar com ele do lado.", {"v": 12, "resp": 1, "em": ["depois", 12]}, "Ninguém fala isso. Obrigad[o|a]."],
			["Medo passa com round.", {"v": 5, "em": ["depois", 12]}, "Então amanhã eu faço mais um."],
			["Pergunta para o técnico.", {"v": -4}, "Tá bom. Desculpa incomodar."]]},
		"depois": {"t": ["GANHEI! A primeira!", "Tremi a entrada inteira e fui assim mesmo. Igual você falou."], "fx": {"v": 8, "moral": 6, "resp": 1, "tec": 2}}}},
	"ombro": {"who": "fisio", "when": ["cansado"], "min": 3, "cool": 14, "w": 2.0, "real": true, "s": {
		"a": {"t": ["Esse ombro está gritando e você está fingindo que é música.", "Eu tenho horário esta semana."], "o": [
			["Pode marcar.", {"v": 4, "agenda": "fisio"}, "Traz gelo e paciência."],
			["Depois da luta eu vejo.", {"v": -3, "machuca": ["ombro", 0.30]}, "É o que dizem todos os que eu opero depois."]]}}},
	# --- Dinheiro e negócio ------------------------------------------------------------------
	"imposto": {"who": "novo:contadora", "when": ["bolsa", "pro"], "min": 14, "cool": 90, "w": 1.5, "real": true, "s": {
		"a": {"t": ["Boa tarde. Cuido das contas de metade da sua academia.", "Da última bolsa, #val não é seu. É imposto. Ninguém avisa, e depois chega carta."], "val": "imposto", "o": [
			["Separa agora.", {"cash": "imposto", "v": 6}, "Você acaba de virar {o meu cliente favorito|a minha cliente favorita}."],
			["Depois eu vejo isso.", {"v": -2, "em": ["carta", 14]}, "Depois é mais caro. Estou só avisando."]]},
		"carta": {"t": ["Chegou a carta.", "Com multa, ficou em #val. Parcelei em três para doer menos."], "val": "multa", "fx": {"cash": "multa", "moral": -4, "v": 2}}}},
	"ultima_hora": {"who": "empresario", "fora": "novo:promotor", "when": ["livre", "inteiro", "pro"], "min": 10, "cool": 46, "w": 1.5, "real": true, "s": {
		"a": {"t": ["Caiu um atleta de um card que está quase na porta.", "Precisam de alguém hoje. Pagam bem mais que o normal. Você está no peso?"], "o": [
			["Manda o contrato.", {"curta": true}, "Gosto de gente que não pergunta o nome antes."],
			["Estou fora. Quero camp inteiro.", {"v": -1, "tec": 4}, "Entendi. O telefone do próximo já está chamando."]]},
		"b": {"t": ["Você atendeu quando ninguém atendeu.", "Os caras da liga lembram disso na hora de montar card."], "fx": {"pop": 1, "resp": 2, "v": 4}}}},
	"comissao": {"who": "novo:marca", "when": ["emp_torto"], "min": 20, "cool": 0, "w": 2.2, "real": true, "s": {
		"a": {"t": ["Oi, aqui é da marca que fez a campanha com você.", "Só conferindo um número: pagamos #val. Foi isso que chegou aí?"], "val": "desvio", "o": [
			["Não foi. Me manda o recibo.", {"em": ["prova", 1]}, "Estou mandando. Sinto muito."],
			["Deve ser engano seu.", {"emp": 4, "moral": -3}, "Tomara que seja."]]},
		"prova": {"quem": "empresario", "t": ["Antes de você falar qualquer coisa: era taxa de intermediação.", "Está na letra pequena."], "val": "desvio", "o": [
			["Devolve tudo ou a gente termina aqui.", {"cash": "desvio", "emp": -14, "resp": 2, "em": ["limpo", 6]}, "Caiu na sua conta. Não precisava desse tom."],
			["Você está fora.", {"demite": true, "cash": "desvio_meio", "moral": 4, "resp": 2}, "Você vai sentir falta do meu telefone."],
			["Que não se repita.", {"emp": 2, "moral": -5, "em": ["de_novo", 20]}, "Nunca mais. Palavra."]]},
		"limpo": {"quem": "empresario", "t": ["Mandei a planilha do mês. Linha por linha.", "Aprendi. Da pior maneira, mas aprendi."], "fx": {"emp": 8, "emp_leal": 30}},
		"de_novo": {"quem": "empresario", "t": ["Sobre aquele valor que faltou este mês...", "É só o banco. Semana que vem resolve."], "o": [
			["Acabou. Você está fora.", {"demite": true, "moral": 5}, "Você nunca ia chegar tão longe sem mim."],
			["Última vez.", {"cash": -900, "moral": -5}, "Isso. Última."]]}}},
	"agencia_rival": {"who": "novo:agente", "when": ["tem_emp", "seq"], "min": 24, "cool": 60, "w": 1.1, "real": true, "s": {
		"a": {"t": ["Vou ser dir[eto|eta]: #emp está te vendendo barato.", "Posso te mostrar quanto ganha gente com menos vitória que você."], "o": [
			["Mostra.", {"v": 4, "emp": -6, "merc": true, "em": ["b", 1]}, "Abre com calma. Dói um pouco."],
			["Estou bem com #emp.", {"emp": 9, "moral": 2}, "Lealdade é bonito. Não paga aluguel, mas é bonito."]]},
		"b": {"t": ["Agora você já sabe o seu preço.", "Quando quiser conversar, o meu contato está na sua lista de empresários."], "fx": {"v": 2}}}},
	"provocar": {"who": "empresario", "fora": "novo:promotor", "when": ["luta", "redes_abertas"], "min": 8, "cool": 24, "w": 1.4, "real": true, "s": {
		"a": {"t": ["O card está frio. Ninguém comenta.", "Fala alguma coisa de #opp hoje. Qualquer coisa que acorde esse povo."], "o": [
			["Deixa comigo.", {"v": 4, "redes": "provocar", "tec": -1}, "Isso. O telefone da bilheteria já tocou."],
			["Falo da luta. Da vida dele, não.", {"v": 1, "redes": "humor", "resp": 1, "opf": "Falo da luta. Da vida dela, não."}, "Dá para trabalhar com isso."],
			["Não é o meu jeito.", {"v": -3, "resp": 1}, "Ser educad{o|a} não enche arquibancada. Mas tudo bem."]]}}},
	# --- Imprensa, torcida e confusão --------------------------------------------------------
	"video_sparring": {"who": "amigo", "fora": "fisio", "when": ["luta", "treinou"], "min": 10, "cool": 70, "w": 1.1, "real": true, "s": {
		"a": {"t": ["Você já viu isto?", "Vazou um vídeo seu caindo no treino. Trezentas mil visualizações e contando."], "o": [
			["Posta o round inteiro. Quem viu o tombo vê o resto.", {"pop": 2, "img": 3, "moral": 2}, "Postei. Estão te chamando de gente como a gente."],
			["Quem filmou?", {"tec": 3, "moral": -2, "em": ["quem", 2]}, "Vou descobrir."],
			["Deixa falarem.", {"moral": -1, "resp": 1}, "Classe. Eu já teria xingado uns oito."]]},
		"quem": {"t": ["Foi um aluno da turma da noite. Achou engraçado.", "O #tec pôs uma caixa na porta. Celular agora dorme lá fora."], "fx": {"tec": 2, "camp": 2}}}},
	"jornalista": {"who": "novo:jornalista", "when": ["pro", "sem_semana"], "min": 12, "cool": 80, "w": 1.1, "real": true, "s": {
		"a": {"t": ["Estou escrevendo sobre dinheiro na luta.", "Quanto sobra da sua bolsa depois de pagar todo mundo? Pode ser sem o seu nome."], "o": [
			["Pode pôr o meu nome e os meus números.", {"resp": 4, "img": 4, "v": 10, "em": ["saiu", 3]}, "Isso é raro. Vou tratar com cuidado."],
			["Conto, mas sem nome.", {"resp": 1, "v": 5, "em": ["saiu_anon", 3]}, "Combinado. Nenhuma pista."],
			["Melhor não mexer com isso.", {"v": -2}, "Entendo. Quase todo mundo responde assim."]]},
		"saiu": {"t": ["Saiu na capa.", "Três atletas me escreveram agradecendo. A liga também escreveu. Sem agradecer."], "fx": {"pop": 2, "img": 3, "moral": 3, "noticia": "%s abriu as próprias contas: quanto sobra de uma bolsa depois de pagar camp, equipe e imposto."}},
		"saiu_anon": {"t": ["A matéria saiu. Ninguém descobriu quem é você.", "Mas o seu técnico me ligou e disse que a frase do gelo era sua."], "fx": {"moral": 1}}}},
	"documentario": {"who": "novo:diretora", "when": ["luta", "camp_longo", "famoso"], "min": 20, "cool": 0, "w": 1.5, "real": true, "s": {
		"a": {"t": ["Queremos filmar o seu camp inteiro. Academia, cozinha, balança.", "Cachê de #val. A gente não atrapalha. Mentira, atrapalha um pouco."], "val": 3500, "o": [
			["Entra. Filma tudo.", {"fund": 3500, "camp": -7, "pop": 2, "v": 8, "luta": ["v", "d"]}, "Amanhã às cinco. Dorme com a porta destrancada."],
			["Só na academia.", {"fund": 1600, "camp": -2, "pop": 1, "v": 3, "luta": ["v", "d"]}, "Fechado. Vou ficar invisível atrás do saco."],
			["Camp não é lugar de câmera.", {"tec": 4, "v": -4}, "É por isso que eu queria filmar."]]},
		"v": {"t": ["Terminei de montar. Abre com a sua mão tremendo no vestiário e fecha com ela levantada.", "Estreia semana que vem. Chorei na minha própria ilha de edição."], "fx": {"pop": 6, "img": 5, "moral": 4, "noticia": "Estreou o documentário sobre o camp de %s, do vestiário à vitória."}},
		"d": {"t": ["Terminei de montar.", "Achei que a derrota ia acabar com o filme. Ela É o filme."], "fx": {"pop": 4, "img": 8, "moral": 5, "noticia": "O documentário sobre %s mostra uma derrota sem corte, e o público abraçou."}}}},
	"suplemento": {"who": "amigo", "when": ["luta"], "min": 8, "cool": 0, "w": 1.2, "s": {
		"a": {"t": ["Um conhecido da loja mandou um pré-treino novo para você.", "Sem rótulo ainda. Ele disse que todo mundo está tomando."], "o": [
			["Joga fora.", {"v": -1, "tec": 2}, "Jogado. Ele ficou ofendido."],
			["Manda para análise antes.", {"cash": -350, "em": ["laudo", 2]}, "Coisa chique. Mandei pelo correio."],
			["Vou testar só esta semana.", {"cond": 6, "v": 2, "sorte": [0.34, "exame", "nada", 3]}, "Depois me conta se deixa a língua azul."]]},
		"laudo": {"t": ["Chegou o laudo.", "Tinha estimulante proibido. Ele NÃO sabia. Ou diz que não. Você acabou de salvar um ano da sua vida."], "fx": {"v": 2, "moral": 3, "resp": 1}},
		"nada": {"t": ["Lembra do pré-treino? Recolheram o lote inteiro.", "Você deu sorte. Não faz mais isso comigo, que eu não durmo."], "fx": {"moral": -1}},
		"exame": {"t": ["Aquele pré-treino está na lista.", "A comissão ligou aqui atrás de você. Foi mal. Foi muito mal."], "fx": {"doping": true, "v": -10, "moral": -8}}}},
	"quadra": {"who": "novo:professora", "when": ["sem_semana"], "min": 9, "cool": 0, "w": 1.1, "real": true, "s": {
		"a": {"t": ["Tenho quarenta crianças numa quadra e dois pares de luva.", "Não quero dinheiro. Queria que elas vissem alguém que saiu de um lugar parecido."], "o": [
			["Levo luva e dou a aula.", {"cash": -450, "cond": -4, "img": 5, "moral": 5, "v": 12, "em": ["medalha", 18]}, "Terça às quatro. Se prepara para perguntas indiscretas."],
			["Mando as luvas hoje.", {"cash": -450, "img": 3, "v": 7, "em": ["medalha", 18]}, "Vão dormir de luva. Obrigada."],
			["Agora não consigo, mas guarda o meu contato.", {"v": -1}, "Guardo. Elas esperam."]]},
		"medalha": {"t": ["Foto em anexo: a menor de todas com uma medalha maior que ela.", "Ela disse no microfone que aprendeu com você. Depois pediu um cachorro-quente."], "fx": {"moral": 6, "img": 4, "v": 4}}}},
	"proposta_suja": {"who": "novo:desconhecido", "when": ["luta", "pro"], "min": 14, "cool": 0, "w": 0.9, "real": true, "s": {
		"a": {"t": ["Você não me conhece.", "Tem gente disposta a pagar muito bem por um segundo round combinado. Pensa na sua família."], "o": [
			["Estou mandando esta conversa para a comissão.", {"resp": 3, "moral": 2, "em": ["comissao", 4]}, ""],
			["Não me escreve mais.", {"resp": 1}, ""]]},
		"comissao": {"quem": "novo:comissão atlética", "t": ["A denúncia que você fez levou a um grupo de apostas. Três pessoas foram banidas dos eventos.", "O seu nome não aparece em lugar nenhum. Obrigado por falar."], "fx": {"resp": 4, "moral": 3}}}},
	"rival_escreve": {"who": "rival", "when": ["rival"], "min": 8, "cool": 40, "w": 1.3, "s": {
		"a": {"t": ["Consegui o seu número.", "Ainda não engoli aquela noite. Você sabe qual."], "o": [
			["Quando quiser, onde quiser.", {"calor": 14, "pop": 0.5, "em": ["publico", 3]}, "Vou cobrar na frente de todo mundo."],
			["Foi parelho. Respeito você.", {"calor": -12, "resp": 2, "v": 10}, "Não esperava essa. Valeu."],
			["Engole.", {"calor": 24, "img": -3, "pop": 1, "em": ["publico", 2]}, "Dorme com essa."]]},
		"publico": {"t": ["Falei de você na entrevista de hoje.", "Agora é só esperar o telefone tocar."], "fx": {"calor": 8, "desafia": true}}}},
	"fa": {"who": "novo:fã", "when": ["pro"], "min": 10, "cool": 60, "w": 0.8, "real": true, "s": {
		"a": {"t": ["Você não vai ler isto, mas vou escrever assim mesmo.", "Fiz quimioterapia assistindo às suas lutas. Hoje toquei o sino."], "o": [
			["Li. Qual é o seu nome para eu pôr no calção?", {"moral": 8, "img": 3, "luta": ["v", "d"], "v": 20}, "Você está brincando. É você mesmo? É #nome. MEU DEUS."],
			["Quem bateu o sino foi você. Parabéns.", {"moral": 6, "v": 12}, "Vou imprimir e pôr na geladeira."]]},
		"v": {"t": ["Vi o meu nome no seu calção.", "Ganhamos."], "fx": {"moral": 5, "img": 3}},
		"d": {"t": ["Vi o meu nome no seu calção.", "Eu também perdi uns rounds antes. Amanhã tem outro."], "fx": {"moral": 7, "img": 3}}}},
}

## As primeiras mensagens da carreira.
const HELLO := {
	"amigo": ["É oficial então? {Lutador|Lutadora} de verdade?", "Quando você for famos{o|a}, lembra que eu carreguei a sua mochila."],
	"mae": ["Pus um casaco a mais na sua bolsa. Eu sei que não está frio."],
	"casa": ["Boa sorte nesta fase nova. Estamos aqui."],
	"tecnico": ["Segunda, sete horas. Traz a sua própria fita.", "Quem chega atrasado começa pela corda."],
}

# --- Depois de cada luta --------------------------------------------------------------------
## Quem escreve quando a noite acaba. "V" vitória, "D" derrota, "K" derrota por nocaute.
const AFTER := {
	"mae": {"V": ["Gritei tanto que o cachorro se escondeu. Liga quando der.", "Seu nome apareceu na televisão e eu tirei foto da tela. Saiu tremida.", "Ganhou! Agora põe gelo e agasalho."],
		"D": ["Você saiu andando. Para mim está ótimo.", "Aqui em casa você ganhou. Pode vir conferir.", "Come alguma coisa quente e dorme. Amanhã a gente fala."],
		"K": ["Liga. Só preciso ouvir a sua voz.", "O médico te viu? Quero falar com ele.", "Não dormi. Me diz que você está bem."]},
	"pai": {"V": ["Boa.", "Eu sabia. Quer dizer, eu não sabia, mas eu sabia.", "O pessoal do serviço viu. Andei mais alto hoje."],
		"D": ["Levanta cedo amanhã. Só isso.", "Perdeu de cabeça erguida. Foi assim que te ensinei.", "Já perdi emprego, time e dinheiro. A semana seguinte sempre chega."],
		"K": ["Estou indo aí.", "Não precisa ser valente comigo. Como está a cabeça?", "Sua mãe não quer saber do resultado. Quer saber de você. Eu também."]},
	"irmao": {"V": ["ELE CAIU ASSIM 🫠", "Vou usar o seu nome para entrar de graça em tudo.", "Já cortei o vídeo. Está no meu perfil. De nada."],
		"D": ["Quem nunca. Quer que eu xingue alguém?", "Você perdeu e ainda foi a melhor luta da noite.", "Joga videogame comigo hoje. Deixo você ganhar."],
		"K": ["Responde, por favor.", "Tira o dia. Eu respondo os chatos por você.", "Quando você piscou eu voltei a respirar."]},
	"par": {"V": ["Você olhou para a câmera e eu sei que foi para mim.", "Volta logo. A cama está enorme.", "Estou gritando na janela. Os vizinhos já entenderam."],
		"D": ["Vem para casa. O resto pode esperar.", "Não vou dizer que está tudo bem. Vou dizer que estou aqui.", "Fiz macarrão. Com queijo de verdade."],
		"K": ["Estou no saguão do hospital. Não fala nada, só me vê quando sair.", "Nunca mais me faz esperar tanto por um sinal seu.", "Hoje eu te acordo de duas em duas horas. Ordem do médico e minha."]},
	"filho": {"V": ["GANHOOOU! Eu dormi, mas me acordaram.", "Posso levar a medalha na escola?", "Eu vi você voar!"],
		"D": ["O outro trapaceou?", "Eu ainda acho que você é {o mais forte|a mais forte}.", "Quer o meu boneco emprestado?"],
		"K": ["Você dormiu na luta?", "Dói muito? Eu te dou um beijo no dodói.", "Volta logo para casa."]},
	"amigo": {"V": ["Perdi a voz, o sapato e uma aposta que fiz contra mim mesm[o|a].", "Quem treinou com você na rua de baixo? EU.", "O bar inteiro me pagou bebida por te conhecer."],
		"D": ["Passo aí com pizza. Não é pergunta.", "Falaram mal de você no bar. Não vão mais.", "Lembra quando a gente perdia de dez na quadra? E voltava no dia seguinte?"],
		"K": ["Estou na recepção com o seu chinelo.", "Você me assustou, sabia?", "Nada de celular hoje. Eu conto o que for engraçado."]},
	"tecnico": {"V": ["Dorme. Amanhã a gente vê o que deu errado na vitória.", "Era isso. Exatamente isso.", "Folga até quarta. Quinta eu quero você aqui."],
		"D": ["A culpa do plano é minha. A do queixo levantado é sua.", "Não vê a luta hoje. Vê comigo na quinta.", "Perdemos. Nós dois. Não some."],
		"K": ["Treino com contato, nem pensar. Ordem minha e do médico.", "Eu joguei a toalha na cabeça umas três vezes. Descansa.", "A luva pode esperar. Sua cabeça não."]},
	"empresario": {"V": ["Meu telefone não para. Deixa tocar: amanhã vale mais.", "Com essa vitória eu peço o dobro e eles pagam a metade do dobro.", "Não fala com ninguém de contrato hoje. Só sorri."],
		"D": ["Uma derrota não muda o seu preço. Três mudam.", "Já falei com a liga. Você volta no fim da fila, mas volta.", "Me dá uma semana para arrumar a casa."],
		"K": ["Médico primeiro. Negócio depois.", "Segurei a imprensa. Não precisa falar com ninguém.", "Tirei o seu nome de tudo por um mês."]},
	"casa": {"V": ["Estamos todos gritando aqui.", "Que noite. Liga quando puder."], "D": ["Estamos com você.", "Volta para casa com calma."], "K": ["Liga assim que puder.", "Só queremos notícia sua."]},
}

## O que dá para responder a essas mensagens.
const THANKS := {"V": ["Ainda estou tremendo.", "Essa foi de todo mundo.", "Valeu. Te ligo quando a mão desinchar.", "Você viu aquilo?"],
	"D": ["Obrigad{o|a} por estar aí.", "Estou bem. Só preciso de um dia.", "Vou voltar.", "Li isso duas vezes. Valeu."]}

# --- Quando é o atleta que puxa assunto -------------------------------------------------------
## Respostas a "como vocês estão?", por vínculo: perto (≥ 62), morno e longe (≤ 34).
const SMALL := {
	"mae": {"perto": ["Hoje sonhei que você lutava de chinelo. Ganhava.", "Comprei uma planta e pus o seu nome. Ela também não atende.", "Comi, dormi, rezei por você. Nessa ordem.", "O vizinho consertou o portão de graça. Falei que você mandou."],
		"morno": ["Tudo certo por aqui. E você, comendo direito?", "Trabalhando. Seu quarto virou depósito, mas a cama está lá.", "Na luta de sempre. A minha, não a sua."],
		"longe": ["Olha. Achei que tinha trocado de número.", "Tudo bem. Você quer alguma coisa?"]},
	"pai": {"perto": ["Consertei o rádio. Agora só pega a sua luta. Brincadeira.", "Vi um menino chutando poste na rua. Lembrei de você.", "Aqui tudo em ordem. Essa mão aí, sarou?"],
		"morno": ["Tudo certo.", "Trabalhando. Você?", "Aqui chove. Aí chove?"], "longe": ["Tudo.", "Fala com a sua mãe, ela está do lado."]},
	"irmao": {"perto": ["Aprendi a imitar o seu técnico. Um dia eu mostro.", "Usei a sua foto no crachá da academia e funcionou.", "Estou com fome. Sempre com fome. É a minha personalidade."],
		"morno": ["Na mesma. E aí?", "Sobrevivendo. Me chama para alguma coisa."], "longe": ["Fala.", "Lembrou que tem irm[ão|ã]?"]},
	"par": {"perto": ["Comprei o café que você gosta. Está escondido, porque eu também gosto.", "Estou usando o seu moletom. Não devolvo.", "Hoje alguém no mercado perguntou se eu era famos[o|a]. Falei que sim."],
		"morno": ["Cansad[o|a]. Você chega que horas?", "Tudo bem. A pia pingou o dia inteiro."], "longe": ["Agora você pergunta.", "Estou bem. Jantei sem te esperar."]},
	"filho": {"perto": ["Fiz um golpe novo. Chama tornado.", "Aprendi a fazer conta de dividir. Dividi o seu chocolate.", "O gato arranhou o sofá. Não fui eu."],
		"morno": ["Oi.", "Estou vendo desenho."], "longe": ["Quem é?", "Oi. Você vem hoje ou não?"]},
	"amigo": {"perto": ["Vi um cara igual a você vendendo pamonha. Comprei três.", "Arrumei a moto. Sobrou peça. Está andando.", "O pessoal da rua perguntou de você. Falei que você ficou metid{o|a}."],
		"morno": ["Na correria. Some não.", "De boa. E aí, campe{ão|ã}?"], "longe": ["Ressuscitou?", "Opa. Quem é vivo aparece."]},
	"casa": {"perto": ["Estamos todos bem. Volta logo.", "Com saudade. Como está o treino?"], "morno": ["Tudo certo por aqui."], "longe": ["Faz tempo, hein."]},
}
const ASK_SMALL := ["Passei para dar um oi.", "Tudo bem por aí?", "Lembrei de você hoje.", "Me conta alguma coisa que não seja luta."]
## Convite para ver a luta.
const INVITE := "Vem me ver lutar?"
const INVITE_YES := {"mae": "Vou. Mas sento na ponta, para poder sair.", "pai": "Vou. Não precisa de lugar bom.", "irmao": "Óbvio. Quero ficar perto o suficiente para gritar besteira.",
	"par": "Já comprei a roupa.", "filho": "VOU! Posso gritar?", "amigo": "Vou levar uma faixa. Você vai odiar.", "casa": "Estaremos lá."}
const INVITE_NO := {"mae": "Não consigo, filh{o|a}. Meu coração não aguenta.", "pai": "Vou trabalhar. Vejo pela televisão.", "irmao": "Tenho prova. Quer dizer, tenho. Juro.",
	"par": "Desta vez eu fico.", "filho": "Não deixaram.", "amigo": "Desta vez não dá.", "casa": "Desta vez não conseguimos."}
## Jantar, rua, ajuda.
const DINNER := {"t": "Janta comigo hoje?", "r": ["Janto. Você paga e eu escolho o filme.", "Só se for naquele lugar do pastel.", "Hoje e em todos os outros dias em que você lembrar."]}
const OUT := {"t": "Bora dar uma volta sábado?", "r": ["Bora. Sem falar de peso, por favor.", "Passo aí às nove. Leva casaco.", "Finalmente. Achei que você morava na academia."]}
const HELP := {"t": "Estou apertad{o|a}. Consegue me ajudar este mês?", "yes": ["Tenho um pouco guardado. Não precisa devolver correndo.", "Caiu aí? Não fala para ninguém."], "no": ["Queria muito. Este mês não tem de onde tirar.", "Se eu tivesse, já estava aí."]}
const SEEN := ["Vi que você leu.", "Tudo bem. Não precisa responder.", "Esquece. Já resolvi.", "Ok então."]
