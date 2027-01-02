extends RefCounted
## O arsenal do atleta. São seis lugares: um golpe para cada braço e cada perna, uma queda e uma finalização. Golpe se
## aprende com alguém (o técnico, um colega, a derrota, o vídeo de um campeão), amadurece no aparelho certo e na luta, e o
## mais afiado pode virar o golpe da casa (`Fighter.sig`).
##
## Vale na luta porque mora em `f.vida.golpes` (`StrikesDesign`): o motor solta mais o que está no arsenal e, na luta
## jogada, técnica + para a frente + o botão daquele membro sai com ele (`PadMoves`).
##
## Estado em `w.athlete.arte`: own {lugar: golpe}, know {golpe: {x, w, r, n, ko}}, now {k, x, r, n, k2, w}, half {golpe: x}
## (começou e largou), offer {w, rows}, lesson (o que o parou), seen (lutas já contadas), log, deals.
const Day := preload("res://scripts/systems/gym_day.gd")
const Am := preload("res://scripts/systems/amateur_circuit.gd")
const SLOTS := ["mf", "mt", "pf", "pt", "queda", "fin"]
const LIMBS := ["mf", "mt", "pf", "pt"]
const PLACES := {"mf": "Mão da frente", "mt": "Mão de trás", "pf": "Perna da frente", "pt": "Perna de trás", "queda": "Queda", "fin": "Finalização"}
## Quanto cada aparelho ensina de cada família de golpe.
const WHERE := {
	"mao": {"manopla": 1.0, "saco": 0.85, "teto": 0.5, "pera": 0.35, "sparring": 1.1},
	"cotovelo": {"manopla": 1.0, "saco": 0.9, "sparring": 0.7},
	"joelho": {"chutes": 1.0, "saco": 0.9, "sparring": 0.8},
	"chute": {"chutes": 1.0, "saco": 0.85, "sparring": 1.0},
	"queda": {"queda": 1.0, "sprawl": 0.45, "sparring": 0.7},
	"fin": {"chao": 1.0, "sparring": 0.5}}
## Sessões do quadro da semana (`athlete_camp`) que também contam, quando o atleta não treina com as próprias mãos.
const PLAN := {"mao": {"tec": 1.0, "spar": 0.8, "rival": 0.6}, "cotovelo": {"tec": 0.9, "spar": 0.5}, "joelho": {"tec": 0.9, "spar": 0.6},
	"chute": {"tec": 1.0, "spar": 0.8, "rival": 0.6}, "queda": {"queda": 1.0, "spar": 0.6}, "fin": {"chao": 1.0, "spar": 0.4}}
## Afiação: a partir de quanto cada palavra vale.
const STAGES := [[100.0, "Mortal", "Mortal"], [65.0, "Afiado", "Afiada"], [30.0, "Firme", "Firme"], [0.0, "Novo", "Nova"]]
## Nomes que pedem "a": o resto é masculino.
const SHE := ["Cotovelada", "Joelhada", "Palmada", "Meia-lua", "Queda", "Baiana", "Pegada", "Guilhotina", "Chave", "Kimura", "Americana", "Anaconda", "Omoplata", "Botinha"]
const SHARP := 65.0
const MAX := 100.0
## Semanas que uma oferta espera.
const FRESH := 7
const LOG := 40
const HARD := {"mata_leao": 0.9, "guilhotina": 1.0, "chave_braco": 1.1, "kimura": 1.1, "americana": 1.0, "triangulo": 1.25, "katagatame": 1.2, "darce": 1.5, "anaconda": 1.5,
	"omoplata": 1.7, "chave_calcanhar": 1.5, "chave_joelho": 1.5, "botinha": 1.2, "norte_sul": 1.6, "neck_crank": 1.3, "ezekiel": 1.4, "twister": 2.3,
	"duas_pernas": 1.0, "single": 1.0, "baiana": 1.1, "trip": 1.0, "corpo": 1.0, "single_baixa": 1.3, "ankle_pick": 1.25, "levantamento": 1.4, "suplex": 1.9,
	"quadril": 1.35, "uchi_mata": 1.6, "seoi": 1.55, "harai": 1.55, "pegada_cinto": 1.3, "puxar_guarda": 0.9}
const SHOW := ["joelhada_voadora", "superman", "chute_machado", "chute_gancho", "chute_pergunta", "chute_pergunta_frente", "chute_frontal_rosto", "chute_lateral_alto", "cruzado_salto", "gancho_gazela", "chute_frontal_salto", "suplex", "twister", "omoplata"]
## O que o amador não pode usar.
const BARRED := ["chave_calcanhar", "neck_crank", "twister"]

