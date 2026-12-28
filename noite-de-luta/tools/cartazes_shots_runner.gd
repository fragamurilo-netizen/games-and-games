extends Node
## Cartazes das próximas noites lado a lado (4.21.0).
## XDG_DATA_HOME=$(mktemp -d) godot --resolution 1240x1500 --script res://tools/design_shots.gd -- --runner=cartazes_shots_runner --out=DIR
## Confere também que a arte é sempre a mesma para a mesma noite, que noites seguidas da casa não
## repetem a ideia e que montar cartaz não gasta sorteio da carreira.

const NightArt := preload("res://scripts/ui/night_art/night_art.gd")
const NightPoster := preload("res://scripts/ui/night_art/night_poster.gd")
const FeaturedArt := preload("res://scripts/ui/components/featured_event_art.gd")
const NightFigure := preload("res://scripts/ui/night_art/night_figure.gd")
var out_dir := "user://cartazes"
var fails := 0
## --page=N desenha só uma folha.
var only := -1


func _check(ok: bool, text: String) -> void:
	if not ok:
		push_error(text)
		fails += 1


func _ready() -> void:
	for i in 5:
		await get_tree().process_frame
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--page="):
			only = int(a.substr(7))
	AppSettings.real_ufc = true
	RealWorld.pending = true
	var w := Org.new_career("UFC", "UFC", "USA", Color.RED, Color.BLACK, 50000000., 2027, "Las Vegas", "UFC APEX", true)
	Tutorial.skip(w)
	GameManager.world = w
	RealWorld.sync(w)
	var state := w.rng.state
	var picks: Array = []
	var last := {}
	var ideas := {}
	var all: Array = w.events.values() if w.events is Dictionary else w.events
	all = all.filter(func(e: FightEvent) -> bool: return not e.done and not e.bouts.is_empty())
	all.sort_custom(func(a: FightEvent, b: FightEvent) -> bool: return a.week < b.week if a.week != b.week else a.id < b.id)
	for ev: FightEvent in all:
		var bout: Bout = Card.bouts(w, ev).back()
		var p := NightArt.of(w, ev, bout)
		_check(p == NightArt.of(w, ev, bout), "A arte mudou entre duas leituras: " + ev.name)
		ideas[p.concept] = int(ideas.get(p.concept, 0)) + 1
		var house := Promotions.org_key(w, ev)
		if last.has(house) and int(last[house][0]) == ev.week - 1 and last[house][2] == p.belt and last[house][3] == (p.feud or p.again):
			_check(int(last[house][1]) != int(p.concept), "Duas noites seguidas com a mesma ideia em " + house)
		last[house] = [ev.week, p.concept, p.belt, p.feud or p.again]
		picks.append([ev, bout])
	print("noites ", picks.size(), " ideias ", ideas)
	_check(w.rng.state == state, "O cartaz gastou sorteio da carreira")
	if DisplayServer.get_name() == "headless":
		get_tree().quit(1 if fails else 0)
		return
	# Uma noite de cada composição.
	var by := {}
	for it: Array in picks:
		var c := int(NightArt.of(w, it[0], it[1]).layout)
		if not by.has(c):
			by[c] = it
	print("composições ", by.keys())
	for page in 3:
		if only >= 0 and page != only:
			continue
		var layer := CanvasLayer.new()
		layer.layer = 90
		add_child(layer)
		var room := Vector2(get_viewport().get_visible_rect().size)
		var bg := ColorRect.new()
		bg.color = Color("#101216")
		bg.size = room
		layer.add_child(bg)
		var grid := GridContainer.new()
		grid.columns = 4 if page < 2 else 3
		layer.add_child(grid)
		for i in (4 if page < 2 else 9):
			var it: Array = by.values()[(page * 4 + i) % by.size()] if page < 2 else picks[i * 4 % picks.size()]
			if page < 2:
				grid.add_child(NightPoster.make(w, it[0], room.x / 4.0 - 6.0))
			else:
				var hold := NightHero.stage(w, it[0], it[1], int(room.y / 3.0) - 8, null, true)
				FeaturedArt.opening_background(hold, w, it[0], it[1])
				hold.custom_minimum_size.x = room.x / 3.0 - 6
				grid.add_child(hold)
		for i in 900:
			await get_tree().process_frame
			if i > 40 and Portraits.pending() == 0 and not NightFigure.pending():
				break
		for i in 5:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(out_dir.path_join("cartazes_%d.png" % page))
		layer.queue_free()
	get_tree().quit(1 if fails else 0)
