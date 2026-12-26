class_name OfficeInteractionVisual
extends RefCounted
## Apresentação leitura-apenas. Inferência de locutor/ouvinte a partir do vínculo ativo
## e da fala com prazo do OfficeSim; nunca agenda ação, afeto, memória ou transferência.

const SAMPLE := 0.17
const DISTANCE := 4.0
const MUG_LAYER := 20
const EVENT_CUES := ["atento", "apreensivo", "aliviado", "discorda", "surpreso", "explica", "idea", "weigh", "stop", "hesitate"]
static var _shell: CylinderMesh
static var _liquid: CylinderMesh
static var _loop: TorusMesh
static var _ceramic: StandardMaterial3D
static var _coffee: StandardMaterial3D
var _peer: Employee
var _sample_remaining := 0.0
var _own_speaks_until := -1.0
var _peer_speaks_until := -1.0
var _last_line := ""
var _last_line_end := -1.0
var _mug: Node3D
var _speak_mix := 0.0
var _listen_mix := 0.0
var _attention := 0.0
var _mood_mix := 0.0
var _cue_kind := ""
var _cue_source := ""
var _cue_mix := 0.0
var _observed: Dictionary = {}
var _observation_poll := 0.0


func update(w: Worker, state: Dictionary, real_dt: float) -> void:
	var sim := w.sim
	var a := w.anim
	if sim == null or a == null:
		return
	var meeting := w.chat_performance
	if meeting.is_empty() and state.talking:
		meeting = sim.encounter("boss" if w.is_boss else w.emp.id)
	if state.moving or not sim.pending_event.is_empty():
		meeting = {}
	if not meeting.is_empty() or a.encounter.weight > 0.0:
		a.encounter.sample(w, meeting, real_dt)
	var to: Vector3 = meeting.position if not meeting.is_empty() else _look_target(w, real_dt)
	var cue := _active_cue(w) if not bool(state.get("moving", false)) else {}
	if cue.is_empty() and not bool(state.get("moving", false)) and sim.pending_event.is_empty() and not to.is_finite():
		cue = _observed_cue(w, real_dt)
	if not cue.is_empty() and cue.has("look"):
		to = cue["look"]
	var angle := 0.0
	var attending := to.is_finite() and not bool(state.get("moving", false))
	if attending:
		var vec := to - w.global_position
		if vec.length_squared() > DISTANCE * DISTANCE or vec.length_squared() < 0.01:
			attending = false
		else:
			angle = clampf(angle_difference(w._yaw, atan2(vec.x, vec.z)), -0.72, 0.72)
	var speak: bool = meeting.speaking if not meeting.is_empty() else _line_active(w, str(state.get("fala", "")))
	var f := 1.0 - exp(-11.0 * maxf(real_dt, 0.0))
	_attention = lerpf(_attention, angle if attending else 0.0, f)
	_speak_mix = lerpf(_speak_mix, 1.0 if attending and speak else 0.0, f)
	_listen_mix = lerpf(_listen_mix, 1.0 if attending and not speak else 0.0, f)
	_mood_mix = lerpf(_mood_mix, clampf(float(state.get("mood", 0.0)), -1.0, 1.0), f)
	a.social_yaw = _attention
	a.social_speak = _speak_mix
	a.social_listen = _listen_mix
	a.social_mood = _mood_mix
	_update_reaction(w, cue, real_dt, f)
	a.talking = speak and w.sim.pending_event.is_empty()
	var sipping := 0.0
	if w.is_boss:
		var time_left := float(w.sim.boss.get("coffee_sip_until", -1.0)) - w.sim.abs_min
		if time_left > 0.0:
			sipping = sin(clampf(1.0 - time_left, 0.01, 0.99) * PI)
	a.office_cup_sip = sipping
	a.office_cup = owns_cup(w) or sipping > 0.0
	if a.encounter.weight > 0.0 and a.face_on:
		a.encounter.expression(a)


