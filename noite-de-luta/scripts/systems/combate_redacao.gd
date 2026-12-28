extends RefCounted
## A redação trabalha só com a parte pública da ficha, a agenda e as súmulas
## publicadas. Cada matéria é uma fotografia da semana. O arquivo guarda
## somente texto e IDs, nunca duplica a gravação ou o objeto do atleta.

const Reel := preload("res://scripts/systems/fight_reel.gd")

# A primeira frase é uma chamada da própria resposta. A segunda conta como
# se prepara a ação e a terceira é o que o repórter procura ao rever o vídeo.
const TECHNIQUE := {
	"pressao": ["Eu olho para o pé de trás", "Quando ele encosta na grade, já posso tirar o espaço do outro lado. Aí cabe uma sequência no corpo sem eu precisar correr atrás.", "cortar a saída lateral antes de acelerar as mãos"],
	"contragolpe": ["Eu espero a segunda mão", "Se eu responder no primeiro jab, às vezes acabo entrando no direto. Dou meio passo, vejo o ombro girar e volto por dentro.", "fazer o primeiro ataque passar no vazio e responder antes da volta à guarda"],
	"nocauteador": ["O primeiro soco é para abrir a porta", "Mostro a mão da frente duas, três vezes. Quando a outra luva sai para aparar, o direto passa pelo espaço que ela deixou.", "usar o jab para tirar a luva da frente e limpar o caminho do direto"],
	"distancia": ["Se eu ouvir o chute na luva, já aprendi alguma coisa", "No próximo eu mostro o mesmo joelho e mudo a altura. Se o cotovelo subir de novo, a costela fica livre.", "ameaçar com o joelho e alternar a altura dos chutes"],
	"sprawl": ["A primeira defesa começa no meu jab", "Eu uso uma mão de cada vez e guardo o quadril. Se eu esticar os dois braços, é só mudar de nível que minhas pernas ficam ali.", "usar golpes curtos o bastante para defender a entrada nas pernas"],
	"wrestleboxe": ["Quero que a dúvida dure um segundo", "O primeiro passo do direto e o da queda são iguais. Se a guarda fica alta, eu desço. Se o quadril vai para trás, a mão chega.", "disfarçar a entrada nas pernas com o mesmo passo do direto"],
	"grade": ["Na grade, eu quero ganhar por dentro", "Eu ponho a testa debaixo do queixo e brigo pelo braço. Com a outra mão livre, dá para bater curto e mudar a pegada.", "ganhar a posição da cabeça no clinch e liberar uma mão para bater"],
	"pressao_chao": ["Para bater, primeiro eu tiro o apoio", "Se eu segurar o punho que vai buscar o chão, fica difícil levantar. Aí posso soltar a outra mão sem perder a posição.", "prender o braço de apoio antes de levantar o tronco para bater"],
	"controle": ["Se o quadril sai, eu perdi a posição", "Posso passar a guarda dez vezes. Se eu não acompanhar a primeira ponte com o joelho, vou ter de fazer tudo de novo.", "estabilizar o quadril antes de tentar passar a guarda"],
	"finalizador": ["Eu gosto da hora em que a luta parece travada", "Fico esperando o cotovelo afastar da costela. Aí entro por baixo do braço e consigo escolher entre atacar o pescoço e pegar as costas.", "atacar o espaço entre braço e costela para chegar às costas"],
	"brigador": ["Eu ouço o córner no meio da troca", "Às vezes gritam uma palavra só. Quando eu escuto ‘corpo’, baixo a mão uns centímetros e já dá para mudar a luta.", "misturar ganchos no corpo com os golpes na cabeça na curta distância"],
	"completo": ["Se eu puder escolher, quero duas saídas", "Uma entrada que não acaba em queda pode virar clinch. Se a gente se solta, eu tento sair batendo. Treino muito essa parte entre uma coisa e outra.", "emendar a tentativa de queda no clinch e golpear na saída"],
}

const TECHNIQUE_QUESTION := {
	"pressao": "Como você sabe a hora de apertar o ritmo na grade?",
	"contragolpe": "Qual é o sinal para soltar o contragolpe?",
	"nocauteador": "Como se prepara um golpe de nocaute?",
	"distancia": "Como um chute defendido pode ajudar no ataque seguinte?",
	"sprawl": "Como você ataca sem expor as pernas à queda?",
	"wrestleboxe": "Como você esconde a diferença entre socar e derrubar?",
	"grade": "O que se disputa quando os braços se enroscam no clinch?",
	"pressao_chao": "Quem está por cima já pode soltar as mãos?",
	"controle": "Qual é o segredo para manter a luta no chão?",
	"finalizador": "Em que momento você enxerga a chance de finalizar?",
	"brigador": "Dá tempo de pensar no meio de uma sequência de socos?",
	"completo": "O que você faz quando a primeira tentativa de queda falha?",
}

