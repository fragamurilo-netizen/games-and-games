class_name AdoptedDog
extends Node3D
## Animal doméstico desenhado com as mesmas malhas articuladas da fauna.
## Ele circula na área livre perto de casa e repousa quando ninguém está por perto.

var model: Node3D
var player: Node3D
var home: Vector3
var trail := PackedVector3Array()
var moves_at := 0.0
var _walking := false
var _phase := 0.0
var _leg_scale := 0.0
var _index := 0


func setup(house: Building, variant: int, who: Node3D) -> void:
	player = who
	model = AnimalBuilder.instantiate("cachorro", variant)
	add_child(model)
	var door := house.entrance_world
	var rel := house.world_xf()
	var local := rel.affine_inverse() * door
	var front := 1.0 if local.z >= 0 else -1.0
	# Três posições na frente da casa, sem sair do lote nem cruzar paredes da planta.
	for q in [Vector3(-0.9, 0, front * 1.0), Vector3(0.9, 0, front * 1.0), Vector3(0, 0, front * 0.6)]:
		var at: Vector3 = door + rel.basis * q
		if Terrain.current:
			at.y = Terrain.current.height(at.x, at.z) + 0.03
		trail.append(at)
	home = trail[0]
	global_position = home


func react() -> void:
	moves_at = float(Time.get_ticks_msec()) / 1000.0 + 2.5


func _process(dt: float) -> void:
	if model == null or trail.is_empty():
		return
	var now := float(Time.get_ticks_msec()) / 1000.0
	var player_near := is_instance_valid(player) and player.global_position.distance_to(global_position) < 30.0
	visible = player_near
	if not player_near:
		return
	var next := trail[_index]
	_walking = now >= moves_at
	var offset := next - global_position
	if _walking and offset.length() > 0.06:
		rotation.y = lerp_angle(rotation.y, atan2(offset.x, offset.z), minf(8.0 * dt, 1.0))
		global_position = global_position.move_toward(next, 0.85 * dt)
	else:
		if _walking:
			_index = (_index + 1) % trail.size()
			moves_at = now + 5.0 + float(_index) * 2.0
		_walking = false
	_phase += dt
	_leg_scale = move_toward(_leg_scale, 1.0 if _walking else 0.0, dt * 4.0)
	var legs: Array = model.get_meta("pernas", [])
	for i in legs.size():
		legs[i].rotation.x = sin(_phase * 10.0 + (PI if i in [1, 2] else 0.0)) * _leg_scale * 0.43
	var tail: Node3D = model.get_meta("rabo", null)
	if tail:
		tail.rotation.y = sin(_phase * (8.0 if _walking else 5.5)) * 0.31
