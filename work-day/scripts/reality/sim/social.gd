extends RefCounted
## Cognição social: escolher com quem e o que fazer, interpretar o que o outro faz, lembrar, fofocar, mentir.
## s é a temporada (season.gd). Ninguém lê a cabeça do outro: cada decisão usa só rel/know/belief de quem decide.

const Defs = preload("res://scripts/reality/sim/defs.gd")
const CastGen = preload("res://scripts/reality/sim/cast_gen.gd")
const HM = preload("res://scripts/reality/sim/housemate.gd")

## Leituras possíveis de um gesto, com os efeitos: [ganho do bom, ganho do ruim, relação extra (dele com quem fez), emoção extra]
const READ := {
	"carinho": [1.25, 0.8, {}, {}], "tatica": [0.35, 1.0, {"credibilidade": -0.02, "respeito": -0.005}, {"desconfianca": 0.06}],
	"falsidade": [0.0, 1.2, {"credibilidade": -0.04, "ressentimento": 0.03, "confianca": -0.03}, {"desconfianca": 0.12}],
	"interesse": [1.1, 0.8, {"atracao": 0.015}, {"entusiasmo": 0.05}], "graca": [1.3, 0.6, {}, {}], "deboche": [0.2, 1.4, {"ressentimento": 0.03}, {"raiva": 0.08}],
	"coragem": [1.2, 0.6, {"respeito": 0.03, "admiracao": 0.015}, {}], "arrogancia": [0.6, 1.35, {"respeito": -0.03}, {"raiva": 0.06}],
	"verdade": [1.3, 0.7, {"credibilidade": 0.02}, {"culpa": 0.1}], "perseguicao": [0.4, 1.4, {"medo": 0.03, "ressentimento": 0.03}, {"medo": 0.08}],
	"brincadeira": [0.7, 0.6, {}, {}], "carencia": [0.7, 1.0, {"respeito": -0.015}, {}], "confianca": [1.25, 0.8, {"confianca": 0.015}, {}],
	"manipulacao": [0.15, 1.2, {"credibilidade": -0.05, "confianca": -0.03}, {"desconfianca": 0.14}], "parceria": [1.2, 0.8, {"interesse": 0.02}, {}],
	"desespero": [0.6, 1.0, {"respeito": -0.02}, {}]}

var _season: WeakRef
var s: RefCounted:
	get: return _season.get_ref()
var rng: RandomNumberGenerator
var db: RefCounted
var hearts := preload("res://scripts/reality/sim/hearts.gd").new()


func setup(season: RefCounted) -> void:
	_season = weakref(season)
	rng = s.rng
	db = Defs.db()
	hearts.setup(season)


# ------------------------------------------------------------------ contexto e utilidade

func context(a: RefCounted, b: RefCounted) -> Dictionary:
	var r: PackedFloat32Array = a.rel[b.id]
	var h: float = fmod(s.now, 1440.0) / 60.0
	var c := {"festa": 1.0 if s.party != "" and a.room == "F" else 0.0, "manha": 1.0 if h > 6.5 and h < 11.0 else 0.0, "noite": 1.0 if h > 20 or h < 4 else 0.0, "bebado": a.drunk,
		"refeicao": 1.0 if (h > 11 and h < 14) or (h > 18 and h < 21) else 0.0, "comprometido": 0.75 * (0.4 + a.t("consistencia_moral")) if a.taken or (a.partner >= 0 and a.partner != b.id) else 0.0,
		"casal": 1.0 if a.partner == b.id else 0.0, "beijaram": 1.0 if a.kissed.has(b.id) else 0.0, "alvo_triste": maxf(0.0, b.emo[1] + b.emo[10] * 0.4 - 0.22) if a.room == b.room or a.partner == b.id else 0.0,
		"vitoria_dele": 1.0 if s.now - float(s.last_win.get(b.id, -9999)) < 180 else 0.0, "perto_voto": s.vote_heat, "pode_votar": 1.0 if s.can_vote(a) else 0.0,
		"mesma_alianca": 1.0 if a.ally >= 0 and a.ally == b.ally else 0.0, "sem_alianca": 1.0 if a.ally < 0 else 0.0, "alvo_lider": 1.0 if s.lider == b.id else 0.0,
		"em_grupo": 1.0 if a.ally >= 0 and a.ally != b.ally else 0.0, "casa_suja": s.sujeira, "ress_dele": estimate_ress(a, b), "tem_novidade": 0.0, "sabe_perigo": 0.0, "sabe_voto_contra": 0.0,
		"tem_desafeto": 0.0, "defende": 0.0, "mesmo_alvo": 0.0, "gosta_do_alvo": 0.0, "sobrio": 1.0 if a.drunk < 0.45 and b.drunk < 0.45 else 0.0}
	if c.comprometido == 0.0:
		for id: int in a.kissed:
			if id != b.id and s.cast[id].in_house() and bond(a.id, id).get("exclusivo", false):
				c.comprometido = 0.4 + a.t("consistencia_moral")
				break
	if a.memv.has(b.id):
		c["sabe_voto_contra"] = 1.0
	var d := foe(a, b.id)
	if d >= 0:
		c["tem_desafeto"] = (a.rel[d] as PackedFloat32Array)[Defs.RESS] + (a.rel[d] as PackedFloat32Array)[Defs.RIVA] * 0.5
	if not a.know.is_empty():
		var n := news_for(a, b)
		c["tem_novidade"] = n[1]
		c["sabe_perigo"] = 1.0 if n[2] >= 0 else 0.0
		c["_info"] = n[0]
		c["_perigo"] = n[2]
	if not a.mem.is_empty() and a.t("lealdade") > 0.45:
		var lm: Dictionary = a.mem[-1]
		if lm["tipo"] in ["fofoca", "briga", "roda_verdade", "exclusao"] and int(lm["d"].get("sobre", -1)) >= 0 and lm["d"]["sobre"] != b.id and (a.rel[lm["d"]["sobre"]] as PackedFloat32Array)[Defs.AFIN] > 0.4:
			c["defende"] = 0.8
	if a.vote_target >= 0 and a.vote_target != b.id:
		c["mesmo_alvo"] = 1.0 if a.belief_vote.get(b.id, -1) == a.vote_target else 0.0
		c["gosta_do_alvo"] = 0.8 if a.ally >= 0 and a.ally == b.ally and s.cast[a.vote_target].ally == a.ally else 0.0
	return c


func estimate_ress(a: RefCounted, b: RefCounted) -> float:
	## O quanto a acha que b está magoado: pelos conflitos que os dois tiveram, não pela verdade.
	return clampf((a.rel[b.id] as PackedFloat32Array)[Defs.CONFL] * 0.9 + a.emo[6] * 0.2, 0.0, 1.0)


func foe(a: RefCounted, skip: int) -> int:
	var best := -1
	var bv := 0.12
	for o: int in s.inside:
		if o == a.id or o == skip:
			continue
		var r: PackedFloat32Array = a.rel[o]
		var v := r[Defs.RESS] + r[Defs.RIVA] * 0.6 - r[Defs.AFIN] * 0.4
		if v > bv:
			bv = v
			best = o
	return best


func news_for(a: RefCounted, b: RefCounted) -> Array:
	## [informação mais interessante para contar, interesse, perigo que b corre]
	var bi := -1
	var bv := 0.0
	var danger := -1
	for k: int in a.know:
		var i: Dictionary = s.infos.get(k, {})
		if i.is_empty() or i["a"] == b.id or i["b"] == b.id and i["a"] == a.id:
			continue
		if a.know[k].get("estado") == "recua" or a.know[k].c < 0.25: continue
		if a.told.has(k * 64 + b.id):
			continue
		var age: float = (s.now - float(i["abs"])) / 1440.0
		if age > 9.0:
			continue
		var v := float(i["sal"]) * exp(-age * 0.35)
		if i["b"] == b.id:
			v *= 1.7
			if i["tipo"] in ["quer_votar", "falou_mal"] and age < 4.0:
				danger = k
		if i["seg"]:
			v *= 1.25 - a.t("guarda_segredo") * 1.3
		if v > bv:
			bv = v
			bi = k
	return [bi, clampf(bv, 0.0, 1.0), danger]


func vec(a: RefCounted, b: RefCounted, c: Dictionary) -> PackedFloat32Array:
	var v := PackedFloat32Array(a.emo)
	v.append_array(a.rel[b.id])
	for x: float in a.needs:
		v.append(1.0 - x)
	for k: String in Defs.CTX:
		v.append(float(c[k]))
	return v


func dot(ix: PackedInt32Array, w: PackedFloat32Array, v: PackedFloat32Array) -> float:
	var x := 0.0
	for i in ix.size():
		x += v[ix[i]] * w[i]
	return x


func want(d: Dictionary, a: RefCounted, v: PackedFloat32Array) -> float:
	return a.ut[d["ix"]] + dot(d["util_i"], d["util_w"], v)


func welcome(d: Dictionary, b: RefCounted, v: PackedFloat32Array) -> float:
	return b.rt[d["ix"]] + dot(d["rec_i"], d["rec_w"], v)


func allowed(d: Dictionary, v: PackedFloat32Array) -> bool:
	for q: Array in d["cond_c"]:
		if (v[q[0]] > q[2]) != q[1]:
			return false
	if d["cat"] == "romance" and v[Defs.F_REL + Defs.ATRA] <= 0.0 and d["id"] not in ["cena_ciume", "chamar_dancar", "terminar", "encerrar_acordo"]:
		return false
	return true


