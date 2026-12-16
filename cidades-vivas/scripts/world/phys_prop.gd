class_name PhysProp
extends RigidBody3D
## Objeto solto do mundo (lixeira, vaso, luminária, criado-mudo...): fica parado e congelado
## (custo zero) até alguém bater nele. Aí vira corpo rígido de verdade no Jolt: voa, tomba,
## rola e acaba dormindo onde parou. Tipo e massa vêm de "fisica" em data/objects.json:
##   leve  — o carro passa por cima e arremessa; a pessoa a pé empurra.
##   medio — o carro empurra e perde velocidade; a pessoa a pé só desloca um pouco.
## Camada 7 ("objetos soltos"): o chão do carro e os raios de navegação não enxergam estes objetos.

const LAYER_PROP := 64

var obj_id := ""
var kind := "leve"
var home := Transform3D.IDENTITY
var size := Vector3.ONE
var knocked := false


static func make(def: Dictionary, obj: String, visual: Node3D, xf: Transform3D) -> PhysProp:
	var p := PhysProp.new()
	var f: Dictionary = def.get("fisica", {})
	p.obj_id = obj
	p.kind = String(f.get("tipo", "leve"))
	p.mass = maxf(float(f.get("massa", 10.0)), 0.5)
	p.name = "solto_" + obj
	var tam: Array = def.get("tam", [0.5, 0.5, 0.5])
	p.size = Vector3(float(tam[0]), float(tam[2]) if tam.size() > 2 else 0.8, float(tam[1]))
	p.collision_layer = LAYER_PROP
	p.collision_mask = 1 | 2 | 4 | 8 | 32 | LAYER_PROP
	p.transform = xf
	p.home = xf
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(maxf(p.size.x * 0.92, 0.08), maxf(p.size.y, 0.08), maxf(p.size.z * 0.92, 0.08))
	cs.shape = bs
	cs.position = Vector3(0, p.size.y * 0.5, 0)
	p.add_child(cs)
	# centro de massa um pouco abaixo do meio: tomba, mas não fica de pé à toa
	p.center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	p.center_of_mass = Vector3(0, p.size.y * 0.4, 0)
	var pm := PhysicsMaterial.new()
	pm.friction = 0.8
	pm.bounce = 0.15
	p.physics_material_override = pm
	p.linear_damp = 0.15
	p.angular_damp = 0.6
	p.can_sleep = true
	p.freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
	p.freeze = true
	visual.transform = Transform3D.IDENTITY
	p.add_child(visual)
	return p


## Empurrão vindo de fora (carro, pessoa, explosão): solta o objeto e aplica o impulso num
## ponto um pouco acima do centro, para ele girar e tombar em vez de deslizar.
func knock(impulse: Vector3, at_world := Vector3.INF) -> void:
	if freeze:
		freeze = false
	knocked = true
	sleeping = false
	var off := Vector3(0, size.y * 0.7, 0)
	if at_world != Vector3.INF:
		off = at_world - global_position
		off.y = clampf(off.y, size.y * 0.3, size.y)
	apply_impulse(impulse, off)


func moved_from_home() -> float:
	return global_position.distance_to(home.origin)


static func is_loose(def: Dictionary) -> bool:
	return String(def.get("fisica", {}).get("tipo", "fixo")) in ["leve", "medio"] and def.get("slots", []).is_empty()


## Todos os objetos soltos que encostam numa caixa (centro, meia-medida, rotação).
static func overlapping(world: World3D, xf: Transform3D, half: Vector3) -> Array:
	var bs := BoxShape3D.new()
	bs.size = half * 2.0
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = bs
	q.transform = xf
	q.collision_mask = LAYER_PROP
	var out: Array = []
	for hit in world.direct_space_state.intersect_shape(q, 16):
		if hit["collider"] is PhysProp:
			out.append(hit["collider"])
	return out
