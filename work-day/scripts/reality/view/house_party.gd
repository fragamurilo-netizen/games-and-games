extends Node3D
## Luz da festa: oito cabeças móveis com feixe visível (quatro são luzes de verdade, uma com o
## desenho do globo), globo espelhado, lasers do palco e névoa baixa. Tudo segue um compasso.

const BEAM := preload("res://assets/shaders/reality_feixe.gdshader")
const PADRAO := ["#ff2f8f", "#29c8ff", "#8a3cff", "#ffb02e"]
var ligada := false
var forca := 0.0          # 0..1, sobe e desce devagar
var cores: Array[Color] = []
var bpm := 122.0
var floor_mat: ShaderMaterial
var _heads: Array[Dictionary] = []
var _lasers: Array[MeshInstance3D] = []
var _smoke: Array[MeshInstance3D] = []
var _wash: Array[OmniLight3D] = []
var _ball: MeshInstance3D
var _dots: SpotLight3D
const ESTILOS := ["verao", "piscina", "fantasia", "gala", "eletronica", "brasileira", "retro", "festival", "luau", "futurista"]
var _painel := ShaderMaterial.new()
var _luminarias := MultiMeshInstance3D.new()
var _difusor := ShaderMaterial.new()
var _ato := 0
var _batida := 0.0
var _base := Transform3D.IDENTITY
var _t := 0.0
var _qualidade := 2


func setup(xf: Transform3D, px: float, pz: float, h: float) -> void:
	_base = xf
	_cabine(px, pz, h)
	set_theme({})
	var feixe := ShaderMaterial.new()
	feixe.shader = BEAM
	var cone := _cone(6.4, 0.06, 0.62, feixe)
	var corpo := MeshBatch.new()
	corpo.cyl(Transform3D(Basis.IDENTITY, Vector3(0, -0.02, 0)), 0.1, 0.13, 0.24, Mats.surface("metal_preto"), Color.WHITE, 16)
	corpo.cyl(Transform3D(Basis.IDENTITY, Vector3(0, -0.03, 0)), 0.09, 0.09, 0.012, Mats.surface("aluminio"), Color.WHITE, 16)
	var corpo_mesh := corpo.commit()
	for k in 8:
		var p := Vector3(-px + 2.0 * px * (0.15 + 0.7 * (k % 4) / 3.0), h - 0.36, (-pz if k < 4 else pz) * 0.98)
		var node := Node3D.new()
		node.position = xf * p
		add_child(node)
		var b := MeshInstance3D.new()
		b.mesh = corpo_mesh
		node.add_child(b)
		var beam := MeshInstance3D.new()
		beam.mesh = cone
		beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.add_child(beam)
		var l: SpotLight3D = null
		if k % 2 == 0:
			l = SpotLight3D.new()
			l.rotation.x = -PI * 0.5
			l.spot_range = 9.0
			l.spot_angle = 17.0
			l.spot_attenuation = 0.7
			l.light_specular = 0.6
			l.light_volumetric_fog_energy = 3.0
			node.add_child(l)
		_heads.append({"node": node, "beam": beam, "light": l, "fase": k * 0.83})
	# globo
	var g := MeshBatch.new()
	var esp := StandardMaterial3D.new()
	esp.metallic = 1.0
	esp.roughness = 0.12
	esp.albedo_color = Color(0.9, 0.92, 0.96)
	for j in 15:
		var phi := PI * (j + 0.5) / 15.0
		var n := maxi(4, roundi(30.0 * sin(phi)))
		for i in n:
			var a := TAU * i / n
			var d := Vector3(sin(phi) * cos(a), cos(phi), sin(phi) * sin(a))
			g.box(Transform3D(Basis.looking_at(d, Vector3.UP if absf(d.y) < 0.98 else Vector3.RIGHT), d * 0.34), Vector3(0.062, 0.062, 0.012), esp)
	g.cyl(Transform3D(Basis.IDENTITY, Vector3(0, 0.34, 0)), 0.01, 0.01, 0.4, Mats.surface("metal_preto"))
	_ball = MeshInstance3D.new()
	_ball.mesh = g.commit()
	_ball.position = xf * Vector3(0, h - 0.8, 0)
	add_child(_ball)
	# pontos do globo no chão: projetor com sombra
	_dots = SpotLight3D.new()
	_dots.position = _ball.position + Vector3(0, 0.05, 0)
	_dots.rotation.x = -PI * 0.5
	_dots.spot_range = 9.0
	_dots.spot_angle = 68.0
	_dots.spot_attenuation = 0.5
	_dots.spot_angle_attenuation = 0.5
	_dots.shadow_enabled = true
	_dots.light_projector = _dot_texture()
	_dots.light_color = Color("#fff4e0")
	add_child(_dots)
	for k in 3:
		var o := OmniLight3D.new()
		o.position = xf * [Vector3(-3.0, 2.3, -3.2), Vector3(3.3, 2.3, 0.4), Vector3(-2.6, 2.3, 3.2)][k]
		o.omni_range = 7.5
		o.omni_attenuation = 1.1
		o.light_specular = 0.3
		add_child(o)
		_wash.append(o)
	# lasers saem do palco (lado oeste)
	var lm := ShaderMaterial.new()
	lm.shader = BEAM
	lm.set_shader_parameter("laser", 1.0)
	var fio := _cone(13.0, 0.007, 0.011, lm)
	for k in 10:
		var m := MeshInstance3D.new()
		m.mesh = fio
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.position = xf * Vector3(-px - 1.3, 2.35, -1.5 + 3.0 * (k / 5))
		add_child(m)
		_lasers.append(m)
	var sm := ShaderMaterial.new()
	sm.shader = preload("res://assets/shaders/reality_fumaca.gdshader")
	var q := QuadMesh.new()
	q.size = Vector2(5.2, 2.4)
	q.material = sm
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for k in 12:
		var m := MeshInstance3D.new()
		m.mesh = q
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.position = xf * Vector3(rng.randf_range(-5.4, 4.6), rng.randf_range(0.3, 0.9), rng.randf_range(-3.6, 3.6))
		add_child(m)
		m.set_instance_shader_parameter("semente", k * 0.37)
		_smoke.append(m)
	_apply(0.0)


