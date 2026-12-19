class_name HomeScreen
extends CanvasLayer
## A casa depois do expediente, por enquanto em tela de painel (a casa 3D usa a mesma planta,
## data/casa.json, e entra pela frente de arte). Mostra a hora, as necessidades, quem está em
## casa e onde, o estado da casa e tudo o que dá para fazer em cada cômodo. Termina quando o
## jogador vai trabalhar de manhã (signal done).

signal done

var home: HomeSim
var cut: SceneCut
var _bg: ColorRect
var _box: VBoxContainer
var _msg := ""


func bind(h: HomeSim, scene_cut: SceneCut) -> void:
	home = h
	cut = scene_cut
	home.changed.connect(refresh)
	home.said.connect(func(id: String, text: String) -> void: _msg = "%s: \"%s\"" % [home.member(id).get("nome", id), text])


func _ready() -> void:
	layer = 25
	_bg = ColorRect.new()
	_bg.color = Color(0.09, 0.08, 0.07, 0.97)
	_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_bg)
	var sc := ScrollContainer.new()
	sc.set_anchors_preset(Control.PRESET_FULL_RECT)
	sc.offset_left = 40
	sc.offset_right = -40
	sc.offset_top = 24
	sc.offset_bottom = -24
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_bg.add_child(sc)
	_box = VBoxContainer.new()
	_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_box.add_theme_constant_override("separation", 8)
	sc.add_child(_box)


func _label(parent: Node, text: String, size := 15, col := Color(0.92, 0.9, 0.86)) -> Label:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	parent.add_child(l)
	return l


func refresh() -> void:
	if home == null or _box == null:
		return
	StructurePanel._clear(_box)
	_label(_box, "Em casa · dia %d · %s" % [home.day, home.clock_text()], 26, Color(1, 0.82, 0.5))
	_label(_box, Campanha.needs_summary(), 14, Color(0.75, 0.75, 0.72))
	if _msg != "":
		_label(_box, _msg, 16, Color(0.75, 0.95, 0.8))
	var hs := PackedStringArray()
	for k: String in ["comida", "louca", "grama", "roupa_suja", "sujeira_quintal"]:
		hs.append("%s %d" % [k.replace("_", " "), int(home.house.get(k, 0))])
	_label(_box, "Casa: " + " · ".join(hs), 14, Color(0.75, 0.75, 0.72))
	# família
	_label(_box, "Família", 20, Color(0.95, 0.85, 0.65))
	for m: Dictionary in home.family:
		var where := "fora de casa" if m["sala"] == "fora" else home.layout.room_name(m["sala"])
		var extra := ""
		if m["especie"] == "cachorro":
			extra = " · fome %d%%" % int(float(m["fome"]) * 100)
		elif m["papel"] == "filho":
			extra = " · escola %d" % int(m["escola"])
		_label(_box, "%s (%s) · %s · afeto %d%s" % [m["nome"], m["papel"], where, int(m["afeto"]), extra], 16)
		var row := HFlowContainer.new()
		_box.add_child(row)
		for t: Dictionary in m["conversas"]:
			var b := Button.new()
			b.text = str(t["nome"])
			b.disabled = m["sala"] == "fora" or float(m["afeto"]) < float(t.get("precisa_afeto", 0))
			var mid := str(m["id"])
			var tid := str(t["id"])
			b.pressed.connect(func() -> void:
				var r := home.talk(mid, tid)
				if not r["ok"]:
					_msg = "Não deu: " + str(r["why"])
				refresh())
			row.add_child(b)
	# cômodos e objetos
	_label(_box, "O que fazer", 20, Color(0.95, 0.85, 0.65))
	var by_room := {}
	for o: Dictionary in home.objects.objects.values():
		if not by_room.has(o["room"]):
			by_room[o["room"]] = []
		by_room[o["room"]].append(o)
	for room: String in by_room:
		_label(_box, home.layout.room_name(room), 16, Color(0.85, 0.88, 0.95))
		var row := HFlowContainer.new()
		_box.add_child(row)
		for o: Dictionary in by_room[room]:
			for v: Dictionary in home.objects.verbs(o["id"]):
				var b := Button.new()
				b.text = str(v["nome"])
				b.disabled = not v["ok"]
				b.tooltip_text = str(v["why"])
				var oid := str(o["id"])
				var vid := str(v["id"])
				b.pressed.connect(func() -> void: _use(oid, vid))
				row.add_child(b)
	if not home.log.is_empty():
		_label(_box, "Hoje", 18, Color(0.95, 0.85, 0.65))
		for i in range(maxi(0, home.log.size() - 6), home.log.size()):
			_label(_box, str(home.log[i]["texto"]), 13, Color(0.7, 0.7, 0.68))


func _use(obj_id: String, verb_id: String) -> void:
	var before_day := home.day
	var r := home.use(obj_id, verb_id)
	if not r["ok"]:
		_msg = "Não deu: " + str(r["why"])
		refresh()
		return
	_msg = ""
	if r["cut"]:
		var text := "Mais tarde..."
		if verb_id == "dormir":
			text = "Boa noite."
		cut.play(text, r["censor"])
	elif r["fim_do_dia"] or home.day != before_day:
		cut.play("Boa noite.", false)
	if r["vai_para"] == "escritorio":
		done.emit()
		return
	refresh()
