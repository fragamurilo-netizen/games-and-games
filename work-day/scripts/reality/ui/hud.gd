extends Control
## A tela da transmissão: relógio, nome da câmera, elenco, legendas, avisos, atalhos e janelas.

const Kit = preload("res://scripts/reality/ui/kit.gd")
const Panels = preload("res://scripts/reality/ui/panels.gd")
const CeremonyView = preload("res://scripts/reality/ui/ceremony_view.gd")
const PlayerUi = preload("res://scripts/reality/ui/player_ui.gd")
const Desempenho = preload("res://scripts/reality/ui/desempenho.gd")
const Defs = preload("res://scripts/reality/sim/defs.gd")
const SKIPS := [["evento", "Próximo acontecimento"], ["prova", "Próxima prova"], ["festa", "Próxima festa"], ["votacao", "Próximo paredão"], ["eliminacao", "Próxima eliminação"], ["manha", "Até de manhã"], ["final", "Até a final"]]

var g: Node
var s: RefCounted
var panels: Control
var cer: Control
var me: Control
var _clock: Label
var _day: Label
var _cam: Label
var _next: Label
var _status: Label
var _speed: Array = []
var _strip: HBoxContainer
var _cards: Dictionary = {}
var _subs: VBoxContainer
var _sub_name: Label
var _sub_txt: Label
var _sub_face: PanelContainer
var _sub_box: PanelContainer
var _topic: Label
var _toasts: VBoxContainer
var _skip_box: PanelContainer
var _live: Control
var _cams: HBoxContainer
var _tools: HBoxContainer
var _t := 0.0
var _q: Array = []
var _last_toast := 0.0
var _cur_line := {}
var _faces: Dictionary = {}
var _dark: ColorRect
var _extra: Array = []                # some durante as apresentações
var _vigia: Control                  # acabamento da câmera de canto
var _strap: PanelContainer           # letreiro de quem está no confessionário
var _strap_of := -1
var _fest: Control                   # abertura da festa, passa sozinha


func setup(game: Node) -> void:
	g = game
	s = g.s
	mouse_filter = MOUSE_FILTER_IGNORE
	_dark = ColorRect.new()
	_dark.color = Color(Kit.DEEP, 0.96)
	_dark.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_dark.mouse_filter = MOUSE_FILTER_IGNORE
	_dark.visible = false
	var dl := Kit.label("", 40, Kit.SOFT, Kit.TITLE)
	dl.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	dl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_dark.add_child(dl)
	add_child(_dark)
	_tv()
	_top()
	_people()
	_subtitles()
	_toast_box()
	_toolbar()
	panels = Panels.new()
	panels.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(panels)
	panels.setup(self)
	if s.player >= 0:
		me = PlayerUi.new()
		me.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		add_child(me)
		me.setup(self)
	cer = CeremonyView.new()
	cer.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(cer)
	cer.setup(self)
	var perf := Desempenho.new()           # F3 mostra o medidor, F9 testa os níveis gráficos
	perf.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(perf)
	perf.setup(g)
	g.cam.shot_changed.connect(func(n: String) -> void: _cam.text = n.to_upper())
	_cam.text = g.cam.label.to_upper()


func _tv() -> void:
	_vigia = ColorRect.new()
	var m := ShaderMaterial.new()
	m.shader = preload("res://assets/shaders/reality_tv_vigia.gdshader")
	_vigia.material = m
	_vigia.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_vigia.mouse_filter = MOUSE_FILTER_IGNORE
	_vigia.visible = false
	add_child(_vigia)
	_strap = PanelContainer.new()
	var st := Kit.box(Color(Kit.NIGHT, 0.92), 4, 0, Kit.PINK, 16)
	st.border_width_left = 8
	_strap.add_theme_stylebox_override("panel", st)
	_strap.set_anchors_preset(PRESET_BOTTOM_LEFT)
	_strap.grow_vertical = GROW_DIRECTION_BEGIN
	_strap.offset_left = 24
	_strap.offset_bottom = -84
	_strap.mouse_filter = MOUSE_FILTER_IGNORE
	_strap.visible = false
	add_child(_strap)


