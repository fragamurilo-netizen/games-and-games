extends RefCounted
## Situações da casa: cenas curtas com elenco, falas e desvios, que nascem do momento (hora, clima, cômodo, humor,
## quem está perto de quem) e terminam de jeitos diferentes. O roteiro mora em data/reality/situacoes.json, feito
## por tools/reality/gerar_situacoes.py. Usa as ferramentas de acts.gd para andar, falar, tocar e avisar a tela.

const Defs = preload("res://scripts/reality/sim/defs.gd")
const PRIVADO := ["banho", "ducha", "banheiro", "passar_mal", "confessionario"]
const SONO := ["dormir", "cochilar"]
const PRIMEIRA := 700.0                 # a casa se conhece antes da primeira
const MAX_JUNTOS := 2

static var cat: Dictionary = {}
static var by: Dictionary = {}

var s: RefCounted
var acts: RefCounted
var rng: RandomNumberGenerator
var runs: Dictionary = {}                # número -> {id, papeis, sala, quem, ate, forca, fim}
var _n := 0
var _last: Dictionary = {}               # situação -> última vez
var _feitas: Dictionary = {}             # "situação:pessoa" -> 1, para as que só acontecem uma vez com cada um


static func load_all() -> void:
	if cat.is_empty():
		cat = Defs.read("situacoes.json")
		for d: Dictionary in cat["cenas"]:
			by[d["id"]] = d


func setup(season: RefCounted, a: RefCounted) -> void:
	s = season
	acts = a
	rng = s.rng
	load_all()


func begin() -> void:
	acts.at(s.now + PRIMEIRA, "cena", {"op": "tenta"})


func to_dict() -> Dictionary:
	return {"runs": runs, "n": _n, "last": _last, "feitas": _feitas}


func from_dict(d: Dictionary) -> void:
	runs = {}
	for k: Variant in d.get("runs", {}):
		runs[int(k)] = d["runs"][k]
	_n = int(d.get("n", 0))
	_last = d.get("last", {})
	_feitas = d.get("feitas", {})
	if not acts.queue.any(func(e: Dictionary) -> bool: return e["k"] == "cena" and e.get("op", "") == "tenta"):
		acts.at(s.now + 60.0, "cena", {"op": "tenta"})


func step(e: Dictionary) -> void:
	if str(e["op"]) == "tenta":
		var ok: bool = runs.size() < MAX_JUNTOS and not s.cer.active and _try()
		# noite puxa menos coisa que o dia; festa puxa mais
		var gap: float = rng.randf_range(70.0, 230.0) * (0.6 if s.party != "" else 1.0) / clampf(float(s.cfg.get("situacoes", 1.0)), 0.1, 4.0)
		acts.at(s.now + (gap if ok else gap * 0.35), "cena", {"op": "tenta"})
	elif runs.has(int(e["r"])):
		_play(int(e["r"]), str(e["ramo"]), int(e["i"]))


## O que a transmissão deveria mostrar: {quem: [ids], agora: id, forca, sala} da cena mais forte. {} sem nada.
func focus() -> Dictionary:
	var best := {}
	for k: int in runs:
		if best.is_empty() or float(runs[k]["forca"]) > float(best["forca"]):
			best = runs[k]
	return best


# ------------------------------------------------------------------ escolher

func _try() -> bool:
	var fl: Dictionary = _flags()
	var opts: Array = []
	for d: Dictionary in cat["cenas"]:
		var w := _weight(d, fl)
		if w > 0.0:
			opts.append([w * (0.25 + rng.randf()), d])
	opts.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	for i in mini(7, opts.size()):
		var got := start(opts[i][1])
		if got:
			return true
	return false


func _flags() -> Dictionary:
	var m: float = s.minute()
	var w: Dictionary = s.weather()
	return {"festa": s.party != "", "chuva": float(w["chuva"]) > 0.3, "seco": float(w["chuva"]) < 0.1, "noite": m > 1200.0 or m < 330.0, "madrugada": m > 60.0 and m < 330.0,
		"manha": m > 420.0 and m < 660.0, "calmo": s.party == "" and not s.cer.active, "voto": s.vote_heat > 0.5, "suja": s.sujeira > 0.5, "refeicao": m > 690.0 and m < 860.0 or m > 1140.0 and m < 1300.0}


