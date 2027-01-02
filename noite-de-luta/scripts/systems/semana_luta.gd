class_name SemanaLuta
extends RefCounted
## A promoção de uma luta, do anúncio à encarada. É a mesma regra em todos os modos.
##
## No modo atleta a pessoa joga cada passo e o capricho da cena entra em `aplica`. No resto do mundo cada atleta conduz a própria
## semana pelo jeito dele (`jeito`): quem gosta de microfone provoca, quem é reservado some das redes, quem apanhou da última vez
## treina calado. O empresário e o presidente só dão o tom (`orienta`), e o atleta pode não ouvir. O assistente dá o tom por
## quem delegou a imprensa.
##
## Não cria conta paralela: o calor vai para Rivalry, o nome para Fame, a coletiva do atleta do jogador é a de Press, o peso é o de
## Career.weigh_in e a noite recebe tudo por Career.fight_mods. Fica guardado em `Bout.promo`:
##   p  [[passo, lado, opção, semana, frase, contra o combinado], ...]
##   h  pontos de hype   v  pontos de venda   c  [cabeça do lado a, cabeça do lado b]   o  tom pedido ("calma" ou "vender")
## Sorteio próprio por luta, atleta e passo: não gasta o gerador do mundo.

const PASSOS := ["anuncio", "redes", "bastidores", "treino_aberto", "coletiva", "pesagem", "encarada"]
const BOOK := "res://data/world/semana_luta.json"
## O que cada escolha faz: hype (metade vira ponto), calor, cabeça de quem age, cabeça do outro, fama e venda. `aplica` escala pelo
## nome dele e pelo capricho.
const EFEITO := {
	"anuncio": {"agradecer": [0.5, -1.0, 0.05, 0.0, 0.3, 0.5], "cartaz": [1.4, 0.0, 0.0, 0.0, 0.6, 2.0],
		"provocar": [1.8, 6.0, 0.0, -0.06, 0.7, 1.5], "silencio": [0.0, 0.0, 0.07, 0.0, 0.0, 0.0]},
	"redes": {"treino": [0.5, 0.0, 0.03, 0.0, 0.4, 0.5], "fas": [0.7, 0.0, 0.04, 0.0, 0.8, 1.0], "humor": [1.0, 2.0, 0.02, -0.04, 0.8, 1.0],
		"provocar": [1.5, 5.0, 0.0, -0.08, 0.7, 1.2], "silencio": [0.0, 0.0, 0.05, 0.0, 0.0, 0.0]},
	"bastidores": {"trabalho": [0.9, 0.0, 0.05, 0.0, 0.5, 1.0], "casa": [1.5, 0.0, -0.02, 0.0, 1.2, 2.0],
		"cena": [2.0, 4.0, -0.06, -0.03, 1.2, 2.2], "fechar": [0.0, 0.0, 0.1, 0.0, 0.0, 0.0]},
	"treino_aberto": {"show": [1.4, 0.0, -0.04, 0.0, 1.0, 1.5], "torcida": [1.1, 0.0, 0.05, 0.0, 0.9, 1.2], "serio": [0.4, 0.0, 0.06, 0.0, 0.2, 0.4],
		"esconder": [0.2, 0.0, 0.03, -0.07, 0.1, 0.2]},
	"coletiva": {"respeito": [0.5, -2.0, 0.08, 0.0, 0.3, 0.5], "provocar": [2.8, 10.0, -0.02, -0.1, 1.2, 2.6],
		"prometer": [1.8, 3.0, -0.05, -0.03, 1.1, 2.0]},
	"pesagem": {"serio": [0.2, 0.0, 0.05, 0.0, 0.1, 0.1], "torcida": [0.9, 0.0, 0.04, 0.0, 0.6, 0.8], "festa": [1.0, 0.0, 0.0, 0.0, 0.9, 0.9],
		"apontar": [1.1, 4.0, 0.0, -0.05, 0.5, 0.9]},
	"encarada": {"frio": [0.9, 1.0, 0.05, -0.08, 0.3, 0.6], "cumprimentar": [0.3, -4.0, 0.05, 0.0, 0.3, 0.3], "falar": [1.6, 6.0, 0.0, -0.08, 0.7, 1.4],
		"sorrir": [1.0, 2.0, 0.03, -0.06, 0.6, 0.9], "testa": [2.4, 9.0, -0.02, -0.05, 1.1, 2.2]},
}
## O que cada jeito de falar (Persona.voice) escolhe. O que não aparece vale 1.
const GOSTO := {
	"grupo": {"agradecer": 3.0, "respeito": 4.0, "casa": 2.2, "trabalho": 2.0, "serio": 2.0, "torcida": 1.6, "cumprimentar": 4.0, "fas": 2.0, "treino": 1.6,
		"provocar": 0.05, "testa": 0.04, "cena": 0.2, "falar": 0.1, "apontar": 0.2, "prometer": 0.3, "humor": 0.6},
	"reserva": {"silencio": 4.0, "fechar": 3.2, "serio": 3.2, "frio": 3.0, "respeito": 3.2, "esconder": 1.8, "cumprimentar": 2.0, "provocar": 0.08, "show": 0.3,
		"festa": 0.1, "testa": 0.08, "falar": 0.08, "prometer": 0.2, "cena": 0.15, "humor": 0.2, "apontar": 0.3},
	"tecnica": {"treino": 3.0, "trabalho": 3.0, "serio": 2.6, "esconder": 2.6, "frio": 2.6, "respeito": 2.6, "agradecer": 1.6, "provocar": 0.25, "festa": 0.3,
		"testa": 0.15, "falar": 0.35, "cena": 0.3, "humor": 0.5},
	"provoca": {"provocar": 5.0, "falar": 4.0, "testa": 2.4, "apontar": 3.5, "cena": 2.6, "humor": 2.0, "sorrir": 1.6, "agradecer": 0.2, "silencio": 0.1, "respeito": 0.12,
		"cumprimentar": 0.08, "fechar": 0.3, "serio": 0.4, "trabalho": 0.6},
	"torcida": {"fas": 3.2, "show": 4.0, "torcida": 3.6, "festa": 3.6, "cartaz": 3.0, "humor": 3.0, "sorrir": 3.0, "casa": 2.0, "silencio": 0.2, "fechar": 0.3, "testa": 0.4,
		"provocar": 0.7},
	"bolsa": {"cartaz": 4.0, "prometer": 2.0, "show": 1.6, "fas": 1.6, "apontar": 1.5, "cena": 1.5, "casa": 1.6, "testa": 0.6, "provocar": 1.2},
	"desafio": {"prometer": 3.5, "frio": 2.2, "apontar": 2.4, "provocar": 1.3, "treino": 1.6, "falar": 1.3, "testa": 0.8},
}
const QUENTES := ["provocar", "falar", "testa", "apontar", "cena", "humor"]
const CALMOS := ["silencio", "respeito", "serio", "frio", "cumprimentar", "trabalho", "agradecer", "fechar"]
const VENDEM := ["cartaz", "fas", "show", "torcida", "casa", "prometer", "humor", "provocar"]
## Teto do que a promoção soma ao hype da luta, e o da cabeça de cada lado.
const HYPE_MAX := 12.0
const CABECA_MAX := 0.6
## Semanas antes da luta em que o mundo começa a falar dela.
const ALCANCE := 8

