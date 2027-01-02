extends SceneTree
## godot --headless --path . -s res://tools/reflexo_facial_probe.gd
## Contato, contração e soltura avaliados no mesmo instante da reprise.

var failures := 0


func _check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("Falha no reflexo facial: ", label)


func _react(b: Human3D, age: float, flank := 1., zone := "head", kind := "") -> Vector2:
	b.damage([{"kind":"hit", "z":zone, "side":0, "local":Vector2(.31, -.18),
			"pw":.93, "flank":flank, "arc":.65, "rise":.18, "t":age, "impact_kind":kind}], 0)
	b.mood(.25, .20, .44, .57, .26, 0.)
	return Vector2(b.head_mesh.get_blend_shape_value(0),
		b.head_mesh.get_blend_shape_value(Human3D.EXPR.size()))


func _athlete(div: String) -> void:
	var world := GameWorld.new()
	world.rng.seed = 129
	var athlete := FighterGenerator.make(world, div, 70., 29, false, "BRA")
	var rig := Rig2D.from_fighter(world, athlete, 1.)
	var state := world.rng.state
	var holder := Node3D.new()
	var b := Human3D.make(rig, holder)
	var start := _react(b, 0.)
	var peak := _react(b, .07)
	var decay := _react(b, .142)
	_check(peak.x > peak.y and peak.y > start.y, "contração bilateral assimétrica")
	_check(start.x < decay.x and decay.x < peak.x and _react(b, .18) == start, "soltura")
	_check(_react(b, .07) == peak, "reprise")
	_check(_react(b, .07, -1.).is_equal_approx(Vector2(peak.y, peak.x)), "lado da luva")
	_check(_react(b, .07, 1., "head", "glance").x < peak.x, "raspão")
	_check(_react(b, .07, 1., "body") == start, "contato no corpo")
	AppSettings.reduce_motion = true
	_check(_react(b, .07) == start, "movimento reduzido")
	AppSettings.reduce_motion = false
	# Apagado, a pálpebra deixa de arregalar: o repouso de comparação é o dele, não o de quem luta.
	rig.ko = true
	var out_cold := _react(b, 0.)
	_check(_react(b, .07) == out_cold and out_cold.x >= start.x, "sem contração no apagão")
	_check(world.rng.state == state, "aleatoriedade")
	print(div, " · pálpebras em 0/70/142 ms ", start, " ", peak, " ", decay)
	holder.free()


func _initialize() -> void:
	var initial := AppSettings.reduce_motion
	AppSettings.reduce_motion = false
	for div: String in ["M66", "F57"]:
		_athlete(div)
	AppSettings.reduce_motion = initial
	for angle in [.1, .24, .41, .45, .81]:
		var yaw := Human3D._eye_angle(angle, .42)
		_check(yaw > .0 and yaw < .42 and is_equal_approx(yaw, -Human3D._eye_angle(-angle, .42)), "limite ocular")
		_check(is_equal_approx(yaw, angle) if angle < .29 else yaw < angle, "desaceleração")
	quit(1 if failures else 0)
