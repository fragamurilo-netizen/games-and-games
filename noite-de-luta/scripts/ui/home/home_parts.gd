extends RefCounted
## As peças da tela inicial do atleta: as portas em letra de cartaz, a placa com o nome, a fala do técnico, o aviso do
## celular e a foto dele na academia.
const Flag := preload("res://scripts/ui/components/nation_flag.gd")
const SHEET := preload("res://scripts/ui/poster/cartaz.gdshader")
const BLACK := Color("#0B0B0C")
const PLATE := Color("#161617")
const BONE := Color("#E0D8C6")
const RED := Color("#D20A0A")


## Uma porta da vida dele: o nome em letra de cartaz e, na outra ponta, o que há lá dentro hoje.
class Door extends TapedButton:
	var title := ""
	var value := ""
	var px := 44
	var ink := Color.WHITE
	var tint := Color(0, 0, 0, 0)
	## Faltam ver: o quadradinho vermelho do celular.
	var count := 0

	static func make(words: String, now: String, go: Callable, color := Color(0, 0, 0, 0)) -> Door:
		var d := Door.new()
		d.title = words
		d.value = now
		d.tint = color
		d.ink = UIColors.TEXT
		d.accessibility_name = words if now == "" else words + ": " + now
		d.pressed.connect(func() -> void:
			Sfx.click()
			go.call())
		d.mouse_entered.connect(d.queue_redraw)
		d.mouse_exited.connect(d.queue_redraw)
		return d

	func _draw() -> void:
		if size.x < 60.0:
			return
		var on := _stuck() > 0.0
		if on or is_hovered():
			TapeBox.paint(get_canvas_item(), Rect2(Vector2.ZERO, size).grow_individual(0, -3, 0, -3), UIColors.L_RED if on else HOVER, 6.0, 0.0, 0.0, true, Vector2(14, 14), _grow if on else 1.0)
		var tone := Color.WHITE if on or is_hovered() else ink
		var used := PosterLabel.print_line(self, Rect2(0, 0, size.x * (0.66 if value != "" else 1.0), size.y), title.to_upper(), px, tone, 76.0)
		var right := size.x
		if count > 0:
			var side := roundf(px * 0.62)
			var box := Rect2(right - side, (size.y - side) * 0.5, side, side)
			draw_rect(box, Color.WHITE if on else UIColors.L_RED)
			write(str(mini(count, 99)), box, roundi(px * 0.48), 860.0, UIColors.L_RED if on else Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, 92.0)
			right -= side + 12.0
		if value != "":
			var shade := tone if on else (tint if tint.a > 0.0 else Color(tone, 0.74))
			write(value, Rect2(used + 18.0, 0, right - used - 18.0, size.y + px * 0.16), roundi(px * 0.47), 640.0, shade, HORIZONTAL_ALIGNMENT_RIGHT, 92.0)


## O nome dele, grande, com a bandeira e as linhas de baixo (cartel, posição, categoria; camp e peso).
class Plate extends Control:
	var first := ""
	var last := ""
	var nation := ""
	var facts: Array = [] ## [[texto, cor], ...]
	var px := 84

	func _init() -> void:
		mouse_filter = MOUSE_FILTER_IGNORE
		size_flags_horizontal = SIZE_EXPAND_FILL
		resized.connect(queue_redraw)

	static func of(f: Fighter, lines: Array, big: int) -> Plate:
		var p := Plate.new()
		p.first = (f.last if f.family_first else f.first) if f.nickname == "" else f.first + " “" + f.nickname + "”"
		p.last = f.first if f.family_first else f.last
		if p.last == "":
			p.last = f.first
			p.first = ""
		p.nation = f.nation
		p.facts = lines
		p.px = big
		p.accessibility_name = ", ".join([f.display_name()] + lines.map(func(l: Array) -> String: return String(l[0])))
		p.custom_minimum_size.y = p._high()
		return p

	func _small() -> float:
		return px * 0.42

	func _row() -> float:
		return roundf(px * 0.36)

	func _high() -> float:
		return _small() + px * 0.80 + 10.0 + _row() * facts.size()

	func _draw() -> void:
		if size.x < 60.0:
			return
		PosterLabel.print_line(self, Rect2(0, 0, size.x, _small()), first.to_upper(), roundi(px * 0.40), Color(1, 1, 1, 0.78), 92.0)
		PosterLabel.print_line(self, Rect2(0, _small(), size.x, px * 0.80), last.to_upper(), px, Color.WHITE, 112.0)
		var y := _small() + px * 0.80 + 10.0
		for i in facts.size():
			var x := 0.0
			var h := _row()
			var code := Flag._codes.find(nation)
			if i == 0 and code >= 0:
				var wide := roundf(h * 0.98)
				draw_texture_rect_region(Flag.FLAGS, Rect2(0, y + (h - wide / 1.5) * 0.5, wide, wide / 1.5), Rect2(104 * (code % 16) + 4, 72 * (code >> 4) + 4, 96, 64))
				x = wide + 11.0
			var at := clampi(roundi(h * 0.72), 17, 26)
			var words := String(facts[i][0])
			var font := Fonts.cut(680.0, 92.0)
			for wide_: float in [92.0, 82.0, 72.0]:
				font = Fonts.cut(680.0, wide_)
				if font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, at).x <= size.x - x:
					break
			draw_string(font, Vector2(x, roundf(y + h * 0.5 + at * 0.35)), words, HORIZONTAL_ALIGNMENT_LEFT, size.x - x, at, facts[i][1])
			y += h


