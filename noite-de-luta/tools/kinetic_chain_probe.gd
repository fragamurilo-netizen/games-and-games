extends SceneTree
## godot --headless --script res://tools/kinetic_chain_probe.gd [-- --boxing --south]
## Medir os ossos depois do ajuste da sola no esqueleto vestido.
const DT := 1.0/60.0
const PUNCH := ["jab","direto","jab:slip","direto:roll"]
const KICK := ["chute_baixo","chute_corpo","chute_alto","chute_frontal_rosto","chute_lateral"]
var stage := FightStage2D.new()
var view := FightView3D.new()
var saves := []
var contacts := 0
var samples := 0
var highest := 0.0
var mismatch := 0.0
var errors := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, msg: String) -> void:
	if not ok:
		errors += 1
		if errors < 9:
			push_error(msg)


func _pose() -> PackedVector3Array:
	var points := PackedVector3Array()
	for f: Dictionary in view._figs:
		var body: Human3D = f.body
		for s in 2:
			for bone in [Body3D.side_bone(s,Body3D.P_SHIN), Body3D.side_bone(s,Body3D.P_FOOT), Human3D.B_BALL+s]:
				var xf := body.skel.get_bone_pose(bone)
				points.append(xf.origin)
				points.append(xf.basis.y)
	return points


func _measure(i: int, cue: Dictionary, hit: bool) -> void:
	var b: Human3D = view._figs[i].body
	var r := b.rig
	for s in 2:
		var ld := "nl" if (s==0)==(r.dir>0.0) else "fl"
		var lead := ld.begins_with(r.lead())
		var sole := b.skel.get_bone_pose(Body3D.side_bone(s,Body3D.P_FOOT))
		var toe := b.skel.get_bone_pose_position(Human3D.B_BALL+s)
		if toe.y < 0.02*b.H and view._capture.resting(i,int(lead)) and float(r._free_w[ld]) < 0.001:
			var upper: Array = b._limb[Body3D.side_bone(s,Body3D.P_THIGH)]
			var lower: Array = b._limb[Body3D.side_bone(s,Body3D.P_SHIN)]
			var a := Vector3(upper[0]).distance_to(upper[1])/r.thigh_length
			var c := Vector3(lower[0]).distance_to(lower[1])/r.shin_length
			mismatch += absf(c/a-1.0)
			samples += 1
		var kicking: bool = cue.code.ends_with("l")
		var pivot: bool = kicking and not cue.code.begins_with("L")
		if hit and i==int(cue.side) and lead==pivot:
			contacts += 1
			highest = maxf(highest,minf(toe.y,sole.origin.y)/b.H)
			_check(toe.y >= -0.005*b.H and toe.y < 0.025*b.H, "Antepé sem apoio em "+cue.k)
			var yaw := sole.basis.y.normalized().dot(Vector3.RIGHT*r.dir)
			if not kicking:
				_check(yaw>0.72 and sole.origin.y>0.085*b.H, "Impulso traseiro em "+cue.k)
			elif cue.k in ["chute_baixo","chute_corpo","chute_alto"]:
				_check(yaw < 0.22, "Pé de apoio não abriu no circular")


func _run() -> void:
	var w := GameWorld.new()
	w.rng.seed = 237
	var a := FighterGenerator.make(w,"M77",82,27,false,"BRA")
	var b := FighterGenerator.make(w,"M77",79,29,false,"USA")
	a.base = "boxe"
	b.base = "muay_thai"
	a.southpaw = "--south" in OS.get_cmdline_user_args()
	b.southpaw = a.southpaw
	var cases := PUNCH.duplicate()
	if "--boxing" in OS.get_cmdline_user_args():
		stage.setup_boxing(w,a,b)
	else:
		stage.setup(w,a,b)
		cases.append_array(KICK)
	stage.intro = false
	stage.time_scale = AppSettings.FIGHT_MOTION[0]
	stage.size = Vector2(804,514)
	view.setup(stage)
	view.size = stage.size
	root.add_child(view)
	stage.set_process(false)
	view.set_process(false)
	for side in 2:
		for action: String in cases:
			var k := action.get_slice(":",0)
			var defense := action.get_slice(":",1)
			for tick in 49:
				stage._process(DT)
				view._process(DT)
			stage.add_beat({"type":"golpe","side":side,"pos":"solto","top":-1,"g":"","cage":false,"dist":1,
				"r":1,"t":12.3,"k":k,"z":FightEngine.STRIKES[k].zone,"hit":defense.is_empty(),"def":defense,"dmg":0.31,"quality":0.76})
			var sampled := false
			for tick in 180:
				stage._process(DT)
				view._process(DT)
				var cue := stage.motion_cue()
				if cue.get("type","")=="golpe":
					var hit: bool = not sampled and cue.p >= cue.at
					for i in 2:
						_measure(i,cue,hit)
					if hit:
						sampled = true
						saves.append([stage._frame(DT),_pose()])
				elif stage.idle():
					break
	stage.replay = {"test":true}
	stage._ended = true
	var replay := 0.0
	saves.reverse()
	for saved: Array in saves:
		stage._apply_frame(saved[0])
		view._stage_cast()
		var points := _pose()
		for j in points.size():
			replay = maxf(replay,points[j].distance_to(saved[1][j]))
	mismatch /= maxf(samples,1)
	_check(contacts==cases.size()*2 and samples>300, "Amostras de apoio insuficientes")
	_check(mismatch<0.009, "Desproporção entre coxa e tíbia na malha")
	_check(replay<0.0005, "A cinemática da perna mudou na reprise")
	print("Apoios %d, contatos %d, altura máx %.5f U, desproporção %.5f, reprise %.7f, falhas %d" % [samples,contacts,highest,mismatch,replay,errors])
	view.queue_free()
	stage.free()
	quit(int(errors>0))
