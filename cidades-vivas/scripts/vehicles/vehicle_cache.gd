class_name VehicleCache
## Visual de veículo reaproveitado. O VehicleBuilder leva de 50 a 120 ms para montar um carro;
## copiar um já montado leva ~1 ms. O primeiro carro de cada modelo + extra é montado de
## verdade e guardado como molde; os seguintes são cópias do molde, com materiais próprios de
## freio e farol (cada carro acende os seus) e a mesma malha da carroceria (o amassado do
## BodyDamage troca a malha só daquele carro). O desenho continua todo no VehicleBuilder; o molde
## passa pelo VehicleFold (peças opacas num material só, freio e farol por instância).

static var enabled := true
static var _equipment: Dictionary = {}
static var _molds: Dictionary = {}       # chave -> Mold
static var stats := {"built": 0, "copied": 0}
static var _painted: Dictionary = {}     # "id da malha|cor" -> malha repintada
static var _paintable: Dictionary = {}   # malha original -> tem vértices de lataria?
const MARK := VehicleFold.MARK  ## cor-marcadora (não existe em nenhum carro)
const NO_RECOLOR := ["moto", "bicicleta", "skate", "lancha"]   ## a cor delas vai no material


class Mold:
	var parts: VehicleBuilder.Parts       # dados do molde (o root dele já foi liberado)
	var scene: PackedScene                # o visual do molde, empacotado (não deixa nó vivo)
	var body: Array = []
	var wheels: Array = []
	var front_wheels: Array = []
	var siren: Array = []
	var bars: Array = []                  # guidão da moto (vazio = não tem)
	var stand: Array = []
	var steering: Array = []              # volante
	var door_cards: Array = []
	var loose: Dictionary = {}            # região -> Array[Array]
	var recolor := false


static func build(def: Dictionary, color: Color, extra := {}) -> VehicleBuilder.Parts:
	if not enabled:
		return VehicleBuilder.build(def, color, extra)
	var m := _ensure_mold(def, color, extra)
	stats["copied"] += 1
	var out := _copy(m)
	if def.has("carroceria_base"):
		VehicleBuilder.mount_equipment(out, _equipment[def.id])
	if m.recolor:
		_recolor(out.root, color)
	return out


## Monta de uma vez os moldes de todos os modelos pedidos, um por thread livre, sem criar
## veículo, gastar a sequência de cores nem sortear placa. A tela de carregamento continua
## desenhando: `frame` é a espera de um quadro (sem ele, monta um por um, sem threads).
## Os modelos que levam a cor no material (NO_RECOLOR) ganham um molde por cor.
## A thread monta e dobra as malhas; empacotar fica na principal, porque o PackedScene consulta
## o servidor de vídeo e cada consulta de outra thread espera um quadro inteiro.
static func prepare_all(defs: Array, frame := Callable()) -> void:
	if not enabled:
		return
	var jobs: Array = []           # [definição, cor]
	var seen := {}
	for def: Dictionary in defs:
		var source: Dictionary = DB.vehicles[def.carroceria_base] if def.has("carroceria_base") else def
		var colors: Array = [MARK]
		if _profile(source) in NO_RECOLOR:
			colors = source.get("cores", ["#cccccc"]).map(func(c: Variant) -> Color: return DB.col(c))
		for color: Color in colors:
			var key := _key(source, color, {})
			if not seen.has(key) and not _molds.has(key):
				seen[key] = true
				jobs.append([source, color, key])
	# sem tela, o servidor de vídeo de mentira do Godot não aceita malhas criadas fora da principal
	var threads := frame.is_valid() and DisplayServer.get_name() != "headless"
	if threads and not jobs.is_empty():
		var ready := []
		var lock := Mutex.new()
		var work := func(i: int) -> void:
			var p := _raw(jobs[i][0], jobs[i][1], {})
			lock.lock()
			ready.append([i, p])
			lock.unlock()
		var group := WorkerThreadPool.add_group_task(work, jobs.size(), -1, true, "moldes de veículo")
		var left := jobs.size()
		while left > 0:
			await frame.call()
			lock.lock()
			var batch := ready.duplicate()
			ready.clear()
			lock.unlock()
			for item: Array in batch:
				var job: Array = jobs[item[0]]
				_keep(job[2], item[1], not _profile(job[0]) in NO_RECOLOR)
			left -= batch.size()
		WorkerThreadPool.wait_for_group_task_completion(group)
	else:
		for job: Array in jobs:
			_ensure_mold(job[0], job[1], {})
			if frame.is_valid():
				await frame.call()
	# carga e bagagem: uma malha pequena sobre a carroceria que já está pronta
	for def: Dictionary in defs:
		if def.has("carroceria_base"):
			_ensure_mold(def, MARK, {})


