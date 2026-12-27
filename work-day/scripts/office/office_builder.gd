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

var objects := OfficeObjects.new()
var layout: OfficeLayout
var ctx: Dictionary = {}
var lights: Array[Light3D] = []
var sun: DirectionalLight3D
var _bounce: DirectionalLight3D
var env: Environment
var reflection: ReflectionProbe
var _panels: Array[SpotLight3D] = []
var _window_lights: Array[SpotLight3D] = []
var _diffuser: ShaderMaterial
var _ceiling_lamps: MeshInstance3D
var _ceiling_trim: MeshInstance3D
var _overhead := false
var _pendants: MeshInstance3D
var _furniture_mesh: MeshInstance3D
var _shadow_mesh: MeshInstance3D
var _personal_mesh: MeshInstance3D
var _stations := {}
var _lights_on := true
var _shadow_focus := Vector3.INF
var _shadow_budget := 0
var _shadow_timer := 0.0
var _room_bounds: Dictionary = {}
var bathroom_doors: BathroomDoors
var cut_labels: Array[Label3D] = []   # placas presas a paredes que o recorte pode esconder
var floor_y := 0.0   # altura do piso do andar no mundo (sempre 0; a cidade fica embaixo)


func _process(dt: float) -> void:
	# A vista de planta esconde só as carcaças acima da cabeça, conservando
	# as fontes de luz. Nas vistas internas cada luminária volta ao lugar.
	var eye := get_viewport().get_camera_3d()
	if eye and _ceiling_lamps:
		var overhead := eye.global_position.y > floor_y + layout.height
		if overhead != _overhead:
			_overhead = overhead
			_ceiling_lamps.visible = not overhead
			if _ceiling_trim:
				_ceiling_trim.visible = not overhead and bool(_quality.get("detalhes", true))
			if _pendants:
				_pendants.visible = not overhead
			objects.set_overhead(overhead)
	if _lights_on and _shadow_budget > 0:
		_shadow_timer -= dt
		if _shadow_timer <= 0.0:
			_shadow_timer = 0.25
			_update_shadows()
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
	ctx["identity"] = DB._read("office_identity.json", {}).get(l.data.get("identidade", ""), {})
	_floors()
	_walls()
	_furniture()
	bathroom_doors = BathroomDoors.new()
	add_child(bathroom_doors)
	bathroom_doors.build(layout)
	Decor.build(self)
	_measure_rooms()
	_room_lights()
	_window_fill()
	_ceiling()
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
	var contacts := preload("res://scripts/office/floor_occlusion.gd").new()
	contacts.name = "Contato"
	add_child(contacts)
	var occlusion := contacts.bake(layout)
	var finishes := {}
	var mb := MeshBatch.new()
	for z in layout.D:
		var x := 0
		while x < layout.W:
			var r := layout.room_at_cell(x, z)
			var x1 := x
			while x1 + 1 < layout.W and layout.room_at_cell(x1 + 1, z) == r:
				x1 += 1
			var room: Dictionary = layout.rooms.get(r, {})
			var floor_id: String = room.get("piso", "carpete_escritorio")
			if not finishes.has(floor_id):
				var material: ShaderMaterial = Mats.surface(floor_id).duplicate()
				material.set_shader_parameter("floor_contact", occlusion)
				material.set_shader_parameter("floor_span", Vector2(layout.W, layout.D))
				finishes[floor_id] = material
			var mat: ShaderMaterial = finishes[floor_id]
			var w := float(x1 - x + 1)
			mb.box(Transform3D(Basis.IDENTITY, Vector3(x + w * 0.5, -0.03, z + 0.5)), Vector3(w, 0.06, 1.0), mat, Color.WHITE, true)
			x = x1 + 1
	preload("res://scripts/office/office_identity.gd").weave(mb, layout, ctx.identity, occlusion)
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
	var frame := Mats.surface("metal_grafite", 1)
	var dark_frame := Mats.surface("metal_preto", 1)
	var rodape := Mats.surface("rodape", 1)
	var glass := Mats.glass(Color(0.58, 0.76, 0.81), 0.13)
	var facade_glass := Mats.glass(Color(0.57, 0.74, 0.82), 0.16)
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
	gmb.box(Transform3D(Basis.IDENTITY, c3 + Vector3(0, 1.4, 0)), along * length + across * 0.026 + Vector3(0, 0.075, 0), Mats.glass(Color(0.92, 0.94, 0.95), 0.48))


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
	# Persianas de lâminas inclinadas. O vão entre elas deixa passar a luz
	# e conserva a vista de fora. O trilho e a régua inferior fecham o perfil.
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(mid)
	var inside := -1.0 if right == "" else 1.0
	var slat := Mats.surface("persiana_aluminio", 1)
	var tilt := Basis(along, 0.48 * inside * (1.0 if horiz else -1.0))
	var width := length / n - 0.079
	for k in n:
		var t := -length * 0.5 + length * (k + 0.5) / n
		var rail := c3 + along * t + across * (0.061 * inside) + Vector3.UP * (h - 0.318)
		mb.box(Transform3D(Basis.IDENTITY, rail), along * width + Vector3.UP * 0.052 + across * 0.082, frame)
		if rng.randf() >= 0.45:
			continue
		var count := roundi(rng.randf_range(0.4, 1.36) / 0.065)
		for j in count:
			var center := rail - Vector3.UP * (0.063 + 0.065 * j)
			mb.box(Transform3D(tilt, center), along * width + Vector3.UP * 0.007 + across * 0.074, slat)
		var drop := 0.065 * (count + 0.58)
		mb.box(Transform3D(Basis.IDENTITY, rail - Vector3.UP * drop), along * width + Vector3.UP * 0.022 + across * 0.068, slat)
		for side: float in [-0.34, 0.34]:
			var cord := rail + along * width * side - Vector3.UP * (drop * 0.5)
			mb.box(Transform3D(Basis.IDENTITY, cord), Vector3(0.009, drop, 0.009), slat)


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
		# Folhas de correr com roldanas e puxadores presos à própria folha.
		var panes := 2 if length > 1.5 else 1
		var width := (length - 0.08) / panes
		for k in panes:
			var sign_x := -1.0 if k == 0 else 1.0
			var rail := MeshBatch.new()
			var center := c3 + across * 0.058 + along * ((k - (panes - 1) * 0.5) * width)
			var pane := Vector3.UP * (DOOR_H * 0.5)
			rail.box(Transform3D(Basis.IDENTITY, pane), along * (width - 0.006) + across * 0.02 + Vector3.UP * (DOOR_H - 0.045), glass)
			rail.box(Transform3D(Basis.IDENTITY, pane - along * sign_x * (width * 0.5 - 0.09) + across * 0.032), Vector3(0.025, 0.76, 0.025), Mats.surface("inox", 1))
			for y: float in [0.04, DOOR_H - 0.04]:
				rail.box(Transform3D(Basis.IDENTITY, Vector3.UP * y), along * width + across * 0.032 + Vector3.UP * 0.045, frame)
			var glass_leaf := _mi(rail.commit(), "PortaVidro", true)
			glass_leaf.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			objects.passage(glass_leaf, center, c3, length, along * sign_x * (width - 0.06), 0.0)
		return
	# parede comum: verga acima da porta, batentes e folhas de madeira articuladas
	_solid_wall(mb, a, b, DOOR_H, h, d["left"], d["right"], Mats.surface("rodape", 1), false)
	for s: float in [-0.5, 0.5]:
		mb.box(Transform3D(Basis.IDENTITY, c3 + along * (length * s - 0.025 * signf(s)) + Vector3(0, DOOR_H * 0.5, 0)), along * 0.05 + across * (WALL_T + 0.03) + Vector3(0, DOOR_H, 0), batente)
	mb.box(Transform3D(Basis.IDENTITY, c3 + Vector3(0, DOOR_H + 0.025, 0)), along * length + across * (WALL_T + 0.03) + Vector3(0, 0.05, 0), batente)
	var n_leaves := 2 if length > 1.5 else 1
	var leaf := (length - 0.1) / n_leaves
	for k in n_leaves:
		var sgn := -1.0 if k == 0 else 1.0
		var hinge := c3 + along * (sgn * (length * 0.5 - 0.05))
		var axis := -along * sgn
		var swing := MeshBatch.new()
		var wood := Mats.surface("nogueira_movel", 1)
		var metal := Mats.surface("inox", 1)
		var center := axis * (leaf * 0.5) + Vector3.UP * (DOOR_H * 0.5)
		swing.box(Transform3D(Basis.IDENTITY, center), along * (leaf - 0.01) + across * 0.04 + Vector3.UP * (DOOR_H - 0.034), wood)
		for side: float in [-1.0, 1.0]:
			var latch := axis * (leaf - 0.085) + Vector3.UP * 1.03 + across * side * 0.04
			swing.box(Transform3D(Basis.IDENTITY, latch), along * 0.034 + across * 0.055 + Vector3.UP * 0.042, metal)
			swing.box(Transform3D(Basis.IDENTITY, latch - axis * 0.05 + across * side * 0.025), along * 0.134 + across * 0.018 + Vector3.UP * 0.02, metal)
		for y: float in [0.19, 1.0, 1.88]:
			swing.cyl(Transform3D(Basis.IDENTITY, Vector3.UP * y), 0.024, 0.024, 0.092, metal, Color.WHITE, 8)
		var door := _mi(swing.commit(), "PortaMadeira", true)
		objects.passage(door, hinge, c3, length, Vector3.ZERO, axis.signed_angle_to(across, Vector3.UP))