func _weight(d: Dictionary, fl: Dictionary) -> float:
	if s.day() < int(d.get("dia", 1)) or s.inside.size() < int(d.get("gente", 4)):
		return 0.0
	for f: String in d.get("se", []):
		if f.begins_with("!"):
			if fl.get(f.substr(1), false):
				return 0.0
		elif not fl.get(f, false):
			return 0.0
	if d.has("hora"):
		var h: float = s.minute() / 60.0
		var a := float(d["hora"][0])
		var b := float(d["hora"][1])
		if (h < a or h > b) if a <= b else (h < a and h > b):
			return 0.0
	var days: float = (s.now - float(_last.get(d["id"], -99999.0))) / 1440.0
	return float(d["peso"]) * clampf((days - float(d.get("cada", 5)) * 0.5) / float(d.get("cada", 5)), 0.0, 1.0)


func _free(q: RefCounted, st: String) -> bool:
	if q.busy or not q.in_house() or str(q.act.get("id", "")) == "cena":
		return false
	var a := str(q.act.get("id", ""))
	match st:
		"dormindo": return a == "dormir" and q.trip.is_empty()
		"banho": return a in ["banho", "ducha"] and q.trip.is_empty()
		"cozinhando": return a == "cozinhar" and q.trip.is_empty()
		"qualquer": return not a in PRIVADO
	return not a in PRIVADO and not a in SONO and not (a == "livre" and q.act.has("indo"))


func _score(q: RefCounted, r: Dictionary, who: Dictionary) -> float:
	## Quem combina com o papel. Abaixo de zero não serve.
	var v := rng.randf() * 0.55
	for t: String in r.get("tr", {}):
		v += float(r["tr"][t]) * (q.t(t) - 0.5)
	for n: String in r.get("emo", {}):
		v += float(r["emo"][n]) * q.emo[Defs.EMO.find(n)]
	for x: Array in r.get("rel", []):          # [papel, relação, peso]
		if who.has(x[0]):
			v += float(x[2]) * float((q.rel[who[x[0]]] as PackedFloat32Array)[Defs.REL.find(x[1])])
	if r.has("min_emo") and q.emo[Defs.EMO.find(r["min_emo"][0])] < float(r["min_emo"][1]):
		return -1.0
	if r.has("bebado") and q.drunk < float(r["bebado"]):
		return -1.0
	if r.has("ressaca") and q.hang < float(r["ressaca"]):
		return -1.0
	if r.has("par") and (not who.has(r["par"]) or q.partner != int(who[r["par"]])):
		return -1.0
	if r.get("comprometido", 0) and (q.partner < 0 or not s.cast[q.partner].in_house()):
		return -1.0
	if r.has("sexo") and q.sexo != str(r["sexo"]):
		return -1.0
	return v + 0.3


func start(d: Dictionary, forced := {}) -> bool:
	## Monta o elenco e dá a deixa. Falha em silêncio se não houver quem faça.
	var tried: Array = []          # quem puxaria a cena mas está sem companhia: tenta o próximo da fila
	var who := _fill(d, forced, tried)
	while who.is_empty() and tried.size() > 0 and tried.size() < 7 and not int(tried[-1]) < 0:
		who = _fill(d, forced, tried)
	if who.is_empty():
		return false
	var sala: String = s.cast[who.values()[0]].room
	_n += 1
	runs[_n] = {"id": d["id"], "papeis": who, "sala": sala, "quem": who.values(), "agora": who.values()[0], "forca": float(d["forca"]), "tom": d["tom"], "t0": s.now}
	_last[d["id"]] = s.now
	if d.get("uma_vez", 0):
		_feitas["%s:%d" % [d["id"], who.values()[0]]] = 1
	acts.at(s.now + 0.01, "cena", {"op": "passo", "r": _n, "ramo": "ini", "i": 0})
	return true


