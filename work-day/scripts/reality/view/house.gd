extends OfficeBuilder
## A casa do VIGIADOS em 3D, a partir da planta data/reality/casa.json. Herda do OfficeBuilder as
## chaves de luz do dia e o orçamento de sombras; paredes, luz, jardim, piscina, telão, espelhos e
## festa são próprios. Cada sala tem três malhas (piso, parede com recorte, móveis) numa camada de
## render da sua zona, para a luz de um cômodo não vazar pelas paredes.
##
## Uso: var h := House.new(); add_child(h); h.build(layout). Ver API no fim do arquivo.

const Props := preload("res://scripts/reality/view/house_props.gd")
const Architecture := preload("res://scripts/reality/view/house_architecture.gd")
const Plants := preload("res://scripts/reality/view/house_plants.gd")
const Mirrors := preload("res://scripts/reality/view/house_mirrors.gd")
const SunDeck := preload("res://scripts/reality/view/house_sundeck.gd")
const PoolReflection := preload("res://scripts/reality/view/house_pool_reflection.gd")
const Party := preload("res://scripts/reality/view/house_party.gd")
const Screen := preload("res://scripts/reality/view/house_screen.gd")
const HouseLight := preload("res://scripts/reality/view/house_light.gd")
const FONT := preload("res://assets/fonts/BarlowCondensed-ExtraBoldItalic.ttf")

## zona de luz por sala (bit da camada de render); salas vizinhas com parede ficam em zonas diferentes
const ZONA := {"S": 10, "K": 10, "J": 10, "H": 11, "M": 12, "D": 12, "A": 13, "W": 13, "X": 13, "V": 13,
	"B": 14, "L": 14, "C": 14, "E": 15, "G": 15, "F": 15, "P": 15, "R": 16}
const GRAMA_PERTO := 13.0       # metros; daí em diante o tufo tem folhas mais simples
const SEM_SOL := "ABLWCDVX"    # cômodos sem vidro para fora: laje e parede já barram o sol, o móvel só faz sombra das lâmpadas
const SO_LAMPADA := 1 << 24
const EXT_MASK := (1 << 15) | (1 << 16)
const ALL := 0xFFFFF
const OUT_Z := 18.0            # daqui para fora é varanda, jardim, piscina, festa e provas
const MURO := 4.0
const LAJE := 3.36
const SATURA := 0.96
const DIRETA := 0.84          # foco dos embutidos; o resto da luz deles sai espalhado e já vem na luz calculada
const EMBUTIDO := 7.0          # brilho do disco das luminárias de teto
## murais na parede norte da sala: tipo do shader e quatro cores
const MURAL := {
	"A": [0, "#f0b98c", "#dd6a42", "#fbe0b4", "#7a2f22"], "B": [1, "#1f4a38", "#3f8a55", "#a9c95a", "#12301f"],
	"L": [2, "#5a2452", "#7c3f73", "#e0b45a", "#3d1335"], "X": [3, "#6e1524", "#e4573d", "#f3e3c8", "#1a0a0e"],
	"H": [3, "#1f5f66", "#f2a33a", "#f3e3c8", "#123a40"], "V": [5, "#8fc4c9", "#f2b84b", "#f8efe0", "#e4573d"],
	"M": [4, "#e8e2d6", "#f25c3a", "#34363c", "#f2b84b"], "D": [5, "#f3ecdc", "#f2b84b", "#f8efe0", "#1f7a78"], "J": [5, "#cf6a48", "#8f3a2c", "#f3e3c8", "#f2b84b"],
	"F": [4, "#9a5f80", "#ff4f9a", "#ffb02e", "#29b6d8"], "R": [4, "#3d7c97", "#f2a33a", "#f3e3c8", "#e4573d"],
	"G": [4, "#f0e4cf", "#e4704a", "#f2b84b", "#1f7a78"], "P": [4, "#f0e4cf", "#1f9a8f", "#f2b84b", "#e4704a"]}
## luminárias de teto: passo em metros, energia, ângulo
const TETO := {"S": [3.7, 3.0, 66.0], "K": [3.6, 2.1, 72.0], "J": [4.2, 2.4, 66.0], "H": [4.4, 2.2, 66.0], "M": [4.0, 3.0, 72.0], "D": [4.0, 2.4, 72.0],
	"V": [4.0, 2.6, 72.0], "A": [3.6, 1.9, 74.0], "B": [3.6, 2.2, 74.0], "W": [3.4, 1.8, 72.0], "L": [3.6, 2.2, 70.0], "X": [3.6, 2.0, 68.0], "C": [5.0, 1.1, 62.0],
	"E": [4.4, 2.3, 68.0]}

## Fita de LED escondida atrás da moldura do forro; tools/reality/luz_exportar.gd leva cada uma para a luz calculada.
const SANCA := {"A": "#ffc890", "B": "#a8ffba", "L": "#ffd98a", "X": "#ff3040", "H": "#ffc890", "M": "#ffa070", "S": "#ffcb92", "C": "#ff3b63"}

var finishes := preload("res://scripts/reality/view/finishes.gd").new()
var mirrors: Node
var luz := HouseLight.new()             # luz que rebate, calculada antes
var party: Node3D
var screen: SubViewport
var hora := 12.0
var people := PackedVector3Array()
var _zone_nodes: Dictionary = {}
var _walls_mb: Dictionary = {}
var _furn_mb: Dictionary = {}
var _over_mb := MeshBatch.new()
var _leaf_mb := MeshBatch.new()
var _solid_mb := MeshBatch.new()
var _lamps: Array[Dictionary] = []      # {l, kind, room, e, c}
var _night_mats: Array[Array] = []      # [material, força]
var _shared: Dictionary = {}
var _joints: Dictionary = {}            # ponta de parede -> quantas chegam nela em cada direção
var _doors: Array[Dictionary] = []
var _low_only: Array[Node3D] = []       # forro, telhado, pérgola: somem na vista de cima
var _pool := Rect2()
var _water: ShaderMaterial
var pool_mirror: PoolReflection
var pool_gear := preload("res://scripts/reality/view/house_pool.gd").new()
var _swim := 0
var _sky: ShaderMaterial
var _cut := true
var _evento := "normal"
var _ev_f := 0.0
var _ev_lights: Array[SpotLight3D] = []
var _flames: Array[Dictionary] = []
var _night := 0.0
var _day := 1.0
var _probes: Array[ReflectionProbe] = []
var _probe_hour := -99.0
var _furn_nodes: Array[MeshInstance3D] = []
var _grass: Array[MultiMeshInstance3D] = []
const ERRO_SOMBRA := 0.012        # metros: o ponto do mapa de sombra das luminárias, com a borda macia por cima
const ERRO_VISTA := 0.05
var vista := {}                     # nome da peça -> triângulos que tapam a visão da câmera
var _so_sombra: Array = [null, null]   # materiais da malha que só faz sombra: uma face e duas faces
var _led: ShaderMaterial
var _time := 0.0
var _built := false
var housekeeping := preload("res://scripts/reality/view/house_life.gd").new()
var kinetics := preload("res://scripts/reality/view/house_actions.gd").new()


# ================================================================== montagem

func build(l: OfficeLayout, context := {}) -> void:
	layout = l
	add_child(finishes)
	ctx = context
	ctx["altura"] = l.height
	CameraRig.cutaway_enabled = true
	mirrors = Mirrors.new()
	mirrors.name = "Espelhos"
	add_child(mirrors)
	screen = Screen.new()
	var regras: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/reality/regras.json")) if FileAccess.file_exists("res://data/reality/regras.json") else null
	if regras is Dictionary:
		screen.programa = str(regras.get("programa", "VIGIADOS")).to_upper()
	add_child(screen)
	_measure_rooms()
	for letter: String in layout.rooms:
		_walls_mb[letter] = MeshBatch.new()
		_furn_mb[letter] = MeshBatch.new()
		_fino_mb[letter] = MeshBatch.new()
	for f: Dictionary in layout.furniture:   # a piscina abre um buraco no piso
		if f.recipe == "r_piscina":
			var s := Vector2(f.def.tam[0], f.def.tam[1])
			_pool = Rect2(Vector2(f.xf.origin.x, f.xf.origin.z) - s * 0.5, s)
	_environment()
	luz.load_all(layout.rows)
	luz.turn(true)
	_floors()
	_walls()
	_furniture()
	_decor()
	_room_lights()
	_ceiling()
	_garden()
	_surroundings()
	_cameras_mesh()
	_event_rig()
	_commit()
	housekeeping.build(self)
	_reflections()
	_built = true
	RenderingServer.global_shader_parameter_set("cv_cut_building", BUILDING)
	set_cutaway(true)
	apply_quality(GraphicsQuality.current())
	set_daylight(hora)


func _lay(room: String) -> int:
	return 1 << int(ZONA.get(room, 15))


func _is_ext(room: String) -> bool:
	return bool((layout.rooms.get(room, {}) as Dictionary).get("ext", false))


func _add(mesh: ArrayMesh, name_: String, layers_: int, cut := false, shadow := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = name_
	mi.mesh = mesh
	mi.set_instance_shader_parameter("reality_finish", 1.0)
	mi.layers = layers_
	if not shadow:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	if cut:
		mi.set_instance_shader_parameter("building_id", BUILDING)
		mi.set_instance_shader_parameter("base_y", 0.0)
	return mi


## Como o material entra no mapa de sombra: 0 não faz sombra (vidro), 1 sólido de uma face, 2 sólido de duas faces,
## 3 vazado ou que balança (a sombra precisa do material de verdade).
static func _tipo_de_sombra(m: Material) -> int:
	if m is StandardMaterial3D:
		var st := m as StandardMaterial3D
		if st.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
			return 3 if st.transparency != BaseMaterial3D.TRANSPARENCY_ALPHA else 0
		return 2 if st.cull_mode == BaseMaterial3D.CULL_DISABLED else 1
	if not m is ShaderMaterial or (m as ShaderMaterial).shader == null:
		return 3
	match (m as ShaderMaterial).shader.resource_path.get_file():
		"surface.gdshader":
			return 3 if int((m as ShaderMaterial).get_shader_parameter("pattern")) == 21 else 1
		"reality_rotulo.gdshader", "reality_tela.gdshader", "reality_espelho.gdshader":
			return 1
		"reality_fosco.gdshader", "reality_mural.gdshader", "reality_pano.gdshader":      # o recorte deles não vale na sombra
			return 2
		"reality_vidro.gdshader":
			return 0
	return 3


## Junta os pontos repetidos por cor e quina: a silhueta só quer a posição.
static func _juntar(arr: Array) -> Array:
	var st := SurfaceTool.new()
	st.create_from_arrays(arr)
	st.deindex()
	st.index()
	return st.commit_to_arrays()


## Um cômodo tem até 45 materiais, e cada um pedia o seu desenho em cada mapa de sombra (4 do sol, 4 das luminárias).
## A silhueta não tem cor: aqui ela vira uma malha só, sem textura, com níveis de detalhe. Mesma sombra, bem menos chamadas.
## Devolve o que falta calcular; a conta pesada roda em _calcular, fora da linha principal, e _colocar põe na cena.
func _peca(mb: MeshBatch, name_: String, letter: String, cut: bool) -> Dictionary:
	var liso := MeshBatch.new()
	var vazado := MeshBatch.new()
	var sup: Array = []
	for mat: Material in mb._surfs:
		var tipo := _tipo_de_sombra(mat)
		(vazado if tipo == 3 else liso)._surfs[mat] = mb._surfs[mat]
		var pano := tipo == 2 and mat is ShaderMaterial and (mat as ShaderMaterial).shader.resource_path.ends_with("pano.gdshader")
		sup.append([tipo, pano, mb._surfs[mat]])
	return {"nome": name_, "sala": letter, "cut": cut, "sup": sup, "liso": _em_partes(liso), "vazado": _em_partes(vazado)}


static func _em_partes(mb: MeshBatch) -> ImporterMesh:
	var im := ImporterMesh.new()
	for mat: Material in mb._surfs:
		var s: Dictionary = mb._surfs[mat]
		if s["i"].is_empty():
			continue
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = s["v"]
		arr[Mesh.ARRAY_NORMAL] = s["n"]
		arr[Mesh.ARRAY_COLOR] = s["c"]
		arr[Mesh.ARRAY_TEX_UV] = s["uv"]
		arr[Mesh.ARRAY_INDEX] = s["i"]
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, mat)
	return im


static func _calcular(i: int, pecas: Array) -> void:
	var d: Dictionary = pecas[i]
	if not d["cut"]:
		(d["liso"] as ImporterMesh).generate_lods(40.0, 0.0, [])
		if d.has("vazado"):
			(d["vazado"] as ImporterMesh).generate_lods(40.0, 0.0, [])
	if not d.has("sup"):
		return
	var pontos := [PackedVector3Array(), PackedVector3Array()]
	var indices := [PackedInt32Array(), PackedInt32Array()]
	var vista := PackedVector3Array()      # o que tapa a lente (sight.gd): móvel e parede simplificados, vidro inteiro
	for x: Array in d["sup"]:
		var tipo: int = x[0]
		var v: PackedVector3Array = x[2].v
		var idx: PackedInt32Array = (x[2].i as PackedInt32Array).duplicate()
		if tipo == 0:
			for q in idx:
				vista.append(v[q])
		if tipo != 1 and tipo != 2:
			continue
		if x[1]:
			v = v.duplicate()      # vivo e costura (marcados no alfa) somem dentro do pano ao longe: na sombra já vão recolhidos
			var cores: PackedColorArray = x[2].c
			var normais: PackedVector3Array = x[2].n
			for q in v.size():
				if absf(fposmod(cores[q].a * 16.0 + 0.02, 1.0) - 0.5) <= 0.25:
					v[q] -= normais[q] * 0.011
		var base: int = pontos[tipo - 1].size()
		pontos[tipo - 1].append_array(v)
		for q in idx.size():
			idx[q] += base
		indices[tipo - 1].append_array(idx)
	var sombra: Array = []
	for k in 2:
		if indices[k].is_empty():
			continue
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = pontos[k]
		arr[Mesh.ARRAY_INDEX] = indices[k]
		arr = _juntar(arr)
		# costura e chanfro menores que um ponto do mapa de sombra não mudam a silhueta
		var niveis := ImporterMesh.new()
		niveis.add_surface(Mesh.PRIMITIVE_TRIANGLES, arr)
		niveis.generate_lods(60.0, 0.0, [])
		var lods := {}
		var tapa: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		for l in niveis.get_surface_lod_count(0):
			var erro := niveis.get_surface_lod_size(0, l)
			var menos := niveis.get_surface_lod_indices(0, l)
			if erro <= ERRO_VISTA:
				tapa = menos
			if erro <= ERRO_SOMBRA:
				arr[Mesh.ARRAY_INDEX] = menos
			else:
				lods[erro] = menos
		var pv: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		for q in tapa:
			vista.append(pv[q])
		sombra.append([k, arr, lods])
	d["sombra"] = sombra
	d["vista"] = vista


func _colocar(d: Dictionary) -> void:
	var letter: String = d["sala"]
	var nome: String = d["nome"]
	var faz: Array[MeshInstance3D] = []
	if (d["liso"] as ImporterMesh).get_surface_count() > 0:
		_add((d["liso"] as ImporterMesh).get_mesh(), nome, _lay(letter), d["cut"], false)
	if (d["vazado"] as ImporterMesh).get_surface_count() > 0:
		faz.append(_add((d["vazado"] as ImporterMesh).get_mesh(), nome + "_vazado", _lay(letter), d["cut"]))
	vista[nome] = d["vista"]
	var malha := ArrayMesh.new()
	for x: Array in d["sombra"]:
		var k: int = x[0]
		if _so_sombra[k] == null:
			_so_sombra[k] = StandardMaterial3D.new()
			(_so_sombra[k] as StandardMaterial3D).cull_mode = BaseMaterial3D.CULL_BACK if k == 0 else BaseMaterial3D.CULL_DISABLED
		malha.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, x[1], [], x[2])
		malha.surface_set_material(malha.get_surface_count() - 1, _so_sombra[k])
	if malha.get_surface_count() > 0:
		var s := _add(malha, "Sombra" + nome, _lay(letter))
		s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		faz.append(s)
	if d["cut"]:
		return
	for mi in faz:
		mi.set_meta("ext", _is_ext(letter))
		if letter in SEM_SOL and mi.name.begins_with("Sombra"):
			mi.layers = SO_LAMPADA
		_furn_nodes.append(mi)