# ------------------------------------------------------------------ móveis

# A forma arredondada permanece na imagem. Para os mapas de sombra basta o
# contorno das peças, num lote opaco sem materiais PBR, teclas nem cabos.
class FurnitureBatch extends MeshBatch:
	var silhouette := MeshBatch.new()
	var matte := StandardMaterial3D.new()

	func box(xf: Transform3D, size: Vector3, mat: Material, col := Color.WHITE, skip_bottom := false) -> void:
		super.box(xf, size, mat, col, skip_bottom)
		if size.length_squared() > 0.01 and not (mat is ShaderMaterial and mat.shader == preload("res://assets/shaders/glass.gdshader")):
			silhouette.box(xf, size, matte)

	func rbox(xf: Transform3D, size: Vector3, r: float, mat: Material, col := Color.WHITE, seg := 2, skip_bottom := false) -> void:
		if minf(r, 0.49 * minf(size.x, minf(size.y, size.z))) < 0.002:
			box(xf, size, mat, col, skip_bottom)
			return
		super.rbox(xf, size, r, mat, col, seg, skip_bottom)
		if size.length_squared() > 0.01:
			silhouette.box(xf, size, matte)

	func cyl(xf: Transform3D, r0: float, r1: float, h: float, mat: Material, col := Color.WHITE, segs := 14, caps := true) -> void:
		super.cyl(xf, r0, r1, h, mat, col, segs, caps)
		if h >= 0.12 or maxf(r0, r1) >= 0.045:
			silhouette.cyl(xf, r0, r1, h, matte, Color.WHITE, 8, caps)

	func sphere(xf: Transform3D, radii: Vector3, mat: Material, col := Color.WHITE, rings := 8, segs := 14, y_from := -1.0, y_to := 1.0) -> void:
		super.sphere(xf, radii, mat, col, rings, segs, y_from, y_to)
		if radii.length_squared() > 0.01:
			silhouette.sphere(xf, radii, matte, Color.WHITE, 4, 8, y_from, y_to)

	func tube(points: PackedVector3Array, radii: PackedFloat32Array, mat: Material, col := Color.WHITE, segs := 10, cols := PackedColorArray()) -> void:
		super.tube(points, radii, mat, col, segs, cols)
		if points.size() >= 2 and points[0].distance_squared_to(points[-1]) > 0.06 and radii[radii.size() / 2] > 0.012:
			silhouette.tube(points, radii, matte, Color.WHITE, 3)


