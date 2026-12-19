class_name OfficeBuilder
extends Node3D
## Monta o escritório 3D a partir de um OfficeLayout: pisos por sala, paredes com tinta de cada
## lado, divisórias de vidro, fachada envidraçada com caixilhos, batentes, rodapés, móveis, luzes
## por sala, sol, céu e a cidade lá fora (o escritório fica num andar alto). As paredes usam o
## recorte do shader (cutaway): do lado da câmera elas descem até a altura de cv_cut_height, para
## dar para ver dentro das salas como num jogo de vida.

const WALL_T := 0.12
const DOOR_H := 2.15
const BUILDING := 0.0

var layout: OfficeLayout
var ctx: Dictionary = {}
var lights: Array[Light3D] = []
var sun: DirectionalLight3D
var env: Environment
var reflection: ReflectionProbe
var bathroom_doors: BathroomDoors
var cut_labels: Array[Label3D] = []   # placas presas a paredes que o recorte pode esconder
var floor_y := 0.0   # altura do piso do andar no mundo (sempre 0; a cidade fica embaixo)


func _process(_dt: float) -> void:
	# Label3D não passa pelo shader de recorte; some junto com a parede em que está preso.
	if cut_labels.is_empty():
		return
	if not CameraRig.cutaway_enabled:
		for lbl in cut_labels:
			lbl.visible = true
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var fwd := -cam.global_transform.basis.z
	var f2 := Vector2(fwd.x, fwd.z)
	if f2.length_squared() < 0.0001:
		return
	f2 = f2.normalized()
	var foc := Vector2(CameraRig.focus.x, CameraRig.focus.z)
	for lbl in cut_labels:
		var p := lbl.global_position
		lbl.visible = not (p.y > floor_y + 1.05 and (Vector2(p.x, p.z) - foc).dot(f2) < 0.6)


func build(l: OfficeLayout, context: Dictionary) -> void:
	layout = l
	ctx = context
	ctx["altura"] = l.height
	_floors()
	_walls()
	_furniture()
	bathroom_doors = BathroomDoors.new()
	add_child(bathroom_doors)
	bathroom_doors.build(layout)
	Decor.build(self)
	_room_lights()
	_ceiling_details()
	_environment()
	_city()
	_reflections()
	RenderingServer.global_shader_parameter_set("cv_cut_building", BUILDING)
	RenderingServer.global_shader_parameter_set("cv_cut_height", 1.05)


