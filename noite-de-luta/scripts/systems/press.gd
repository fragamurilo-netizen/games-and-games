class_name Press
extends RefCounted
## A semana da luta do empresário: a coletiva antes da noite e a entrevista no octógono depois.
##
## Coletiva (`presser_*`): o adversário fala primeiro, pelo jeito dele e pela história dos dois
## (rival, revanche, cinturão), e o lutador do jogador responde de um de três jeitos:
## - respeitar: moral e cabeça fria na luta;
## - provocar: hype da luta, rivalidade e fama, mas o adversário vem mais motivado. Esquentado
##   pode partir para cima (confusão, mais hype, multa da comissão); humilde não gosta de provocar;
## - prometer nocaute (ou finalização, para quem é do chão): fama agora e mais pressão na luta, com
##   menos fôlego. Depois da luta a promessa é cobrada (`after_fight`).
## A resposta fica guardada na luta (`Bout.press`), pesa na noite (`fight_mods`, somado à pesagem
## em Career.engine_for) e no hype da luta (`hype_reasons`, em Hype.bout).
##
## Entrevista no octógono (`talk_*`): logo depois do resultado, uma fala: pedir o cinturão, chamar
## alguém do ranking, agradecer a equipe, pedir revanche, reconhecer a derrota ou reclamar dos
## juízes. Chamar alguém esquenta a rivalidade, e rival aparece mais nas propostas (Matchmaker).

const OPP_HOT := [
	"%s nunca enfrentou ninguém como eu. Sábado acaba a brincadeira.",
	"Vou mandar %s de volta para as preliminares.",
	"Pode avisar a família de %s: não passa do segundo round.",
	"Olha a cara de %s. Já está com medo.",
	"Sábado eu tiro esse sorriso da cara de %s.",
]
const OPP_HUMBLE := [
	"Respeito muito %s. Treinei duro e que vença o melhor.",
	"É uma honra dividir o octógono com %s.",
	"%s é duro. Vai ser uma guerra bonita.",
]
const OPP_COLD := [
	"Não tenho nada a dizer. Sábado eu falo lá dentro.",
	"Palavra não ganha luta.",
	"Treinei. Agora é lutar.",
]
const OPP_PLAIN := [
	"Chegou a hora. Sábado vocês vão ver a minha melhor versão.",
	"Fiz o melhor camp da minha vida.",
	"Vim para vencer, o resto é conversa.",
	"Não importa quem está do outro lado. Eu estou pronto.",
	"Sábado é dia de trabalho. Vou bater o ponto e ir para casa com a vitória.",
]

## As respostas da coletiva, por postura e por contexto (quem é o adversário, onde é a luta). Cada
## luta sorteia uma frase fixa (hash da luta), preferindo a que cabe no contexto.
const RESPECT := [
	"Respeito todo adversário. Sábado vence quem treinou mais.",
	"%s merece estar aqui. Eu também. Sábado a gente resolve com respeito.",
	"Não tenho nada contra %s. É trabalho, e eu levo o meu trabalho a sério.",
	"Fiz a minha parte no camp. Agora é entrar, lutar e apertar a mão depois.",
	"Grande atleta. Por isso mesmo eu treinei como nunca.",
]
const RESPECT_HOT := [
	"Fala o que quiser. Eu vim para lutar.",
	"Grito não ganha round. Sábado a conversa é outra.",
	"Deixa %s falar. Quem fala muito costuma cansar antes.",
]
const RESPECT_VET := ["Cresci vendo %s lutar. Vai ser uma honra, mas eu vim para vencer."]
const RESPECT_CHAMP := ["O cinturão está em boas mãos. Sábado ele muda de dono."]
const RESPECT_HOME := ["Lutar em casa é outra coisa. Vou dar orgulho para essa gente."]
const TAUNT := [
	"Pode treinar o quanto quiser. Sábado não vai adiantar.",
	"%s é bom de entrevista. Pena que a luta não é no microfone.",
	"Assisti às lutas de %s. Dormi no segundo round.",
	"Sábado eu mostro para %s por que ninguém quis essa luta comigo.",
]
const TAUNT_VS_GRAPPLER := [
	"Quero ver %s me derrubar. Vai ter que me carregar no colo.",
	"Se %s quiser abraço, que procure a família. Comigo é trocação.",
]
const TAUNT_VS_STRIKER := [
	"%s só sabe lutar em pé. No chão eu mostro o resto do esporte.",
	"Mão pesada não serve de nada de costas para a lona.",
]
const TAUNT_AFTER_LOSS := ["%s ainda não se recuperou da última. Sábado vai lembrar dela."]
const TAUNT_VET := ["Respeito a carreira de %s. Sábado eu aposento."]
const TAUNT_HOT := ["Fala bastante. Sábado quem fala sou eu."]
const TAUNT_ME_HOT := [
	"Pode ir se despedindo do ranking, %s.",
	"Olha bem para mim, %s. É a última coisa que você vai ver de pé.",
]
const PROMISE_KO := [
	"Não passa do segundo round. Pode escrever.",
	"Primeiro round. Uma mão certa e acabou.",
	"Avisa o árbitro para ficar perto. Vai acabar cedo.",
	"Os juízes podem tirar folga sábado.",
]
const PROMISE_SUB := [
	"Vai bater antes do terceiro round. Pode escrever.",
	"Quando a luta for para o chão, %s vai bater. É só questão de tempo.",
	"Já escolhi o braço. Só falta %s descobrir qual.",
	"Os juízes podem tirar folga sábado.",
]
const OPP_RIVAL := ["Dessa vez não tem desculpa, %s.", "Eu não esqueci. Sábado a conta chega."]
const OPP_REMATCH_LOST := "Da última vez foi detalhe. Agora é diferente."
const OPP_REMATCH_WON := "Já ganhei uma vez. Vou ganhar de novo."
const OPP_CHAMP := "O cinturão é meu e vai continuar comigo."
const OPP_CHALLENGER := "%s só está guardando o cinturão para mim."

