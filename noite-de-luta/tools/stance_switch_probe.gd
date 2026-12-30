extends SceneTree
## godot --headless -s res://tools/stance_switch_probe.gd
## Com vídeo --resolution 720x480 e -- PASTA
const Duel := preload("res://scripts/systems/distance_duel.gd")
const TV := preload("res://scripts/ui/fight2d/round_broadcast.gd")
var errors := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var out := args[0] if not args.is_empty() and DisplayServer.get_name()!="headless" else ""
	if out!="":
		DirAccess.make_dir_recursive_absolute(out)
		OS.low_processor_usage_mode = false
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	AppSettings.fight_quality = 1
	var w := Duel.create()
	var b: Bout = w.bouts.values()[0]
	var sim := Duel.Night.engine(w,b)
	sim.begin_round()
	sim.set_control(0)
	var stage := TV.new()
	stage.setup(w,w.fighter(b.a),w.fighter(b.b))
	stage.intro = false
	stage.time_scale = 1.0
	stage.custom_minimum_size = Vector2.ZERO
	stage.size = Vector2(root.size)
	stage.set_process(false)
	var view := FightView3D.new()
	var seen := 0
	var step := 1.0/24.0
	var min_knee := INF
	var min_hip := INF
	var worst := 0.0
	for tick in 27:
		sim.direct_step(step,Vector2.ZERO,"jab" if tick==6 else "")
		stage.set_direct_state(sim.direct_state())
		while seen<sim.beats.size():
			var beat: Dictionary = sim.beats[seen]
			if float(beat.get("cue",beat.t))>sim.t:
				break
			stage.add_beat(beat)
			seen+=1
		stage._process(step)
		if tick<9:
			continue
		if tick==9:
			var old := []
			for r:Rig2D in stage.rigs:
				old.append(Vector2(r.feet[r.lead()+"l"],r.feet[r.rear()+"l"]))
			view.setup(stage)
			view.size = Vector2(root.size)
			root.add_child(view)
			view.set_process(false)
			view._hud.visible = false
			await process_frame
			for i in 2:
				var r: Rig2D = stage.rigs[i]
				var now := Vector2(r.feet[r.lead()+"l"],r.feet[r.rear()+"l"])
				worst = maxf(worst,now.distance_to(old[i]))
				print(i," · apoio dianteiro e traseiro ",old[i]," → ",now)
		view._process(step)
		var cue := stage.motion_cue()
		var sk: Skeleton3D = view._figs[0].body.skel
		var hip: Vector3 = view._figs[0].frame_hip
		var u := float(view._figs[0].joints.U)
		var knees := Vector2.ZERO
		var wrists := Vector2.ZERO
		for i in 2:
			knees[i] = sk.get_bone_pose_position(Body3D.side_bone(i,Body3D.P_SHIN)).y/u
			wrists[i] = sk.get_bone_pose_position(Human3D.B_HAND+i).y/u
		print(tick," · ",cue.get("k","")," · bacia ",snappedf(hip.y/u,0.01)," · joelhos ",knees," · pulsos ",wrists)
		if cue.get("type","") in ["","golpe"]:
			min_knee = minf(min_knee,minf(knees.x,knees.y))
			min_hip = minf(min_hip,hip.y/u)
		if out!="" and tick in [9,13,19,25]:
			for f in 2:
				await process_frame
				await RenderingServer.frame_post_draw
			if root.get_texture().get_image().save_png(out.path_join("base-%02d.png"%tick))!=OK:
				errors+=1
	if worst>0.001 or min_knee<0.85 or min_hip<2.42:
		push_error("A troca de câmera mudou os apoios ou derrubou a guarda")
		errors+=1
	print("Troca direta · deslocamento ",worst," · joelho mínimo ",min_knee," · quadril mínimo ",min_hip," · falhas ",errors)
	quit(int(errors>0))
