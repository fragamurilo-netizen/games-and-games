extends RefCounted
## Encena a simulação: traduz o estado de cada pessoa (atividade, conversa, viagem) em posição, pose e par
## para o corpo. Não decide nada; se a câmera não olhar, a temporada acontece igual.

const Defs = preload("res://scripts/reality/sim/defs.gd")
const Acts = preload("res://scripts/reality/sim/acts.gd")
const Anim = preload("res://scripts/reality/view/avatar_animator.gd")
const SEATED := ["sentar", "comer", "jogo", "confessar", "vaso"]
## Quanto dura (em minutos de jogo) o contato de cada par; 0 = a conversa toda.
## Pares de confronto: aparecem quando a conversa dá errado.
const CLASH := ["discussao", "cara_a_cara", "empurrao", "copo_na_cara"]
## Quem faz isso fala com o público: vira para a câmera.
const CAMERA := ["careta", "dedo", "pose", "beijo_cam", "falar_camera", "xingar_producao", "abrir_voto", "cobrir_camera"]
const PAIR_LEN := {"empurrao": 2.0, "copo_na_cara": 2.2, "separar": 5.0, "abraco": 3.2, "beijo": 3.4, "aperto_mao": 1.6, "high_five": 1.3, "consolar": 6.0, "sussurrar": 5.0}

const MIN_PER_SEC := 1.0 / 1.5 # minutos de jogo por segundo em 1x, como no game.gd
const WATER_Y := -0.12          # a lâmina d'água fica abaixo da borda
const AHEAD := 0.5            # o corpo mira meio metro à frente no caminho, então faz a curva em vez de cortar pela mesa

var s: RefCounted
var _pool := Rect2()             # espelho d'água: dentro dele ninguém anda, nada
var _temper: Dictionary = {}     # id -> traços que o corpo mostra (ver avatar_animator.set_persona)
var _trail: Dictionary = {}      # id -> {t0, pts, at: comprimento até cada ponto, s: quanto o corpo já andou, sim: comprimento da viagem}


func setup(season: RefCounted) -> void:
	s = season
	if s.space.layout == null:
		return
	for f: Dictionary in s.space.layout.furniture:
		if f["recipe"] == "r_piscina":
			var b := Vector2(f["def"]["tam"][0], f["def"]["tam"][1])
			_pool = Rect2(Vector2(f["xf"].origin.x, f["xf"].origin.z) - b * 0.5, b).grow(-0.1)


func lights_out(c: Dictionary) -> bool:
	## A noite do casal: depois do convite aceito, a luz apaga e ninguém vê mais nada.
	return c["inter"] == "noite_juntos" and c["ok"] and s.now > float(c["t0"]) + minf(6.0, (float(c["t1"]) - float(c["t0"])) * 0.15)


func speaker(c: Dictionary) -> int:
	var cur := -1
	for l: Dictionary in c["lines"]:
		if l["t"] <= s.now:
			cur = l["id"]
	return cur


func line_now(c: Dictionary) -> Dictionary:
	var cur := {}
	var main := {}
	for l: Dictionary in c["lines"]:
		if l["t"] <= s.now:
			cur = l
			if l["mv"] != "escuta":
				main = l
		else:
			break
	# o "aham" dura um instante; depois a legenda volta para quem estava falando
	if not cur.is_empty() and cur["mv"] == "escuta" and s.now - float(cur["t"]) > 0.9 and not main.is_empty():
		return main
	return cur


func travel(p: RefCounted) -> Array:
	## [posição, direção, andando] seguindo o caminho a pé de verdade.
	if p.trip.is_empty() or s.now >= float(p.trip["t1"]):
		return [p.loc, p.yaw, false]
	var k: float = p.trip["t0"] + p.trip.get("preparo", 0.0)
	if s.now < k: return [p.trip.de, p.yaw, false]
	var at: Array = s.space.along(p.trip["de"], p.trip["para"], (s.now - k) / maxf(0.01, float(p.trip["t1"]) - k))
	var dir: Vector3 = at[1]
	return [at[0], atan2(dir.x, dir.z) if dir.length() > 0.02 else p.yaw, true]


