extends RefCounted
## O que está pregado no mural da academia: cartaz de cada competição, folha do ranking, medalhas no prego, anúncio de
## emprego recortado do jornal, carta da federação e o contrato que espera assinatura. Papel tem cor própria: o mural não
## muda com o tema.
const Parts := preload("res://scripts/ui/create/sheet_parts.gd")
const SHEET := preload("res://scripts/ui/poster/cartaz.gdshader")
const Flag := preload("res://scripts/ui/components/nation_flag.gd")
const Z := preload("res://scripts/ui/create/sheet_size.gd")
const Art := preload("res://scripts/ui/amateur/medal_art.gd")
const Am := preload("res://scripts/systems/amateur_circuit.gd")
const Book := preload("res://scripts/systems/amateur_book.gd")
const PAPER := Color("#E0D8C6")
const INK := Color("#121110")
const PEN := Color("#1F3C8A")
const RED := Color("#D20A0A")
## Papel, tinta do bloco e letra do bloco de cada tipo de competição. A Copa muda com o nome dela.
const LOOKS := {
	"inter": ["#E7D27A", "#121110", "#E7D27A"],
	"copa": ["#E6DDC8", "#C2121B", "#FFFFFF"],
	"copa1": ["#E8E2D2", "#0F5A3C", "#FFFFFF"],
	"copa2": ["#E3DFD3", "#17408F", "#FFFFFF"],
	"copa3": ["#F0C63A", "#121110", "#F0C63A"],
	"est": ["#EDE7DA", "#1B2A49", "#F4C542"],
	"nac": ["#F2EFE8", "#D20A0A", "#FFFFFF"],
	"cont": ["#D9C27C", "#15130F", "#E3C15A"],
	"mun": ["#F4F2EC", "#101012", "#FFFFFF"],
}


## O cartaz pronto de uma competição, com quem sai na foto dele. `table` é o ranking sem o atleta.
static func event(w: GameWorld, f: Fighter, ev: Dictionary, table: Array, mine: bool) -> EventSheet:
	var s := EventSheet.new()
	s.set_meta(&"ev", ev)
	s.dress(String(ev.k), int(ev.get("v", 0)))
	s.top = _top(ev)
	s.big = _big(ev)
	s.day = GameWorld.week_short(int(ev.week))
	s.facts = _facts(ev)
	s.price = Fmt.money(Am.price(ev))
	s.signed = mine
	s.accessibility_name = "%s. %s. %s" % [Am.title(ev), s.day, s.price]
	s.cast(w, _faces_of(w, f, ev, table, mine))
	return s


static func _top(ev: Dictionary) -> String:
	match String(ev.k):
		"inter":
			return I18n.t("Academias da cidade")
		"nac", "est":
			return I18n.t("Federação de MMA Amador")
	return I18n.t("MMA amador")


static func _big(ev: Dictionary) -> String:
	var city := I18n.t(String(ev.get("city", "")))
	match String(ev.k):
		"inter":
			return I18n.t("Interclubes") + "\n" + city
		"copa":
			return (I18n.t(String(Book.CUPS[int(ev.get("v", 0))])) % "").strip_edges() + "\n" + city
		"est":
			var reg := String(ev.get("reg", ""))
			return I18n.t("Regional") + ("\n" + I18n.t(reg) if reg != "" else "\n" + city)
		"nac":
			return I18n.t("Nacional") + "\n" + city
		"cont":
			return Am.title(ev).replace(" ", "\n")
	return I18n.t("Mundial") + "\n" + city


static func _facts(ev: Dictionary) -> Array:
	var k := String(ev.k)
	if k == "inter":
		return [I18n.t("Luta casada")]
	var plan: Array = Am.KINDS[k].plan
	var out := [I18n.t("%d na chave") % int(ev.n)]
	var many := Am.days(ev)
	out.append(I18n.t("%d lutas num dia") % plan.size() if many == 1 else I18n.t("%d lutas em %d dias") % [plan.size(), many])
	return out


