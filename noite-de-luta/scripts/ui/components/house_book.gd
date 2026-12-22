extends RefCounted
## O livro de uma organização na página dela (3.65.0, ver Houses): campeões por categoria, ranking,
## próxima disputa, linhagem do cinturão e quem chegou ou saiu. Usa as cores do site da casa.

const LINEAGE_ROWS := 6
const ENDS := {"perdeu": "perdeu para %s", "ufc": "foi para o UFC", "saiu": "deixou a organização", "vago": "deixou vago", "unificou": "unificou",
	"peso": "não bateu o peso", "categoria": "mudou de categoria", "aposentou": "se aposentou", "lesao": "lesão", "tirado": "perdeu o posto", "inativo": "parado"}


static func _text(value: String, color: Color, px: int, weight := 600.0, wrap := false) -> Label:
	var l := UIKit.colored(value, color, "", wrap)
	l.add_theme_font_override(&"font", BrandLogo.font(weight, 96))
	l.add_theme_font_size_override(&"font_size", px)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l if wrap else UIKit.fit_font(l, 16)


static func _name(value: String, color: Color, px: int) -> Label:
	var l := _text(value, color, px, 760.0)
	l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	return l


## Em página escura o recorte ganha um fundo próprio: a silhueta preta de quem está sem foto sumia.
static func _face(w: GameWorld, f: Fighter, px: int, ink: Color) -> Control:
	var cut := FightKit.cutout(w, f, px)
	if ink.get_luminance() < 0.5:
		return cut
	var back := PanelContainer.new()
	var box := StyleBoxFlat.new()
	box.bg_color = Color(ink, 0.14)
	back.add_theme_stylebox_override("panel", box)
	back.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	back.add_child(cut)
	return back


static func _line(ink: Color) -> Control:
	var line := ColorRect.new()
	line.color = Color(ink, 0.12)
	line.custom_minimum_size.y = 1
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return line


static func _tap(inner: Control, cb: Callable) -> Control:
	var p := UIKit.tap_row(UIKit.margin(inner, 0, 10, 0, 10), cb)
	p.add_theme_stylebox_override(&"panel", StyleBoxEmpty.new())
	return p


## As categorias na letra da página: a barra de abas do jogo some no fundo claro de alguns sites.
static func tabs(options: Array, selected: String, cb: Callable, ink: Color, accent: Color) -> Control:
	var sc := ScrollContainer.new()
	sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	sc.custom_minimum_size.y = 58
	var row := UIKit.hbox(4)
	var open: Button = null
	for it: Array in options:
		var on := String(it[0]) == selected
		var b := Button.new()
		b.text = String(it[1]).to_upper()
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(0, 54)
		b.add_theme_font_override(&"font", BrandLogo.font(780.0 if on else 640.0, 88))
		b.add_theme_font_size_override(&"font_size", 21)
		var st := StyleBoxFlat.new()
		st.bg_color = Color.TRANSPARENT
		st.content_margin_left = 12
		st.content_margin_right = 12
		st.border_width_bottom = 4 if on else 1
		st.border_color = accent if on else Color(ink, 0.2)
		for sname: StringName in [&"normal", &"hover", &"pressed", &"focus", &"hover_pressed"]:
			b.add_theme_stylebox_override(sname, st)
		for cname: StringName in [&"font_color", &"font_hover_color", &"font_pressed_color", &"font_focus_color", &"font_hover_pressed_color"]:
			b.add_theme_color_override(cname, ink if on else Color(ink, 0.62))
		b.pressed.connect(cb.bind(String(it[0])))
		row.add_child(b)
		if on:
			open = b
	sc.add_child(row)
	if open != null:
		sc.ready.connect(func() -> void:
			await sc.get_tree().process_frame
			if is_instance_valid(sc) and is_instance_valid(open):
				sc.ensure_control_visible(open))
	return sc


static func month_of(wk: int) -> String:
	var d := GameWorld.date_of(wk)
	return "%s %d" % [Fmt.month(int(d.month)), int(d.year)]


## "2 defesas · desde mar 2026"
static func reign_line(w: GameWorld, code: String, div: String, is_interim := false) -> String:
	var r := Houses.reign_of(w, code, div, is_interim)
	if r.is_empty():
		return ""
	var n := int(r.get("d", 0))
	return I18n.t("%s · desde %s") % [Fmt.plural(n, "defesa", "defesas") if n > 0 else I18n.t("Sem defesas"), month_of(int(r.s))]


## A disputa marcada da categoria, ou null.
static func booked(w: GameWorld, code: String, div: String) -> Bout:
	var belt := Houses.belt_of(code)
	var best: Bout = null
	for b: Bout in w.bouts.values():
		if b.status != "marcada" or b.division != div:
			continue
		if b.belt == belt or (code == "one" and b.lg == "zen:t") or (code == "pfl" and b.lg == "vfl:f"):
			if best == null or b.week < best.week:
				best = b
	return best


