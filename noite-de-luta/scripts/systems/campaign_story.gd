extends RefCounted
## A chamada. A cena é uma leitura do último ponto salvo. Voltar do menu,
## rever uma fala ou trocar de idioma não consome uma escolha nem sorteia nada.


static func scene(run) -> Dictionary:
	var page: Array
	match String(run.state.phase):
		"weigh", "fight":
			page = _meeting(run)
		"after", "recap":
			page = _after(run.state)
		"end":
			page = _ending(run.state)
		_:
			page = _opening(run.state)
	var lines := []
	for row: Array in page[3]:
		lines.append(_line(run, row))
	return {"place": page[0], "title": page[1], "location": page[2], "lines": lines}


## Cada pergunta fica junto das duas respostas e das respectivas réplicas.
## A tela exibe a réplica do índice escolhido e o motor grava o id.
static func replies(run) -> Array:
	var page := _meeting(run)
	var out := []
	for i in 2:
		var option: Array = page[4 + i]
		out.append({"id": "respect" if i == 0 else "heat", "text": option[0],
			"reaction": _line(run, ["rival", option[1]])})
	return out


static func _line(run, row: Array) -> Dictionary:
	var who := ""
	match row[0]:
		"player": who = run.hero().display_name()
		"rival": who = run.rival().display_name()
		"coach": who = I18n.t("Leda · Técnica")
		"manager": who = I18n.t("Davi · Empresário")
		"press": who = I18n.t("Bia · Repórter")
		"announcer": who = I18n.t("Locutor")
	return {"speaker": row[0], "name": who, "text": row[1]}


