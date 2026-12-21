class_name BodyDamage
extends RefCounted
## Lataria que amassa onde bateu (GDD cap. 12.2): cada batida afunda a chapa em volta do
## ponto de contato, na direção da pancada, com profundidade e raio crescendo com a força.
## O dano é contado por região (frente, traseira, esquerda, direita); passou do limite, as
## peças daquela região soltam e caem no chão (para-choque com a placa, retrovisor, farol,
## lanterna) e ficam lá por um tempo.

const REGIONS := ["frente", "tras", "esquerda", "direita"]
## Soma das pancadas (variação de velocidade, m/s) de uma região para as peças dela soltarem.
## Frente a 50 km/h num muro (~15 m/s) solta na hora; raspadas leves (< 2,5 m/s) não contam.
const DETACH := {"frente": 12.0, "tras": 12.0, "esquerda": 8.0, "direita": 8.0}
const COUNT_MIN := 2.5

var v: Vehicle
var region := {"frente": 0.0, "tras": 0.0, "esquerda": 0.0, "direita": 0.0}
var dents := 0
var dropped: Array = []          # peças que já caíram (para o teste e para a oficina)
var _last_hit := {}


func setup(vehicle: Vehicle) -> void:
	v = vehicle


## Região do carro de um ponto no espaço do visual.
func region_of(local: Vector3) -> String:
	var hl := maxf(v.length * 0.5, 0.1)
	var hw := maxf(v.width * 0.5, 0.1)
	if absf(local.z) / hl > absf(local.x) / hw * 0.8:
		return "frente" if local.z > 0.0 else "tras"
	return "esquerda" if local.x > 0.0 else "direita"


## Pancada no ponto `at` (mundo), com a normal da superfície que bateu (aponta para o carro).
func hit(at: Vector3, normal: Vector3, impact: float) -> void:
	if impact < 1.5 or v.parts == null or v.parts.body == null:
		return
	var inv := v.parts.body.global_transform.affine_inverse()
	var lp := inv * at
	var dent := (inv.basis * normal).normalized()
	if dent.length() < 0.5:
		return
	var rg := region_of(lp)
	# Um contato prolongado conta uma vez. Outro painel pode receber a segunda
	# pancada no mesmo quadro, inclusive em carros estacionados empurrados.
	var frame := Engine.get_physics_frames()
	var last: Dictionary = _last_hit.get(rg, {})
	var previous := 0.0
	if not last.is_empty() and frame - int(last.frame) < Engine.physics_ticks_per_second * 0.2:
		if lp.distance_squared_to(last.point) < 0.36:
			previous = float(last.peak)
			if impact <= previous:
				return
	_last_hit[rg] = {"frame": frame, "point": lp, "peak": impact}
	if impact >= COUNT_MIN:
		region[rg] = float(region[rg]) + impact - (previous if previous >= COUNT_MIN else 0.0)
	var crush := 0.019 if rg in ["frente", "tras"] else 0.012
	var depth := minf(impact * crush, 0.28) - minf(previous * crush, 0.28)
	if depth > 0.001:
		deform(lp, dent, depth, minf(0.4 + impact * 0.038, 1.05))
	if float(region[rg]) >= float(DETACH[rg]) or impact >= float(DETACH[rg]) * 1.4:
		_detach(rg, dent)


## Afunda os vértices da carroceria em volta de `lp` (espaço da malha), na direção `dent`.
func deform(lp: Vector3, dent: Vector3, depth: float, radius: float) -> void:
	var mesh := v.parts.body.mesh as ArrayMesh
	if mesh == null:
		return
	var out := ArrayMesh.new()
	var r2 := radius * radius
	var moved := 0
	for si in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(si)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var folds := Vector3(17, 21, 13)
		for i in verts.size():
			var p := verts[i]
			var offset := p - lp
			var t := 1.0 - offset.length_squared() / r2
			if t <= 0.0:
				continue
			# A dobra perde força e inclinação na borda. A derivada do deslocamento
			# gira a normal original sem apagar os vincos da malha nem criar costuras.
			var phase := p.dot(folds)
			var wrinkle := 0.91 + 0.09 * sin(phase)
			var falloff := t * t * (3.0 - 2.0 * t)
			var grad := -12.0 * t * (1.0 - t) * offset * wrinkle / r2
			grad += folds * (falloff * 0.09 * cos(phase))
			grad *= depth
			var n := normals[i]
			var bent := n * (1.0 + dent.dot(grad)) - grad * n.dot(dent)
			if bent.length_squared() > 0.0001:
				normals[i] = bent.normalized()
			verts[i] = p + dent * depth * falloff * wrinkle
			moved += 1
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_VERTEX] = verts
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		out.surface_set_material(si, mesh.surface_get_material(si))
	if moved > 0:
		v.parts.body.mesh = out
		dents += 1


## Solta as peças da região: viram corpos rígidos que caem e rolam, e somem depois.
func _detach(rg: String, dent: Vector3) -> void:
	var pieces: Array = v.parts.loose.get(rg, [])
	if pieces.is_empty():
		return
	v.parts.loose[rg] = []
	var world := v.get_parent()
	if world == null:
		return
	var out_dir := -(v.parts.body.global_transform.basis * dent).normalized()
	for n: Node3D in pieces:
		if not is_instance_valid(n):
			continue
		var gxf := n.global_transform
		n.get_parent().remove_child(n)
		var rb := RigidBody3D.new()
		rb.name = "peca_" + String(n.name)
		rb.collision_layer = PhysProp.LAYER_PROP
		rb.collision_mask = 1 | PhysProp.LAYER_PROP
		rb.mass = 4.0
		var aabb := AABB(Vector3(-0.15, -0.05, -0.05), Vector3(0.3, 0.1, 0.1))
		if n is MeshInstance3D and (n as MeshInstance3D).mesh:
			aabb = (n as MeshInstance3D).mesh.get_aabb()
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(maxf(aabb.size.x, 0.05), maxf(aabb.size.y, 0.05), maxf(aabb.size.z, 0.05))
		cs.shape = bs
		rb.add_child(cs)
		rb.add_child(n)
		# o corpo nasce no meio da peça (gira em volta dela, não do centro do carro)
		var c := aabb.get_center()
		n.transform = Transform3D(Basis.IDENTITY, -c)
		world.add_child(rb)
		rb.global_transform = Transform3D(gxf.basis.orthonormalized(), gxf * c)
		rb.linear_velocity = v.velocity * 0.5 + out_dir * 2.0 + Vector3.UP * 1.8
		rb.angular_velocity = Vector3(randf_range(-5, 5), randf_range(-5, 5), randf_range(-5, 5))
		dropped.append(String(n.name))
		# guarda só o id: se a peça sumir antes (célula descarregada, cena trocada), capturar o
		# nó direto dava "Lambda capture at index 0 was freed" ao disparar o timer
		var rb_id := rb.get_instance_id()
		world.get_tree().create_timer(60.0).timeout.connect(func() -> void:
			var o := instance_from_id(rb_id)
			if o is Node:
				(o as Node).queue_free())
