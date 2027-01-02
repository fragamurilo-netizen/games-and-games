extends "res://scripts/ui/fight2d/tv_scene_3d.gd"
## A finalização, do toque na lona até quem venceu ficar de pé (4.63): o árbitro chega, ajoelha ao lado dos dois e tira a
## pegada com as mãos; quem apertava ergue o tronco, pisa com um pé, passa a outra perna e só então estica as duas; quem
## bateu rola de costas e fica na lona recuperando o ar, com a mão no rosto. O sinal do árbitro vem com os três separados.
## No nocaute com golpes depois do apagão é a mesma saída: ele só sai de cima com as mãos do árbitro nele, e quem apagou
## continua largado onde caiu. A câmera da luta segue no ar, sem corte.

const Motion := preload("res://scripts/ui/fight2d/combat_motion.gd")
## Quanto ele leva para se levantar depois que a pegada solta, em segundos.
const SPAN := 2.1
## De cima de quem apagou não há pegada a desfazer, mas ele está cansado: apoia, levanta e só então se solta.
const SPAN_OUT := 2.55
## Quanto ele espera em cima pelas mãos do árbitro, no máximo.
const PATIENCE := 1.4
## De pé, ele ainda toma fôlego antes de sair comemorando.
const BREATH := 0.65
## O árbitro dobra os joelhos neste tempo, e as mãos chegam no fim da descida.
const KNEEL := 0.95
const HANDS := 0.62

## Trechos do corpo e a grossura de cada um, em alturas de cabeça.
const THICK := [[P.HIP, P.NECK, 0.5], [P.NECK, P.HEAD, 0.4], [P.HP, P.KN, 0.3], [P.HP + 1, P.KN + 1, 0.3], [P.KN, P.AN, 0.2], [P.KN + 1, P.AN + 1, 0.2],
	[P.SH, P.EL, 0.15], [P.SH + 1, P.EL + 1, 0.15], [P.EL, P.WR, 0.12], [P.EL + 1, P.WR + 1, 0.12]]

const BONES := [[P.HIP, P.NECK], [P.NECK, P.HEAD], [P.NECK, P.SH], [P.NECK, P.SH + 1], [P.HIP, P.HP], [P.HIP, P.HP + 1], [P.SH, P.EL], [P.SH + 1, P.EL + 1],
	[P.EL, P.WR], [P.EL + 1, P.WR + 1], [P.HP, P.KN], [P.HP + 1, P.KN + 1], [P.KN, P.AN], [P.KN + 1, P.AN + 1], [P.AN, P.TO], [P.AN + 1, P.TO + 1]]

var _held: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array()]
var _faces: Array[Vector3] = [Vector3.UP, Vector3.UP]
## A pose em que a parada por golpes os encontrou.
var _from: Array[PackedVector3Array] = [PackedVector3Array(), PackedVector3Array()]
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
## Onde quem bateu descansa: {at, axis, near, prone}.
var _sweep := PackedVector3Array()
var _sweep_t := 0.0
var _bed := {}
var _chosen := false
## Quem caiu acordado: há quanto tempo está na lona, e quanto os braços já cobriram o rosto.
var _down_for := 0.0
var _cover := 0.0


## Há uma finalização, ou uma parada por golpes, no chão em volume à espera da separação.
func wanted() -> bool:
	var st := v.brain
	if st._method != "FIN" and not st.mat_stop() and not st.top_stop() or st._winner < 0 or not st.ref_mark.is_finite() or v._tv.on == "festa":
		return false
	if v._tv.on != "separa":
		if st.top_stop():
			return st._end_t >= st._stop_time() - 0.30 and st._end_t < st._stop_time() + 0.1
		return v._floor.weight > 0.9
	return not done()


func done() -> bool:
	return _free_at >= 0.0 and v.brain._end_t - _free_at >= _span() + (BREATH if v.brain.top_stop() else 0.0)


func _span() -> float:
	return SPAN_OUT if v.brain.top_stop() else SPAN


## O árbitro já está ao lado dos dois.
func arrived() -> bool:
	return v._tv.on == "separa" and _there >= 0.0


func begin() -> void:
	_free_at = -1.0
	_there = -1.0
	_chosen = false
	_bed = {}
	_sweep = PackedVector3Array()
	_from = [PackedVector3Array(), PackedVector3Array()]


func cue() -> String:
	return "pegada"