func _confessional() -> void:
	## Quem fala sozinho para a câmera ganha nome na tela.
	var who := -1
	if not secret() and not cer.visible and g.skip_to < 0.0 and g.cam.mode in [0, 2]:
		var q: int = g.cam.subject
		if q >= 0 and s.cast[q].in_house() and str(s.cast[q].act.get("id", "")) == "confessionario" and s._trip_left(s.cast[q]) <= 0.0:
			who = q
	if who == _strap_of:
		return
	_strap_of = who
	_strap.visible = who >= 0
	if who < 0:
		return
	Kit.clear(_strap)
	var p: RefCounted = s.cast[who]
	var v := Kit.vbox(0)
	v.add_child(Kit.label("CONFESSIONÁRIO, DIA %d" % s.day(), 19, Kit.PINK, Kit.HEAD))
	v.add_child(Kit.label(p.apelido.to_upper(), 46, Kit.WHITE, Kit.TITLE))
	v.add_child(Kit.label("%d anos, %s" % [p.idade, p.profissao], 20, Kit.SOFT, Kit.HEAD))
	_strap.add_child(v)
	_strap.set_anchors_and_offsets_preset(PRESET_BOTTOM_LEFT, PRESET_MODE_MINSIZE)
	_strap.position += Vector2(24, -84)
	_strap.modulate.a = 0.0
	_strap.create_tween().tween_property(_strap, "modulate:a", 1.0, 0.35)


func close_opening() -> void:
	if _fest == null:
		return
	_fest.queue_free()
	_fest = null
	if not cer.visible:
		g.cam.end_show()


func party_opening(d: Dictionary) -> void:
	## A festa abre com o nome dela na tela e a câmera na pista. O jogo não para; um clique dispensa.
	if g.skip_to > 0.0 or g.speed > 2 or cer.visible:
		notice("FESTA: " + str(d["nome"]).to_upper(), Kit.PINK)
		return
	close_opening()
	_fest = Button.new()
	_fest.flat = true
	_fest.focus_mode = FOCUS_NONE
	for k: String in ["normal", "hover", "pressed"]:
		_fest.add_theme_stylebox_override(k, StyleBoxEmpty.new())
	_fest.set_anchors_preset(PRESET_CENTER_BOTTOM)
	_fest.grow_horizontal = GROW_DIRECTION_BOTH
	_fest.grow_vertical = GROW_DIRECTION_BEGIN
	_fest.custom_minimum_size = Vector2(1100, 200)
	_fest.offset_bottom = -170
	_fest.pressed.connect(close_opening)
	var v := Kit.vbox(2)
	v.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.mouse_filter = MOUSE_FILTER_IGNORE
	var tg := Kit.tag("HOJE TEM FESTA", Kit.PINK, 26)
	tg.size_flags_horizontal = SIZE_SHRINK_CENTER
	v.add_child(tg)
	var l := Kit.label(str(d["nome"]).to_upper(), 104, Kit.WHITE, Kit.TITLE)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_constant_override("outline_size", 18)
	l.add_theme_color_override("font_outline_color", Color(Kit.PINK, 0.7))
	v.add_child(l)
	_fest.add_child(v)
	add_child(_fest)
	if s.player < 0 and g.cam.mode == 0:
		g.cam.show_place("F")        # a pista acesa, enquanto o povo ainda se arruma
	_fest.modulate.a = 0.0
	var tw := _fest.create_tween()
	tw.tween_property(_fest, "modulate:a", 1.0, 0.4)
	tw.tween_interval(4.6)
	tw.tween_property(_fest, "modulate:a", 0.0, 0.5)
	tw.tween_callback(close_opening)


func secret() -> bool:
	return s.confined()


func face(i: int, size := 72, ring := Kit.LINE) -> PanelContainer:
	var f := Kit.face(g.faces.get(i), size, ring)
	if not g.faces.has(i):
		var initials: String = s.cast[i].apelido.left(1)
		var surname := str(s.cast[i].nome).get_slice(" ", 1)
		if surname != "" and size >= 48: initials += surname.left(1)
		var letter := Kit.label(initials.to_upper(), maxi(12, int(size * 0.39)), Kit.SOFT, Kit.TITLE)
		letter.name = "iniciais"
		letter.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		letter.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		letter.mouse_filter = MOUSE_FILTER_IGNORE
		f.add_child(letter)
		if not _faces.has(i):
			_faces[i] = []
		_faces[i].append(weakref(f))
	return f