## Para que serve cada um: a linha embaixo do nome.
const USE := {
	"duas_pernas": "Leva do meio da jaula, sem precisar da grade.", "single": "Ele segura uma vez. Você emenda a segunda.", "baiana": "Uma perna só, e ele cai sentado.",
	"trip": "Tira o pé dele quando os dois estão agarrados.", "corpo": "Na grade, pela cintura, sem pressa.", "single_baixa": "Entra rente ao chão, onde ninguém olha.",
	"ankle_pick": "Pega o tornozelo de quem anda para trás.", "levantamento": "Tira do chão e escolhe onde ele cai.", "suplex": "O ginásio inteiro levanta junto.",
	"quadril": "Quem encosta demais voa por cima.", "uchi_mata": "A perna sobe por dentro e leva o corpo todo.", "seoi": "Ele empurra e passa por cima do seu ombro.",
	"harai": "Varre a perna de apoio no meio da puxada.", "pegada_cinto": "Agarrou a cintura, acabou a conversa.", "puxar_guarda": "Cai por baixo de propósito, já atacando.",
	"mata_leao": "Chegou nas costas, a luta acaba em segundos.", "guilhotina": "Cobra caro de quem entra na queda de cabeça baixa.", "chave_braco": "Basta ele esticar o braço uma vez.",
	"triangulo": "De costas no chão e mesmo assim mandando.", "kimura": "Prende o braço e escolhe: vira ou finaliza.", "americana": "Por cima, devagar, até ele bater.",
	"katagatame": "Aperta com o próprio ombro dele.", "darce": "Aparece quando ele tenta virar.", "anaconda": "Pega quem levanta pela cabeça.", "omoplata": "Prende o ombro com as pernas.",
	"chave_calcanhar": "Ninguém espera, e ninguém demora a bater.", "chave_joelho": "Vira a luta por baixo, pela perna.", "botinha": "Ele tenta passar e perde o pé.",
	"norte_sul": "Some com o ar dele por cima da cabeça.", "neck_crank": "Nem precisa encaixar no pescoço.", "ezekiel": "Sai de onde parece que não tem nada.", "twister": "Quase ninguém no mundo acerta isso.",
	"superman": "Finge o chute e chega com o soco.", "backfist": "Ninguém vê chegar. Quem erra fica de costas.", "cotovelada_giratoria": "Ninguém vê chegar. Quem erra fica de costas.",
	"joelhada_voadora": "Vale a noite. Quem erra cai no chão.", "chute_giratorio": "O calcanhar na costela para qualquer um.", "chute_rodado": "Um acerto e a luta acaba. Errar custa caro.",
	"chute_meia_lua": "Um acerto e a luta acaba. Errar custa caro.", "chute_voador": "Um acerto e vira vídeo do ano.", "chute_machado": "Sobe na frente e desce na cabeça.",
	"chute_pergunta": "Começa na perna e termina na cabeça.", "chute_pergunta_frente": "Começa na perna e termina na cabeça.", "chute_gancho": "Passa do rosto e volta com o calcanhar.",
	"chute_frontal_rosto": "Vem por baixo, por dentro da guarda, no queixo.", "chute_obliquo": "Trava o joelho de quem quer andar para a frente.", "palmada": "De mão aberta, por fora da guarda.",
	"soco_curto": "Agarrado, com o braço que sobrou.", "chute_escora": "Segura no peito quem vem com pressa.", "chute_pontape": "Trava o quadril e mata a entrada."}

const BASICS := {"mf": "jab", "mt": "direto", "pf": "chute_frontal", "pt": "chute_baixo", "queda": "duas_pernas", "fin": "mata_leao"}

const LESSON_KO := ["Foi com isso que #opp te parou. Ninguém leva o mesmo golpe duas vezes, e agora ele é seu.", "Você caiu nesse aqui. Então vamos desmontar ele até você saber fazer melhor do que #opp.",
	"Dói ver de novo, eu sei. Mas quem entende o golpe que levou aprende a dar."]
const LESSON := ["#opp te acertou isso a luta inteira. Está na hora de saber fazer.", "Você passou a noite levando esse. Agora é a sua vez de usar.", "Vi a luta com #opp três vezes. Era sempre o mesmo golpe. Vamos roubar."]
const EMPTY := {
	"mf": ["Sua mão da frente só mede distância. Vamos fazer ela machucar.", "Com a mão da frente você pede licença. Quero que ela incomode."],
	"mt": ["Sua mão de trás ainda sai igual à de todo mundo. Esse golpe muda isso.", "Você tem força na mão de trás e nenhum jeito de entregar. Isso se resolve."],
	"pf": ["Ninguém espera nada da sua perna da frente. Por isso mesmo.", "A perna da frente está mais perto dele do que qualquer outra coisa sua. Usa."],
	"pt": ["Essa perna de trás tem força demais para só empurrar o chão.", "Sem chute de trás, todo mundo fica confortável na sua frente."],
	"queda": ["Você entra na queda torcendo para dar certo. Essa dá certo.", "Quem só luta em pé, luta com metade da jaula. Vamos levar alguém para o chão."],
	"fin": ["Você chega na posição e não sabe o que fazer com ela. Eu sei.", "Quando a luta for para o chão, quero que ele tenha medo também."]}
const AGAIN := ["No dia em que marcarem #tem, você vai precisar de outra saída desse lado.", "Todo mundo já tem vídeo de você soltando #tem. Vamos esconder mais uma carta aí.", "Só #tem não basta. Quem repete vira leitura fácil."]
const MATE := ["Vem cá depois do treino. Eu te passo do jeito que eu faço.", "É o que mais entra quando eu faço sparring. Te mostro onde está o segredo.", "Todo mundo me pergunta desse. Para você eu ensino.", "Me ajuda com a minha defesa de queda e eu te ensino esse."]
const VIDEO := ["#cam ganhou o cinturão assim. Sem ninguém para ensinar demora mais, mas o vídeo está aí.", "Para, volta, para de novo. #cam faz isso de um jeito que ninguém copiou ainda.", "Assisti #cam cem vezes. Olha o quadril antes do golpe."]
const WAIT := ["Ainda não. Primeiro afia #tem.", "Calma. Antes desse, quero ver #tem saindo de olho fechado.", "Esse vem depois. Afia #tem que eu te ensino."]
## O técnico avisa quando o golpe fica pronto longe da tela.
const READY := ["Chega de treinar #g devagar. Já sai sem você pensar. Pode levar para a luta.", "Hoje no treino você acertou #g três vezes seguidas, com o colega sabendo que vinha. Aprendeu.", "Pronto, #g já é arma sua. Agora é ter coragem de soltar valendo."]
const DONE_KO := ["Viu? Treinou, treinou, e foi #g que resolveu. Isso ninguém tira de você.", "#G. Do jeito que a gente fez mil vezes no treino. Arrepiei.", "Acabou a luta com #g. Amanhã todo mundo vai estar estudando isso."]


