extends RefCounted
## Ações livres: tudo o que alguém resolve fazer fora da rotina e das conversas, sozinho, com um objeto ou com outra
## pessoa. O jogador usa pelo menu e por texto; os outros usam por conta própria. A casa vê, reage, comenta, lembra
## e cobra. Também guarda o estado que essas ações deixam: luz apagada, coisa no chão, som ligado, comida que sumiu.
## Não conhece tela: `acted` avisa quem encena.

const Defs = preload("res://scripts/reality/sim/defs.gd")
const HM = preload("res://scripts/reality/sim/housemate.gd")
const Situations = preload("res://scripts/reality/sim/situations.gd")
const PRIVADO := ["banho", "ducha", "banheiro", "passar_mal", "confessionario"]
const SONO := ["dormir", "cochilar"]
const SENTA := ["sentar", "comer", "jogo", "confessar", "vaso", "dormir", "dormir_lider", "dormir_secreto", "sol", "piscina_borda"]
## Quem pode ouvir de longe: som alto atravessa cômodos.
const OUVE := 13.0
const VE := 9.0
const MAX_MARCAS := 48

signal acted(info: Dictionary)          # {quem, alvo, id, tom, ok, sala, reac: {pessoa: reação}, alto}
signal spoke(l: Dictionary)             # {id, txt, t}
signal refused(why: String)             # uma ordem em fila não deu

static var cat: Dictionary = {}         # livre.json
static var by: Dictionary = {}

var s: RefCounted
var rng: RandomNumberGenerator
var queue: Array = []                   # {abs, k, ...} em ordem de tempo
var pairs: Array = []                   # contatos corpo a corpo: {a, b, kind, t0, t1}
var lines: Array = []                   # falas soltas: {id, txt, t}
var luz: Dictionary = {}                # cômodo -> instante em que apagaram
var apagao := 0.0                       # a casa toda sem luz até este instante
var marcas: Array = []                  # {k, pos, sala, abs, por}
var recados: Array = []                 # {txt, por, sala, abs}
var sumiu: Array = []                   # {o, por, abs}
var som: Dictionary = {}                # {sala, ate}
var fumaca: Dictionary = {}             # {sala, ate}
var fila: Array = []                    # o que o jogador mandou fazer em seguida
var cenas: RefCounted = null
var _cool: Dictionary = {}              # ação -> última vez na casa


static func load_all() -> void:
	if cat.is_empty():
		cat = Defs.read("livre.json")
		for d: Dictionary in cat["acoes"]:
			d["ix"] = by.size()
			by[d["id"]] = d


func setup(season: RefCounted) -> void:
	s = season
	rng = s.rng
	load_all()
	cenas = Situations.new()
	cenas.setup(s, self)


func to_dict() -> Dictionary:
	return {"queue": queue, "pairs": pairs, "luz": luz, "apagao": apagao, "marcas": marcas, "recados": recados, "sumiu": sumiu, "som": som, "fumaca": fumaca, "fila": fila, "cool": _cool, "cenas": cenas.to_dict()}


func from_dict(d: Dictionary) -> void:
	for k: String in ["queue", "pairs", "luz", "marcas", "recados", "sumiu", "som", "fumaca", "fila"]:
		set(k, d.get(k, get(k)))
	apagao = float(d.get("apagao", 0.0))
	_cool = d.get("cool", {})
	cenas.from_dict(d.get("cenas", {}))


# ------------------------------------------------------------------ agenda curta

func at(t: float, k: String, d := {}) -> void:
	var e := {"abs": t, "k": k}
	e.merge(d)
	var i := queue.size()
	while i > 0 and float(queue[i - 1]["abs"]) > t:
		i -= 1
	queue.insert(i, e)


func next_abs() -> float:
	return INF if queue.is_empty() else float(queue[0]["abs"])


func step() -> void:
	var e: Dictionary = queue.pop_front()
	match str(e["k"]):
		"inicio": _begin(e)
		"fala": say(s.cast[e["id"]], e["txt"], bool(e.get("alto", false)))
		"aviso":
			if s.cast[e["id"]].in_house():
				s.cer.warn(s.cast[e["id"]], e["por"])
		"fim_grave": _grave(e)
		"segue": _follow(e)
		"escuro": _dark(str(e["sala"]))
		"sumiu": _missing()
		"recado": _note()
		"cena":
			cenas.step(e)


# ------------------------------------------------------------------ fazer

func why_not(p: RefCounted, d: Dictionary, b: int) -> String:
	## "" se dá para fazer agora; senão, o motivo em palavras.
	if not p.in_house():
		return "Você não está na casa."
	if p.busy:
		return "Agora não dá: a produção está com todo mundo reunido."
	if str(d.get("alvo", "")) == "pessoa":
		if b < 0 or b == p.id or not s.cast[b].in_house():
			return "Falta dizer com quem."
		var q: RefCounted = s.cast[b]
		if q.busy:
			return "%s está com a produção agora." % q.apelido
		if str(q.act.get("id", "")) in PRIVADO:
			return "%s está no banheiro. Espere sair." % q.apelido if q.act["id"] != "confessionario" else "%s está no confessionário." % q.apelido
	return ""


func do(p: RefCounted, id: String, opt := {}) -> String:
	## Começa uma ação livre. opt: alvo (id), txt (fala do jogador), sobre (id). Devolve "" ou o motivo de não dar.
	var d: Dictionary = by[id]
	var b := int(opt.get("alvo", -1))
	var no := why_not(p, d, b)
	if no != "":
		return no
	s._update(p)
	_free(p)
	var q: RefCounted = s.cast[b] if str(d.get("alvo", "")) == "pessoa" else null
	if q != null:
		_approach(p, q, 2.6 if d.get("longe_ok", 0) else 0.85)
	elif d.get("longe", 0):
		_away(p)
	elif d.has("vai") or d.has("sala"):
		_place(p, d)
	else:
		# onde está; se estava sentado ou deitado, levanta primeiro
		_stand(p)
	var t: float = s.now + s._trip_left(p)
	p.act = {"id": "livre", "livre": id, "nome": d["nome"], "pose": "em_pe", "ini": t, "ate": t + 0.05, "alvo": b, "indo": true}
	p.next = t + 0.06
	var e := {"id": p.id, "livre": id, "alvo": b, "txt": str(opt.get("txt", "")), "sobre": int(opt.get("sobre", -1)), "n": int(opt.get("n", 0))}
	if opt.has("man"):
		e["man"] = opt["man"]
		e["tom"] = opt["tom"]
		e["pose"] = opt["pose"]
	at(t, "inicio", e)
	return ""