static func _opening(state: Dictionary) -> Array:
	var gym := I18n.t("Academia")
	var locker := I18n.t("Vestiário")
	var log: Array = state.log
	if not log.is_empty():
		var last: Dictionary = log.back()
		if last.result == "loss":
			return _return(state, last)
		if last.result == "nc":
			return ["locker", I18n.t("Outra data"), locker, [
				["manager", I18n.t("A comissão liberou uma nova luta. Ofereceram duas datas.")],
				["player", I18n.t("E do outro lado? Quem vai assinar?")],
				["coach", I18n.t("O nome na sua pasta continua o mesmo. Temos outra chance de acertar o plano.")],
			]]
		if last.result == "draw":
			return ["gym", I18n.t("Sem desempate"), gym, [
				["coach", I18n.t("Já viu os cartões de novo?")],
				["player", I18n.t("Se eu somar mais uma vez, furam o papel.")],
				["manager", I18n.t("Então troca de folha. Trouxe as ofertas que chegaram depois do empate.")],
			]]
	match state.stage:
		0:
			return ["gym", I18n.t("A turma das cinco"), I18n.t("Academia · 05h03"), [
				["coach", I18n.t("Empurra a porta com o ombro antes de virar a chave.")],
				["player", I18n.t("Eu sei, Leda. Quem abre pra turma das cinco sou eu. O que o Davi tá fazendo aqui?")],
				["manager", I18n.t("Te liguei a noite toda. Você deixou o telefone aqui dentro.")],
				["player", I18n.t("Conseguiu a luta?")],
				["manager", I18n.t("Consegui duas. Só dá pra fechar uma.")],
			]]
		1:
			return ["gym", I18n.t("A seletiva"), gym, [
				["manager", I18n.t("Pediram a gravação da sua luta. Mandei a que o menino da recepção fez.")],
				["player", I18n.t("Aquela que ele larga o celular pra aplaudir?")],
				["manager", I18n.t("Essa. Ligaram de volta. Tem uma vaga na seletiva.")],
				["coach", I18n.t("Dá a notícia pra ele. Tá ali fora vendendo água.")],
			]]
		2:
			return ["locker", I18n.t("O contrato"), locker, [
				["manager", I18n.t("Rubrica aqui. Na última página, seu nome inteiro.")],
				["player", I18n.t("Tem uma cláusula sobre quantas pessoas eu posso levar no córner?")],
				["coach", I18n.t("Já tá querendo me trocar?")],
				["player", I18n.t("Eu queria alguém pra buscar o gelo. Você perde metade do intervalo na fila.")],
			]]
		3:
			return ["gym", I18n.t("O recibo"), gym, [
				["manager", I18n.t("Achei uma coisa no meio das notas da viagem. Lembra do táxi da seletiva?")],
				["player", I18n.t("A gente foi no mesmo carro pra coletiva. O motorista achou que era tudo da mesma equipe.")],
				["manager", I18n.t("Pois chegou um pedido de revanche. E uma segunda oferta que vale a pena ouvir.")],
			]]
		4:
			return ["locker", I18n.t("A lista de terça"), locker, [
				["coach", I18n.t("Que papel é esse colado no armário?")],
				["player", I18n.t("O ranking. Toda terça eu imprimo um novo.")],
				["manager", I18n.t("Guarda esse. Você acabou de entrar e já tem uma chance de subir pro top dez.")],
			]]
		5:
			return ["gym", I18n.t("A eliminatória"), gym, [
				["coach", I18n.t("Para o relógio. Tem cinco chamadas perdidas no seu telefone.")],
				["player", I18n.t("É o Davi? Põe no viva-voz.")],
				["manager", I18n.t("A liga me deu até o fim do dia. A próxima vale uma chance pelo cinturão.")],
				["coach", I18n.t("Deixa no viva-voz. Também quero ouvir a proposta.")],
			]]
		6:
			if log.any(func(row: Dictionary) -> bool: return row.stage == 6):
				return ["locker", I18n.t("A mesma bermuda"), locker, [
					["coach", I18n.t("Abri a gaveta lá em casa e olha o que eu encontrei.")],
					["player", I18n.t("Você guardou a bermuda da outra disputa?")],
					["coach", I18n.t("Até mandei reforçar a costura. Agora tem mais dois nomes no cós.")],
				]]
			return ["gym", I18n.t("A costura"), gym, [
				["player", I18n.t("Leda, ainda dá tempo de mandar bordar o nome da academia na bermuda?")],
				["coach", I18n.t("Vira o cós pelo avesso.")],
				["player", I18n.t("Tem um monte de nome aqui.")],
				["coach", I18n.t("A turma das cinco. Todo mundo que segurou a manopla pra você chegar até aqui.")],
			]]
		_:
			if log.any(func(row: Dictionary) -> bool: return row.stage == 7):
				return ["gym", I18n.t("De volta ao gancho"), gym, [
					["coach", I18n.t("Deixei o prego na parede da recepção. Sabia que o cinturão ia voltar.")],
					["player", I18n.t("E se eu não tivesse conseguido?")],
					["coach", I18n.t("A gente pendurava um relógio. Agora vamos trabalhar pra ele ficar ali.")],
				]]
			return ["gym", I18n.t("O primeiro desafio"), gym, [
				["coach", I18n.t("Você esqueceu o cinturão na recepção.")],
				["player", I18n.t("Deixei lá pro pessoal tirar foto.")],
				["manager", I18n.t("Aproveita e tira uma também. Já estão ligando pra marcar a primeira defesa.")],
			]]


static func _return(state: Dictionary, last: Dictionary) -> Array:
	var gym := I18n.t("Academia")
	var locker := I18n.t("Vestiário")
	if last.stage == 7:
		return ["locker", I18n.t("De volta à fila"), locker, [
			["player", I18n.t("A mala fechou de primeira. Fiquei procurando o que tinha esquecido.")],
			["coach", I18n.t("É o espaço do cinturão.")],
			["manager", I18n.t("Tem uma chance de buscar de volta. Quer ouvir as condições?")],
		]]
	if last.stage == 6:
		return ["gym", I18n.t("A outra chave"), gym, [
			["manager", I18n.t("Falei com a liga. Pra chegar no cinturão de novo, tem outra eliminatória.")],
			["player", I18n.t("Guardou minha bermuda, Leda?")],
			["coach", I18n.t("Na gaveta de cima. Os nomes ainda estão lá.")],
		]]
	if state.losses >= 2:
		return ["gym", I18n.t("Sem plateia"), gym, [
			["manager", I18n.t("São duas derrotas seguidas. A terceira pode encerrar a nossa temporada.")],
			["player", I18n.t("Todo mundo tem um conselho. Não aguento mais abrir mensagem.")],
			["coach", I18n.t("Deixa o telefone comigo. Fecha a porta. Hoje é só a gente.")],
		]]
	if last.choice == "heat":
		return ["locker", I18n.t("O corte da entrevista"), locker, [
			["player", I18n.t("Juntaram a minha provocação com o resultado. Já vi esse vídeo umas cem vezes.")],
			["coach", I18n.t("E a luta inteira? Quantas vezes?")],
			["player", I18n.t("Nenhuma. Puxa uma cadeira, Leda.")],
		]]
	return ["gym", I18n.t("Primeiro treino de volta"), gym, [
		["player", I18n.t("Quando eu cheguei, já tava todo mundo aqui. Quem abriu a porta?")],
		["coach", I18n.t("Eu. Hoje você podia ter dormido mais um pouco.")],
		["player", I18n.t("Eu queria ver o vídeo com você antes de escolher outra luta.")],
	]]