static func on(w: GameWorld, f: Fighter) -> bool:
	return w != null and w.role == "atleta" and f != null and w.is_user_fighter(f)


# --- O golpe ------------------------------------------------------------------------------------

static func is_strike(k: String) -> bool:
	return FightEngine.STRIKES.has(k)


static func is_takedown(k: String) -> bool:
	return (Styles.doc()["takedowns"] as Dictionary).has(k)


static func is_leg(k: String) -> bool:
	return k.begins_with("chute") or k.begins_with("joelhada")


static func exists(k: String) -> bool:
	return is_strike(k) or is_takedown(k) or (Styles.doc()["subs"] as Dictionary).has(k)


static func slot_of(k: String) -> String:
	if is_strike(k):
		return ("p" if is_leg(k) else "m") + ("f" if k in PadMoves.FRONT else "t")
	return "queda" if is_takedown(k) else "fin"


static func kind_of(k: String) -> String:
	if not is_strike(k):
		return slot_of(k)
	return "chute" if k.begins_with("chute") else ("joelho" if k.begins_with("joelhada") else ("cotovelo" if k.begins_with("cotovelada") else "mao"))


static func skill_of(k: String) -> String:
	if is_strike(k):
		return String((FightEngine.STRIKES[k] as Dictionary).skill)
	return "queda" if is_takedown(k) else "finalizacao"


## O nome do golpe, em português. Quem é canhoto tem a mão de trás do outro lado.
static func label(k: String, f: Fighter = null) -> String:
	if is_takedown(k):
		var raw: Variant = Styles.doc()["takedowns"][k]
		var t := String((raw as Dictionary).get("name", k) if raw is Dictionary else raw)
		return t.left(1).to_upper() + t.substr(1)
	if k == "gancho_tras":
		return "Cruzado de esquerda" if f != null and f.southpaw else "Cruzado de direita"
	return OwnStyle.strike_label(k)


## O mesmo nome no meio de uma frase.
static func name_in(k: String, f: Fighter = null) -> String:
	var t := I18n.t(label(k, f))
	return t.left(1).to_lower() + t.substr(1)


## De giro, de salto ou raro: só para quem já tem um golpe afiado daquele lado.
static func rare(k: String) -> bool:
	return k in FightEngine.SPINNING or k in SHOW


static func hard(k: String) -> float:
	if not is_strike(k):
		return float(HARD.get(k, 1.3))
	var s: Dictionary = FightEngine.STRIKES[k]
	return clampf(0.85 + maxf(0.0, 0.5 - float(s.acc)) * 1.8 + maxf(0.0, float(s.pow) - 0.8) * 0.5 + (0.5 if rare(k) else 0.0), 0.8, 2.6)


static func use(k: String) -> String:
	if USE.has(k):
		return String(USE[k])
	var s: Dictionary = FightEngine.STRIKES.get(k, {})
	var zone := String(s.get("zone", "head"))
	if k.ends_with("_recuo") or k.ends_with("_retorno") or k.ends_with("_encontro") or k.ends_with("_esquiva") or k.ends_with("_intercepta") or k.ends_with("_resposta") or k.ends_with("_desvio") or k.ends_with("_saida"):
		return "Faz quem vem para cima se arrepender."
	match kind_of(k):
		"chute":
			if zone == "legs":
				return "Chute por chute, ele para de andar."
			if zone == "head":
				return "Se a mão dele baixar, a luta acaba."
			return "Segura de longe quem quer encurtar." if k.begins_with("chute_frontal") or k.begins_with("chute_lateral") or k == "chute_chicote" else "Entra na costela e no braço que defende."
		"joelho":
			return "Amassa a coxa no clinch até a base ceder." if zone == "legs" else "Dobra quem abaixa a cabeça para entrar."
		"cotovelo":
			return "Abre o rosto. Um corte muda a luta."
	if zone == "body":
		return "Some com o fôlego dele e a guarda desce."
	if k.begins_with("jab"):
		return "Mede, incomoda e abre a porta para o resto."
	if k.begins_with("direto"):
		return "Entra reto no instante em que ele pisa na linha."
	if k.begins_with("overhand"):
		return "Passa por cima do jab e apaga."
	if k.begins_with("uppercut"):
		return "Levanta o queixo de quem se esconde atrás da guarda."
	return "Pega por fora, onde a guarda não chega."


## Aparelhos que ensinam este golpe, do melhor para o pior.
static func stations(k: String) -> Array:
	var t: Dictionary = WHERE[kind_of(k)]
	var out := t.keys().filter(func(id: String) -> bool: return float(t[id]) >= 0.5 and id != "sparring")
	out.sort_custom(func(a: String, b: String) -> bool: return float(t[a]) > float(t[b]))
	return out


