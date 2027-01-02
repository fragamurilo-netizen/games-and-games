extends "res://scripts/ui/fight2d/tv_scene_3d.gd"
## A finalização, do toque na lona até quem venceu ficar de pé (4.63): o árbitro chega, ajoelha ao lado dos dois e tira a
## pegada com as mãos; quem apertava ergue o tronco, pisa com um pé, passa a outra perna e só então estica as duas; quem
## bateu fica na lona recuperando o ar antes de se sentar. O sinal do árbitro vem com os três já separados.

const Motion := preload("res://scripts/ui/fight2d/combat_motion.gd")
## Quanto ele leva para se levantar depois que a pegada solta, em segundos.
const SPAN := 2.1

## Trechos do corpo e a grossura de cada um, em alturas de cabeça.
const THICK := [[P.HIP, P.NECK, 0.5], [P.NECK, P.HEAD, 0.4], [P.HP, P.KN, 0.3], [P.HP + 1, P.KN + 1, 0.3], [P.KN, P.AN, 0.2], [P.KN + 1, P.AN + 1, 0.2],
	[P.SH, P.EL, 0.15], [P.SH + 1, P.EL + 1, 0.15], [P.EL, P.WR, 0.12], [P.EL + 1, P.WR + 1, 0.12]]

var _held: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array()]
var _faces: Array[Vector3] = [Vector3.UP, Vector3.UP]
var _free_at := -1.0
var _there := -1.0
var _near := 0
var _spot := Vector3.ZERO
var _turned := 0.0
## O pé que pisa primeiro e onde ele pisa.
var _first := 0
var _plant := Vector3.ZERO
## Até que altura cada pé sobe para passar por cima de quem está deitado.
var _over := [0.0, 0.0]
var _chosen := false


## Há uma finalização no chão em volume à espera da separação.
func wanted() -> bool:
	var st := v.brain
	if st._method != "FIN" or st._winner < 0 or not st.ref_mark.is_finite() or v._tv.on == "festa":
		return false
	if v._tv.on != "separa":
		return v._floor.weight > 0.9
	return not done()


func done() -> bool:
	return _free_at >= 0.0 and v.brain._end_t - _free_at >= SPAN


## O árbitro já está ao lado dos dois.
func arrived() -> bool:
	return v._tv.on == "separa" and _there >= 0.0


func begin() -> void:
	_free_at = -1.0
	_there = -1.0
	_chosen = false


func cue() -> String:
	return "pegada"


## A imagem é a mesma do lance: ninguém troca de lugar.
func joins() -> bool:
	return true


func play() -> void:
	var st := v.brain
	clock = st._end_t
	if _free_at < 0.0:
		if v._floor.live:
			for i in 2:
				_held[i] = Steady.points(v._figs[i])
				_faces[i] = v._figs[i].get("frame_face", Vector3.UP)
		elif _held[0].size() == P.COUNT and _held[1].size() == P.COUNT:
			_free_at = clock
			_plan()
	var free := clock - _free_at if _free_at >= 0.0 else -1.0
	if free >= 0.0:
		_play_beaten(free)
		_play_winner(free)
	_play_ref(free)


# --- Quem venceu ----------------------------------------------------------------------------