## Rivalidade que a provocação acende (com confusão, mais).
const TAUNT_HEAT := 16.0
const BRAWL_HEAT := 28.0
## Multa da comissão na confusão (parte da bolsa de entrada de quem partiu para cima).
const BRAWL_FINE := 0.1
## Entrevista: o calor que cada chamada acende.
const CALL_HEAT := 20.0
const REMATCH_CALL_HEAT := 22.0
const JUDGES_HEAT := 12.0


# --- Coletiva ------------------------------------------------------------------------------

## O lutador do jogador nesta luta (ou null). Presidente não dá coletiva de lutador.
static func mine(w: GameWorld, b: Bout) -> Fighter:
	if w == null or b == null or w.is_president():
		return null
	var fa := w.fighter(b.a)
	if w.is_user_fighter(fa):
		return fa
	var fb := w.fighter(b.b)
	return fb if w.is_user_fighter(fb) else null


## A coletiva espera resposta: semana da luta, luta marcada, ninguém falou ainda.
static func presser_open(w: GameWorld, b: Bout) -> bool:
	return b != null and b.status == "marcada" and b.week == w.week and not b.press.has("k") and mine(w, b) != null


static func done(b: Bout) -> bool:
	return b != null and b.press.has("k")


static func _rng(w: GameWorld, b: Bout, tag: String) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = hash([w.seed, b.id, tag])
	return r


static func _pick(lst: Array, seed_v: int) -> String:
	return String(lst[absi(seed_v) % lst.size()])


## O que o adversário diz primeiro (pelo jeito dele e pela história dos dois).
static func opp_line(w: GameWorld, b: Bout) -> String:
	if b.press.has("ol"):
		return String(b.press["ol"])
	var me := mine(w, b)
	if me == null:
		return ""
	var opp := w.fighter(b.other(me.id))
	var s := hash([b.id, "fala"])
	if Rivalry.heat(w, me, opp) >= Rivalry.NAMED:
		var l := _pick(OPP_RIVAL, s)
		return l % me.short_name() if l.contains("%s") else l
	if b.title and w.rank_of(opp) == 0:
		return OPP_CHAMP
	if b.title and w.rank_of(me) == 0:
		return OPP_CHALLENGER % me.short_name()
	if Rivalry.meetings(opp, me.id) > 0:
		var won_last := false
		for h: Dictionary in opp.history:
			if int(h.get("opp", -1)) == me.id:
				won_last = String(h.get("res", "")) == "V"
		return OPP_REMATCH_WON if won_last else OPP_REMATCH_LOST
	var lst: Array = OPP_PLAIN
	if Persona.hothead(opp):
		lst = OPP_HOT
	elif Persona.has(opp, "humilde"):
		lst = OPP_HUMBLE
	elif Persona.has(opp, "frio"):
		lst = OPP_COLD
	var l2 := _pick(lst, s)
	return l2 % me.short_name() if l2.contains("%s") else l2