func _commit() -> void:
	var pecas: Array = []
	for letter: String in layout.rooms:
		if not (_walls_mb[letter] as MeshBatch).is_empty():
			pecas.append(_peca(_walls_mb[letter], "Paredes_" + letter, letter, true))
		if not (_furn_mb[letter] as MeshBatch).is_empty():
			pecas.append(_peca(_furn_mb[letter], "Moveis_" + letter, letter, false))
		if not (_fino_mb[letter] as MeshBatch).is_empty():
			pecas.append({"nome": "Miudezas_" + letter, "sala": letter, "cut": false, "liso": _em_partes(_fino_mb[letter])})
	WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(_calcular.bind(pecas), pecas.size(), -1, true, "malhas da casa"))
	for d: Dictionary in pecas:
		if d.has("sup"):
			_colocar(d)
		else:      # louça, frutas e frascos: só perto do cômodo
			var mi := _add((d["liso"] as ImporterMesh).get_mesh(), d["nome"], _lay(d["sala"]), false, false)
			mi.visibility_range_end = maxf(mi.get_aabb().size.length() * 0.5 + 8.0, 26.0 if _is_ext(d["sala"]) else 0.0)
	if not _over_mb.is_empty():
		_low_only.append(_add(_over_mb.commit(), "Pendentes", ALL & ~Mirrors.LAYER, false, false))
	_add(_leaf_mb.commit(), "Folhagem", EXT_MASK)
	_add(_solid_mb.commit(), "Panos", EXT_MASK)


var floor_contact: Texture2D


# ------------------------------------------------------------------ pisos

func _floors() -> void:
	var contacts := preload("res://scripts/office/floor_occlusion.gd").new()
	contacts.name = "Contato"
	add_child(contacts)
	var occ := contacts.bake(layout)
	floor_contact = occ
	for letter: String in layout.rooms:
		var room: Dictionary = layout.rooms[letter]
		var material: ShaderMaterial
		if letter == "G":
			material = _lawn(1.0)
			material.set_shader_parameter("contato", occ)
			material.set_shader_parameter("vao", Vector2(layout.W, layout.D))
		else:
			material = Mats.surface(room.get("piso", "taco_mel")).duplicate()
			material.set_shader_parameter("floor_contact", occ)
			if room.get("piso") is Dictionary and room.piso.get("p", "") == "ceramica":
				material.set_shader_parameter("map_params", Vector4.ZERO)
			material.set_shader_parameter("floor_span", Vector2(layout.W, layout.D))
			finishes.register(letter, false, material)
		var mb := MeshBatch.new()
		var rects: Array[Rect2] = []
		for z in layout.D:
			var x := 0
			while x < layout.W:
				if layout.room_at_cell(x, z) != letter:
					x += 1
					continue
				var x1 := x
				while x1 + 1 < layout.W and layout.room_at_cell(x1 + 1, z) == letter:
					x1 += 1
				rects.append(Rect2(x, z, x1 - x + 1, 1))
				x = x1 + 1
		if letter == "P" and _pool.has_area():
			var b := Rect2(_room_bounds[letter])
			rects = [Rect2(b.position, Vector2(b.size.x, _pool.position.y - b.position.y)),
				Rect2(b.position.x, _pool.end.y, b.size.x, b.end.y - _pool.end.y),
				Rect2(b.position.x, _pool.position.y, _pool.position.x - b.position.x, _pool.size.y),
				Rect2(_pool.end.x, _pool.position.y, b.end.x - _pool.end.x, _pool.size.y)]
		for r in rects:
			mb.quad(Vector3(r.position.x, 0, r.position.y), Vector3(r.end.x, 0, r.position.y), Vector3(r.end.x, 0, r.end.y), Vector3(r.position.x, 0, r.end.y), Vector3.UP, material)
		_add(mb.commit(), "Piso_" + letter, _lay(letter), false, false)
	# soleiras
	var sb := MeshBatch.new()
	for d: Dictionary in layout.doors:
		var a: Vector2 = d.a
		var b: Vector2 = d.b
		var mid := (a + b) * 0.5
		var horiz := absf(a.y - b.y) < 0.01
		sb.box(Transform3D(Basis.IDENTITY, Vector3(mid.x, 0.003, mid.y)), Vector3(absf(b.x - a.x), 0.012, WALL_T + 0.05) if horiz else Vector3(WALL_T + 0.05, 0.012, absf(b.y - a.y)), Mats.surface("marmore_travertino"))
	_add(sb.commit(), "Soleiras", ALL & ~Mirrors.LAYER, false, false)


