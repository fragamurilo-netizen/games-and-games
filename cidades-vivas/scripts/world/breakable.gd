class_name Breakable
extends StaticBody3D
## Coisa fixa que quebra: vidro (vitrine, painel), cerca de madeira e hidrante. Fica parada e
## bloqueia como parede até levar um golpe forte o bastante; aí some a peça inteira, saem
## cacos/tábuas com física (Jolt) que somem depois de um tempo e, no hidrante, sobe um
## esguicho de água que dura alguns minutos. Configuração em "fisica" de data/objects.json:
##   {"tipo": "quebravel", "quebra": "vidro"|"cerca"|"hidrante", "resiste": 8, "massa": 30}
## "resiste" é o golpe mínimo: dano (soco, tiro, objeto arremessado) ou m/s de um carro × 3.

const LAYER_DEBRIS := 64            # mesma camada dos objetos soltos: o carro não tropeça em caco
const DEBRIS_LIFE := 25.0
const JET_TIME := 150.0             # segundos de esguicho do hidrante

signal broken(b: Breakable)

var obj_id := ""
var kind := "vidro"
var resist := 8.0
var size := Vector3.ONE
var broken_flag := false
var visual: Node3D
var _mat: Material
var _shape: CollisionShape3D


static func make(def: Dictionary, obj: String, vis: Node3D, xf: Transform3D, box_size := Vector3.ZERO) -> Breakable:
	var b := Breakable.new()
	var f: Dictionary = def.get("fisica", {})
	b.obj_id = obj
	b.kind = String(f.get("quebra", "vidro"))
	b.resist = float(f.get("resiste", {"vidro": 6.0, "cerca": 16.0, "hidrante": 24.0}.get(b.kind, 10.0)))
	b.name = "quebravel_" + obj
	var tam: Array = def.get("tam", [1.0, 0.1, 1.0])
	b.size = box_size if box_size != Vector3.ZERO else Vector3(float(tam[0]), float(tam[2]) if tam.size() > 2 else 1.0, float(tam[1]))
	b.collision_layer = 1
	b.collision_mask = 0
	b.transform = xf
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(maxf(b.size.x, 0.06), maxf(b.size.y, 0.06), maxf(b.size.z, 0.06))
	cs.shape = bs
	cs.position = Vector3(0, b.size.y * 0.5, 0)
	b.add_child(cs)
	b._shape = cs
	if vis:
		vis.transform = Transform3D.IDENTITY
		b.add_child(vis)
		b.visual = vis
	return b


static func is_breakable(def: Dictionary) -> bool:
	return String(def.get("fisica", {}).get("tipo", "")) == "quebravel"


## Vidro de vitrine feito à parte (o prédio não junta este no lote de vidros).
static func glass_pane(xf: Transform3D, w: float, h: float, mat: Material) -> Breakable:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(w, h, 0.012)
	mi.mesh = bm
	mi.material_override = mat
	mi.position = Vector3(0, h * 0.5, 0)
	var holder := Node3D.new()
	holder.add_child(mi)
	var b := make({"fisica": {"quebra": "vidro", "resiste": 6.0}}, "vitrine", holder, xf, Vector3(w, h, 0.06))
	b._mat = mat
	return b


## Golpe de soco, tiro ou objeto arremessado (mesma assinatura de NpcBody/Cop.hit).
func hit(dmg: float, from: Vector3, _action := "", _impulse := Vector3.ZERO) -> void:
	if dmg >= resist:
		var dir := global_position + Vector3(0, size.y * 0.5, 0) - from
		smash(dir.normalized() * clampf(dmg * 0.15, 1.5, 8.0))


## Carro batendo: quebra se a velocidade contra a peça passar do limite. Devolve a fração da
## velocidade que o carro mantém (1 = nem sentiu), ou -1 se não quebrou (bate como muro).
func car_impact(speed_ms: float, dir: Vector3, car_mass: float) -> float:
	if broken_flag:
		return 1.0
	if speed_ms * 3.0 < resist:
		return -1.0
	var m := float(DB.objects.get(obj_id, {}).get("fisica", {}).get("massa", 20.0)) if obj_id != "vitrine" else 15.0
	smash(dir * speed_ms * 0.9)
	return clampf(1.0 - m / (m + car_mass) * 2.0, 0.5, 0.98)


func smash(vel: Vector3) -> void:
	if broken_flag:
		return
	broken_flag = true
	_shape.set_deferred("disabled", true)
	match kind:
		"vidro":
			_shards(vel)
		"cerca":
			_planks(vel)
		"hidrante":
			_hydrant(vel)
	broken.emit(self)


func _spawn_piece(local_center: Vector3, piece: Vector3, mat: Material, vel: Vector3, kg: float) -> RigidBody3D:
	var rb := RigidBody3D.new()
	rb.collision_layer = LAYER_DEBRIS
	rb.collision_mask = 1 | LAYER_DEBRIS
	rb.mass = maxf(kg, 0.05)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(maxf(piece.x, 0.03), maxf(piece.y, 0.03), maxf(piece.z, 0.03))
	cs.shape = bs
	rb.add_child(cs)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = piece
	mi.mesh = bm
	mi.material_override = mat
	rb.add_child(mi)
	get_parent().add_child(rb)
	rb.global_transform = global_transform * Transform3D(Basis.IDENTITY, local_center)
	rb.linear_velocity = vel
	rb.angular_velocity = Vector3(randf_range(-6, 6), randf_range(-6, 6), randf_range(-6, 6))
	get_tree().create_timer(DEBRIS_LIFE + randf() * 5.0).timeout.connect(rb.queue_free)
	return rb


