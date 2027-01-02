extends RefCounted
## As peças do perfil do atleta nas redes: o número que sobe, a foto do post e o post em papel, com os comentários chegando.
const Parts := preload("res://scripts/ui/phone/phone_parts.gd")
const Feed := preload("res://scripts/systems/athlete_feed.gd")
const Poster := preload("res://scripts/ui/fightweek/shoot_poster.gd")
const Medal := preload("res://scripts/ui/amateur/medal_art.gd")
const Cups := preload("res://scripts/systems/amateur_book.gd")


## Um número em letra de cartaz que corre até o valor novo.
class Tally extends Control:
	var value := 0.0
	var aim := 0.0
	var px := 44
	var tint := Color.WHITE
	var side := HORIZONTAL_ALIGNMENT_LEFT
	var rate := 1.0

	static func make(at: float, height: int, color: Color, align := HORIZONTAL_ALIGNMENT_LEFT) -> Tally:
		var t := Tally.new()
		t.value = at
		t.aim = at
		t.px = height
		t.tint = color
		t.side = align
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		t.custom_minimum_size.y = height * 0.86
		t.resized.connect(t.queue_redraw)
		return t

	func run_to(v: float, seconds: float) -> void:
		aim = v
		rate = absf(aim - value) / maxf(0.05, seconds)
		set_process(true)

	func _process(delta: float) -> void:
		if value == aim:
			set_process(false)
			return
		# Corre depressa no começo e assenta no fim.
		value = move_toward(value, aim, maxf(rate * 0.22, absf(aim - value) * 2.6) * delta)
		queue_redraw()

	func _draw() -> void:
		PosterLabel.print_line(self, Rect2(Vector2.ZERO, size), Fmt.thousands(roundi(value)), px, tint, 100.0, side)