func face_ready(i: int) -> void:
	for w: WeakRef in _faces.get(i, []):
		if w.get_ref() != null:
			Kit.set_face(w.get_ref(), g.faces[i])
	_faces.erase(i)


# ------------------------------------------------------------------ montagem

func _top() -> void:
	var bar := Kit.hbox(10)
	bar.position = Vector2(24, 18)
	bar.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(bar)
	_live = Kit.tag("● AO VIVO", Kit.RED, 20)
	bar.add_child(_live)
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", Kit.slab(Color(Kit.NIGHT, 0.88), 16, 3))
	var h := Kit.hbox(14)
	_day = Kit.label("DIA 1", 24, Kit.GOLD, Kit.TITLE)
	_clock = Kit.label("09:00", 24, Kit.WHITE, Kit.MONO)
	h.add_child(_day)
	h.add_child(_clock)
	box.add_child(h)
	bar.add_child(box)
	var cb := PanelContainer.new()
	cb.add_theme_stylebox_override("panel", Kit.slab(Color(Kit.PINK, 0.92), 14, 3))
	_cam = Kit.label("", 20, Kit.WHITE, Kit.HEAD)
	cb.add_child(_cam)
	bar.add_child(cb)
	var row := Kit.hbox(6)
	row.position = Vector2(24, 62)
	add_child(row)
	_extra.append(row)
	var names := ["❚❚", "▶", "▶▶", "▶▶▶", "TURBO"]
	for i in names.size():
		var b := Kit.button(names[i], func() -> void: set_speed(i), 16)
		b.custom_minimum_size = Vector2(46, 32)
		b.tooltip_text = ["Pausar (espaço)", "Tempo normal (1)", "Rápido (2)", "Muito rápido (3)", "Turbo (4)"][i]
		row.add_child(b)
		_speed.append(b)
	var sk := MenuButton.new()
	sk.text = "AVANÇAR ATÉ ▾"
	sk.flat = false
	sk.focus_mode = FOCUS_NONE
	sk.add_theme_font_override("font", Kit.HEAD)
	sk.add_theme_font_size_override("font_size", 17)
	for k in ["normal", "hover", "pressed"]:
		sk.add_theme_stylebox_override(k, Kit.box(Kit.PANEL2, 10, 2 if k == "hover" else 0, Kit.CYAN, 8))
	for i in SKIPS.size():
		sk.get_popup().add_item(SKIPS[i][1], i)
	sk.get_popup().add_theme_font_size_override("font_size", 19)
	sk.get_popup().id_pressed.connect(func(i: int) -> void: g.skip(SKIPS[i][0]))
	row.add_child(sk)
	var st := Kit.vbox(4)
	st.position = Vector2(26, 104)
	st.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(st)
	_next = Kit.label("", 18, Kit.CYAN, Kit.HEAD)
	_status = Kit.label("", 18, Kit.SOFT, Kit.HEAD)
	st.add_child(_next)
	st.add_child(_status)
	for l: Label in [_next, _status]:
		l.add_theme_constant_override("outline_size", 6)
		l.add_theme_color_override("font_outline_color", Color(Kit.DEEP, 0.85))