func available(b: RefCounted) -> bool:
	if b.act.get("indo", false) or b.is_player and not b.auto and not s.acts.fila.is_empty():
		return false             # está indo fazer uma coisa: ninguém puxa pelo braço no caminho
	if b.act.has("dupla") and s.now < b.act.juntos + 6.0: return false
	return b.status == "casa" and b.conv < 0 and (b.trip.is_empty() or s.now >= float(b.trip["t1"]) - 0.5) and not (b.act.get("id", "") in ["dormir", "cochilar", "banho", "banheiro", "confessionario", "cena", "protetor", "toalha"]) and not b.busy


func pick_target(a: RefCounted) -> Array:
	## Até 3 pessoas com quem vale interagir agora: [id, vontade]
	var out: Array = []
	for o: int in s.inside:
		if o == a.id:
			continue
		var b: RefCounted = s.cast[o]
		if not available(b) or s.bonds.apart(a, o):
			continue
		var r: PackedFloat32Array = a.rel[o]
		var v = r[Defs.AFIN] * 0.7 + r[Defs.INTI] * 0.45 + r[Defs.ATRA] * 0.55 * (0.5 + a.t("romantismo")) + r[Defs.LEAL] * 0.3 + r[Defs.INTE] * 0.25
		v += (r[Defs.RESS] + r[Defs.RIVA] * 0.5) * (0.85 - a.t("evita_conflito")) * (0.35 + a.emo[3] * 1.6)
		v += 0.5 if a.partner == o else 0.0
		v += 0.3 if b.room == a.room else -0.1 - a.loc.distance_to(b.loc) * 0.008
		v += rng.randf() * 0.4
		var tk: float = a.today.get(o, 0.0)
		v -= tk * 0.0022
		for g: Dictionary in a.goals:
			if g["alvo"] == o:
				v += (0.86 if g.tipo == "reparar" else 0.35) * float(g["w"])
		if a.is_player == false and b.is_player and b.act.is_empty():
			v += 0.05
		out.append([o, v])
	out.sort_custom(func(x: Array, y: Array) -> bool: return x[1] > y[1])
	return out.slice(0, 2)


const Garden := preload("res://scripts/reality/sim/garden.gd")
const Studio = preload("res://scripts/reality/sim/production.gd")
const CONTACT := ["nos_dois", "danca_lenta", "carinho", "sussurrar_desejo", "exclusividade", "combinar_limites", "dia_seguinte", "flertar", "beijar", "assumir_casal", "ficar_agarrado", "beijo_longo", "amasso", "noite_juntos", "dividir_coberta", "massagem", "banho_espuma"]
const CHOICES := ["propor_alianca", "combinar_voto", "chamar_dancar", "abracar"]


func bond(a: int, b: int) -> Dictionary:
	var key := "vinculo_%d_%d" % [mini(a, b), maxi(a, b)]
	return s.flags.get(key, {})


func _bond_update(a: int, b: int, changes: Dictionary) -> void:
	var key := "vinculo_%d_%d" % [mini(a, b), maxi(a, b)]
	var state := bond(a, b)
	state.merge(changes, true)
	s.flags[key] = state


func reserved(id: String) -> bool:
	return id in ["nos_dois", "encerrar_acordo", "combinar_limites", "dia_seguinte", "sussurrar_desejo", "exclusividade", "noite_juntos"]


func withdraw(p: RefCounted) -> bool:
	if p.conv < 0 or not s.convs.has(p.conv): return false
	var c: Dictionary = s.convs[p.conv]
	if c.inter not in CONTACT or p.id not in [c.a, c.b]: return false
	var other: int = c.a if p.id == c.b else c.b
	p.limits[other] = s.now + 1440.0
	c["cancelled"] = true
	finish(c)
	return true


func restricted(a: RefCounted, b: RefCounted, d: Dictionary) -> bool:
	var id: String = d.id
	if id == "dar_comida" and s.comida_pronta < 0.06: return true
	if id not in ["encerrar_acordo", "terminar", "apartar"] and s.bonds.apart(a, b.id): return true
	if d["adulto"] and (not s.cfg.get("adulto", true) or mini(a.idade, b.idade) < 22): return true
	if id == "encerrar_acordo": return not bond(a.id, b.id).get("exclusivo", false)
	if id not in CONTACT:
		return false
	if id == "nos_dois": return false
	if d.cat == "romance" and hearts.has_limit(a, b): return true
	if id == "assumir_casal" and (a.partner >= 0 or b.partner >= 0): return true
	if id in ["assumir_casal", "amasso", "noite_juntos"] and a.affairs.get(b.id, {}).get("fase") == "novo": return true
	if s.now < maxf(a.limits.get(b.id, -1.0), b.limits.get(a.id, -1.0)) or maxf(a.drunk, b.drunk) >= 0.45:
		return true
	if d.cat == "romance" and id not in ["combinar_limites", "dia_seguinte"]:
		if not CastGen.can_attract(a, b) or not CastGen.can_attract(b, a): return true
	if id == "danca_lenta" and s.party == "": return true
	if id in ["combinar_limites", "exclusividade", "dia_seguinte", "noite_juntos", "amasso"]:
		var state := bond(a.id, b.id)
		if id == "dia_seguinte":
			var elapsed: float = s.now - state.get("noite", -9999.0)
			return not state.get("pendente", false) or elapsed < 180.0 or elapsed > 2160.0
		if id == "exclusividade" and s.now < float(state.get("encerrado", -1.0)): return true
		if id == "exclusividade" and (state.get("exclusivo", false) or a.partner not in [-1, b.id] or b.partner not in [-1, a.id]): return true
		if id == "combinar_limites" and s.now < float(state.get("devagar", -14400.0)) + 2880.0 and not a.is_player: return true
		if id in ["noite_juntos", "amasso", "combinar_limites"] and s.now < float(state.get("devagar", -1.0)): return true
		if id == "noite_juntos":
			if maxf(a.drunk, b.drunk) > 0.05 or not a.kissed.has(b.id) or not b.kissed.has(a.id): return true
			if minf(a.rel[b.id][Defs.INTI], b.rel[a.id][Defs.INTI]) < 0.42: return true
			if minf(a.rel[b.id][Defs.ATRA], b.rel[a.id][Defs.ATRA]) < 0.35: return true
			if maxf(a.emo[1], b.emo[1]) > 0.58 or maxf(a.emo[3], b.emo[3]) > 0.48: return true
			if s.now - float(state.get("noite", -9999.0)) < 960.0: return true
	return b.emo[3] > 0.7 or b.emo[1] > 0.8


func boundary(a: RefCounted, b: RefCounted, id: String) -> void:
	var ix := int(db.inter_by[id]["ix"])
	a.recent[ix * 64 + b.id] = s.now
	if id in CONTACT:
		b.limits[a.id] = s.now + 1440.0
		a.goals = a.goals.filter(func(g: Dictionary) -> bool: return g["tipo"] != "romance" or g["alvo"] != b.id)
		remember(a, "fora", [a.id, b.id], -0.15, 0.35, "", 1.0, -1, {"inter": id}, 0.1, a.room)


func best_interaction(a: RefCounted) -> Dictionary:
	## Melhor interação social possível agora. {def, b, u, ctx, alts}
	var best := {}
	var bu := -9.0
	var tops: Array = []
	var base: PackedFloat32Array = db.i_base
	var mx: PackedFloat32Array = db.i_max
	var iix: Array = db.i_ix
	var iw: Array = db.i_w
	var cond: Array = db.i_cond
	var ut: PackedFloat32Array = a.ut
	var n := base.size()
	for tg: Array in pick_target(a):
		var b: RefCounted = s.cast[tg[0]]
		var c := context(a, b)
		var v := vec(a, b, c)
		var gm := {}
		for g: Dictionary in a.goals:
			if g["alvo"] == b.id or g["com"] == b.id:
				if g.tipo == "reparar" and a.outreach.get(b.id, {}).get("ate", -1) <= s.now: continue
				gm[g["inter"]] = maxf(float(gm.get(g["inter"], 0.0)), float(g["w"]) * 0.75)
		var full: bool = s.crowd(a.room) > 6
		var lift := float(tg[1]) * 0.28
		for ix in n:
			# corta cedo quem não alcança a melhor opção já achada
			var u: float = base[ix] + ut[ix] * 0.62 + lift + 0.22
			if u + mx[ix] < bu and gm.is_empty():
				continue
			var okc := true
			for q: Array in cond[ix]:
				if (v[q[0]] > q[2]) != q[1]:
					okc = false
					break
			if not okc:
				continue
			var d: Dictionary = db.inter[ix]
			if restricted(a, b, d) or d["adulto"] and not s.cfg.get("adulto", true):
				continue
			if b.is_player and not b.auto and (d["id"] in CONTACT or d["id"] in CHOICES or d.id in ["pedir_desculpa", "reconciliar"]) and (s.cruise or s.now - float(a.recent.get(ix * 64 + b.id, -9999.0)) < 720.0):
				continue
			if d["cat"] == "romance" and not allowed(d, v) or d["id"] == "contar_segredo" and a.told.has(-64 - b.id):
				continue
			var ii: PackedInt32Array = iix[ix]
			var ww: PackedFloat32Array = iw[ix]
			var x := 0.0
			for i in ii.size():
				x += v[ii[i]] * ww[i]
			u += x * 0.62 - 0.22 + rng.randf() * 0.22
			if u < bu and gm.is_empty():
				continue
			var ago: float = s.now - float(a.recent.get(ix * 64 + b.id, -9999.0))
			if ago < 2880.0:
				u -= (0.9 if d["cat"] in ["conflito", "romance", "estrategia"] else 0.55) * exp(-ago / 700.0)
			ago = s.now - float(a.recent.get(ix * 64 + 63, -9999.0))
			if ago < 600.0:
				u -= 0.3 * exp(-ago / 200.0)
			if gm.has(d["id"]):
				u += gm[d["id"]]
			if full and d["priv"] > 0.6:
				u -= 0.12
			if u > bu:
				bu = u
				best = {"def": d, "b": b.id, "u": u, "ctx": c}
			if s.debug:
				tops.append([snappedf(u, 0.01), d["id"], b.apelido])
	if s.debug and not best.is_empty():
		tops.sort_custom(func(x: Array, y: Array) -> bool: return x[0] > y[0])
		best["alts"] = tops.slice(0, 4)
	return best


