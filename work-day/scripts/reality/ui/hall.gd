extends Control
## Salão da Fama: campeões de cada edição e a retrospectiva (user://vigiados/historico.json).

signal closed
signal wants_new
signal returning(cfg: Dictionary)
signal watch(path: String)
const Legacy = preload("res://scripts/reality/sim/legacy.gd")
const Season = preload("res://scripts/reality/sim/season.gd")

const K = preload("res://scripts/reality/ui/kit.gd")
const L = preload("res://scripts/reality/ui/logo.gd")
const STAT := {"beijos": ["beijo", "beijos"], "conflitos": ["briga", "brigas"], "audiencia": ["pico de audiência", "pico de audiência"]}

var ctx: Dictionary = {}
var list: Array = []
var _cards: Array = []
var _main: Control


static func pct(v: Variant) -> String:
	var x := float(v)
	if x <= 1.0:
		x *= 100.0
	return ("%.1f" % x).replace(".", ",")


func back() -> void:
	closed.emit()


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	list = (L.read(L.DIR + "historico.json", []) as Array).filter(func(e: Variant) -> bool: return e is Dictionary and e.get("campeao") is Dictionary and not (e["campeao"] as Dictionary).is_empty())
	var v := K.vbox(22)
	v.add_child(L.header("Salão da Fama", back))
	add_child(L.margin(v))
	if list.is_empty():
		v.add_child(_empty())
		return
	var h := K.hbox(34)
	h.size_flags_vertical = SIZE_EXPAND_FILL
	v.add_child(h)
	var l := K.vbox(12)
	for i in list.size():
		var b := Row.new(list[i], ctx)
		b.pressed.connect(show_edition.bind(i))
		b.focus_entered.connect(show_edition.bind(i))
		_cards.append(b)
		l.add_child(b)
	var sc := K.scroll(l)
	sc.size_flags_horizontal = SIZE_FILL
	sc.custom_minimum_size.x = 430
	h.add_child(sc)
	_main = Control.new()
	_main.size_flags_horizontal = SIZE_EXPAND_FILL
	h.add_child(_main)
	show_edition(0)
	(_cards[0] as Control).grab_focus.call_deferred()


func _empty() -> Control:
	var h := K.hbox(70)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.size_flags_vertical = SIZE_EXPAND_FILL
	h.add_child(Podium.new())
	var v := K.vbox(16)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.custom_minimum_size.x = 640
	v.add_child(K.label("O pedestal ainda está vazio", 60, K.WHITE, K.TITLE, true))
	v.add_child(K.label("Leve uma temporada até a grande final. Quem vencer fica aqui, com a história da edição e o que cada um fez depois de sair.", 27, K.SOFT, K.BODY, true))
	v.add_child(L.gap(0, 10))
	var b := L.btn("Começar uma temporada", func() -> void: wants_new.emit(), 34, K.PINK)
	b.custom_minimum_size = Vector2(400, 72)
	b.size_flags_horizontal = SIZE_SHRINK_BEGIN
	v.add_child(b)
	h.add_child(v)
	b.grab_focus.call_deferred()
	return h