func _mi(mesh: ArrayMesh, name_: String, cut := false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = name_
	mi.mesh = mesh
	# Layer 2 identifica só arquitetura estática para a captura de reflexos.
	mi.layers = 3
	add_child(mi)
	if cut:
		mi.set_instance_shader_parameter("building_id", BUILDING)
		mi.set_instance_shader_parameter("base_y", floor_y)
	return mi


# ------------------------------------------------------------------ pisos

func _floors() -> void:
	var mb := MeshBatch.new()
	for z in layout.D:
		var x := 0
		while x < layout.W:
			var r := layout.room_at_cell(x, z)
			var x1 := x
			while x1 + 1 < layout.W and layout.room_at_cell(x1 + 1, z) == r:
				x1 += 1
			var room: Dictionary = layout.rooms.get(r, {})
			var mat := Mats.surface(room.get("piso", "carpete_escritorio"))
			var w := float(x1 - x + 1)
			mb.box(Transform3D(Basis.IDENTITY, Vector3(x + w * 0.5, -0.03, z + 0.5)), Vector3(w, 0.06, 1.0), mat, Color.WHITE, true)
			x = x1 + 1
	# soleiras de pedra nas portas
	for d: Dictionary in layout.doors:
		var a: Vector2 = d["a"]
		var b: Vector2 = d["b"]
		var mid := (a + b) * 0.5
		var horiz: bool = absf(a.y - b.y) < 0.01
		var size := Vector3(absf(b.x - a.x), 0.012, WALL_T + 0.04) if horiz else Vector3(WALL_T + 0.04, 0.012, absf(b.y - a.y))
		mb.box(Transform3D(Basis.IDENTITY, Vector3(mid.x, 0.004, mid.y)), size, Mats.surface("pedra_bancada"))
	# laje vista por fora, borda do prédio
	mb.box(Transform3D(Basis.IDENTITY, Vector3(layout.W * 0.5, -0.35, layout.D * 0.5)), Vector3(layout.W + 0.6, 0.6, layout.D + 0.6), Mats.surface("laje"), Color.WHITE)
	_mi(mb.commit(), "Pisos")


# ------------------------------------------------------------------ paredes

func _paint(room: String) -> Material:
	if room == "":
		return Mats.surface({"p": "concreto", "a": "#b9b4aa", "b": "#9d988e", "s": 0.5}, 1)
	var r: Dictionary = layout.rooms.get(room, {})
	return Mats.surface(r.get("parede", "tinta_gelo"), 1)


func _walls() -> void:
	var mb := MeshBatch.new()
	var glass_mb := MeshBatch.new()
	var h := layout.height
	var frame := Mats.surface("aluminio", 1)
	var dark_frame := Mats.surface("metal_preto", 1)
	var rodape := Mats.surface("rodape", 1)
	var glass := Mats.glass(Color(0.62, 0.74, 0.8), 0.22)
	var facade_glass := Mats.glass(Color(0.45, 0.6, 0.68), 0.3)
	for w: Dictionary in layout.walls:
		var a: Vector2 = w["a"]
		var b: Vector2 = w["b"]
		var kind: String = w["kind"]
		match kind:
			"parede", "fachada_cega":
				_solid_wall(mb, a, b, 0.0, h, w["left"], w["right"], rodape, true)
			"vidro":
				_glass_wall(mb, glass_mb, a, b, h, glass, frame, 1.25)
			"fachada":
				_facade(mb, glass_mb, a, b, h, w["left"], w["right"], facade_glass, dark_frame)
	for d: Dictionary in layout.doors:
		_door(mb, glass_mb, d, h, glass, frame)
	_mi(mb.commit(), "Paredes", true)
	var gi := _mi(glass_mb.commit(), "Vidros", true)
	gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _dir(a: Vector2, b: Vector2) -> Dictionary:
	var horiz := absf(a.y - b.y) < 0.01
	var length := a.distance_to(b)
	var mid := (a + b) * 0.5
	return {"horiz": horiz, "len": length, "mid": mid}


func _solid_wall(mb: MeshBatch, a: Vector2, b: Vector2, y0: float, y1: float, left: String, right: String, rodape: Material, ends := true) -> void:
	## Parede com meia espessura de cada lado, cada uma com a tinta da sua sala.
	var d := _dir(a, b)
	var ext := WALL_T * 0.5 if ends else 0.0
	var length: float = d["len"] + ext * 2.0
	var mid: Vector2 = d["mid"]
	var hgt := y1 - y0
	for side: int in [-1, 1]:
		var room: String = left if side < 0 else right
		var off := WALL_T * 0.25 * side
		var pos := Vector3(mid.x, y0 + hgt * 0.5, mid.y)
		var size := Vector3(length, hgt, WALL_T * 0.5)
		if d["horiz"]:
			pos.z += off
		else:
			pos.x += off
			size = Vector3(WALL_T * 0.5, hgt, length)
		mb.box(Transform3D(Basis.IDENTITY, pos), size, _paint(room))
		if room != "" and y0 < 0.01:
			var rp := pos
			var rs := size
			rp.y = 0.05
			rs.y = 0.1
			if d["horiz"]:
				rp.z += 0.012 * side
				rs.z += 0.012
			else:
				rp.x += 0.012 * side
				rs.x += 0.012
			mb.box(Transform3D(Basis.IDENTITY, rp), rs, rodape)


func _glass_wall(mb: MeshBatch, gmb: MeshBatch, a: Vector2, b: Vector2, h: float, glass: Material, frame: Material, step: float) -> void:
	var d := _dir(a, b)
	var mid: Vector2 = d["mid"]
	var length: float = d["len"]
	var horiz: bool = d["horiz"]
	var along := Vector3(1, 0, 0) if horiz else Vector3(0, 0, 1)
	var across := Vector3(0, 0, 1) if horiz else Vector3(1, 0, 0)
	var c3 := Vector3(mid.x, 0, mid.y)
	# vidro inteiro e perfis
	gmb.box(Transform3D(Basis.IDENTITY, c3 + Vector3(0, h * 0.5, 0)), along * length + across * 0.02 + Vector3(0, h, 0), glass)
	for y: float in [0.03, h - 0.03]:
		mb.box(Transform3D(Basis.IDENTITY, c3 + Vector3(0, y, 0)), along * (length + 0.04) + across * 0.07 + Vector3(0, 0.06, 0), frame)
	var n := maxi(1, int(round(length / step)))
	for k in n + 1:
		var t := -length * 0.5 + length * k / n
		mb.box(Transform3D(Basis.IDENTITY, c3 + along * t + Vector3(0, h * 0.5, 0)), along * 0.045 + across * 0.07 + Vector3(0, h, 0), frame)
	# faixa jateada na altura dos olhos (norma de segurança em vidro)
	gmb.box(Transform3D(Basis.IDENTITY, c3 + Vector3(0, 1.4, 0)), along * length + across * 0.026 + Vector3(0, 0.12, 0), Mats.glass(Color(0.92, 0.94, 0.95), 0.75))


func _facade(mb: MeshBatch, gmb: MeshBatch, a: Vector2, b: Vector2, h: float, left: String, right: String, glass: Material, frame: Material) -> void:
	## Fachada de pele de vidro: peitoril baixo, caixilhos a cada 1,5 m, viga em cima.
	var d := _dir(a, b)
	var horiz: bool = d["horiz"]
	var length: float = d["len"]
	var mid: Vector2 = d["mid"]
	var along := Vector3(1, 0, 0) if horiz else Vector3(0, 0, 1)
	var across := Vector3(0, 0, 1) if horiz else Vector3(1, 0, 0)
	var c3 := Vector3(mid.x, 0, mid.y)
	var room := left if right == "" else right
	var sill := Mats.surface("rodape", 1)
	mb.box(Transform3D(Basis.IDENTITY, c3 + Vector3(0, 0.06, 0)), along * (length + 0.12) + across * 0.16 + Vector3(0, 0.12, 0), sill)
	mb.box(Transform3D(Basis.IDENTITY, c3 + Vector3(0, h - 0.15, 0)), along * (length + 0.12) + across * 0.2 + Vector3(0, 0.3, 0), _paint(room))
	gmb.box(Transform3D(Basis.IDENTITY, c3 + Vector3(0, h * 0.5, 0)), along * length + across * 0.025 + Vector3(0, h - 0.3, 0), glass)
	var n := maxi(1, int(round(length / 1.5)))
	for k in n + 1:
		var t := -length * 0.5 + length * k / n
		mb.box(Transform3D(Basis.IDENTITY, c3 + along * t + Vector3(0, h * 0.5, 0)), along * 0.06 + across * 0.1 + Vector3(0, h, 0), frame)
	mb.box(Transform3D(Basis.IDENTITY, c3 + Vector3(0, 0.9, 0)), along * length + across * 0.06 + Vector3(0, 0.04, 0), frame)
	# persianas meio baixadas em algumas janelas
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(mid)
	var inside := -1.0 if right == "" else 1.0
	for k in n:
		if rng.randf() < 0.45:
			var t := -length * 0.5 + length * (k + 0.5) / n
			var drop := rng.randf_range(0.4, 1.4)
			mb.box(Transform3D(Basis.IDENTITY, c3 + along * t + across * (0.09 * inside) + Vector3(0, h - 0.3 - drop * 0.5, 0)), along * (length / n - 0.08) + across * 0.01 + Vector3(0, drop, 0), Mats.surface({"p": "tecido", "a": "#e7e2d8", "b": "#d8d2c6", "s": 0.3}, 1))


func _door(mb: MeshBatch, gmb: MeshBatch, d: Dictionary, h: float, glass: Material, frame: Material) -> void:
	var a: Vector2 = d["a"]
	var b: Vector2 = d["b"]
	var dd := _dir(a, b)
	var horiz: bool = dd["horiz"]
	var length: float = dd["len"]
	var mid: Vector2 = dd["mid"]
	var along := Vector3(1, 0, 0) if horiz else Vector3(0, 0, 1)
	var across := Vector3(0, 0, 1) if horiz else Vector3(1, 0, 0)
	var c3 := Vector3(mid.x, 0, mid.y)
	var kind: String = d["kind"]
	var batente := Mats.surface("batente", 1)
	if kind == "vidro" or kind == "fachada":
		gmb.box(Transform3D(Basis.IDENTITY, c3 + Vector3(0, (DOOR_H + h) * 0.5, 0)), along * length + across * 0.02 + Vector3(0, h - DOOR_H, 0), glass)
		mb.box(Transform3D(Basis.IDENTITY, c3 + Vector3(0, DOOR_H, 0)), along * (length + 0.04) + across * 0.08 + Vector3(0, 0.06, 0), frame)
		for s: float in [-0.5, 0.5]:
			mb.box(Transform3D(Basis.IDENTITY, c3 + along * (length * s) + Vector3(0, h * 0.5, 0)), along * 0.06 + across * 0.08 + Vector3(0, h, 0), frame)
		# folha de vidro aberta, encostada
		var leaf_w := minf(length, 1.0) - 0.06
		var hinge := c3 + along * (length * 0.5 - 0.04)
		var open_dir := across * (1.0 if d.get("right", "") != "" else -1.0)
		gmb.box(Transform3D(Basis.IDENTITY, hinge + open_dir * (leaf_w * 0.5) + Vector3(0, DOOR_H * 0.5, 0)), open_dir.abs() * leaf_w + along * 0.02 + Vector3(0, DOOR_H - 0.04, 0), glass)
		mb.box(Transform3D(Basis.IDENTITY, hinge + open_dir * (leaf_w - 0.08) + Vector3(0, 1.05, 0) - along * 0.04), Vector3(0.025, 0.9, 0.025), Mats.surface("inox", 1))
		return
	# parede comum: verga acima da porta, batentes e folha de madeira aberta
	_solid_wall(mb, a, b, DOOR_H, h, d["left"], d["right"], Mats.surface("rodape", 1), false)
	for s: float in [-0.5, 0.5]:
		mb.box(Transform3D(Basis.IDENTITY, c3 + along * (length * s - 0.025 * signf(s)) + Vector3(0, DOOR_H * 0.5, 0)), along * 0.05 + across * (WALL_T + 0.03) + Vector3(0, DOOR_H, 0), batente)
	mb.box(Transform3D(Basis.IDENTITY, c3 + Vector3(0, DOOR_H + 0.025, 0)), along * length + across * (WALL_T + 0.03) + Vector3(0, 0.05, 0), batente)
	var n_leaves := 2 if length > 1.5 else 1
	var leaf := (length - 0.1) / n_leaves
	for k in n_leaves:
		var sgn := -1.0 if k == 0 else 1.0
		var hinge := c3 + along * (sgn * (length * 0.5 - 0.05))
		var into := across * (1.0 if k == 0 else -1.0) if n_leaves == 1 else across
		var leaf_c := hinge + into * (leaf * 0.5 + 0.03) + Vector3(0, (DOOR_H - 0.02) * 0.5, 0)
		mb.box(Transform3D(Basis.IDENTITY, leaf_c), into.abs() * leaf + along * 0.04 + Vector3(0, DOOR_H - 0.03, 0), Mats.surface("nogueira_movel", 1))
		mb.box(Transform3D(Basis.IDENTITY, hinge + into * (leaf - 0.05) - along * (sgn * 0.045) + Vector3(0, 1.02, 0)), Vector3(0.02, 0.02, 0.02) + into.abs() * 0.1, Mats.surface("inox", 1))


# ------------------------------------------------------------------ móveis

func _furniture() -> void:
	var mb := MeshBatch.new()
	for f: Dictionary in layout.furniture:
		Furniture.build(mb, f, ctx)
	var mi := _mi(mb.commit(), "Moveis")
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	# nome da empresa sobre o logo da recepção
	for f: Dictionary in layout.furniture:
		if f["forma"] == "logo_parede":
			var lbl := Label3D.new()
			lbl.text = str(ctx.get("empresa_nome", ""))
			lbl.font_size = 96
			lbl.pixel_size = 0.0032
			lbl.outline_size = 0
			lbl.modulate = Color(0.78, 0.5, 0.3)
			lbl.shaded = true
			lbl.double_sided = false
			var xf: Transform3D = f["xf"]
			lbl.transform = xf * Transform3D(Basis.IDENTITY, Vector3(0, 1.52, 0.05))
			add_child(lbl)
			cut_labels.append(lbl)


# ------------------------------------------------------------------ luz

func _room_lights() -> void:
	var panels := MeshBatch.new()
	var housing := Mats.surface("painel_luminaria", 1)
	var diffuser := Mats.surface("difusor_luminaria", 1)
	var step := 4.5
	for letter: String in layout.rooms:
		var r: Dictionary = layout.rooms[letter]
		var col := DB.col(r.get("luz", "#fff4e6"))
		var mn := Vector2i(9999, 9999)
		var mx := Vector2i(-1, -1)
		for z in layout.D:
			for x in layout.W:
				if layout.room_at_cell(x, z) == letter:
					mn = Vector2i(mini(mn.x, x), mini(mn.y, z))
					mx = Vector2i(maxi(mx.x, x), maxi(mx.y, z))
		if mx.x < 0:
			continue
		var w := mx.x - mn.x + 1
		var dpt := mx.y - mn.y + 1
		var nx := maxi(1, int(round(w / step)))
		var nz := maxi(1, int(round(dpt / step)))
		for i in nx:
			for j in nz:
				var p := Vector3(mn.x + w * (i + 0.5) / nx, layout.height - 0.35, mn.y + dpt * (j + 0.5) / nz)
				if layout.room_at(p) != letter:
					continue
				var l := OmniLight3D.new()
				l.position = p
				l.light_color = col
				l.light_energy = 0.55
				l.omni_range = step * 1.35
				l.omni_attenuation = 1.2
				l.shadow_enabled = false
				l.light_specular = 0.25
				add_child(l)
				lights.append(l)
				# A fonte de luz agora tem uma luminária visível, sem outra Light3D.
				# O recorte de parede também esconde os painéis à frente da câmera.
				var panel_p := Vector3(p.x, layout.height - 0.14, p.z)
				panels.box(Transform3D(Basis.IDENTITY, panel_p), Vector3(1.2, 0.065, 0.6), housing)
				panels.box(Transform3D(Basis.IDENTITY, panel_p - Vector3(0, 0.035, 0)), Vector3(1.12, 0.012, 0.52), diffuser)
	_mi(panels.commit(), "PaineisDeLuz", true)


## Teto de escritório de verdade: sprinklers numa grade de 3 m, detector de fumaça por sala e
## difusor de ar-condicionado linear. Some nos gráficos baixos (graficos.json "detalhes").
func _ceiling_details() -> void:
	var mb := MeshBatch.new()
	var metal := Mats.surface({"p": "liso", "a": "#c9c9c4", "r": 0.35, "m": 0.75}, 1)
	var red := Mats.surface({"p": "liso", "a": "#b8322a", "r": 0.4}, 1)
	var white := Mats.surface({"p": "liso", "a": "#f1f0ea", "r": 0.55}, 1)
	var slot := Mats.surface({"p": "liso", "a": "#2a2c2e", "r": 0.7}, 1)
	var y := layout.height
	for letter: String in layout.rooms:
		var mn := Vector2i(9999, 9999)
		var mx := Vector2i(-1, -1)
		for z in layout.D:
			for x in layout.W:
				if layout.room_at_cell(x, z) == letter:
					mn = Vector2i(mini(mn.x, x), mini(mn.y, z))
					mx = Vector2i(maxi(mx.x, x), maxi(mx.y, z))
		if mx.x < 0:
			continue
		var w := float(mx.x - mn.x + 1)
		var d := float(mx.y - mn.y + 1)
		var nx := maxi(1, int(round(w / 3.0)))
		var nz := maxi(1, int(round(d / 3.0)))
		for i in nx:
			for j in nz:
				var p := Vector3(mn.x + w * (i + 0.5) / nx + 0.75, y, mn.y + d * (j + 0.5) / nz + 0.75)
				if layout.room_at(p) != letter:
					continue
				mb.cyl(Transform3D(Basis.IDENTITY, p - Vector3(0, 0.03, 0)), 0.035, 0.035, 0.03, metal, Color.WHITE, 10)
				mb.cyl(Transform3D(Basis.IDENTITY, p - Vector3(0, 0.07, 0)), 0.008, 0.008, 0.045, metal, Color.WHITE, 6)
				mb.cyl(Transform3D(Basis.IDENTITY, p - Vector3(0, 0.08, 0)), 0.006, 0.006, 0.012, red, Color.WHITE, 6)
				mb.cyl(Transform3D(Basis.IDENTITY, p - Vector3(0, 0.088, 0)), 0.022, 0.022, 0.004, metal, Color.WHITE, 10)
		var c := Vector3(mn.x + w * 0.5 - 0.9, y, mn.y + d * 0.5 + 0.6)
		if layout.room_at(c) == letter:
			mb.cyl(Transform3D(Basis.IDENTITY, c - Vector3(0, 0.025, 0)), 0.06, 0.055, 0.025, white, Color.WHITE, 14)
			mb.cyl(Transform3D(Basis.IDENTITY, c - Vector3(0, 0.03, 0)), 0.004, 0.004, 0.002, red, Color(1, 0.2, 0.1), 6)
		if w >= 4.0 and d >= 3.0:
			var a := Vector3(mn.x + 0.9, y - 0.01, mn.y + d * 0.5 - 1.2)
			mb.box(Transform3D(Basis.IDENTITY, a + Vector3(w * 0.25, 0, 0)), Vector3(w * 0.4, 0.02, 0.14), white)
			for k in 3:
				mb.box(Transform3D(Basis.IDENTITY, a + Vector3(w * 0.25, -0.011, -0.04 + k * 0.04)), Vector3(w * 0.39, 0.004, 0.018), slot)
	if mb.is_empty():
		return
	var mi := _mi(mb.commit(), "DetalhesTeto", true)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	set_meta("detalhes_node", mi)


func set_lights_on(on: bool) -> void:
	for l in lights:
		l.visible = on


var sky_mat: ProceduralSkyMaterial
var _quality: Dictionary = {}
var _lamp_k := 1.0
var _lamp_col := Color(1, 0.95, 0.88)


func _environment() -> void:
	sun = DirectionalLight3D.new()
	sun.name = "Sol"
	sun.rotation_degrees = Vector3(-38, -35, 0)
	sun.light_energy = 1.3
	sun.light_color = Color(1.0, 0.95, 0.86)
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = clampf(maxf(layout.W, layout.D) * 1.6, 40.0, 70.0)
	sun.shadow_normal_bias = 0.5
	sun.shadow_bias = 0.03
	sun.shadow_blur = 1.5
	sun.light_angular_distance = 0.6     # penumbra: sombra nítida perto do objeto e macia longe
	sun.light_volumetric_fog_energy = 1.4
	add_child(sun)
	env = Environment.new()
	var sky := Sky.new()
	sky_mat = ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.32, 0.52, 0.8)
	sky_mat.sky_horizon_color = Color(0.78, 0.84, 0.9)
	sky_mat.ground_horizon_color = Color(0.62, 0.64, 0.66)
	sky_mat.ground_bottom_color = Color(0.3, 0.31, 0.32)
	sky_mat.sun_angle_max = 20.0
	sky_mat.sun_curve = 0.12
	sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.55
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	# AgX: realces suaves e cores que não estouram (luz de janela, monitores, luminárias)
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.08
	env.tonemap_white = 6.0
	env.ssao_enabled = true
	env.ssao_radius = 0.65
	env.ssao_intensity = 1.35
	env.ssao_detail = 0.6
	env.ssao_light_affect = 0.15
	env.ssil_enabled = true
	env.ssil_radius = 4.0
	env.ssil_intensity = 0.9
	env.ssr_enabled = false
	env.ssr_max_steps = 48
	env.ssr_fade_in = 0.2
	env.ssr_fade_out = 2.5
	env.ssr_depth_tolerance = 0.25
	env.glow_enabled = true
	env.glow_intensity = 0.25
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 1.1
	env.fog_enabled = true
	env.fog_light_color = Color(0.72, 0.78, 0.85)
	env.fog_density = 0.0016
	env.fog_aerial_perspective = 0.6
	env.volumetric_fog_density = 0.0045
	env.volumetric_fog_albedo = Color(0.95, 0.93, 0.9)
	env.volumetric_fog_anisotropy = 0.55
	env.volumetric_fog_length = 32.0
	env.volumetric_fog_ambient_inject = 0.1
	env.volumetric_fog_sky_affect = 0.0
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.04
	env.adjustment_contrast = 1.04
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	for l in lights:
		l.set_meta("base_e", l.light_energy)
		l.set_meta("base_c", l.light_color)
	apply_quality(GraphicsQuality.current())