## Nocaute em que ele não apagou. Com o outro ainda batendo por cima, os braços sobem para o rosto; sem ninguém em cima,
## ele fica um instante atordoado, rola e leva a mão à cabeça.
func come_to() -> void:
	var st := v.brain
	if not st.awake_ko() or st._ann > 0.0 or not st.replay.is_empty():
		_down_for = 0.0
		_cover = 0.0
		return
	var fig: Dictionary = v._figs[1 - st._winner]
	var u: float = fig.rig.height_k
	if st._end_t < 0.1:
		_free_at = -1.0
		_bed = {}
	if _free_at >= 0.0:
		if v._tv.on != "festa":
			beaten()
		return
	var p := Steady.points(fig)
	if p.size() != P.COUNT:
		return
	# Também vale quem caiu dobrado, de testa na lona e quadril para cima.
	var flat := p[P.NECK].y < 1.35 * u and p[P.HIP].y < 2.1 * u
	_down_for = _down_for + v._dt if flat else 0.0
	if st.top_stop():
		shield()
		return
	if _down_for < 0.45:
		return
	for i in 2:
		_held[i] = Steady.points(v._figs[i])
		_faces[i] = v._figs[i].get("frame_face", Vector3.UP)
	if _held[st._winner].size() != P.COUNT:
		return
	_free_at = st._end_t
	_make_bed()
	beaten()


## Os braços de quem está embaixo, consciente, cobrem o rosto enquanto os golpes descem.
func shield() -> void:
	var fig: Dictionary = v._figs[1 - v.brain._winner]
	if Steady.points(fig).size() != P.COUNT:
		return
	_cover = move_toward(_cover, 1.0 if _down_for > 0.06 else 0.0, v._dt / 0.42)
	if _cover <= 0.0:
		return
	var look := seen(fig)
	_guard(look, fig, look.eyes, smoothstep(0.0, 1.0, _cover))
	look.palms = Vector2(0.1, 0.1)
	look.mood = PackedFloat32Array([0.80, 0.15, 0.55, 0.75, 0.5, 0.0])
	wear(fig, look)


## Os punhos sobem para os dois lados do rosto, com os cotovelos para dentro.
func _guard(low: Look, fig: Dictionary, gaze: Vector3, shut: float) -> void:
	var lu: float = fig.rig.height_k
	var lc := P.chest_of(low.p)
	var face := (gaze + lc.x * 0.4).normalized()
	for s in 2:
		var z := 1.0 if s == 0 else -1.0
		var guard := low.p[P.HEAD] + (face * 0.66 + lc.z * z * 0.22 + lc.y * 0.06) * lu
		guard.y = maxf(guard.y, 0.2 * lu)
		# Cotovelos para dentro: as coxas de quem está montado passam rente ao tronco dele.
		Actor.reach(low.p, fig.rig, s, low.p[P.WR + s].lerp(guard, shut), lc.x * 0.9 - lc.y * 0.7 + lc.z * z * 0.10)


## A imagem é a mesma do lance: ninguém troca de lugar.
func joins() -> bool:
	return true


func play() -> void:
	var st := v.brain
	clock = st._end_t
	if _free_at < 0.0 and st.awake_ko():
		shield()
	if _free_at < 0.0:
		var busy: bool = v._floor.live
		if st.top_stop():
			# O último golpe termina; daí em diante ele fica em cima até sentir as mãos do árbitro.
			busy = clock < st._stop_time()
			if not busy and (_there < 0.0 or clock - _there < HANDS) and clock < st._stop_time() + PATIENCE:
				_hold()
				_play_ref(-1.0)
				return
		elif st._method != "FIN":
			busy = clock < st._stop_time()
			if busy:
				_pummel()
		if busy:
			for i in 2:
				_held[i] = Steady.points(v._figs[i])
				_faces[i] = v._figs[i].get("frame_face", Vector3.UP)
		elif _held[0].size() == P.COUNT and _held[1].size() == P.COUNT:
			_free_at = clock
			_plan()
	var free := clock - _free_at if _free_at >= 0.0 else -1.0
	if free >= 0.0:
		if not st.top_stop() or st.awake_ko():
			_play_beaten(free)
		_play_winner(free)
	_play_ref(free)


## Em cima de quem apagou, à espera das mãos do árbitro: para de bater e ergue os olhos para ele.
func _hold() -> void:
	var fig: Dictionary = v._figs[v.brain._winner]
	if _held[v.brain._winner].size() != P.COUNT:
		return
	var p := _held[v.brain._winner].duplicate()
	var look := Look.new(p, _faces[v.brain._winner], (p[P.HEAD] - p[P.NECK]).normalized(), Vector2(0.1, 0.1))
	look.mood = face_of(URGE, 0.3)
	wear(fig, look)


# --- Golpes até o árbitro chegar ------------------------------------------------------------