## Nocaute ou finalização: o que ele promete é o que ele sabe fazer.
static func promise_kind(f: Fighter) -> String:
	if Styles.family(f.base) == "agarrada" and f.a("finalizacao") >= f.a("potencia") - 4.0:
		return "fin"
	return "ko"


## As três respostas: [{key, title, quote, tag, icon, fx}]. `fx` mostra antes da escolha o que ela
## mexe ([[texto, bom?], ...]), no mesmo formato do resultado.
static func presser_options(w: GameWorld, b: Bout) -> Array:
	var me := mine(w, b)
	if me == null:
		return []
	var opp := w.fighter(b.other(me.id))
	var ko := promise_kind(me) == "ko"
	var ev := w.event(b.event_id)
	var s := hash([b.id, "resposta"])
	var opp_age := w.age_of(opp)
	var opp_fam := Styles.family(opp.base)
	var my_fam := Styles.family(me.base)
	var lost_last := not opp.history.is_empty() and String((opp.history[opp.history.size() - 1] as Dictionary).get("res", "")) == "D"
	# Respeitar
	var resp_ctx: Array = []
	if Persona.hothead(opp):
		resp_ctx = RESPECT_HOT
	elif b.title and w.rank_of(opp) == 0:
		resp_ctx = RESPECT_CHAMP
	elif ev != null and ev.nation == me.nation:
		resp_ctx = RESPECT_HOME
	elif opp_age >= 34:
		resp_ctx = RESPECT_VET
	# Provocar
	var taunt_ctx: Array = []
	if Persona.hothead(me):
		taunt_ctx = TAUNT_ME_HOT
	elif Persona.hothead(opp):
		taunt_ctx = TAUNT_HOT
	elif lost_last:
		taunt_ctx = TAUNT_AFTER_LOSS
	elif opp_fam == "agarrada" and my_fam != "agarrada":
		taunt_ctx = TAUNT_VS_GRAPPLER
	elif opp_fam == "trocacao" and my_fam == "agarrada":
		taunt_ctx = TAUNT_VS_STRIKER
	elif opp_age >= 35:
		taunt_ctx = TAUNT_VET
	var taunt_fx: Array = [["Hype", true], ["Rivalidade", true], ["Fama", true], ["Adversário mais motivado", false]]
	if Persona.has(me, "humilde"):
		taunt_fx.append(["Moral", false])
	return [
		{"key": "respeito", "title": "Respeitar", "tag": "Cabeça fria", "icon": "shield",
			"quote": _line(RESPECT, resp_ctx, s, opp), "fx": [["Moral", true], ["Cabeça fria na luta", true]]},
		{"key": "provocar", "title": "Provocar", "tag": "Vende a luta e esquenta a rivalidade", "icon": "bolt",
			"quote": _line(TAUNT, taunt_ctx, s + 1, opp), "fx": taunt_fx},
		{"key": "prometer", "title": "Prometer nocaute" if ko else "Prometer finalização", "tag": "Fama agora, cobrança depois", "icon": "glove",
			"quote": _line(PROMISE_KO if ko else PROMISE_SUB, [], s + 2, opp), "fx": [["Fama", true], ["Mais pressão na luta", true], ["Menos fôlego", false], ["Cobrança depois", false]]},
	]


## Uma frase do contexto (7 em 10 vezes, quando há) ou da lista geral, com o nome de quem leva.
static func _line(base: Array, ctx: Array, seed_v: int, opp: Fighter) -> String:
	var lst := ctx if not ctx.is_empty() and absi(seed_v) % 10 < 7 else base
	var l := _pick(lst, seed_v / 10)
	return l % opp.short_name() if l.contains("%s") else l


