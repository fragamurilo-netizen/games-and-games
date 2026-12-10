class_name EventPoster
extends PanelContainer
## Cartaz da noite no topo do evento (1.24.0), como a arte oficial de uma organização grande:
## fundo preto com a cor da casa vindo de baixo e faixas inclinadas, o logo (oficial no UFC
## licenciado), o tipo de noite, o nome do evento na fonte da casa, os dois da luta principal
## recortados e frente a frente, o cinturão em jogo e a grade da transmissão em horário local.

var ident: Dictionary = {}
var _accent := UIColors.GOLD


static func make(w: GameWorld, ev: FightEvent) -> EventPoster:
	var p := EventPoster.new()
	p._build(w, ev)
	return p


func _build(w: GameWorld, ev: FightEvent) -> void:
	ident = Promotions.identity(w, ev)
	var ufc := OrgMarks.logo(ident) != null
	_accent = OrgMarks.UFC_GOLD if ufc else UIColors.GOLD
	if OrgEmblems.has(String(ident.get("key", ""))):
		# Circuito: o destaque é a segunda cor da casa (o dourado do Imperium, o amarelo do Condor).
		var c1: Color = ident.get("c1", UIColors.GOLD)
		var c2: Color = ident.get("c2", UIColors.GOLD)
		_accent = c2 if c2.get_luminance() > 0.45 else c1.lightened(0.35)
	add_theme_stylebox_override(&"panel", StyleBoxEmpty.new())
	var bg := _Bg.new()
	bg.poster = self
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	var title_font := OrgMarks.title_font(ident, BrandLogo.font(900.0, 112.0))
	var v := UIKit.vbox(UITokens.S1)
	# Topo: logo e o tipo de noite.
	var top := UIKit.hbox(8)
	var tex := OrgMarks.logo(ident, true)
	if tex != null:
		var tr := TextureRect.new()
		tr.texture = tex
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.custom_minimum_size = Vector2(26.0 * OrgMarks.aspect(tex), 26.0)
		tr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		top.add_child(tr)
	else:
		top.add_child(OrgBadge.make(ident, 30.0))
	top.add_child(UIKit.spacer())
	var short := OrgMarks.short_event_name(ident, ev.name)
	var kind_t := Broadcast.night_kind(w, ev)
	# "Fight Night" já está no nome: a etiqueta não repete.
	if not short.to_lower().contains(kind_t.to_lower()):
		var kind := UIKit.label(kind_t.to_upper(), "Caps")
		kind.add_theme_color_override(&"font_color", _accent)
		top.add_child(kind)
	v.add_child(top)
	var name_l := UIKit.label(short.to_upper(), "")
	name_l.add_theme_font_override(&"font", title_font)
	name_l.add_theme_font_size_override(&"font_size", 34)
	name_l.add_theme_color_override(&"font_color", Color.WHITE)
	name_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	v.add_child(name_l)
	# Luta principal: os dois recortados, frente a frente, com os sobrenomes entre eles.
	var main: Bout = null
	for b: Bout in Card.bouts(w, ev):
		if b.main_event:
			main = b
			break
	if main != null and w.fighter(main.a) != null and w.fighter(main.b) != null:
		var fa := w.fighter(main.a)
		var fb := w.fighter(main.b)
		var row := UIKit.hbox(0)
		row.add_child(FightKit.cutout(w, fa, 118, false, 1.3))
		var mid := UIKit.vbox(-2)
		mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mid.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		for i in 3:
			var t := fa.last if i == 0 else ("VS" if i == 1 else fb.last)
			if t == "":
				t = (fa if i == 0 else fb).short_name()
			var l := UIKit.label(t.to_upper(), "")
			l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			l.add_theme_font_override(&"font", title_font if i == 1 else RosterKit.name_font(w))
			l.add_theme_font_size_override(&"font_size", 16 if i == 1 else 27)
			l.add_theme_color_override(&"font_color", _accent if i == 1 else Color.WHITE)
			l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			mid.add_child(l)
		var belt := ("Cinturão %s" % Matchmaker.division_name(main.division)) if main.title else ("Luta principal · %s" % Matchmaker.division_name(main.division))
		var bl := UIKit.label(belt.to_upper(), "Caps")
		bl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		bl.add_theme_color_override(&"font_color", _accent if main.title else UIColors.MUTED)
		bl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		mid.add_child(UIKit.margin(bl, 0, 4, 0, 0))
		row.add_child(mid)
		row.add_child(FightKit.cutout(w, fb, 118, true, 1.3))
		v.add_child(row)
	# Rodapé: data e sede, grade da transmissão e a semana da luta.
	var venue := Promotions.venue(w, ev)
	var where := ("%s, %s" % [venue, ev.city]) if venue != "" else ("%s, %s" % [ev.city, DataDB.nation_name(ev.nation)])
	var when := UIKit.label("%s · %s" % [GameWorld.fight_date_text(ev.week), where], "Meta")
	when.add_theme_color_override(&"font_color", Color.WHITE)
	when.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	v.add_child(when)
	if not ev.done:
		var sched := UIKit.label(Broadcast.schedule_line(ev) + " " + I18n.t("(hora local)"), "Small")
		sched.add_theme_color_override(&"font_color", _accent)
		v.add_child(sched)
		v.add_child(UIKit.label(Broadcast.week_line(w, ev), "Small", true))
	add_child(UIKit.margin(v, 14, 12, 14, 12))