## Quem bate por cima só para quando a mão do árbitro chega: mais dois socos, com o tronco atrás. Quem está embaixo fecha
## os braços na frente do rosto.
func _pummel() -> void:
	var st := v.brain
	var a := st._winner
	if _from[0].size() != P.COUNT:
		for i in 2:
			_from[i] = Steady.points(v._figs[i])
			_faces[i] = v._figs[i].get("frame_face", Vector3.UP)
	var looks: Array[Look] = []
	for i in 2:
		looks.append(Look.new(_from[i].duplicate(), _faces[i], (_from[i][P.HEAD] - _from[i][P.NECK]).normalized(), Vector2(0.05, 0.05)))
	var won: Dictionary = v._figs[a]
	var lost: Dictionary = v._figs[1 - a]
	var r: Rig2D = won.rig
	var u := r.height_k
	var top := looks[a]
	var low := looks[1 - a]
	var lu: float = lost.rig.height_k
	# Os braços de quem está embaixo sobem para o rosto.
	var shut := smoothstep(0.0, 0.34, clock)
	var lc := P.chest_of(low.p)
	var face := (_faces[1 - a] + lc.x * 0.4).normalized()
	_guard(low, lost, _faces[1 - a], shut)
	var target := low.p[P.HEAD] + face * 0.40 * lu
	var lead := 0 if top.p[P.WR].distance_to(target) > top.p[P.WR + 1].distance_to(target) else 1
	for n in st.MAT_BLOWS.size():
		var t := clock - float(st.MAT_BLOWS[n])
		if t <= 0.0 or t >= 0.62:
			continue
		var s := (lead + n) % 2
		var z := 1.0 if s == 0 else -1.0
		var cock := smoothstep(0.0, 0.19, t) * (1.0 - smoothstep(0.19, 0.28, t))
		var hit := smoothstep(0.17, 0.27, t) * (1.0 - smoothstep(0.31, 0.60, t))
		var c := P.chest_of(top.p)
		lean(top.p, c.y, z * (0.34 * hit - 0.30 * cock))
		lean(top.p, c.z, -0.12 * hit + 0.08 * cock)
		c = P.chest_of(top.p)
		var back := top.p[P.SH + s] + (c.y * 0.62 - c.x * 0.30 + c.z * z * 0.55) * u
		var hand := top.p[P.WR + s].lerp(back, cock).lerp(target + (top.p[P.SH + s] - target).normalized() * 0.30 * u, hit)
		Actor.reach(top.p, r, s, hand, c.z * z * 0.9 + c.y * 0.25 - c.x * 0.2)
		# A cabeça de quem recebe vai com o golpe.
		var push := (target - back).normalized()
		low.p[P.HEAD] += push.slide(low.crown) * 0.16 * lu * smoothstep(0.25, 0.30, t) * (1.0 - smoothstep(0.30, 0.55, t))
	var tall: float = (lost.rig.neck_length + Rig2D.R_HEAD) * lu
	low.p[P.HEAD] = low.p[P.NECK] + (low.p[P.HEAD] - low.p[P.NECK]).normalized() * tall
	low.p[P.HEAD].y = maxf(low.p[P.HEAD].y, 0.40 * lu)
	low.crown = (low.p[P.HEAD] - low.p[P.NECK]).normalized()
	watch(top, low.p[P.HEAD])
	top.mood = face_of(URGE, 0.25)
	low.mood = PackedFloat32Array([0.85, 0.20, 0.5, 0.7, 0.4, 0.0])
	wear(won, top)
	wear(lost, low)


# --- Quem venceu ----------------------------------------------------------------------------

## Onde quem bateu fica: de costas no lugar em que estava, um pouco para o lado quando quem apertava está embaixo dele. De
## bruços ele recolhe os joelhos e apoia a testa nas mãos: ninguém dá meia-volta deitado à toa.
func _make_bed() -> void:
	var st := v.brain
	var held := _held[1 - st._winner]
	var won := _held[st._winner]
	var u: float = v._figs[1 - st._winner].rig.height_k
	var c := P.chest_of(held)
	var axis := (held[P.HIP] - held[P.NECK]) * FLAT
	if axis.length() < 1.0 * u:
		axis = c.x * FLAT if (c.x * FLAT).length() > 0.3 else -c.y * FLAT
	axis = axis.normalized() if axis.length() > 0.05 else Vector3.RIGHT
	var at := held[P.NECK].lerp(held[P.HIP], 0.45) * FLAT
	var side := (at - won[P.NECK].lerp(won[P.HIP], 0.5) * FLAT).slide(axis)
	side = side.normalized() if side.length() > 0.1 * u else axis.cross(Vector3.UP)
	for n in 6:
		if _gap(at, won) > 0.35 * u:
			break
		at += side * 0.14 * u
	var lens_at := (v._cam_pos - v._cam_look) * FLAT
	_bed = {"at": at.limit_length(v._bowl.apothem - 3.0), "axis": axis, "near": 0 if axis.cross(Vector3.UP).dot(lens_at) < 0.0 else 1, "prone": c.x.y < -0.25}


