extends BaseScreen
## Identidade da casa (1.50): refazer o logo da academia (moldura, símbolo e cores). A primeira
## mudança é de graça; depois a agência cobra (LOGO_COST).

const LOGO_COST := 5000.0

var _style := 0
var _icon := 0
var _c1 := Color.WHITE
var _c2 := Color.BLACK


func setup(p: Dictionary) -> void:
	super.setup(p)
	screen_title = "Logo da casa"
	var t := world().user_team()
	_style = GymLogo.styles_for(t).find(GymLogo.style_of(t))
	_icon = GymLogo.ICONS.find(GymLogo.icon_of(t))
	_c1 = t.color1
	_c2 = t.color2


func _draft() -> Team:
	var src := world().user_team()
	var t := Team.new()
	t.name = src.name
	t.short = src.short
	t.city = src.city
	t.color1 = _c1
	t.color2 = _c2
	t.logo_style = _style
	t.logo_icon = _icon
	t.kind = src.kind
	return t


static func free_change(t: Team) -> bool:
	return not t.facilities.has("_logo")


func refresh() -> void:
	var w := world()
	var t := w.user_team()
	var c := reset()
	var prev := UIKit.card("CardHighlight", UITokens.S2)
	var big := TeamBadge.new()
	big.custom_minimum_size = Vector2(180, 180)
	big.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	big.team = _draft()
	prev.add_child(big)
	c.add_child(UIKit.card_panel(prev))
	c.add_child(UIKit.section_header("Moldura"))
	var sg := _grid(6)
	for i in GymLogo.styles_for(t).size():
		var d := _draft()
		d.logo_style = i
		var idx := i
		sg.add_child(_swatch(d, i == _style, 60, func():
			_style = idx
			refresh()))
	c.add_child(sg)
	if t.kind != "organizacao":
		c.add_child(UIKit.section_header("Símbolo"))
		var ig := _grid(8)
		for i in GymLogo.ICONS.size():
			var d2 := _draft()
			d2.logo_icon = i
			d2.logo_style = GymLogo.STYLES.find("mascote")
			var idx2 := i
			var b := _swatch(d2, i == _icon, 52, func():
				_icon = idx2
				refresh())
			b.tooltip_text = I18n.t(String(GymLogo.ICON_NAMES[GymLogo.ICONS[i]]))
			ig.add_child(b)
		c.add_child(ig)
	c.add_child(UIKit.section_header("Cores", "Inverter", func():
		var tmp := _c1
		_c1 = _c2
		_c2 = tmp
		refresh()))
	var cg := _grid(8)
	for pair: Array in WorldGenerator.TEAM_COLORS:
		var d3 := _draft()
		d3.color1 = Color(String(pair[0]))
		d3.color2 = Color(String(pair[1]))
		var on := d3.color1 == _c1 and d3.color2 == _c2
		cg.add_child(_swatch(d3, on, 52, func():
			_c1 = d3.color1
			_c2 = d3.color2
			refresh()))
	c.add_child(cg)
	var f := footer()
	UIKit.clear(f)
	var cost_txt := "Salvar o logo" if free_change(t) else "Salvar · %s" % Fmt.money(LOGO_COST)
	f.add_child(UIKit.button(cost_txt, "PrimaryButton", func():
		if not free_change(t):
			if t.balance < LOGO_COST:
				UIManager.toast("Falta caixa para a agência.", UIColors.RED)
				return
			t.add_money(w.week, "Agência: logo novo", -LOGO_COST)
		t.facilities["_logo"] = 1
		t.logo_style = _style
		t.logo_icon = _icon
		t.color1 = _c1
		t.color2 = _c2
		w.add_news("equipe", "A %s apresenta o logo novo." % t.name, [], true)
		GameManager.save_now()
		Sfx.play("sign", -6.0)
		UIManager.toast("Logo novo no ar.", UIColors.GREEN)
		UIManager.refresh_chrome()
		UIManager.back()))


func _grid(cols: int) -> GridContainer:
	var g := GridContainer.new()
	g.columns = cols
	g.add_theme_constant_override(&"h_separation", 8)
	g.add_theme_constant_override(&"v_separation", 8)
	return g


func _swatch(t: Team, on: bool, px: int, cb: Callable) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(px, px)
	b.toggle_mode = true
	b.button_pressed = on
	b.theme_type_variation = "ChipButton"
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var sw := TeamBadge.new()
	sw.team = t
	sw.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sw.offset_left = 4
	sw.offset_top = 4
	sw.offset_right = -4
	sw.offset_bottom = -4
	b.add_child(sw)
	b.pressed.connect(func():
		Sfx.play("tab", -6.0)
		cb.call())
	return b
