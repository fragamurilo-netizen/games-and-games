extends Control

const K = preload("res://scripts/reality/ui/kit.gd")
var g: Node
var cast: Array
var lines: Array
var title: Label
var caption: Label
var progress: ProgressBar
var line := -1
var seconds := 0.0
var remaining := 0.0
var duration := 0.0
var previous := ""
var old_mode := 0
var old_wet := 0.0
var paused := false
var interview := false
var mood := ""
var playlist: Array = []
var scene_index := 0
var top: HBoxContainer


func play(game: Node, ev: Dictionary, rest: Array = []) -> void:
	playlist = [ev] + rest
	g = game
	previous = g.hud.panels.open_id
	g.hud.panels.close()
	g.hud.hide()
	g.hud.process_mode = PROCESS_MODE_DISABLED
	g.cam.set_process(false)
	g.cam.blocked = true
	old_mode = g.cam.mode
	old_wet = g.house.surface_wetness()
	g.house.set_cutaway(false)
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	top = K.hbox(18)
	top.position = Vector2(55, 46)
	add_child(top)
	var box := PanelContainer.new()
	add_child(box)
	box.add_theme_stylebox_override("panel", K.box(Color(K.NIGHT, 0.95), 14, 1, K.LINE, 18))
	box.set_anchors_and_offsets_preset(PRESET_CENTER_BOTTOM)
	box.grow_vertical = GROW_DIRECTION_BEGIN
	box.offset_left = -570
	box.offset_right = 570
	box.offset_bottom = -56
	var stack := K.vbox(8)
	box.add_child(stack)
	var row := K.hbox(10)
	stack.add_child(row)
	title = K.label("", 25, K.CYAN, K.TITLE)
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(title)
	row.add_child(K.button("Anterior", func() -> void: seek(maxi(0, line - 1)), 18))
	var button := K.button("Pausar", func() -> void:
		paused = not paused
		if paused: g.audio.stop_voices()
		else: seek(line), 18)
	button.pressed.connect(func() -> void: button.text = "Continuar" if paused else "Pausar")
	row.add_child(button)
	row.add_child(K.button("Próxima", func() -> void: seek(line + 1), 18))
	if playlist.size() > 1:
		row.add_child(K.button("Pular cena", next_scene, 18, K.CYAN))
	row.add_child(K.button("Encerrar", finish, 18, K.PINK))
	caption = K.label("", 27, K.WHITE, K.BODY, true)
	stack.add_child(caption)
	progress = K.bar(0, K.CYAN, 1080, 6)
	stack.add_child(progress)
	_stage()


func next_scene() -> void:
	scene_index += 1
	if scene_index >= playlist.size():
		finish()
		return
	_stage()


func _stage() -> void:
	var ev: Dictionary = playlist[scene_index]
	seconds = 0.0
	K.clear(top)
	top.add_child(K.tag("REPRISE" if playlist.size() == 1 else "CENA %02d / %02d" % [scene_index + 1, playlist.size()], K.PINK, 24))
	top.add_child(K.tag("DIA %02d    %s    /    %s" % [ev["dia"], K.clock(fmod(float(ev["abs"]), 1440.0)), g.s.space.room_name(ev["sala"]).to_upper()], K.NIGHT, 23))
	g.house.jump_weather(g.s.weather_at(ev.abs))
	g.house.set_daylight(fmod(float(ev["abs"]), 1440.0) / 60.0)
	g.audio.stop_voices()
	lines = []
	interview = ev["tipo"] == "confessionario"
	mood = ev.d.get("clima", "")
	if interview:
		var chair: Dictionary = g.s.space.by_tag["confessar"][0]
		var id: int = ev["quem"][0]
		cast = [{"id": id, "yaw": chair["yaw"], "pos": chair["pos"], "slot": chair["i"], "emotion": ev["d"].get("emotion", "neutro"), "outfit": "casual"}]
		for text: String in ev["d"]["txt"]: lines.append({"id": id, "txt": text})
		if ev.d.has("repregunta"): lines[-1]["question"] = ev.d.repregunta
		g.house.set_event_light("confessionario")
	else:
		g.house.set_event_light("normal")
		cast = ev["d"]["palco"]
		lines = ev["d"]["trecho"]
	for a: Node in g.avatars.values(): a.visible = false
	for p: Dictionary in cast:
		g.avatars[p["id"]].set_outfit(p["outfit"])
	seek(0)