# ------------------------------------------------------------------ conversa

func start(a: RefCounted, b: RefCounted, d: Dictionary, c: Dictionary = {}, opt: Dictionary = {}) -> Dictionary:
	if d.id == "nos_dois" and not opt.has("afetos"): return {}
	## Começa uma interação. O resultado é decidido agora e aplicado quando ela termina.
	if c.is_empty():
		c = context(a, b)
	var topic := str(opt.get("topic", ""))
	if topic == "" and not (d["topics"] as Array).is_empty():
		topic = d["topics"][rng.randi() % d["topics"].size()]
	var about := int(opt.get("about", -1))
	var info := int(opt.get("info", -1))
	match str(d["sobre"]):
		"info": info = int(c.get("_info", -1)) if info < 0 else info
		"perigo": info = int(c.get("_perigo", -1)) if info < 0 else info
		"alvo": about = a.vote_target if about < 0 else about
		"desafeto", "terceiro": about = foe(a, b.id) if about < 0 else about
		"amigo": about = _friend(a, b.id) if about < 0 else about
	if about == b.id:
		about = -1
	if d["id"] == "mentir" and about < 0:
		about = _any_other(a, b)
	if restricted(a, b, d):
		a.next = s.now + 3.0
		return {}
	var pending: Dictionary = b.ties.get(a.id, {})
	var repair: bool = d.id in ["pedir_desculpa", "reconciliar"] and pending.get("fase") == "magoa" and pending.ate > s.now
	if repair and b.is_player and not b.auto and not opt.has("ok"):
		s.ask("convite", "%s quer fazer as pazes. Como você se sente depois de tudo que aconteceu?" % a.apelido,
			[{"id": 1, "txt": "Dar uma segunda chance"}, {"id": 0, "txt": "Pedir um dia de espaço"}],
			{"de": a.id, "inter": d.id, "sobre": -1, "reparo": true})
		return {}
	if b.is_player and not b.auto and not opt.has("ok") and (d["id"] in CONTACT or d["id"] in CHOICES):
		var target: String = " em " + s.cast[about].apelido if d["id"] == "combinar_voto" and about >= 0 else ""
		s.ask("convite", "%s fez um convite. Você aceita?\n%s%s" % [a.apelido, d["nome"], target],
			[{"id": 1, "txt": "Aceitar"}, {"id": 0, "txt": "Recusar"}], {"de": a.id, "inter": d["id"], "sobre": about})
		return {}
	var styles: Array = Studio.config()["tons"]
	var preferred := 0
	if d["priv"] > 0.55 or a.t("guarda_segredo") + a.emo[14] > 1.0: preferred = 2
	elif a.t("humor") + float(c["festa"]) * 0.25 > 0.58 and d["cat"] not in ["conflito", "emocional"]: preferred = 1
	var style: Dictionary = styles[clampi(int(opt.get("estilo", preferred)), 0, styles.size() - 1)]
	var privado: bool = float(d["priv"]) > 0.55 or style["id"] == "reservado"
	if repair or d["id"] == "noite_juntos" or (d.id in s.bonds.HELP and a.outreach.get(b.id, {}).get("fase") == "prova"):
		privado = true
	var dur = rng.randf_range(d["dur"][0], d["dur"][1]) * (0.75 + 0.5 * a.t("extroversao"))
	if privado: dur *= 1.15
	var arrive: float = s.now
	var conv := {"id": s.next_id(), "a": a.id, "b": b.id, "who": [a.id, b.id], "inter": d["id"], "topic": topic, "about": about, "info": info, "t0": arrive, "t1": arrive + dur,
		"room": a.room, "priv": privado, "estilo": style["id"], "ok": true, "read": "", "lines": [], "done": false, "tone": d["tom"], "form": "", "ctx_f": float(c["festa"])}
	if opt.has("afetos"):
		conv.afetos = opt.afetos
		dur = 11.8
	if opt.has("encontro"):
		conv.encontro = opt.encontro
		conv.marco = "encontro"
		conv.priv = false
		privado = false
		dur = 5.7 if conv.encontro.falas.size() == 2 else 7.8
	if opt.has("versao"):
		conv.versao = opt.versao
		conv.marco = "versao"
		conv.info = -1
		conv.about = -1
		dur = clampf(dur, 9.6, 13.0)
	if not (d["variantes"] as Array).is_empty():
		conv["form"] = d["variantes"][rng.randi() % d["variantes"].size()]
	# aceitação de quem recebe
	if opt.has("ok"):
		conv["ok"] = bool(opt["ok"])
	else:
		var cb := context(b, a)
		if about >= 0:
			cb["gosta_do_alvo"] = maxf(0.0, (b.rel[about] as PackedFloat32Array)[Defs.AFIN]) + (0.4 if b.ally >= 0 and s.cast[about].ally == b.ally else 0.0)
			cb["mesmo_alvo"] = 1.0 if b.vote_target == about else 0.0
		var ac = 0.12 + welcome(d, b, vec(b, a, cb)) + rng.randfn(0.0, 0.16) + (a.t("carisma") - 0.5) * 0.35 + (a.t("persuasao") - 0.5) * (0.4 if d["cat"] == "estrategia" else 0.1)
		if d["cat"] == "romance" and d["id"] in ["flertar", "beijar", "assumir_casal", "beijo_longo", "amasso", "noite_juntos"]:
			if (b.rel[a.id] as PackedFloat32Array)[Defs.ATRA] < 0.2:
				ac = -1.0          # sem atração não tem clima
			else:
				ac -= 0.35 if d["id"] != "noite_juntos" else 0.95
			if d["id"] in ["noite_juntos", "amasso"] and (a.drunk >= 0.45 or b.drunk >= 0.45):
				ac = -1.0          # quem bebeu demais não decide isso
		match style["id"]:
			"sincero": ac += (b.t("sinceridade") - 0.5) * 0.18 - b.emo[3] * 0.08
			"leve": ac += (a.t("humor") + b.t("humor") - 1.0) * 0.2 - (b.emo[1] + b.emo[3]) * 0.22
			"reservado": ac += (b.t("guarda_segredo") - 0.5) * 0.14 - b.emo[14] * 0.15
		if repair:
			ac += 0.18 * b.t("perdao") - 0.18 * pending.quedas - 0.14 * b.emo[3]
		conv["ok"] = ac > 0.18
	if d["id"] in ["sussurrar_desejo", "danca_lenta", "carinho", "exclusividade", "beijar", "beijo_longo", "amasso", "noite_juntos", "assumir_casal", "ficar_agarrado"] and not b.is_player:
		if (b.rel[a.id] as PackedFloat32Array)[Defs.ATRA] < 0.2 or (not a.is_player and (a.rel[b.id] as PackedFloat32Array)[Defs.ATRA] < 0.2):
			conv["ok"] = false
	if not conv["ok"] and d["id"] in CONTACT and not conv.has("afetos"):
		boundary(a, b, d["id"])
	var place: Dictionary
	if conv["ok"] and d["id"] == "noite_juntos":
		place = s.place_bed(a, b)
	elif conv["ok"] and d["id"] == "banho_espuma":
		place = s.place_bath(a, b)
	elif conv.ok and d.id in ["beijar", "beijo_longo", "carinho"] and mini(a.idade, b.idade) >= 22:
		var kind := str(opt.get("jardim", ""))
		if not opt.has("jardim"):
			kind = Garden.near(s, b)
			if kind == "": kind = Garden.near(s, a)
		place = Garden.meet(s, a, b, kind)
		if place.is_empty(): place = s.place_pair(a, b, privado)
		else: conv.local = kind
	else:
		place = s.place_pair(a, b, privado)
	conv["t0"] = place["t"]
	conv["t1"] = float(place["t"]) + dur
	conv["room"] = place["room"]
	conv["clima"] = s.bonds.climate(a, b, d)
	if conv.has("afetos"):
		conv.clima = ("reparo" if conv.afetos.tema in ["voto", "ciume", "recomeco"] else "carinho") if conv.ok else "cautela"
	if conv.has("encontro"):
		conv.clima = s.encounters.bank[conv.encontro.tipo].tom if conv.ok else "cautela"
	if conv.has("versao"):
		conv.clima = "tensao" if conv.versao.resposta in ["nega", "recua"] else "cautela"
	if d["id"] in ["jogar_bebida", "empurrar"]:
		conv["ok"] = false
	conv["read"] = str(opt.get("read", interpret(b, a, d, c)))
	a.recent[int(d["ix"]) * 64 + b.id] = s.now
	a.recent[int(d["ix"]) * 64 + 63] = s.now
	if not conv.has("encontro") and not privado and d["cat"] in ["convivio", "humor"] and dur > 6:
		for o: int in s.inside:
			if conv["who"].size() >= 6:
				break
			var q: RefCounted = s.cast[o]
			if o == a.id or o == b.id or q.room != conv["room"] or s.bonds.apart(a, o) or s.bonds.apart(b, o) or not available(q) or q.is_player:
				continue
			if rng.randf() < 0.12 + q.t("extroversao") * 0.3 + (q.rel[a.id] as PackedFloat32Array)[Defs.AFIN] * 0.3 - (q.rel[b.id] as PackedFloat32Array)[Defs.RESS] * 0.5:
				conv["who"].append(o)
	for o: int in conv["who"]:
		var q: RefCounted = s.cast[o]
		q.conv = conv["id"]
		q.next = conv["t1"] + 0.01 + rng.randf() * 2.0
		if o != a.id and o != b.id:
			s.join_circle(q, conv, place)
	s.convs[conv["id"]] = conv
	s.queue_end(conv)
	if s.text_on:
		s.script_conv(conv, d)
	return conv