func _lawn(faixas: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://assets/shaders/reality_grama.gdshader")
	m.set_shader_parameter("faixas", faixas)
	return m


# ------------------------------------------------------------------ paredes

func _side_mat(room: String, horiz: bool, side: int) -> Material:
	if room == "":
		return Mats.surface({"p": "reboco", "a": "#d9cdb8", "s": 0.6, "bump": 0.5}, 1)
	if horiz and side > 0 and MURAL.has(room):
		return mural(room)
	var spec: Variant = layout.rooms[room].get("parede", "tinta_areia")
	if not finishes.walls.has(room):
		var tile: bool = spec is Dictionary and spec.get("p", "") == "ceramica"
		var mat: ShaderMaterial
		if tile:
			mat = clean(spec, 1)
		elif spec is Dictionary:
			# tinta de parede de verdade é menos pura que a do catálogo, ainda mais quando o próprio rebote a tinge
			var d := (spec as Dictionary).duplicate()
			d["a"] = "#" + dull(DB.col(d.get("a", "#e9d3b0")), 0.38).to_html(false)
			mat = Mats.surface(d, 1)
		else:
			mat = Mats.surface(spec, 1)
		mat = mat.duplicate()
		finishes.walls[room] = mat
		finishes.register(room, true, mat)
	return finishes.walls[room]


static func dull(c: Color, k: float) -> Color:
	var g := c.r * 0.3 + c.g * 0.59 + c.b * 0.11
	return c.lerp(Color(g, g, g), k)


func mural(room: String) -> Material:
	var key := "mural_" + room
	if not _shared.has(key):
		var d: Array = MURAL[room]
		var m := ShaderMaterial.new()
		m.shader = preload("res://assets/shaders/reality_mural.gdshader")
		m.set_shader_parameter("tipo", d[0])
		for k in 4:
			m.set_shader_parameter("abcd"[k], dull(Color(str(d[k + 1])), 0.32))
		_shared[key] = m
	return _shared[key]


## Azulejo só com o desenho do shader, sem o mapa de placas grandes por cima.
func clean(spec: Dictionary, cut: int) -> Material:
	var key := "limpo%s%d" % [JSON.stringify(spec), cut]
	if not _shared.has(key):
		var m: ShaderMaterial = Mats.surface(spec, cut).duplicate()
		m.set_shader_parameter("map_params", Vector4.ZERO)
		_shared[key] = m
	return _shared[key]


func shared(key: String, mat: Material) -> Material:
	if not _shared.has(key):
		_shared[key] = mat
	return _shared[key]


func _target(room: String, other: String) -> MeshBatch:
	return _walls_mb[room if room != "" else other]


## Meia parede de cada lado, na malha da sala que a enxerga.
func _wall(a: Vector2, b: Vector2, y0: float, y1: float, left: String, right: String, ends := true) -> void:
	var horiz := absf(a.y - b.y) < 0.01
	var ea := _corner(a, horiz) if ends else 0.0
	var eb := _corner(b, horiz) if ends else 0.0
	var dir := (b - a).normalized()
	var length := a.distance_to(b) + ea + eb
	var mid := (a + b) * 0.5 + dir * (eb - ea) * 0.5
	var along := Vector3.RIGHT if horiz else Vector3.BACK
	var across := Vector3.BACK if horiz else Vector3.RIGHT
	for side: int in [-1, 1]:
		var room := left if side < 0 else right
		var mb := _target(room, right if side < 0 else left)
		var o := Vector3(mid.x, (y0 + y1) * 0.5, mid.y) + across * (WALL_T * 0.25 * side)
		mb.box(Transform3D(Basis.IDENTITY, o), along * length + Vector3.UP * (y1 - y0) + across * (WALL_T * 0.5), _side_mat(room, horiz, side))
		if y0 < 0.01:
			# tampa do recorte: a parede cortada parece maciça vista de cima
			mb.box(Transform3D(Basis.IDENTITY, Vector3(o.x, 1.035, o.z)), along * (length - 0.004) + Vector3.UP * 0.02 + across * (WALL_T * 0.5 - 0.002), Mats.surface({"p": "liso", "a": "#efe2cc", "r": 0.7, "bump": 0, "v": 0.2}, 1))
			if room != "" and not _is_ext(room):
				mb.box(Transform3D(Basis.IDENTITY, Vector3(o.x, 0.055, o.z) + across * (0.013 * side)), along * (length - 0.002) + Vector3.UP * 0.11 + across * (WALL_T * 0.5), Mats.surface("rodape", 1))


## Quanto a parede passa da ponta. Só na quina: onde ela continua reta ou encosta no meio de outra, duas faces
## no mesmo plano piscavam uma por cima da outra.
func _corner(p: Vector2, horiz: bool) -> float:
	if _joints.is_empty():
		for w: Dictionary in layout.walls:
			if w.kind == "vidro":
				continue
			var h := absf((w.a as Vector2).y - (w.b as Vector2).y) < 0.01
			for q: Vector2 in [w.a, w.b]:
				var k := Vector3i(roundi(q.x * 100.0), roundi(q.y * 100.0), int(h))
				_joints[k] = int(_joints.get(k, 0)) + 1
	var at := Vector3i(roundi(p.x * 100.0), roundi(p.y * 100.0), int(horiz))
	if int(_joints.get(at, 0)) > 1 or int(_joints.get(Vector3i(at.x, at.y, 1 - at.z), 0)) > 1:
		return 0.0
	return WALL_T * 0.5 - 0.003


func _walls() -> void:
	var branco := Mats.surface({"p": "reboco", "a": "#f3e8d6", "s": 0.6, "bump": 0.3}, 1)
	for w: Dictionary in layout.walls:
		var a: Vector2 = w.a
		var b: Vector2 = w.b
		var l: String = w.left
		var r: String = w.right
		var el := l == "" or _is_ext(l)
		var er := r == "" or _is_ext(r)
		var top := layout.height
		if el and er:
			top = MURO if l == "" or r == "" else 3.2
		if w.kind == "vidro":
			_glass(a, b, l, r)
		else:
			_wall(a, b, 0.0, top, l, r)
		_top(a, b, l, r, el, er, top, branco)
	for d: Dictionary in layout.doors:
		_doorway(d, branco)


## Platibanda da casa e pingadeira do muro.
func _top(a: Vector2, b: Vector2, l: String, r: String, el: bool, er: bool, top: float, mat: Material) -> void:
	var horiz := absf(a.y - b.y) < 0.01
	var along := Vector3.RIGHT if horiz else Vector3.BACK
	var across := Vector3.BACK if horiz else Vector3.RIGHT
	var c := Vector3((a.x + b.x) * 0.5, 0, (a.y + b.y) * 0.5)
	var length := a.distance_to(b) + 0.2
	if el and er:
		var room := l if l != "" else r
		_target(room, r).box(Transform3D(Basis.IDENTITY, c + Vector3.UP * (top + 0.03)), along * length + Vector3.UP * 0.06 + across * 0.22, Mats.surface("marmore_travertino", 1))
	elif el or er:
		var out := l if el else r
		var dir := across * (-1.0 if el else 1.0)
		var room := out if out != "" else (r if el else l)
		var mb := _target(room, room)
		mb.box(Transform3D(Basis.IDENTITY, c + Vector3.UP * ((3.0 + LAJE) * 0.5) + dir * 0.03), along * length + Vector3.UP * (LAJE - 3.0) + across * 0.2, mat)
		mb.box(Transform3D(Basis.IDENTITY, c + Vector3.UP * (LAJE + 0.02) + dir * 0.04), along * (length + 0.04) + Vector3.UP * 0.04 + across * 0.28, Mats.surface("metal_grafite", 1))


func _glass(a: Vector2, b: Vector2, l: String, r: String) -> void:
	var horiz := absf(a.y - b.y) < 0.01
	var along := Vector3.RIGHT if horiz else Vector3.BACK
	var across := Vector3.BACK if horiz else Vector3.RIGHT
	var c := Vector3((a.x + b.x) * 0.5, 0, (a.y + b.y) * 0.5)
	var length := a.distance_to(b)
	var h := layout.height
	var frame := Mats.surface("metal_preto", 1)
	var junta := Mats.surface("metal_grafite", 1)
	var mb: MeshBatch = _walls_mb[r if r != "" else l]
	var peitoril := 0.0
	if "K" in [l, r]:   # atrás da bancada: mureta até a altura da pia
		peitoril = 0.95
		_wall(a, b, 0.0, peitoril, l, r, true)
		mb.rbox(Transform3D(Basis.IDENTITY, c + Vector3.UP * (peitoril + 0.012)), along * (length + 0.04) + across * (WALL_T + 0.05) + Vector3.UP * 0.026, 0.006, Mats.surface("marmore_travertino", 1), Color.WHITE, 1)
	var gmb := MeshBatch.new()
	gmb.box(Transform3D(Basis.IDENTITY, c + Vector3.UP * ((h + peitoril) * 0.5)), along * length + across * 0.016 + Vector3.UP * (h - peitoril), Mats.glass(Color(0.74, 0.86, 0.86), 0.07))
	_add(gmb.commit(), "Vidro", _lay(l) | _lay(r), true, false)
	# perfil em degrau: quadro fundo, baguete e borracha encostada no vidro
	for y: float in [peitoril + 0.03, h - 0.03]:
		mb.rbox(Transform3D(Basis.IDENTITY, c + Vector3.UP * y), along * (length + 0.04) + across * 0.10 + Vector3.UP * 0.06, 0.005, frame, Color.WHITE, 1)
		mb.box(Transform3D(Basis.IDENTITY, c + Vector3.UP * (y + (0.038 if y < 2.0 else -0.038))), along * length + across * 0.046 + Vector3.UP * 0.018, junta)
	var n := maxi(1, roundi(length / 1.5))
	for k in n + 1:
		var o := c + along * (length * (float(k) / n - 0.5)) + Vector3.UP * ((h + peitoril) * 0.5)
		mb.rbox(Transform3D(Basis.IDENTITY, o), along * 0.042 + across * 0.10 + Vector3.UP * (h - peitoril), 0.005, frame, Color.WHITE, 1)
		mb.box(Transform3D(Basis.IDENTITY, o), along * 0.066 + across * 0.046 + Vector3.UP * (h - peitoril), junta)


func _door_def(d: Dictionary) -> Dictionary:
	## Recupera a definição da porta em casa.json (o OfficeLayout não guarda chaves extras).
	for dd: Dictionary in layout.data.get("portas", []):
		var c := Vector2(dd.c[0], dd.c[1])
		var n := maxf(1.0, float(dd.get("larg", 1)))
		var m := c
		match str(dd.lado):
			"n": m = c + Vector2(n * 0.5, 0)
			"s": m = c + Vector2(n * 0.5, 1)
			"o": m = c + Vector2(0, n * 0.5)
			"l": m = c + Vector2(1, n * 0.5)
		if m.distance_to((d.a + d.b) * 0.5) < 0.1:
			return dd
	return {}


func _doorway(d: Dictionary, branco: Material) -> void:
	var a: Vector2 = d.a
	var b: Vector2 = d.b
	var l: String = d.left
	var r: String = d.right
	var horiz := absf(a.y - b.y) < 0.01
	var along := Vector3.RIGHT if horiz else Vector3.BACK
	var across := Vector3.BACK if horiz else Vector3.RIGHT
	var c := Vector3((a.x + b.x) * 0.5, 0, (a.y + b.y) * 0.5)
	var length := a.distance_to(b)
	var def := _door_def(d)
	var vao := bool(def.get("vao", false))
	var el := l == "" or _is_ext(l)
	var er := r == "" or _is_ext(r)
	var top := layout.height
	if el and er and not d.entrada:
		top = MURO if l == "" or r == "" else 3.2
	var dh := 2.45 if vao else DOOR_H
	var mb: MeshBatch = _walls_mb[r if r != "" else l]
	var trim: Material = Mats.surface("mesa_carvalho", 1) if vao else Mats.surface("batente", 1)
	var glass_door: bool = d.kind == "vidro"
	if glass_door:
		dh = 2.3
		trim = Mats.surface("metal_preto", 1)
		var gmb := MeshBatch.new()
		gmb.box(Transform3D(Basis.IDENTITY, c + Vector3.UP * ((dh + top) * 0.5)), along * length + across * 0.016 + Vector3.UP * (top - dh), Mats.glass(Color(0.74, 0.86, 0.86), 0.07))
		_add(gmb.commit(), "VidroPorta", _lay(l) | _lay(r), true, false)
	else:
		_wall(a, b, dh, top, l, r, false)
	_top(a, b, l, r, el, er, top, branco)
	for s: float in [-1, 1]:
		mb.rbox(Transform3D(Basis.IDENTITY, c + along * s * (length * 0.5 - 0.03) + Vector3.UP * dh * 0.5), along * 0.06 + across * (WALL_T + 0.02) + Vector3.UP * dh, 0.004, trim, Color.WHITE, 1)
	mb.rbox(Transform3D(Basis.IDENTITY, c + Vector3.UP * (dh + 0.0)), along * length + across * (WALL_T + 0.02) + Vector3.UP * 0.07, 0.004, trim, Color.WHITE, 1)
	if not glass_door:      # guarnição: régua larga e filete, dos dois lados do vão
		for f: float in [-1, 1]:
			for q: Array in [[0.075, 0.016, 0.0], [0.022, 0.026, 0.030]]:
				var esp := across * (f * (WALL_T * 0.5 + float(q[1]) * 0.5))
				for s: float in [-1, 1]:
					mb.rbox(Transform3D(Basis.IDENTITY, c + along * s * (length * 0.5 + 0.0275 + float(q[2])) + Vector3.UP * (dh + 0.065) * 0.5 + esp), along * float(q[0]) + across * float(q[1]) + Vector3.UP * (dh + 0.065), 0.005, trim, Color.WHITE, 1)
				mb.rbox(Transform3D(Basis.IDENTITY, c + Vector3.UP * (dh + 0.0275 + float(q[2]) + 0.03) + esp), along * (length + 0.13) + across * float(q[1]) + Vector3.UP * float(q[0]), 0.005, trim, Color.WHITE, 1)
	if vao:
		mb.box(Transform3D(Basis.IDENTITY, c + Vector3.UP * (dh - 0.04)), along * (length - 0.14) + across * 0.03 + Vector3.UP * 0.014, Props._glow("#ffb466", 2.2, 1))
		return
	var n := 2 if length > 1.5 else 1
	var w := (length - 0.12) / n
	for k in n:
		var sg := -1.0 if k == 0 else 1.0
		var leaf := MeshBatch.new()
		var node: MeshInstance3D
		if glass_door:
			leaf.box(Transform3D(Basis.IDENTITY, Vector3.UP * dh * 0.5), along * w + across * 0.014 + Vector3.UP * (dh - 0.06), Mats.glass(Color(0.74, 0.86, 0.86), 0.08))
			for y: float in [0.06, dh - 0.065]:
				leaf.rbox(Transform3D(Basis.IDENTITY, Vector3.UP * y), along * w + across * 0.040 + Vector3.UP * 0.075, 0.006, trim, Color.WHITE, 1)
			for s: float in [-1, 1]:
				leaf.rbox(Transform3D(Basis.IDENTITY, along * s * (w * 0.5 - 0.025) + Vector3.UP * dh * 0.5), along * 0.05 + across * 0.040 + Vector3.UP * (dh - 0.08), 0.006, trim, Color.WHITE, 1)
				# puxador de barra dos dois lados do vidro
				var o := along * (-sg) * (w * 0.5 - 0.025) + across * s * 0.052
				leaf.tube(PackedVector3Array([o + Vector3.UP * 0.86, o + Vector3.UP * 1.30]), PackedFloat32Array([0.010, 0.010]), Mats.surface("inox", 1), Color.WHITE, 10)
				for y: float in [0.92, 1.24]:
					leaf.tube(PackedVector3Array([o + Vector3.UP * y, o + Vector3.UP * y - across * s * 0.034]), PackedFloat32Array([0.007, 0.007]), Mats.surface("inox", 1), Color.WHITE, 8)
			node = _add(leaf.commit(), "FolhaVidro", _lay(l) | _lay(r), true, false)
			node.position = c + across * 0.07 + along * ((k - (n - 1) * 0.5) * w)
			_doors.append({"n": node, "p0": node.position, "slide": along * sg * (w - 0.05), "giro": 0.0, "mid": c, "raio": length * 0.5 + 0.9, "f": 1.0, "padrao": 1.0})
		else:
			var axis := along * sg * -1.0
			var cor := "#cf5440" if d.entrada else str({"A": "#cf6a4e", "B": "#35664b", "W": "#2a6c74", "L": "#b58c3e", "X": "#842a36", "C": "#ac3f62"}.get(l, "#ece2ce"))
			var mat := Mats.surface({"p": "liso", "a": cor, "r": 0.34, "bump": 0, "v": 0.2}, 1)
			_leaf(leaf, axis, across, w, dh, mat, d.entrada)
			node = _add(leaf.commit(), "FolhaPorta", ALL & ~Mirrors.LAYER, true)
			node.position = c + along * sg * (length * 0.5 - 0.06)
			var into := -1.0 if (l in "ABWLXCDV" and l != "") else 1.0   # abre para dentro do cômodo
			if d.entrada:
				into = -1.0
			var ang := axis.signed_angle_to(across * into, Vector3.UP) * 0.92
			_doors.append({"n": node, "p0": node.position, "slide": Vector3.ZERO, "giro": ang, "mid": c, "raio": 1.35, "f": 0.0, "padrao": 0.0 if d.entrada else 1.0, "mao": axis * (w - 0.10) + Vector3.UP * 1.05})


# ------------------------------------------------------------------ móveis

func _furniture() -> void:
	var sinks := {"altura": layout.height}
	for i in layout.furniture.size():
		var f: Dictionary = layout.furniture[i]
		var room := layout.room_at(f.xf.origin)
		if not _furn_mb.has(room):
			room = "G"
		var rng := RandomNumberGenerator.new()
		rng.seed = hash("%s|%.2f|%.2f" % [f.forma, f.xf.origin.x, f.xf.origin.z])
		var c := {"mb": _furn_mb[room], "fino": _fino_mb[room], "wall": _walls_mb[room], "over": _over_mb, "leaf": _leaf_mb, "leaf_solid": _solid_mb,
			"f": f, "xf": f.xf, "rng": rng, "h": layout.height, "ctx": sinks, "casa": self, "room": room, "p": layout.data.moveis[i]}
		_cur_room = room
		Architecture.dress(c)
		if not Props.draw(c):
			Furniture.build(_walls_mb[room] if f.forma in Furniture.WALL_FORMS else _furn_mb[room], f, sinks)

var _cur_room := "S"
var _fino_mb: Dictionary = {}


# ------- chamados por house_props -------

func lamp(p: Vector3, col: Color, e: float, range_: float, kind: String) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = p
	l.omni_range = range_
	l.omni_attenuation = 1.3
	l.light_specular = 0.25
	_register(l, col, e, kind)
	return l


func spot(p: Vector3, col: Color, e: float, range_: float, ang: float, kind: String, alvo := Vector3.INF) -> SpotLight3D:
	var l := SpotLight3D.new()
	l.spot_range = range_
	l.spot_angle = ang
	l.spot_attenuation = 0.9
	l.spot_angle_attenuation = 0.8
	l.light_specular = 0.3
	_register(l, col, e, kind)
	l.position = p
	if alvo == Vector3.INF:
		l.rotation.x = -PI * 0.5
	else:
		l.look_at_from_position(p, alvo, Vector3.UP)
	return l


## A câmera de TV compensa a lâmpada quente: o branco da casa sai quase branco, só um pouco dourado.
static func balanced(c: Color) -> Color:
	return c.lerp(Color("#fff4e8"), 0.86)


func _register(l: Light3D, col: Color, e: float, kind: String) -> void:
	l.light_color = col
	l.light_energy = e
	l.shadow_enabled = false
	l.light_volumetric_fog_energy = 0.3
	l.light_cull_mask = 1 | (_lay(_cur_room) if kind != "flood" else ALL)
	add_child(l)
	_lamps.append({"l": l, "kind": kind, "room": _cur_room, "e": e, "c": col})
	lights.append(l)


func night_glow(hex: String, e: float) -> Material:
	var key := "ng%s%.1f" % [hex, e]
	if not _shared.has(key):
		var m: ShaderMaterial = Mats.surface({"p": "liso", "a": "#d8d2c4", "ec": hex, "e": e, "r": 0.4, "bump": 0, "v": 0}).duplicate()
		_shared[key] = m
		_night_mats.append([m, e])
	return _shared[key]


func mirror(xf: Transform3D, size: Vector2) -> void:
	mirrors.add(self, xf, size, _room_box(xf.origin + xf.basis.z * 0.4))


## Caixa e cores do cômodo onde o ponto está: o espelho desenha esse volume quando não há câmera planar.
func _room_box(p: Vector3) -> Dictionary:
	var letra := layout.room_at(p)
	var a := Vector2(INF, INF)
	var b := -a
	for z in layout.rows.size():
		var linha: String = layout.rows[z]
		for x in linha.length():
			if linha[x] == letra:
				a = a.min(Vector2(x, z))
				b = b.max(Vector2(x + 1, z + 1))
	var r: Dictionary = layout.rooms.get(letra, {})
	var cor := func(k: String, senao: String) -> Color:
		return Color(str(Mats._resolve(r.get(k, senao)).get("a", senao)))
	return {"min": Vector3(a.x, 0.0, a.y), "max": Vector3(b.x, layout.height, b.y), "piso": cor.call("piso", "#8a7a68"), "parede": cor.call("parede", "#d8ccb8")}


func neon(xf: Transform3D, texto: String, cor: String, tam: float, cut := true) -> void:
	if texto == "":
		return
	var t := TextMesh.new()
	t.text = texto
	t.font = FONT
	t.font_size = 64
	t.pixel_size = tam / 46.0
	t.depth = 0.035
	t.curve_step = 1.0
	t.material = Props._glow(cor, 1.7, 1 if cut else 0)
	var mi := MeshInstance3D.new()
	mi.mesh = t
	mi.transform = xf
	mi.layers = _lay(_cur_room)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	if cut:
		mi.set_instance_shader_parameter("building_id", BUILDING)
	lamp(xf * Vector3(0, -0.1, 0.55), Color(cor), 0.8, 3.0, "neon")


func eye(xf: Transform3D, r: float, c1: String, c2: String) -> void:
	## O olho do programa em tubo de neon.
	var mb := MeshBatch.new()
	var tubo := func(pts: Array, raio: float, cor: String) -> void:
		var pv := PackedVector3Array()
		var rr := PackedFloat32Array()
		for p: Vector2 in pts:
			pv.append(xf * Vector3(p.x * r, p.y * r, 0))
			rr.append(raio)
		mb.tube(pv, rr, Props._glow(cor, 3.0, 1), Color.WHITE, 8)
	for sg: float in [-1, 1]:
		var arco := []
		for k in 25:
			var t := k / 12.0 - 1.0
			arco.append(Vector2(t * 1.6, sg * 0.85 * (1.0 - t * t)))
		tubo.call(arco, 0.024, c1)
	for q: Array in [[0.52, c2], [0.24, c1]]:
		var anel := []
		for k in 33:
			anel.append(Vector2(cos(TAU * k / 32.0), sin(TAU * k / 32.0)) * float(q[0]))
		tubo.call(anel, 0.02, q[1])
	_add(mb.commit(), "Olho", _lay(_cur_room), true, false)


func big_screen(xf: Transform3D, size: Vector2) -> void:
	var m := ShaderMaterial.new()
	m.shader = preload("res://assets/shaders/reality_tela.gdshader")
	m.set_shader_parameter("imagem", screen.get_texture())
	_quad(xf, size, m, "Telao")
	lamp(xf * Vector3(0, -0.3, 0.9), Color("#ffb08a"), 0.8, 4.5, "neon")


func tv(xf: Transform3D, size: Vector2) -> void:
	var m := ShaderMaterial.new()
	m.shader = preload("res://assets/shaders/reality_tela.gdshader")
	m.set_shader_parameter("imagem", screen.get_texture())
	m.set_shader_parameter("leds", Vector2(900, 500))
	_quad(xf, size, m, "TV")


func led_wall(xf: Transform3D, size: Vector2) -> void:
	_led = ShaderMaterial.new()
	_led.shader = preload("res://assets/shaders/reality_tela.gdshader")
	_led.set_shader_parameter("imagem_ligada", 0.0)
	_led.set_shader_parameter("leds", Vector2(280, 155))
	_quad(xf, size, _led, "PainelProva")


func _quad(xf: Transform3D, size: Vector2, m: Material, name_: String) -> void:
	var h := size * 0.5
	var mb := MeshBatch.new()
	mb.quad(xf * Vector3(-h.x, -h.y, 0), xf * Vector3(h.x, -h.y, 0), xf * Vector3(h.x, h.y, 0), xf * Vector3(-h.x, h.y, 0), xf.basis.z, m, Color.WHITE,
		PackedVector2Array([Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]))
	_add(mb.commit(), name_, _lay(_cur_room), true, false)


func fire(p: Vector3) -> void:
	var m := ShaderMaterial.new()
	m.shader = Shader.new()
	m.shader.code = """shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform float forca = 1.0;
float h(vec2 p){vec3 q=fract(vec3(p.xyx)*0.1031);q+=dot(q,q.yzx+33.33);return fract((q.x+q.y)*q.z);}
float n(vec2 p){vec2 i=floor(p);vec2 f=fract(p);f=f*f*(3.0-2.0*f);return mix(mix(h(i),h(i+vec2(1,0)),f.x),mix(h(i+vec2(0,1)),h(i+vec2(1,1)),f.x),f.y);}
void vertex(){vec3 c=MODEL_MATRIX[3].xyz;vec3 v=INV_VIEW_MATRIX[3].xyz-c;v.y=0.0;v=normalize(v);vec3 r=cross(vec3(0,1,0),v);MODELVIEW_MATRIX=VIEW_MATRIX*mat4(vec4(r,0),vec4(0,1,0,0),vec4(v,0),vec4(c,1));}
void fragment(){vec2 u=vec2(UV.x-0.5,1.0-UV.y);float t=TIME*1.7;float w=n(vec2(u.x*5.0,u.y*3.0-t))*0.6+n(vec2(u.x*11.0,u.y*6.0-t*1.8))*0.4;
float f=smoothstep(0.42,0.0,abs(u.x+(w-0.5)*0.3*u.y)/(0.75-u.y*0.62))*smoothstep(1.0,0.1,u.y+w*0.55);ALBEDO=mix(vec3(1.0,0.16,0.02),vec3(1.0,0.72,0.22),f)*f*2.6*forca;}"""
	var q := QuadMesh.new()
	q.size = Vector2(0.75, 0.85)
	q.center_offset = Vector3(0, 0.4, 0)
	q.material = m
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.position = p
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	var l := lamp(p + Vector3.UP * 0.55, Color("#ff8a3a"), 3.4, 6.5, "fogo")
	_flames.append({"n": mi, "l": l})


func dance_floor(xf: Transform3D, size: Vector2) -> void:
	var m := ShaderMaterial.new()
	m.shader = preload("res://assets/shaders/reality_pista.gdshader")
	_shared["pista"] = m
	var mb := MeshBatch.new()
	mb.box(Transform3D(xf.basis, xf.origin + Vector3(0, 0.012, 0)), Vector3(size.x + 0.16, 0.02, size.y + 0.16), Mats.surface("metal_preto"))
	_add(mb.commit(), "PistaBorda", _lay("F"), false, false)
	var p := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = size
	pm.material = m
	p.mesh = pm
	p.transform = xf.translated(Vector3(0, 0.026, 0))
	p.layers = _lay("F")
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)


func party_rig(xf: Transform3D, px: float, pz: float, h: float) -> void:
	party = Party.new()
	party.name = "Festa"
	party.floor_mat = _shared.get("pista")
	add_child(party)
	party.setup(xf, px, pz, h)


func flood_target(p: Vector3) -> Vector3:
	var b: Rect2i = _room_bounds["R"]
	if p.x > 30.0 and p.z > 21.0:
		return Vector3(b.get_center().x, 0, b.get_center().y)
	if p.x > 30.0:
		return Vector3(30, 0, 20)
	return Vector3(22, 0, 28)


func flood(p: Vector3, alvo: Vector3) -> void:
	_cur_room = "R" if p.x > 30.0 and p.z > 20.9 else "G"
	var l := spot(p, Color("#fff1da"), 5.5, 19.0, 44.0, "flood", alvo)
	l.light_cull_mask = 1 | (1 << 16 if _cur_room == "R" else 1 << 15)
	l.spot_attenuation = 0.8
	l.light_volumetric_fog_energy = 1.2


