class_name CostaVerde
extends Node3D
## O mapa inteiro do estado de Costa Verde, carregado em células de 250 m em volta da câmera.
## Cada célula (relevo, vias, prédios gerados, plantas, postes, colisão) é montada numa thread
## (WorldCell.build) e só vira nó na thread principal, aos poucos, sem travar o jogo. Também
## cuida do mar (um plano que acompanha a câmera), dos rios e dos lagos. A fatia de Porto Aurora
## feita à mão continua no meio; o mapa gerado encosta nela.

const R_LOAD := 2            ## células carregadas em volta do foco (5 × 5 = 1,25 km)
const R_KEEP := 3            ## descarrega o que passar disso
const MAX_TASKS := 3
const SUB := 2               ## plantas divididas em 2 × 2 blocos por célula (corte por câmera)
const PROPS_NEAR := 125.0     ## bancos, postes e placas com todas as peças até aqui; depois, a malha simples
const NO_SHADOW := ["capim", "capim_alto", "capim_serra", "capim_baixo", "soja", "cana", "arbusto", "arbusto_seco", "rocha", "samambaia", "samambaia_alta", "bromelia", "toco", "horta", "taboa"]
const WATER_COLORS := {
	"barrento": [Color(0.55, 0.45, 0.30), Color(0.33, 0.25, 0.15)],
	"escuro": [Color(0.32, 0.22, 0.12), Color(0.07, 0.05, 0.04)],
	"poluido": [Color(0.42, 0.44, 0.33), Color(0.18, 0.2, 0.14)],
	"verde": [Color(0.32, 0.52, 0.42), Color(0.08, 0.2, 0.18)],
	"lago": [Color(0.3, 0.58, 0.6), Color(0.05, 0.2, 0.28)],
}
const GROUND_BY_STYLE := {
	"favela": 1, "palafitas": 1,
	"mansoes": 2, "casas_nobres": 2, "campus": 2, "superquadra": 2, "eixo": 2, "parque": 2, "alpino": 2, "condominio": 2,
	"centro_historico": 3, "centro_alto": 3, "orla_alta": 3, "torres": 3,
	"industrial": 4, "porto": 4, "aeroporto": 4,
}
const SIGN_FONT := preload("res://assets/fonts/BarlowCondensed-Bold.ttf")
const WATER_MURK := {"barrento": 0.85, "escuro": 0.6, "poluido": 0.75, "verde": 0.35, "lago": 0.15}

var data := WorldData.new()
var veg := Vegetation.new()
var focus := Vector3.ZERO
var ready_ok := false
var cells: Dictionary = {}           # Vector2i -> Cell
var _tasks: Dictionary = {}          # Vector2i -> id da tarefa
var _done: Array = []                # [Vector2i, WorldCell, Dictionary multimesh, número do pedido]
var _mutex := Mutex.new()
var _urgent: Dictionary = {}         # Vector2i -> true: tarefa de alta prioridade (teleporte)
var _task_seq: Dictionary = {}       # Vector2i -> número do pedido atual (vai junto no resultado)
var _seq := 0
var _orphans: Array[int] = []        # tarefas de fundo trocadas por uma urgente; esperadas quando acabam
var _timing: Dictionary = {}         # Vector2i -> [pedida, começou, terminou] em µs (diagnóstico do teleporte)
var _stream_center := Vector2i(1 << 20, 0)
var _stream_dirty := true
var _data_task := -1
var _initial_quality: Dictionary = {}
var m_terrain: ShaderMaterial
var m_road: ShaderMaterial
var m_facade: ShaderMaterial
var glow_mesh: Mesh                    ## disco no chão que acende à noite embaixo dos postes
var _pole_meshes: Dictionary = {}      ## id do poste -> Mesh
var m_trail: Material
var m_fall: ShaderMaterial
var m_flame: ShaderMaterial
var _water_mats: Dictionary = {}     # "tipo|correnteza" -> material das lagoas e poços
var ocean: MeshInstance3D
var far: MeshInstance3D
var _map_tex: ImageTexture
var m_far: ShaderMaterial
const FAR_STEP := 5            ## relevo distante: 1 vértice a cada 5 pixels (100 m)
var _shapes_trunk: Dictionary = {}   # raio em cm -> CylinderShape3D
var stats := {"cells": 0, "ms_build": 0.0, "ms_inst": 0.0}


class Cell:
	var key: Vector2i
	var root: Node3D
	var body: StaticBody3D
	var road_grid: Dictionary = {}
	var heights: PackedFloat32Array
	var side: int
	var step: float
	var occupied: PackedByteArray  ## onde não nasce capim (WorldCell.occ)
	var lights: Array = []
	var storefronts: PackedVector4Array
	var bus_stops: Array = []    ## Transform3D dos abrigos de ônibus (RoadService)
	var sign_bids: Array = []   ## prédios com letreiro de parede nesta célula
	var outdoor_gym: Array = []  ## aparelhos realmente instalados nas praças


## Letreiro de parede dos prédios de serviço: id do prédio -> textos (Label3D) nas células montadas.
## Some quando o prédio de perto monta (InteriorStreamer), que traz o próprio letreiro.
var _sign_nodes := {}
var _sign_hidden := {}


func preload_data() -> void:
	# Só um WorldData isolado é escrito pela tarefa. O terreno da cidade, a árvore e os
	# materiais só serão ligados em setup, na thread principal e depois da espera.
	if _data_task < 0 and not data.ok:
		CarCatalog.cfg()   # lido aqui para a tarefa não abrir o arquivo em outra thread
		_data_task = WorkerThreadPool.add_task(data.load_all, false, "dados_do_estado")


func data_ready() -> bool:
	return _data_task < 0 or WorkerThreadPool.is_task_completed(_data_task)