## Liga e desliga os efeitos do nível de qualidade (GraphicsQuality).
func apply_quality(q: Dictionary) -> void:
	_quality = q
	if env == null:
		return
	env.ssao_enabled = bool(q.get("ssao", true))
	env.ssil_enabled = bool(q.get("ssil", true))
	env.ssr_enabled = bool(q.get("ssr", false))
	env.glow_enabled = bool(q.get("glow", true))
	env.volumetric_fog_enabled = bool(q.get("volumetrico", false))
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if int(q.get("sombra", 4096)) >= 4096 else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = clampf(maxf(layout.W, layout.D) * float(q.get("sombra_dist", 1.6)), 24.0, 80.0)
	# luminárias com sombra só no ultra, e no máximo 8 (sombra de luz pontual custa caro)
	var n := 0
	for l in lights:
		var on := bool(q.get("sombra_luminarias", false)) and n < 8 and l is OmniLight3D
		l.shadow_enabled = on
		if on:
			l.shadow_bias = 0.08
			l.shadow_normal_bias = 1.0
			n += 1
	if has_meta("detalhes_node"):
		var dn: Node3D = get_meta("detalhes_node")
		if is_instance_valid(dn):
			dn.visible = bool(q.get("detalhes", true))


## Chave de luz do dia em `data/graficos.json` interpolada na hora t.
static func day_key(t: float) -> Dictionary:
	var keys: Array = DB.graphics.get("dia", [])
	if keys.is_empty():
		return {}
	t = fposmod(t, 24.0)
	var a: Dictionary = keys[0]
	var b: Dictionary = keys[-1]
	for i in keys.size() - 1:
		if t >= float(keys[i]["hora"]) and t <= float(keys[i + 1]["hora"]):
			a = keys[i]
			b = keys[i + 1]
			break
	var span := maxf(float(b["hora"]) - float(a["hora"]), 0.001)
	var k := smoothstep(0.0, 1.0, (t - float(a["hora"])) / span)
	var out := {}
	for key: String in a:
		if key == "hora":
			continue
		var va: Variant = a[key]
		if va is String:
			out[key] = DB.col(va).lerp(DB.col(b[key]), k)
		else:
			out[key] = lerpf(float(va), float(b[key]), k)
	return out


