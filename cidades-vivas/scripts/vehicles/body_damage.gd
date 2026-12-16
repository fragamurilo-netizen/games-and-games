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
var _cool := 0.0


func setup(vehicle: Vehicle) -> void:
	v = vehicle


func tick(delta: float) -> void:
	_cool = maxf(_cool - delta, 0.0)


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
	if impact >= COUNT_MIN:
		region[rg] = float(region[rg]) + impact
	# a lataria só amassa de novo depois de um instante (a mesma batida dura vários quadros)
	if _cool <= 0.0:
		_cool = 0.2
		var depth := clampf(impact * 0.016, 0.01, 0.22)
		var radius := clampf(0.3 + impact * 0.035, 0.3, 0.95)
		deform(lp, dent, depth, radius)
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
		for i in verts.size():
			var p := verts[i]
			var d2 := p.distance_squared_to(lp)
			if d2 < r2:
				var f := 1.0 - sqrt(d2) / radius
				f *= f
				# chapa amassa irregular (dobras), não como uma esfera lisa
				var wob := 0.75 + 0.5 * sin(p.x * 23.0 + p.y * 17.0 + p.z * 29.0)
				verts[i] = p + dent * depth * f * wob
				moved += 1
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
		world.get_tree().create_timer(60.0).timeout.connect(func() -> void:
			if is_instance_valid(rb):
				rb.queue_free())