static var _book: Dictionary = {}


static func _doc() -> Dictionary:
	if _book.is_empty():
		var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(BOOK))
		_book = raw if raw is Dictionary else {"_": {}}
	return _book


static func nome_passo(passo: String) -> String:
	return I18n.t(String((_doc().get("passos", {}) as Dictionary).get(passo, passo)))


static func _rng(w: GameWorld, b: Bout, f: Fighter, passo: String) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = hash([w.seed, b.id, f.id, passo, w.week if passo == "redes" else 0, "semana"])
	return r


# --- Quando cada passo acontece -------------------------------------------------------------

## O atleta já fez este passo? As redes voltam toda semana.
static func fez(w: GameWorld, b: Bout, f: Fighter, passo: String) -> bool:
	var i := PASSOS.find(passo)
	var side := 0 if f.id == b.a else 1
	for e: Array in b.promo.get("p", []):
		if int(e[0]) == i and int(e[1]) == side and (passo != "redes" or int(e[3]) == w.week):
			return true
	return false


## Dá para fazer agora? O anúncio vale até a semana anterior, os bastidores entre quatro e uma semana antes, e o resto só na
## semana da luta. A coletiva do atleta do jogador fica aberta enquanto Press estiver aberta.
static func aberto(w: GameWorld, b: Bout, f: Fighter, passo: String) -> bool:
	if b == null or f == null or b.status != "marcada" or not b.has(f.id) or b.week < w.week or fez(w, b, f, passo):
		return false
	var left := b.week - w.week
	match passo:
		"anuncio":
			return left >= 1 or b.short_notice >= 0
		"redes":
			return true
		"bastidores":
			return left >= 1 and left <= 4
		"coletiva":
			return left == 0 and (Press.mine(w, b) != f or Press.presser_open(w, b))
	return left == 0


