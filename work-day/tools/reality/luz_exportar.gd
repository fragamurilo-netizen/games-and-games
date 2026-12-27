extends Node
## Tira da casa montada tudo o que o cálculo da luz precisa: triângulos com a cor média e o brilho próprio, e as luminárias.
## --tool=reality/luz_exportar --out=DIR. Depois: python3 tools/reality/luz_assar.py DIR
## Formato de casa.bin: n de triângulos (u32), depois por triângulo 9 floats de posição, 3 de cor e 3 de brilho.

const Leave = preload("res://scripts/reality/leave.gd")
const Plan := preload("res://scripts/reality/sim/plan.gd")
const House := preload("res://scripts/reality/view/house.gd")
const SEM_BRILHO := ["Embutidos", "Festao", "Forro"]       # pontinhos: a luz deles já entra como luminária
const FORA := ["Telhado", "ArvoresFora", "TroncosFora", "Morros", "Grama"]

func _cor(m: Material, d: String, padrao := Color(0.5, 0.5, 0.5)) -> Color:
	var v: Variant = (m as ShaderMaterial).get_shader_parameter(d)
	return (v as Color).srgb_to_linear() if v is Color else padrao


## [cor média linear, brilho linear, transparente]
func _material(m: Material) -> Array:
	var preto := Color(0, 0, 0)
	if m is StandardMaterial3D:
		var s := m as StandardMaterial3D
		var e := preto
		if s.emission_enabled:
			e = s.emission.srgb_to_linear() * s.emission_energy_multiplier
		return [s.albedo_color.srgb_to_linear(), e, s.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED]
	if not m is ShaderMaterial:
		return [Color(0.5, 0.5, 0.5), preto, false]
	var sm := m as ShaderMaterial
	var nome := sm.shader.resource_path.get_file().get_basename()
	match nome:
		"surface":
			var a := _cor(m, "color_a")
			var b := _cor(m, "color_b")
			var p: Variant = sm.get_shader_parameter("pattern")
			var mix_ := 0.0
			match int(p) if p != null else 0:
				4, 24: mix_ = 0.36
				16: mix_ = 0.35
				12: mix_ = 0.4
				17: mix_ = 0.4
				3, 6: mix_ = 0.05
			var f: Variant = sm.get_shader_parameter("emission_strength")
			var e := preto
			if f != null and float(f) > 0.0:
				e = _cor(m, "emission_color") * float(f)
			return [a.lerp(b, mix_), e, false]
		"reality_pano":
			return [Color(1, 1, 1), preto, false]       # a cor do pano vem nos vértices
		"reality_mural":
			return [(_cor(m, "a") * 0.5 + _cor(m, "b") * 0.25 + _cor(m, "c") * 0.15 + _cor(m, "d") * 0.1), preto, false]
		"reality_grama":
			return [Color(0.055, 0.11, 0.025), preto, false]
		"reality_folha", "foliage":
			return [Color(0.05, 0.10, 0.025), preto, false]
		"glass", "reality_agua", "reality_vidro", "reality_feixe", "reality_fumaca":
			return [preto, preto, true]
		"reality_fundo", "reality_pista", "":
			return [Color(0.06, 0.06, 0.07), preto, false]
		"reality_rotulo", "reality_fios":
			return [Color(0.4, 0.4, 0.4), preto, false]
		"reality_espelho":
			return [Color(0.45, 0.45, 0.45), preto, false]
		"reality_tela", "reality_led":
			return [Color(0.03, 0.03, 0.03), Color(0.35, 0.33, 0.45), false]
		"reality_fosco":
			return [Color(0.75, 0.78, 0.78), preto, true]
	print("material sem regra: ", nome)
	return [Color(0.4, 0.4, 0.4), preto, false]


