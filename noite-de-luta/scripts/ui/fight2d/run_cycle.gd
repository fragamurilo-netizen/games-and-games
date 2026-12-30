extends RefCounted
## Trote de entrada. Mesmo tempo de percurso e apoios para palco e câmera.
## A fase é função do caminho percorrido, inclusive ao buscar um ponto do filme.
const STANCE := 0.397


static func drive(entry: String) -> float:
	if AppSettings.reduce_motion:
		return 0.0
	match entry:
		"agitado": return 0.42
		"esquiva": return 0.32
		"festa": return 0.36
	return 0.0


static func weight(entry: String, t: float) -> float:
	if drive(entry) == 0.0:
		return 0.0
	return smoothstep(0.56, 1.52, t) * (1.0 - smoothstep(3.02, 3.98, t))


## Integral da rampa cúbica. Devolve o tempo ganho aos poucos antes da escada.
static func _ramp(t: float) -> float:
	var v := clampf(t / 0.96, 0.0, 1.0)
	return 0.96 * v * v * v * (1.0 - v * 0.5) + maxf(0.0, t - 0.96)


static func advance(entry: String, t: float) -> float:
	var amount := drive(entry)
	if amount == 0.0 or t <= 0.56 or t >= 8.5:
		return 0.0
	return amount * (_ramp(t - 0.56) - _ramp(t - 3.02) - 2.46 * smoothstep(3.5, 8.5, t))


## X em ciclos, altura em comprimentos de perna. Em apoio, dx/dp = -1
## cancela o avanço da raiz. A curva do balanço conserva a velocidade
## nas duas pontas e recolhe primeiro o calcanhar, depois o joelho.
static func ankle(p: float) -> Vector2:
	var s := clampf((p - STANCE) / (1.0 - STANCE), 0.0, 1.0)
	var lift := sin(PI * s)
	return Vector2(0.176 - p + smoothstep(0.0, 1.0, s), lift * lift * (0.245 + 0.155 * cos(s * PI)))


static func height(cycle: float, stride: float) -> float:
	var y := 0.933 - 0.041 * cos(2.0 * TAU * (cycle - 0.186))
	# Em passadas longas o quadril precisa baixar um pouco antes de
	# tirar o pé de trás. Esticar a perna deslocaria o apoio para a frente.
	for offset: float in [0.0, 0.5]:
		var at := ankle(fposmod(cycle + offset, 1.0))
		var limit := at.y + sqrt(maxf(0.0, 0.982*0.982 - pow(stride * at.x, 2)))
		var overlap := maxf(0.0, 0.032 - absf(y - limit))
		y = minf(y, limit) - overlap*overlap / 0.128
	return y


static func planar(p: Dictionary, ph: float, g: Dictionary, w: float) -> void:
	var rig: Rig2D = g.rig
	var l1 := rig.thigh_length
	var l2 := rig.shin_length
	var leg := l1 + l2
	var cycle := ph / TAU - 0.25
	var pump := cos(TAU * (cycle + 0.015))
	var low := 1.0
	var pelvis := height(cycle, 2.0 * float(g.S) / (rig.height_k * leg))
	for near: bool in [true, false]:
		var side := "n" if near else "f"
		var at := ankle(fposmod(cycle + (0.0 if near else 0.5), 1.0))
		var x := at.x * 2.0 * float(g.S) / rig.height_k
		var y := (pelvis - at.y) * leg
		var bend := acos(clampf((x*x + y*y - l1*l1 - l2*l2) / (2.0*l1*l2), -1.0, 1.0))
		var hip := atan2(x, y) + atan2(l2*sin(bend), l1+l2*cos(bend))
		p[side+"l_h"] = lerpf(p[side+"l_h"], rad_to_deg(hip), w)
		p[side+"l_k"] = lerpf(p[side+"l_k"], rad_to_deg(bend), w)
		var arm := -pump if near else pump
		p[side+"a_s"] = lerpf(p[side+"a_s"], -4.0 + 27.0 * arm, w)
		p[side+"a_e"] = lerpf(p[side+"a_e"], 78.0 + 12.0 * arm, w)
		low = minf(low, at.y)
	p.y = lerpf(p.y, low * leg, w)
	p.torso = lerpf(p.torso, 11.0 + 1.6 * sin(2.0 * ph), w)
	p.tw = lerpf(p.tw, 32.0 + 10.0 * pump, w)
	p.head = lerpf(p.head, -5.5, w)
