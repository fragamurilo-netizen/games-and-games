extends Control
## O cartaz inteiro da noite (4.21.0), em pé, como a peça que vai para a rua: a arte própria do
## evento, os dois da principal, o cinturão ou a rixa em jogo, o resto do card e onde é.

const NightArt := preload("res://scripts/ui/night_art/night_art.gd")
const Figure := preload("res://scripts/ui/night_art/night_figure.gd")
const Type := preload("res://scripts/ui/night_art/night_type.gd")
const Editorial := preload("res://scripts/ui/event_type_kit.gd")
const RATIO := 1.48
const SPARE := 0.26
var _ident: Dictionary = {}
var _plan: Dictionary = {}
var _face: Font


static func open(w: GameWorld, ev: FightEvent) -> void:
	if UIManager.has_modal():
		return
	var room := UILayout.viewport
	var wide := minf(minf(room.x - 40.0, 560.0), (room.y - 210.0) / RATIO)
	var v := UIKit.vbox(UITokens.S2)
	var hold := CenterContainer.new()
	hold.add_child(make(w, ev, maxf(220.0, wide)))
	v.add_child(hold)
	v.add_child(UIKit.button("Fechar", "GhostButton", UIManager.close_modal))
	UIManager.show_modal(v)


static func make(w: GameWorld, ev: FightEvent, wide: float) -> Control:
	var p := new() as Control
	p._build(w, ev, Vector2(wide, roundf(wide * RATIO)))
	return p


func _build(w: GameWorld, ev: FightEvent, s: Vector2) -> void:
	name = "NightPoster"
	custom_minimum_size = s
	size = s
	clip_contents = true
	mouse_filter = MOUSE_FILTER_IGNORE
	_ident = Promotions.identity(w, ev)
	_face = Editorial.font("headline", _ident)
	var card := Card.bouts(w, ev)
	var main: Bout = card.back() if not card.is_empty() else null
	_plan = NightArt.mount(self, w, ev, main)
	var fa: Fighter = w.fighter(main.a) if main != null else null
	var fb: Fighter = w.fighter(main.b) if main != null else null
	if fa == null or fb == null:
		add_child(_fade(_plan, 0.61))
		_text(I18n.t("Sem luta principal"), Rect2(0.08, 0.70, 0.84, 0.05), Color.WHITE)
	else:
		_compose(w, card, fa, fb)
		var double := int(_plan.layout) == NightArt.Layout.DOUBLE
		_text(stake(main, _plan), Rect2(0.10, 0.572 if double else 0.873, 0.80, 0.0165), _plan.accent, Type.Way.FLAT, true)
		_rest(w, card, 3 if double else 2, 0.858 if double else 0.900)
	_crest(w, ev)
	var place := UIKit.date_dots(ev.week)
	for it: String in [Promotions.venue(w, ev), ev.city]:
		if not it.is_empty() and not place.contains(it):
			place += "  ·  " + it
	var tab := ColorRect.new()
	tab.color = _plan.accent
	tab.position = Vector2(s.x * 0.10, s.y * 0.951)
	tab.size = Vector2(s.x * 0.80, s.y * 0.030)
	tab.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(tab)
	_text(place, Rect2(0.13, 0.9585, 0.74, 0.0155), Color("#0B0D12"), Type.Way.FLAT, true)


