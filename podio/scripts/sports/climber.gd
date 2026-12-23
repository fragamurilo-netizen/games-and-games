class_name Climber
extends RefCounted
## Corpo na parede: guarda onde está cada mão e cada pé e leva o quadril junto.

var a: Athlete
var L := {}                        # hl, hr, fl, fr -> Vector3 no mundo
var mv := {}                       # membro -> {de, para, t, dur, arco}
var hip := Vector3.ZERO
var n := Vector3(0, 0, 1)          # normal da parede (para fora)
var up := Vector3.UP
var dist := 0.30                   # quadril até a parede
var sway := 0.0
var lag := 9.0
var shake := {}                    # mão que descansa -> 0..1
var tm := 0.0


func _init(p_a: Athlete) -> void:
	a = p_a


func set_all(hl: Vector3, hr: Vector3, fl: Vector3, fr: Vector3, p_n: Vector3) -> void:
	L = {"hl": hl, "hr": hr, "fl": fl, "fr": fr}
	mv = {}
	n = p_n
	hip = _want()


func move(k: String, to: Vector3, dur: float, arc := 0.16) -> void:
	mv[k] = {"de": L[k], "para": to, "t": 0.0, "dur": maxf(dur, 0.02), "arco": arc}


func busy(k := "") -> bool:
	return not mv.is_empty() if k == "" else mv.has(k)


func _want() -> Vector3:
	var hc: Vector3 = ((L["hl"] as Vector3) + (L["hr"] as Vector3)) * 0.5
	var fc: Vector3 = ((L["fl"] as Vector3) + (L["fr"] as Vector3)) * 0.5
	var reach := hc.distance_to(fc)
	return fc.lerp(hc, clampf(0.40 + (1.75 - reach) * 0.05, 0.34, 0.52)) + n * dist


func step(dt: float, p_n: Vector3) -> void:
	tm += dt
	n = n.lerp(p_n, 1.0 - exp(-dt * 8.0)).normalized()
	for k: String in mv.keys():
		var m: Dictionary = mv[k]
		m["t"] = float(m["t"]) + dt
		var u := clampf(float(m["t"]) / float(m["dur"]), 0, 1)
		var e := u * u * (3.0 - 2.0 * u)
		L[k] = (m["de"] as Vector3).lerp(m["para"], e) + n * float(m["arco"]) * sin(PI * u)
		if u >= 1.0:
			L[k] = m["para"]
			mv.erase(k)
	hip = hip.lerp(_want(), 1.0 - exp(-dt * lag))


func pose(blend := 0.06) -> void:
	var u := Vector3.UP - n * Vector3.UP.dot(n)
	up = u.normalized() if u.length() > 0.05 else Vector3.UP
	var hands: Vector3 = ((L["hl"] as Vector3) + (L["hr"] as Vector3)) * 0.5
	var lean := (hands - hip)
	var body_up := (up * 0.65 + lean.normalized() * 0.35 + Vector3.UP * 0.12).normalized()
	var z := -n
	z = (z - body_up * z.dot(body_up)).normalized()
	var x := body_up.cross(z).normalized()
	var b := Basis(x, body_up, z)
	a.transform = Transform3D(b, hip - body_up * a.hip_h)
	var inv := a.transform.affine_inverse()
	var r := {"hip": Vector3(0, a.hip_h, 0), "rot": Vector3(-4, 0, 0), "spine": Vector3(-6, 0, 0), "head": Vector3(-26, 0, 0)}
	var tip: Vector3 = L["hl"] if (L["hl"] as Vector3).y > (L["hr"] as Vector3).y else L["hr"]
	r["head"] = Vector3(-24, -18.0 * clampf((inv * tip).x * -2.0, -1, 1), 0)
	for k: String in ["hl", "hr"]:
		var s := 1.0 if k == "hl" else -1.0
		var q := inv * (L[k] as Vector3)
		var w := float(shake.get(k, 0.0))
		if w > 0.0:
			q = q.lerp(Vector3(0.26 * s + 0.03 * sin(tm * 17.0), a.hip_h - 0.02 + 0.05 * sin(tm * 15.0), -0.12), w)
		r[k] = q
		r[k + "f"] = Vector3(-0.12 * s, 1.0 - 1.9 * w, 0.25 * (1.0 - w))
		r[k + "n"] = Vector3(-0.1 * s, 0.0, 1)
		r[k + "p"] = Vector3(0.75 * s, -0.55, -0.45)
	for k: String in ["fl", "fr"]:
		var s := 1.0 if k == "fl" else -1.0
		r[k] = inv * ((L[k] as Vector3) + n * 0.13 - up * 0.0)
		r[k + "f"] = Vector3(0.45 * s, -0.12, 1)
		r[k + "p"] = Vector3(0.95 * s, 0.25, 0.65)
	a.set_rig(r, blend)


## Agarra de resina: tipo 0 balde, 1 regleta, 2 abaulado, 3 pinça, 4 velocidade.
static func hold_mesh(b: Build, p: Vector3, nn: Vector3, kind: int, c: Color, k := 1.0) -> void:
	b.color(c, 0.72)
	var t := Vector3.UP - nn * Vector3.UP.dot(nn)
	t = t.normalized()
	var sx := t.cross(nn).normalized()
	b.at(Transform3D(Basis(sx, t, nn), p))
	match kind:
		0:
			b.ball(Vector3(0, -0.03, -0.01), 0.10 * k, 12, Vector3(1.25, 0.72, 0.85))
			b.color(c.darkened(0.35), 0.8)
			b.ball(Vector3(0, 0.022 * k, 0.018), 0.062 * k, 10, Vector3(1.3, 0.4, 0.8))
		1:
			b.box(Vector3(0, -0.02, 0.012), Vector3(0.17 * k, 0.045, 0.045), Basis(Vector3.RIGHT, -0.25))
			b.ball(Vector3(0, -0.035, 0.0), 0.075 * k, 10, Vector3(1.4, 0.45, 0.5))
		2:
			b.ball(Vector3(0, -0.05, -0.06), 0.24 * k, 16, Vector3(1.1, 0.95, 0.72))
		3:
			b.ball(Vector3(0, -0.02, 0.0), 0.10 * k, 12, Vector3(0.55, 1.5, 0.9))
		_:
			b.ball(Vector3(0, -0.03, 0.0), 0.12 * k, 12, Vector3(1.0, 0.75, 0.62))
			b.ball(Vector3(0.07 * k, 0.03, 0.0), 0.07 * k, 10, Vector3(1.2, 0.8, 0.7))
	b.at(Transform3D.IDENTITY)