# --- As escolhas ------------------------------------------------------------------------------

static func _gosto(f: Fighter, k: String) -> float:
	return float((GOSTO.get(Persona.voice(f), {}) as Dictionary).get(k, 1.0))


## As opções de um passo: {k, n: nome, fit: 1 combina com ele, -1 contraria, 0 tanto faz, fx: [[texto, bom?], ...]}.
static func opcoes(_w: GameWorld, _b: Bout, f: Fighter, passo: String) -> Array:
	var out: Array = []
	for k: String in EFEITO[passo]:
		var e: Array = EFEITO[passo][k]
		var g := _gosto(f, k)
		var fx: Array = []
		if float(e[0]) >= 0.9:
			fx.append([I18n.t("Hype"), true])
		if float(e[5]) >= 1.5:
			fx.append([I18n.t("Venda"), true])
		if float(e[1]) >= 4.0:
			fx.append([I18n.t("Rivalidade"), true])
		if float(e[2]) >= 0.05:
			fx.append([I18n.t("Cabeça fria"), true])
		elif float(e[2]) <= -0.04:
			fx.append([I18n.t("Foco"), false])
		if float(e[3]) <= -0.06:
			fx.append([I18n.t("Mexe com o adversário"), true])
		if k == "testa":
			fx.append([I18n.t("Risco de multa"), false])
		out.append({"k": k, "n": I18n.t(String(_doc()[passo][k]["n"])), "fit": 1 if g >= 2.5 else (-1 if g <= 0.3 else 0), "fx": fx})
	return out


## O que o atleta faz sozinho: o jeito dele, a rivalidade, o momento da carreira, o que o outro disse por último e o tom que a
## equipe pediu (quando ele ouve).
static func jeito(w: GameWorld, b: Bout, f: Fighter, passo: String) -> String:
	return String(_escolha(w, b, f, passo)[0])


## [opção, foi contra o combinado?]
static func _escolha(w: GameWorld, b: Bout, f: Fighter, passo: String) -> Array:
	var r := _rng(w, b, f, passo)
	var o := w.fighter(b.other(f.id))
	var heat := Rivalry.heat(w, f, o)
	var mind := Persona.profile(f)
	var hit := not provocou(w, b, f).is_empty()
	var tom := String(b.promo.get("o", ""))
	var listens := tom != "" and r.randf() < ouve(w, f)
	var wts := {}
	for k: String in EFEITO[passo]:
		var v := _gosto(f, k)
		if k in QUENTES:
			v *= clampf(0.7 + heat / 45.0, 0.7, 2.4)
			if hit:
				# Ouviu provocação: o esquentado devolve, o ousado pensa nisso, o frio segue a vida.
				v *= 2.6 if Persona.hothead(f) else (0.6 if Persona.has(f, "frio") else 0.7 + 1.4 * float(mind["boldness"]))
		if k in CALMOS and (f.streak < 0 or (Persona.has(f, "nervoso") and (b.title or b.main_event))):
			v *= 1.6
		if listens:
			if tom == "calma":
				v *= 0.12 if k in QUENTES else (2.0 if k in CALMOS else 1.0)
			else:
				v *= 2.6 if k in VENDEM else (0.5 if k in CALMOS else 1.0)
		wts[k] = v
	var pick := String(RngUtil.weighted_key(r, wts))
	var broke := tom != "" and not listens and ((tom == "calma" and pick in QUENTES) or (tom == "vender" and pick in ["silencio", "fechar", "serio"]))
	return [pick, broke]