static func _versus(w: GameWorld, b: Bout) -> String:
	return "%s vs %s" % [w.fighter(b.a).short_name(), w.fighter(b.b).short_name()]


## Uma linha por categoria. `pick` recebe a categoria tocada.
static func champions(w: GameWorld, code: String, ink: Color, accent: Color, pick: Callable) -> Control:
	var v := UIKit.vbox(0)
	for div: String in Houses.divisions(w, code):
		var champ := Houses.champion(w, code, div)
		v.add_child(_tap(_holder(w, code, div, champ, false, ink, accent), pick.bind(div)))
		var it := Houses.interim(w, code, div)
		if it != null:
			v.add_child(_tap(_holder(w, code, div, it, true, ink, accent), pick.bind(div)))
		v.add_child(_line(ink))
	return v


## O dono do cinturão aberto na página da categoria: toca e vai para a ficha dele.
static func holder(w: GameWorld, code: String, div: String, f: Fighter, is_interim: bool, ink: Color, accent: Color) -> Control:
	var row := _holder(w, code, div, f, is_interim, ink, accent, true)
	return _tap(row, UIManager.push.bind("fighter", {"id": f.id})) if f != null else row


static func _holder(w: GameWorld, code: String, div: String, f: Fighter, is_interim: bool, ink: Color, accent: Color, alone := false) -> Control:
	var row := UIKit.hbox(14)
	var title := Matchmaker.division_short(div)
	if is_interim:
		title = I18n.t("Interina" if f.is_female() else "Interino")
	elif alone:
		title = I18n.t("Vago" if f == null else ("Campeã" if f.is_female() else "Campeão"))
	var tag := _text(title, accent if not is_interim else Color(ink, 0.7), 20, 760.0)
	tag.custom_minimum_size.x = 118
	tag.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(tag)
	var copy := UIKit.vbox(2)
	copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	copy.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var next := booked(w, code, div)
	if f != null:
		row.add_child(_face(w, f, 84, ink))
		copy.add_child(_name(f.display_name(), ink, 27))
		copy.add_child(_text(reign_line(w, code, div, is_interim), Color(ink, 0.72), 20))
	else:
		copy.add_child(_text(I18n.t("Cinturão vago"), Color(ink, 0.8), 25, 700.0))
		var queue := Houses.ranking(w, code, div)
		if next == null and not queue.is_empty():
			copy.add_child(_text(I18n.t("Primeiro da fila: %s") % w.fighter(queue[0]).short_name(), Color(ink, 0.72), 20))
	if next != null and not is_interim:
		copy.add_child(_text("%s · %s" % [_versus(w, next), GameWorld.fight_date_text(next.week, false)], accent, 20, 680.0))
	row.add_child(copy)
	row.add_child(UIKit.icon_rect("forward", 22, Color(ink, 0.5)))
	return row


## A fila publicada da categoria.
static func ranking(w: GameWorld, code: String, div: String, ink: Color, accent: Color) -> Control:
	var v := UIKit.vbox(0)
	var ids := Houses.ranking(w, code, div).slice(0, int(Houses.RANK_KEEP[Houses.level_of(code)]))
	var it := Houses.interim(w, code, div)
	var pos := 0
	for id: int in ids:
		var f := w.fighter(id)
		if f == null:
			continue
		pos += 1
		var row := UIKit.hbox(14)
		var num := _text(I18n.t("INT") if f == it else str(pos), accent, 30 if f != it else 20, 780.0)
		num.custom_minimum_size.x = 48
		num.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		num.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(num)
		row.add_child(_face(w, f, 76, ink))
		var copy := UIKit.vbox(3)
		copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		copy.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		copy.add_child(_name(f.display_name(), ink, 25))
		var under := UIKit.hbox(5)
		var rec := _text(f.record_text(), Color(ink, 0.72), 20)
		rec.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		rec.custom_minimum_size.x = 92
		under.add_child(rec)
		for res in AthleteKit.recent_results(w, f):
			under.add_child(AthleteKit.result_square(res, 22))
		copy.add_child(under)
		row.add_child(copy)
		var fl := UIKit.flag(f.nation, 36)
		fl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(fl)
		v.add_child(_tap(row, UIManager.push.bind("fighter", {"id": id})))
		v.add_child(_line(ink))
	if pos == 0:
		v.add_child(_text(I18n.t("Categoria sem fila agora."), Color(ink, 0.72), 21))
	return v