const VOICE := {
	"falastrao": ["Quem vai ler essa entrevista no outro córner?", "Tomara que leiam em voz alta. Se gastarem um treino inteiro tentando parar o que eu falei aqui, já ganhei o dia."],
	"humilde": ["Quem costuma ver primeiro os seus erros?", "Quem treina comigo todo dia. No vídeo eu vejo a mão que entrou. Na academia me lembram das três vezes em que eu já tinha baixado a guarda."],
	"frio": ["Você responde pouco na coletiva. E no intervalo?", "Menos ainda. Água, uma correção, uma respiração funda. Conheço a voz que preciso ouvir."],
	"guerreiro": ["Como você sabe que ainda tem ritmo para apertar?", "Eu testo com o pé. Se avancei e a perna de trás veio junto, dá para subir o ritmo. Se ficou lá atrás, é hora de respirar."],
	"mercenario": ["O que precisa vir junto com o próximo convite?", "Data e bolsa. Antes de falar de rival, quero saber quanto tempo dá para preparar a equipe e quanto desse trabalho eu consigo pagar."],
	"nervoso": ["Em que momento passa a ansiedade?", "Quando a gente encosta as luvas. Até ali eu já fiz a luta inteira na cabeça umas dez vezes. Depois só existe a próxima troca."],
	"disciplinado": ["Qual detalhe você anota quando chega em casa?", "Onde estava minha mão depois do último golpe da sequência. Todo mundo quer ver os acertos. Eu volto o vídeo até achar o instante em que dei espaço."],
	"preguicoso": ["Tem uma parte do treino que você pularia?", "A última série, fácil. É quando o técnico manda fazer devagar e percebe tudo que eu estava encurtando na pressa de terminar."],
	"encrenqueiro": ["Você consegue deixar uma provocação sem resposta?", "Consigo até a pesagem. Depois a gente se encontra de novo, sem microfone e com um árbitro no meio."],
	"showman": ["Quando você percebe a arquibancada?", "Quando o barulho some de repente. Geralmente é porque todo mundo viu a mesma abertura que eu. Dá vontade de arriscar ali."],
}

const CLOSING := [
	["Que instrução cabe em um minuto de intervalo?", "Uma só, de preferência. Quero ouvir onde tem espaço e voltar para testar no primeiro ataque."],
	["Qual é o teste mais difícil na academia?", "Começar o round de costas para a grade, com as mãos presas. Se eu sair dali com calma, sei que vou conseguir pensar no meio da confusão."],
	["O que faz você parar o vídeo de uma luta?", "Uma troca de base. Volto alguns segundos para ver se foi cansaço, se teve chute na perna ou se era uma armadilha."],
	["Qual parte da luta você gostaria de ouvir sem a torcida?", "O fim do round. Queria saber se o meu córner percebeu o mesmo que eu antes de a gente sentar para conversar."],
]


static func _qa(q: String, a: String) -> Dictionary:
	return {"q": q, "a": a}


static func _style(f: Fighter) -> String:
	var style := Styles.describe(f)
	if f.base == "mma":
		return "MMA" + style.trim_prefix(Styles.name("mma"))
	if f.base == "greco":
		return I18n.t("luta greco-romana") + style.trim_prefix(Styles.name("greco"))
	if style.length() > 1 and style[1] != style[1].to_upper():
		return style[0].to_lower() + style.substr(1)
	return style


static func _tech(f: Fighter) -> Array:
	return TECHNIQUE.get(Archetype.of(f), TECHNIQUE.completo)


static func _voice(w: GameWorld, f: Fighter) -> Dictionary:
	var cues: Array = []
	for key: String in f.traits:
		if VOICE.has(key):
			cues.append(VOICE[key])
	if cues.is_empty():
		cues = CLOSING
	var pair: Array = cues[hash([w.seed, f.id, w.week]) % cues.size()]
	return _qa(I18n.t(pair[0]), I18n.t(pair[1]))


static func _record(w: GameWorld, f: Fighter) -> Dictionary:
	var r := w.rank_of(f)
	if r == 0:
		return _qa(I18n.t("O que muda quando todo mundo da categoria estuda você?"),
			I18n.t("Eu tenho de assistir às minhas lutas como se fosse enfrentar a mim. É ali que eu procuro o que ficou fácil de prever."))
	if r > 0 and r <= 5:
		return _qa(I18n.t("Você ocupa o %dº lugar. Dá para escolher a próxima luta?") % r,
			I18n.t("Se eu ficar esperando uma combinação perfeita, alguém passa na frente. Olho primeiro quem está em atividade perto de mim."))
	if f.streak >= 2:
		return _qa(I18n.t("São %d vitórias seguidas. O que é mais difícil de repetir?") % f.streak,
			I18n.t("A paciência. Depois de uma vitória dá vontade de entrar no round seguinte de onde parei. Só que a distância mudou, o tempo mudou. Preciso medir tudo outra vez."))
	if f.streak < 0:
		return _qa(I18n.t("O que você revê primeiro numa derrota?"),
			I18n.t("Os trinta segundos antes de eu perder uma posição. É fácil lembrar o golpe que entrou. Quero saber por que eu estava ali para receber."))
	if w.age_of(f) >= 34:
		return _qa(I18n.t("Aos %d anos, qual treino você faz de outro jeito?") % w.age_of(f),
			I18n.t("O de contato. Prefiro começar numa posição ruim e resolver em um minuto. Posso fazer isso várias vezes sem transformar toda semana em semana de luta."))
	if f.fights() < 1:
		return _qa(I18n.t("O que você quer descobrir na estreia profissional?"),
			I18n.t("Como vou reagir quando sair o primeiro golpe que eu não esperava. Quero voltar à base sem olhar para o córner pedindo uma resposta."))
	return _qa(I18n.t("Se alguém só conhece seu cartel de %s, que parte da luta deveria ver?") % f.record_text(),
		I18n.t("Os primeiros segundos. Ali dá para ver quem manda no centro, quem troca a base, quem quer encostar. Muita coisa que aparece no fim começou ali."))