## Quem faz cada papel, ou vazio. Em `tried` entra quem puxou e não achou parceiro (-1 = ninguém serve para puxar).
func _fill(d: Dictionary, forced: Dictionary, tried: Array) -> Dictionary:
	var who := {}
	var sala := ""
	var roles: Dictionary = d["papeis"]
	for k: String in roles:
		var r: Dictionary = roles[k]
		var best := -1
		var bv := 0.0
		for o: int in s.inside:
			var q: RefCounted = s.cast[o]
			if o in who.values() or who.is_empty() and o in tried:
				continue
			if forced.has(k):
				if int(forced[k]) != o:
					continue
			else:
				if q.is_player and not q.auto and not r.get("jogador", 0):
					continue
				if not _free(q, str(r.get("est", ""))) or q.conv >= 0 and not r.get("conversa", 0):
					continue
				if sala == "":
					if d.has("salas") and not q.room in str(d["salas"]):
						continue
				elif not r.get("longe", 0) and (q.room != sala or s.pos_at(q).distance_to(s.pos_at(s.cast[who.values()[0]])) > float(r.get("raio", 9.0))):
					continue
				if d.get("uma_vez", 0) and who.is_empty() and _feitas.has("%s:%d" % [d["id"], o]):
					continue
			var v := 1.0 if forced.has(k) else _score(q, r, who)
			if v > bv:
				bv = v
				best = o
		if best < 0:
			if r.get("opcional", 0):
				continue
			tried.append(-1 if who.is_empty() else int(who.values()[0]))
			return {}
		who[k] = best
		if sala == "":
			sala = s.cast[best].room
	return who


# ------------------------------------------------------------------ encenar

func _mine(q: RefCounted, n: int) -> bool:
	return str(q.act.get("id", "")) == "cena" and int(q.act.get("cena", -1)) == n


func _can(q: RefCounted) -> bool:
	return not (q.is_player and not q.auto)


func _hold(q: RefCounted, n: int, pose: String, dur: float, ao: int, prop := "") -> void:
	## A pessoa fica na cena com essa pose. Quem estava fazendo outra coisa larga.
	if not _can(q):
		return
	if not _mine(q, n):
		if q.conv >= 0 and s.convs.has(q.conv):
			s.social.finish(s.convs[q.conv])
		s._update(q)
		q.loc = s.pos_at(q)
		q.trip = {}
		s._end_act(q)
		if pose not in ["sentado", "sentado_rindo", "sentado_falando", "deitado", "dormir", "relaxar"]:
			acts._stand(q)
	var back := "em_pe"
	if q.slot >= 0 and str(s.space.slots[q.slot]["tag"]) in acts.SENTA:
		back = "sentado" if not str(s.space.slots[q.slot]["tag"]).begins_with("dormir") else "deitado"
	q.act = {"id": "cena", "livre": prop, "cena": n, "nome": by[runs[n]["id"]]["nome"], "pose": pose if pose != "" else back, "ini": s.now, "ate": s.now + s._trip_left(q) + maxf(dur, 0.5), "alvo": ao, "volta": back}
	q.next = float(q.act["ate"]) + 0.02


func _release(q: RefCounted, n: int, wait := 0.5) -> void:
	if _mine(q, n):
		q.act = {}
		q.next = s.now + s._trip_left(q) + wait
		if q.slot >= 0 and not str(s.space.slots[q.slot]["tag"]) in acts.SENTA:
			s.space.leave(q)


func close(n: int) -> void:
	if not runs.has(n):
		return
	for o: int in runs[n]["quem"]:
		_release(s.cast[o], n, rng.randf_range(0.2, 2.5))
	runs.erase(n)