## Onde ele fica de pé: fora de cima do outro, longe do árbitro e sem passar entre os dois e a câmera.
func _plan() -> void:
	var st := v.brain
	var fig: Dictionary = v._figs[st._winner]
	var r: Rig2D = fig.rig
	var u := r.height_k
	var from := _held[st._winner]
	var foe := _held[1 - st._winner]
	var at := from[P.HIP] * FLAT
	var mark := Vector3(st.ref_mark.x, 0, st.ref_mark.y)
	var lens_at := (v._cam_pos - v._cam_look) * FLAT
	var best := INF
	for n in 24:
		for ring in 3:
			var to := at + Vector3.RIGHT.rotated(Vector3.UP, TAU * n / 24.0) * (1.7 + 0.5 * ring) * u
			if to.length() > v._bowl.apothem - 2.6:
				continue
			var cost := ring * 0.25 + maxf(0.0, 2.3 * u - to.distance_to(mark)) * 2.0
			cost += 2.2 * maxf(0.0, 1.35 - _gap(to, foe) / u) + 0.5 * maxf(0.0, 0.5 - _gap(at.lerp(to, 0.6), foe) / u)
			# Na frente da lente ele taparia quem ficou na lona.
			cost += 1.6 * maxf(0.0, (to - foe[P.HIP] * FLAT).normalized().dot(lens_at.normalized()) - 0.35)
			if cost < best:
				best = cost
				_spot = to
	var way := (_spot - at).normalized()
	# De pé ele já olha para a casa, e não para a grade colada no rosto.
	_turned = Actor.yaw_of((-_spot).normalized() * 0.7 + lens_at.normalized())
	var hips := P.pelvis_of(from).z * FLAT
	_first = 0 if hips.dot(way) > 0.0 else 1
	if absf(hips.dot(way)) < 0.25:
		_first = 0 if from[P.AN].distance_to(_spot) < from[P.AN + 1].distance_to(_spot) else 1
	_plant = at + way * 0.95 * u
	for turn in 8:
		if _gap(_plant, foe) > 0.62 * u:
			break
		_plant += way * 0.16 * u
	_over[_first] = _hurdle(from[P.AN + _first], _plant, foe, u)
	_over[1 - _first] = _hurdle(from[P.AN + 1 - _first], _spot, foe, u)


## A altura que um pé precisa para ir de um ponto ao outro sem passar por dentro de quem está no caminho.
static func _hurdle(a: Vector3, b: Vector3, body: PackedVector3Array, u: float) -> float:
	var out := 0.0
	for n in range(1, 8):
		var at := a.lerp(b, n / 8.0) * FLAT
		for e: Array in THICK:
			var near := Geometry3D.get_closest_point_to_segment(at, body[e[0]] * FLAT, body[e[1]] * FLAT + Vector3.RIGHT * 0.001)
			if near.distance_to(at) < (float(e[2]) + 0.22) * u:
				var full := (body[e[1]] - body[e[0]]) * FLAT
				var k := clampf((near - body[e[0]] * FLAT).length() / maxf(0.01, full.length()), 0.0, 1.0)
				out = maxf(out, (lerpf(body[e[0]].y, body[e[1]].y, k) / u + float(e[2]) + 0.22) / maxf(0.5, sin(PI * n / 8.0)))
	return out


## Do ponto na lona até o corpo deitado.
static func _gap(at: Vector3, body: PackedVector3Array) -> float:
	var out := INF
	for e: Array in THICK:
		var a := body[e[0]] * FLAT
		out = minf(out, Geometry3D.get_closest_point_to_segment(at, a, body[e[1]] * FLAT + Vector3.RIGHT * 0.001).distance_to(at) - float(e[2]))
	return out


func _play_winner(free: float) -> void:
	var st := v.brain
	var fig: Dictionary = v._figs[st._winner]
	var r: Rig2D = fig.rig
	var to := idle(fig, _spot, rad_to_deg(_turned), "fala_calma", free, 0.7, 0.0, false)
	var p := clampf(free / SPAN, 0.0, 1.0)
	var look := _climb(_held[st._winner], to, r, fig.body, p)
	if not v._ref_fig.is_empty() and v._ref_fig.has("frame_head"):
		var eyes := look.eyes
		watch(look, v._ref_fig.root.transform * (v._ref_fig.frame_head as Vector3) if v._ref_fig.root.transform != Transform3D.IDENTITY else v._ref_fig.frame_head)
		look.eyes = turn(look.eyes, eyes, smoothstep(0.34, 0.62, p))
	look.mood = mixed(face_of(COLD), face_of(ROAR), smoothstep(0.42, 0.70, p))
	wear(fig, look)


static func mixed(a: PackedFloat32Array, b: PackedFloat32Array, w: float) -> PackedFloat32Array:
	var out := a.duplicate()
	for n in mini(a.size(), b.size()):
		out[n] = lerpf(a[n], b[n], w)
	return out


