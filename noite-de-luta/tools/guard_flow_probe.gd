extends SceneTree
## godot --headless --script res://tools/guard_flow_probe.gd
## Mede a variação entre as duas imagens adjacentes à entrada e à saída
## do lance, em unidades de cabeça. O pico de velocidade no contato não
## entra na amostra. A mesma sequência roda em vista lateral e espacial.
const Mat := preload("res://scripts/ui/fight2d/mat_motion_2d.gd")
const EVENTS := [
	[0,"jab","head","slip"],[1,"direto","head","block"],[0,"gancho","head",""],
	[1,"chute_baixo","leg","check"],[0,"jab_passo","head",""],[1,"direto_corpo","body","cover"],
	[0,"chute_corpo","body",""],[1,"jab","head","parry"],
]
var stage: FightStage2D
var arena: FightView3D
var failures := 0
var mode := ""
var stats := {}
var last := [{},{}]
var dt := 0.0
var frames := 0
var transitions := []
var marks := []
var edge := 0.0


func _initialize() -> void:
	_run.call_deferred()


func _record(key: String, value: float) -> void:
	var data: Vector3 = stats.get(key,Vector3.ZERO)
	stats[key] = Vector3(data.x+value,data.y+1.0,maxf(data.z,value))
	if not is_finite(value):
		failures += 1


func _position(i: int, cue: Dictionary) -> Dictionary:
	var r: Rig2D = stage.rigs[i]
	if mode == "2D":
		var j := Mat.pose(r,stage.rigs[1-i],Vector3(0,0,1),i,cue,stage._pose_clock_2d if stage.in_replay() else stage._time)
		var sample := {}
		for part: String in ["head","hip","na_wr","fa_wr","nl_toe","fl_toe"]:
			sample[part] = Vector3(j[part].x,-j[part].y,0.0)
		return sample
	var body := (arena._figs[i].body as Human3D).skel
	var pos := {"head":body.get_bone_pose_position(2),"hip":body.get_bone_pose_position(0)}
	for side: String in ["n","f"]:
		var n := 0 if (side=="n") == (r.dir>0) else 1
		pos[side+"a_wr"] = body.get_bone_pose_position(Human3D.B_HAND+n)
		pos[side+"l_toe"] = body.get_bone_pose_position(Human3D.B_BALL+n)
	return pos


func _advance() -> void:
	stage._process(dt)
	if mode=="3D":
		arena._dt = dt
		arena._stage_cast()
	var cue := stage.motion_cue()
	var action: bool = cue.get("type") == "golpe"
	frames += 1
	edge = maxf(0.0,edge-dt)
	if not last[0].is_empty() and last[0].action != action:
		edge = 0.105
		transitions.append([stage._frame(dt),_position(0,cue),_position(1,cue)])
	if action and is_equal_approx(float(cue.p),float(cue.at)):
		marks.append(frames)
	for i in 2:
		var r: Rig2D = stage.rigs[i]
		var pos := _position(i,cue)
		var prev: Dictionary = last[i]
		pos.action = action
		for side: String in ["n","f"]:
			var leg := side+"l"
			var loaded: bool = r.plant and r.feet_up[leg]+r.feet_tap[leg]<0.002 and r._free_w[leg]<0.001
			if mode=="3D":
				loaded = loaded and arena._capture.resting(i,1 if side==r.lead() else 0)
			if loaded:
				pos[leg] = Vector2(r.feet[leg],r.feet_depth[leg])
				if prev.has(leg) and pos[leg].distance_to(prev[leg])<0.0001:
					var delta: Vector3 = pos[leg+"_toe"]-prev[leg+"_toe"]
					var skid := Vector2(delta.x,delta.z).length()/r.height_k
					_record("apoio",skid)
					if skid > 0.015 and "--detail" in OS.get_cmdline_user_args():
						print("DESLIZE ",frames," ",i," ",leg," ",cue.k," ",cue.p," ",pos[leg+"_toe"]," ",prev[leg+"_toe"])
		if not prev.is_empty():
			for part: String in ["na_wr","fa_wr"]:
				var motion: Vector3 = (pos[part]-prev[part])/r.height_k
				pos[part+"_v"] = motion
				if edge > 0.0 and prev.has(part+"_v"):
					_record("luva_105ms",motion.length())
					_record("variação_105ms",motion.distance_to(prev[part+"_v"]))
		if not prev.is_empty() and action!=prev.action:
			var tag := "saída" if not action else "entrada"
			for part: String in ["head","hip","na_wr","fa_wr"]:
				_record(tag+("_luva" if part.ends_with("wr") else "_tronco"),pos[part].distance_to(prev[part])/r.height_k)
		last[i] = pos


