extends RefCounted
## Quem estava de costas na lona volta a ficar em pé, com o movimento gravado de uma pessoa: senta,
## apoia a mão atrás do corpo, recolhe o pé e sobe já olhando para a frente (Carnegie Mellon, ver
## tools/captura). A luta decide quando ele levanta e onde ele para; daqui sai o caminho do corpo.
## Devolve os mesmos pontos do corpo solto, que a gravação da luta guarda e a reprise repete.
const Capture := preload("res://scripts/ui/fight2d/capture_layer.gd")
const LooseBody := preload("res://scripts/ui/fight2d/loose_body_3d.gd")
const Motion := preload("res://scripts/ui/fight2d/combat_motion.gd")
const CLIP := "levanta_costas"
## Fase do lance e quadro da gravação. Um lutador treinado não descansa sentado no meio do caminho.
const PACE: Array[Vector2] = [Vector2(0.0, 0.0), Vector2(0.30, 76.0), Vector2(0.40, 118.0), Vector2(0.68, 186.0), Vector2(0.90, 226.0), Vector2(1.0, 236.0)]


var _hip := Vector3.ZERO
var _ahead := Vector2.RIGHT
## Quem tinha o outro nas costas já está sentado e pula o começo da gravação.
var _seated := false


## Serve para quem está deitado de barriga para cima ou sentado na lona.
static func fits(shown: PackedVector3Array, u: float) -> bool:
	if shown.size() != LooseBody.COUNT or shown[LooseBody.HIP].y > 1.5 * u or Capture.clip(CLIP).is_empty():
		return false
	var chest := LooseBody.chest_of(shown)
	return chest.x.y > 0.30 or chest.y.y > 0.45


func start(shown: PackedVector3Array) -> void:
	_hip = shown[LooseBody.HIP]
	var chest := LooseBody.chest_of(shown)
	_seated = chest.y.y > 0.45
	# Deitado, a frente dele é para onde os pés apontam; sentado, para onde o peito aponta.
	var line := chest.x if _seated else shown[LooseBody.HIP] - shown[LooseBody.NECK]
	if Vector2(line.x, line.z).length() > 0.01:
		_ahead = Vector2(line.x, line.z)


## Já sentado, com o outro nas costas: não há de onde rolar.
func sat() -> bool:
	return _seated


