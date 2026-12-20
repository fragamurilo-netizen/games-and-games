extends RefCounted
## Capas editoriais usadas pelo Início da Organização e pela agenda. Fotos são o fundo;
## nomes, cartéis, tipo de evento e situação vêm do estado da carreira.
const Flag := preload("res://scripts/ui/components/nation_flag.gd")
const MenuArt := preload("res://scripts/ui/components/menu_art.gd")
const Type := preload("res://scripts/ui/event_type_kit.gd")
const HOME := "res://assets/ui/eventos/confronto.jpg"
const AGENDA := "res://assets/ui/eventos/agenda.jpg"
const TITLES := "res://assets/ui/eventos/campeoes.jpg"
const HOME_CHAMPION := "res://assets/ui/eventos/campeoes-home-vermelho.jpg"
const ANTON := "res://assets/fonts/Anton-Regular.ttf"
static var _headline: Font

static func headline() -> Font:
	if _headline == null:
		var reserve := Fonts.ui(900.0, 72.0)
		if ResourceLoader.exists(ANTON):
			var f := FontVariation.new()
			f.base_font = load(ANTON)
			f.fallbacks = [reserve]
			_headline = f
		else:
			_headline = reserve
	return _headline

static func _background(st: Control, path: String) -> void:
	var fill := ColorRect.new()
	fill.color = Color("#15191F")
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fill.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	st.add_child(fill)
	if not ResourceLoader.exists(path, "Texture2D"):
		return
	var art := TextureRect.new()
	art.name = "UserRaster"
	art.texture = load(path)
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	st.add_child(art)

static func _label(value: String, role: String, px: int, min_px: int, ink: Color) -> Label:
	var f := Type.type_label(value, role, px, ink)
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	f.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	f.autowrap_mode = TextServer.AUTOWRAP_OFF
	f.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	f.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	if role == "headline":
		f.add_theme_font_override(&"font", headline())
		f.uppercase = true
	return UIKit.fit_font(f, min_px)

static func _fade() -> TextureRect:
	var fade := TextureRect.new()
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.29, 0.72, 1.0])
	g.colors = PackedColorArray([Color(0, 0, 0, 0.24), Color(0, 0, 0, 0.12), Color(0, 0, 0, 0.59), Color("#0D1015")])
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill_to = Vector2(0, 1)
	tex.width = 2
	tex.height = 128
	fade.texture = tex
	fade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return fade

static func _portrait(st: Control, w: GameWorld, f: Fighter, right: bool, h: int) -> void:
	var side := 0.80 if h >= 250 else 0.97
	var px := int(h * side)
	var bust := FightKit.cutout(w, f, px, right, 1.03)
	bust.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var x := 0.80 if right else 0.20
	bust.anchor_left = x
	bust.anchor_right = x
	bust.offset_left = -px * 0.50
	bust.offset_right = px * 0.50
	bust.anchor_top = 1.0
	bust.anchor_bottom = 1.0
	bust.offset_top = -px
	bust.offset_bottom = 0
	BrandBackdrop.corner_light(bust, right)
	st.add_child(bust)

## O arquivo 211011(1) era byte a byte igual ao 211011 já importado. Fundo
## dividido é exclusivo de Fight Night; placa dourada continua nos numerados/PPV.
static func event_backdrop(w: GameWorld, ev: FightEvent) -> String:
	if ev.ppv:
		return TITLES
	if Broadcast.night_kind(w, ev) == "Fight Night":
		return HOME
	return AGENDA

## Para a rota de abertura, insere por trás dos portraits existentes. Não
## substitui dados de faixa, navegação ou outros elementos do EventPoster.
static func opening_background(st: Control, path: String) -> void:
	var before := st.get_child_count()
	_background(st, path)
	if st.get_child_count() > before + 1:
		st.move_child(st.get_child(-1), 0)
	st.move_child(st.get_child(-1), 0)