func _test(spatial: bool, hz: int) -> void:
	mode = "3D" if spatial else "2D"
	dt = 1.0/hz
	var w := GameWorld.new()
	w.rng.seed = 5
	var a := FighterGenerator.make(w,"M77",70,0,false,"BRA")
	var b := FighterGenerator.make(w,"M77",70,0,false,"USA")
	a.base = "boxe"
	b.base = "muay_thai"
	stage = FightStage2D.new()
	stage.setup(w,a,b)
	if spatial:
		arena = FightView3D.new()
		arena.setup(stage)
		root.add_child(arena)
		arena.size = Vector2(540,360)
		arena.set_process(false)
	else:
		root.add_child(stage)
		stage.size = Vector2(540,360)
	stage.set_process(false)
	stats.clear()
	transitions.clear()
	marks.clear()
	edge = 0.0
	last = [{},{}]
	frames = 0
	var initial := w.rng.state
	for frame in hz*2:
		_advance()
	for n in EVENTS.size():
		var e: Array = EVENTS[n]
		stage.add_beat({"r":1,"t":11.5+n,"side":e[0],"type":"golpe","pos":"solto","top":-1,"g":"","cage":false,
			"dist":1,"k":e[1],"z":e[2],"hit":e[3]=="","def":e[3],"quality":0.76,"dmg":0.36 if e[3]=="" else 0.0})
		for frame in hz*2:
			_advance()
			if stage.idle():
				break
		for frame in hz/2:
			_advance()
	if w.rng.state!=initial or stats.size()!=7 or marks.size()!=EVENTS.size():
		failures += 1
	stage.replay = {"test":true}
	stage._ended = true
	for tick: Array in transitions:
		stage._apply_frame(tick[0])
		if spatial:
			arena._stage_cast()
		for i in 2:
			var pose := _position(i,stage.motion_cue())
			for key: String in ["head","hip","na_wr","fa_wr"]:
				_record("reprise",pose[key].distance_to(tick[1+i][key]))
	print("%s %d Hz | %d imagens | contatos %s" % [mode,hz,frames,marks])
	for key: String in stats:
		var q: Vector3 = stats[key]
		print("  %-16s n=%4d média=%.5f pico=%.5f" % [key,q.y,q.x/q.y,q.z])
	# A janela inclui o começo da aceleração. Só o instante da troca
	# deve continuar lento. Comparar também o retorno e a reprise.
	if "--baseline" not in OS.get_cmdline_user_args() and stats.size()==8:
		var scale := 60.0/hz
		var variation: Vector3 = stats["variação_105ms"]
		if maxf(stats.entrada_luva.z, stats["saída_luva"].z) > 0.115*scale:
			failures += 1
		if stats.apoio.z > 0.036*scale or stats.reprise.z > 0.0005:
			failures += 1
		if variation.x/variation.y > (0.16 if hz==30 else 0.07):
			failures += 1
	if transitions.size()!=2*EVENTS.size() or stats.size()!=8:
		failures += 1
	if spatial:
		arena.free()
	else:
		stage.free()


func _run() -> void:
	for hz in [30,60]:
		_test(false,hz)
		_test(true,hz)
	print("Falhas = %d" % failures)
	quit(1 if failures else 0)