func setup(pa_terrain: Terrain, city_root: Node3D) -> bool:
	name = "CostaVerde"
	var t0 := Time.get_ticks_msec()
	if _data_task >= 0:
		WorkerThreadPool.wait_for_task_completion(_data_task)
		_data_task = -1
		if not data.ok:
			return false
	elif not data.load_all():
		return false
	data.pa_terrain = pa_terrain
	if pa_terrain:
		pa_terrain.region = self
	# As primeiras nove células ficam prontas antes da cena de atmosfera. Elas também
	# precisam respeitar a distância e a sombra das plantas escolhidas no menu.
	if not Atmosphere.current:
		var config: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/atmosphere.json"))
		if config is Dictionary:
			var level := str(DB.cfg("grafico.qualidade", config.get("qualidade_padrao", "alta")))
			_initial_quality = config.get("qualidade", {}).get(level, {})
	veg.load_defs()
	veg.build_meshes()
	# quem é hospital, delegacia, escola... antes da primeira célula (as threads só leem)
	WorldCell.prepare_services(data)
	_materials()
	glow_mesh = _make_glow_mesh()
	_ocean()
	# O mar com empuxo está em Oceano/mar. O plano geral abre espaço
	# para ele só na baía, sem duas superfícies brigando na mesma costa.
	if city_root:
		var local_sea := city_root.get_node_or_null("Oceano") as Ocean
		if local_sea:
			local_sea.connect_world_sea(ocean.material_override as ShaderMaterial)
	_far_terrain()
	_rivers()
	_lakes()
	ready_ok = true
	print("[costa_verde] dados prontos em %d ms" % (Time.get_ticks_msec() - t0))
	return true


func _materials() -> void:
	m_terrain = ShaderMaterial.new()
	m_terrain.shader = load("res://assets/shaders/terrain_world.gdshader")
	Mats.bind_regions(m_terrain)
	Mats.bind_paving(m_terrain)
	Terrain.bind_sand(m_terrain)
	m_terrain.set_shader_parameter("relevo_tex", ImageTexture.create_from_image(data.relevo_img))
	m_terrain.set_shader_parameter("world_rect", Vector4(data.x0, data.z0, data.res, 0.0))
	m_terrain.set_shader_parameter("world_size", Vector2(data.w, data.h))
	m_terrain.set_shader_parameter("sea_level", data.sea_level)
	m_terrain.set_shader_parameter("district_kind_tex", _district_kinds())
	m_road = ShaderMaterial.new()
	m_road.shader = load("res://assets/shaders/road.gdshader")
	RoadSurface.bind_asphalt(m_road)
	Mats.bind_paving(m_road)
	const GRAVEL := "res://assets/textures/vias/gravel_road"
	m_road.set_shader_parameter("gravel_base", load(GRAVEL + "_diff_1k.jpg"))
	m_road.set_shader_parameter("gravel_normal", load(GRAVEL + "_nor_gl_1k.jpg"))
	m_road.set_shader_parameter("gravel_rough", load(GRAVEL + "_rough_1k.jpg"))
	m_facade = ShaderMaterial.new()
	m_facade.shader = load("res://assets/shaders/facade.gdshader")
	Mats.bind_regions(m_facade)
	Mats.bind_masonry(m_facade, true, true)
	# a cor da trilha vem do vértice; o relevo é o da terra do chão em volta
	m_trail = Mats.surface({"p": "terra", "a": "#ffffff", "b": "#d9cdbd"})
	m_fall = ShaderMaterial.new()
	m_fall.shader = load("res://assets/shaders/cachoeira.gdshader")
	m_flame = ShaderMaterial.new()
	m_flame.shader = load("res://assets/shaders/chama.gdshader")


func _district_kinds() -> ImageTexture:
	## Chão urbano de cada bairro (pelo estilo): 0 quintal, 1 favela, 2 gramado, 3 calçado, 4 pátio.
	var img := Image.create(256, 1, false, Image.FORMAT_R8)
	for i in data.districts.size():
		var k := int(GROUND_BY_STYLE.get(String((data.districts[i] as Dictionary).get("estilo", "")), 0))
		img.set_pixel(mini(i + 1, 255), 0, Color8(k, 0, 0))
	return ImageTexture.create_from_image(img)


# ------------------------------------------------------------------ água

func _water_mat(kind: String, flow := 0.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/shaders/water_world.gdshader")
	if WATER_COLORS.has(kind):
		var cc: Array = WATER_COLORS[kind]
		m.set_shader_parameter("shallow", cc[0])
		m.set_shader_parameter("deep", cc[1])
		m.set_shader_parameter("depth_scale", 1.4 if kind in ["barrento", "escuro", "poluido"] else 0.7)
		m.set_shader_parameter("murk", float(WATER_MURK.get(kind, 0.2)))
		m.set_shader_parameter("still", 1.0)
		m.set_shader_parameter("flow", flow)
		if flow > 0.0:
			# O mar já cobre a foz. Desenha a correnteza depois dele para a
			# transparência revelar a água da praia ao longo das margens.
			m.render_priority = 1
	return m


func _far_terrain() -> void:
	## Malha grossa do estado inteiro, por baixo das células: o que está longe da câmera (vista
	## do alto, mapa, horizonte) nunca fica buraco. Some onde a célula de verdade já chegou.
	var cols := (data.w - 1) / FAR_STEP + 1
	var rows := (data.h - 1) / FAR_STEP + 1
	var verts := PackedVector3Array()
	verts.resize(cols * rows)
	var hs := PackedFloat32Array()
	hs.resize(cols * rows)
	for j in rows:
		for i in cols:
			hs[j * cols + i] = data._hpx(i * FAR_STEP, j * FAR_STEP) - 0.6
	var norms := PackedVector3Array()
	norms.resize(cols * rows)
	var st := data.res * FAR_STEP
	for j in rows:
		for i in cols:
			var k := j * cols + i
			verts[k] = Vector3(data.x0 + i * st, hs[k], data.z0 + j * st)
			var hl := hs[j * cols + maxi(i - 1, 0)]
			var hr := hs[j * cols + mini(i + 1, cols - 1)]
			var hu := hs[maxi(j - 1, 0) * cols + i]
			var hd := hs[mini(j + 1, rows - 1) * cols + i]
			norms[k] = Vector3(hl - hr, 2.0 * st, hu - hd).normalized()
	var idx := PackedInt32Array()
	for j in rows - 1:
		for i in cols - 1:
			var a := j * cols + i
			# só onde há terra (fundo do mar fica por conta do plano d'água)
			if maxf(maxf(hs[a], hs[a + 1]), maxf(hs[a + cols], hs[a + cols + 1])) < data.sea_level - 6.0:
				continue
			idx.append_array([a, a + 1, a + cols, a + 1, a + cols + 1, a + cols])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_INDEX] = idx
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	m_far = m_terrain.duplicate() as ShaderMaterial
	m_far.set_shader_parameter("bump_strength", 0.4)
	m_far.set_shader_parameter("canopy", 1.0)
	m_far.set_shader_parameter("hole_b", Vector4(data.pa_rect.position.x, data.pa_rect.position.y, data.pa_rect.end.x, data.pa_rect.end.y))
	am.surface_set_material(0, m_far)
	far = MeshInstance3D.new()
	far.name = "relevo_distante"
	far.mesh = am
	far.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(far)


