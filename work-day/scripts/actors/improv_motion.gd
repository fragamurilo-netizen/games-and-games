extends RefCounted
## A apresentação lê a sessão da simulação. Cada batida usa segundos de
## animação para coincidir com a reação dos participantes e com os objetos.
const B = preload("res://scripts/actors/body/bones.gd")
const KINDS := ["party", "mimic", "trophy", "meeting", "announcement", "sport", "game", "dance", "release", "bonus", "printer", "radio", "birthday"]
var kind := ""
var reaction := ""
var role := ""
var choice := 0
var time := 0.0
var duration := 0.0
var weight := 0.0
var grip := Vector2.ZERO
var target := Vector3.ZERO
var turn := 0.0
var hit := false
var attempt := 0
var flight := 0.0
var release := 0.0
var relative := 0.0
var dance := 0.0
var rhythm := 0.0
var _beat := 0.0
var _cycle := 0.0
var period := 0.0
var page := 0.0
var flame := 0.0
var _lift := 0.0
var _gesture := 0.0
var _delayed := 0.0


static func _pulse(t: float, start: float, peak: float, hold: float, end: float) -> float:
	return smoothstep(start, peak, t) * (1.0 - smoothstep(hold, end, t))


func read(w: Worker, info: Dictionary) -> void:
	weight = 0.0
	dance = 0.0
	kind = ""
	if info.is_empty() or not str(info.kind) in KINDS:
		return
	kind = info.kind
	choice = int(info.choice)
	role = info.role
	reaction = info.reaction
	target = info.position
	var delta := target - w.global_position
	turn = 0.0
	if delta.length() < 4.5 and delta.length() > 0.1:
		turn = clampf(rad_to_deg(angle_difference(w._yaw, atan2(delta.x, delta.z))), -62.0, 62.0)
	time = float(info.elapsed) * 1.5
	duration = maxf(0.2, float(info.duration) * 1.5)
	var lead := role == "boss"
	var delay := 0.0 if lead else (0.34 if role == "target" else 0.52 + 0.54 * w.anim._var)
	_delayed = maxf(0.0, time - delay)
	weight = smoothstep(0.0, 0.39, _delayed) * smoothstep(0.0, 0.53, duration - time)
	period = 3.62 + 0.27 * choice
	_cycle = fposmod(_delayed, period)
	_beat = 0.5 + 0.5 * sin(_delayed * 5.34)
	_lift = _pulse(_cycle, 0.16, 0.68, 1.66, 2.49)
	_gesture = _pulse(_cycle, 1.74, 2.14, 2.46, 3.41)
	page = smoothstep(1.17, 2.13, time)
	flame = 1.0 - smoothstep(duration * 0.56, duration * 0.60, time)
	var dance_kind := kind == "dance" or (kind == "party" and choice == 1) or (not lead and kind == "radio" and choice == 1)
	if dance_kind and (lead or reaction == "laugh"):
		dance = weight * (1.0 if lead else lerpf(0.6, 0.91, w.anim._var))
		rhythm = (time - (0.0 if lead else 0.12 + w.anim._var * 0.16)) * TAU * (0.91 + 0.17 * choice)
	if kind == "sport":
		var count := 3 if choice == 1 else 1
		period = duration / count
		attempt = clampi(floori(time / period), 0, count - 1)
		var results: Array = info.get("hits", [])
		hit = attempt < results.size() and results[attempt]
		flight = 0.81
		release = period * 0.39
		relative = time - attempt * period - release
		if not lead:
			_lift = _pulse(relative, 0.75, 1.04, 1.34, 1.98)
			_gesture = _lift
	_expression(w.anim)


func _expression(a: HumanAnimator) -> void:
	if weight <= 0.0:
		return
	var boss := role == "boss"
	var smile := 0.42
	var brow := 0.26 + 0.4 * _lift
	var lid := 0.0
	var furrow := 0.0
	if boss:
		if kind == "mimic":
			smile = lerpf(-0.54, 0.70, _gesture)
			furrow = 0.8 * _lift
		elif kind == "meeting" or kind == "announcement":
			smile = -0.09 + 0.52 * _gesture
			furrow = 0.44 * _lift
		elif kind == "sport":
			var outcome := _pulse(relative, flight, flight + 0.24, flight + 0.68, flight + 1.27)
			smile = (0.89 if hit else -0.67) * outcome
			furrow = 0.59 * (1.0 - outcome)
		elif kind == "game":
			smile = 0.63 * _gesture
			furrow = 0.75 * _lift
		else:
			smile = 0.66 + 0.17 * _beat
	else:
		match reaction:
			"annoyed":
				smile = -0.56
				furrow = 0.84
				brow = -0.26
				lid = 4.0 + _beat
			"laugh":
				lid = 1.8 + 5.4 * _lift
				smile = 0.45 + 0.52 * _lift
			_:
				smile = 0.04
				brow = 0.12 + 0.36 * _gesture
	var blend := weight * 0.95
	a.emo = a.emo.duplicate()
	a.emo.sorriso = lerpf(a._e("sorriso"), smile, blend)
	a.emo.franze = lerpf(a._e("franze"), furrow, blend)
	a.emo.sobrancelha = lerpf(a._e("sobrancelha"), brow, blend)
	a.emo.palpebra = lerpf(a._e("palpebra"), lid, blend)
	if reaction == "laugh" and not boss:
		a.emo.boca_abre = (2.0 + 6.0 * absf(sin(_delayed * 11.0))) * _lift * weight
	a.talking = a.talking and (not boss or kind not in ["sport", "dance"])