func _people() -> void:
	## Elenco no alto à direita: rosto, líder, escudo, paredão, humor.
	var sc := MarginContainer.new()
	sc.set_anchors_preset(PRESET_TOP_RIGHT)
	sc.grow_horizontal = GROW_DIRECTION_BEGIN
	sc.add_theme_constant_override("margin_right", 20)
	sc.add_theme_constant_override("margin_top", 14)
	sc.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(sc)
	_strip = HBoxContainer.new()
	_extra.append(_strip)
	_strip.add_theme_constant_override("separation", 3)
	sc.add_child(_strip)
	var sz: int = clampi(int(1040.0 / s.cast.size()) - 3, 34, 58)
	for p: RefCounted in s.cast:
		var b := Button.new()
		b.focus_mode = FOCUS_NONE
		b.custom_minimum_size = Vector2(sz, sz + 16)
		for k in ["normal", "hover", "pressed", "focus"]:
			b.add_theme_stylebox_override(k, StyleBoxEmpty.new())
		b.tooltip_text = p.nome
		b.pressed.connect(func() -> void: panels.person(p.id))
		var f := face(p.id, sz)
		b.add_child(f)
		var tg := Kit.label("", 13, Kit.NIGHT, Kit.HEAD)
		tg.position = Vector2(0, sz - 4)
		tg.size = Vector2(sz, 18)
		tg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.add_child(tg)
		_strip.add_child(b)
		_cards[p.id] = {"b": b, "f": f, "t": tg, "k": ""}


func _subtitles() -> void:
	_sub_box = PanelContainer.new()
	_sub_box.set_anchors_preset(PRESET_CENTER_BOTTOM)
	_sub_box.grow_horizontal = GROW_DIRECTION_BOTH
	_sub_box.grow_vertical = GROW_DIRECTION_BEGIN
	_sub_box.offset_bottom = -84
	var st := Kit.box(Color(Kit.DEEP, 0.86), 16, 0, Kit.LINE, 12)
	st.border_width_left = 6
	st.border_color = Kit.PINK
	_sub_box.add_theme_stylebox_override("panel", st)
	_sub_box.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_sub_box)
	var h := Kit.hbox(14)
	h.mouse_filter = MOUSE_FILTER_IGNORE
	_sub_box.add_child(h)
	_sub_face = Kit.face(null, 74, Kit.PINK)
	h.add_child(_sub_face)
	var v := Kit.vbox(2)
	v.custom_minimum_size = Vector2(620, 0)
	v.mouse_filter = MOUSE_FILTER_IGNORE
	h.add_child(v)
	var top := Kit.hbox(10)
	_sub_name = Kit.label("", 22, Kit.GOLD, Kit.TITLE)
	_topic = Kit.label("", 16, Kit.SOFT, Kit.HEAD)
	_topic.size_flags_vertical = SIZE_SHRINK_END
	top.add_child(_sub_name)
	top.add_child(_topic)
	v.add_child(top)
	_sub_txt = Kit.label("", 25, Kit.WHITE, Kit.BODY, true)
	_sub_txt.custom_minimum_size = Vector2(620, 0)
	v.add_child(_sub_txt)
	_sub_box.visible = false


func _toast_box() -> void:
	_toasts = Kit.vbox(8)
	_toasts.position = Vector2(24, 168)
	_toasts.custom_minimum_size = Vector2(380, 0)
	_toasts.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_toasts)
	_extra.append(_toasts)
	_skip_box = PanelContainer.new()
	_skip_box.set_anchors_preset(PRESET_CENTER)
	_skip_box.grow_horizontal = GROW_DIRECTION_BOTH
	_skip_box.add_theme_stylebox_override("panel", Kit.slab(Color(Kit.PINK, 0.95), 30, 10))
	var h := Kit.hbox(18)
	h.add_child(Kit.label("▶▶ AVANÇANDO", 34, Kit.WHITE, Kit.TITLE))
	h.add_child(Kit.button("Parar", func() -> void: g.stop_skip(), 20, Kit.NIGHT))
	_skip_box.add_child(h)
	_skip_box.visible = false
	add_child(_skip_box)