## Fundo do cartaz: preto, a cor da casa subindo de baixo, faixas inclinadas e o canto cortado
## de octógono, com a linha fina da cor de destaque em cima.
class _Bg:
	extends Control
	var poster: EventPoster

	func _ready() -> void:
		set_anchors_preset(Control.PRESET_FULL_RECT)

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var c1: Color = poster.ident.get("c1", UIColors.GOLD)
		var cut := 14.0
		var shape := PackedVector2Array([Vector2(cut, 0), Vector2(w, 0), Vector2(w, h - cut), Vector2(w - cut, h), Vector2(0, h), Vector2(0, cut)])
		draw_colored_polygon(shape, Color("#0B0B0D"))
		# A cor da casa sobe de baixo, como a luz de palco do cartaz.
		var glow := PackedColorArray([Color(c1, 0.0), Color(c1, 0.0), Color(c1.darkened(0.2), 0.55), Color(c1.darkened(0.2), 0.55)])
		RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), PackedInt32Array([0, 1, 2, 0, 2, 3]),
			PackedVector2Array([Vector2(0, h * 0.35), Vector2(w, h * 0.35), Vector2(w, h - cut), Vector2(0, h)]), glow)
		# Faixas inclinadas (15°) atrás dos lutadores.
		var sl := h * 0.27
		for k in 3:
			var x := w * (0.56 + 0.1 * float(k))
			var bw := 10.0 + 8.0 * float(k)
			draw_colored_polygon(PackedVector2Array([Vector2(x + sl, 0), Vector2(x + sl + bw, 0), Vector2(x + bw - sl * 2.7, h), Vector2(x - sl * 2.7, h)]),
				Color(1, 1, 1, 0.035 + 0.015 * float(k)))
		# O emblema do circuito, grande e apagado, no alto à direita.
		var key := String(poster.ident.get("key", ""))
		if OrgEmblems.has(key):
			OrgEmblems.draw(self, key, Vector2(w * 0.84, h * 0.2), h * 0.22, c1, poster.ident.get("c2", c1), Color(1, 1, 1, 0.07))
		draw_line(Vector2(cut, 1), Vector2(w, 1), poster._accent, 2.0)
		draw_line(Vector2(0, h - 1), Vector2(w - cut, h - 1), Color(c1, 0.9), 3.0)