## A resposta escolhida: aplica o efeito, guarda na luta e devolve {text, fx: [[texto, bom?], ...]}.
static func presser_pick(w: GameWorld, b: Bout, key: String) -> Dictionary:
	var me := mine(w, b)
	if me == null or done(b):
		return {"text": "", "fx": []}
	var opp := w.fighter(b.other(me.id))
	var ev := w.event(b.event_id)
	var evn := ev.name if ev != null else ""
	var quote := ""
	for o: Dictionary in presser_options(w, b):
		if String(o["key"]) == key:
			quote = String(o["quote"])
	var p := {"k": key, "fid": me.id, "ol": opp_line(w, b), "q": quote}
	var fx: Array = []
	var text := ""
	match key:
		"respeito":
			Morale.bump(w, me, 3.0, "Coletiva tranquila")
			text = "%s não entra no jogo e sai da coletiva com a cabeça no lugar." % me.short_name()
			fx = [["Moral", true], ["Cabeça fria na luta", true]]
		"provocar":
			var r := _rng(w, b, "coletiva")
			var brawl_p := 0.0
			if Persona.has(me, "encrenqueiro"):
				brawl_p += 0.5
			elif Persona.has(me, "falastrao"):
				brawl_p += 0.15
			if Persona.hothead(opp):
				brawl_p += 0.25
			var brawl := r.randf() < brawl_p
			p["brawl"] = brawl
			var why := "briga na coletiva" if brawl else "provocação na coletiva"
			if Rivalry.add(w, me, opp, BRAWL_HEAT if brawl else TAUNT_HEAT, why):
				Rivalry._announce(w, me, opp, why)
			Fame.add(w, me, (4.0 if brawl else 2.5) * Persona.fame_k(me, false))
			Fame.add(w, opp, 1.0)
			fx = [["Hype", true], ["Rivalidade", true], ["Fama", true], ["Adversário mais motivado", false]]
			if Persona.has(me, "humilde"):
				Morale.bump(w, me, -3.0, "Provocar não é o seu jeito")
				fx.append(["Moral", false])
			if brawl:
				var purse := b.purse_of(me.id)
				var fine := snappedf(float(purse["show"]) * BRAWL_FINE, 100.0)
				if fine > 0.0:
					purse["show"] = float(purse["show"]) - fine
					p["fine"] = fine
					fx.append(["Multa de %s" % Fmt.money(fine), false])
				text = "Confusão na coletiva! %s parte para cima de %s e os seguranças separam." % [me.short_name(), opp.short_name()]
				w.add_news("rivalidade", "Confusão na coletiva da %s: %s parte para cima de %s e os seguranças separam. A luta vira assunto e os ingressos voam." % [evn, me.display_name(), opp.display_name()], [me.id, opp.id], true)
			else:
				text = "A provocação vira manchete e a luta contra %s ganha interesse." % opp.short_name()
				w.add_news("rivalidade", "%s provoca %s na coletiva da %s." % [me.display_name(), opp.display_name(), evn], [me.id, opp.id], true)
		"prometer":
			var kind := promise_kind(me)
			p["kind"] = kind
			Fame.add(w, me, 2.0 * Persona.fame_k(me, false))
			text = ("%s promete nocaute e a imprensa compra a promessa." if kind == "ko" else "%s promete finalização e a imprensa compra a promessa.") % me.short_name()
			fx = [["Fama", true], ["Mais pressão na luta", true], ["Menos fôlego", false], ["Cobrança depois", false]]
	p["r"] = text
	b.press = p
	return {"text": text, "fx": fx}


## Ajustes de atributo na noite: [{...lado a}, {...lado b}].
static func fight_mods(w: GameWorld, b: Bout) -> Array:
	var out: Array = [{}, {}]
	if not done(b):
		return out
	var fid := int(b.press.get("fid", -1))
	var i := 0 if fid == b.a else (1 if fid == b.b else -1)
	if i < 0:
		return out
	var me := w.fighter(fid)
	var opp := w.fighter(b.other(fid))
	var m: Dictionary = out[i]
	var o: Dictionary = out[1 - i]
	match String(b.press["k"]):
		"respeito":
			m["qi"] = 4.0
			m["defesa"] = 1.5
		"provocar":
			m["coracao"] = 3.0
			m["qi"] = -3.0
			if not Persona.has(opp, "frio"):
				o["coracao"] = 3.0
				o["potencia"] = 1.5
		"prometer":
			if String(b.press.get("kind", "ko")) == "ko":
				m["potencia"] = 4.0
			else:
				m["finalizacao"] = 4.0
			m["cardio"] = -4.0
			if Persona.has(me, "nervoso"):
				m["qi"] = -3.0
	return out


## O que a coletiva pôs no hype da luta: [[texto, pontos], ...].
static func hype_reasons(b: Bout) -> Array:
	if not done(b):
		return []
	match String(b.press["k"]):
		"provocar":
			return [["Confusão na coletiva", 9.0]] if bool(b.press.get("brawl", false)) else [["Provocação na coletiva", 5.0]]
		"prometer":
			return [["Promessa de nocaute na coletiva" if String(b.press.get("kind", "ko")) == "ko" else "Promessa de finalização na coletiva", 3.0]]
	return []