func _free(p: RefCounted) -> void:
	## Larga o que estava fazendo. Conversa interrompida termina ali.
	if p.conv >= 0 and s.convs.has(p.conv):
		s.social.finish(s.convs[p.conv])
	queue = queue.filter(func(e: Dictionary) -> bool: return not (e["k"] in ["inicio", "segue"] and int(e.get("id", -1)) == p.id))
	pairs = pairs.filter(func(x: Dictionary) -> bool: return x["a"] != p.id and x["b"] != p.id)
	p.loc = s.pos_at(p)
	p.trip = {}
	s._end_act(p)


func drop(p: RefCounted) -> void:
	## O jogador mudou de ideia: para tudo onde está, inclusive o que ia fazer depois.
	fila.clear()
	s._update(p)
	_free(p)
	s.space.leave(p)


func _stand(p: RefCounted) -> void:
	if p.slot >= 0:
		var sl: Dictionary = s.space.slots[p.slot]
		if str(sl["tag"]) in SENTA and p.loc.distance_to(sl["pos"]) < 0.3:
			s._walk(p, sl["approach"], sl["room"], p.yaw)
		s.space.leave(p)


func _place(p: RefCounted, d: Dictionary) -> void:
	var best := -1
	for tag: String in d.get("vai", ["conversar"]):
		best = s._slot_for(p, tag) if not d.has("sala") else s.space.free_slot(tag, s.pos_at(p), rng, str(d["sala"]))
		if best >= 0:
			break
	if best < 0:
		_stand(p)
		return
	var sl: Dictionary = s.space.slots[best]
	var inside: bool = d.has("y") or d.get("dentro", 0) or not str(sl["tag"]) in SENTA
	s.space.take(p, best)
	s._walk(p, sl["pos"] if inside else sl["approach"], sl["room"], sl["yaw"])


func _approach(p: RefCounted, q: RefCounted, r: float) -> void:
	## Chega perto de alguém e vira de frente.
	_stand(p)
	var me: Vector3 = s.pos_at(p)
	var to: Vector3 = s.pos_at(q) if q.trip.is_empty() else q.loc
	var d := me - to
	d.y = 0.0
	if d.length() > r + 0.35 or p.room != q.room:
		var pt: Vector3 = s.spot(p, to, r, atan2(d.x, d.z) if d.length() > 0.05 else rng.randf() * TAU)
		s._walk(p, pt, q.room, atan2(to.x - pt.x, to.z - pt.z))
	else:
		p.loc = me
		p.yaw = atan2(-d.x, -d.z)


func _away(p: RefCounted) -> void:
	var best := -1
	var bv := INF
	for sl: Dictionary in s.space.by_tag.get("conversar", []):
		if s.space.occ[sl["i"]] < 0 and sl["room"] != p.room and not sl["room"] in ["C", "X", "L", "D"]:
			var v: float = s.crowd(sl["room"]) * 1.5 + p.loc.distance_to(sl["pos"]) * 0.2 + rng.randf() * 2.0
			if v < bv:
				bv = v
				best = sl["i"]
	_stand(p)
	if best >= 0:
		s._go(p, best)


# ------------------------------------------------------------------ a ação acontece

func _begin(e: Dictionary) -> void:
	var p: RefCounted = s.cast[e["id"]]
	var d: Dictionary = by[e["livre"]]
	if not p.in_house() or p.busy or p.conv >= 0 or str(p.act.get("livre", "")) != str(e["livre"]):
		return
	var q: RefCounted = s.cast[e["alvo"]] if int(e["alvo"]) >= 0 else null
	if q != null:
		if not q.in_house() or q.busy or str(q.act.get("id", "")) in PRIVADO:
			_give_up(p)
			return
		# a pessoa saiu andando: vai atrás, até cansar
		var gap: float = s.pos_at(q).distance_to(s.pos_at(p))
		var stuck: bool = int(e["n"]) >= 1 and q.trip.is_empty() and gap < 3.4      # água, cama ou móvel no meio: daqui já dá
		if gap > (3.6 if d.get("longe_ok", 0) else 1.7) and not stuck:
			if int(e["n"]) >= 5:
				_give_up(p)
				return
			e["n"] = int(e["n"]) + 1
			_approach(p, q, 2.6 if d.get("longe_ok", 0) else 0.85)
			# quem chegou antes espera o outro terminar de vir
			var t: float = s.now + maxf(s._trip_left(p), minf(s._trip_left(q), 9.0)) + 0.02
			p.act["ini"] = t
			p.act["ate"] = t + 0.05
			p.next = t + 0.06
			at(t, "inicio", e)
			return
	var dur := rng.randf_range(d["dur"][0], d["dur"][1])
	var tom := str(e.get("tom", d["tom"]))
	p.trip = {}
	p.act = {"id": "livre", "livre": d["id"], "nome": d["nome"], "pose": str(e.get("pose", d["pose"])), "ini": s.now, "ate": s.now + dur, "alvo": e["alvo"], "tom": tom}
	if d.has("y"):
		p.act["y"] = d["y"]
	if q != null:
		p.act["nome"] = "%s: %s" % [d["nome"], q.apelido]
	p.next = p.act["ate"]
	p.recent[-1000 - int(d["ix"])] = s.now
	var before := int(p.recent.get(-3000 - int(d["ix"]), 0))
	p.recent[-3000 - int(d["ix"])] = before + 1
	_cool[d["id"]] = s.now
	# o que se ouve
	var loud: bool = d.get("alto", 0)
	var fala := str(e["txt"])
	if fala == "" and d.has("fala") and not (d["fala"] as Array).is_empty():
		fala = _pick(d["fala"])
	if fala != "":
		if fala.contains("{alvo}"):
			var v: int = e["sobre"] if int(e["sobre"]) >= 0 else p.vote_target
			if v < 0 or not s.cast[v].in_house():
				v = s.social.foe(p, -1)
			fala = fala.replace("{alvo}", s.cast[v].apelido if v >= 0 else "segredo")
			e["sobre"] = v
		say(p, _gender(fala, p, q), loud)
	# quem recebe
	var ok := true
	if q != null:
		ok = _receive(p, q, d, tom, dur, before)
	# efeito em quem faz
	for k: String in d.get("emo", {}):
		p.feel(Defs.EMO.find(k), float(d["emo"][k]), "livre:" + str(d["id"]))
	if tom == "engracado":
		p.emo[12] = maxf(0.0, p.emo[12] - 0.08)
	for m: String in d.get("mundo", []):
		_world(m, p, q, ok)
	# a casa
	var info := _house(p, q, d, tom, before, ok, loud, e)
	if d.get("junta", 0):
		_gather(p, dur, d)
	if d.has("contagia"):
		_spread(p, str(d["contagia"]))
	if d.get("segue", 0) and q != null:
		at(s.now + 1.0, "segue", {"id": p.id, "alvo": q.id})
	if d.has("infra") and rng.randf() < float(d["infra"]):
		at(s.now + rng.randf_range(1.0, 3.0), "aviso", {"id": p.id, "por": d["motivo"]})
	if d.has("grave"):
		at(s.now + 1.2, "fim_grave", {"id": p.id, "alvo": e["alvo"], "g": d["grave"]})
	acted.emit(info)