## A mesma pessoa pode voltar na rivalidade e na defesa. Buscar a última
## luta entre os dois impede que a conversa esqueça o resultado mais recente.
static func _previous(run) -> Dictionary:
	var log: Array = run.state.log
	var rival: Fighter = run.rival()
	for i in range(log.size() - 1, -1, -1):
		if log[i].rival == rival.display_name():
			return log[i]
	return {}


static func _meeting(run) -> Array:
	var event: Dictionary = run.event()
	var city := String(event.get("city", ""))
	var press := I18n.t("Coletiva")
	var scale := I18n.t("Pesagem")
	if not city.is_empty():
		press += " · " + city
		scale += " · " + city
	var previous := _previous(run)
	if not previous.is_empty():
		return _again(previous, press, scale, int(run.state.stage))
	match run.state.stage:
		0:
			return ["scale", I18n.t("Primeira encarada"), scale, [
				["announcer", I18n.t("De frente pra foto. Agora, olho no olho.")],
				["rival", I18n.t("Olha ali. Estão filmando até a gente subindo na balança.")],
				["press", I18n.t("Quer que eu ligue o microfone?")],
			], [I18n.t("Liga. Quero desejar uma boa luta."), I18n.t("Boa luta pra você também.")],
			[I18n.t("Liga. Quero ouvir se a voz treme."), I18n.t("Chega mais perto que você ouve.")]]
		1:
			return ["press", I18n.t("A corrida"), press, [
				["press", I18n.t("Vocês chegaram no mesmo táxi pra seletiva?")],
				["rival", I18n.t("A produção só chamou um carro pro hotel inteiro.")],
				["press", I18n.t("E se tiver só um contrato na mesa?")],
			], [I18n.t("A gente divide a corrida. A vaga se ganha na luta."), I18n.t("Fechado. A volta é por minha conta.")],
			[I18n.t("Na liga só tem lugar pra mim."), I18n.t("Vou pedir uma cópia desse vídeo.")]]
		2:
			return ["scale", I18n.t("O lado da foto"), scale, [
				["announcer", I18n.t("Pesagem encerrada. Fiquem pra foto oficial.")],
				["rival", I18n.t("Estreia, né? Fica desse lado. É onde pega a luz boa.")],
				["press", I18n.t("Vai aceitar a dica?")],
			], [I18n.t("Aceito. Minha mãe vai querer essa foto."), I18n.t("Então olha pra lente do meio.")],
			[I18n.t("Guarda uma cópia. Amanhã eu tomo teu lugar."), I18n.t("Pra isso vai precisar de mais que uma foto.")]]
		3:
			return ["press", I18n.t("A segunda oferta"), press, [
				["rival", I18n.t("Até ontem o cartaz da revanche tava pronto. Aí você assinou comigo.")],
				["press", I18n.t("Por que mudou de planos?")],
				["rival", I18n.t("Boa pergunta. Também quero saber.")],
			], [I18n.t("Vi sua última luta inteira. Quis esse desafio."), I18n.t("Eu também vi a sua. Até a entrevista.")],
			[I18n.t("Vi uma brecha na sua guarda. Quero testar."), I18n.t("Vou deixar aberta pra você entrar.")]]
		4:
			var question := I18n.t("Na terça sai a lista nova. Já colocou o despertador?")
			if event.risk:
				question = I18n.t("Duas semanas pra entrar no top dez. Valeu aceitar de última hora?")
			return ["press", I18n.t("Entre os dez"), press, [
				["press", question],
				["rival", I18n.t("Pode dormir até tarde. A lista vai sair igual.")],
				["press", I18n.t("Quer responder?")],
			], [I18n.t("Se eu entrar, vou levar a lista pra academia."), I18n.t("Vai ter que trabalhar muito pra isso.")],
			[I18n.t("Deixa um espaço aí em cima. Vou passar."), I18n.t("Então vem. Quero ver passar por mim.")]]
		5:
			return ["scale", I18n.t("Primeira fila"), scale, [
				["rival", I18n.t("Tá vendo quem sentou bem ali, de boné?")],
				["press", I18n.t("A campeã veio ver a eliminatória.") if run.hero().is_female() else I18n.t("O campeão veio ver a eliminatória.")],
				["press", I18n.t("Algum recado pra primeira fila?")],
			], [I18n.t("Presta atenção na luta. Eu estudei a sua."), I18n.t("Então torce pra ter estudado a minha também.")],
			[I18n.t("Fica até o fim. Eu vou aí cobrar minha chance."), I18n.t("Primeiro você tem que sair de lá com a vitória.")]]
		6:
			return ["press", I18n.t("Na mesa"), press, [
				["press", I18n.t("Pediram uma foto com as duas mãos no cinturão.")],
				["rival", I18n.t("Pode pegar. Eu deixo.")],
				["press", I18n.t("Vai pegar?")],
			], [I18n.t("Só depois da luta, se eu merecer."), I18n.t("A foto pode esperar, então.")],
			[I18n.t("Hoje você segura. Amanhã me entrega."), I18n.t("Da minha mão vai ter que arrancar.")]]
		_:
			return ["press", I18n.t("A cadeira do meio"), press, [
				["press", I18n.t("Primeira defesa. Como é sentar no meio da mesa?")],
				["rival", I18n.t("Aproveita. Daqui a pouco pedem pra trocar a placa com o nome.")],
				["press", I18n.t("Quer deixar uma mensagem antes da última foto?")],
			], [I18n.t("Eu sei quanto custa chegar até essa mesa."), I18n.t("Então você sabe que eu vim pra ficar.")],
			[I18n.t("Leva a placa. O cinturão vai voltar comigo."), I18n.t("Separa espaço na mala pra placa também.")]]


