extends Node
## Filma a promoção que roda sozinha (coletiva, pesagem, encarada, contratos do Contender Series) na tela de verdade.
## godot --script res://tools/design_shots.gd -- --runner=promo_filme_runner --out=DIR --cena=contratos [--w=1280 --h=720]
##   [--de=0 --ate=60 --cada=1.0] [--parte=i/n] [--mundo=ARQ] [--semente=7] [--luta=0] [--toca=12,15] [--qualidade=2]
## `--mundo` guarda a carreira pronta (em agosto, com uma noite do Contender Series já lutada) e aproveita na próxima vez.
## Mede também, a cada quadro, quem atravessa quem e quem desliza: `--mede` imprime sem salvar imagem.

var out_dir := "user://promo"


func arg(k: String, d: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % k):
			return a.substr(k.length() + 3)
	return d


func _career() -> GameWorld:
	var path := arg("mundo", "")
	if path != "" and FileAccess.file_exists(path):
		return GameWorld.from_dict(JSON.parse_string(FileAccess.get_file_as_string(path)))
	RealWorld.pending = true
	var w := Career.new_career("T", "T", "BRA", "Recife", Color.RED, Color.WHITE, 250000.0, int(arg("semente", "7")))
	Rankings.rebuild(w)
	for i in 60:
		if _contender(w) != null:
			break
		Career.advance_week(w, true)
	if path != "":
		var out := FileAccess.open(path, FileAccess.WRITE)
		out.store_string(JSON.stringify(w.to_dict()))
		out.close()
	return w


func _contender(w: GameWorld) -> FightEvent:
	for ev: FightEvent in w.events.values():
		if ev.kind == "dwcs" and ContenderSeries.fechada(w, ev) and not ContenderSeries.order(w, ev).is_empty():
			return ev
	return null


## A luta da semana que mais rende: a principal do evento de topo mais próximo ainda não lutado (ou a `--luta`).
func _next_bout(w: GameWorld) -> Bout:
	var best: Bout
	var top := 999.0
	for ev: FightEvent in w.events.values():
		if ev.done or ev.week < w.week or ev.kind == "dwcs":
			continue
		for bid: int in ev.bouts:
			var b := w.bout(bid)
			if b == null or b.status != "marcada" or w.fighter(b.a) == null or w.fighter(b.b) == null:
				continue
			var score := float(ev.week - w.week) * 2.0 + ev.tier * -10.0 - (6.0 if b.main_event else 0.0) - (4.0 if b.title else 0.0)
			if score < top:
				top = score
				best = b
	return best


func _ready() -> void:
	OS.low_processor_usage_mode = false
	AppSettings.fight_quality = int(arg("qualidade", "2"))
	var out := out_dir
	DirAccess.make_dir_recursive_absolute(out)
	var size := Vector2i(int(arg("w", "1280")), int(arg("h", "720")))
	get_window().size = size
	RenderingServer.render_loop_enabled = false
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	for i in 6:
		await get_tree().process_frame
	await UIManager.screens_ready()
	print("menu pronto em %d ms" % Time.get_ticks_msec())
	var w := _career()
	print("mundo pronto em %d ms" % Time.get_ticks_msec())
	GameManager.world = w
	var kind := arg("cena", "contratos")
	var b: Bout
	var ev: FightEvent
	if kind == "contratos":
		ev = _contender(w)
		if ev == null:
			print("FALHA sem noite do Contender Series")
			get_tree().quit(1)
			return
		b = w.bout(int(ev.bouts[0]))
	else:
		b = _next_bout(w)
		ev = w.event(b.event_id)
		if kind == "pesagem":
			Career.weigh_in(w, b)
	print("%s: %s, %s x %s" % [kind, ev.name, w.fighter(b.a).display_name(), w.fighter(b.b).display_name()])
	for i in 3:
		await get_tree().process_frame
	RenderingServer.render_loop_enabled = false
	UIManager.push("film", {"event": ev.id, "bout": b.id, "kind": kind})
	await get_tree().process_frame
	var screen := UIManager.current()
	if screen == null or not "_jobs" in screen:
		print("FALHA a tela não abriu")
		get_tree().quit(1)
		return
	screen.set_process(false)
	var from := float(arg("de", "0"))
	var to := float(arg("ate", "90"))
	var every := float(arg("cada", "1.0"))
	var part := arg("parte", "0/1").split("/")
	var taps := Array(arg("toca", "").split(",", false)).map(func(x: String) -> float: return float(x))
	var t := 0.0
	var due := from
	var n := 0
	var dt := 1.0 / 60.0
	while t < to and is_instance_valid(screen) and UIManager.current() == screen:
		screen._process(dt)
		if screen._view != null:
			screen._view.set_process(false)
			if screen._jobs.is_empty():
				screen._view._process(dt)
		if not screen._jobs.is_empty():
			# Sem desenhar, as peças entram uma por volta; o relógio do filme começa com a cena pronta.
			await get_tree().process_frame
			continue
		t += dt
		if not taps.is_empty() and t >= float(taps[0]):
			taps.pop_front()
			screen._act._tap()
		if t + 0.0001 < due:
			continue
		due += every
		n += 1
		if n % int(part[1]) != int(part[0]):
			continue
		if DisplayServer.get_name() == "headless":
			continue
		RenderingServer.render_loop_enabled = true
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%05d.png" % [out, n])
		RenderingServer.render_loop_enabled = false
	print("FIM em %.1f s de cena, saiu=%s" % [t, not is_instance_valid(screen) or UIManager.current() != screen])
	get_tree().quit()
