extends "res://tools/exchange_motion_probe.gd"
## godot --headless --script res://tools/impact_sequence_probe.gd
## Para uma sequência em 2D e 3D, use --resolution 560x360 sem --headless
## e acrescente -- --gallery=/tmp/fases [--ultra]. As linhas mostram defesa,
## contato limpo e resposta. As colunas acompanham o mesmo movimento.
const STEPS := [
	{"side":0, "k":"jab","z":"head","def":"block","impulse":0.3,"imbalance":0.16,"recoil":0.457,"cadence":91},
	{"side":0, "k":"direto","z":"head","ci":1,"impulse":0.864,"imbalance":0.621,"recoil":0.18,"cadence":104},
	{"side":1, "k":"gancho_figado","z":"body","intercept":"roll","impulse":0.762,"imbalance":0.481,"recoil":0.28,"cadence":121}
]
const DT := 1.0/60.0
const Motion := preload("res://scripts/ui/fight2d/combat_motion.gd")
var prior: Array = []
var previous := ""
var impacts := 0


func _planar(cue: Dictionary, clock: float) -> Array:
	var frames := []
	for i in 2:
		frames.append(Mat.pose(stage.rigs[i],stage.rigs[1-i],Vector3(0,0,1),i,cue,clock))
	Mat.contact(stage.rigs,frames,cue)
	return frames


func _measure_jump(cue: Dictionary, frames: Array) -> void:
	var now := []
	for i in 2:
		var j: Dictionary = frames[i]
		now.append([j.head,j.na_wr,j.fa_wr,_body(i).get_bone_pose_position(2),_wrist(i,"n"),_wrist(i,"f")])
		if prior.is_empty():
			continue
		for k in 6:
			var delta := float(now[i][k].distance_to(prior[i][k]))/float(j.U)
			var label := ("2D" if k < 3 else "3D")+("_cabeça" if k%3==0 else "_mão")
			if delta>0.8 and "--detail" in OS.get_cmdline_user_args():
				print("PICO ",cue.k," ",i," ",k," d=",snappedf(delta,0.001)," p=",snappedf(cue.p,0.001))
			if previous!=cue.k:
				if "--detail" in OS.get_cmdline_user_args():
					print("TRANS ",cue.k," ",i," ",k," d=",snappedf(delta,0.001)," orig=",prior[i][k].snappedf(0.01)," fim=",now[i][k].snappedf(0.01))
				_mean(label+"_emenda",delta)
			_mean(label+"_por_quadro",delta)
	prior = now
	previous = cue.k


func _transfer(p: float, mass: float, fatigue: float, impulse: float) -> Vector2:
	var rig := Rig2D.new()
	rig.pose = rig.stance()
	rig.inertia = mass
	rig.winded = fatigue
	var j := rig.joints(0,0,1)
	var head: Vector2 = j.head
	var hip: Vector2 = j.hip
	var cue := {"type":"golpe","p":p,"at":0.4,"k":"direto","code":"Ra","pos":"solto","impulse":impulse,
		"side":0,"zone":"head","quality":0.84,"hit":true,"defense":"","imbalance":0.58,"cadence":100,"seconds":0.42}
	Motion.new().sample(rig,j,1,cue)
	return Vector2(head.distance_to(j.head),hip.distance_to(j.hip))/float(j.U)


func _physics() -> void:
	var before := _transfer(0.386,1.0,0.0,0.81)
	var light := _transfer(0.46,0.85,0.0,0.81)
	var heavy := _transfer(0.46,1.22,0.0,0.81)
	var soft := _transfer(0.46,0.85,0.0,0.22)
	var tired := _transfer(0.731,1.0,0.96,0.81)
	var fresh := _transfer(0.731,1.0,0.0,0.81)
	if not before.is_zero_approx() or light.x<=heavy.x or soft.x>=light.x or light.y>=light.x or tired.y<=fresh.y:
		push_error("Ordem da transferência de impacto, inércia ou recuperação")
		errors += 1
	print("cabeça antes/leve/pesado=%.4f/%.4f/%.4f quadril fresco/cansado=%.4f/%.4f" % [before.x,light.x,heavy.x,fresh.y,tired.y])