## Altura da malha do relevo distante (dois triângulos por quadrado de 100 m).
func far_height(x: float, z: float) -> float:
	var st := data.res * FAR_STEP
	var fx := clampf((x - data.x0) / st, 0.0, float((data.w - 1) / FAR_STEP) - 0.001)
	var fz := clampf((z - data.z0) / st, 0.0, float((data.h - 1) / FAR_STEP) - 0.001)
	var i := int(fx)
	var j := int(fz)
	var u := fx - i
	var v := fz - j
	var b := data._hpx((i + 1) * FAR_STEP, j * FAR_STEP)
	var c := data._hpx(i * FAR_STEP, (j + 1) * FAR_STEP)
	if u + v <= 1.0:
		var a := data._hpx(i * FAR_STEP, j * FAR_STEP)
		return a + (b - a) * u + (c - a) * v - 0.6
	var d := data._hpx((i + 1) * FAR_STEP, (j + 1) * FAR_STEP)
	return d + (c - d) * (1.0 - u) + (b - d) * (1.0 - v) - 0.6


func _update_far_hole(c0: Vector2i) -> void:
	## Abre o buraco do relevo distante no maior quadrado de células já montadas em volta do foco.
	var r := -1
	for rr in R_LOAD + 1:
		var full := true
		for dz in range(-rr, rr + 1):
			for dx in range(-rr, rr + 1):
				var k := c0 + Vector2i(dx, dz)
				if not cells.has(k) and _inside(k):
					full = false
					break
			if not full:
				break
		if not full:
			break
		r = rr
	if r < 0:
		m_far.set_shader_parameter("hole_a", Vector4.ZERO)
		return
	var cs := WorldData.CELL
	m_far.set_shader_parameter("hole_a", Vector4((c0.x - r) * cs, (c0.y - r) * cs, (c0.x + r + 1) * cs, (c0.y + r + 1) * cs))


func _ocean() -> void:
	ocean = MeshInstance3D.new()
	ocean.name = "mar"
	# A malha de 50 m não resolve cristas perto do observador. Passo
	# múltiplo de 2 no centro, sem densificar os 8 km do horizonte.
	var fine := 4.0 if str(DB.cfg("grafico.qualidade", "alta")) == "baixa" else 2.0
	ocean.mesh = Ocean._lod_mesh(68.0, fine, 64.0, 4000.0)
	ocean.extra_cull_margin = 2.0
	ocean.material_override = _water_mat("mar")
	ocean.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ocean.position = Vector3(0, data.sea_level, 0)
	add_child(ocean)


func _rivers() -> void:
	var holder := Node3D.new()
	holder.name = "rios"
	add_child(holder)
	for r: Dictionary in data.meta.get("rios", []):
		var pts: Array = r["pts"]
		var mat := _water_mat(String(r.get("cor", "verde")), 0.8)
		# metros ao longo do rio (UV.y), para a correnteza andar no sentido da foz
		var arcs := PackedFloat32Array([0.0])
		for i in range(1, pts.size()):
			arcs.append(arcs[i - 1] + Vector2(float(pts[i][0]) - float(pts[i - 1][0]), float(pts[i][1]) - float(pts[i - 1][1])).length())
		# trechos que viraram cachoeira (Wilds) saem do rio: lá a água é a dos poços e quedas
		var skip: Array = data.wilds.river_skip.get(String(r.get("nome", "")), []) if data.wilds else []
		var start := 0
		while start < pts.size() - 1:
			for sk: Array in skip:
				if start >= int(sk[0]) and start < int(sk[1]):
					start = int(sk[1])
			if start >= pts.size() - 1:
				break
			var end := mini(start + 40, pts.size() - 1)
			for sk: Array in skip:
				if int(sk[0]) > start and int(sk[0]) < end:
					end = int(sk[0])
			var g := GeoBuf.new()
			for i in range(start, end + 1):
				var p: Array = pts[i]
				var a: Array = pts[maxi(i - 1, 0)]
				var b: Array = pts[mini(i + 1, pts.size() - 1)]
				var t := Vector2(float(b[0]) - float(a[0]), float(b[1]) - float(a[1])).normalized()
				var nrm := Vector3(-t.y, 0, t.x)
				var hw := float(p[3]) * 0.5 + 1.5
				var y := maxf(float(p[2]), data.sea_level + 0.04) + 0.02
				var c := Vector3(float(p[0]), y, float(p[1]))
				# Quando o rio chega ao nível do mar a lâmina da praia assume
				# a superfície. Evita uma faixa retangular sobre a arrebentação.
				var bank := Vector2(hw, clampf((float(p[2]) - data.sea_level) / 0.65, 0.0, 1.0))
				g.vert(c - nrm * hw, Vector3.UP, Color.WHITE, Vector2(-hw, arcs[i]), bank)
				g.vert(c + nrm * hw, Vector3.UP, Color.WHITE, Vector2(hw, arcs[i]), bank)
			for k in end - start:
				var q := k * 2
				g.idx.append_array([q, q + 2, q + 1, q + 1, q + 2, q + 3])
			var mi := MeshInstance3D.new()
			mi.mesh = g.to_mesh(mat)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			holder.add_child(mi)
			start = end