func show_edition(i: int) -> void:
	for k in _cards.size():
		(_cards[k] as Row).on = k == i
		_cards[k].queue_redraw()
	if _main.has_meta("i") and _main.get_meta("i") == i:
		return
	_main.set_meta("i", i)
	K.clear(_main)
	var e: Dictionary = list[i]
	var c: Dictionary = e["campeao"]
	var h := K.hbox(34)
	h.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_main.add_child(h)
	var l := K.vbox(6)
	l.custom_minimum_size.x = 470
	h.add_child(l)
	var ph := L.Photo.new(Vector2(470, 520))
	ph.size_flags_vertical = SIZE_EXPAND_FILL
	l.add_child(ph)
	ph.ask(ctx, c, Vector2i(705, 780))
	l.add_child(K.label("%s levou %s" % [str(c.get("apelido", "")), str(e.get("programa", "VIGIADOS"))], 24, K.GOLD, K.HEAD, true))
	l.add_child(K.label(str(c.get("nome", "")), 54, K.WHITE, K.TITLE, true))
	l.add_child(K.label("%s, %d anos, %s" % [str(c.get("profissao", "")), int(c.get("idade", 0)), c.get("cidade", "")], 22, K.SOFT, K.BODY, true))
	var r := K.vbox(18)
	r.size_flags_horizontal = SIZE_EXPAND_FILL
	h.add_child(r)
	var nums := K.hbox(14)
	r.add_child(nums)
	nums.add_child(_num(pct(e.get("pct", 0)) + "%", "dos votos na final", K.GOLD))
	nums.add_child(_num(str(int(e.get("dias", 0))), "dias de casa", K.CYAN))
	var st: Dictionary = e.get("stats", {})
	for k: String in STAT:
		if st.has(k):
			var n := float(st[k])
			nums.add_child(_num(("%.1f" % n).replace(".", ",") if k == "audiencia" else str(int(n)), STAT[k][0 if int(n) == 1 else 1], K.PINK))
	var fin: Array = e.get("finalistas", [])
	if not fin.is_empty():
		var others: Array = fin.filter(func(x: Variant) -> bool: return str(x) != str(c.get("apelido", "")))
		r.add_child(K.label("Na final contra %s%s" % [" e ".join([", ".join(others.slice(0, -1)), others[-1]]) if others.size() > 1 else (others[0] if others.size() == 1 else "ninguém"), "" if str(e.get("vice", "")) == "" else ". Segundo lugar: %s" % e["vice"]], 25, K.WHITE, K.BODY, true))
	var v := K.vbox(10)
	_history_tools(e, v)
	_story(v, "A temporada", e.get("momentos", []), K.PINK)
	_story(v, "Depois do programa", e.get("depois", []), K.CYAN)
	r.add_child(K.scroll(v))
	if is_inside_tree():
		h.modulate.a = 0.0
		h.create_tween().tween_property(h, "modulate:a", 1.0, 0.25)


func _history_tools(e: Dictionary, v: VBoxContainer) -> void:
	var file: String = e.get("partida", "")
	if not file.begins_with("edicoes/") or file.contains("..") or not FileAccess.file_exists(L.DIR + file): return
	v.add_child(K.tag("NA CASA OUTRA VEZ", K.CYAN, 19))
	var roles := OptionButton.new()
	roles.add_item("Assistir ao retorno do elenco")
	for person: String in e.pessoas: roles.add_item("Jogar com " + person)
	v.add_child(roles)
	var row := K.hbox(10)
	v.add_child(row)
	var note := K.label("O elenco volta com parte da reputação e dos vínculos. A nova edição começa sem compromissos.", 18, K.SOFT, K.BODY, true)
	row.add_child(K.button("Nova edição", func() -> void:
		var s := Season.new()
		if not s.load_file(L.DIR + file) or not s.finished:
			note.text = "Não foi possível ler essa edição."
			return
		var cfg := Legacy.return_cast(s, roles.selected - 1, randi_range(1, 99999999))
		if not cfg.is_empty(): returning.emit(cfg), 20, K.PINK))
	row.add_child(K.button("Rever temporada", func() -> void: watch.emit(L.DIR + file), 20, K.CYAN))
	v.add_child(note)


func _num(n: String, t: String, c: Color) -> Control:
	var p := PanelContainer.new()
	p.size_flags_horizontal = SIZE_EXPAND_FILL
	p.add_theme_stylebox_override("panel", K.box(Color(K.PANEL, 0.93), 14, 0, K.LINE, 18))
	var v := K.vbox(-4)
	v.add_child(K.label(n, 56, c, K.TITLE))
	v.add_child(K.label(t, 21, K.SOFT, K.BODY, true))
	p.add_child(v)
	return p