func _friend(a: RefCounted, skip: int) -> int:
	var best := -1
	var bv := 0.25
	for o: int in s.inside:
		if o != a.id and o != skip:
			var v: float = (a.rel[o] as PackedFloat32Array)[Defs.AFIN] + (a.rel[o] as PackedFloat32Array)[Defs.LEAL] * 0.5
			if v > bv:
				bv = v
				best = o
	return best


func _any_other(a: RefCounted, b: RefCounted) -> int:
	var l: Array = s.inside.filter(func(o: int) -> bool: return o != a.id and o != b.id)
	return -1 if l.is_empty() else l[rng.randi() % l.size()]


func interpret(b: RefCounted, a: RefCounted, d: Dictionary, c: Dictionary) -> String:
	## b lê o gesto de a: depende da relação, do temperamento, do humor e do momento do jogo.
	var r: PackedFloat32Array = b.rel[a.id]
	var susp = b.emo[14] + (0.5 - r[Defs.CRED]) + (0.45 - r[Defs.CONF]) * 0.5 + (b.t("leitura_social") - 0.5) * (0.6 if a.t("honestidade") < 0.45 else -0.3)
	var warm := r[Defs.AFIN] + r[Defs.INTI] * 0.5
	var heat: float = s.vote_heat
	var o := {}
	match str(d["interp"]):
		"amigavel", "carinho":
			o = {"carinho": 0.75 + warm, "tatica": susp * 0.9 + heat * 0.25 + b.t("int_estrategica") * 0.3 - warm * 0.3, "falsidade": susp * 0.9 + r[Defs.RESS] * 1.1 - warm * 0.6}
			if r[Defs.ATRA] > 0.2:
				o["interesse"] = r[Defs.ATRA] * 1.1 + float(c.get("festa", 0.0)) * 0.2 + b.t("vaidade") * 0.2
		"humor": o = {"graca": 0.7 + warm + b.t("humor") * 0.4, "deboche": r[Defs.RESS] * 1.3 + b.t("inseguranca") * 0.6 + b.t("orgulho") * 0.3 - warm * 0.5 + b.emo[3] * 0.6}
		"conflito": o = {"coragem": 0.2 + b.t("sinceridade") * 0.5 + r[Defs.RESP] * 0.5, "arrogancia": 0.25 + b.t("orgulho") * 0.5 + r[Defs.RESS] * 0.7, "verdade": b.t("reconhece_erro") * 0.7 + warm * 0.4 + b.emo[6], "perseguicao": b.t("inseguranca") * 0.7 + r[Defs.MEDO] + r[Defs.CONFL] * 0.6}
		"romance": o = {"interesse": 0.4 + r[Defs.ATRA] * 1.4, "brincadeira": 0.35 + b.t("humor") * 0.4, "carencia": 0.4 - r[Defs.ATRA] * 0.6 + (1.0 - r[Defs.RESP]) * 0.3, "tatica": susp * 0.6 + heat * 0.15}
		"intimo": o = {"confianca": 0.7 + warm + b.t("empatia") * 0.4, "carencia": 0.35 - b.t("empatia") * 0.3 - warm * 0.3, "manipulacao": susp * 0.9 + heat * 0.2}
		"estrategia": o = {"parceria": 0.5 + warm * 0.6 + r[Defs.LEAL] * 0.7 + r[Defs.INTE] * 0.4, "manipulacao": susp * 1.1 + b.t("int_estrategica") * 0.25, "desespero": heat * 0.25 + (0.4 - r[Defs.RESP]) * 0.5}
		_: o = {"carinho": 1.0}
	var tot := 0.0
	for k: String in o:
		o[k] = exp(3.2 * float(o[k]))
		tot += o[k]
	var x := rng.randf() * tot
	for k: String in o:
		x -= o[k]
		if x <= 0.0:
			return k
	return o.keys()[0]


func finish(conv: Dictionary) -> void:
	## Aplica as consequências: relações, emoções, memórias, informações, testemunhas.
	conv["done"] = true
	s.convs.erase(conv["id"])
	var a: RefCounted = s.cast[conv["a"]]
	var b: RefCounted = s.cast[conv["b"]]
	for o: int in conv["who"]:
		var q: RefCounted = s.cast[o]
		if q.conv == conv["id"]:
			q.conv = -1
	if not a.in_house() or not b.in_house():
		return
	if conv.get("cancelled", false) or ((conv.has("versao") or conv.has("encontro") or conv.inter in CONTACT or reserved(conv.inter)) and s.now + 0.001 < float(conv.t1)):
		for q: RefCounted in [a, b]:
			if not q.trip.is_empty():
				q.loc = s.pos_at(q)
				q.trip = {}
				if s.space.layout != null:
					q.loc = s.space.layout.cell_pos(s.space.layout.free_cell_near(s.space.layout.to_cell(q.loc)))
					q.room = s.space.layout.room_at(q.loc)
			if conv.inter == "banho_espuma":
				q.outfit = s.Routine.wardrobe(s, q)
				s.Routine.Presentation.review(s, q)
			if q.act.is_empty(): s.space.leave(q)
			q.next = s.now + 1.0
		return
	var d: Dictionary = db.inter_by[conv["inter"]]
	var ok: bool = conv["ok"]
	if conv.has("versao") or conv.has("encontro") or conv.has("afetos"):
		if conv.has("versao"): s.accounts.apply(conv, a, b)
		for p: RefCounted in [a, b]:
			p.st.conversas += 1
			p.st.min_conversa += conv.t1 - conv.t0
			p.needs[7] = minf(1.0, p.needs[7] + (0.13 if conv.has("versao") else 0.035 if ok else 0.0))
			var o: int = b.id if p.id == a.id else a.id
			p.today[o] = p.today.get(o, 0.0) + conv.t1 - conv.t0
			p.talked[o] = p.talked.get(o, 0.0) + conv.t1 - conv.t0
		if conv.has("afetos"):
			hearts.finish(conv, a, b)
			s.event("conversa", [a.id, b.id], conv.room, 0.32, {"inter": conv.inter, "reservado": true}, true)
			return
		_consequences(conv, d, a, b, ok)
		if conv.has("encontro"): s.encounters.finish(conv, a, b)
		return
	if conv.has("estilo") and not d["cat"] == "conflito":
		for style: Dictionary in Studio.config()["tons"]:
			if style["id"] != conv["estilo"]: continue
			a.needs[3] = maxf(0.0, a.needs[3] - float(style["custo"]))
			if ok and not conv["read"] in ["falsidade", "deboche", "manipulacao"]:
				b.radd(a.id, Defs.AFIN, style["afinidade"])
				b.radd(a.id, Defs.CONF, style["confianca"])
			elif not ok and style["id"] == "leve" and b.emo[1] > 0.3:
				b.feel(9, 0.08, "deboche")
	var rd: Array = READ[conv["read"]]
	var e: Dictionary = d["ok_c"] if ok else d["no_c"]
	var gain := (0.7 + 0.5 * rng.randf()) * 0.8
	var gpos := gain * float(rd[0]) * (0.6 + 0.8 * (b.rel[a.id] as PackedFloat32Array)[Defs.COMP])
	var gneg := gain * float(rd[1])
	if d.id in s.bonds.SORRY and (a.ties.has(b.id) or b.ties.has(a.id)):
		gain *= 0.35
		gpos *= 0.35
	for x: Array in e["ab"]:
		a.radd(b.id, x[0], float(x[1]) * gain * (0.6 + 0.8 * (a.rel[b.id] as PackedFloat32Array)[Defs.COMP] if x[1] > 0 and x[0] in [0, 1, 4] else 1.0))
	for x: Array in e["ba"]:
		var bad: bool = (x[1] < 0) != (x[0] in [Defs.RESS, Defs.RIVA, Defs.CONFL, Defs.MEDO])
		b.radd(a.id, x[0], float(x[1]) * (gneg if bad else gpos))
	var why := str(d["id"]) + ":" + str(b.id)
	for x: Array in e["ea"]:
		a.feel(x[0], float(x[1]) * gain, why)
	why = str(d["id"]) + ":" + str(a.id)
	for x: Array in e["eb"]:
		b.feel(x[0], float(x[1]) * gain, why)
	for k: String in rd[2]:
		b.radd(a.id, db.rix[k], float(rd[2][k]) * gain)
	for k: String in rd[3]:
		b.feel(db.eix[k], float(rd[3][k]) * gain, why)
	var mins: float = conv["t1"] - conv["t0"]
	for o: int in conv["who"]:
		var q: RefCounted = s.cast[o]
		q.st["conversas"] += 1
		q.st["min_conversa"] += mins
		q.needs[7] = minf(1.0, q.needs[7] + 0.12 + mins * 0.012)
		q.needs[6] = minf(1.0, q.needs[6] + 0.03 + mins * 0.003)
		for o2: int in conv["who"]:
			if o2 != o:
				q.today[o2] = float(q.today.get(o2, 0.0)) + mins
				q.talked[o2] = float(q.talked.get(o2, 0.0)) + mins
	if conv["who"].size() > 2 and ok:
		for o: int in conv["who"].slice(2):
			for o2: int in [a.id, b.id]:
				s.cast[o].radd(o2, Defs.AFIN, 0.008)
				s.cast[o2].radd(o, Defs.AFIN, 0.006)
	if d["pair"] in ["abraco", "consolar", "beijo", "maos_dadas", "beijo_longo", "agarrado"] and ok:
		a.needs[9] = minf(1.0, a.needs[9] + 0.35)
		b.needs[9] = minf(1.0, b.needs[9] + 0.35)
	if d["cat"] == "emocional" and ok:
		a.needs[12] = minf(1.0, a.needs[12] + 0.15)
	s.bonds.resolve(conv)
	var ev := _consequences(conv, d, a, b, ok)
	if d.cat == "romance": hearts.public_step(conv, a, b)
	# memória dos dois
	var f := float(d["forca"]) * (1.0 if ok else 1.1)
	if f >= 0.12:
		var val := _valence(e["ba"], e["eb"])
		var md := {"estilo": conv.get("estilo", ""), "topico": conv["topic"], "forma": conv["form"], "ok": ok, "sobre": conv["about"]}
		remember(b, ev["tipo"], [a.id, b.id], val * float(rd[0] if val > 0 else rd[1]), f, conv["read"], 1.0, -1, md, float(d["priv"]) * 0.5, conv["room"])
		remember(a, ev["tipo"], [a.id, b.id], _valence(e["ab"], e["ea"]), f * 0.85, "", 1.0, -1, md, float(d["priv"]) * 0.5, conv["room"])
	if not reserved(d.id): _witness(conv, d, ev, a, b, ok)
	if id_hit(d):
		s.cer.assault(a, b)
	if d["id"] == "banho_espuma":
		for o: int in conv["who"]:
			var q: RefCounted = s.cast[o]
			if q.outfit == "banho":
				q.outfit = s.Routine.wardrobe(s, q)
				s.Routine.Presentation.review(s, q)
				q.needs[4] = 1.0
				q.sweat = 0.0
				q.needs[6] = minf(1.0, q.needs[6] + 0.25)
	if d["id"] == "noite_juntos" and ok:
		a.night_with = b.id
		b.night_with = a.id
		for q: RefCounted in [a, b]:
			if q.in_house() and q.slot >= 0 and str(s.space.slots[q.slot]["tag"]).begins_with("dormir") and not (q.is_player and not q.auto and not s.cruise):
				s.do_activity(q, "dormir", q.slot)
	if d["cat"] == "conflito" and not ok and float(d["forca"]) >= 0.75 and not conv.get("separado", false):
		_break_up(conv, d, a, b)


