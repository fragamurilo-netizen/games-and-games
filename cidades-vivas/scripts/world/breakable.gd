class_name Breakable
extends StaticBody3D
## Coisa do mundo que quebra (GDD cap. 1.6 e 7.2): fica parada e é sólida como uma parede até
## levar um golpe acima da resistência. Três jeitos de quebrar (data/objects.json, "fisica":
## {"tipo": "quebravel", "quebra": ..., "resistencia": ...}):
##   vidro    — vitrine e painel de vidro: estilhaça em cacos que caem e ficam no chão; o vão
##              fica aberto (dá para passar);
##   madeira  — cerca e tapume: as tábuas soltam e voam na direção da batida;
##   hidrante — a tampa voa e sobe um esguicho d'água por um bom tempo, que molha e assusta
##              quem está perto e empurra objetos leves.
## Golpe vem de carro (energia da batida), tiro, objeto arremessado, soco ou pé de cabra.
## Quem quebra de propósito comete "dano" (Bus.broken avisa a polícia e assusta os moradores).

const LAYER_WORLD := 1
const SHARD_LAYER := 64

var obj_id := ""
var mode := "vidro"
var resist := 10.0
var mass := 15.0
var size := Vector3.ONE
var broken := false
var visual: Node3D
var _shape: CollisionShape3D
var _jet: GPUParticles3D
var _jet_t := 0.0
var _mat: Material


static func make(def: Dictionary, obj: String, node: Node3D, xf: Transform3D) -> Breakable:
	var b := Breakable.new()
	var f: Dictionary = def.get("fisica", {})
	b.obj_id = obj
	b.name = "quebravel_" + obj
	b.mode = String(f.get("quebra", "vidro"))
	b.resist = float(f.get("resistencia", 10.0))
	b.mass = float(f.get("massa", 15.0))
	var tam: Array = def.get("tam", [0.5, 0.5, 0.5])
	b.size = Vector3(float(tam[0]), float(tam[2]) if tam.size() > 2 else 1.0, float(tam[1]))
	b.transform = xf
	node.transform = Transform3D.IDENTITY
	b.visual = node
	b.add_child(node)
	b._add_shape(Vector3(0, b.size.y * 0.5, 0), b.size)
	return b


## Painel de vidro solto (vitrine de loja), já no lugar: centro, giro e tamanho.
static func pane(xf: Transform3D, sz: Vector3, mat: Material) -> Breakable:
	var b := Breakable.new()
	b.obj_id = "vitrine"
	b.name = "vitrine"
	b.mode = "vidro"
	b.resist = 14.0
	b.mass = 18.0
	b.size = sz
	b.transform = xf
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	b._mat = mat
	b.visual = mi
	b.add_child(mi)
	b._add_shape(Vector3.ZERO, Vector3(sz.x, sz.y, maxf(sz.z, 0.08)))
	return b


func _add_shape(at: Vector3, sz: Vector3) -> void:
	collision_layer = LAYER_WORLD
	collision_mask = 0
	_shape = CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(maxf(sz.x, 0.05), maxf(sz.y, 0.05), maxf(sz.z, 0.05))
	_shape.shape = bs
	_shape.position = at
	add_child(_shape)


static func is_breakable(def: Dictionary) -> bool:
	return String(def.get("fisica", {}).get("tipo", "")) == "quebravel"


## Golpe pontual (tiro, soco, objeto arremessado). Devolve true se quebrou.
func hit(dmg: float, from: Vector3, by_player := true) -> bool:
	if broken:
		return false
	if dmg < resist:
		if mode == "vidro" and dmg > resist * 0.5:
			_crack()
		return false
	var dir := global_position - from
	dir.y = 0.0
	shatter(dir.normalized() * clampf(dmg * 0.25, 1.0, 6.0), by_player)
	return true


## Batida de carro: a energia (massa e velocidade do carro) contra a resistência. Devolve true
## se quebrou; aí o carro passa e perde só um pouco de velocidade.
func hit_by_vehicle(v_mass: float, impact: float, vel: Vector3, by_player: bool) -> bool:
	if broken:
		return false
	var e := impact * sqrt(v_mass / 1000.0) * 3.0
	if e < resist:
		return false
	shatter(vel * 0.7 + Vector3.UP * 1.5, by_player)
	return true


func _crack() -> void:
	# vidro trincado: fica mais fraco e mais opaco
	resist *= 0.6
	if visual is MeshInstance3D and _mat is StandardMaterial3D:
		var m := (_mat as StandardMaterial3D).duplicate() as StandardMaterial3D
		m.albedo_color = m.albedo_color.lightened(0.35)
		m.albedo_color.a = minf(m.albedo_color.a + 0.25, 0.85)
		(visual as MeshInstance3D).material_override = m


