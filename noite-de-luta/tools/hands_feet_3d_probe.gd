extends SceneTree
## godot --headless --path . --script res://tools/hands_feet_3d_probe.gd
## Conferir no esqueleto vestido, inclusive ao saltar até cada contato na reprise.
const DT := 1.0/60.0
const CASES := [["jab","parry"],["direto",""],["gancho","block"],
	["uppercut",""],["chute_baixo",""],["chute_corpo",""],["queda",""]]
var stage: FightStage2D
var arena: FightView3D
var failures := 0
var counts := Vector4i.ZERO
var old := {}
var slide := 0.0
var samples := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, why: String) -> void:
	if not condition:
		failures += 1
		if failures < 8:
			push_error(why)


func _side(i: int, lead: bool) -> int:
	var rig: Rig2D = stage.rigs[i]
	var near := (rig.lead() if lead else rig.rear()) == "n"
	return 0 if near == (rig.dir > 0.0) else 1


## Ponta de cada dedo em coordenadas da palma. X cresce para o dorso.
func _tips(body: Human3D, s: int) -> PackedVector3Array:
	var points := PackedVector3Array()
	var local := body.skel.get_bone_pose(Human3D.B_HAND+s).affine_inverse()
	for f in 5:
		var id := Human3D.B_FING+s*15+f*3+2
		var tip := body.skel.get_bone_global_pose(id) * (Vector3.UP*float(body.rest_len[id]))
		points.append((local*tip)/body.H)
	return points


func _hands(cue: Dictionary) -> void:
	var i: int = cue.side
	var actor: Human3D = arena._figs[i].body
	var other: Human3D = arena._figs[1-i].body
	if cue.type == "queda":
		for s in 2:
			var tips := _tips(actor,s)
			_check(tips[2].x < -0.19 and other._curl[s] > 0.57,"Pega ou apoio de queda fechou")
			counts.z += 1
	elif cue.code.ends_with("a"):
		var s := _side(i,cue.code.begins_with("L"))
		var tips := _tips(actor,s)
		for f in range(1,5):
			_check(tips[f].x < -0.075 and tips[f].y < 0.34, "Dedo no interior da palma em "+cue.k)
			if f > 1:
				_check(tips[f-1].distance_to(tips[f]) > 0.059,"Dedos cruzados em "+cue.k)
		_check(tips[0].x < tips[2].x - 0.067 and absf(tips[0].z) < 0.112,"Polegar exposto em "+cue.k)
		_check(float(actor._curl[1-s]) > 0.09,"Mão oposta não relaxou em "+cue.k)
		counts.x += 1
		if cue.defense == "parry":
			var side := _side(1-i,true)
			var palm := other.skel.get_bone_pose(Human3D.B_HAND+side)
			_check(_tips(other,side)[2].y > 0.47 and palm.basis.x.x*other.rig.dir < 0.0, "Palma fechada ou virada ao aparar")
			counts.y += 1


func _feet(i: int) -> void:
	var b: Human3D = arena._figs[i].body
	var r := b.rig
	for s in 2:
		var ld := "nl" if (s==0)==(r.dir>0.0) else "fl"
		var key := 2*i+s
		var sole := b.skel.get_bone_pose(Body3D.side_bone(s,Body3D.P_FOOT))
		var toe := b.skel.get_bone_pose(Human3D.B_BALL+s)
		var support := r.plant and arena._capture.resting(i,int(ld.begins_with(r.lead())))
		if not support or float(r._free_w[ld]) > 0.005 or float(r.feet_up[ld])+float(r.feet_tap[ld]) > 0.002 or toe.origin.y > b.H*0.1:
			old.erase(key)
			continue
		var end := toe.origin + toe.basis.y*float(b.rest_len[Human3D.B_BALL+s])
		_check(end.y > -0.015*b.H and sole.origin.y > -0.015*b.H,"Planta ou dedos sob a lona")
		_check(sole.basis.x.y > 0.32 and toe.basis.x.y > 0.74,"Sola invertida")
		var stamp := Vector2(r.feet[ld],r.feet_depth[ld])
		var pin := Vector2(toe.origin.x,toe.origin.z)
		if old.has(key) and stamp.distance_to(old[key][0]) < 0.001:
			slide += pin.distance_to(old[key][1])/b.H
			samples += 1
		if sole.origin.y > 0.18*b.H:
			counts.w += 1
		old[key] = [stamp,pin]