## O corpo sai atrasado (levanta da cadeira, sai da cama, vira) e a simulação já foi. Aqui ele segue o próprio caminho,
## pelas portas e em volta dos móveis, em vez de correr em linha reta atrás do ponto. Devolve [posição, direção, andando, atraso, passo].
func _follow(p: RefCounted, avatars: Dictionary, warp: bool) -> Array:
	var tr := travel(p)
	var body: Node3D = avatars.get(p.id)
	if body == null or warp or not body.visible or s.space.layout == null:
		_trail.erase(p.id)
		return tr + [0.0, 0.0]
	var here := Vector3(body.position.x, 0.0, body.position.z)
	var c: Dictionary = _trail.get(p.id, {})
	var start: float = float(p.trip["t0"]) + float(p.trip.get("preparo", 0.0)) if not p.trip.is_empty() else 0.0      # o tempo de se vestir não conta
	if tr[2] and (c.is_empty() or c["t0"] != p.trip["t0"] or c["para"] != p.trip["para"]):
		c = _lay(here, p.trip["para"])
		c["t0"] = p.trip["t0"]
		c["para"] = p.trip["para"]
		c["sim"] = _lay(p.trip["de"], p.trip["para"])["len"]
		c["v"] = float(c["sim"]) * MIN_PER_SEC / maxf(0.05, float(p.trip["t1"]) - start)
		_trail[p.id] = c
	if c.is_empty() or c["para"] != p.loc:
		_trail.erase(p.id)
		return tr + [0.0, 0.0]
	# anda no caminho até o ponto mais perto do corpo, sem voltar
	var best := INF
	var at: float = c["s"]
	for k in 13:
		var x: float = float(c["s"]) + k * 0.1
		var d := here.distance_squared_to(_on(c, x)[0]) if x <= float(c["len"]) + 0.1 else INF
		if d < best:
			best = d
			at = minf(x, c["len"])
	c["s"] = at
	var rem := 0.0
	if tr[2]:
		rem = float(c["sim"]) * (1.0 - clampf((s.now - start) / maxf(0.01, float(p.trip["t1"]) - start), 0.0, 1.0))
	elif float(c["len"]) - at < 0.25:
		_trail.erase(p.id)
		return tr + [0.0, 0.0]
	var goal := maxf(float(c["len"]) - rem, at)
	var to := _on(c, minf(at + AHEAD, goal))
	return [to[0], to[1], true, goal - at, c["v"]]


func _lay(a: Vector3, b: Vector3) -> Dictionary:
	var pts: PackedVector3Array = s.space.way(a, b)
	var at := PackedFloat32Array([0.0])
	for i in range(1, pts.size()):
		at.append(at[i - 1] + pts[i].distance_to(pts[i - 1]))
	return {"pts": pts, "at": at, "len": at[-1], "s": 0.0}


func _on(c: Dictionary, x: float) -> Array:
	var pts: PackedVector3Array = c["pts"]
	var at: PackedFloat32Array = c["at"]
	for i in range(1, pts.size()):
		if x <= at[i] or i == pts.size() - 1:
			var d := pts[i] - pts[i - 1]
			return [pts[i - 1].lerp(pts[i], clampf((x - at[i - 1]) / maxf(at[i] - at[i - 1], 0.001), 0.0, 1.0)), atan2(d.x, d.z)]
	return [pts[-1], 0.0]


func state(p: RefCounted, avatars: Dictionary, warp := false) -> Dictionary:
	var st := _state(p, avatars, warp)
	_bathe(p, st, avatars, warp)
	st["persona"] = temper(p)
	if p.slot < 0 or bool(st["moving"]) or not s.space.slots[p.slot].has("gate"):
		return st
	# cama se usa deitado ou sentado; qualquer coisa de pé acontece ao lado dela
	var slot: Dictionary = s.space.slots[p.slot]
	if p.act.get("id", "") == "livre" and _in_bed(str(slot["tag"])) and st["pose"] in ["em_pe", "ouvir", "conversar"]:
		st["pose"] = "deitado"
	if st["pose"] in Anim.LYING or st["pose"] in Anim.MOUNT:
		st["gate"] = slot["gate"]
		st["out"] = slot["out"]
	elif p.loc.distance_to(slot["pos"]) < 0.3:
		st["pos"] = (slot["gate"] as Vector3) + Vector3(0, (st["pos"] as Vector3).y, 0)
		st["yaw"] = slot["out"]
	return st


## O jeito de cada um se mexer sai dos traços de verdade; o dicionário é um só por pessoa, o corpo só relê se ele trocar.
func temper(p: RefCounted) -> Dictionary:
	if not _temper.has(p.id):
		var v := func(k: String) -> float: return float(p.traits.get(k, 0.5))
		_temper[p.id] = {"idade": p.idade, "ext": v.call("extroversao"), "conf": v.call("autoconfianca"), "nervo": v.call("inseguranca"), "agr": v.call("agressividade"),
			"sens": v.call("sensibilidade"), "impulso": v.call("impulsividade"), "ctrl": v.call("autocontrole")}
	return _temper[p.id]


