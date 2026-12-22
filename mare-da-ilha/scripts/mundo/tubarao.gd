class_name Tubarao
extends Node3D
## Tubarão do pico: chega de fora, ronda com a barbatana à mostra e, se o surfista se debate ou sangra,
## investe. Dá para acalmar parado, fugir numa onda ou acertar o focinho na hora certa.

signal apareceu
signal investiu
signal mordeu
signal levou_soco
signal foi_embora

enum { FORA, CHEGA, RONDA, MERGULHA, INVESTE, FOGE }
var estado := FORA
var mar: Mar
var alvo: Surfista
var comp := 4.2
var chance := 0.0                # por pico, 0..1
var interesse := 0.0
var dist := 99.0
var ligado := true
var vel := Vector3.ZERO
var _mat: ShaderMaterial
var _t := 0.0
var _fase := 0.0
var _ang := 0.0
var _sent := 1.0
var _curva := 0.0
var _rumo := Vector3(0, 0, 1)
var rng := RandomNumberGenerator.new()


func montar(m: Mar, p: Dictionary) -> void:
	mar = m
	chance = float(p.get("tubarao", 0.0))
	rng.randomize()
	var tigre: bool = str(p.get("id", "")) in ["noronha", "cloudbreak", "snapper"]
	comp = rng.randf_range(3.2, 3.9) if tigre else rng.randf_range(3.9, 4.8)
	var mi := MeshInstance3D.new()
	mi.mesh = _malha(comp)
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://assets/shaders/tubarao.gdshader")
	_mat.set_shader_parameter("ruido", Texturas.mar("ruido"))
	_mat.set_shader_parameter("comp", comp)
	_mat.set_shader_parameter("tigre", 1.0 if tigre else 0.0)
	mi.material_override = _mat
	mi.custom_aabb = AABB(Vector3(-2, -2, -3), Vector3(4, 4, 6))
	add_child(mi)
	visible = false


# ------------------------------------------------------------------ corpo

const PERFIL := [   # u, meia largura, alto, baixo, eixo y (tudo em comprimentos)
	[0.000, 0.002, 0.002, 0.002, 0.006], [0.012, 0.018, 0.015, 0.014, 0.005], [0.030, 0.034, 0.028, 0.026, 0.004], [0.060, 0.052, 0.043, 0.042, 0.002], [0.100, 0.068, 0.058, 0.060, 0.0], [0.150, 0.082, 0.072, 0.077, 0.0],
	[0.210, 0.094, 0.084, 0.089, 0.0], [0.280, 0.102, 0.093, 0.096, 0.0], [0.360, 0.103, 0.096, 0.095, 0.0], [0.440, 0.097, 0.092, 0.088, 0.0], [0.530, 0.084, 0.080, 0.076, 0.0], [0.620, 0.067, 0.064, 0.060, 0.0],
	[0.710, 0.049, 0.047, 0.044, 0.001], [0.790, 0.033, 0.031, 0.029, 0.002], [0.850, 0.024, 0.020, 0.019, 0.003], [0.900, 0.021, 0.014, 0.014, 0.004], [0.935, 0.012, 0.012, 0.012, 0.005], [0.960, 0.004, 0.010, 0.010, 0.006]]