## Depois da luta (Career.resolve): a promessa e a provocação são cobradas.
static func after_fight(w: GameWorld, b: Bout, winner_id: int, method: String) -> void:
	if not done(b) or b.press.has("paid"):
		return
	b.press["paid"] = true
	var me := w.fighter(int(b.press.get("fid", -1)))
	if me == null:
		return
	var opp := w.fighter(b.other(me.id))
	var won := winner_id == me.id
	var lost := winner_id >= 0 and not won
	match String(b.press["k"]):
		"prometer":
			var ko := String(b.press.get("kind", "ko")) == "ko"
			var kept := won and (method in ["KO", "TKO"] if ko else method == "FIN")
			if kept:
				Fame.add(w, me, 5.0 * Persona.fame_k(me, true))
				Morale.bump(w, me, 3.0, "Cumpriu a promessa")
				w.add_news("equipe", "%s cumpre o que prometeu na coletiva e vence %s." % [me.display_name(), opp.display_name()], [me.id, opp.id], true)
			elif lost:
				Fame.add(w, me, -4.0)
				Morale.bump(w, me, -3.0, "Prometeu e perdeu")
				w.add_news("equipe", "%s prometeu na coletiva e perdeu. A imprensa não perdoa." % me.display_name(), [me.id], true)
			elif won:
				Fame.add(w, me, -1.5)
		"provocar":
			if won:
				Fame.add(w, me, 2.0 * Persona.fame_k(me, false))
				Morale.bump(w, me, 2.0, "Calou o adversário")
			elif lost:
				Fame.add(w, me, -2.0)
				Morale.bump(w, me, -2.0, "Falou e perdeu")


# --- Entrevista no octógono ----------------------------------------------------------------

static func talk_done(b: Bout) -> bool:
	return b != null and b.press.has("t")


## O alvo de uma chamada: quem está logo acima no ranking (fora da equipe do jogador).
static func _callout_target(w: GameWorld, me: Fighter) -> Fighter:
	var lst: Array = w.rankings.get(me.division, [])
	var r := w.rank_of(me)
	var top := (r - 1) if r >= 1 else lst.size()
	for i in range(mini(top, lst.size()) - 1, -1, -1):
		var c := w.fighter(int(lst[i]))
		if c != null and not w.is_user_fighter(c) and not c.retired and c.id != me.id and (r < 0 or r - (i + 1) <= 4):
			return c
	if r < 0 and not lst.is_empty():
		var last := w.fighter(int(lst[mini(lst.size() - 1, 14)]))
		if last != null and not w.is_user_fighter(last):
			return last
	return null


## As falas possíveis depois do resultado: [{key, title, quote, tag, target}].
static func talk_options(w: GameWorld, b: Bout) -> Array:
	var me := mine(w, b)
	if me == null or b.status != "feita":
		return []
	var team := w.team(me.team_id)
	var wid := int(b.result.get("winner_id", -1))
	var opp := w.fighter(b.other(me.id))
	var out: Array = []
	var thanks := {"key": "equipe", "title": "Agradecer a equipe", "tag": "Moral e reputação da academia",
		"quote": ("Essa vitória é da minha equipe. Obrigada, %s!" if me.is_female() else "Essa vitória é da minha equipe. Obrigado, %s!") % (team.name if team != null else "")}
	if wid == me.id:
		var champ := w.fighter(int(w.champions.get(me.division, -1)))
		var r := w.rank_of(me)
		if r == 0:
			var nxt := w.fighter(int((w.rankings.get(me.division, []) as Array).front())) if not (w.rankings.get(me.division, []) as Array).is_empty() else null
			if nxt != null and nxt.id != opp.id and not w.is_user_fighter(nxt):
				out.append({"key": "chamar", "title": "Chamar %s" % nxt.short_name(), "tag": "Fama e rivalidade", "target": nxt.id,
					"quote": "Quem é o próximo? %s, estou esperando." % nxt.short_name()})
		elif champ != null and not w.is_user_fighter(champ) and r >= 1 and r <= 6:
			out.append({"key": "cinturao", "title": "Pedir o cinturão", "tag": "Fama e rivalidade pelo cinturão", "target": champ.id,
				"quote": "Eu quero o cinturão. %s, você sabe onde me achar." % champ.short_name()})
		var tgt := _callout_target(w, me)
		if tgt != null and tgt.id != opp.id and (champ == null or tgt.id != champ.id) and out.size() < 2:
			out.append({"key": "chamar", "title": "Chamar %s" % tgt.short_name(), "tag": "Fama e rivalidade", "target": tgt.id,
				"quote": "%s, a sua vez está chegando." % tgt.short_name()})
		out.append(thanks)
	elif wid >= 0:
		out.append({"key": "revanche", "title": "Pedir revanche", "tag": "Rivalidade e moral", "target": opp.id,
			"quote": "Quero a revanche. Essa história não acabou."})
		if String(b.result.get("method", "")) == "DEC":
			out.append({"key": "juizes", "title": "Reclamar dos juízes", "tag": "Polêmica e rivalidade", "target": opp.id,
				"quote": "Eu ganhei essa luta. Os juízes viram outra coisa."})
		out.append({"key": "aceitar", "title": "Reconhecer a derrota", "tag": "Respeito do público",
			"quote": "Hoje não foi o meu dia. Volto mais forte."})
	else:
		out.append({"key": "revanche", "title": "Pedir revanche", "tag": "Rivalidade e moral", "target": opp.id,
			"quote": "Empate não resolve nada. Quero de novo."})
		out.append(thanks)
	return out