## Onde se treina este golpe, em palavras: os aparelhos da academia ou a sessão do quadro da semana.
static func where(k: String) -> String:
	match kind_of(k):
		"queda":
			return I18n.t("Sessão de quedas, no quadro da semana")
		"fin":
			return I18n.t("Sessão de chão, no quadro da semana")
	return Pauta.list(stations(k).slice(0, 2).map(func(id: String) -> String: return I18n.t(String(Day.STATIONS[id].name))))


## Semanas que faltam para o golpe em treino, em palavras.
static func left_words(f: Fighter, now: Dictionary) -> String:
	var n := weeks_left(f, String(now.k), float(now.x), float(now.k2))
	return I18n.t("Mais %d semanas") % n if n > 1 else (I18n.t("Falta pouco") if float(now.x) >= 70.0 else I18n.t("Mais uma semana"))


static func fit(k: String, station: String) -> float:
	return float((WHERE[kind_of(k)] as Dictionary).get(station, 0.0))


## Como sai na luta jogada: [modificador, direção, botão] nos nomes de `strike_pad.gd`. Vazio para queda e finalização.
static func input_of(k: String, f: Fighter) -> Array:
	if not is_strike(k):
		return []
	var left := (k in PadMoves.FRONT) != f.southpaw
	return ["l1", "frente", ("sul" if left else "leste") if is_leg(k) else ("oeste" if left else "norte")]


## O gesto do treino (`walk_moves.STRIKES`) que mais parece com ele.
static func gym_move(k: String) -> String:
	if not is_strike(k):
		return ""
	var front := k in PadMoves.FRONT
	var zone := String((FightEngine.STRIKES[k] as Dictionary).zone)
	match kind_of(k):
		"cotovelo":
			return "cotovelo_frente" if front else "cotovelo"
		"joelho":
			return "joelho"
		"chute":
			if k.begins_with("chute_lateral") or k in ["chute_obliquo", "chute_escora"]:
				return "lateral"
			if k.begins_with("chute_frontal") or k in ["chute_pontape", "chute_joelho_falso"]:
				return "frontal_frente" if front else "frontal"
			if zone == "legs":
				return "baixo_frente" if front else "chute_baixo"
			if zone == "head":
				return "alto_frente" if front else "chute_alto"
			return "chute_frente" if front else "chute"
	if k.begins_with("jab"):
		return "jab_corpo" if zone == "body" else "jab"
	if k.begins_with("direto") or k == "superman":
		return "direto_corpo" if zone == "body" else "direto"
	if zone == "body":
		return "corpo" if front else "corpo_tras"
	if k.begins_with("uppercut") or k == "soco_bolo":
		return "upper_frente" if front else "upper"
	if k.begins_with("overhand") and not front:
		return "overhand"
	return "gancho" if front else "gancho_tras"


static func fem(k: String) -> bool:
	return label(k).get_slice(" ", 0) in SHE


static func word(x: float, k := "") -> String:
	var who := 2 if k != "" and fem(k) else 1
	for row: Array in STAGES:
		if x >= float(row[0]):
			return String(row[who])
	return String(STAGES.back()[who])


# --- O que é dele -------------------------------------------------------------------------------

static func state(w: GameWorld, f: Fighter) -> Dictionary:
	var s: Dictionary = w.athlete.get("arte", {})
	if s.is_empty():
		s = _first(w, f)
		w.athlete["arte"] = s
		sync(w, f)
	return s


## Ninguém começa do zero: o que ele já faz vira o arsenal, ainda sem fio para quem é novato.
static func _first(w: GameWorld, f: Fighter) -> Dictionary:
	var card := OwnStyle.card(f)
	var know := {}
	var own := {}
	var arms: Array = (card.armas as Array).duplicate()
	var house := Signature.ensure(f)
	if exists(house):
		arms.erase(house)
		arms.push_front(house)
	var td := _top(card.td)
	var sub := _top(card.subs)
	for k: String in arms + [td, sub]:
		if k == "" or know.has(k) or not exists(k):
			continue
		var skill := f.a(skill_of(k))
		var x := clampf((skill - 38.0) * 1.7, 4.0, 78.0) * (1.0 - 0.13 * mini(arms.find(k) if k in arms else 1, 4))
		if k == house:
			x = clampf((skill - 35.0) * 2.0, 12.0, MAX)
		know[k] = {"x": snappedf(x, 0.1), "w": -1}
		var at := slot_of(k)
		if not own.has(at):
			own[at] = k
	# O básico que qualquer treino ensina, para quem já tem um mínimo daquele lado. O resto é lugar vazio a preencher.
	for at: String in BASICS:
		var k := String(BASICS[at])
		var skill := f.a(skill_of(k))
		if not own.has(at) and skill >= 43.0:
			know[k] = {"x": snappedf(clampf((skill - 38.0) * 1.1, 4.0, 52.0), 0.1), "w": -1}
			own[at] = k
	return {"own": own, "know": know, "now": {}, "half": {}, "offer": {}, "lesson": {}, "seen": f.history.size(), "log": [], "deals": 0, "w0": w.week}


static func _top(table: Dictionary) -> String:
	var best := ""
	for k: String in table:
		if best == "" or float(table[k]) > float(table[best]):
			best = k
	return best