static func _malha(L: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var M := 28
	var n := 0
	for k in PERFIL.size():
		var q: Array = PERFIL[k]
		for i in M + 1:
			var a := TAU * i / M          # 0 = dorso
			var c := cos(a)
			var s := sin(a)
			var h: float = q[2] if c > 0.0 else q[3]
			var x: float = q[1] * signf(s) * pow(absf(s), 0.92)
			var y: float = q[4] + h * signf(c) * pow(absf(c), 0.92)
			st.set_uv(Vector2(q[0], 0.5 + 0.5 * c))
			st.set_uv2(Vector2(0, 1.0 if c < -0.45 and q[0] < 0.14 else 0.0))
			st.set_smooth_group(0)
			st.add_vertex(Vector3(x, y, 0.5 - float(q[0])) * L)
	for k in PERFIL.size() - 1:
		for i in M:
			var a := n + k * (M + 1) + i
			for z: int in [a, a + M + 1, a + 1, a + 1, a + M + 1, a + M + 2]:
				st.add_index(z)
	n = PERFIL.size() * (M + 1)
	# nadadeiras: raiz (frente, trás), ponta (frente, trás), grossura
	var asas := [
		[Vector3(0, 0.086, 0.140), Vector3(0, 0.084, 0.018), Vector3(0, 0.196, 0.030), Vector3(0, 0.190, 0.004), 0.013, 0.30],            # dorsal
		[Vector3(0.088, -0.045, 0.232), Vector3(0.090, -0.050, 0.132), Vector3(0.262, -0.120, 0.110), Vector3(0.256, -0.122, 0.090), 0.012, 0.18],
		[Vector3(-0.088, -0.045, 0.232), Vector3(-0.090, -0.050, 0.132), Vector3(-0.262, -0.120, 0.110), Vector3(-0.256, -0.122, 0.090), 0.012, 0.18],
		[Vector3(0, 0.008, -0.405), Vector3(0, 0.000, -0.462), Vector3(0, 0.150, -0.560), Vector3(0, 0.142, -0.578), 0.008, 0.42],          # cauda de cima
		[Vector3(0, 0.004, -0.405), Vector3(0, 0.010, -0.462), Vector3(0, -0.118, -0.520), Vector3(0, -0.112, -0.538), 0.008, 0.42],        # cauda de baixo
		[Vector3(0, 0.033, -0.262), Vector3(0, 0.029, -0.298), Vector3(0, 0.052, -0.300), Vector3(0, 0.049, -0.312), 0.004, 0.2],
		[Vector3(0, -0.031, -0.268), Vector3(0, -0.027, -0.304), Vector3(0, -0.050, -0.306), Vector3(0, -0.047, -0.318), 0.004, 0.2],
		[Vector3(0.030, -0.052, -0.100), Vector3(0.026, -0.047, -0.150), Vector3(0.062, -0.082, -0.150), Vector3(0.058, -0.080, -0.166), 0.006, 0.2],
		[Vector3(-0.030, -0.052, -0.100), Vector3(-0.026, -0.047, -0.150), Vector3(-0.062, -0.082, -0.150), Vector3(-0.058, -0.080, -0.166), 0.006, 0.2]]
	for q: Array in asas:
		var ra: Vector3 = q[0]; var rb: Vector3 = q[1]; var pa: Vector3 = q[2]; var pb: Vector3 = q[3]
		var nm := (rb - ra).cross(pa - ra).normalized()
		var E := 9
		var C := 8
		for lado: float in [1.0, -1.0]:
			for i in E + 1:
				var u := float(i) / E
				# borda de ataque arqueada para trás; bordo de fuga cavado
				var a := ra.lerp(pa, u) + (ra - rb).normalized() * (0.055 * sin(PI * u) * float(q[5]) * 2.2)
				var b := rb.lerp(pb, u) + (ra - rb).normalized() * (0.060 * sin(PI * u) * float(q[5]) * 1.8)
				for c in C + 1:
					var w := float(c) / C
					var g: float = q[4] * (1.0 - u * 0.86) * 2.6 * (sqrt(w) * 0.55 - 0.23 * w - 0.32 * w * w) * 1.6
					st.set_uv(Vector2(u, 0.9 if absf(ra.x) < 0.01 else (0.9 if (nm * lado).y > 0.0 else 0.1)))
					st.set_uv2(Vector2(1, 0))
					st.add_vertex((a.lerp(b, w) + nm * lado * maxf(g, 0.0)) * L)
			for i in E:
				for c in C:
					var a := n + i * (C + 1) + c
					for z: int in ([a, a + 1, a + C + 1, a + 1, a + C + 2, a + C + 1] if lado > 0.0 else [a, a + C + 1, a + 1, a + 1, a + C + 1, a + C + 2]):
						st.add_index(z)
			n += (E + 1) * (C + 1)
	st.generate_normals()
	st.generate_tangents()
	return st.commit()


# ------------------------------------------------------------------ comportamento

func chamar(perto := false) -> void:
	estado = CHEGA
	_t = 0.0
	interesse = 0.55
	_sent = 1.0 if rng.randf() < 0.5 else -1.0
	_ang = rng.randf() * TAU
	var r := 16.0 if perto else 70.0
	global_position = alvo.pos + Vector3(cos(_ang) * r, -1.5, -absf(sin(_ang)) * r)
	_rumo = (alvo.pos - global_position).normalized()
	visible = true


func espanta() -> void:
	if estado != FORA:
		estado = FOGE
		_t = 0.0


## Soco no focinho: só vale na hora em que ele chega.
func soco() -> bool:
	if estado == INVESTE and dist < 5.2:
		espanta()
		levou_soco.emit()
		return true
	return false


func perigo() -> bool:
	return estado in [RONDA, MERGULHA, INVESTE] or (estado == CHEGA and dist < 40.0)


func passo(d: float) -> void:
	if alvo == null or not ligado:
		return
	var s := alvo
	var na_agua: bool = s.estado in [Surfista.REMANDO, Surfista.SENTADO, Surfista.NADANDO, Surfista.MERGULHO, Surfista.FURANDO]
	var sangue := s.dano.sangrando
	if estado == FORA:
		if na_agua and rng.randf() < d * chance * (0.0018 + 0.030 * sangue):
			chamar()
		return
	_t += d
	var p := global_position
	dist = Vector2(p.x - s.pos.x, p.z - s.pos.z).length()
	# mexer demais atrai; parado ele perde o interesse
	var agito: float = s.cmd.remar if s.estado == Surfista.REMANDO else (0.55 if s.estado in [Surfista.NADANDO, Surfista.MERGULHO] else 0.0)
	interesse = clampf(interesse + d * (0.040 * agito + 0.05 * sangue - 0.022 * (1.0 - agito)), 0.0, 1.0)
	if not na_agua:
		interesse = maxf(interesse - d * 0.10, 0.0)
	var quer := p
	var v := 1.6
	var ag := mar.altura_em(p.x, p.z)
	match estado:
		CHEGA:
			quer = Vector3(s.pos.x, ag - 0.9, s.pos.z)
			v = 3.4
			if dist < 17.0:
				estado = RONDA
				_t = 0.0
				_ang = atan2(p.z - s.pos.z, p.x - s.pos.x)
				apareceu.emit()
		RONDA:
			var r := lerpf(13.0, 6.5, smoothstep(0.0, 26.0, _t))
			_ang += _sent * d * 2.1 / r
			quer = Vector3(s.pos.x + cos(_ang + _sent * 0.35) * r, ag - comp * 0.150, s.pos.z + sin(_ang + _sent * 0.35) * r)
			v = 2.5
			if interesse < 0.12 or (not na_agua and _t > 4.0):
				estado = FOGE
				_t = 0.0
				foi_embora.emit()
			elif interesse > 0.85 and _t > 7.0 and na_agua:
				estado = MERGULHA
				_t = 0.0
		MERGULHA:                    # some por um instante: é o aviso
			quer = s.pos + Vector3(cos(_ang) * 15.0, -3.2, sin(_ang) * 15.0)
			quer.y = maxf(quer.y, mar.chao(p.x, p.z) + 0.8)
			v = 5.0
			if _t > 2.6 and dist > 9.0 or _t > 4.5:
				estado = INVESTE
				_t = 0.0
				investiu.emit()
		INVESTE:
			quer = s.pos + Vector3(0, -0.25, 0)
			v = lerpf(5.0, 9.5, smoothstep(0.0, 1.0, _t))
			if not na_agua:
				estado = RONDA
				interesse = 0.3
				_t = 0.0
			elif p.distance_to(s.pos) < comp * 0.5 + 0.35:
				mordeu.emit()
				espanta()
		FOGE:
			quer = p + Vector3(_rumo.x, -0.12, -absf(_rumo.z) - 0.8) * 20.0
			quer.y = maxf(-3.5, mar.chao(p.x, p.z) + 0.7)
			v = 7.0 if _t < 2.0 else 4.0
			if _t > 14.0:
				estado = FORA
				visible = false
				return
	var f := (quer - p)
	f = f.normalized() if f.length() > 0.05 else _rumo
	var gira := (2.6 if estado == INVESTE else 1.5) * d
	var antes := _rumo
	_rumo = _rumo.slerp(f, clampf(gira, 0.0, 1.0)).normalized() if _rumo.dot(f) > -0.98 else (_rumo + Vector3(0.1, 0, 0.1)).normalized()
	var vira := Vector2(antes.x, antes.z).angle_to(Vector2(_rumo.x, _rumo.z)) / maxf(d, 1e-3)
	_curva = lerpf(_curva, clampf(vira * 0.35, -0.5, 0.5), 1.0 - exp(-d * 4.0))
	vel = vel.lerp(_rumo * v, 1.0 - exp(-d * 2.5))
	p += vel * d
	if estado == RONDA:
		p.y = lerpf(p.y, ag - comp * 0.150, 1.0 - exp(-d * 1.6))
	p.y = clampf(p.y, mar.chao(p.x, p.z) + comp * 0.10, ag - comp * 0.105)
	global_position = p
	var b := Basis.looking_at(-Vector3(_rumo.x, _rumo.y * 0.6, _rumo.z).normalized(), Vector3.UP)
	global_basis = b * Basis(Vector3.BACK, -_curva * 0.5)
	_fase += d * (2.2 + vel.length() * 1.15)
	_mat.set_shader_parameter("nado", _fase)
	_mat.set_shader_parameter("forca", lerpf(0.7, 1.25, clampf(vel.length() / 8.0, 0.0, 1.0)))
	_mat.set_shader_parameter("curva", _curva)
	_mat.set_shader_parameter("boca", smoothstep(6.0, 2.5, dist) if estado == INVESTE else 0.0)