static func _again(previous: Dictionary, press: String, scale: String, stage: int) -> Array:
	if previous.result == "nc":
		return ["scale", I18n.t("Outra data"), scale, [
			["press", I18n.t("Da outra vez a comissão deixou a luta sem resultado.")],
			["rival", I18n.t("Pelo menos dessa vez a gente conhece o caminho até a balança.")],
			["press", I18n.t("Vão conseguir resolver agora?")],
		], [I18n.t("A gente deve uma luta inteira pra essa turma."), I18n.t("É o que eu vim entregar.")],
		[I18n.t("Vou resolver antes que alguém precise intervir."), I18n.t("Você já tentou isso uma vez.")]]
	if previous.result == "draw":
		return ["press", I18n.t("O desempate"), press, [
			["press", I18n.t("Quem merecia ter vencido a primeira luta?")],
			["rival", I18n.t("Posso te mostrar os cartões que eu marquei em casa.")],
			["press", I18n.t("E os seus?")],
		], [I18n.t("Ficou perto demais. Por isso aceitei de novo."), I18n.t("Dessa vez a gente tira a dúvida.")],
		[I18n.t("Fiquei sem paciência pra juiz. Vou encerrar antes."), I18n.t("Quero ouvir isso no intervalo.")]]
	if previous.result == "loss":
		var opener := I18n.t("Você pediu outra luta depois de perder. O que mudou?")
		if stage == 6:
			opener = I18n.t("O cinturão tá do outro lado da mesa. O que mudou desde a última luta?")
		return ["press", I18n.t("Acerto de contas"), press, [
			["press", opener],
			["rival", I18n.t("Eu trouxe o vídeo. Se quiser a gente passa a última aqui mesmo.")],
			["press", I18n.t("Tem alguma parte que você gostaria de rever?")],
		], [I18n.t("Vi até entender o que você fez melhor."), I18n.t("Vamos ver se entendeu mesmo.")],
		[I18n.t("Guarda bem. Vai ser sua única vitória contra mim."), I18n.t("Eu trouxe espaço pra mais uma.")]]
	if previous.stage == 1:
		var quote := I18n.t("Na última, eu paguei a volta. Ainda tô esperando a sua parte.")
		if previous.choice == "heat":
			quote = I18n.t("Você disse que a liga só tinha lugar pra um nome. Olha a minha placa.")
		return ["press", I18n.t("No mesmo carro"), press, [
			["press", I18n.t("Vocês dividiram um táxi no dia da seletiva.")],
			["rival", quote],
			["press", I18n.t("E hoje? Topam dividir a corrida?")],
		], [I18n.t("Eu pago a volta. O Davi já guardou o recibo."), I18n.t("Então eu vou na janela.")],
		[I18n.t("Vou chamar outro carro. O meu é pra quem vence."), I18n.t("Quer que eu mande o motorista te buscar depois?")]]
	if stage == 7:
		var quote := I18n.t("Agora custa um pouco mais caro pegar carona com você, hein?")
		if previous.choice == "heat":
			quote = I18n.t("Guardei cada palavra daquela coletiva. Trouxe até o recibo do táxi.")
		return ["press", I18n.t("O preço da corrida"), press, [
			["rival", quote],
			["press", I18n.t("Da seletiva até a disputa do título. O que vocês ainda têm pra resolver?")],
			["rival", I18n.t("Hoje eu quero o que tá no meio da mesa.")],
		], [I18n.t("Eu queria essa defesa desde a nossa primeira luta."), I18n.t("Eu esperei bastante por essa noite.")],
		[I18n.t("Mudou a bolsa. O resultado vai ser o mesmo."), I18n.t("Basta eu ganhar uma pra levar tudo.")]]
	return ["scale", I18n.t("Olho no olho"), scale, [
		["rival", I18n.t("Fiz o peso. Agora quero aquela vitória de volta.")],
		["press", I18n.t("Você já ganhou uma vez. Por que aceitou mais uma?")],
		["rival", I18n.t("Deixa eu ouvir a resposta de perto.")],
	], [I18n.t("Eu também ia querer outra chance."), I18n.t("Valeu por assinar.")],
	[I18n.t("É bom ganhar de alguém que insiste tanto."), I18n.t("Você vai lembrar que disse isso.")]]