func _lean(a: HumanAnimator, r: Array, lean: float, yaw: float, tilt: float, pitch: float, facing: float) -> void:
	var w := weight
	r[B.COLUNA] = r[B.COLUNA].slerp(a.qx(lean * 0.52) * a.qy(yaw * 0.38), w)
	r[B.PEITO] = r[B.PEITO].slerp(a.qx(lean * 0.48) * a.qy(yaw * 0.62) * a.qz(tilt), w)
	r[B.PESCOCO] = r[B.PESCOCO].slerp(a.qy((facing - yaw) * 0.24) * a.qx(-0.4 * lean), w)
	r[B.CABECA] = r[B.CABECA].slerp(a.qy((facing - yaw) * 0.70) * a.qx(pitch - 0.6 * lean) * a.qz(-tilt * 0.38), w)
	a._eye_lead = a._eye_lead.lerp(Vector2(0.12 * facing, -0.27 * pitch), w)
	a._accent = lerpf(a._accent, _lift, w)


func _hand(a: HumanAnimator, r: Array, root: Vector3, side: int, point: Vector3, bend: float, roll: float, close: float, amt := 1.0) -> void:
	if side == -1 and a.office_cup:
		return
	var at := root + point * a.H
	var toward := smoothstep(0.71, 0.95, point.y)
	var hand := a.qx(-bend) * a.qy(roll * side)
	a._reach_handle(r, root, side, at, weight * amt, hand, toward * 0.78)
	grip[0 if side == 1 else 1] = close