func pool(xf: Transform3D, size: Vector2) -> void:
	var o := xf.origin
	var h := size * 0.5
	var deep := -1.45
	var tile := ShaderMaterial.new()
	tile.shader = preload("res://assets/shaders/reality_fundo.gdshader")
	tile.set_shader_parameter("bacia", Vector4(o.x, o.z, h.x, h.y))
	var mb := MeshBatch.new()
	var p := func(x: float, y: float, z: float) -> Vector3: return o + Vector3(x, y, z)
	mb.quad(p.call(-h.x, deep, -h.y), p.call(h.x, deep, -h.y), p.call(h.x, deep, h.y), p.call(-h.x, deep, h.y), Vector3.UP, tile)
	for q: Array in [[-h.x, -h.y, h.x, -h.y, Vector3.BACK], [-h.x, h.y, h.x, h.y, Vector3.FORWARD], [-h.x, -h.y, -h.x, h.y, Vector3.RIGHT], [h.x, -h.y, h.x, h.y, Vector3.LEFT]]:
		mb.quad(p.call(q[0], deep, q[1]), p.call(q[2], deep, q[3]), p.call(q[2], 0.0, q[3]), p.call(q[0], 0.0, q[1]), q[4], tile)
	for k in 4:   # degraus de entrada no canto oeste
		mb.box(Transform3D(Basis.IDENTITY, p.call(-h.x + 0.3 + k * 0.32, -0.36 - k * 0.32 - 0.5, -h.y + 0.9)), Vector3(0.32 if k else 0.6, 1.0, 1.8), tile)
	_add(mb.commit(), "Bacia", _lay("P"), false, false)
	var bb: MeshBatch = _furn_mb["P"]
	var pedra := Mats.surface("marmore_travertino")
	for s: float in [-1, 1]:
		bb.rbox(Transform3D(Basis.IDENTITY, p.call(0, 0.005, s * (h.y + 0.17))), Vector3(size.x + 0.72, 0.05, 0.40), 0.018, pedra)
		bb.rbox(Transform3D(Basis.IDENTITY, p.call(s * (h.x + 0.17), 0.005, 0)), Vector3(0.40, 0.05, size.y - 0.06), 0.018, pedra)
	# escada de inox
	var inox := Mats.surface("inox")
	for s: float in [-0.24, 0.24]:
		var pts := PackedVector3Array()
		var rr := PackedFloat32Array()
		for q: Vector3 in [Vector3(h.x + 0.42, 0.03, s), Vector3(h.x + 0.42, 0.62, s), Vector3(h.x + 0.3, 0.78, s), Vector3(h.x + 0.08, 0.78, s), Vector3(h.x - 0.05, 0.62, s), Vector3(h.x - 0.05, -1.1, s)]:
			pts.append(o + q)
			rr.append(0.022)
		bb.tube(pts, rr, inox, Color.WHITE, 10)
	for k in 3:
		bb.box(Transform3D(Basis.IDENTITY, p.call(h.x - 0.05, -0.35 - k * 0.28, 0)), Vector3(0.09, 0.025, 0.48), inox)
	_water = ShaderMaterial.new()
	_water.shader = preload("res://assets/shaders/reality_agua.gdshader")
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = size
	pm.subdivide_width = 72
	pm.subdivide_depth = 40
	pm.material = _water
	pool_gear.build(self, o, size, tile, _water)
	SunDeck.poolside(self, o, h)
	mi.mesh = pm
	mi.position = o + Vector3(0, PoolReflection.WATERLINE, 0)
	mi.name = "EspelhoAgua"
	pool_mirror = PoolReflection.new()
	pool_mirror.name = "OpticaPiscina"
	add_child(pool_mirror)
	mi.layers = PoolReflection.LAYER
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	for q: Vector2 in [Vector2(-3.0, 0), Vector2(0, 0), Vector2(3.0, 0)]:
		var l := lamp(p.call(q.x, 0.35, q.y), Color("#38d0ff"), 1.7, 6.0, "piscina")
		l.light_specular = 0.0


# ------------------------------------------------------------------ luz

func _room_lights() -> void:
	var disc := MeshBatch.new()
	_diffuser = Mats.surface({"p": "liso", "a": "#fff2dc", "ec": "#ffe6c4", "e": EMBUTIDO, "bump": 0, "v": 0}).duplicate()
	var aro := Mats.surface("metal_preto")
	for letter: String in TETO:
		if not _room_bounds.has(letter):
			continue
		_cur_room = letter
		var cfg: Array = TETO[letter]
		var b: Rect2i = _room_bounds[letter]
		var nx := maxi(1, roundi(b.size.x / float(cfg[0])))
		var nz := maxi(1, roundi(b.size.y / float(cfg[0])))
		var col := balanced(DB.col(layout.rooms[letter].get("luz", "#ffdcb0")))
		var glow: Material = _diffuser.duplicate()       # cada cômodo apaga sozinho
		if glow is ShaderMaterial:
			_diffusers[letter] = glow
		for i in nx:
			for j in nz:
				var p := Vector3(b.position.x + b.size.x * (i + 0.5) / nx, layout.height - 0.12, b.position.y + b.size.y * (j + 0.5) / nz)
				var l := spot(p, col, float(cfg[1]) * DIRETA, 5.6, float(cfg[2]), "teto")
				l.spot_attenuation = 0.75
				l.spot_angle_attenuation = 0.5
				l.shadow_blur = 1.6
				l.shadow_bias = 0.03
				l.shadow_normal_bias = 0.6
				l.shadow_opacity = 0.9
				_panels.append(l)
				for q: float in [-0.16, 0.16]:   # par de embutidos por ponto de luz
					var em := Transform3D(Basis(Vector3.RIGHT, PI), Vector3(p.x + q, layout.height, p.z))
					Props._torno({"mb": disc}, em, [Vector2(0.074, 0.0), Vector2(0.073, 0.004), Vector2(0.068, 0.006), Vector2(0.058, 0.0045), Vector2(0.050, 0.0015)], aro, Color.WHITE, 28)
					Props._torno({"mb": disc}, em, [Vector2(0.051, 0.0022), Vector2(0.030, 0.0030), Vector2(0.001, 0.0032)], glow, Color.WHITE, 24)
	# rebatimento quente: sem ele o alto das paredes e o forro ficam azuis à noite
	for letter: String in TETO:
		if _is_ext(letter):
			continue
		_cur_room = letter
		var b := Rect2(_room_bounds[letter])
		var n := maxi(1, roundi(maxf(b.size.x, b.size.y) / 8.0))
		var ao_longo := Vector2(1, 0) if b.size.x > b.size.y else Vector2(0, 1)
		for k in n:
			var c := b.get_center() + ao_longo * maxf(b.size.x, b.size.y) * ((k + 0.5) / n - 0.5)
			var o := lamp(Vector3(c.x, 1.5, c.y), DB.col(layout.rooms[letter].get("luz", "#ffdcb0")).lerp(Color("#ffc890"), 0.4), 0.95, 7.5, "teto")
			o.omni_attenuation = 0.7
			o.light_specular = 0.0
			o.set_meta("preenche", true)          # some quando a luz calculada está carregada
	_low_only.append(_add(disc.commit(), "Embutidos", ALL & ~Mirrors.LAYER, false, false))
	# fitas de LED coloridas junto ao forro, com luz que lava a parede
	for q: Array in [["A", Vector3(5, 2.6, 3.5), "#ff8a4d", 0.8], ["B", Vector3(15, 2.6, 3.5), "#7dffa0", 0.6], ["L", Vector3(31.5, 2.6, 1.0), "#ffd15a", 0.6],
		["X", Vector3(37.5, 2.5, 5.6), "#ff3040", 1.3], ["M", Vector3(43, 2.4, 11.5), "#ff7a3c", 0.9], ["K", Vector3(5.8, 2.2, 15.5), "#ffb060", 0.7],
		["S", Vector3(22, 2.4, 16.8), "#ff8a5a", 0.8], ["S", Vector3(35.2, 2.4, 12.0), "#ffb070", 0.7], ["J", Vector3(19.8, 2.2, 9.9), "#ffb060", 0.8]]:
		_cur_room = q[0]
		lamp(q[1], Color(str(q[2])).lerp(Color("#ffe6cc"), 0.25), float(q[3]) * 0.55, 5.0, "neon")


	for q: Array in [["F", Vector3(3.0, 2.8, 23.0), "#c06bff", 2.2, 8.0], ["F", Vector3(12.4, 2.8, 24.0), "#ff6fb0", 1.8, 8.0], ["F", Vector3(12.0, 2.8, 33.6), "#ffb070", 1.8, 7.0], ["F", Vector3(1.6, 2.8, 33.6), "#7a6bff", 1.8, 7.0],
		["G", Vector3(18.0, 3.0, 22.6), "#ffc88a", 2.0, 7.5], ["G", Vector3(27.0, 3.0, 22.6), "#ffc88a", 2.0, 7.5], ["P", Vector3(29.6, 2.9, 29.4), "#ffc88a", 1.8, 7.0], ["G", Vector3(22.3, 1.6, 34.3), "#9fe08a", 1.4, 6.0],
		["G", Vector3(5.4, 2.68, 39.2), "#ffd293", 2.4, 5.8], ["G", Vector3(21.9, 2.68, 39.2), "#ffd293", 2.4, 5.8], ["G", Vector3(38.4, 2.68, 39.2), "#ffd293", 2.4, 5.8],
		["G", Vector3(2.5, 2.8, 19.5), "#ffc88a", 1.6, 5.0], ["G", Vector3(40.0, 2.8, 19.5), "#ffc88a", 1.8, 6.0]]:
		_cur_room = q[0]
		lamp(q[1], Color(str(q[2])), q[3], q[4], "jardim")


func _ceiling() -> void:
	var under := MeshBatch.new()
	var over := MeshBatch.new()
	var slab := MeshBatch.new()
	var y := layout.height
	for letter: String in layout.rooms:
		if _is_ext(letter):
			continue
		var b := Rect2(_room_bounds[letter])
		var mat := Mats.surface({"p": "liso", "a": "#efe4d2", "r": 0.94, "bump": 0, "v": 0.1})
		if letter in "SJL":
			mat = finishes.tint(mat, "forro")
			var wood := finishes.tint(Mats.surface({"p": "reboco", "a": "#875633", "r": 0.68, "bump": 0.15}), "ripado")
			for end in [false, true]:
				var edge: float = b.end.y - 0.25 if end else b.position.y + 0.25
				for i in 8:
					var z := edge + (-1 if end else 1) * 0.116 * i
					under.box_at(Vector3(b.get_center().x, y - 0.03, z), Vector3(b.size.x - 0.4, 0.06, 0.076), wood)
				var strip := edge + (-1 if end else 1) * 0.96
				under.box_at(Vector3(b.get_center().x, y - 0.015, strip), Vector3(b.size.x - 0.4, 0.02, 0.023), Props._glow("#ffebc6", 1.6))
		under.quad(Vector3(b.position.x, y, b.position.y), Vector3(b.end.x, y, b.position.y), Vector3(b.end.x, y, b.end.y), Vector3(b.position.x, y, b.end.y), Vector3.DOWN, mat)
		slab.box_at(Vector3(b.get_center().x, y + 0.08, b.get_center().y), Vector3(b.size.x, 0.12, b.size.y), StandardMaterial3D.new())
		if SANCA.has(letter):   # sanca iluminada
			for s: Array in [[b.get_center().x, b.position.y + 0.12, b.size.x - 0.3, 0.03], [b.get_center().x, b.end.y - 0.12, b.size.x - 0.3, 0.03],
				[b.position.x + 0.12, b.get_center().y, 0.03, b.size.y - 0.3], [b.end.x - 0.12, b.get_center().y, 0.03, b.size.y - 0.3]]:
				under.box(Transform3D(Basis.IDENTITY, Vector3(s[0], y - 0.05, s[1])), Vector3(s[2], 0.02, s[3]), Props._glow("#" + Color(str(SANCA[letter])).lerp(Color("#ffe6cc"), 0.45).to_html(false), 1.7))
	_ceiling_detail(under)
	_low_only.append(_add(under.commit(), "Forro", ALL & ~Mirrors.LAYER, false, false))
	var sm := _add(slab.commit(), "Laje", 1)
	sm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	# telhado plano com placas solares e máquinas de ar, visto das câmeras do jardim
	var brita := Mats.surface({"p": "concreto", "a": "#a39a8b", "b": "#847b6d", "s": 0.4})
	over.box(Transform3D(Basis.IDENTITY, Vector3(22, y + 0.16, 9)), Vector3(43.8, 0.04, 17.8), brita)
	for k in 10:
		over.box(Transform3D(Basis(Vector3.RIGHT, 0.25), Vector3(7 + k * 1.75, y + 0.52, 5.0)), Vector3(1.65, 0.05, 1.0), Mats.surface({"p": "ceramica", "a": "#1c2f55", "b": "#8c98a8", "s": 0.16, "r": 0.15}))
	for k in 5:
		over.rbox(Transform3D(Basis.IDENTITY, Vector3(28 + k * 2.4, y + 0.6, 4.0)), Vector3(1.0, 0.85, 0.7), 0.04, Mats.surface("aluminio_branco"))
	_low_only.append(_add(over.commit(), "Telhado", ALL & ~Mirrors.LAYER, false, false))
	# pérgola da varanda: vigas de madeira e festão de lâmpadas
	var perg := MeshBatch.new()
	var luzes := MeshBatch.new()
	var e := Rect2(_room_bounds["E"])
	var wood := Mats.surface("madeira_ripada")
	perg.box(Transform3D(Basis.IDENTITY, Vector3(e.get_center().x, 2.84, e.end.y - 0.1)), Vector3(e.size.x, 0.2, 0.1), wood)
	for k in int(e.size.x / 0.62) + 1:
		perg.box(Transform3D(Basis.IDENTITY, Vector3(e.position.x + 0.05 + k * 0.62, 2.97, e.get_center().y + 0.1)), Vector3(0.06, 0.16, e.size.y + 0.4), wood)
	_low_only.append(_add(perg.commit(), "Pergola", EXT_MASK))
	var posts: MeshBatch = _furn_mb["E"]
	for x: float in [5.15, 11.4, 19.4, 23.2, 28.6, 35.0]:
		posts.box(Transform3D(Basis.IDENTITY, Vector3(x, 1.38, e.end.y - 0.1)), Vector3(0.12, 2.76, 0.12), wood)
	var fio := Mats.surface("metal_preto")
	var lampada := night_glow("#ffc67a", 5.0)
	for k in 5:
		var a := Vector3(5.2 + k * 6.0, 2.72, e.end.y - 0.1)
		var b := Vector3(11.2 + k * 6.0, 2.72, e.end.y - 0.1)
		_string_lights(luzes, a, b, fio, lampada)
	for q: Array in [[Vector3(14.6, 3.3, 21.4), Vector3(30.6, 3.2, 24.8)], [Vector3(14.6, 3.2, 26.2), Vector3(22.4, 3.0, 20.9)], [Vector3(30.4, 3.2, 24.6), Vector3(23.6, 3.0, 20.9)]]:
		_string_lights(luzes, q[0], q[1], fio, lampada)
	_add(luzes.commit(), "Festao", EXT_MASK, false, false)


func _string_lights(mb: MeshBatch, a: Vector3, b: Vector3, fio: Material, luz: Material) -> void:
	var n := maxi(6, int(a.distance_to(b) / 0.62))
	var pts := PackedVector3Array()
	var r := PackedFloat32Array()
	for k in n + 1:
		var t := float(k) / n
		var p := a.lerp(b, t) - Vector3.UP * (4.0 * t * (1.0 - t) * a.distance_to(b) * 0.05)
		pts.append(p)
		r.append(0.006)
		if k % 1 == 0 and k > 0 and k < n:
			mb.cyl(Transform3D(Basis.IDENTITY, p - Vector3.UP * 0.045), 0.012, 0.012, 0.04, fio, Color.WHITE, 6)
			mb.sphere(Transform3D(Basis.IDENTITY, p - Vector3.UP * 0.075), Vector3(0.03, 0.036, 0.03), luz, Color.WHITE, 6, 8)
	mb.tube(pts, r, fio, Color.WHITE, 4)


# ------------------------------------------------------------------ jardim e arredores