## Na piscina o corpo fica na altura da água. Quem entra ou sai dela vai nadando, não andando por cima.
func _bathe(p: RefCounted, st: Dictionary, avatars: Dictionary, warp: bool) -> void:
	var to: Vector3 = st["pos"]
	var body: Node3D = avatars.get(p.id)
	var at: Vector3 = to if body == null or warp or not body.visible else body.position
	if not _pool.has_point(Vector2(at.x, at.z)):
		return
	if Vector2(to.x - at.x, to.z - at.z).length() > 0.3 and (st["moving"] or not _pool.has_point(Vector2(to.x, to.z))):
		st["moving"] = true
		st["swim"] = true
		st["pose"] = "nadar"
	elif st["moving"]:
		st["swim"] = true
		st["pose"] = "nadar"
	elif not st["pose"] in Anim.WATER:
		st["pose"] = "boiar"
	st["pos"] = Vector3(to.x, WATER_Y, to.z)


func _state(p: RefCounted, avatars: Dictionary, warp: bool) -> Dictionary:
	var tr := _follow(p, avatars, warp)
	var moving: bool = tr[2]
	var body: Dictionary = s.climate.visual_state(p)
	var st := {"pos": tr[0], "yaw": tr[1], "moving": moving, "visible": p.in_house(), "talking": false, "emotion": p.emotion(), "emo_w": p.emo_level(), "energy": p.needs[3], "stress": p.emo[16],
		"seat": -1.0, "prop": "", "cover": false, "shower": false, "lie_side": 1.0, "look_at": Vector3.INF, "sweat": body.sweat, "tan": body.tan, "burn": body.burn,
		"wet": body.wet, "wet_hair": body.wet_hair, "heat": body.heat, "flush": body.flush, "exertion": body.exertion, "spf": body.spf,
		"ritmo": p.act.get("ritmo", 1.0), "drunk": p.drunk, "warp": false, "pair": {}, "lag": tr[3], "pace": tr[4], "pose": "andar" if moving else "em_pe"}
	var burden := clampf(p.fatigue * 0.48 + body.exertion * 0.33 + body.heat * 0.26 + (1.0 - st.energy) * 0.36, 0.0, 1.0)
	var resolve: float = p.t("autoconfianca") - 0.5 + p.emo[7] * 0.4 - p.emo[4] * 0.55
	var rush := 0.45 if p.busy or p.act.get("id", "") in ["banheiro", "vomitar"] else 0.0
	st.gait = Vector3(clampf(resolve * 0.55 + rush - burden, -1, 1), clampf(1.5 * burden + 0.35 * st.stress - resolve - 0.3, -1, 1),
		clampf(p.t("extroversao") - 0.4 + 0.36 * resolve - burden + 0.55 * rush, -1, 1))
	if moving: return st
	if p.trip.has("preparo") and s.now < p.trip.t0 + p.trip.preparo:
		st.changing = true
		return st
	var slot: Dictionary = s.space.slots[p.slot] if p.slot >= 0 else {}
	var tag := str(slot.get("tag", ""))
	var sit := tag in SEATED
	if sit or tag in ["dormir", "dormir_lider", "dormir_secreto", "sol", "piscina_borda"]:
		st["seat"] = float(slot.get("seat", 0.46))
	if p.conv < 0 and str(p.act.get("id", "")) in ["livre", "cena"]:
		_free(p, st, tag, avatars)
		return st
	st["talking"] = p.conv < 0 and s.now < p.fala_ate
	var base := "sentado" if sit else "em_pe"
	match tag:
		"piscina_borda": base = "sentado_borda"
		"nadar": base = "boiar"
		"dormir", "dormir_lider", "dormir_secreto": base = "deitado"
		"sol": base = "sol"
	if not p.act.is_empty():
		var a: Dictionary = Defs.db().ativ_by.get(p.act["id"], {})
		base = a.get("pose", base)
		if base == "nadar" and p.act.get("boiar", false): base = "boiar"
		if tag == "treinar" and slot.get("pose", "") in ["saco", "bicicleta", "abdominal", "supino"]:
			base = slot["pose"]
			st["seat"] = float(slot.get("seat", 0.05))
		if base == "banho":
			st["shower"] = true
			st.wash = clampf((s.now - p.act.ini) / maxf(0.1, p.act.ate - p.act.ini), 0, 1)
			st.quick = p.act.id == "ducha"
		if base == "vomitar":
			# de joelhos, virado para o vaso
			st["yaw"] = float(st["yaw"]) + PI
			st["pos"] = (st["pos"] as Vector3) + Vector3(sin(p.yaw), 0, cos(p.yaw)) * 0.72
		if base == "jogar_cartas" and not sit:
			base = "em_pe"
		if a.get("objeto", false) or a.get("clima", false):
			st.prop = p.act.id
		elif base == "beber":
			st["prop"] = ["caipirinha", "taca", "lata", "copo"][p.id % 4] if p.act["id"] == "bar" else "copo"
		elif p.act.id in ["beliscar", "lanche", "guardar_roupa", "figurino", "cabelo", "refeicao", "alongar", "arrumar_cama"]:
			st["prop"] = p.act.id
			if p.act.id == "arrumar_cama": st.seat = -1.0
	elif s.cer.active and p.busy:
		if tag == "prova" and s.cer.stage >= 2:
			base = "prova_equilibrio"
	if p.conv >= 0 and s.convs.has(p.conv):
		var c: Dictionary = s.convs[p.conv]
		if lights_out(c):
			st["visible"] = false
			return st
		if c["inter"] == "noite_juntos" and c["ok"] and s.now >= float(c["t0"]) and _in_bed(tag):
			_side_by_side(p, s.cast[c["b"] if p.id == c["a"] else c["a"]], st)
			return st
		if s.now >= float(c["t0"]) - 0.2:
			st["pose"] = base
			_talk(p, c, st, sit, tag, avatars)
			return st
	if st["talking"]:
		base = {"em_pe": "conversar", "sentado": "sentado_falando"}.get(base, base)
	st["pose"] = base
	if base == "dancar" and s.PublicMoments.solo(s, p, p.act) and body.heat < 0.78 and body.exertion < 0.87:
		st.dance = "balanco"
	if base in ["em_pe", "sentado_borda", "sentado", "relaxar", "sol"] and st.prop == "" and not p.busy:
		if body.sweat > 0.56: st.prop = "testa"
		elif body.heat > 0.59: st.prop = "abano"
	if p.act.has("dupla") and s.now >= p.act.juntos:
		if base == "relaxar": st.pose = "sentado"
		var other: int = p.act.dupla
		var delay := 0.0 if p.id < other else 0.52
		var cycle: float = 5.1 + 0.37 * ((p.id + other) % 5)
		var phase := fposmod(s.now - p.act.juntos - delay, cycle)
		if phase < 1.6 and avatars.has(other) and s.cast[other].act.get("dupla", -1) == p.id:
			st.look_at = avatars[other].head_pos()
			st.clima = "leve"
	if p.act.get("id", "") == "dormir" and _in_bed(tag):
		st["cover"] = true
		var w: int = p.night_with
		if w >= 0 and s.cast[w].night_with == p.id and s.cast[w].act.get("id", "") == "dormir" and s.cast[w].trip.is_empty() and s.cast[w].loc.distance_to(p.loc) < 1.05:
			_side_by_side(p, s.cast[w], st)
	return st


