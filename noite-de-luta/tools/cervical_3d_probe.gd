extends SceneTree
## godot --headless --script res://tools/cervical_3d_probe.gd
## Usa os pesos reais da pele. Compara a área projetada de uma faixa da
## garganta em rotação com a mesma pose sem a compensação da seção.
const Studio := preload("res://scripts/ui/fight2d/athlete_studio_3d.gd")
const Guard := preload("res://scripts/ui/fight2d/faceoff_pose_3d.gd")
const NECK := Human3D.B_NECK
const HEAD := Body3D.B_HEAD
const CHEST := Body3D.B_CHEST
var errors := 0
var poses := 0


func _check(ok: bool, label: String) -> void:
	if not ok:
		printerr(label)
		errors += 1


func _area(body: Human3D, ring: PackedInt32Array) -> float:
	var points := PackedVector2Array()
	var frame: Transform3D = body._world[NECK].orthonormalized().inverse()
	for i in ring:
		var p := Vector3.ZERO
		for k in range(i*4,i*4+4):
			var w := Human3D._skin_weights[k]
			if w > .0:
				p += w * body.at(Human3D._skin_bones[k],body.shape_pos[i])
		var local := frame*p
		points.append(Vector2(local.x,local.z))
	var hull := Geometry2D.convex_hull(points)
	var area := 0.
	for j in range(1,hull.size()):
		area += hull[j-1].cross(hull[j])
	return absf(area) * .5


func _test(world: GameWorld, div_id: String, ring: PackedInt32Array) -> void:
	var f := FighterGenerator.make(world,div_id,72.,28,false,"BRA")
	var state := world.rng.state
	var rig := Rig2D.from_fighter(world,f,1.)
	var holder := Node3D.new()
	var b := Human3D.make(rig,holder)
	Studio._stand(b,rig)
	var rest: Vector3 = b.rest_pos[HEAD] - b.rest_pos[CHEST]
	var offset: Vector3 = b._world[HEAD].origin - b._world[CHEST].origin
	_check(offset.x > .09 and offset.x < .44 and absf(offset.y-rest.y) < .17,div_id+" pesagem")
	var ref := _area(b,ring)
	var minimum := INF
	var recovery := 0.
	for corner in 2:
		Guard.pose(b,rig,null,corner)
		var t: Transform3D = b._world[HEAD]
		var chest: Transform3D = b._world[CHEST]
		for pitch: float in [-.33,0.,.24]:
			var look := t.basis * Basis(Vector3.BACK,pitch)
			b.pose_block(HEAD,t.origin,look)
			b.settle(Vector3.INF,t.origin + look.x*6.)
			_check(b._world[HEAD].origin.is_equal_approx(t.origin) and b._world[CHEST].is_equal_approx(chest),div_id+" alvo deslocado")
			var neck: Transform3D = b._world[NECK]
			var pose: Vector2 = b.surface.get_shader_parameter("neck_pose")
			_check(neck.is_finite() and neck.basis.determinant() >= .999 and neck.basis.determinant() < 1.21,div_id+" volume")
			_check(pose.x * (-1. if corner == 0 else 1.) > .29,div_id+" lado")
			var area := _area(b,ring)
			b._world[NECK] = neck.orthonormalized()
			var rigid := _area(b,ring)
			b._world[NECK] = neck
			_check(area > .72*ref and area < ref*1.25 and area > rigid,div_id+" área")
			minimum = minf(minimum,area/ref)
			recovery += area/rigid - 1.
			poses += 1
	print("%s · altura relativa %.3f · avanço %.3f · seção mínima %.3f · ganho médio %.2f%%" % [
		div_id, offset.y/rest.y,offset.x,minimum,recovery*100./6.])
	_check(state == world.rng.state,div_id+" sorteio")
	holder.free()


func _initialize() -> void:
	var world := GameWorld.new()
	world.rng.seed = 21
	var d := HumanData.get_one()
	var ring := PackedInt32Array()
	for i in d.pos.size():
		var q := d.pos[i]
		if absf(q.y-6.054) < .085 and absf(q.z) < .68:
			ring.append(i)
	_check(ring.size() >= 12,"faixa incompleta")
	for div_id: String in ["M57","M77","M120","F52","F57","F66"]:
		_test(world,div_id,ring)
	print("Vértices %d · poses %d · falhas %d" % [ring.size(),poses,errors])
	quit(int(errors>0))