## Quanto ele segue o que a equipe pede (0 a 1). Quem aceita conselho ouve; o esquentado esquece; o assistente bom de gente ajuda.
static func ouve(w: GameWorld, f: Fighter) -> float:
	var v := lerpf(0.3, 0.95, float(Persona.profile(f)["coachability"])) + clampf((f.morale - 55.0) / 200.0, -0.15, 0.15)
	if Persona.hothead(f):
		v -= 0.15
	if w.is_user_fighter(f) and Assistant.on(w, "imprensa"):
		v += 0.2 * Assistant.attr(w, "trato") / 100.0
	return clampf(v, 0.1, 0.97)


## O tom que combina com ele, para o assistente e para a dica na tela: "calma", "vender" ou "".
static func conselho(w: GameWorld, b: Bout, f: Fighter) -> String:
	var tone := Persona.voice(f)
	if tone == "provoca" and (b.title or b.main_event or f.a("qi") < 60.0 or Rivalry.heat(w, f, w.fighter(b.other(f.id))) >= 38.0):
		return "calma"
	return "vender" if tone in ["torcida", "bolsa", "desafio"] else ""


## O tom que a equipe (ou a organização) pede para a semana: "calma", "vender" ou "" para deixar com ele.
static func orienta(b: Bout, tom: String) -> void:
	if tom in ["calma", "vender"]:
		b.promo["o"] = tom
	else:
		b.promo.erase("o")


static func orienta_noite(w: GameWorld, ev: FightEvent, tom: String) -> void:
	for bid: int in ev.bouts:
		var b := w.bout(bid)
		if b != null and b.status == "marcada":
			orienta(b, tom)


# --- O efeito -----------------------------------------------------------------------------------

