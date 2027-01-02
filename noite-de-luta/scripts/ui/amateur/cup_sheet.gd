extends "res://scripts/ui/amateur/wall_parts.gd".Sheet
## A súmula do campeonato, o papel que o atleta leva para casa: a medalha, luta por luta com a estrela do técnico, e o
## que mudou na vida dele. O nome da competição vem impresso; o resto a mesa preenche à caneta, uma linha por vez.
const Am := preload("res://scripts/systems/amateur_circuit.gd")
const Book := preload("res://scripts/systems/amateur_book.gd")
const Art := preload("res://scripts/ui/amateur/medal_art.gd")
const Z := preload("res://scripts/ui/create/sheet_size.gd")
const Flag := preload("res://scripts/ui/components/nation_flag.gd")
const Looks := preload("res://scripts/ui/amateur/wall_parts.gd")
const INK := Color("#121110")
const PEN := Color("#1F3C8A")
const RED := Color("#D20A0A")
const FAINT := Color("#5F584B")
const ROW := 46.0
const CELL := 70.0

var _name := ""
var _small := ""
var _word := ""
var _medal := 0
var _ribbon := Color.BLACK
var _fights: Array = [] ## [rodada, nome, país, venceu, como, estrela]
var _facts: Array = [] ## [rótulo, valor antigo ou "", valor novo, cor]
var _hurt := ""
var _best := false
var _flags := false
var _t := -1.0
var _end := 0.0
var _told := 0


func _init() -> void:
	super()
	tint = Color("#F1EEE6")
	pins = 2
	focus_mode = FOCUS_NONE
	mouse_default_cursor_shape = CURSOR_ARROW


func fill(w: GameWorld, f: Fighter, c: Dictionary, out: Dictionary) -> void:
	var k := String(out.k)
	var place := int(out.place)
	_name = String(out.name)
	_small = "%s · %s" % [Matchmaker.division_name(f.division), GameWorld.week_text(int(c.ev.week))]
	_medal = int(out.get("medal", 0))
	_ribbon = Art.tape(k, Color(String((Looks.LOOKS[k] as Array)[1])))
	_best = bool(out.get("best", false))
	_flags = k in ["cont", "mun"]
	if bool(out.miss):
		_word = I18n.t("Fora na balança")
	elif k == "inter":
		_word = I18n.t("Vitória") if place == 1 else I18n.t("Derrota")
	elif _medal > 0:
		_word = I18n.t(String(Book.MEDALS[_medal - 1]))
	else:
		_word = Am.round_name(8 if place == 5 else 16, k)
	_fights = []
	for x: Dictionary in out.fights:
		_fights.append([Am.round_name(int(x.al), k), String(x.name), String(x.nat), bool(x.won), _how(x), bool(x.ok)])
	_facts = []
	var was := int(out.rank0)
	var now := int(out.get("rank", was))
	_facts.append([I18n.t("Ranking nacional"), Fmt.ordinal(was) if was != now else "", Fmt.ordinal(now), PEN])
	if int(out.pts) > 0:
		_facts.append([I18n.t("Pontos"), "", "+%d" % int(out.pts), PEN])
	var met := _fights.filter(func(x: Array) -> bool: return bool(x[5])).size()
	if not _fights.is_empty():
		_facts.append([I18n.t("Metas do técnico"), "", "%d/%d" % [met, _fights.size()], PEN])
	if float(out.prize) > 0.0:
		_facts.append([I18n.t("Ajuda de custo"), "", Fmt.money(float(out.prize)), PEN])
	if out.has("grant"):
		_facts.append([I18n.t("Bolsa por semana"), "", Fmt.money(float(out.grant)), PEN])
	_facts.append([I18n.t("Cartel amador"), "", Am.record_text(f), PEN])
	_hurt = I18n.t("Lesão: %s") % I18n.t(String(out.hurt)) if String(out.get("hurt", "")) != "" else ""
	if _hurt == "" and f.suspension > 0 and _fights.size() > 0 and not bool(_fights.back()[3]):
		_hurt = I18n.t("Suspensão médica até %s") % GameWorld.week_short(w.week + f.suspension)
	queue_redraw()


static func _how(x: Dictionary) -> String:
	match String(x.m):
		"KO", "TKO":
			return "%s %dR %s" % [String(x.m), int(x.r), Fmt.clock(int(x.t))]
		"FIN":
			return I18n.t("finalização") + " %dR" % int(x.r)
	return I18n.t("pontos")