func set_daylight(t: float) -> void:
	## t em horas (0..24). Sol (altura, direção, cor e força), céu, ambiente, luminárias (força e
	## temperatura de cor) e as janelas da cidade seguem as chaves do dia em graficos.json: manhã
	## fria e clara, tarde dourada, fim de tarde alaranjado e noite azulada com a luz de dentro quente.
	var d := day_key(t)
	if d.is_empty():
		return
	var day := clampf(sin((t - 6.0) / 12.0 * PI), 0.0, 1.0)
	sun.light_energy = float(d["sol"])
	sun.visible = float(d["sol"]) > 0.01
	sun.light_color = d["sol_cor"]
	# o sol nasce a leste e se põe a oeste; baixo de manhã e no fim da tarde (sombra comprida)
	sun.rotation_degrees = Vector3(-6.0 - 52.0 * day, -95.0 + (t - 6.0) * 15.0, 0)
	if sky_mat != null:
		sky_mat.sky_top_color = d["ceu_topo"]
		sky_mat.sky_horizon_color = d["ceu_horizonte"]
		sky_mat.ground_horizon_color = (d["ceu_horizonte"] as Color).darkened(0.25)
		sky_mat.sun_angle_max = lerpf(30.0, 12.0, day)
	env.ambient_light_energy = float(d["ambiente"])
	env.background_energy_multiplier = float(d["ceu"])
	env.fog_light_color = (d["ceu_horizonte"] as Color).lerp(Color(0.72, 0.78, 0.85), 0.5)
	_lamp_k = float(d["luminaria"])
	_lamp_col = d["luminaria_cor"]
	for l in lights:
		if l.has_meta("base_e"):
			l.light_energy = float(l.get_meta("base_e")) * _lamp_k
			l.light_color = (l.get_meta("base_c") as Color).lerp(_lamp_col, 0.6)
	if reflection != null:
		reflection.intensity = 0.2 + 0.45 * day
	RenderingServer.global_shader_parameter_set("cv_night", float(d["cidade"]))


