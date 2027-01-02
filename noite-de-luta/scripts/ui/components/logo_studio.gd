extends VBoxContainer
## Identidade visual compartilhada pela fundação e pela troca de marca.
## Recebe um rascunho. Somente o chamador confirma a operação no save.
##
## Abre em Ideias: logos prontos com o nome e as cores da casa. Símbolo e Formato trocam uma peça do logo montado; no
## logo clássico (o dos índices, de carreiras antigas) são as grades de sempre. Editar abre a Oficina no logo da vez.

const PAGE := 12
const COLORS := ["12141C","283345","586882","AAB3C3","F8F4EA","FFFFFF",
	"771925","D41D38","FF5860","FF8C39","E8B448","FFE661",
	"0B403D","13815D","5BBA42","CAED43","12D9AD","12CBDC",
	"0A2453","1863BC","68ABFF","6842A1","AB4ACC","F03D86"]

var draft: Team
var tab := ""
var page := 0
var _color := 0
var _changed: Callable
var _hero: TeamBadge
var _caption: PosterLabel
var _line: PosterLabel
var _back: Button
var _tray: VBoxContainer
var _options: VBoxContainer
var _undo: Array = []
var _rng := RandomNumberGenerator.new()
## A rodada de ideias e as que estão na tela.
var _round := 0
var _ideas: Array = []
var _ideas_for := ""


func configure(team: Team, callback: Callable = Callable()) -> void:
	draft = team
	_changed = callback
	_rng.randomize()
	tab = "idea"
	page = 0
	add_theme_constant_override(&"separation", 10)
	UIKit.clear(self)
	_undo.clear()
	var row := UIKit.hbox(16)
	_hero = TeamBadge.new()
	var big := 232.0 if UILayout.side_by_side() and UILayout.viewport.y > 620.0 else 190.0
	_hero.custom_minimum_size = Vector2(big, big)
	row.add_child(_hero)
	var text := UIKit.vbox(4)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_caption = PosterLabel.make("", 54, FightPoster.INK, 110.0)
	text.add_child(_caption)
	_line = PosterLabel.make("", 25, UIColors.L_RED, 92.0)
	text.add_child(_line)
	row.add_child(text)
	var sheet := PaperSheet.of(row)
	sheet.name = "Marca"
	var side := UILayout.side_by_side()
	var body: BoxContainer = UIKit.hbox(UITokens.S4) if side else UIKit.vbox(10)
	add_child(body)
	var head := UIKit.vbox(10)
	head.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.size_flags_stretch_ratio = 0.7
	body.add_child(head)
	var work := UIKit.vbox(8)
	work.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(work)
	head.add_child(sheet)
	var tapes := HubKit.tapes([[I18n.t("Sortear"), "GhostButton", _roll], [I18n.t("Desfazer"), "GhostButton", _restore]])
	_back = tapes.find_children("*", "Button", true, false)[-1]
	_back.name = "Reverter"
	var edit := UIKit.button(I18n.t("Editar na Oficina"), "InkButton", _workshop)
	edit.name = "Editar"
	head.add_child(edit)
	head.add_child(tapes)
	_tray = UIKit.vbox(8)
	work.add_child(_tray)
	_options = UIKit.vbox(8)
	work.add_child(_options)
	update_identity()


