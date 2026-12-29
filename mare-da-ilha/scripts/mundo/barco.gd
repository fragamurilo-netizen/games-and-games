class_name Barco
extends Node3D
## Barco de canal ou jet-ski: casco de seções, motor, toldo e gente a bordo, boiando na água de verdade.

var mar: Mar
var jet := false
var base := Vector3.ZERO
var rumo := 0.0
var _v := Vector3.ZERO
var _s := 0.0


func montar(m: Mar, pos: Vector3, ang: float, eh_jet: bool, rng: RandomNumberGenerator, gente: Array) -> void:
	mar = m
	base = pos
	rumo = ang
	jet = eh_jet
	_s = rng.randf() * 10.0
	position = pos
	rotation.y = ang
	var p := Cenario.Peca.new()
	var L := 3.1 if jet else rng.randf_range(6.4, 8.8)
	var W := 0.62 if jet else L * 0.155
	var H := 0.62 if jet else 0.95
	var cor: Color = [Color("#f4f4f0"), Color("#1c5d7d"), Color("#e2582b"), Color("#f2c14e"), Color("#1a9c8b")][rng.randi() % 5]
	var ant := []
	for i in 13:
		var u := i / 12.0
		var z := (u - 0.45) * L
		var w := W * (1.0 - pow(maxf(u - 0.35, 0.0) / 0.65, 2.4))
		var alto := H * (0.72 + 0.45 * u * u)
		var quilha := -0.30 * (1.0 - pow(maxf(u - 0.6, 0.0) / 0.4, 2.0)) if not jet else -0.22 * (1.0 - u * u)
		var sec := [Vector3(0, quilha, z), Vector3(w * 0.72, quilha * 0.35, z), Vector3(w, alto * 0.45, z), Vector3(w * 1.05, alto, z)]
		if i > 0:
			for k in 3:
				var a: Vector3 = ant[k]; var b: Vector3 = ant[k + 1]; var c: Vector3 = sec[k + 1]; var d: Vector3 = sec[k]
				var q := cor if k < 2 else Color(0.95, 0.95, 0.93)
				p.quad("tinta", a, b, c, d, q); p.quad("tinta", d, c, b, a, q.darkened(0.2))
				var e := func(v: Vector3) -> Vector3: return Vector3(-v.x, v.y, v.z)
				p.quad("tinta", e.call(d), e.call(c), e.call(b), e.call(a), q); p.quad("tinta", e.call(a), e.call(b), e.call(c), e.call(d), q.darkened(0.2))
			var y0: float = (ant[3] as Vector3).y * (1.0 if jet else 0.35); var y1: float = (sec[3] as Vector3).y * (1.0 if jet else 0.35)
			var x0: float = (ant[3] as Vector3).x; var x1: float = (sec[3] as Vector3).x
			p.quad("tinta", Vector3(-x0, y0, (ant[0] as Vector3).z), Vector3(x0, y0, (ant[0] as Vector3).z), Vector3(x1, y1, z), Vector3(-x1, y1, z), Color(0.80, 0.80, 0.78) if not jet else cor.darkened(0.15))
		else:
			p.quad("tinta", Vector3(w, alto, z), Vector3(-w, alto, z), Vector3(-w * 0.72, quilha, z), Vector3(w * 0.72, quilha, z), Color(0.9, 0.9, 0.88))
		ant = sec
	if jet:
		p.bloco("tinta", Vector3(0, 0.78, -0.45), Vector3(0.42, 0.30, 1.3), Color(0.10, 0.10, 0.11))
		p.bloco("tinta", Vector3(0, 0.95, 0.55), Vector3(0.5, 0.42, 0.55), cor)
		p.barra("metal", Vector3(-0.38, 1.18, 0.35), Vector3(0.38, 1.18, 0.35), 0.022, Color(0.15, 0.15, 0.15))
		p.bloco("tinta", Vector3(0, 0.30, -2.3), Vector3(1.0, 0.12, 1.7), Color("#f2c14e"))      # maca de resgate
	else:
		p.bloco("tinta", Vector3(0, 0.95, -0.50 * L), Vector3(0.42, 0.75, 0.55), Color(0.12, 0.13, 0.15))
		p.barra("metal", Vector3(0, 0.6, -0.50 * L), Vector3(0, -0.5, -0.50 * L), 0.07, Color(0.3, 0.3, 0.3))
		for z: float in [-0.22, 0.02, 0.22]:
			p.bloco("madeira", Vector3(0, 0.62, z * L), Vector3(W * 1.8, 0.06, 0.34), Color(0.72, 0.62, 0.5))
		if rng.randf() < 0.7:
			for sx: float in [-1.0, 1.0]:
				for sz: float in [-0.28, 0.12]:
					p.barra("metal", Vector3(sx * W * 0.92, 0.7, sz * L), Vector3(sx * W * 0.85, 2.35, sz * L), 0.025, Color(0.8, 0.8, 0.8))
			p.bloco("tinta", Vector3(0, 2.38, -0.08 * L), Vector3(W * 2.0, 0.05, L * 0.46), Color(0.93, 0.93, 0.9) if rng.randf() < 0.6 else cor)
	var mi := MeshInstance3D.new()
	mi.mesh = p.malha()
	add_child(mi)
	if gente.is_empty():
		return
	for i in (1 if jet else rng.randi_range(2, 4)):
		var g := MeshInstance3D.new()
		var sent := jet or rng.randf() < 0.5
		g.mesh = gente[[3, 7][rng.randi() % 2] if sent else [0, 1, 2, 4, 5, 6, 8, 9][rng.randi() % 8]]
		g.position = Vector3(rng.randf_range(-0.3, 0.3) * W, 0.80 if jet else (0.52 if sent else 0.34), -0.35 if jet else (-0.25 + i * 0.17) * L)
		g.rotation.y = 0.0 if jet else rng.randf_range(-2.0, 2.0)
		add_child(g)


func _process(delta: float) -> void:
	_s += delta
	var x := base.x + sin(_s * 0.11) * 1.6; var z := base.z + cos(_s * 0.083) * 1.9
	var d := 2.4 if not jet else 1.2
	var f := Vector3(sin(rumo), 0, cos(rumo)); var l := Vector3(f.z, 0, -f.x)
	var h := mar.altura_em(x, z)
	var hf := mar.altura_em(x + f.x * d, z + f.z * d)
	var hl := mar.altura_em(x + l.x * 0.9, z + l.z * 0.9)
	var k := 1.0 - exp(-delta * 3.0)
	position = position.lerp(Vector3(x, (h * 2.0 + hf) / 3.0 - 0.05, z), k)
	var alvo := Basis(Vector3.UP, rumo + sin(_s * 0.17) * 0.12) * Basis(Vector3.RIGHT, -atan2(hf - h, d) * 0.7) * Basis(Vector3.BACK, atan2(hl - h, 0.9) * 0.6 + sin(_s * 1.3) * 0.02)
	basis = basis.slerp(alvo.orthonormalized(), k).orthonormalized()