func _draw_station(desk: String) -> void:
	var entry: Dictionary = _stations[desk]
	var rng := RandomNumberGenerator.new()
	rng.state = entry.state
	entry.batch = MeshBatch.new()
	var c := {"f": entry.f, "mb": entry.batch, "rng": rng, "xf": entry.f.xf,
		"dual_monitor": entry.dual_monitor, "ctx": ctx}
	if entry.get("executive", false):
		DeskProps.executive(c, ctx.donos.get(desk, {}))
	elif ctx.donos.has(desk):
		DeskProps.draw(c, ctx.donos[desk], entry.baia)
	else:
		DeskProps.vacant(c, entry.baia)


func _personal_batch() -> ArrayMesh:
	var batch := MeshBatch.new()
	for station: Dictionary in _stations.values():
		batch.append_batch(station.batch)
	return batch.commit()


## Preserva objetos, peças móveis, monitores e alvos de todas as outras mesas.
func set_desk_owner(desk: String, owner_data: Dictionary) -> void:
	if not _stations.has(desk) or ctx.donos.get(desk, {}) == owner_data:
		return
	if owner_data.is_empty():
		ctx.donos.erase(desk)
	else:
		ctx.donos[desk] = owner_data
	var targets: Array = ctx.desk_targets
	for i in range(targets.size() - 1, -1, -1):
		if targets[i].desk == desk and targets[i].item != "":
			targets.remove_at(i)
	_draw_station(desk)
	_personal_mesh.mesh = _personal_batch()