static func _camp(w: GameWorld, f: Fighter) -> Dictionary:
	var t := w.team(f.team_id)
	if t != null:
		var q := I18n.t("Como a equipe %s reproduz uma luta no treino?") % t.name
		match Archetype.of(f):
			"grade", "controle", "pressao_chao", "wrestleboxe":
				return _qa(q, I18n.t("A gente troca de parceiro no meio da disputa pela queda. Quando chega alguém descansado, eu descubro na hora se estava usando força demais."))
			"contragolpe", "distancia", "sprawl":
				return _qa(q, I18n.t("Marcam um limite no chão. Se eu pisar fora, perdi a troca, mesmo acertando. Isso me obriga a sair de lado antes de a grade aparecer nas minhas costas."))
			"finalizador":
				return _qa(q, I18n.t("O treino começa com a passagem quase pronta para quem está por cima. Tenho poucos segundos para recuperar a guarda e procurar o braço."))
			_:
				return _qa(q, I18n.t("Um parceiro faz o primeiro ataque e o outro espera minha saída. Se eu terminar a sequência de frente, o segundo me acha. É um jeito de treinar a volta."))
	return _qa(I18n.t("Como você escolhe alguém para fazer a manopla?"),
		I18n.t("Gosto de quem devolve um golpe de vez em quando, sem avisar. Se eu só ouvir o barulho da luva acertando, esqueço de proteger o rosto."))


static func _distance(f: Fighter, rival: Fighter) -> Dictionary:
	if rival != null:
		var delta := f.reach_cm - rival.reach_cm
		if absi(delta) >= 4 and mini(f.reach_cm, rival.reach_cm) > 0:
			if delta > 0:
				return _qa(I18n.t("São %d cm de vantagem na envergadura sobre %s. Onde isso aparece?") % [delta, rival.short_name()],
					I18n.t("Na hora de sair. Consigo pôr a mão da frente no caminho e já recolher o pé. Se eu ficar ali admirando o jab, esses centímetros somem."))
			return _qa(I18n.t("Como cortar os %d cm de vantagem de %s na envergadura?") % [-delta, rival.short_name()],
				I18n.t("Tenho de ganhar um passo por vez. Primeiro ameaço, deixo a mão da frente passar e acompanho ela na volta. Se eu saltar de longe, dá tempo de me ver chegando."))
		if f.southpaw != rival.southpaw and not f.vida.has("alterna") and not rival.vida.has("alterna"):
			return _qa(I18n.t("Com a base invertida em relação a %s, onde você põe o pé da frente?") % rival.short_name(),
				I18n.t("Por fora quando quero alinhar o direto. Por dentro quando quero esconder o chute com a perna de trás. Os dois caminhos têm um preço."))
	if f.vida.has("alterna"):
		return _qa(I18n.t("Quando vale trocar de base?"), I18n.t("Na saída. Se eu trocar parado no meio, as duas pernas ficam na mesma linha por um instante. É um convite para a queda."))
	return _qa(I18n.t("Na sua base %s, para onde vai a mão da frente?") % f.stance_name().to_lower(),
		I18n.t("Primeiro eu miro no peito. A cabeça engana, o peito acompanha o passo. Depois de duas ou três medidas, dá para buscar o queixo."))


static func _opponent(f: Fighter, rival: Fighter, b: Bout) -> Dictionary:
	var name := rival.short_name()
	if b.status == "feita":
		if int(b.press.get("fid", -1)) == f.id and not String(b.press.get("tq", "")).is_empty():
			return _qa(I18n.t("O que você disse no microfone depois da luta com %s?") % name, String(b.press.tq))
		var stat := _stats(b, f.id)
		if int(stat.get("td", 0)) >= 2:
			return _qa(I18n.t("Você completou %d quedas contra %s. Como conseguiu repetir a entrada?") % [int(stat.td), name],
				I18n.t("Fui mudando a altura da pegada. Quando a defesa desce para tirar minha mão do joelho, fica mais fácil juntar os braços na cintura."))
		if int(stat.get("kd", 0)) > 0:
			return _qa(I18n.t("O que passa pela cabeça quando você põe %s no chão com um golpe?") % name,
				I18n.t("Olho primeiro para as pernas. Se eu mergulhar de qualquer jeito na guarda, posso perder a vantagem na mesma hora."))
		if String(b.result.get("method", "")) == "DEC":
			return _qa(I18n.t("Como foi esperar a leitura dos cartões depois de enfrentar %s?") % name,
				I18n.t("Eu tentava lembrar o fim de cada round. É engraçado como uma troca de dez segundos ocupa mais a cabeça que o resto da luta."))
		return _qa(I18n.t("Que parte da luta com %s você quer rever com o córner?") % name,
			I18n.t("A primeira troca. Quero comparar o que eu enxerguei ali dentro com o que a câmera mostra por fora. O alcance costuma parecer outro."))
	if Rivalry.meetings(f, rival.id) > 0:
		return _qa(I18n.t("O que dá para aproveitar do encontro anterior com %s?") % name,
			I18n.t("O tempo da reação. Posso até fingir a mesma entrada e procurar outra saída. A memória da primeira luta vale para os dois lados."))
	if b.short_notice == f.id:
		return _qa(I18n.t("Por que aceitar %s em cima da hora?") % name,
			I18n.t("É uma oportunidade de mostrar o que eu já faço bem. Com pouco tempo, cortei o plano até sobrar o que consigo repetir mesmo sob pressão."))
	var danger := String(_tech(rival)[2])
	return _qa(I18n.t("O que mais preocupa no jogo de %s?") % name,
		I18n.t("A facilidade para %s. Se eu esperar o movimento inteiro para reagir, vou estar sempre um tempo atrás.") % I18n.t(danger))


