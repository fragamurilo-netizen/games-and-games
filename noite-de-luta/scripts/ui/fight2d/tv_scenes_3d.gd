extends RefCounted
## Diretor das cenas de gente gravada na transmissão em 3D (4.63). Cada cena é um roteiro: quem aparece, qual tomada
## de `tv_tape.gd` veste, onde na lona e de que câmera se vê. O palco continua dono do tempo, do resultado e do som;
## aqui só muda o que a câmera mostra. Nada entra na reprise nem gasta sorteio da luta.
const Tape := preload("res://scripts/ui/fight2d/tv_tape.gd")
const Actor := preload("res://scripts/ui/fight2d/tv_actor_3d.gd")
const Capture := preload("res://scripts/ui/fight2d/capture_layer.gd")
const Steady := preload("res://scripts/ui/fight2d/steady_3d.gd")
const Gait := preload("res://scripts/ui/fight2d/gait_3d.gd")
const P := preload("res://scripts/ui/fight2d/loose_body_3d.gd")


## Uma tomada no tempo da cena.
class Take extends RefCounted:
	var clip := ""
	var at := 0.0
	var span := 0.0
	var from := 0.0
	var rate := 1.0
	var flip := false
	var fade := 0.3
	var where := Transform3D.IDENTITY

	func frame(t: float) -> PackedVector3Array:
		var f := Tape.read(clip, from + clampf(t - at, 0.0, span) * rate)
		return Tape.mirror(f) if flip else f


## Como cada um comemora: [tomada, de, até] e, com "corte", a câmera troca e ele já aparece na pose nova.
const FESTAS := {
	"asas": [["festa_asas", 0.0, 2.05], ["festa_bracos", 5.0, 9.1, "corte"]],
	"freia": [["festa_freia", 0.0, 2.1], ["festa_muque", 0.4, 7.4, "corte"]],
	"corre": [["festa_corre", 0.0, 3.5], ["festa_bracos", 0.25, 4.7, "corte"]],
	"pula": [["festa_pula", 0.0, 4.25], ["festa_plateia", 5.3, 8.3, "corte"]],
	"salta": [["festa_salta", 0.0, 3.3], ["festa_danca", 0.9, 5.0, "corte"]],
	"mortal": [["festa_mortal", 0.15, 2.45], ["festa_bracos", 5.0, 9.1, "corte"]],
	"estrela": [["festa_estrela", 0.0, 2.85], ["festa_plateia", 0.0, 5.2, "corte"]],
	"lateral": [["festa_lateral", 0.0, 1.55], ["festa_bracos", 5.0, 9.1, "corte"]],
	"marra": [["festa_marra", 0.0, 4.2], ["festa_bracos", 1.6, 4.7, "corte"]],
	"muque": [["festa_freia", 0.0, 1.9], ["festa_muque", 2.3, 9.6, "corte"]],
	"ri": [["festa_asas", 0.5, 2.05], ["festa_ri", 0.4, 6.4, "corte"]],
	"chora": [["festa_curva", 0.3, 3.1], ["festa_chora", 1.4, 8.4, "corte"]],
	"torcida": [["festa_freia", 0.0, 1.9], ["festa_plateia", 0.0, 8.3, "corte"]],
	"danca": [["festa_freia", 0.0, 1.9], ["festa_danca", 0.9, 7.2, "corte"]],
	"ginga": [["festa_ginga", 0.1, 4.2], ["festa_bracos", 5.0, 9.1, "corte"]],
}
const POR_JEITO := {
	"guerra": ["asas", "freia", "corre", "muque"],
	"show": ["asas", "pula", "salta", "torcida", "danca", "muque", "ginga"],
	"humilde": ["chora", "ri", "corre"],
	"frio": ["marra"],
	"": ["asas", "corre", "freia", "ri", "pula", "torcida"],
}
## A comemoração que o atleta tem escolhida na ficha (`RosterLook.VICTORIES`).
const POR_PEDIDO := {2: "chora", 3: "corre", 4: "asas", 5: "freia", 6: "muque", 7: "torcida", 8: "mortal", 9: "pula", 10: "ri"}

## Segundos depois da separação em que a festa assume o corpo de quem venceu.
const FESTA_AT := 0.40
const PEGA := 0.34
## O técnico chega correndo e ergue o atleta nos braços.
const RUN_IN := 2.08
const LIFT_S := 0.55