static func _after(state: Dictionary) -> Array:
	var row: Dictionary = state.log.back()
	var locker := I18n.t("Vestiário")
	if row.result == "nc":
		return ["locker", I18n.t("Sem resultado"), locker, [
			["manager", I18n.t("A comissão veio falar comigo. A luta ficou sem resultado.")],
			["player", I18n.t("Você avisa a Leda? Ela saiu pra conferir a súmula.")],
			["manager", I18n.t("Vou atrás dela. A bolsa de presença tá garantida.")],
		]]
	if row.result == "draw":
		return ["cage", I18n.t("Empate"), I18n.t("Após a decisão"), [
			["press", I18n.t("Quando ouviram o empate, vocês se olharam. O que passou pela sua cabeça?")],
			["player", I18n.t("Que a gente ia ter que fazer tudo outra vez.")],
			["press", I18n.t("Quer a revanche?")],
			["player", I18n.t("Já perguntei quando.")],
		]]
	var split := String(row.decision).contains("dividida")
	var majority := String(row.decision).contains("majoritária")
	if row.result == "loss":
		var lines: Array
		if split:
			lines = [
				["player", I18n.t("Um juiz me deu a luta. Queria ouvir a conta dos outros dois.")],
				["coach", I18n.t("Já pedi as papeletas. A gente vê round por round em casa.")],
			]
		elif majority:
			lines = [
				["player", I18n.t("Um marcou empate. Eu achei que ainda dava.")],
				["coach", I18n.t("Os outros dois deram pro outro lado. Vamos olhar com calma.")],
			]
		elif row.method in ["KO", "TKO"] or _medical(row):
			lines = [
				["coach", I18n.t("A entrevista tá cancelada. O médico quer te examinar de novo.")],
				["player", I18n.t("Me dá meu telefone. Quero que escutem minha voz lá em casa.")],
			]
		elif row.method == "FIN":
			lines = [
				["player", I18n.t("Eu bati. Tinha gente do lado de fora gritando pra eu aguentar.")],
				["coach", I18n.t("Ninguém ali tava dentro da chave. Você fez certo.")],
			]
		else:
			lines = [
				["coach", I18n.t("Quer que eu fique ou quer um minuto?")],
				["player", I18n.t("Fica. Me ajuda a tirar essa bandagem.")],
			]
		lines.append(["coach", I18n.t("O Davi cuida da imprensa. Eu vou com você.") if row.choice == "heat" else I18n.t("Deixaram um recado do outro córner. Te mandaram um abraço.")])
		return ["locker", I18n.t("Porta fechada"), locker, lines]
	var interview := _interview(row)
	var heat: bool = row.choice == "heat"
	var title := I18n.t("A entrevista")
	var place := "cage"
	match row.stage:
		0:
			interview.append(["press", I18n.t("Posso ligar o microfone de novo?") if heat else I18n.t("Quer mandar um abraço pra alguém?")])
			interview.append(["player", I18n.t("Se a turma das cinco estiver ouvindo, amanhã eu abro no horário.")])
		1:
			title = I18n.t("Uma assinatura")
			interview.append(["manager", I18n.t("Olha pra cá! Acabei de receber o contrato!")])
			interview.append(["player", I18n.t("Leda, pega o telefone. Hoje é você que dá a notícia em casa.")])
		2:
			interview.append(["press", I18n.t("E a foto da estreia?")])
			interview.append(["player", I18n.t("Manda a que aparece o pessoal do meu córner.")])
		3:
			var shared := false
			for fight: Dictionary in state.log:
				if fight.stage == 1 and fight.rival == row.rival:
					shared = true
					break
			if shared:
				interview.append(["press", I18n.t("Já chamou o carro?")])
				interview.append(["player", I18n.t("Cabe todo mundo no meu, Bia. Sem provocação agora.") if heat else I18n.t("O Davi já tá lá fora de olho no taxímetro.")])
			else:
				interview.append(["press", I18n.t("Fez bem em assinar essa luta?")])
				interview.append(["player", I18n.t("Agora vão ter que pôr meu nome na lista.")])
		4:
			interview.append(["press", I18n.t("Já sabe o que vai fazer na terça?")])
			interview.append(["player", I18n.t("Vou imprimir o ranking em dobro dessa vez.")])
		5:
			interview.append(["press", I18n.t("Agora você tem a disputa do título. Vai conseguir dormir?")])
			interview.append(["player", I18n.t("Hoje eu vou ver o sol nascer.")])
		6:
			place = "belt"
			title = I18n.t("O cinturão")
			interview.append(["press", I18n.t("Por que tá virando o cós da bermuda pra câmera?")])
			interview.append(["player", I18n.t("Quero que dê pra ler os nomes de quem me trouxe até aqui.")])
		7:
			place = "belt"
			title = I18n.t("Título defendido")
			interview.append(["press", I18n.t("Pra onde vai o cinturão hoje?")])
			interview.append(["player", I18n.t("Pra recepção da academia. Ainda tem gente na fila da foto.")])
	return [place, title, I18n.t("Depois da luta"), interview]