## Do chão para de pé, um apoio de cada vez.
func _climb(from: PackedVector3Array, to: Look, r: Rig2D, body: Human3D, p: float) -> Look:
	var u := r.height_k
	var goal := to.p
	var cf := P.chest_of(from)
	var pf := P.pelvis_of(from)
	var ct := P.chest_of(goal)
	var pt := P.pelvis_of(goal)
	var face := cf.x * FLAT if (cf.x * FLAT).length() > 0.35 else cf.y * FLAT
	var yaw := lerp_angle(Actor.yaw_of(face), Actor.yaw_of(ct.x), 0.5)
	var ahead := Vector3(cos(yaw), 0, sin(yaw))
	var across := ahead.cross(Vector3.UP)
	var bent := Basis(across, -0.62) * Basis(ahead, Vector3.UP, across)
	var half := Basis(across, -0.26) * Basis(ahead, Vector3.UP, across)
	var w1 := smoothstep(0.0, 0.42, p)
	var w2 := smoothstep(0.50, 0.95, p)
	var chest := Basis(cf.get_rotation_quaternion().slerp(bent.get_rotation_quaternion(), w1).slerp(ct.get_rotation_quaternion(), w2))
	var pelvis := Basis(pf.get_rotation_quaternion().slerp(half.get_rotation_quaternion(), w1).slerp(pt.get_rotation_quaternion(), w2))
	# A bacia sobe até a altura do joelho, passa para cima do primeiro pé e só então sobe de vez.
	var start := from[P.HIP]
	var low := maxf(start.y, 1.72 * u)
	var hip := (start * FLAT).lerp(_plant.lerp(start * FLAT, 0.42), smoothstep(0.14, 0.50, p)).lerp(goal[P.HIP] * FLAT, smoothstep(0.48, 0.94, p))
	hip.y = lerpf(lerpf(lerpf(start.y, low, smoothstep(0.03, 0.36, p)), 2.45 * u, smoothstep(0.36, 0.60, p)), goal[P.HIP].y, smoothstep(0.54, 0.92, p))
	var out := PackedVector3Array()
	out.resize(P.COUNT)
	out[P.HIP] = hip
	out[P.NECK] = hip + chest.y * r.torso_length * u
	var tall := (r.neck_length + Rig2D.R_HEAD) * u
	var crown := (from[P.HEAD] - from[P.NECK]).normalized().slerp((chest.y + Vector3.UP * 0.5).normalized(), w1).slerp((goal[P.HEAD] - goal[P.NECK]).normalized(), w2)
	out[P.HEAD] = out[P.NECK] + crown * tall
	var off := body.shoulder_offset(0, u)
	for s in 2:
		var z := 1.0 if s == 0 else -1.0
		out[P.SH + s] = out[P.NECK] + chest * Vector3(off.x, off.y, absf(off.z) * z)
		out[P.HP + s] = hip + pelvis.z * body.hw * z
		_foot(out, from, goal, r, s, p, ahead, across * z, u)
	for s in 2:
		var z := 1.0 if s == 0 else -1.0
		# Larga a pegada, apoia a mão no joelho que empurra e solta o braço de pé.
		var mid := out[P.KN + s] + (Vector3.UP * 0.30 - ahead * 0.20) * u if s == _first else out[P.SH + s] + (ahead * 0.85 + across * z * 0.45 - Vector3.UP * 1.55) * u
		var hand := from[P.WR + s].lerp(mid, smoothstep(0.02, 0.34, p)).lerp(goal[P.WR + s], smoothstep(0.60, 0.97, p))
		hand.y = maxf(hand.y, 0.16 * u)
		var was := from[P.EL + s] - (from[P.SH + s] + from[P.WR + s]) * 0.5
		var pole := (was.normalized() if was.length() > 0.05 * u else -Vector3.UP).lerp(across * z * 0.8 - ahead * 0.6 - Vector3.UP * 0.3, smoothstep(0.0, 0.30, p))
		Actor.reach(out, r, s, hand, pole)
	var look := Look.new(out, turn(turn(cf.x, (ahead - Vector3.UP * 0.1).normalized(), w1), to.eyes, w2), crown, Vector2(0.2, 0.2).lerp(to.palms, w2))
	return look


