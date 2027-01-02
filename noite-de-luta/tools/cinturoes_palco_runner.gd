extends Node
## O cinturão fora da luta: a cena do título da campanha ou, com --vitrine, o cinturão em pé que gira nos menus.
## xvfb-run -a -s "-screen 0 1400x1000x24" godot --audio-driver Dummy --path . --resolution 960x720
##   --script res://tools/design_shots.gd -- --runner=cinturoes_palco_runner --out=DIR [--loja] [--t=.2,1.2,3]
##   [--vitrine [--org=UFC,PFL] [--giro=0,40,90,180] [--perto] [--vago]]
##   [--tela [--div=M70] [--vago] [--pc]]: a tela Cinturões do jogo, com os gestos de dedo conferidos
##   [--ficha [--div=M70] [--pc]]: a ficha do campeão, a competição e a ficha de luta, com o cinturão em cada uma
const Stage := preload("res://scripts/ui/components/campaign_stage.gd")
var out_dir := "user://cinturao"


func _ready() -> void:
	if not "--pc" in OS.get_cmdline_user_args():
		get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	AppSettings.reduce_motion = false
	AppSettings.fight_quality = 2 if "--alta" in OS.get_cmdline_user_args() else 1
	var mirror := "--loja" in OS.get_cmdline_user_args()
	var times: Array = [0.2, 1.2, 3.0]
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--t="):
			times = Array(a.substr(4).split(",")).map(func(x: String) -> float: return float(x))
	RealWorld.activate(true, mirror)
	if "--vitrine" in OS.get_cmdline_user_args():
		await _case(mirror)
		return
	if "--tela" in OS.get_cmdline_user_args() or "--ficha" in OS.get_cmdline_user_args():
		await _screen(mirror)
		return
	var w := GameWorld.new()
	w.rng.seed = 71
	var hero := FighterGenerator.make(w, "M77", 77.0, 27, false, "BRA")
	hero.title_defenses = 2
	var stage := Stage.new()
	stage.setup("belt", hero, null, 71)
	stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stage.shot(0, "player")
	add_child(stage)
	await get_tree().process_frame
	stage.set_process(false)
	for t: float in times:
		stage._clock = t
		stage._age = t
		stage._direct(true)
		for i in 3:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(out_dir.path_join("campanha%s_%.1f.png" % ["_loja" if mirror else "", t]))
	get_tree().quit()


func _case(mirror: bool) -> void:
	var orgs: PackedStringArray = ["UFC"]
	var turns: PackedStringArray = ["0", "40", "90", "180"]
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--org="):
			orgs = a.substr(6).split(",")
		elif a.begins_with("--giro="):
			turns = a.substr(7).split(",")
	var back := ColorRect.new()
	back.color = Color("#0E0E10")
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(back)
	var view := Vector2(get_window().size)
	var cell := Vector2(view.x / turns.size(), view.y / orgs.size())
	var all: Array[BeltStage] = []
	for i in orgs.size():
		var look := OrgLook.of(Promotions.ident_of_name(null, orgs[i] + " 1"))
		for j in turns.size():
			var s := BeltStage.make(look, cell.y, {"vacant": "--vago" in OS.get_cmdline_user_args(),
				"info": {"name": "Antunes", "division": "Meio-médio", "nation": "BRA", "wins": 3}})
			add_child(s)
			s.position = Vector2(cell.x * j, cell.y * i)
			s.size = cell
			s.yaw = deg_to_rad(float(turns[j]))
			s._near = "--perto" in OS.get_cmdline_user_args()
			s._close = 1.0 if s._near else 0.0
			all.append(s)
	for n in 400:
		await get_tree().process_frame
		if all.all(func(s: BeltStage) -> bool: return s._belt != null and s._belt.ink.texture != null):
			break
	for s in all:
		s.modulate.a = 1.0
		s.set_process(false)
		s._show()
	for i in 3:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out_dir.path_join("vitrine%s.png" % ("_loja" if mirror else "")))
	get_tree().quit()


func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame


func _save(name: String) -> void:
	await _frames(3)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out_dir.path_join(name + ".png"))


