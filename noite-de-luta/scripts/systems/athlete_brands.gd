extends RefCounted
## Quem paga para aparecer no corpo do atleta. Seis lugares à venda, uma marca em cada um e um ramo só de cada tipo. A
## marca assinada é costurada de verdade no calção (KitBrands lê daqui), cobra o que pediu em contrato e vai embora
## quando ele falha. No UFC o calção e a entrada são da liga: a liga paga por luta e sobram o treino e as redes.
##
## `w.athlete.br` = {"deals": [contrato], "offers": [proposta], "n": numeração, "shut": {ramo: semana}, "got": total,
## "league": já acertou com a liga}
## Proposta: {"id", "n" marca, "s" nome curto, "k" ramo, "v" por semana num lugar cheio, "like": {lugar: peso}, "ask", "need",
## "wks", "exp", "want" 0 a 1, "hag" já pediu mais, "ren" id do contrato que renova}
## Contrato: {"id", "n", "s", "k", "at" lugar, "pay" forma, "wk" por semana, "win" por vitória, "ask", "need", "done", "next",
## "from", "until", "bad" faltas, "got" quanto já pagou}
## Sorteio próprio, sem mexer no do mundo.
const People := preload("res://scripts/systems/athlete_people.gd")
const Story := preload("res://scripts/systems/athlete_story.gd")
const LATERAL := "lateral"
const PLACES := {
	"lateral": {"name": "Lateral do calção", "k": 1.0, "kit": true},
	"frente": {"name": "Frente do calção", "k": 0.80, "kit": true},
	"tras": {"name": "Traseira do calção", "k": 0.70, "kit": true},
	"camisa": {"name": "Camisa de entrada", "k": 0.75, "kit": true},
	"treino": {"name": "Camisa de treino", "k": 0.55, "kit": false},
	"redes": {"name": "Redes", "k": 0.65, "kit": false},
}
const ORDER := ["lateral", "frente", "tras", "camisa", "treino", "redes"]
## Ramo: [nome, final da marca, peso, popularidade mínima, máxima, o que costuma pedir]
const KINDS := {
	"barbearia": ["Barbearia", "", 0.55, 0.0, 14.0, ["treino", "nada"]],
	"oficina": ["Oficina", "", 0.60, 0.0, 16.0, ["luta", "nada"]],
	"padaria": ["Padaria", "", 0.55, 0.0, 14.0, ["presenca", "nada"]],
	"mercado": ["Mercado", "", 0.70, 0.0, 20.0, ["presenca", "peso"]],
	"academia": ["Loja de suplementos", "", 0.75, 2.0, 24.0, ["posts", "peso"]],
	"luta": ["Material de luta", "Fight Wear", 1.0, 5.0, 101.0, ["luta", "posts"]],
	"suplemento": ["Suplementos", "Nutrition", 1.0, 8.0, 101.0, ["peso", "posts"]],
	"acai": ["Açaí", "Açaí", 0.85, 8.0, 101.0, ["posts", "presenca"]],
	"entrega": ["Aplicativo de entrega", "Delivery", 1.10, 20.0, 101.0, ["posts", "imagem"]],
	"energetico": ["Energético", "Energy", 1.25, 22.0, 101.0, ["luta", "posts"]],
	"moeda": ["Moeda digital", "Coin", 1.95, 15.0, 101.0, ["posts", "nada"]],
	"carro": ["Concessionária", "Motors", 1.35, 34.0, 101.0, ["presenca", "imagem"]],
	"banco": ["Banco", "Bank", 1.55, 42.0, 101.0, ["imagem", "presenca"]],
}
## O que elas pedem: [condição, de quantas em quantas semanas].
const ASKS := {
	"nada": ["Não pede nada", 0],
	"posts": ["Um post a cada 8 semanas", 8],
	"presenca": ["Uma semana de imprensa a cada 13", 13],
	"luta": ["Uma luta a cada 30 semanas", 30],
	"peso": ["Bater o peso sempre", 0],
	"imagem": ["Não provocar nas redes", 0],
	"treino": ["Não mudar de academia", 0],
}
## Forma de pagar: [nome, parte por semana, semanas pagas a cada vitória, semanas pagas na assinatura].
const PAYS := {
	"fixo": ["Por semana", 1.0, 0.0, 0.0],
	"vitoria": ["Por vitória", 0.45, 12.0, 0.0],
	"entrada": ["Na assinatura", 0.50, 0.0, 14.0],
}
## O que a liga paga por luta pelo uniforme, pelo número de lutas nela (valores públicos do programa do UFC).
const UNIFORM := [[21, 21000.0], [16, 16000.0], [11, 11000.0], [6, 6000.0], [4, 4500.0], [0, 4000.0]]
const UNIFORM_TITLE := 32000.0
const UNIFORM_CHAMP := 42000.0
const CALL := ["#marca quer aparecer em você. Falam em #val por semana.", "Ligaram de #marca. A conversa começa em #val por semana.", "Tem proposta de #marca na mesa: #val por semana.",
	"#marca perguntou quem cuida dos seus contratos. Querem pagar #val por semana.", "#marca quer comprar um pedaço do seu calção por #val por semana.", "Quanto custa a lateral do seu calção? #marca acha que custa #val por semana."]