static func edge(w: GameWorld, f: Fighter, k: String) -> float:
	return float(((state(w, f).know as Dictionary).get(k, {}) as Dictionary).get("x", 0.0))


static func equipped(w: GameWorld, f: Fighter, slot: String) -> String:
	return String((state(w, f).own as Dictionary).get(slot, ""))


## Tudo o que ele sabe para este lugar, do mais afiado para o mais novo.
static func known(w: GameWorld, f: Fighter, slot: String) -> Array:
	var know: Dictionary = state(w, f).know
	var out := know.keys().filter(func(k: String) -> bool: return slot_of(k) == slot)
	out.sort_custom(func(a: String, b: String) -> bool: return float(know[a].x) > float(know[b].x))
	return out


static func equip(w: GameWorld, f: Fighter, k: String) -> void:
	var s := state(w, f)
	if not (s.know as Dictionary).has(k):
		return
	s.own[slot_of(k)] = k
	sync(w, f)


## Só o golpe no ponto vira o golpe da casa: é o nome que o narrador grita e o que os outros estudam.
static func can_sign(w: GameWorld, f: Fighter, k: String) -> bool:
	return edge(w, f, k) >= MAX and f.sig != k


static func sign_it(w: GameWorld, f: Fighter, k: String) -> void:
	if not can_sign(w, f, k):
		return
	f.sig = k
	_log(w, k, "casa")
	equip(w, f, k)


## Escreve no atleta o que vale na luta, sem tocar no resto do que a Oficina tiver mudado nele.
static func sync(w: GameWorld, f: Fighter) -> void:
	var s: Dictionary = w.athlete.arte
	var know: Dictionary = s.know
	var arms: Array = []
	for slot: String in LIMBS:
		var k := String((s.own as Dictionary).get(slot, ""))
		if k != "":
			arms.append(k)
	arms.sort_custom(func(a: String, b: String) -> bool:
		var va := float(know[a].x) + (1000.0 if a == f.sig else 0.0)
		var vb := float(know[b].x) + (1000.0 if b == f.sig else 0.0)
		return va > vb if va != vb else a < b)
	var d := StrikesDesign.of(f).duplicate(true)
	for i in StrikesDesign.ARMS:
		d["arma%d" % (i + 1)] = arms[i] if i < arms.size() else ""
	var was: Dictionary = s.get("put", {})
	for pair: Array in [["queda", "quedas"], ["fin", "subs"]]:
		var k := String((s.own as Dictionary).get(pair[0], ""))
		var list: Array = (d.get(pair[1], []) as Array).duplicate()
		list.erase(String(was.get(pair[0], "")))
		if k != "" and not k in list:
			list.append(k)
		d[pair[1]] = list
		was[pair[0]] = k
	s["put"] = was
	f.vida[StrikesDesign.KEY] = StrikesDesign.clean(d)
	# O fio de cada golpe vai com o atleta: o motor lê sem precisar conhecer a carreira.
	var keen := {}
	for slot: String in SLOTS:
		var k := String((s.own as Dictionary).get(slot, ""))
		if k != "" and float(know[k].x) > 0.0:
			keen[k] = snappedf(float(know[k].x) / MAX, 0.01)
	f.vida["fio"] = keen


static func _log(w: GameWorld, k: String, what: String, who := "") -> void:
	var log: Array = w.athlete.arte.log
	log.append({"w": w.week, "k": k, "e": what, "n": who})
	if log.size() > LOG:
		log.pop_front()


# --- Aprender -----------------------------------------------------------------------------------

## Quanto rende uma sessão dele neste golpe: a habilidade daquele lado e a dificuldade.
static func pace(f: Fighter, k: String) -> float:
	return clampf(0.75 + (f.a(skill_of(k)) - 45.0) / 60.0 + (f.a("qi") - 50.0) / 220.0, 0.6, 1.6) / hard(k)


static func _teacher_k(w: GameWorld, f: Fighter, from: String) -> float:
	var v: float = {"tecnico": 0.85 + Day.coach_quality(w) / 200.0, "derrota": 1.15, "colega": 1.0, "video": 0.6}.get(from, 1.0)
	# O primeiro golpe que se aprende de propósito vem rápido: o técnico está em cima.
	return v * (1.7 if int(state(w, f).get("got", 0)) == 0 else 1.0)


## Semanas que faltam, para quem treina duas vezes na semana com nota boa.
static func weeks_left(f: Fighter, k: String, x: float, k2: float) -> int:
	return maxi(1, ceili((MAX - x) / maxf(1.0, 2.0 * 15.0 * pace(f, k) * k2)))


static func studying(w: GameWorld, f: Fighter) -> Dictionary:
	return state(w, f).now


## Falta um golpe afiado do mesmo lado: o que destrava, ou "".
static func gate(w: GameWorld, f: Fighter, k: String) -> String:
	if not rare(k):
		return ""
	var best := ""
	for have: String in known(w, f, slot_of(k)):
		if edge(w, f, have) >= SHARP * 0.77:
			return ""
		if best == "":
			best = have
	return best if best != "" else "-"


static func offers(w: GameWorld, f: Fighter) -> Array:
	var s := state(w, f)
	var o: Dictionary = s.offer
	if o.is_empty() or w.week - int(o.w) >= FRESH or (o.rows as Array).is_empty():
		s["deals"] = int(s.deals) + 1
		o = {"w": w.week, "rows": _deal(w, f)}
		s["offer"] = o
	return o.rows


