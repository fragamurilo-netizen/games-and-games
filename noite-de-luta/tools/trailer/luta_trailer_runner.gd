extends Node
## Luta da Luta rápida para os vídeos de divulgação: sem placar, sem botões, na direção de câmera do jogo.
## O ensaio (headless, sem --janelas) lista golpes e câmeras com o número do quadro. A gravação desenha só
## as janelas pedidas, em JPEG, e o som sai de outra passada com --write-movie numa janela pequena.
## godot … --fixed-fps 30 --script res://tools/design_shots.gd -- --runner=trailer/luta_trailer_runner --out=DIR \
##   --peso=M77 --dupla=0,1 --org=ufc,ufc --semente=5 [--cinturao] [--arena=0] [--janelas=120-300,900-960] [--ate=N]

const Roster := preload("res://scripts/systems/exhibition_roster.gd")
const Show := preload("res://scripts/systems/exhibition_show.gd")

var out_dir := "user://shots"
var prefix := ""
var _n := -1
var _win: Array = []


func _arg(k: String, d: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % k):
			return a.substr(k.length() + 3)
	return d


func _has(k: String) -> bool:
	return "--" + k in OS.get_cmdline_user_args()


func _ready() -> void:
	AppSettings.world_real = false
	AppSettings.fight_view = "octagon3d"
	AppSettings.fight_quality = int(_arg("qualidade", "2"))
	AppSettings.fight_theater = true
	AppSettings.theater_score = _has("placar")
	AppSettings.fight_speed = 0
	for r: String in _arg("janelas", "").split(",", false):
		_win.append([int(r.get_slice("-", 0)), int(r.get_slice("-", 1))])
	var stop := int(_arg("ate", "0"))
	RenderingServer.render_loop_enabled = false
	get_tree().root.add_child(load("res://scenes/main.tscn").instantiate())
	for i in 8:
		await get_tree().process_frame
	await Roster.ensure(get_tree())
	var div := _arg("peso", "M77")
	var pick := _arg("dupla", "0,1").split(",")
	var org := _arg("org", "ufc,ufc").split(",")
	var show := Show.plan(_arg("comp", org[0]))
	show.rounds = int(_arg("rounds", "3"))
	show.belt = _has("cinturao")
	if _arg("arena", "") != "":
		show.arena = int(_arg("arena", "0"))
	var s := int(_arg("semente", "5"))
	seed(s)
	var w := Show.create(show, 1, s)
	var pair: Array[Fighter] = [Roster.fighters(org[0], div)[int(pick[0])], Roster.fighters(org[1], div)[int(pick[1])]]
	var b: Bout = w.bouts.values()[0]
	Show.book(w, b, pair, show)
	print("%s vs %s, %s" % [pair[0].display_name(), pair[1].display_name(), w.event(b.event_id).name])
	UIManager.goto("menu")
	UIManager.push("fight", {"exhibition": w, "bout": b.id, "control": -1, "view": "octagon3d", "spectator": true, "series": Vector2i.ZERO, "city": 0})
	var fs := UIManager.current() as FightScreen
	fs._speed = 0
	var movie := OS.get_cmdline_args().has("--write-movie")
	var skip_intro := _has("sem-abertura")
	var seen := 0
	var last_shot := ""
	var last_scene := ""
	var done_at := -1
	while _n < 30000 and (stop <= 0 or _n < stop):
		var draw := _win.any(func(r: Array) -> bool: return _n + 1 >= int(r[0]) and _n + 1 <= int(r[1]))
		RenderingServer.render_loop_enabled = draw or movie
		if fs._theater != null:
			fs._theater.modulate.a = 0.0
		# Só a imagem da arena: as artes da transmissão têm texto num idioma só.
		if fs._view3d != null and _has("limpo"):
			fs._view3d._hud.modulate.a = 0.0
			fs._view3d._vp.msaa_3d = Viewport.MSAA_4X
		await get_tree().process_frame
		_n += 1
		if draw:
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_jpg("%s/%05d.jpg" % [out_dir, _n], 0.95)
		if not is_instance_valid(fs):
			break
		var v := fs._view3d
		if v != null:
			if String(v._scene) != last_scene:
				last_scene = String(v._scene)
				print("%05d  cena: %s" % [_n, last_scene])
			if String(v._shot) != last_shot:
				last_shot = String(v._shot)
				print("%05d  camera: %s%s" % [_n, last_shot, " reprise" if fs._stage != null and fs._stage.in_replay() else ""])
		if skip_intro and _n == 20 and fs._stage != null and fs._stage.holding():
			fs._advance_broadcast()
		while fs._e != null and seen < fs._bi and seen < fs._e.beats.size():
			var bt: Dictionary = fs._e.beats[seen]
			seen += 1
			if String(bt.type) not in ["move", "step", "idle"]:
				print("%05d  R%d %5.1f  %s %s lado=%s pos=%s%s" % [_n, int(bt.r), float(bt.t), bt.type, bt.get("k", ""), bt.side, bt.pos, " FORTE" if float(bt.get("dmg", 0.0)) > 6.0 else ""])
		if fs._state == "corner":
			fs._start_round()
		elif fs._state == "done":
			if done_at < 0:
				done_at = _n
				print("%05d  fim: %s" % [_n, b.result])
			if _n - done_at > int(_arg("depois", "300")):
				break
	print("quadros: ", _n, "  %.0f s" % (Time.get_ticks_msec() / 1000.0))
	RenderingServer.render_loop_enabled = true
	get_tree().quit()