## Faz o passo. `capricho` vai de 0 a 1 e vem da cena jogada (0,5 quando ninguém joga).
## Devolve {"texto", "hype", "calor", "cabeca": [dele, do adversário], "fama", "multa", "venda", "briga"}.
static func aplica(w: GameWorld, b: Bout, f: Fighter, passo: String, k: String, capricho := 0.5, contra := false) -> Dictionary:
	var vazio := {"texto": "", "hype": 0.0, "calor": 0.0, "cabeca": [0.0, 0.0], "fama": 0.0, "multa": 0.0, "venda": 0.0, "briga": false}
	if not aberto(w, b, f, passo) or not (EFEITO[passo] as Dictionary).has(k):
		return vazio
	var o := w.fighter(b.other(f.id))
	var side := 0 if f.id == b.a else 1
	var r := _rng(w, b, f, passo + ":" + k)
	var e: Array = EFEITO[passo][k]
	var c := clampf(capricho, 0.0, 1.0)
	var fame := lerpf(0.45, 1.35, clampf(f.popularity / 85.0, 0.0, 1.0))
	var g := _gosto(f, k)
	# Quem finge ser outro não convence, e quem está à vontade rende mais.
	var ease := 1.12 if g >= 2.5 else (0.72 if g <= 0.3 else 1.0)
	var out := vazio.duplicate(true)
	out["hype"] = float(e[0]) * 0.5 * fame * ease * (0.4 + 1.2 * c)
	out["venda"] = float(e[5]) * fame * ease * (0.4 + 1.2 * c)
	out["fama"] = float(e[4]) * (0.4 + 1.2 * c)
	out["calor"] = float(e[1]) * (0.7 + 0.6 * c)
	var mine := float(e[2]) + (c - 0.5) * 0.12 - (0.06 if g <= 0.3 else 0.0)
	# O frio não compra provocação. O nervoso e o esquentado compram.
	var thin := clampf(1.7 - 1.5 * float(Persona.profile(o)["composure"]), 0.2, 1.6)
	var theirs := float(e[3]) * thin * (0.4 + 1.2 * c)
	var said := k
	if k == "testa" and r.randf() < 0.03 + (0.12 if Persona.hothead(f) else 0.0) + (0.10 if Persona.hothead(o) else 0.0) + Rivalry.heat(w, f, o) / 420.0 - 0.1 * (c - 0.5):
		said = "briga"
		out["briga"] = true
		out["hype"] = float(out["hype"]) * 1.5
		out["calor"] = float(out["calor"]) + 9.0
		mine -= 0.08
		theirs -= 0.05
		out["multa"] = _multa(b, f)
	elif k == "cumprimentar" and (Persona.voice(o) == "provoca" or Rivalry.heat(w, f, o) >= 38.0):
		said = "recusa"
		out["calor"] = 3.0
		out["hype"] = float(out["hype"]) + 0.4 * fame
	var line := 0
	var words := ""
	if passo == "coletiva" and Press.mine(w, b) == f:
		# A coletiva do atleta do jogador é a de sempre: Press já cuida do calor, da fama, do hype e da noite.
		var res := Press.presser_pick(w, b, k)
		words = String(res.get("text", ""))
		out.merge({"hype": maxf(0.0, (c - 0.5) * 2.0), "calor": 0.0, "fama": 0.0, "multa": float(b.press.get("fine", 0.0)), "briga": bool(b.press.get("brawl", false))}, true)
	else:
		if float(out["calor"]) != 0.0:
			var why := I18n.t("confusão na encarada") if bool(out["briga"]) else (I18n.t("provocação na coletiva") if passo == "coletiva" else I18n.t("provocação antes da luta"))
			if Rivalry.add(w, f, o, float(out["calor"]), why):
				Rivalry._announce(w, f, o, why)
		Fame.add(w, f, float(out["fama"]) * Persona.fame_k(f, false) * (1.0 if w.is_user_fighter(f) else 0.3))
		var lines: Array = (_doc()[passo][said] as Dictionary)["t"]
		# Lutas da mesma noite têm números seguidos: cada uma cai numa frase diferente.
		line = posmod(b.id + side + w.week * 3, lines.size())
		words = _frase(passo, said, line, f, o)
	_guarda(w, b, side, out, mine, theirs)
	var log: Array = b.promo.get("p", [])
	log.append([PASSOS.find(passo), side, said, w.week, line, int(contra)])
	b.promo["p"] = log
	out["texto"] = words
	out["cabeca"] = [mine, theirs]
	return out


## Um saiu e entrou outro em cima da hora. O que os dois disseram era para a outra luta; fica o tom que a equipe pediu e um pouco
## do interesse que a noite já tinha.
static func troca(b: Bout, entrou: int) -> void:
	var keep := {}
	for k: String in ["o", "as"]:
		if b.promo.has(k):
			keep[k] = b.promo[k]
	if float(b.promo.get("h", 0.0)) > 0.0:
		keep["h"] = snappedf(float(b.promo["h"]) * 0.35, 0.01)
	b.promo = keep
	b.press = {}
	b.weigh = {}
	b.short_notice = entrou


static func _guarda(_w: GameWorld, b: Bout, side: int, out: Dictionary, mine: float, theirs: float) -> void:
	# Cada cena soma menos que a anterior: dois meses de postagem não valem por uma grande rivalidade.
	var had := float(b.promo.get("h", 0.0))
	b.promo["h"] = snappedf(had + float(out["hype"]) * (1.0 - had / HYPE_MAX), 0.01)
	b.promo["v"] = snappedf(float(b.promo.get("v", 0.0)) + float(out["venda"]), 0.01)
	var head: Array = b.promo.get("c", [0.0, 0.0])
	head[side] = snappedf(clampf(float(head[side]) + mine, -CABECA_MAX, CABECA_MAX), 0.001)
	head[1 - side] = snappedf(clampf(float(head[1 - side]) + theirs, -CABECA_MAX, CABECA_MAX), 0.001)
	b.promo["c"] = head