func _play(n: int, ramo: String, i: int) -> void:
	var run: Dictionary = runs[n]
	var d: Dictionary = by[run["id"]]
	var l: Array = d["passos"][ramo]
	if i >= l.size():
		close(n)
		return
	var st: Dictionary = l[i]
	var who: Dictionary = run["papeis"]
	# elenco saiu, foi chamado pela produção ou caiu numa conversa: a cena acaba ali
	for k: String in who:
		var q: RefCounted = s.cast[who[k]]
		if not q.in_house() or q.busy:
			close(n)
			return
	var next_d: float = float((l[i + 1] as Dictionary).get("d", 1.0)) if i + 1 < l.size() else 0.6
	if not _do(n, run, d, st, next_d):
		close(n)
		return
	if st.has("se"):
		var c: Dictionary = st["se"]
		var j: RefCounted = s.cast[who[c.get("q", who.keys()[0])]]
		var p := float(c.get("base", 0.5))
		for t: String in c.get("tr", {}):
			p += float(c["tr"][t]) * (j.t(t) - 0.5)
		for x: Array in c.get("rel", []):
			p += float(x[2]) * float((j.rel[who[x[0]]] as PackedFloat32Array)[Defs.REL.find(x[1])])
		acts.at(s.now + float(st.get("espera", 0.8)), "cena", {"op": "passo", "r": n, "ramo": st["sim"] if rng.randf() < clampf(p, 0.06, 0.94) else st["nao"], "i": 0})
		return
	# quem ainda está andando para a marca segura a próxima deixa
	var wait := next_d
	if st.has("q") and who.has(st["q"]):
		wait += minf(s._trip_left(s.cast[who[st["q"]]]), 7.0)
	acts.at(s.now + wait, "cena", {"op": "passo", "r": n, "ramo": ramo, "i": i + 1})