func _lakes() -> void:
	var holder := Node3D.new()
	holder.name = "lagos"
	add_child(holder)
	var mat := _water_mat("lago")
	for l: Dictionary in data.meta.get("lagos", []):
		var poly := PackedVector2Array()
		for p: Array in l["pts"]:
			poly.append(Vector2(float(p[0]), float(p[1])))
		if poly.size() > 2 and poly[0].distance_to(poly[poly.size() - 1]) < 1.0:
			poly.remove_at(poly.size() - 1)
		var tri := Geometry2D.triangulate_polygon(poly)
		if tri.is_empty():
			poly.reverse()
			tri = Geometry2D.triangulate_polygon(poly)
		if tri.is_empty():
			push_warning("lago sem triângulos: %s" % l.get("nome", ""))
			continue
		var y := float(l["nivel"]) + 0.02
		var g := GeoBuf.new()
		for p in poly:
			g.vert(Vector3(p.x, y, p.y), Vector3.UP, Color.WHITE, p, Vector2.ZERO)
		for i in range(0, tri.size(), 3):
			# sentido horário visto de cima (no plano x,z: cruz 2D positiva)
			var a := poly[tri[i]]
			var b := poly[tri[i + 1]]
			var c := poly[tri[i + 2]]
			if (b - a).cross(c - a) > 0.0:
				g.idx.append_array([tri[i], tri[i + 1], tri[i + 2]])
			else:
				g.idx.append_array([tri[i], tri[i + 2], tri[i + 1]])
		var mi := MeshInstance3D.new()
		mi.name = String(l.get("nome", "lago"))
		mi.mesh = g.to_mesh(mat)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(mi)


# ------------------------------------------------------------------ células

static func cell_of(p: Vector3) -> Vector2i:
	return Vector2i(int(floor(p.x / WorldData.CELL)), int(floor(p.z / WorldData.CELL)))


## Prepara em paralelo as células de chegada. No teleporte a chamada só volta quando o
## chão e a colisão estão na árvore. Na abertura pode desenhar a tela entre as montagens.
func preload_around(p: Vector3, radius := 1, frame := Callable()) -> void:
	focus = p
	# Teleportes e prévias locais precisam da água mesmo antes do primeiro quadro.
	_center_ocean()
	_stream_dirty = true
	var c0 := cell_of(p)
	var pending: Array[Vector2i] = []
	for dz in range(-radius, radius + 1):
		for dx in range(-radius, radius + 1):
			var k := c0 + Vector2i(dx, dz)
			if cells.has(k):
				continue
			if _tasks.has(k) and not _urgent.has(k) and not WorkerThreadPool.is_task_completed(_tasks[k]):
				# Pedida antes, em segundo plano: a fila de baixa prioridade divide poucas threads com
				# corpos e interiores e pode levar muitos segundos para chegar nela. Pede de novo na
				# frente; a de fundo termina sozinha e o resultado repetido é descartado.
				_orphans.append(_tasks[k])
				_tasks.erase(k)
			if not _tasks.has(k):
				_tasks[k] = WorkerThreadPool.add_task(_build_task.bind(k, _next_seq(k)), true, "celula_de_chegada")
				_urgent[k] = true
				_mark_queued(k)
			pending.append(k)
			if pending.size() >= MAX_TASKS:
				_claim_cell(pending.pop_front())
				if frame.is_valid():
					await frame.call()
	for k: Vector2i in pending:
		_claim_cell(k)
		if frame.is_valid():
			await frame.call()
	_update_far_hole(c0)


func _claim_cell(k: Vector2i) -> void:
	## A thread desta célula já foi pedida: espera o resultado e vira nó agora.
	if not _tasks.has(k):
		return
	var t_wait := Time.get_ticks_usec()
	WorkerThreadPool.wait_for_task_completion(_tasks[k])
	_tasks.erase(k)
	_task_seq.erase(k)
	_urgent.erase(k)
	_report_wait(k, t_wait)
	var found: Array = []
	_mutex.lock()
	var keep: Array = []
	for item in _done:
		var row: Array = item
		var ik: Vector2i = row[0]
		if ik == k:
			if found.is_empty():
				found = row
		else:
			keep.append(item)
	_done = keep
	_mutex.unlock()
	if not found.is_empty() and not cells.has(k):
		_instantiate(k, found[1], found[2])


func _center_ocean() -> void:
	ocean.global_position = Vector3(snappedf(focus.x, 50.0), data.sea_level, snappedf(focus.z, 50.0))


func _process(_delta: float) -> void:
	if not ready_ok:
		return
	_center_ocean()
	for i in range(_orphans.size() - 1, -1, -1):
		if WorkerThreadPool.is_task_completed(_orphans[i]):
			WorkerThreadPool.wait_for_task_completion(_orphans[i])
			_orphans.remove_at(i)
	var c0 := cell_of(focus)
	if not _stream_dirty and _tasks.is_empty() and c0 == _stream_center:
		return
	var moved := c0 != _stream_center or _stream_dirty
	_stream_center = c0
	_stream_dirty = false
	# 1) pede as que faltam (mais perto primeiro)
	if _tasks.size() < MAX_TASKS:
		var want: Array = []
		for dz in range(-R_LOAD, R_LOAD + 1):
			for dx in range(-R_LOAD, R_LOAD + 1):
				var k := c0 + Vector2i(dx, dz)
				if not cells.has(k) and not _tasks.has(k) and _inside(k):
					want.append(k)
		want.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return (a - c0).length_squared() < (b - c0).length_squared())
		for k: Vector2i in want:
			if _tasks.size() >= MAX_TASKS:
				break
			# A célula vizinha é o chão logo à frente: vai na fila da frente, junto com o teleporte.
			# As de fora vão na fila de fundo, que divide poucas threads com corpos e interiores.
			var close := maxi(absi(k.x - c0.x), absi(k.y - c0.y)) <= 1
			_tasks[k] = WorkerThreadPool.add_task(_build_task.bind(k, _next_seq(k)), close, "celula")
			if close:
				_urgent[k] = true
			_mark_queued(k)
	# 2) monta no máximo uma pronta por quadro
	var item: Array = []
	_mutex.lock()
	if not _done.is_empty():
		item = _done.pop_front()
	_mutex.unlock()
	if not item.is_empty():
		var k: Vector2i = item[0]
		# Só fecha o pedido atual: com outro número é o resultado repetido de uma tarefa de
		# fundo trocada no teleporte (a atual ainda vai chegar). A tarefa já pôs o resultado,
		# então a espera aqui é só o fim da função dela.
		if _tasks.has(k) and int(_task_seq.get(k, -1)) == int(item[3]):
			WorkerThreadPool.wait_for_task_completion(_tasks[k])
			_tasks.erase(k)
			_task_seq.erase(k)
			_urgent.erase(k)
		_mutex.lock()
		_timing.erase(k)
		_mutex.unlock()
		if absi(k.x - c0.x) <= R_KEEP and absi(k.y - c0.y) <= R_KEEP and not cells.has(k):
			_instantiate(k, item[1], item[2])
	# 3) solta as longe e atualiza o recorte apenas quando o conjunto muda
	if moved:
		for k: Vector2i in cells.keys():
			if absi(k.x - c0.x) > R_KEEP or absi(k.y - c0.y) > R_KEEP:
				_free_cell(k)
	if moved or not item.is_empty():
		_update_far_hole(c0)


