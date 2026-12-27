extends RefCounted
## Encena a simulação: traduz o estado de cada pessoa (atividade, conversa, viagem) em posição, pose e par
## para o corpo. Não decide nada; se a câmera não olhar, a temporada acontece igual.

const Defs = preload("res://scripts/reality/sim/defs.gd")
const SEATED := ["sentar", "comer", "jogo", "confessar", "vaso"]
## Quanto dura (em minutos de jogo) o contato de cada par; 0 = a conversa toda.
## Pares de confronto: aparecem quando a conversa dá errado.
const CLASH := ["discussao", "cara_a_cara", "empurrao", "copo_na_cara"]
const PAIR_LEN := {"empurrao": 2.0, "copo_na_cara": 2.2, "separar": 5.0, "abraco": 3.2, "beijo": 3.4, "aperto_mao": 1.6, "high_five": 1.3, "consolar": 6.0, "sussurrar": 5.0}

var s: RefCounted
var _paths: Dictionary = {}       # id -> {k: chave da viagem, pts, len}


func setup(season: RefCounted) -> void:
	s = season
	_paths.clear()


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
	var c: Dictionary = _paths.get(p.id, {})
	if c.is_empty() or c["k"] != k:
		var from: Vector3 = p.trip["de"]
		var pts := PackedVector3Array([from])
		if s.space.layout != null:
			pts.append_array(s.space.layout.path(from, p.trip["para"]))
		else:
			pts.append(p.trip["para"])
		var len := 0.0
		for i in range(1, pts.size()):
			len += pts[i].distance_to(pts[i - 1])
		c = {"k": k, "pts": pts, "len": len}
		_paths[p.id] = c
	var f := clampf((s.now - k) / maxf(0.01, float(p.trip["t1"]) - k), 0.0, 1.0)
	var d: float = c["len"] * f
	var pts: PackedVector3Array = c["pts"]
	for i in range(1, pts.size()):
		var g := pts[i].distance_to(pts[i - 1])
		if d <= g or i == pts.size() - 1:
			var dir := pts[i] - pts[i - 1]
			return [pts[i - 1].lerp(pts[i], clampf(d / maxf(g, 0.001), 0.0, 1.0)), atan2(dir.x, dir.z) if dir.length() > 0.02 else p.yaw, true]
		d -= g
	return [p.loc, p.yaw, false]


func state(p: RefCounted, avatars: Dictionary) -> Dictionary:
	var tr := travel(p)
	var moving: bool = tr[2]
	var body: Dictionary = s.climate.visual_state(p)
	var st := {"pos": tr[0], "yaw": tr[1], "moving": moving, "visible": p.in_house(), "talking": false, "emotion": p.emotion(), "emo_w": p.emo_level(), "energy": p.needs[3], "stress": p.emo[16],
		"seat": -1.0, "prop": "", "cover": false, "shower": false, "lie_side": 1.0, "look_at": Vector3.INF, "sweat": body.sweat, "tan": body.tan, "burn": body.burn,
		"wet": body.wet, "wet_hair": body.wet_hair, "heat": body.heat, "flush": body.flush, "exertion": body.exertion, "spf": body.spf,
		"pace": p.act.get("ritmo", 1.0), "drunk": p.drunk, "warp": false, "pair": {}, "pose": "andar" if moving else "em_pe"}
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
		if tag == "treinar" and slot.get("pose", "") in ["saco", "bicicleta", "abdominal"]:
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
			_talk(p, c, st, sit, tag, avatars)
			return st
	st["pose"] = base
	if base == "banho" and tag == "banho" and p.room == "W" and p.act.get("id", "") == "banho" \
		and s.cfg.get("gravura", false) and s.cfg.get("adulto", false) and p.idade >= 22 \
		and p.conv < 0 and not p.act.has("dupla") and s.now >= p.act.ini and s.now < p.act.ate:
		st.gravura = true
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
