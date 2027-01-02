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


## O homem atento abre o olho um pouco além do molde, e essa folga some conforme a pálpebra fecha (`Human3D.ALERT`).
func _open(v: Vector2, rest: Vector2, blink: float) -> Vector2:
	return v + Vector2(minf(0., rest.x), minf(0., rest.y)) * (1. - blink) * (Vector2.ONE - v)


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
	for div: String in ["M66", "F57"]:
		_athlete(div)
	quit(1 if failures else 0)


## Em repouso o olho delas já fica um pouco mais fechado no molde. Cada conta parte dessa folga.
func _athlete(div: String) -> void:
	var world := GameWorld.new()
	world.rng.seed = 129
	var athlete := FighterGenerator.make(world, div, 70., 29, false, "BRA")
	var r := Rig2D.from_fighter(world, athlete, 1.)
	var rng_before := world.rng.state
	var holder := Node3D.new()
	var b := Human3D.make(r, holder)
	b.calm = Vector3(0., 0., .3)
	b.mood(0., 0., 0., 0., 0., 0.)
	var faint := b.head_mesh.get_blend_shape_value(5)
	b.mood(0., 0., 0., .66, .22, 0.)
	_check(faint > 0. and is_zero_approx(b.head_mesh.get_blend_shape_value(5)), "sorriso residual em guarda")
	b.mood(0., 0., 0., .66, .22, .78)
	_check(is_equal_approx(b.head_mesh.get_blend_shape_value(5), .78), "provocação explícita em guarda")
	b.calm = Vector3.ZERO
	if div == "F57":
		_sculpt(b, "head")
		_sculpt(b, "lash")
	AppSettings.injuries = 0
	r.wear.sides = Vector4.ONE
	var rest := _lids(b)
	_check(rest.x == rest.y and rest.x < .15, "repouso")
	r.swelling = 1.
	r.face_marks = Vector4(0., 0., .75, .9)
	_check(_lids(b) == rest, "trauma de nariz e lábio")
	r.face_marks = Vector4(.32, 0., 0., 0.)
	r.swelling = .36
	var first := _lids(b)
	r.face_marks = Vector4(.81, .46, .3, .2)
	r.swelling = 1.14
	var peak := _lids(b)
	_check(peak.x > .84 and first.x > rest.x and first.x < peak.x and first.y == rest.y and peak.y == rest.y, "progressão unilateral")
	_check(_lids(b, 1., 1.).is_equal_approx(Vector2.ONE), "piscar durante o golpe")
	_check(_lids(b, .5).is_equal_approx(_open(Vector2(lerpf(1. - (1. - peak.x) / (1. - rest.x), 1., .5), .5), rest, .5)), "piscar parcial")
	# O olho inchado é do atleta, não do lado em que ele aparece: trocar de lado no octógono não passa a lesão para o outro.
	r.dir = -1.
	_check(_lids(b) == peak, "o inchaço pulou de olho com o giro")
	r.dir = 1.
	r.wear.sides[0] = -1.
	_check(_lids(b) == Vector2(rest.x, peak.x), "outro olho")
	r.wear.age_face(28., r.face_marks)
	var rec := r.wear.snapshot()
	b.damage([], 0)
	var old: PackedVector4Array = b.surface.get_shader_parameter("ripes")
	var marked: PackedVector4Array = b.surface.get_shader_parameter("bruises")
	_check(old[1].x > 0. and old[1].x < 1. and marked[1].x > 0. and marked[0].x == 0., "hematoma em maturação")
	AppSettings.injuries = 1
	var reduced := _lids(b)
	_check(reduced.x == rest.x and reduced.y > rest.y and reduced.y - rest.y < (peak.x - rest.x) * .3, "reduzido")
	AppSettings.injuries = 2
	b.damage([], 0)
	_check(_lids(b, .4).is_equal_approx(_open(Vector2(.4, .4), rest, .4)), "desligado")
	_check(b.surface.get_shader_parameter("harmed") == 0., "hematoma desligado")
	r.wear.clear()
	_check(r.wear.sides[0] == 0., "lado da lesão depois de limpar")
	AppSettings.injuries = 0
	r.wear.restore(rec)
	b.damage([], 0)
	_check(b.surface.get_shader_parameter("ripes") == old and r.wear.sides[0] == -1., "reprise")
	_check(world.rng.state == rng_before, "sorteio indevido")
	print("Oclusão ", div, " · repouso ", rest, ", inicial ", first, ", pico ", peak, ", reduzida no outro olho ", reduced, " · falhas ", failures)
	holder.free()