const CALL_WIN := ["#marca viu a sua luta e ligou no dia seguinte. #val por semana.", "Ganhar ajuda: #marca ofereceu #val por semana.", "#marca quer entrar antes que você fique caro. #val por semana."]
const CALL_COIN := ["#marca paga #val por semana. É muito, e eu nunca ouvi falar de quem manda lá.", "#marca quer pagar #val por semana. Não consegui achar o endereço deles."]
const MOST := 4
const BAD := 2


static func state(w: GameWorld) -> Dictionary:
	if not w.athlete.has("br"):
		w.athlete["br"] = {"deals": [], "offers": [], "n": 0, "shut": {}, "got": 0.0, "league": false}
	return w.athlete.br


static func deals(w: GameWorld) -> Array:
	return state(w).deals if w != null and w.role == "atleta" and not w.athlete.is_empty() else []


static func offers(w: GameWorld) -> Array:
	return state(w).offers


static func at(w: GameWorld, place: String) -> Dictionary:
	for d: Dictionary in deals(w):
		if String(d.at) == place:
			return d
	return {}


static func by_kind(w: GameWorld, k: String) -> Dictionary:
	for d: Dictionary in deals(w):
		if String(d.k) == k:
			return d
	return {}


static func offer(w: GameWorld, id: int) -> Dictionary:
	for o: Dictionary in offers(w):
		if int(o.id) == id:
			return o
	return {}


static func _dice(w: GameWorld, tag: Variant) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = hash([w.seed, w.week, int(w.athlete.get("id", 0)), "marcas", tag])
	return r


## Este lugar é da liga?
static func league_owns(w: GameWorld, f: Fighter, place: String) -> bool:
	return bool(PLACES[place].kit) and Promotions.on_roster(w, f)


# --- Quanto vale --------------------------------------------------------------------------------

## Quanto uma marca comum paga por semana para aparecer num lugar cheio do corpo dele hoje.
static func worth(w: GameWorld, f: Fighter) -> float:
	var v := 18.0 + pow(maxf(0.0, f.popularity), 1.5) * 1.05 + minf(700.0, sqrt(float(Social.followers(f))) * 0.45)
	var r := w.rank_of(f) if f.is_pro() else -1
	if r == 0:
		v *= 1.8
	elif r > 0 and r <= 15:
		v *= 1.25
	v *= 1.0 + clampf(float(f.streak), 0.0, 6.0) * 0.04
	return v * Repute.sponsor_k(f)


## Por semana, nesta proposta e neste lugar. Na liga principal sobra pouco espaço, e o que sobra vale mais.
static func rate(w: GameWorld, f: Fighter, o: Dictionary, place: String) -> float:
	var k := float(PLACES[place].k) * float((o.like as Dictionary).get(place, 1.0))
	if not bool(PLACES[place].kit) and Promotions.on_roster(w, f):
		k *= 1.6
	return snappedf(float(o.v) * k, 5.0)