func _pole_mesh(obj: String, far := false) -> ArrayMesh:
	## "objeto" ou "objeto#variante" (mobília da rua e da praça com cor sorteada).
	var key := obj + ("#longe" if far else "")
	if not _pole_meshes.has(key):
		var id := obj
		var vi := 0
		var cut := obj.find("#")
		if cut > 0:
			id = obj.substr(0, cut)
			vi = int(obj.substr(cut + 1))
		_pole_meshes[key] = ObjectBuilder.mesh_for(id if DB.objects.has(id) else "poste_luz", vi, far)
	return _pole_meshes[key]


static func _make_glow_mesh() -> Mesh:
	## O mesmo plano desenha tanto o reflexo no piso quanto o foco no braço do poste.
	## Perto da câmera, as luzes de GameRoot também iluminam os objetos à volta.
	var pm := PlaneMesh.new()
	pm.size = Vector2(22.0, 22.0)
	var sm := ShaderMaterial.new()
	sm.shader = preload("res://assets/shaders/lamp_glow.gdshader")
	pm.material = sm
	return pm


func _inside(k: Vector2i) -> bool:
	var x := k.x * WorldData.CELL
	var z := k.y * WorldData.CELL
	return x >= data.x0 and z >= data.z0 and x < data.x0 + data.w * data.res and z < data.z0 + data.h * data.res


## Teleporte que passa de 2 s esperando uma célula: diz se ela ficou na fila da WorkerThreadPool
## (outras tarefas na frente) ou se a montagem em si demorou (trava dentro da thread).
func _report_wait(k: Vector2i, t_wait: int) -> void:
	var now := Time.get_ticks_usec()
	_mutex.lock()
	var row: Array = _timing.get(k, [])
	_timing.erase(k)
	_mutex.unlock()
	if now - t_wait < 2_000_000 or row.size() < 3:
		return
	print("célula %s: esperou %d ms no teleporte (na fila %d ms, montando %d ms; %d outras pedidas)" % [
		k, (now - t_wait) / 1000, (int(row[1]) - int(row[0])) / 1000, (int(row[2]) - int(row[1])) / 1000, _tasks.size()])


func _mark_queued(k: Vector2i) -> void:
	_mutex.lock()
	_timing[k] = [Time.get_ticks_usec(), 0, 0]
	_mutex.unlock()


func _next_seq(k: Vector2i) -> int:
	_seq += 1
	_task_seq[k] = _seq
	return _seq


func _build_task(k: Vector2i, seq: int) -> void:
	var t := Time.get_ticks_usec()
	_mutex.lock()
	if _timing.has(k):
		_timing[k][1] = t
	_mutex.unlock()
	var wc := WorldCell.build(data, veg, k.x, k.y)
	var mm := _multimesh_buffers(wc)
	var ms := (Time.get_ticks_usec() - t) / 1000.0
	_mutex.lock()
	stats["ms_build"] += ms
	if _timing.has(k):
		_timing[k][2] = Time.get_ticks_usec()
	_done.append([k, wc, mm, seq])
	_mutex.unlock()


func _multimesh_buffers(wc: WorldCell) -> Dictionary:
	## espécie -> [bloco] -> PackedFloat32Array (12 floats por planta), feito na thread
	var out := {}
	var sub_size := WorldData.CELL / SUB
	var lots := {}
	for sp: String in wc.plants:
		lots[sp] = wc.plants[sp]
	for obj: String in wc.poles:
		lots["__poste:" + obj] = wc.poles[obj]
	lots["__poste:poste_luz"] = (wc.poles.get("poste_luz", []) as Array) + Array(wc.lamps)
	for sp: String in lots:
		var groups := {}
		for xf: Transform3D in lots[sp]:
			var si := clampi(int((xf.origin.x - wc.ox) / sub_size), 0, SUB - 1)
			var sj := clampi(int((xf.origin.z - wc.oz) / sub_size), 0, SUB - 1)
			var g := sj * SUB + si
			if not groups.has(g):
				groups[g] = []
			(groups[g] as Array).append(xf)
		var packed := {}
		for g: int in groups:
			packed[g] = _pack(groups[g])
		out[sp] = packed
	# poça de luz no chão embaixo de cada poste (só aparece à noite, pelo shader)
	var gl: Array = []
	for g: Vector3 in wc.glows:
		gl.append(Transform3D(Basis.IDENTITY, g + Vector3(0, 0.12, 0)))
	# O brilho da luminária e a poça no chão saem no mesmo lote.
	# A escala menor identifica o plano voltado para a câmera.
	var bulb := Basis.from_scale(Vector3(0.1, 1.0, 0.1))
	for socket: Vector3 in wc.fixtures:
		gl.append(Transform3D(bulb, socket))
	out["__brilho"] = {0: _pack(gl)}
	return out


## Três linhas de quatro floats por instância de MultiMesh. Reserva o bloco
## inteiro para evitar alocar e copiar um vetor temporário por planta ou poste.
static func _pack(xfs: Array) -> PackedFloat32Array:
	var arr := PackedFloat32Array()
	arr.resize(xfs.size() * 12)
	var i := 0
	for t: Transform3D in xfs:
		var b := t.basis
		var o := t.origin
		arr[i] = b.x.x
		arr[i + 1] = b.y.x
		arr[i + 2] = b.z.x
		arr[i + 3] = o.x
		arr[i + 4] = b.x.y
		arr[i + 5] = b.y.y
		arr[i + 6] = b.z.y
		arr[i + 7] = o.y
		arr[i + 8] = b.x.z
		arr[i + 9] = b.y.z
		arr[i + 10] = b.z.z
		arr[i + 11] = o.z
		i += 12
	return arr