static func _interview(w: GameWorld, f: Fighter, b: Bout) -> Dictionary:
	var rival := w.fighter(b.other(f.id)) if b != null else null
	var tech := _tech(f)
	var hook := I18n.t(tech[0])
	var questions := []
	if rival != null:
		questions.append(_opponent(f, rival, b))
	var question: String = TECHNIQUE_QUESTION.get(Archetype.of(f), TECHNIQUE_QUESTION.completo)
	questions.append(_qa(I18n.t(question), hook + ". " + I18n.t(tech[1])))
	questions.append(_distance(f, rival))
	questions.append(_camp(w, f))
	questions.append(_record(w, f))
	questions.append(_voice(w, f))
	var title := I18n.t("“%s”, diz %s") % [hook, f.display_name()]
	var copy := I18n.t("Aos %d anos, %s fala do treino e da vida no %s.") % [w.age_of(f), f.short_name(), Matchmaker.division_name(f.division)]
	if rival != null:
		var event_name := w.event(b.event_id).name
		if b.status == "feita":
			var stat := _stats(b, f.id)
			if not String(b.press.get("tq", "")).is_empty() and int(b.press.get("fid", -1)) == f.id:
				title = I18n.t("O que %s disse no microfone depois da luta com %s") % [f.short_name(), rival.short_name()]
			elif int(stat.get("td", 0)) >= 2:
				title = I18n.t("%s explica como conseguiu derrubar %s %d vezes") % [f.short_name(), rival.short_name(), int(stat.td)]
			elif int(stat.get("kd", 0)) > 0:
				title = I18n.t("%s conta o que pensou ao ver %s cair") % [f.short_name(), rival.short_name()]
			elif String(b.result.get("method", "")) == "DEC":
				title = I18n.t("%s relembra a espera pelos cartões contra %s") % [f.short_name(), rival.short_name()]
			elif f.streak >= 2:
				title = I18n.t("Após %d vitórias seguidas, %s abre o jogo sobre a fase atual") % [f.streak, f.display_name()]
			else:
				title = I18n.t("%s revê duelo com %s e conta como treina") % [f.short_name(), rival.short_name()]
			copy = I18n.t("Depois do %s, %s fala sobre o duelo com %s, a rotina de treinos e o momento na carreira.") % [event_name, f.display_name(), rival.display_name()]
		else:
			title = I18n.t("%s explica como vai enfrentar %s") % [f.display_name(), rival.short_name()]
			if Rivalry.meetings(f, rival.id) > 0:
				title = I18n.t("%s volta a encarar %s e conta o que leva da primeira luta") % [f.short_name(), rival.short_name()]
			elif b.short_notice == f.id:
				title = I18n.t("Por que %s aceitou enfrentar %s em cima da hora") % [f.display_name(), rival.short_name()]
			elif mini(f.reach_cm, rival.reach_cm) > 0 and absi(f.reach_cm - rival.reach_cm) >= 4:
				if f.reach_cm < rival.reach_cm:
					title = I18n.t("Como %s pretende encurtar a distância contra %s") % [f.short_name(), rival.short_name()]
				else:
					title = I18n.t("%s vê vantagem de %d cm na saída das trocas com %s") % [f.short_name(), f.reach_cm - rival.reach_cm, rival.short_name()]
			elif f.southpaw != rival.southpaw and not f.vida.has("alterna") and not rival.vida.has("alterna"):
				title = I18n.t("%s detalha a disputa pelo pé da frente contra %s") % [f.short_name(), rival.short_name()]
			elif w.rank_of(f) == 0:
				title = I18n.t("No topo da categoria, %s estuda o próprio jogo antes de enfrentar %s") % [f.short_name(), rival.short_name()]
			copy = I18n.t("Na preparação para o %s, %s fala sobre o jogo de %s e a rotina na academia.") % [event_name, f.display_name(), rival.display_name()]
	var intro := I18n.t("%s tem cartel de %s e formação em %s. Confira a conversa com o Combate.") % [f.ring_name(), f.record_text(), _style(f)]
	if RealWorld.is_real(w) or RealWorld.is_real_fighter(f) or f.vida.has("liga_real"):
		intro = I18n.t("Entrevista fictícia da carreira simulada.") + " " + intro
	var art := _story(w, "entrevista", title, copy, [intro], [f.id, rival.id] if rival != null else [f.id], b)
	art["qa"] = questions
	return art


static func _story(w: GameWorld, kind: String, title: String, lede: String, body: Array, ids: Array, b: Bout = null) -> Dictionary:
	var art := Combate._art(kind, 50.0, title, lede, body, ids)
	art["wk"] = w.week
	if b != null:
		art["bout"] = b.id
		art["ev"] = w.event(b.event_id).name
	return art