func _reverse_angle(frame: Dictionary) -> void:
	if not frame.motion.has("previous"):
		return
	var center := 2.423
	stage._apply_frame(frame,{},0.0,true,center)
	var cue := stage.motion_cue()
	if frame.motion.previous.has("reflection"):
		push_error("A câmera da reprise alterou a gravação")
		errors += 1
	for i in 2:
		var r: Rig2D = stage.rigs[i]
		var j := r.joints(0,0,1)
		Motion.restore_exit(r,j,cue.previous,i,Vector3(0,0,1))
		var near: Vector2 = frame.motion.previous.origins[i][1+Motion.TORSO.find("fa_wr")]
		_mean("vista_oposta",Vector2(j.na_wr).distance_to(Vector2(2.0*center-near.x,near.y)))


func _run() -> void:
	_physics()
	for arg: String in OS.get_cmdline_user_args():
		if arg=="--ultra":
			AppSettings.fight_quality = FightView3D.FightQuality.ULTRA
		if arg.begins_with("--gallery="):
			gallery = arg.trim_prefix("--gallery=")
			root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var w := GameWorld.new()
	w.rng.seed = 5
	var a := FighterGenerator.make(w,"M77",70,0,false,"BRA")
	var b := FighterGenerator.make(w,"M77",70,0,false,"USA")
	a.base = "boxe"
	b.base = "muay_thai"
	stage = FightStage2D.new()
	stage.setup(w,a,b)
	arena = FightView3D.new()
	arena.setup(stage)
	root.add_child(arena)
	arena.size = Vector2(root.size) if gallery!="" else Vector2(540,360)
	stage.set_process(false)
	arena.set_process(false)
	if gallery!="":
		arena._vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		await process_frame
	for frame in 60:
		stage._process(DT)
	for id in STEPS.size():
		var event: Dictionary = STEPS[id]
		var beat := {"r":1,"t":11.5+id,"type":"golpe","pos":"solto","top":-1,"g":"","cage":false,
			"dist":1,"hit":not event.has("def"),"quality":0.82,"dmg":0.0 if event.has("def") else 0.51,
			"winded":[0.22,0.6],"sting":[0.07,0.12],"impact_kind":"clean"}
		beat.merge(event,true)
		stage.add_beat(beat)
	var rng := w.rng.state
	var captures := 0
	for frame in 360:
		stage._process(DT)
		var cue := stage.motion_cue()
		if cue.get("type")=="golpe":
			arena._process(DT)
			var frames := _planar(cue,stage._time)
			_measure_jump(cue,frames)
			if is_equal_approx(cue.p,cue.at):
				impacts += 1
				_sample(cue,frames)
			if captures < 12 and STEPS[captures/4].k == cue.k and cue.p >= cue.at+[-0.165,0.0,0.077,0.181][captures%4]:
				replay.append([stage._frame(DT),_posture(0),_posture(1),frames,stage._time])
				if gallery!="":
					await _capture(CAPTURE[captures])
				captures += 1
		if stage.idle():
			break
	stage.replay = {"test":true}
	stage._ended = true
	for recorded: Array in replay:
		stage._apply_frame(recorded[0])
		arena._stage_cast()
		var lateral := _planar(stage.motion_cue(),recorded[4])
		for i in 2:
			var positions := _posture(i)
			for k in positions.size():
				_mean("3D_replay",Vector3(positions[k]).distance_to(recorded[i+1][k]))
			for k: String in ["head","hip","na_wr","fa_wr","nl_an","fl_an"]:
				_mean("2D_replay",Vector2(lateral[i][k]).distance_to(recorded[3][i][k]))
			_mean("2D_replay",Vector4(lateral[i].expression_2d).distance_to(recorded[3][i].expression_2d))
		_reverse_angle(recorded[0])
	for key: String in samples:
		var stats: Vector3 = samples[key]
		print("%-24s n=%4d média=%.5f pico=%.5f" % [key,stats.y,stats.x/stats.y,stats.z])
	for label: String in ["2D","3D"]:
		if samples.get(label+"_mão_emenda",Vector3.ONE).z>0.23 or samples.get(label+"_cabeça_emenda",Vector3.ONE).z>0.163:
			push_error("Descontinuidade no início do próximo golpe "+label)
			errors += 1
		if samples.get(label+"_replay",Vector3.ONE).z>0.0005:
			push_error("O movimento da reprise divergiu "+label)
			errors += 1
	if captures!=12 or impacts!=3 or w.rng.state!=rng or samples.get("vista_oposta",Vector3.ONE).z>0.0005:
		errors += 1
	print("quadros=%d contatos=%d falhas=%d" % [captures,impacts,errors])
	arena.free()
	quit(1 if errors else 0)