## `goal` é a pose desenhada deste instante. O quadril para em pé em `to`, de frente para `dir`; `spin` é a
## parte do lance em que ele se vira.
func pose(goal: PackedVector3Array, r: Rig2D, body: Human3D, p: float, to: Vector3, dir: float, u: float, spin := Vector2(0.12, 0.58)) -> Dictionary:
	var c := Capture.clip(CLIP)
	var t := _frame(p)
	var now := Capture.read(c, t, false, 20)
	var south := (r.lead() == "n") == (r.dir > 0.0)
	# Ele pode estar virado para qualquer lado. Quando senta já vai girando para o outro.
	var turn := -Vector2(dir, 0.0).angle_to(_ahead)
	var yaw := turn * (1.0 - smoothstep(spin.x, spin.y, p))
	var at := func(v: Vector3) -> Vector3: return Capture.world(v, dir, south, yaw)
	var legs := (r.thigh_length + r.shin_length) * u
	var first := Capture.world(Capture.read(c, _frame(0.0), false, 1)[0] * legs, dir, south, turn)
	var floor_at := (_hip - first).lerp(to, smoothstep(0.04, 0.52, p)) * Vector3(1, 0, 1)
	var out := PackedVector3Array()
	out.resize(LooseBody.COUNT)
	var hip: Vector3 = floor_at + at.call(now[Capture.HIP] * legs)
	hip.y = maxf(hip.y, LooseBody.RADIUS[LooseBody.HIP] * u)
	var pelvis := Capture.frame(at.call(now[Capture.HIP_F]), at.call(now[Capture.HIP_U]))
	var chest := Capture.frame(at.call(now[Capture.CHEST_F]), at.call(now[Capture.CHEST_U]))
	var neck: Vector3 = hip + at.call(now[Capture.NECK]) * goal[LooseBody.HIP].distance_to(goal[LooseBody.NECK])
	neck.y = maxf(neck.y, LooseBody.RADIUS[LooseBody.NECK] * u)
	var crown: Vector3 = at.call(now[Capture.HEAD_U])
	var gaze: Vector3 = at.call(now[Capture.HEAD_F])
	out[LooseBody.HIP] = hip
	out[LooseBody.NECK] = neck
	out[LooseBody.HEAD] = neck + (crown + gaze * 0.22).normalized() * goal[LooseBody.NECK].distance_to(goal[LooseBody.HEAD])
	var half := goal[LooseBody.HP].distance_to(goal[LooseBody.HP + 1]) * 0.5
	var arm := [r.upper_arm * r.reach_k * u, r.forearm * r.reach_k * u]
	var leg := [r.thigh_length * u, r.shin_length * u]
	for s in 2:
		var side := 1.0 if s == 0 else -1.0
		var right := (s == 0) != south
		var a := Capture.R_UP if right else Capture.L_UP
		var l := Capture.R_THIGH if right else Capture.L_THIGH
		var s0: Vector3 = neck + chest * body.shoulder_offset(s, u)
		var el: Vector3 = s0 + at.call(now[a]) * float(arm[0])
		var wr: Vector3 = el + at.call(now[a + 1]) * float(arm[1])
		# Punho gravado, em pernas, a partir do ponto embaixo do quadril de quem já ficou em pé. A mão que
		# apoia fica nele: na lona, e não onde o braço de cada um a deixaria.
		var prop := Capture.field(c, t, 24 if right else 36)
		var hold := 1.0 - smoothstep(0.16, 0.34, prop.y)
		var palm: Vector3 = floor_at + at.call(prop * legs)
		palm.y = LooseBody.RADIUS[LooseBody.WR] * u
		wr = wr.lerp(palm, hold)
		wr.y = maxf(wr.y, LooseBody.RADIUS[LooseBody.WR] * u)
		var bent := Motion.solve(s0, el, wr, el - (s0 + wr) * 0.5, arm[0], arm[1], 0.1, 1.0)
		out[LooseBody.SH + s] = s0
		out[LooseBody.EL + s] = bent[0]
		out[LooseBody.WR + s] = bent[1]
		var h0 := hip + pelvis.z * half * side
		var kn: Vector3 = h0 + at.call(now[l]) * float(leg[0])
		var an: Vector3 = floor_at + at.call(now[l + 3] * legs)
		an.y = maxf(an.y - 0.12 * u, LooseBody.RADIUS[LooseBody.AN] * u)
		var step := Motion.solve(h0, kn, an, kn - (h0 + an) * 0.5, leg[0], leg[1], 0.1, 1.0)
		var toe: Vector3 = step[1] + at.call(now[l + 2]) * 0.55 * u
		toe.y = maxf(toe.y, LooseBody.RADIUS[LooseBody.TO] * u)
		out[LooseBody.HP + s] = h0
		out[LooseBody.KN + s] = step[0]
		out[LooseBody.AN + s] = step[1]
		out[LooseBody.TO + s] = toe
	var w := smoothstep(0.0, 0.17, p) * (1.0 - smoothstep(0.80, 1.0, p))
	return {"points": LooseBody.blend(goal, out, w), "roll": 0.0, "gaze": gaze * w}


