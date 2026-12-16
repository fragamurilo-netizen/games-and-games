class_name BodyDamage
extends RefCounted
## Lataria que amassa onde bateu e peças que soltam. Trabalha na malha da carroceria (uma só,
## gerada pelo VehicleBuilder): na primeira batida guarda uma cópia dos vértices; cada batida
## empurra para dentro os vértices perto do ponto de contato (queda suave com a distância) e
## recalcula as normais da região. Cada lado (frente, traseira, esquerda, direita) acumula
## dano; passando do limite, o para-choque daquele lado ou o retrovisor cai no chão (corpo
## rígido) e some da malha.

const RADIUS := 0.55          # m: tamanho do amassado
const MAX_DEPTH := 0.32       # m: o quanto um ponto pode afundar no total
const DROP_AT := 9.0          # dano acumulado (m/s de batida) para a peça soltar
const DEBRIS_LIFE := 40.0

var v: Vehicle
var mi: MeshInstance3D
var _surf: Array = []         # por superfície: [arrays, material, posições originais]
var region := {"frente": 0.0, "traseira": 0.0, "esquerda": 0.0, "direita": 0.0}
var dropped := {}             # "para_choque_frente", "retrovisor_esquerda"...
var dents := 0
var _cool := 0.0


func _init(vehicle: Vehicle) -> void:
	v = vehicle
	mi = v.parts.body


func _ensure() -> bool:
	if not _surf.is_empty():
		return true
	if mi == null or mi.mesh == null:
		return false
	var m := mi.mesh as ArrayMesh
	if m == null:
		return false
	for i in m.get_surface_count():
		var arr := m.surface_get_arrays(i)
		var pos: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		_surf.append([arr, m.surface_get_material(i), pos.duplicate()])
	return true


## Batida no ponto (mundo) com a normal do obstáculo (aponta para o carro) e a velocidade do
## choque (m/s). Devolve true se amassou.
func hit(at_world: Vector3, normal_world: Vector3, impact: float, now: float) -> bool:
	if impact < 3.0 or v.two_wheels() or v.is_boat():
		return false
	if now - _cool < 0.12:
		return false
	_cool = now
	if not _ensure():
		return false
	var inv := mi.global_transform.affine_inverse()
	var p := inv * at_world
	var dir := (inv.basis * normal_world).normalized()
	var depth := clampf(impact * 0.018, 0.02, 0.22)
	var r := RADIUS * clampf(0.7 + impact * 0.03, 0.7, 1.6)
	_push(p, dir, depth, r)
	dents += 1
	var reg := region_of(p)
	region[reg] = float(region[reg]) + impact
	_maybe_drop(reg)
	return true


## Lado do carro que levou o golpe, pelo ponto local (frente = +Z, esquerda = +X).
func region_of(p: Vector3) -> String:
	var fz := p.z / maxf(v.length * 0.5, 0.1)
	var fx := p.x / maxf(v.width * 0.5, 0.1)
	if absf(fz) > absf(fx) * 0.9:
		return "frente" if fz > 0.0 else "traseira"
	return "esquerda" if fx > 0.0 else "direita"


func _push(p: Vector3, dir: Vector3, depth: float, r: float) -> void:
	var m := ArrayMesh.new()
	for s: Array in _surf:
		var arr: Array = s[0]
		var pos: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var orig: PackedVector3Array = s[2]
		var changed := false
		for i in pos.size():
			var d := pos[i].distance_to(p)
			if d >= r:
				continue
			var k := 1.0 - d / r
			k = k * k * (3.0 - 2.0 * k)
			# ruído fixo por vértice: amassado irregular, não uma bacia lisa
			var n := 0.75 + 0.5 * fposmod(sin(float(i) * 12.9898) * 43758.5453, 1.0)
			var np := pos[i] + dir * depth * k * n
			if np.distance_to(orig[i]) > MAX_DEPTH:
				np = orig[i] + (np - orig[i]).normalized() * MAX_DEPTH
			pos[i] = np
			changed = true
		if changed:
			arr[Mesh.ARRAY_VERTEX] = pos
			_fix_normals(arr, p, r)
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		m.surface_set_material(m.get_surface_count() - 1, s[1])
	mi.mesh = m