## Onde ele fica de pé: fora de cima do outro, longe do árbitro e sem passar entre os dois e a câmera.
func _plan() -> void:
	var st := v.brain
	if not st.top_stop() or st.awake_ko():
		_make_bed()
	var fig: Dictionary = v._figs[st._winner]
	var r: Rig2D = fig.rig
	var u := r.height_k
	var from := _held[st._winner]
	# O outro também se mexe: conta a pose da pegada e a do descanso.
	var foe := _held[1 - st._winner]
	var laid := foe if st.top_stop() and not st.awake_ko() else _resting(1.6).p
	var at := from[P.HIP] * FLAT
	var mark := Vector3(st.ref_mark.x, 0, st.ref_mark.y)
	var lens_at := (v._cam_pos - v._cam_look) * FLAT
	var list: Array = []
	for n in 24:
		for ring in 3:
			var to := at + Vector3.RIGHT.rotated(Vector3.UP, TAU * n / 24.0) * (1.7 + 0.5 * ring) * u
			if to.length() > v._bowl.apothem - 2.6:
				continue
			# Folga para os braços do árbitro, que sobem no sinal, e ninguém na frente do rosto dele.
			var cost := ring * 0.25 + maxf(0.0, 2.9 * u - to.distance_to(mark)) * 2.0
			if st.top_stop():
				# A câmera da luta ainda gira em volta deles enquanto ele se levanta: o lugar vale para todo esse arco.
				for turn: float in [-0.5, -0.25, 0.0, 0.25, 0.5]:
					cost += 1.3 * maxf(0.0, 1.7 - _beside(mark, to, turn) / u)
				cost += 1.2 * maxf(0.0, (to - at).normalized().dot((mark - at).normalized()) + 0.1)
			else:
				cost += 1.5 * maxf(0.0, 1.0 - _beside(mark, to) / u)
			cost += 2.2 * maxf(0.0, 1.35 - minf(_gap(to, foe), _gap(to, laid)) / u) + 0.5 * maxf(0.0, 0.5 - _gap(at.lerp(to, 0.6), foe) / u)
			# Na frente da lente ele taparia quem ficou na lona.
			cost += 1.6 * maxf(0.0, (to - foe[P.HIP] * FLAT).normalized().dot(lens_at.normalized()) - 0.35)
			list.append([cost, to])
	list.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])
	# Entre os melhores lugares, o que pede menos perna por cima de quem está deitado.
	var best := INF
	_spot = at
	for e: Array in list.slice(0, 7):
		var cost: float = e[0]
		for s in 2:
			cost += 0.55 * maxf(_hurdle(from[P.AN + s], e[1], foe, u), _hurdle(from[P.AN + s], e[1], laid, u))
		if cost < best:
			best = cost
			_spot = e[1]
	var way := (_spot - at).normalized()
	# De pé ele já olha para a casa, e não para a grade colada no rosto.
	_turned = Actor.yaw_of((-_spot).normalized() * 0.7 + lens_at.normalized())
	var hips := P.pelvis_of(from).z * FLAT
	_first = 0 if hips.dot(way) > 0.0 else 1
	if absf(hips.dot(way)) < 0.25:
		_first = 0 if from[P.AN].distance_to(_spot) < from[P.AN + 1].distance_to(_spot) else 1
	_plant = at + way * 0.95 * u
	for turn in 8:
		if minf(_gap(_plant, foe), _gap(_plant, laid)) > 0.62 * u:
			break
		_plant += way * 0.16 * u
	_over[_first] = maxf(_hurdle(from[P.AN + _first], _plant, foe, u), _hurdle(from[P.AN + _first], _plant, laid, u))
	_over[1 - _first] = maxf(_hurdle(from[P.AN + 1 - _first], _spot, foe, u), _hurdle(from[P.AN + 1 - _first], _spot, laid, u))


## A que distância `who` passa da linha entre a câmera (girada de `turn`) e `to`. INF quando está atrás dele.
func _beside(who: Vector3, to: Vector3, turn := 0.0) -> float:
	var mid := v._cam_look * FLAT
	var cam := mid + (v._cam_pos * FLAT - mid).rotated(Vector3.UP, turn)
	var line := to - cam
	var along := (who - cam).dot(line.normalized())
	return INF if along > line.length() else (who - cam - line.normalized() * along).length()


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


## O mesmo ponto, empurrado para fora do corpo do outro quando cai dentro dele.
static func _outside(at: Vector3, body: PackedVector3Array, u: float) -> Vector3:
	for e: Array in THICK:
		var near := Geometry3D.get_closest_point_to_segment(at, body[e[0]], body[e[1]])
		var want := (float(e[2]) + 0.16) * u
		var gap := at.distance_to(near)
		if gap < want:
			at = near + ((at - near) / maxf(0.001, gap) + Vector3.UP * 0.6).normalized() * want
	return at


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
	var p := clampf(free / _span(), 0.0, 1.0)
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
	var hip := (start * FLAT).lerp(_plant.lerp(start * FLAT, 0.42), smoothstep(0.18, 0.62, p)).lerp(goal[P.HIP] * FLAT, smoothstep(0.50, 0.94, p))
	hip.y = lerpf(lerpf(lerpf(start.y, low, smoothstep(0.03, 0.34, p)), 2.70 * u, smoothstep(0.32, 0.58, p)), goal[P.HIP].y, smoothstep(0.54, 0.92, p))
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
		hand = hand.lerp(_outside(hand, Steady.points(v._figs[1 - v.brain._winner]), u), smoothstep(0.06, 0.20, p) * (1.0 - smoothstep(0.55, 0.70, p)))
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
		bend = smoothstep(0.34, 0.56, p)
	var h0 := out[P.HP + s]
	var pole := from[P.KN + s] - (from[P.HP + s] + was) * 0.5
	var full := goal[P.KN + s] - (goal[P.HP + s] + end) * 0.5
	# A perna que passa por cima vai com o joelho alto.
	pole = pole.normalized().lerp((ahead + side * 0.35 + Vector3.UP * (0.2 if lead else 1.1)).normalized(), bend).lerp(full.normalized(), smoothstep(0.80, 1.0, p))
	var leg: Array = Motion.solve(h0, h0, at, pole, r.thigh_length * u, r.shin_length * u, 0.1, 1.0)
	out[P.KN + s] = leg[0]
	out[P.KN + s].y = maxf(out[P.KN + s].y, 0.17 * u)
	out[P.AN + s] = leg[1]
	out[P.TO + s] = leg[1] + way * from[P.AN + s].distance_to(from[P.TO + s])
	out[P.TO + s].y = maxf(out[P.TO + s].y, 0.04 * u)


