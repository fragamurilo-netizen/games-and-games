class_name Newspaper
extends RefCounted
## O jornal do mundo da luta (o Combate), impresso: folha de papel-jornal, letreiro e manchete em tipo de madeira que
## enche a medida, foto em retícula e texto corrido na letra dele (`Fonts.news`). Nada aqui sabe de tela: cada peça
## recebe a matéria e o que fazer quando apertam.

const PAPER := Color("#DDD9D0")
const INK := Color("#161412")
const SOFT := Color("#4B463F")
const SCREEN := preload("res://scripts/ui/poster/reticula.gdshader")
## Onde a foto foi tirada. A coletiva é o painel de marcas; as outras são a arena e a academia do jogo.
enum { ARENA, GYM, CAGE, PRESS, TUNNEL, STUDIO }
const PLACES := [ArenaArt.Scene.ARENA, ArenaArt.Scene.GYM, ArenaArt.Scene.DUEL, ArenaArt.Scene.ARENA, ArenaArt.Scene.TUNNEL, ArenaArt.Scene.CAGE]


# --- De quem é a notícia ---------------------------------------------------------------------

static func subjects(w: GameWorld, story: Dictionary) -> Array[Fighter]:
	var people: Array[Fighter] = []
	for fid: Variant in story.get("f", []):
		var f := w.fighter(int(fid))
		if f != null and not people.has(f):
			people.append(f)
	return people


static func scene_for(story: Dictionary) -> int:
	match String(story.get("k", "")):
		"entrevista", "coletiva", "queixa": return PRESS
		"previa", "rivalidade", "duelo", "analise", "raiox": return CAGE
		"promessa", "equipe": return GYM
		"bastidor", "vida", "adeus", "memoria", "fase": return TUNNEL
		"perfil", "invicto", "sensacao": return STUDIO
	return ARENA


static func is_pair(story: Dictionary) -> bool:
	return String(story.get("k", "")) in ["resultado", "noite", "circuito", "previa", "rivalidade", "memoria", "analise", "raiox", "duelo", "cinturao", "anuncio", "sensacao", "queixa"]


static func shot(w: GameWorld, story: Dictionary, high: int) -> Shot:
	return Shot.of(w, subjects(w, story).slice(0, 2 if is_pair(story) else 1), scene_for(story), high)


# --- A folha ---------------------------------------------------------------------------------

static func sheet(content: Control, side := 24) -> PaperSheet:
	return PaperSheet.of(content, side, PAPER)


## Texto corrido. `px` é o corpo no celular; no computador ele desce um ponto e meio.
static func copy(words: String, px := 23, bold := false, tint := INK) -> Label:
	var l := UIKit.label(words, "", true)
	l.add_theme_font_override(&"font", Fonts.news(bold))
	l.add_theme_font_size_override(&"font_size", px if not AppSettings.only_3d() else maxi(16, px - 3))
	l.add_theme_constant_override(&"line_spacing", 3)
	l.add_theme_color_override(&"font_color", tint)
	return l


## O fio que separa as notícias.
static func rule(thick := 1.0, tint := INK) -> Control:
	var r := ColorRect.new()
	r.color = Color(tint, 0.9 if thick > 1.5 else 0.45)
	r.custom_minimum_size = Vector2(0, thick)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


## O nome de uma parte do jornal, com o fio grosso em cima.
static func heading(words: String) -> Control:
	var v := UIKit.vbox(6)
	v.add_child(rule(5.0))
	v.add_child(PosterLabel.make(words, 34, INK, 96.0))
	return v


## Colunas com fio entre elas. Cada item é [peso, coluna].
static func columns(list: Array, gap := 20) -> HBoxContainer:
	var h := UIKit.hbox(gap)
	for i in list.size():
		if i > 0:
			var line := rule()
			line.custom_minimum_size = Vector2(1, 0)
			h.add_child(line)
		var col: Control = list[i][1]
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.size_flags_stretch_ratio = float(list[i][0])
		h.add_child(col)
	return h


