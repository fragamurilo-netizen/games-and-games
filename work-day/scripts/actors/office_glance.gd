extends RefCounted
## Um olhar no corredor é passageiro. Só aparece entre pessoas próximas
## que possam se ver. Nada aqui decide interesse ou altera uma relação.

const B = preload("res://scripts/actors/body/bones.gd")
const MAX_DISTANCE := 3.5
var kind := ""
var weight := 0.0
var peer: Worker
var _next_check := -1.0
var _cursor := 0
var _since := 0.0
var _available := -1.0
var _age := 0.0
var _yaw := 0.0
var _pitch := 0.0
var _hold := 0.0
var _nod := 0.0
var _break := 0.0
var _side := 1.0
var _recheck := -1.0


# Uma consulta curta por intervalo. Alterna os candidatos para não percorrer
# todos os pares por quadro. O relógio do jogo também congela durante a pausa.
func poll(workers: Dictionary, boss: Worker) -> void:
	var clock := boss.sim.abs_min
	if clock < _next_check or workers.is_empty() or not boss.sim.pending_event.is_empty():
		return
	_next_check = clock + 0.18
	var crew := workers.values()
	for i in 3:
		var first: Worker = boss if i == 0 else crew[_cursor % crew.size()]
		if i > 0:
			_cursor += 1
		if not _available_for(first, clock):
			continue
		for second: Worker in crew:
			if second != first and _available_for(second, clock) and begin(first, second):
				return


static func _available_for(w: Worker, now: float) -> bool:
	return w.anim != null and w.anim.glance._available <= now and _free(w)


static func _free(w: Worker) -> bool:
	if not w.visible or w.anim == null or w.anim.lod >= 3 or not w.chat_performance.is_empty():
		return false
	if w.anim.pose not in ["andar", "em_pe", "sentado_mesa", "sentado", "digitar", "relaxar"]:
		return false
	if w.is_boss:
		return not w.sim.boss.talking and w.sim.boss.task.is_empty() and not w.sim.boss.get("offsite", false)
	var e := w.emp
	return e.status == "presente" and e.idade >= 22 and not e.ocupado_chefe and not e.talking and e.fala.is_empty() and not e.mente.has("listener")


static func _visible(a: Worker, b: Worker) -> bool:
	var axis := b.global_position - a.global_position
	var d := axis.length_squared()
	if d < 0.42 or d > MAX_DISTANCE * MAX_DISTANCE:
		return false
	axis = axis.normalized()
	if a.global_basis.z.dot(axis) < 0.06 or b.global_basis.z.dot(-axis) < 0.06:
		return false
	var layout := a.sim.layout
	for w: Worker in [a, b]:
		var room := layout.room_at(w.global_position)
		if room.is_empty() or OfficePerception._private_room(layout, room):
			return false
	return OfficePerception._barriers(layout, a.global_position, b.global_position).x == 0


static func _limited(a: Worker, b: Worker) -> bool:
	if a.is_boss or b.is_boss:
		var person := b.emp if a.is_boss else a.emp
		return person.recusou or person.assedio > 0 or person.mente.get("boss_bond", {}).get("stage", "") in ["boundary", "report", "ended"]
	var rel: Dictionary = a.emp.relacoes.get(b.emp.id, {})
	return rel.get("blocked", false) or rel.get("boundary", false) or rel.get("turned_down", false)


static func _feeling(a: Worker, b: Worker) -> Dictionary:
	var feelings := a.sim.social.feelings
	return feelings.player(b.emp) if a.is_boss else feelings.read(a.emp, b.emp)


static func begin(a: Worker, b: Worker) -> bool:
	if not _visible(a, b) or _limited(a, b) or _limited(b, a):
		return false
	var x := _feeling(a, b)
	var y := _feeling(b, a)
	if x.boundary or x.blocked or y.boundary or y.blocked:
		return false
	var rules: Dictionary = a.sim.social.feelings.rules
	var first := "notice"
	var second := "notice"
	if minf(x.sympathy, y.sympathy) <= rules.dislike:
		first = _reserve(x.sympathy, rules)
		second = _reserve(y.sympathy, rules)
	elif minf(x.interest, y.interest) >= rules.interest:
		first = "shared"
		second = "shared"
	elif minf(x.sympathy, y.sympathy) >= rules.like:
		first = "friendly"
		second = "friendly"
	elif not a.is_boss or not a.sim.boss.moving:
		return false
	# O olhar que inicia e o de volta têm velocidades e tempos de saída próprios.
	a.anim.glance.start(b, first, a.sim.abs_min, a.anim._var)
	b.anim.glance.start(a, second, a.sim.abs_min + 0.14, b.anim._var)
	return true