func _give_up(p: RefCounted) -> void:
	p.act = {}
	p.next = s.now + 0.5
	if p.is_player:
		s.space.leave(p)


func _receive(p: RefCounted, q: RefCounted, d: Dictionary, tom: String, dur: float, before: int) -> bool:
	## A pessoa gosta ou não, responde e fica um instante naquilo.
	var r: PackedFloat32Array = q.rel[p.id]
	var asleep: bool = str(q.act.get("id", "")) in SONO
	var free: bool = q.conv < 0
	if q.conv >= 0 and s.convs.has(q.conv) and not d.get("longe_ok", 0):
		s.social.finish(s.convs[q.conv])      # atropelou a conversa dos outros
		free = true
		q.radd(p.id, Defs.AFIN, -0.01)
	var like: float = r[Defs.AFIN] * 0.7 + r[Defs.INTI] * 0.6 - r[Defs.RESS] * 0.7 - r[Defs.RIVA] * 0.3 + q.mood() * 0.2 + rng.randfn(0.0, 0.13)
	if tom == "carinhoso":
		like += r[Defs.ATRA] * 0.4 + (0.15 if q.partner == p.id else 0.0)
	elif tom == "engracado":
		like += (q.t("humor") - 0.45) * 0.6 - before * 0.03
	if asleep and tom != "agressivo":
		like -= 0.25
	var ok: bool = like > float(d.get("gosta", -9.0))
	var k := 1.0 if ok else 0.0
	for n: String in d.get("rel", {}):
		var x := float(d["rel"][n])
		var good: bool = (x > 0.0) != (n in ["ressentimento", "rivalidade", "medo"])
		q.radd(p.id, Defs.REL.find(n), x * ((0.7 + 0.6 * rng.randf()) * maxf(0.25, 1.0 - before * 0.12) if ok else (0.0 if good else 1.0)))
	for n: String in d.get("emoq", {}):
		if ok or tom in ["agressivo", "irritante"]:
			q.feel(Defs.EMO.find(n), float(d["emoq"][n]), "livre:" + str(p.id))
	if not ok:
		q.radd(p.id, Defs.AFIN, -0.035 - before * 0.004)
		q.radd(p.id, Defs.RESS, 0.03)
		q.feel(9, 0.1, "livre:" + str(p.id))
		p.feel(5, 0.08, "fora:" + str(q.id))
	elif tom == "carinhoso":
		p.needs[9] = minf(1.0, p.needs[9] + 0.15)
		q.needs[9] = minf(1.0, q.needs[9] + 0.15)
		_jealousy(p, q)
	var pool: Array = d["resp"] if ok and d.has("resp") else (cat["alvo"].get(tom, {}).get("bom" if ok else "ruim", []) as Array)
	if not pool.is_empty() and (rng.randf() < 0.75 or not ok or q.is_player == false and p.is_player):
		if not (q.is_player and not q.auto):
			at(s.now + rng.randf_range(0.5, 1.1), "fala", {"id": q.id, "txt": _gender(_pick(pool), q, p)})
	if asleep:
		_wake(q, p, false)
	if not free:
		return ok
	# os dois ficam nisso
	var hold: bool = d.has("par") or not d.get("longe_ok", 0) and not d.get("segue", 0)
	if hold and not (q.is_player and not q.auto and not d.has("par")):
		s._update(q)
		q.loc = s.pos_at(q)
		q.trip = {}
		s._end_act(q)
		_stand(q)
		if q.loc.distance_to(p.loc) > 1.35:
			q.loc = s.spot(q, p.loc, 0.85, atan2(q.loc.x - p.loc.x, q.loc.z - p.loc.z))
			q.room = p.room
		q.trip = {}
		var dd: Vector3 = p.loc - q.loc
		q.yaw = atan2(dd.x, dd.z)
		p.yaw = atan2(-dd.x, -dd.z)
		var hd: float = dur if ok else minf(dur, 0.8)
		q.act = {"id": "livre", "livre": "", "nome": "Com " + p.apelido, "pose": "em_pe" if ok else "ouvir", "ini": s.now, "ate": s.now + hd, "alvo": p.id}
		q.next = s.now + hd + 0.05
		if d.has("par") and (ok or tom == "agressivo" or str(d["par"]) in ["empurrao", "copo_na_cara", "tapa"]):
			pairs.append({"a": p.id, "b": q.id, "kind": d["par"], "t0": s.now, "t1": s.now + dur})
		elif not ok:
			p.act["ate"] = s.now + 1.0
			p.next = p.act["ate"]
	if not ok and q.t("agressividade") + q.emo[3] > 0.85 and not q.is_player:
		q.goal("confrontar", p.id, "confrontar", 0.6, s.now)
	elif ok and tom in ["engracado", "carinhoso", "generoso"] and not q.is_player:
		q.goal("papo", p.id, "papo", 0.35, s.now)
	return ok


func _jealousy(p: RefCounted, q: RefCounted) -> void:
	for z: Array in [[p, q], [q, p]]:
		var w: int = z[0].partner
		if w >= 0 and w != z[1].id and s.cast[w].in_house() and s.cast[w].room == p.room and not str(s.cast[w].act.get("id", "")) in SONO:
			s.social.jealous(s.cast[w], z[0].id, z[1].id, 0.12)


# ------------------------------------------------------------------ a casa vê