func _toolbar() -> void:
	_tools = Kit.hbox(4)
	_tools.set_anchors_preset(PRESET_BOTTOM_RIGHT)
	_tools.grow_horizontal = GROW_DIRECTION_BEGIN
	_tools.grow_vertical = GROW_DIRECTION_BEGIN
	_tools.offset_right = -20
	_tools.offset_bottom = -16
	add_child(_tools)
	_extra.append(_tools)
	var l := [["cameras", "Câmeras"], ["casa", "Casa"], ["historias", "Histórias"], ["relacoes", "Relações"], ["votos", "Votos"], ["publico", "Público"], ["redes", "Redes"], ["numeros", "Números"]]
	if g.mode in ["diretor", "sandbox"] and not s.finished:
		l.append(["producao", "Produção"])
	l.append(["calendario", "Agenda"])
	l.append(["menu", "Menu"])
	for x: Array in l:
		var b := Kit.button(x[1], func() -> void: panels.toggle(x[0]), 18, Kit.PINK if x[0] == "producao" else Color(0, 0, 0, 0))
		b.icon = Kit.Symbols.icon(x[0], 19)
		b.tooltip_text = x[1]
		b.set_meta("id", x[0])
		_tools.add_child(b)
	camera_controls()


func camera_controls() -> void:
	if _cams != null: _cams.queue_free()
	var cams := Kit.hbox(6)
	_cams = cams
	cams.set_anchors_preset(PRESET_BOTTOM_LEFT)
	cams.grow_vertical = GROW_DIRECTION_BEGIN
	cams.offset_left = 24
	cams.offset_bottom = -16
	add_child(cams)
	_extra.append(cams)
	var modes := [["Diretor", 0], ["Cima", 3], ["Livre", 4]] if not secret() else [["3ª pessoa", 5], ["1ª pessoa", 6], ["Cima", 3]]
	for m: Array in modes:
		cams.add_child(Kit.button(m[0], func() -> void: g.cam.set_mode(m[1]), 18))
	if secret(): return
	cams.add_child(Kit.button("◀", func() -> void: g.cam.show_point(g.cam.point_i - 1), 18))
	cams.add_child(Kit.button("▶", func() -> void: g.cam.show_point(g.cam.point_i + 1), 18))


# ------------------------------------------------------------------ uso

func typing() -> bool:
	var f := get_viewport().gui_get_focus_owner()
	return f is LineEdit or f is TextEdit


func busy() -> bool:
	return panels.open_id != "" or cer.visible or (me != null and me.busy())


func set_speed(i: int) -> void:
	g.speed = i
	g.stop_skip()
	g.audio.play("clique")


func _unhandled_key_input(e: InputEvent) -> void:
	if not e.pressed or e.echo or typing():
		return
	match (e as InputEventKey).keycode:
		KEY_SPACE:
			if not cer.visible:
				set_speed(1 if g.speed == 0 else 0)
		KEY_1, KEY_2, KEY_3, KEY_4:
			if me == null or not me.busy():
				set_speed((e as InputEventKey).keycode - KEY_0)
		KEY_ESCAPE:
			if panels.open_id != "":
				panels.close()
			elif g.skip_to > 0.0:
				g.stop_skip()
			else:
				panels.toggle("menu")
		KEY_TAB: panels.toggle("casa")
		KEY_F: g.skip("evento")
		KEY_C:
			if secret(): g.cam.set_mode(6 if g.cam.mode == 5 else 5)
			else: g.cam.set_mode(0 if g.cam.mode != 0 else 3)
		KEY_H: visible = true


func _process(dt: float) -> void:
	if s == null:
		return
	_t += dt
	_live.modulate.a = 0.7 + 0.3 * sin(_t * 3.0)
	_clock.text = Kit.clock(s.minute())
	_day.text = "DIA %d" % s.day()
	for i in _speed.size():
		var bt: Button = _speed[i]
		var active: bool = i == g.speed
		if bt.get_meta("active_speed", -1) != int(active):
			bt.set_meta("active_speed", int(active))
			bt.add_theme_stylebox_override("normal", Kit.box(Kit.CYAN if active else Kit.NIGHT, 7, 1, Kit.CYAN if active else Kit.LINE, 9))
			bt.add_theme_color_override("font_color", Kit.NIGHT if active else Kit.SOFT)
	g.cam.blocked = panels.open_id != "" or cer.visible or typing()
	if fmod(_t, 0.4) < dt:
		_refresh()
		_night_camera()
		_confessional()
	for x: Control in _extra:
		x.visible = not cer.visible
	_vigia.visible = g.cam.vigia and g.cam.mode == 0 and not cer.visible
	_captions()
	if not _q.is_empty() and _t - _last_toast > 1.1:
		_last_toast = _t
		_toast(_q.pop_front())


