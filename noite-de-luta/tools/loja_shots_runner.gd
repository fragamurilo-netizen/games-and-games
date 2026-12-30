extends Node
## Capturas da página da loja, tiradas da edição da loja (docs/EDICAO_LOJA.md), nunca do projeto original.
## XDG_DATA_HOME=$(mktemp -d) xvfb-run -a -s "-screen 0 2000x2000x24" godot --audio-driver Dummy --fixed-fps 60 --path PASTA_DA_LOJA \
##   --resolution 1080x1920 --script res://tools/design_shots.gd -- --runner=loja_shots_runner --out=DIR [--so=ficha,evento]
## Com --video grava trechos em quadros a 30 por segundo (uma pasta por trecho) para o trailer, sem precisar de tempo real.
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
	await _frames(60)
	for i in 1500:
		if Portraits.pending() == 0:
			break
		await get_tree().process_frame
	if scroll > 0 and UIManager.current().scroll() != null:
		UIManager.current().scroll().scroll_vertical = scroll
	# As fotos das listas só são pedidas quando a tela é desenhada e entram com um clareamento curto.
	RenderingServer.render_loop_enabled = true
	await _frames(10)
	for i in 600:
		if Portraits.pending() == 0:
			break
		await get_tree().process_frame
	await _frames(40)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s%s.png" % [out_dir, prefix, name])
	RenderingServer.render_loop_enabled = false
	print("[tela] ", name)


## Guarda `secs` segundos da tela atual, rolando até `to` com saída e chegada macias.
func _roll(name: String, secs: float, to := 0) -> void:
	await _frames(8)
	for i in 1500:
		if Portraits.pending() == 0:
			break
		await get_tree().process_frame
	var bar: ScrollContainer = UIManager.current().scroll()
	var from := bar.scroll_vertical if bar != null else 0
	await _reel(name, secs, func(u: float) -> void:
		if bar != null and to > 0:
			bar.scroll_vertical = int(lerpf(from, to, smoothstep(0.15, 0.95, u))))


func _reel(name: String, secs: float, pose: Callable) -> void:
	var dir := out_dir.path_join(name)
	DirAccess.make_dir_recursive_absolute(dir)
	var total := roundi(secs * 30.0)
	RenderingServer.render_loop_enabled = true
	await _frames(3)
	for i in total:
		pose.call(float(i) / float(total))
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_jpg("%s/%05d.jpg" % [dir, i], 0.94)
	RenderingServer.render_loop_enabled = false
	print("[trecho] ", name, " ", total)


## Corre as lutas da noite só no motor, com várias sementes, e lista as que acabam antes da decisão:
## a busca por um nocaute que caiba no trailer. Rode com --busca=40 em modo headless.
func _search(w: GameWorld, ev: FightEvent, seeds: int) -> void:
	for b: Bout in Card.bouts(w, ev):
		for s in range(1, seeds + 1):
			w.seed = s
			var e := Career.engine_for(w, b, true)
			e.run_round()
			if not e.finished:
				continue
			var told: PackedStringArray = []
			for beat: Dictionary in e.beats:
				if String(beat.type) in ["knockdown", "abalo", "queda", "fim"]:
					told.append("%s@%.0f" % [beat.type, float(beat.t)])
			print("[busca] luta=%d semente=%d %s x %s · %s · %.0fs · %s" % [b.id, s, w.fighter(b.a).short_name(), w.fighter(b.b).short_name(),
				str(e.result.get("method", "")), e.t, " ".join(told)])


## A luta na tela do jogo, com os nomes e a arena da edição da loja. Sem --janelas só lista os lances
## com o número do quadro; com --janelas=a-b,c-d desenha esses quadros. --luta= e --semente= vêm da busca.
func _fight(w: GameWorld, main: Bout) -> void:
	w.seed = int(_arg("semente", "1"))
	await _film_bout(w, w.bouts.get(int(_arg("luta", str(main.id))), main), "luta", _arg("janelas", ""), int(_arg("ate", "9000")))