## Cada composição diz onde ficam os dois, em que pose e tinta, e como os nomes entram.
func _compose(w: GameWorld, card: Array, fa: Fighter, fb: Fighter) -> void:
	var left: Color = _plan.left
	var right: Color = _plan.right
	var accent: Color = _plan.accent
	var tone := int(_plan.tone)
	var a := fa.short_name()
	var b := fb.short_name()
	# Quem domina o cartaz entra por último, por cima do ombro do outro.
	var lead := int(_plan.star) == 0
	var cinema := Figure.Grade.CINEMA
	match int(_plan.layout):
		NightArt.Layout.FACEOFF:
			var g := Figure.Grade.WASH if tone == 1 else cinema
			_pair(w, fa, fb, Figure.Pose.STARE, 0.25, Rect2(-0.06, 0.115, 0.66, 0.62), g, lead)
			add_child(_fade(_plan, 0.64))
			_text(a, Rect2(0.05, 0.655, 0.90, 0.083), Color.WHITE)
			_text("VS", Rect2(0.44, 0.749, 0.12, 0.018), accent)
			_text(b, Rect2(0.05, 0.777, 0.90, 0.083), Color.WHITE)
		NightArt.Layout.COLUMN:
			_pair(w, fa, fb, Figure.Pose.STARE, 0.27, Rect2(-0.16, 0.12, 0.66, 0.66), Figure.Grade.MONO if tone == 0 else cinema, lead)
			add_child(_fade(_plan, 0.74))
			_band(Rect2(0.435, 0.0, 0.13, 0.86), Color(0.02, 0.024, 0.032, 0.80))
			_text(a, Rect2(0.455, 0.505, 0.09, 0.345), Color.WHITE, Type.Way.RISE)
			_text("VS", Rect2(0.465, 0.480, 0.07, 0.015), accent)
			_text(b, Rect2(0.455, 0.125, 0.09, 0.345), Color.WHITE, Type.Way.RISE)
		NightArt.Layout.SIDES:
			_pair(w, fa, fb, Figure.Pose.FRONT, 0.33, Rect2(0.0, 0.13, 0.60, 0.68), cinema if tone < 2 else Figure.Grade.WASH, lead, 0.07)
			add_child(_fade(_plan, 0.74))
			_text(a, Rect2(0.035, 0.13, 0.085, 0.70), Color.WHITE, Type.Way.TOWER)
			_text(b, Rect2(0.880, 0.13, 0.085, 0.70), Color.WHITE, Type.Way.TOWER)
		NightArt.Layout.GIANT:
			_text(a, Rect2(0.04, 0.125, 0.92, 0.125), accent)
			_pair(w, fa, fb, Figure.Pose.GUARD, 0.46, Rect2(-0.03, 0.155, 0.62, 0.60), cinema, lead, 0.02)
			add_child(_fade(_plan, 0.70))
			_text(b, Rect2(0.04, 0.728, 0.92, 0.125), Color.WHITE)
		NightArt.Layout.SLANT:
			_split(left, right)
			_figure(w, fa, false, Figure.Pose.GUARD, 0.44, Rect2(-0.12, 0.10, 0.74, 0.60), Figure.Grade.WASH, left)
			_figure(w, fb, true, Figure.Pose.GUARD, 0.44, Rect2(0.38, 0.22, 0.74, 0.60), Figure.Grade.WASH, right)
			add_child(_fade(_plan, 0.77))
			for i in 2:
				var t := _text(a if i == 0 else b, Rect2(0.05 if i == 0 else 0.33, 0.665 if i == 0 else 0.765, 0.62, 0.068), Color("#0C0E13"))
				t.plate = Color("#F4F1EA") if i == 0 else accent
				t.rotation = -0.085
		NightArt.Layout.PRINT:
			_band(Rect2(0, 0, 1, 1), Color(accent.lerp(left, 0.35), 0.93))
			_text(a + " " + b, Rect2(0, 0.0, 1, 0.80), Color(left.darkened(0.45), 0.30), Type.Way.WALL)
			_pair(w, fa, fb, Figure.Pose.STARE if tone < 2 else Figure.Pose.GUARD, 0.32 if tone < 2 else 0.46, Rect2(-0.10, 0.13, 0.66, 0.64), Figure.Grade.DOTS, lead)
			add_child(_fade(_plan, 0.72))
			_text(a, Rect2(0.05, 0.680, 0.90, 0.078), Color.WHITE)
			_text(b, Rect2(0.05, 0.775, 0.90, 0.078), accent)
		NightArt.Layout.MONO:
			var paint: Color = right if right.get_luminance() > left.get_luminance() else left
			paint = Color.from_hsv(paint.h, maxf(paint.s, 0.55), 0.86)
			_band(Rect2(0, 0, 1, 1), Color(paint, 0.88))
			_pair(w, fa, fb, Figure.Pose.FRONT if tone < 2 else Figure.Pose.GUARD, 0.33 if tone < 2 else 0.45, Rect2(-0.07, 0.12, 0.68, 0.70), Figure.Grade.MONO, lead, 0.04)
			add_child(_fade(_plan, 0.80))
			for i in 2:
				var t := _text(a if i == 0 else b, Rect2(0.05, 0.655 + 0.103 * i, 0.90, 0.088), Color.WHITE if i == 0 else paint.lightened(0.25))
				t.edge = Color(0, 0, 0, 0.75)
		NightArt.Layout.DOUBLE:
			_pair(w, fa, fb, Figure.Pose.STARE, 0.27, Rect2(-0.05, 0.10, 0.62, 0.46), cinema, lead)
			add_child(_fade(_plan, 0.60))
			_text(a, Rect2(0.04, 0.480, 0.44, 0.062), Color.WHITE)
			_text(b, Rect2(0.52, 0.480, 0.44, 0.062), Color.WHITE)
			_text("VS", Rect2(0.47, 0.550, 0.06, 0.012), accent)
			_second(w, card)
		_:
			var ground := left.lerp(right, 0.5).darkened(0.80)
			_band(Rect2(0, 0, 1, 1), Color(ground, 0.55))
			_ornate(accent)
			_pair(w, fa, fb, Figure.Pose.FRONT if tone < 2 else Figure.Pose.STARE, 0.34 if tone < 2 else 0.30, Rect2(0.03, 0.125, 0.58, 0.61), Figure.Grade.DUO if tone == 3 else cinema, lead, 0.05)
			add_child(_fade(_plan, 0.67))
			_text(a, Rect2(0.10, 0.690, 0.80, 0.072), Color.WHITE)
			_text(b, Rect2(0.10, 0.782, 0.80, 0.072), Color.WHITE)


