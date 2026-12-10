extends Node
## Capturas da 1.64.0: a transmissão do UFC no pacote de TV de verdade (UfcTv): locutor, placa
## de nome (o azul entra primeiro), faixa da luta, ficha técnica com retratos, relógio com a aba
## de números, últimos 10 s, LED do octógono, números do round, cartões, resultado e entrevista.
## xvfb-run -a -s "-screen 0 1400x1400x24" godot --path . --resolution 390x844
##   --script res://tools/design_shots.gd -- --runner=v164_ufc_tv_shots_runner --out=DIR [--only=ufc,imp]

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
	stage = FightStage2D.new()
	stage.setup(world, fa, fb)
	stage.position = Vector2(0, 230)
	stage.size = Vector2(600, 640)
	stage.theme = load("res://assets/theme/main_theme.tres")
	get_tree().root.add_child(stage)
	stage.set_process(false)
	var ev := FightEvent.new()
	ev.name = "UFC 345"
	ev.tier = 2
	ev.nation = "USA"
	ev.city = "Las Vegas"
	stage.set_event(world, ev)
	stage.set_scorebug({"a": fa.last.to_upper(), "b": fb.last.to_upper(), "ta": "C", "tb": "3", "title": "", "rounds": 5})
	stage.bout_info = {"event": "UFC 345", "slot": "Luta principal", "div": "Peso-leve", "rounds": 5, "title": true}
	tick(0.5)
	stage._start(beat("round", -1, {"n": 1}))
	stage._act["pre"] = FightStage2D.LOC_S
	stage._loc_t = 1.2
	stage._act["p"] = 0.0
	await shot("ufc_locutor")
	stage._act["pre"] = 0.0
	for phase: Array in [[0.12, "placa_azul"], [0.36, "placa_vermelho"], [0.52, "faixa"], [0.69, "ficha"]]:
		stage._act["p"] = phase[0]
		for _i in 15:
			stage._animate(1.0 / 60)
			stage._animate_ref(1.0 / 60)
		stage._camera(0, true)
		stage._process(0.0)
		if String(phase[1]) == "ficha":
			for _w in 40:
				await frames(3)
				stage._process(0.0)
		await shot("ufc_%s" % String(phase[1]))
	stage._act = {}
	stage._process(0.0)
	for i in 14:
		var side := 0 if i % 3 != 2 else 1
		var z: String = ["head", "body", "legs", "head"][i % 4]
		stage._start(beat("golpe", side, {"k": "direto" if z == "head" else ("chute_corpo" if z == "body" else "chute_baixo"), "z": z, "hit": i % 4 != 3}))
		tick(0.5)
	stage._start(beat("queda", 1, {"ok": true}))
	tick(0.8)
	stage.set_clock(1, "3:12")
	await shot("ufc_relogio")
	stage.set_clock(1, "2:31")
	stage.set_clock(1, "2:30")
	tick(1.2)
	await shot("ufc_aba_numeros")
	tick(6.0)
	stage.set_clock(1, "0:08")
	await shot("ufc_ultimos_10s")
	var rs := [{"sig_att": 41, "sig_land": 19, "head": 11, "body": 5, "legs": 3, "kd": 1, "td_att": 1, "td": 0, "sub_att": 0, "ctrl": 12.0},
		{"sig_att": 33, "sig_land": 12, "head": 6, "body": 2, "legs": 4, "kd": 0, "td_att": 4, "td": 2, "sub_att": 1, "ctrl": 74.0}]
	stage._start(beat("fim_round", -1, {"n": 1, "rs": rs}))
	tick(0.8 + FightStage2D.GIRL_T * 0.5)
	await shot("ufc_intervalo_led")
	tick(FightStage2D.GIRL_T * 0.5 + 1.6)
	await shot("ufc_numeros_round")
	stage.result_info = {"side": 0, "name": fa.display_name(), "method": "Decisão unânime", "when": "", "caption": "E AINDA CAMPEÃO!",
		"cards": [["Ana Brandão", 49, 46], ["Sergio Yamada", 48, 47], ["Marta Lindqvist", 49, 46]]}
	stage.decision(0)
	stage.announce(true, "E AINDA CAMPEÃO!")
	tick(2.0)
	await shot("ufc_cartoes")
	tick(2.6)
	await shot("ufc_resultado")
	tick(4.0)
	await shot("ufc_entrevista")
	get_tree().quit()