func pose(a: HumanAnimator, r: Array, root: Vector3) -> void:
	grip = Vector2(0.22, 0.22)
	a.finger_tap *= 1.0 - weight
	if role != "boss":
		_audience(a, r, root)
		return
	var choice_b := choice == 1
	var beat := _beat
	var up := _lift
	var back := _gesture
	match kind:
		"printer":
			# Toca o painel, agarra o papel na bandeja, vira o tronco e exibe a circular.
			var press := _pulse(time, 0.05, 0.40, 0.62, 1.14)
			var read := page * (0.55 + 0.45 * up)
			_lean(a, r, 22.0 - 21.0 * page, 33 * page, -6.0 * press, 30 - 26 * read, 46 * page)
			var pickup := Vector3(0.021, 0.91 / a.H, 0.146)
			var display := Vector3(0.013 + 0.053 * up, 0.69 + 0.13 * read, 0.18)
			_hand(a, r, root, -1, pickup.lerp(display, page), 79 + 49 * page, 12 + 42 * page, 0.40)
			_hand(a, r, root, 1, Vector3(0.118, 0.70 - 0.08 * press + 0.11 * back, 0.14 + 0.06 * press), 94 + 41 * back, 4, 0.19)
		"radio":
			var offer := back if choice_b else 0.0
			var bounce := sin(time * 6.3)
			_lean(a, r, 3.0 + 8 * offer, 9 * bounce, 5 * bounce, 5 - up * 9, turn)
			_hand(a, r, root, -1, Vector3(-0.10 + 0.08 * up, 0.83 - 0.11 * offer + 0.024 * beat, 0.093 + 0.16 * offer), 129 - 36 * offer, 4.0, 0.75)
			_hand(a, r, root, 1, Vector3(0.16, 0.66 + 0.10 * up + 0.031 * bounce, 0.15), 92, 2, 0.66)
		"birthday":
			var offer := _pulse(time / duration, 0.26, 0.43, 0.63, 0.86)
			_lean(a, r, 3.0 + 9.0 * offer, 5.0 * sin(time * 2.2), 0.0, 14.0 - 12.0 * offer, turn)
			for side: int in [-1, 1]:
				_hand(a, r, root, side, Vector3(0.078 * side, 0.67 + 0.046 * up, 0.131 + 0.116 * offer), 87, 79, 0.22)
		"party":
			_lean(a, r, 2.0 - 6.0 * up, -10.0 * up + 9.0 * back, 4.0 * beat, -7.0 * up, turn)
			_hand(a, r, root, -1, Vector3(-0.135 - 0.105 * up, 0.62 + 0.27 * up + 0.053 * beat, 0.193), 103 + 40 * up, 3, 0.63)
			_hand(a, r, root, 1, Vector3(0.12 + 0.14 * back, 0.65 + 0.25 * back + 0.042 * beat, 0.16), 135, -3, 0.55 if choice_b else 0.12)
		"mimic":
			var shrug := 9.0 * back
			_lean(a, r, (13.0 if choice_b else -6.0) * up, 15.0 * sin(_cycle * 2.7), 4.0 * up, 16.0 * up - 7.0 * back, turn * 0.65)
			r[B.OMBRO_E] *= a.qz(shrug * weight)
			r[B.OMBRO_D] *= a.qz(-shrug * weight)
			if choice_b:
				a.finger_tap = up * weight
				_hand(a, r, root, 1, Vector3(0.103, 0.61 + beat * 0.026, 0.224), 82, -78, 0.24)
				_hand(a, r, root, -1, Vector3(-0.10, 0.628 + 0.21 * back, 0.236 - 0.16 * back), 84 + 81 * back, -42, 0.26)
			else:
				_hand(a, r, root, 1, Vector3(0.046 + 0.17 * back, 0.705 + 0.049 * up, 0.164), 103, -69, 0.20)
				_hand(a, r, root, -1, Vector3(-0.132 + 0.093 * up, 0.656 + 0.11 * up + beat * 0.028, 0.179), 126, -28, 0.37)
		"trophy":
			_lean(a, r, 11.0 * back - 4.0 * up, 7.0 * up, 0.0, -5.0 * up + 12.0 * back, turn)
			_hand(a, r, root, -1, Vector3(-0.061, 0.66 + 0.161 * up, 0.15 + 0.083 * back), 104, -7, 0.58)
			_hand(a, r, root, 1, Vector3(0.036, 0.597 + 0.161 * up, 0.16 + 0.083 * back), 91, -80, 0.14)
		"meeting":
			# Exibe a evidência e pede votos. Na sindicância, examina o conteúdo.
			var inspect := back if choice_b else 0.0
			_lean(a, r, 3.0 + 9.0 * inspect, 6.0 * sin(time * 2.5), 3.5 * inspect, 19.0 * inspect - 4.0 * up, turn * (1.0 - inspect))
			_hand(a, r, root, -1, Vector3(-0.082, 0.706 + 0.059 * up, 0.181), 107.0, -22.0, 0.44)
			_hand(a, r, root, 1, Vector3(0.102 + 0.08 * up - 0.088 * inspect, 0.644 + 0.27 * up + 0.092 * inspect, 0.18), 92 + 63 * up, 11, 0.11)
		"announcement", "release":
			var farewell := kind == "release"
			var wave := up * sin(time * 10.0) if farewell else 0.0
			var emphasis := 1.15 if choice_b else 0.84
			var signal_lift := up * (1.35 if farewell else emphasis)
			_lean(a, r, 4.5 * up - 1.0, 6.0 * sin(time * 2.5), 1.4 * beat, 6.0 + 11 * back, turn * 0.43)
			_hand(a, r, root, -1, Vector3(-0.052 - 0.055 * back, 0.824 - 0.123 * back + 0.027 * beat, 0.13 + 0.065 * back), 110.0, 0.0, 0.60)
			_hand(a, r, root, 1, Vector3(0.122 + 0.088 * signal_lift + 0.046 * wave * emphasis, 0.62 + 0.21 * signal_lift, 0.19), 100 + 40 * up, 16 + 26 * wave, 0.11)
		"bonus":
			# Abre espaço para mostrar os vales e oferece o leque à equipe.
			var swing := sin(_cycle * 8.6) * up
			_lean(a, r, -4.0 * up + 9.0 * back, -7.0 * swing, 2.8 * swing, -3.0 * up + 7.0 * back, turn)
			_hand(a, r, root, -1, Vector3(-0.134 + 0.05 * swing, 0.66 + (0.19 if choice_b else 0.11) * up, 0.165 + 0.085 * back), 111, -11, 0.56)
			_hand(a, r, root, 1, Vector3(0.082 + 0.155 * up, 0.63 + 0.081 * up, 0.175), 93, -74, 0.16)
		"sport":
			var ready := _pulse(relative, -1.36, -0.53, -0.21, 0.04)
			var toss := _pulse(relative, -0.34, 0.009, 0.19, 0.66)
			var outcome := _pulse(relative, flight, flight + 0.22, flight + 0.60, flight + 1.22)
			var reaction_sign := -1.0 if hit else 1.0
			_lean(a, r, -6.0 * ready + 10.0 * toss + 8 * outcome * reaction_sign, -16 * ready + 10 * toss, 3 * ready, -9 * toss + 16 * outcome * reaction_sign, turn)
			var palm := Vector3(-0.15, 0.62, 0.18).lerp(Vector3(-0.163, 0.88, 0.005), ready)
			palm = palm.lerp(Vector3(-0.099, 0.948, 0.204), toss)
			_hand(a, r, root, -1, palm, 88 + 65 * ready + 23 * toss, -22, 0.48 if relative < 0.0 else 0.11)
			_hand(a, r, root, 1, Vector3(0.124, 0.57 + 0.15 * ready + 0.235 * outcome, 0.15), 100 + 48 * outcome, 3, 0.13 + 0.63 * outcome)
		"game":
			var dodge := sin(time * 3.5) * (0.48 + 0.48 * up)
			_lean(a, r, 7.0 + 9.0 * up, dodge * 9.0, dodge * 12, 4.0 + 9 * back, turn * 0.2)
			for side: int in [1, -1]:
				_hand(a, r, root, side, Vector3(0.057 * side + 0.046 * dodge, 0.684 + 0.026 * beat + side * 0.021 * dodge, 0.206), 104, -38, 0.57)
			a.finger_tap = weight * 0.58
		"dance":
			_dance(a, r, root)


