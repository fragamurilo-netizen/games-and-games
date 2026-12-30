extends SceneTree
## A pressão da dupla usa tempo da luta. A reprise deve manter o dono da pegada.
var errors := 0
var checks := 0


func _check(ok: bool, event: String) -> void:
	checks += 1
	if not ok:
		if errors < 5:
			printerr(event)
		errors += 1


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var w := GameWorld.new()
	w.rng.seed = 920
	var a := FighterGenerator.make(w,"M77",76.,28,false,"BRA")
	var b := FighterGenerator.make(w,"M77",75.,30,false,"USA")
	a.southpaw = true
	b.southpaw = false
	AppSettings.reduce_motion = false
	for grip: String in ["cintura","nuca","grade"]:
		for owner in 2:
			_pair(w,a,b,grip,owner)
		var period := 1.34 if grip == "nuca" else (2.14 if grip == "grade" else 1.78)
		var push := FightStage2D._tie_cycle(0.32*period,grip,false,0.0)
		var give := FightStage2D._tie_cycle(0.32*period,grip,true,0.0)
		_check(push.y > give.y and push.y > push.z, "ordem dos apoios")
		_check(push.y > FightStage2D._tie_cycle(0.32*period,grip,false,0.85).y,"fadiga")
		_check(FightStage2D._tie_cycle(period,grip,false,0.0).length() < 0.001,"repouso")
	print("Pegadas no clinch · %d verificações · %d falhas" % [checks,errors])
	quit(1 if errors else 0)


func _pair(w: GameWorld, a: Fighter, b: Fighter, grip: String, owner: int) -> void:
	var stage := FightStage2D.new()
	stage.setup(w,a,b)
	stage.size = Vector2(896,552)
	stage.intro = false
	stage.time_scale = AppSettings.FIGHT_MOTION[0]
	for i in 35:
		stage._process(1./60.)
	stage.add_beat({"type":"clinch","side":owner,"pos":"clinch","control":owner,"top":-1,
		"dist":1,"r":1,"t":2.0,"grip":grip,"cage":grip=="grade","plum":grip=="nuca","g":""})
	var peak := 0.
	var seen := 0
	for tick in 210:
		stage._process(1./60.)
		var cue := stage.motion_cue()
		if not cue.has("holder"):
			continue
		seen += 1
		peak = maxf(peak,cue.pull)
		_check(cue.holder == owner and cue.grip == grip,"controle")
		for rig: Rig2D in stage.rigs:
			var joints := rig.joints(0.,0.,1.)
			_check(joints.head.is_finite() and joints.hip.is_finite() and joints.na_wr.is_finite() and joints.fa_wr.is_finite(),"marcos finitos")
	_check(seen > 80 and peak > 0.93,"%s · lado %d · quadros %d · pressão %.3f" % [grip,owner,seen,peak])
	stage.free()
