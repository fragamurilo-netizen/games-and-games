extends SceneTree
## godot --headless -s res://tools/range_hand_probe.gd
## Mede juntas finais na imagem. Nenhuma leitura usa a intenção interna da mão.
const Mat := preload("res://scripts/ui/fight2d/mat_motion_2d.gd")
const J := preload("res://scripts/ui/fight2d/loose_body_3d.gd")
const DT := 1.0/60.0
var stage: FightStage2D
var view: FightView3D
var failures := 0
var spatial := false


func _initialize() -> void:
	_run.call_deferred()


func _advance() -> Dictionary:
	stage._process(DT)
	if spatial:
		view._dt = DT
		view._stage_cast()
	return stage.motion_cue()


func _body(i: int, cue: Dictionary) -> Dictionary:
	var r: Rig2D = stage.rigs[i]
	var lead := r.lead()
	if spatial:
		var fig: Dictionary = view._figs[i]
		var p: PackedVector3Array = fig.spots[0]
		var side := 0 if (lead=="n") == (r.dir>0.0) else 1
		return {"head":p[J.HEAD],"sh":p[J.SH+side],"el":p[J.EL+side],"wr":p[J.WR+side],"back":p[J.WR+1-side],"u":fig.joints.U}
	var j := Mat.pose(r,stage.rigs[1-i],Vector3(0,0,1),i,cue,stage._pose_clock_2d if stage.in_replay() else stage._time)
	var d := {"u":j.U}
	for key: String in ["head","sh","el","wr","back"]:
		var part := lead+"a_"+key
		if key=="back":
			part = r.rear()+"a_wr"
		elif key=="head":
			part = "head"
		d[key] = Vector3(j[part].x,-j[part].y,0.0)
	return d


func _measure(i: int, dist: int, lane: float, ok: bool) -> void:
	var r: Rig2D = stage.rigs[i]
	var raw := _body(i,stage.motion_cue())
	var prior: Vector3 = raw.wr
	var high := 0.0
	var path := 0.0
	var residual := 0.0
	var palm := INF
	var head := INF
	var guard := 0.0
	var last := 0.0
	var advance := 0.0
	var base := r.px
	var start := stage.footwork_line()
	var peak := {}
	var sample := {}
	var markers := []
	var peak_bone := Vector3.ZERO
	var bone := Human3D.B_HAND + (0 if (r.lead()=="n") == (r.dir>0.0) else 1)
	stage.add_beat({"side":i,"type":"finta","pos":"solto","measure":true,"r":1,"t":16.0,
		"top":-1,"g":"","cage":false,"z":"head","dist":dist,"ok":ok,
		"mover":i,"lane":lane,"space":0.27,"move":"circular" if ok else "cortar","angle":0.34})
	for frame in 90:
		var cue := _advance()
		if cue.get("type")!="finta":
			if stage.idle():
				break
			continue
		var a := _body(i,cue)
		var b := _body(1-i,cue)
		var u := float(a.u)
		var reach := (r.upper_arm+r.forearm)*r.reach_k*u
		var extension := Vector3(a.sh).distance_to(a.wr)/reach
		var tip := Vector3(a.wr) + Vector3(a.el).direction_to(a.wr)*u*0.43
		var other := Vector3(b.wr) + Vector3(b.el).direction_to(b.wr)*float(b.u)*0.43
		palm = minf(palm,tip.distance_to(other)/u)
		head = minf(head,tip.distance_to(b.head)/float(b.u))
		advance = maxf(advance,(r.px-base)*r.dir/u)
		path = maxf(path,prior.distance_to(a.wr)/u)
		prior = a.wr
		last = extension
		if float(cue.p)>0.18 and float(cue.p)<0.72 and extension>high:
			high = extension
			peak = stage._frame(DT)
			sample = a
			if spatial:
				peak_bone = view._figs[i].body.skel.get_bone_pose_position(bone)
			guard = (a.head.y-a.back.y)/u
		if not markers.is_empty() and markers[-1]==cue.p:
			failures += 1
		markers.append(cue.p)
		if cue.get("hit",false):
			failures += 1
		if "--detail" in OS.get_cmdline_user_args():
			print("  %.3f  %.3f  %.3f  %.3f  %.3f" % [cue.p,extension,advance,palm,head])
	if peak.is_empty():
		failures += 1
		return
	var end := stage._frame(DT)
	var angle := rad_to_deg(start.angle_to(stage.footwork_line()))
	stage.replay = {"test":true}
	stage._ended = true
	stage._apply_frame(peak)
	if spatial:
		view._stage_cast()
		residual = peak_bone.distance_to(view._figs[i].body.skel.get_bone_pose_position(bone))/float(sample.u)
	else:
		var lap := _body(i,stage.motion_cue())
		residual = Vector3(lap.wr).distance_to(sample.wr)/float(sample.u)
	stage._apply_frame(end)
	stage._ended = false
	stage.replay = {}
	print("%s | lado %d faixa %d | extensão %.1f%% → %.1f%% | passo %.3f U | ângulo %.1f° | luva/rival %.3f U | rosto/rival %.3f U | guarda %.3f U | pico %.3f U/q | reprise %.5f U" % [
		"3D" if spatial else "2D",i,dist,100.0*high,100.0*last,advance,angle,palm,head,guard,path,residual])
	if "--baseline" not in OS.get_cmdline_user_args():
		if high > 1.002 or high < 0.78 or high-last < 0.08 or head<0.58 or residual>0.001 or path>0.53 or guard>0.63:
			failures += 1


func _run() -> void:
	for space in [false,true]:
		spatial = space
		var world := GameWorld.new()
		world.rng.seed = 83
		var a := FighterGenerator.make(world,"M77",80,28,false,"BRA")
		var b := FighterGenerator.make(world,"M77",80,29,false,"USA")
		a.base = "boxe"
		b.base = "muay_thai"
		b.southpaw = not a.southpaw
		stage = FightStage2D.new()
		stage.setup(world,a,b)
		if spatial:
			view = FightView3D.new()
			view.setup(stage)
			root.add_child(view)
			view.size = Vector2(540,360)
			view.set_process(false)
		else:
			root.add_child(stage)
			stage.size = Vector2(540,360)
		stage.set_process(false)
		var rng := world.rng.state
		for i in 4:
			for frame in 72:
				_advance()
			_measure(i%2,i/2,0.38 if i%2==0 else -0.64,i%2==1)
		if world.rng.state!=rng:
			failures += 1
		if spatial:
			view.free()
		else:
			stage.free()
	print("Falhas = ",failures)
	quit(1 if failures else 0)