## Empurrão na frente das câmeras custa uma parte da bolsa, a mesma da coletiva (Press).
static func _multa(b: Bout, f: Fighter) -> float:
	var purse := b.purse_of(f.id)
	var fine := snappedf(float(purse["show"]) * Press.BRAWL_FINE, 100.0)
	if fine > 0.0:
		purse["show"] = float(purse["show"]) - fine
	return fine


static func _frase(passo: String, k: String, i: int, f: Fighter, o: Fighter) -> String:
	var lines: Array = ((_doc().get(passo, {}) as Dictionary).get(k, {}) as Dictionary).get("t", [])
	if lines.is_empty():
		return ""
	var text := I18n.t(String(lines[clampi(i, 0, lines.size() - 1)])).replace("{a}", f.short_name()).replace("{b}", o.short_name())
	return Press._say(text, f, o.short_name(), o)


# --- O que ficou ---------------------------------------------------------------------------------

## A última provocação do adversário que ele ainda não respondeu: {"texto", "semana", "passo"} ou vazio. Sem `f`, vale o atleta do
## jogador.
static func provocou(w: GameWorld, b: Bout, f: Fighter = null) -> Dictionary:
	if f == null:
		f = Press.mine(w, b)
	if b == null or f == null or not b.has(f.id):
		return {}
	var side := 0 if f.id == b.a else 1
	var log: Array = b.promo.get("p", [])
	for n in range(log.size() - 1, -1, -1):
		var e: Array = log[n]
		if int(e[1]) == side and String(e[2]) in QUENTES:
			return {}
		if int(e[1]) != side and String(e[2]) in QUENTES:
			return {"texto": texto(w, b, e), "semana": int(e[3]), "passo": String(PASSOS[int(e[0])])}
	return {}


static func texto(w: GameWorld, b: Bout, e: Array) -> String:
	var fa := w.fighter(b.a)
	var fb := w.fighter(b.b)
	if fa == null or fb == null:
		return ""
	var me := fa if int(e[1]) == 0 else fb
	if String(PASSOS[int(e[0])]) == "coletiva" and Press.mine(w, b) == me and b.press.has("r"):
		return String(b.press["r"])
	return _frase(String(PASSOS[int(e[0])]), String(e[2]), int(e[4]), me, fb if me == fa else fa)


## Tudo o que a tela precisa: {"hype", "venda", "cabeca": [a, b], "calor", "tom", "feitos": [{"passo", "nome", "fid", "k", "semana", "texto",
## "contra"}]}.
static func estado(w: GameWorld, b: Bout) -> Dictionary:
	var done: Array = []
	for e: Array in b.promo.get("p", []):
		var passo := String(PASSOS[int(e[0])])
		done.append({"passo": passo, "nome": nome_passo(passo), "fid": b.a if int(e[1]) == 0 else b.b, "k": String(e[2]), "semana": int(e[3]),
			"texto": texto(w, b, e), "contra": e.size() > 5 and int(e[5]) == 1})
	return {"hype": float(b.promo.get("h", 0.0)), "venda": float(b.promo.get("v", 0.0)), "cabeca": (b.promo.get("c", [0.0, 0.0]) as Array).duplicate(),
		"calor": Rivalry.heat(w, w.fighter(b.a), w.fighter(b.b)), "tom": String(b.promo.get("o", "")), "feitos": done}


