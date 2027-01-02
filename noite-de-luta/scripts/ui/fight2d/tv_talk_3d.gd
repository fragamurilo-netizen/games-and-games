extends "res://scripts/ui/fight2d/tv_scene_3d.gd"
## Entrevista no octógono (4.63): o atleta e o repórter lado a lado, meio virados para a câmera, o microfone na boca de
## quem fala e a equipe atrás. As falas e o tempo são de `CageInterview`; aqui só o corpo e a câmera.

const ASK := [0.0, 0.0, 0.0, 0.10, 0.0, 0.30]
const HEAR := [0.05, 0.05, 0.0, 0.10, 0.10, 0.15]
const TELL := [0.10, 0.0, 0.0, 0.15, 0.15, 0.35]

## 0 = microfone com o repórter, 1 = com o atleta; quanto o atleta gesticula; o punho no alto da última frase.
var _mic := 0.0
var _told := 0.0
var _up := 0.0
var _side := -1
var _shot := ""
var _held := 0.0
var _flip := 1.0
var _shown := {}


func begin() -> void:
	_side = -1
	_mic = 0.0
	_told = 0.0
	_up = 0.0
	_shot = ""
	_held = 0.0


func _speaker() -> String:
	return String(v.brain._iv.cur.get("who", ""))


func cue() -> String:
	return str(_side)


func play() -> void:
	var st := v.brain
	var iv := st._iv
	var dt := v._dt
	clock += dt
	if iv.side != _side:
		_side = iv.side
		_mic = 0.0
		_told = 0.0
		_flip = 1.0 if (st._fgt[_side].id + _side) % 2 == 0 else -1.0
		_shot = ""
	var who := _speaker()
	var last := String(iv.cur.get("kind", "")) == "fecho"
	_mic = move_toward(_mic, 1.0 if who == "f" else (0.0 if who == "r" else _mic), dt * 3.4)
	_told = move_toward(_told, 1.0 if who == "f" else 0.0, dt * 1.9)
	_up = move_toward(_up, 1.0 if last and who == "f" else 0.0, dt * 3.0)
	var fig: Dictionary = v._figs[_side]
	var r: Rig2D = fig.rig
	var spot := Vector3(-1.18 * _flip, 0, 0.0)
	var yaw := 90.0 - 33.0 * _flip
	# Parado ouvindo, e o mesmo corpo solto quando responde.
	var calm := idle(fig, spot, yaw, "fala_calma", clock, 0.85, 0.16, false)
	var loud := idle(fig, spot, yaw, "fala_solta", clock, 1.0, 0.92, false)
	var look := mix(calm, loud, smoothstep(0.0, 1.0, _told))
	var c := P.chest_of(look.p)
	var u := r.height_k
	# O braço do lado do repórter fica baixo: é por ali que entra o microfone.
	var inner := 0 if c.z.x * _flip > 0.0 else 1
	var z := 1.0 if inner == 0 else -1.0
	var low := look.p[P.SH + inner] + (c.z * z * 0.24 - Vector3.UP + c.x * 0.12).normalized() * (r.upper_arm + r.forearm) * 0.97 * u
	Actor.reach(look.p, r, inner, look.p[P.WR + inner].lerp(low, 0.85), c.z * z * 0.6 - c.x * 0.8)
	if _up > 0.0:
		var o := 1 - inner
		var oz := -z
		var fist := look.p[P.SH + o] + (Vector3.UP * (1.85 + 0.10 * sin(clock * 6.0)) + c.z * oz * 0.45 + c.x * 0.35) * u
		Actor.reach(look.p, r, o, look.p[P.WR + o].lerp(fist, smoothstep(0.0, 1.0, _up)), c.z * oz + c.x * 0.2)
	var other := Vector3(1.20 * _flip, 7.1 * u, 0.25)
	var aside := 0.5 + 0.5 * sin(clock * 0.62)
	watch(look, other, lerpf(0.9, lerpf(0.15, 0.85, aside), _told))
	look.palms = Vector2(0.45, 0.45)
	var talk := absf(sin(clock * 8.7)) * (0.6 + 0.4 * sin(clock * 2.3)) * (1.0 if who == "f" else 0.0)
	look.mood = PackedFloat32Array(TELL if who == "f" else HEAR)
	look.mood[1] = maxf(look.mood[1], 0.58 * talk + 0.25 * _up)
	wear(fig, look)
	_shown = {"look": look, "mouth": look.p[P.HEAD] + (look.eyes * 0.46 - look.crown * 0.26) * u, "u": u}