func opinion(q: RefCounted, p: RefCounted, tom: String, before := 0) -> float:
	## -1..1: como essa pessoa recebe esse tipo de coisa vindo de quem veio.
	var r: PackedFloat32Array = q.rel[p.id]
	var v: float = r[Defs.AFIN] * 0.5 - r[Defs.RESS] * 0.6 - r[Defs.RIVA] * 0.25
	match tom:
		"engracado": v += 0.12 + (q.t("humor") - 0.5) * 0.9 - q.emo[3] * 0.5 - before * 0.05
		"carinhoso": v += 0.15 + (q.t("empatia") - 0.5) * 0.4
		"generoso": v += 0.45 - (q.t("int_estrategica") - 0.5) * 0.4
		"corajoso": v += 0.05 + (q.t("risco") - 0.4) * 0.4 - (q.t("evita_conflito") - 0.5) * 0.5
		"irritante": v += -0.32 + (q.t("humor") - 0.5) * 0.6 + (q.t("paciencia") - 0.5) * 0.6 - before * 0.04 - q.emo[16] * 0.3
		"agressivo": v += -0.45 + (q.t("agressividade") - 0.5) * 0.4 - (q.t("evita_conflito") - 0.5) * 0.3
		"nojento": v += -0.28 + (q.t("humor") - 0.5) * 1.0
		"triste": v += (q.t("empatia") - 0.4) * 1.1
		"estranho": v += -0.05 + (q.t("humor") - 0.5) * 0.4 - before * 0.03
	return clampf(v + rng.randfn(0.0, 0.1), -1.0, 1.0)


func react_kind(tom: String, v: float) -> String:
	var g: Dictionary = cat["reage"].get(tom, {})
	if g.is_empty():
		return ""
	return _pick(g["bom" if v > 0.22 else ("meio" if v > -0.12 else "ruim")])


func _house(p: RefCounted, b: RefCounted, d: Dictionary, tom: String, before: int, ok: bool, loud: bool, e: Dictionary) -> Dictionary:
	var f := float(d["forca"])
	var here: Vector3 = s.pos_at(p)
	var reac := {}
	var talk: Array = []
	var seen := 0
	for o: int in s.inside:
		var q: RefCounted = s.cast[o]
		if q == p or q == b or q.busy or str(q.act.get("id", "")) in SONO or str(q.act.get("id", "")) in PRIVADO:
			continue
		var dist: float = s.pos_at(q).distance_to(here)
		if not (q.room == p.room and dist < VE) and not (loud and dist < OUVE):
			continue
		if d.get("quieto", 0) and rng.randf() > 0.25 + q.t("leitura_social") * 0.6:
			continue                       # não reparou
		var v := opinion(q, p, tom, before)
		if d.get("quieto", 0):
			v -= 0.25
		seen += 1
		var w := f * (0.5 if q.conv >= 0 else 1.0)
		if tom != "neutro":
			q.radd(p.id, Defs.AFIN, v * 0.05 * w)
			if v < -0.2:
				q.radd(p.id, Defs.RESS, -v * 0.035 * w)
				q.feel(9, -v * 0.1 * w, "livre:" + str(p.id))
			elif v > 0.2 and tom in ["engracado", "carinhoso", "generoso", "calmo"]:
				q.feel(0, v * 0.07 * w, "livre:" + str(p.id))
				q.needs[6] = minf(1.0, q.needs[6] + v * 0.05)
			if tom == "generoso":
				q.radd(p.id, Defs.RESP, 0.02 * w)
				q.radd(p.id, Defs.ADMI, 0.015 * w)
			elif tom == "agressivo":
				q.radd(p.id, Defs.MEDO, 0.04 * w)
			if f >= 0.35 and absf(v) > 0.35:
				s.social.remember(q, cat["memo"][tom], [p.id], v * 0.8, f * 0.55, "", 1.0, -1, {}, 0.1, p.room)
		if rng.randf() < 0.35 + f:
			var k := react_kind(tom, v)
			if k != "":
				reac[o] = k
		if absf(v) > 0.2 and q.conv < 0 and not (q.is_player and not q.auto):
			talk.append([absf(v) + rng.randf() * 0.4 + q.t("extroversao") * 0.3, o, v])
		if not q.is_player:
			if tom == "triste" and v > 0.15:
				q.goal("consolar", p.id, "consolar", 0.35 + v * 0.6, s.now)
			elif v < -0.4 and f >= 0.3 and rng.randf() < 0.35 + q.t("sinceridade") * 0.4:
				q.goal("criticar", p.id, "criticar", 0.3 + f * 0.4, s.now)
			elif v < -0.3 and f >= 0.3 and rng.randf() < q.t("fofoca") * 0.5:
				q.goal("falar_mal", _ear(q, p.id), "falar_mal", 0.4, s.now, p.id)
			elif v > 0.45 and f >= 0.25:
				q.goal("papo", p.id, "papo", 0.25, s.now)
	talk.sort_custom(func(x: Array, y: Array) -> bool: return x[0] > y[0])
	var said := 0
	for x: Array in talk:
		if said >= (2 if f > 0.4 else 1) or rng.randf() > 0.25 + f * 0.9:
			break
		var pool: Array = cat["comenta"].get(tom, {}).get("bom" if x[2] > 0 else "ruim", [])
		if not pool.is_empty():
			at(s.now + 0.7 + said * 1.3 + rng.randf(), "fala", {"id": x[1], "txt": _gender(_pick(pool), s.cast[x[1]], p)})
			said += 1
	if d.get("quieto", 0) and seen > 0 and not (p.is_player and not p.auto):
		at(s.now + 1.6, "fala", {"id": p.id, "txt": _pick(cat["solta"]["pego"])})
	# o que fica para o resumo do dia
	if f >= 0.12 or p.is_player and f >= 0.06:
		var who := [p.id] if b == null else [p.id, b.id]
		var man := str(e.get("man", d.get("txt", "{p}: " + str(d["nome"]).to_lower())))
		man = _gender(man, p, b).replace("{p}", p.apelido).replace("{q}", b.apelido if b != null else "")
		s.event("livre_" + tom, who, p.room, f * (0.75 + 0.25 * minf(1.0, seen / 4.0)) * (1.0 if ok else 1.15) * maxf(0.35, 1.0 - before * 0.1), {"manchete": man, "livre": d["id"], "ok": ok}, seen == 0)
	return {"quem": p.id, "alvo": b.id if b != null else -1, "id": d["id"], "tom": tom, "ok": ok, "sala": p.room, "reac": reac, "alto": loud, "susto": d.get("susto", 0), "reage": d.get("reage", "")}


func _ear(q: RefCounted, skip: int) -> int:
	## Com quem comentar: a pessoa mais próxima que não é o assunto.
	var best := -1
	var bv := -9.0
	for o: int in s.inside:
		if o != q.id and o != skip:
			var v: float = (q.rel[o] as PackedFloat32Array)[Defs.AFIN] + rng.randf() * 0.3
			if v > bv:
				bv = v
				best = o
	return best