## O que a semana deixou em cada lado, no formato de Press.fight_mods. Cabeça boa lê melhor a luta; a ruim perde a leitura, e o
## esquentado troca leitura por vontade.
static func mods(w: GameWorld, b: Bout) -> Array:
	var out: Array = [{}, {}]
	var head: Array = b.promo.get("c", [])
	if head.size() != 2:
		return out
	for i in 2:
		var v := float(head[i])
		if absf(v) < 0.03:
			continue
		var f := w.fighter(b.a if i == 0 else b.b)
		if v > 0.0:
			out[i] = {"qi": snappedf(4.5 * v, 0.1), "coracao": snappedf(3.0 * v, 0.1)}
		elif Persona.hothead(f):
			out[i] = {"qi": snappedf(6.0 * v, 0.1), "cardio": snappedf(3.0 * v, 0.1), "coracao": snappedf(-4.0 * v, 0.1), "potencia": snappedf(-2.0 * v, 0.1)}
		elif not Persona.has(f, "frio"):
			out[i] = {"qi": snappedf(5.0 * v, 0.1), "defesa": snappedf(3.0 * v, 0.1)}
	return out


## O que a promoção pôs no hype da luta: [[texto, pontos], ...] (Hype.bout).
static func hype_reasons(b: Bout) -> Array:
	var h := float(b.promo.get("h", 0.0))
	return [[I18n.t("Promoção da luta"), snappedf(h, 0.1)]] if h >= 0.5 else []


# --- O mundo -------------------------------------------------------------------------------------

## Quem entra na roda: as noites da liga principal, as lutas das outras grandes ligas que fecham a noite ou valem cinturão e as
## do atleta do jogador em qualquer lugar.
static func _vale(w: GameWorld, ev: FightEvent, b: Bout) -> bool:
	return ev.tier == 2 or ((b.lg != "" or ev.tier == 1) and (b.main_event or b.title or b.interim)) or w.is_user_fighter(w.fighter(b.a)) or w.is_user_fighter(w.fighter(b.b))


## No modo atleta quem conduz a semana do atleta da pessoa é a pessoa.
static func _sozinho(w: GameWorld, f: Fighter) -> bool:
	return f != null and not (w.role == "atleta" and w.is_user_fighter(f))


## Uma vez por semana, depois que as lutas novas foram marcadas (Career.advance_week). A balança e a encarada saem na pesagem.
static func week(w: GameWorld) -> void:
	var moments: Array = []
	for ev: FightEvent in w.events.values():
		var left := ev.week - w.week
		if ev.done or left < 0 or left > ALCANCE:
			continue
		for bid: int in ev.bouts:
			var b := w.bout(bid)
			if b == null or b.status != "marcada" or not _vale(w, ev, b):
				continue
			if not b.promo.has("as") and String(b.promo.get("o", "")) == "" and Assistant.on(w, "imprensa"):
				_assistente(w, b)
			for fid: int in _ordem(w, b):
				var f := w.fighter(fid)
				if not _sozinho(w, f):
					continue
				for passo: String in ["anuncio", "redes", "bastidores", "treino_aberto", "coletiva"]:
					if aberto(w, b, f, passo) and _quer(w, b, f, passo, left):
						_faz(w, ev, b, f, passo, moments)
	_manchetes(w, moments)


## O assistente que cuida da imprensa dá o tom da semana, uma vez por luta, e anota.
static func _assistente(w: GameWorld, b: Bout) -> void:
	var me := Press.mine(w, b)
	if me == null:
		return
	b.promo["as"] = true
	var tom := conselho(w, b, me)
	orienta(b, tom)
	if tom != "":
		var text := I18n.t("Pediu calma a %s na semana da luta com %s.") if tom == "calma" else I18n.t("Combinou com %s uma semana de muita divulgação para a luta com %s.")
		Assistant.log_line(w, text % [me.short_name(), w.fighter(b.other(me.id)).short_name()], 1, "imprensa")


## Quem é de falar puxa o assunto, e o outro responde.
static func _ordem(w: GameWorld, b: Bout) -> Array:
	var loud := func(id: int) -> float: return _gosto(w.fighter(id), "provocar") + w.fighter(id).popularity / 50.0
	return [b.a, b.b] if loud.call(b.a) >= loud.call(b.b) else [b.b, b.a]