func _pose() -> PackedVector3Array:
	var points := PackedVector3Array()
	for i in 2:
		var b: Human3D = arena._figs[i].body
		for s in 2:
			for bone in [Human3D.B_HAND+s,Human3D.B_BALL+s,Human3D.B_FING+s*15+2,Human3D.B_FING+s*15+8]:
				var x := b.skel.get_bone_global_pose(bone)
				points.append_array(PackedVector3Array([x.origin,x.basis.x,x.basis.y]))
	return points


func _run() -> void:
	var w := GameWorld.new()
	w.rng.seed = 5
	var a := FighterGenerator.make(w,"M77",70,0,false,"BRA")
	var b := FighterGenerator.make(w,"M77",70,0,false,"USA")
	a.southpaw = false
	b.southpaw = true
	stage = FightStage2D.new()
	stage.setup(w,a,b)
	arena = FightView3D.new()
	arena.setup(stage)
	root.add_child(arena)
	arena.size = Vector2(640,360)
	stage.set_process(false)
	arena.set_process(false)
	var saved := []
	for tick in 60:
		stage._process(DT)
	for index in CASES.size():
		var k: String = CASES[index][0]
		var defense: String = CASES[index][1]
		var shot := k != "queda"
		stage.add_beat({"r":1,"t":10.0+index,"type":"golpe" if shot else "queda","side":index%2,
			"k":k if shot else "","pos":"solto","dist":1,"cage":false,"g":"","top":-1,
			"z":"leg" if k=="chute_baixo" else ("body" if k=="chute_corpo" else "head"),
			"hit":defense.is_empty(),"def":defense,"quality":0.74,"dmg":0.22,"impulse":0.54,
			"td":"duas_pernas","ok":false})
		old.clear()
		var done := false
		for tick in 150:
			stage._process(DT)
			arena._process(DT)
			var cue := stage.motion_cue()
			if cue.get("type") in ["golpe","queda"]:
				if shot:
					_feet(0)
					_feet(1)
				if not done and cue.p >= (cue.at if shot else 0.53):
					_hands(cue)
					saved.append([stage._frame(DT),_pose()])
					done = true
			if stage.idle():
				break
		for tick in 18:
			stage._process(DT)
			arena._process(DT)
	stage.replay = {"test":true}
	stage._ended = true
	var error := 0.0
	for frame: Array in saved:
		stage._apply_frame(frame[0])
		arena._stage_cast()
		var now := _pose()
		for j in now.size():
			error = maxf(error,now[j].distance_to(frame[1][j]))
			if "--detail" in OS.get_cmdline_user_args() and now[j].distance_to(frame[1][j]) > 0.0005:
				print(frame[0].motion.k, " ", j, " ", now[j].distance_to(frame[1][j]))
	# A ponta não pode perder sua orientação quando o eixo da sola
	# fica vertical durante a passagem pelo joelho.
	var body: Human3D = arena._figs[0].body
	var length := float(body.rest_len[Body3D.side_bone(0,Body3D.P_FOOT)])
	body.pose_limb(Body3D.side_bone(0,Body3D.P_FOOT),Vector3.UP*length,Vector3.ZERO,Vector3.RIGHT)
	body._settle_foot(0)
	var toe := body.skel.get_bone_pose(Human3D.B_BALL)
	_check(toe.basis.is_finite() and toe.basis.y.x > 0.99 and toe.basis.x.y > 0.99,"Antepé sem eixo no apoio vertical")
	_check(saved.size()==CASES.size() and error < 0.0005,"Contato divergente na reprise")
	_check(counts.x==4 and counts.y==1 and counts.z==2 and counts.w>8,"Cobertura incompleta")
	_check(samples>120 and slide/maxi(1,samples)<0.008,"Deslizamento do antepé")
	print("Socos %d, aparos %d, pegadas %d, pivôs %d" % [counts.x,counts.y,counts.z,counts.w])
	print("Apoios %d, deslizamento médio %.6f, erro de reprise %.7f, falhas %d" % [samples,slide/maxi(1,samples),error,failures])
	arena.free()
	quit(int(failures>0))