func _valence(rl: Array, em: Array) -> float:
	var v := 0.0
	for x: Array in rl:
		v += float(x[1]) * (-1.0 if x[0] in [Defs.RESS, Defs.RIVA, Defs.CONFL, Defs.MEDO, Defs.CIUM] else 1.0) * 4.0
	for x: Array in em:
		v += float(x[1]) * (-1.0 if x[0] in [1, 2, 3, 4, 5, 6, 9, 10, 14, 16] else 1.0)
	return clampf(v, -1.0, 1.0)


func _consequences(conv: Dictionary, d: Dictionary, a: RefCounted, b: RefCounted, ok: bool) -> Dictionary:
	var ty := str(d["ev"])
	var id := str(d["id"])
	var about := int(conv["about"])
	var x := {"estilo": conv.get("estilo", ""), "topico": conv["topic"], "forma": conv["form"], "ok": ok, "sobre": about, "leitura": conv["read"], "inter": id}
	if reserved(id): x["reservado"] = true
	if conv.has("marco"): x["marco"] = conv.marco
	if conv.has("clima"): x["clima"] = conv.clima
	if d.has("dialogo") and not ok: ty = "conversa"
	if s.text_on and not conv["lines"].is_empty() and not reserved(id) and id != "banho_espuma":
		x["palco"] = []
		for id2: int in conv["who"]:
			var person: RefCounted = s.cast[id2]
			x["palco"].append({"id": id2, "pos": person.loc, "yaw": person.yaw, "emotion": person.emotion(), "outfit": person.outfit, "slot": person.slot})
		x["trecho"] = conv["lines"].filter(func(l: Dictionary) -> bool: return l["t"] <= s.now).slice(0, 5)
	if conv.has("encontro"):
		var e: Dictionary = conv.encontro
		x.atividade = e.tipo
		x.programa = s.encounters.bank[e.tipo].nome.to_lower()
		x.fala = e.falas[0]
		x.retorno = e.adiado
		x.lembranca = e.lembrar
		x.resposta = e.resposta
		var label := "recordou" if e.lembrar else "retomou" if e.adiado else "convidou"
		s.freq[label] = int(s.freq.get(label, 0)) + 1
		return s.event("conversa", [a.id, b.id], conv.room, 0.42 if e.lembrar else 0.24, x, false)
	if conv.has("versao"):
		x["resposta"] = conv.versao.resposta
		x["acao"] = conv.versao.acao
		x["fala"] = conv.versao.falas[1]
		s.freq["versao"] = int(s.freq.get("versao", 0)) + 1
		var force := 0.78 if x.resposta in ["recua", "confirma", "nega"] else 0.4
		return s.event("conversa", [a.id, b.id], conv.room, force, x, true)
	var ra: PackedFloat32Array = a.rel[b.id]
	var rb: PackedFloat32Array = b.rel[a.id]
	match id:
		"combinar_limites":
			if ok: _bond_update(a.id, b.id, {"devagar": s.now + 1440.0})
		"exclusividade":
			if ok: _bond_update(a.id, b.id, {"exclusivo": true, "quebrou": []})
		"encerrar_acordo":
			_bond_update(a.id, b.id, {"exclusivo": false, "quebrou": [], "encerrado": s.now + 2880.0})
		"dia_seguinte":
			_bond_update(a.id, b.id, {"pendente": false, "conversaram": ok})
		"beijo_longo", "amasso":
			if not ok:
				ty = "conversa"
			else:
				a.kissed[b.id] = int(a.kissed.get(b.id, 0)) + 1
				b.kissed[a.id] = int(b.kissed.get(a.id, 0)) + 1
				a.st["beijos"] += 1
				b.st["beijos"] += 1
				add_info("beijo", a.id, b.id, true, 0.6, false, [a.id, b.id])
		"noite_juntos":
			if not ok:
				ty = "conversa"          # dizer não aqui é normal e não vira cena
			else:
				for q: RefCounted in [a, b]:
					q.needs[9] = 1.0
					q.needs[12] = minf(1.0, q.needs[12] + 0.35)
					if q.taken:
						q.feel(6, 0.5, "noite_juntos")
					if q.partner >= 0 and q.partner != a.id and q.partner != b.id:
						x["traicao"] = true
				_bond_update(a.id, b.id, {"noite": s.now, "pendente": true})
				x["primeira"] = int(s.worn.get("noite" + str(mini(a.id, b.id) * 64 + maxi(a.id, b.id)), 0)) == 0
				s.worn["noite" + str(mini(a.id, b.id) * 64 + maxi(a.id, b.id))] = 1
				var gos := add_info("noite", a.id, b.id, true, 0.95, false, [a.id, b.id])
				# quem dorme no mesmo quarto percebe
				for o: int in s.inside:
					var q: RefCounted = s.cast[o]
					if o != a.id and o != b.id and q.room == conv["room"] and rng.randf() < 0.75:
						learn(q, gos, 0.8, -1)
		"jogar_bebida":
			b.sweat = 1.0
			a.drunk = maxf(0.0, a.drunk - 0.05)
			if rng.randf() < 0.35:
				s.cer.warn(a, "jogou bebida")
		"apartar":
			b.next = s.now + 6.0
			if s.rng.randf() < 0.6:
				s.send_away(b)
		"flertar", "beijar", "assumir_casal":
			if not ok:
				ty = "fora"
			elif id == "beijar":
				a.kissed[b.id] = int(a.kissed.get(b.id, 0)) + 1
				b.kissed[a.id] = int(b.kissed.get(a.id, 0)) + 1
				a.st["beijos"] += 1
				b.st["beijos"] += 1
				x["primeiro"] = int(a.kissed[b.id]) == 1
				add_info("beijo", a.id, b.id, true, 0.75, false, [a.id, b.id])
				for q: RefCounted in [a, b]:
					if q.partner >= 0 and q.partner != a.id and q.partner != b.id:
						x["traicao"] = true
					elif q.taken:
						q.feel(6, 0.35, "beijo")
			elif id == "assumir_casal":
				a.partner = b.id
				b.partner = a.id
		"terminar", "cena_ciume":
			if id == "terminar":
				_bond_update(a.id, b.id, {"exclusivo": false, "pendente": false})
				if a.partner == b.id: a.partner = -1
				if b.partner == a.id: b.partner = -1
		"propor_alianca":
			if not ok or not s.strat.ally(a, b):
				ty = "conversa"
		"romper_alianca":
			s.strat.leave_ally(a, "rompeu com " + b.apelido)
		"prometer_protecao", "declarar_lealdade":
			if ok:
				a.promises.append({"a": b.id, "tipo": "protecao", "abs": s.now})
				add_info("promessa", a.id, b.id, true, 0.3, true, [a.id, b.id])
		"combinar_voto":
			if about < 0:
				ty = "conversa"
			else:
				x["alvo"] = about
				b.belief_vote[a.id] = about
				add_info("quer_votar", a.id, about, true, 0.8, true, [a.id, b.id])
				if ok:
					a.promises.append({"a": b.id, "tipo": "voto", "alvo": about, "abs": s.now})
					b.promises.append({"a": a.id, "tipo": "voto", "alvo": about, "abs": s.now})
					a.belief_vote[b.id] = about
					var resist = (b.rel[about] as PackedFloat32Array)[Defs.AFIN] * 0.8 + b.t("autoconfianca") * 0.2 - rb[Defs.LEAL] * 0.5 - rb[Defs.RESP] * 0.2
					if resist < 0.25:
						b.vote_target = about
						b.vote_why = "combinado com " + a.apelido
				else:
					ty = "conversa"
		"falar_estrategia":
			if about >= 0:
				b.belief_vote[a.id] = about
				if rng.randf() < 0.6:
					add_info("quer_votar", a.id, about, true, 0.55, true, [a.id, b.id])
				if ok and b.vote_target < 0 and (b.rel[about] as PackedFloat32Array)[Defs.AFIN] < 0.15:
					b.vote_target = about
					b.vote_why = "papo com " + a.apelido
		"sondar":
			if ok and b.vote_target >= 0 and b.t("honestidade") + rb[Defs.CONF] > 0.8:
				a.belief_vote[b.id] = b.vote_target
				learn(a, add_info("quer_votar", b.id, b.vote_target, true, 0.6, true, [b.id]), 0.8, b.id)
		"falar_mal":
			if about >= 0:
				add_info("falou_mal", a.id, about, true, 0.6, false, [a.id, b.id])
				if ok:
					b.radd(about, Defs.AFIN, -0.03 * (0.5 + rb[Defs.CRED]))
					b.radd(about, Defs.CRED, -0.015)
		"criticar", "acusar", "provocar":
			pass
		"mentir":
			ty = "mentira"
			a.st["mentiras"] += 1
			if about >= 0:
				x["sobre"] = about
				var kind := "quer_votar" if s.vote_heat > 0.3 else "falou_mal"
				var inf: int = add_info(kind, about, b.id, false, 0.75, true, [])
				s.infos[inf]["autor"] = a.id
				if ok:
					learn(b, inf, 0.55 + rb[Defs.CRED] * 0.35, a.id)
				else:
					remember(b, "mentira", [a.id, b.id], -0.5, 0.5, "manipulacao", 0.8, -1, {"sobre": about}, 0.7, conv["room"])
		"fofocar", "avisar", "confissao_bebada":
			var k := int(conv["info"])
			if k >= 0 and s.infos.has(k):
				a.told[k * 64 + b.id] = true
				var inf: Dictionary = s.infos[k]
				x["info"] = k
				x["sobre"] = inf["a"]
				var c0 := float(a.know.get(k, {"c": 0.6})["c"])
				# telefone sem fio: às vezes a história chega diferente
				if rng.randf() < 0.1 + (1.0 - a.t("honestidade")) * 0.12 and inf["tipo"] in ["falou_mal", "quer_votar"]:
					var alt: int = add_info(inf["tipo"], inf["a"], _any_other(a, s.cast[inf["a"]]), false, 0.5, false, [])
					if s.infos[alt]["b"] != inf["a"]:
						k = alt
						x["distorcida"] = true
				if ok:
					learn(b, k, c0 * (0.5 + rb[Defs.CRED] * 0.5), a.id)
				if inf["seg"] and inf["tipo"] == "segredo" and inf["a"] != a.id and s.cast[inf["a"]].in_house():
					x["vazou"] = true
			elif id == "confissao_bebada":
				learn(b, secret_of(a), 1.0, a.id)
		"contar_segredo":
			a.told[-64 - b.id] = true
			if ok:
				learn(b, secret_of(a), 1.0, a.id)
		"questionar_voto":
			a.memv.erase(b.id)
			if ok and not b.st["votos_dados"].is_empty() and b.st["votos_dados"][-1][1] == a.id:
				var evidence := add_info("votou", b.id, a.id, true, 0.7, false, [b.id])
				learn(a, evidence, 1.0, b.id)
		"pedir_desculpa", "reconciliar", "perdoar":
			if ok:
				a.st["pazes"] += 1
				b.st["pazes"] += 1
		"defender":
			if about >= 0:
				b.radd(about, Defs.AFIN, 0.02 if ok else 0.0)
				learn(s.cast[about], add_info("defendeu", a.id, about, true, 0.45, false, [a.id, b.id]), 0.7, -1) if rng.randf() < 0.25 and s.cast[about].in_house() else null
		"cozinhar_junto":
			s.comida_pronta = minf(1.0, s.comida_pronta + 0.6)
		"cobrar_louca":
			if ok:
				s.sujeira = maxf(0.0, s.sujeira - 0.15)
	if ok and id in ["beijar", "beijo_longo", "amasso", "noite_juntos", "exclusividade"]:
		for p: RefCounted in [a, b]:
			for other: int in s.inside:
				if other in [a.id, b.id] or not bond(p.id, other).get("exclusivo", false): continue
				var broken: Array = bond(p.id, other).get("quebrou", [])
				if p.id in broken: continue
				broken.append(p.id)
				_bond_update(p.id, other, {"quebrou": broken})
				p.feel(6, 0.32 * p.t("consistencia_moral"), "exclusividade")
				p.st["promessas_quebradas"] += 1
	if id in ["confrontar", "discutir_alto", "acusar", "questionar_voto", "tirar_satisfacao"]:
		_expose_lies(a, b)
	for who: RefCounted in [a, b]:
		if not who.goals.is_empty():
			who.goals = who.goals.filter(func(g: Dictionary) -> bool: return not (g["alvo"] in [a.id, b.id] and g["inter"] == id and (not g.has("plano") or g["plano"].size() == 1 or not ok)))
			s.strat.planner.revise(who, s)
	if ty in ["briga", "acusacao", "provocacao"] and d["cat"] == "conflito":
		a.st["conflitos"] += 1
		b.st["conflitos"] += 1
		if not ok:
			add_info("briga", a.id, b.id, true, 0.55, false, [a.id, b.id])
	if ok and ra[Defs.INTI] < 0.2 and b.emo[1] > 0.5 and rng.randf() < 0.15 and d["cat"] == "emocional":
		s.event("choro", [b.id, a.id], conv["room"], 0.45, {}, conv["priv"])
	s.freq[id] = int(s.freq.get(id, 0)) + 1
	var worn := 1.0
	if id in ["beijar", "ficar_agarrado", "abracar", "desabafar", "declarar_lealdade", "prometer_protecao", "saudade_junto", "beijo_longo", "amasso", "noite_juntos", "dividir_coberta"]:
		var hk := id + str(mini(a.id, b.id) * 64 + maxi(a.id, b.id))     # o que se repete no casal ou na dupla deixa de ser notícia
		worn = maxf(0.3, 1.0 / (1.0 + float(s.worn.get(hk, 0)) * 0.45))
		s.worn[hk] = int(s.worn.get(hk, 0)) + 1
	var strength := float(d["forca"])
	if conv.has("marco"):
		strength = maxf(strength, 0.76 if conv.marco == "reparo" else 0.48)
	return s.event(ty, [a.id, b.id], conv["room"], worn * strength * (0.8 + 0.4 * rng.randf()) * (1.15 if not ok and d["cat"] == "conflito" else 1.0), x, conv["priv"], conv["who"])