static func _quer(w: GameWorld, b: Bout, f: Fighter, passo: String, left: int) -> bool:
	var big := b.title or b.interim or b.main_event
	match passo:
		"coletiva":
			# A coletiva do atleta do jogador espera resposta na tela (ou do assistente), e o adversário fala por Press.
			return Press.mine(w, b) == null and (big or b.billing >= 1 or f.popularity >= 45.0)
		"treino_aberto":
			return big or b.billing >= 2 or f.popularity >= 50.0 or w.is_user_fighter(f)
		"bastidores":
			return left <= 3 and (big or f.popularity >= 60.0)
		"redes":
			var p := 0.05 + f.popularity / 260.0 + (0.12 if big else 0.0) + (0.14 if Persona.voice(f) in ["provoca", "torcida", "bolsa"] else 0.0)
			if not provocou(w, b, f).is_empty():
				p += 0.35
			return _rng(w, b, f, "redes").randf() < p * (1.5 if left <= 1 else 1.0)
	return true


static func _faz(w: GameWorld, ev: FightEvent, b: Bout, f: Fighter, passo: String, moments: Array) -> Dictionary:
	var choice := _escolha(w, b, f, passo)
	var res := aplica(w, b, f, passo, String(choice[0]), 0.5, bool(choice[1]))
	if String(res["texto"]) == "":
		return res
	var o := w.fighter(b.other(f.id))
	var mine := w.is_user_fighter(f) or w.is_user_fighter(o)
	if mine and (String(choice[0]) in QUENTES or bool(choice[1]) or bool(res["briga"])):
		var tail := I18n.t(" A equipe tinha pedido calma.") if bool(choice[1]) and String(b.promo.get("o", "")) == "calma" else ""
		w.add_news("coletiva", String(res["texto"]) + tail, [f.id, o.id], w.is_user_fighter(o) or tail != "")
	elif float(res["hype"]) >= 0.45 or bool(res["briga"]):
		var last: Array = (b.promo["p"] as Array).back()
		moments.append([float(res["hype"]) * (1.0 + (f.popularity + o.popularity) / 120.0) + (3.0 if bool(res["briga"]) else 0.0), ev.id, String(res["texto"]), [f.id, o.id],
			"%s%d" % [last[2], last[4]]])
	return res


## As melhores cenas da semana viram notícia: no máximo duas por noite e quatro ao todo.
static func _manchetes(w: GameWorld, moments: Array, limit := 4) -> void:
	moments.sort_custom(func(x: Array, y: Array) -> bool: return float(x[0]) > float(y[0]))
	var per := {}
	var used := {}
	var n := 0
	for m: Array in moments:
		if n >= limit:
			return
		if float(m[0]) < 1.2 or int(per.get(m[1], 0)) >= 2 or used.has(m[4]):
			continue
		per[m[1]] = int(per.get(m[1], 0)) + 1
		used[m[4]] = true
		n += 1
		w.add_news("coletiva", String(m[2]), m[3], false)


## Fim de Career.weigh_in: os dois sobem na balança e se encaram. Quem passou do peso não faz festa. Uma cena de cada vez: o
## mais falante puxa a encarada e é a dele que vira assunto.
static func balanca(w: GameWorld, b: Bout, wi: Dictionary) -> void:
	var ev := w.event(b.event_id)
	if ev == null or b.status != "marcada" or b.week != w.week or not _vale(w, ev, b):
		return
	var moments: Array = []
	var order := _ordem(w, b)
	for passo: String in ["pesagem", "encarada"]:
		for fid: int in order:
			var f := w.fighter(fid)
			if not _sozinho(w, f) or not aberto(w, b, f, passo) or (passo == "pesagem" and fid in (wi.get("missed", []) as Array)):
				continue
			var found: Array = []
			_faz(w, ev, b, f, passo, found)
			if fid == order[0] or moments.is_empty():
				moments.append_array(found)
	_manchetes(w, moments, 1)