## A levantada explosiva: recolhe as pernas, rola para trás na lombar, joga os pés embaixo do corpo e salta para a base
## sem apoiar a mão. É de quem tem perna e fôlego para isso. Cada linha é [fase, avanço da bacia em relação aos pés,
## altura da bacia, inclinação do tronco (0 deitado para trás, 90 em pé, mais que isso curvado para a frente), curva da
## coluna, avanço e altura dos pés em relação à bacia (só enquanto estão no ar), avanço e altura das mãos em relação ao ombro].
const BURST: Array[Array] = [
	[0.00, -2.00, 0.50, 6.0, 0.0, 1.70, 0.30, 0.70, 0.30],
	[0.20, -1.70, 0.62, 14.0, 26.0, 0.55, 1.35, 1.10, 0.75],
	[0.34, -1.35, 0.52, 44.0, 34.0, 1.05, 0.35, 1.35, 0.20],
	[0.46, -0.82, 0.78, 88.0, 30.0, 0.0, 0.0, 1.45, -0.10],
	[0.56, -0.38, 1.22, 116.0, 20.0, 0.0, 0.0, 1.30, -0.25],
	[0.70, -0.12, 2.20, 112.0, 14.0, 0.0, 0.0, 0.95, -0.05],
	[0.84, 0.0, 2.86, 98.0, 8.0, 0.0, 0.0, 0.70, 0.10],
	[1.00, 0.0, 2.95, 95.0, 6.0, 0.0, 0.0, 0.66, 0.12]]
## A fase em que os pés batem na lona, já no lugar da base.
const LANDED := Vector2(0.30, 0.42)