## A foto: o arquivo de verdade (treino gravado, cartaz) ou a montagem do assunto com quem aparece nela.
class Shot extends Control:
	var kind := ""
	var file: Texture2D
	var flash := 0.0
	var brand := ""
	var place := 1
	var _hero: Portrait
	var _foe: Portrait
	var _ink: InkPhoto
	var _marks: Control
	var label: Control

	const PLATES := {"treino": Color("#26282C"), "fas": Color("#1D2B38"), "humor": Color("#C9A227"), "provocar": Color("#8E0B0B"), "casa": Color("#6B5642"), "marca": Color("#ECEAE4"), "podio": Color("#B3100C")}
	const PHOTOS := {"treino": "luta", "fas": "noite", "provocar": "torneio"}

	static func make(w: GameWorld, f: Fighter, row: Dictionary) -> Shot:
		var s := Shot.new()
		s.kind = String(row.get("k", ""))
		s.brand = String(row.get("brand", ""))
		s.place = clampi(int(row.get("pl", 1)), 1, 3)
		s.clip_contents = true
		s.mouse_filter = Control.MOUSE_FILTER_IGNORE
		s.file = Poster.stored(row)
		if s.file == null:
			# Na piada, quem ganha o bigode é quem foi citado; sem nome na legenda, é ele mesmo.
			var named := s.kind == "provocar" or String(row.get("t", "")).contains("{opp}")
			s._compose(w, f, w.fighter(int(row.get("o", -1))) if named else null)
		s.resized.connect(s._lay)
		return s

	func _compose(w: GameWorld, f: Fighter, o: Fighter) -> void:
		if PHOTOS.has(kind):
			_ink = InkPhoto.new()
			_ink.shade = 0.35
			add_child(_ink)
			_ink.paste(MenuShots.photo(PHOTOS[kind]), MenuShots.focus(PHOTOS[kind]), false)
		_hero = FightKit.cutout(w, f, 256, false, 1.04)
		if o != null and kind in ["provocar", "humor"]:
			_foe = FightKit.cutout(w, o, 256, true, 1.04)
			_foe.inked = kind == "provocar"
			add_child(_foe)
		if kind != "humor" or _foe == null:
			add_child(_hero)
		else:
			_hero = null
		_marks = Control.new()
		_marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_marks.draw.connect(_scribble)
		add_child(_marks)

	func _lay() -> void:
		if _ink != null:
			_ink.position = Vector2.ZERO
			_ink.size = size
		var tall := size.y * 1.02
		for p: Portrait in [_hero, _foe]:
			if p == null:
				continue
			p.custom_minimum_size = Vector2.ZERO
			p.size = Vector2(tall, tall)
			p.position.y = size.y - tall + 1.0
		var mid := (size.x - tall) * 0.5
		if _hero != null:
			_hero.position.x = mid - (size.x * 0.2 if _foe != null else (size.x * 0.12 if kind == "marca" else 0.0))
		if _foe != null:
			_foe.position.x = mid + (size.x * 0.2 if _hero != null else 0.0)
		if _marks != null:
			_marks.size = size
			_marks.queue_redraw()
		if label != null:
			label.position = Vector2(14, size.y - label.size.y - 18.0)
		queue_redraw()

	func _draw() -> void:
		if file != null:
			var t := file.get_size()
			var k := maxf(size.x / t.x, size.y / t.y)
			var box := t * k
			draw_texture_rect(file, Rect2(Vector2((size.x - box.x) * 0.5, minf(0.0, (size.y - box.y) * (0.5 if t.x > t.y else 0.16))), box), false)
			return
		draw_rect(Rect2(Vector2.ZERO, size), PLATES.get(kind, Parts.PLATE))
		if kind == "podio":
			PosterLabel.print_line(self, Rect2(0.0, size.y * 0.05, size.x, size.y * 0.62), I18n.t(String(Cups.MEDALS[place - 1])).to_upper(), roundi(size.y * 0.62), Color("#ECEAE4"), 78.0, HORIZONTAL_ALIGNMENT_CENTER)
		if kind == "marca":
			PosterLabel.print_line(self, Rect2(size.x * 0.40, size.y * 0.30, size.x * 0.56, size.y * 0.4), brand, roundi(size.y * 0.30), Parts.RED, 104.0, HORIZONTAL_ALIGNMENT_RIGHT)

	## O que foi riscado por cima: a fita no rosto de quem é provocado, o bigode na piada.
	func _scribble() -> void:
		if flash > 0.0:
			_marks.draw_rect(Rect2(Vector2.ZERO, size), Color(1, 1, 1, flash))
		if kind == "podio" and _hero != null:
			var neck := _hero.position + _hero.size * Vector2(0.5, 0.72)
			Medal.paint(_marks, neck, neck + Vector2(0.0, _hero.size.y * 0.17), _hero.size.y / 330.0, Color("#15171C"), place)
		var who := _foe if _foe != null else (_hero if kind == "humor" else null)
		if who == null:
			return
		var c := who.position + who.size * Vector2(0.5, 0.36)
		var u := who.size.x
		var red := Color("#E3190F")
		if kind == "provocar":
			c.y += u * 0.07
			for s: float in [-1.0, 1.0]:
				var a := c + Vector2(-0.2 * s, -0.2) * u
				var b := c + Vector2(0.2 * s, 0.22) * u
				_marks.draw_polyline(_hand(a, b, int(s) + 3), red, u * 0.028, true)
			return
		# Óculos, bigode e coroa à caneta.
		var ink := Color("#15120E")
		for s: float in [-1.0, 1.0]:
			_marks.draw_arc(c + Vector2(0.072 * s, 0.01) * u, u * 0.058, 0, TAU, 28, ink, u * 0.014, true)
			var curl := PackedVector2Array()
			for i in 13:
				var t := i / 12.0
				curl.append(c + Vector2(s * (0.008 + 0.13 * t), 0.165 + 0.03 * sin(t * PI) - 0.055 * t * t) * u)
			_marks.draw_polyline(curl, ink, u * 0.026, true)
		_marks.draw_line(c + Vector2(-0.016, 0.01) * u, c + Vector2(0.016, 0.01) * u, ink, u * 0.014, true)
		var crown := PackedVector2Array()
		for i in 7:
			crown.append(c + Vector2(-0.15 + 0.05 * i, -0.235 - (0.085 if i % 2 == 1 else 0.0)) * u)
		_marks.draw_polyline(crown, red, u * 0.018, true)
		_marks.draw_polyline(_hand(c + Vector2(-0.16, -0.225) * u, c + Vector2(0.16, -0.225) * u, 2), red, u * 0.018, true)

	static func _hand(a: Vector2, b: Vector2, salt: int) -> PackedVector2Array:
		var out := PackedVector2Array()
		var n := (b - a).orthogonal().normalized()
		for i in 15:
			var t := i / 14.0
			out.append(a.lerp(b, t) + n * sin(t * 7.0 + salt * 1.7) * a.distance_to(b) * 0.014)
		return out