func _expose_lies(a: RefCounted, b: RefCounted) -> void:
	## Cara a cara, uma mentira plantada pode cair.
	for k: int in a.know.keys():
		var i: Dictionary = s.infos.get(k, {})
		if i.is_empty() or i["ok"] or i["a"] != b.id or not i.has("autor") or i["autor"] == a.id or i.autor != a.know[k].f:
			continue
		var liar: RefCounted = s.cast[i["autor"]]
		if rng.randf() < 0.25 + (a.rel[b.id] as PackedFloat32Array)[Defs.CRED] * 0.4 + a.t("leitura_social") * 0.25:
			a.know.erase(k)
			a.radd(b.id, Defs.RESS, -0.15)
			for q: RefCounted in [a, b]:
				if liar.in_house():
					q.radd(liar.id, Defs.CRED, -0.35)
					q.radd(liar.id, Defs.CONF, -0.25)
					q.radd(liar.id, Defs.RESS, 0.22)
					q.radd(liar.id, Defs.RIVA, 0.1)
					q.feel(3, 0.25, "mentira:" + str(liar.id))
					remember(q, "mentira_descoberta", [liar.id, q.id], -0.8, 0.85, "falsidade", 1.0, -1, {}, 0.9, a.room)
			if liar.in_house():
				liar.feel(5, 0.3, "mentira_descoberta")
				s.event("mentira_descoberta", [liar.id, a.id, b.id], a.room, 0.85, {}, false)
			return


