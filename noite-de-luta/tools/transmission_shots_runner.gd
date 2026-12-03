extends Node
## Capturas de regressão do palco real. Sequência de lances controlada; não representa uma luta sorteada.
## Inclui as três preferências no mesmo estado clínico e a tela de opções em seis idiomas.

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
	stage.queue_redraw() if is_instance_valid(stage) else null
	await frames(3)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out_dir.path_join(prefix + file_name + ".png"))
	print("Captura ", file_name)

func beat(kind: String, side: int = 0, data: Dictionary = {}) -> Dictionary:
	var out := {"r": 1, "t": 30.0, "type": kind, "side": side, "pos": "solto", "g": "", "top": -1, "cage": false, "dist": 1}
	out.merge(data, true)
	return out

func _ready() -> void:
	world.rng.seed = 116
	fa = FighterGenerator.make(world, "M70", 70.0)
	fb = FighterGenerator.make(world, "M70", 70.0)
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await frames(6)
	(main as Control).hide()
	stage = FightStage2D.new()
	stage.setup(world, fa, fb)
	stage.position = Vector2(0, 230)
	stage.size = Vector2(600, 620)
	stage.theme = load("res://assets/theme/main_theme.tres")
	get_tree().root.add_child(stage)
	stage.set_process(false)
	AppSettings.injuries = 0
	var ev := FightEvent.new()
	ev.name = "Noite de Luta 116"
	for tier in [0, 2]:
		ev.tier = tier
		stage.set_event(world, ev)
		tick(1.0)
		await shot("arena_" + str(tier))
	stage._start(beat("round", -1, {"n": 1}))
	for phase: Array in [[0.04, "caminhada"], [0.105, "revista"], [0.175, "locutor"], [0.67, "encarada"], [0.925, "toque"]]:
		stage._act["p"] = phase[0]
		for _i in 15:
			stage._animate(1.0 / 60)
			stage._animate_ref(1.0 / 60)
		stage._camera(0, true)
		await shot(String(phase[1]))
	stage._act = {}
	stage._start(beat("golpe", 0, {"k": "cotovelada", "z": "head", "hit": true, "dmg": 1.0,
		"cut": [0.0, 0.9], "bleed": [0.0, 0.8], "head": [0.0, 1.6], "body": [0.0, 0.7], "legs": [0.0, 0.8]}))
	tick(0.8)
	for mode in 3:
		AppSettings.injuries = mode
		await shot("ferimentos_" + str(mode))
	AppSettings.injuries = 0
	stage._start(beat("fim_round", -1, {"n": 1}))
	tick(3.8)
	await shot("corner_tratamento")
	stage._start(beat("medico", 1, {"stop": true}))
	tick(0.3)
	await shot("medico")
	stage.add_beat(beat("fim", 0, {"m": "TKO", "medical": true}))
	stage.announce(false)
	tick(8.0)
	await shot("resultado_medico")
	stage.queue_free()
	stage = null
	await frames(3)
	(main as Control).show()
	for lang: String in ["en", "es", "de", "fr", "ru", "zh"]:
		I18n.apply(lang)
		UIManager.goto("settings")
		await frames(12)
		UIManager.current().scroll().scroll_vertical = 450
		await shot("opcoes_" + lang)
	get_tree().quit()