static func take(w: GameWorld, f: Fighter, row: Dictionary) -> void:
	var s := state(w, f)
	drop(w, f)
	var k := String(row.k)
	s["now"] = {"k": k, "x": float((s.half as Dictionary).get(k, 0.0)), "r": row.r, "n": row.n, "k2": _teacher_k(w, f, String(row.r)), "w": w.week, "id": int(row.get("id", -1))}
	(s.half as Dictionary).erase(k)
	(s.offer.rows as Array).erase(row)
	if String(row.r) == "derrota":
		s["lesson"] = {}


## Troca o que estava treinando: o que já aprendeu fica guardado para quando voltar.
static func drop(w: GameWorld, f: Fighter) -> void:
	var s := state(w, f)
	var now: Dictionary = s.now
	if now.is_empty():
		return
	s.half[String(now.k)] = float(now.x)
	s["now"] = {}


static func _learn(w: GameWorld, f: Fighter) -> String:
	var s := state(w, f)
	var now: Dictionary = s.now
	var k := String(now.k)
	s.know[k] = {"x": 14.0, "w": w.week, "r": now.r, "n": now.n}
	s["now"] = {}
	s["offer"] = {}
	s["got"] = int(s.get("got", 0)) + 1
	s["fresh"] = k
	_log(w, k, "aprendeu", String(now.n))
	Day.teach(w, f, skill_of(k), 0.4)
	if equipped(w, f, slot_of(k)) == "":
		s.own[slot_of(k)] = k
	sync(w, f)
	return k


## Golpe recém-aprendido que ele ainda não viu pronto ("" quando não há). Ler tira o aviso.
static func fresh(w: GameWorld, f: Fighter, take_it := false) -> String:
	var s := state(w, f)
	var k := String(s.get("fresh", ""))
	if take_it:
		s.erase("fresh")
	return k


static func _add(w: GameWorld, f: Fighter, plus: float) -> bool:
	var now: Dictionary = state(w, f).now
	now["x"] = minf(MAX, float(now.x) + plus)
	return float(now.x) >= MAX


static func _grow(w: GameWorld, f: Fighter, k: String, plus: float) -> void:
	var row: Dictionary = (state(w, f).know as Dictionary).get(k, {})
	if not row.is_empty():
		row["x"] = snappedf(minf(MAX, float(row.x) + plus), 0.01)


## Uma sessão feita com as próprias mãos. `hits`: quantas vezes o golpe em treino entrou limpo nela.
## Devolve {"k", "was", "now", "done", "grown": [[golpe, antes, depois], ...]}.
static func drill(w: GameWorld, f: Fighter, station: String, score: float, hits := 0) -> Dictionary:
	var out := {"k": "", "was": 0.0, "now": 0.0, "done": false, "grown": []}
	if not on(w, f):
		return out
	var s := state(w, f)
	for slot: String in SLOTS:
		var k := equipped(w, f, slot)
		if k == "" or fit(k, station) < 0.5:
			continue
		var was := edge(w, f, k)
		_grow(w, f, k, lerpf(0.5, 2.0, clampf(score, 0.0, 1.0)) * fit(k, station) * clampf(pace(f, k), 0.5, 1.3))
		if word(was) != word(edge(w, f, k)):
			out.grown.append([k, was, edge(w, f, k)])
	var now: Dictionary = s.now
	if not now.is_empty() and fit(String(now.k), station) > 0.0:
		out.k = String(now.k)
		out.was = float(now.x)
		var plus := (lerpf(4.0, 12.0, clampf(score, 0.0, 1.0)) + minf(8.0, hits * 0.6)) * fit(out.k, station) * pace(f, out.k) * float(now.k2)
		out.done = _add(w, f, plus)
		out.now = float(now.x)
		now["hand"] = w.week
		if out.done:
			_learn(w, f)
	if not (out.grown as Array).is_empty():
		sync(w, f)
	return out


## O treino comum da semana também ensina, mais devagar. `rows` é o quadro do camp; o que ele já fez com as mãos não conta
## de novo. Devolve o golpe que ficou pronto, ou "".
static func week(w: GameWorld, f: Fighter, rows: Array, played: Dictionary) -> String:
	if not on(w, f):
		return ""
	var s := state(w, f)
	_fights(w, f)
	var ready := ""
	var now: Dictionary = s.now
	if not now.is_empty():
		var count: Dictionary = PLAN[kind_of(String(now.k))]
		var gain := 0.0
		for d: Array in rows:
			for id: String in d:
				gain += 2.8 * float(count.get(id, 0.0))
		for id: String in played:
			gain -= 2.8 * float(count.get(id, 0.0))
		if _add(w, f, clampf(gain, 0.0, 10.0) * pace(f, String(now.k)) * float(now.k2)):
			ready = _learn(w, f)
	for slot: String in SLOTS:
		if equipped(w, f, slot) != "":
			_grow(w, f, equipped(w, f, slot), 0.25)
	sync(w, f)
	return ready


static func _root(k: String) -> String:
	return String(FightEngine.SCHOOL_MOVE.get(k, k))


## As lutas que ele fez desde a última conta.
static func _fights(w: GameWorld, f: Fighter) -> void:
	var s := state(w, f)
	for i in range(clampi(int(s.seen), 0, f.history.size()), f.history.size()):
		var h: Dictionary = f.history[i]
		fight(w, f, String(h.get("res", "")) == "V", String(h.get("method", "")), String(h.get("detail", "")), w.fighter(int(h.get("opp", -1))), String(h.get("opp_name", "")))
	s["seen"] = f.history.size()