## Os dois do mesmo tamanho e espelhados. O destaque da noite ganha quadro maior e fica na frente.
func _pair(w: GameWorld, fa: Fighter, fb: Fighter, pose: int, span: float, box: Rect2, grade: int, lead: bool, drop := 0.0) -> void:
	for i: int in ([1, 0] if lead else [0, 1]):
		var k := NightArt.frame(_plan, i == 1).x
		var area := Rect2(box.position.x if i == 0 else 1.0 - box.position.x - box.size.x, box.position.y, box.size.x, box.size.y)
		var grown := area.size * k
		area = Rect2(area.position.x + (area.size.x - grown.x) * (0.0 if i == 0 else 1.0), area.end.y - grown.y, grown.x, grown.y)
		if (i == 1) == lead and drop > 0.0:
			area.position.y -= drop
		_figure(w, fa if i == 0 else fb, i == 1, pose, span, area, grade, _plan.left if i == 0 else _plan.right)


func _figure(w: GameWorld, f: Fighter, right: bool, pose: int, span: float, box: Rect2, grade: int, color: Color) -> void:
	if AppSettings.poster_art != "3d":
		_photo(w, f, right, box, grade, color)
		return
	# O quadro é mais largo que a vaga: ombro e luva não podem acabar numa linha reta.
	box = Rect2(box.position.x - box.size.x * SPARE, box.position.y, box.size.x * (1.0 + SPARE * 2.0), box.size.y)
	var t := Figure.make(w, f, right, pose, span, box.size * size)
	t.position = box.position * size
	t.ink(grade, color, _plan.accent)
	add_child(t)