var v: FightView3D
## A cena no ar ("" = nenhuma) e o relógio dela.
var on := ""
var clock := 0.0
var _hero := -1
var _takes: Array[Take] = []
var _cuts: PackedFloat32Array = []
var _from := 0.0
var _coach: Array[Take] = []
var _team := {}
var _last_cut := -1
var _told := 0
## Câmera: eixo escolhido para a tomada e o balanço de quem segura.
var _yaw := 0.0
var _side := 1.0
var _look := Vector3.ZERO


func _init(view: FightView3D) -> void:
	v = view


## Quem está de pé, fora do chão e sem o corpo solto da queda.
func _up(side: int) -> bool:
	if v._floor.weight > 0.04 or v._rising[side] != null or v._loose[side] != null:
		return false
	var p := Steady.points(v._figs[side])
	var u: float = v._figs[side].rig.height_k
	return p.size() == P.COUNT and p[P.HIP].y > 3.1 * u and p[P.NECK].y > p[P.HIP].y + 1.7 * u


func _wanted() -> String:
	var st := v.brain
	if st.boxing or AppSettings.reduce_motion or v._figs.size() != 2 or not Tape.ready():
		return ""
	if st._ref_rushes():
		if on == "festa":
			return on
		if st._celebration_time() >= FESTA_AT and _up(st._winner):
			return "festa"
	return ""


## Depois da pose da luta e antes das sombras. Devolve o nome da cena no ar.
func stage() -> void:
	var want := _wanted()
	if want == "":
		on = ""
		return
	var st := v.brain
	if want != on:
		on = want
		_last_cut = -1
		_told = 0
		if on == "festa":
			_from = st._celebration_time()
			_hero = st._winner
			_plan_festa()
	match on:
		"festa":
			clock = st._celebration_time() - _from
			_play_festa()


## A cena e quem aparece nela, depois dos convidados do palco.
func cast() -> void:
	if on == "":
		return
	if v._scene == "socorro" or v.brain.ref_signals():
		return
	v._scene = "cena"
	v._subjects = [v._figs[_hero]]


# --- Montagem -------------------------------------------------------------------------------

## Emenda as tomadas a partir de `at` e do rumo `yaw`. No corte ele aparece virado para `to_camera`.
func _chain(r: Rig2D, list: Array, at: Vector3, yaw: float, flip: bool) -> Array[Take]:
	var out: Array[Take] = []
	var leg := Gait.legs(r, r.height_k)
	var t := 0.0
	var flat := Vector3(1, 0, 1)
	for e: Array in list:
		var k := Take.new()
		k.clip = e[0]
		k.from = float(e[1])
		k.span = float(e[2]) - k.from
		k.at = t
		k.flip = flip
		var first := k.frame(t)
		if first.size() != Tape.COUNT:
			return []
		var hard := e.size() > 3
		if hard:
			yaw = Actor.yaw_of(-at) + (0.30 if flip else -0.30)
			k.fade = 0.0
			_cuts.append(t)
		var turn := yaw - (Actor.yaw_of(_mean_chest(k)) if hard else Actor.yaw_of(_way(k)))
		var basis := Basis(Vector3.UP, -turn)
		k.where = Transform3D(basis, at - basis * (first[Capture.HIP] * flat) * leg)
		var last := k.frame(t + k.span)
		at = k.where * (last[Capture.HIP] * flat * leg)
		yaw = turn + Actor.yaw_of(last[Capture.CHEST_F])
		t += k.span
		out.append(k)
	return out


## Para onde a tomada anda; parada, para onde o peito olha.
func _way(k: Take) -> Vector3:
	var a := k.frame(k.at)[Capture.HIP]
	var b := k.frame(k.at + k.span)[Capture.HIP]
	var d := (b - a) * Vector3(1, 0, 1)
	return d.normalized() if d.length() > 1.0 else _mean_chest(k)


func _mean_chest(k: Take) -> Vector3:
	var sum := Vector3.ZERO
	for i in 7:
		sum += k.frame(k.at + k.span * i / 6.0)[Capture.CHEST_F] * Vector3(1, 0, 1)
	return sum.normalized() if sum.length() > 0.5 else k.frame(k.at)[Capture.CHEST_F]


## Lugares em que não se pisa: o corpo de quem caiu e o árbitro.
func _bodies() -> PackedVector4Array:
	var out := PackedVector4Array()
	var down := Steady.points(v._figs[1 - _hero])
	if down.size() == P.COUNT:
		for n: int in [P.HEAD, P.HIP, P.KN, P.KN + 1, P.AN, P.AN + 1]:
			out.append(Vector4(down[n].x, 0, down[n].z, 2.1))
	out.append(Vector4(v.brain.ref.px, 0, -v._ref_back, 1.9))
	return out