# --- Quem bateu -----------------------------------------------------------------------------

## A festa já começou e quem bateu continua na lona.
func beaten() -> void:
	if _free_at >= 0.0 and not _bed.is_empty():
		_play_beaten(v.brain._end_t - _free_at)


## Ele descansa na lona na pose desta cena.
func resting() -> bool:
	return _free_at >= 0.0 and not _bed.is_empty()


## A pose em que ele acaba, com as pernas já recolhidas.
func later() -> PackedVector3Array:
	return _resting(5.0).p


## Deitado de costas, os joelhos dobrados, uma mão na barriga e a outra no rosto. De bruços, a testa nas mãos. Quem apagou
## fica largado; quem teve o braço torcido segura o braço.
func _resting(free: float) -> Look:
	var st := v.brain
	var fig: Dictionary = v._figs[1 - st._winner]
	var r: Rig2D = fig.rig
	var u := r.height_k
	var axis: Vector3 = _bed.axis
	var at: Vector3 = _bed.at
	var near: int = _bed.near
	var puff := free * 2.3
	var choked := st._method == "FIN" and st._fin_how == "sleep"
	if _bed.prone and not choked:
		var ahead := -axis
		var across := ahead.cross(Vector3.UP)
		var low := on_knees(r, fig.body, at - ahead * (1.45 if st.awake_ko() else 0.55) * u, Actor.yaw_of(ahead), puff, 1.22, 1.12)
		var brow := low.p[P.NECK] + (ahead * 0.72 - Vector3.UP * 0.34) * u
		brow.y = maxf(brow.y, 0.56 * u)
		low.p[P.HEAD] = low.p[P.NECK] + (brow - low.p[P.NECK]).normalized() * (r.neck_length + Rig2D.R_HEAD) * u
		for s in 2:
			var z := 1.0 if s == 0 else -1.0
			Actor.reach(low.p, r, s, low.p[P.HEAD] * FLAT + (Vector3.UP * 0.20 + ahead * 0.16 + across * z * 0.20) * u, across * z + Vector3.UP * 0.2)
		low.crown = (low.p[P.HEAD] - low.p[P.NECK]).normalized()
		low.eyes = (-Vector3.UP + ahead * 0.12).slide(low.crown).normalized()
		return low
	var slept := choked
	# Os joelhos só sobem depois que o outro passou por cima.
	var look := supine(r, fig.body, at, axis, puff, 0.0 if slept else smoothstep(1.9, 3.3, free), near)
	if slept:
		return look
	var far := 1 - near
	var z := 1.0 if far == 0 else -1.0
	var side := Vector3.UP.cross(-axis)
	var p := look.p
	var goal := p[P.HEAD] + (Vector3.UP * 0.55 - axis * 0.10 + side * z * 0.06) * u
	var on := smoothstep(0.8, 1.9, free) * (1.0 - smoothstep(4.6, 5.8, free))
	if st._method == "FIN" and st._fin_how == "break":
		goal = p[P.EL + near].lerp(p[P.WR + near], 0.45) + Vector3.UP * 0.20 * u
		on = smoothstep(0.3, 1.2, free)
	Actor.reach(p, r, far, p[P.WR + far].lerp(goal, on) + Vector3.UP * 0.34 * sin(PI * on) * u, side * z * 0.9 + Vector3.UP * 0.35)
	look.p = _settled(p, u)
	return look


## Deitado de vez: as costas encostam na lona.
static func _settled(p: PackedVector3Array, u: float) -> PackedVector3Array:
	var out := p.duplicate()
	# Pela bacia, que não respira: medido no tronco todo, o corpo subia e descia a cada respiração.
	var sink := Vector3.UP * minf(0.0, (0.02 + P.RADIUS[P.HIP]) * u - p[P.HIP].y)
	for n in P.COUNT:
		out[n] += sink
	return _limbs_up(out, p, p, 1.0, u)