## {"wk", "win", "now"} desta proposta com esta forma de pagar.
static func terms(w: GameWorld, f: Fighter, o: Dictionary, place: String, pay: String) -> Dictionary:
	var base := rate(w, f, o, place)
	var p: Array = PAYS[pay]
	return {"wk": snappedf(base * float(p[1]), 5.0), "win": snappedf(base * float(p[2]), 10.0), "now": snappedf(base * float(p[3]), 10.0)}


## O lugar livre em que esta marca paga mais. Sem lugar livre, o que ela mais quer.
static func best_place(w: GameWorld, f: Fighter, o: Dictionary) -> String:
	var best := ""
	var most := -1.0
	for free: bool in [true, false]:
		for place: String in ORDER:
			if league_owns(w, f, place) or (free and not at(w, place).is_empty()):
				continue
			var v := rate(w, f, o, place)
			if v > most:
				most = v
				best = place
		if best != "":
			return best
	return best


## Quanto entra por semana de todas elas.
static func weekly(w: GameWorld) -> float:
	var v := 0.0
	for d: Dictionary in deals(w):
		v += float(d.wk)
	return v


static func league_fee(w: GameWorld, f: Fighter, b: Bout = null) -> float:
	if b != null and b.title:
		return UNIFORM_CHAMP if w.rank_of(f) == 0 else UNIFORM_TITLE
	var n := Ritmo.experiencia(w, f)
	for row: Array in UNIFORM:
		if n >= int(row[0]):
			return float(row[1])
	return 0.0


# --- Propostas ----------------------------------------------------------------------------------

static func _name(w: GameWorld, f: Fighter, r: RandomNumberGenerator, k: String) -> Array:
	var spec: Array = KINDS[k]
	if String(spec[1]) == "":
		var last := String(People._named(r, f, false).last)
		return ["%s %s" % [I18n.t(String(spec[0])), last] if k != "academia" else "%s Suplementos" % last, last]
	var busy: Array = []
	for row: Dictionary in deals(w) + offers(w):
		busy.append(String(row.s))
	for i in 12:
		var word: String = Business.BRAND_WORDS[r.randi() % Business.BRAND_WORDS.size()]
		if not word.to_upper() in busy:
			return ["%s %s" % [word, spec[1]], word]
	return ["Cometa " + String(spec[1]), "Cometa"]


static func _make(w: GameWorld, f: Fighter, r: RandomNumberGenerator, rush := 0.0) -> Dictionary:
	var bag: Array = []
	for k: String in KINDS:
		var spec: Array = KINDS[k]
		if f.popularity < float(spec[3]) or f.popularity > float(spec[4]) or int((state(w).shut as Dictionary).get(k, -1)) > w.week:
			continue
		if offers(w).any(func(o: Dictionary) -> bool: return String(o.k) == k):
			continue
		# Ramo já assinado volta de vez em quando: é a concorrente querendo o lugar.
		var mine := by_kind(w, k)
		if not mine.is_empty() and (w.week - int(mine.get("from", w.week)) < 12 or r.randf() > 0.25):
			continue
		bag.append(k)
	if bag.is_empty():
		return {}
	var k: String = bag[r.randi() % bag.size()]
	var spec: Array = KINDS[k]
	var nm := _name(w, f, r, k)
	var helper := People.one(w, "empresario")
	var v := worth(w, f) * float(spec[2]) * r.randf_range(0.85, 1.20) * (1.0 + float(helper.get("marcas", 0.0)) * 0.0022 + rush)
	if not by_kind(w, k).is_empty():
		v *= 1.35
	var like := {}
	for place: String in ORDER:
		like[place] = snappedf(r.randf_range(0.75, 1.30), 0.05)
	var ask := String((spec[5] as Array)[r.randi() % 2])
	if ask == "imagem" and f.image < -10.0:
		ask = "presenca"
	state(w)["n"] = int(state(w).n) + 1
	return {"id": int(state(w).n), "n": String(nm[0]), "s": String(nm[1]).to_upper(), "k": k, "v": snappedf(v, 1.0), "like": like, "ask": ask,
		"wks": 26 if r.randf() < 0.45 else 52, "exp": w.week + 3, "want": snappedf(clampf(r.randf_range(0.15, 0.85) + rush, 0.0, 1.0), 0.01), "hag": 0, "ren": -1}