func _gather(p: RefCounted, dur: float, d: Dictionary) -> void:
	## Chama gente: quem está à toa por perto vem e fica até o fim.
	var n := 0
	for o: int in s.inside:
		var q: RefCounted = s.cast[o]
		if n >= 7 or q == p or q.conv >= 0 or q.busy or q.is_player and not q.auto or not q.trip.is_empty():
			continue
		var a := str(q.act.get("id", ""))
		if a in SONO or a in PRIVADO or a in ["livre", "cena"]:
			continue
		var dist: float = s.pos_at(q).distance_to(s.pos_at(p))
		if dist > (16.0 if d.get("alto", 0) else 10.0) or rng.randf() > 0.38 + q.t("extroversao") * 0.4 + (q.rel[p.id] as PackedFloat32Array)[Defs.AFIN] * 0.4:
			continue
		n += 1
		s._update(q)
		s._end_act(q)
		_stand(q)
		var pt: Vector3 = s.spot(q, p.loc, 1.7 + 0.25 * (n % 3), p.yaw + (n - 4) * 0.55)
		s._walk(q, pt, p.room, atan2(p.loc.x - pt.x, p.loc.z - pt.z))
		q.act = {"id": "livre", "livre": "", "nome": "Vendo " + p.apelido, "pose": "chao" if str(d["pose"]) == "chao" else "ouvir", "ini": s.now, "ate": s.now + s._trip_left(q) + dur * rng.randf_range(0.7, 1.0), "alvo": p.id}
		q.next = q.act["ate"]
		q.needs[7] = minf(1.0, q.needs[7] + 0.1)


func _spread(p: RefCounted, kind: String) -> void:
	## Riso e palma pegam.
	for o: int in s.inside:
		var q: RefCounted = s.cast[o]
		if q == p or q.room != p.room or q.conv >= 0 or q.busy or not q.trip.is_empty() or q.is_player and not q.auto or q.slot >= 0 and str(s.space.slots[q.slot]["tag"]) in SENTA:
			continue
		if str(q.act.get("id", "")) in ["", "varanda", "livre"] and str(q.act.get("pose", "")) in ["", "ouvir", "em_pe"] and opinion(q, p, "engracado") > 0.15:
			var ate: float = maxf(s.now + 1.0, minf(float(q.act.get("ate", s.now + 3.0)), s.now + rng.randf_range(1.5, 4.0)))
			q.act = {"id": "livre", "livre": "", "nome": "Rindo com " + p.apelido if kind == "riso" else "No coro de " + p.apelido, "pose": {"riso": "rir", "palmas": "palmas"}.get(kind, "rir"), "ini": s.now, "ate": ate, "alvo": p.id}
			q.next = ate


# ------------------------------------------------------------------ ordens do jogador

func order(p: RefCounted, o: Dictionary) -> String:
	## Cumpre um comando já entendido (ver talk/command.gd). Devolve "" ou o motivo de não dar.
	match str(o["t"]):
		"livre": return do(p, o["id"], o)
		"ativ":
			if p.busy:
				return why_not(p, {}, -1)
			var a: Dictionary = Defs.db().ativ_by[o["id"]]
			if str(a["tag"]) in ["dancar", "bar", "dj"] and s.party == "":
				if o["id"] == "dj":
					return do(p, "som_alto")
				if o["id"] == "dancar":
					return do(p, "danca_so")
				return "O bar só abre em dia de festa."
			s._update(p)
			_free(p)
			if s._slot_for(p, a["tag"]) < 0:
				return "Está tudo ocupado agora. Tente daqui a pouco."
			s.do_activity(p, o["id"])
		"ir": return go(p, str(o.get("sala", "")), int(o.get("alvo", -1)))
		"dizer":
			if p.busy:
				return why_not(p, {}, -1)
			if p.conv >= 0:
				_free(p)
			speech(p, o["txt"], str(o.get("tone", "neutro")), bool(o.get("alto", false)))
		"inter":
			if p.conv >= 0 or not p.act.is_empty():
				_free(p)
			var c: Dictionary = s.player_interact(int(o["alvo"]), o["id"], {"about": o["about"]} if int(o.get("about", -1)) >= 0 else {})
			if c.is_empty():
				return "%s não pode conversar agora." % s.cast[int(o["alvo"])].apelido
			compress(c, str(o.get("txt", "")))
		"improv": return do(p, "improviso", o)
		"cuidado":
			# a produção acolhe: conversa reservada, sem plateia
			s._update(p)
			_free(p)
			p.feel(16, -0.2, "psicologa")
			p.feel(1, -0.12, "psicologa")
			p.needs[12] = minf(1.0, p.needs[12] + 0.35)
			s.do_activity(p, "confessionario")
			return str(o["txt"])
		"nada": return str(o["txt"])
	return ""


func compress(c: Dictionary, own := "") -> void:
	## Conversa do jogador não arrasta, e a primeira fala é a dele.
	c["t1"] = minf(float(c["t1"]), float(c["t0"]) + 14.0)
	if own != "" and not c["lines"].is_empty():
		c["lines"][0]["txt"] = own
	var n: int = c["lines"].size()
	for i in n:
		c["lines"][i]["t"] = float(c["t0"]) + (float(c["t1"]) - float(c["t0"])) * (i + 0.05) / n


func next_order(p: RefCounted) -> void:
	var o: Dictionary = fila.pop_front()
	var no := order(p, o)
	if no != "":
		fila.clear()
		refused.emit(no)
	if p.act.is_empty() and p.conv < 0 and not fila.is_empty():
		p.next = s.now + (2.0 if o["t"] == "dizer" else 0.1)


func go(p: RefCounted, sala: String, alvo := -1) -> String:
	if p.busy:
		return why_not(p, {}, -1)
	s._update(p)
	if alvo >= 0:
		if not s.cast[alvo].in_house():
			return "%s não está mais na casa." % s.cast[alvo].apelido
		_free(p)
		_approach(p, s.cast[alvo], 1.2)
	else:
		if sala == "C":
			return order(p, {"t": "ativ", "id": "confessionario"})
		if sala == "L" and s.lider != p.id and not (s.lider >= 0 and (s.cast[s.lider].rel[p.id] as PackedFloat32Array)[Defs.AFIN] > 0.25):
			return "O quarto é do líder, e você não foi chamado."
		_free(p)
		_stand(p)
		var sl: int = s.space.free_slot("conversar", s.space.center.get(sala, p.loc), rng, sala, 0.3)
		if sl >= 0:
			s._go(p, sl)
		elif s.space.center.has(sala):
			s._walk(p, s.space.stand_near(s.space.center[sala], 0.8, rng.randf() * TAU), sala, rng.randf() * TAU)
		else:
			return "Esse lugar está fechado agora."
	var t: float = s.now + s._trip_left(p)
	p.act = {"id": "livre", "livre": "", "nome": "Indo para " + (s.cast[alvo].apelido if alvo >= 0 else s.space.room_name(sala).to_lower()), "pose": "em_pe", "ini": s.now, "ate": t + 0.02, "alvo": alvo, "indo": true}
	p.next = t + 0.03
	return ""