func _cabine(px: float, pz: float, h: float) -> void:
	var tela := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(7.5, 2.32)
	_painel.shader = preload("res://assets/shaders/reality_palco.gdshader")
	q.material = _painel
	tela.mesh = q
	tela.transform = _base * Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-7.34, 1.26, 0))
	tela.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(tela)
	var mb := MeshBatch.new()
	var metal := Mats.surface("metal_preto")
	_difusor.shader = preload("res://assets/shaders/reality_lanterna.gdshader")
	mb.sphere(Transform3D.IDENTITY, Vector3(0.075, 0.11, 0.075), _difusor, Color.WHITE, 8, 14)
	mb.cyl(Transform3D(Basis.IDENTITY, Vector3.UP * 0.094), 0.037, 0.027, 0.051, metal, Color.WHITE, 10)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mb.commit()
	mm.use_colors = true
	mm.instance_count = 54
	var fios := MeshBatch.new()
	for k in 3:
		var pts := PackedVector3Array()
		var rr := PackedFloat32Array()
		for i in 20:
			var u := float(i) / 19.0
			var p := Vector3(px * (u * 2.0 - 1.0), h - 0.15 - 0.55 * sin(u * PI), pz * (-1 if k == 0 else 1))
			if k == 2:
				p = Vector3(-px, p.y, pz * (u * 2.0 - 1.0))
			pts.append(p)
			rr.append(0.012)
			if i > 0 and i < 19:
				mm.set_instance_transform(k * 18 + i - 1, Transform3D(Basis.IDENTITY, p - Vector3.UP * 0.14))
		fios.tube(pts, rr, metal, Color.WHITE, 5)
	var cabos := MeshInstance3D.new()
	cabos.mesh = fios.commit()
	cabos.transform = _base
	add_child(cabos)
	_luminarias.multimesh = mm
	_luminarias.transform = _base
	_luminarias.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_luminarias)


func set_theme(tema: Dictionary) -> void:
	cores.clear()
	for c: Variant in tema.get("cores", PADRAO):
		cores.append(DB.col(c))
	if cores.is_empty():
		cores = [Color("#ff2f8f")]
	while cores.size() < 4:
		cores.append(cores[cores.size() % maxi(1, cores.size() - 1)] if cores.size() > 1 else cores[0].lightened(0.4))
	bpm = float(tema.get("bpm", 122.0))
	_ato = clampi(int(tema.get("ato", 0)), 0, 2)
	var estilo := maxi(0, ESTILOS.find(tema.get("estilo", "verao")))
	var arr := PackedColorArray()
	for k in 4:
		arr.append(cores[k])
	for mat: ShaderMaterial in [_painel, floor_mat]:
		if mat == null:
			continue
		mat.set_shader_parameter("cores", arr)
		mat.set_shader_parameter("estilo", estilo)
		mat.set_shader_parameter("ato", float(_ato))
	for k in _luminarias.multimesh.instance_count:
		_luminarias.multimesh.set_instance_color(k, cores[(k + _ato) % 4].lerp(Color.WHITE, 0.27))


func quality(nivel: int) -> void:
	_qualidade = nivel
	_apply(forca)


static func _cone(h: float, r0: float, r1: float, mat: Material) -> ArrayMesh:
	## Cone aberto apontando para baixo, com UV.y de 0 (fonte) a 1 (fim).
	var mb := MeshBatch.new()
	var n := 20
	for i in n:
		var a := TAU * i / n
		var b := TAU * (i + 1) / n
		var da := Vector3(cos(a), 0, sin(a))
		var db := Vector3(cos(b), 0, sin(b))
		var u0 := float(i) / n
		var u1 := float(i + 1) / n
		mb.quad(da * r0, db * r0, db * r1 + Vector3.DOWN * h, da * r1 + Vector3.DOWN * h, (da + db).normalized(), mat, Color.WHITE,
			PackedVector2Array([Vector2(u0, 0), Vector2(u1, 0), Vector2(u1, 1), Vector2(u0, 1)]))
	return mb.commit()