func _reflections() -> void:
	## Captura aproximada do salão, não espelho planar nem reflexo de pessoas.
	## Uma captura estática do cenário (seis faces só ao carregar) em vez de SSR
	## ou probes atualizados a cada frame. Móveis fora do volume usam o céu.
	if not layout.rooms.has("O"):
		return
	var mn := Vector2i(layout.W, layout.D)
	var mx := Vector2i(-1, -1)
	for z in layout.D:
		for x in layout.W:
			if layout.room_at_cell(x, z) == "O":
				mn = mn.min(Vector2i(x, z))
				mx = mx.max(Vector2i(x, z))
	if mx.x < 0:
		return
	reflection = ReflectionProbe.new()
	reflection.name = "ReflexoEstaticoSalao"
	reflection.position = Vector3((mn.x + mx.x + 1) * 0.5, layout.height * 0.5, (mn.y + mx.y + 1) * 0.5)
	reflection.size = Vector3(mx.x - mn.x + 1, layout.height, mx.y - mn.y + 1)
	reflection.box_projection = true
	reflection.cull_mask = 2
	reflection.enable_shadows = false
	reflection.ambient_mode = ReflectionProbe.AMBIENT_DISABLED
	reflection.update_mode = ReflectionProbe.UPDATE_ONCE
	reflection.intensity = 0.65
	add_child(reflection)