func _refresh() -> void:
	_next.text = "TEMPORADA ENCERRADA" if s.finished else ""
	for a: Dictionary in s.agenda:
		if s.finished: break
		if a["etapa"] in ["fim_festa", "banquete"]:
			continue
		var h: float = (a["abs"] - s.now) / 60.0
		_next.text = "%s %s" % [str(Defs.db().regras["etapas"].get(a["etapa"], a["etapa"])).to_upper(), "EM %d DIAS" % int(h / 24.0) if h > 47 else ("AMANHÃ ÀS " + Kit.clock(fmod(a["abs"], 1440.0)) if int(a["abs"] / 1440.0) > int(s.now / 1440.0) else "HOJE ÀS " + Kit.clock(fmod(a["abs"], 1440.0)))]
		break
	var w := ""
	if s.party != "":
		w = "FESTA  ·  " + str(s.party_def["nome"]).to_upper()
		if s.party_def.has("artista"):
			w = ["ABERTURA", "NO PALCO", "ÚLTIMA SEQUÊNCIA"][s.party_def.ato] + "  /  " + s.party_def.artista.to_upper() if s.party_def.ato > 0 else w
	elif not s.nominated.is_empty():
		w = "PAREDÃO: " + ", ".join(s.nominated.map(func(i: int) -> String: return s.cast[i].apelido))
	_status.text = w
	for i: int in _cards:
		var c: Dictionary = _cards[i]
		var p: RefCounted = s.cast[i]
		var k := "CAMPEÃ" if s.champion == i and p.sexo == "f" else ("CAMPEÃO" if s.champion == i else ("FINAL" if s.finished and p.in_house() else ""))
		if k.is_empty(): k = "FORA" if not p.in_house() else ("LÍDER" if s.lider == i else ("PAREDÃO" if i in s.nominated else ("ESCUDO" if i in s.immune else ("CASTIGO" if i in s.punished else ""))))
		if p.status == "secreto":
			k = "FORA" if secret() and s.player != i else "SECRETO"
		if k == c["k"]:
			continue
		c["k"] = k
		var col: Color = {"CAMPEÃO": Kit.GOLD, "CAMPEÃ": Kit.GOLD, "FINAL": Kit.CYAN, "FORA": Color("4a5478"), "LÍDER": Kit.GOLD, "PAREDÃO": Kit.RED, "ESCUDO": Kit.CYAN, "CASTIGO": Color("c04dff"), "SECRETO": Color("c04dff")}.get(k, Kit.LINE)
		(c["f"].get_theme_stylebox("panel") as StyleBoxFlat).border_color = col
		var l: Label = c["t"]
		l.text = "" if k == "FORA" else k
		l.add_theme_stylebox_override("normal", Kit.box(col, 4, 0, col, 0) if k != "" and k != "FORA" else StyleBoxEmpty.new())
		c["b"].modulate = Color(0.45, 0.45, 0.55, 0.65) if k == "FORA" else Color.WHITE


func watched() -> Dictionary:
	## A conversa que a câmera está mostrando.
	if s.player >= 0 and s.cast[s.player].conv >= 0 and s.convs.has(s.cast[s.player].conv):
		return s.convs[s.cast[s.player].conv]
	if not secret() and g.cam.mode == 0 and s.convs.has(g.cam.conv_id):
		var active: Dictionary = s.convs[g.cam.conv_id]
		return {} if s.social.reserved(active.inter) else active
	if not secret() and g.cam.mode == 2 and g.cam.subject >= 0 and s.convs.has(s.cast[g.cam.subject].conv):
		var active: Dictionary = s.convs[s.cast[g.cam.subject].conv]
		return {} if s.social.reserved(active.inter) else active
	var eye: Vector3 = g.cam.cam.global_position
	var best := {}
	var bd := 5.0 if secret() else 9.0
	if secret():
		eye = g.avatars[s.player].head_pos()
	elif g.cam.mode == 3:
		return {}
	for k: int in s.convs:
		var c: Dictionary = s.convs[k]
		if s.now < float(c["t0"]):
			continue
		if s.social.reserved(c.inter): continue
		if secret() and not s.can_hear(s.cast[s.player], c):
			continue
		var d: float = g.avatars[c["a"]].head_pos().distance_to(eye)
		if d < bd:
			bd = d
			best = c
	return best