## Quem sai na foto do cartaz: no interclubes, gente das academias da cidade (e os dois da luta, depois da inscrição);
## no Nacional e no Mundial, os dois primeiros do ranking; nos outros, dois dos favoritos.
static func _faces_of(_w: GameWorld, _f: Fighter, ev: Dictionary, table: Array, mine: bool) -> Array:
	var k := String(ev.k)
	var out: Array = []
	if k == "inter" and mine:
		out.append(_f)
		var o := Am.who(_w, _f, int(Am.entry(_w).get("opp", -1)))
		if o != null:
			out.append(o)
		return out
	if _f.vida.get("medalhas", []).any(func(r: Array) -> bool: return String(r[1]) == k and int(r[2]) == 1):
		# Campeão da última edição: o rosto é o seu.
		return [_f]
	if table.size() < 2:
		return out
	var h := absi(hash([_w.seed, int(ev.id), "foto"]))
	var from := 0
	var span := 2
	match k:
		"inter":
			from = mini(5, table.size() - 2)
			span = table.size() - from
		"copa", "est", "cont":
			span = mini(6, table.size())
	var a := 0 if span < 3 else h % span
	var b := 1 if span < 3 else (a + 1 + (h >> 5) % (span - 1)) % span
	for i: int in [a, b]:
		var c := Am.who(_w, _f, int(table[from + i].id))
		if c != null:
			out.append(c)
	return out


## Uma folha presa no mural: papel atrás, tachinha na frente.
class Sheet extends TapedButton:
	var tint := Color("#E0D8C6")
	var block := Color("#121110")
	var fold := 0.0
	var torn := Vector4.ZERO
	var pins := 1
	var pin := Color("#D20A0A")
	var _bg := ColorRect.new()
	var _shade := Control.new()

	func _init() -> void:
		super()
		_shade.show_behind_parent = true
		_shade.mouse_filter = MOUSE_FILTER_IGNORE
		_shade.draw.connect(func() -> void: _shade.draw_rect(Rect2(Vector2(6, 7) + Vector2(torn.x, torn.y), size - Vector2(torn.x + torn.z, torn.y + torn.w)), Color(0, 0, 0, 0.34)))
		add_child(_shade)
		var m := ShaderMaterial.new()
		m.shader = SHEET
		_bg.material = m
		_bg.mouse_filter = MOUSE_FILTER_IGNORE
		_bg.show_behind_parent = true
		_bg.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		add_child(_bg)
		resized.connect(_fit)

	func _fit() -> void:
		var m := _bg.material as ShaderMaterial
		m.set_shader_parameter(&"extent", size)
		m.set_shader_parameter(&"paper", tint)
		m.set_shader_parameter(&"block", block)
		m.set_shader_parameter(&"fold", fold)
		m.set_shader_parameter(&"torn", torn)
		_shade.queue_redraw()
		queue_redraw()

	## A moldura de quem está escolhido ou com o foco.
	func frame_it() -> void:
		if has_focus(true) or chosen:
			draw_rect(Rect2(Vector2(-4, -4), size + Vector2(8, 8)), Color("#D20A0A") if chosen else Color.WHITE, false, 5.0)

	func pin_it() -> void:
		var spots := [Vector2(size.x * 0.5, 9)] if pins == 1 else [Vector2(12, 11), Vector2(size.x - 12, 11)]
		for p: Vector2 in spots:
			draw_circle(p + Vector2(2, 4), 7.0, Color(0, 0, 0, 0.35))
			draw_circle(p, 7.5, pin.darkened(0.25))
			draw_circle(p - Vector2(1, 1), 6.0, pin)
			draw_circle(p - Vector2(2.5, 2.5), 1.8, pin.lightened(0.6))

	func text(words: String, at: Vector2, px: int, tone: Color, weight := 700.0, width := 92.0, room := -1.0, side := HORIZONTAL_ALIGNMENT_LEFT) -> float:
		var f := Fonts.cut(weight, width)
		var w := f.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		while room > 0.0 and w > room and px > 11:
			px -= 1
			w = f.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		var x := at.x if side == HORIZONTAL_ALIGNMENT_LEFT else (at.x - w if side == HORIZONTAL_ALIGNMENT_RIGHT else at.x - w * 0.5)
		draw_string(f, Vector2(roundf(x), roundf(at.y)), words, HORIZONTAL_ALIGNMENT_LEFT, -1, px, tone)
		return w


