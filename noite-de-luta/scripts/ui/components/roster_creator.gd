class_name RosterCreator
extends RefCounted
## Editor de elenco no jeito do criador de elencos dos jogos de basquete (3.48), feito para o
## celular: o atleta escolhido em destaque no alto (retrato, nota geral num anel, medidas, estilo e
## pontos fortes) e o elenco numa tabela que ordena por coluna, com a nota geral destacada e as
## notas por letra. Usado pelo Editor do Mundo Real e pelo Editor de carreira.

## Vistas da tabela: "simples" (nota geral, grupos e potencial) e uma por grupo de atributos.
const VIEWS := [["simples", "Simples"], ["0", "Em pé"], ["1", "Agarrada"], ["2", "Físico"]]
const SHORT := {
	"maos": "MÃO", "chutes": "CHU", "potencia": "POT", "clinch": "CLI", "movimentacao": "MOV", "defesa": "DEF",
	"queda": "QUE", "def_queda": "DQU", "por_cima": "CIM", "por_baixo": "BAI", "finalizacao": "FIN", "def_finalizacao": "DFI",
	"forca": "FOR", "velocidade": "VEL", "cardio": "CAR", "queixo": "QXO", "coracao": "COR", "qi": "QI",
}


## Nota por letra, como nos jogos de esporte: A+ no topo, D- embaixo.
static func grade(v: float) -> String:
	# A escala do jogo concentra a elite do UFC entre 85 e 95: as letras abrem ali.
	var cuts := [[95, "A+"], [91, "A"], [88, "A-"], [85, "B+"], [82, "B"], [79, "B-"], [75, "C+"], [71, "C"], [67, "C-"], [62, "D+"], [56, "D"]]
	for c: Array in cuts:
		if v >= float(c[0]):
			return String(c[1])
	return "D-"


## Categoria curta para a coluna: o limite em kg ("70", "57F").
static func div_tag(div: String) -> String:
	return div if div.begins_with("F") else div.substr(1)


## Os três atributos mais altos, em palavras.
static func strengths(f: Fighter) -> String:
	var keys: Array = Fighter.ATTRS.duplicate()
	keys.sort_custom(func(a: String, b: String) -> bool: return f.a(a) > f.a(b))
	return " · ".join(keys.slice(0, 3).map(func(k: String) -> String: return I18n.t(String(Fighter.ATTR_NAMES.get(k, k)))))


# --- Destaque ------------------------------------------------------------------------------

## O atleta escolhido: retrato, anel da nota geral, medidas, estilo, pontos fortes e as ações.
static func hero(w: GameWorld, f: Fighter, caption: String, on_open: Callable, on_edit: Callable, edit_label: String = "Edição rápida") -> Control:
	return UIKit.ink_card(func(v: VBoxContainer):
		var h := UIKit.hbox(UITokens.S2)
		h.add_child(FightKit.cutout(w, f, 128, false, 1.1))
		var tv := UIKit.vbox(2)
		tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var cap := UIKit.colored(caption, UIColors.ON_INK_MUTED, "Caps")
		cap.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		tv.add_child(cap)
		var first := UIKit.colored(f.first, UIColors.ON_INK, "Small")
		tv.add_child(first)
		var last := UIKit.colored(f.last.to_upper(), UIColors.ON_INK, "H2")
		UIKit.fit_font(last, 22)
		last.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		tv.add_child(last)
		tv.add_child(UIKit.colored("%s · %d cm env. · %d anos" % [Fmt.height(f.height_cm), f.reach_cm, w.age_of(f)], UIColors.ON_INK_MUTED, "Meta"))
		var style := UIKit.colored(Styles.describe(f), UIColors.ON_INK, "H3")
		style.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		tv.add_child(style)
		var st := UIKit.colored(strengths(f), UIColors.ON_INK_MUTED, "Meta")
		st.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		tv.add_child(st)
		h.add_child(tv)
		var ring := OvrRing.new()
		ring.value = f.level()
		ring.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(ring)
		v.add_child(h)
		var acts := UIKit.hbox(8)
		var open := UIKit.button("Ver ficha", "GhostButton", on_open, "user")
		var edit := UIKit.button(edit_label, "PrimaryButton", on_edit, "gear")
		for b: Button in [open, edit]:
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			acts.add_child(b)
		v.add_child(acts), UITokens.S1)


