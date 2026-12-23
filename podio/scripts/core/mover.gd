class_name Mover
extends RefCounted
## Um jogador em quadra ou campo: corre para um lugar, olha para um ponto, salta e faz ações.
## Ações são quadros-chave de marionete (com a mão indo ao ponto de contato) ou movimentos capturados.

const FT := {"fl": Vector3(0.26, 0.085, 0.06), "fr": Vector3(-0.26, 0.085, 0.0), "flp": Vector3(0.35, 0.1, 1), "frp": Vector3(-0.35, 0.1, 1), "flf": Vector3(0.25, 0, 1), "frf": Vector3(-0.25, 0, 1)}
## Posturas paradas.
const STANCE := {
	"base": {"hip": Vector3(0, 0.84, -0.02), "spine": Vector3(20, 0, 0), "head": Vector3(-10, 0, 0), "hl": Vector3(0.26, 0.98, 0.34), "hr": Vector3(-0.26, 0.98, 0.34)},
	"baixa": {"hip": Vector3(0, 0.74, -0.14), "spine": Vector3(38, 0, 0), "head": Vector3(-26, 0, 0), "hl": Vector3(0.22, 0.74, 0.42), "hr": Vector3(-0.22, 0.74, 0.42)},
	"rede": {"hip": Vector3(0, 0.86, 0), "spine": Vector3(8, 0, 0), "head": Vector3(-8, 0, 0), "hl": Vector3(0.24, 1.50, 0.28), "hr": Vector3(-0.24, 1.50, 0.28)},
	"marca": {"hip": Vector3(0, 0.78, -0.05), "spine": Vector3(22, 0, 0), "head": Vector3(-14, 0, 0), "hl": Vector3(0.58, 1.05, 0.28), "hr": Vector3(-0.58, 1.05, 0.28)},
	"goleiro": {"hip": Vector3(0, 0.78, -0.04), "spine": Vector3(24, 0, 0), "head": Vector3(-14, 0, 0), "hl": Vector3(0.40, 0.95, 0.34), "hr": Vector3(-0.40, 0.95, 0.34)},
}

var a: Athlete
var p := Vector3.ZERO
var v := Vector3.ZERO
var y := 0.0                       # altura do salto
var yaw := 0.0
var goal := Vector3.ZERO
var top := 5.5
var acc := 16.0
var face: Variant = null           # ponto para onde o corpo olha parado
var stance := "base"
var k := -1.0                      # tempo da ação
var k_end := 0.0
var k_spd := 1.0
var keys: Array = []
var ct: Variant = null             # ponto de contato no mundo
var ct_t := 0.35
var ct_off := [Vector3.ZERO, Vector3.ZERO]
var hands := 2                     # 1 só a direita, 2 as duas
var clip_t := 0.0                  # tempo que resta de um movimento capturado
var freeze := false                # não anda durante a ação
var turn := 12.0
var data := {}
## Corpo com peso (desligado por padrão): arranca devagar, freia, perde velocidade na curva e inclina.
var inert := false
var grip_v := 11.0                 # quanto segura na curva (m/s²)
var pace := 1.0                    # uns correm mais que outros
var slide := false                 # desloca de lado olhando para `face` (marcação)
var _ln := Vector2.ZERO
var _j0 := -1.0
var _jt := 0.0
var _jh := 0.0
var _ph := randf()


func _init(p_a: Athlete, pos: Vector3, p_yaw := 0.0) -> void:
	a = p_a
	p = pos
	goal = pos
	yaw = p_yaw
	a.position = p
	a.rotation.y = yaw


func go(to: Vector3, speed := 5.5) -> void:
	goal = Vector3(to.x, 0, to.z)
	top = speed


func at_goal(r := 0.25) -> bool:
	return Vector2(p.x - goal.x, p.z - goal.z).length() < r


## Ação por quadros-chave. contact no mundo; ct_time = tempo do contato na trilha.
func act(kk: Array, from := 0.0, end := -1.0, contact: Variant = null, ct_time := 0.35, spd := 1.0) -> void:
	keys = kk
	k = from
	k_end = end if end > 0.0 else float(kk[-1][0])
	ct = contact
	ct_t = ct_time
	k_spd = spd
	clip_t = 0.0


func clip(c: String, o: Dictionary, dur: float) -> void:
	k = -1.0
	clip_t = dur
	a.play(c, o)


func busy() -> bool:
	return k >= 0.0 or clip_t > 0.0


func release() -> void:
	k = -1.0
	clip_t = 0.0
	freeze = false


## Salto com o ponto mais alto (h) daqui a tc segundos.
func leap(h: float, tc: float) -> void:
	_jh = h
	_jt = tc
	_j0 = 0.0


func air() -> bool:
	return y > 0.02


func dist(q: Vector3) -> float:
	return Vector2(p.x - q.x, p.z - q.z).length()