func _do(n: int, run: Dictionary, d: Dictionary, st: Dictionary, next_d: float) -> bool:
	var who: Dictionary = run["papeis"]
	var tom := str(st.get("tom", run["tom"]))
	var qk := str(st.get("q", ""))
	var q: RefCounted = s.cast[who[qk]] if who.has(qk) else null
	if qk != "" and qk != "todos" and q == null:
		return true                # papel opcional que ficou vago
	var ao: RefCounted = s.cast[who[st["ao"]]] if st.has("ao") and who.has(st["ao"]) else null
	var free := q != null and _can(q)
	var lead: RefCounted = s.cast[who.values()[0]]
	var dur := float(st.get("dur", 0.0))
	if q != null:
		run["agora"] = q.id
		if free and str(st.get("acao", "")) == "" and not st.has("inter") and not st.get("fala_so", 0):
			if st.get("acorda", 0) and str(q.act.get("id", "")) in SONO:
				s._update(q)
				s._end_act(q)
			var dormindo: bool = str(q.act.get("id", "")) in SONO
			if not dormindo or st.has("pose"):
				_hold(q, n, str(st.get("pose", "")), maxf(dur, next_d + 1.2), ao.id if ao != null else -1, str(st.get("objeto", "")))
			if st.has("lugar"):
				var pose: String = q.act.get("pose", "em_pe")
				q.act = {}
				acts._place(q, st["lugar"])
				_hold(q, n, pose, maxf(dur, next_d + 1.2), ao.id if ao != null else -1)
				run["sala"] = q.room
			elif st.has("perto") and ao != null:
				acts._approach(q, ao, float(st["perto"]))
				q.act["ate"] = s.now + s._trip_left(q) + maxf(dur, next_d + 1.2)
				q.next = float(q.act["ate"]) + 0.02
			elif ao != null and q.trip.is_empty() and str(q.act.get("pose", "")) not in ["deitado", "dormir", "sentado", "relaxar", "sentado_falando", "sentado_rindo"]:
				var v: Vector3 = s.pos_at(ao) - s.pos_at(q)
				if Vector2(v.x, v.z).length() > 0.1:
					q.yaw = atan2(v.x, v.z)
	# o que se ouve
	if st.has("fala") and q != null and (free or st.get("fala_so", 0) and not q.is_player):
		var txt := _text(acts._pick(st["fala"]), run, q, ao)
		if q.conv >= 0 and s.convs.has(q.conv):
			s.social.finish(s.convs[q.conv])
		acts.say(q, txt, bool(st.get("alto", 0)))
	elif st.has("fala") and q != null:
		return true
	if st.has("par") and ao != null and q != null and _can(ao):
		var ln: float = maxf(dur, 1.6)
		_hold(ao, n, "em_pe", ln, q.id)
		if s.pos_at(ao).distance_to(s.pos_at(q)) < 1.8:
			ao.yaw = atan2(q.loc.x - ao.loc.x, q.loc.z - ao.loc.z)
			acts.pairs.append({"a": q.id, "b": ao.id, "kind": st["par"], "t0": s.now, "t1": s.now + ln})
	# reações de quem está em volta
	var reac := {}
	var near: Array = []
	for o: int in s.inside:
		var z: RefCounted = s.cast[o]
		if not str(z.act.get("id", "")) in PRIVADO and not str(z.act.get("id", "")) in SONO and not z.busy and s.pos_at(z).distance_to(s.pos_at(q if q != null else lead)) < (13.0 if st.get("alto", 0) else 8.0):
			near.append(o)
	if st.has("reage"):
		if qk == "todos" or q == null:
			for o: int in near:
				if (q == null or o != q.id) and rng.randf() < 0.85:
					reac[o] = acts._pick(_bag(st["reage"]))
		else:
			reac[q.id] = acts._pick(_bag(st["reage"]))
	if st.has("junta"):
		_gather(n, run, q if q != null else lead, int(st["junta"]), str(st.get("pose_junta", "ouvir")), float(st.get("fica", next_d + 3.0)))
	if st.has("emo"):
		for z: RefCounted in ([q] if q != null else near.map(func(o: int) -> RefCounted: return s.cast[o])):
			for k: String in st["emo"]:
				z.feel(Defs.EMO.find(k), float(st["emo"][k]), "cena:" + str(d["id"]))
	if st.has("emoao") and ao != null:
		for k: String in st["emoao"]:
			ao.feel(Defs.EMO.find(k), float(st["emoao"][k]), "cena:" + str(d["id"]))
	if q != null and ao != null:
		for k: String in st.get("rel", {}):
			q.radd(ao.id, Defs.REL.find(k), float(st["rel"][k]))
		for k: String in st.get("relao", {}):
			ao.radd(q.id, Defs.REL.find(k), float(st["relao"][k]))
	for m: String in st.get("mundo", []):
		_world(m, q if q != null else lead, run)
	if st.has("nec") and q != null:
		for k: String in st["nec"]:
			var ix := Defs.NEED.find(k)
			q.needs[ix] = clampf(q.needs[ix] + float(st["nec"][k]), 0.0, 1.0)
	if not reac.is_empty() or st.has("efeito") or st.get("susto", 0) or st.get("alto", 0):
		acts.acted.emit({"quem": q.id if q != null else lead.id, "alvo": ao.id if ao != null else -1, "id": "", "tom": tom, "ok": true, "sala": (q if q != null else lead).room, "reac": reac, "alto": bool(st.get("alto", 0)),
			"susto": int(st.get("susto", 0)), "reage": "", "forca": run["forca"], "efeito": str(st.get("efeito", ""))})
	if st.has("fim"):
		_headline(run, d, st["fim"], near)
	if st.has("acao") and free:
		_release(q, n, 0.0)
		acts.do(q, str(st["acao"]), {"alvo": ao.id if ao != null else -1})
	if st.has("quer") and q != null and ao != null and not q.is_player:
		q.goal(str(st["quer"]), ao.id, str(st["quer"]), 0.7, s.now)
	if st.has("inter") and q != null and ao != null:
		_release(q, n, 0.0)
		_release(ao, n, 0.0)
		if q.conv < 0 and ao.conv < 0 and free and (_can(ao) or s.social.available(ao)):
			s.social.start(q, ao, Defs.db().inter_by[st["inter"]], {}, {"ok": bool(st["ok"])} if st.has("ok") else {})
		return false
	if st.get("sai", 0) and free:
		_release(q, n, 0.0)
		acts._away(q)
		q.next = s.now + s._trip_left(q) + rng.randf_range(3.0, 12.0)
	return true


static func _bag(x: Variant) -> Array:
	return x if x is Array else [str(x)]