## Quanto um caminho atrapalha: pisar em alguém, sair do octógono.
func _trouble(path: PackedVector3Array, rot: Basis, at: Vector3, bodies: PackedVector4Array) -> float:
	var cost := 0.0
	var wall := v._bowl.apothem - 1.25
	for i in path.size():
		var q := at + rot * path[i]
		var late := 1.0 if i > 2 else 0.25
		var r := Vector2(q.x, q.z).length()
		cost += maxf(0.0, r - wall) * 6.0
		for b in bodies:
			cost += maxf(0.0, b.w - Vector2(q.x - b.x, q.z - b.z).length()) * 9.0 * late
	return cost


func _steps(r: Rig2D, list: Array, flip: bool) -> PackedVector3Array:
	var path := PackedVector3Array()
	var leg := Gait.legs(r, r.height_k)
	var k := Take.new()
	k.clip = list[0][0]
	k.from = float(list[0][1])
	k.span = float(list[0][2]) - k.from
	k.flip = flip
	var base := Basis(Vector3.UP, Actor.yaw_of(_way(k)))
	var first := k.frame(0.0)[Capture.HIP] * Vector3(1, 0, 1)
	for i in 15:
		path.append(base * ((k.frame(k.span * i / 14.0)[Capture.HIP] * Vector3(1, 0, 1) - first) * leg))
	return path


## A comemoração da noite: a escolhida na ficha, ou uma do jeito do atleta, sempre a mesma para a mesma luta.
func _pick(f: Fighter, r: Rig2D) -> String:
	var st := v.brain
	var asked := st._asked_victory if st._asked_victory > 0 else int(f.look.get("victory", 0))
	if POR_PEDIDO.has(asked):
		return POR_PEDIDO[asked]
	var options: Array = POR_JEITO.get(String(r.manner.get("cele", "")), POR_JEITO[""])
	var night := hash([f.face_seed, f.last, st._method, st.result_info.get("round", 0), int(st.result_info.get("secs", 0)), st._ann_belt])
	return options[posmod(night, options.size())]


func _plan_festa() -> void:
	var st := v.brain
	var fig: Dictionary = v._figs[_hero]
	var r: Rig2D = fig.rig
	var now := Steady.points(fig)
	var at := now[P.HIP] * Vector3(1, 0, 1)
	var facing := Actor.yaw_of(P.chest_of(now).x)
	var list: Array = FESTAS[_pick(st._fgt[_hero], r)]
	var bodies := _bodies()
	var best := INF
	var turn := facing
	var flip := false
	for side: bool in [false, true]:
		var path := _steps(r, list, side)
		for i in 32:
			var yaw := TAU * i / 32.0
			var rot := Basis(Vector3.UP, -yaw)
			var end := at + rot * path[-1]
			# Meia-volta para sair correndo custa um instante: prefere seguir para onde já olha.
			var cost := _trouble(path, rot, at, bodies) + absf(angle_difference(yaw, facing)) * 0.35
			cost += absf(Vector2(end.x, end.z).length() - 9.0) * 0.12
			if cost < best:
				best = cost
				turn = yaw
				flip = side
	_cuts = PackedFloat32Array([0.0])
	_takes = _chain(r, list, at, turn, flip)
	_side = -1.0 if flip else 1.0
	_plan_team(r, bodies)