func _play_beaten(free: float) -> void:
	var st := v.brain
	var fig: Dictionary = v._figs[1 - st._winner]
	var held := _held[1 - st._winner]
	var rest_at := _resting(free)
	# O peso sai de cima dele primeiro; então ele rola.
	var groggy := st.awake_ko()
	var w := smoothstep(0.30, 1.95, free) if not groggy else smoothstep(0.45, 3.0, free)
	# Depois dos socos ele segue com as mãos no rosto até o outro sair de cima: só então os braços descem.
	var arms := w if st._method == "FIN" else smoothstep(1.25, 2.6, free)
	if groggy and not st.top_stop():
		# Ninguém em cima: o braço que ainda vinha no ar acaba de cair, e só então ele se ajeita.
		held = _dropped(held, fig.rig, smoothstep(0.0, 0.34, free))
		arms = smoothstep(0.40, 2.2, free)
	var risen := groggy and bool(_bed.prone)
	if risen:
		w = smoothstep(0.5, 3.9, free)
	var body := _kneel_up(held, rest_at.p, w, fig.rig) if risen else _rolled(held, rest_at.p, w, fig.rig.height_k, arms)
	body = _swept(body, fig.rig.height_k, free)
	var look := Look.new(body, rest_at.eyes, rest_at.crown, Vector2(0.4, 0.4).lerp(rest_at.palms, w))
	# A cabeça vira junto com o peito: girar só o olhar quebrava o pescoço no meio do caminho.
	var a := P.chest_of(held)
	var b := P.chest_of(rest_at.p)
	look.eyes = P.chest_of(look.p) * (a.inverse() * _faces[1 - st._winner]).normalized().slerp((b.inverse() * rest_at.eyes).normalized(), w)
	look.crown = (look.p[P.HEAD] - look.p[P.NECK]).normalized()
	if groggy:
		# Olho meio aberto, que pisca pesado: está ali, mas ainda não inteiro.
		look.mood = PackedFloat32Array([maxf(0.42 + 0.14 * sin(free * 1.7), wink(1.9)), 0.16 + 0.12 * sin(free * 2.2), 0.15, 0.55, 0.45, 0.0])
		wear(fig, look)
		return
	match st._fin_how:
		"sleep":
			look.mood = PackedFloat32Array([0.97, 0.10, 0.0, 0.1, 0.2, 0.0])
		"break":
			look.mood = PackedFloat32Array([0.90, 0.25 + 0.20 * sin(free * 2.6), 0.55, 0.85, 0.5, 0.0])
		_:
			look.mood = face_of(WORK, 0.25 + 0.25 * sin(free * 4.8), maxf(wink(0.7), 0.55))
	wear(fig, look)


## O braço que a queda deixou no alto desce até a lona, ao lado do corpo.
static func _dropped(a: PackedVector3Array, r: Rig2D, w: float) -> PackedVector3Array:
	var out := a.duplicate()
	var u := r.height_k
	for s in 2:
		if a[P.WR + s].y < 0.42 * u:
			continue
		var from := a[P.WR + s]
		var away := ((from - a[P.SH + s]) * FLAT).normalized()
		var goal := (a[P.SH + s] + away * 1.25 * u) * FLAT + Vector3.UP * 0.16 * u
		Actor.reach(out, r, s, from.lerp(goal, w), away * 0.4 + Vector3.UP * 0.5)
	return out


## De uma pose a outra com o corpo rolando: o tronco gira inteiro e cada osso vai dentro do quadro dele.
static func _rolled(a: PackedVector3Array, b: PackedVector3Array, w: float, u: float, arms: float) -> PackedVector3Array:
	if w <= 0.0 and arms <= 0.0:
		return a
	if w >= 1.0 and arms >= 1.0:
		return b
	var ca := P.chest_of(a)
	var cb := P.chest_of(b)
	var c := Basis(ca.get_rotation_quaternion().slerp(cb.get_rotation_quaternion(), w))
	var out := a.duplicate()
	out[P.HIP] = a[P.HIP].lerp(b[P.HIP], w)
	for e: Array in BONES:
		var from := ca.inverse() * (a[e[1]] - a[e[0]])
		var to := cb.inverse() * (b[e[1]] - b[e[0]])
		var k := arms if int(e[1]) >= P.EL and int(e[1]) <= P.WR + 1 else w
		if int(e[0]) not in [P.HIP, P.NECK]:
			# Braço e perna vão pelo caminho curto de uma direção à outra, um pouco erguidos: presos ao giro do peito, o pé
			# dava a volta no corpo.
			var one := (a[e[1]] - a[e[0]]).normalized()
			var two := (b[e[1]] - b[e[0]]).normalized()
			# Direções quase opostas não têm caminho curto: a perna passa pelo lado dos pés, o braço por fora do ombro.
			var leg := int(e[0]) >= P.HP
			var open := (b[P.HIP] - b[P.NECK]).normalized() + Vector3.UP * 0.1 if leg else (b[P.SH + (int(e[1]) - P.EL) % 2] - b[P.NECK]).normalized() + Vector3.UP * 0.5
			var via := (one + two + open * 0.5).normalized()
			out[e[1]] = out[e[0]] + (one * (1.0 - k) * (1.0 - k) + via * 2.0 * k * (1.0 - k) + two * k * k).normalized() * lerpf(from.length(), to.length(), k)
			continue
		out[e[1]] = out[e[0]] + c * from.normalized().slerp(to.normalized(), k) * lerpf(from.length(), to.length(), k)
	return _grounded(out, a, b, w, u)