func _across(wide: float) -> int:
	return 3 if wide > 640.0 * Z.k else 2


func tall(wide: float) -> float:
	var k := Z.k
	return (104.0 + 148.0 + ROW * _fights.size() + 24.0 + CELL * ceili(float(_facts.size()) / _across(wide)) + (40.0 if _hurt != "" else 0.0) + 18.0) * k


func start() -> void:
	_told = 0
	_t = 0.0
	_end = 1.0 + 0.34 * _fights.size() + 0.24 * _facts.size() + (0.5 if _best else 0.0) + 0.4
	if not Anim.on():
		_t = _end
	set_process(true)


func busy() -> bool:
	return _t >= 0.0 and _t < _end


func skip() -> void:
	_t = _end
	queue_redraw()


func _process(delta: float) -> void:
	if _t < 0.0:
		set_process(false)
		return
	_t += delta
	var n := 0
	for i in 1 + _fights.size() + _facts.size() + int(_best):
		if _at(i) <= _t:
			n += 1
	if n > _told:
		if _told == 0:
			AudioManager.play("achievement" if _medal > 0 else "bate", -7.0)
			if _medal > 0:
				AudioManager.react("aplauso", -12.0)
		elif _best and n == 1 + _fights.size() + _facts.size() + 1:
			AudioManager.play("bate", -3.0)
		else:
			AudioManager.play("tab", -10.0, 0.10)
		_told = n
	if _t >= _end:
		_t = -1.0
		set_process(false)
	queue_redraw()


## Segundo em que a linha `i` aparece: 0 é a colocação, depois as lutas, os números e o carimbo.
func _at(i: int) -> float:
	if i == 0:
		return 0.15
	if i <= _fights.size():
		return 0.75 + 0.34 * (i - 1)
	return 0.75 + 0.34 * _fights.size() + 0.24 * (i - 1 - _fights.size()) + (0.25 if i > _fights.size() + _facts.size() else 0.0)


func _seen(i: int, fast := 0.20) -> float:
	return 1.0 if _t < 0.0 else clampf((_t - _at(i)) / fast, 0.0, 1.0)


func _draw() -> void:
	var k := Z.k
	var m := 24.0 * k
	var room := size.x - m * 2.0
	PosterLabel.print_line(self, Rect2(m, 24 * k, room, 42 * k), _name.to_upper(), roundi(40 * k), INK, 106.0)
	text(_small, Vector2(m, 88 * k), roundi(18 * k), FAINT, 650.0, 92.0, room)
	draw_rect(Rect2(m, 98 * k, room, 3), INK)
	# A colocação, grande. Com medalha, ela pende da linha ao lado do nome.
	var s := _seen(0, 0.22)
	var y := 104.0 * k
	if s > 0.0:
		var x := m
		if _medal > 0:
			var c := Vector2(m + 46 * k, y + 88 * k)
			Art.paint(self, Vector2(c.x, y - 4 * k), c - Vector2(0, (1.0 - s) * 40 * k), 1.55 * k, _ribbon, _medal)
			x += 110 * k
		var px := roundi((92 if _medal > 0 else 64) * k)
		var box := Rect2(x, y + (30 if _medal > 0 else 40) * k, room - (x - m), px * 0.84)
		PosterLabel.print_line(self, box, _word.to_upper(), px, Color(RED if _medal > 0 else INK, s), 118.0)
	y += 148.0 * k
	draw_rect(Rect2(m, y, room, 2), INK)
	for i in _fights.size():
		_line(i, y + ROW * k * i, m, room, k)
	y += ROW * k * _fights.size() + 24.0 * k
	_numbers_grid(y, m, room, k)
	if _hurt != "":
		var base := y + CELL * k * ceili(float(_facts.size()) / _across(size.x)) + 20 * k
		text(_hurt, Vector2(m, base), roundi(20 * k), Color(RED, _seen(_fights.size() + _facts.size())), 750.0, 92.0, room)
	if _best:
		_stamp(k, m)
	pin_it()