# ------------------------------------------------------------------ cidade lá fora

func _city() -> void:
	## Andar alto: lá embaixo uma cidade simples (quadras, ruas) e prédios vizinhos com janelas.
	var andar := int(layout.data.get("andar", 10))
	var drop := andar * 3.4 + 0.6
	var mb := MeshBatch.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 2024 + andar
	var ground := Mats.surface({"p": "asfalto", "a": "#4a4c50", "b": "#3c3e42", "s": 0.3})
	var block_m := Mats.surface({"p": "concreto", "a": "#9b968e", "b": "#837e76", "s": 0.4})
	mb.box(Transform3D(Basis.IDENTITY, Vector3(layout.W * 0.5, -drop - 0.5, layout.D * 0.5)), Vector3(900, 1, 900), ground)
	# o próprio prédio abaixo do andar
	mb.box(Transform3D(Basis.IDENTITY, Vector3(layout.W * 0.5, -drop * 0.5 - 0.6, layout.D * 0.5)), Vector3(layout.W + 0.4, drop, layout.D + 0.4), Mats.surface({"p": "concreto", "a": "#8e959c", "b": "#7a8188", "s": 0.4}))
	var win := Mats.surface({"p": "liso", "a": "#2c3a46", "r": 0.08, "m": 0.3})
	var win_lit := Mats.surface({"p": "liso", "a": "#d9c39a", "r": 0.3, "e": 0.8, "ec": "#ffd9a0"})
	var cx := layout.W * 0.5
	var cz := layout.D * 0.5
	for i in range(-6, 7):
		for j in range(-6, 7):
			if absi(i) <= 1 and absi(j) <= 1:
				continue
			var bx := cx + i * 38.0 + rng.randf_range(-6, 6)
			var bz := cz + j * 38.0 + rng.randf_range(-6, 6)
			var dist := Vector2(i, j).length()
			var bw := rng.randf_range(14, 26)
			var bd := rng.randf_range(14, 26)
			var bh := rng.randf_range(12, 70) * (1.0 if dist < 4 else 0.7)
			var y0 := -drop - 0.5
			mb.box(Transform3D(Basis.IDENTITY, Vector3(bx, y0 + bh * 0.5, bz)), Vector3(bw, bh, bd), block_m, _city_tint(rng))
			# faixas de janela por andar nas quatro faces
			var floors := int(bh / 3.4)
			for f in floors:
				var y := y0 + 1.6 + f * 3.4
				var m := win_lit if rng.randf() < 0.25 else win
				mb.box(Transform3D(Basis.IDENTITY, Vector3(bx, y, bz)), Vector3(bw + 0.05, 1.5, bd + 0.05), m)
			mb.box(Transform3D(Basis.IDENTITY, Vector3(bx, y0 + bh + 0.6, bz)), Vector3(bw * 0.4, 1.2, bd * 0.4), block_m, Color(0.8, 0.8, 0.8))
	var mi := _mi(mb.commit(), "Cidade")
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _city_tint(rng: RandomNumberGenerator) -> Color:
	var opts := [Color(1, 1, 1), Color(0.95, 0.9, 0.82), Color(0.82, 0.86, 0.9), Color(0.9, 0.82, 0.78), Color(0.75, 0.75, 0.78)]
	return opts[rng.randi() % opts.size()]