func _garden() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var W := float(layout.W)
	var D := float(layout.D)
	# sebe rente ao muro sul e trepadeiras nos muros
	for s: Array in [[Vector3(14.3, 0, 35.72), Vector3(30.7, 0, 35.72), 1.1], [Vector3(36.6, 0, 18.28), Vector3(38.6, 0, 18.28), 0.7]]:
		Plants.hedge(_leaf_mb, s[0], s[1], s[2], 0.4, rng)
	for s: Array in [[Vector3(14.1, 0, D - 0.06), Vector3(30.9, 0, D - 0.06), Vector3.FORWARD, MURO], [Vector3(W - 0.06, 0, 18.1), Vector3(W - 0.06, 0, 20.9), Vector3.LEFT, MURO],
		[Vector3(0.06, 0, 18.1), Vector3(0.06, 0, 20.9), Vector3.RIGHT, MURO], [Vector3(30.94, 0, 25.2), Vector3(30.94, 0, 33.9), Vector3.LEFT, 3.2],
		[Vector3(0.06, 0, 30.5), Vector3(0.06, 0, 35.9), Vector3.RIGHT, MURO]]:
		Plants.ivy(_leaf_mb, s[0], s[1], s[2], s[3], rng)
	var grama: Array[Rect2] = [Rect2(14.1, 21.0, 16.8, 3.95), Rect2(14.1, 25, 1.8, 9), Rect2(14.1, 34.05, 16.8, 1.5), Rect2(36.1, 18.2, 7.7, 2.7), Rect2(0.1, 18.2, 4.8, 2.7)]
	for canteiro in Plants.grass(grama, 85.0):      # em canteiros: o que está fora do quadro ou atrás da parede não é desenhado
		canteiro.name = "Grama_%d" % _grass.size()
		canteiro.layers = _lay("G")
		if canteiro.get_meta("longe"):
			canteiro.visibility_range_begin = GRAMA_PERTO
			canteiro.visibility_range_end_margin = 6.0
			canteiro.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		else:
			canteiro.visibility_range_end = GRAMA_PERTO
		add_child(canteiro)
		_grass.append(canteiro)
	# caminho de placas da varanda ao portão das provas e à piscina
	var mb: MeshBatch = _furn_mb["G"]
	var placa := Mats.surface({"p": "cimento", "a": "#d9cdb8", "r": 0.8})
	for k in 9:
		mb.rbox(Transform3D(Basis(Vector3.UP, rng.randf_range(-0.12, 0.12)), Vector3(26.4 + k * 0.56, 0.012, 21.35 + 0.22 * k)), Vector3(0.46, 0.04, 0.62), 0.012, placa)
	for k in 5:
		mb.rbox(Transform3D(Basis(Vector3.UP, rng.randf_range(-0.1, 0.1)), Vector3(18.3 + rng.randf_range(-0.05, 0.05), 0.012, 21.5 + k * 0.72)), Vector3(0.8, 0.04, 0.5), 0.012, placa)
	_patio()


func _patio() -> void:
	if layout.D < 42: return
	var mb: MeshBatch = _furn_mb.G
	var roof: MeshBatch = _walls_mb.G
	var timber := Mats.surface("madeira_ripada")
	var walnut := Mats.surface("nogueira_movel")
	var brass := Mats.surface("latao_escovado")
	var path := Mats.surface({"p": "cimento", "a": "#e7d3ae", "r": 0.79, "bump": 0.32})
	var cord := Mats.surface("metal_preto")
	var glow := Mats.surface({"p": "liso", "a": "#ffdaa0", "ec": "#ffbc62", "e": 1.85})
	for i in 55:
		mb.rbox(Transform3D(Basis.IDENTITY, Vector3(0.63 + i * 0.79, 0.007, 36.4)), Vector3(0.76, 0.022, 0.71), 0.009, path)
	for x: float in [5.4, 21.9, 38.4]:
		mb.rbox(Transform3D(Basis.IDENTITY, Vector3(x, 0.004, 39.23)), Vector3(7.85, 0.023, 5.03), 0.009, timber)
		for z: float in [36.8, 41.6]:
			for sign_x: int in [-1, 1]:
				var base := Vector3(x + 3.8 * sign_x, 0, z)
				mb.rbox(Transform3D(Basis.IDENTITY, base + Vector3.UP * 1.51), Vector3(0.146, 3.02, 0.146), 0.009, walnut)
				for y: float in [0.12, 2.75]:
					mb.rbox(Transform3D(Basis.IDENTITY, base + Vector3.UP * y), Vector3(0.161, 0.16, 0.161), 0.009, brass)
			roof.rbox(Transform3D(Basis.IDENTITY, Vector3(x, 3.04, z)), Vector3(8.22, 0.21, 0.18), 0.013, walnut)
		for i in 23:
			roof.rbox(Transform3D(Basis.IDENTITY, Vector3(x - 3.96 + i * 0.36, 3.21, 39.2)), Vector3(0.134, 0.15, 5.44), 0.006, timber)
		for sign_x: int in [-1, 1]:
			for i in 13:
				mb.box(Transform3D(Basis(Vector3.UP, 0.27 * sign_x), Vector3(x + sign_x * (1.64 + 0.16 * i), 1.48, 41.78)), Vector3(0.104, 2.96, 0.096), walnut)
			_string_lights(mb, Vector3(x + 3.74 * sign_x, 2.98, 37.05), Vector3(x - 3.74 * sign_x, 2.98, 41.3), cord, glow)
		var mural := Mats.surface({"p": "reboco", "a": ("#15655e" if x < 10 else ("#b24c34" if x > 30 else "#223a61")), "s": 0.58, "r": 0.76})
		var wall_xf := Transform3D(Basis(Vector3.RIGHT, PI / 2), Vector3(x, 1.47, 41.84))
		mb.cyl(wall_xf, 1.36, 1.36, 0.11, brass, Color.WHITE, 56)
		wall_xf.origin.z -= 0.045
		mb.cyl(wall_xf, 1.31, 1.31, 0.085, mural, Color.WHITE, 56)
		for k in 3:
			var points := PackedVector3Array()
			for i in 41:
				var angle := lerpf(-0.35, PI + 0.35, i / 40.0)
				points.append(Vector3(x + cos(angle) * (0.91 - 0.17 * k), 1.51 + sin(angle) * (0.91 - 0.17 * k), 41.726))
			var radii := PackedFloat32Array()
			radii.resize(points.size())
			radii.fill(0.022)
			mb.tube(points, radii, glow if k == 1 else brass, Color.WHITE, 8)


## Serra em volta: relevo de verdade em coroa, com crista, vale e mata (a cor e as copas ficam no shader).
static func _hills(mid: Vector3) -> ArrayMesh:
	const VOLTA := 360
	const RAIOS := 44
	var n := FastNoiseLite.new()
	n.seed = 77
	n.frequency = 0.0036
	n.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	n.fractal_octaves = 3
	n.fractal_gain = 0.38
	var big := FastNoiseLite.new()
	big.seed = 12
	big.frequency = 0.0021
	var v := PackedVector3Array()
	for k in RAIOS + 1:
		var r := 190.0 + 470.0 * pow(float(k) / RAIOS, 1.25)
		for i in VOLTA:
			var a := TAU * i / VOLTA
			var x := cos(a) * r
			var z := sin(a) * r
			var rise := smoothstep(205.0, 470.0, r)
			var crest := 0.5 + 0.5 * n.get_noise_2d(x, z)
			var mass := clampf(0.62 + 0.75 * big.get_noise_2d(x, z), 0.15, 1.2)
			v.append(mid + Vector3(x, -3.0 + rise * mass * (20.0 + 84.0 * smoothstep(0.1, 1.0, crest)), z))
	var idx := PackedInt32Array()
	var nn := PackedVector3Array()
	nn.resize(v.size())
	for k in RAIOS:
		for i in VOLTA:
			var a := k * VOLTA + i
			var b := k * VOLTA + (i + 1) % VOLTA
			var c := b + VOLTA
			var d := a + VOLTA
			for t: Array in [[a, b, c], [a, c, d]]:
				var f := (v[t[2]] - v[t[0]]).cross(v[t[1]] - v[t[0]])
				if f.y < 0.0:
					f = -f
					idx.append_array([t[0], t[2], t[1]])
				else:
					idx.append_array(t)
				for q: int in t:
					nn[q] += f
	for i in nn.size():
		nn[i] = nn[i].normalized()
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = nn
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://assets/shaders/reality_morro.gdshader")
	m.surface_set_material(0, mat)
	return m


func _surroundings() -> void:
	var W := float(layout.W)
	var D := float(layout.D)
	var mb := MeshBatch.new()
	var chao := _lawn(0.0)
	var g := 260.0
	for r: Rect2 in [Rect2(-g, -g, W + 2 * g, g), Rect2(-g, D, W + 2 * g, g), Rect2(-g, 0, g, D), Rect2(W, 0, g, D)]:
		mb.quad(Vector3(r.position.x, -0.03, r.position.y), Vector3(r.end.x, -0.03, r.position.y), Vector3(r.end.x, -0.03, r.end.y), Vector3(r.position.x, -0.03, r.end.y), Vector3.UP, chao)
	# rua de serviço, caminhões da produção, antena e galpão do estúdio
	var asf := Mats.surface("asfalto")
	mb.box(Transform3D(Basis.IDENTITY, Vector3(W + 9, 0, D * 0.5)), Vector3(6, 0.03, 130), asf)
	mb.box(Transform3D(Basis.IDENTITY, Vector3(-36, 0.0, D + 14)), Vector3(170, 0.03, 6), asf)
	for k in 26:
		mb.box(Transform3D(Basis.IDENTITY, Vector3(W + 9, 0.018, -40 + k * 5)), Vector3(0.12, 0.01, 2.2), Mats.surface("faixa_branca"))
	var branco := Mats.surface({"p": "metal", "a": "#e8e4dc", "r": 0.5, "m": 0.1})
	for k in 3:
		var z := 4.0 + k * 11.0
		mb.rbox(Transform3D(Basis.IDENTITY, Vector3(W + 4.2, 1.95, z)), Vector3(2.5, 2.7, 7.4), 0.06, branco)
		mb.box(Transform3D(Basis.IDENTITY, Vector3(W + 4.2, 1.7, z)), Vector3(2.52, 0.5, 7.42), Mats.surface(["#e4573d", "#f2a33a", "#1f7a78"][k]))
		mb.rbox(Transform3D(Basis.IDENTITY, Vector3(W + 4.2, 1.35, z + 4.8)), Vector3(2.4, 2.1, 1.8), 0.18, Mats.surface(["#e4573d", "#f2a33a", "#1f7a78"][k]))
		mb.box(Transform3D(Basis.IDENTITY, Vector3(W + 4.2, 1.75, z + 5.68)), Vector3(2.1, 0.75, 0.08), Mats.surface("vidro_escuro"))
		for zz: float in [-2.8, -1.7, 4.6]:
			for s: float in [-1.0, 1.0]:
				mb.cyl(Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(W + 4.2 + s * 1.12 + 0.13, 0.46, z + zz)), 0.46, 0.46, 0.26, Mats.surface("plastico_preto"), Color.WHITE, 18)
	mb.sphere(Transform3D(Basis(Vector3.RIGHT, 0.9), Vector3(W + 4.2, 4.6, 4.0)), Vector3(1.3, 0.45, 1.3), branco, Color.WHITE, 8, 24, -1.0, 0.0)
	mb.cyl(Transform3D(Basis.IDENTITY, Vector3(W + 4.2, 3.3, 4.0)), 0.1, 0.1, 0.9, branco)
	mb.box(Transform3D(Basis.IDENTITY, Vector3(18, 5.5, -26)), Vector3(58, 11, 22), Mats.surface({"p": "metal", "a": "#6f7f8a", "r": 0.6, "m": 0.2}))
	mb.box(Transform3D(Basis.IDENTITY, Vector3(18, 9.6, -14.96)), Vector3(58, 1.4, 0.1), Mats.surface("#e4573d"))
	_add(mb.commit(), "Terreno", EXT_MASK, false, true)
	# árvores em volta e morros ao fundo
	var rng := RandomNumberGenerator.new()
	rng.seed = 31
	var lb := MeshBatch.new()
	var tb := MeshBatch.new()
	var tr := Mats.surface("tronco")
	for k in 34:
		var a := TAU * k / 34.0 + rng.randf() * 0.12
		var p := Vector3(W * 0.5 + cos(a) * rng.randf_range(33, 48), 0, D * 0.5 + sin(a) * rng.randf_range(29, 44))
		if absf(p.x - (W + 9)) < 5 or absf(p.z - (D + 14)) < 4.5 or (p.z < -13 and absf(p.x - 18) < 32) or Rect2(-3, -3, W + 11, D + 6).has_point(Vector2(p.x, p.z)):
			continue
		if k % 5 == 0:
			Plants.palm(lb, tb, Transform3D(Basis.IDENTITY, p), rng, Mats.surface("tronco_palmeira"))
		else:
			Plants.tree(lb, tb, Transform3D(Basis.IDENTITY, p), rng, tr, rng.randf_range(1.7, 2.4))
	_add(lb.commit(), "ArvoresFora", EXT_MASK, false, false)
	_add(tb.commit(), "TroncosFora", EXT_MASK, false, false)
	_add(_hills(Vector3(W * 0.5, 0, D * 0.5)), "Morros", EXT_MASK, false, false)


func _cameras_mesh() -> void:
	## Câmeras do programa: cúpula com braço na parede, em cada ponto de câmera fixa.
	for c: Dictionary in camera_points():
		var room: String = c.sala
		if room == "C" and c.id == "conf_frente":
			continue
		var mb: MeshBatch = _walls_mb[room] if not _is_ext(room) else _furn_mb[room]
		var cut := 0 if _is_ext(room) else 1
		var dir: Vector3 = (c.look - c.pos).normalized()
		var p: Vector3 = c.pos - dir * 0.28 + Vector3.UP * 0.10
		if not _is_ext(room):
			var b := Rect2(_room_bounds[room]).grow(-0.12)
			p.x = clampf(p.x, b.position.x, b.end.x)
			p.z = clampf(p.z, b.position.y, b.end.y)
			p.y = minf(p.y, 2.86)
		_tv_cam(mb, p, dir, cut, -1.0 if _is_ext(room) else 2.99)
	# vidros espelhados: atrás deles passa o corredor das câmeras
	for q: Array in [[Vector3(35.93, 1.65, 17.0), -PI * 0.5, Vector2(1.1, 1.0)], [Vector3(20.0 - 0.07, 1.6, 5.1), -PI * 0.5, Vector2(1.0, 0.8)], [Vector3(5.07, 1.7, 14.4), PI * 0.5, Vector2(0.9, 0.8)],
		[Vector3(43.93, 1.5, 3.6), -PI * 0.5, Vector2(1.6, 1.0)], [Vector3(16.6, 1.65, 9.07), 0.0, Vector2(2.4, 1.0)]]:
		var xf := Transform3D(Basis(Vector3.UP, q[1]), q[0])
		var room := layout.room_at(q[0] + xf.basis.z * 0.2)
		var s: Vector2 = q[2]
		(_walls_mb[room] as MeshBatch).rbox(xf * Transform3D(Basis.IDENTITY, Vector3(0, 0, -0.008)), Vector3(s.x + 0.09, s.y + 0.09, 0.03), 0.008, Mats.surface("metal_preto", 1))
		mirrors.add(self, xf * Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.0085)), s, _room_box(xf.origin + xf.basis.z * 0.4))


func _event_rig() -> void:
	_cur_room = "S"
	for q: Array in [[Vector3(26.0, 2.9, 10.6), Vector3(28.5, 0.6, 15.4), "#ffffff"], [Vector3(31.2, 2.9, 10.6), Vector3(28.5, 0.6, 15.4), "#ff3a4a"], [Vector3(28.5, 2.9, 17.2), Vector3(28.5, 0.4, 13.0), "#4a6bff"]]:
		var l := spot(q[0], Color(str(q[2])), 9.0, 9.0, 34.0, "evento", q[1])
		l.visible = false
		_ev_lights.append(l)


# ------------------------------------------------------------------ ambiente