## Cartaz de uma competição.
class EventSheet extends Sheet:
	var key := ""
	var top := ""
	var big := ""
	var day := ""
	var facts: Array = []
	var price := ""
	var lock := ""
	var signed := false
	var flag := ""
	var _faces := Control.new()
	var _seal := 1.0

	func _init() -> void:
		super()
		pins = 2
		_faces.show_behind_parent = true
		_faces.clip_contents = true
		_faces.mouse_filter = MOUSE_FILTER_IGNORE
		add_child(_faces)

	func dress(kind: String, v: int) -> void:
		key = kind
		var k := kind if kind != "copa" or v == 0 else "copa%d" % v
		var c: Array = LOOKS[k]
		tint = Color(String(c[0]))
		block = Color(String(c[1]))
		set_meta(&"ink", Color(String(c[2])))

	func cast(w: GameWorld, who: Array) -> void:
		for c in _faces.get_children():
			c.queue_free()
		for i in who.size():
			var p := FightKit.cutout(w, who[i], 200, i % 2 == 1, 1.0)
			p.inked = true
			p.set_meta(&"i", i)
			_faces.add_child(p)
		_fit()

	## Bloco vermelho deixa o nome entrar nele; nos escuros o nome começa no papel, senão a letra preta some.
	func _over() -> bool:
		return block.r > 0.6

	func _fit() -> void:
		fold = size.y * (0.56 if _over() else 0.475)
		super()
		_faces.position = Vector2(0, size.y * 0.095)
		_faces.size = Vector2(size.x, fold - size.y * 0.095)
		var n := _faces.get_child_count()
		var px := minf(size.x * (0.96 if n == 1 else 0.70), _faces.size.y * (1.12 if _over() else 1.22))
		for p: Control in _faces.get_children():
			var i := int(p.get_meta(&"i"))
			p.custom_minimum_size = Vector2.ZERO
			p.size = Vector2(px, px)
			var mid := size.x * (0.5 if n == 1 else (0.30 if i == 0 else 0.70))
			p.position = Vector2(mid - px * 0.5, _faces.size.y - px + 1.0)

	func stamp() -> void:
		signed = true
		_seal = 0.0
		set_process(true)
		queue_redraw()

	func _process(delta: float) -> void:
		_seal = minf(1.0, _seal + delta * 5.5)
		queue_redraw()
		if _seal >= 1.0:
			set_process(false)

	func _draw() -> void:
		var k := size.x / 300.0
		var ink: Color = get_meta(&"ink", Color.WHITE)
		var m := 14.0 * k
		var room := size.x - m * 2.0
		# O alto do cartaz: quem organiza, e a bandeira quando ela importa.
		text(top, Vector2(size.x * 0.5, size.y * 0.068), roundi(17 * k), ink, 750.0, 92.0, room - 30.0 * k, HORIZONTAL_ALIGNMENT_CENTER)
		# O nome, na dobra entre a tinta e o papel.
		var lines := big.split("\n")
		var y := size.y * ((0.55 if lines.size() == 1 else 0.50) if _over() else (0.53 if lines.size() == 1 else 0.49))
		for i in lines.size():
			var px := roundi((64.0 if lines.size() == 1 else 56.0) * k)
			PosterLabel.print_line(self, Rect2(m, y, room, px * 0.84), lines[i].to_upper(), px, INK, 122.0)
			y += px * 0.82
		draw_rect(Rect2(m, size.y * 0.735, room, 3.0 * k), INK)
		# Data grande e o que o atleta precisa saber.
		PosterLabel.print_line(self, Rect2(m, size.y * 0.755, room * 0.52, 44.0 * k), day.to_upper(), roundi(42 * k), block if block.get_luminance() < 0.42 else INK, 96.0)
		var fy := size.y * 0.795
		for f: String in facts:
			text(f, Vector2(size.x - m, fy), roundi(17 * k), INK, 750.0, 86.0, room * 0.46, HORIZONTAL_ALIGNMENT_RIGHT)
			fy += 20.0 * k
		if lock != "":
			var r := Rect2(-3, size.y * 0.875, size.x + 6, size.y * 0.125 - 8.0)
			TapeBox.paint(get_canvas_item(), r, Color("#2B2B2D"), 6.0)
			_wrap(lock, r.grow_individual(-m, 0, -m, 0), roundi(17 * k), Color("#E0D8C6"))
		elif not signed:
			text(price, Vector2(m, size.y * 0.945), roundi(25 * k), INK, 850.0, 96.0, room)
		if signed:
			_stamp_it(k)
		pin_it()
		frame_it()

	func _wrap(words: String, box: Rect2, px: int, tone: Color) -> void:
		var f := Fonts.cut(700.0, 84.0)
		var rows := [""]
		for w: String in words.split(" "):
			var next := (String(rows.back()) + " " + w).strip_edges()
			if f.get_string_size(next, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > box.size.x and String(rows.back()) != "":
				rows.append(w)
			else:
				rows[rows.size() - 1] = next
		var step := px * 1.14
		var y := box.get_center().y - step * (rows.size() - 1) * 0.5 + px * 0.34
		for row: String in rows:
			draw_string(f, Vector2(box.position.x, y), row, HORIZONTAL_ALIGNMENT_LEFT, -1, px, tone)
			y += step

	func _stamp_it(k: float) -> void:
		var z := 1.0 + 1.3 * pow(1.0 - _seal, 2.0)
		var tone := Color(RED, 0.25 + 0.67 * _seal)
		draw_set_transform(Vector2(size.x * 0.255, size.y * 0.925), -0.09, Vector2(z, z))
		var wide := 124.0 * k
		draw_rect(Rect2(-wide * 0.5, -18 * k, wide, 36 * k), tone, false, 3.5 * k)
		PosterLabel.print_line(self, Rect2(-wide * 0.5 + 6 * k, -18 * k, wide - 12 * k, 36 * k), I18n.t("Inscrito").to_upper(), roundi(28 * k), tone, 108.0, HORIZONTAL_ALIGNMENT_CENTER)
		draw_set_transform(Vector2.ZERO)


## A folha impressa do ranking: a linha do atleta com marca-texto e, à caneta, o placar contra cada um que ele já pegou.
class RankSheet extends Sheet:
	signal asked(id: int)
	var head := ""
	var sub := ""
	var rows: Array = [] ## {"id","n","name","pts","me","met"}
	var _at := -1

	func _init() -> void:
		super()
		tint = Color("#F1EEE6")
		pins = 2
		pin = Color("#2F6FB4")
		mouse_exited.connect(func() -> void:
			_at = -1
			queue_redraw())

	func top() -> float:
		return 104.0 * Z.k

	func step() -> float:
		return 42.0 * Z.k

	func tall() -> float:
		return top() + step() * rows.size() + 18.0 * Z.k

	func row_at(p: Vector2) -> int:
		var i := floori((p.y - top()) / step())
		return i if i >= 0 and i < rows.size() else -1

	func _gui_input(e: InputEvent) -> void:
		if e is InputEventMouseMotion:
			var i := row_at(e.position)
			if i != _at:
				_at = i
				queue_redraw()
		elif e.is_action_pressed(&"ui_down", true) or e.is_action_pressed(&"ui_up", true):
			var next := (_at if _at >= 0 else -1) + (1 if e.is_action_pressed(&"ui_down", true) else -1)
			if next >= 0 and next < rows.size():
				_at = next
				queue_redraw()
				accept_event()

	func _pressed() -> void:
		var i := row_at(get_local_mouse_position()) if not has_focus(true) or Input.get_last_mouse_velocity() != Vector2.ZERO else _at
		if i < 0:
			i = _at
		if i >= 0 and not bool(rows[i].me):
			Sfx.click()
			asked.emit(int(rows[i].id))

	func _draw() -> void:
		var k := Z.k
		var m := 20.0 * k
		PosterLabel.print_line(self, Rect2(m, 24 * k, size.x - m * 2, 34 * k), head.to_upper(), roundi(33 * k), INK, 104.0)
		text(sub, Vector2(m, 82 * k), roundi(18 * k), Color("#5F584B"), 650.0, 92.0, size.x - m * 2)
		draw_rect(Rect2(m, 92 * k, size.x - m * 2, 3), INK)
		var y := top()
		for i in rows.size():
			var r: Dictionary = rows[i]
			var line := Rect2(m, y, size.x - m * 2, step())
			if bool(r.me):
				draw_rect(Rect2(line.position + Vector2(-4, 7 * k), Vector2(line.size.x + 8, step() - 12 * k)), Color("#FFE14A"))
			elif i == _at:
				draw_rect(line.grow_individual(6, 0, 6, 0), Color(0, 0, 0, 0.08))
			var base := y + step() * 0.66
			text("%d" % int(r.n), Vector2(m + 26 * k, base), roundi(22 * k), INK, 850.0, 92.0, -1, HORIZONTAL_ALIGNMENT_RIGHT)
			var met: Array = r.get("met", [0, 0])
			var known := int(met[0]) + int(met[1]) > 0
			var w := text(String(r.name), Vector2(m + 38 * k, base), roundi(22 * k), INK, 850.0 if bool(r.me) else 650.0, 92.0, size.x - m * 2 - (142 if known else 92) * k)
			if known:
				# Anotado à caneta: quem ganhou de quem.
				var c := Vector2(m + 38 * k + w + 12 * k, base)
				text("%d×%d" % [int(met[0]), int(met[1])], c, roundi(20 * k), PEN, 750.0, 88.0)
				draw_line(c + Vector2(0, 5 * k), c + Vector2(34 * k, 3 * k), PEN, 2.0, true)
			text(str(int(r.pts)), Vector2(size.x - m, base), roundi(22 * k), INK, 750.0, 92.0, -1, HORIZONTAL_ALIGNMENT_RIGHT)
			draw_line(Vector2(m, y + step()), Vector2(size.x - m, y + step()), Color(0, 0, 0, 0.14), 1.0)
			y += step()
		pin_it()
		frame_it()


## As medalhas penduradas em pregos. Fita com a cor da competição, disco com o metal.
class Hooks extends Control:
	var medals: Array = [] ## [semana, tipo, lugar, nome]
	var most := 6

	func _init() -> void:
		mouse_filter = MOUSE_FILTER_IGNORE
		resized.connect(queue_redraw)

	func _draw() -> void:
		var k := Z.k
		var rows := medals.slice(maxi(0, medals.size() - most))
		rows.reverse()
		var n := maxi(3, rows.size())
		var wide := minf(size.x / n, 128.0 * k)
		var x0 := (size.x - wide * n) * 0.5 + wide * 0.5
		# A régua de madeira com os pregos.
		draw_rect(Rect2(6, 13 * k, size.x - 8, 20 * k), Color(0, 0, 0, 0.3))
		draw_rect(Rect2(2, 8 * k, size.x - 8, 20 * k), Color("#6E4A2C"))
		draw_rect(Rect2(2, 8 * k, size.x - 8, 3 * k), Color("#8C6340"))
		for i in n:
			var at := Vector2(x0 + wide * i, 18 * k)
			if i < rows.size():
				_medal(at, rows[i], k, wide)
			draw_circle(at, 5.0 * k, Color("#2A2C2F"))
			draw_circle(at - Vector2(1, 1) * k, 3.0 * k, Color("#B7BCC2"))

	func _medal(at: Vector2, row: Array, k: float, wide: float) -> void:
		var kind := String(row[1])
		var c := at + Vector2(0, 84.0 * k)
		Art.paint(self, at, c, k, Art.tape(kind, Color(String((LOOKS[kind] as Array)[1]))), int(row[2]))
		# Etiqueta de papel com a competição.
		var words := String(row[3])
		var g := Fonts.cut(700.0, 78.0)
		var small := roundi(15 * k)
		while g.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, small).x > wide - 14 * k and small > 10:
			small -= 1
		var w := g.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, small).x
		var tag := Rect2(c.x - w * 0.5 - 5 * k, c.y + 31 * k, w + 10 * k, 20 * k)
		draw_rect(tag, Color("#E0D8C6"))
		draw_string(g, Vector2(tag.position.x + 5 * k, tag.end.y - 5.5 * k), words, HORIZONTAL_ALIGNMENT_LEFT, -1, small, INK)