## A foto ou o retrato no lugar do boneco: a mesma vaga, com o busto apoiado no pé dela.
func _photo(w: GameWorld, f: Fighter, right: bool, box: Rect2, grade: int, color: Color) -> void:
	var spot := Rect2(box.position * size, box.size * size)
	var px := int(minf(spot.size.y, spot.size.x * 1.22))
	var bust := FightKit.cutout(w, f, px, right, 1.0)
	bust.mouse_filter = MOUSE_FILTER_IGNORE
	bust.position = Vector2(spot.get_center().x - px * 0.5, spot.end.y - px)
	bust.size = Vector2(px, px)
	if grade in [Figure.Grade.WASH, Figure.Grade.DUO, Figure.Grade.DOTS]:
		bust.modulate = Color.WHITE.lerp(color.lightened(0.45), 0.42)
	elif grade == Figure.Grade.MONO:
		bust.modulate = Color(0.86, 0.87, 0.90)
	NightArt.light(bust, _plan, right)
	add_child(bust)


## Segunda luta da noite, menor, embaixo da principal.
func _second(w: GameWorld, card: Array) -> void:
	if card.size() < 2:
		return
	var b: Bout = card[card.size() - 2]
	var fa := w.fighter(b.a)
	var fb := w.fighter(b.b)
	if fa == null or fb == null:
		return
	_band(Rect2(0.06, 0.602, 0.88, 0.0022), Color(_plan.accent, 0.9))
	_figure(w, fa, false, Figure.Pose.FRONT, 0.29, Rect2(0.02, 0.615, 0.38, 0.225), Figure.Grade.CINEMA, _plan.left)
	_figure(w, fb, true, Figure.Pose.FRONT, 0.29, Rect2(0.60, 0.615, 0.38, 0.225), Figure.Grade.CINEMA, _plan.right)
	_text(fa.short_name(), Rect2(0.33, 0.675, 0.34, 0.036), Color.WHITE)
	_text("VS", Rect2(0.47, 0.725, 0.06, 0.012), _plan.accent)
	_text(fb.short_name(), Rect2(0.33, 0.750, 0.34, 0.036), Color.WHITE)


## O resto do card em duas colunas, da co-principal para baixo.
func _rest(w: GameWorld, card: Array, from_top: int, y: float) -> void:
	var slot := 0
	for i in range(card.size() - from_top, maxi(-1, card.size() - from_top - 4), -1):
		var a := w.fighter(card[i].a)
		var b := w.fighter(card[i].b)
		if a == null or b == null:
			continue
		_text("%s x %s" % [a.short_name(), b.short_name()], Rect2(0.06 + 0.45 * (slot % 2), y + 0.024 * (slot / 2), 0.43, 0.0145), Color("#E3E7EE"))
		slot += 1


## A marca da casa numa aba no topo, com o nome da noite logo abaixo.
func _crest(w: GameWorld, ev: FightEvent) -> void:
	var s := size
	var tab := ColorRect.new()
	tab.color = Color("#090B10")
	tab.position = Vector2(s.x * 0.36, 0)
	tab.size = Vector2(s.x * 0.28, s.y * 0.072)
	tab.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(tab)
	var logo := OrgMarks.logo(_ident, true)
	if logo == null:
		logo = OrgLook.mark(OrgLook.of(_ident), 256)
	if logo != null:
		var mark := TextureRect.new()
		mark.texture = logo
		mark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		mark.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		mark.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		mark.mouse_filter = MOUSE_FILTER_IGNORE
		mark.position = Vector2(s.x * 0.39, s.y * 0.012)
		mark.size = Vector2(s.x * 0.22, s.y * 0.048)
		add_child(mark)
	var title := RealOrgs.title_of(w, ev, false)
	if OrgMarks.logo(_ident) != null:
		title = OrgMarks.short_event_name(_ident, title)
	var t := _text(title, Rect2(0.12, 0.080, 0.76, 0.030 if title.is_valid_int() else 0.022), Color.WHITE)
	t.edge = Color(0, 0, 0, 0.6)


func _text(value: String, box: Rect2, color: Color, way := Type.Way.FLAT, small := false) -> Control:
	var t := Type.make(value, Editorial.font("label", _ident) if small else _face, Rect2(box.position * size, box.size * size), color, way)
	add_child(t)
	return t


func _band(box: Rect2, color: Color) -> void:
	var r := ColorRect.new()
	r.color = color
	r.mouse_filter = MOUSE_FILTER_IGNORE
	r.position = box.position * size
	r.size = box.size * size
	add_child(r)


