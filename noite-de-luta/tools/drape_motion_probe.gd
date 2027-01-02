extends SceneTree
## godot --headless --path . --script res://tools/drape_motion_probe.gd
## Para capturar 2D e 3D lado a lado, sem --headless, acrescente
## --resolution 1280x480 -- --out=/tmp/movimento [--frames] [--ultra]
const Drape := preload("res://scripts/ui/fight2d/drape_motion.gd")
const MOVES := ["chute_corpo","chute_giratorio","direto","joelhada_voadora"]
const DT := 1.0/30.0
var output := ""
var frames := false
var errors := 0
var saved := 0
var saved_shots := 0
var arena: FightView3D
var stage: FightStage2D
var peak := Vector4.ZERO
var jump := 0.0
var sweep := 0.0
var slip := 0.0
var last_v: Array = []
var records := []
var clips := 0


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			output = arg.trim_prefix("--out=")
		frames = frames or arg=="--frames"
	if not output.is_empty():
		DirAccess.make_dir_recursive_absolute(output)
		root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
		AppSettings.fight_quality = 3 if "--ultra" in OS.get_cmdline_user_args() else 2
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	if not ok:
		errors += 1
		if errors < 8:
			push_error(what)


func _style(athlete: Rig2D, kind: int) -> void:
	for i in FaceGen.HAIR_STYLES.size():
		if HairShape.of(i).bun != kind:
			continue
		athlete.face = athlete.face.duplicate()
		athlete.face.style = i
		athlete._read_face()
		if athlete.hair_shape.bun==kind:
			print("corte=",i," forma=",kind)
			return
	_check(false,"Corte indisponível")


func _capture(still: bool) -> void:
	if output.is_empty() or not (frames or still):
		return
	stage.queue_redraw()
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if still:
		_check(image.save_png(output+"/shot_%02d.png"%saved_shots)==OK,"PNG")
		saved_shots += 1
	if frames:
		_check(image.save_jpg(output+"/%04d.jpg"%saved,0.977)==OK,"JPG")
		saved += 1


## Posição da mão no corpo 3D, pelo lado visto no 2D ("n" perto, "f" longe).
func _hand(i: int, side: String) -> Vector3:
	var near: bool = (side == "n") == (stage.rigs[i].dir > 0.0)
	return arena._figs[i].body.skel.get_bone_pose_position(Human3D.B_HAND + (0 if near else 1))


## Balanço do cabelo, em comprimentos de fio: a média dos pontos da cabeça (`HairMotion`), na mesma conta que a camada
## pintada usa. Nenhum ponto pode esticar além do que a física permite.
func _hair(fighter: Dictionary) -> PackedVector3Array:
	var out := PackedVector3Array()
	for motion: HairMotion in [fighter.body._hair_motion, fighter.body._chin_motion]:
		if motion == null:
			continue
		var sum := Vector3.ZERO
		for tip: Vector3 in motion.tip:
			_check(tip.is_finite() and tip.length() * fighter.body.unit <= 0.9401,"Fio esticado")
			sum += tip
		out.append((sum / (motion.tip.size() * 0.55)).limit_length(0.8))
	return out


func _signals() -> Array:
	var left: Dictionary = arena._figs[0]
	var right: Dictionary = arena._figs[1]
	var data := []
	for fighter: Dictionary in [left,right]:
		var skel: Skeleton3D = fighter.body.skel
		var head := skel.get_bone_pose(Body3D.B_HEAD)
		data.append_array([head.origin,head.basis.x,head.basis.y,head.basis.z])
		for sway in _hair(fighter):
			_check(sway.is_finite() and sway.length()<1.5,"Balanço do cabelo")
	for fighter in [left,right]:
		for key in ["cloth_a","cloth_b","axis_a","axis_b","panel_shape","top_pull"]:
			var v: Vector4 = fighter.body.cloth_mat.get_shader_parameter(key)
			_check(v.is_finite(),"Falta de limite da peça "+key)
			data.append(v)
		for key in Drape.KEYS:
			data.append(float(fighter.rig.pose[key]))
	return data


func _bench(hz: int) -> Vector4:
	var sim := Drape.new()
	var p := {"orbit":0.0,"vent_fl":0.0,"vent_nl":0.0}
	var dt := 1.0/hz
	var top := Vector4.ZERO
	var cost := Time.get_ticks_usec()
	for i in 4*hz:
		var t := float(i)*dt
		var w := sin(t*TAU*2.0) if t<1.0 else 0.0
		p.orbit = w*0.31
		sim.step(dt,p,w*310.0,w*550.0,Vector2(w*3.0,-w*4.5),Vector2(60.0*w,-80.0*w),Vector2(8*w,-w),0.92,0.82,0.1,0.0,1.0)
		top = top.max(Vector4(p.lock_yaw,p.lock_follow,p.knot_roll,p.seam_nl).abs())
	var elapsed := float(Time.get_ticks_usec()-cost)/(4*hz)
	for key in Drape.KEYS:
		_check(absf(float(p[key]))<0.00025,"Repouso "+key)
	_check(top.x>0.08 and top.y>0.09 and top.z>0.045 and top.w>0.027,"Pouca resposta ao giro")
	print("%d Hz, inclinação/atraso/coque/barra %s, %.2f us por passo adicional" % [hz,top.snappedf(0.0001),elapsed])
	return top