## Reparte os blocos de texto em `n` colunas de altura parecida, sem partir parágrafo.
static func flow(blocks: Array, n: int) -> Control:
	if n <= 1 or blocks.size() < n:
		var one := UIKit.vbox(14)
		for b: Control in blocks:
			one.add_child(b)
		return one
	var weigh := func(b: Control) -> float:
		return 60.0 + float((b as Label).text.length()) if b is Label else float(b.get_meta(&"weight", 320.0))
	var total := 0.0
	for b: Control in blocks:
		total += weigh.call(b)
	var cols: Array = []
	for i in n:
		cols.append([1.0, UIKit.vbox(14)])
	var sum := 0.0
	for b: Control in blocks:
		var heavy: float = weigh.call(b)
		(cols[mini(n - 1, int((sum + heavy * 0.5) / total * n))][1] as VBoxContainer).add_child(b)
		sum += heavy
	return columns(cols)


# --- As notícias -----------------------------------------------------------------------------

## A manchete do jornal: foto, letra que enche a medida, a linha de baixo e quem assina.
static func lead(w: GameWorld, a: Dictionary, high: int, go: Callable, top := 104) -> Control:
	var v := UIKit.vbox(10)
	v.add_child(shot(w, a, high))
	var head := Banner.make(String(a.t), top, 0.62)
	v.add_child(head)
	if String(a.get("l", "")) != "":
		v.add_child(copy(String(a.l), 24))
	var who := byline(w, a)
	if who != "":
		v.add_child(copy(who, 19, true, SOFT))
	return press(v, head.light, String(a.t), go)


static func byline(w: GameWorld, a: Dictionary) -> String:
	var who := String(a.get("by", ""))
	if who == "":
		return ""
	var name_ := Combate.Voices.name_of(who)
	return I18n.t("Por %s") % name_ + ("" if int(a.get("wk", w.week)) == w.week else ", " + GameWorld.week_short(int(a.wk)))


## Uma chamada menor, numa coluna. `high` é a altura da foto (zero, só letra).
static func story(w: GameWorld, a: Dictionary, high: int, go: Callable, top := 40, lines := 3) -> Control:
	var v := UIKit.vbox(7)
	if high > 0:
		v.add_child(shot(w, a, high))
	var head := Banner.make(String(a.t), top, 0.95)
	v.add_child(head)
	var under := String(a.get("l", ""))
	if lines > 0 and under != "":
		var l := copy(under, 20)
		l.max_lines_visible = lines
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_WORD_ELLIPSIS
		v.add_child(l)
	return press(v, head.light, String(a.t), go)


## Uma linha do plantão: a frase forte, o resto e o rosto de quem se trata.
static func brief(w: GameWorld, people: Array, strong: String, rest: String, go: Callable) -> Control:
	return Brief.make(w, people, strong, rest, go)


## Torna um bloco do jornal apertável. `light` recebe 0 (nada), 1 (mouse em cima) ou 2 (foco ou dedo).
static func press(content: Control, light: Callable, spoken: String, go: Callable) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override(&"panel", StyleBoxEmpty.new())
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UIKit._ignore_mouse(content)
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(content)
	if not go.is_valid():
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		return p
	var b := Button.new()
	b.name = "Tap"
	b.accessibility_name = I18n.t(spoken)
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for state: StringName in [&"normal", &"hover", &"pressed", &"focus", &"disabled", &"hover_pressed"]:
		b.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	var tell := func():
		light.call(2 if b.has_focus(true) or b.is_pressed() else (1 if b.is_hovered() else 0))
	for s: Signal in [b.focus_entered, b.focus_exited, b.mouse_entered, b.mouse_exited, b.button_down, b.button_up]:
		s.connect(tell)
	b.pressed.connect(func():
		Sfx.click()
		go.call())
	p.add_child(b)
	return p


# --- A primeira página -----------------------------------------------------------------------

## Edição número tal, contada da primeira semana da carreira.
static func number(w: GameWorld) -> String:
	return I18n.t("Edição nº %d") % (w.week + 1)