## Corte na diagonal: a cor de cada canto toma metade do cartaz.
func _split(left: Color, right: Color) -> void:
	var c := Control.new()
	c.mouse_filter = MOUSE_FILTER_IGNORE
	c.size = size
	c.draw.connect(func():
		var s := size
		c.draw_colored_polygon(PackedVector2Array([Vector2.ZERO, Vector2(s.x * 0.74, 0), Vector2(s.x * 0.26, s.y), Vector2(0, s.y)]), Color(left.darkened(0.25), 0.80))
		c.draw_colored_polygon(PackedVector2Array([Vector2(s.x * 0.74, 0), Vector2(s.x, 0), s, Vector2(s.x * 0.26, s.y)]), Color(right.darkened(0.25), 0.80))
		c.draw_line(Vector2(s.x * 0.74, 0), Vector2(s.x * 0.26, s.y), Color("#F4F1EA"), s.x * 0.012, true))
	add_child(c)


## Moldura de noite especial: filetes e volutas nos cantos, desenhados aqui.
func _ornate(gold: Color) -> void:
	var c := Control.new()
	c.mouse_filter = MOUSE_FILTER_IGNORE
	c.size = size
	c.draw.connect(func():
		var s := size
		for step in 3:
			var d := s.x * (0.045 + 0.014 * step)
			c.draw_rect(Rect2(d, d, s.x - d * 2.0, s.y * 0.86 - d), Color(gold, 0.95 - step * 0.28), false, maxf(1.0, s.x * 0.006 / (step + 1)))
		for corner in 4:
			var at := Vector2(s.x * 0.06 if corner % 2 == 0 else s.x * 0.94, s.x * 0.06 if corner < 2 else s.y * 0.86 - s.x * 0.015)
			var sx := 1.0 if corner % 2 == 0 else -1.0
			var sy := 1.0 if corner < 2 else -1.0
			for ring in 4:
				var line := PackedVector2Array()
				for i in 25:
					var turn := TAU * 0.85 * i / 24.0 + ring * 0.5
					var r := s.x * (0.020 + 0.026 * ring) * (1.0 - 0.62 * i / 24.0)
					line.append(at + Vector2((0.030 + 0.036 * ring) * s.x * sx, 0.034 * s.x * sy * (1 + ring % 2)) + Vector2(cos(turn) * sx, sin(turn) * sy) * r)
				c.draw_polyline(line, Color(gold, 0.85 - ring * 0.12), maxf(1.0, s.x * 0.0042), true))
	add_child(c)


## O que está em jogo, em uma linha: cinturão, revanche, rixa ou só a principal.
static func stake(b: Bout, plan: Dictionary) -> String:
	var div := Matchmaker.division_title(b.division)
	if b.title:
		return I18n.t("Cinturão") + "  ·  " + div
	if b.interim:
		return I18n.t("Cinturão interino") + "  ·  " + div
	if bool(plan.again):
		return I18n.t("Revanche") + "  ·  " + div
	if bool(plan.feud):
		return I18n.t("Acerto de contas") + "  ·  " + div
	return "%s  ·  %d rounds" % [div, b.rounds]


## O pé escurece para nomes e card; `edge` é onde o chão já está fechado.
func _fade(plan: Dictionary, edge: float) -> TextureRect:
	var g := Gradient.new()
	var ground: Color = plan.left.lerp(plan.right, 0.5).darkened(0.86)
	g.offsets = PackedFloat32Array([0.0, 0.13, edge - 0.17, edge + 0.05, 1.0])
	g.colors = PackedColorArray([Color(ground, 0.70), Color(ground, 0.0), Color(ground, 0.0), Color(ground, 0.94), ground])
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.fill_to = Vector2(0, 1)
	tex.width = 2
	tex.height = 256
	var r := TextureRect.new()
	r.texture = tex
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.mouse_filter = MOUSE_FILTER_IGNORE
	r.set_anchors_preset(PRESET_FULL_RECT)
	return r