func update_identity() -> void:
	_hero.team = draft
	_caption.text = (draft.name if draft.name != "" else draft.short).to_upper()
	_back.disabled = _undo.is_empty()
	var style := GymLogo.style_of(draft)
	if not draft.logo_art.is_empty():
		var d := LogoDesign.full(draft.logo_art)
		_line.text = ("%s, %s" % [DesignSpec.shown(DesignSpec.field(LogoDesign.fields(), "moldura"), d.moldura), DesignSpec.shown(DesignSpec.field(LogoDesign.fields(), "simbolo"), d.simbolo)]).to_upper()
	else:
		_line.text = ("%s, %s" % [I18n.t(GymLogo.style_name(style)), draft.short if GymLogo.is_league(style) else I18n.t(GymLogo.ICON_NAMES[GymLogo.icon_of(draft)])]).to_upper()
	UIKit.clear(_tray)
	var sections := [["idea","Ideias"], ["frame","Moldura"], ["color","Cores"]]
	if draft.kind != "organizacao" or not draft.logo_art.is_empty():
		sections.insert(1, ["symbol","Símbolo"])
	elif tab == "symbol":
		tab = "frame"
	_tray.add_child(UIKit.segment(sections, tab, func(id: String):
		tab = id
		page = 0
		_reveal()
		update_identity()))
	UIKit.clear(_options)
	if tab == "color":
		_palette()
	elif tab == "idea":
		_suggest()
	elif not draft.logo_art.is_empty():
		_pieces()
	else:
		_gallery()


func _remember() -> void:
	_undo.append([draft.logo_style, draft.logo_icon, draft.color1, draft.color2, draft.logo_art])
	if _undo.size() > 20:
		_undo.pop_front()


func _apply() -> void:
	if _changed.is_valid():
		_changed.call(draft)
	if is_instance_valid(_hero):
		update_identity()


func _restore() -> void:
	if _undo.is_empty():
		return
	var old: Array = _undo.pop_back()
	draft.logo_style = int(old[0])
	draft.logo_icon = int(old[1])
	draft.color1 = old[2]
	draft.color2 = old[3]
	draft.logo_art = old[4]
	_reveal()
	_apply()


func _reveal() -> void:
	if not draft.logo_art.is_empty():
		if tab in ["symbol", "frame"]:
			var f := DesignSpec.field(LogoDesign.fields(), "simbolo" if tab == "symbol" else "moldura")
			page = maxi(0, (f.ops as Array).map(func(op: Array) -> String: return op[0]).find(LogoDesign.full(draft.logo_art)[f.k])) / PAGE
	elif tab == "symbol":
		page = maxi(0, GymLogo.ICONS.find(GymLogo.icon_of(draft))) / PAGE


func _roll() -> void:
	_remember()
	draft.logo_art = LogoDesign.suggest(LogoArt.who(draft), 1, _rng.randi())[0]
	var pair: Array = WorldGenerator.TEAM_COLORS[_rng.randi() % WorldGenerator.TEAM_COLORS.size()]
	draft.color1 = Color(String(pair[0]))
	draft.color2 = Color(String(pair[1]))
	_reveal()
	_apply()


func _grid(cols: int) -> GridContainer:
	var g := GridContainer.new()
	g.columns = cols
	g.add_theme_constant_override(&"h_separation", 8)
	g.add_theme_constant_override(&"v_separation", 8)
	_options.add_child(g)
	return g


func _tile(active: bool, h: float, hint: String, action: Callable) -> Button:
	var b := Button.new()
	b.custom_minimum_size.y = h
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.flat = true
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.tooltip_text = hint
	b.draw.connect(func():
		b.draw_rect(Rect2(Vector2.ZERO, b.size), UIColors.SURFACE_2)
		b.draw_rect(Rect2(Vector2.ONE * 2.0, b.size - Vector2.ONE * 4.0),
			UIColors.TEXT if active or b.has_focus() else UIColors.LINE, false, 4.0 if active else 1.0))
	b.pressed.connect(func():
		Sfx.play("tab", -6.0)
		action.call())
	return b


## Um quadro da grade com um logo desenhado dentro. Os desenhos entram aos poucos.
func _pick_tile(g: GridContainer, data: Dictionary, active: bool, words: String, h: float, action: Callable) -> void:
	var b := _tile(active, h, words, action)
	var t := Team.from_dict(draft.to_dict())
	t.logo_art = data
	var badge := TeamBadge.new()
	badge.team = t
	b.add_child(badge)
	badge.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	badge.offset_top = 7
	badge.offset_bottom = -30 if words != "" else -7
	if words != "":
		var caption := UIKit.label(words, "Caps")
		caption.add_theme_font_size_override(&"font_size", 19)
		caption.clip_text = true
		caption.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(caption)
		caption.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		caption.offset_top = -31
		caption.offset_bottom = -5
	g.add_child(b)