## Chega proposta quando ele aparece: vitória, seguidores e um empresário com telefone.
static func _look(w: GameWorld, f: Fighter) -> void:
	var s := state(w)
	s["offers"] = (s.offers as Array).filter(func(o: Dictionary) -> bool: return int(o.exp) >= w.week)
	if (s.offers as Array).size() >= MOST:
		return
	var r := _dice(w, "chega")
	var helper := People.one(w, "empresario")
	var odds := 0.10 + f.popularity * 0.0022 + float(helper.get("marcas", 0.0)) * 0.0022
	var won := f.last_fight_week >= w.week - 1 and not f.history.is_empty() and String((f.history.back() as Dictionary).get("res", "")) == "V"
	var free := ORDER.filter(func(p: String) -> bool: return not league_owns(w, f, p) and at(w, p).is_empty()).size()
	if won:
		odds += 0.40
	if free == 0:
		odds *= 0.35
	if (s.deals as Array).is_empty() and (s.offers as Array).is_empty():
		odds += 0.12
	if r.randf() > odds:
		return
	var o := _make(w, f, r, 0.18 if won else 0.0)
	if o.is_empty():
		return
	(s.offers as Array).append(o)
	var line := Story.one(w, "marca_chega", CALL_WIN if won else (CALL if not Promotions.on_roster(w, f) else CALL.slice(0, 4)))
	if String(o.k) == "moeda":
		line = Story.one(w, "marca_moeda", CALL_COIN)
	elif not by_kind(w, String(o.k)).is_empty():
		line = "#marca quer o lugar da concorrente em você. Pagam #val por semana, e sabem que tem multa."
	_tell(w, f, line, {"marca": o.n, "val": rate(w, f, o, best_place(w, f, o))})


static func _voice(w: GameWorld, f: Fighter) -> Dictionary:
	var p := People.one(w, "empresario")
	return p if not p.is_empty() else Story.contact(w, f, "marca")


static func _tell(w: GameWorld, f: Fighter, raw: String, args := {}) -> void:
	Story.say(w, f, _voice(w, f), raw, false, args)


## Chance de eles subirem o valor, de 0 a 1.
static func haggle_odds(w: GameWorld, f: Fighter, o: Dictionary) -> float:
	var p := People.one(w, "empresario")
	return clampf(0.12 + float(o.want) * 0.62 + float(p.get("mesa", 0.0)) * 0.0022 + clampf(float(f.streak), 0.0, 5.0) * 0.03, 0.05, 0.94)


## Como eles estão na conversa, em palavras: é o que o atleta sabe antes de pedir mais.
static func mood(o: Dictionary) -> String:
	var v := float(o.want)
	return "Querem muito você" if v >= 0.66 else ("Estão interessados" if v >= 0.36 else "Estão só sondando")


## Pede mais. Devolve "sim" (sobe), "nao" (fica como está) ou "foi" (a marca desiste). Uma vez por proposta.
static func haggle(w: GameWorld, f: Fighter, id: int) -> String:
	var o := offer(w, id)
	if o.is_empty() or int(o.hag) != 0:
		return ""
	var roll := _dice(w, ["mais", id]).randf()
	var odds := haggle_odds(w, f, o)
	o["hag"] = 1
	if roll < odds:
		o["v"] = snappedf(float(o.v) * (1.18 + 0.22 * float(o.want)), 1.0)
		return "sim"
	if int(o.ren) < 0 and roll > odds + (1.0 - odds) * (0.45 + 0.45 * float(o.want)):
		(state(w).offers as Array).erase(o)
		return "foi"
	return "nao"