func _instantiate(k: Vector2i, wc: WorldCell, mm: Dictionary) -> void:
	var t0 := Time.get_ticks_usec()
	var c := Cell.new()
	c.key = k
	var stations: Array = DB.street.get("mapa_gerado", {}).get("praca", {}).get("academia", [])
	for key: String in wc.poles:
		var id := key.get_slice("#", 0)
		if id in stations:
			for placed: Transform3D in wc.poles[key]:
				c.outdoor_gym.append({"def": id, "pos": placed.origin})
	c.root = Node3D.new()
	c.root.name = "celula_%d_%d" % [k.x, k.y]
	# relevo
	var tr: Dictionary = wc.terrain
	# Mantém os triângulos de altura e a parte local do índice de vias para
	# identificar o piso sem percorrer o mapa ou duplicar as malhas.
	c.heights = tr.heights
	c.side = wc.n
	c.step = wc.step
	c.occupied = wc.occ
	if not wc._road_grid.is_empty():
		var bucket := WorldCell.ROAD_BUCKET
		for z in range(floori(wc.oz / bucket), ceili((wc.oz + WorldCell.CELL) / bucket)):
			for x in range(floori(wc.ox / bucket), ceili((wc.ox + WorldCell.CELL) / bucket)):
				var key := Vector2i(x, z)
				if wc._road_grid.has(key):
					c.road_grid[key] = wc._road_grid[key]
	if not (tr["i"] as PackedInt32Array).is_empty():
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = tr["v"]
		arr[Mesh.ARRAY_NORMAL] = tr["n"]
		arr[Mesh.ARRAY_INDEX] = tr["i"]
		var am := ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		am.surface_set_material(0, m_terrain)
		_mesh(c.root, "relevo", am, true)
	if not wc.roads.is_empty():
		_mesh(c.root, "vias", wc.roads.to_mesh(m_road), false)
	if not wc.structs.is_empty():
		_mesh(c.root, "estruturas", wc.structs.to_mesh(m_facade), true)
	if not wc.facades.is_empty():
		_mesh(c.root, "predios", wc.facades.to_mesh(m_facade), true)
	_wild_meshes(c, wc)
	for sg: Array in wc.signs:
		var lbl := _sign_label(sg)
		c.root.add_child(lbl)
		var bid: int = sg[4]
		if bid >= 0:
			if not _sign_nodes.has(bid):
				_sign_nodes[bid] = []
				c.sign_bids.append(bid)
			(_sign_nodes[bid] as Array).append(lbl)
			lbl.visible = not _sign_hidden.has(bid)
	# plantas
	var plants_far := float(Atmosphere.current.q("plantas_distancia", 0.0) if Atmosphere.current else _initial_quality.get("plantas_distancia", 0.0))
	var plants_shadow := bool(Atmosphere.current.q("plantas_sombra", true) if Atmosphere.current else _initial_quality.get("plantas_sombra", true))
	var near_range := float(Atmosphere.current.q("arvores_perto", 110.0) if Atmosphere.current else _initial_quality.get("arvores_perto", 110.0))
	for sp: String in mm:
		var mesh: Mesh
		if sp == "__brilho":
			mesh = glow_mesh
		elif sp.begins_with("__poste:"):
			mesh = _pole_mesh(sp.substr(8), true)
		else:
			mesh = veg.meshes.get(sp)
		if mesh == null:
			continue
		var groups: Dictionary = mm[sp]
		for g in groups:
			var buf: PackedFloat32Array = groups[g]
			if buf.is_empty():
				continue
			var m := MultiMesh.new()
			m.transform_format = MultiMesh.TRANSFORM_3D
			m.mesh = mesh
			m.instance_count = buf.size() / 12
			m.buffer = buf
			var mmi := MultiMeshInstance3D.new()
			mmi.multimesh = m
			if sp in NO_SHADOW or sp == "__brilho":
				mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if sp.begins_with("__"):
				# Um lote de postes pode cobrir 250 m. Mantém margem para quem está na borda.
				# Banco, lixeira e placa têm peça miúda e somem antes: a essa distância são um ponto.
				var small := sp.begins_with("__poste:") and not sp.begins_with("__poste:poste")
				mmi.visibility_range_end = 340.0 if small else 550.0
				mmi.visibility_range_end_margin = 25.0
			else:
				# Qualidade baixa/média: planta some de longe e (na baixa) não faz sombra.
				if not plants_shadow:
					mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				if sp in NO_SHADOW:
					# Bloco de 125 m de vegetação rasteira. Mesmo no zoom máximo, preserva
					# toda a faixa próxima sem desenhar tufo por tufo até o horizonte.
					mmi.visibility_range_end = minf(320.0, plants_far) if plants_far > 0.0 else 320.0
					mmi.visibility_range_end_margin = 20.0
				elif plants_far > 0.0:
					mmi.visibility_range_end = plants_far
					mmi.visibility_range_end_margin = 30.0
					mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
			c.root.add_child(mmi)
			if veg.near.has(sp):
				_plants_near(c.root, mmi, veg.near[sp], near_range, buf)
			elif sp.begins_with("__poste:"):
				_plants_near(c.root, mmi, _pole_mesh(sp.substr(8)), PROPS_NEAR, buf)
	# colisão: relevo, prédios, troncos
	c.body = StaticBody3D.new()
	c.body.collision_layer = 1
	c.body.collision_mask = 0
	c.root.add_child(c.body)
	# relevo como malha de triângulos (sem escala: funciona igual no Godot Physics e no Jolt)
	var faces: PackedVector3Array = tr["faces"]
	if not faces.is_empty():
		var cp := ConcavePolygonShape3D.new()
		cp.set_faces(faces)
		var cs := CollisionShape3D.new()
		cs.shape = cp
		c.body.add_child(cs)
	# caixas e troncos: em vários corpos de até 48 formas (o Jolt refaz o composto a cada forma
	# somada, então um corpo só com milhares de troncos travava a thread principal)
	var items: Array = []
	for bx: Array in wc.boxes:
		var bs := BoxShape3D.new()
		bs.size = bx[1]
		items.append([bs, bx[0]])
	for tk: Array in wc.trunks:
		var r: float = tk[1]
		var key := int(round(r * 20.0))
		if not _shapes_trunk.has(key):
			var cy := CylinderShape3D.new()
			cy.radius = maxf(key / 20.0, 0.08)
			cy.height = 4.0
			_shapes_trunk[key] = cy
		items.append([_shapes_trunk[key], Transform3D(Basis.IDENTITY, (tk[0] as Vector3) + Vector3(0, 2.0, 0))])
	var holder: StaticBody3D = c.body
	var in_holder := 1 if not faces.is_empty() else 0
	for it: Array in items:
		if in_holder >= 48:
			holder = StaticBody3D.new()
			holder.collision_layer = 1
			holder.collision_mask = 0
			c.root.add_child(holder)
			in_holder = 0
		var oid := holder.create_shape_owner(holder)
		holder.shape_owner_set_transform(oid, it[1])
		holder.shape_owner_add_shape(oid, it[0])
		in_holder += 1
	c.lights = wc.lights
	c.storefronts = wc.storefronts
	c.bus_stops = wc.bus_stops
	# Entra na árvore já com os corpos completos. O motor de física não precisa
	# reconstruir cada composto a cada caixa ou tronco acrescentado.
	add_child(c.root)
	cells[k] = c
	stats["cells"] += 1
	stats["ms_inst"] += (Time.get_ticks_usec() - t0) / 1000.0