## A fala do técnico, como legenda: o nome na fita e a frase na tira preta.
class Speech extends Control:
	var who := ""
	var words := ""
	var px := 23
	var most := 0.0 ## largura máxima da tira
	var _lines: PackedStringArray = []

	func _init() -> void:
		mouse_filter = MOUSE_FILTER_IGNORE

	static func of(name_: String, text: String, size_px: int) -> Speech:
		var s := Speech.new()
		s.who = name_
		s.words = text
		s.px = size_px
		s.accessibility_name = name_ + ": " + text
		return s

	func _font() -> Font:
		return Fonts.cut(620.0, 96.0)

	## Quebra na largura dada e diz o tamanho da tira.
	func fit(room: float) -> Vector2:
		most = room
		_lines.clear()
		var line := ""
		var wide := 0.0
		for w: String in words.split(" "):
			var next := (line + " " + w).strip_edges()
			if line != "" and _font().get_string_size(next, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > room - px * 1.7:
				_lines.append(line)
				line = w
			else:
				line = next
		_lines.append(line)
		for l: String in _lines:
			wide = maxf(wide, _font().get_string_size(l, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x)
		var out := Vector2(minf(room, wide + px * 1.7), _lines.size() * px * 1.26 + px * 1.5)
		custom_minimum_size.y = out.y
		return out

	func _draw() -> void:
		if _lines.is_empty():
			return
		var tab := px * 0.50
		TapeBox.paint(get_canvas_item(), Rect2(0, tab, size.x, size.y - tab), Color("#1B1B1D"), 6.0)
		var f := Fonts.cut(820.0, 84.0)
		var small := roundi(px * 0.78)
		var wide := f.get_string_size(who.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, small).x
		TapeBox.paint(get_canvas_item(), Rect2(px * 0.5, 0, wide + px, px * 1.14), Color("#E0D8C6"), 4.0)
		draw_string(f, Vector2(px, px * 0.57 + small * 0.35), who.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, small, Color("#121110"))
		var y := tab + px * 1.72
		for l: String in _lines:
			draw_string(_font(), Vector2(px * 0.85, y), l, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color.WHITE)
			y += px * 1.26


## Papel preto rasgado de um lado, atrás do texto que fica por cima da cena.
class Sheet extends ColorRect:
	func _init(torn := Vector4(0, 0, 16, 0), tone := Color("#0B0B0C")) -> void:
		mouse_filter = MOUSE_FILTER_IGNORE
		var m := ShaderMaterial.new()
		m.shader = SHEET
		m.set_shader_parameter(&"paper", tone)
		m.set_shader_parameter(&"block", tone)
		m.set_shader_parameter(&"torn", torn)
		material = m
		resized.connect(func() -> void: m.set_shader_parameter(&"extent", size))


## Ele na academia, sem a cena ao vivo: a foto do último treino ou a casa vista da porta com ele na frente.
class Still extends Control:
	var photo: Texture2D
	## Onde ele está na foto, em fração da largura dela. Negativo: a foto é só da casa.
	var him := -1.0
	var body: Control
	## Onde ele fica quando a foto é só da casa: centro (fração da largura) e altura (fração da tela).
	var spot := Vector2(0.72, 1.02)

	func _init() -> void:
		mouse_filter = MOUSE_FILTER_IGNORE
		clip_contents = true
		resized.connect(_place)

	static func of(w: GameWorld, f: Fighter, shot: Texture2D, house: String) -> Still:
		var s := Still.new()
		s.photo = shot
		if shot == null:
			if ResourceLoader.exists(house):
				s.photo = load(house)
			s.body = FightKit.cutout(w, f, 420, false, 1.0)
			s.body.mouse_filter = MOUSE_FILTER_IGNORE
			s.add_child(s.body)
		return s

	func _place() -> void:
		if body != null and size.y > 20.0:
			var side := minf(size.y * spot.y, size.x * 0.86)
			body.custom_minimum_size = Vector2.ZERO
			body.size = Vector2(side, side).round()
			body.position = Vector2(clampf(size.x * spot.x - side * 0.5, -side * 0.2, size.x - side * 0.86), size.y - side).round()
		queue_redraw()

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color("#0B0B0C"))
		if photo == null or size.x < 20.0 or size.y < 20.0:
			return
		var ts := photo.get_size()
		var crop := size / maxf(size.x / ts.x, size.y / ts.y)
		var from := (ts - crop) * Vector2(0.5, 0.42)
		if him >= 0.0:
			from.x = clampf(him * ts.x - spot.x * crop.x, 0.0, ts.x - crop.x)
		draw_texture_rect_region(photo, Rect2(Vector2.ZERO, size), Rect2(from, crop), Color(0.62, 0.62, 0.64) if body != null else Color.WHITE)