func _dance(a: HumanAnimator, r: Array, root: Vector3) -> void:
	var swing := sin(rhythm)
	var bounce := absf(swing)
	var wide := 1.0 if choice == 1 else 0.58
	_lean(a, r, 6.5 * bounce, 23 * swing * wide, 9 * swing, 7 * sin(2 * rhythm - 0.45), 10.0 * swing)
	for side: int in [-1, 1]:
		var up := 0.5 + 0.5 * side * sin(rhythm - 0.44)
		var reach := Vector3(side * (0.12 + 0.13 * cos(rhythm) * wide), 0.632 + up * 0.324, 0.16 + 0.05 * bounce)
		_hand(a, r, root, side, reach, 83 + up * 74, 14, 0.2 + 0.37 * up)


func _audience(a: HumanAnimator, r: Array, root: Vector3) -> void:
	var target_role := role == "target"
	var punchline := _lift
	var echo := _gesture
	var tilt := 6.0 if a._var < 0.5 else -6.0
	if target_role and kind == "birthday" and reaction != "annoyed":
		var blow := _pulse(time/duration, 0.38, 0.51, 0.58, 0.68)
		_lean(a, r, 4 + 16 * blow, turn * 0.4, 3, 9.0 * blow, turn)
		a.emo.boca_abre = lerpf(a._e("boca_abre"), 4.0, blow)
		for side: int in [-1, 1]:
			_hand(a, r, root, side, Vector3(side * (0.09+0.035 * _beat), 0.66 + 0.085 * blow, 0.14 + 0.085 * blow), 106, 4, 0.13)
		return
	if dance > 0.0:
		_dance(a, r, root)
		return
	match reaction:
		"laugh":
			var giggle := sin(_delayed * 13.8) * punchline
			_lean(a, r, 2 + 6.0 * echo, turn * 0.28, 0.44 * tilt, -9.0 * punchline + 3.0 * giggle, turn)
			r[B.OMBRO_E] *= a.qz((1.0 + giggle) * 4.2 * weight)
			r[B.OMBRO_D] *= a.qz(-(1.0 + giggle) * 4.2 * weight)
			if kind in ["trophy", "party", "release", "bonus", "sport"]:
				var apart := 0.025 + 0.084 * absf(sin(_delayed * 8.5))
				var applause := _pulse(relative, 0.71, 1.01, 1.81, 2.18) if kind == "sport" else 1.0
				for side: int in [1, -1]:
					_hand(a, r, root, side, Vector3(side * apart, 0.724 + 0.04 * _beat, 0.172), 123, 0, 0.08, applause)
			else:
				_hand(a, r, root, 1, Vector3(0.095, 0.66 + 0.182 * punchline, 0.146 - 0.06 * punchline), 112 + 43 * punchline, 4, 0.14)
		"annoyed":
			var shake := sin(_delayed * 10.4) * 13.0 * punchline
			_lean(a, r, -4.5, turn * 0.29, -0.5 * tilt, 7.0 * echo, turn + shake)
			_hand(a, r, root, 1, Vector3(0.078, 0.68 + 0.197 * echo, 0.137 - 0.062 * echo), 101 + 49 * echo, 5, 0.23)
			_hand(a, r, root, -1, Vector3(-0.026, 0.651, 0.156), 105, -12, 0.29)
		_:
			_lean(a, r, 2.2 * punchline, turn * 0.27, tilt * echo, 5.0 * _beat, turn)
			if target_role:
				_hand(a, r, root, 1, Vector3(0.098, 0.67 + 0.05 * punchline, 0.14), 104, -33, 0.20)