## O tronco rola encostado na lona: desce ou sobe até o ponto mais baixo dele tocar nela. Mão ou pé que passaria por baixo
## se dobra sozinho. Antes o corpo inteiro subia para salvar um pé, e ele rolava no ar.
const TRUNK := [P.HIP, P.NECK, P.HEAD, P.SH, P.SH + 1, P.HP, P.HP + 1]


static func air_of(p: PackedVector3Array, u: float) -> float:
	var air := INF
	for n: int in TRUNK:
		air = minf(air, p[n].y - P.RADIUS[n] * u)
	return air


static func _grounded(out: PackedVector3Array, a: PackedVector3Array, b: PackedVector3Array, w: float, u: float) -> PackedVector3Array:
	var keep := air_of(a, u) * (1.0 - smoothstep(0.0, 0.22, w)) + air_of(b, u) * smoothstep(0.78, 1.0, w)
	var fix := Vector3.UP * (keep - air_of(out, u))
	for n in P.COUNT:
		out[n] += fix
	return _limbs_up(out, a, b, w, u)


## Perna ou braço que troca de lado varre a lona até lá. Um osso quase em pé, ao deitar, escolhia o lado oposto de um
## quadro para o outro, e o pé pulava. Só o rumo na lona tem limite: a altura de cada ponta é a da pose.
func _swept(p: PackedVector3Array, u: float, free: float) -> PackedVector3Array:
	var dt := free - _sweep_t
	var out := p.duplicate()
	if _sweep.size() == P.COUNT and dt >= 0.0 and dt < 0.2:
		var step := 3.5 * u * dt
		for s in 2:
			for chain: Array in [[P.SH + s, P.EL + s, P.WR + s], [P.HP + s, P.KN + s, P.AN + s, P.TO + s]]:
				for k in range(1, chain.size()):
					var i: int = chain[k - 1]
					var j: int = chain[k]
					var was := (_sweep[j] - _sweep[i]) * FLAT
					var now := (p[j] - p[i]) * FLAT
					if was.distance_to(now) > step and was.length() > 0.02 * u and now.length() > 0.02 * u:
						var turn := was.signed_angle_to(now, Vector3.UP)
						var most := step / now.length()
						now = was.normalized().rotated(Vector3.UP, clampf(turn, -most, most)) * now.length()
					out[j] = out[i] + now + Vector3.UP * (p[j].y - p[i].y)
	_sweep = out
	_sweep_t = free
	return out


## Braço, perna e pé que ficariam embaixo da lona deitam nela, do ombro e do quadril para as pontas.
static func _limbs_up(out: PackedVector3Array, a: PackedVector3Array, b: PackedVector3Array, w: float, u: float) -> PackedVector3Array:
	var was := out.duplicate()
	for s in 2:
		for chain: Array in [[P.SH + s, P.EL + s, P.WR + s], [P.HP + s, P.KN + s, P.AN + s, P.TO + s]]:
			for k in range(1, chain.size()):
				var from: Vector3 = out[chain[k - 1]]
				var end_a := (a[chain[k]] - a[chain[k - 1]]) * FLAT
				var end_b := (b[chain[k]] - b[chain[k - 1]]) * FLAT
				out[chain[k]] = _above(from, from + was[chain[k]] - was[chain[k - 1]], P.RADIUS[chain[k]] * 0.9 * u, end_a.lerp(end_b, w))
	return out


## O osso de `from` a `to` com a ponta nunca abaixo de `least`, do mesmo tamanho. `lie` é para onde ele deita quando está
## quase em pé: sem isso o pé trocava de lado de um quadro para o outro.
static func _above(from: Vector3, to: Vector3, least: float, lie: Vector3) -> Vector3:
	if to.y >= least:
		return to
	var size := from.distance_to(to)
	var dy := clampf(least - from.y, -size, size)
	return from + ((to - from) * FLAT + lie * smoothstep(0.0, 0.5 * size, least - to.y)).normalized() * sqrt(maxf(0.0, size * size - dy * dy)) + Vector3.UP * dy