func _witness(conv: Dictionary, d: Dictionary, ev: Dictionary, a: RefCounted, b: RefCounted, ok: bool) -> void:
	var loud := float(d["forca"]) * (1.5 if d["cat"] == "conflito" and not ok else 1.0)
	for o: int in s.inside:
		if o in conv["who"]:
			continue
		var q: RefCounted = s.cast[o]
		if q.act.get("id", "") == "dormir":
			continue
		var near: bool = q.room == conv["room"]
		if not near or q.loc.distance_to(a.loc) > (9.0 if loud > 0.85 else 5.0):
			continue
		if conv["priv"]:
			if not s.can_hear(q, conv) or rng.randf() > 0.07 + q.t("fofoca") * 0.1 + q.t("leitura_social") * 0.05:
				continue
			for k: int in [conv["info"]]:
				if k >= 0:
					learn(q, k, 0.55, -1)
			if d["id"] == "combinar_voto" and conv["about"] >= 0:
				learn(q, add_info("quer_votar", a.id, conv["about"], true, 0.8, true, [a.id, b.id]), 0.75, -1)
			continue
		if loud < 0.3:
			continue
		var side: float = (q.rel[a.id] as PackedFloat32Array)[Defs.AFIN] - (q.rel[b.id] as PackedFloat32Array)[Defs.AFIN]
		match str(d["cat"]):
			"conflito":
				if not ok:
					var lo = b.id if side > 0 else a.id        # contra quem fica
					q.radd(lo, Defs.AFIN, -0.03 * absf(side) - 0.004)
					q.radd(lo, Defs.RESS, 0.05 * absf(side))
					if q.t("evita_conflito") > 0.55:
						q.radd(a.id, Defs.AFIN, -0.025)
						q.feel(16, 0.08, "briga:" + str(a.id))
					elif q.t("sinceridade") + q.t("risco") > 1.1:
						q.radd(a.id, Defs.ADMI, 0.02)
			"romance":
				for z: Array in [[a.id, b.id], [b.id, a.id]]:
					var at: float = (q.rel[z[0]] as PackedFloat32Array)[Defs.ATRA]
					if ok and (at > 0.4 or q.partner == z[0]):
						jealous(q, z[0], z[1], 0.35 if q.partner == z[0] else 0.15)
			"humor":
				if ok:
					q.radd(a.id, Defs.AFIN, 0.008)
					q.feel(0, 0.03)
		if loud >= 0.4:
			remember(q, ev["tipo"], [a.id, b.id], -0.2 if d["cat"] == "conflito" else 0.1, loud * 0.5, "", 0.9, -1, {"ok": ok}, 0.2, conv["room"])


static func id_hit(d: Dictionary) -> bool:
	return d["id"] == "empurrar"


func _break_up(conv: Dictionary, d: Dictionary, a: RefCounted, b: RefCounted) -> void:
	## Briga feia mexe com a sala: alguém entra no meio, alguém vai embora, alguém vai atrás de quem apanhou na discussão.
	if not a.in_house() or not b.in_house():
		return
	var best: RefCounted = null
	var bv := 0.62 - (0.35 if float(d["forca"]) > 0.9 else 0.0)
	for o: int in s.inside:
		var q: RefCounted = s.cast[o]
		if o == a.id or o == b.id or q.room != conv["room"] or not available(q) or q.is_player and not q.auto:
			continue
		var close := maxf((q.rel[a.id] as PackedFloat32Array)[Defs.AFIN], (q.rel[b.id] as PackedFloat32Array)[Defs.AFIN])
		var v: float = q.t("empatia") * 0.5 + q.t("lideranca") * 0.55 + close * 0.6 - q.t("medo_rejeicao") * 0.15 - (q.t("evita_conflito") - 0.5) * 0.5 + rng.randf() * 0.3
		if v > bv:
			if best != null and best.t("evita_conflito") > 0.6:
				s.send_away(best)
			bv = v
			best = q
		elif q.t("evita_conflito") > 0.62 and rng.randf() < 0.5:
			s.send_away(q)               # não aguenta ficar perto
		elif q.t("fofoca") > 0.55:
			q.needs[6] = minf(1.0, q.needs[6] + 0.15)     # assiste de camarote
	if best == null:
		return
	# segura quem está mais fora de si, ou o amigo
	var hot := a if a.emo[3] + (best.rel[a.id] as PackedFloat32Array)[Defs.AFIN] * 0.4 >= b.emo[3] + (best.rel[b.id] as PackedFloat32Array)[Defs.AFIN] * 0.4 else b
	if available(hot) and not (hot.is_player and not hot.auto):
		start(best, hot, db.inter_by["apartar"], {}, {"about": b.id if hot == a else a.id})
	# e o consolo vem depois, de outra pessoa
	var hurt := b if hot == a else a
	for o: int in s.inside:
		var q: RefCounted = s.cast[o]
		if q != best and q != a and q != b and (q.rel[hurt.id] as PackedFloat32Array)[Defs.AFIN] > 0.35 and q.t("empatia") > 0.5:
			q.goal("consolar", hurt.id, "consolar", 0.9, s.now)
			q.next = minf(q.next, s.now + rng.randf_range(2.0, 12.0))
			break


func jealous(q: RefCounted, who: int, rival: int, amt: float, heard := false) -> void:
	hearts.notice(q, who, "ouvi" if heard else "vi", rival)
	amt *= 0.4 + q.t("ciume") * 1.2
	q.radd(who, Defs.CIUM, amt)
	q.radd(rival, Defs.RESS, amt * 0.45)
	q.radd(rival, Defs.RIVA, amt * 0.4)
	q.feel(1, amt * 0.6, "ciume:" + str(rival))
	q.feel(3, amt * 0.5, "ciume:" + str(rival))


# ------------------------------------------------------------------ informação e memória

func add_info(tipo: String, a: int, b: int, verdade: bool, sal: float, seg: bool, quem: Array, d := {}) -> int:
	# a mesma notícia recente não vira outra
	for k: int in s.info_recent:
		var i: Dictionary = s.infos.get(k, {})
		if tipo != "votou" and not i.is_empty() and i["tipo"] == tipo and i["a"] == a and i["b"] == b and i["ok"] == verdade and s.now - float(i["abs"]) < 2880.0:
			i["abs"] = s.now
			for o: int in quem:
				if not s.cast[o].know.has(k):
					s.cast[o].know[k] = {"c": 1.0, "f": -1, "abs": s.now}
			return k
	var id: int = s.next_id()
	s.infos[id] = {"id": id, "tipo": tipo, "a": a, "b": b, "abs": s.now, "ok": verdade, "sal": sal, "seg": seg, "d": d}
	s.info_recent.append(id)
	if s.info_recent.size() > 60:
		s.info_recent.pop_front()
	for o: int in quem:
		s.cast[o].know[id] = {"c": 1.0, "f": -1, "abs": s.now}
	return id


func secret_of(a: RefCounted) -> int:
	for k: int in s.infos:
		if s.infos[k]["tipo"] == "segredo" and s.infos[k]["a"] == a.id:
			return k
	return add_info("segredo", a.id, -1, true, 0.85, true, [a.id], {"txt": a.bio.get("segredo", "")})