## Na interrupção médica ou finalização técnica pode não ter havido tapinha.
static func _medical(row: Dictionary) -> bool:
	return row.method == "FIN" and (row.decision.contains("técnica") or row.decision.contains("lesão"))


static func _interview(row: Dictionary) -> Array:
	var detail := String(row.decision)
	if detail.contains("dividida"):
		return [
			["press", I18n.t("Deu dois a um. Você parou de respirar no segundo cartão?")],
			["player", I18n.t("Até falarem meu nome. Se a Leda solta meu braço eu sento no chão.")],
		]
	if detail.contains("majoritária"):
		return [
			["press", I18n.t("Um empate e dois cartões a seu favor. Entendeu na hora?")],
			["player", I18n.t("Só quando levantaram minha mão. Já tava fazendo conta errada.")],
		]
	if _medical(row):
		return [
			["press", I18n.t("O que você perguntou pro árbitro na hora da interrupção?")],
			["player", I18n.t("Queria ouvir da equipe médica se tava tudo bem.")],
		]
	var call := I18n.t("Vitória por decisão unânime!")
	match row.method:
		"FIN": call = I18n.t("Vitória por finalização no %dº round!") % row.round
		"KO": call = I18n.t("Vitória por nocaute no %dº round!") % row.round
		"TKO": call = I18n.t("Vitória por nocaute técnico no %dº round!") % row.round
		"DEC": pass
		_: call = I18n.t("Temos o resultado oficial!")
	# A entrevista curta deixa a pergunta sobre o capítulo para a TV.
	if row.stage in [0, 3, 4, 7]:
		return [["announcer", call]]
	if row.choice == "heat":
		if row.stage == 6:
			return [
				["press", I18n.t("Depois daquela coletiva, como é segurar o cinturão de verdade?")],
				["player", I18n.t("Eu ainda tô com o braço tremendo. É bem mais pesado do que parece.")],
			]
		if row.stage == 5:
			return [
				["press", I18n.t("Até agora há pouco você olhava pra primeira fila. Procurava alguém?")],
				["player", I18n.t("Queria ver se o pessoal ficou até o fim. Vim cobrar minha chance.")],
			]
	if row.method == "FIN":
		return [
			["press", I18n.t("Deu pra ouvir o árbitro na hora da finalização?")],
			["player", I18n.t("Senti a batida primeiro. Quando ouvi, já tinha soltado.")],
		]
	if row.method in ["KO", "TKO"]:
		return [
			["press", I18n.t("O que você ouviu na hora da interrupção?")],
			["player", I18n.t("A Leda gritando pra eu ir pro canto. Aí veio o barulho da arena.")],
		]
	match row.camp:
		0:
			return [
				["press", I18n.t("O que vocês mais repetiram no treino?")],
				["player", I18n.t("Sair pro lado depois da sequência. A Leda me cobrava até no aquecimento.")],
			]
		1:
			return [
				["press", I18n.t("Em qual posição você passou mais tempo na academia?")],
				["player", I18n.t("De costas pra grade. A Leda mandava recomeçar toda vez que eu saía.")],
			]
		2:
			return [
				["press", I18n.t("Ainda tinha fôlego no fim?")],
				["player", I18n.t("No treino, quando eu pedia a hora, a Leda botava mais um minuto no relógio.")],
			]
		_:
			return [
				["press", I18n.t("Como foi treinar menos pra essa luta?")],
				["player", I18n.t("Na primeira semana eu ia pra academia mesmo assim. Ficava só olhando.")],
			]