func _sign_label(sg: Array) -> Label3D:
	## Texto do letreiro de prédio de serviço (a placa já vem na malha da célula).
	var lbl := Label3D.new()
	lbl.name = "letreiro"
	lbl.text = String(sg[1])
	lbl.font = SIGN_FONT
	lbl.font_size = 96
	lbl.pixel_size = float(sg[3])
	lbl.outline_size = 0
	lbl.modulate = sg[2]
	lbl.shaded = false
	lbl.double_sided = false
	lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	lbl.transform = sg[0]
	lbl.visibility_range_end = 320.0
	return lbl


func _wild_meshes(c: Cell, wc: WorldCell) -> void:
	## Trilhas, lagoas, poços e quedas de cachoeira, fogueiras e névoa (WildBuilder).
	if not wc.trails_buf.is_empty():
		_mesh(c.root, "trilhas", wc.trails_buf.to_mesh(m_trail), false)
	if not wc.falls_buf.is_empty():
		_mesh(c.root, "cachoeiras", wc.falls_buf.to_mesh(m_fall), false)
	for wd: Dictionary in wc.waters:
		var poly: PackedVector2Array = wd["poly"]
		var tri := Geometry2D.triangulate_polygon(poly)
		if tri.is_empty():
			continue
		var key := "%s|%.1f" % [wd["kind"], float(wd.get("flow", 0.0))]
		if not _water_mats.has(key):
			_water_mats[key] = _water_mat(String(wd["kind"]), float(wd.get("flow", 0.0)))
		var g := GeoBuf.new()
		var y: float = wd["y"]
		for p in poly:
			g.vert(Vector3(p.x, y, p.y), Vector3.UP, Color.WHITE, p, Vector2.ZERO)
		for i in range(0, tri.size(), 3):
			var a := poly[tri[i]]
			var b := poly[tri[i + 1]]
			var cc := poly[tri[i + 2]]
			if (b - a).cross(cc - a) > 0.0:
				g.idx.append_array([tri[i], tri[i + 1], tri[i + 2]])
			else:
				g.idx.append_array([tri[i], tri[i + 2], tri[i + 1]])
		_mesh(c.root, "agua", g.to_mesh(_water_mats[key]), false)
	for f: Vector3 in wc.fires:
		c.root.add_child(_campfire(f))
	for m: Vector3 in wc.mists:
		c.root.add_child(_mist(m))


func _campfire(p: Vector3) -> Node3D:
	var n := Node3D.new()
	n.name = "fogueira"
	n.position = p
	for k in 3:
		var mi := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(0.7, 1.1)
		qm.center_offset = Vector3(0, 0.55, 0)
		mi.mesh = qm
		mi.material_override = m_flame
		mi.rotation.y = k * PI / 3.0
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.add_child(mi)
	var smoke := GPUParticles3D.new()
	smoke.amount = 24
	smoke.lifetime = 4.0
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 12.0
	pm.initial_velocity_min = 0.6
	pm.initial_velocity_max = 1.1
	pm.gravity = Vector3(0.15, 0.25, 0.0)
	pm.scale_min = 0.6
	pm.scale_max = 1.6
	pm.color = Color(0.55, 0.55, 0.55, 0.35)
	smoke.process_material = pm
	var sq := QuadMesh.new()
	sq.size = Vector2(0.9, 0.9)
	var sm := StandardMaterial3D.new()
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.vertex_color_use_as_albedo = true
	sm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	sm.albedo_color = Color(0.6, 0.6, 0.6, 0.3)
	sq.material = sm
	smoke.draw_pass_1 = sq
	smoke.position = Vector3(0, 0.9, 0)
	smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(smoke)
	return n


func _mist(p: Vector3) -> GPUParticles3D:
	var g := GPUParticles3D.new()
	g.name = "nevoa_cachoeira"
	g.position = p
	g.amount = 40
	g.lifetime = 3.0
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 2.0
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 50.0
	pm.initial_velocity_min = 0.4
	pm.initial_velocity_max = 1.4
	pm.gravity = Vector3(0, 0.1, 0)
	pm.scale_min = 1.5
	pm.scale_max = 3.5
	pm.color = Color(1, 1, 1, 0.22)
	g.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(1.6, 1.6)
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	q.material = m
	g.draw_pass_1 = q
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return g


func _mesh(parent: Node3D, nm: String, mesh: Mesh, shadows: bool) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = nm
	mi.mesh = mesh
	if not shadows:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _free_cell(k: Vector2i) -> void:
	var c: Cell = cells[k]
	cells.erase(k)
	for bid: int in c.sign_bids:
		_sign_nodes.erase(bid)
	c.root.queue_free()


func hide_sign(bid: int, hidden: bool) -> void:
	## Esconde (ou mostra de volta) o texto do letreiro de parede de um prédio.
	if hidden:
		_sign_hidden[bid] = true
	else:
		_sign_hidden.erase(bid)
	for lbl: Variant in _sign_nodes.get(bid, []):
		if is_instance_valid(lbl):
			(lbl as Label3D).visible = not hidden