## Revestimento acústico com lâminas de madeira sobre fundo de feltro,
## arremate metálico e friso de luz no lado de circulação.
func _column_finish(batch: MeshBatch, xf: Transform3D) -> void:
	var h := layout.height
	var timber := Mats.surface("ripado_madeira", 2)
	var frame := Mats.surface("metal_grafite", 2)
	var felt := Mats.surface("tecido_cadeira", 2)
	var glow := Mats.surface({"p":"liso", "a":"#ffcf90", "ec":"#ffcf90", "e":1.35}, 2)
	# Tampa do recorte da coluna que encobre a pessoa seguida.
	batch.box(xf.translated_local(Vector3(0, 0.65, 0)), Vector3(0.574, 0.02, 0.574), frame)
	# A tampa passa 3 mm acima da coluna para evitar faces coincidentes na vista aérea.
	for y: float in [0.07, h - 0.067]:
		batch.box(xf.translated_local(Vector3(0, y, 0)), Vector3(0.569, 0.14, 0.569), frame)
	for side in 4:
		var face := xf.rotated_local(Vector3.UP, side * PI * 0.5)
		batch.box(face.translated_local(Vector3(0, h * 0.5, 0.257)), Vector3(0.538, h - 0.28, 0.014), felt)
		for i in 8:
			var x := (i - 3.5) * 0.067
			var offset := Vector3(x, h * 0.5, 0.272)
			var color := Color.WHITE * (0.86 + (i % 3) * 0.07)
			batch.box(face.translated_local(offset), Vector3(0.046, h - 0.31, 0.026), timber, color)
		if side % 2 == 0:
			batch.box(face.translated_local(Vector3(0, h * 0.5, 0.268)), Vector3(0.012, h - 0.39, 0.006), glow)


func _furniture() -> void:
	var mb := FurnitureBatch.new()
	var overhead := MeshBatch.new()
	var mounted := MeshBatch.new()
	objects.setup(layout)
	ctx["objects"] = objects
	if ctx.has("desk_targets") and ctx.has("donos"):
		ctx["stations"] = _stations
	for i in layout.furniture.size():
		ctx["furniture_index"] = i
		var f: Dictionary = layout.furniture[i]
		var batch: MeshBatch = overhead if f.recipe == "luminaria_pendente" else mb
		Furniture.build(mounted if f.forma in Furniture.WALL_FORMS else batch, f, ctx)
		if f.recipe == "coluna":
			_column_finish(mb, f.xf)
	if not mounted.is_empty():
		_mi(mounted.commit(), "PecasDeParede", true)
	if not overhead.is_empty():
		_pendants = _mi(overhead.commit(), "Pendentes")
	ctx.erase("stations")
	if not _stations.is_empty():
		for desk: String in _stations:
			_draw_station(desk)
		_personal_mesh = _mi(_personal_batch(), "ObjetosPessoais")
		_personal_mesh.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	objects.attach(self, BUILDING, floor_y)
	ctx.erase("objects")
	ctx.erase("furniture_index")
	_furniture_mesh = _mi(mb.commit(), "Moveis")
	_furniture_mesh.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	if not mb.silhouette.is_empty():
		_shadow_mesh = _mi(mb.silhouette.commit(), "SombrasMoveis")
		_shadow_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		_shadow_mesh.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	# nome da empresa sobre o logo da recepção
	for f: Dictionary in layout.furniture:
		if f["forma"] == "logo_parede":
			var lbl := Label3D.new()
			lbl.text = str(ctx.get("empresa_nome", ""))
			lbl.font_size = 96
			var width := ThemeDB.fallback_font.get_string_size(lbl.text, HORIZONTAL_ALIGNMENT_LEFT, -1, lbl.font_size).x
			lbl.pixel_size = minf(0.0018, 2.16 / maxf(1.0, width))
			lbl.outline_size = 0
			lbl.modulate = Color(0.99, 0.91, 0.77)
			lbl.shaded = true
			lbl.double_sided = false
			var xf: Transform3D = f["xf"]
			lbl.transform = xf * Transform3D(Basis.IDENTITY, Vector3(0, 1.52, 0.05))
			add_child(lbl)
			cut_labels.append(lbl)