static func _profile(def: Dictionary) -> String:
	return def.get("perfil", def.get("classe", "sedan"))


static func _key(def: Dictionary, color: Color, extra: Dictionary) -> String:
	var tint := color.to_html() if _profile(def) in NO_RECOLOR else "*"
	return "%s|%s|%s" % [def.get("id", def.get("classe", "")), tint, var_to_str(extra)]


static func _ensure_mold(def: Dictionary, color: Color, extra: Dictionary) -> Mold:
	# Carga e bagagem são uma malha por versão. O restante usa o molde do veículo de origem.
	if def.has("carroceria_base"):
		var base := _ensure_mold(DB.vehicles[def.carroceria_base], color, extra)
		if not _equipment.has(def.id):
			var mesh := VehicleBuilder.Equipment.build(def.equipamento, base.parts.roof_anchor, base.parts.bed_anchor)
			_equipment[def.id] = VehicleFold.fold_mesh(mesh, null, null) if VehicleFold.enabled else mesh
		return base
	# A cor-marcadora define a área da pintura. O shader usa a tinta da cópia.
	# Nos modelos de NO_RECOLOR o material muda, então a chave inclui a cor.
	var recolor := not _profile(def) in NO_RECOLOR
	var key := _key(def, color, extra)
	var m: Mold = _molds.get(key)
	return m if m else _keep(key, _raw(def, color, extra), recolor)


## O visual completo, com as peças opacas num material só (uma chamada de desenho por malha,
## ver VehicleFold). Pode rodar em outra thread.
static func _raw(def: Dictionary, color: Color, extra: Dictionary) -> VehicleBuilder.Parts:
	var p := VehicleBuilder.build(def, color if _profile(def) in NO_RECOLOR else MARK, extra)
	VehicleFold.fold_tree(p.root, p.head_mat, p.brake_mat)
	return p


static func _keep(key: String, p: VehicleBuilder.Parts, recolor: bool) -> Mold:
	var m := _mold(p)
	m.recolor = recolor
	stats["built"] += 1
	_molds[key] = m
	return m


## A tinta viaja com a instância, inclusive nas peças que podem se soltar.
## A malha dobrada é só uma para todas as cores. A repintura na CPU fica para
## as malhas que não admitem o material único e para o teste sem VehicleFold.
static func _recolor(n: Node, color: Color) -> void:
	if n is MeshInstance3D:
		var mi := n as MeshInstance3D
		if mi.mesh and mi.mesh.has_meta(VehicleFold.PAINT_META):
			if mi.mesh.get_meta(VehicleFold.PAINT_META):
				mi.set_instance_shader_parameter("body_tint", Vector3(color.r, color.g, color.b))
		elif mi.mesh is ArrayMesh and _paintable.get(mi.mesh, true):
			var k := "%d|%s" % [mi.mesh.get_instance_id(), color.to_html()]
			var nm: Mesh = _painted.get(k)
			if nm == null:
				nm = _repaint(mi.mesh as ArrayMesh, color)
				# Vidro, rodas e peças sem tinta não precisam de uma leitura de volta da GPU
				# para cada nova cor que aparece no trânsito.
				if nm == mi.mesh:
					_paintable[mi.mesh] = false
				else:
					_painted[k] = nm
			mi.mesh = nm
	for c in n.get_children():
		_recolor(c, color)


static func _repaint(mesh: ArrayMesh, color: Color) -> Mesh:
	var any := false
	var surfaces: Array = []
	for si in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(si)
		var cols: Variant = arrays[Mesh.ARRAY_COLOR]
		if cols is PackedColorArray:
			var pc: PackedColorArray = cols
			for i in pc.size():
				var c := pc[i]
				if absf(c.r - MARK.r) < 0.004 and absf(c.g - MARK.g) < 0.004 and absf(c.b - MARK.b) < 0.004:
					pc[i] = Color(color.r, color.g, color.b, c.a)
					any = true
			arrays[Mesh.ARRAY_COLOR] = pc
		surfaces.append(arrays)
	if not any:
		return mesh
	var out := ArrayMesh.new()
	for si in surfaces.size():
		out.add_surface_from_arrays(mesh.surface_get_primitive_type(si), surfaces[si])
		out.surface_set_material(si, mesh.surface_get_material(si))
		out.surface_set_name(si, mesh.surface_get_name(si))
	return out


static func clear() -> void:
	_molds.clear()
	_equipment.clear()
	_painted.clear()
	_paintable.clear()
	VehicleFold.clear()