func _notification(what: int) -> void:
	# WorldData e Wilds são RefCounted e se apontam. Após _exit_tree todas as tarefas
	# terminaram. Ao liberar o mapa, rompe o ciclo para não reter o mundo da partida anterior.
	if what == NOTIFICATION_PREDELETE and data and data.wilds:
		data.wilds.data = null


func _exit_tree() -> void:
	if data.pa_terrain and data.pa_terrain.region == self:
		data.pa_terrain.region = null
	if _data_task >= 0:
		WorkerThreadPool.wait_for_task_completion(_data_task)
		_data_task = -1
	for k in _tasks:
		WorkerThreadPool.wait_for_task_completion(_tasks[k])
	_tasks.clear()
	for id in _orphans:
		WorkerThreadPool.wait_for_task_completion(id)
	_orphans.clear()


# ------------------------------------------------------------------ serviços

func lights_near(p: Vector3, radius: float, storefronts: Array = []) -> Array:
	var out: Array = []
	var r2 := radius * radius
	var center := cell_of(p)
	var reach := ceili(radius / WorldData.CELL) + 1
	for k: Vector2i in cells:
		if absi(k.x - center.x) > reach or absi(k.y - center.y) > reach:
			continue
		var c: Cell = cells[k]
		for l: Vector3 in c.lights:
			if Vector2(l.x - p.x, l.z - p.z).length_squared() < r2:
				out.append(l)
		for shop: Vector4 in c.storefronts:
			if Vector2(shop.x - p.x, shop.z - p.z).length_squared() < minf(r2, 45.0 * 45.0):
				storefronts.append(shop)
	return out


func place_name(p: Vector3) -> String:
	return data.place_name(p)


## O bloco perto da câmera usa a malha com galhos e ramos pequenos; o resto fica com a de longe.
## As duas usam as mesmas posições (places), então nada se mexe na troca.
static func _plants_near(root: Node3D, far: MultiMeshInstance3D, mesh: ArrayMesh, reach: float, places: PackedFloat32Array) -> void:
	if reach <= 0.0:
		return
	var m := MultiMesh.new()
	m.transform_format = MultiMesh.TRANSFORM_3D
	m.mesh = mesh
	m.instance_count = far.multimesh.instance_count
	m.buffer = places
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = m
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Sem margem: com ela, um bloco que surge já perto do limite não mostrava nenhuma das duas.
	mmi.visibility_range_end = reach
	root.add_child(mmi)
	# A sombra sai sempre da malha simples: na mata fechada, desenhar cada ramo de novo em cada
	# corte da sombra custava mais que a própria árvore.
	if far.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
		var shade := MultiMeshInstance3D.new()
		shade.multimesh = far.multimesh
		shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		shade.visibility_range_end = reach
		root.add_child(shade)
	far.visibility_range_begin = reach


func ground_height(x: float, z: float) -> float:
	return data.height(x, z)


## A coluna de água e o contato com o solo usam a malha no ponto exato.
func bed_height(x: float, z: float) -> float:
	var cell: Cell = cells.get(cell_of(Vector3(x, 0.0, z)))
	if not cell:
		return ground_height(x, z)
	var local := (Vector2(x, z) - Vector2(cell.key) * WorldCell.CELL) / cell.step
	return WorldCell.sample_grid(cell.heights, cell.side, local.x, local.y)


## Material no ponto de contato do pneu ou pé. O bioma tem resolução de
## 20 m e sozinho confunde a estrada com o terreno dos dois lados.
func surface_at(p: Vector3) -> String:
	var cell: Cell = cells.get(cell_of(p))
	var point := Vector2(p.x, p.z)
	var y := bed_height(p.x, p.z)
	if cell:
		var key := Vector2i((point / WorldCell.ROAD_BUCKET).floor())
		var unpaved := false
		for edge: Array in cell.road_grid.get(key, []):
			var cls := int(edge[7])
			if cls == WorldData.FERROVIA:
				continue
			var width := float(edge[3]) + float(WorldData.SIDEWALK[cls])
			var a: Vector2 = edge[1]
			var b: Vector2 = edge[2]
			var q := Geometry2D.get_closest_point_to_segment(point, a, b)
			if q.distance_squared_to(point) > width * width:
				continue
			if edge[6]:
				# A mesma coordenada pode ter areia sob o tabuleiro.
				var t := a.distance_to(q) / maxf(a.distance_to(b), 0.001)
				if absf(lerpf(edge[4], edge[5], t) - p.y) > 1.0:
					continue
				return "pavimento"
			if cls in [WorldData.ESTRADA_TERRA, WorldData.VICINAL]:
				unpaved = true
			else:
				return "pavimento"
		if unpaved:
			return "terra"
	elif data.flags_at(p.x, p.z) & WorldData.F_VIA:
		return "pavimento"
	if p.y > y + 0.2 or p.y < y - 1.0:
		return "pavimento"  # interior sobre o terreno ou pista de túnel
	match data.biome_at(p.x, p.z):
		WorldData.AREIA, WorldData.RESTINGA, WorldData.OCEANO:
			return "areia_molhada" if y < data.sea_level + 0.62 else "areia"
		WorldData.MANGUE, WorldData.LEITO:
			return "lama"
		WorldData.ROCHA:
			return "rocha"
		WorldData.URBANO:
			return "pavimento"
	return "terra"


func _missing() -> int:
	## Quantas células em volta do foco ainda faltam montar.
	var c0 := cell_of(focus)
	var n := 0
	for dz in range(-R_LOAD, R_LOAD + 1):
		for dx in range(-R_LOAD, R_LOAD + 1):
			var k := c0 + Vector2i(dx, dz)
			if not cells.has(k) and _inside(k):
				n += 1
	return n


func stats_text() -> String:
	var nc := maxi(int(stats["cells"]), 1)
	return "%d células · montar %.1f ms/célula (thread) · virar nó %.1f ms/célula" % [
		int(stats["cells"]), float(stats["ms_build"]) / nc, float(stats["ms_inst"]) / nc]


func map_texture() -> ImageTexture:
	if _map_tex == null:
		_map_tex = ImageTexture.create_from_image(data.map_img)
	return _map_tex


func in_handmade_slice(p: Vector3) -> bool:
	return data.pa_rect.has_point(Vector2(p.x, p.z))