## O técnico entra correndo de frente para quem venceu e o ergue nos braços, de costas para a câmera: a camisa da
## equipe embaixo, o rosto e os braços do atleta em cima.
func _plan_team(r: Rig2D, bodies: PackedVector4Array) -> void:
	_team = {}
	_coach = []
	var st := v.brain
	if _takes.is_empty() or _hero >= st.coaches.size():
		return
	var last: Take = _takes[-1]
	var c: Rig2D = st.coaches[_hero]
	var u := r.height_k
	var meet := last.at + clampf(last.span * 0.52, 2.0, 3.4)
	var f := last.frame(meet)
	var leg := Gait.legs(r, u)
	var spot := last.where * (f[Capture.HIP] * Vector3(1, 0, 1) * leg)
	var face := Actor.yaw_of(last.where.basis * f[Capture.CHEST_F])
	var list := [["chega_correndo", 0.0, RUN_IN]]
	var path := _steps(c, list, false)
	var best := INF
	var run := face + PI
	for i in 11:
		var yaw := face + PI + deg_to_rad(-60.0 + 12.0 * i)
		var rot := Basis(Vector3.UP, -yaw)
		var start := spot - rot * path[-1]
		var cost := _trouble(path, rot, start, bodies) + absf(i - 5) * 0.2
		if cost < best:
			best = cost
			run = yaw
	var rot := Basis(Vector3.UP, -run)
	var gap := Vector3(cos(face), 0, sin(face)) * 1.35 * u
	var k := Take.new()
	k.clip = "chega_correndo"
	k.at = meet - RUN_IN
	k.span = RUN_IN
	var first := k.frame(k.at)[Capture.HIP] * Vector3(1, 0, 1) * Gait.legs(c, c.height_k)
	var base := Basis(Vector3.UP, -(run - Actor.yaw_of(_way(k))))
	k.where = Transform3D(base, spot + gap - rot * path[-1] - base * first)
	_coach = [k]
	_team = {"meet": meet, "spot": spot, "face": face, "rig": c}


# --- Festa ----------------------------------------------------------------------------------

func _take_at(list: Array[Take], t: float) -> int:
	var n := 0
	for i in list.size():
		if t >= list[i].at:
			n = i
	return n


## Pontos e cabeça de quem veste uma fila de tomadas: [pontos, para onde olha, alto da cabeça].
func _pose(r: Rig2D, body: Human3D, list: Array[Take], t: float) -> Array:
	var n := _take_at(list, t)
	var k := list[n]
	var f := k.frame(t)
	var p := Actor.points(r, body, f, k.where)
	var see := Actor.gaze(f, k.where)
	var w := smoothstep(0.0, k.fade, t - k.at) if n > 0 and k.fade > 0.0 else 1.0
	if w < 1.0:
		var was := list[n - 1]
		var g := was.frame(t)
		p = Actor.blend(Actor.points(r, body, g, was.where), p, w)
		var old := Actor.gaze(g, was.where)
		see = [old[0].slerp(see[0], w), old[1].slerp(see[1], w)]
	return [p, see[0], see[1]]


func _play_festa() -> void:
	if _takes.is_empty():
		on = ""
		return
	var fig: Dictionary = v._figs[_hero]
	var r: Rig2D = fig.rig
	var t := clock
	var raw := Steady.points(fig)
	var pose := _pose(r, fig.body, _takes, t)
	var p: PackedVector3Array = pose[0]
	var eyes: Vector3 = pose[1]
	var crown: Vector3 = pose[2]
	if t < PEGA and raw.size() == P.COUNT:
		var w := smoothstep(0.0, PEGA, t)
		var head := P.chest_of(raw)
		p = Actor.blend(raw, p, w)
		eyes = head.x.slerp(eyes, w)
		crown = head.y.slerp(crown, w)
	var held := 0.0
	if not _team.is_empty() and t > float(_team.meet) - RUN_IN:
		held = _play_team(p, r, t)
	var open := 0.62 if _takes[_take_at(_takes, t)].clip in ["festa_plateia", "festa_danca", "festa_chora"] else 0.22
	Actor.wear(v, fig, p, eyes, crown, Vector2(open, open))
	if held > 0.0:
		v._figs[_hero].frame_head = p[P.HEAD]
	_tell(t)