func step(dt: float, anim := true) -> void:
	# salto
	if _j0 >= 0.0:
		_j0 += dt
		var up := sqrt(2.0 * _jh / 9.8)
		var u := _j0 - _jt
		y = maxf(0.0, _jh - 4.9 * u * u) if absf(u) < up else 0.0
		if u > up:
			_j0 = -1.0
			y = 0.0
	# andar
	var d := Vector3(goal.x - p.x, 0, goal.z - p.z)
	var want := d.normalized() * minf(top, d.length() * 5.0) if d.length() > 0.04 and not freeze else Vector3.ZERO
	var v0 := v
	if inert:
		if y <= 0.02:
			var L := d.length()
			want = d.normalized() * minf(top * pace, sqrt(2.0 * acc * 0.75 * L)) if L > 0.06 and not freeze else Vector3.ZERO
			_push(want, dt)
	elif y <= 0.02:
		v = v.move_toward(want, acc * dt)
	p += v * dt
	if k >= 0.0:
		k += dt * k_spd
		if k >= k_end:
			k = -1.0
			freeze = false
	elif clip_t > 0.0:
		clip_t -= dt
		if clip_t <= 0.0:
			freeze = false
	var sp := v.length()
	var want_yaw := yaw
	var running := sp > (3.7 if slide and face != null else 2.2) and k < 0.0 and clip_t <= 0.0 and y <= 0.02
	if running:
		want_yaw = atan2(v.x, v.z)
	elif face != null:
		var f: Vector3 = (face as Vector3) - p
		if Vector2(f.x, f.z).length() > 0.15:
			want_yaw = atan2(f.x, f.z)
	yaw = lerp_angle(yaw, want_yaw, 1.0 - exp(-dt * turn))
	a.position = Vector3(p.x, p.y + y, p.z)
	if inert and dt > 0.0:
		_tilt((v - v0) / dt, dt)
	else:
		a.rotation.y = yaw
	if not anim:
		return
	if k >= 0.0:
		a.set_rig(_pose_keys(dt), 0.08)
	elif clip_t > 0.0:
		pass
	elif running:
		a.run_at(sp)
	else:
		var r: Dictionary = (STANCE[stance] as Dictionary).duplicate()
		r.merge(FT)
		_scale(r)
		_shuffle(r, dt)
		a.set_rig(r, 0.16)


func _scale(r: Dictionary) -> void:
	var s := a.hip_h / 0.95
	for n: String in ["hip", "hl", "hr", "fl", "fr"]:
		if r.has(n):
			r[n] = (r[n] as Vector3) * s


func _pose_keys(dt: float) -> Dictionary:
	var r := Athlete.sample_keys(keys, k).duplicate()
	_scale(r)
	if ct != null:
		var w := 1.0 - smoothstep(0.0, 0.16, absf(k - ct_t))
		var c := Transform3D(Basis(Vector3.UP, yaw), Vector3(p.x, p.y + y, p.z)).affine_inverse() * (ct as Vector3)
		if c.length() < 3.2:
			for s in 2:
				if s == 0 and hands == 1:
					continue
				var n := "hl" if s == 0 else "hr"
				r[n] = (r[n] as Vector3).lerp(c + (ct_off[s] as Vector3), w)
	if y <= 0.02:
		_shuffle(r, dt)
	return r


## Passos curtos enquanto se ajusta sem correr.
func _shuffle(r: Dictionary, dt: float) -> void:
	var l := Basis(Vector3.UP, yaw).inverse() * v
	var sp := Vector2(l.x, l.z).length()
	var fr := 1.2 + sp * (1.4 if not inert else 0.7)
	_ph += dt * fr
	var ph := _ph * TAU
	var am := clampf(sp / 1.8, 0.0, 1.0)
	# com peso, o passo tem o tamanho que o pé precisa para não patinar
	var amp := 0.17 * am if not inert else minf(sp / (TAU * fr) * 1.15, 0.26)
	var d := Vector3(l.x, 0, l.z).normalized() * amp if sp > 0.1 else Vector3.ZERO
	r["fl"] = (r["fl"] as Vector3) + d * cos(ph) + Vector3(0, maxf(0, sin(ph)) * 0.09 * am, 0)
	r["fr"] = (r["fr"] as Vector3) - d * cos(ph) + Vector3(0, maxf(0, -sin(ph)) * 0.09 * am, 0)
	r["hip"] = (r["hip"] as Vector3) + Vector3(0, sin(_ph * 5.0) * 0.010 * (1.0 - am), 0)


## Muda a velocidade como um corpo de verdade: a arrancada enfraquece perto do máximo e a curva depende do atrito.
func _push(want: Vector3, dt: float) -> void:
	var sp := v.length()
	if sp < 0.6:
		v = v.move_toward(want, acc * dt)
		return
	var f := v / sp
	var dv := want - v
	var al := dv.dot(f)
	var side := dv - f * al
	al = clampf(al, -acc * 1.1 * dt, acc * lerpf(1.0, 0.45, clampf(sp / 8.0, 0.0, 1.0)) * dt)
	v += f * al + side.limit_length(grip_v * dt)


## O tronco inclina para onde o corpo acelera, com o pé no chão.
func _tilt(ac: Vector3, dt: float) -> void:
	var l := Basis(Vector3.UP, yaw).inverse() * ac
	var w := Vector2(clampf(l.z * 0.016, -0.16, 0.16), clampf(l.x * 0.022, -0.22, 0.22)) if y <= 0.02 and k < 0.0 and clip_t <= 0.0 else Vector2.ZERO
	_ln = _ln.lerp(w, 1.0 - exp(-dt * 9.0))
	a.rotation = Vector3(_ln.x, yaw, -_ln.y)