func seek(index: int) -> void:
	if index >= lines.size():
		next_scene()
		return
	line = index
	var current: Dictionary = lines[line]
	var p: RefCounted = g.s.cast[current["id"]]
	title.text = p.apelido.to_upper()
	caption.text = ("“%s”\n" % current.question if current.has("question") else "") + current["txt"]
	duration = clampf(1.5 + caption.text.length() / 15.0, 2.5, 9.0)
	remaining = duration
	g.audio.stop_voices()
	if not paused: g.audio.say(current.txt, p.voz, _person(p.id)["emotion"])


func _person(id: int) -> Dictionary:
	for p: Dictionary in cast:
		if p["id"] == id: return p
	return cast[0]


func _process(dt: float) -> void:
	if line < 0 or is_queued_for_deletion(): return
	if paused: dt = 0.0
	remaining -= dt
	if remaining <= 0:
		seek(line + 1)
		if is_queued_for_deletion(): return
	progress.value = progress.max_value * (line + 1.0 - remaining / duration) / lines.size()
	var speaker: int = lines[line]["id"]
	var focus := _person(speaker)
	var other: Dictionary = cast[0] if focus != cast[0] else cast[-1]
	var mid: Vector3 = focus["pos"]
	for p: Dictionary in cast:
		var av: Node3D = g.avatars[p["id"]]
		var slot: Dictionary = g.s.space.slots[p["slot"]] if p["slot"] >= 0 else {}
		var seated: bool = slot.get("tag", "") in ["sentar", "comer", "confessar", "jogo"]
		var speaking: bool = speaker == p["id"]
		var to: Vector3 = other["pos"] if speaking else mid
		var pose := ("sentado_falando" if speaking else "sentado") if seated else ("conversar" if speaking else "ouvir")
		if mood == "tensao" and speaking and not seated: pose = "discutir"
		av.tick({"clima": mood, "pos": p["pos"], "yaw": p["yaw"], "pose": pose, "seat": slot.get("seat", 0.46) if seated else -1.0,
			"talking": speaking, "words": lines[line].txt, "phrase_t": 1.0 - remaining / duration, "emotion": p["emotion"], "emo_w": 0.68, "visible": true, "warp": seconds == 0.0,
			"look_at": Vector3.INF if interview else to + Vector3.UP * 1.45}, dt, dt)
	seconds += dt
	var eye: Vector3 = g.avatars[speaker].head_pos()
	var front := Vector3(sin(focus["yaw"]), 0, cos(focus["yaw"]))
	var angle := 0.04 if interview else (0.67 if speaker == cast[0]["id"] else -0.67)
	var distance := 1.4 + remaining / duration * 0.16
	var partner: Vector3 = Vector3.INF if interview else g.avatars[other["id"]].head_pos()
	g.cam.frame_replay(eye, front, angle, distance, partner)


func _unhandled_key_input(e: InputEvent) -> void:
	if e.is_action_pressed("ui_cancel"): finish()


func finish() -> void:
	if is_queued_for_deletion(): return
	g.audio.stop_voices()
	g.house.jump_weather(g.s.weather(), old_wet)
	g.house.set_daylight(g.s.minute() / 60.0)
	g.house.set_event_light("normal")
	for id: int in g.avatars:
		var a: Node3D = g.avatars[id]
		a.tick({"visible": false}, 0.0, 0.0)
		if g.s.cast[id].in_house(): a.set_outfit(g.s.cast[id].outfit)
	g.cam.set_mode(old_mode)
	g.cam.set_process(true)
	g.hud.process_mode = PROCESS_MODE_INHERIT
	g.hud.show()
	g.replay = null
	if previous != "": g.hud.panels.show_panel(previous)
	queue_free()