## A capa inteira numa folha só. `room` é a largura da folha; `open.call(matéria)` abre uma matéria e `go.call(onde)`
## leva a uma parte do jornal ("noticias", "listas"). Sem `open`, é a imagem que se salva.
static func front(w: GameWorld, room: float, open := Callable(), go := Callable()) -> PaperSheet:
	var ed := Combate.latest(w)
	var arts: Array = ed.get("a", [])
	var v := UIKit.vbox(14)
	v.add_child(Masthead.make(number(w), GameWorld.week_short(w.week)))
	var tap := func(a: Dictionary) -> Callable: return open.bind(a) if open.is_valid() else Callable()
	if arts.is_empty():
		v.add_child(Banner.make(I18n.t("Semana calma no mundo do MMA"), 104, 0.62))
	var saved := not open.is_valid()
	if room < 900.0:
		if not arts.is_empty():
			v.add_child(lead(w, arts[0], roundi(room * (0.62 if not saved else 0.52)), tap.call(arts[0])))
		if arts.size() > 2:
			v.add_child(rule())
			v.add_child(columns([[1.0, story(w, arts[1], 150, tap.call(arts[1]), 40, 0 if saved else 3)], [1.0, story(w, arts[2], 150, tap.call(arts[2]), 40, 0 if saved else 3)]], 16))
		elif arts.size() == 2:
			v.add_child(rule())
			v.add_child(aside(w, arts[1], tap.call(arts[1])))
		if arts.size() > 3 and not saved:
			v.add_child(rule())
			v.add_child(aside(w, arts[3], tap.call(arts[3])))
		if not saved:
			_wire(w, v, 5, go)
			_table(w, v, go)
			_notes(w, v, ed)
		return sheet(v, 24)
	var left := UIKit.vbox(14)
	for i in range(1, mini(4, arts.size())):
		if i > 1:
			left.add_child(rule())
		left.add_child(story(w, arts[i], 138 if i < 3 else 0, tap.call(arts[i]), 40, 3))
	var middle := UIKit.vbox(14)
	if not arts.is_empty():
		middle.add_child(lead(w, arts[0], roundi(room * 0.25), tap.call(arts[0]), 92))
		var paras: Array = (arts[0].get("p", []) as Array).slice(0, 2).map(func(t: String) -> Control: return copy(t, 21))
		if paras.size() > 1:
			middle.add_child(flow(paras, 2))
	_notes(w, middle, ed)
	var right := UIKit.vbox(14)
	_wire(w, right, 5, go)
	_table(w, right, go)
	v.add_child(columns([[1.0, left], [1.9, middle], [1.18, right]] if left.get_child_count() > 0 else [[1.9, middle], [1.18, right]], 24))
	return sheet(v, 34)


## Chamada larga, com o rosto recortado na ponta.
static func aside(w: GameWorld, a: Dictionary, go: Callable) -> Control:
	var h := UIKit.hbox(14)
	var texts := UIKit.vbox(6)
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var head := Banner.make(String(a.t), 46, 0.5)
	texts.add_child(head)
	if String(a.get("l", "")) != "":
		var l := copy(String(a.l), 20)
		l.max_lines_visible = 2
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_WORD_ELLIPSIS
		texts.add_child(l)
	h.add_child(texts)
	var people := subjects(w, a)
	if not people.is_empty():
		h.add_child(cut_face(w, people[0], 150))
	return press(h, head.light, String(a.t), go)


static func cut_face(w: GameWorld, f: Fighter, px: int, flip := false) -> Portrait:
	var face := Portrait.new()
	face.cutout = true
	face.inked = true
	face.flip = flip
	face.setup(Portraits.spec_of(w, f), px)
	face.custom_minimum_size = Vector2(px, px)
	face.size_flags_vertical = Control.SIZE_SHRINK_END
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return face


static func _wire(w: GameWorld, box: VBoxContainer, limit: int, go: Callable) -> void:
	var items := wire(w, limit)
	if items.is_empty():
		return
	box.add_child(heading(I18n.t("Plantão")))
	var list := UIKit.vbox(0)
	for it: Dictionary in items:
		var words := DashKit.headline_split(String(it.text))
		list.add_child(brief(w, it.get("fighters", []), String(words[0]), String(words[1]), go.bind("noticias") if go.is_valid() else Callable()))
	box.add_child(list)


static func is_quote(words: String) -> bool:
	return words.begins_with("“") or words.begins_with("\"")


## A publicação da semana em letra de cartaz, com quem disse impresso ao lado.
static func quote(w: GameWorld, p: Dictionary, go: Callable) -> Control:
	var f := w.fighter(int(p.f))
	var v := UIKit.vbox(10)
	var head := Banner.make("“%s”" % String(p.t).trim_prefix("“").trim_suffix("”"), 84, 1.0)
	v.add_child(head)
	var h := UIKit.hbox(12)
	var texts := UIKit.vbox(2)
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.size_flags_vertical = Control.SIZE_SHRINK_END
	texts.add_child(PosterLabel.make(f.short_name(), 38, INK, 96.0))
	texts.add_child(copy(Social.handle(f), 20, false, SOFT))
	texts.add_child(copy(Fmt.plural(int(p.get("lk", 0)), I18n.t("curtida"), I18n.t("curtidas")), 20, false, SOFT))
	h.add_child(UIKit.margin(texts, 0, 0, 0, 14))
	h.get_child(0).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(cut_face(w, f, 230))
	v.add_child(h)
	var page := sheet(press(v, head.light, String(p.t), go), 24)
	return page


