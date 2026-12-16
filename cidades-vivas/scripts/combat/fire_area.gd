class_name FireArea
extends Node3D
## Fogo no chão (coquetel incendiário, botijão): chamas que tremem, luz laranja, queimadura em
## quem fica dentro (só em quem o ActionGate deixa) e marca preta quando apaga.

var radius := 3.0
var actor: Variant = null
var life := 24.0
var _tick := 0.0
var _light: OmniLight3D
var _flames: Array = []


static func ignite(parent: Node, at: Vector3, r: float, who: Variant) -> FireArea:
	var f := FireArea.new()
	f.radius = r
	f.actor = who
	f.name = "fogo"
	parent.add_child(f)
	f.global_position = at
	f._build()
	return f


func _build() -> void:
	_light = OmniLight3D.new()
	_light.light_color = Color(1.0, 0.55, 0.2)
	_light.light_energy = 5.0
	_light.omni_range = radius * 3.0
	_light.position = Vector3.UP * 0.8
	add_child(_light)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(1.0, 0.5, 0.12, 0.85)
	m.emission_enabled = true
	m.emission = Color(1.0, 0.42, 0.08)
	m.emission_energy_multiplier = 4.0
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	for i in int(radius * 6.0):
		var c := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.0
		cm.bottom_radius = randf_range(0.12, 0.3)
		cm.height = randf_range(0.4, 1.2)
		cm.radial_segments = 7
		cm.material = m
		c.mesh = cm
		var ang := randf() * TAU
		var d := sqrt(randf()) * radius * 0.8
		c.position = Vector3(cos(ang) * d, cm.height * 0.5, sin(ang) * d)
		add_child(c)
		_flames.append(c)


func _process(delta: float) -> void:
	life -= delta
	_tick += delta
	var k := clampf(life / 6.0, 0.0, 1.0)
	_light.light_energy = (4.0 + sin(Time.get_ticks_msec() * 0.03) * 1.2) * k
	for c: MeshInstance3D in _flames:
		c.scale = Vector3(1, (0.7 + 0.45 * absf(sin(Time.get_ticks_msec() * 0.011 + c.position.x * 7.0))) * k + 0.01, 1)
	if _tick >= 0.5:
		_tick = 0.0
		_burn()
	if life <= 0.0:
		queue_free()


func _burn() -> void:
	var q := PhysicsShapeQueryParameters3D.new()
	var sph := SphereShape3D.new()
	sph.radius = radius
	q.shape = sph
	q.transform = Transform3D(Basis.IDENTITY, global_position)
	q.collision_mask = 2
	for r: Dictionary in get_world_3d().direct_space_state.intersect_shape(q, 64):
		var t := Ballistics._actor_of(r["collider"])
		if t == null:
			continue
		var person = t.get("person")
		if person is Person:
			Wounds.of(t).apply({"osso": 14, "regiao": "perna", "ponto": t.global_position + Vector3.UP * 0.4}, 6.0, 0.0, "queimadura", "fogo", actor, global_position, Vector3.UP)
		elif t is Player:
			(t as Player).hurt(4.0, global_position)