# ------------------------------------------------------------------ luz

# A mesma leitura da planta serve à iluminação, aos detectores e aos reflexos.
func _measure_rooms() -> void:
	for z in layout.D:
		for x in layout.W:
			var room := layout.room_at_cell(x, z)
			var cell := Rect2i(x, z, 1, 1)
			_room_bounds[room] = cell if not _room_bounds.has(room) else (_room_bounds[room] as Rect2i).merge(cell)


func _room_lights() -> void:
	var panels := MeshBatch.new()
	var housing := Mats.surface("painel_luminaria", 1)
	# Duplicata local: desligar as luzes de um andar não altera o cache do jogo.
	_diffuser = Mats.surface("difusor_luminaria", 1).duplicate()
	var step := 4.5
	for letter: String in layout.rooms:
		var r: Dictionary = layout.rooms[letter]
		var col := DB.col(r.get("luz", "#fff4e6"))
		if not _room_bounds.has(letter):
			continue
		var bounds: Rect2i = _room_bounds[letter]
		var mn := bounds.position
		var w := bounds.size.x
		var dpt := bounds.size.y
		var nx := maxi(1, int(round(w / step)))
		var nz := maxi(1, int(round(dpt / step)))
		for i in nx:
			for j in nz:
				var p := Vector3(mn.x + w * (i + 0.5) / nx, layout.height - 0.35, mn.y + dpt * (j + 0.5) / nz)
				if layout.room_at(p) != letter:
					continue
				# Uma fonte voltada para as mesas evita iluminar o piso de cima.
				# Cada sombra de spot ocupa apenas uma face no atlas.
				var l := SpotLight3D.new()
				l.rotation.x = -PI * 0.5
				l.position = p
				l.light_color = col
				l.light_energy = 1.7
				l.spot_range = step * 1.35
				l.spot_attenuation = 1.12
				l.spot_angle = 74.0
				l.spot_angle_attenuation = 0.8
				# O foco troca as fontes com sombra durante a partida. No Godot
				# 4.7.2, religar PCSS em geometria já associada à luz desequilibra
				# o contador de sombras suaves. Use o filtro PCF do nível gráfico.
				l.shadow_blur = 1.45
				l.light_volumetric_fog_energy = 0.15
				l.shadow_enabled = false
				l.shadow_bias = 0.045
				l.shadow_normal_bias = 0.65
				l.shadow_opacity = 0.78
				l.light_specular = 0.16
				add_child(l)
				lights.append(l)
				_panels.append(l)
				# A fonte de luz agora tem uma luminária visível, sem outra Light3D.
				# O recorte de parede também esconde os painéis à frente da câmera.
				var panel_p := Vector3(p.x, layout.height - 0.035, p.z)
				panels.box(Transform3D(Basis.IDENTITY, panel_p), Vector3(1.2, 0.065, 0.6), housing)
				panels.box(Transform3D(Basis.IDENTITY, panel_p - Vector3(0, 0.035, 0)), Vector3(1.12, 0.012, 0.52), _diffuser)
	_ceiling_lamps = _mi(panels.commit(), "PaineisDeLuz", true)
	_ceiling_lamps.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## A luz difusa do céu entra pelas fachadas mesmo quando o sol já está do outro