static func _ending(state: Dictionary) -> Array:
	var place := I18n.t("Academia · 05h03")
	if state.ending == "defended":
		var phone := I18n.t("É a Bia. Quer te entrevistar ao vivo, com o cinturão.")
		if state.rivalry >= 50:
			phone = I18n.t("É a Bia. Quer saber quem você vai provocar na próxima coletiva.")
		return ["gym", I18n.t("A chave"), place, [
			["coach", I18n.t("O telefone tá tocando de novo. Vai atender?")],
			["manager", phone],
			["player", I18n.t("Fala que eu ligo às seis. Tem gente esperando lá fora.")],
			["coach", I18n.t("Empurra a porta com o ombro antes de…")],
			["player", I18n.t("Troquei a fechadura, Leda. Trouxe uma cópia da chave pra você.")],
		]]
	var call := I18n.t("A organização acabou de ligar. Tiraram nosso nome do próximo card.")
	if state.signed:
		call = I18n.t("A liga ligou. Depois da terceira derrota, resolveram encerrar o contrato.")
	return ["gym", I18n.t("No horário de sempre"), place, [
		["manager", call],
		["player", I18n.t("Eu ensaiei a semana inteira como ia contar isso pro pessoal.")],
		["coach", I18n.t("Conta quando quiser. A turma das cinco só quer saber quem dá a aula hoje.")],
		["player", I18n.t("Me dá a chave, Leda. Hoje eu abro.")],
	]]
