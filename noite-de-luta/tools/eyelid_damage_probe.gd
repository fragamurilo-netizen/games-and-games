extends SceneTree
## godot --headless --path . -s res://tools/eyelid_damage_probe.gd
## Testa a abertura dos dois olhos, incluindo a malha dos cílios e a reprise.

var failures := 0


func _check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("Falha em ", label)


func _lids(b: Human3D, blink := 0.0, strain := 0.0) -> Vector2:
	b.mood(blink, 0., 0., 0., strain, 0.)
	return Vector2(b.head_mesh.get_blend_shape_value(0),
		b.head_mesh.get_blend_shape_value(Human3D.EXPR.size()))


func _sculpt(b: Human3D, key: String) -> void:
	var d := HumanData.get_one()
	var shapes := b._shapes(d, key, d.pos)
	var positive: PackedVector3Array = shapes[0][0]
	var negative: PackedVector3Array = shapes.back()[0]
	var first := int(d.info.parts[key][0])
	var count := Vector2i.ZERO
	var original := d.delta("e:blink")
	var expected := {}
	for i in original[0].size():
		expected[original[0][i]] = original[1][i] * b.unit
	for i in positive.size():
		var j := d.rpos[first+i]
		var delta: Vector3 = expected.get(j, Vector3.ZERO)
		if not (positive[i] + negative[i]).is_equal_approx(delta):
			_check(false, "piscar mudou em " + key)
			return
		if not positive[i].is_zero_approx():
			_check(d.pos[j].z > 0., "vazamento no lado positivo")
			count.x += 1
		if not negative[i].is_zero_approx():
			_check(d.pos[j].z < 0., "vazamento no lado negativo")
			count.y += 1
	_check(count.x > 0 and count.y > 0, key + " sem movimento")
	print(key, " · vértices por lado ", count)


func _initialize() -> void:
	var world := GameWorld.new()
	world.rng.seed = 129
	var athlete := FighterGenerator.make(world, "F57", 70., 29, false, "BRA")
	var r := Rig2D.from_fighter(world, athlete, 1.)
	var rng_before := world.rng.state
	var holder := Node3D.new()
	var b := Human3D.make(r, holder)
	_sculpt(b, "head")
	_sculpt(b, "lash")
	AppSettings.injuries = 0
	r.swelling = 1.
	r.face_marks = Vector4(0., 0., .75, .9)
	_check(_lids(b) == Vector2.ZERO, "trauma de nariz e lábio")
	r.face_marks = Vector4(.32, 0., 0., 0.)
	r.swelling = .36
	var first := _lids(b)
	r.face_marks = Vector4(.81, .46, .3, .2)
	r.swelling = 1.14
	var peak := _lids(b)
	_check(peak.x > .84 and first.x > 0. and first.x < peak.x and first.y + peak.y == 0., "progressão unilateral")
	_check(_lids(b, 1., 1.).is_equal_approx(Vector2.ONE), "piscar durante o golpe")
	_check(_lids(b, .5).is_equal_approx(peak.lerp(Vector2.ONE, .5)), "piscar parcial")
	r.dir = -1.
	_check(_lids(b) == Vector2(0., peak.x), "canto oposto")
	r.wear.age_face(28., r.face_marks)
	var rec := r.wear.snapshot()
	b.damage([], 0)
	var old: Vector4 = b.surface.get_shader_parameter("mature")
	_check(old.x > 0. and old.x < r.face_marks.x, "hematoma em maturação")
	AppSettings.injuries = 1
	var reduced := _lids(b)
	_check(reduced.x == 0. and reduced.y > 0. and reduced.y < peak.x * .3, "reduzido")
	AppSettings.injuries = 2
	b.damage([], 0)
	_check(_lids(b, .4).is_equal_approx(Vector2(.4, .4)), "desligado")
	_check(b.surface.get_shader_parameter("mature") == Vector4.ZERO, "hematoma desligado")
	r.wear.clear()
	AppSettings.injuries = 0
	r.wear.restore(rec)
	b.damage([], 0)
	_check(b.surface.get_shader_parameter("mature") == old, "reprise")
	_check(world.rng.state == rng_before, "sorteio indevido")
	print("Oclusão · inicial ", first, ", pico ", peak, ", reduzida no outro canto ", reduced, " · falhas ", failures)
	holder.free()
	quit(1 if failures else 0)