# ------------------------------------------------------------------ o que muda na casa

func mark(k: String, at_pos: Vector3, sala: String, por: int) -> void:
	marcas.append({"k": k, "pos": at_pos, "sala": sala, "abs": s.now, "por": por})
	if marcas.size() > MAX_MARCAS:
		marcas.pop_front()


func _world(m: String, p: RefCounted, q: RefCounted, ok: bool) -> void:
	var k := m.get_slice(":", 0)
	var v := m.get_slice(":", 1) if m.contains(":") else ""
	match k:
		"luz": toggle_light(p.room, p.id)
		"som":
			som = {"sala": p.room, "ate": p.act["ate"]}
			for o: int in s.inside:
				if s.cast[o].room == p.room:
					s.cast[o].needs[6] = minf(1.0, s.cast[o].needs[6] + 0.08)
		"acorda":
			for o: int in s.inside:
				var z: RefCounted = s.cast[o]
				if z != p and str(z.act.get("id", "")) in SONO and z.trip.is_empty():
					var dist: float = z.loc.distance_to(p.loc)
					if dist < OUVE + 4.0 and rng.randf() < (0.95 if z.room == p.room else 0.75 - dist * 0.03):
						_wake(z, p, true)
		"susto":
			for o: int in s.inside:
				if s.cast[o].room == p.room and s.cast[o] != p:
					s.cast[o].feel(4, 0.06, "susto:" + str(p.id))
		"marca":
			var a := rng.randf() * TAU
			mark(v, s.space.stand_near(p.loc, rng.randf_range(0.45, 1.3), a), p.room, p.id)
		"sujeira": s.sujeira = clampf(s.sujeira + float(v), 0.0, 1.0)
		"comida": s.comida_pronta = clampf(s.comida_pronta + float(v), 0.0, 1.0)
		"suor": p.sweat = maxf(p.sweat, float(v))
		"molha": p.act["molha"] = 1
		"splash": p.act["splash"] = 1
		"limpa":
			s.sujeira = maxf(0.0, s.sujeira - 0.5)
			clean(p.room)
		"sumiu":
			sumiu.append({"o": v, "por": p.id, "abs": s.now})
			at(s.now + rng.randf_range(60.0, 420.0), "sumiu")
		"roupa": p.outfit = v if v != "" else "casual:%d" % rng.randi_range(1, 6)
		"recado":
			recados.append({"txt": str(p.fala) if p.fala_ate > s.now and p.is_player else "", "por": p.id, "sala": p.room, "abs": s.now})
			mark("recado", p.loc + Vector3(sin(p.yaw), 0, cos(p.yaw)) * 0.45, p.room, p.id)
			at(s.now + rng.randf_range(20.0, 200.0), "recado")
		"escuta": _eavesdrop(p)
		"abre_voto":
			var tg: int = s.social.foe(p, -1) if p.vote_target < 0 else p.vote_target
			if tg >= 0:
				var inf: int = s.social.add_info("quer_votar", p.id, tg, true, 0.7, false, [p.id], {})
				for o: int in s.inside:
					if o != p.id and s.cast[o].room == p.room:
						s.social.learn(s.cast[o], inf, 1.0, p.id)
		"acorda_alvo":
			if str(q.act.get("id", "")) in SONO:
				_wake(q, p, false)
		"alvo_piscina":
			if ok or rng.randf() < 0.6:
				var sl: int = s.space.free_slot("nadar", q.loc, rng)
				if sl >= 0:
					s.space.take(q, sl)
					s._walk(q, s.space.slots[sl]["pos"], s.space.slots[sl]["room"], s.space.slots[sl]["yaw"])
					var ate: float = s.now + s._trip_left(q) + rng.randf_range(2.0, 6.0)
					q.act = {"id": "livre", "livre": "", "nome": "Na piscina de roupa", "pose": "boiar", "ini": s.now, "ate": ate, "alvo": p.id, "molha": 1, "splash": 1}
					q.next = ate
		"alvo_molha": q.act["molha"] = 1


func toggle_light(sala: String, por: int) -> void:
	if luz.has(sala):
		luz.erase(sala)
		if s.minute() > 1320.0 or s.minute() < 420.0:
			for o: int in s.inside:
				var z: RefCounted = s.cast[o]
				if z.room == sala and str(z.act.get("id", "")) in SONO and rng.randf() < 0.5:
					_wake(z, s.cast[por], true, "claro")
		return
	luz[sala] = s.now
	at(s.now + rng.randf_range(0.8, 2.0), "escuro", {"sala": sala})


func _dark(sala: String) -> void:
	## Alguém reclama do escuro e, se tiver gente acordada, acende de novo.
	if not luz.has(sala):
		return
	var up: Array = s.inside.filter(func(o: int) -> bool: return s.cast[o].room == sala and not str(s.cast[o].act.get("id", "")) in SONO and not (s.cast[o].is_player and not s.cast[o].auto))
	if up.is_empty():
		at(s.now + 25.0, "escuro", {"sala": sala})
		return
	var q: RefCounted = s.cast[up[rng.randi() % up.size()]]
	if s.now - float(luz[sala]) < 3.0:
		say(q, _pick(cat["solta"]["escuro"]), true)
		at(s.now + rng.randf_range(2.0, 6.0), "escuro", {"sala": sala})
	else:
		luz.erase(sala)


func clean(sala: String) -> void:
	var mine := marcas.filter(func(m: Dictionary) -> bool: return m["sala"] == sala)
	marcas = marcas.filter(func(m: Dictionary) -> bool: return m["sala"] != sala)
	recados = recados.filter(func(m: Dictionary) -> bool: return m["sala"] != sala)
	if mine.is_empty():
		return
	for o: int in s.inside:
		var q: RefCounted = s.cast[o]
		if q.room == sala and str(q.act.get("id", "")) in ["limpar", "lavar_louca"] and rng.randf() < 0.5:
			at(s.now + 0.1, "fala", {"id": o, "txt": _gender(_pick(cat["solta"]["limpa"]), q, null)})
			for m: Dictionary in mine:
				if int(m["por"]) != o and s.cast[int(m["por"])].in_house() and rng.randf() < 0.4:
					q.radd(int(m["por"]), Defs.RESS, 0.03)
					q.goal("cobrar_louca", int(m["por"]), "cobrar_louca", 0.4, s.now)
			return