func _free(p: RefCounted, st: Dictionary, tag: String, avatars: Dictionary) -> void:
	## Ação livre ou cena: a pose vem escolhida; aqui entram o objeto na mão, o contato com o outro e o lugar.
	var a: Dictionary = p.act
	var on: bool = s.now < p.fala_ate
	st["talking"] = on
	if a.get("indo", false):
		st["pose"] = "conversar" if on else "em_pe"
		return
	var pose := str(a.get("pose", "em_pe"))
	var id := str(a.get("livre", ""))
	st["act"] = id
	if a.get("molha", 0):
		st["wet"] = 1.0
	if a.has("y"):
		var fwd := Vector3(sin(p.yaw), 0, cos(p.yaw))
		st["pos"] = (st["pos"] as Vector3) + Vector3(0, float(a["y"]), 0) + (fwd * 0.72 if Acts.by.get(id, {}).get("dentro", 0) else Vector3.ZERO)
	if pose == "beber":
		st["prop"] = str(a.get("prop", "copo"))
	if on:
		pose = {"em_pe": "conversar", "ouvir": "conversar", "sentado": "sentado_falando"}.get(pose, pose)
	if tag in SEATED and pose in ["ouvir", "em_pe"]:
		pose = "sentado"
	st["pose"] = pose
	var q := int(a.get("alvo", -1))
	if q >= 0 and q != p.id and avatars.has(q) and s.cast[q].in_house():
		st["look_at"] = avatars[q].head_pos()
	elif id in CAMERA:
		st["to_cam"] = true
	for x: Dictionary in s.acts.pairs:
		if (x["a"] == p.id or x["b"] == p.id) and s.now >= float(x["t0"]) and s.now <= float(x["t1"]):
			var o: int = x["b"] if x["a"] == p.id else x["a"]
			if avatars.has(o) and s.cast[o].trip.is_empty():
				st["pair"] = {"kind": x["kind"], "role": "a" if x["a"] == p.id else "b", "partner": avatars[o], "t": (s.now - float(x["t0"])) / maxf(0.1, float(x["t1"]) - float(x["t0"]))}


