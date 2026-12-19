extends RefCounted
## Duas pessoas usam o mesmo relógio. O convite acontece antes da resposta.
## Nenhuma reação muda a posição, o consentimento ou os vínculos da simulação.

const B = preload("res://scripts/actors/body/bones.gd")
const INVITES := ["sair_junto", "ask_out", "peer_date", "start_relationship", "bond_invite"]
const FLIRTS := ["flertar", "peer_flirt"]
const SECONDS_PER_MINUTE := 1.5

var weight := 0.0
var mood := ""
var kind := ""
var speaking := false
var reply := false
var elapsed := 0.0
var answer := 0.0
var yaw := 0.0
var pitch := 0.0
var reach := 0.0
var eyes := Vector2.ZERO
var curl := Vector2.ZERO
var emphasis := 0.0
var _shift := 0.0
var _accent := 0.0
var _hand := 1


func sample(w: Worker, meeting: Dictionary, dt: float) -> void:
	if meeting.is_empty():
		weight = maxf(0.0, weight - dt * 4.5)
		speaking = false
		return
	var boss_peer := str(meeting.other) == "boss"
	var peer: Employee = w.sim.by_id.get(meeting.other)
	var height := 1.72
	var seated := false
	if boss_peer:
		height = float(w.sim.boss.aparencia.get("altura", height))
		seated = not w.sim.boss.moving and HumanAnimator.is_seated_pose(w.sim.boss.pose)
	elif peer != null:
		height = float(peer.aparencia.get("altura", height))
		seated = not peer.moving and (HumanAnimator.is_seated_pose(peer.pose) or HumanAnimator.is_seated_pose(str(peer.slot.get("pose", ""))))
	var distance := w.global_position.distance_to(meeting.position)
	var eye_level := w.anim.H * 0.92 + w.anim._cur_root.y
	var other_level := height * 0.92 - (0.37 if seated else 0.0)
	yaw = clampf(rad_to_deg(angle_difference(w._yaw, float(meeting.yaw))), -96.0, 96.0)
	pitch = clampf(rad_to_deg(atan2(eye_level - other_level, maxf(0.65, distance))), -29.0, 29.0)
	reach = smoothstep(0.55, 1.14, distance)
	var continuing_chat: bool = kind == "chat" and meeting.kind == "chat" and weight >= 0.98
	mood = meeting.mood
	kind = meeting.kind
	speaking = meeting.speaking
	reply = meeting.role == "reply"
	elapsed = maxf(0.0, float(meeting.elapsed) * SECONDS_PER_MINUTE)
	var length := float(meeting.duration) * SECONDS_PER_MINUTE
	answer = elapsed - length * (0.4 if w.is_boss or boss_peer else 0.5)
	# Quem fez a pergunta espera o interlocutor começar a responder.
	if not reply:
		answer -= 0.26
	_hand = 1 if w.anim._var < 0.5 or w.anim.office_cup else -1
	weight = 1.0 if continuing_chat else smoothstep(0.0, 0.32, elapsed) * smoothstep(0.0, 0.37, length - elapsed)
	_shift = smoothstep(-0.06, 0.37, answer)
	_accent = _pulse(answer, 0.03, 0.4, 0.88, 1.65)
	emphasis = _accent if reply else _pulse(elapsed, 0.04, 0.4, 0.87, 1.48) * (1.0 - _shift)


static func _pulse(t: float, start: float, peak: float, hold: float, end: float) -> float:
	return smoothstep(start, peak, t) * (1.0 - smoothstep(hold, end, t))


func expression(a: HumanAnimator) -> void:
	# Mistura só a expressão do quadro com o humor de base. A expressão de
	# quem escuta não revela a resposta antes do fim da pergunta.
	var smile := 0.0
	var brow := 0.15
	var furrow := 0.0
	var worry := 0.0
	var lids := 0.0
	if not reply and (kind in FLIRTS or kind in INVITES):
		smile = 0.42
	if mood == "support":
		worry = 0.63
		furrow = 0.18
		lids = 2.0
	match mood:
		"boundary", "tense":
			var strong := mood == "tense"
			smile = lerpf(smile, -0.64 if strong else -0.27, _shift)
			furrow = (0.81 if strong else 0.47) * _shift
			worry = (0.92 if strong else 0.26) * _shift
			lids = 2.6 * _shift
		"hesitant":
			worry = 0.7 * _shift
			furrow = 0.29 * _shift
			lids = 3.8 * _accent
			smile = lerpf(smile, -0.16, _shift)
		"warm", "friendly":
			smile = lerpf(smile, 0.68 + 0.16 * _accent, _shift)
			brow += 0.44 * _accent
			lids = 1.8 * _accent
		"support":
			smile = 0.35 * _shift
			worry *= 1.0 - 0.72 * _shift
	var f := 0.9 * weight
	a.emo = a.emo.duplicate()
	a.emo.sorriso = lerpf(a._e("sorriso"), smile, f)
	a.emo.sobrancelha = lerpf(a._e("sobrancelha"), brow, f)
	a.emo.inclina_sob = lerpf(a._e("inclina_sob"), worry, f)
	a.emo.franze = lerpf(a._e("franze"), furrow, f)
	a.emo.palpebra = lerpf(a._e("palpebra"), lids, f)
	a.emo.boca_abre = lerpf(a._e("boca_abre"), 0.0, f)