func _wake(q: RefCounted, by_p: RefCounted, noise: bool, kind := "acorda") -> void:
	s._update(q)
	s._end_act(q)
	q.feel(9, 0.16, "acordou:" + str(by_p.id))
	q.radd(by_p.id, Defs.AFIN, -0.03 * (1.4 - q.t("paciencia")))
	q.radd(by_p.id, Defs.RESS, 0.025 * (1.4 - q.t("paciencia")))
	if q.is_player and not q.auto:
		return
	if noise and rng.randf() < 0.4 and queue.size() < 40:
		at(s.now + rng.randf_range(0.6, 3.0), "fala", {"id": q.id, "txt": _pick(cat["solta"][kind]), "alto": true})
	q.act = {"id": "livre", "livre": "", "nome": "Acordou no susto", "pose": "deitado", "ini": s.now, "ate": s.now + rng.randf_range(2.0, 14.0), "alvo": by_p.id}
	q.next = q.act["ate"]


func _missing() -> void:
	## Deram falta. Alguém pergunta alto e desconfia; às vezes acerta.
	if sumiu.is_empty():
		return
	var x: Dictionary = sumiu.pop_front()
	var by_p: RefCounted = s.cast[int(x["por"])]
	var up: Array = s.inside.filter(func(o: int) -> bool: return o != by_p.id and not str(s.cast[o].act.get("id", "")) in SONO and s.cast[o].conv < 0 and not s.cast[o].busy and not (s.cast[o].is_player and not s.cast[o].auto))
	if up.is_empty() or not by_p.in_house():
		return
	up.sort_custom(func(a: int, b: int) -> bool: return s.cast[a].t("organizacao") - s.cast[a].needs[0] > s.cast[b].t("organizacao") - s.cast[b].needs[0])
	var q: RefCounted = s.cast[up[0]]
	say(q, _pick(cat["solta"]["sumiu"]), true)
	var guess: int = by_p.id if rng.randf() < 0.3 + q.t("leitura_social") * 0.45 else s.social.foe(q, q.id)
	if guess >= 0:
		q.radd(guess, Defs.CONF, -0.05)
		q.goal("cobrar_louca", guess, "acusar" if q.t("agressividade") > 0.6 else "cobrar_louca", 0.55, s.now)
	s.event("livre_irritante", [q.id] if guess < 0 else [q.id, guess], q.room, 0.4, {"manchete": "%s deu falta de comida e desconfia de alguém" % q.apelido if guess < 0 else "Sumiu comida, e %s olhou torto para %s" % [q.apelido, s.cast[guess].apelido]}, false)


func _note() -> void:
	if recados.is_empty():
		return
	var n: Dictionary = recados[-1]
	for o: int in s.inside:
		var q: RefCounted = s.cast[o]
		if o != int(n["por"]) and q.conv < 0 and not q.busy and not str(q.act.get("id", "")) in SONO and not (q.is_player and not q.auto) and rng.randf() < 0.3:
			say(q, _pick(cat["solta"]["recado"]), true)
			q.goal("fofocar", _ear(q, int(n["por"])), "fofocar", 0.4, s.now)
			return


func _eavesdrop(p: RefCounted) -> void:
	## Ouve a conversa mais próxima e aprende o que já se falou dessa gente.
	var best := {}
	var bd := 7.0
	for k: int in s.convs:
		var c: Dictionary = s.convs[k]
		var dist: float = s.cast[c["a"]].loc.distance_to(p.loc)
		if not p.id in c["who"] and dist < bd:
			bd = dist
			best = c
	var got := -1
	if not best.is_empty() and rng.randf() < 0.75:
		for k: int in s.infos:
			var i: Dictionary = s.infos[k]
			if not p.know.has(k) and (int(i["a"]) in best["who"] or i["b"] in best["who"]) and s.now - float(i["abs"]) < 4000.0:
				got = k
	if got >= 0:
		s.social.learn(p, got, 0.7, -1)
	if not (p.is_player and not p.auto):
		at(s.now + 2.0, "fala", {"id": p.id, "txt": _pick(cat["solta"]["ouviu" if got >= 0 else "nada"])})
	p.act["ouviu"] = got


func _follow(e: Dictionary) -> void:
	var p: RefCounted = s.cast[e["id"]]
	var q: RefCounted = s.cast[e["alvo"]]
	if not p.in_house() or not q.in_house() or p.conv >= 0 or p.busy or str(p.act.get("livre", "")) != "seguir":
		return
	if str(q.act.get("id", "")) in PRIVADO:
		s._end_act(p)
		p.next = s.now + 0.2
		return
	if s.pos_at(q).distance_to(s.pos_at(p)) > 2.2:
		_approach(p, q, 1.3)
	else:
		p.loc = s.pos_at(p)
		var d: Vector3 = s.pos_at(q) - p.loc
		p.yaw = atan2(d.x, d.z)
	at(s.now + 1.0, "segue", {"id": p.id, "alvo": q.id})


func _grave(e: Dictionary) -> void:
	var p: RefCounted = s.cast[e["id"]]
	if not p.in_house():
		return
	if e["g"] == "desiste":
		s.cer.quit(p)
	elif int(e["alvo"]) >= 0 and s.cast[int(e["alvo"])].in_house():
		var q: RefCounted = s.cast[int(e["alvo"])]
		s.event("agressao", [p.id, q.id], p.room, 1.1, {}, false)
		s.cer.assault(p, q)


# ------------------------------------------------------------------ fim

func finish(p: RefCounted, a: Dictionary, frac: float) -> void:
	## Chamado quando a ação acaba ou é largada no meio.
	pairs = pairs.filter(func(x: Dictionary) -> bool: return x["a"] != p.id and x["b"] != p.id)
	var d: Dictionary = by.get(str(a.get("livre", "")), {})
	if not d.is_empty() and not a.get("indo", false):
		for k: String in d.get("nec", {}):
			var i := Defs.NEED.find(k)
			p.needs[i] = clampf(p.needs[i] + float(d["nec"][k]) * maxf(frac, 0.3), 0.0, 1.0)
	if not som.is_empty() and s.now >= float(som["ate"]) - 0.05:
		som = {}
	if p.slot >= 0 and not (str(a.get("pose", "")) in ["relaxar", "deitado"]) and not a.has("volta"):
		s.space.leave(p)


# ------------------------------------------------------------------ falar

func say(p: RefCounted, txt: String, loud := false) -> void:
	if not p.in_house() or p.conv >= 0 or txt == "":
		return
	p.fala = txt
	p.fala_ate = s.now + 1.2 + txt.length() * 0.035
	var l := {"id": p.id, "txt": txt, "t": s.now, "alto": loud}
	lines.append(l)
	if lines.size() > 12:
		lines.pop_front()
	spoke.emit(l)