## Um atleta do elenco na tinta do site (a linha comum do jogo some nos fundos claros).
static func athlete(w: GameWorld, f: Fighter, line: String, place: String, ink: Color, accent: Color) -> Control:
	var row := UIKit.hbox(14)
	if place != "":
		var num := _text(place, accent, 28, 780.0)
		num.custom_minimum_size.x = 44
		num.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		num.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(num)
	row.add_child(_face(w, f, 84, ink))
	var copy := UIKit.vbox(3)
	copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	copy.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var top := UIKit.hbox(9)
	var fl := UIKit.flag(f.nation, 30)
	fl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(fl)
	top.add_child(_name(f.display_name(), ink, 25))
	copy.add_child(top)
	copy.add_child(_text(line, Color(ink, 0.72), 19))
	var under := UIKit.hbox(5)
	for res in AthleteKit.recent_results(w, f):
		under.add_child(AthleteKit.result_square(res, 22))
	under.add_child(_text(Styles.describe(f), Color(ink, 0.6), 17))
	copy.add_child(under)
	row.add_child(copy)
	var lv := UIKit.badge(str(f.level()), UIColors.attr_color(f.level()))
	lv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	lv.tooltip_text = I18n.t("Nível geral")
	row.add_child(lv)
	var v := UIKit.vbox(0)
	v.add_child(_tap(row, UIManager.push.bind("fighter", {"id": f.id})))
	v.add_child(_line(ink))
	return v


## Todos os reinados, dos mais novos aos mais antigos. Os reais vêm da história da organização.
static func lineage(w: GameWorld, code: String, div: String, ink: Color, accent: Color, all := false, more := Callable()) -> Control:
	var v := UIKit.vbox(0)
	var rows := Houses.lineage(w, code, div)
	for r: Dictionary in rows.slice(0, rows.size() if all else LINEAGE_ROWS):
		var row := UIKit.hbox(14)
		var fl := UIKit.flag(String(r.get("na", "")), 36)
		fl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(fl)
		var copy := UIKit.vbox(2)
		copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		copy.add_child(_name(String(r.n) + (" · " + I18n.t("interino") if int(r.get("i", 0)) == 1 else ""), ink, 24))
		var line := month_of(int(r.s))
		if r.has("f"):
			var end := I18n.t(String(ENDS.get(String(r.get("m", "vago")), "deixou vago")))
			if end.contains("%s"):
				end = end % String(r.x) if String(r.get("x", "")) != "" else I18n.t("perdeu o cinturão")
			line += " a %s · %s" % [month_of(int(r.f)), end]
		else:
			line = I18n.t("desde %s") % line
		copy.add_child(_text(line, Color(ink, 0.7), 19))
		row.add_child(copy)
		var defs := _text(str(int(r.get("d", 0))), accent if int(r.get("d", 0)) > 0 else Color(ink, 0.45), 28, 780.0)
		defs.size_flags_horizontal = Control.SIZE_SHRINK_END
		defs.custom_minimum_size.x = 40
		defs.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		defs.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		defs.tooltip_text = I18n.t("Defesas")
		row.add_child(defs)
		v.add_child(_tap(row, UIManager.push.bind("fighter", {"id": int(r.id)})) if r.has("id") and w.fighter(int(r.id)) != null else UIKit.margin(row, 0, 10, 0, 10))
		v.add_child(_line(ink))
	if not all and rows.size() > LINEAGE_ROWS and more.is_valid():
		v.add_child(UIKit.button(I18n.t("Ver os %d reinados") % rows.size(), "GhostButton", more))
	return v


## O mercado da casa: chegadas e saídas, com origem e destino.
static func moves(w: GameWorld, code: String, ink: Color, limit := 10) -> Control:
	var v := UIKit.vbox(0)
	var n := 0
	for m: Dictionary in Houses.movements(w, code):
		if String(m.k) == "re" or n >= limit:
			continue
		n += 1
		var into := String(m.k) == "in"
		var row := UIKit.hbox(14)
		var mark := UIKit.icon_rect("plus" if into else "minus", 26, UIColors.D_GREEN if into else UIColors.D_RED)
		mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(mark)
		var copy := UIKit.vbox(2)
		copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		copy.add_child(_name(String(m.n), ink, 24))
		copy.add_child(_text("%s · %s" % [Matchmaker.division_short(String(m.div)), Houses.move_text(m)], Color(ink, 0.7), 20))
		row.add_child(copy)
		var when := _text(GameWorld.week_short(int(m.w)), Color(ink, 0.55), 18)
		when.size_flags_horizontal = Control.SIZE_SHRINK_END
		when.custom_minimum_size.x = 112
		when.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		when.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(when)
		v.add_child(_tap(row, UIManager.push.bind("fighter", {"id": int(m.id)})) if w.fighter(int(m.id)) != null else UIKit.margin(row, 0, 10, 0, 10))
		v.add_child(_line(ink))
	return v if n > 0 else null