## A foto de um atleta numa folha, com o nome embaixo.
static func picture(w: GameWorld, f: Fighter, scene: int, high: int) -> PaperSheet:
	var v := UIKit.vbox(10)
	v.add_child(Shot.of(w, [f], scene, high))
	v.add_child(PosterLabel.make(f.display_name(), 62, INK))
	v.add_child(copy("%s, %s" % [Matchmaker.division_name(f.division), DataDB.nation_name(f.nation)], 21, false, SOFT))
	return sheet(v, 24)


## As últimas notas do plantão, da mais nova para a mais antiga. Os perfis de carreira ficam de fora.
static func wire(w: GameWorld, limit: int) -> Array:
	var out: Array = []
	for i in range(w.news.size() - 1, -1, -1):
		if out.size() >= limit:
			break
		if String(w.news[i].get("kind", "")) != "carreira":
			out.append(w.news[i])
	return out


static func _table(w: GameWorld, box: VBoxContainer, go: Callable) -> void:
	var top := Combate.p4p(w, false, 5)
	if top.is_empty():
		return
	box.add_child(heading(I18n.t("Peso por peso")))
	var rows: Array = []
	for f: Fighter in top:
		rows.append([f.short_name(), f.record_text()])
	var t := PaperTable.make("", [""], rows, INK)
	box.add_child(press(t, func(_on: int): pass, I18n.t("Peso por peso"), go.bind("listas") if go.is_valid() else Callable()))


static func _notes(w: GameWorld, box: VBoxContainer, ed: Dictionary) -> void:
	var notes: Array = (ed.get("g", []) as Array).slice(0, 2)
	if notes.is_empty():
		return
	box.add_child(rule())
	for g: Dictionary in notes:
		var l := copy(String(g.t), 20, false, SOFT)
		box.add_child(l)


# --- Peças -----------------------------------------------------------------------------------

## O letreiro. Na folha larga, a edição e a data ficam dos lados dele; na estreita, embaixo.
class Masthead extends Control:
	const TITLE := "COMBATE"
	var left := ""
	var right := ""
	var _px := 0.0

	static func make(one: String, two: String) -> Masthead:
		var m := Masthead.new()
		m.left = one
		m.right = two
		return m

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		resized.connect(_fit)

	func _wide() -> bool:
		return size.x > 900.0

	func _fit() -> void:
		var unit := Fonts.cut(900.0, Fonts.WIDE).get_string_size(TITLE, HORIZONTAL_ALIGNMENT_LEFT, -1, 200).x / 200.0
		_px = size.x * (0.52 if _wide() else 1.0) / unit
		custom_minimum_size.y = ceilf(_px * PosterLabel.CAP + (26.0 if _wide() else 56.0))
		queue_redraw()

	func _draw() -> void:
		if _px < 8.0:
			return
		var high := _px * PosterLabel.CAP
		var room := size.x * (0.52 if _wide() else 1.0)
		PosterLabel.print_line(self, Rect2((size.x - room) * 0.5, 0, room + 1.0, high), TITLE, floori(_px), Newspaper.INK, Fonts.WIDE, HORIZONTAL_ALIGNMENT_CENTER)
		var y := high + 10.0
		draw_rect(Rect2(0, y, size.x, 6), Newspaper.INK)
		draw_rect(Rect2(0, y + 9.0, size.x, 1.5), Newspaper.INK)
		if _wide():
			for k in 2:
				var box := Rect2(0 if k == 0 else size.x * 0.78, high - 34.0, size.x * 0.22, 34)
				PosterLabel.print_line(self, box, left if k == 0 else right, 23, Newspaper.INK, 88.0, HORIZONTAL_ALIGNMENT_LEFT if k == 0 else HORIZONTAL_ALIGNMENT_RIGHT)
			return
		var row := Rect2(0, y + 11.0, size.x * 0.5, 32)
		PosterLabel.print_line(self, row, left, 21, Newspaper.INK, 88.0)
		row.position.x = size.x * 0.5
		PosterLabel.print_line(self, row, right, 21, Newspaper.INK, 88.0, HORIZONTAL_ALIGNMENT_RIGHT)
		draw_rect(Rect2(0, size.y - 1.0, size.x, 1.0), Color(Newspaper.INK, 0.45))