static func _stats(b: Bout, fid: int) -> Dictionary:
	var stats: Variant = b.result.get("stats")
	if not stats is Array or stats.size() != 2:
		return {}
	var row: Variant = stats[0 if fid == b.a else 1]
	return row if row is Dictionary else {}


static func _numbers(b: Bout, f: Fighter) -> String:
	var stats := _stats(b, f.id)
	var fragments := []
	var landed := int(stats.get("sig_land", 0))
	var attempts := int(stats.get("sig_att", 0))
	if attempts > 0 and stats.has("sig_land"):
		fragments.append(I18n.t("acertou %d de %d golpes significativos") % [landed, attempts])
	if int(stats.get("td_att", 0)) > 0 and stats.has("td"):
		fragments.append(I18n.t("completou %d de %d tentativas de queda") % [int(stats.td), int(stats.td_att)])
	if float(stats.get("ctrl", 0.0)) >= 1.0:
		fragments.append(I18n.t("somou %s de controle") % Fmt.elapsed(float(stats.ctrl)))
	if int(stats.get("sub_att", 0)) > 0:
		fragments.append(I18n.t("buscou a finalização %s") % Fmt.plural(int(stats.sub_att), "vez", "vezes"))
	return "%s %s." % [f.short_name(), Noticiario._and(fragments)] if not fragments.is_empty() else ""


## Escolhe um lance identificável nos recortes que existem. A fita é parcial,
## então o texto nunca presume o que houve entre dois recortes.
## A referência aponta para a ação na fita, sem copiar os dados do combate.
static func highlight(w: GameWorld, b: Bout) -> Dictionary:
	var best := {}
	var weight := -1.0
	for i in b.reel.size():
		var clip: Array = b.reel[i]
		if clip.size() < 2 or not clip[1] is Array:
			continue
		var invalid := func(row: Variant) -> bool:
			return not row is Array or row.size() < 11 or not row[10] is Dictionary or (row.size() > 11 and (not row[11] is Array or row[11].size() < Reel.VITALS.size() * 2))
		if clip[1].any(invalid):
			continue
		var sequence := Reel.unpack(clip)
		for j in sequence.size():
			var beat: Dictionary = sequence[j]
			var side := int(beat.side)
			if side not in [0, 1]:
				continue
			var action := ""
			var priority := 0.0
			match String(beat.type):
				"fin":
					if not beat.get("lock", false):
						continue
					var sub := Styles.sub(String(beat.get("sub", "")))
					action = I18n.t("encaixou %s %s") % [String(sub.get("art", "a")), String(sub.get("name", "finalização"))]
					priority = 7.0
				"escapa":
					action = I18n.t("escapou da tentativa de finalização")
					priority = 7.5
				"kd":
					action = I18n.t("conseguiu o knockdown com %s") % String(FightEngine.STRIKE_NAMES.get(beat.get("k", ""), I18n.t("um golpe")))
					priority = 6.0
				"queda":
					if not beat.get("ok", false):
						continue
					action = I18n.t("completou a queda junto à grade") if beat.cage else I18n.t("levou a luta para o chão")
					priority = 4.0
				"raspa":
					action = I18n.t("inverteu a posição no chão")
					priority = 5.0
				"gnp":
					if not beat.get("hit", false):
						continue
					action = I18n.t("acertou um golpe por cima, na luta de chão")
					priority = 2.0
				"golpe":
					if not beat.get("hit", false):
						continue
					action = I18n.t("acertou %s") % String(FightEngine.STRIKE_NAMES.get(beat.get("k", ""), I18n.t("um golpe")))
					if beat.get("ctr", false) and not action.contains(" na saída"):
						action += I18n.t(" no contragolpe")
					priority = 3.0
				_:
					continue
			if priority >= weight:
				var who := w.fighter(b.a if side == 0 else b.b)
				var text := I18n.t("Na gravação, aos %s do %dº round, %s %s.") % [Fmt.elapsed(float(beat.t)), int(beat.r), who.short_name(), action]
				best = {"text":text, "cue":[i, j, int(beat.r), int(beat.t), beat.type, side]}
				weight = priority
	return best