func _environment() -> void:
	super._environment()
	_bounce.light_cull_mask = EXT_MASK
	_sky = ShaderMaterial.new()
	_sky.shader = preload("res://assets/shaders/reality_ceu.gdshader")
	env.sky.sky_material = _sky
	env.sky.radiance_size = Sky.RADIANCE_SIZE_256
	env.sky.process_mode = Sky.PROCESS_MODE_QUALITY
	sky_mat = null
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_sky_contribution = 0.30
	env.tonemap_exposure = 1.24
	env.tonemap_agx_contrast = 1.46
	# oclusão curta e só na luz indireta: firma o encosto do móvel sem sujar parede e forro
	env.ssao_radius = 0.5
	env.ssao_intensity = 2.0
	env.ssao_power = 1.5
	env.ssao_light_affect = 0.3
	env.ssil_intensity = 0.7
	env.glow_intensity = 0.34
	env.glow_bloom = 0.02
	env.glow_hdr_threshold = 1.15
	env.glow_hdr_luminance_cap = 5.0
	env.fog_density = 0.0007
	# câmera de estúdio, não pôster: cor perto do real e contraste vindo da luz
	env.adjustment_saturation = SATURA
	env.adjustment_contrast = 1.0
	sun.directional_shadow_max_distance = 60.0
	sun.directional_shadow_blend_splits = true
	sun.directional_shadow_split_1 = 0.085
	sun.directional_shadow_split_2 = 0.235
	sun.directional_shadow_split_3 = 0.49
	sun.shadow_normal_bias = 0.24
	sun.shadow_bias = 0.014
	sun.shadow_opacity = 0.96
	sun.shadow_blur = 1.22


func _reflections() -> void:
	# O projeto reserva duas sondas: estar e banheiro.
	for q: Array in [[Rect2(5, 9, 31, 9), "Estar"], [Rect2(20, 0, 8, 7), "Banheiro"]]:
		var r: Rect2 = q[0]
		var p := ReflectionProbe.new()
		p.name = "Reflexo" + str(q[1])
		p.size = Vector3(r.size.x, layout.height, r.size.y)
		p.position = Vector3(r.get_center().x, layout.height * 0.5, r.get_center().y)
		p.origin_offset = Vector3(3.0 if q[1] == "Estar" else 0.0, 0.1, 0)
		p.box_projection = true
		p.cull_mask = ALL & ~1 & ~Mirrors.LAYER
		p.enable_shadows = false
		p.ambient_mode = ReflectionProbe.AMBIENT_DISABLED
		p.update_mode = ReflectionProbe.UPDATE_ONCE
		p.intensity = 0.8
		add_child(p)
		_probes.append(p)


var _diffusers: Dictionary = {}     # cômodo -> material das lâmpadas do teto
var _dark: Dictionary = {}          # cômodo -> 0..1 apagado agora
var _dark_want: Dictionary = {}
var _out := false                   # a casa toda sem luz


## Luz de cada cômodo: `off` são os apagados no interruptor; `total` é queda de energia.
func set_dark(off: Dictionary, total: bool) -> void:
	_out = total
	_dark_want = off


func _process_dark(dt: float) -> void:
	var ch := false
	for r: String in layout.rooms:
		var want := 1.0 if _out or _dark_want.has(r) else 0.0
		var now: float = _dark.get(r, 0.0)
		if now != want:
			_dark[r] = move_toward(now, want, dt * (9.0 if want > 0.0 else 5.0))
			ch = true
	if ch:
		_refresh_lamps()
		for r: String in _diffusers:
			(_diffusers[r] as ShaderMaterial).set_shader_parameter("emission_strength", EMBUTIDO * (1.0 - float(_dark.get(r, 0.0))))


func _gain(kind: String, room: String) -> float:
	var k := 1.0
	match kind:
		"teto": k = lerpf(_noite_alta, 0.38 if room in "SJE" else (0.55 if room in "KM" else 0.88), _day) if not _is_ext(room) else _night
		"abajur", "pendente": k = lerpf(1.0, 0.6, _day)
		"neon": k = lerpf(1.0, 0.45, _day)
		"jardim", "flood": k = _night * lerpf(1.0, _noite_alta * _noite_alta, 0.9)      # de madrugada sobram a lua e a piscina
		"piscina": k = _night
		"fogo": k = maxf(_night, kinetics.fire)
		"evento": return _ev_f if _evento == "eliminacao" else 0.0
	if _ev_f > 0.0:
		match _evento:
			"eliminacao":
				if room in "SKJHE":
					k *= lerpf(1.0, 0.16, _ev_f)
			"prova":
				if kind == "flood" and room == "R":
					k = maxf(k, 0.0) * lerpf(1.0, 2.0, _ev_f)
				elif room in "GPFE":
					k *= lerpf(1.0, 0.45, _ev_f)
			"confessionario":
				if room == "C" and kind == "conf":
					k *= lerpf(1.0, 1.35, _ev_f)
	if party != null and party.forca > 0.0 and kind == "flood" and room == "G":
		k *= lerpf(1.0, 0.25, party.forca)
	return k


var _tom := Color.WHITE         # cor das luminárias de teto nesta hora: neutra de dia, dourada à noite
var _noite_alta := 1.0          # de madrugada a casa baixa a luz


func set_palette(index: int) -> void:
	var styles: Array = preload("res://scripts/reality/sim/production.gd").config()["cenarios"]
	var style: Dictionary = styles[clampi(index, 0, styles.size() - 1)]
	for d: Dictionary in _lamps:
		if d["room"] not in ["C", "W", "R"]:
			d["l"].light_color = Color(d["c"]).lerp(Color(style["cor"]), style["mistura"])


func _refresh_lamps() -> void:
	for d in _lamps:
		var g := _gain(d.kind, d.room) * (1.0 - float(_dark.get(d.room, 0.0)))
		var l: Light3D = d.l
		if luz.ok and l.has_meta("preenche"):
			g = 0.0
		l.light_energy = float(d.e) * g
		if d.kind == "teto":
			l.light_color = (d.c as Color) * _tom
		l.visible = _lights_on and g > 0.015
	if luz.ok:
		var salas := {}
		for r: String in layout.rooms:
			var ext := _is_ext(r)
			var g := _gain("flood" if ext else "teto", r) * (1.0 - float(_dark.get(r, 0.0))) if _lights_on else 0.0
			salas[r] = HouseLight.balance(r, g, _night if ext else 1.0, _tom if not ext else Color.WHITE)
		luz.rooms(salas)


# ================================================================== quadro a quadro

func _process(dt: float) -> void:
	_process_bolt(dt)
	if not _built:
		return
	_process_dark(dt)
	_time += dt
	housekeeping.step(dt)
	kinetics.step(dt)
	var cam := get_viewport().get_camera_3d()
	if cam:
		var over := _cut and cam.global_position.y > layout.height + 0.35
		for n in _low_only:
			n.visible = not over
	if _shadow_budget > 0:
		_shadow_timer -= dt
		if _shadow_timer <= 0.0:
			_shadow_timer = 0.3
			_update_shadows()
	var alvo := 0.0 if _evento == "normal" else 1.0
	var antes := _ev_f
	if _ev_f != alvo:
		_ev_f = move_toward(_ev_f, alvo, dt * 0.9)
	if antes != _ev_f or (party != null and party.forca > 0.0 and party.forca < 1.0):
		_refresh_lamps()
	for f in _flames:
		var dry := 1.0 - smoothstep(0.12, 0.45, _wet)      # chuva apaga a fogueira
		var lit := maxf(_night, kinetics.fire) > 0.05
		f.n.visible = lit and dry > 0.02
		f.n.scale = Vector3.ONE * lerpf(0.35, 1.0, dry)
		f.l.light_energy = 0.0 if not lit else 3.4 * dry * _gain("fogo", "G") * (0.85 + 0.15 * sin(_time * 11.0) * sin(_time * 7.3) + 0.08 * sin(_time * 23.0))
	for d in _doors:
		var want: float = d.padrao
		if not people.is_empty():
			want = 0.0
			for p in people:
				if Vector2(p.x - d.mid.x, p.z - d.mid.z).length_squared() < d.raio * d.raio:
					want = 1.0
					break
		if d.f != want:
			d.f = move_toward(d.f, want, dt * 2.6)
		var k := smoothstep(0.0, 1.0, d.f)
		if k != d.get("k", -1.0):
			d.k = k
			d.n.position = d.p0 + d.slide * k
			d.n.rotation.y = d.giro * k


# ================================================================== API do contrato

## Hora do dia em horas (0..24).
static func nivel_alto(q: Dictionary) -> bool:
	return int(q.get("sombra", 4096)) >= 4096


var _gi := false
var _penumbra := true           # sombra do sol que abre com a distância; pede anti-serrilhado temporal
var _sun_e := 0.0
var _wx := {"tipo": "sol", "chuva": 0.0, "nuvem": 0.1, "nevoa": 0.0}
var _wet := 0.0
var _rain: GPUParticles3D
var _splash: GPUParticles3D
var _mist: FogVolume
var _bolt := 0.0                # brilho do relâmpago agora
var _bolt_wait := 6.0
signal thunder(delay: float)


func surface_wetness() -> float:
	return _wet


func jump_weather(w: Dictionary, wetness := -1.0) -> void:
	_wet = wetness if wetness >= 0.0 else clampf(float(w.chuva) * 1.6, 0.0, 1.0)
	set_weather(w, 0.0)


func set_weather(w: Dictionary, dt: float) -> void:
	## O tempo lá fora: nuvem, chuva, poça, névoa e relâmpago. Chamado algumas vezes por segundo.
	if env == null:
		return
	_wx = w
	var rain: float = w["chuva"]
	_wet = move_toward(_wet, clampf(rain * 1.6, 0.0, 1.0), dt * (0.05 if rain > 0.05 else 0.006))
	RenderingServer.global_shader_parameter_set("cv_wet", _wet)
	RenderingServer.global_shader_parameter_set("cv_wet_z", OUT_Z)
	if rain > 0.02 and _rain == null:
		_make_rain()
	if _rain != null:
		_rain.emitting = rain > 0.02
		_splash.emitting = _rain.emitting
		_rain.amount_ratio = clampf(rain, 0.05, 1.0)
		_splash.amount_ratio = _rain.amount_ratio
		var glow := lerpf(0.30, 1.0, _day)
		(_rain.draw_pass_1.surface_get_material(0) as ShaderMaterial).set_shader_parameter("claro", glow)
		(_splash.draw_pass_1.surface_get_material(0) as ShaderMaterial).set_shader_parameter("claro", glow)
	if _water:
		_water.set_shader_parameter("chuva", rain)
		_water.set_shader_parameter("agito", 1.0 + rain * 0.8)
	if w["tipo"] == "tempestade" and rain > 0.4:
		_bolt_wait -= dt
		if _bolt_wait <= 0.0:
			_bolt_wait = randf_range(7.0, 26.0)
			_bolt = 1.0
			thunder.emit(randf_range(0.5, 3.2))
	_weather_light()


func sunlight() -> Vector4:
	if not _built or not is_instance_valid(sun): return Vector4.ZERO
	var direction := sun.basis.z.normalized()
	var direct := clampf(_sun_e / 1.9, 0.0, 1.0)
	direct *= smoothstep(0.03, 0.38, direction.y) * (1.0 - _night)
	direct *= 1.0 - smoothstep(0.1, 1.0, float(_wx["nuvem"]))
	return Vector4(direction.x, direction.y, direction.z, direct)


func _weather_light() -> void:
	var cloud: float = _wx["nuvem"]
	var fog: float = _wx["nevoa"]
	var rain: float = _wx["chuva"]
	sun.light_energy = _sun_e * (1.0 - 0.88 * cloud) + _bolt * 2.6
	sun.visible = sun.light_energy > 0.01
	# céu fechado não faz sombra dura; sem anti-serrilhado temporal a penumbra larga vira pontinhos, então ela sai do filtro
	sun.light_angular_distance = lerpf(0.5, 5.0, cloud) if _penumbra else 0.0
	sun.shadow_blur = 1.15 if _penumbra else lerpf(1.0, 2.6, cloud)
	if luz.ok:
		_bounce.visible = false
		var s := sun.light_color.srgb_to_linear() * sun.light_energy
		# nuvem apaga o sol e espalha a luz dele pelo céu inteiro, já sem cor
		var c := _ceu_cor.srgb_to_linear() * _ceu_f
		var cinza := Color.WHITE * (c.get_luminance() * lerpf(1.0, 1.25, _day))
		luz.daylight(_dia_f, s if not _lua else Color(0, 0, 0), c.lerp(cinza, cloud * 0.8) + Color(0.75, 0.82, 1.0) * _bolt * 1.4)
	_sky.set_shader_parameter("cobertura", cloud)
	if _water:
		pool_gear.lighting(sunlight(), sun.light_color, cloud, _wet)
	_bounce.light_energy = lerpf(0.075, 0.175 if RenderingServer.get_current_rendering_method() == "gl_compatibility" else 0.26, _day) * (1.0 - 0.5 * cloud)
	_sky.set_shader_parameter("clarao", _bolt)
	env.adjustment_saturation = SATURA * lerpf(1.0, 0.93, cloud * _day)
	var haze := maxf(fog, rain * 0.35)
	if haze > 0.02:
		# névoa por distância: a sala continua limpa, o jardim some no branco
		env.fog_mode = Environment.FOG_MODE_DEPTH
		env.fog_density = haze * 0.92
		env.fog_depth_begin = lerpf(26.0, 9.0, fog)
		env.fog_depth_end = lerpf(150.0, 62.0, fog)
		env.fog_depth_curve = 0.9
	else:
		env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
		env.fog_density = 0.0007
	if env.volumetric_fog_enabled:
		if _mist == null:
			_mist = FogVolume.new()
			_mist.size = Vector3(layout.W + 30.0, 5.0, layout.D - OUT_Z + 14.0)
			_mist.position = Vector3(layout.W * 0.5, 2.2, (layout.D + OUT_Z) * 0.5 + 7.0)
			var fm := FogMaterial.new()
			fm.height_falloff = 0.35
			fm.edge_fade = 0.2
			_mist.material = fm
			add_child(_mist)
		(_mist.material as FogMaterial).density = 0.10 * fog + 0.02 * rain
		_mist.visible = haze > 0.02


func _make_rain() -> void:
	var area := Vector2(layout.W + 8.0, layout.D - OUT_Z + 6.0)
	var mid := Vector3(layout.W * 0.5, 0.0, OUT_Z + area.y * 0.5)
	var mk := func(shader: String, mesh: PrimitiveMesh, n: int, life: float, y: float, vel: float) -> GPUParticles3D:
		var p := GPUParticles3D.new()
		p.amount = n
		p.lifetime = life
		p.preprocess = life
		p.position = mid + Vector3(0, y, 0)
		p.visibility_aabb = AABB(Vector3(-area.x * 0.5, -10, -area.y * 0.5), Vector3(area.x, 14, area.y))
		var pm := ParticleProcessMaterial.new()
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
		pm.emission_box_extents = Vector3(area.x * 0.5, 0.02 if vel == 0.0 else 0.8, area.y * 0.5)
		pm.direction = Vector3(-0.10, -1, -0.05)
		pm.spread = 1.5
		pm.gravity = Vector3.ZERO
		pm.initial_velocity_min = vel
		pm.initial_velocity_max = vel * 1.15
		p.process_material = pm
		var m := ShaderMaterial.new()
		m.shader = load(shader)
		mesh.material = m
		p.draw_pass_1 = mesh
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		p.layers = EXT_MASK
		add_child(p)
		return p
	var streak := QuadMesh.new()
	streak.size = Vector2(0.015, 0.62)
	_rain = mk.call("res://assets/shaders/reality_chuva.gdshader", streak, 13000, 0.66, 7.2, 11.0)
	var ring := PlaneMesh.new()
	ring.size = Vector2(0.10, 0.10)
	_splash = mk.call("res://assets/shaders/reality_respingo.gdshader", ring, 3600, 0.34, 0.035, 0.0)


var _lua := false
var _dia_f := 0.5               # 0 nascer do sol, 1 pôr do sol
var _ceu_cor := Color.WHITE
var _ceu_f := 0.5


func _exit_tree() -> void:
	luz.turn(false)


func _ambient() -> void:
	## Com a luz calculada, a cor do ambiente é a do céu e só vale fora da grade (rua, morros). Com a luz
	## global do motor a de preenchimento cai: quem clareia o canto é o rebote.
	if env != null and luz.ok:
		env.ambient_light_color = _ceu_cor
		env.ambient_light_energy = _ceu_f
	elif env != null:
		env.ambient_light_energy = lerpf(0.24, 0.52, _day) * (0.34 if _gi else 1.0)