## O que custa assinar: a multa de quem já ocupa o lugar e a da marca do mesmo ramo.
static func fine(d: Dictionary) -> float:
	return snappedf(float(d.wk) * 6.0 + 50.0, 10.0) if not d.is_empty() else 0.0


static func leaving(w: GameWorld, o: Dictionary, place: String) -> Array:
	var out: Array = []
	for d: Dictionary in [at(w, place), by_kind(w, String(o.k))]:
		if not d.is_empty() and not out.has(d) and int(d.id) != int(o.ren):
			out.append(d)
	return out


## Assina. Devolve "" ou o motivo de não dar.
static func sign_deal(w: GameWorld, f: Fighter, id: int, place: String, pay: String) -> String:
	var o := offer(w, id)
	if o.is_empty() or not PLACES.has(place) or not PAYS.has(pay):
		return "A proposta não está mais disponível."
	if league_owns(w, f, place):
		return "Este lugar é da liga."
	var out := leaving(w, o, place)
	var cost := 0.0
	for d: Dictionary in out:
		cost += fine(d)
	if cost > 0.0 and w.user_team().balance < cost:
		return "Falta dinheiro para a multa."
	for d: Dictionary in out:
		w.user_team().add_money(w.week, "Multa por quebra de contrato: " + String(d.n), -fine(d))
		(state(w).deals as Array).erase(d)
	var t := terms(w, f, o, place, pay)
	var old: Dictionary = {}
	for d: Dictionary in deals(w):
		if int(d.id) == int(o.ren):
			old = d
	if not old.is_empty():
		(state(w).deals as Array).erase(old)
	var gap := int(ASKS[o.ask][1])
	var d := {"id": int(o.id), "n": o.n, "s": o.s, "k": o.k, "at": place, "pay": pay, "wk": t.wk, "win": t.win, "ask": o.ask, "next": w.week + gap if gap > 0 else -1,
		"from": w.week, "until": w.week + int(o.wks), "bad": 0, "got": float(t.now), "gym": int(w.athlete.get("home", -1))}
	(state(w).deals as Array).append(d)
	(state(w).offers as Array).erase(o)
	if float(t.now) > 0.0:
		w.user_team().add_money(w.week, "Assinatura com " + String(o.n), float(t.now))
		state(w)["got"] = float(state(w).got) + float(t.now)
	_changed(w)
	return ""


## A ficha e o calção guardados mudam quando a marca muda.
static func _changed(w: GameWorld) -> void:
	w.set_meta(&"marcas", int(w.get_meta(&"marcas", 0)) + 1)


## Rompe por conta própria, pagando a multa.
static func leave(w: GameWorld, f: Fighter, place: String) -> bool:
	var d := at(w, place)
	if d.is_empty() or w.user_team().balance < fine(d):
		return false
	w.user_team().add_money(w.week, "Multa por quebra de contrato: " + String(d.n), -fine(d))
	(state(w).deals as Array).erase(d)
	state(w).shut[d.k] = w.week + 26
	Repute.add(w, f, -1.5, 0.0, "Patrocínio")
	_changed(w)
	return true


static func refuse(w: GameWorld, id: int) -> void:
	(state(w).offers as Array).erase(offer(w, id))


# --- A vida do contrato -------------------------------------------------------------------------

## Falta no combinado: a primeira é aviso, a segunda acaba com o contrato.
static func _fail(w: GameWorld, f: Fighter, d: Dictionary, why: String) -> void:
	d["bad"] = int(d.bad) + 1
	var gap := int(ASKS[d.ask][1])
	if gap > 0:
		d["next"] = w.week + gap
	if int(d.bad) < BAD:
		_tell(w, f, why + " #marca deixou passar desta vez. Na próxima, acabou.", {"marca": d.n})
		return
	(state(w).deals as Array).erase(d)
	state(w).shut[d.k] = w.week + 26
	Repute.add(w, f, -4.0, 0.0, "Patrocínio")
	_tell(w, f, why + " #marca encerrou o contrato.", {"marca": d.n})


static func _asking(w: GameWorld, ask: String) -> Array:
	return deals(w).filter(func(d: Dictionary) -> bool: return String(d.ask) == ask)