## Normais recalculadas só nos triângulos da região mexida (o resto fica como era).
func _fix_normals(arr: Array, p: Vector3, r: float) -> void:
	var pos: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	if arr[Mesh.ARRAY_NORMAL] == null:
		return
	var nor: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
	var count := idx.size() if idx.size() > 0 else pos.size()
	var acc := {}
	var r2 := (r * 1.2) * (r * 1.2)
	for t in range(0, count - 2, 3):
		var a := idx[t] if idx.size() > 0 else t
		var b := idx[t + 1] if idx.size() > 0 else t + 1
		var c := idx[t + 2] if idx.size() > 0 else t + 2
		if pos[a].distance_squared_to(p) > r2 and pos[b].distance_squared_to(p) > r2 and pos[c].distance_squared_to(p) > r2:
			continue
		var fn := (pos[c] - pos[a]).cross(pos[b] - pos[a])
		for q: int in [a, b, c]:
			acc[q] = (acc.get(q, Vector3.ZERO) as Vector3) + fn
	for q: int in acc:
		var nn := (acc[q] as Vector3)
		if nn.length() > 1e-6:
			nn = nn.normalized()
			nor[q] = nn if nn.dot(nor[q]) >= 0.0 else -nn
	arr[Mesh.ARRAY_NORMAL] = nor


func _maybe_drop(reg: String) -> void:
	if float(region[reg]) < DROP_AT:
		return
	var key := ("para_choque_" if reg in ["frente", "traseira"] else "retrovisor_") + reg
	if dropped.has(key):
		return
	dropped[key] = true
	var L := v.length
	var W := v.width
	var H := float(v.def.get("alt", 1.45))
	var sel: Callable
	var size := Vector3.ZERO
	var center := Vector3.ZERO
	match reg:
		"frente", "traseira":
			var e := 1.0 if reg == "frente" else -1.0
			sel = func(q: Vector3) -> bool: return q.z * e > L * 0.5 - 0.17 and q.y < H * 0.4
			size = Vector3(W * 0.92, H * 0.17, 0.16)
			center = Vector3(0, H * 0.28, e * (L * 0.5 - 0.07))
		_:
			var sx := 1.0 if reg == "esquerda" else -1.0
			sel = func(q: Vector3) -> bool: return q.x * sx > W * 0.5 + 0.015 and q.y > H * 0.45
			size = Vector3(0.14, 0.1, 0.09)
			center = Vector3(sx * (W * 0.5 + 0.09), H * 0.68, L * 0.18)
	# some da malha: os vértices da peça se juntam num ponto escondido dentro do carro
	var hide := Vector3(0, H * 0.4, 0)
	var m := ArrayMesh.new()
	var mat_piece: Material = null
	for s: Array in _surf:
		var arr: Array = s[0]
		var pos: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var orig: PackedVector3Array = s[2]
		var hits := 0
		for i in pos.size():
			if sel.call(orig[i]):
				pos[i] = hide
				hits += 1
		if hits > 20 and mat_piece == null:
			mat_piece = s[1]
		arr[Mesh.ARRAY_VERTEX] = pos
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		m.surface_set_material(m.get_surface_count() - 1, s[1])
	mi.mesh = m
	_spawn_piece(center, size, mat_piece if reg not in ["frente", "traseira"] else null)


func _spawn_piece(center: Vector3, size: Vector3, mat: Material) -> void:
	var rb := RigidBody3D.new()
	rb.name = "peca_solta"
	rb.collision_layer = 64
	rb.collision_mask = 1 | 64
	rb.mass = maxf(size.x * size.y * size.z * 120.0, 0.4)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	rb.add_child(cs)
	var pm := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	pm.mesh = bm
	if mat == null:
		var sm := StandardMaterial3D.new()
		sm.albedo_color = v.color
		sm.roughness = 0.35
		sm.metallic = 0.2
		mat = sm
	pm.material_override = mat
	rb.add_child(pm)
	v.get_parent().add_child(rb)
	rb.global_transform = mi.global_transform * Transform3D(Basis.IDENTITY, center)
	var out := (rb.global_position - v.global_position)
	out.y = 0.0
	rb.linear_velocity = v.velocity * 0.6 + out.normalized() * 1.5 + Vector3.UP * 1.2
	rb.angular_velocity = Vector3(randf_range(-4, 4), randf_range(-4, 4), randf_range(-4, 4))
	v.get_tree().create_timer(DEBRIS_LIFE).timeout.connect(rb.queue_free)