func burst(goal: PackedVector3Array, r: Rig2D, body: Human3D, p: float, to: Vector3, dir: float, u: float) -> Dictionary:
	var k := PackedFloat32Array()
	for n in range(1, BURST.size()):
		if p <= BURST[n][0] or n == BURST.size() - 1:
			var a: Array = BURST[n - 1]
			var b: Array = BURST[n]
			var before: Array = BURST[maxi(0, n - 2)]
			var after: Array = BURST[mini(BURST.size() - 1, n + 1)]
			var h := clampf(inverse_lerp(a[0], b[0], p), 0.0, 1.0)
			for m in a.size():
				# Passa pelas marcas sem parar em nenhuma: a velocidade de uma continua na outra.
				var into: float = (b[m] - before[m]) / maxf(0.01, b[0] - before[0]) * (b[0] - a[0])
				var away: float = (after[m] - a[m]) / maxf(0.01, after[0] - a[0]) * (b[0] - a[0])
				if n == 1:
					into = 0.0
				k.append(_through(a[m], b[m], into, away, h))
			break
	# Ele gira de frente para o outro ainda com as costas na lona.
	var turn := Vector2(dir, 0.0).angle_to(_ahead) * (1.0 - smoothstep(0.02, 0.36, p))
	var ahead := Vector3(dir, 0.0, 0.0).rotated(Vector3.UP, -turn)
	var lead := 0 if (r.lead() == "n") == (dir > 0.0) else 1
	var across := ahead.cross(Vector3.UP)
	var mid := (Vector3(_hip.x, 0.0, _hip.z) + ahead * 2.0 * u).lerp(Vector3(to.x, 0.0, to.z), smoothstep(0.0, 0.40, p))
	var hip := mid + ahead * k[1] * u + Vector3.UP * k[2] * u
	hip.y = maxf(hip.y, LooseBody.RADIUS[LooseBody.HIP] * u)
	var low := deg_to_rad(k[3] - k[4] * 0.5)
	var high := deg_to_rad(k[3] + k[4] * 0.5)
	var low_up := -ahead * cos(low) + Vector3.UP * sin(low)
	var high_up := -ahead * cos(high) + Vector3.UP * sin(high)
	var pelvis := Capture.frame(low_up.rotated(across, -PI * 0.5), low_up)
	var chest := Capture.frame(high_up.rotated(across, -PI * 0.5), high_up)
	var out := PackedVector3Array()
	out.resize(LooseBody.COUNT)
	var line := (low_up + high_up).normalized()
	var neck := hip + line * goal[LooseBody.HIP].distance_to(goal[LooseBody.NECK])
	neck.y = maxf(neck.y, LooseBody.RADIUS[LooseBody.NECK] * u)
	out[LooseBody.HIP] = hip
	out[LooseBody.NECK] = neck
	# O queixo fica no peito enquanto rola; em pé o olhar é do adversário.
	var gaze := (ahead + Vector3.UP * 0.25 * (1.0 - smoothstep(0.3, 0.6, p))).normalized()
	var crown := (chest.y + chest.x * lerpf(0.75, 0.10, smoothstep(0.35, 0.80, p)) + Vector3.UP * 0.35).normalized()
	out[LooseBody.HEAD] = neck + crown * goal[LooseBody.NECK].distance_to(goal[LooseBody.HEAD])
	var half := goal[LooseBody.HP].distance_to(goal[LooseBody.HP + 1]) * 0.5
	var land := smoothstep(LANDED.x, LANDED.y, p)
	for s in 2:
		var side := 1.0 if s == 0 else -1.0
		var s0: Vector3 = neck + chest * body.shoulder_offset(s, u)
		var arm := [r.upper_arm * r.reach_k * u, r.forearm * r.reach_k * u]
		var wr := s0 + ahead * (k[7] + (0.10 if s == lead else -0.10)) * u + Vector3.UP * k[8] * u - chest.z * side * 0.18 * u
		wr.y = maxf(wr.y, LooseBody.RADIUS[LooseBody.WR] * u)
		var bent := Motion.solve(s0, s0.lerp(wr, 0.5), wr, Vector3.DOWN + pelvis.z * side * 0.55, arm[0], arm[1], 0.1, 1.0)
		out[LooseBody.SH + s] = s0
		out[LooseBody.EL + s] = bent[0]
		out[LooseBody.WR + s] = bent[1]
		var h0 := hip + pelvis.z * half * side
		var flying := hip + ahead * k[5] * u + Vector3.UP * k[6] * u + pelvis.z * side * 0.30 * u
		var planted := Vector3(to.x, 0.0, to.z) + ahead * (0.85 if s == lead else -0.85) * u + pelvis.z * side * 0.40 * u
		planted.y = LooseBody.RADIUS[LooseBody.AN] * u
		var an := flying.lerp(planted, land)
		an.y = maxf(an.y, LooseBody.RADIUS[LooseBody.AN] * u)
		var leg := [r.thigh_length * u, r.shin_length * u]
		var step := Motion.solve(h0, h0.lerp(an, 0.5), an, ahead + Vector3.UP * (1.0 - land) * 0.6 + pelvis.z * side * 0.35, leg[0], leg[1], 0.1, 1.0)
		var way := (Vector3.UP + ahead * 0.35).normalized().slerp((ahead + pelvis.z * side * 0.25).normalized(), land)
		var toe: Vector3 = step[1] + way * 0.55 * u
		toe.y = maxf(toe.y, LooseBody.RADIUS[LooseBody.TO] * u)
		out[LooseBody.HP + s] = h0
		out[LooseBody.KN + s] = step[0]
		out[LooseBody.AN + s] = step[1]
		out[LooseBody.TO + s] = toe
	var w := smoothstep(0.0, 0.17, p) * (1.0 - smoothstep(0.82, 1.0, p))
	return {"points": LooseBody.blend(goal, out, w), "roll": 0.0, "gaze": gaze * w}


## De `a` a `b` com a velocidade de entrada e a de saída (cúbica de Hermite).
static func _through(a: float, b: float, into: float, away: float, h: float) -> float:
	var h2 := h * h
	var h3 := h2 * h
	return a * (2.0 * h3 - 3.0 * h2 + 1.0) + into * (h3 - 2.0 * h2 + h) + b * (3.0 * h2 - 2.0 * h3) + away * (h3 - h2)


func _frame(p: float) -> float:
	if _seated:
		p = lerpf(0.30, 1.0, p)
	for n in range(1, PACE.size()):
		if p <= PACE[n].x:
			return lerpf(PACE[n - 1].y, PACE[n].y, inverse_lerp(PACE[n - 1].x, PACE[n].x, p))
	return PACE[-1].y
