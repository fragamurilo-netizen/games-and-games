extends Node
## O cinturão na luta 3D: a entrega e quem venceu com ele, de perto.
## xvfb-run -a -s "-screen 0 1400x1000x24" godot --audio-driver Dummy --path . --resolution 900x900
##   --script res://tools/design_shots.gd -- --runner=cinturao_luta_runner --out=DIR [--org=UFC] [--loja] [--t=1.6,2.2,2.8,3.6,5.2] [--longe] [--jeito=maos|ombro|mao]
##   [--2d]: a mesma entrega na transmissão 2D
const Live := preload("res://scripts/ui/fight2d/round_broadcast.gd")
var out_dir := "user://cinturao"


func _ready() -> void:
	get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	AppSettings.reduce_motion = false
	AppSettings.fight_quality = 2
	var org := "UFC"
	var mirror := false
	var far := false
	var way := ""
	var div := "M77"
	var times: Array = [1.6, 2.2, 2.7, 3.6, 5.2]
	for a in OS.get_cmdline_user_args():
		if a == "--loja":
			mirror = true
		elif a == "--longe":
			far = true
		elif a.begins_with("--org="):
			org = a.substr(6)
		elif a.begins_with("--jeito="):
			way = a.substr(8)
		elif a.begins_with("--div="):
			div = a.substr(6)
		elif a.begins_with("--t="):
			times = Array(a.substr(4).split(",")).map(func(x: String) -> float: return float(x))
	RealWorld.activate(true, mirror)
	var w := GameWorld.new()
	w.rng.seed = 238
	var kg := float(DataDB.division(div).get("limit_kg", 77.0))
	var fa := FighterGenerator.make(w, div, kg, 28, div.begins_with("F"), "BRA")
	var fb := FighterGenerator.make(w, div, kg, 32, div.begins_with("F"), "USA")
	var st: FightStage2D = Live.new()
	st.setup(w, fa, fb)
	st.production = 2
	st.apply_identity(Promotions.ident_of_name(null, org + " 1"))
	st.bout_info = {"event": org + " 1", "city": "Recife", "venue": "Arena", "slot": "Luta principal", "div": "Meio-médio", "rounds": 5, "title": true}
	st.set_scorebug({"a": "ANTUNES", "b": "KERR", "rounds": 5, "title": "LUTA PRINCIPAL"})
	st.theme = load("res://assets/theme/main_theme.tres")
	st.custom_minimum_size = Vector2.ZERO
	if "--2d" in OS.get_cmdline_user_args():
		await _flat(st, org, mirror, times)
		return
	var view := FightView3D.new()
	view.setup(st, st._org, st.logo)
	view.size = get_window().size
	add_child(view)
	st.set_process(false)
	view.set_process(false)
	RenderingServer.render_loop_enabled = false
	await get_tree().process_frame
	st._start({"r": 1, "n": 1, "t": 0.0, "type": "round", "side": -1, "pos": "solto", "g": "", "top": -1, "cage": false, "dist": 1})
	for i in 6:
		st._process(1.0 / 30.0)
	st.decision(0)
	st.result_info = {"side": 0, "method": "DEC", "name": "César Antunes", "cards": [["P. Souza", 50, 45]]}
	st.announce(true, "E O NOVO CAMPEÃO!")
	var n := 0
	for t: float in times:
		while st._ann < t and n < 900:
			st._process(1.0 / 30.0)
			if st._ann > t - 0.5:
				view._process(1.0 / 30.0)
			n += 1
		view._snap = true
		view._process(1.0 / 30.0)
		var champ: Dictionary = view._figs[0]
		if way != "":
			_hold(view, champ, way)
		if not far:
			var hip: Vector3 = champ.root.transform * (champ.frame_hip as Vector3)
			var facing: Vector3 = champ.root.transform.basis * (champ.frame_face as Vector3)
			facing = (facing * Vector3(1, 0, 1)).normalized()
			if t < 3.0:
				facing = Vector3.BACK
			view._cam.fov = 22.0
			view._cam.look_at_from_position(hip + Vector3.UP * 1.9 + facing * 13.0 + facing.cross(Vector3.UP) * 2.4, hip + Vector3.UP * (1.1 if way == "" else 2.2))
		RenderingServer.render_loop_enabled = true
		for i in 3:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(out_dir.path_join("luta%s_%s%s_%.1f.png" % ["_" + way if way != "" else "", org.to_snake_case(), "_loja" if mirror else "", t]))
		RenderingServer.render_loop_enabled = false
	RenderingServer.render_loop_enabled = true
	get_tree().quit()


## Os outros jeitos de segurar, com as mãos onde elas estiverem.
func _hold(view: FightView3D, f: Dictionary, way: String) -> void:
	var prop := view.belt_of(f)
	var b: Human3D = f.body
	var fw := (b.block(Body3D.B_CHEST).basis.x * Vector3(1, 0, 1)).normalized()
	var neck: Vector3 = b.at(Body3D.B_CHEST, b.rest_pos[Body3D.B_CHEST])
	var side := fw.cross(Vector3.UP)
	match way:
		"maos":
			var up_ := neck + Vector3.UP * 2.1 + fw * .5
			prop.put(prop.hands(up_ + side * 1.15, up_ - side * 1.15, Vector3.UP, fw))
		"ombro":
			prop.put(prop.shoulder(b, 1))
		"ombro0":
			prop.put(prop.shoulder(b, 0))
		"mao":
			prop.put(prop.dangle(neck - side * 1.9 + fw * .5 + Vector3.UP * .4, fw))


func _flat(st: FightStage2D, org: String, mirror: bool, times: Array) -> void:
	st.size = get_window().size
	add_child(st)
	await get_tree().process_frame
	st._start({"r": 1, "n": 1, "t": 0.0, "type": "round", "side": -1, "pos": "solto", "g": "", "top": -1, "cage": false, "dist": 1})
	st.set_process(false)
	for i in 6:
		st._process(1.0 / 30.0)
	st.decision(0)
	st.result_info = {"side": 0, "method": "DEC", "name": "César Antunes", "cards": [["P. Souza", 50, 45]]}
	st.announce(true, "E O NOVO CAMPEÃO!")
	for t: float in times:
		while st._ann < t:
			st._process(1.0 / 30.0)
		st.queue_redraw()
		# A foto do cinturão sai alguns quadros depois de pedida.
		for i in 30:
			await get_tree().process_frame
		st.queue_redraw()
		for i in 3:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(out_dir.path_join("luta2d_%s%s_%.1f.png" % [org.to_snake_case(), "_loja" if mirror else "", t]))
	get_tree().quit()