func _pivot() -> void:
	var sim := Drape.new()
	var p := {"orbit":0.0}
	for tick in 12:
		sim.step(DT,p,168.0,496.0,Vector2(-3,0),Vector2(56,0),Vector2(7,-2),0.9,0.8,0.0,0.0,1.0)
	var mirrored := Rig2D.swap_sides(p)
	var twice := Rig2D.swap_sides(mirrored)
	for key in Drape.KEYS:
		_check(is_equal_approx(twice[key],p[key]),"Troca de lado "+key)
	sim.reset(p,true)
	_check(is_equal_approx(sim._q[0],mirrored.lock_yaw) and is_equal_approx(sim._q[4],mirrored.seam_nl),"Giro perdeu o embalo")
	sim.reset(p)
	for q in sim._q:
		_check(is_zero_approx(q),"Corte de cena conserva impulso")


func _run() -> void:
	_pivot()
	var reference := _bench(60)
	for hz in [30,120]:
		var delta := (reference-_bench(hz)).abs()
		_check(delta[delta.max_axis_index()]<0.066,"Divergência entre cadências")
	var w := GameWorld.new()
	w.rng.seed = 133
	var a := FighterGenerator.make(w,"F57",70,0,false,"BRA")
	var b := FighterGenerator.make(w,"F57",72,0,false,"USA")
	a.base = "kickboxing"
	b.base = "muay_thai"
	stage = FightStage2D.new()
	stage.setup(w,a,b)
	_style(stage.rigs[0],HairShape.BUN_TAIL)
	_style(stage.rigs[1],HairShape.BUN_TOP)
	stage.rigs[0].kit_cut = "fenda"
	stage.rigs[1].kit_cut = "thai"
	stage.rigs[0].kit_fabric = 2
	stage.rigs[1].kit_fabric = 3
	arena = FightView3D.new()
	arena.setup(stage)
	root.add_child(arena)
	arena.release()
	arena.size = Vector2(root.size.x/2,root.size.y) if output!="" else Vector2(560,376)
	arena.position.x = arena.size.x
	root.add_child(stage)
	stage.size = arena.size
	stage.position = Vector2.ZERO
	stage.set_process(false)
	arena.set_process(false)
	arena._hud.visible = false
	if output!="":
		arena._vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		await process_frame
	var rng := w.rng.state
	for time in 24:
		stage._process(DT)
		arena._process(DT)
		if frames and time>=17:
			await _capture(false)
	for i in MOVES.size():
		var event := {"r":1,"t":10.0+i,"type":"golpe","side":1 if i==2 else 0,"k":MOVES[i],"pos":"solto",
			"dist":1,"cage":false,"g":"","top":-1,"z":"body" if i==0 else "head","hit":i!=1,
			"quality":0.74,"dmg":0.33,"def":"slip" if i==1 else "","impulse":0.54,"cadence":119}
		stage.add_beat(event)
		var mark := 0
		for tick in 75:
			stage._process(DT)
			arena._process(DT)
			var cue := stage.motion_cue()
			var snap := false
			if cue.get("type")=="golpe":
				var p: Dictionary = stage.rigs[0].pose
				var other: Dictionary = stage.rigs[1].pose
				peak = peak.max(Vector4(p.lock_follow,p.tail_end,other.knot_roll,p.seam_nl).abs())
				var current := _signals()
				var wave := _hair(arena._figs[0])
				if last_v.size()==wave.size():
					for n in wave.size():
						jump = maxf(jump,(last_v[n] as Vector3).distance_to(wave[n]))
						sweep = maxf(sweep,wave[n].length())
				last_v = Array(wave)
				if mark<3 and cue.p>=cue.at+[-0.165,0.0,0.179][mark]:
					records.append([stage._frame(DT),current])
					mark += 1
					snap = true
			await _capture(snap)
			if stage.idle():
				break
		for wait in 6:
			stage._process(DT)
			arena._process(DT)
			await _capture(false)
		last_v.clear()
	_check(w.rng.state==rng,"Interferência no sorteio da luta")
	stage.replay = {"test":true}
	stage._ended = true
	for item: Array in records:
		stage._apply_frame(item[0])
		arena._stage_cast()
		var now := _signals()
		for k in now.size():
			var before: Variant = item[1][k]
			var distance := absf(float(before)-float(now[k])) if typeof(before)==TYPE_FLOAT else float(before.distance_to(now[k]))
			slip = maxf(slip,distance)
			clips += 1
	_check(records.size()==12 and slip<0.0005,"Reprise ou contatos")
	_check(jump<0.71,"Descontinuidade no balanço do cabelo")
	_check(sweep>0.05,"Cabelo parado no golpe")
	_check(peak.x>0.008 and peak.y>0.043 and peak.z>0.003 and peak.w>0.005,"Resposta insuficiente")
	print("Reprise %d amostras, erro %.8f. Picos [torção, ponta, nó, barra] %s. Passo máx %.3f, maior balanço %.3f" % [clips,slip,peak.snappedf(0.0001),jump,sweep])
	print("fotos=%d quadros=%d erros=%d" % [saved_shots,saved,errors])
	stage.free()
	arena.free()
	quit(1 if errors else 0)