## Recorte de jornal: o trabalho que paga a academia.
class JobAd extends Sheet:
	var top_line := "Classificados"
	var job := ""
	var line := ""
	var pay := ""

	func _init() -> void:
		super()
		tint = Color("#DAD5C9")
		torn = Vector4(5, 6, 5, 7)
		pin = Color("#3C9A5B")

	func _draw() -> void:
		var k := Z.k
		var m := 18.0 * k
		text(I18n.t(top_line).to_upper(), Vector2(size.x * 0.5, 34 * k), roundi(16 * k), Color("#3F3C37"), 750.0, 104.0, size.x - m * 2, HORIZONTAL_ALIGNMENT_CENTER)
		draw_rect(Rect2(m, 41 * k, size.x - m * 2, 2), INK)
		PosterLabel.print_line(self, Rect2(m, 48 * k, size.x - m * 2, 36 * k), job.to_upper(), roundi(34 * k), INK, 88.0)
		var f := Fonts.cut(550.0, 92.0)
		draw_multiline_string(f, Vector2(m, 106 * k), line, HORIZONTAL_ALIGNMENT_LEFT, size.x - m * 2, roundi(18 * k), 3, Color("#3F3C37"))
		text(pay, Vector2(m, size.y - 20 * k), roundi(24 * k), RED if pay != "" else INK, 850.0, 92.0, size.x - m * 2)
		pin_it()
		frame_it()