static func _dot_texture() -> ImageTexture:
	var s := 512
	var img := Image.create(s, s, false, Image.FORMAT_RGB8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	for ring in 9:
		var r := 24.0 + ring * 25.0
		var n := 6 + ring * 6
		for i in n:
			var a := TAU * (i + rng.randf() * 0.4) / n
			var c := Vector2(s * 0.5 + cos(a) * r, s * 0.5 + sin(a) * r)
			var rr := 4.2
			for y in range(int(c.y - rr), int(c.y + rr) + 1):
				for x in range(int(c.x - rr), int(c.x + rr) + 1):
					if x >= 0 and y >= 0 and x < s and y < s:
						var k := smoothstep(rr, rr - 2.0, Vector2(x, y).distance_to(c))
						img.set_pixel(x, y, img.get_pixel(x, y).lerp(Color.WHITE, k))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


func _apply(f: float) -> void:
	visible = true
	var on := f > 0.01
	_painel.set_shader_parameter("ligada", f)
	_luminarias.visible = on
	_difusor.set_shader_parameter("ligada", f)
	for h in _heads:
		h.beam.visible = on
		if h.light != null:
			h.light.visible = on
	for l in _lasers:
		l.visible = on and _qualidade >= 1
	for s in _smoke:
		s.visible = on and _qualidade >= 1
		s.set_instance_shader_parameter("forca", f * 0.34)
	for w in _wash:
		w.visible = on
	_dots.visible = on and _qualidade >= 2
	if floor_mat != null:
		floor_mat.set_shader_parameter("ligada", f)


func _process(dt: float) -> void:
	var alvo := 1.0 if ligada else 0.0
	if forca != alvo:
		forca = move_toward(forca, alvo, dt * 0.8)
		_apply(forca)
	_ball.rotate_y(dt * (0.7 if ligada else 0.05))
	if forca <= 0.01:
		return
	_t += dt
	_batida += dt * bpm / 60.0
	var beat := _batida
	_painel.set_shader_parameter("batida", beat)
	if floor_mat != null:
		floor_mat.set_shader_parameter("batida", beat)
	var pulso := 0.55 + 0.45 * exp(-fposmod(beat, 1.0) * 2.6)
	var bloco := (int(beat / 16.0) + _ato) % 3
	for k in _heads.size():
		var h := _heads[k]
		var f: float = h.fase
		var a := 0.0
		var b := 0.0
		match bloco:
			0:
				a = sin(_t * 1.1 + f) * 0.75
				b = cos(_t * 0.8 + f * 1.7) * 0.6
			1:   # leque sincronizado
				a = sin(_t * 1.6) * 0.7 * (1.0 if k % 2 else -1.0)
				b = sin(_t * 0.8) * 0.5
			_:
				a = cos(_t * 2.0 + k * PI * 0.25) * 0.55
				b = sin(_t * 2.0 + k * PI * 0.25) * 0.55
		var sul := 1.0 if k < 4 else -1.0
		h.node.rotation = Vector3(-(0.42 * sul) + b * 0.5, 0, a * 0.8)
		var c: Color = cores[(k + int(beat / 4.0)) % cores.size()]
		h.beam.set_instance_shader_parameter("cor", c)
		h.beam.set_instance_shader_parameter("forca", 0.42 * forca * pulso)
		if h.light != null:
			h.light.light_color = c.lerp(Color.WHITE, 0.12)
			h.light.light_energy = 12.0 * forca * pulso
	for k in _lasers.size():
		var m := _lasers[k]
		var i := k % 5
		var ab := sin(_t * 0.9 + (k / 5) * 1.4) * 0.35 + 0.5
		m.rotation = Vector3(0, 0, PI * 0.5 + 0.032 + 0.035 * sin(_t * 1.7 + i))
		m.rotate_y((i - 2) * 0.22 * ab + 0.25 * sin(_t * 0.5 + (k / 5)))
		m.set_instance_shader_parameter("cor", cores[(k / 5 + 1) % cores.size()])
		m.set_instance_shader_parameter("forca", 0.84 * forca * (1.0 if fposmod(beat * 0.5 + i * 0.2, 1.0) < 0.8 else 0.1))
	for k in _wash.size():
		var c: Color = cores[(k + int(beat / 8.0)) % cores.size()]
		_wash[k].light_color = _wash[k].light_color.lerp(c.lerp(Color("#ffecea"), 0.17), minf(1.0, dt * 3.0))
		_wash[k].light_energy = 3.15 * forca * (0.78 + 0.22 * pulso)
	for k in _smoke.size():
		_smoke[k].set_instance_shader_parameter("cor", cores[k % cores.size()].lerp(Color(0.6, 0.6, 0.7), 0.35) * 0.7)
	_dots.rotation = Vector3(-PI * 0.5, 0, 0)
	_dots.rotate_y(_t * 0.35)
	_dots.light_energy = 5.0 * forca