func _ready() -> void:
	var out := "user://luz"
	for s in OS.get_cmdline_user_args():
		if s.begins_with("--out="):
			out = s.substr(6)
	DirAccess.make_dir_recursive_absolute(out)
	var l: OfficeLayout = Plan.load_layout()
	var h := House.new()
	add_child(h)
	h.build(l)
	h.set_daylight(21.5)
	h.set_people(PackedVector3Array([Vector3(-90, 0, -90)]))
	for d: Dictionary in h._doors:                 # porta de folha fechada; a de correr da varanda fica como vive: aberta
		d.n.position = d.p0 + d.slide * d.padrao
		d.n.rotation.y = 0.0
	var tris := PackedFloat32Array()
	var n := 0
	var resumo := {}
	for c in h.find_children("*", "MeshInstance3D", true, false):
		var mi := c as MeshInstance3D
		if mi.mesh == null or str(mi.name) in FORA or str(mi.name).begins_with("SombraMoveis_") or str(mi.name).begins_with("SombraParedes_") or mi.get_parent() is SubViewport:
			continue
		var xf := mi.global_transform
		for i in mi.mesh.get_surface_count():
			var m: Material = mi.material_override if mi.material_override else mi.get_active_material(i)
			var r := _material(m)
			if r[2]:
				continue
			var arr := mi.mesh.surface_get_arrays(i)
			if arr.is_empty() or mi.mesh is ArrayMesh and (mi.mesh as ArrayMesh).surface_get_primitive_type(i) != Mesh.PRIMITIVE_TRIANGLES:
				continue
			var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(v.size()))
			var cols: PackedColorArray = arr[Mesh.ARRAY_COLOR] if arr[Mesh.ARRAY_COLOR] != null else PackedColorArray()
			var base: Color = r[0]
			var e: Color = r[1] if not str(mi.name) in SEM_BRILHO else Color(0, 0, 0)
			resumo[str(mi.name)] = int(resumo.get(str(mi.name), 0)) + idx.size() / 3
			for k in range(0, idx.size() - 2, 3):
				var a := xf * v[idx[k]]
				var b := xf * v[idx[k + 1]]
				var d := xf * v[idx[k + 2]]
				var q := cols[idx[k]] if not cols.is_empty() else Color.WHITE
				tris.append_array([a.x, a.y, a.z, b.x, b.y, b.z, d.x, d.y, d.z, base.r * q.r, base.g * q.g, base.b * q.b, e.r, e.g, e.b])
				n += 1
	var f := FileAccess.open(out + "/casa.bin", FileAccess.WRITE)
	f.store_32(n)
	f.store_buffer(tris.to_byte_array())
	f.close()
	var luzes: Array = []
	for d: Dictionary in h._lamps:
		var lt: Light3D = d.l
		if d.kind in ["evento", "fogo"]:
			continue
		var c: Color = (d.c as Color).srgb_to_linear()
		var p := lt.global_position
		var dir := -lt.global_basis.z
		luzes.append({"sala": d.room, "tipo": d.kind, "p": [p.x, p.y, p.z], "d": [dir.x, dir.y, dir.z], "cor": [c.r * d.e, c.g * d.e, c.b * d.e],
			"foco": lt is SpotLight3D, "alcance": lt.spot_range if lt is SpotLight3D else lt.omni_range, "angulo": lt.spot_angle if lt is SpotLight3D else 180.0,
			"at": lt.spot_attenuation if lt is SpotLight3D else lt.omni_attenuation, "at_ang": lt.spot_angle_attenuation if lt is SpotLight3D else 1.0, "mascara": lt.light_cull_mask, "preenche": lt.has_meta("preenche")})
	# Fita da sanca e a parte espalhada dos embutidos: só existem na luz calculada, sem luminária ao vivo.
	var suaves: Array = []
	for r: String in House.SANCA:
		if not h._room_bounds.has(r):
			continue
		var b := Rect2(h._room_bounds[r])
		var c := Color(str(House.SANCA[r])).lerp(Color("#ffe6cc"), 0.45).srgb_to_linear() * 0.42
		for lado in 4:
			var deitada := lado < 2
			var comp := (b.size.x if deitada else b.size.y) - 0.3
			var partes := maxi(1, roundi(comp / 1.4))
			for k in partes:
				var u := (k + 0.5) / partes * comp - comp * 0.5
				var beira := [b.position.y + 0.12, b.end.y - 0.12, b.position.x + 0.12, b.end.x - 0.12][lado] as float
				var p := Vector3(b.get_center().x + u, l.height - 0.06, beira) if deitada else Vector3(beira, l.height - 0.06, b.get_center().y + u)
				var fio := Vector3(comp / partes, 0, 0) if deitada else Vector3(0, 0, comp / n)
				suaves.append({"sala": r, "p": [p.x, p.y, p.z], "fio": [fio.x, fio.y, fio.z], "cor": [c.r, c.g, c.b], "alcance": 3.2, "at": 1.0, "perto": 0.22, "lobulo": 0.0})
	for lt: SpotLight3D in h._panels:
		var c := lt.light_color.srgb_to_linear()
		for d: Dictionary in h._lamps:
			if d.l == lt:
				c = (d.c as Color).srgb_to_linear() * float(d.e) * 0.42
		var p := lt.global_position
		suaves.append({"sala": "", "p": [p.x, l.height - 0.03, p.z], "fio": [0.34, 0, 0], "cor": [c.r, c.g, c.b], "alcance": 9.0, "at": 1.0, "perto": 0.3, "lobulo": 1.0})
	var ext: Array = []
	for r: String in l.rooms:
		if h._is_ext(r):
			ext.append(r)
	f = FileAccess.open(out + "/casa.json", FileAccess.WRITE)
	var zonas := {}
	for r: String in l.rooms:
		zonas[r] = h._lay(r)
	f.store_string(JSON.stringify({"zonas": zonas, "W": l.W, "D": l.D, "altura": l.height, "planta": Array(l.rows), "ext": ext, "luzes": luzes, "suaves": suaves}))
	f.close()
	print("triângulos: ", n, "; luminárias: ", luzes.size())
	print(resumo)
	Leave.close(get_tree())