func set_daylight(t: float) -> void:
	hora = fposmod(t, 24.0)
	var d := day_key(hora)
	if d.is_empty() or env == null:
		return
	var f := clampf((hora - 5.7) / 12.9, 0.0, 1.0)
	_day = clampf(sin(f * PI) * 2.4, 0.0, 1.0)
	_night = float(d.cidade)
	var a := PI * f
	var to_sun := Vector3(cos(a), maxf(0.05, sin(a) * 1.05), 0.62).normalized()
	sun.basis = Basis.looking_at(-to_sun)
	_sun_e = float(d.sol) * 2.3
	_lua = _night > 0.93
	if _lua:             # a mesma luz direcional vira a lua, do lado em que o céu a desenha
		sun.basis = Basis.looking_at(-Vector3(-0.45, 0.55, -0.6).normalized())
		_sun_e = 0.17
	sun.light_color = (d.sol_cor as Color).lerp(Color("#ffe2b8"), 0.35 * _day if not _lua else 0.0)
	_bounce.light_color = Color("#ffe3bd").lerp(Color("#5a78c8"), _night)
	_bounce.light_energy = lerpf(0.08, 0.30, _day)
	_bounce.rotation_degrees = Vector3(-38, 160, 0)
	_sky.set_shader_parameter("topo", d.ceu_topo)
	_sky.set_shader_parameter("horizonte", d.ceu_horizonte)
	_sky.set_shader_parameter("sol_cor", d.sol_cor)
	_sky.set_shader_parameter("sol_dir", to_sun)
	_sky.set_shader_parameter("sol_forca", clampf(float(d.sol), 0.0, 1.2))
	_sky.set_shader_parameter("noite", _night)
	_sky.set_shader_parameter("deriva", hora * 0.12)
	_sky.set_shader_parameter("energia", 1.0)
	env.background_energy_multiplier = (maxf(lerpf(0.45, 1.0, _day), 1.25 * float(d.ceu)) if _night > 0.0 else float(d.ceu)) * lerpf(1.0, 1.25, _day)
	env.ambient_light_color = Color("#8ea2dc").lerp(Color("#f3ead9"), _day)
	_dia_f = f
	_ceu_cor = (d.ceu_horizonte as Color).lerp(d.ceu_topo, 0.45)
	_ceu_f = lerpf(0.16, 1.3, maxf(_day, float(d.ceu) * 0.8 if float(d.sol) > 0.0 else 0.0)) * lerpf(1.0, float(d.ceu), 0.5)
	_ambient()
	_weather_light()
	env.fog_light_color = (d.ceu_horizonte as Color)
	env.fog_light_energy = lerpf(0.3, 1.0, _day)
	mirrors.follow(env)
	if _water:
		_water.set_shader_parameter("ceu", (d.ceu_horizonte as Color).lerp(d.ceu_topo, 0.45) * lerpf(0.35, 1.0, _day))
	for m in _night_mats:
		(m[0] as ShaderMaterial).set_shader_parameter("emission_strength", float(m[1]) * maxf(0.03, _night))
	_tom = (d.luminaria_cor as Color).lerp(Color.WHITE, 0.35)
	_noite_alta = 1.0 - 0.38 * smoothstep(23.0, 24.5, hora if hora > 12.0 else hora + 24.0) * (1.0 - smoothstep(5.2, 6.4, hora if hora < 12.0 else 0.0))
	_refresh_lamps()
	RenderingServer.global_shader_parameter_set("cv_night", _night)
	if absf(_probe_hour - hora) > 2.0:   # recaptura as sondas quando a luz mudou de verdade
		_probe_hour = hora
		for p in _probes:
			p.intensity = lerpf(0.8, 1.0, _night)
			p.position.y = layout.height * 0.5 + (0.002 if p.position.y <= layout.height * 0.5 else 0.0)


## tema: {nome, cores:["#..."], bpm}. As cores tingem feixes, lasers, pista e névoa.
func set_party(tema: Dictionary, ligado: bool) -> void:
	if party == null:
		return
	if not tema.is_empty():
		party.set_theme(tema)
	party.ligada = ligado
	pool_gear.theme(party.cores, ligado)


## "normal", "eliminacao", "prova" ou "confessionario".
func set_event_light(tipo: String) -> void:
	if tipo == "normal":
		_evento = "normal" if _ev_f <= 0.0 else _evento
		_ev_off = true
		_evento = "normal"
		_ev_f = 0.0
	else:
		_ev_off = false
		_evento = tipo
		_ev_f = 0.0
	if _led:
		_led.set_shader_parameter("forca", 1.5 if tipo == "prova" else 1.0)
	_refresh_lamps()

var _ev_off := true


## Telão da sala. texto aceita "\n"; ids são participantes (registre os rostos com set_face).
func _process_bolt(dt: float) -> void:
	if _bolt > 0.0:
		_bolt = maxf(0.0, _bolt - dt * (9.0 if _bolt > 0.6 else 3.0))
		if randf() < 0.12:
			_bolt = minf(1.0, _bolt + 0.35)
		_weather_light()


var _jets: Array = []


func set_showers(at: Array) -> void:
	## Água caindo e vapor em cada chuveiro ligado.
	while _jets.size() < at.size():
		var p := GPUParticles3D.new()
		p.amount = 190
		p.lifetime = 0.42
		var pm := ParticleProcessMaterial.new()
		pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
		pm.emission_sphere_radius = 0.085
		pm.direction = Vector3.DOWN
		pm.spread = 5.0
		pm.initial_velocity_min = 3.6
		pm.initial_velocity_max = 4.4
		pm.gravity = Vector3(0, -7.0, 0)
		p.process_material = pm
		var q := QuadMesh.new()
		q.size = Vector2(0.008, 0.16)
		var m := ShaderMaterial.new()
		m.shader = preload("res://assets/shaders/reality_chuva.gdshader")
		m.set_shader_parameter("claro", 1.0)
		q.material = m
		p.draw_pass_1 = q
		p.visibility_aabb = AABB(Vector3(-0.6, -2.4, -0.6), Vector3(1.2, 2.6, 1.2))
		p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(p)
		var v := preload("res://scripts/reality/view/avatar_props.gd")._smoke(12, 3.2, 0.14, 0.10)
		v.direction = Vector3.UP
		v.spread = 60.0
		v.position = Vector3(0, -1.5, 0)
		v.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		v.emission_sphere_radius = 0.35
		v.layers = ALL & ~Mirrors.LAYER
		p.add_child(v)
		_jets.append([p, v])
	for i in _jets.size():
		var on := i < at.size()
		_jets[i][0].emitting = on
		_jets[i][1].emitting = on
		if on:
			_jets[i][0].global_position = (at[i] as Vector3) + Vector3(0, 2.16, 0.0)


var _impacts := PackedVector4Array()


func splash(at: Vector3) -> void:
	if _impacts.size() == 12: _impacts.remove_at(0)
	_impacts.append(Vector4(at.x, at.z, 0.0, 1.0))


func set_swimmers(l: Array, dt := 0.0) -> void:
	if _water == null: return
	pool_gear.step(_time, dt, l, _impacts)
	if not _impacts.is_empty():
		for i in range(_impacts.size() - 1, -1, -1):
			var v := _impacts[i]
			v.z += minf(dt, 0.15)
			if v.z > 1.35: _impacts.remove_at(i)
			else:
				v.w = pow(1.0 - v.z / 1.35, 2.0)
				_impacts[i] = v
		var waves := _impacts.duplicate()
		waves.resize(12)
		_water.set_shader_parameter("impactos", waves)
		_water.set_shader_parameter("batidas", _impacts.size())
	if l.is_empty() and _swim == 0: return
	_swim = mini(8, l.size())
	var a := PackedVector4Array()
	a.resize(8)
	for i in _swim:
		a[i] = l[i]
	_water.set_shader_parameter("gente", a)
	_water.set_shader_parameter("quantos", _swim)


func set_screen(texto: String, ids: Array = []) -> void:
	screen.show_text(texto, ids, Color("#e0263c") if _evento == "eliminacao" else Color("#ff6a3c"))


func set_face(id: Variant, nome: String, tex: Texture2D = null) -> void:
	screen.faces[id] = {"nome": nome, "tex": tex}
	if id in screen.ids or id in screen.subjects:
		screen.refresh()


## Ponto da folha onde a mão de quem passa empurra a porta. INF se não há porta se abrindo à frente.
func door_hand(p: Vector3, fwd: Vector3) -> Vector3:
	for d in _doors:
		if not d.has("mao") or float(d.f) < 0.03 or float(d.f) > 0.93:
			continue
		var n: Node3D = d.n
		var at: Vector3 = n.transform * (d.mao as Vector3)
		var to := at - p
		to.y = 0.0
		if to.length() < 1.05 and to.dot(fwd) > 0.12:
			return at
	return Vector3.INF


func set_housekeeping(season: RefCounted) -> void:
	housekeeping.update(season)
	kinetics.update(season, screen)


func drive(slot: int, anim: Object, pose: String) -> void:
	kinetics.drive(slot, anim, pose)


## Posições de quem está andando pela casa: abre e fecha as portas perto delas.
func set_people(pos: PackedVector3Array) -> void:
	people = pos


func camera_points() -> Array:
	var out: Array = []
	for c: Dictionary in layout.data.get("cameras", []):
		out.append({"id": c.id, "nome": c.nome, "sala": c.sala, "pos": Vector3(c.pos[0], c.pos[1], c.pos[2]),
			"look": Vector3(c.look[0], c.look[1], c.look[2]), "fov": float(c.fov)})
	return out


## true: paredes do lado da câmera descem até 1,05 m e o teto some de cima. false: casa inteira.
func set_cutaway(on: bool) -> void:
	_cut = on
	CameraRig.cutaway_enabled = on
	RenderingServer.global_shader_parameter_set("cv_cut_height", 1.05 if on else 60.0)


## Para quem não usa o CameraRig: ponto do chão que a câmera olha (o recorte parte dele).
func set_focus(p: Vector3) -> void:
	CameraRig.focus = p
	RenderingServer.global_shader_parameter_set("cv_focus", p)


## As luminárias com sombra ao vivo são as que iluminam o quadro: as mais perto de um ponto à frente da lente,
## e nunca uma apagada. A sombra dos móveis já vem da luz calculada; estas são para as pessoas.
func _update_shadows(force := false) -> void:
	var camera := get_viewport().get_camera_3d() if is_inside_tree() else null
	var p := CameraRig.focus
	if camera != null and not CameraRig.cutaway_enabled:
		p = camera.global_position - camera.global_basis.z * 3.4
	p.y = 1.0
	if not force and _shadow_focus.distance_squared_to(p) < 0.6:
		return
	_shadow_focus = p
	var near: Array[SpotLight3D] = []
	if _shadow_budget > 0:
		near = _panels.filter(func(l: SpotLight3D) -> bool: return l.visible and l.light_energy > 0.02)
		near.sort_custom(func(a: SpotLight3D, b: SpotLight3D) -> bool:
			return a.position.distance_squared_to(p) < b.position.distance_squared_to(p))
		near.resize(mini(_shadow_budget, near.size()))
	for l in _panels:
		var on := near.has(l)
		if on != l.shadow_enabled:
			l.shadow_enabled = on


func apply_quality(q: Dictionary) -> void:
	_quality = q
	if env == null or not _built:
		return
	env.ssao_enabled = bool(q.get("ssao", true))
	var forward := RenderingServer.get_current_rendering_method() == "forward_plus"
	env.ssil_enabled = forward and bool(q.get("ssil", true))
	env.ssr_enabled = forward and bool(q.get("ssr", false))
	env.ssr_max_steps = int(q.get("ssr_passos", 32))
	env.glow_enabled = bool(q.get("glow", true))
	env.volumetric_fog_enabled = forward and bool(q.get("volumetrico", false))
	env.volumetric_fog_density = 0.006
	# luz global de verdade: a cor do piso sobe na parede, o sol que entra pela varanda ilumina o fundo da sala
	var gi := forward and bool(q.get("luz_global", false)) and not luz.ok      # a luz calculada já traz o rebote
	env.sdfgi_enabled = gi
	if gi:
		env.sdfgi_cascades = 4
		env.sdfgi_min_cell_size = 0.16
		env.sdfgi_use_occlusion = true
		env.sdfgi_bounce_feedback = 0.45
		env.sdfgi_read_sky_light = true
		env.sdfgi_energy = 0.95
		env.sdfgi_y_scale = Environment.SDFGI_Y_SCALE_75_PERCENT
	sun.shadow_caster_mask = 0xFFFFFFFF & ~SO_LAMPADA
	_gi = gi
	_ambient()
	RenderingServer.sub_surface_scattering_set_quality(RenderingServer.SUB_SURFACE_SCATTERING_QUALITY_HIGH if nivel_alto(q) else RenderingServer.SUB_SURFACE_SCATTERING_QUALITY_MEDIUM)
	RenderingServer.sub_surface_scattering_set_scale(0.055, 0.012)
	var big := int(q.get("sombra", 4096))
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if big >= 4096 else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	# dois cortes: o primeiro vai até o meio do jardim, senão a viga da pérgola fica menor que um ponto do mapa
	sun.directional_shadow_split_1 = 0.07 if big >= 4096 else 0.26
	sun.directional_shadow_split_2 = 0.18
	sun.directional_shadow_split_3 = 0.42
	sun.directional_shadow_blend_splits = big >= 4096
	_penumbra = str(q.get("aa", "")).contains("taa")
	sun.directional_shadow_max_distance = clampf(44.0 * float(q.get("sombra_dist", 1.6)), 30.0, 76.0)
	var locais := bool(q.get("sombra_luminarias", false))
	_shadow_budget = clampi(int(q.get("limite_sombras_locais", 0)), 0, _panels.size()) if locais else 0
	_update_shadows(true)
	for n in _furn_nodes:   # dentro de casa só as luminárias com sombra precisam da silhueta
		var faz: bool = n.get_meta("ext") or locais
		if n.name.begins_with("Sombra"):
			n.visible = faz
		else:
			n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if faz else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for p in _probes:
		p.visible = bool(q.get("reflexo_salao", true))
	for canteiro in _grass:
		canteiro.visible = bool(q.get("detalhes", true))
		if canteiro.get_meta("longe"):
			canteiro.visibility_range_end = float(q.get("grama_m", 26.0)) + 8.0
		canteiro.multimesh.visible_instance_count = int(canteiro.multimesh.instance_count * clampf(float(q.get("grama", 1.0)), 0.0, 1.0))
	var nivel := 0 if big <= 1024 else (1 if big <= 2048 else (2 if big <= 4096 else 3))
	if _water:
		_water.set_shader_parameter("reflexos", [0, 6, 10, 16][nivel])
		pool_mirror.setup(_pool, _water, env, nivel)
	mirrors.setup(env, [0, 0, 1, 2][nivel], 640 if nivel < 3 else 960)
	if party:
		party.quality(nivel)
	mirrors.follow(env)


## Pedra de bancada contínua (o mármore do catálogo tingido), sem junta de ladrilho.
func stone(hex: String, cut := 0) -> Material:
	var key := "pedra%s%d" % [hex, cut]
	if not _shared.has(key):
		var m: ShaderMaterial = Mats.surface("pedra_bancada", cut).duplicate()
		m.set_shader_parameter("color_a", Color(hex))
		m.set_shader_parameter("color_b", Color(hex).darkened(0.25))
		m.set_shader_parameter("rough", 0.17)
		var mp: Vector4 = m.get_shader_parameter("map_params")
		m.set_shader_parameter("map_params", Vector4(1.7, mp.y, 0.55, 0.10))
		_shared[key] = m
	return _shared[key]