## lado do prédio. Cones largos, só na primeira faixa de mesas, sem atlas extra.
func _window_fill() -> void:
	for wall: Dictionary in layout.walls:
		if wall.kind != "fachada":
			continue
		var a: Vector2 = wall.a
		var b: Vector2 = wall.b
		var inward := Vector3.ZERO
		var mid := a.lerp(b, 0.5)
		if is_zero_approx(mid.x):
			inward = Vector3.RIGHT
		elif is_equal_approx(mid.x, layout.W):
			inward = Vector3.LEFT
		elif is_zero_approx(mid.y):
			inward = Vector3.BACK
		else:
			inward = Vector3.FORWARD
		var count := maxi(1, roundi(a.distance_to(b) / 6.0))
		for i in count:
			var at := a.lerp(b, (i + 0.5) / count)
			var light := SpotLight3D.new()
			light.position = Vector3(at.x, layout.height * 0.74, at.y) - inward * 1.3
			light.basis = Basis.looking_at(inward + Vector3.DOWN * 0.32)
			light.spot_range = 8.5
			light.spot_attenuation = 0.84
			light.spot_angle = 70.0
			light.spot_angle_attenuation = 0.84
			light.light_specular = 0.0
			light.light_volumetric_fog_energy = 0.0
			light.shadow_enabled = false
			_window_lights.append(light)
			add_child(light)


## Forro modular de uma face. Visível de baixo nas câmeras internas.
## A câmera de gestão vê a planta por cima sem precisar cortar cada módulo.
func _ceiling() -> void:
	var ceiling := MeshBatch.new()
	var panel := Mats.surface({"p": "reboco", "a": "#e4e4de", "r": 0.94, "v": 0.18})
	var track := Mats.surface({"p": "liso", "a": "#aeb3b4", "r": 0.54, "bump": 0})
	var y := layout.height
	var w := float(layout.W)
	var d := float(layout.D)
	ceiling.quad(Vector3(0, y, 0), Vector3(w, y, 0), Vector3(w, y, d), Vector3(0, y, d), Vector3.DOWN, track)
	for i in ceili(w / 1.2):
		for k in ceili(d / 0.6):
			var x0 := i * 1.2 + 0.007
			var z0 := k * 0.6 + 0.007
			var x1 := minf(w, (i + 1) * 1.2) - 0.007
			var z1 := minf(d, (k + 1) * 0.6) - 0.007
			var h := y - 0.004
			ceiling.quad(Vector3(x0, h, z0), Vector3(x1, h, z0), Vector3(x1, h, z1), Vector3(x0, h, z1), Vector3.DOWN, panel)
	_mi(ceiling.commit(), "Forro").cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# A laje permanece no mapa de sombra em todos os modos de câmera, inclusive
	# ao remover o forro para a vista da gestão. Só dois triângulos por face.
	var slab := MeshBatch.new()
	slab.box_at(Vector3(w * 0.5, y + 0.1, d * 0.5), Vector3(w, 0.2, d), StandardMaterial3D.new())
	_mi(slab.commit(), "LajeSuperior").cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY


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
		if not _room_bounds.has(letter):
			continue
		var bounds: Rect2i = _room_bounds[letter]
		var mn := bounds.position
		var w := float(bounds.size.x)
		var d := float(bounds.size.y)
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
	_ceiling_trim = _mi(mb.commit(), "DetalhesTeto", true)
	set_meta("detalhes_node", _ceiling_trim)
	_ceiling_trim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func set_lights_on(on: bool) -> void:
	_lights_on = on
	for l in lights:
		l.visible = on
	_update_diffuser()


