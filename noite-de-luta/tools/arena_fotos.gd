extends SceneTree
## Fotografa a arena da luta 3D sempre no mesmo instante, com a câmera do jogo e com câmeras fixas,
## para comparar antes e depois de mexer em luz, octógono, telões e público.
## xvfb-run … godot --audio-driver Dummy --fixed-fps 30 --path . --resolution 1280x720 --script res://tools/arena_fotos.gd --
##   --out=DIR [--qualidade=2] [--tomadas=geral,telao,…] [--ring] [--sede="Meta APEX"] [--imagem=0|1|2] [--passos=70] [--reacao=0.9] [--vaia=0.6]
## Cada tomada: [câmera, alvo, abertura]. Sem posição, vale o plano do próprio diretor.
const Fixed := {
	"geral": [Vector3(9, 17, 62), Vector3(0, 7, 0), 48.0],
	"alto": [Vector3(-52, 40, 66), Vector3(0, 2, 0), 50.0],
	"beira": [Vector3(5, 3.4, 13.0), Vector3(-3, 6.0, -14), 40.0],
	"publico": [Vector3(4, 7.0, 12.0), Vector3(-6, 5.0, -40), 26.0],
	"telao": [Vector3(0, 6, 22), Vector3(0, 21, -34), 46.0],
	"lona": [Vector3(6, 7, 11), Vector3(0, 0, 0), 38.0],
	"busto": [Vector3(1.5, 7.2, 8.5), Vector3(-0.6, 6.4, 0), 30.0],
	"poste": [Vector3(3, 5, 4), Vector3(7.5, 4, -16), 30.0],
	"lado": [Vector3(-13, 5.5, 10), Vector3(18, 4, -14), 40.0]}


func _arg(name: String, fallback: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % name):
			return a.get_slice("=", 1)
	return fallback


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var out := _arg("out", "/tmp/arena")
	DirAccess.make_dir_recursive_absolute(out)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	AppSettings.fight_quality = int(_arg("qualidade", "2"))
	AppSettings.cinema = _arg("cinema", "1") != "0"
	AppSettings.fight_image = int(_arg("imagem", "0")) as AppSettings.FightImage
	seed(237)
	var w := GameWorld.new()
	w.rng.seed = 237
	var a := FighterGenerator.make(w, "M77", 82, 27, false, "BRA")
	var b := FighterGenerator.make(w, "M77", 79, 29, false, "USA")
	var stage := FightStage2D.new()
	if "--ring" in OS.get_cmdline_user_args():
		stage.setup_boxing(w, a, b)
	else:
		stage.setup(w, a, b)
	if _arg("sede", "") != "":
		stage.building = stage.building.get_script().new({"venue": _arg("sede", "")})
	stage.intro = false
	stage.time_scale = AppSettings.FIGHT_MOTION[1]
	stage.size = Vector2(root.size)
	var view := FightView3D.new()
	view.setup(stage)
	view.size = Vector2(root.size)
	root.add_child(view)
	stage.set_process(false)
	view.set_process(false)
	await process_frame
	# Só os quadros guardados são desenhados.
	RenderingServer.render_loop_enabled = false
	var acts := ["jab", "direto", "chute_corpo", "jab", "direto", "chute_baixo"]
	for i in int(_arg("passos", "70")):
		if i >= 4 and stage._queue.is_empty():
			var key: String = acts[(i / 9) % acts.size()]
			stage.add_beat({"type": "golpe", "side": i % 2, "pos": "solto", "top": -1, "g": "", "cage": false, "dist": 1, "r": 1,
				"t": 12.3 + i, "k": key, "z": FightEngine.STRIKES[key].zone, "hit": true, "def": "", "dmg": 0.31, "quality": 0.76})
		stage._process(0.05)
		view._process(0.05)
		# O esqueleto só chega à malha no fim do quadro.
		await process_frame
	var cheer := float(_arg("reacao", "-1"))
	if cheer >= 0.0:
		var cue := Vector2(3.4, cheer)
		view._fans.set_shader_parameter(&"reaction", cue)
		view._press.set_shader_parameter(&"reaction", cue)
		view._bowl.tick(3.4, cue, 1.0)
	view._fans.set_shader_parameter(&"boo", float(_arg("vaia", "0")))
	for m in view._bowl_mats:
		m.set_shader_parameter(&"boo", float(_arg("vaia", "0")))
	var list := _arg("tomadas", ",".join(["diretor"] + Fixed.keys())).split(",")
	for shot in list:
		if shot == "arena":
			view._scene = "arena"
			view._last_scene = ""
			stage._bt = 0.8
			view._aim(0.0)
		if Fixed.has(shot):
			var plan: Array = Fixed[shot]
			view._cam.look_at_from_position(plan[0], plan[1])
			view._cam.fov = plan[2]
			for fs: Array in view._fence:
				for m: Node3D in fs[0]:
					m.visible = not ((plan[0] as Vector3).length() > 14.0 and (fs[1] as Vector3).dot(plan[0]) > 0.0)
		view._cam.force_update_transform()
		for i in 3:
			view._jumbo._tick = -1
			view._jumbo.frame(view._cam.position, false)
			RenderingServer.force_draw()
		root.get_texture().get_image().save_png("%s/%s.png" % [out, shot])
		var rs := RenderingServer
		var vp := view._vp.get_viewport_rid()
		print("%s chamadas=%d triangulos=%d" % [shot, rs.viewport_get_render_info(vp, rs.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, rs.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME),
			rs.viewport_get_render_info(vp, rs.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, rs.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)])
	if OS.get_environment("NDL_DBG") != "": # DBG
		var rs2 := RenderingServer
		var vp2 := view._vp.get_viewport_rid()
		print("DBG sombra chamadas=%d triangulos=%d" % [rs2.viewport_get_render_info(vp2, rs2.VIEWPORT_RENDER_INFO_TYPE_SHADOW, rs2.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME), rs2.viewport_get_render_info(vp2, rs2.VIEWPORT_RENDER_INFO_TYPE_SHADOW, rs2.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)])
		for c in view._vp.get_children():
			if c is SpotLight3D:
				print("DBG spot ", c.position.round(), " e=", c.light_energy, " sh=", c.shadow_enabled, " vis=", c.is_visible_in_tree(), " mask=", c.shadow_caster_mask, " cull=", c.light_cull_mask)
		print("DBG cam mask ", view._cam.cull_mask, " atlas ", view._vp.positional_shadow_atlas_size)
	quit()
