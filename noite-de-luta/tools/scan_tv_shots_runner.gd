extends Node
## Capturas da 3.29: o atleta escaneado pelas fotos na transmissão da luta 2D. Escaneia dois atletas
## reais com as fotos de uma pasta (como o botão da galeria: rosto, cabelo e corpo), guarda no
## aparelho e tira a caminhada e a ficha técnica do UFC e de outra liga.
## Pastas: uma por atleta (slug), com fotos de rosto e `espn_stance.png` (corpo inteiro sem fundo).
## xvfb-run -a -s "-screen 0 1400x1400x24" godot --path . --resolution 600x900 --script res://tools/design_shots.gd -- \
##   --runner=scan_tv_shots_runner --out=DIR --fotos=DIR [--a=alex-pereira --b=jiri-prochazka] [--liga="PFL 5"]

var out_dir := "user://shots"
var prefix := ""
var stage: FightStage2D
var world: GameWorld


func _arg(k: String, d: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % k):
			return a.substr(k.length() + 3)
	return d


func frames(n: int) -> void:
	for _i in n:
		await get_tree().process_frame


func shot(file_name: String) -> void:
	stage.queue_redraw()
	await frames(3)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out_dir.path_join(prefix + file_name + ".png"))
	print("Captura ", file_name)


## O mesmo caminho do botão "Escanear pelas fotos", sem rede.
func _scan(f: Fighter, folder: String) -> bool:
	var key := RealPhotos.slug(f.first, f.last)
	var measures: Array = []
	var best_img: Image = null
	var best := {}
	var files := DirAccess.get_files_at(folder)
	files.sort()
	for file: String in files:
		if file.get_extension().to_lower() not in ["jpg", "jpeg", "png", "webp"] or file.contains("stance"):
			continue
		var img := Image.load_from_file(folder.path_join(file))
		var m := PhotoModel.measure(img) if img != null else {}
		if m.is_empty():
			continue
		measures.append(m)
		if best.is_empty() or FaceScan.photo_score(m) > FaceScan.photo_score(best):
			best = m
			best_img = img
	var result := PhotoModel.model_for(f, measures, world, best)
	if result.is_empty():
		return false
	var model: Dictionary = PhotoModel.for_fighter(f, result.model)
	var stance := folder.path_join("espn_stance.png")
	if FileAccess.file_exists(stance):
		var body := BodyScan.build(Image.load_from_file(stance))
		if body.get("atlas") != null:
			model["scanb"] = "%s:%d" % [FaceScan.store(key + "~corpo", body.atlas), int(body.bits)]
	if best_img != null:
		var shaped := PhotoModel.look_with(f, world, model)
		var got: Dictionary = await FaceScan.scan(self, f.face_seed, f.eth, world.age_of(f), shaped, best_img, best.points, 0.0)
		if not got.is_empty():
			model["scan"] = FaceScan.store(key, got.pele)
			if not (got.geo as Dictionary).is_empty():
				model["geo"] = got.geo
			if got.has("cabelo"):
				model["scanh"] = FaceScan.store(key + "~cabelo", got.cabelo)
	PhotoModel.store(key, model)
	print("%s: %s" % [key, ", ".join(PackedStringArray(model.keys().filter(func(k: String) -> bool: return k.begins_with("scan"))))])
	return true


func _ready() -> void:
	out_dir = _arg("out", out_dir)
	var fotos := _arg("fotos", "/tmp/fotos")
	RealWorld.pending = true
	world = Career.new_career("Equipe Teste", "TST", "BRA", "Recife", Color("#B3262E"), Color("#F1F0EC"), 250000.0, 2027)
	var by_slug := {}
	for f: Fighter in world.fighters.values():
		if RealWorld.is_real_fighter(f):
			by_slug[RealPhotos.slug(f.first, f.last)] = f
	var fa: Fighter = by_slug.get(_arg("a", "alex-pereira"))
	var fb: Fighter = by_slug.get(_arg("b", "jiri-prochazka"))
	if fa == null or fb == null:
		push_error("atletas não achados")
		get_tree().quit(1)
		return
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await frames(6)
	(main as Control).hide()
	for f: Fighter in [fa, fb]:
		await _scan(f, fotos.path_join(RealPhotos.slug(f.first, f.last)))
	AppSettings.injuries = 0
	for league: String in ["UFC 345", _arg("liga", "PFL 5")]:
		prefix = league.to_lower().replace(" ", "_") + "_"
		stage = FightStage2D.new()
		stage.walkout = true
		stage.setup(world, fa, fb)
		stage.size = get_viewport().get_visible_rect().size
		stage.theme = load("res://assets/theme/main_theme.tres")
		get_tree().root.add_child(stage)
		stage.set_process(false)
		var ev := FightEvent.new()
		ev.name = league
		ev.tier = 2
		ev.nation = "USA"
		ev.city = "Las Vegas"
		stage.set_event(world, ev)
		if not league.begins_with("UFC"):
			stage.apply_identity(Promotions.ident_of_name(world, league))
		stage.set_scorebug({"a": fa.last.to_upper(), "b": fb.last.to_upper(), "ta": "C", "tb": "1", "title": "", "rounds": 5})
		stage.bout_info = {"event": league, "slot": "Luta principal", "div": "Meio-pesado", "rounds": 5, "title": true}
		for _i in 30:
			stage._process(1.0 / 60.0)
		stage._start({"r": 1, "t": 0.0, "type": "round", "side": -1, "n": 1, "pos": "solto", "g": "", "top": -1, "cage": false, "dist": 1})
		# Caminhada: o meio da de cada um (o vermelho por último).
		if stage._wk != null:
			# No 3D cada fatia leva também a chegada ao ringue: o meio do corredor de cada um fica na fatia dele.
			for slot in 2:
				var at: float = slot * stage._wk.seg_s + Walkout.WALK_S * 0.6
				while stage._wk != null and float(stage._act.get("walk", 0.0)) > 0.0 and stage._wk.t < at:
					stage._process(1.0 / 30.0)
				for _w in 20:
					await frames(2)
					stage._process(0.0)
				await shot("caminhada_%d" % roundi(Walkout.WALK_S * (0.6 + slot)))
		stage._act.erase("walk")
		stage._wk = null
		stage._act["pre"] = 0.0
		stage._act["p"] = 0.69
		for _i in 15:
			stage._animate(1.0 / 60)
			stage._animate_ref(1.0 / 60)
		stage._camera(0, true)
		stage._process(0.0)
		for _w in 40:
			await frames(3)
			stage._process(0.0)
		await shot("ficha")
		stage.queue_free()
		await frames(2)
	get_tree().quit()