func _update_diffuser() -> void:
	if _diffuser != null:
		_diffuser.set_shader_parameter("emission_strength", _lamp_k if _lights_on else 0.0)
		_diffuser.set_shader_parameter("emission_color", _lamp_col)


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
	sun.shadow_normal_bias = 0.32
	sun.shadow_bias = 0.018
	sun.shadow_blur = 1.15
	sun.light_angular_distance = 1.1     # penumbra: sombra nítida perto do objeto e macia longe
	sun.light_volumetric_fog_energy = 1.4
	add_child(sun)
	# Rebatimento largo na face oposta à janela. Sem um segundo mapa de sombra.
	_bounce = DirectionalLight3D.new()
	_bounce.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
	_bounce.light_specular = 0.08
	_bounce.light_volumetric_fog_energy = 0.0
	_bounce.shadow_enabled = false
	_bounce.rotation_degrees = Vector3(-22, -31, 0)
	add_child(_bounce)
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
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_sky_contribution = 0.34
	env.ambient_light_color = Color("dce6f2")
	env.ambient_light_energy = 0.55
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	# AgX: realces suaves e cores que não estouram (luz de janela, monitores, luminárias)
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.24
	env.tonemap_white = 6.0
	env.ssao_enabled = true
	env.ssao_radius = 0.57
	env.ssao_intensity = 3.1
	env.ssao_power = 1.65
	env.ssao_sharpness = 0.84
	env.ssao_detail = 0.84
	env.ssao_light_affect = 0.54
	env.ssil_enabled = true
	env.ssil_radius = 2.1
	env.ssil_intensity = 1.04
	env.ssr_enabled = false
	env.ssr_max_steps = 48
	env.ssr_fade_in = 0.2
	env.ssr_fade_out = 2.5
	env.ssr_depth_tolerance = 0.25
	env.glow_enabled = true
	env.glow_intensity = 0.24
	env.glow_bloom = 0.015
	env.glow_hdr_threshold = 1.45
	env.glow_hdr_luminance_cap = 2.6
	env.fog_enabled = true
	env.fog_light_color = Color(0.72, 0.78, 0.85)
	env.fog_density = 0.00095
	env.fog_aerial_perspective = 0.6
	env.volumetric_fog_density = 0.0045
	env.volumetric_fog_albedo = Color(0.95, 0.93, 0.9)
	env.volumetric_fog_anisotropy = 0.55
	env.volumetric_fog_length = 32.0
	env.volumetric_fog_ambient_inject = 0.1
	env.volumetric_fog_sky_affect = 0.0
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.06
	env.adjustment_contrast = 1.078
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
	env.ssr_max_steps = int(q.get("ssr_passos", 32))
	if reflection != null:
		reflection.visible = bool(q.get("reflexo_salao", true))
	if _shadow_mesh != null:
		var exact := bool(q.get("sombra_detalhada", false))
		_shadow_mesh.visible = not exact
		_furniture_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if exact else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if _personal_mesh:
			_personal_mesh.cast_shadow = _furniture_mesh.cast_shadow
	for light in _window_lights:
		light.visible = bool(q.get("luz_janelas", true))
	env.glow_enabled = bool(q.get("glow", true))
	env.volumetric_fog_enabled = bool(q.get("volumetrico", false))
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if int(q.get("sombra", 4096)) >= 4096 else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = clampf(maxf(layout.W, layout.D) * float(q.get("sombra_dist", 1.6)), 24.0, 80.0)
	_shadow_budget = clampi(int(q.get("limite_sombras_locais", 0)), 0, _panels.size()) if q.get("sombra_luminarias", false) else 0
	_update_shadows(true)
	if _ceiling_trim:
		_ceiling_trim.visible = not _overhead and bool(q.get("detalhes", true))