## Luta de verdade afia como nada: o arsenal inteiro cresce, o golpe que acabou a luta cresce muito. Devolve ele ("" quando
## não foi um dos dele).
static func fight(w: GameWorld, f: Fighter, won: bool, method: String, detail: String, foe: Fighter, foe_name := "") -> String:
	if not on(w, f):
		return ""
	var s := state(w, f)
	for slot: String in SLOTS:
		if equipped(w, f, slot) != "":
			_grow(w, f, equipped(w, f, slot), 5.0 if won else 3.0)
	var key := _finish_key(method, detail)
	var hit := ""
	if won and key != "":
		for k: String in (s.know as Dictionary).keys():
			if k == key or is_strike(k) and is_strike(key) and _root(k) == _root(key):
				if hit == "" or k == key or String((s.own as Dictionary).get(slot_of(k), "")) == k and hit != key:
					hit = k
		if hit != "":
			_grow(w, f, hit, 30.0)
			s.know[hit]["ko"] = int((s.know[hit] as Dictionary).get("ko", 0)) + 1
			_log(w, hit, "fim", foe_name)
			if int(s.know[hit].ko) == 1:
				s["proud"] = hit
	elif not won and foe != null:
		var k := key if method in ["KO", "TKO", "FIN"] else ""
		if k == "":
			k = _main_of(foe)
		if k != "" and not (s.know as Dictionary).has(k):
			s["lesson"] = {"k": k, "opp": foe.short_name(), "w": w.week, "ko": method in ["KO", "TKO", "FIN"]}
			s["offer"] = {}
	sync(w, f)
	return hit


static func _finish_key(method: String, detail: String) -> String:
	var t := detail.to_lower()
	if t == "":
		return ""
	if method == "FIN":
		var names: Dictionary = Styles.doc()["subs"]
		for k: String in names:
			var raw: Variant = names[k]
			if t.contains(String((raw as Dictionary).get("name", k) if raw is Dictionary else raw).to_lower()):
				return k
		return ""
	if method in ["KO", "TKO"]:
		for rule: Array in OwnStyle.FINISH:
			if t.contains(String(rule[0])):
				return String(rule[1])
	return ""


static func _main_of(f: Fighter) -> String:
	for k: String in (OwnStyle.card(f).armas as Array):
		return k
	return ""


# --- Quem ensina --------------------------------------------------------------------------------

static func _banned(w: GameWorld, k: String) -> bool:
	return Am.on(w) and (k.begins_with("cotovelada") or k in BARRED)


## Até três golpes para escolher, de lugares e de gente diferentes, e às vezes um quarto que ainda está fechado.
static func _deal(w: GameWorld, f: Fighter) -> Array:
	var s := state(w, f)
	var r := RandomNumberGenerator.new()
	r.seed = hash([w.seed, f.id, "arte", int(s.deals)])
	var gone: Dictionary = (s.know as Dictionary).duplicate()
	if not (s.now as Dictionary).is_empty():
		gone[String(s.now.k)] = true
	var out: Array = []
	var lesson: Dictionary = s.lesson
	if not lesson.is_empty() and w.week - int(lesson.w) < 45 and not gone.has(String(lesson.k)) and not _banned(w, String(lesson.k)) and gate(w, f, String(lesson.k)) == "":
		out.append(_row(w, f, r, String(lesson.k), "derrota", Day.coach(w), {"opp": String(lesson.opp), "ko": bool(lesson.ko)}))
	var pool := _coach_pool(w, f, r, gone)
	var used := out.map(func(o: Dictionary) -> String: return slot_of(String(o.k)))
	for k: String in pool:
		if not slot_of(k) in used:
			out.append(_row(w, f, r, k, "tecnico", Day.coach(w)))
			used.append(slot_of(k))
			break
	var mates: Array = []
	for m: Fighter in Day.mates(w, f, 10):
		for k: String in (OwnStyle.card(m).armas as Array).slice(0, 2) + [_top(OwnStyle.card(m).td), _top(OwnStyle.card(m).subs)]:
			if k != "" and exists(k) and not gone.has(k) and not _banned(w, k) and hard(k) <= _reach(f, k) and gate(w, f, k) == "" and not slot_of(k) in used:
				mates.append([m, k])
	if not mates.is_empty():
		var pick: Array = mates[r.randi() % mates.size()]
		var m: Fighter = pick[0]
		out.append(_row(w, f, r, String(pick[1]), "colega", {"name": m.short_name(), "id": m.id}))
		used.append(slot_of(String(pick[1])))
	for k: String in pool:
		if out.size() >= 3:
			break
		if not slot_of(k) in used:
			out.append(_row(w, f, r, k, "tecnico", Day.coach(w)))
			used.append(slot_of(k))
	# O campeão da categoria no vídeo: golpe difícil, aprendido sem ninguém ao lado.
	var champ := w.fighter(int(w.champions.get(f.division, -1)))
	if champ != null and champ.id != f.id:
		var far := ([champ.sig] + (OwnStyle.card(champ).armas as Array)).filter(func(k: String) -> bool: return exists(k) and not gone.has(k) and not _banned(w, k) and not out.any(func(o: Dictionary) -> bool: return String(o.k) == k))
		if not far.is_empty():
			var k: String = far[r.randi() % mini(2, far.size())]
			var shut := gate(w, f, k)
			if shut == "" and out.size() < 3 or shut != "" and shut != "-":
				out.append(_row(w, f, r, k, "video", {"name": champ.short_name(), "id": champ.id}, {"shut": shut}))
	if out.size() < 4 and not out.any(func(o: Dictionary) -> bool: return String(o.get("shut", "")) != ""):
		for k: String in _shuffled(SHOW + FightEngine.SPINNING, r):
			var shut := gate(w, f, k)
			if shut != "" and shut != "-" and not gone.has(k) and not _banned(w, k):
				out.append(_row(w, f, r, k, "tecnico", Day.coach(w), {"shut": shut}))
				break
	return out