func _story(v: VBoxContainer, title: String, lines: Array, c: Color) -> void:
	if lines.is_empty():
		return
	v.add_child(K.label(title, 36, K.WHITE, K.TITLE))
	for t: Variant in lines:
		var s := str(t)
		var h := K.hbox(18)
		var day := ""
		if s.begins_with("Dia ") and ". " in s:
			day = s.get_slice(". ", 0)
			s = s.substr(s.find(". ") + 2)
		if day != "":
			var d := K.label(day, 24, c, K.HEAD)
			d.custom_minimum_size.x = 84
			d.size_flags_vertical = SIZE_SHRINK_BEGIN
			h.add_child(d)
		h.add_child(K.label(s, 23, Color("dfe5fb"), K.BODY, true))
		v.add_child(h)
	v.add_child(L.gap(0, 14))


class Row extends Button:
	var e: Dictionary
	var on := false

	func _init(p_e: Dictionary, ctx: Dictionary) -> void:
		e = p_e
		custom_minimum_size = Vector2(410, 132)
		for s: String in ["normal", "hover", "pressed", "focus"]:
			add_theme_stylebox_override(s, StyleBoxEmpty.new())
		L.wire(self)
		var ph := L.Photo.new(Vector2(104, 132))
		ph.size = Vector2(104, 132)
		add_child(ph)
		ph.ask(ctx, e["campeao"])
		var v := K.vbox(0)
		v.position = Vector2(124, 14)
		v.size = Vector2(270, 100)
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		for l: Label in [K.label(str(e["campeao"].get("apelido", "")), 36, K.WHITE, K.TITLE), K.label(str(e.get("programa", "VIGIADOS")), 23, K.GOLD, K.HEAD), K.label("%d dias" % int(e.get("dias", 0)), 20, K.SOFT)]:
			l.clip_text = true
			l.custom_minimum_size.x = 270
			v.add_child(l)
		add_child(v)

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color("3a1550") if on else Color(K.PANEL, 0.93))
		if on or is_hovered():
			draw_rect(Rect2(Vector2.ZERO, size), K.PINK if on else K.CYAN, false, 4)


class Podium extends Control:
	## Pedestal vazio sob o refletor.
	func _init() -> void:
		custom_minimum_size = Vector2(560, 700)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(_d: float) -> void:
		queue_redraw()

	func _draw() -> void:
		var t := Time.get_ticks_msec() * 0.001
		var c := Color(K.GOLD, 0.34 + 0.05 * sin(t * 1.6))
		draw_polygon(PackedVector2Array([Vector2(250, 0), Vector2(310, 0), Vector2(500, 600), Vector2(60, 600)]), PackedColorArray([c, c, Color(c, 0.04), Color(c, 0.04)]))
		for q: Array in [[Color("3b2a55"), 0.0], [Color("241a45"), 26.0]]:
			draw_set_transform(Vector2(280, 610 + q[1]), 0, Vector2(1, 0.2))
			draw_circle(Vector2.ZERO, 235, q[0], true, -1, true)
		draw_set_transform(Vector2.ZERO)
		draw_polygon(PackedVector2Array([Vector2(185, 430), Vector2(375, 430), Vector2(395, 600), Vector2(165, 600)]), PackedColorArray([Color("6a4aa8"), Color("3b2a6b"), Color("2a1d52"), Color("4b3585")]))
		draw_set_transform(Vector2(280, 600), 0, Vector2(1, 0.2))
		draw_circle(Vector2.ZERO, 115, Color("3a2968"), true, -1, true)
		draw_set_transform(Vector2(280, 430), 0, Vector2(1, 0.22))
		draw_circle(Vector2.ZERO, 105, K.GOLD, true, -1, true)
		draw_circle(Vector2.ZERO, 90, Color("7d5fc0"), true, -1, true)
		draw_set_transform(Vector2.ZERO)
		L.eye(self, Vector2(280, 290 + sin(t * 1.2) * 8.0), 74, Vector2(sin(t * 0.7), 0.3), 1.0 if fmod(t, 5.0) < 0.12 else 0.0)