## O técnico corre, abraça pelo quadril e levanta. Muda também os pontos de quem é erguido. Devolve quanto ele está no alto.
func _play_team(p: PackedVector3Array, r: Rig2D, t: float) -> float:
	var c: Rig2D = _team.rig
	var guest := v._guest(c, -2.0)
	var u := c.height_k
	var pose := _pose(c, guest.body, _coach, minf(t, float(_team.meet)))
	var q: PackedVector3Array = pose[0]
	var eyes: Vector3 = pose[1]
	var crown: Vector3 = pose[2]
	var since := t - float(_team.meet)
	var grip := smoothstep(-0.22, 0.16, since)
	var up := smoothstep(0.20, 0.20 + LIFT_S, since)
	if grip > 0.0:
		var face := Vector3(cos(_team.face), 0, sin(_team.face))
		var bounce := 0.10 * sin(maxf(0.0, since - 0.8) * 8.2) * smoothstep(0.8, 1.2, since)
		# Quem é erguido: o quadril sobe até o peito do técnico e as pernas dobram para trás.
		var lift := (1.72 * up + bounce * up) * u
		if up > 0.0:
			for n in P.COUNT:
				p[n] += Vector3.UP * lift
			for s in 2:
				var z := p[P.HP + s] - p[P.HIP]
				var hang := p[P.HIP] + z * 1.15 - Vector3.UP * (2.55 + 0.25 * s) * r.height_k - face * (1.15 + 0.35 * s) * r.height_k
				var foot := p[P.AN + s].lerp(hang, smoothstep(0.05, 0.75, up))
				Actor.step(p, r, s, foot, face + Vector3.UP * 0.2)
				p[P.TO + s] = p[P.AN + s] + (Vector3.DOWN * 0.72 - face * 0.5).lerp(p[P.TO + s] - p[P.AN + s], 1.0 - up).normalized() * 0.55 * r.height_k
		# Quem ergue: agacha para pegar impulso, peito colado na barriga do outro, braços por trás das coxas.
		var dip := sin(PI * smoothstep(-0.10, 0.62, since))
		var hip := p[P.HIP]
		var near: Vector3 = Vector3(hip.x, 0, hip.z) + face * (0.98 + 0.10 * up) * u
		var stand := near + Vector3.UP * (Gait.legs(c, u) * (0.97 - 0.20 * dip) + 0.12 * u)
		var chest := Basis(-face, Vector3.UP, (-face).cross(Vector3.UP))
		var lean := Basis(chest.z, -(0.20 * (1.0 - up) - 0.12 * up) * grip)
		var held := _upright(c, guest.body, stand, lean * chest, near)
		var nape := held[P.NECK]
		for s in 2:
			var z := 1.0 if s == 0 else -1.0
			var goal := Vector3(hip.x, hip.y, hip.z) - face * 0.46 * r.height_k - Vector3.UP * lerpf(-0.30, 0.42, up) * u + chest.z * z * -0.10 * u
			Actor.reach(held, c, s, goal, chest.z * z * 1.0 - Vector3.UP * 0.7)
		# A cabeça encosta de lado na barriga de quem subiu.
		held[P.HEAD] = nape + (Vector3.UP * 0.80 - face * 0.18 * -1.0 + chest.z * 0.34 * _side).normalized() * 0.85 * u
		q = Actor.blend(q, held, grip)
		eyes = eyes.slerp((chest.z * _side + face * 0.35).normalized(), grip * 0.9)
		crown = crown.slerp((held[P.HEAD] - nape).normalized(), grip)
	c.talk = 0.9 * absf(sin(t * 7.0))
	Actor.wear(v, guest, q, eyes, crown, Vector2(0.55, 0.55))
	return up


## Corpo de pé, pés plantados na largura do quadril. `chest` diz para onde o tronco vai.
func _upright(r: Rig2D, body: Human3D, hip: Vector3, chest: Basis, floor_at: Vector3) -> PackedVector3Array:
	var u := r.height_k
	var p := PackedVector3Array()
	p.resize(P.COUNT)
	var ahead := chest.x.slide(Vector3.UP).normalized()
	var across := ahead.cross(Vector3.UP)
	p[P.HIP] = hip
	p[P.NECK] = hip + chest.y * r.torso_length * u
	p[P.HEAD] = p[P.NECK] + chest.y * (r.neck_length + Rig2D.R_HEAD) * u
	var off := body.shoulder_offset(0, u)
	for s in 2:
		var z := 1.0 if s == 0 else -1.0
		p[P.HP + s] = hip + across * body.hw * z
		p[P.SH + s] = p[P.NECK] + chest * Vector3(off.x, off.y, absf(off.z) * z)
		var foot := Vector3(floor_at.x, 0.12 * u, floor_at.z) + across * 0.62 * u * z + ahead * (0.34 if s == 0 else -0.30) * u
		Actor.step(p, r, s, foot, ahead + across * 0.22 * z)
		p[P.TO + s] = p[P.AN + s] + (ahead + across * 0.28 * z).normalized() * 0.55 * u
		p[P.TO + s].y = 0.05 * u
		p[P.EL + s] = p[P.SH + s] - chest.y * r.upper_arm * u
		p[P.WR + s] = p[P.EL + s] - chest.y * r.forearm * u
	return p


## A casa reage ao que se vê: o salto, a chegada do técnico, o atleta no alto.
func _tell(t: float) -> void:
	var st := v.brain
	var peaks := [1.35, 99.0]
	if not _team.is_empty():
		peaks[1] = float(_team.meet) + 0.55
	for i in 2:
		if _told <= i and t >= float(peaks[i]):
			_told = i + 1
			st._hype = 1.0
			st._crowd_react("grito", -6.0 if i == 0 else -4.5)