## Um post: foto, legenda, curtidas e quem comentou.
class Post extends PanelContainer:
	var row := {}
	var shot: Shot
	var likes: Tally
	var _says: VBoxContainer
	var _stamp: Control
	var _wait: Array = []
	var _clock := 0.0
	var _tick := 0.0
	var _stamp_t := -1.0
	var _live := false
	var _word := ""

	static func make(w: GameWorld, f: Fighter, data: Dictionary, comments: Array, wide: bool, live := false) -> Post:
		var p := Post.new()
		p.row = data
		p._build(w, f, comments, wide, live)
		return p

	func _build(w: GameWorld, f: Fighter, comments: Array, wide: bool, live: bool) -> void:
		var st := StyleBoxFlat.new()
		st.bg_color = Parts.PAPER if UIColors.TEXT.get_luminance() > 0.5 else Color.WHITE
		add_theme_stylebox_override(&"panel", st)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var box := BoxContainer.new()
		box.vertical = not wide
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_theme_constant_override(&"separation", 0)
		add_child(box)
		shot = Shot.make(w, f, row)
		shot.custom_minimum_size = Vector2(330, 300) if wide else Vector2(0, 300)
		shot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		shot.size_flags_stretch_ratio = 0.72
		box.add_child(shot)
		var v := UIKit.vbox(4)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var pad := UIKit.margin(v, 20, 14, 20, 16)
		pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		box.add_child(pad)
		var big := Parts.pc()
		var cap := Label.new()
		cap.text = Feed.words(w, f, String(row.t), row)
		cap.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		cap.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		cap.add_theme_font_override(&"font", Fonts.cut(760.0, 92.0))
		cap.add_theme_font_size_override(&"font_size", 25 if big else 29)
		cap.add_theme_color_override(&"font_color", Parts.INK)
		cap.add_theme_constant_override(&"line_spacing", -1)
		v.add_child(cap)
		var line := UIKit.hbox(8)
		v.add_child(line)
		likes = Tally.make(0.0 if live else float(row.lk), 40 if big else 46, Parts.RED)
		var words := Fmt.thousands(int(row.lk))
		likes.custom_minimum_size.x = Fonts.poster(words, likes.px, 400.0, 100.0).get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, likes.px).x + 6.0
		line.add_child(likes)
		var l := Label.new()
		l.text = I18n.t("curtidas")
		l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		l.add_theme_font_override(&"font", Fonts.cut(560.0, 92.0))
		l.add_theme_font_size_override(&"font_size", 18 if big else 22)
		l.add_theme_color_override(&"font_color", Color(Parts.INK, 0.62))
		l.size_flags_vertical = Control.SIZE_SHRINK_END
		line.add_child(l)
		_says = UIKit.vbox(5)
		v.add_child(_says)
		_live = live
		if live:
			_wait = comments.duplicate()
			_clock = 0.9
			shot.flash = 1.0
		else:
			for c: Array in comments:
				_say(c)
		set_process(live)

	func _say(c: Array) -> void:
		var t := RichTextLabel.new()
		t.bbcode_enabled = false
		t.fit_content = true
		t.scroll_active = false
		t.mouse_filter = Control.MOUSE_FILTER_IGNORE
		t.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var px := 19 if Parts.pc() else 23
		t.add_theme_font_override(&"normal_font", Fonts.cut(480.0, 96.0))
		t.add_theme_font_size_override(&"normal_font_size", px)
		t.add_theme_color_override(&"default_color", Parts.INK)
		t.push_font(Fonts.cut(820.0, 94.0), px)
		t.push_color(Parts.RED if c.size() > 2 else Parts.INK)
		t.add_text(String(c[0]) + "  ")
		t.pop()
		t.pop()
		t.add_text(String(c[1]))
		_says.add_child(t)
		if _live and Anim.on():
			t.modulate.a = 0.0
			t.create_tween().tween_property(t, "modulate:a", 1.0, 0.18)

	## A chegada: a foto revela, as curtidas correm e cada comentário entra com o seu aviso.
	func _process(delta: float) -> void:
		if not _live:
			set_process(false)
			return
		if shot.flash > 0.0:
			shot.flash = move_toward(shot.flash, 0.0, delta * 2.4)
			if shot._marks != null:
				shot._marks.queue_redraw()
			elif shot.file != null:
				shot.modulate = Color.WHITE.lerp(Color(2.4, 2.4, 2.4), shot.flash)
		if likes.aim != float(row.lk):
			likes.run_to(float(row.lk), 1.9)
		_tick -= delta
		if likes.value != likes.aim and _tick <= 0.0:
			_tick = 0.085
			Sfx.play("passo", -22.0, 0.1)
		if not _wait.is_empty():
			_clock -= delta
			if _clock <= 0.0:
				_clock = 0.62
				_say(_wait.pop_front())
				Sfx.play("notify_good", -17.0, 0.06)
			return
		if _stamp_t < 0.0 and _word != "" and likes.value == likes.aim:
			_stamp_t = 0.0
			_press()
			Sfx.play("impacto_grave", -6.0)
			AudioManager.vibrate(30)
		if _stamp_t >= 0.0:
			_stamp_t = minf(1.0, _stamp_t + delta * 6.0)
			_stamp.scale = Vector2.ONE * lerpf(1.7, 1.0, _stamp_t)
			_stamp.modulate.a = _stamp_t
			if _stamp_t >= 1.0:
				set_process(false)
		elif _word == "" and likes.value == likes.aim and shot.flash <= 0.0:
			set_process(false)

	## A palavra colada na foto quando o post passou do normal.
	func stamp(words: String) -> void:
		_word = words
		if not _live:
			_press()

	func _press() -> void:
		_stamp = Control.new()
		_stamp.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var px := 34 if Parts.pc() else 40
		var font := Fonts.poster(_word, px, 600.0, 104.0)
		var wide := font.get_string_size(_word, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x + 34.0
		_stamp.size = Vector2(wide, px * 1.36)
		_stamp.pivot_offset = _stamp.size * 0.5
		_stamp.rotation = -0.05
		_stamp.draw.connect(func() -> void:
			TapeBox.paint(_stamp.get_canvas_item(), Rect2(Vector2.ZERO, _stamp.size), Parts.RED, 6.0, 0.0, 0.0, true, Vector2(8, 8), 1.0)
			PosterLabel.print_line(_stamp, Rect2(17, 0, wide - 34.0, _stamp.size.y), _word, px, Color.WHITE, 104.0))
		shot.add_child(_stamp)
		shot.label = _stamp
		shot._lay()


## Quem falou dele: o rosto do adversário e a frase, como saiu na notícia.
class Jab extends HBoxContainer:
	static func make(w: GameWorld, o: Fighter, words: String) -> Jab:
		var j := Jab.new()
		j.mouse_filter = Control.MOUSE_FILTER_IGNORE
		j.add_theme_constant_override(&"separation", 0)
		var face := FightKit.cutout(w, o, 112, false, 1.06)
		face.size_flags_vertical = Control.SIZE_SHRINK_END
		j.add_child(face)
		var box := PanelContainer.new()
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var st := StyleBoxFlat.new()
		st.bg_color = Parts.RED
		st.content_margin_left = 18
		st.content_margin_right = 18
		st.content_margin_top = 10
		st.content_margin_bottom = 12
		box.add_theme_stylebox_override(&"panel", st)
		var l := Label.new()
		l.text = words
		l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.add_theme_font_override(&"font", Fonts.cut(720.0, 94.0))
		l.add_theme_font_size_override(&"font_size", 22 if Parts.pc() else 26)
		l.add_theme_color_override(&"font_color", Color.WHITE)
		box.add_child(l)
		j.add_child(box)
		return j