## A fala escolhida: aplica o efeito e guarda na luta. Devolve {text, fx}.
static func talk_pick(w: GameWorld, b: Bout, o: Dictionary) -> Dictionary:
	var me := mine(w, b)
	if me == null or talk_done(b):
		return {"text": "", "fx": []}
	var key := String(o["key"])
	var tgt := w.fighter(int(o.get("target", -1)))
	var text := ""
	var fx: Array = []
	match key:
		"cinturao":
			if Rivalry.add(w, me, tgt, CALL_HEAT, "pediu o cinturão"):
				Rivalry._announce(w, me, tgt, "pediu o cinturão")
			Fame.add(w, me, 2.0 * Persona.fame_k(me, false))
			text = "%s pede o cinturão ao vivo e %s responde nas redes." % [me.short_name(), tgt.short_name()]
			w.add_news("cinturao", "%s pede o cinturão de %s ainda no octógono." % [me.display_name(), tgt.display_name()], [me.id, tgt.id], true)
			fx = [["Fama", true], ["Rivalidade pelo cinturão", true]]
		"chamar":
			if Rivalry.add(w, me, tgt, CALL_HEAT, "chamou na entrevista"):
				Rivalry._announce(w, me, tgt, "chamou na entrevista")
			Fame.add(w, me, 1.5 * Persona.fame_k(me, false))
			text = "%s chama %s ao vivo e o público vai junto." % [me.short_name(), tgt.short_name()]
			w.add_news("rivalidade", "%s chama %s na entrevista depois da vitória." % [me.display_name(), tgt.display_name()], [me.id, tgt.id], true)
			fx = [["Fama", true], ["Rivalidade", true]]
		"equipe":
			Morale.bump(w, me, 4.0, "Agradeceu a equipe")
			for f: Fighter in w.user_fighters():
				if f != me:
					Morale.bump(w, f, 1.0, "")
			var team := w.team(me.team_id)
			if team != null:
				team.reputation = clampf(team.reputation + 0.6, 1.0, 100.0)
			text = "%s divide o momento com a equipe e o vestiário vibra." % me.short_name()
			fx = [["Moral", true], ["Reputação da academia", true]]
		"revanche":
			if Rivalry.add(w, me, tgt, REMATCH_CALL_HEAT, "pediu revanche"):
				Rivalry._announce(w, me, tgt, "pediu revanche")
			Morale.bump(w, me, 2.0, "Quer a revanche")
			text = "%s pede revanche ainda no octógono." % me.short_name()
			fx = [["Rivalidade", true], ["Moral", true]]
		"juizes":
			Rivalry.add(w, me, tgt, JUDGES_HEAT, "reclamou dos juízes")
			Fame.add(w, me, 1.0 * Persona.fame_k(me, false))
			Morale.bump(w, me, 2.0, "Acha que ganhou")
			text = "%s reclama dos juízes e a polêmica toma conta das redes." % me.short_name()
			fx = [["Fama", true], ["Rivalidade", true], ["Moral", true]]
		"aceitar":
			Fame.add(w, me, 1.5)
			Morale.bump(w, me, 3.0 if Persona.has(me, "humilde") else 1.5, "Reconheceu a derrota")
			text = "%s reconhece a derrota e o público aplaude." % me.short_name()
			fx = [["Respeito do público", true], ["Moral", true]]
	b.press["t"] = key
	b.press["tq"] = String(o.get("quote", ""))
	b.press["tr"] = text
	return {"text": text, "fx": fx}
