extends Node
## Filma a noite de boxe na tela de verdade do jogo: a entrada no ringue, a apresentação e o fim da luta com o
## anúncio do vencedor, o cinturão e a entrevista. Rode com --fixed-fps 30:
## xvfb-run -a -s "-screen 0 1400x1000x24" godot --audio-driver Dummy --path . --resolution 960x540 --fixed-fps 30 \
##   --script res://tools/design_shots.gd -- --pc --runner=boxe_noite_runner --out=DIR [--parte=entrada|fim] [--titulo] [--cada=2] [--seg=40]
## Depois: ffmpeg -framerate 15 -i DIR/%04d.png -pix_fmt yuv420p noite.mp4

var out_dir := "user://boxe-noite"
var prefix := ""
var checks := 0
var failures := 0
var path := "user://boxe-noite-%d.cpb" % Time.get_ticks_usec()
var shot := 0


func _arg(k: String, d: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % k):
			return a.substr(k.length() + 3)
	return d


func _check(ok: bool, text: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(text)


func _film(seconds: float, every: int, until: Callable = Callable()) -> void:
	# Só desenha o quadro que vai para o arquivo: os outros avançam o jogo sem custo de imagem.
	var frames := int(seconds * 30.0)
	RenderingServer.render_loop_enabled = false
	for i in frames:
		await get_tree().process_frame
		if until.is_valid() and until.call():
			break
		if i % every == every - 1:
			RenderingServer.render_loop_enabled = true
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s/%04d.png" % [out_dir, shot])
			shot += 1
			RenderingServer.render_loop_enabled = false
	RenderingServer.render_loop_enabled = true


func _ready() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	for i in 8:
		await get_tree().process_frame
	AppSettings.fight_view = "octagon3d"
	AppSettings.fight_theater = true
	AppSettings.fight_quality = int(_arg("qualidade", "3"))
	UIManager.goto("menu")
	UIManager.push("boxing", {"path": path, "seed": 78})
	var home = UIManager.current()
	var title := "--titulo" in OS.get_cmdline_user_args()
	var l = home.league
	var d := 2
	var fa: Fighter = l.w.fighter(l.ladder[d][0 if title else 3])
	var fb: Fighter = l.w.fighter(l.ladder[d][1 if title else 5])
	var row: Dictionary = l.quote(fa.id, fb.id)
	row.rounds = 4 if not title else 12
	row.seed = int(_arg("semente", "78"))
	row.red = fa.to_dict()
	row.blue = fb.to_dict()
	row.plans = []
	row.week = l.w.week
	home._live(row, "friendly")
	var ring = UIManager.current()
	_check(ring.screen_name == "boxing_fight", "a luta abre")
	var every := int(_arg("cada", "2"))
	var part := _arg("parte", "entrada")
	if part == "entrada":
		ring._start_round()
		await get_tree().process_frame
		_check(ring._stage.walkout and ring._stage.holding(), "a entrada abre a noite")
		await _film(float(_arg("seg", "64")), every)
		_check(not ring._stage._walk_on(), "a entrada terminou")
	else:
		# Corre os rounds sem desenhar e só filma os últimos segundos da luta, o anúncio e a entrevista.
		var guard := 0
		while ring._state != "done" and guard < 40:
			guard += 1
			ring._start_round()
			ring._stage.intro = false
			await get_tree().process_frame
			ring._set_speed(2)
			RenderingServer.render_loop_enabled = false
			var last: bool = ring._round.end
			var spin := 0
			while ring._state == "live" and spin < 9000 and (not last or ring._clock < float(ring._round.time) - 8.0):
				spin += 1
				if is_instance_valid(ring._moment_card):
					ring._moment_card.pick_index(0)
				await get_tree().process_frame
			RenderingServer.render_loop_enabled = true
			if last:
				ring._set_speed(0)
				await _film(float(_arg("seg", "60")), every, func() -> bool: return ring._state == "done")
				break
		_check(ring._state == "done", "a luta chegou ao resultado")
		await _film(1.0, every)
	print("Noite de boxe • %d verificações, %d falhas, %d quadros em %s" % [checks, failures, shot, out_dir])
	UIManager.goto("menu")
	for frame in 12:
		await get_tree().process_frame
	main.queue_free()
	await get_tree().process_frame
	UIManager.stack.clear()
	UIManager.stacks.clear()
	UIManager.main = null
	for suffix in ["", ".bak"]:
		if FileAccess.file_exists(path + suffix):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path + suffix))
	get_tree().quit(1 if failures else 0)