static func _mold(p: VehicleBuilder.Parts) -> Mold:
	var m := Mold.new()
	m.parts = p
	var r := p.root
	m.body = _ipath(r, p.body)
	for w: Node in p.wheels:
		m.wheels.append(_ipath(r, w))
	for w: Node in p.front_wheels:
		m.front_wheels.append(_ipath(r, w))
	for s: Node in p.siren:
		m.siren.append(_ipath(r, s))
	if p.bars:
		m.bars = _ipath(r, p.bars)
	if p.stand:
		m.stand = _ipath(r, p.stand)
	if p.steering:
		m.steering = _ipath(r, p.steering)
	for c: Node in p.door_cards:
		m.door_cards.append(_ipath(r, c))
	for rg in p.loose:
		var arr: Array = []
		for n: Node in p.loose[rg]:
			arr.append(_ipath(r, n))
		m.loose[rg] = arr
	# guarda empacotado: nó solto vivo até o fim do jogo vaza (e o CI reprova a saída)
	_own(r, r)
	m.scene = PackedScene.new()
	m.scene.pack(r)
	r.free()
	p.root = null
	p.body = null
	p.wheels = []
	p.front_wheels = []
	p.siren = []
	p.bars = null
	p.stand = null
	p.steering = null
	p.door_cards = []
	p.loose = {}
	return m


static func _own(n: Node, owner: Node) -> void:
	for c in n.get_children():
		c.owner = owner
		_own(c, owner)


static func _copy(m: Mold) -> VehicleBuilder.Parts:
	var src := m.parts
	var p := VehicleBuilder.Parts.new()
	p.root = m.scene.instantiate() as Node3D
	p.body = _at(p.root, m.body) as MeshInstance3D
	for np: Array in m.wheels:
		p.wheels.append(_at(p.root, np))
	for np: Array in m.front_wheels:
		p.front_wheels.append(_at(p.root, np))
	for np: Array in m.siren:
		p.siren.append(_at(p.root, np))
	if not m.bars.is_empty():
		p.bars = _at(p.root, m.bars) as Node3D
	if not m.stand.is_empty():
		p.stand = _at(p.root, m.stand) as Node3D
	if not m.steering.is_empty():
		p.steering = _at(p.root, m.steering) as Node3D
	for np: Array in m.door_cards:
		p.door_cards.append(_at(p.root, np))
	p.steer_axis = src.steer_axis
	p.cabin = src.cabin
	p.dash = src.dash
	p.eye = src.eye
	for rg in m.loose:
		var arr: Array = []
		for np: Array in m.loose[rg]:
			arr.append(_at(p.root, np))
		p.loose[rg] = arr
	p.roof_anchor = src.roof_anchor
	p.bed_anchor = src.bed_anchor
	p.front_door_hinge = src.front_door_hinge
	p.front_door_rear = src.front_door_rear
	p.front_door_sill = src.front_door_sill
	p.front_door_roof = src.front_door_roof
	p.seat_driver = src.seat_driver
	p.exit_left = src.exit_left
	p.wheel_r = src.wheel_r
	p.seats = src.seats.duplicate(true)
	# freio e farol: material próprio, trocado em toda malha que usava o do molde
	p.brake_mat = src.brake_mat.duplicate() as StandardMaterial3D if src.brake_mat else null
	p.head_mat = src.head_mat.duplicate() as StandardMaterial3D if src.head_mat else null
	var swap := {}
	if src.brake_mat:
		swap[src.brake_mat] = p.brake_mat
	if src.head_mat:
		swap[src.head_mat] = p.head_mat
	if not swap.is_empty():
		_swap_materials(p.root, swap)
	p.light_nodes = VehicleFold.light_nodes(p.root)
	return p


static func _swap_materials(n: Node, swap: Dictionary) -> void:
	if n is GeometryInstance3D:
		var gi := n as GeometryInstance3D
		if gi.material_override and swap.has(gi.material_override):
			gi.material_override = swap[gi.material_override]
		if n is MeshInstance3D:
			var mi := n as MeshInstance3D
			if mi.mesh:
				for si in mi.mesh.get_surface_count():
					var cur := mi.get_surface_override_material(si)
					if cur and swap.has(cur):
						mi.set_surface_override_material(si, swap[cur])
					elif cur == null:
						var mm := mi.mesh.surface_get_material(si)
						if mm and swap.has(mm):
							mi.set_surface_override_material(si, swap[mm])
	for c in n.get_children():
		_swap_materials(c, swap)


## Caminho por índice dos filhos (os nomes automáticos "@Node3D@7" mudam na cópia).
static func _ipath(root: Node, n: Node) -> Array:
	var out: Array = []
	while n != root and n != null:
		out.push_front(n.get_index())
		n = n.get_parent()
	return out


static func _at(root: Node, path: Array) -> Node:
	var n := root
	for i: int in path:
		n = n.get_child(i)
	return n