## O alto da página de dentro: o nome do jornal pequeno, a data e o fio.
class Folio extends Control:
	var date := ""

	static func make(when: String) -> Folio:
		var f := Folio.new()
		f.date = when
		return f

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size.y = 42
		resized.connect(queue_redraw)

	func _draw() -> void:
		PosterLabel.print_line(self, Rect2(0, 0, size.x * 0.5, 32), Masthead.TITLE, 32, Newspaper.INK, 110.0)
		PosterLabel.print_line(self, Rect2(size.x * 0.5, 4, size.x * 0.5, 28), date, 21, Newspaper.INK, 88.0, HORIZONTAL_ALIGNMENT_RIGHT)
		draw_rect(Rect2(0, 37, size.x, 4), Newspaper.INK)


## A enquete: duas barras de tinta, uma cheia e uma vazada.
class Poll extends Control:
	var left := ""
	var right := ""
	var share := 50

	static func make(a: String, b: String, pa: int) -> Poll:
		var p := Poll.new()
		p.left = a
		p.right = b
		p.share = clampi(pa, 1, 99)
		p.accessibility_name = "%s %d%%, %s %d%%" % [a, p.share, b, 100 - p.share]
		return p

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size.y = 86
		resized.connect(queue_redraw)

	func _draw() -> void:
		var at := roundf(size.x * share / 100.0)
		draw_rect(Rect2(0, 42, at - 3.0, 40), Newspaper.INK)
		draw_rect(Rect2(at + 3.0, 43.5, size.x - at - 4.5, 37), Newspaper.INK, false, 3.0)
		PosterLabel.print_line(self, Rect2(0, 0, size.x * 0.5 - 8.0, 38), left.to_upper(), 30, Newspaper.INK, 96.0)
		PosterLabel.print_line(self, Rect2(size.x * 0.5 + 8.0, 0, size.x * 0.5 - 8.0, 38), right.to_upper(), 30, Newspaper.INK, 96.0, HORIZONTAL_ALIGNMENT_RIGHT)
		PosterLabel.print_line(self, Rect2(12, 42, at - 24.0, 40), "%d%%" % share, 30, Newspaper.PAPER, 96.0)
		PosterLabel.print_line(self, Rect2(at + 12.0, 42, size.x - at - 24.0, 40), "%d%%" % (100 - share), 30, Newspaper.INK, 96.0, HORIZONTAL_ALIGNMENT_RIGHT)