func _screen(mirror: bool) -> void:
	var div := "M70"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--div="):
			div = a.substr(6)
	get_tree().root.add_child(load("res://scenes/main.tscn").instantiate())
	await _frames(5)
	await UIManager.screens_ready()
	AppSettings.real_ufc = not mirror
	RealWorld.pending = true
	MirrorWorld.pending = mirror
	var w := Org.new_career("UFC", "UFC", "USA", Color.RED, Color.BLACK, 50000000., 2027, "Las Vegas", "UFC APEX", true)
	Tutorial.skip(w)
	GameManager.world = w
	RealWorld.sync(w)
	if "--vago" in OS.get_cmdline_user_args():
		w.champions.erase(div)
	if "--ficha" in OS.get_cmdline_user_args():
		await _pages(w, div, "_loja" if mirror else "")
		return
	UIManager.goto("titles", {"division": div})
	await _frames(10)
	var s: BeltStage = null
	for n in 600:
		await get_tree().process_frame
		var all := get_tree().get_nodes_in_group(BeltStage.SIDE)
		s = all[0] if not all.is_empty() else null
		if s != null and s._belt != null and s._belt.ink.texture != null and s._age > .4:
			break
	var tail := "_loja" if mirror else ""
	await _save("tela" + tail)
	if s == null:
		print("SEM VITRINE")
		get_tree().quit(1)
		return
	var bad := 0
	var at := s.get_global_rect().get_center()
	var screen := UIManager.current()
	var y0 := s.global_position.y
	await _drag(at, Vector2(150, 6))
	bad += _check(absf(wrapf(s.yaw, -PI, PI)) > .5, "arrastar de lado gira o cinturão (%.2f)" % s.yaw)
	bad += _check(UIManager.current() == screen and is_instance_valid(s) and s.is_inside_tree(), "arrastar de lado não troca de categoria")
	await _save("tela_giro" + tail)
	await _drag(at, Vector2(4, -140))
	await _frames(20)
	bad += _check(s.global_position.y < y0 - 40.0, "arrastar para cima rola a página (%.0f)" % (s.global_position.y - y0))
	await _drag(at + Vector2(0, -60), Vector2(-4, 200))
	await _frames(40)
	var near := s._near
	await _drag(s.get_global_rect().get_center(), Vector2.ZERO)
	bad += _check(s._near != near, "um toque chega perto da placa")
	await _frames(50)
	await _save("tela_perto" + tail)
	print("Vitrine: %d falhas" % bad)
	get_tree().quit(1 if bad > 0 else 0)


func _settled() -> void:
	await _frames(10)
	for n in 1500:
		await get_tree().process_frame
		if Portraits.pending() == 0 and not BeltStudio.busy():
			break
	await _frames(20)


func _pages(w: GameWorld, div: String, tail: String) -> void:
	var f := w.fighter(int(w.champions.get(div, -1)))
	print("campeão: ", f.display_name())
	UIManager.goto("fighter", {"id": f.id})
	await _settled()
	await _save("ficha" + tail)
	for page: Array in [["fighter_stats", "numeros"], ["talentos", "talento"]]:
		UIManager.goto(page[0], {"id": f.id})
		await _settled()
		await _save(page[1] + tail)
	var body := FightKit.body(w, f, 560)
	var shade := ColorRect.new()
	shade.color = Color("#1B1E24")
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	UIManager.main.add_child(shade)
	shade.add_child(body)
	body.position = Vector2(20, 20)
	body.size = body.custom_minimum_size
	var band: PanelContainer = preload("res://scripts/ui/title_art_kit.gd").band("won", "Novo campeão", f.display_name())
	shade.add_child(band)
	band.position = Vector2(12, 620)
	band.size = Vector2(380, 90)
	await _settled()
	await _save("corpo" + tail)
	var panel: Control = preload("res://scripts/ui/components/athlete_panel.gd").identity(w, f)
	for node: Node in shade.get_children():
		node.queue_free()
	shade.add_child(panel)
	panel.position = Vector2(12, 40)
	panel.size = Vector2(shade.size.x - 24, panel.custom_minimum_size.y)
	await _settled()
	await _save("painel" + tail)
	get_tree().quit()


func _check(ok: bool, what: String) -> int:
	print(("ok  " if ok else "FALHOU  ") + what)
	return 0 if ok else 1


## Um dedo de verdade: o toque, o caminho e o gesto do mouse que o Godot cria a partir dele.
func _drag(from: Vector2, by: Vector2) -> void:
	var scale_ := get_window().get_screen_transform().affine_inverse() * get_viewport().get_screen_transform()
	var p0 := scale_ * from
	var t := InputEventScreenTouch.new()
	t.index = 0
	t.position = p0
	t.pressed = true
	Input.parse_input_event(t)
	await _frames(2)
	if by != Vector2.ZERO:
		for i in 10:
			var d := InputEventScreenDrag.new()
			d.index = 0
			d.position = scale_ * (from + by * float(i + 1) / 10.0)
			d.relative = scale_.basis_xform(by / 10.0)
			d.velocity = d.relative * 60.0
			Input.parse_input_event(d)
			await _frames(1)
	t = InputEventScreenTouch.new()
	t.index = 0
	t.position = scale_ * (from + by)
	t.pressed = false
	Input.parse_input_event(t)
	await _frames(2)