static func _shuffled(list: Array, r: RandomNumberGenerator) -> Array:
	var out := list.duplicate()
	for i in range(out.size() - 1, 0, -1):
		var j := r.randi_range(0, i)
		var t: Variant = out[i]
		out[i] = out[j]
		out[j] = t
	return out


## Até onde a habilidade dele alcança.
static func _reach(f: Fighter, k: String) -> float:
	return lerpf(1.2, 2.6, clampf((f.a(skill_of(k)) - 36.0) / 42.0, 0.0, 1.0))


## O que o técnico tem para ensinar: primeiro o do jeito de lutar dele e o lado que está vazio.
static func _coach_pool(w: GameWorld, f: Fighter, r: RandomNumberGenerator, gone: Dictionary) -> Array:
	var card := OwnStyle.card(f)
	var school := OwnStyle._school_stand(f.base)
	var score := {}
	for id: String in OwnStyle.STAND:
		var much := 3.0 if id == String(card.pe) else float(school.get(id, 0.35))
		var arms: Array = OwnStyle.STAND[id].arms
		for i in arms.size():
			score[arms[i]] = maxf(float(score.get(arms[i], 0.0)), much / (1.0 + 0.18 * i))
	var td_w: Dictionary = Styles.profile(f)["td"]
	var sub_w: Dictionary = Styles.profile(f)["subs"]
	for k: String in td_w:
		score[k] = 0.5 + minf(1.6, 0.5 * float(td_w[k]))
	for k: String in sub_w:
		score[k] = 0.5 + minf(1.6, 0.5 * float(sub_w[k]))
	var out: Array = []
	for k: String in score:
		if gone.has(k) or not exists(k) or _banned(w, k) or hard(k) > _reach(f, k) or gate(w, f, k) != "":
			continue
		var have := equipped(w, f, slot_of(k))
		var need := 2.4 if have == "" else 1.3 - edge(w, f, have) / 140.0
		out.append([k, float(score[k]) * need * r.randf_range(0.55, 1.45)])
	out.sort_custom(func(a: Array, b: Array) -> bool: return float(a[1]) > float(b[1]))
	return out.map(func(p: Array) -> String: return p[0])


static func _row(w: GameWorld, f: Fighter, r: RandomNumberGenerator, k: String, from: String, who: Dictionary, more := {}) -> Dictionary:
	var at := slot_of(k)
	var have := equipped(w, f, at)
	var shut := String(more.get("shut", ""))
	var list: Array = EMPTY[at] if have == "" else AGAIN
	if shut != "":
		list = WAIT
	elif from == "derrota":
		list = LESSON_KO if bool(more.ko) else LESSON
	elif from == "colega":
		list = MATE
	elif from == "video":
		list = VIDEO
	var out := {"k": k, "r": from, "n": String(who.name), "id": int(who.get("id", -1)), "say": String(list[r.randi() % list.size()])}
	if shut != "":
		out["shut"] = shut
		out["tem"] = shut
	elif have != "":
		out["tem"] = have
	if more.has("opp"):
		out["opp"] = String(more.opp)
	return out


## A fala da oferta, pronta para a tela.
static func pitch(f: Fighter, row: Dictionary) -> String:
	var t := Pedidos.gender(f, I18n.t(String(row.say)))
	t = t.replace("#opp", String(row.get("opp", ""))).replace("#cam", String(row.n))
	if t.contains("#tem"):
		var tem := name_in(String(row.get("tem", row.k)), f)
		if t.begins_with("#tem"):
			tem = tem.left(1).to_upper() + tem.substr(1)
		t = t.replace("#tem", tem)
	return t


## Põe o nome do golpe numa fala: #g no meio, #G no começo da frase.
static func put_name(t: String, k: String, f: Fighter) -> String:
	var n := name_in(k, f)
	return t.replace("#G", n.left(1).to_upper() + n.substr(1)).replace("#g", n)


## "O técnico", "Vídeo", ou o nome de quem ensina.
static func teacher(row: Dictionary) -> String:
	return I18n.t("Vídeo de %s") % String(row.n) if String(row.r) == "video" else String(row.n)


## Recados que o técnico manda sozinho: golpe pronto sem ele ver e luta que acabou com um dos dele. [texto cru, golpe] ou [].
static func news(w: GameWorld, f: Fighter, ready: String) -> Array:
	var s := state(w, f)
	var proud := String(s.get("proud", ""))
	s.erase("proud")
	var r := absi(hash([w.seed, w.week, "recado do golpe"]))
	if ready != "":
		return [READY[r % READY.size()], ready]
	if proud != "":
		return [DONE_KO[r % DONE_KO.size()], proud]
	return []
