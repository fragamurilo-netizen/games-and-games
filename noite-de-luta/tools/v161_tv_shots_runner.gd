extends Node
## Capturas da 1.62.0: a transmissão de cada organização com o pacote dela (OrgLook) e os
## gráficos de TV novos (TvGfx): faixa da luta, ficha técnica, placa, placar, números do round,
## cartões dos juízes e resultado oficial. Lances montados à mão, não uma luta sorteada.
## xvfb-run -a -s "-screen 0 1400x1400x24" godot --path . --resolution 390x844
##   --script res://tools/design_shots.gd -- --runner=v161_tv_shots_runner --out=DIR [--only=ufc,imp]

var out_dir := "user://shots"
var prefix := ""
var stage: FightStage2D
var world := GameWorld.new()
var fa: Fighter
var fb: Fighter


func frames(n: int) -> void:
	for _i in n:
		await get_tree().process_frame


func tick(seconds: float) -> void:
	for _i in int(seconds * 60):
		stage._process(1.0 / 60.0)


func shot(file_name: String) -> void:
	stage.queue_redraw()
	await frames(3)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out_dir.path_join(prefix + file_name + ".png"))
	print("Captura ", file_name)


func beat(kind: String, side: int = 0, data: Dictionary = {}) -> Dictionary:
	var out := {"r": 1, "t": 30.0, "type": kind, "side": side, "pos": "solto", "g": "", "top": -1, "cage": false, "dist": 1}
	out.merge(data, true)
	return out


func _ready() -> void:
	world.rng.seed = 161
	fa = FighterGenerator.make(world, "M70", 70.0)
	fb = FighterGenerator.make(world, "M70", 70.0)
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await frames(6)
	(main as Control).hide()
	AppSettings.injuries = 0
	var only := ""
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			only = a.trim_prefix("--only=")
	# [chave da captura, tier, nação, nome da noite]
	var orgs := [["ufc", 2, "USA", "UFC 345"], ["imp", 1, "ENG", "Imperium FC 88"], ["lotus", 1, "JPN", "Lotus FC 61"],
		["amazonia", 0, "BRA", "Amazônia Fight 151"], ["tenka", 0, "JPN", "Tenka Fighting 40"], ["curitiba", 0, "BRA", "Curitiba Fight Night 12"]]
	for o: Array in orgs:
		if only != "" and not only.split(",").has(String(o[0])):
			continue
		await _org(String(o[0]), int(o[1]), String(o[2]), String(o[3]))
	get_tree().quit()


func _org(k: String, tier: int, nat: String, ev_name: String) -> void:
	stage = FightStage2D.new()
	stage.setup(world, fa, fb)
	stage.position = Vector2(0, 230)
	stage.size = Vector2(600, 640)
	stage.theme = load("res://assets/theme/main_theme.tres")
	get_tree().root.add_child(stage)
	stage.set_process(false)
	var ev := FightEvent.new()
	ev.name = ev_name
	ev.tier = tier
	ev.nation = nat
	ev.city = "Cidade"
	stage.set_event(world, ev)
	stage.set_scorebug({"a": fa.last.to_upper(), "b": fb.last.to_upper(), "ta": "4", "tb": "9", "title": "", "rounds": 3})
	stage.bout_info = {"event": ev_name, "slot": "Luta principal", "div": "Peso-leve", "rounds": 5, "title": tier > 0}
	tick(0.5)
	stage._start(beat("round", -1, {"n": 1}))
	for phase: Array in [[0.1, "placa"], [0.52, "faixa"], [0.69, "ficha"]]:
		stage._act["p"] = phase[0]
		for _i in 15:
			stage._animate(1.0 / 60)
			stage._animate_ref(1.0 / 60)
		stage._camera(0, true)
		await shot("%s_%s" % [k, String(phase[1])])
	stage._act = {}
	for i in 14:
		var side := 0 if i % 3 != 2 else 1
		var z: String = ["head", "body", "legs", "head"][i % 4]
		stage._start(beat("golpe", side, {"k": "direto" if z == "head" else ("chute_corpo" if z == "body" else "chute_baixo"), "z": z, "hit": i % 4 != 3}))
		tick(0.5)
	stage._start(beat("queda", 1, {"ok": true}))
	tick(0.8)
	stage.set_clock(1, "2:41")
	await shot("%s_placar" % k)
	stage._start(beat("fim_round", -1, {"n": 1}))
	tick(0.8 + FightStage2D.GIRL_T * 0.5)
	await shot("%s_round" % k)
	tick(FightStage2D.GIRL_T * 0.5 + 1.6)
	await shot("%s_numeros" % k)
	stage.result_info = {"side": 0, "name": fa.display_name(), "method": "Decisão unânime", "when": "", "caption": "",
		"cards": [["A. Brandão", 29, 28], ["S. Yamada", 30, 27], ["M. Lindqvist", 29, 28]]}
	stage.decision(0)
	stage.announce(false, "")
	tick(2.0)
	await shot("%s_juizes" % k)
	tick(2.6)
	await shot("%s_resultado" % k)
	stage.queue_free()
	stage = null
	await frames(3)