## Logos prontos para esta casa.
func _suggest() -> void:
	var bar := UIKit.hbox(6)
	if not draft.logo_art.is_empty():
		var old := UIKit.button("Clássico", "ChipButton", _wear.bind({}))
		old.name = "Classico"
		old.tooltip_text = I18n.t("Volta ao logo de sempre, com a moldura e o símbolo simples.")
		bar.add_child(old)
	bar.add_spacer(false)
	var more := UIKit.button("Outras ideias", "ChipButton", func():
		_round += 1
		update_identity())
	more.name = "Outras"
	bar.add_child(more)
	_options.add_child(bar)
	var asked := "%s|%s|%d" % [draft.name, draft.city, _round]
	if _ideas_for != asked:
		_ideas_for = asked
		_ideas = LogoDesign.suggest(LogoArt.who(draft), PAGE, _round)
	var g := _grid(4 if UILayout.side_by_side() else 3)
	for d: Dictionary in _ideas:
		_pick_tile(g, d, d == draft.logo_art, "", 158.0, _wear.bind(d))


func _wear(data: Dictionary) -> void:
	if data == draft.logo_art:
		return
	_remember()
	draft.logo_art = data
	_apply()


## O logo montado com outro símbolo ou outro formato.
func _pieces() -> void:
	var f := DesignSpec.field(LogoDesign.fields(), "simbolo" if tab == "symbol" else "moldura")
	var ops: Array = f.ops
	var current: String = LogoDesign.full(draft.logo_art)[f.k]
	_pager(ops.size(), false)
	var g := _grid(4)
	for i in range(page * PAGE, mini(ops.size(), page * PAGE + PAGE)):
		var d := LogoDesign.clean(draft.logo_art.merged({f.k: ops[i][0]}, true))
		if tab == "symbol":
			d.erase("figura")
		_pick_tile(g, d, ops[i][0] == current, DesignSpec.word(String(ops[i][1])), 138.0, _wear.bind(d))


## Editar o logo da vez por inteiro. Quem abriu esta tela continua dono do rascunho: Aplicar só o troca.
func _workshop() -> void:
	var now := draft.logo_art if not draft.logo_art.is_empty() else LogoDesign.from_classic(draft)
	UIManager.push("workshop", {"kind": "logo", "data": now, "casa": LogoArt.who(draft), "title": draft.name if draft.name != "" else draft.short, "accept": func(data: Dictionary):
		_wear(LogoDesign.clean(data))})


func _pager(count: int, by_name: bool) -> void:
	var pages := ceili(count / float(PAGE))
	if pages < 2:
		return
	var bar := UIKit.hbox(6)
	if by_name:
		bar.add_child(UIKit.button("Pelo nome", "ChipButton", _select.bind(-1)))
	bar.add_spacer(false)
	for dir: int in [-1,1]:
		if dir == 1:
			bar.add_child(UIKit.label("%d / %d" % [page + 1, pages], "Caps"))
		bar.add_child(UIKit.icon_button("back" if dir < 0 else "forward", func():
			page = posmod(page + dir, pages)
			update_identity()))
	_options.add_child(bar)


func _gallery() -> void:
	var symbols := tab == "symbol"
	var items := GymLogo.ICONS if symbols else GymLogo.styles_for(draft)
	var current := GymLogo.icon_of(draft) if symbols else GymLogo.style_of(draft)
	_pager(items.size(), symbols)
	var g := _grid(4)
	for i in range(page * PAGE, mini(items.size(), page * PAGE + PAGE)):
		var label := I18n.t(GymLogo.ICON_NAMES[items[i]] if symbols else GymLogo.style_name(items[i]))
		var b := _tile(current == items[i], 115.0, label, _select.bind(i))
		var t := Team.new()
		t.name = draft.name
		t.short = draft.short
		t.city = draft.city
		t.kind = draft.kind
		t.color1 = draft.color1
		t.color2 = draft.color2
		t.logo_icon = i if symbols else draft.logo_icon
		t.logo_style = -1 if symbols else i
		var example := TeamBadge.new()
		example.team = t
		example.symbol_only = symbols
		b.add_child(example)
		example.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		example.offset_top = 7
		example.offset_bottom = -30
		var caption := UIKit.label(label, "Caps")
		caption.add_theme_font_size_override(&"font_size", 19)
		caption.clip_text = true
		caption.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(caption)
		caption.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		caption.offset_top = -31
		caption.offset_bottom = -5
		g.add_child(b)


