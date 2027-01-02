extends Node
## Passa o mouse por cima de tudo o que se aperta e confere que nada some.
## Sem tela (automação): a camada de toque que fica por cima do desenho não pode ter fundo cheio.
## Com tela: além disso, compara a imagem antes e depois do mouse e acusa o que perdeu o desenho.
## godot --headless --path . --script res://tools/design_shots.gd -- --runner=mouse_por_cima_runner --pc [--papel=menus|presidente|empresario|atleta] [--telas=hub,events]
## xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --fixed-fps 60 --resolution 1280x720 --script res://tools/design_shots.gd -- --runner=mouse_por_cima_runner --pc --out=PASTA [--fotos]

const Athlete := preload("res://scripts/systems/athlete_career.gd")
const FAR := Vector2(-10000, -10000)
## Desenho que precisa sobrar com o mouse por cima, e o mínimo para a comparação valer.
const KEEP := 0.6
const PLAIN := 0.006
const STATES: Array[StringName] = [&"hover", &"pressed", &"hover_pressed", &"focus"]

var out_dir := "user://shots"
var prefix := ""
var _seen := {}
var _bad := {}
var _shots := 0
var _hovered := 0
var _live := false
var _only: PackedStringArray
var _album := "--fotos" in OS.get_cmdline_user_args()


func _ready() -> void:
	_live = DisplayServer.get_name() != "headless"
	_run()


## Espera sem desenhar: só as capturas precisam da imagem (a prova roda com --fixed-fps 60).
func _frames(n: int) -> void:
	RenderingServer.render_loop_enabled = false
	for i in n:
		await get_tree().process_frame