func _film_bout(w: GameWorld, b: Bout, label: String, spans: String, stop: int) -> void:
	var windows: Array = []
	for r: String in spans.split(",", false):
		windows.append([int(r.get_slice("-", 0)), int(r.get_slice("-", 1))])
	var dir := out_dir.path_join(label)
	DirAccess.make_dir_recursive_absolute(dir)
	AppSettings.fight_view = "octagon3d"
	AppSettings.fight_quality = 3
	AppSettings.fight_theater = true
	AppSettings.fight_speed = 0
	seed(w.seed)
	UIManager.goto("hub")
	UIManager.push("fight", {"bout": b.id, "spectator": true})
	var fs := UIManager.current() as FightScreen
	fs._speed = 0
	var told := 0
	var shot := ""
	for n in stop:
		var draw := windows.any(func(r: Array) -> bool: return n >= int(r[0]) and n <= int(r[1]))
		RenderingServer.render_loop_enabled = draw
		await get_tree().process_frame
		if draw:
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_jpg("%s/%05d.jpg" % [dir, n], 0.94)
		if n == 105 and fs._stage != null and fs._stage.holding():
			fs._advance_broadcast()
		if fs._view3d != null and String(fs._view3d._shot) != shot:
			shot = String(fs._view3d._shot)
			print("%05d  câmera: %s" % [n, shot])
		while told < fs._bi and told < fs._e.beats.size():
			var beat: Dictionary = fs._e.beats[told]
			told += 1
			if String(beat.type) not in ["move", "step", "idle"]:
				print("%05d  R%d %5.1f  %s %s lado=%s pos=%s" % [n, int(beat.r), float(beat.t), beat.type, beat.get("k", ""), beat.side, beat.pos])
		if fs._state == "done":
			print("%05d  resultado: %s" % [n, b.result.get("method", "")])
			break


func _arg(name: String, fallback: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % name):
			return a.get_slice("=", 1)
	return fallback


func _run_video(w: GameWorld, ev: FightEvent, main: Bout) -> void:
	if _arg("busca", "") != "":
		_search(w, ev, int(_arg("busca", "20")))
		return
	if _want("luta"):
		await _fight(w, main)
	if _want("evento"):
		UIManager.goto("org_event", {"id": ev.id})
		await _roll("evento", 4.4, 900)
	if _want("ficha"):
		UIManager.goto("fighter", {"id": main.a})
		await _roll("ficha", 4.4, 900)
	if _want("ranking"):
		UIManager.goto("rankings", {"div": w.fighter(main.a).division})
		await _roll("ranking", 3.0, 120)
	if _want("encarada"):
		var film := _film(w, ev, main)
		await _settled()
		await _reel("encarada", 6.0, func(u: float) -> void:
			film.clock = 0.0
			film.advance(4.4 + u * 6.0)
			film.playing = false)


func _settled() -> void:
	for i in 1500:
		await get_tree().process_frame
		if i > 12 and Portraits.pending() == 0:
			break


func _film(w: GameWorld, ev: FightEvent, b: Bout) -> Control:
	var layer := CanvasLayer.new()
	layer.layer = 90
	add_child(layer)
	var film: Control = Film.new()
	film.set_up(w, ev, b)
	film.playing = false
	film.size = get_viewport().get_visible_rect().size
	layer.add_child(film)
	return film


func _want(name: String) -> bool:
	return only.is_empty() or name in only


func _run() -> void:
	RenderingServer.render_loop_enabled = false
	AppSettings.appearance = "escuro"
	get_tree().root.add_child(load("res://scenes/main.tscn").instantiate())
	await _frames(10)
	await UIManager.screens_ready()
	var video := "--video" in OS.get_cmdline_user_args()
	if _want("carreiras"):
		UIManager.goto("menu")
		UIManager.push("new_career")
		if video:
			await _roll("carreiras", 3.0, 160)
		else:
			await _shot("carreiras")
	if _want("mods") and not video:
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
	if video:
		await _run_video(w, ev, main)
		GameManager.delete_save()
		get_tree().quit()
		return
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
		var film := _film(w, ev, main)
		for t: float in [4.6, 5.2, 7.2]:
			film.clock = 0.0
			film.advance(t)
			film.playing = false
			await _shot("encarada_%d" % int(t * 10.0))
	GameManager.delete_save()
	get_tree().quit()