static func _in_bed(tag: String) -> bool:
	return tag.begins_with("dormir")


func _side_by_side(p: RefCounted, q: RefCounted, st: Dictionary) -> void:
	## Casal na mesma cama: chegam perto do meio do colchão, virados um para o outro, debaixo da coberta.
	var d: Vector3 = q.loc - p.loc
	d.y = 0.0
	var gap := d.length()
	st["pose"] = "deitado_junto"
	st["cover"] = true
	st["lie_side"] = 1.0 if d.rotated(Vector3.UP, -p.yaw).x >= 0.0 else -1.0
	if gap > 0.3 and gap < 1.05:
		st["pos"] = p.loc + d / gap * (gap - 0.40) * 0.5


func _talk(p: RefCounted, c: Dictionary, st: Dictionary, sit: bool, tag: String, avatars: Dictionary) -> void:
	var d: Dictionary = Defs.db().inter_by[c["inter"]]
	var l := line_now(c)
	var on: bool = not l.is_empty() and l["id"] == p.id and s.now - float(l["t"]) < 1.2 + str(l["txt"]).length() * 0.035
	st["talking"] = on
	if on:
		st["words"] = l.txt
		st["phrase_t"] = (s.now - float(l.t)) / (1.2 + str(l.txt).length() * 0.035)
	st["clima"] = c.get("clima", "")
	var other: int = l["id"] if not l.is_empty() and l["id"] != p.id else (c["b"] if p.id == c["a"] else c["a"])
	if avatars.has(other) and is_instance_valid(avatars[other]):
		st["look_at"] = avatars[other].head_pos()
	var hot: bool = d["cat"] == "conflito" and not c["ok"]
	if sit:
		st["pose"] = "sentado_falando" if on else ("sentado_triste" if st["emotion"] in ["tristeza", "saudade", "solidao"] else "sentado")
	elif tag == "ducha":
		st["pose"] = "banho" if not on else "conversar"
		st["shower"] = true
		return
	elif tag in ["nadar", "piscina_borda", "sol"] or tag.begins_with("dormir"):
		st["pose"] = {"nadar": "boiar", "piscina_borda": "sentado_borda", "sol": "sol"}.get(tag, "deitado")
		return
	elif st["pose"] in ["bicicleta", "supino", "abdominal", "esteira"]:
		return                      # conversa sem parar o exercício
	elif hot:
		st["pose"] = "discutir" if on else "ouvir"
	elif not l.is_empty() and l["mv"] == "riso":
		st["pose"] = "rir"
	else:
		st["pose"] = "conversar" if on else "ouvir"
	if c["inter"] == "saudade_junto" and not sit:
		st["pose"] = "chorar"
	var pr := str(d["pair"])
	if pr == "" or (not c["ok"] and not pr in CLASH and pr != "separar") or (c["ok"] and pr in CLASH) or sit or not (p.id == c["a"] or p.id == c["b"]):
		return
	var q: int = c["b"] if p.id == c["a"] else c["a"]
	var qp: RefCounted = s.cast[q]
	if not avatars.has(q) or (qp.slot >= 0 and s.space.slots[qp.slot]["tag"] != "conversar" and s.space.slots[qp.slot]["tag"] != "dancar"):
		return
	var dur: float = float(c["t1"]) - float(c["t0"])
	var ln: float = PAIR_LEN.get(pr, dur)
	ln = minf(ln, dur)
	var t0: float = float(c["t0"]) + (dur - ln) * 0.6
	var t = (s.now - t0) / maxf(0.1, ln)
	if t >= 0.0 and t <= 1.0:
		st["pair"] = {"kind": pr, "role": "a" if p.id == c["a"] else "b", "partner": avatars[q], "t": t}