## Folha de porta: montantes, travessas e dois painéis rebaixados com moldura; maçaneta de alavanca com roseta,
## fechadura e dobradiças. `e` é a direção da folha a partir da dobradiça.
func _leaf(mb: MeshBatch, e: Vector3, across: Vector3, w: float, dh: float, mat: Material, entrada: bool) -> void:
	var b := Basis(e, Vector3.UP, across)
	var put := func(x: float, y: float, z: float, s: Vector3, r: float, m: Material, col := Color.WHITE) -> void:
		mb.rbox(Transform3D(b, b * Vector3(x, y, z)), s, r, m, col, 1)
	var h := dh - 0.04
	const E := 0.044
	const MT := 0.105
	put.call(MT * 0.5, h * 0.5 + 0.012, 0, Vector3(MT, h, E), 0.003, mat)
	put.call(w - MT * 0.5 - 0.005, h * 0.5 + 0.012, 0, Vector3(MT, h, E), 0.003, mat)
	var trav: Array = [[0.10, 0.20], [0.98, 0.13], [h - 0.05, 0.12]]
	for t: Array in trav:
		put.call(w * 0.5, t[0], 0, Vector3(w - MT * 2.0, t[1], E), 0.003, mat)
	for k in 2:
		var y0: float = float(trav[k][0]) + float(trav[k][1]) * 0.5
		var y1: float = float(trav[k + 1][0]) - float(trav[k + 1][1]) * 0.5
		var pw := w - MT * 2.0 - 0.005
		put.call(w * 0.5, (y0 + y1) * 0.5, 0, Vector3(pw, y1 - y0, 0.018), 0.0, mat, Color(0.90, 0.90, 0.90))
		put.call(w * 0.5, (y0 + y1) * 0.5, 0, Vector3(pw - 0.11, y1 - y0 - 0.11, 0.032), 0.007, mat, Color(1.03, 1.03, 1.03))
		for s: float in [-1, 1]:     # moldura que faz sombra em volta do painel
			for f: float in [-1, 1]:
				put.call(w * 0.5 + f * (pw * 0.5 - 0.008), (y0 + y1) * 0.5, s * 0.014, Vector3(0.014, y1 - y0, 0.014), 0.005, mat, Color(0.96, 0.96, 0.96))
				put.call(w * 0.5, (y0 + y1) * 0.5 + f * ((y1 - y0) * 0.5 - 0.008), s * 0.014, Vector3(pw, 0.014, 0.014), 0.005, mat, Color(0.96, 0.96, 0.96))
	var lat := Mats.surface("latao_escovado", 1)
	for s: float in [-1, 1]:
		var z := s * (E * 0.5)
		var o := b * Vector3(w - 0.058, 1.05, z)
		var fora := Transform3D(Basis(e, across * s, Vector3.UP), o)
		mb.cyl(fora, 0.026, 0.025, 0.007, lat, Color.WHITE, 20)
		mb.cyl(fora, 0.010, 0.010, 0.046, lat, Color.WHITE, 12)
		mb.tube(PackedVector3Array([b * Vector3(w - 0.054, 1.05, z + s * 0.046), b * Vector3(w - 0.10, 1.051, z + s * 0.050), b * Vector3(w - 0.175, 1.047, z + s * 0.046)]), PackedFloat32Array([0.0105, 0.0095, 0.0080]), lat, Color.WHITE, 8)
		mb.cyl(Transform3D(fora.basis, b * Vector3(w - 0.058, 0.965, z)), 0.017, 0.016, 0.005, lat, Color.WHITE, 16)
		put.call(w - 0.058, 0.963, z + s * 0.0055, Vector3(0.004, 0.014, 0.001), 0.0, Mats.surface("metal_preto", 1))
		if entrada:
			put.call(w * 0.5, dh * 0.5, z + s * 0.002, Vector3(0.012, dh - 0.3, 0.004), 0.0, Props._glow("#ffd15a", 2.6, 1))
	for y: float in [0.24, 1.10, dh - 0.24]:
		mb.cyl(Transform3D(Basis.IDENTITY, b * Vector3(0.0, y - 0.045, 0.024)), 0.007, 0.007, 0.09, lat, Color.WHITE, 8)


## Forro: sanca que esconde a fita de LED, vigas de madeira na sala, junta de gesso nos quartos, grelha de ar,
## detector de fumaça e os microfones do programa pendurados.
func _ceiling_detail(under: MeshBatch) -> void:
	var y := layout.height
	var gesso := Mats.surface({"p": "liso", "a": "#e9dfcd", "r": 0.94, "bump": 0, "v": 0.1})
	var viga := Mats.surface({"p": "folheado", "a": "#9a8568", "b": "#6f5b42", "s": 1.0, "r": 0.7})
	var preto := Mats.surface("metal_preto")
	var branco := Mats.surface({"p": "liso", "a": "#efece6", "r": 0.5, "bump": 0, "v": 0.1})
	var espuma := Mats.surface({"p": "carpete", "a": "#24252a", "s": 0.2})
	for letter: String in layout.rooms:
		if _is_ext(letter):
			continue
		var b := Rect2(_room_bounds[letter])
		var m := b.get_center()
		var madeira := letter in "SJL"
		if letter in "ABLXCHMS":
			for s: float in [-1, 1]:
				under.rbox(Transform3D(Basis.IDENTITY, Vector3(m.x, y - 0.045, m.y + s * (b.size.y * 0.5 - 0.20))), Vector3(b.size.x - 0.36, 0.09, 0.07), 0.008, viga if madeira else gesso, Color.WHITE, 1)
				if letter != "S":
					under.rbox(Transform3D(Basis.IDENTITY, Vector3(m.x + s * (b.size.x * 0.5 - 0.20), y - 0.045, m.y)), Vector3(0.07, 0.09, b.size.y - 0.36), 0.008, viga if madeira else gesso, Color.WHITE, 1)
		elif letter in "KWDV":      # roda-teto
			for s: float in [-1, 1]:
				under.rbox(Transform3D(Basis.IDENTITY, Vector3(m.x, y - 0.03, m.y + s * (b.size.y * 0.5 - 0.10))), Vector3(b.size.x - 0.15, 0.06, 0.05), 0.012, gesso, Color.WHITE, 2)
				if letter != "K":
					under.rbox(Transform3D(Basis.IDENTITY, Vector3(m.x + s * (b.size.x * 0.5 - 0.10), y - 0.03, m.y)), Vector3(0.05, 0.06, b.size.y - 0.15), 0.012, gesso, Color.WHITE, 2)
		if letter in "SJ":          # vigas aparentes entre as luminárias
			var nx := maxi(1, roundi(b.size.x / float(TETO[letter][0])))
			for i in nx + 1:
				var x := b.position.x + b.size.x * float(i) / nx
				if letter == "J" and i == nx:
					continue
				under.rbox(Transform3D(Basis.IDENTITY, Vector3(clampf(x, b.position.x + 0.10, b.end.x - 0.12), y - 0.065, m.y)), Vector3(0.14, 0.13, b.size.y - 0.24), 0.008, viga, Color.WHITE, 1)
		# grelha do ar-condicionado
		var g := Vector3(m.x + (0.9 if b.size.x > 4.0 else 0.0), y - 0.006, m.y + b.size.y * 0.12)
		for s: float in [-1, 1]:
			under.rbox(Transform3D(Basis.IDENTITY, g + Vector3(0, 0, s * 0.105)), Vector3(0.92, 0.016, 0.030), 0.004, branco, Color.WHITE, 1)
			under.rbox(Transform3D(Basis.IDENTITY, g + Vector3(s * 0.445, 0, 0)), Vector3(0.030, 0.016, 0.20), 0.004, branco, Color.WHITE, 1)
		under.box(Transform3D(Basis.IDENTITY, g + Vector3(0, 0.004, 0)), Vector3(0.88, 0.004, 0.19), preto)
		for k in 6:
			under.box(Transform3D(Basis(Vector3.RIGHT, 0.6), g + Vector3(0, -0.002, -0.075 + k * 0.030)), Vector3(0.87, 0.003, 0.024), branco)
		# detector de fumaça
		var f := Transform3D(Basis(Vector3.RIGHT, PI), Vector3(m.x - 0.9, y, m.y - b.size.y * 0.15))
		Props._torno({"mb": under}, f, [Vector2(0.055, 0.0), Vector2(0.055, 0.014), Vector2(0.040, 0.022), Vector2(0.034, 0.034), Vector2(0.001, 0.036)], branco, Color.WHITE, 20)
		# microfones: cabo, cápsula e espuma; em toda sala, como num estúdio
		var nm := 3 if letter in "SHJK" else (2 if b.get_area() > 40.0 else 1)
		for k in nm:
			var u := (k + 0.5) / nm - 0.5
			var p := Vector3(m.x + (u * b.size.x if b.size.x >= b.size.y else 0.45), y, m.y + (u * b.size.y if b.size.x < b.size.y else 0.45))
			under.cyl(Transform3D(Basis.IDENTITY, p - Vector3.UP * 0.016), 0.034, 0.038, 0.016, preto, Color.WHITE, 16)
			under.cyl(Transform3D(Basis.IDENTITY, p - Vector3.UP * 0.27), 0.0025, 0.0025, 0.26, preto, Color.WHITE, 5)
			under.cyl(Transform3D(Basis.IDENTITY, p - Vector3.UP * 0.33), 0.009, 0.009, 0.07, preto, Color.WHITE, 10)
			under.sphere(Transform3D(Basis.IDENTITY, p - Vector3.UP * 0.365), Vector3(0.021, 0.042, 0.021), espuma, Color.WHITE, 8, 12)


## Câmera de TV na parede ou no poste: braço articulado, caixa com viseira, lente com anéis e luz de no ar.
func _tv_cam(mb: MeshBatch, p: Vector3, dir: Vector3, cut: int, teto: float) -> void:
	var preto := Mats.surface("metal_preto", cut)
	var casco := Mats.surface("plastico_branco_fosco", cut)
	var bs := Basis.looking_at(dir)
	var at := func(o: Vector3) -> Transform3D: return Transform3D(bs, p + bs * o)
	mb.rbox(at.call(Vector3(0, 0, 0.0)), Vector3(0.105, 0.095, 0.20), 0.016, casco, Color.WHITE, 2)
	mb.rbox(at.call(Vector3(0, 0.054, -0.025)), Vector3(0.122, 0.007, 0.27), 0.003, casco, Color.WHITE, 1)
	mb.box(at.call(Vector3(0, 0, -0.101)), Vector3(0.088, 0.080, 0.003), preto)
	var tb := bs * Basis(Vector3.RIGHT, -PI * 0.5)
	for q: Array in [[0.100, 0.040, 0.040, 0.030], [0.130, 0.043, 0.043, 0.012], [0.142, 0.038, 0.040, 0.020]]:
		mb.cyl(Transform3D(tb, p + dir * float(q[0])), q[1], q[2], q[3], preto, Color.WHITE, 20)
	mb.sphere(Transform3D(tb, p + dir * 0.158), Vector3(0.032, 0.009, 0.032), Mats.surface("vidro_escuro", cut), Color.WHITE, 5, 18, 0.0, 1.0)
	mb.sphere(at.call(Vector3(0.036, 0.034, -0.103)), Vector3.ONE * 0.006, Props._glow("#ff2a2a", 4.0, cut), Color.WHITE, 4, 6)
	mb.sphere(at.call(Vector3(0, 0.070, 0.03)), Vector3.ONE * 0.024, preto, Color.WHITE, 6, 12)
	var base := p + bs * Vector3(0, 0.070, 0.03)
	if teto > 0.0:
		mb.cyl(Transform3D(Basis.IDENTITY, base), 0.012, 0.012, maxf(0.02, teto - base.y), preto, Color.WHITE, 10)
		mb.cyl(Transform3D(Basis.IDENTITY, Vector3(base.x, teto - 0.012, base.z)), 0.040, 0.040, 0.012, preto, Color.WHITE, 16)
	else:
		mb.cyl(Transform3D(Basis.IDENTITY, Vector3(p.x, 0, p.z)), 0.045, 0.035, p.y - 0.05, preto, Color.WHITE, 12)
		mb.cyl(Transform3D(Basis.IDENTITY, Vector3(p.x, 0, p.z)), 0.10, 0.10, 0.012, preto, Color.WHITE, 16)


## O que mora nas paredes: galeria do corredor, chapéus, tapeçaria, cabideiro, prateleira, lousa e relógio.
func _decor() -> void:
	for q: Array in [
		["H", 3.0, 8.92, 180, "quadro", 1.2, 0.9], ["H", 7.6, 8.92, 180, "quadro", 1.5, 0.9], ["H", 14.8, 8.92, 180, "quadro", 1.0, 1.1], ["H", 16.2, 8.92, 180, "quadro", 1.0, 1.1], ["H", 19.0, 8.92, 180, "quadro", 1.6, 0.9],
		["H", 28.0, 8.92, 180, "quadro", 1.4, 0.95], ["H", 30.0, 8.92, 180, "quadro", 1.0, 1.1], ["H", 37.6, 8.92, 180, "quadro", 1.6, 0.9],
		["L", 34.92, 4.0, 270, "quadro", 1.7, 1.0], ["L", 33.4, 6.92, 180, "prateleira"], ["L", 28.08, 1.9, 90, "tapecaria", "#c99a3c"],
		["A", 9.92, 1.1, 270, "tapecaria", "#d98a5b"], ["A", 9.92, 5.7, 270, "cabideiro"], ["A", 0.08, 5.6, 90, "prateleira"], ["A", 4.6, 6.92, 180, "chapeus"],
		["B", 10.08, 1.1, 90, "tapecaria", "#5f8a4a"], ["B", 10.08, 5.7, 90, "cabideiro"], ["B", 19.92, 5.6, 270, "prateleira"], ["B", 15.3, 6.92, 180, "chapeus"],
		["X", 35.08, 5.0, 90, "relogio"], ["W", 25.7, 6.92, 180, "cabideiro"], ["K", 5.08, 11.75, 90, "lousa"], ["K", 12.5, 9.08, 0, "relogio"], ["M", 36.6, 9.08, 0, "relogio"], ["V", 3.6, 13.08, 0, "prateleira"],
		["C", 41.0, 6.92, 180, "no_ar"], ["H", 41.5, 7.08, 0, "no_ar"], ["X", 35.08, 3.05, 90, "monitores"], ["L", 28.08, 5.25, 90, "tv"],
		["A", 6.7, 6.92, 180, "split"], ["B", 13.3, 6.92, 180, "split"], ["L", 29.6, 6.92, 180, "split"], ["X", 39.92, 2.4, 270, "split"], ["M", 38.6, 9.08, 0, "split"], ["C", 43.92, 1.7, 270, "split"],
		["A", 9.0, 0.08, 0, "escuta"], ["B", 11.0, 0.08, 0, "escuta"], ["K", 12.0, 9.08, 0, "escuta"], ["S", 32.4, 9.08, 0, "escuta"], ["J", 14.4, 9.08, 0, "escuta"], ["W", 27.92, 6.2, 270, "escuta"], ["X", 39.4, 0.08, 0, "escuta"], ["L", 34.3, 0.08, 0, "escuta"], ["M", 36.9, 9.08, 0, "escuta"], ["C", 40.08, 2.3, 90, "escuta"], ["H", 22.0, 7.08, 0, "escuta"],
		["D", 1.5, 9.08, 0, "placa", "VIP"], ["D", 3.7, 9.08, 0, "placa", "!BÁSICO"], ["W", 24.55, 0.08, 0, "placa", "BANHO: 5 MINUTOS"], ["V", 1.55, 17.92, 180, "escala"], ["V", 0.08, 14.2, 90, "tabua"], ["V", 4.55, 13.08, 0, "cestos"],
		["M", 43.92, 10.95, 270, "treino"], ["R", 43.92, 29.0, 270, "chevrons", "RESISTÊNCIA"], ["R", 31.08, 29.6, 90, "chevrons", "VELOCIDADE"]]:
		var room: String = q[0]
		_cur_room = room
		var rng := RandomNumberGenerator.new()
		rng.seed = hash("%s%.1f%.1f" % [q[4], q[1], q[2]])
		var mb: MeshBatch = _walls_mb[room]
		var c := {"mb": mb, "wall": mb, "f": {"forma": "r_quadro", "mat": {"moldura": "moldura_preta" if room != "L" else "latao_escovado"}, "tam": [], "def": {}}, "xf": Transform3D(Basis(Vector3.UP, deg_to_rad(q[3])), Vector3(q[1], 0, q[2])),
			"rng": rng, "h": layout.height, "casa": self, "room": room, "p": {"larg": q[5], "alt": q[6]} if q[4] == "quadro" else {}}
		Props.decor(c, q[4], str(q[5]) if q.size() > 5 else "")


## Letra pintada (sem luz) na malha da sala: placa, lousa, etiqueta.
func letters(xf: Transform3D, texto: String, tam: float, cor: Color, meio := true) -> void:
	var t := TextMesh.new()
	t.text = texto
	t.font = FONT if texto == texto.to_upper() else preload("res://assets/fonts/Barlow-SemiBold.ttf")
	if texto.is_valid_int():
		t.font = preload("res://assets/fonts/BarlowCondensed-Bold.ttf")      # nas outras duas o "2" não fecha a malha
	t.font_size = 48
	t.pixel_size = tam / 34.0
	t.depth = 0.0
	t.curve_step = 1.0
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if meio else HORIZONTAL_ALIGNMENT_LEFT
	var arr := t.get_mesh_arrays()
	if arr.is_empty() or arr[Mesh.ARRAY_VERTEX] == null:
		return
	var s: Dictionary = (_walls_mb[_cur_room] as MeshBatch)._s(Mats.surface({"p": "liso", "a": "#ffffff", "r": 0.8, "bump": 0, "v": 0.6}, 1))
	var base: int = s["v"].size()
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var lin := cor.srgb_to_linear()
	for i in v.size():
		(_walls_mb[_cur_room] as MeshBatch)._vert(s, xf * v[i], (xf.basis * n[i]).normalized(), lin)
	var idx := PackedInt32Array()
	for i: int in arr[Mesh.ARRAY_INDEX]:
		idx.append(base + i)
	s["i"].append_array(idx)