## Anel da nota geral (cheio na proporção da nota, na cor da escala).
class OvrRing extends Control:
	var value := 0

	func _init() -> void:
		custom_minimum_size = Vector2(86, 86)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.5 - 6.0
		draw_arc(c, r, 0.0, TAU, 64, Color(UIColors.ON_INK, 0.18), 7.0, true)
		var col := UIColors.attr_color(value)
		draw_arc(c, r, -PI * 0.5, -PI * 0.5 + TAU * clampf(value / 100.0, 0.0, 1.0), 64, col, 7.0, true)
		var font := Fonts.ui(700, 75)
		var txt := str(value)
		var fs := 34
		var tw := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(font, Vector2(c.x - tw * 0.5, c.y + fs * 0.32), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UIColors.ON_INK)
		var small := Fonts.ui(600, 75)
		var cap := "GERAL"
		var cw := small.get_string_size(cap, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		draw_string(small, Vector2(c.x - cw * 0.5, c.y - fs * 0.42), cap, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(UIColors.ON_INK, 0.7))


# --- Tabela --------------------------------------------------------------------------------

static func _letter_cell(v: float) -> Control:
	var l := UIKit.label(grade(v), "Value")
	l.add_theme_color_override(&"font_color", FightKit.level_color(v))
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return l


static func _ovr_cell(f: Fighter) -> Control:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(UIColors.attr_color(f.level()), 0.22)
	sb.content_margin_left = 4
	sb.content_margin_right = 4
	p.add_theme_stylebox_override(&"panel", sb)
	var l := FightKit.level_label(f.level(), "Value")
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	p.add_child(l)
	return p


## A tabela do elenco. `items` são Fighters; `view` uma das VIEWS; `selected` o id em destaque;
## `tag` devolve uma marca curta ao lado do nome ("✎" para editado), ou "".
static func table(w: GameWorld, items: Array, view: String, state: Dictionary, selected: int, tag: Callable = Callable()) -> DataTable:
	var cols: Array = [{"key": "nome", "title": "NOME", "first": "asc",
		"sort": func(f: Fighter) -> String: return f.last + " " + f.first,
		"cell": func(f: Fighter) -> Control:
			var h := UIKit.hbox(6)
			h.add_child(UIKit.flag(f.nation, 22))
			var t := String(tag.call(f)) if tag.is_valid() else ""
			var n := UIKit.label(f.short_name() + ("  " + t if t != "" else ""), "H3")
			n.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			h.add_child(n)
			return h}]
	cols.append({"key": "cat", "title": "KG", "w": 44, "align": "c", "first": "asc",
		"text": func(f: Fighter) -> String: return div_tag(f.division),
		"sort": func(f: Fighter) -> String: return f.division})
	cols.append({"key": "idade", "title": "ID", "w": 32, "align": "c", "first": "asc", "tip": "Idade",
		"text": func(f: Fighter) -> String: return str(w.age_of(f)),
		"sort": func(f: Fighter) -> int: return w.age_of(f)})
	cols.append({"key": "geral", "title": "GER", "w": 46, "align": "c", "tip": "Nota geral",
		"cell": func(f: Fighter) -> Control: return _ovr_cell(f),
		"sort": func(f: Fighter) -> int: return f.level()})
	if view == "simples":
		for i in Fighter.GROUPS.size():
			var keys: Array = (Fighter.GROUPS[i] as Array)[1]
			var title: String = ["PÉ", "CHÃO", "FÍS"][i]
			cols.append({"key": "g%d" % i, "title": title, "w": 40, "align": "c", "tip": String((Fighter.GROUPS[i] as Array)[0]),
				"cell": func(f: Fighter) -> Control: return _letter_cell(f.avg(keys)),
				"sort": func(f: Fighter) -> float: return f.avg(keys)})
		cols.append({"key": "pot", "title": "POT", "w": 40, "align": "c", "tip": "Potencial",
			"cell": func(f: Fighter) -> Control: return _letter_cell(f.potential),
			"sort": func(f: Fighter) -> float: return f.potential})
	else:
		var keys: Array = (Fighter.GROUPS[int(view)] as Array)[1]
		for k: String in keys:
			var key := k
			cols.append({"key": key, "title": I18n.tc("sigla", String(SHORT.get(key, key))), "w": 40, "align": "c", "tip": String(Fighter.ATTR_NAMES.get(key, key)),
				"cell": func(f: Fighter) -> Control: return _letter_cell(f.a(key)),
				"sort": func(f: Fighter) -> float: return f.a(key)})
	if not state.has("sort"):
		state["sort"] = "geral"
		state["desc"] = true
	var t := DataTable.new()
	t.lead_width = 170.0
	t.lead_min = 130.0
	t.row_height = 54
	t.highlight = func(f: Fighter) -> bool: return f.id == selected
	return t.setup(cols, items, state)