func cast() -> void:
	var st := v.brain
	var iv := st._iv
	v._scene = "cena"
	if _shown.is_empty():
		return
	var rep := v._guest(iv.rep, 0.0)
	v._subjects = [v._figs[_side], rep]
	v._figs[1 - _side].root.visible = false
	if not v._ref_fig.is_empty():
		v._ref_fig.root.visible = false
	var who := _speaker()
	var r: Rig2D = iv.rep
	var u := r.height_k
	var look := idle(rep, Vector3(1.20 * _flip, 0, 0.18), 90.0 + 47.0 * _flip, "fala_outro", clock + 1.7, 0.8, 0.12 + 0.30 * (1.0 - _mic) * float(who == "r"), false)
	var c := P.chest_of(look.p)
	# O microfone fica na mão de longe da câmera, e o rosto dos dois continua livre.
	var hand := 0 if c.z.z < 0.0 else 1
	var z := 1.0 if hand == 0 else -1.0
	var mine := look.p[P.HEAD] + (look.eyes * 0.46 - look.crown * 0.30) * u
	var own := mine + (c.x * 0.44 - Vector3.UP * 0.62 + c.z * z * 0.12) * u
	var mouth: Vector3 = _shown.mouth
	var toward := ((look.p[P.NECK] - mouth) * FLAT).normalized()
	var his := mouth + toward * 0.62 * u - Vector3.UP * 0.50 * u
	var w := smoothstep(0.0, 1.0, _mic)
	# Para alcançar quem é bem mais alto ou mais baixo, o ombro vai junto.
	lean(look.p, c.z, -0.07 * w)
	var goal := own.lerp(his, w) + Vector3.DOWN * 0.18 * sin(PI * w)
	Actor.reach(look.p, r, hand, goal, c.z * z * 0.35 - Vector3.UP)
	look.palms = Vector2(0.10, 0.45) if hand == 0 else Vector2(0.45, 0.10)
	watch(look, mouth, 0.92)
	look.mood = PackedFloat32Array(ASK)
	if who == "r":
		look.mood[1] = 0.10 + 0.5 * absf(sin(clock * 8.1)) * (0.6 + 0.4 * sin(clock * 2.0))
	wear(rep, look)
	put_mic(rep, look, hand, (look.p[P.HEAD] + (look.eyes * 0.46 - look.crown * 0.26) * u).lerp(mouth, w))
	# A equipe dele atrás, ouvindo.
	if _side < st.coaches.size():
		var coach := v._guest(st.coaches[_side], -2.0)
		idle(coach, Vector3(-3.5 * _flip, 0, -2.7), 90.0 - 24.0 * _flip, "fala_calma", clock + 3.0, 0.7, 0.14)
		var mate := v._tv.finish.aide(_side)
		if mate != null:
			idle(v._guest(mate, -3.0), Vector3(-0.35 * _flip, 0, -3.5), 90.0 - 8.0 * _flip, "fala_outro", clock + 5.0, 0.7, 0.10)


func lens(dt: float, cut: bool) -> void:
	if _shown.is_empty():
		return
	var iv := v.brain._iv
	var narrow := aspect() < 0.8
	# Pergunta nos dois; a resposta longa fecha em quem fala depois de um segundo.
	var want := "dois"
	if _speaker() == "f" and iv.lt > 0.9 and float(iv.cur.get("dur", 0.0)) > 2.4:
		want = "um"
	_held += dt
	if want != _shot and (_held > 1.6 or _shot == ""):
		_shot = want
		_held = 0.0
		cut = true
		v._snap = false
		_yaw = deg_to_rad(90.0 + (-9.0 if _shot == "dois" else -20.0) * _flip)
	var look: Look = _shown.look
	var p := look.p
	var u: float = _shown.u
	var mid := p[P.HIP] * FLAT
	_yaw += dt * 0.022 * _flip
	if _shot == "um":
		v._cam.fov = 22.0
		var list := PackedVector3Array([p[P.HEAD] + Vector3.UP * 0.85 * u, p[P.SH], p[P.SH + 1], mid + Vector3.UP * (4.3 if not narrow else 3.2) * u])
		shoot(list, mid + Vector3.UP * 5.95 * u + Vector3.RIGHT * 0.35 * _flip, eye(_yaw, 0.0), 0.75 * u, 4.0, dt, cut, 8.0)
		return
	v._cam.fov = 24.0
	var far := Vector3(1.20 * _flip, 0, 0.18)
	var list := PackedVector3Array([p[P.HEAD] + Vector3.UP * 0.8 * u, far + Vector3.UP * 7.9 * u, far + Vector3(0.9 * _flip, 5.0 * u, 0), mid + Vector3(-1.1 * _flip, 5.0 * u, 0), mid + Vector3.UP * (3.5 if not narrow else 1.5) * u])
	shoot(list, (mid + far) * 0.5 + Vector3.UP * (5.45 if not narrow else 4.9) * u, eye(_yaw, 0.0), 0.25 * u, 3.0, dt, cut, 9.0)
