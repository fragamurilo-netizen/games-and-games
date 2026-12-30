extends SceneTree
## godot --headless --script res://tools/kick_motion_3d_probe.gd [-- --south --30]
## Observar o esqueleto vestido depois do ajuste da sola e do contato.
const KICKS := ["chute_baixo","chute_corpo","chute_alto","chute_frontal_rosto","chute_lateral","chute_frontal"]
var stage := FightStage2D.new()
var view := FightView3D.new()
var errors := 0
var contacts := 0
var hz := 60


func _initialize() -> void:
	_run.call_deferred()


func _kick(side: int, k: String) -> void:
	var dt := 1.0/hz
	for tick in roundi(0.82*hz):
		stage._process(dt)
		view._process(dt)
	stage.add_beat({"type":"golpe","side":side,"pos":"solto","top":-1,"g":"","cage":false,"dist":1,
		"r":1,"t":12.3,"k":k,"z":FightEngine.STRIKES[k].zone,"hit":true,"def":"","dmg":0.31,"quality":0.76})
	var body: Human3D = view._figs[side].body
	var r := body.rig
	var fold := 0.0
	var extension := INF
	var pivot := 0.0
	var retract := 0.0
	var lift := 0.0
	var rest := INF
	for tick in hz*3:
		stage._process(dt)
		view._process(dt)
		var cue := stage.motion_cue()
		if cue.get("type","") != "golpe":
			if stage.idle():
				break
			continue
		var active := r.lead() if cue.code.begins_with("L") else r.rear()
		var s := 0 if (active == "n") == (r.dir > 0.0) else 1
		var upper: Array = body._limb[Body3D.side_bone(s,Body3D.P_THIGH)]
		var lower: Array = body._limb[Body3D.side_bone(s,Body3D.P_SHIN)]
		var thigh := Vector3(upper[0]).direction_to(upper[1])
		var shin := Vector3(lower[0]).direction_to(lower[1])
		var knee := rad_to_deg(thigh.angle_to(shin))
		var p := float(cue.p)
		var at := float(cue.at)
		if p > at*0.28 and p < at*0.87:
			fold = maxf(fold,knee)
		if p >= at and is_inf(extension):
			contacts += 1
			extension = knee
			var axis := body.skel.get_bone_pose(Body3D.side_bone(1-s,Body3D.P_FOOT)).basis.y
			pivot = rad_to_deg(axis.slide(Vector3.UP).angle_to(Vector3.RIGHT*r.dir))
			lift = absf(body.skel.get_bone_pose_position(Human3D.B_BALL+1-s).y/body.H)
		if p >= at+0.10 and p < 0.85:
			retract = maxf(retract,knee)
		if p > 0.89:
			rest = minf(rest,absf(body.skel.get_bone_pose_position(Human3D.B_BALL+s).y/body.H))
	var limits := Vector2(25,51) if k.begins_with("chute_frontal") else Vector2(92,131)
	if k == "chute_baixo":
		limits = Vector2(89,106)
	elif k == "chute_alto":
		limits = Vector2(112,130)
	var angles := fold >= 65 and extension < 57 and retract >= 60 and retract <= 137
	var grounded := lift < 0.025 and rest < 0.32 and pivot >= limits.x and pivot <= limits.y
	print("%s %d · joelho %.1f° → %.1f° → %.1f° · pivô %.1f° · apoio %.4f U · retorno %.3f U" % [
		k,side,fold,extension,retract,pivot,lift,rest])
	if not (angles and grounded):
		errors += 1
		push_error("Arco ou apoio fora da faixa em %s, lado %d" % [k,side])


func _run() -> void:
	var w := GameWorld.new()
	w.rng.seed = 237
	var a := FighterGenerator.make(w,"M77",82,27,false,"BRA")
	var b := FighterGenerator.make(w,"M77",79,29,false,"USA")
	a.base = "boxe"
	b.base = "muay_thai"
	a.southpaw = "--south" in OS.get_cmdline_user_args()
	b.southpaw = a.southpaw
	if "--30" in OS.get_cmdline_user_args():
		hz = 30
	stage.setup(w,a,b)
	stage.intro = false
	stage.time_scale = AppSettings.FIGHT_MOTION[0]
	stage.size = Vector2(804,514)
	view.setup(stage)
	view.size = stage.size
	root.add_child(view)
	stage.set_process(false)
	view.set_process(false)
	for side in 2:
		for k: String in KICKS:
			_kick(side,k)
	print("Chutes %d Hz · contatos %d · falhas %d" % [hz,contacts,errors])
	view.queue_free()
	stage.free()
	quit(int(errors>0 or contacts != 2*KICKS.size()))