## De bruços até ajoelhado, com apoio: as mãos firmam na lona, os joelhos escorregam por ela até ficarem debaixo do
## quadril, que sobe por cima deles, e então ele senta nos calcanhares.
func _kneel_up(a: PackedVector3Array, b: PackedVector3Array, w: float, r: Rig2D) -> PackedVector3Array:
	var u := r.height_k
	var thigh := r.thigh_length * u
	var knee := 0.25 * u
	var out := _rolled(a, b, w, u, w)
	var from := -acos(clampf((a[P.HIP].y - knee) / thigh, 0.02, 1.0))
	var tucked := 0.0
	for s in 2:
		tucked -= (a[P.KN + s] - a[P.HP + s]).dot(_bed.axis)
	if tucked > 0.0:
		# Caiu já com os joelhos embaixo dele.
		from = -from
	var to := acos(clampf((b[P.HIP].y - knee) / thigh, 0.02, 1.0))
	var lean := lerpf(from, to, w)
	var hip := a[P.HIP].lerp(b[P.HIP], w) * FLAT + Vector3.UP * (knee + thigh * cos(lean))
	var fix := hip - out[P.HIP]
	for n in P.COUNT:
		out[n] += fix
	# O ombro não sobe além do braço apoiado.
	var tall := (r.upper_arm + r.forearm) * 0.86 * u
	if out[P.NECK].y > tall:
		var back := out[P.NECK] - out[P.HIP]
		var dy := tall - out[P.HIP].y
		var laid := (back * FLAT).normalized() * sqrt(maxf(0.0, back.length_squared() - dy * dy)) + Vector3.UP * dy
		for n: int in [P.NECK, P.HEAD, P.SH, P.SH + 1]:
			out[n] += laid - back
	var across := (-Vector3(_bed.axis)).cross(Vector3.UP)
	var early := smoothstep(0.0, 0.15, w)
	for s in 2:
		var z := 1.0 if s == 0 else -1.0
		var hp := out[P.HP + s]
		var drop := clampf(hp.y - knee, 0.0, thigh)
		var far := sqrt(thigh * thigh - drop * drop)
		var behind := ((a[P.KN + s] - a[P.HP + s]) * FLAT).normalized()
		var front := ((b[P.KN + s] - b[P.HP + s]) * FLAT).normalized()
		var way := (behind.lerp(front, smoothstep(-0.75, 0.75, lean)) * far - Vector3.UP * drop).normalized()
		out[P.KN + s] = hp + (a[P.KN + s] - a[P.HP + s]).normalized().slerp(way, early) * thigh
		var shin_a := a[P.AN + s] - a[P.KN + s]
		var shin_b := b[P.AN + s] - b[P.KN + s]
		out[P.AN + s] = _flat_bone(out[P.KN + s], shin_a, shin_b, w, lerpf(lerpf(a[P.AN + s].y, 0.16 * u, early), b[P.AN + s].y, smoothstep(0.7, 1.0, w)))
		out[P.TO + s] = _flat_bone(out[P.AN + s], a[P.TO + s] - a[P.AN + s], b[P.TO + s] - b[P.AN + s], w, lerpf(lerpf(a[P.TO + s].y, 0.08 * u, early), b[P.TO + s].y, smoothstep(0.7, 1.0, w)))
		var plant := smoothstep(0.0, 0.34, w)
		Actor.reach(out, r, s, a[P.WR + s].lerp(b[P.WR + s], plant) + Vector3.UP * 0.22 * sin(PI * plant) * u, across * z + Vector3.UP * 0.35)
	return out


## Canela ou pé deitado na lona: gira de uma direção à outra com a ponta na altura `y`.
static func _flat_bone(from: Vector3, a: Vector3, b: Vector3, w: float, y: float) -> Vector3:
	var size := lerpf(a.length(), b.length(), w)
	var dy := clampf(y - from.y, -size, size)
	return from + (a * FLAT).normalized().slerp((b * FLAT).normalized(), w).normalized() * sqrt(maxf(0.0, size * size - dy * dy)) + Vector3.UP * dy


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
	var calm := st.top_stop()
	var down := smoothstep(0.0, KNEEL if calm else 0.60, clock - _there) * (1.0 - smoothstep(0.55 if calm else 0.32, 1.95 if calm else 1.30, free))
	if down <= 0.0:
		return
	var won: Rig2D = st.rigs[st._winner]
	var body := Steady.points(v._figs[st._winner])
	var held := _held[st._winner] if free >= 0.0 else body
	var chest := held[P.NECK].lerp(held[P.HIP], 0.3) * FLAT
	var toward := (chest - mark).normalized()
	# Com o outro sentado em cima, ele fica mais alto e menos debruçado: os rostos não se encontram.
	var sat := smoothstep(0.45, 0.92, P.chest_of(held).y.y)
	var look := on_knees(r, fig.body, mark, Actor.yaw_of(toward), clock, lerpf(0.66, 0.26, sat), lerpf(1.58, 1.86, sat))
	bow_head(look, r, body[P.HEAD], 0.3)
	watch(look, body[P.HEAD])
	# Uma mão no ombro e a outra no braço que aperta, do lado de cá. Solta quando ele começa a subir.
	var grab := smoothstep(0.25, 0.85, clock - _there) * (1.0 - smoothstep(0.30, 1.25, free)) if calm else smoothstep(0.10, 0.52, clock - _there) * (1.0 - smoothstep(0.06, 0.80, free))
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
	# No nocaute a câmera da luta segue no ar: cortar no meio da separação escondia justamente a mão do árbitro.
	v._scene = "luta" if v.brain.top_stop() else "cena"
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