## Seleciona fontes próximas ao foco, com 1 m de histerese nas trocas de câmera.
func _update_shadows(force := false) -> void:
	var camera := get_viewport().get_camera_3d() if is_inside_tree() else null
	var focus := CameraRig.focus if CameraRig.cutaway_enabled or camera == null else camera.global_position
	if is_inside_tree():
		focus = to_local(focus)
	if not force and _shadow_focus.distance_squared_to(focus) < 1.0:
		return
	_shadow_focus = focus
	var nearest: Array[SpotLight3D] = []
	if _shadow_budget > 0:
		nearest = _panels.duplicate()
		nearest.sort_custom(func(a: SpotLight3D, b: SpotLight3D) -> bool:
			return a.position.distance_squared_to(focus) < b.position.distance_squared_to(focus))
		nearest.resize(_shadow_budget)
	for light in _panels:
		var active := nearest.has(light)
		if active != light.shadow_enabled:
			light.shadow_enabled = active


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
	sun.light_energy = float(d["sol"]) * 2.1
	sun.visible = float(d["sol"]) > 0.01
	sun.light_color = (d["sol_cor"] as Color).lerp(Color("ffdbad"), 0.54 * day)
	# o sol nasce a leste e se põe a oeste; baixo de manhã e no fim da tarde (sombra comprida)
	sun.rotation_degrees = Vector3(-5.0 - 13.0 * day, -104.0 + 208.0 * smoothstep(9.25, 15.6, t), 0)
	_bounce.light_color = (d["luminaria_cor"] as Color).lerp(Color("fff0d3"), 0.32)
	_bounce.light_energy = 0.13 + 0.26 * day
	for light in _window_lights:
		light.light_color = (d["ceu_horizonte"] as Color).lerp(Color("b0d7ff"), 0.55)
		light.light_energy = 2.20 * float(d["ceu"])
	if sky_mat != null:
		sky_mat.sky_top_color = d["ceu_topo"]
		sky_mat.sky_horizon_color = d["ceu_horizonte"]
		sky_mat.ground_horizon_color = (d["ceu_horizonte"] as Color).darkened(0.25)
		sky_mat.sun_angle_max = lerpf(12.0, 5.0, day)
	# Mais contraste nas mesas junto à janela e rebote azul no fim do dia.
	env.ambient_light_color = Color("cedbef").lerp(Color("dae7f5"), day)
	env.ambient_light_energy = float(d["ambiente"]) * lerpf(0.94, 0.84, day)
	env.background_energy_multiplier = float(d["ceu"])
	env.fog_light_color = (d["ceu_horizonte"] as Color).lerp(Color(0.72, 0.78, 0.85), 0.5)
	_lamp_k = float(d["luminaria"]) * lerpf(0.57, 1.0, day)
	_lamp_col = (d["luminaria_cor"] as Color).lerp(Color("ffdfba"), 0.42)
	_update_diffuser()
	for l in lights:
		if l.has_meta("base_e"):
			l.light_energy = float(l.get_meta("base_e")) * _lamp_k
			l.light_color = (l.get_meta("base_c") as Color).lerp(_lamp_col, 0.6)
	if reflection != null:
		reflection.intensity = 0.2 + 0.45 * day
	RenderingServer.global_shader_parameter_set("cv_night", float(d["cidade"]))


func _reflections() -> void:
	## Uma captura estática do salão complementa os reflexos em tela.
	if not _room_bounds.has("O"):
		return
	var bounds: Rect2i = _room_bounds["O"]
	var center := Vector2(bounds.position) + Vector2(bounds.size) * 0.5
	reflection = ReflectionProbe.new()
	reflection.name = "ReflexoEstaticoSalao"
	reflection.position = Vector3(center.x, layout.height * 0.5, center.y)
	reflection.size = Vector3(bounds.size.x, layout.height, bounds.size.y)
	reflection.box_projection = true
	reflection.cull_mask = 2
	reflection.enable_shadows = false
	reflection.ambient_mode = ReflectionProbe.AMBIENT_DISABLED
	reflection.update_mode = ReflectionProbe.UPDATE_ONCE
	reflection.intensity = 0.65
	reflection.visible = bool(_quality.get("reflexo_salao", true))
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
	var facade := ShaderMaterial.new()
	facade.shader = preload("res://assets/shaders/skyline.gdshader")
	facade.set_shader_parameter("street_y", -drop - 0.5)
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
			var bh := roundf(rng.randf_range(12, 78) * (1.0 if dist < 4 else 0.8) / 3.4) * 3.4
			var y0 := -drop - 0.5
			mb.box(Transform3D(Basis.IDENTITY, Vector3(bx, y0 + bh * 0.5, bz)), Vector3(bw, bh, bd), facade, _city_tint(rng), true)
			mb.box(Transform3D(Basis.IDENTITY, Vector3(bx, y0 + bh + 0.6, bz)), Vector3(bw * 0.4, 1.2, bd * 0.4), block_m, Color(0.8, 0.8, 0.8))
	var mi := _mi(mb.commit(), "Cidade")
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _city_tint(rng: RandomNumberGenerator) -> Color:
	var opts := [Color(1, 1, 1), Color(0.95, 0.9, 0.82), Color(0.82, 0.86, 0.9), Color(0.9, 0.82, 0.78), Color(0.75, 0.75, 0.78)]
	return opts[rng.randi() % opts.size()]