func _select(i: int) -> void:
	if i == (draft.logo_icon if tab == "symbol" else draft.logo_style):
		return
	_remember()
	if tab == "symbol":
		draft.logo_icon = i
		_reveal()
	else:
		draft.logo_style = i
	_apply()


func _palette() -> void:
	var line := UIKit.hbox(6)
	var tabs := UIKit.segment([["0","Fundo"],["1","Detalhe"]], str(_color), func(v: String):
		_color = int(v)
		update_identity())
	tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(tabs)
	line.add_child(UIKit.button("Inverter", "ChipButton", func():
		_remember()
		var swap := draft.color1
		draft.color1 = draft.color2
		draft.color2 = swap
		_apply()))
	_options.add_child(line)
	var value := draft.color1 if _color == 0 else draft.color2
	var row := UIKit.hbox(8)
	var entry := LineEdit.new()
	entry.text = "#" + value.to_html(false).to_upper()
	entry.max_length = 7
	entry.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(entry)
	var submit := func():
		var code := entry.text.strip_edges().trim_prefix("#")
		if code.length() != 6 or not Color.html_is_valid(code):
			UIManager.toast("Digite seis algarismos de cor, por exemplo #DE243C.", UIColors.RED)
			return
		_paint(Color.html(code))
	entry.text_submitted.connect(func(_v: String): submit.call())
	row.add_child(UIKit.button("Aplicar cor", "ChipButton", submit))
	_options.add_child(row)
	if UIColors.contrast(draft.color1, draft.color2) < 1.6:
		_options.add_child(UIKit.label("Pouco contraste. A marca usa um contorno de apoio.", "Small", true))
	var g := _grid(6)
	for hex: String in COLORS:
		var color := Color(hex)
		var b := _tile(color.is_equal_approx(value), 61.0, "#" + hex, _paint.bind(color))
		b.draw.connect(func(): b.draw_rect(Rect2(Vector2.ONE * 7, b.size - Vector2.ONE * 14), color))
		g.add_child(b)
	_options.add_child(UIKit.label("Combinações", "Section"))
	var pairs := _grid(6)
	for pair: Array in WorldGenerator.TEAM_COLORS:
		var a := Color(String(pair[0]))
		var b := Color(String(pair[1]))
		var sw := _tile(a.is_equal_approx(draft.color1) and b.is_equal_approx(draft.color2), 54.0, "Combinação", _pair.bind(a, b))
		sw.draw.connect(func():
			var box := Rect2(Vector2.ONE * 7, sw.size - Vector2.ONE * 14)
			sw.draw_rect(box, a)
			sw.draw_colored_polygon(PackedVector2Array([box.position + Vector2(box.size.x,0), box.end, box.position + Vector2(0,box.size.y)]), b))
		pairs.add_child(sw)


func _paint(c: Color) -> void:
	if _color == 0:
		_pair(c, draft.color2)
	else:
		_pair(draft.color1, c)


func _pair(a: Color, b: Color) -> void:
	if draft.color1.is_equal_approx(a) and draft.color2.is_equal_approx(b):
		return
	_remember()
	draft.color1 = a
	draft.color2 = b
	if draft.logo_art.get("cores") == "proprias":
		# Escolher as cores da casa aqui é pedir que o logo as use.
		draft.logo_art = draft.logo_art.merged({"cores": "casa"}, true)
	_apply()