# --- Câmera ---------------------------------------------------------------------------------

## Distância para tudo caber na lente, com folga.
func _fit(list: PackedVector3Array, look: Vector3, eye: Vector3, margin: float) -> float:
	var aspect := maxf(0.36, float(v._vp.size.x) / maxf(1.0, float(v._vp.size.y)))
	var tv := tan(deg_to_rad(v._cam.fov * 0.5))
	var right := Vector3.UP.cross(eye).normalized()
	var up := eye.cross(right)
	var far := 4.0
	for q in list:
		var e := q - look
		far = maxf(far, e.dot(eye) + maxf((absf(e.dot(right)) + margin) / (tv * aspect), (absf(e.dot(up)) + margin) / tv))
	return far


static func _eye(yaw: float, pitch: float) -> Vector3:
	return Vector3(cos(yaw) * cos(pitch), sin(pitch), sin(yaw) * cos(pitch))


## Quem carrega a câmera respira e anda: dois balanços lentos, menores que um palmo.
func _hand(t: float) -> Vector3:
	return Vector3(sin(t * 1.31) + 0.5 * sin(t * 2.87 + 1.0), 0.7 * sin(t * 1.73 + 2.0) + 0.4 * sin(t * 3.9), sin(t * 1.13 + 4.0)) * 0.055


func lens(dt: float, cut: bool) -> void:
	var shot := 0
	for i in _cuts.size():
		if clock >= _cuts[i]:
			shot = i
	if shot != _last_cut:
		_last_cut = shot
		cut = true
		v._snap = false
	var fig: Dictionary = v._figs[_hero]
	var p: PackedVector3Array = fig.spots[0] if fig.has("spots") else Steady.points(fig)
	var u: float = fig.rig.height_k
	var hip := p[P.HIP]
	var mid := Vector3(hip.x, 0, hip.z)
	var narrow := maxf(0.36, float(v._vp.size.x) / maxf(1.0, float(v._vp.size.y))) < 0.8
	var list := PackedVector3Array()
	var pitch := 0.03
	var follow := 9.0
	if shot == 0:
		# A corrida: a câmera vai na frente dele, mais baixa que os olhos, e ele vem para cima da lente.
		var k := _takes[0]
		if cut:
			_yaw = Actor.yaw_of(k.where.basis * _way(k)) + 0.50 * _side
		v._cam.fov = 30.0
		pitch = -0.015
		list = p.duplicate()
		_look = mid + Vector3.UP * 3.9 * u
		follow = 11.0
	else:
		var k := _takes[mini(shot, _takes.size() - 1)]
		var held := 0.0
		if not _team.is_empty():
			held = smoothstep(-0.5, 0.7, clock - float(_team.meet))
		if cut:
			_yaw = Actor.yaw_of(k.where.basis * _mean_chest(k))
		# De frente, da cintura para cima; quando o técnico o ergue a câmera abre e dá a volta.
		v._cam.fov = 28.0
		_look = mid + Vector3.UP * lerpf(5.35, 6.1, held) * u
		list = PackedVector3Array([p[P.HEAD] + Vector3.UP * 0.75 * u, p[P.WR], p[P.WR + 1], p[P.EL], p[P.EL + 1], mid + Vector3.UP * lerpf(2.5, 1.2, held) * u])
		if narrow:
			list = PackedVector3Array([p[P.HEAD] + Vector3.UP * 0.9 * u, p[P.EL], p[P.EL + 1], mid + Vector3.UP * 1.4 * u])
		pitch = lerpf(0.01, -0.05, held)
		follow = 4.6
		_yaw += dt * lerpf(0.045, 0.17, held) * -_side
	var eye := _eye(_yaw, pitch)
	var far := _fit(list, _look, eye, 0.55 * u)
	far = maxf(far, 8.0 * u)
	var spot := _look + eye * far + _hand(v._t)
	spot.y = maxf(spot.y, 1.0)
	spot = v._above_crowd(spot)
	var k := 1.0 if cut else 1.0 - exp(-follow * dt)
	v._cam_pos = v._cam_pos.lerp(spot, k)
	v._cam_look = v._cam_look.lerp(_look, k)
	v._live_distance = 0.0
	v._shot_age = 0.0 if cut else v._shot_age + dt
