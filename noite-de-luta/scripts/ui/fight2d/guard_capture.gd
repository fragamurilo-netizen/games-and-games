extends RefCounted
## Movimento de gente de verdade na luta de perfil. As mesmas gravações da luta 3D (boxeadores e
## lutadores da Carnegie Mellon, ver capture_layer.gd) chegam aqui como diferença: quanto o corpo
## saiu da média da própria guarda, em graus de cada articulação do desenho. A escola, a distância e
## os golpes continuam donos da pose; daqui vem o que nenhuma onda imita, o peso trocando de perna,
## o ombro que solta, a mão que cai e volta.
const Capture := preload("res://scripts/ui/fight2d/capture_layer.gd")

## Posição da bacia na gravação para a unidade do palco.
const HIP_X := 2.4
const HIP_Y := 1.9
## Quanto cada parte pode sair da média, para a gravação nunca desmontar a guarda.
const LIMIT := {"torso": 7.0, "spine": 9.0, "tw": 17.0, "head": 12.0, "la_s": 17.0, "la_e": 24.0, "ra_s": 15.0, "ra_e": 22.0, "x": 0.11, "crouch": 0.17}

static var _means := {}


## Pose gravada em ângulos de perfil. `la` é o braço da frente e `ra` o de trás.
static func _angles(v: PackedVector3Array) -> Dictionary:
	var trunk := _pitch(v[Capture.NECK])
	var out := {"torso": trunk, "spine": _pitch(v[Capture.CHEST_U]) - _pitch(v[Capture.HIP_U]),
		"tw": -rad_to_deg(atan2(v[Capture.CHEST_F].z, v[Capture.CHEST_F].x)),
		"head": rad_to_deg(atan2(-v[Capture.HEAD_F].y, Vector2(v[Capture.HEAD_F].x, v[Capture.HEAD_F].z).length())),
		"x": v[Capture.HIP].x * HIP_X, "crouch": -v[Capture.HIP].y * HIP_Y}
	for arm: Array in [["la", Capture.L_UP, Capture.L_FORE], ["ra", Capture.R_UP, Capture.R_FORE]]:
		var up: Vector3 = v[arm[1]]
		var fore: Vector3 = v[arm[2]]
		out[arm[0] + "_s"] = rad_to_deg(atan2(up.x, -up.y))
		out[arm[0] + "_e"] = rad_to_deg(up.angle_to(fore))
	return out


static func _pitch(v: Vector3) -> float:
	return rad_to_deg(atan2(v.x, v.y))


static func _delta(a: Dictionary, b: Dictionary) -> Dictionary:
	var out := {}
	for key: String in a:
		var d := float(a[key]) - float(b[key])
		out[key] = d if key in ["x", "crouch"] else wrapf(d, -180.0, 180.0)
	return out


## Média da gravação, medida uma vez.
static func _mean(name: String, c: Dictionary) -> Dictionary:
	if not _means.has(name):
		var sum := {}
		var n := int(c.n)
		var first := _angles(Capture.read(c, 0.0, true))
		for f in n:
			var d := _delta(_angles(Capture.read(c, f, true)), first)
			for key: String in d:
				sum[key] = float(sum.get(key, 0.0)) + float(d[key]) / n
		for key: String in sum:
			sum[key] = float(sum[key]) + float(first[key])
		_means[name] = sum
	return _means[name]


## Balanço da guarda neste instante, já com os nomes do boneco (perna e braço da frente conforme a
## base dele). `now` é o relógio de ritmo do lutador: a reprise e a câmera lenta dão a mesma pose.
static func sway(r: Rig2D, now: float, amount: float) -> Dictionary:
	if amount <= 0.002 or not Capture.ready():
		return {}
	var style := Capture._style_of(r)
	var idle: Array = style.idle
	var beat := now * 60.0 * float(style.speed)
	var seed := float(r.manner.phase)
	var d := _look(String(idle[0]), beat + seed * 37.0)
	if idle.size() > 1:
		var slow := now * 0.17 + seed
		var turn := smoothstep(0.42, 0.58, 0.5 + 0.32 * sin(slow * 2.1) + 0.24 * sin(slow * 3.7 + 1.3))
		if turn > 0.001:
			var other := _look(String(idle[1]), beat + seed * 53.0)
			for key: String in d:
				d[key] = lerpf(float(d[key]), float(other[key]), turn)
	return _named(r, d, amount)


static func _look(name: String, frame: float) -> Dictionary:
	var c := Capture.clip(name)
	return _delta(_angles(Capture.read(c, frame, true)), _mean(name, c))


## O corpo do soco gravado: quadril, tronco, cabeça e a mão que fica em casa, sem a mão que bate,
## que tem alvo próprio. `p` e `at` são a fase e o contato do golpe; `seconds`, quanto ele dura.
static func punch(r: Rig2D, k: String, code: String, zone: String, p: float, at: float, seconds: float, amount: float) -> Dictionary:
	var name := Capture.strike_of(k, code, zone) if Capture.ready() else ""
	if name == "" or amount <= 0.002:
		return {}
	var c := Capture.clip(name, hash([k, roundi(seconds * 1000.0)]))
	var hit := float(c.hit)
	# A armação gravada dura mais do que o golpe curto permite: o tempo até o contato é comprimido.
	var frame := hit * p / at if p < at else hit + (p - at) * seconds * 60.0
	var d := _delta(_angles(Capture.read(c, frame, false)), _angles(Capture.read(c, 0.0, false)))
	var arm := "la" if code.begins_with("L") else "ra"
	d.erase(arm + "_s")
	d.erase(arm + "_e")
	return _named(r, d, amount * smoothstep(0.0, at * 0.5, p) * (1.0 - smoothstep(0.72, 1.0, p)))


static func _named(r: Rig2D, d: Dictionary, amount: float) -> Dictionary:
	var out := {}
	var lead := r.lead()
	var rear := r.rear()
	for key: String in d:
		var most := float(LIMIT[key])
		# Satura macio: perto do limite a gravação ainda se mexe, só anda menos.
		var v := most * tanh(float(d[key]) / most) * amount
		out[(lead if key.begins_with("la_") else rear) + key.substr(1) if key.begins_with("la_") or key.begins_with("ra_") else key] = v
	return out