func _point(at: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.position = at
	e.global_position = at
	get_viewport().push_input(e, true)


func _grab() -> Image:
	RenderingServer.render_loop_enabled = true
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	return get_viewport().get_texture().get_image()


## Quanto desenho há no retângulo: a diferença média de cor entre vizinhos. Fios de 1 px da fita quase não contam.
func _detail(img: Image, r: Rect2i) -> float:
	var cut := img.get_region(r)
	cut.convert(Image.FORMAT_RGB8)
	var px := cut.get_data()
	var wide := cut.get_width()
	var sum := 0
	var n := 0
	for y in range(0, cut.get_height(), maxi(1, cut.get_height() / 30)):
		var row := y * wide
		for x in range(2, wide, 2):
			var at := (row + x) * 3
			sum += maxi(maxi(absi(px[at] - px[at - 6]), absi(px[at + 1] - px[at - 5])), absi(px[at + 2] - px[at - 4]))
			n += 1
	return sum / 255.0 / maxf(1.0, n)


## O retângulo da tela em pontos da imagem: a janela pode estar em outra escala.
func _pixels(r: Rect2, img: Image) -> Rect2i:
	var k := Vector2(img.get_size()) / get_viewport().get_visible_rect().size
	return Rect2i(Rect2(r.position * k, r.size * k)).intersection(Rect2i(Vector2i.ZERO, img.get_size()))


## O estilo cobre o que está embaixo dele?
func _solid(box: StyleBox) -> bool:
	if box is TapeBox:
		return (box as TapeBox).strip <= 0.0 and (box as TapeBox).color.a > 0.5
	if box is StyleBoxFlat:
		return (box as StyleBoxFlat).draw_center and (box as StyleBoxFlat).bg_color.a > 0.5
	return false


## Camada de toque por cima do desenho: sem texto nem filhos, e nada no estado normal.
func _covers(b: Button) -> bool:
	if b.text != "" or b.icon != null or b.get_child_count() > 0 or not b.get_theme_stylebox(&"normal") is StyleBoxEmpty:
		return false
	# A de UIKit.attach_row_overlay é a primeira do painel: o conteúdo é desenhado depois dela.
	var holder := b.get_parent()
	return not (holder.get_index() == 0 and holder.get_parent() is PanelContainer and holder.get_child_count() == 1)


func _name(b: Control) -> String:
	var owner_script: Script = b.get_script()
	var n: Node = b
	while owner_script == null and n.get_parent() != null:
		n = n.get_parent()
		owner_script = n.get_script()
	return "%s (%s)" % [owner_script.resource_path.get_file() if owner_script != null else "?", b.theme_type_variation]


func _flag(key: String, what: String) -> void:
	if not _bad.has(key):
		_bad[key] = true
		print("[sumiu] ", what)


func _look(screen: String) -> void:
	_point(FAR)
	await _frames(8 if _live else 3)
	var wait := 0
	while _live and Portraits.pending() > 0 and wait < 240:
		await get_tree().process_frame
		wait += 1
	var window := Rect2(Vector2.ZERO, get_viewport().get_visible_rect().size)
	var base: Image = await _grab() if _live else null
	for n: Node in UIManager.main.find_children("*", "BaseButton", true, false):
		if not is_instance_valid(n) or not (n as Control).is_visible_in_tree() or (n as BaseButton).disabled:
			continue
		var b := n as BaseButton
		var kind := _name(b)
		if b is Button and _covers(b as Button):
			for state in STATES:
				if _solid((b as Button).get_theme_stylebox(state)):
					_flag(kind + state, "%s: %s tem fundo cheio por cima do desenho em '%s'" % [screen, kind, state])
		var r := b.get_global_rect().intersection(window)
		var key := screen + kind + str(b.name).rstrip("0123456789") + str(roundi(r.size.y / 20.0))
		if not _live or r.size.x < 40.0 or r.size.y < 24.0 or int(_seen.get(key, 0)) >= 2:
			continue
		_point(r.get_center())
		if get_viewport().gui_get_hovered_control() != b:
			continue
		_seen[key] = int(_seen.get(key, 0)) + 1
		_hovered += 1
		await _frames(3)
		if not is_instance_valid(b):
			continue
		var now: Image = await _grab()
		var box := _pixels(r.grow(-4.0), now)
		if box.size.x < 20 or box.size.y < 12:
			continue
		var before := _detail(base, box)
		var after := _detail(now, box)
		if _album and b.theme_type_variation == &"CoverOverlay":
			var page := "%s/%s%03d_%s_%s" % [out_dir, prefix, _hovered, screen, _name(b).get_slice(".", 0)]
			base.get_region(box).save_png(page + "_antes.png")
			now.get_region(box).save_png(page + "_mouse.png")
		if before > PLAIN and after < before * KEEP:
			_flag(screen + kind, "%s: %s perdeu o desenho com o mouse por cima (%.4f para %.4f)" % [screen, kind, before, after])
			if _shots < 40:
				_shots += 1
				var tag := "%s/%s%02d_%s" % [out_dir, prefix, _shots, screen.validate_filename().replace(" ", "_")]
				base.get_region(box).save_png(tag + "_antes.png")
				now.get_region(box).save_png(tag + "_mouse.png")
		_point(FAR)


func _visit(screen: String, params := {}) -> void:
	if not _only.is_empty() and not screen in _only:
		return
	UIManager.close_all_modals()
	if not screen in UIManager.tabs():
		UIManager.push(screen, params)
	else:
		UIManager.switch_area(screen)
		UIManager.pop_to_root()
	await _frames(6)
	await UIManager.screens_ready()
	var at := UIManager.current()
	await _look(screen)
	# O resto da página, uma altura de tela por vez.
	var pane: ScrollContainer = at.scroll() if is_instance_valid(at) and at.has_method("scroll") else null
	for page in 3:
		if not _live or not is_instance_valid(pane):
			return
		var was := pane.scroll_vertical
		pane.scroll_vertical += int(pane.size.y * 0.85)
		await _frames(2)
		if pane.scroll_vertical == was:
			return
		await _look(screen)


func _run() -> void:
	var role := "presidente"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--papel="):
			role = a.substr(8)
		if a.begins_with("--telas="):
			_only = a.substr(8).split(",")
	AppSettings.reduce_motion = true
	GameManager.delete_save()
	get_tree().root.add_child(load("res://scenes/main.tscn").instantiate())
	await _frames(10)
	await UIManager.screens_ready()
	if role == "menus":
		for s: String in ["menu", "quick_fight", "assistir", "historic", "reign", "arcade", "campaign", "cup", "boxing", "new_career", "mods", "settings"]:
			await _visit(s)
		await _end(role)
		return
	var w: GameWorld
	match role:
		"atleta":
			w = WorldGenerator.generate(8)
			for f: Fighter in w.fighters.values():
				if f.is_pro() and Athlete.eligible(f) and Athlete.begin(w, f):
					break
		"empresario":
			w = Career.new_career("Teste", "TST", "BRA", "Recife", Color.RED, Color.BLUE, 250000, 2027)
			for f: Fighter in w.fighters.values():
				if f.team_id < 0 and f.is_pro() and not f.retired and w.user_fighters().size() < 3:
					f.team_id = w.user_team_id
					f.contract = {"cut": 0.2, "fights": 5}
		_:
			w = Org.new_career("Liga Global de Combate", "LGC", "USA", Color("#B3262E"), Color("#F1F0EC"), Org.START_FUNDS[1], 2027)
	GameManager.start_career(w)
	for k in 6:
		if role == "empresario" and not w.offers.is_empty():
			Matchmaker.accept_offer(w, w.offers[0])
		GameManager.advance_week()
	UIManager.goto("hub")
	await _frames(10)
	for area: String in UIManager.tabs():
		await _visit(area)
	var who: Fighter = null
	for f: Fighter in w.fighters.values():
		if f.is_pro() and not f.retired and f.record_text() != "" and f.last_fight_week > 0:
			who = f
			break
	if who != null:
		await _visit("fighter", {"id": who.id})
	for s: String in ["rankings", "circuito", "highlights", "competicao", "mapa", "inbox", "results", "titles", "secoes", "elencos", "records", "history", "tv_specials"]:
		await _visit(s)
	if role == "presidente":
		for ev: FightEvent in Org.upcoming_events(w).slice(0, 1):
			await _visit("org_event", {"id": ev.id})
			await _visit("venue", {"id": ev.id})
	if role == "empresario":
		await _pieces(w)
	await _end(role)


## As peças que só aparecem em momentos raros da carreira (ingresso, faixa da liga, mapa de capa, foto que abre a ficha).
func _pieces(w: GameWorld) -> void:
	await _visit("competicao", {"series": "ufc"})
	if not _only.is_empty() and not "pecas" in _only:
		return
	var bout: Bout = null
	for b: Bout in w.bouts.values():
		if b.status == "marcada" and w.fighter(b.a) != null and w.fighter(b.b) != null:
			bout = b
			break
	var body := UIKit.vbox(10)
	body.add_child(WorldMap.cover(w, 150.0))
	if bout != null:
		body.add_child(FightTicket.of_bout(w, bout, "Vale o cinturão").open(func(): pass))
		body.add_child(RosterKit.bout_card(w, bout, func(): pass))
	UIManager.show_modal(body)
	await _look("pecas")
	UIManager.close_all_modals()


func _end(role: String) -> void:
	_point(FAR)
	var wait := 0
	while Portraits.pending() > 0 and wait < 600:
		await get_tree().process_frame
		wait += 1
	if GameManager.has_career():
		GameManager.close_career()
	RenderingServer.render_loop_enabled = true
	UIManager.main.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	# Peças montadas por alguma tela e nunca postas nela seguram o tema e viram erro na saída do Godot.
	for id: int in Node.get_orphan_node_ids():
		var lost := instance_from_id(id) as Node
		if lost != null and lost.get_parent() == null:
			lost.free()
	print("[fim] papel %s, %d alvos com o mouse, %d falhas" % [role, _hovered, _bad.size()])
	get_tree().quit(1 if not _bad.is_empty() else 0)