func _shards(vel: Vector3) -> void:
	if visual:
		visual.visible = false
	var mat := _mat if _mat else Mats.glass()
	var n := clampi(int(size.x * size.y * 7.0), 6, 18)
	for i in n:
		var p := Vector3(randf_range(-0.45, 0.45) * size.x, randf_range(0.1, 0.95) * size.y, 0.0)
		var s := Vector3(randf_range(0.08, 0.28), randf_range(0.08, 0.32), 0.012)
		var v := vel * randf_range(0.5, 1.2) + Vector3(randf_range(-0.6, 0.6), randf_range(0.0, 1.2), randf_range(-0.6, 0.6))
		_spawn_piece(p, s, mat, v, 0.15)
	# o que sobra no caixilho: cacos menores caindo reto
	for i in n / 2:
		var p2 := Vector3(randf_range(-0.48, 0.48) * size.x, size.y * randf_range(0.6, 0.95), 0.0)
		_spawn_piece(p2, Vector3(0.06, 0.1, 0.01), mat, Vector3(0, -0.5, 0), 0.05)


func _planks(vel: Vector3) -> void:
	if visual:
		visual.visible = false
	var mat := Mats.surface("madeira_escura")
	var n := maxi(int(size.x / 0.5), 3)
	for i in n:
		var x := (float(i) + 0.5) / float(n) - 0.5
		var v := vel * randf_range(0.6, 1.1) + Vector3(0, randf_range(0.5, 1.8), 0)
		_spawn_piece(Vector3(x * size.x, size.y * 0.5, 0), Vector3(0.12, size.y * randf_range(0.7, 1.0), 0.025), mat, v, 2.5)
	for y: float in [0.25, 0.75]:
		_spawn_piece(Vector3(0, size.y * y, -0.03), Vector3(size.x * 0.48, 0.08, 0.025), mat, vel * 0.7, 3.0)
		_spawn_piece(Vector3(size.x * 0.25, size.y * y, -0.03), Vector3(size.x * 0.48, 0.08, 0.025), mat, vel * 0.8, 3.0)


func _hydrant(vel: Vector3) -> void:
	# o corpo do hidrante sai voando inteiro (vira objeto com física) e a água jorra do cano
	if visual:
		var rb := RigidBody3D.new()
		rb.collision_layer = LAYER_DEBRIS
		rb.collision_mask = 1 | LAYER_DEBRIS
		rb.mass = 40.0
		var cs := CollisionShape3D.new()
		var cy := CylinderShape3D.new()
		cy.radius = 0.13
		cy.height = size.y * 0.8
		cs.shape = cy
		cs.position = Vector3(0, size.y * 0.4, 0)
		rb.add_child(cs)
		remove_child(visual)
		rb.add_child(visual)
		get_parent().add_child(rb)
		rb.global_transform = global_transform * Transform3D(Basis.IDENTITY, Vector3(0, 0.05, 0))
		rb.linear_velocity = vel * 0.8 + Vector3.UP * 1.5
		rb.angular_velocity = vel.cross(Vector3.UP) * -1.5
	add_child(_water_jet())


func _water_jet() -> Node3D:
	var root := Node3D.new()
	root.name = "esguicho"
	var p := CPUParticles3D.new()
	p.amount = 320
	p.lifetime = 1.5
	p.direction = Vector3.UP
	p.spread = 7.0
	p.initial_velocity_min = 8.0
	p.initial_velocity_max = 10.5
	p.gravity = Vector3(0, -9.8, 0)
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.2
	p.particle_flag_align_y = true
	var sm := SphereMesh.new()
	sm.radius = 0.04
	sm.height = 0.16
	sm.radial_segments = 6
	sm.rings = 3
	p.mesh = sm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.78, 0.88, 0.95, 0.55)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.roughness = 0.1
	mat.metallic_specular = 0.8
	p.material_override = mat
	p.position = Vector3(0, 0.15, 0)
	root.add_child(p)
	# poça que cresce embaixo
	var puddle := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.3
	cm.bottom_radius = 0.3
	cm.height = 0.01
	puddle.mesh = cm
	var pm := StandardMaterial3D.new()
	pm.albedo_color = Color(0.35, 0.42, 0.48, 0.6)
	pm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pm.roughness = 0.05
	puddle.material_override = pm
	puddle.position = Vector3(0, 0.012, 0)
	root.add_child(puddle)
	var tw := root.create_tween()
	tw.tween_property(puddle, "scale", Vector3(9, 1, 9), 40.0)
	get_tree().create_timer(JET_TIME).timeout.connect(func() -> void:
		if is_instance_valid(p):
			p.emitting = false)
	return root


func is_spraying() -> bool:
	var j := get_node_or_null("esguicho")
	return j != null and (j.get_child(0) as CPUParticles3D).emitting