## A manchete: quebra nas linhas mais parecidas que couberem e cada uma alarga ou aperta até encher a medida.
class Banner extends Control:
	## Distância entre linhas, em corpos, e o que ela cresce quando a linha de baixo tem acento no alto.
	const STEP := 0.835
	const ACCENT := 0.085
	var words := ""
	## O maior corpo e quanto da largura a altura pode ocupar.
	var top := 84
	var tall := 0.62
	var tint := Newspaper.INK
	var _rows: Array[String] = []
	var _px := 0
	var _room := -1.0
	var _lit := 0

	static func make(text: String, biggest: int, high: float, ink := Newspaper.INK) -> Banner:
		var b := Banner.new()
		b.words = I18n.t(text).to_upper()
		b.top = biggest
		b.tall = high
		b.tint = ink
		return b

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		resized.connect(_compose)

	func _get_minimum_size() -> Vector2:
		return Vector2(0, ceilf(_top(_rows.size()) + _px * 0.04))

	## Onde começa a linha `i`.
	func _top(i: int) -> float:
		var y := 0.05 + STEP * i
		for k in range(1, mini(i + 1, _rows.size())):
			y += ACCENT if PaperStrip._accented(_rows[k]) else 0.0
		return y * _px

	## 0 apagada, 1 mouse em cima, 2 foco ou dedo.
	func light(how: int) -> void:
		if _lit != how:
			_lit = how
			queue_redraw()

	func _compose() -> void:
		if size.x < 20.0 or absf(size.x - _room) < 1.0:
			return
		_room = size.x
		var parts := words.split(" ", false)
		var font := Fonts.cut(900.0, 72.0)
		var wide: Array[float] = []
		for p in parts:
			wide.append(font.get_string_size(p, HORIZONTAL_ALIGNMENT_LEFT, -1, 100).x / 100.0)
		var gap := font.get_string_size(" ", HORIZONTAL_ALIGNMENT_LEFT, -1, 100).x / 100.0
		_px = 0
		for n in range(1, mini(7, parts.size()) + 1):
			var ends := _split(wide, gap, n)
			var most := 0.0
			var from := 0
			for e: int in ends:
				most = maxf(most, _span(wide, gap, from, e))
				from = e
			var px := mini(top, floori(_room / most))
			if n > 1 and px * STEP * n > _room * tall and _px >= 24:
				break
			if px <= _px:
				break
			_px = px
			_rows.clear()
			from = 0
			for e: int in ends:
				_rows.append(" ".join(parts.slice(from, e)))
				from = e
		update_minimum_size()
		queue_redraw()

	static func _span(wide: Array[float], gap: float, from: int, to: int) -> float:
		var sum := gap * (to - from - 1)
		for i in range(from, to):
			sum += wide[i]
		return sum

	## Onde termina cada uma das `n` linhas, com as larguras mais parecidas.
	static func _split(wide: Array[float], gap: float, n: int) -> Array[int]:
		var count := wide.size()
		var cost: Array = [[0.0]]
		var back: Array = [[0]]
		for i in range(1, count + 1):
			cost[0].append(INF)
			back[0].append(0)
		for r in range(1, n + 1):
			var line: Array = []
			var from: Array = []
			for i in count + 1:
				var best := INF
				var at := 0
				for j in range(r - 1, i):
					var c: float = cost[r - 1][j]
					if c < INF:
						c += pow(_span(wide, gap, j, i), 3.0)
						if c < best:
							best = c
							at = j
				line.append(best)
				from.append(at)
			cost.append(line)
			back.append(from)
		var out: Array[int] = []
		var i := count
		for r in range(n, 0, -1):
			out.push_front(i)
			i = back[r][i]
		return out

	func _draw() -> void:
		for i in _rows.size():
			var box := Rect2(0, _top(i), size.x, _px * STEP)
			var ink := tint
			if _lit > 0:
				var w := PosterLabel.span(_rows[i], _px, size.x, Fonts.WIDE)
				TapeBox.paint(get_canvas_item(), Rect2(-7, box.position.y + 1.0, w + 14.0, box.size.y - 1.0), UIColors.L_RED if _lit > 1 else Color("#C4BDAE"), 5.0, 0.0, 0.0, _lit > 1)
				ink = Color.WHITE if _lit > 1 else tint
			PosterLabel.print_line(self, box, _rows[i], _px, ink, Fonts.WIDE)