func _captions() -> void:
	var c := watched() if g.skip_to < 0.0 and g.speed < 4 and not cer.visible else {}
	var l: Dictionary = g.stage.line_now(c) if not c.is_empty() else {}
	var solo := _solo() if g.skip_to < 0.0 and g.speed < 4 and not cer.visible else {}
	if not solo.is_empty() and (l.is_empty() or float(solo["t"]) > float(l["t"])):
		l = solo
	if l.is_empty() or s.now - float(l["t"]) > 9.0 or _fest != null or _strap_of >= 0 and l["id"] != _strap_of:       # voz de outro cômodo não legenda o confessionário
		_sub_box.visible = false
		_cur_line = {}
		return
	if l == _cur_line:
		return
	_cur_line = l
	_sub_box.visible = true
	_sub_name.text = s.cast[l["id"]].apelido.to_upper()
	_sub_txt.text = l["txt"]
	Kit.set_face(_sub_face, g.faces.get(l["id"]))
	if l == solo:
		_topic.text = "falando alto" if l["alto"] else ""
	else:
		_topic.text = "" if secret() and s.player != c["a"] else str(Defs.db().inter_by[c["inter"]]["nome"]).to_lower()
		if c.has("versao") and (not secret() or s.player in c.who):
			_topic.text = {"origem": "a fonte", "ouvir": "outra versão", "avisar": "um alerta", "sondar": "intenção de voto", "mudanca": "mudança de voto"}.get(c.versao.acao, "")
	_sub_box.reset_size()


func _solo() -> Dictionary:
	## A última frase solta que dá para ouvir daqui.
	var eye: Vector3 = g.cam.cam.global_position if s.player < 0 else g.avatars[s.player].head_pos()
	if s.player < 0 and g.cam.mode == 3:
		return {}
	for i in range(s.acts.lines.size() - 1, -1, -1):
		var l: Dictionary = s.acts.lines[i]
		if s.now - float(l["t"]) > 1.4 + str(l["txt"]).length() * 0.045:
			break
		if g.avatars.has(l["id"]) and g.avatars[l["id"]].head_pos().distance_to(eye) < (16.0 if l["alto"] else 8.0):
			return l
	return {}


# ------------------------------------------------------------------ avisos

func names_of(e: Dictionary) -> String:
	return s.talk.headline(e, s.cast.map(func(p: RefCounted) -> String: return p.apelido), s.trng)


func on_event(e: Dictionary) -> void:
	if g.skip_to > 0.0 or e["tipo"] in ["chegada", "voto", "festa", "paredao", "lider", "final", "campeao", "eliminacao", "indicacao", "salvo", "imune", "expulsao", "advertencia"]:
		return
	var v: float = s.audience.airtime(e)
	if secret():
		var p: RefCounted = s.cast[s.player]
		if e["tipo"] in ["mentira", "quarto_secreto"] or not p.in_house():
			return
		if not s.player in e["quem"] and (e["privado"] or p.room != e["sala"] or (not e["quem"].is_empty() and p.loc.distance_to(s.cast[e["quem"][0]].loc) > 5.0)):
			return
		if v < 0.35:
			return
	elif v < 0.6:
		return
	_q.append(e)
	if _q.size() > 4:
		_q.pop_front()


