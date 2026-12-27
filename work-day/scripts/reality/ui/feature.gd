extends Control


const Stage = preload("res://scripts/reality/view/soundstage.gd")
const K = preload("res://scripts/reality/ui/kit.gd")
const DURATION := 8.0
var g: Node
var set3d := Stage.new()
var kind: String
var screen := SubViewport.new()
var elapsed := -1.0
var fixed_time := false
var _waiting := 0.0
var _done: Callable
var _old := {}
var _name := ""
var _info := ""
var _event := ""
var _caption := ""
var _cover := ColorRect.new()
var _band := Control.new()
var _shade := GradientTexture2D.new()


func play(game: Node, type: String, hero: int, other: int, done: Callable) -> void:
	g = game
	kind = type
	_done = done
	var p: RefCounted = g.s.cast[hero]
	_name = p.nome.to_upper()
	_info = "%s   /   %d anos   /   %s, %s" % [p.profissao, p.idade, p.cidade, p.uf]
	_event = {"entrada": "ESTREIA", "lider": "LIDERANÇA", "saida": "DESPEDIDA", "final": "A GRANDE FINAL"}[kind]
	_caption = {"entrada": "DENTRO DA CASA", "lider": "LÍDER DA SEMANA", "saida": "FIM DA DISPUTA",
		"final": "CAMPEÃ" if p.sexo == "f" else "CAMPEÃO"}[kind]
	_old = {"hold": g.hold, "hud": g.hud.visible, "process": g.hud.process_mode,
		"active": g.cam.is_processing(), "blocked": g.cam.blocked, "mask": g.cam.cam.cull_mask, "music": g.audio._mus_id}
	g.hold = true
	g.cam.set_process(false)
	g.cam.blocked = true
	g.cam.cam.cull_mask = 0
	g.hud.hide()
	g.hud.process_mode = PROCESS_MODE_DISABLED
	g.audio.stop_voices()
	if kind == "final": g.audio.prepare(["vitoria"])
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var display := TextureRect.new()
	display.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	add_child(display)
	display.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	screen.own_world_3d = true
	screen.msaa_3d = get_viewport().msaa_3d
	screen.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	screen.audio_listener_enable_3d = false
	add_child(screen)
	_resize()
	resized.connect(_resize)
	screen.add_child(set3d)
	set3d.setup(kind, p, g.s.cast[other] if other >= 0 else null, g.avatars)
	display.texture = screen.get_texture()
	_cover.color = K.DEEP
	add_child(_cover)
	_cover.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(_band)
	_band.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_shade.gradient = Gradient.new()
	_shade.gradient.offsets = PackedFloat32Array([0.0, 0.56, 1.0])
	_shade.gradient.colors = PackedColorArray([Color("040716e8"), Color("040716ce"), Color("04071600")])
	_shade.height = 1
	_shade.width = 512
	_band.draw.connect(_lower_third)
	_band.mouse_filter = MOUSE_FILTER_IGNORE
	var skip := K.button("PULAR   ›", finish, 22)
	add_child(skip)
	skip.set_anchors_preset(PRESET_BOTTOM_RIGHT)
	skip.offset_left = -225
	skip.offset_top = -110
	skip.offset_right = -83
	skip.offset_bottom = -55
	skip.focus_mode = FOCUS_NONE


func _resize() -> void:
	var resolution := Vector2(get_window().size)
	if resolution.y < 1: return
	var scale_3d := minf(1.0, minf(2160.0 / resolution.x, 1215.0 / resolution.y))
	screen.size = Vector2i(resolution * scale_3d)


func _process(dt: float) -> void:
	if is_queued_for_deletion(): return
	if elapsed < 0.0:
		_waiting += dt
		if not set3d.warm():
			if _waiting > 20.0: finish()
			return
		elapsed = 0.0
		g.audio.broadcast(kind)
	else:
		elapsed += dt
		if not fixed_time and g.audio._intro.playing:
			elapsed = maxf(elapsed, g.audio._intro.get_playback_position() - AudioServer.get_output_latency())
	if elapsed + 0.00001 >= DURATION:
		finish()
		return
	set3d.shoot(elapsed, minf(dt, 0.1))
	_cover.modulate.a = 1.0 - smoothstep(0.0, 0.4, elapsed) + smoothstep(7.64, DURATION, elapsed)
	_band.queue_redraw()


func _type(font: Font, px: int, ink: Color, at: Vector2, words: String, width: float) -> void:
	var length := font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var fs := mini(px, floori(px * width / maxf(1.0, length)))
	_band.draw_string(font, at + Vector2(1, 3), words, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.004, 0.01, 0.03, 0.8))
	_band.draw_string(font, at, words, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, ink)


func _lower_third() -> void:
	if is_queued_for_deletion(): return
	var w := size.x
	var h := size.y
	var c := set3d.accent
	var t := maxf(elapsed, 0.0)
	var inset := 0.054 * w
	_band.draw_rect(Rect2(0, 0, w, 0.043 * h), Color("05070e"))
	_band.draw_rect(Rect2(0, 0.957 * h, w, 0.043 * h), Color("05070e"))
	_band.draw_rect(Rect2(0, 0.957 * h, w * t / DURATION, 4), c)
	_type(K.TITLE, 34, K.WHITE, Vector2(inset, 0.035 * h), g.programa.to_upper(), w * 0.31)
	var mark := "DIA %02d   /   %s" % [g.s.day(), _event]
	var n := K.MONO.get_string_size(mark, HORIZONTAL_ALIGNMENT_LEFT, -1, 23).x
	_type(K.MONO, 23, K.WHITE, Vector2(w - inset - n, 0.031 * h), mark, n + 2)
	if elapsed < 0:
		_type(K.TITLE, 98, c, Vector2(inset, 0.59 * h), _event, w * 0.86)
		return
	if t < 2.0: return
	var alpha := smoothstep(2.02, 2.45, t) * (1.0 - smoothstep(5.05, 5.22, t))
	if alpha <= 0: return
	var x := inset - 0.56 * w * (1.0 - alpha)
	var y := h * 0.765
	_band.draw_texture_rect(_shade, Rect2(x - inset, y - 167, w * 0.56, 260), false, Color(1, 1, 1, alpha))
	_band.draw_rect(Rect2(x, y - 127, 86, 7), c)
	_type(K.HEAD, 32, c, Vector2(x + 107, y - 112), _caption, w * 0.31)
	_type(K.TITLE, 103, K.WHITE, Vector2(x, y), _name, w * 0.41)
	_type(K.BODY, 29, K.WHITE, Vector2(x, y + 53), _info, w * 0.44)


func _input(event: InputEvent) -> void:
	if is_queued_for_deletion(): return
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("ui_accept") or (event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_SPACE):
		get_viewport().set_input_as_handled()
		finish()


func finish() -> void:
	if is_queued_for_deletion(): return
	queue_free()
	if elapsed >= 0.0: g.audio.end_broadcast("vitoria" if kind == "final" else _old.music)
	g.hud.process_mode = _old.process
	g.hud.visible = _old.hud
	g.cam.cam.cull_mask = _old.mask
	g.cam.blocked = _old.blocked
	g.cam.set_process(_old.active)
	g.hold = _old.hold
	g.replay = null
	if _done.is_valid(): _done.call()