func speech(p: RefCounted, txt: String, tone: String, loud: bool) -> void:
	## O jogador fala alto para quem estiver perto, com as próprias palavras.
	say(p, txt, loud)
	var tom: String = {"raiva": "agressivo", "carinho": "carinhoso", "carinhoso": "carinhoso", "deboche": "irritante", "humor": "engracado", "brincalhao": "engracado", "triste": "triste", "firme": "corajoso", "flerte": "carinhoso"}.get(tone, "neutro")
	var reac := {}
	var n := 0
	for o: int in s.inside:
		var q: RefCounted = s.cast[o]
		var dist: float = s.pos_at(q).distance_to(s.pos_at(p))
		if q == p or q.busy or str(q.act.get("id", "")) in SONO or dist > (OUVE if loud else 5.0) or not loud and q.room != p.room:
			continue
		var v := opinion(q, p, tom)
		q.radd(p.id, Defs.AFIN, v * 0.012)
		var k := react_kind(tom, v)
		if k != "" and rng.randf() < 0.6:
			reac[o] = k
		if n < 2 and q.conv < 0 and rng.randf() < 0.55:
			var pool: Array = cat["comenta"].get(tom, {}).get("bom" if v > 0 else "ruim", ["Hum.", "É mesmo?", "Pois é.", "Falou."])
			at(s.now + 1.2 + n * 1.4, "fala", {"id": o, "txt": _gender(_pick(pool), q, p)})
			n += 1
	acted.emit({"quem": p.id, "alvo": -1, "id": "falar", "tom": tom, "ok": true, "sala": p.room, "reac": reac, "alto": loud, "susto": 0, "reage": ""})


# ------------------------------------------------------------------ por conta própria

func flags(p: RefCounted) -> Dictionary:
	var m: float = s.minute()
	var w: Dictionary = s.weather()
	return {"triste": p.emo[1] > 0.3 or p.emo[11] > 0.5, "tenso": p.emo[16] > 0.45 or p.emo[2] > 0.45, "bravo": p.emo[3] > 0.32, "noite": m > 1260.0 or m < 300.0, "manha": m > 390.0 and m < 600.0,
		"festa": s.party != "", "bebado": p.drunk > 0.4, "calor": m > 600.0 and m < 1050.0 and float(w["nuvem"]) < 0.5, "chuva": float(w["chuva"]) > 0.3, "voto": s.vote_heat > 0.6}


func spontaneous(p: RefCounted) -> bool:
	## De vez em quando a pessoa faz alguma coisa que não estava na rotina. O que é depende de quem ela é e de como está.
	if p.busy or p.conv >= 0 or p.needs[2] < 0.1:
		return false
	var ch: float = 0.05 + p.t("extroversao") * 0.07 + p.t("impulsividade") * 0.05 + p.drunk * 0.08 + p.emo[12] * 0.08 + p.emo[16] * 0.03
	if rng.randf() > ch * float(s.cfg.get("espontaneo", 1.0)):
		return false
	var fl := flags(p)
	var quiet: bool = s.minute() > 60.0 and s.minute() < 480.0 and s.party == ""
	var opts: Array = []
	var tot := 0.0
	for d: Dictionary in cat["acoes"]:
		var w := float(d.get("npc", 0.0))
		if w <= 0.0:
			continue
		var any := not d.has("se")
		for c: String in d.get("se", []):
			any = any or fl[c]
		if not any or d.has("sala") and fl["chuva"] and not "chuva" in d.get("se", []):
			continue
		var k := 1.0
		for t: String in d.get("tr", {}):
			k += float(d["tr"][t]) * (p.t(t) - 0.45) * 2.2
		if k <= 0.05:
			continue
		w *= k * k * (1.6 if d.has("se") else 1.0)
		if quiet and d.get("alto", 0):
			w *= 0.05
		var ago: float = s.now - float(p.recent.get(-1000 - int(d["ix"]), -99999.0))
		w *= 1.0 - 0.95 * exp(-ago / 2200.0)
		w *= 1.0 - 0.85 * exp(-(s.now - float(_cool.get(d["id"], -99999.0))) / 400.0)
		var b := -1
		if str(d.get("alvo", "")) == "pessoa":
			b = _target(p, d)
			if b < 0:
				continue
		tot += w
		opts.append([tot, d["id"], b])
	if tot <= 0.0:
		return false
	var x := rng.randf() * tot
	for o: Array in opts:
		if x <= o[0]:
			return do(p, o[1], {"alvo": o[2]}) == ""
	return false


func _target(p: RefCounted, d: Dictionary) -> int:
	var best := -1
	var bv := 0.12
	for o: int in s.inside:
		var q: RefCounted = s.cast[o]
		if o == p.id or q.room != p.room or q.busy or q.conv >= 0 or not q.trip.is_empty() or str(q.act.get("id", "")) in PRIVADO:
			continue
		var asleep: bool = str(q.act.get("id", "")) in SONO
		if asleep != bool(d.get("dorme", 0)) and not (asleep and d["id"] == "assustar"):
			continue
		var r: PackedFloat32Array = p.rel[o]
		var v := rng.randf() * 0.25
		match str(d["tom"]):
			"agressivo": v += r[Defs.RESS] * 0.9 + r[Defs.RIVA] * 0.5 - 0.3
			"irritante": v += r[Defs.RESS] * 0.5 + r[Defs.INTI] * 0.3
			"carinhoso": v += r[Defs.AFIN] * 0.6 + r[Defs.INTI] * 0.5 + r[Defs.ATRA] * 0.4 - 0.3 - float(d.get("gosta", 0.0)) * 0.5
			"estranho": v += r[Defs.CIUM] + r[Defs.ATRA] * 0.6 - 0.3
			_: v += r[Defs.AFIN] * 0.5 + r[Defs.INTI] * 0.3 - r[Defs.MEDO] * 0.3
		if v > bv:
			bv = v
			best = o
	return best


# ------------------------------------------------------------------ texto

func _pick(l: Array) -> String:
	return str(l[s.trng.randi() % l.size()])


static func _gender(t: String, p: RefCounted, q: RefCounted) -> String:
	## [o|a] segue quem fala ou faz; <o|a> segue a outra pessoa.
	for z: Array in [["[", "]", p], ["<", ">", q]]:
		var i := t.find(z[0])
		while i >= 0:
			var j := t.find(z[1], i)
			if j < 0:
				break
			var o := t.substr(i + 1, j - i - 1)
			var fem: bool = z[2] != null and z[2].sexo == "f"
			t = t.left(i) + (o.get_slice("|", 1) if fem else o.get_slice("|", 0)) + t.substr(j + 1)
			i = t.find(z[0])
	return t
