extends SceneTree
## godot --headless --script res://tools/pivo_chutes_probe.gd
## Medir a base na malha final, já com a meia-volta da câmera aplicada.
const KICKS := ["chute_baixo","chute_corpo","chute_alto","chute_frontal","chute_lateral","chute_obliquo","chute_pergunta","chute_giratorio"]
var errors := 0
var contacts := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var world := GameWorld.new()
	world.rng.seed = 237
	var a := FighterGenerator.make(world,"M77",82,27,false,"BRA")
	var b := FighterGenerator.make(world,"M77",79,29,false,"USA")
	a.southpaw = false
	b.southpaw = true
	var stage := FightStage2D.new()
	var view := FightView3D.new()
	stage.setup(world,a,b)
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
			_kick(stage,view,side,k,60 if side==0 else 30)
	print("Pivô · %d contatos · %d falhas" % [contacts,errors])
	view.queue_free()
	stage.free()
	quit(int(errors>0 or contacts!=KICKS.size()*2))


func _kick(stage: FightStage2D, view: FightView3D, side: int, k: String, hz: int) -> void:
	var dt := 1./hz
	for tick in roundi(.82*hz):
		stage._process(dt)
		view._process(dt)
	stage.add_beat({"type":"golpe","side":side,"pos":"solto","top":-1,"g":"","cage":false,"dist":1,
		"r":1,"t":12.3,"k":k,"z":FightEngine.STRIKES[k].zone,"hit":true,"def":"","dmg":.31,"quality":.76})
	var body: Human3D = view._figs[side].body
	var r := body.rig
	var spin := k in FightStage2D.SPINS
	var last := Vector3.ZERO
	var mark := Vector3.INF
	var turn := 0.
	var drift := 0.
	var lift := 0.
	var pivot := INF
	for tick in hz*3:
		stage._process(dt)
		view._process(dt)
		var cue := stage.motion_cue()
		if cue.get("type") != "golpe":
			if stage.idle():
				break
			continue
		var p := float(cue.p)
		var at := float(cue.at)
		var s := 0 if String(cue.code).begins_with("L")==r.southpaw else 1
		var root3d: Transform3D = view._figs[side].root.transform
		var ball := (root3d * body.skel.get_bone_pose_position(Human3D.B_BALL+s))/body.H
		var foot: Array = body._limb[Body3D.side_bone(s,Body3D.P_FOOT)]
		var heel := (root3d * Vector3(foot[0]))/body.H
		var axis := (ball-heel).slide(Vector3.UP).normalized()
		if p>.03 and p<.98 and last!=Vector3.ZERO:
			turn = maxf(turn,rad_to_deg(last.angle_to(axis)))
		last = axis
		if p>=at and is_inf(pivot):
			var face := 1. if side==0 else -1.
			var flank := face if s==0 else -face
			pivot = rad_to_deg(atan2(axis.z*flank,axis.x*face))
			if spin:
				pivot = absf(pivot)
			contacts += 1
		if p>=at-.05 and p<=at+.12:
			if not mark.is_finite():
				mark = ball
			drift = maxf(drift,ball.distance_to(mark))
			lift = maxf(lift,absf(ball.y))
	var good := (pivot>145. if spin else (pivot>15. and pivot<60. if FightStage2D._straight_kick(k) else pivot>70.))
	print("%s %d Hz · giro %.1f° · máximo %.1f°/quadro · desvio %.3f U · altura %.3f U" % [k,hz,pivot,turn,drift,lift])
	if not mark.is_finite() or not is_finite(pivot) or not good or drift>.08 or lift>.04 or turn*hz>1060.:
		errors += 1
		push_error("Base irregular no "+k)
