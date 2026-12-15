extends Control
## Cartaz do rascunho. Mantém o retrato separado do palco animado para que
## arrastar um atributo só atualize o radar, sem reconstruir a cabeça.

const VIEWS := ["Retrato", "Guarda", "Corpo", "Encarada"]
const AXES := [
	["Mãos", "Chutes", "Potência", "Clinch", "Movimento", "Defesa"],
	["Quedas", "Def. queda", "Por cima", "Por baixo", "Finalização", "Def. final."],
	["Força", "Velocidade", "Cardio", "Queixo", "Coração", "QI de luta"],
]

var _portrait: Portrait
var _body: BodyView
var _stage: FighterStage
var _switch: Button
var _flag: FlagView
var _fighter: Fighter
var _world: GameWorld
var _view := 0
var _group := -1
var _key := ""
var _original: Dictionary
var _name_font := BrandLogo.font(900, 68)
var _caption := BrandLogo.font(680, 80)
var _small := BrandLogo.font(580, 84)
var _layout_key := 0
var _tab := ""


func _init() -> void:
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flag = UIKit.flag("", 34)
	add_child(_flag)
	_switch = UIKit.button("", "GhostButton", advance)
	_switch.add_theme_font_override(&"font", _caption)
	_switch.add_theme_font_size_override(&"font_size", 21)
	_switch.custom_minimum_size.y = 54
	_switch.clip_text = true
	_switch.icon = UIKit.icon("swap")
	_switch.add_theme_constant_override(&"icon_max_width", 24)
	for state: String in ["normal", "pressed", "hover", "focus"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = UIColors.INK_2 if state == "normal" else UIColors.INK_LINE
		sb.border_color = UIColors.INK_LINE if state == "normal" else UIColors.ON_INK
		sb.set_border_width_all(2)
		sb.content_margin_left = 12
		sb.content_margin_right = 12
		_switch.add_theme_stylebox_override(state, sb)
		_switch.add_theme_color_override("font_color" if state == "normal" else "font_" + state + "_color", UIColors.ON_INK)
		_switch.add_theme_color_override("icon_normal_color" if state == "normal" else "icon_" + state + "_color", UIColors.ON_INK)
	add_child(_switch)
	resized.connect(_arrange)


func show_athlete(w: GameWorld, f: Fighter, tab: String, group: int, key: String, original: Dictionary) -> void:
	_world = w
	_fighter = f
	_original = original
	_key = key
	_group = group if tab == "atributos" else -1
	_flag.code = f.nation
	if tab != _tab:
		_view = 1 if tab == "estilo" else 0
		_tab = tab
	_layout_key = 0
	_arrange()


func focus_measure(key: String) -> void:
	_view = 0 if key == "age" else 2
	_arrange()


func advance() -> void:
	if _fighter == null:
		return
	_view = (_view + 1) % (VIEWS.size() + 1 if _group >= 0 else VIEWS.size())
	_arrange()


func _arrange() -> void:
	queue_redraw()
	if _fighter == null or size.x < 4 or size.y < 4:
		return
	var h := size.y
	var left := floorf(size.x * 0.44)
	var area := size.x - left
	var radar := _group >= 0 and _view == 0
	_switch.text = I18n.t("Atributos" if radar else VIEWS[_view - 1 if _group >= 0 else _view]).to_upper()
	_switch.position = Vector2(22, h - 68)
	_switch.size = Vector2(minf(212, left - 28), 54)
	_flag.position = Vector2(22, h * 0.085)
	_flag.size = Vector2(36, 24)
	var next := hash([_view, _group])
	if next != _layout_key:
		_layout_key = next
		for child: Control in [_portrait, _body, _stage]:
			if is_instance_valid(child):
				child.hide()
				child.queue_free()
		_portrait = null
		_stage = null
		_body = null
		if not radar:
			var mode := _view - 1 if _group >= 0 else _view
			if mode == 0:
				_portrait = FightKit.cutout(_world, _fighter, 420)
				_portrait.custom_minimum_size = Vector2.ZERO
				add_child(_portrait)
			elif mode == 2:
				_body = BodyView.new()
				_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
				_body.live = false
				_body.ref_cm = maxi(190, _fighter.height_cm + 3)
				_body.set_fighter(_world, _fighter)
				add_child(_body)
			else:
				_stage = FighterStage.of(_world, [_fighter])
				_stage.entry = false
				_stage.need_w = 4.2
				_stage.moods[0] = "guarda" if mode == 1 else "encarada"
				add_child(_stage)
	if _portrait != null:
		var side := minf(area * 1.07, h)
		_portrait.size = Vector2(side, side)
		_portrait.position = Vector2(left + (area - side) * 0.5, (h - side) * 0.58)
	for node: Control in [_body, _stage]:
		if node != null:
			node.size = Vector2(area, h - 8)
			node.position = Vector2(left, 4)


func adjust(key: String, value: float) -> void:
	if key in Fighter.ATTRS:
		_fighter.attrs[key] = value
	elif key in ["height_cm", "reach_cm", "natural_kg"]:
		_fighter.set(key, value)
		VisualIdentity.sync(_fighter)
	elif key == "age":
		_fighter.birth_year = _world.year() - int(value) - int(_world.month() < _fighter.birth_month)
	else:
		return
	if _body != null:
		_body.ref_cm = maxi(190, _fighter.height_cm + 3)
		_body.set_fighter(_world, _fighter)
	elif _stage != null:
		_layout_key = 0
		_arrange()
	elif _portrait != null and key not in Fighter.ATTRS:
		var spec := Portraits.spec_of(_world, _fighter)
		spec.temp = true
		_portrait.setup(spec, 420)
		_portrait.custom_minimum_size = Vector2.ZERO
		_arrange()
	queue_redraw()


func _line(text: String, font: Font, px: int, color: Color, baseline: Vector2, limit: float) -> void:
	while px > 18 and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > limit:
		px -= 2
	draw_string(font, baseline, text, HORIZONTAL_ALIGNMENT_LEFT, limit, px, color)


func _draw() -> void:
	if _fighter == null or size.y < 80:
		return
	var w := size.x
	var h := size.y
	var left := w * 0.44
	var limit := left - 23
	draw_rect(Rect2(Vector2.ZERO, size), UIColors.INK)
	draw_colored_polygon(PackedVector2Array([Vector2(left + 39, 0), Vector2(w, 0), size,
		Vector2(left - 15, h)]), UIColors.INK_2)
	draw_line(Vector2(left + 39, 0), Vector2(left - 15, h), UIColors.INK_LINE, 2, true)
	for i in 3:
		var x := left + 46.0 + i * 12.0
		draw_line(Vector2(x, 0), Vector2(x - 5, 26), UIColors.L_RED, 7, true)
	var f := _fighter
	var level := I18n.t("Nível").to_upper() + "  " + str(f.level())
	var detail := "   /   ".join([level, Matchmaker.division_short(f.division).to_upper()])
	_line(detail, _caption, 22, UIColors.ON_INK, Vector2(69, h * 0.085 + 20), limit - 42)
	var lead := f.last if f.family_first else f.first
	var last := f.first if f.family_first else f.last
	if last.is_empty():
		last = lead
		lead = ""
	var compact := h < 277
	var height := minf(h - 70, 372.0)
	var y := maxf(0, (h - height - 70) * 0.5)
	_line(lead.to_upper(), _caption, 27, UIColors.ON_INK_MUTED, Vector2(22, y + height * 0.39), limit)
	_line(last.to_upper(), _name_font, mini(62, int(h * 0.18)), UIColors.ON_INK, Vector2(22, y + height * 0.62), limit)
	if _group >= 0:
		var delta := f.a(_key) - float(_original[_key])
		var desc := I18n.t(Fighter.ATTR_NAMES[_key]) + "  %d" % roundi(f.a(_key))
		if absf(delta) >= 0.5:
			desc += "  %+d" % roundi(delta)
		_line(desc, _caption, 24, UIColors.ON_INK, Vector2(22, y + height * 0.81), limit)
	else:
		var desc := Styles.describe(f) if _stage != null or f.nickname == "" else "“%s”" % f.nickname
		_line(desc, _caption, 24, UIColors.ON_INK, Vector2(22, y + height * 0.81), limit)
	if not compact:
		var club := _world.team(f.team_id)
		var info := f.record_text() + "   /   " + (club.short if club != null else I18n.t("Livre"))
		_line(info, _small, 21, UIColors.ON_INK_MUTED, Vector2(22, y + height * 0.94), limit)
	if _group >= 0 and _view == 0:
		_radar(Vector2((w + left) * 0.5, h * 0.5), minf((w - left) * 0.308, h * 0.325))


func _radar(center: Vector2, radius: float) -> void:
	var axes := PackedVector2Array()
	var old := PackedVector2Array()
	var now := PackedVector2Array()
	var keys: Array = Fighter.GROUPS[_group][1]
	for i in 6:
		var direction := Vector2.UP.rotated(i * TAU / 6.0)
		var key: String = keys[i]
		axes.append(direction * radius)
		old.append(center + axes[i] * float(_original[key]) / 100.0)
		now.append(center + axes[i] * _fighter.a(key) / 100.0)
		draw_line(center, center + axes[i], UIColors.D_LINE, 1.5, true)
		var title := I18n.t(AXES[_group][i]).to_upper()
		var x := center.x + direction.x * radius * 1.2
		var y := center.y + direction.y * radius + (-20 if i in [1, 5] else (35 if i in [2, 4] else (-11 if i == 0 else 26)))
		var span := minf(size.x - x, x - size.x * 0.44) * 2.0 - 2
		var px := 19
		while px > 16 and _caption.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > span:
			px -= 1
		draw_string(_caption, Vector2(x - span * 0.5, y), title, HORIZONTAL_ALIGNMENT_CENTER,
			span, px, UIColors.ON_INK if key == _key else UIColors.ON_INK_MUTED)
	for j in range(1, 5):
		for i in 6:
			var k := float(j) / 4.0
			draw_line(center + axes[i] * k, center + axes[(i + 1) % 6] * k, UIColors.D_LINE, 1.5, true)
	draw_colored_polygon(now, Color(UIColors.L_RED, 0.54))
	for i in 6:
		var next := (i + 1) % 6
		draw_line(old[i], old[next], Color(UIColors.ON_INK, 0.5), 2, true)
		draw_line(now[i], now[next], UIColors.INK_ACCENT, 3, true)
		draw_circle(now[i], 7 if keys[i] == _key else 3.5, UIColors.ON_INK, true, -1, true)