func pose(a: HumanAnimator, r: Array, root: Vector3) -> void:
	var sitting := HumanAnimator.is_seated_pose(a.pose)
	var s := _hand
	var h := float(s)
	var listen := 0.42 if speaking else 1.0
	var nod := _pulse(answer, 0.06, 0.27, 0.30, 0.55)
	var follow := _pulse(answer, 0.56, 0.73, 0.75, 1.05)
	var beat := 0.5 + 0.5 * sin(elapsed * 4.5 + a._var * 3.0)
	var lead_in := _pulse(elapsed, 0.12, 0.58, 0.83, 1.52) * (1.0 - _shift)
	var lead := 0.0 if reply else lead_in
	var after := _pulse(answer, 1.74, 2.56, 2.92, 3.78)
	var waiting := _pulse(elapsed, 1.79, 2.34, 2.75, 3.38) * (1.0 - _shift)
	if not reply:
		lead += waiting * 0.47
	var tilt := h * (2.2 * listen + 2.5 * beat)
	var chin := 2.0 * listen + 4.0 * nod + listen * (waiting * 3.8 + after * 4.1)
	var away := 0.0
	var lean := 2.5 * listen + 1.5 * beat
	var turn := 0.0
	var lift := 0.0
	var eye_dip := 0.0
	var eye_side := 0.0
	var open := 0.0
	var palm := 0.0
	var chest := 0.0
	var guard := 0.0
	var wave := 0.0
	if kind in INVITES:
		open = lead
		turn = -6.0 * h * lead
		chin -= 4.5 * lead
	elif kind in FLIRTS:
		tilt += h * 5.0 * lead
		chest = 0.75 * lead
		eye_dip = _pulse(elapsed, 0.05, 0.28, 0.45, 0.77) * (1.0 - _shift)
	else:
		open = 0.63 * lead
	match mood:
		"warm":
			if kind in FLIRTS:
				var glance := _pulse(answer, -0.09, 0.23, 0.34, 0.73)
				eye_dip = maxf(eye_dip, glance)
				eye_side = 0.71 * glance
				tilt += h * 7.5 * _accent
				chin += 6.0 * glance - 3.0 * follow
				chest += _accent * (0.96 if reply else 0.48)
			else:
				chin += 9.0 * nod + 8.0 * follow
				open += (0.95 if reply else 0.36) * _accent
				wave = 0.5 * _accent if reply else 0.0
			lean += 3.0 * _accent * reach
			if reply:
				open += after * 0.63
			else:
				chest += after * 0.51
		"friendly":
			# Aceno aberto, seguido do aceno menor de volta.
			if kind == "chat":
				open = 0.52 * (_accent + 0.46 * after if reply else lead)
				chin += 2.5 * nod
			else:
				wave = (0.87 * _accent if reply else lead + 0.41 * follow)
				chin += 6.0 * nod - 4.0 * follow
				lift = 3.2 * wave
				open *= 0.45
		"hesitant":
			# Uma resposta interrompida. O olhar se desvia antes da cabeça.
			eye_side = _pulse(answer, -0.12, 0.08, 0.65, 1.14)
			eye_dip = _pulse(answer, 0.1, 0.36, 0.58, 1.0)
			away = h * 15.0 * _accent
			tilt += h * 5.0 * _accent
			lift = 5.0 * _accent
			open += 0.56 * nod if reply else 0.0
			chest += (0.84 if reply else 0.37) * _pulse(answer, 0.36, 0.69, 0.93, 1.5)
			lean -= 5.5 * _accent
		"boundary", "tense":
			# A recusa interrompe a mão que oferecia. A outra pessoa se
			# recolhe e dá espaço. Nunca há uma segunda tentativa de toque.
			var strong := mood == "tense"
			lean -= (10.0 if strong else 7.0) * _shift
			turn += h * _shift * (18.0 if strong else 12.0)
			if reply:
				palm = _pulse(answer, -0.07, 0.31, 0.96, 1.63)
				away = sin(answer * 12.3) * 13.0 * _pulse(answer, 0.0, 0.15, 0.67, 0.95)
				guard = smoothstep(0.53, 1.29, answer) * (0.94 if strong else 0.65)
				lift = (6.0 if strong else 3.0) * _accent
			else:
				guard = _shift * 0.58
				chin += 6.0 * _accent
				eye_dip = _accent
			if strong:
				away += h * 19.0 * smoothstep(0.8, 1.23, answer)
				eye_side = smoothstep(0.59, 0.95, answer)
		"support":
			lean += 3.7 * (1.0 - _shift)
			if reply:
				eye_dip = 1.0 - smoothstep(-0.3, 0.18, answer)
				chin += 8.0 * eye_dip + 6.0 * nod
				chest = _accent
				open += 0.5 * after
			else:
				open = 0.93 * lead
				chin += 4.0 * follow
				tilt += h * 5.0 * lead
		_:
			open += 0.58 * _accent if reply else 0.0
	# As pernas e o assento são do movimento de base. Contrarrotação do
	# pescoço deixa o rosto no interlocutor mesmo com os ombros de lado.
	var torso_yaw := clampf(yaw * 0.34 + turn, -34.0, 34.0)
	var face_yaw := clampf(yaw * 0.89 + away - torso_yaw, -54.0, 54.0)
	var face_pitch := clampf(pitch * 0.83 - lean + chin + 4.0 * eye_dip, -29.0, 32.0)
	lean += sin(a.t * 1.85) * 0.93
	_blend(r, B.COLUNA, a.qy(0.46 * torso_yaw) * a.qx(0.63 * lean), weight)
	_blend(r, B.PEITO, a.qy(0.54 * torso_yaw) * a.qx(0.37 * lean), weight)
	_blend(r, B.PESCOCO, a.qy(0.3 * face_yaw) * a.qx(0.28 * face_pitch), weight)
	_blend(r, B.CABECA, a.qy(0.7 * face_yaw) * a.qx(0.72 * face_pitch) * a.qz(tilt), weight)
	_blend(r, B.OMBRO_E, a.qz(lift + 1.5 * beat), weight)
	_blend(r, B.OMBRO_D, a.qz(-lift - 1.0 + 0.8 * beat), weight)
	eyes = Vector2(clampf(0.11 * yaw + h * 10.0 * eye_side, -16.0, 16.0), -pitch * 0.17 - 9.0 * eye_dip)
	a._accent = lerpf(a._accent, emphasis, weight)
	a.finger_tap *= 1.0 - weight
	curl = Vector2(0.18, 0.18)
	var stress := 0.1 * sin(a.t * 9.0) if mood == "hesitant" else 0.0
	for side: int in [1, -1]:
		if side < 0 and a.office_cup:
			continue
		var main := side == s
		var lift_hand := clampf(maxf(palm, wave), 0.0, 1.0) if main else 0.0
		var offer := open if main else open * (0.56 if mood == "support" else 0.19)
		var near := chest if main else 0.0
		var fold := guard * (0.65 if main else 1.0)
		var raise := maxf(lift_hand, maxf(offer, near))
		var index := 0 if side > 0 else 1
		curl[index] = lerpf(0.2 + 0.13 * fold + 0.08 * near + stress * near, 0.025, maxf(lift_hand, offer))
		# Posição dos punhos em relação aos ombros, como fração da altura.
		var at := Vector3(0.148, -0.285, 0.092) if not sitting else Vector3(0.135, -0.165, 0.194)
		var bend := 21.0 if not sitting else 76.0
		var roll := 0.0
		at = at.lerp(Vector3(0.068, -0.161, 0.127), fold)
		bend = lerpf(bend, 112.0, fold)
		at = at.lerp(Vector3(0.15 + 0.04 * beat, -0.12 + 0.035 * beat, 0.139 + 0.094 * reach), offer)
		bend = lerpf(bend, 99.0 + 8.0 * beat, offer)
		roll = lerpf(roll, -58.0, offer)
		at = at.lerp(Vector3(0.085, -0.071, 0.104), near)
		bend = lerpf(bend, 148.0, near)
		at = at.lerp(Vector3(0.124 + wave * (0.056 + 0.034 * sin(elapsed * 10.0)), 0.027 + wave * 0.067, 0.13 + 0.056 * reach), lift_hand)
		bend = lerpf(bend, 168.0, lift_hand)
		roll = lerpf(roll, 72.0, lift_hand)
		at.x *= side
		var turn_q := a.qy(torso_yaw)
		var pivot := Vector3(0.0, float(a.j.get("shoulder", a.H * 0.8)), 0.0) + root
		var wrist := pivot + turn_q * at * a.H
		var hand := turn_q * a.qz(side * (6.0 + 11.0 * wave * sin(elapsed * 10.0))) * a.qx(-bend) * a.qy(-roll * side)
		a._reach_handle(r, root, side, wrist, weight, hand, 0.12 + 0.49 * raise)


static func _blend(r: Array, bone: int, target: Quaternion, amount: float) -> void:
	r[bone] = (r[bone] as Quaternion).slerp(target, amount)