## O contrato de profissional, dobrado, com o que o técnico acha disso.
class ProPaper extends Sheet:
	var words := ""
	var who := ""
	var ready_ := false

	func _init() -> void:
		super()
		tint = Color("#F4F1E9")
		pin = Color("#D20A0A")

	func _draw() -> void:
		var k := Z.k
		var m := 20.0 * k
		PosterLabel.print_line(self, Rect2(m, 24 * k, size.x - m * 2, 34 * k), I18n.t("Contrato profissional").to_upper(), roundi(32 * k), INK, 100.0)
		draw_rect(Rect2(m, 64 * k, size.x - m * 2, 3), INK)
		# Linhas do contrato que ninguém lê, e a linha vazia da assinatura.
		var y := 76.0 * k
		if size.y > 262.0 * k:
			y += 6.0 * k
			for i in 3:
				draw_rect(Rect2(m, y, (size.x - m * 2) * [1.0, 0.94, 0.58][i], 5 * k), Color(0, 0, 0, 0.13))
				y += 14 * k
		draw_line(Vector2(m, size.y - 24 * k), Vector2(size.x - m, size.y - 24 * k), INK, 2.0)
		text("×", Vector2(m, size.y - 30 * k), roundi(26 * k), RED, 850.0)
		if words != "":
			# O bilhete do técnico, colado por cima.
			var box := Rect2(m * 0.5, y + 2 * k, size.x - m, size.y - y - 62 * k)
			draw_rect(Rect2(box.position + Vector2(3, 4), box.size), Color(0, 0, 0, 0.2))
			draw_rect(box, Color("#FFE57A"))
			var f := Fonts.cut(650.0, 92.0)
			draw_multiline_string(f, box.position + Vector2(12 * k, 25 * k), words, HORIZONTAL_ALIGNMENT_LEFT, box.size.x - 24 * k, roundi(18 * k), 4, PEN)
		pin_it()
		frame_it()