static func art(w: GameWorld, ev: FightEvent, main: Bout, h: int, header: Control, compact: bool) -> Control:
	var st := Control.new()
	st.name = "AgendaMatchupRaster" if compact else "HomeMatchupRaster"
	st.clip_contents = true
	st.mouse_filter = Control.MOUSE_FILTER_IGNORE
	st.custom_minimum_size.y = h
	st.set_meta("event_id", ev.id)
	var backdrop := event_backdrop(w, ev) if compact or ev.ppv else MenuArt.ARENA
	_background(st, backdrop)
	if backdrop == MenuArt.ARENA:
		st.get_child(-1).modulate = Color(0.56, 0.57, 0.62)
	var fa: Fighter = w.fighter(main.a) if main != null else null
	var fb: Fighter = w.fighter(main.b) if main != null else null
	if fa != null and fb != null:
		_portrait(st, w, fa, false, h)
		_portrait(st, w, fb, true, h)
	st.add_child(_fade())
	var body := UIKit.vbox(2 if compact else -2)
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.alignment = BoxContainer.ALIGNMENT_END
	body.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	body.offset_left = 16
	body.offset_right = -16
	body.offset_top = 42
	body.offset_bottom = -12
	var numbered := ev.ppv
	var title := RealOrgs.title_of(w, ev, false)
	body.add_child(_label(title, "headline", 23 if compact else 30, 16, Color("#F0D58F") if numbered else Color.WHITE))
	if fa != null and fb != null:
		if compact:
			var row := UIKit.hbox(5)
			row.add_child(_label(fa.short_name(),"headline",32,15,Color.WHITE))
			var versus := _label("VS", "headline", 18, 16, Color("#D8DDE5"))
			versus.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			versus.clip_text = false
			versus.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
			row.add_child(versus)
			row.add_child(_label(fb.short_name(),"headline",32,15,Color.WHITE))
			body.add_child(row)
			body.add_child(_label("%s  ·  %s" % [fa.record_text(), fb.record_text()], "number", 18, 15, Color("#D8DDE5")))
		else:
			for fighter: Fighter in [fa, fb]:
				if fighter == fb:
					body.add_child(_label("VS", "headline", 20, 16, Color("#D8DDE5")))
				var face_name := _label(fighter.short_name(), "headline", 49, 22, Color.WHITE)
				# O nome de cartaz encolhe antes de alcançar os olhos dos atletas.
				var band := UIKit.hbox(0)
				band.add_child(UIKit.spacer())
				face_name.size_flags_stretch_ratio = 2.4
				band.add_child(face_name)
				band.add_child(UIKit.spacer())
				body.add_child(band)
			var corners := UIKit.hbox(0)
			for fighter: Fighter in [fa, fb]:
				var side := UIKit.hbox(8)
				side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				side.alignment = BoxContainer.ALIGNMENT_CENTER
				var red := fighter == fa
				var flag := Flag.make(fighter.nation, 34)
				var record := _label(fighter.record_text(), "number", 23, 16, Color.WHITE)
				record.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
				record.clip_text = false
				record.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
				var stripe := ColorRect.new()
				stripe.color = UIColors.CORNER_RED if red else UIColors.CORNER_BLUE
				stripe.custom_minimum_size = Vector2(6, 22)
				stripe.size_flags_vertical = Control.SIZE_SHRINK_CENTER
				for part: Control in ([stripe, flag, record] if red else [record, flag, stripe]):
					side.add_child(part)
				corners.add_child(side)
			body.add_child(corners)
	else:
		body.add_child(_label(I18n.t("Sem luta principal"), "headline", 34, 17, Color.WHITE))
	if not compact:
		var place := "" if ev.city.is_empty() or title.contains(ev.city) else "  ·  " + ev.city
		body.add_child(_label(UIKit.date_dots(ev.week) + place, "number", 21, 16, Color("#E7EAF0")))
	st.add_child(body)
	if header != null:
		header.mouse_filter = Control.MOUSE_FILTER_IGNORE
		header.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
		header.offset_left = 16
		header.offset_right = -16
		header.offset_top = 10
		for l: Label in header.find_children("*", "Label", true, false):
			l.add_theme_constant_override(&"outline_size", 0)
		st.add_child(header)
	return st

static func champion(w: GameWorld, f: Fighter, div: String, status: String, ink: Color, cb: Callable) -> PanelContainer:
	var box := UIKit.vbox(5)
	box.custom_minimum_size.x = 156
	var pic := Control.new()
	pic.name = "HomeChampionRaster"
	pic.custom_minimum_size = Vector2(156, 156)
	pic.clip_contents = true
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_background(pic, HOME_CHAMPION)
	var bust := FightKit.cutout(w, f, 156, false, 1.08)
	bust.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bust.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pic.add_child(bust)
	var champion_badge := Type.chip("C", Color("#E3C587"), Color("#21170A"))
	champion_badge.tooltip_text = I18n.t("Campeão")
	champion_badge.accessibility_name = I18n.t("Campeão")
	champion_badge.position = Vector2(6, 6)
	champion_badge.size = champion_badge.get_combined_minimum_size()
	pic.add_child(champion_badge)
	box.add_child(pic)
	box.add_child(_label(f.short_name(), "headline", 24, 16, UIColors.TEXT))
	box.add_child(_label(div, "body", 20, 15, UIColors.MUTED))
	var defenses := _label(Fmt.plural(maxi(0, f.title_defenses), "defesa", "defesas"), "number", 18, 15, UIColors.MUTED)
	defenses.name = "HomeChampionDefenses"
	box.add_child(defenses)
	box.set_meta("fighter_id", f.id)
	var badge := Type.chip(I18n.t(status), UIColors.SURFACE_3, ink)
	badge.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(badge)
	var frame := StyleBoxFlat.new()
	frame.bg_color = UIColors.SURFACE
	frame.border_color = UIColors.LINE
	frame.set_border_width_all(1)
	frame.set_content_margin_all(6)
	var row := UIKit.tap_row(box, cb, "Card")
	row.name = "HomeChampionCard"
	row.add_theme_stylebox_override(&"panel", frame)
	return row

static func heading(control: Control, title: String) -> Control:
	for l: Label in control.find_children("*", "Label", true, false):
		if l.text.nocasecmp_to(title) == 0:
			l.add_theme_font_override(&"font", headline())
			l.add_theme_font_size_override(&"font_size", UITokens.F_SECTION)
			l.add_theme_constant_override(&"outline_size", 0)
	return control
