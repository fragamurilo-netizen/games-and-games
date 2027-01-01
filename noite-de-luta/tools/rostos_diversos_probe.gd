extends SceneTree
## godot --headless --path . --script res://tools/rostos_diversos_probe.gd
## Mede só a contribuição do perfil em um mesmo molde de repouso. Os
## atletas da amostra têm a mesma idade, escola e país e duas divisões.
const Relief := preload("res://scripts/ui/fight2d/face_relief.gd")
const Studio := preload("res://scripts/ui/fight2d/athlete_studio_3d.gd")
var checks := 0
var failures := 0


func _check(good: bool, label: String) -> void:
	checks += 1
	if not good:
		if failures < 6:
			printerr(label)
		failures += 1


func _measure(d: HumanData, r: Rig2D) -> PackedVector3Array:
	var p := d.pos.duplicate()
	Relief.sculpt(r,d,p)
	return p


func _clear(d: HumanData, p: PackedVector3Array) -> bool:
	for part: String in ["eyes","teeth","tongue","lash","body"]:
		for id: int in d.tris[part]:
			var i := d.rpos[id]
			if p[i] != d.pos[i]:
				return false
	return true


func _shape(d: HumanData, p: PackedVector3Array) -> Vector2:
	var displacement := 0.
	var turned := 0
	var ids: PackedInt32Array = d.tris.head
	for q in range(0,ids.size(),3):
		var a := d.rpos[ids[q]]
		var b := d.rpos[ids[q+1]]
		var c := d.rpos[ids[q+2]]
		displacement = maxf(displacement,p[a].distance_to(d.pos[a]))
		displacement = maxf(displacement,p[b].distance_to(d.pos[b]))
		displacement = maxf(displacement,p[c].distance_to(d.pos[c]))
		var n := (d.pos[b]-d.pos[a]).cross(d.pos[c]-d.pos[a])
		var m := (p[b]-p[a]).cross(p[c]-p[a])
		if n.dot(m)<0.:
			turned += 1
	return Vector2(displacement,turned)


func _eyes(r: Rig2D, side: float) -> void:
	r._other_iris = Color("#663728")
	r._other_iris_side = side
	var holder := Node3D.new()
	var human := Human3D.make(r,holder)
	var iris: Vector3 = human.eye_mat.get_shader_parameter("stroma")
	_check(iris.x >= .909 and iris.x <= 1.091 and iris.y >= 0. and iris.y <= 1., "Íris fora da faixa")
	_check(is_equal_approx(iris.x,clampf(r.face.iris_scale,.91,1.09)), "Raio da íris diferente da ficha")
	var left: Color = human.eye_mat.get_shader_parameter("iris_l")
	var right: Color = human.eye_mat.get_shader_parameter("iris_r")
	_check(left == (r._other_iris if side > 0. else r.eye_col), "Íris esquerda incorreta")
	_check(right == (r._other_iris if side < 0. else r.eye_col), "Íris direita incorreta")
	holder.free()


func _sample(w: GameWorld, d: HumanData, division: String) -> void:
	var spans := {}
	var marks := HumanFit._mark_ids(d)
	var largest := 0.
	var flips := 0
	for i in 24:
		var a := FighterGenerator.make(w,division,74.,28,false,"BRA","boxe")
		var state := w.rng.state
		var r := Rig2D.from_fighter(w,a,1.)
		var p := _measure(d,r)
		_check(p != d.pos, "Perfil ausente em %s %d" % [division,i])
		_check(p == _measure(d,Studio._studio_rig(w,a)), "Estúdio divergente")
		_check(_clear(d,p), "Alteração de olhos, dentes, língua, cílios ou corpo")
		for key: int in [33,133,160,144,362,385,387,263,373,380,158,153,13,14,61,291]:
			var j := marks[FacePoints.I[key]]
			_check(p[j] == d.pos[j], "Alterado o bordo do olho ou da boca %d" % key)
		var stats := _shape(d,p)
		largest = maxf(largest,stats.x)
		flips += int(stats.y)
		for axis: Array in [["mandíbula",172,2],["queixo",176,2],["nariz",4,0],["arcada",66,0]]:
			var id := marks[FacePoints.I[axis[1]]]
			var cm: float = (p[id]-d.pos[id])[axis[2]] * 10.
			var interval: Vector2 = spans.get(axis[0],Vector2(INF,-INF))
			spans[axis[0]] = Vector2(minf(interval.x,cm),maxf(interval.y,cm))
		if i < 2:
			_eyes(r,-1. if i == 0 else 1.)
			r.face["real_key"] = "perfil"
			_check(_measure(d,r)==d.pos,"Perfil real alterado")
			r.face.erase("real_key")
			a.replay_look = a.look.duplicate(true)
			a.replay_look["geo"] = {"ch": .035}
			var measured := Rig2D.from_fighter(w,a,1.)
			_check(measured.face.has("measured_face") and _measure(d,measured)==d.pos,"Rosto medido alterado")
			r.face["portrait_key"] = "estudio"
			var studio := _measure(d,r)
			var jaw := marks[FacePoints.I[172]]
			_check(absf(studio[jaw].z-d.pos[jaw].z) <= absf(p[jaw].z-d.pos[jaw].z), "Retrato alterado além do necessário")
		_check(state == w.rng.state, "Sorteio da carreira alterado")
	for key: String in spans:
		var delta: float = spans[key].y-spans[key].x
		_check(delta>.16,"Pouca variedade em "+key)
		print("%s · %s · amplitude local %.2f mm" % [division,key,delta*10.])
	print("%s · deslocamento máximo %.2f mm · triângulos invertidos %d" % [division,largest*100.,flips])
	_check(largest < .15 and flips==0,"Malha fora dos limites")


func _initialize() -> void:
	var w := GameWorld.new()
	w.rng.seed = 261
	var d := HumanData.get_one()
	_sample(w,d,"M77")
	_sample(w,d,"F57")
	print("Rostos · 48 atletas · %d verificações · %d falhas" % [checks,failures])
	quit(int(failures > 0))