func _gather(n: int, run: Dictionary, p: RefCounted, k: int, pose: String, stay: float) -> void:
	## Junta quem está à toa por perto numa roda em volta.
	var l: Array = s.inside.filter(func(o: int) -> bool: return not o in run["quem"] and _free(s.cast[o], "") and s.cast[o].conv < 0 and _can(s.cast[o]) and s.pos_at(s.cast[o]).distance_to(s.pos_at(p)) < 17.0)
	l.sort_custom(func(a: int, b: int) -> bool: return s.pos_at(s.cast[a]).distance_to(p.loc) - s.cast[a].t("extroversao") * 4.0 < s.pos_at(s.cast[b]).distance_to(p.loc) - s.cast[b].t("extroversao") * 4.0)
	l = l.slice(0, k)
	for i in l.size():
		var q: RefCounted = s.cast[l[i]]
		_hold(q, n, pose, stay, p.id)
		var pt: Vector3 = s.spot(q, p.loc, 1.5 + 0.28 * (i % 3), p.yaw + (i + 0.5 - l.size() * 0.5) * (TAU * 0.72 / maxf(1.0, l.size())))
		s._walk(q, pt, p.room, atan2(p.loc.x - pt.x, p.loc.z - pt.z))
		q.act["ate"] = s.now + s._trip_left(q) + stay
		q.next = q.act["ate"]
		(run["quem"] as Array).append(l[i])


func _world(m: String, p: RefCounted, run: Dictionary) -> void:
	var k := m.get_slice(":", 0)
	var v := m.get_slice(":", 1) if m.contains(":") else ""
	match k:
		"apagao": acts.apagao = s.now + float(v)
		"luz_volta": acts.apagao = 0.0
		"fumaca":
			var at: Vector3 = s.pos_at(p)
			if p.slot >= 0:                 # sai da panela, não de quem cozinha
				var yaw: float = s.space.slots[p.slot]["yaw"]
				at += Vector3(sin(yaw), 0, cos(yaw)) * 0.55
			acts.fumaca = {"sala": p.room, "pos": at, "t0": s.now, "ate": s.now + float(v)}
		"voto":
			# deixou escapar em quem pensa em votar
			var tg: int = p.vote_target if p.vote_target >= 0 and s.cast[p.vote_target].in_house() else s.social.foe(p, -1)
			if tg >= 0:
				run["alvo"] = tg
				var inf: int = s.social.add_info("quer_votar", p.id, tg, true, 0.7, false, [p.id], {})
				for o: int in s.inside:
					if o != p.id and s.cast[o].room == p.room:
						s.social.learn(s.cast[o], inf, 1.0, p.id)
		_:
			acts._world(m, p, null, true)


func _text(t: String, run: Dictionary, q: RefCounted, ao: RefCounted) -> String:
	if t.contains("{alvo}"):
		var v := int(run.get("alvo", -1))
		if v < 0:
			v = s.social.foe(q, -1)
		t = t.replace("{alvo}", s.cast[v].apelido if v >= 0 else "ninguém")
	for k: String in run["papeis"]:
		t = t.replace("{%s}" % k, s.cast[run["papeis"][k]].apelido)
	return acts._gender(t, q, ao)


func _headline(run: Dictionary, d: Dictionary, f: Dictionary, near: Array) -> void:
	var who: Array = (run["papeis"] as Dictionary).values()
	var tom := str(f.get("tom", run["tom"]))
	var lead: RefCounted = s.cast[who[0]]
	var txt := _text(acts._pick(_bag(f["txt"])), run, lead, s.cast[who[1]] if who.size() > 1 else null)
	s.event("livre_" + tom, who.slice(0, 2), lead.room, float(f.get("forca", run["forca"])), {"manchete": txt, "livre": "", "cena": d["id"], "ok": true}, near.size() < 2)
	if near.size() > 1 and float(run["forca"]) >= 0.35:
		for o: int in who.slice(0, 3):
			s.social.remember(s.cast[o], acts.cat["memo"].get(tom, "livre"), who.filter(func(x: int) -> bool: return x != o), 0.3 if tom in ["engracado", "carinhoso", "generoso"] else -0.25, 0.35, "", 1.0, -1, {}, 0.1, lead.room)