# O relógio da simulação para durante a escolha. Só o gesto usa tempo de tela.
func _update_reaction(w: Worker, cue: Dictionary, dt: float, blend: float) -> void:
	var a := w.anim
	if not cue.is_empty():
		var source := str(w.sim.pending_event.get("id", ""))
		if _cue_kind != cue.kind or _cue_source != source:
			_cue_kind = cue.kind
			_cue_source = source
			a.social_cue_time = -0.38 if cue.get("reply", false) else 0.0
			_cue_mix = 0.0
	var active := not cue.is_empty()
	if active or _cue_mix > 0.0:
		a.social_cue_time += maxf(0.0, dt)
	_cue_mix = lerpf(_cue_mix, 1.0 if active and a.social_cue_time >= 0.0 else 0.0, blend)
	if not active and _cue_mix < 0.003:
		_cue_kind = ""
		_cue_mix = 0.0
	a.social_cue = _cue_kind if _cue_mix > 0.003 else ""
	a.social_cue_weight = _cue_mix
	if _cue_mix <= 0.003 or not a.face_on or _cue_source.is_empty():
		return
	# A camada de expressão de cada pessoa fornece sua própria base a cada quadro.
	# A reação temporária nunca altera o estado emocional da simulação.
	var accent := _cue_mix * (1.0 - smoothstep(0.45, 2.0, a.social_cue_time) * 0.7)
	a.emo = w.expr.params.duplicate()
	match _cue_kind:
		"idea", "aliviado":
			a.emo["sorriso"] = lerpf(a._e("sorriso"), 0.60, accent)
			a.emo["sobrancelha"] = lerpf(a._e("sobrancelha"), 0.40, accent)
		"weigh":
			a.emo["sobrancelha"] = lerpf(a._e("sobrancelha"), 0.32, accent)
			a.emo["franze"] = lerpf(a._e("franze"), 0.40, accent)
		"stop", "discorda":
			a.emo["franze"] = lerpf(a._e("franze"), 0.72, accent)
		"hesitate", "apreensivo":
			a.emo["inclina_sob"] = lerpf(a._e("inclina_sob"), 0.85, accent)
			a.emo["sorriso"] = lerpf(a._e("sorriso"), -0.52, accent)
		"surpreso":
			a.emo["boca_abre"] = lerpf(a._e("boca_abre"), 6.0, accent)
			a.emo["sobrancelha"] = lerpf(a._e("sobrancelha"), 0.85, accent)


func _observed_cue(w: Worker, dt: float) -> Dictionary:
	if w.is_boss or not is_instance_valid(w.emp) or w.emp.status != "presente" or w.emp.ocupado_chefe or w.emp.talking:
		return {}
	_observation_poll -= dt
	if _observation_poll <= 0.0:
		_observation_poll = SAMPLE + float(absi(w.emp.id.hash()) % 70) * 0.001
		_observed = w.sim.perception.reaction(w.emp.id, w.sim.abs_min)
	if _observed.is_empty() or w.sim.abs_min >= float(_observed.get("expires", -1.0)):
		return {}
	var kind := str(_observed["cue"])
	if not kind in ["atento", "apreensivo"]:
		return {}
	var result := {"kind": kind}
	if _observed["sense"] == "seen":
		# Um som abafado não faz a pessoa mirar para uma posição conhecida atrás da parede.
		result["look"] = _observed["origin"]
	return result


func _active_cue(w: Worker) -> Dictionary:
	var pending: Dictionary = w.sim.pending_event
	if pending.is_empty():
		return {}
	var definition: Dictionary = DB.events.get(str(pending.get("id", "")), {})
	var cue: Variant = definition.get("cue", {})
	if not cue is Dictionary or cue.is_empty():
		return {}
	var kind := str(cue.get("kind", ""))
	var actor := str(cue.get("actor", ""))
	if kind not in EVENT_CUES or actor not in ["a", "b", "chefe"]:
		return {}
	var roles: Dictionary = pending.get("roles", {})
	var toward := str(cue.get("toward", ""))
	var reply := false
	if cue.has("reply") and ((toward == "chefe" and w.is_boss) or (toward in ["a", "b"] and roles.get(toward) == w.emp)):
		kind = str(cue.reply)
		if kind not in EVENT_CUES:
			return {}
		reply = true
		var speaker := actor
		actor = toward
		toward = speaker
	if actor == "chefe":
		if not w.is_boss:
			return {}
	elif not is_instance_valid(w.emp) or roles.get(actor) != w.emp or not w.emp.present():
		return {}
	var result := {"kind": kind, "reply": reply}
	if toward == "chefe" and not w.is_boss:
		result["look"] = w.sim.boss["pos"]
	elif toward in ["a", "b"] and toward != actor:
		var peer: Employee = roles.get(toward)
		if is_instance_valid(peer) and peer.present():
			result["look"] = peer.pos
	return result