static func _breakdown(w: GameWorld, b: Bout) -> Dictionary:
	var fa := w.fighter(b.a)
	var fb := w.fighter(b.b)
	var first := _stats(b, fa.id)
	var second := _stats(b, fb.id)
	var title := I18n.t("Por dentro de %s vs %s") % [fa.short_name(), fb.short_name()]
	var lede := I18n.t("No %s, %s.") % [w.event(b.event_id).name, Noticiario._line(w, b)]
	if String(b.result.get("method", "")) == "TKO":
		var win := w.fighter(int(b.result.winner_id))
		var lost := w.fighter(b.other(win.id))
		lede = I18n.t("No %s, %s venceu %s por nocaute técnico no %dº round.") % [w.event(b.event_id).name, win.display_name(), lost.display_name(), int(b.result.get("round", 1))]
	var body := []
	var frame := highlight(w, b)
	if not frame.is_empty():
		body.append(frame.text)
	for f: Fighter in [fa, fb]:
		var line := _numbers(b, f)
		if line != "":
			body.append(line)
	var gap := int(first.get("sig_land", 0)) - int(second.get("sig_land", 0))
	var more := fa if gap > 0 else fb
	var less := fb if gap > 0 else fa
	var winner := int(b.result.get("winner_id", -1))
	if first.has("sig_land") and second.has("sig_land") and absi(gap) >= 6 and winner == less.id:
		title = I18n.t("%s acerta %d golpes significativos a mais e perde para %s") % [more.short_name(), absi(gap), less.short_name()]
	elif int(first.get("kd", 0)) > 0 and int(second.get("kd", 0)) > 0:
		title = I18n.t("%s e %s trocam knockdowns no %s") % [fa.short_name(), fb.short_name(), w.event(b.event_id).name]
	elif String(b.result.get("method", "")) == "FIN" and winner >= 0:
		title = I18n.t("Os números da finalização de %s sobre %s") % [w.fighter(winner).short_name(), w.fighter(b.other(winner)).short_name()]
	elif maxi(int(first.get("td", 0)), int(second.get("td", 0))) >= 3:
		var top := fa if int(first.get("td", 0)) > int(second.get("td", 0)) else fb
		title = I18n.t("As quedas de %s no duelo com %s") % [top.short_name(), w.fighter(b.other(top.id)).short_name()]
	for pair: Array in [[first, fa], [second, fb]]:
		var stats: Dictionary = pair[0]
		var fighter: Fighter = pair[1]
		if int(stats.get("td_att", 0)) >= 3 and int(stats.get("td", -1)) == 0:
			body.append(I18n.t("A defesa de %s frustrou as %d tentativas de queda de %s.") % [w.fighter(b.other(fighter.id)).short_name(), int(stats.td_att), fighter.short_name()])
			break
	if String(b.result.get("method", "")) in ["DEC", "EMP"]:
		var scores := Combate._cards(b)
		if scores != "":
			body.append(I18n.t("Os cartões marcaram %s na ordem %s vs %s.") % [scores, fa.short_name(), fb.short_name()])
	if body.size() < 2:
		return {}
	var article := _story(w, "raiox", title, lede, body, [fa.id, fb.id], b)
	if not frame.is_empty():
		article["cue"] = frame.cue
	return article


static func _date(week: int) -> String:
	var d := GameWorld.date_of(week, 5)
	return Fmt.date_long(int(d.day), int(d.month), int(d.year))


static func _preview(w: GameWorld, b: Bout) -> Dictionary:
	var fa := w.fighter(b.a)
	var fb := w.fighter(b.b)
	var venue := w.event(b.event_id)
	var delta := fa.reach_cm - fb.reach_cm
	var longest := fa if delta > 0 else fb
	var other := fb if delta > 0 else fa
	var title := I18n.t("Quem dita a distância em %s vs %s?") % [fa.short_name(), fb.short_name()]
	var lede := I18n.t("%s e %s se enfrentam no %s, em %s. Veja os caminhos de cada lado.") % [fa.display_name(), fb.display_name(), venue.name, _date(b.week)]
	var body := []
	var h2h := Rivalry.h2h_text(fa, fb.id)
	if h2h != "":
		title = I18n.t("O que muda no reencontro de %s com %s?") % [fa.short_name(), fb.short_name()]
		body.append(I18n.t("O retrospecto do confronto é de %s, com as vitórias de %s em primeiro lugar.") % [h2h, fa.short_name()])
	if absi(delta) >= 4 and mini(fa.reach_cm, fb.reach_cm) > 0:
		if h2h == "":
			title = I18n.t("Como %s pode neutralizar os %d cm de vantagem de %s?") % [other.short_name(), absi(delta), longest.short_name()]
		body.append(I18n.t("%s tem %d cm a mais de envergadura. Para %s, uma opção é entrar no instante em que o jab começa a voltar.") % [longest.short_name(), absi(delta), other.short_name()])
	elif fa.southpaw != fb.southpaw and not fa.vida.has("alterna") and not fb.vida.has("alterna"):
		if h2h == "":
			title = I18n.t("Bases opostas mudam a disputa por espaço entre %s e %s") % [fa.short_name(), fb.short_name()]
		body.append(I18n.t("As bases são opostas. Quem pisar por fora do pé da frente pode abrir caminho para o direto antes de receber a resposta."))
	else:
		body.append(I18n.t("O primeiro teste é a linha do centro. Vale observar quem começa as trocas e quem precisa dar o primeiro passo para trás."))
	var plan_a := I18n.t(_tech(fa)[2])
	var plan_b := I18n.t(_tech(fb)[2])
	if plan_a == plan_b:
		body.append(I18n.t("O plano de %s também serviria para %s. Quem conseguir %s pode forçar o outro lado a mudar de estratégia.") % [fa.short_name(), fb.short_name(), plan_a])
	else:
		body.append(I18n.t("Com base em %s, %s pode %s.") % [_style(fa), fa.short_name(), plan_a])
		body.append(I18n.t("O caminho para %s, que traz %s no repertório, é %s.") % [fb.short_name(), _style(fb), plan_b])
	body.append(I18n.t("O cartel de %s é %s. O de %s, %s.") % [fa.short_name(), fa.record_text(), fb.short_name(), fb.record_text()])
	return _story(w, "duelo", title, lede, body, [fa.id, fb.id], b)