func _line(i: int, y: float, m: float, room: float, k: float) -> void:
	var r: Array = _fights[i]
	var base := y + ROW * k * 0.66
	draw_line(Vector2(m, y + ROW * k), Vector2(m + room, y + ROW * k), Color(0, 0, 0, 0.16), 1.0)
	var first := minf(room * 0.25, 150.0 * k)
	text(String(r[0]), Vector2(m, base), roundi(16 * k), FAINT, 650.0, 84.0, first - 8 * k)
	var s := _seen(1 + i)
	if s <= 0.0:
		return
	var won := bool(r[3])
	var x := m + first
	if _flags:
		_flag(Rect2(x, base - 17 * k, 28 * k, 18.7 * k), String(r[2]))
		x += 36 * k
	var star := bool(r[5])
	var words := String(r[4])
	var f := Fonts.cut(750.0, 86.0)
	var px := roundi(21 * k)
	var verdict := (I18n.t("venceu") if won else I18n.t("perdeu")) + "  " + words
	var wide := minf(f.get_string_size(verdict, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x, room * 0.44)
	var right := m + room - 30 * k
	text(String(r[1]), Vector2(x, base), roundi(23 * k), Color(INK, s), 750.0, 92.0, right - wide - 12 * k - x)
	text(verdict, Vector2(right, base), px, Color(PEN if won else RED, s), 750.0, 86.0, room * 0.44, HORIZONTAL_ALIGNMENT_RIGHT)
	if star:
		_star(Vector2(m + room - 11 * k, base - 8 * k), 11.0 * k * (1.0 + 0.9 * (1.0 - s)), Color(RED, s))


func _star(c: Vector2, r: float, tone: Color) -> void:
	var out := PackedVector2Array()
	for i in 10:
		out.append(c + Vector2.from_angle(-PI * 0.5 + TAU * i / 10.0) * (r if i % 2 == 0 else r * 0.45))
	draw_colored_polygon(out, tone)


## Os números que mudaram. O antigo fica riscado ao lado do novo.
func _numbers_grid(y: float, m: float, room: float, k: float) -> void:
	var n := _across(size.x)
	var wide := room / n
	for i in _facts.size():
		var r: Array = _facts[i]
		var at := Vector2(m + wide * (i % n), y + CELL * k * (i / n))
		text(String(r[0]), at + Vector2(0, 14 * k), roundi(16 * k), FAINT, 650.0, 88.0, wide - 10 * k)
		var s := _seen(1 + _fights.size() + i)
		if s <= 0.0:
			continue
		var x := at.x
		var px := roundi(31 * k)
		if String(r[1]) != "":
			var w := text(String(r[1]), Vector2(x, at.y + 45 * k), px, Color(INK, 0.55), 750.0, 90.0)
			draw_line(Vector2(x - 3 * k, at.y + 36 * k), Vector2(x - 3 * k + (w + 6 * k) * s, at.y + 32 * k), RED, 3.0 * k, true)
			x += w + 14 * k
		text(String(r[2]), Vector2(x, at.y + 45 * k), px, Color(r[3] as Color, s), 850.0, 90.0, at.x + wide - x - 8 * k)


func _stamp(k: float, m: float) -> void:
	var s := _seen(1 + _fights.size() + _facts.size(), 0.18)
	if s <= 0.0:
		return
	var z := 1.0 + 1.4 * pow(1.0 - s, 2.0)
	var words := I18n.t("Melhor do campeonato").to_upper()
	var wide := minf(250.0 * k, size.x * 0.42)
	# Folha estreita: a colocação ocupa a linha toda, e o carimbo cai logo abaixo dela.
	var narrow := size.x < 640.0 * k
	draw_set_transform(Vector2(size.x - m - wide * 0.52, (234 if narrow else 176) * k), -0.05 if narrow else -0.10, Vector2(z, z) * (0.84 if narrow else 1.0))
	draw_rect(Rect2(-wide * 0.5, -24 * k, wide, 48 * k), Color(PEN, 0.2 + 0.7 * s), false, 4.0 * k)
	PosterLabel.print_line(self, Rect2(-wide * 0.5 + 9 * k, -24 * k, wide - 18 * k, 48 * k), words, roundi(28 * k), Color(PEN, 0.2 + 0.7 * s), 100.0, HORIZONTAL_ALIGNMENT_CENTER)
	draw_set_transform(Vector2.ZERO)


func _flag(r: Rect2, code: String) -> void:
	var at := Flag._codes.find(code)
	if at >= 0:
		draw_texture_rect_region(Flag.FLAGS, r, Rect2(104 * (at % 16) + 4, 72 * (at >> 4) + 4, 96, 64))