func _line_active(w: Worker, line: String) -> bool:
	var stamp := float(w.sim.boss.get("fala_ate", -1.0)) if w.is_boss else w.emp.fala_ate
	if line.is_empty() or stamp < w.sim.abs_min:
		_last_line = ""
		_last_line_end = -1.0
		return false
	if line != _last_line or not is_equal_approx(stamp, _last_line_end):
		_last_line = line
		_last_line_end = stamp
		# Uma fala é uma janela, não uma boca que se move enquanto o balão estiver no ar.
		_own_speaks_until = w.sim.abs_min + clampf(float(line.length()) * 0.048, 0.85, 2.25)
		_peer_speaks_until = w.sim.abs_min + 0.24 if not w.is_boss and w.emp.ocupado_chefe and not str(w.sim.boss.get("fala", "")).is_empty() else -1.0
	return w.sim.abs_min <= _own_speaks_until and w.sim.abs_min >= _peer_speaks_until


func _look_target(w: Worker, dt: float) -> Vector3:
	var s := w.sim
	if w.is_boss:
		if not bool(s.boss.get("talking", false)):
			return Vector3.INF
		var task: Dictionary = s.boss.get("task", {})
		var employee: Employee = s.by_id.get(str(task.get("alvo", "")))
		return employee.pos if is_instance_valid(employee) and employee.present() else Vector3.INF
	var e := w.emp
	if not is_instance_valid(e):
		return Vector3.INF
	if e.ocupado_chefe and bool(s.boss.get("talking", false)):
		return s.boss["pos"]
	if not e.talking:
		_peer = null
		return Vector3.INF
	if e.phase == "fazendo" and is_instance_valid(e.partner) and e.partner.present() and not e.partner.moving:
		return e.partner.pos
	_sample_remaining -= dt
	if _sample_remaining <= 0.0:
		# Só ouvintes sem par direto consultam a equipe e só algumas vezes por segundo.
		_sample_remaining = SAMPLE + float(absi(e.id.hash()) % 80) * 0.001
		_peer = null
		for other: Employee in s.staff:
			if other != e and other.partner == e and other.present() and other.phase == "fazendo" and not other.moving:
				_peer = other
				break
	if is_instance_valid(_peer) and _peer.partner == e and _peer.present() and not _peer.moving and _peer.phase == "fazendo":
		return _peer.pos
	return Vector3.INF


static func owns_cup(w: Worker) -> bool:
	if w.is_boss:
		var cup: Variant = w.sim.boss.get("coffee", {})
		return cup is Dictionary and not cup.is_empty()
	return is_instance_valid(w.emp) and w.emp.doing("favor_levar_cafe")


func sync_cup(w: Worker) -> void:
	if not is_instance_valid(w.anim) or not w.anim.office_cup or not w.visible:
		if is_instance_valid(_mug):
			_mug.visible = false
		return
	if not is_instance_valid(_mug):
		_build_mug(w)
	var bones := w.anim.sk
	var index := bones.find_bone("mao_d")
	if index < 0:
		_mug.visible = false
		return
	var hand := bones.global_transform * bones.get_bone_global_pose(index)
	_mug.global_position = hand.origin + w.global_basis * Vector3(-0.035, 0.025, 0.041)
	_mug.global_rotation = Vector3(0.0, w._yaw, 0.0)
	_mug.visible = true


func _build_mug(w: Worker) -> void:
	if _shell == null:
		_ceramic = StandardMaterial3D.new()
		_ceramic.albedo_color = Color(0.79, 0.81, 0.78)
		_ceramic.roughness = 0.38
		_coffee = StandardMaterial3D.new()
		_coffee.albedo_color = Color(0.12, 0.055, 0.028)
		_coffee.roughness = 0.4
		_shell = CylinderMesh.new()
		_shell.top_radius = 0.033
		_shell.bottom_radius = 0.025
		_shell.height = 0.064
		_shell.radial_segments = 12
		_shell.rings = 1
		_shell.material = _ceramic
		_liquid = CylinderMesh.new()
		_liquid.top_radius = 0.025
		_liquid.bottom_radius = 0.025
		_liquid.height = 0.003
		_liquid.radial_segments = 12
		_liquid.rings = 1
		_liquid.material = _coffee
		_loop = TorusMesh.new()
		_loop.inner_radius = 0.013
		_loop.outer_radius = 0.022
		_loop.rings = 12
		_loop.ring_segments = 6
		_loop.material = _ceramic
	_mug = Node3D.new()
	_mug.name = "XicaraEmUso"
	w.add_child(_mug)
	_mug.top_level = true
	for part: Mesh in [_shell, _liquid, _loop]:
		var instance := MeshInstance3D.new()
		instance.mesh = part
		if part == _liquid:
			instance.position.y = 0.032
		elif part == _loop:
			instance.position.x = 0.036
			instance.rotation.x = PI * 0.5
		if w.is_boss:
			instance.layers = 1 << (MUG_LAYER - 1)
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_mug.add_child(instance)