static func _reserve(sympathy: float, rules: Dictionary) -> String:
	if sympathy <= rules.hate:
		return "cold"
	return "avoid" if sympathy <= rules.dislike else "notice"


func start(other: Worker, tone: String, now: float, variation: float) -> void:
	peer = other
	kind = tone
	_since = now
	_recheck = now + 0.13
	_available = now + lerpf(9.0, 18.0, variation)
	_side = 1.0 if variation < 0.5 else -1.0


func update(w: Worker, dt: float) -> void:
	if kind.is_empty():
		return
	var a := w.anim
	var now := w.sim.abs_min
	_age = (now - _since) * 1.5
	var cancel := not is_instance_valid(peer) or not _free(w) or not _free(peer) or not w.sim.pending_event.is_empty() or not a.social_cue.is_empty()
	if not cancel:
		cancel = _limited(w, peer) or _limited(peer, w)
	if not cancel and now >= _recheck:
		_recheck = now + 0.13
		cancel = not _visible(w, peer)
		if not cancel and kind == "shared":
			cancel = minf(_feeling(w, peer).interest, _feeling(peer, w).interest) < w.sim.social.feelings.rules.interest
	if cancel or _age > 2.3:
		kind = ""
		weight = 0.0
		peer = null
		return
	var d := peer.global_position - w.global_position
	var yaw_target := clampf(rad_to_deg(angle_difference(w._yaw, atan2(d.x, d.z))), -68.0, 68.0)
	var height := w.head_h * 0.92 + a._cur_root.y - peer.head_h * 0.92 - peer.anim._cur_root.y
	var pitch_target := clampf(rad_to_deg(atan2(height, d.length())), -21.0, 21.0)
	var f := 1.0 - exp(-12.0 * maxf(dt, 0.0))
	_yaw = lerpf(_yaw, yaw_target, f)
	_pitch = lerpf(_pitch, pitch_target, f)
	var tense := kind in ["avoid", "cold"]
	var end := 1.37 if tense else (2.12 if kind == "shared" else 1.69)
	weight = smoothstep(0.0, 0.13, _age) * (1.0 - smoothstep(end - 0.39, end, _age))
	if weight <= 0.0:
		return
	_hold = smoothstep(0.07, 0.36, _age) * weight
	_nod = smoothstep(0.38, 0.55, _age) * (1.0 - smoothstep(0.57, 0.87, _age))
	_break = smoothstep(0.27 if tense else 0.93, 0.58 if tense else 1.27, _age)
	if a.face_on:
		a.emo = a.emo.duplicate()
		var amount := (0.92 if tense else 0.82) * _hold
		var smile := 0.67 if kind == "shared" else 0.45
		if kind != "notice":
			a.emo.sorriso = lerpf(a._e("sorriso"), -0.51 if tense else smile, amount)
			a.emo.franze = lerpf(a._e("franze"), (0.92 if kind == "cold" else 0.58) if tense else 0.0, amount)
			a.emo.sobrancelha = lerpf(a._e("sobrancelha"), -0.21 if tense else 0.41, amount)
		a.emo.palpebra = a._e("palpebra") + 4.2 * _hold * _break


func pose(a: HumanAnimator, r: Array) -> void:
	var tense := kind in ["avoid", "cold"]
	var shy := kind == "shared"
	var direction := -signf(_yaw) if absf(_yaw) > 2.0 else _side
	var away := 24.0 if kind == "cold" else 13.0
	var turn := _yaw * (1.0 - _break) + (away * direction * _break if tense else 0.0)
	var nod := (0.0 if tense else (6.8 if kind == "friendly" else 3.5)) * _nod
	var tuck := _break * (8.0 if shy else 2.7)
	var tilt := (6.0 if shy else -3.5) * _hold * _side
	var chest := 0.12 if a.pose == "andar" else 0.21
	r[B.PEITO] *= a.qy(turn * chest * _hold) * a.qx((-3.7 if tense else 1.5) * _hold)
	r[B.PESCOCO] *= a.qy(turn * 0.18 * _hold)
	r[B.CABECA] *= a.qy(turn * (0.68 - chest) * _hold) * a.qz(tilt) * a.qx((_pitch * 0.67 + nod + tuck) * _hold)
	# Olhos iniciam o desvio antes da cabeça. A digitação perde o ritmo por um instante.
	a._eye_lead = a._eye_lead.lerp(Vector2(clampf(turn * 0.34, -15.0, 15.0), -_pitch * 0.33 - tuck), weight)
	a.finger_tap *= 1.0 - 0.79 * _hold
	if tense:
		r[B.OMBRO_E] *= a.qz(3.4 * _hold)
		r[B.OMBRO_D] *= a.qz(-3.4 * _hold)