## A marca que está esperando um post, a mais atrasada primeiro; depois quem paga pelas redes.
static func wants_post(w: GameWorld) -> Dictionary:
	var best := {}
	for d: Dictionary in _asking(w, "posts"):
		if int(d.next) - w.week <= 5 and (best.is_empty() or int(d.next) < int(best.next)):
			best = d
	return best


## De quem é a publicidade da semana: quem está cobrando post ou quem comprou as redes.
static func to_post(w: GameWorld) -> Dictionary:
	var d := wants_post(w)
	return d if not d.is_empty() else at(w, "redes")


static func posted(w: GameWorld, f: Fighter, k: String, brand := "") -> void:
	if k == "marca":
		for d: Dictionary in _asking(w, "posts"):
			if brand == "" or String(d.n) == brand:
				d["next"] = w.week + int(ASKS.posts[1])
				return
	elif k == "provocar":
		for d: Dictionary in _asking(w, "imagem").duplicate():
			_fail(w, f, d, "Viram o seu post.")


## A semana: pagam, cobram, renovam, somem.
static func week(w: GameWorld, f: Fighter, activity := "") -> void:
	var s := state(w)
	if f.retired:
		s["offers"] = []
		s["deals"] = []
		return
	_league(w, f)
	var total := 0.0
	for d: Dictionary in (s.deals as Array).duplicate():
		total += float(d.wk)
		d["got"] = float(d.got) + float(d.wk)
		match String(d.ask):
			"presenca":
				if activity == "midia":
					d["next"] = w.week + int(ASKS.presenca[1])
			"treino":
				if int(d.get("gym", -1)) != int(w.athlete.get("home", -1)):
					d["gym"] = int(w.athlete.get("home", -1))
					d["bad"] = BAD - 1
					_fail(w, f, d, "Eles patrocinavam a turma da academia, e você saiu.")
					continue
			"luta":
				# Lesão para o relógio; luta marcada segura a cobrança.
				if not f.injury.is_empty() or f.bout_id >= 0:
					d["next"] = maxi(int(d.next), w.week + 4)
		if int(d.next) >= 0 and w.week >= int(d.next):
			_fail(w, f, d, String({"posts": "Faltou o post combinado.", "presenca": "Faltou a semana de imprensa.", "luta": "Faltou luta."}.get(d.ask, "")))
			if not (s.deals as Array).has(d):
				continue
		if String(d.k) == "moeda" and w.week - int(d.from) >= 8 and _dice(w, ["some", d.id]).randf() < 0.035:
			(s.deals as Array).erase(d)
			Repute.add(w, f, -3.0, 0.0, "Patrocínio")
			_tell(w, f, "#marca sumiu. O site caiu, o telefone não existe, e tem torcedor seu perguntando do dinheiro dele.", {"marca": d.n})
			continue
		if w.week >= int(d.until):
			(s.deals as Array).erase(d)
			_tell(w, f, "Acabou o contrato com #marca. Pagaram #val no total.", {"marca": d.n, "val": float(d.got)})
		elif int(d.until) - w.week == 4 and int(d.bad) == 0:
			_renew(w, f, d)
	if total > 0.0:
		w.user_team().add_money(w.week, "Patrocínios", total)
		s["got"] = float(s.got) + total
	_look(w, f)


## Quem cumpriu recebe a renovação antes de todo mundo, pelo que vale hoje.
static func _renew(w: GameWorld, f: Fighter, d: Dictionary) -> void:
	var r := _dice(w, ["renova", d.id])
	var v := maxf(worth(w, f) * float(KINDS[d.k][2]) * r.randf_range(0.98, 1.18), 20.0)
	var like := {}
	for place: String in ORDER:
		like[place] = 1.15 if place == String(d.at) else 0.9
	state(w)["n"] = int(state(w).n) + 1
	var o := {"id": int(state(w).n), "n": d.n, "s": d.s, "k": d.k, "v": snappedf(v, 1.0), "like": like, "ask": d.ask, "wks": 52, "exp": w.week + 3, "want": 0.8, "hag": 0, "ren": int(d.id)}
	(state(w).offers as Array).append(o)
	var was := float(d.wk) / maxf(0.1, float(PAYS[d.pay][1]))
	var now := rate(w, f, o, String(d.at))
	_tell(w, f, "#marca quer renovar. Antes valia #antes por semana. Agora oferecem #val." if now > was * 1.1 else "#marca quer renovar por #val por semana.", {"marca": d.n, "antes": was, "val": now})


