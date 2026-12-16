class_name Thrown
extends RigidBody3D
## Objeto arremessado (GDD cap. 4.2): pedra e garrafa machucam onde batem; granada, dinamite e
## carga explodem quando o pavio acaba; coquetel incendiário espalha fogo; gás e fumaça soltam
## nuvem. Tudo passa pelo ActionGate pela ação da arma (`Ballistics.explode` e `Wounds.apply`).

var def: Dictionary = {}
var actor: Variant = null
var thrower: Node3D
var fuse := -1.0
var _done := false
var _t := 0.0


static func launch(weapon_def: Dictionary, from: Vector3, vel: Vector3, by: Node3D, who: Variant) -> Thrown:
	var t := Thrown.new()
	t.def = weapon_def
	t.actor = who
	t.thrower = by
	t.mass = maxf(float(weapon_def.get("peso", 0.5)), 0.1)
	t.collision_layer = 64
	t.collision_mask = 1 | 2 | 4 | 32 | 64 | 128
	t.continuous_cd = true
	t.contact_monitor = true
	t.max_contacts_reported = 4
	var efeito := String(weapon_def.get("efeito", ""))
	if efeito == "explosao" and String((weapon_def.get("modelo", {}) as Dictionary).get("tipo", "")) in ["granada", "granada_cano", "dinamite"]:
		t.fuse = 3.2
	var mi := MeshInstance3D.new()
	mi.mesh = WeaponMesh.build(weapon_def)
	t.add_child(mi)
	var cs := CollisionShape3D.new()
	var sp := SphereShape3D.new()
	sp.radius = 0.06
	cs.shape = sp
	t.add_child(cs)
	by.get_tree().current_scene.add_child(t) if by.get_tree().current_scene else by.get_parent().add_child(t)
	t.global_position = from
	t.linear_velocity = vel
	t.angular_velocity = Vector3(randf_range(-8, 8), randf_range(-8, 8), randf_range(-8, 8))
	if by is CollisionObject3D:
		t.add_collision_exception_with(by)
	t.body_entered.connect(t._on_hit)
	return t


func _physics_process(delta: float) -> void:
	_t += delta
	if fuse > 0.0:
		fuse -= delta
		if fuse <= 0.0:
			_burst()
	if _t > 20.0 and not _done:
		queue_free()


func _on_hit(other: Node) -> void:
	if _done:
		return
	var efeito := String(def.get("efeito", "contusao"))
	if fuse > 0.0:
		return     # granada quica e rola até o pavio acabar
	match efeito:
		"explosao", "fogo", "gas", "fumaca":
			_burst()
		_:
			if linear_velocity.length() > 4.0:
				var target := Ballistics._actor_of(other)
				if target:
					var person = target.get("person")
					var dir := linear_velocity.normalized()
					if person is Person:
						var hit := {"osso": 4 if global_position.y - target.global_position.y > 1.4 else 2,
								"regiao": "cabeca" if global_position.y - target.global_position.y > 1.4 else "peito", "ponto": global_position}
						var r := Wounds.of(target).apply(hit, float(def.get("dano", 12)) * linear_velocity.length() / 14.0, 0.0, "contusao", "arremesso", actor, global_position - dir, dir)
						if not r.get("bloqueado", false) and target.has_method("on_hit_physics"):
							target.on_hit_physics(float(def.get("dano", 12)), global_position - dir, "arremesso", dir, hit)
				if String((def.get("modelo", {}) as Dictionary).get("tipo", "")) == "garrafa":
					_done = true
					queue_free()


func _burst() -> void:
	if _done:
		return
	_done = true
	var efeito := String(def.get("efeito", ""))
	if efeito == "explosao":
		Ballistics.explode(get_world_3d(), global_position, def, actor, thrower)
	elif efeito == "fogo":
		FireArea.ignite(get_parent(), global_position, float(def.get("raio", 3.0)), actor)
	elif efeito in ["gas", "fumaca"] and GoreFx.current:
		GoreFx.current.smoke(global_position, float(def.get("raio", 6.0)), efeito == "gas")
	queue_free()