func _toast(e: Dictionary) -> void:
	var b := Button.new()
	b.focus_mode = FOCUS_NONE
	var col: Color = {"briga": Kit.RED, "agressao": Kit.RED, "bebida_cara": Kit.RED, "noite_juntos": Kit.PINK, "separou": Kit.GOLD, "beijo": Kit.PINK, "flerte": Kit.PINK, "casal": Kit.PINK, "mentira": Color("c04dff"), "promessa_quebrada": Kit.RED, "alianca": Kit.GOLD, "combinou_voto": Kit.GOLD}.get(e["tipo"], Kit.CYAN)
	var st := Kit.box(Color(Kit.NIGHT, 0.9), 10, 0, col, 8)
	st.border_width_left = 5
	b.add_theme_stylebox_override("normal", st)
	var sh := st.duplicate()
	sh.bg_color = Kit.PANEL2
	b.add_theme_stylebox_override("hover", sh)
	b.add_theme_stylebox_override("pressed", sh)
	b.custom_minimum_size = Vector2(380, 62)
	var h := Kit.hbox(8)
	h.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 7)
	h.mouse_filter = MOUSE_FILTER_IGNORE
	for q: int in e["quem"].slice(0, 2):
		h.add_child(face(q, 46, col))
	var l := Kit.label(names_of(e), 17, Kit.WHITE, Kit.BODY, true)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.max_lines_visible = 2
	l.custom_minimum_size = Vector2(240, 0)
	h.add_child(l)
	b.add_child(h)
	b.pressed.connect(func() -> void:
		if s.player < 0 and s.cast[e["quem"][0]].in_house():
			g.cam.follow(e["quem"][0])
		b.queue_free())
	_toasts.add_child(b)
	g.audio.play("notificacao", Vector3.INF, -10.0)
	b.modulate.a = 0.0
	var tw := b.create_tween()
	tw.tween_property(b, "modulate:a", 1.0, 0.25)
	tw.tween_interval(7.0)
	tw.tween_property(b, "modulate:a", 0.0, 0.6)
	tw.tween_callback(b.queue_free)
	while _toasts.get_child_count() > 5:
		var o := _toasts.get_child(0)
		_toasts.remove_child(o)
		o.queue_free()


func notice(txt: String, col := Kit.CYAN) -> void:
	var p := Kit.tag(txt, col, 20, Kit.NIGHT if col.get_luminance() > 0.45 else Kit.WHITE)
	p.size_flags_horizontal = SIZE_SHRINK_BEGIN
	_toasts.add_child(p)
	var tw := p.create_tween()
	tw.tween_interval(4.0)
	tw.tween_property(p, "modulate:a", 0.0, 0.5)
	tw.tween_callback(p.queue_free)


func blackout(txt: String) -> void:
	## Corte: a tela escurece, uma linha aparece, e a imagem volta.
	var r := ColorRect.new()
	r.color = Color.BLACK
	r.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	r.modulate.a = 0.0
	var l := Kit.label(txt, 34, Kit.WHITE, Kit.HEAD)
	l.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	r.add_child(l)
	add_child(r)
	var tw := r.create_tween()
	tw.tween_property(r, "modulate:a", 1.0, 0.7)
	tw.tween_interval(2.2)
	tw.tween_property(r, "modulate:a", 0.0, 1.0)
	tw.tween_callback(r.queue_free)


func _night_camera() -> void:
	## Câmera apontada para o quarto apagado mostra só o aviso.
	var off := ""
	for k: int in s.convs:
		var c: Dictionary = s.convs[k]
		if g.stage.lights_out(c) and g._cam_room() == c["room"] and g.cam.mode != 3 and not (s.player in [c["a"], c["b"]]):
			off = s.space.room_name(c["room"])
	_dark.visible = off != "" and g.skip_to < 0.0
	if off != "":
		(_dark.get_child(0) as Label).text = "LUZES APAGADAS\n" + off.to_upper()


func on_skip(on: bool) -> void:
	_skip_box.visible = on
	if on:
		panels.close()


func on_day(d: int) -> void:
	if not g.marathon() or d % 5 == 0: g.save("auto")
	if g.skip_to < 0.0 and not secret():
		cer.recap(d)


func on_ceremony(kind: String, steps: Array) -> void:
	if kind == "final":
		for b: Button in _tools.get_children():
			if b.get_meta("id") == "producao": b.hide()
	if kind != "final" and g.marathon(): return
	if g.skip_to > 0.0 and kind in ["festa", "banquete"]: return
	cer.play(kind, steps)


func on_prompt(pr: Dictionary) -> void:
	if me != null:
		me.ask(pr)