## Entrou na liga: o calção e a camisa de entrada são dela. Quem estava ali muda de lugar ou sai.
static func _league(w: GameWorld, f: Fighter) -> void:
	var s := state(w)
	var inside := Promotions.on_roster(w, f)
	if inside == bool(s.league):
		return
	s["league"] = inside
	if not inside:
		_tell(w, f, "Você voltou a ser dono do seu calção. Vou avisar as marcas.")
		return
	var moved: Array = []
	var gone: Array = []
	for d: Dictionary in (s.deals as Array).duplicate():
		if not league_owns(w, f, String(d.at)):
			continue
		var spot := ""
		for place: String in ["treino", "redes"]:
			if spot == "" and at(w, place).is_empty():
				spot = place
		if spot == "":
			(s.deals as Array).erase(d)
			gone.append(String(d.n))
		else:
			d["at"] = spot
			moved.append(String(d.n))
	_changed(w)
	_tell(w, f, "Agora o uniforme é da liga. Ninguém põe marca no seu calção, e eles pagam #val por luta.", {"val": league_fee(w, f)})
	if not moved.is_empty():
		_tell(w, f, "#marca topa continuar, no treino e nas redes.", {"marca": Pauta.list(moved)})
	if not gone.is_empty():
		_tell(w, f, "Perdemos #marca. Sem calção, não tinha onde pôr.", {"marca": Pauta.list(gone)})


## Depois da luta: bônus por vitória, peso perdido e o uniforme da liga.
static func on_bout(w: GameWorld, b: Bout, f: Fighter) -> void:
	var won := int(b.result.get("winner_id", -1)) == f.id
	for d: Dictionary in deals(w).duplicate():
		if won and float(d.win) > 0.0:
			w.user_team().add_money(w.week, "Bônus por vitória: " + String(d.n), float(d.win))
			d["got"] = float(d.got) + float(d.win)
			state(w)["got"] = float(state(w).got) + float(d.win)
		if String(d.ask) == "luta":
			d["next"] = w.week + int(ASKS.luta[1])
		if String(d.ask) == "peso" and (b.weigh.get("missed", []) as Array).has(f.id):
			_fail(w, f, d, "Você estourou o peso.")
	var ev := w.event(b.event_id)
	if ev != null and ev.tier == 2 and Promotions.on_roster(w, f):
		w.user_team().add_money(w.week, "Uniforme da liga", league_fee(w, f, b))


## As três marcas do calção, na ordem das linhas da prancha: {"names", "slots"}. Vazio sem nenhuma.
static func marks(w: GameWorld) -> Dictionary:
	var names := ["", "", ""]
	var slots := 0
	for row: Array in [["lateral", 0, 1], ["tras", 1, 8], ["frente", 2, 4]]:
		var d := at(w, String(row[0]))
		if not d.is_empty():
			names[row[1]] = String(d.s)
			slots |= int(row[2])
	return {"names": names, "slots": slots} if slots != 0 else {}


## O nome curto de quem comprou esta camisa ("camisa" ou "treino"), ou "".
static func on_shirt(w: GameWorld, f: Fighter, place: String) -> String:
	if w == null or f == null or w.role != "atleta" or int(w.athlete.get("id", -1)) != f.id or league_owns(w, f, place):
		return ""
	return String(at(w, place).get("s", ""))


## Quantas semanas faltam para a cobrança, ou -1 quando o combinado não tem prazo.
static func left(w: GameWorld, d: Dictionary) -> int:
	return maxi(0, int(d.next) - w.week) if int(d.next) >= 0 else -1
