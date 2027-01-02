extends SceneTree
## godot --headless --script res://tools/audience_probe.gd
## Com vídeo, use --resolution 888x512 e -- --out=/tmp/torcida.
var checks := 0
var fails := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		push_error(label)
		fails += 1


func _run() -> void:
	var out := ""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out=") and DisplayServer.get_name() != "headless":
			out = arg.trim_prefix("--out=")
			DirAccess.make_dir_recursive_absolute(out)
	var w := GameWorld.new()
	w.rng.seed = 2027
	var stage := FightStage2D.new()
	var a := FighterGenerator.make(w,"M77",76.0,0,false,"BRA")
	var b := FighterGenerator.make(w,"M77",72.0,0,false,"USA")
	var seed_before := w.rng.state
	AppSettings.reduce_motion = false
	AppSettings.fight_quality = 2
	stage.setup(w,a,b)
	stage.bout_info = {"city":"Nova York","venue":"Madison Square Garden"}
	var arena := FightView3D.new()
	arena.setup(stage)
	root.add_child(arena)
	arena.size = Vector2(root.size)
	stage.set_process(false)
	arena.set_process(false)
	var seats: Array[MultiMesh] = []
	for node in arena._hall.get_children():
		if node is MultiMeshInstance3D and node.material_override == arena._fans:
			seats.append(node.multimesh)
	# No piso cada pessoa é uma placa; a arquibancada em volta desenha a dela no próprio degrau.
	var stands := 0
	for node in arena._venue.find_children("*", "MeshInstance3D", true, false):
		var m := (node as MeshInstance3D).material_override as ShaderMaterial
		if m != null and m.shader == preload("res://scripts/ui/fight2d/bowl_3d.gdshader"):
			stands += 1
	_check(stands > 0, "Público na arquibancada")
	# Cada pessoa é uma placa inteira: cabeça e corpo não podem mais se separar.
	_check(seats.size() == 1, "Torcida em um lote só")
	if seats.size() == 1:
		_check(seats[0].use_custom_data,"Dados para o movimento")
		# As primeiras filas são gente em 3D (`CrowdPeople`): contam junto com as placas.
		var bodies := 0
		if arena._people != null:
			for node in arena._people.nodes:
				bodies += node.multimesh.instance_count
		_check(seats[0].instance_count + bodies > 200, "Público em pé e sentado no piso")
		if DisplayServer.get_name() != "headless":
			var gestures := {}
			for i in range(0,seats[0].instance_count,13):
				gestures[seats[0].get_instance_custom_data(i)] = true
			_check(gestures.size() > 20, "Cada pessoa reage no seu tempo")
	var dt := 1.0 / 60.0
	for i in 60:
		stage._process(dt)
	var live := stage._frame(dt)
	_check(stage.audience_cue().y < 0.01, "Antes do lance")
	var prev: Image
	for i in 2:
		if i == 1:
			stage._hype = 1.0
			for frame in 25:
				stage._process(dt)
		arena._process(dt)
		_check(arena._fans.get_shader_parameter(&"reaction") == stage.audience_cue(), "Mesma reação nas duas câmeras")
		if not out.is_empty():
			arena._cam.look_at_from_position(Vector3(0,2.6,-18.6),Vector3(0,2.5,-28.0))
			arena._vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
			await RenderingServer.frame_post_draw
			var img := arena._vp.get_texture().get_image()
			_check(img.save_png(out.path_join("publico-%d.png" % i)) == OK, "Captura")
			if i == 1:
				_check(prev.get_data() != img.get_data(), "Torcida em movimento")
			prev = img
	var loud := stage._frame(dt)
	_check(stage.audience_cue().y > 0.8, "Reação à queda")
	stage.replay = {"test":true}
	stage._apply_frame(live, loud, 0.5)
	_check(stage.audience_cue().is_equal_approx(live.fans.lerp(loud.fans,0.5)), "Câmera lenta")
	stage._apply_frame(loud)
	_check(stage.audience_cue() == loud.fans, "Repetição no quadro exato")
	live.erase("fans")
	stage._apply_frame(live)
	_check(stage.audience_cue().y == 0.0, "Reprise antiga")
	AppSettings.reduce_motion = true
	stage._apply_frame(loud)
	_check(stage.audience_cue() == Vector2.ZERO, "Movimento reduzido")
	_check(seed_before == w.rng.state, "Semente da carreira preservada")
	arena.free()
	await process_frame
	print("Torcida • ", checks, " verificações, ", fails, " falhas")
	quit(1 if fails else 0)
