extends Node
## Roteiro dentro do jogo de verdade: nova carreira (aviso com barra e etapas), volta ao menu,
## Continuar (aviso de abrir) e entrada numa luta 3D (cortina). Grava capturas em --out=PASTA e
## imprime os tempos. Rode com tela:
##   godot --path . --resolution 390x844 -- --roteiro=esperas_roteiro --out=/tmp/esperas
const Duel := preload("res://scripts/systems/distance_duel.gd")
var _out := ""


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
	if _out != "":
		DirAccess.make_dir_recursive_absolute(_out)
	_run()


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	if _out != "":
		get_viewport().get_texture().get_image().save_png("%s/%s.png" % [_out, name])
	print("[roteiro] ", name, " ", Time.get_ticks_msec())


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _run() -> void:
	AppSettings.intro = false
	await _frames(5)
	# 1. Toque num modo com as telas ainda compilando: o aviso aparece em vez de a tela travar.
	UIManager.push("new_career", {"slot": 1})
	await _frames(2)
	await _shot("1_toque_durante_a_compilacao")
	await UIManager.screens_ready()
	await _frames(20)
	var t := Time.get_ticks_msec()
	var screen := UIManager.current()
	screen.call("_start")
	await get_tree().create_timer(3.0).timeout
	await _shot("2_criando_3s")
	await get_tree().create_timer(9.0).timeout
	await _shot("3_criando_12s")
	while not GameManager.has_career() or UIManager.current() == null or UIManager.current().screen_name != "hub":
		await get_tree().process_frame
	print("[roteiro] carreira criada em ms ", Time.get_ticks_msec() - t)
	await _frames(30)
	await _shot("4_inicio")
	# 2. Volta ao menu e abre de novo.
	GameManager.close_career()
	UIManager.goto("menu")
	await _frames(20)
	t = Time.get_ticks_msec()
	UIManager.current().call("_open_slot", 1)
	await _frames(3)
	await _shot("5_abrindo")
	while not GameManager.has_career() or UIManager.current().screen_name != "hub":
		await get_tree().process_frame
	print("[roteiro] carreira aberta em ms ", Time.get_ticks_msec() - t)
	# 3. Luta 3D fora da carreira: a cortina cobre a montagem e o primeiro quadro.
	GameManager.close_career()
	UIManager.goto("menu")
	await _frames(20)
	for n in 2:
		var w: GameWorld = Duel.create()
		var bout: Bout = w.bouts.values()[0]
		t = Time.get_ticks_msec()
		UIManager.push("fight", {"exhibition": w, "bout": bout.id, "spectator": true, "control": -1, "view": "octagon3d"})
		await _frames(1)
		await _shot("6_cortina_%d" % n)
		while UIManager._opening:
			await get_tree().process_frame
		print("[roteiro] luta %d na tela em ms %d" % [n, Time.get_ticks_msec() - t])
		await _frames(30)
		await _shot("7_luta_%d" % n)
		UIManager.goto("menu")
		await _frames(20)
	get_tree().quit()