func learn(h: RefCounted, k: int, cert: float, src: int) -> void:
	## h fica sabendo de algo, com um grau de certeza e uma fonte. Reage conforme quem são os envolvidos.
	if not s.infos.has(k) or not h.in_house():
		return
	var i: Dictionary = s.infos[k]
	if i["a"] == h.id and i["tipo"] != "segredo":
		return
	var certainty: float = s.accounts.confidence(h, k, cert, src)
	if i["tipo"] == "votou":
		var voter: RefCounted = s.cast[i["a"]]
		for deal: Dictionary in voter.promises:
			if deal["a"] == h.id and deal.get("urna", -1) == k:
				s.strat.expose(voter, deal, i["b"], k, src, certainty)
	if h.know.has(k):
		h.know[k]["c"] = certainty
		return
	h.know[k] = {"c": cert, "f": src, "abs": s.now, "raiz": s.accounts.origin(k, src, h.id)}
	var a := int(i["a"])
	var b := int(i["b"])
	if not s.cast[a].in_house():
		return
	var c = cert * (0.8 + 0.4 * h.emo[14])
	var why := str(i["tipo"]) + ":" + str(a)
	match str(i["tipo"]):
		"falou_mal", "quer_votar", "votou":
			if i["tipo"] != "falou_mal" and cert >= 0.39:
				h.belief_vote[a] = b
			if b == h.id:
				var rr: PackedFloat32Array = h.rel[a]
				var bet := rr[Defs.LEAL] * 0.9 + rr[Defs.CONF] * 0.4
				h.radd(a, Defs.RESS, c * (0.16 + bet * 0.3))
				h.radd(a, Defs.CONF, -c * 0.22)
				h.radd(a, Defs.CRED, -c * (0.08 + bet * 0.25))
				h.radd(a, Defs.RIVA, c * 0.08)
				h.radd(a, Defs.LEAL, -c * 0.25)
				h.feel(3, c * (0.15 + bet * 0.3), why)
				h.feel(2, c * 0.15, why)
				h.feel(14, c * 0.15, why)
				remember(h, i["tipo"] if i["tipo"] != "votou" else "voto_contra", [a, h.id], -0.7, 0.45 + bet * 0.4, "falsidade" if bet > 0.35 else "tatica", cert, src, {"info": k}, 0.9, h.room)
				if i["tipo"] == "votou":
					h.memv[a] = s.now
					if certainty >= 0.55:
						hearts.notice(h, a, "urna" if src < 0 and i.ok and not i.seg else "relato")
					if cert >= 0.7 and i["ok"]:
						_betrayal(h, s.cast[a], k)
			elif b >= 0 and (h.rel[b] as PackedFloat32Array)[Defs.AFIN] > 0.35:
				h.radd(a, Defs.RESS, c * 0.06)
				h.radd(a, Defs.AFIN, -c * 0.03)
		"beijo", "noite":
			for z: Array in [[a, b], [b, a]]:
				if h.id != z[0] and h.id != z[1] and (h.partner == z[0] or (h.rel[z[0]] as PackedFloat32Array)[Defs.ATRA] > 0.45):
					jealous(h, z[0], z[1], 0.45 * c if h.partner == z[0] else 0.2 * c, true)
		"alianca":
			if b != h.id:
				h.belief_threat[a] = minf(1.0, h.belief_threat[a] + 0.08 * c)
				h.belief_threat[b] = minf(1.0, h.belief_threat[b] + 0.08 * c)
		"segredo":
			if h.id == a and src >= 0:
				pass
			elif h.t("consistencia_moral") > 0.6 and h.t("perdao") < 0.45:
				h.radd(a, Defs.RESP, -0.04 * c)
			# o dono pode descobrir que vazou
			var own: RefCounted = s.cast[a]
			if src >= 0 and src != a and own.in_house() and rng.randf() < 0.22:
				own.radd(src, Defs.CONF, -0.4)
				own.radd(src, Defs.RESS, 0.3)
				own.radd(src, Defs.CRED, -0.25)
				s.bonds.hurt(own, src, "segredo", 0.94, false)
				own.feel(3, 0.3, "vazou:" + str(src))
				own.feel(5, 0.25, "vazou:" + str(src))
				remember(own, "promessa_quebrada", [src, a], -0.9, 0.85, "falsidade", 0.9, -1, {"segredo": true}, 0.6, own.room)
				s.event("promessa_quebrada", [src, a], own.room, 0.75, {"segredo": true}, false)
		"defendeu":
			if b == h.id:
				h.radd(a, Defs.AFIN, 0.06 * c)
				h.radd(a, Defs.LEAL, 0.06 * c)
				h.radd(a, Defs.RECI, 0.1 * c)
				h.feel(0, 0.1 * c, why)
				remember(h, "defesa", [a, h.id], 0.6, 0.4, "carinho", cert, src, {}, 0.3, h.room)


func _betrayal(h: RefCounted, a: RefCounted, k: int) -> void:
	for pr: Dictionary in a.promises:
		var at := float(s.infos[k]["abs"]) if k >= 0 else float(s.now)
		if pr["a"] == h.id and pr["tipo"] == "protecao" and not pr.get("q", false) and at >= pr["abs"] and at - pr["abs"] < 10000.0:
			pr["q"] = true
			a.st["promessas_quebradas"] += 1
			s.bonds.hurt(h, a.id, "promessa", 1.0, k < 0)
			h.feel(1, 0.2, "traicao:" + str(a.id))
			h.radd(a.id, Defs.AFIN, -0.2)
			s.event("promessa_quebrada", [a.id, h.id], h.room, 0.8, {"info": k} if k >= 0 else {}, false)
			if h.ally >= 0 and h.ally == a.ally:
				h.goal("romper", a.id, "romper_alianca", 1.0, s.now)
			return


func remember(p: RefCounted, tipo: String, quem: Array, val: float, forca: float, interp: String, cert: float, fonte: int, d: Dictionary, estr: float, sala: String) -> void:
	# emoção forte grava mais fundo e colore a lembrança
	var fl := clampf(forca * (0.75 + 0.6 * absf(val)) * (0.8 + 0.4 * p.t("sensibilidade")), 0.0, 1.0)
	p.mem.append({"abs": s.now, "tipo": tipo, "quem": quem, "sala": sala, "val": clampf(val + (p.mood() * 0.12), -1.0, 1.0), "forca": fl, "interp": interp, "cert": cert, "fonte": fonte, "estr": estr, "d": d})
	for q: int in quem:
		if q != p.id:
			var x: Dictionary = p.sem.get(q, {"bom": 0.0, "mau": 0.0, "n": 0})
			if val > 0:
				x["bom"] += val * fl
			else:
				x["mau"] -= val * fl
			x["n"] += 1
			x["ult"] = s.now
			p.sem[q] = x


func compress(p: RefCounted) -> void:
	## Uma vez por dia: lembrança fraca some (o saldo fica na memória semântica); a certeza cai e detalhes se misturam.
	var keep: Array = []
	for m: Dictionary in p.mem:
		var age: float = (s.now - float(m["abs"])) / 1440.0
		var hl = 2.0 + 28.0 * float(m["forca"]) * (0.7 + 0.6 * p.t("orgulho") if m["val"] < 0 else 1.0) * (0.7 + 0.6 * p.skills["memoria"])
		var w := float(m["forca"]) * pow(0.5, age / hl)
		if w < 0.05:
			continue
		if age > 3.0 and rng.randf() < 0.03 * (1.2 - p.skills["memoria"]):
			m["cert"] = maxf(0.2, float(m["cert"]) - 0.25)
			if rng.randf() < 0.35 and m["val"] < 0 and m["interp"] in ["", "tatica", "brincadeira"]:
				m["interp"] = "falsidade" if p.emo[14] > 0.35 else "arrogancia"    # recorda pior do que foi
				m["d"]["torta"] = true
		m["w"] = w
		keep.append(m)
	if keep.size() > 90:
		keep.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return x["w"] > y["w"])
		keep.resize(90)
		keep.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return x["abs"] < y["abs"])
	p.mem = keep
	for k: int in p.know.keys():
		if not s.infos.has(k) or s.now - float(s.infos[k]["abs"]) > (14400.0 if s.infos[k]["b"] == p.id else 8000.0) and s.infos[k]["tipo"] != "segredo":
			p.know.erase(k)
	for k: int in p.told.keys():
		if k >= 0 and not s.infos.has(int(k / 64.0)):
			p.told.erase(k)
	for k: int in p.recent.keys():
		if s.now - float(p.recent[k]) > 2880.0:
			p.recent.erase(k)


func best_memory(p: RefCounted, about := -1, max_age := 99.0) -> Dictionary:
	var best := {}
	var bv := 0.0
	for m: Dictionary in p.mem:
		if about >= 0 and not about in m["quem"]:
			continue
		var age: float = (s.now - float(m["abs"])) / 1440.0
		if age > max_age:
			continue
		var v := float(m["forca"]) * exp(-age * 0.12) * (0.6 + rng.randf() * 0.6)
		if v > bv:
			bv = v
			best = m
	return best


func night(p: RefCounted) -> void:
	## Manutenção diária das relações: mágoa esfria conforme o perdão, afeto sem convívio esfria, desejo sem retorno murcha.
	var fg = 0.01 + 0.07 * p.t("perdao")
	for o in p.rel.size():
		if o == p.id or not s.cast[o].in_house():
			continue
		var r: PackedFloat32Array = p.rel[o]
		var met: float = p.today.get(o, 0.0)
		var set_p := (r[Defs.COMP] - 0.5) * 0.7
		r[Defs.AFIN] = lerpf(r[Defs.AFIN], set_p, 0.035 if met > 10 else 0.05)
		r[Defs.RESS] *= 1.0 - fg
		r[Defs.RIVA] *= 0.97
		r[Defs.CONFL] *= 0.95
		r[Defs.CIUM] *= 0.86
		r[Defs.MEDO] *= 0.93
		r[Defs.INTI] *= 0.992 if met > 5 else 0.97
		r[Defs.LEAL] *= 0.99
		r[Defs.CONF] = lerpf(r[Defs.CONF], 0.3 + r[Defs.AFIN] * 0.25, 0.02)
		r[Defs.CRED] = lerpf(r[Defs.CRED], 0.55, 0.02)
		r[Defs.INTE] *= 0.97
		r[Defs.DEPE] = clampf(r[Defs.DEPE] + (0.02 * p.t("apego") if met > 90 else -0.01), 0.0, 1.0)
		if r[Defs.ATRA] > 0.0:
			r[Defs.ATRA] = clampf(r[Defs.ATRA] + (0.012 * r[Defs.COMP] * p.t("romantismo") if met > 25 and r[Defs.AFIN] > 0.25 else -0.006) - r[Defs.RESS] * 0.03, 0.0, 1.0)
		r[Defs.RECI] = lerpf(r[Defs.RECI], clampf(0.35 + met * 0.003, 0.0, 0.8), 0.06)
		p.rel[o] = r
	p.today.clear()