func _foot(out: PackedVector3Array, from: PackedVector3Array, goal: PackedVector3Array, r: Rig2D, s: int, p: float, ahead: Vector3, side: Vector3, u: float) -> void:
	var lead := s == _first
	var was := from[P.AN + s]
	var toe := (from[P.TO + s] - was).normalized()
	var end := goal[P.AN + s]
	var end_toe := (goal[P.TO + s] - end).normalized()
	var sole := maxf(end.y, 0.12 * u)
	var flat := (ahead * 0.9 + side * 0.25 - Vector3.UP * 0.22).normalized()
	var at: Vector3
	var way: Vector3
	var bend := 0.0
	if lead:
		var a := smoothstep(0.17, 0.44, p)
		var b := smoothstep(0.76, 0.98, p)
		var stop := _plant * FLAT + Vector3.UP * sole
		at = was.lerp(stop, a).lerp(end, b)
		at.y += (maxf(0.42, float(_over[s])) * sin(PI * clampf((p - 0.17) / 0.27, 0.0, 1.0)) + 0.20 * sin(PI * clampf((p - 0.76) / 0.22, 0.0, 1.0))) * u
		way = toe.slerp(flat, a).slerp(end_toe, b)
		bend = smoothstep(0.12, 0.38, p)
	else:
		var a := smoothstep(0.47, 0.79, p)
		at = was.lerp(end, a)
		at.y += maxf(0.46, float(_over[s])) * sin(PI * clampf((p - 0.47) / 0.32, 0.0, 1.0)) * u
		way = toe.slerp(end_toe, a)
		bend = smoothstep(0.42, 0.68, p)
	var h0 := out[P.HP + s]
	var pole := from[P.KN + s] - (from[P.HP + s] + was) * 0.5
	var full := goal[P.KN + s] - (goal[P.HP + s] + end) * 0.5
	pole = pole.normalized().lerp((ahead + side * 0.35 + Vector3.UP * 0.2).normalized(), bend).lerp(full.normalized(), smoothstep(0.80, 1.0, p))
	var leg: Array = Motion.solve(h0, h0, at, pole, r.thigh_length * u, r.shin_length * u, 0.1, 1.0)
	out[P.KN + s] = leg[0]
	out[P.KN + s].y = maxf(out[P.KN + s].y, 0.17 * u)
	out[P.AN + s] = leg[1]
	out[P.TO + s] = leg[1] + way * from[P.AN + s].distance_to(from[P.TO + s])
	out[P.TO + s].y = maxf(out[P.TO + s].y, 0.04 * u)


# --- Quem bateu -----------------------------------------------------------------------------

## A festa já começou e quem bateu ainda está se sentando.
func beaten() -> void:
	if _free_at >= 0.0 and v.brain._end_t - _free_at < 3.3:
		_play_beaten(v.brain._end_t - _free_at)


func _play_beaten(free: float) -> void:
	var st := v.brain
	if st._fin_how in ["sleep", "break"]:
		return
	var fig: Dictionary = v._figs[1 - st._winner]
	var held := _held[1 - st._winner]
	var c := P.chest_of(held)
	var now := seen(fig)
	var rest_at := Look.new(held, _faces[1 - st._winner], (held[P.HEAD] - held[P.NECK]).normalized(), Vector2(0.4, 0.4))
	# O braço que estava preso no ar cai: uma mão no rosto, a outra na barriga. Respira deitado e só então se senta.
	var u: float = fig.rig.height_k
	var cover := 0 if held[P.WR].distance_to(held[P.HEAD]) < held[P.WR + 1].distance_to(held[P.HEAD]) else 1
	for s in 2:
		var z := 1.0 if s == 0 else -1.0
		var goal := held[P.HEAD] + (_faces[1 - st._winner] * 0.58 - c.y * 0.10 + c.z * z * 0.12) * u if s == cover else held[P.HIP].lerp(held[P.NECK], 0.42) + (c.x * 0.66 + c.z * z * 0.16) * u
		goal.y = maxf(goal.y, 0.2 * u)
		Actor.reach(rest_at.p, fig.rig, s, held[P.WR + s].lerp(goal, smoothstep(0.05, 0.95, free)), c.z * z - c.y * 0.3 + c.x * 0.25)
	var sit := smoothstep(0.95, 3.2, free)
	var look := mix(rest_at, now, sit)
	# A cabeça vira junto com o peito: girar só o olhar quebrava o pescoço no meio do caminho.
	var b := P.chest_of(now.p)
	var mid := P.chest_of(look.p)
	look.eyes = mid * (c.inverse() * rest_at.eyes).normalized().slerp((b.inverse() * now.eyes).normalized(), sit)
	look.crown = (look.p[P.HEAD] - look.p[P.NECK]).normalized()
	look.mood = face_of(WORK, 0.25 + 0.25 * sin(free * 5.0), maxf(wink(0.7), 0.55))
	wear(fig, look)