func shatter(push: Vector3, by_player := true) -> void:
	if broken:
		return
	broken = true
	_shape.set_deferred("disabled", true)
	match mode:
		"vidro":
			visual.visible = false
			_spawn_pieces(14, Vector3(0.14, 0.12, 0.008), push, Color(0.75, 0.85, 0.9, 0.55), 0.4)
		"madeira":
			visual.visible = false
			_spawn_pieces(5, Vector3(0.12, 0.08, size.x * 0.45), push, Color(0.55, 0.4, 0.26), 3.0, true)
		"hidrante":
			_spawn_pieces(1, Vector3(0.26, 0.12, 0.26), push + Vector3.UP * 5.0, Color(0.75, 0.12, 0.1), 4.0)
			_start_jet()
	if is_inside_tree():
		var bus := get_node_or_null("/root/Bus")
		if bus and bus.has_signal("broken"):
			bus.emit_signal("broken", global_position, mode, by_player)


func _spawn_pieces(n: int, piece: Vector3, push: Vector3, col: Color, kg: float, planks := false) -> void:
	if not is_inside_tree():
		return
	var parent := get_parent()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	if col.a < 1.0:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.metallic = 0.4
		mat.roughness = 0.05
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(global_position)
	for i in n:
		var rb := RigidBody3D.new()
		rb.name = "caco"
		rb.collision_layer = SHARD_LAYER
		rb.collision_mask = LAYER_WORLD | SHARD_LAYER
		rb.mass = kg
		var s := piece * Vector3(rng.randf_range(0.6, 1.4), rng.randf_range(0.6, 1.4), 1.0)
		if planks:
			s = Vector3(piece.x, piece.y, piece.z * rng.randf_range(0.8, 1.2))
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(maxf(s.x, 0.03), maxf(s.y, 0.03), maxf(s.z, 0.03))
		cs.shape = bs
		rb.add_child(cs)
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = s
		mi.mesh = bm
		mi.material_override = mat
		rb.add_child(mi)
		var local := Vector3(rng.randf_range(-0.5, 0.5) * size.x, rng.randf_range(0.1, 0.9) * size.y, 0.0)
		if mode == "vidro":
			local.y = rng.randf_range(-0.45, 0.45) * size.y
		rb.transform = Transform3D(Basis.from_euler(Vector3(rng.randf() * TAU, rng.randf() * TAU, rng.randf() * TAU)), global_transform * local)
		parent.add_child(rb)
		rb.linear_velocity = push * rng.randf_range(0.5, 1.2) + Vector3(rng.randf_range(-1, 1), rng.randf_range(0, 1.5), rng.randf_range(-1, 1))
		rb.angular_velocity = Vector3(rng.randf_range(-8, 8), rng.randf_range(-8, 8), rng.randf_range(-8, 8))
		# cacos ficam no chão um tempo e somem (não pesam para sempre)
		parent.get_tree().create_timer(40.0 + rng.randf() * 20.0).timeout.connect(func() -> void:
			if is_instance_valid(rb):
				rb.queue_free())


func _start_jet() -> void:
	_jet = GPUParticles3D.new()
	_jet.name = "esguicho"
	_jet.amount = 260
	_jet.lifetime = 1.6
	_jet.position = Vector3(0, size.y * 0.85, 0)
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3.UP
	pm.spread = 7.0
	pm.initial_velocity_min = 9.0
	pm.initial_velocity_max = 11.5
	pm.gravity = Vector3(0, -9.8, 0)
	pm.scale_min = 0.6
	pm.scale_max = 1.4
	pm.color = Color(0.85, 0.93, 1.0, 0.7)
	_jet.process_material = pm
	var qm := SphereMesh.new()
	qm.radius = 0.06
	qm.height = 0.12
	qm.radial_segments = 6
	qm.rings = 3
	var wm := StandardMaterial3D.new()
	wm.albedo_color = Color(0.82, 0.9, 1.0, 0.55)
	wm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wm.vertex_color_use_as_albedo = true
	wm.roughness = 0.05
	qm.material = wm
	_jet.draw_pass_1 = qm
	_jet.visibility_aabb = AABB(Vector3(-4, -1, -4), Vector3(8, 9, 8))
	add_child(_jet)
	_jet.emitting = true
	_jet_t = 90.0
	set_physics_process(true)


func jetting() -> bool:
	return _jet != null and _jet_t > 0.0


func _ready() -> void:
	set_physics_process(false)


func _physics_process(delta: float) -> void:
	if _jet == null:
		set_physics_process(false)
		return
	_jet_t -= delta
	if _jet_t <= 0.0:
		_jet.emitting = false
		set_physics_process(false)
		return
	# a água empurra para cima objetos leves que estiverem em cima do hidrante
	var top := global_transform * Vector3(0, size.y, 0)
	for p: PhysProp in PhysProp.overlapping(get_world_3d(), Transform3D(Basis.IDENTITY, top + Vector3(0, 1.0, 0)), Vector3(0.4, 1.0, 0.4)):
		if p.mass < 20.0:
			p.knock(Vector3.UP * p.mass * 12.0 * delta)