static func _gym(w: GameWorld, athletes: Array) -> Dictionary:
	var lead: Fighter = athletes[0]
	var team := w.team(lead.team_id)
	var body := []
	var ids := []
	var labels := []
	for f: Fighter in athletes.slice(0, 3):
		ids.append(f.id)
		labels.append(f.display_name() if labels.has(f.short_name()) else f.short_name())
		var line := I18n.t("%s disputa o %s e tem cartel de %s.") % [f.display_name(), Matchmaker.division_name(f.division), f.record_text()]
		var knockouts := int(f.record.get("ko_w", 0))
		var subs := int(f.record.get("sub_w", 0))
		if knockouts > subs:
			line += " " + I18n.t("Já venceu por nocaute %s.") % Fmt.plural(knockouts, "vez", "vezes")
		elif subs > 0:
			line += " " + I18n.t("Já conseguiu %s.") % Fmt.plural(subs, "finalização", "finalizações")
		else:
			line += " " + I18n.t("Tem formação em %s.") % _style(f)
		var next := w.bout(f.bout_id)
		if next != null and next.status == "marcada" and next.has(f.id) and next.week >= w.week:
			var rival := w.fighter(next.other(f.id))
			if rival != null:
				line += " " + I18n.t("Tem compromisso com %s em %s.") % [rival.display_name(), _date(next.week)]
		body.append(line)
	var title := I18n.t("Onde treinam %s?") % Noticiario._and(labels)
	var place: String = team.name
	if team.city != "":
		place += I18n.t(", em %s") % team.city
	var lede := I18n.t("Conheça os nomes que dividem o tatame com %s na %s.") % [lead.display_name(), place]
	var partner: Fighter = athletes[1]
	if _style(lead) != _style(partner):
		body.push_front(I18n.t("Na mesma sala de treino convivem duas escolas. %s traz a experiência em %s. Já a base de %s vem de %s.") % [labels[0], _style(lead), labels[1], _style(partner)])
	else:
		body.push_front(I18n.t("%s e %s têm a mesma formação em %s. A semelhança vai até o cartel?") % [labels[0], labels[1], _style(lead)])
	return _story(w, "bastidor", title, lede, body, ids)


static func _radar(w: GameWorld, f: Fighter) -> Dictionary:
	var knockouts := int(f.record.get("ko_w", 0))
	var subs := int(f.record.get("sub_w", 0))
	var age := w.age_of(f)
	var name := f.display_name()
	var title := I18n.t("O que observar no jogo de %s") % name
	if f.streak >= 3:
		title = I18n.t("%s emenda %d vitórias no %s") % [name, f.streak, Matchmaker.division_name(f.division)]
	elif int(f.record.get("l", 0)) == 0 and int(f.record.get("w", 0)) > 1:
		title = I18n.t("%s já tem %d vitórias e segue sem perder") % [name, int(f.record.w)]
	elif age <= 23:
		title = I18n.t("Aos %d anos, %s ganha espaço no %s") % [age, name, Matchmaker.division_name(f.division)]
	elif subs >= 3 and subs > knockouts:
		title = I18n.t("%s já finalizou %d vezes como profissional") % [name, subs]
	elif knockouts >= 3:
		title = I18n.t("Os %d nocautes no cartel de %s") % [knockouts, name]
	var lede := I18n.t("Com base em %s, %s tem cartel de %s na carreira.") % [_style(f), f.ring_name(), f.record_text()]
	var body := []
	var wins := int(f.record.get("w", 0))
	var early := knockouts + subs
	if early > 0 and wins >= early:
		body.append(I18n.t("%s resolveu %d de %d vitórias antes dos cartões.") % [f.short_name(), early, wins])
	elif wins > 0 and wins == int(f.record.get("dec_w", 0)):
		body.append(I18n.t("Até aqui, todas as vitórias de %s vieram na decisão.") % f.short_name())
	if f.reach_cm > 0 and f.height_cm > 0:
		body.append(I18n.t("Com %d cm de altura e %d cm de envergadura, %s luta em base %s.") % [f.height_cm, f.reach_cm, f.short_name(), f.stance_name().to_lower()])
	body.append(I18n.t("Para acompanhar a próxima luta, vale prestar atenção na capacidade de %s.") % I18n.t(_tech(f)[2]))
	return _story(w, "radar", title, lede, body, [f.id])


static func _importance(w: GameWorld, b: Bout) -> float:
	var score := 12.0 * w.event(b.event_id).tier + (36.0 if b.title else 0.0) + (14.0 if b.main_event else 0.0)
	if b.status == "feita":
		score += (18.0 if not b.reel.is_empty() else 0.0) + (25.0 if b.press.has("tq") else 0.0)
	else:
		score -= 10.0 * (b.week - w.week)
	for fid: int in [b.a, b.b]:
		var f := w.fighter(fid)
		score += f.popularity * 0.25 + (35.0 if w.is_user_fighter(f) or w.is_followed(f) else 0.0)
	return score