# --- O árbitro ------------------------------------------------------------------------------

func _play_ref(free: float) -> void:
	var fig := v._ref_fig
	var st := v.brain
	if fig.is_empty() or not fig.root.visible or not st.ref_mark.is_finite():
		return
	var r: Rig2D = st.ref
	var u := r.height_k
	var was := seen(fig)
	var mark := Vector3(st.ref_mark.x, 0, st.ref_mark.y)
	if _there < 0.0:
		if was.p.size() != P.COUNT or (was.p[P.HIP] * FLAT).distance_to(mark) > 0.85 * u:
			return
		_there = clock
		var won_at := Steady.points(v._figs[st._winner])
		_near = 0 if won_at[P.SH].distance_to(was.p[P.NECK]) < won_at[P.SH + 1].distance_to(was.p[P.NECK]) else 1
	var down := smoothstep(0.0, 0.40, clock - _there) * (1.0 - smoothstep(0.34, 1.0, free))
	if down <= 0.0:
		return
	var won: Rig2D = st.rigs[st._winner]
	var body := Steady.points(v._figs[st._winner])
	var held := _held[st._winner] if free >= 0.0 else body
	var chest := held[P.NECK].lerp(held[P.HIP], 0.3) * FLAT
	var toward := (chest - mark).normalized()
	var look := on_knees(r, fig.body, mark, Actor.yaw_of(toward), clock, 0.66, 1.58)
	bow_head(look, r, body[P.HEAD], 0.3)
	watch(look, body[P.HEAD])
	# Uma mão no ombro e a outra no braço que aperta, do lado de cá. Solta quando ele começa a subir.
	var grab := smoothstep(0.10, 0.42, clock - _there) * (1.0 - smoothstep(0.10, 0.55, free))
	var near := _near
	var frame := P.chest_of(body)
	var out := (look.p[P.NECK] - body[P.NECK]).normalized()
	var skin := Vector3(out.dot(frame.x), out.dot(frame.y), out.dot(frame.z))
	rest(look, r, near, body, won, "ombro_d" if near == 0 else "ombro_e", 0.35, skin, toward.cross(Vector3.UP) * (1.0 if near == 0 else -1.0) - Vector3.UP * 0.4, grab)
	rest(look, r, 1 - near, body, won, "tronco", 0.72, skin, toward.cross(Vector3.UP) * (-1.0 if near == 0 else 1.0) - Vector3.UP * 0.4, grab)
	look.mood = face_of(URGE, 0.5 + 0.4 * sin(clock * 9.0))
	wear(fig, mix(was, look, down))


# --- Câmera ---------------------------------------------------------------------------------

func cast() -> void:
	put_away()
	v._scene = "cena"
	v._subjects = [v._figs[0], v._figs[1]]
	if not v._ref_fig.is_empty():
		v._subjects.append(v._ref_fig)


## Um plano só, do toque até ele ficar de pé: os dois na lona e o árbitro atrás, com folga para quem se levanta.
func lens(dt: float, cut: bool) -> void:
	var st := v.brain
	var u: float = v._figs[st._winner].rig.height_k
	if not _chosen:
		_chosen = true
		_yaw = PI * 0.5 - v._open_side(0.0, 0.12)
		cut = true
	lamp(0.3)
	var list := PackedVector3Array()
	var mid := Vector3.ZERO
	for i in 2:
		var p := Steady.points(v._figs[i])
		list.append_array(PackedVector3Array([p[P.HEAD] + Vector3.UP * 0.5 * u, p[P.HIP], p[P.AN], p[P.AN + 1]]))
		mid += p[P.HIP] * FLAT * 0.5
	var mark := Vector3(st.ref_mark.x, 0, st.ref_mark.y)
	list.append_array(PackedVector3Array([mark, mark + Vector3.UP * 7.9 * u]))
	v._cam.fov = 32.0
	var narrow := aspect() < 0.8
	shoot(list, mid.lerp(mark, 0.35) + Vector3.UP * (2.9 if not narrow else 3.3) * u, eye(_yaw, 0.13), 0.5 * u, 2.6, dt, cut, 15.0 - 0.6 * minf(clock, 3.0), 0.8)
