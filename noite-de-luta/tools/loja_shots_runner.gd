extends Node
## Capturas da página da loja, tiradas da edição da loja (docs/EDICAO_LOJA.md), nunca do projeto original.
## XDG_DATA_HOME=$(mktemp -d) xvfb-run -a -s "-screen 0 2000x2000x24" godot --audio-driver Dummy --fixed-fps 60 --path PASTA_DA_LOJA \
##   --resolution 1080x1920 --script res://tools/design_shots.gd -- --runner=loja_shots_runner --out=DIR [--so=ficha,evento]
## Só desenha os quadros das capturas. Rode com --fixed-fps 60 e tire essa troca se o jogo ganhar partículas na GPU.

const Film := preload("res://scripts/ui/faceoff/faceoff_film.gd")
var out_dir := "user://loja"
var prefix := ""
var only: PackedStringArray = []


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--so="):
			only = a.substr(5).split(",")
	if not Edition.store:
		push_error("Rode na pasta da edição da loja.")
		get_tree().quit(1)
		return
	_run()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _shot(name: String, scroll := 0) -> void:
	await _frames(8)
	for i in 1500:
		if Portraits.pending() == 0:
			break
		await get_tree().process_frame
	if scroll > 0 and UIManager.current().scroll() != null:
		UIManager.current().scroll().scroll_vertical = scroll
	RenderingServer.render_loop_enabled = true
	await _frames(5)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s%s.png" % [out_dir, prefix, name])
	RenderingServer.render_loop_enabled = false
	print("[tela] ", name)


func _want(name: String) -> bool:
	return only.is_empty() or name in only


func _run() -> void:
	RenderingServer.render_loop_enabled = false
	AppSettings.appearance = "escuro"
	get_tree().root.add_child(load("res://scenes/main.tscn").instantiate())
	await _frames(10)
	await UIManager.screens_ready()
	if _want("carreiras"):
		UIManager.goto("menu")
		UIManager.push("new_career")
		await _shot("carreiras")
	if _want("mods"):
		UIManager.goto("menu")
		UIManager.push("mods")
		await _shot("mods")
	var w: GameWorld = load("res://scripts/ui/screens/new_career_screen.gd")._make_world({"real": false, "top": true, "role": "presidente", "funds": 1, "seed": 2027})
	GameManager.start_career(w)
	Tutorial.skip(w)
	w.pops.clear()
	var ev: FightEvent = null
	for e: FightEvent in Org.upcoming_events(w):
		if Card.bouts(w, e).size() >= 5:
			ev = e
			break
	var main: Bout = Card.bouts(w, ev).back()
	print("noite: ", ev.name, " · ", w.fighter(main.a).display_name(), " x ", w.fighter(main.b).display_name())
	if _want("inicio"):
		UIManager.goto("hub")
		await _shot("inicio")
	if _want("evento"):
		UIManager.goto("org_event", {"id": ev.id})
		await _shot("evento")
	if _want("ranking"):
		UIManager.goto("rankings", {"div": w.fighter(main.a).division})
		await _shot("ranking")
	if _want("ficha"):
		UIManager.goto("fighter", {"id": main.a})
		await _shot("ficha")
	if _want("ficha2"):
		UIManager.goto("fighter", {"id": main.a})
		await _shot("ficha2", 700)
	if _want("noticias"):
		UIManager.goto("combate")
		await _shot("noticias")
	if _want("encarada"):
		var layer := CanvasLayer.new()
		layer.layer = 90
		add_child(layer)
		var film: Control = Film.new()
		film.set_up(w, ev, main)
		film.playing = false
		film.size = get_viewport().get_visible_rect().size
		layer.add_child(film)
		for t: float in [6.0, 9.0]:
			film.clock = 0.0
			film.advance(t)
			film.playing = false
			await _shot("encarada_%d" % int(t))
	GameManager.delete_save()
	get_tree().quit()