## Fecha a pauta sem escolher a mesma luta para três formatos. Os nomes do
## arquivo anterior perdem prioridade. Um empate mantém a ordem do card.
static func supplement(w: GameWorld, main: Array) -> Array:
	var busy := {}
	var covered := {}
	var recent := {}
	var club_seen := {}
	for a: Dictionary in main:
		for fid: int in a.get("f", []):
			busy[fid] = true
		if a.has("bout"):
			covered[int(a.bout)] = true
	for ed: Dictionary in Combate.editions(w):
		var gap := w.week - int(ed.wk)
		if gap < 1 or gap > 6:
			continue
		for a: Dictionary in ed.get("a", []):
			if a.k in ["entrevista", "radar"] and not a.f.is_empty():
				recent[int(a.f[0])] = true
			if a.k == "bastidor" and not a.f.is_empty():
				var first := w.fighter(int(a.f[0]))
				if first != null:
					club_seen[first.team_id] = true
			if a.has("bout") and a.k == "duelo":
				var advertised := w.bout(int(a.bout))
				if advertised != null and advertised.status == "marcada":
					covered[advertised.id] = true
	var past := []
	var future := []
	var scores := {}
	for ev: FightEvent in w.events.values():
		if ev.week < w.week - 1 or ev.week > w.week + 3:
			continue
		for bid: int in ev.bouts:
			var b := w.bout(bid)
			if b == null or b.event_id != ev.id or b.week != ev.week or w.fighter(b.a) == null or w.fighter(b.b) == null:
				continue
			if b.status == "feita" and b.week == w.week - 1:
				var winner := int(b.result.get("winner_id", -1))
				if not b.has(winner) and String(b.result.get("method", "")) not in ["EMP", "NC", "SR"]:
					continue
				past.append(b)
			elif b.status == "marcada" and b.week >= w.week and not ev.done:
				future.append(b)
			else:
				continue
			scores[b.id] = _importance(w, b)
	var priority := func(x: Bout, y: Bout) -> bool:
		return float(scores[x.id]) > float(scores[y.id])
	past.sort_custom(priority)
	future.sort_custom(priority)

	# Em carreiras novas a agenda pode ainda estar em branco. A pauta
	# reserva espaço para as duas divisões e para uma academia diferente.
	var gyms := {}
	var eligible := []
	var rank := {}
	for f: Fighter in w.fighters.values():
		if f.retired or not f.is_pro():
			continue
		var label := f.id
		eligible.append(f)
		rank[label] = f.popularity * 0.52 + 0.15 * float(hash([w.seed, w.week, label]) % 380) \
			+ (24.0 if w.is_followed(f) or w.is_user_fighter(f) else 0.0) \
			- (125.0 if recent.has(label) or busy.has(label) else 0.0)
		if f.team_id >= 0 and not club_seen.has(f.team_id) and w.team(f.team_id) != null:
			if not gyms.has(f.team_id):
				gyms[f.team_id] = []
			gyms[f.team_id].append(f)
	var prominent := func(x: Fighter, y: Fighter) -> bool:
		return float(rank[x.id]) > float(rank[y.id])
	eligible.sort_custom(prominent)
	var extra := []
	var guests := {}
	for pool: Array in [past, future]:
		var candidate: Fighter
		var match_bout: Bout
		var high := -INF
		for b: Bout in pool:
			if covered.has(b.id) and not (b.status == "feita" and b.press.has("tq")):
				continue
			for fid: int in [b.a, b.b]:
				var f := w.fighter(fid)
				if guests.has(fid) or f.retired or (b.status == "feita" and int(b.result.get("winner_id", -1)) < 0):
					continue
				var s := float(scores[b.id]) + float(rank.get(fid, 0.0)) * 0.2
				if not guests.is_empty() and guests.values()[0] != f.sex:
					s += 80.0
				if recent.has(fid):
					s -= 95.0
				if int(b.press.get("fid", -1)) == fid and b.press.has("tq"):
					s += 32.0
				if s > high:
					candidate = f
					match_bout = b
					high = s
		if candidate == null:
			for f: Fighter in eligible:
				if guests.has(f.id):
					continue
				if candidate == null:
					candidate = f
				if guests.is_empty() or f.sex != guests.values()[0]:
					candidate = f
					break
		if candidate != null:
			guests[candidate.id] = candidate.sex
			busy[candidate.id] = true
			if match_bout != null:
				covered[match_bout.id] = true
			extra.append(_interview(w, candidate, match_bout))
	var reports := 0
	for b: Bout in past:
		if covered.has(b.id) or String(b.result.get("detail", "")).begins_with("desclassifica"):
			continue
		var report := _breakdown(w, b)
		if report.is_empty():
			continue
		extra.append(report)
		busy[b.a] = true
		busy[b.b] = true
		reports += 1
		if reports >= 2:
			break
	var previews := 0
	for b: Bout in future:
		if covered.has(b.id):
			continue
		extra.append(_preview(w, b))
		busy[b.a] = true
		busy[b.b] = true
		previews += 1
		if previews >= (2 if reports == 0 else 1):
			break
	for f: Fighter in eligible:
		var group: Array = gyms.get(f.team_id, [])
		if busy.has(f.id) or group.size() < 2:
			continue
		group.sort_custom(prominent)
		var gym := _gym(w, group)
		for fid: int in gym.f:
			busy[fid] = true
		extra.append(gym)
		break
	var target := maxi(6, extra.size() + 1)
	for f: Fighter in eligible:
		if busy.has(f.id) or recent.has(f.id):
			continue
		extra.append(_radar(w, f))
		if extra.size() >= target:
			break
	return extra