## Foto do jornal: o lugar em retícula e quem é notícia recortado na frente dele.
class Shot extends Control:
	var _scene := 0
	var _plate: Control
	var _faces: Array[Portrait] = []

	static func of(w: GameWorld, people: Array, scene: int, high: int) -> Shot:
		var s := Shot.new()
		s._scene = scene
		s.custom_minimum_size.y = high
		var pair := people.size() > 1
		for i in mini(2, people.size()):
			var f: Fighter = people[i]
			var spec := Portraits.spec_of(w, f)
			if not RealPhotos.real_identity(f, w) and not spec.has("photo") and not spec.has("scan"):
				spec["press_side"] = (1 if i == 0 else -1) if pair else [0, 1, -1, 1, -1, 0][scene]
				spec["press_mood"] = 2 if scene == Newspaper.PRESS else (1 if scene in [Newspaper.TUNNEL, Newspaper.CAGE] else 0)
			var face := Portrait.new()
			face.cutout = true
			face.inked = true
			face.flip = i == 1
			face.setup(spec, 420 if high > 200 else 200)
			if scene in [Newspaper.ARENA, Newspaper.STUDIO] and high >= 124:
				FightKit.champion_belt(face, w, f)
				face.set_profile_belt()
			face.custom_minimum_size = Vector2.ZERO
			face.mouse_filter = Control.MOUSE_FILTER_IGNORE
			s._faces.append(face)
			s.add_child(face)
		s._place()
		return s

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		clip_contents = true
		_plate = Control.new()
		_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_plate.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var m := ShaderMaterial.new()
		m.shader = Newspaper.SCREEN
		_plate.material = m
		_plate.draw.connect(_print)
		_plate.resized.connect(_plate.queue_redraw)
		add_child(_plate)
		resized.connect(_place)

	func _place() -> void:
		var pair := _faces.size() > 1
		for i in _faces.size():
			var fit := 1.12 if _faces[i].belt or pair else (1.20 if _scene in [Newspaper.PRESS, Newspaper.TUNNEL] else 1.10)
			var side := minf(size.y * fit, size.x * (0.74 if pair else 1.7))
			var x := size.x * 0.5
			if pair:
				x += minf(side * 0.43, size.x * 0.232) * (-1.0 if i == 0 else 1.0)
			_faces[i].position = Vector2(x - side * 0.5, maxf(size.y - side, -0.024 * side)).round()
			_faces[i].size = Vector2(side, side).round()

	func _print() -> void:
		var box := Rect2(Vector2.ZERO, _plate.size)
		if box.size.x < 2.0 or box.size.y < 2.0:
			return
		if _scene != Newspaper.PRESS:
			ArenaArt.paint(_plate, box, Newspaper.PLACES[_scene], 1.0, -1.0, Color(0.86, 0.86, 0.86))
			return
		_plate.draw_rect(box, Color(0.50, 0.50, 0.50))
		var unit := clampf(box.size.y / 5.3, 20.0, 88.0)
		for row in 6:
			for j in range(-1, ceili(box.size.x / (unit * 2.9)) + 1):
				var cell := Rect2((j * 2.9 + (row % 2) * 1.45) * unit, row * unit, unit * 2.6, unit)
				PosterLabel.print_line(_plate, cell, "COMBATE" if (row + j) % 2 else "CAGEPULSE", roundi(unit * 0.44), Color(0.92, 0.92, 0.92) if (row + j) % 2 else Color(0.12, 0.12, 0.12), 96.0, HORIZONTAL_ALIGNMENT_CENTER)


## Nota curta com o rosto ao lado. Com foco, a linha inteira fica na fita.
class Brief extends PanelContainer:
	var _back: Control
	var _labels: Array[Label] = []
	var _lit := 0

	static func make(w: GameWorld, people: Array, strong: String, rest: String, go: Callable) -> Control:
		var b := Brief.new()
		var h := UIKit.hbox(12)
		var who: Fighter = null
		for id: Variant in people:
			who = w.fighter(int(id))
			if who != null:
				break
		if who != null:
			h.add_child(Newspaper.cut_face(w, who, 66 if AppSettings.only_3d() else 78))
		var texts := UIKit.vbox(2)
		texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		texts.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		if strong != "":
			var l := Newspaper.copy(strong, 22)
			l.add_theme_font_override(&"font", Fonts.cut(820.0, 76.0))
			l.add_theme_font_size_override(&"font_size", 21 if AppSettings.only_3d() else 25)
			l.add_theme_constant_override(&"line_spacing", -1)
			texts.add_child(l)
			b._labels.append(l)
		if rest != "":
			var l := Newspaper.copy(rest, 20, false, Newspaper.SOFT)
			l.max_lines_visible = 3
			l.text_overrun_behavior = TextServer.OVERRUN_TRIM_WORD_ELLIPSIS
			texts.add_child(l)
			b._labels.append(l)
		h.add_child(texts)
		b.add_child(UIKit.margin(h, 0, 9 if who == null else 5, 0, 10 if who == null else 1))
		return Newspaper.press(b, b.light, strong if strong != "" else rest, go)

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_theme_stylebox_override(&"panel", StyleBoxEmpty.new())
		_back = Control.new()
		_back.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_back.draw.connect(_under)
		_back.resized.connect(_back.queue_redraw)
		add_child(_back)

	func light(how: int) -> void:
		if _lit == how:
			return
		_lit = how
		for i in _labels.size():
			_labels[i].add_theme_color_override(&"font_color", Color.WHITE if how > 1 else (Newspaper.INK if i == 0 else Newspaper.SOFT))
		_back.queue_redraw()

	func _under() -> void:
		var s := _back.size
		if _lit > 0:
			TapeBox.paint(_back.get_canvas_item(), Rect2(-8, 2, s.x + 16, s.y - 4), UIColors.L_RED if _lit > 1 else Color("#C4BDAE"), 5.0, 0.0, 0.0, _lit > 1)
		else:
			_back.draw_rect(Rect2(0, s.y - 1.0, s.x, 1.0), Color(Newspaper.INK, 0.30))
