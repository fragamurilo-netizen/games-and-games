class_name AthletePoster
extends Control
## O cartaz de divulgação: um atleta (ou a equipe inteira) em cores sobre a tinta da liga, com a marca dela atrás, e a
## tira de papel com o nome em tipo de madeira. É o alto da ficha, da equipe e de quem tem o cinturão.

const Art := preload("res://scripts/ui/brand/competition_art.gd")

var world: GameWorld
var people: Array = []
var look := {}
## O nome grande da tira.
var headline := ""
## Linhas impressas: no alto da tinta (esquerda e direita), acima do nome e no pé do papel.
var high := ["", ""]
var over := ["", ""]
var foot := ["", "", ""]
var flag := ""
var torn := Vector4(0, 7, 0, 9)
## Uma peça no lugar dos rostos (o cinturão vago).
var emblem: Control
## Cartaz pequeno de parede: só o que se ganhou, o sobrenome e uma linha no pé, em letra maior.
var brief := false
## O escolhido da parede: o nome leva a tira de fita embaixo.
var picked := false:
	set(v):
		picked = v
		if _type != null:
			_type.queue_redraw()

var _sheet: Control
var _back: Control
var _type: Control
var _faces: Array[Portrait] = []
var _flag_view: Control
var _fold := 0.0
var _unit := 1.0
var _inks := {}


## O cartaz de um atleta, com a liga em que ele luta.
static func of_athlete(w: GameWorld, f: Fighter) -> AthletePoster:
	var p := AthletePoster.new()
	p.world = w
	p.people = [f]
	p.look = OrgLook.of(Art.ident_of(w, f))
	var first := f.last if f.family_first else f.first
	var last := f.first if f.family_first else f.last
	if last.strip_edges() == "":
		last = first
		first = ""
	p.headline = last
	var rank := (I18n.t("Aposentada") if f.is_female() else I18n.t("Aposentado")) if f.retired else w.rank_text(f)
	p.high = [Matchmaker.division_short(f.division), rank]
	p.over = [first, "“%s”" % f.nickname if f.nickname != "" else ""]
	var team := w.team(f.team_id)
	p.foot = [f.record_text() if f.is_pro() else FightKit.record_detail(f), Fmt.plural(w.age_of(f), "ano", "anos"), team.name if team != null else I18n.t("Sem equipe")]
	p.flag = f.nation
	p._make()
	return p


## A equipe reunida: os rostos lado a lado na cor da casa.
static func of_team(w: GameWorld, club: Team, crew: Array) -> AthletePoster:
	var p := AthletePoster.new()
	p.world = w
	p.people = crew.slice(0, 5)
	p.look = {"stripe": club.color1, "c1": club.color1, "c2": club.color2}
	p.headline = club.name
	p.high = [club.city, ""]
	var booked := crew.filter(func(f: Fighter) -> bool: return f.bout_id >= 0).size()
	p.foot = [Fmt.plural(crew.size(), "atleta", "atletas"), "", I18n.t("%d com luta") % booked if booked > 0 else ""]
	p._make()
	return p


## Quem ganhou alguma coisa: o prêmio no alto, o nome e o porquê. `short` é o cartaz pequeno, de parede; `house`, as
## cores de outra liga que não a do atleta.
static func of_prize(w: GameWorld, f: Fighter, prize: String, why: String, short := false, house := {}) -> AthletePoster:
	var p := AthletePoster.new()
	p.world = w
	p.people = [f]
	p.look = house if not house.is_empty() else OrgLook.of(Art.ident_of(w, f))
	p.brief = short
	var last := f.first if f.family_first else f.last
	p.headline = last if last.strip_edges() != "" else f.first
	p.high = [prize, ""]
	if short:
		p.torn = Vector4(0, 3, 0, 4)
		p.foot = [why, "", ""]
	else:
		p.over = [f.last if f.family_first else f.first, "“%s”" % f.nickname if f.nickname != "" else ""]
		p.foot = [why, "", f.record_text()]
	p._make()
	return p


## O corner da casa: quem trabalha nela. `people` traz as fichas da comissão no lugar de atletas.
static func of_crew(w: GameWorld, club: Team) -> AthletePoster:
	var p := AthletePoster.new()
	p.world = w
	p.people = club.staff.slice(0, 5)
	p.look = {"stripe": club.color1, "c1": club.color1, "c2": club.color2}
	p.headline = I18n.t("Comissão")
	p.high = [club.name, ""]
	p.foot = [Fmt.plural(club.staff.size(), "profissional", "profissionais"), "", I18n.t("Clima %s") % I18n.t(Crew.climate_label(club.climate)).to_lower()]
	p._make()
	return p


## Uma pessoa da comissão (a ficha do StaffMarket). `role` vai no alto e `low`, no pé do papel.
static func of_staff(w: GameWorld, club: Team, s: Dictionary, role: String, low: Array) -> AthletePoster:
	var p := AthletePoster.new()
	p.world = w
	p.people = [s]
	p.look = {"stripe": club.color1, "c1": club.color1, "c2": club.color2}
	p.headline = String(s["name"])
	p.high = [role, ""]
	p.foot = low
	p._make()
	return p


## Cinturão sem dono: a peça apagada no lugar do rosto.
static func of_vacant(w: GameWorld, belt_look: Dictionary, tag: String, why: String) -> AthletePoster:
	var p := AthletePoster.new()
	p.world = w
	p.look = belt_look
	p.brief = true
	p.torn = Vector4(0, 3, 0, 4)
	p.headline = I18n.t("Vago")
	p.high = [tag, ""]
	p.foot = [why, "", ""]
	p.emblem = BeltArt.make(belt_look, 240.0, true)
	p._make()
	return p


## O nome da tira muda sem refazer o cartaz (o editor, enquanto se escreve).
func name_it(f: Fighter) -> void:
	var first := f.last if f.family_first else f.first
	var last := f.first if f.family_first else f.last
	if last.strip_edges() == "":
		last = first
		first = ""
	headline = last
	over = [first, "“%s”" % f.nickname if f.nickname != "" else ""]
	_place()


func open(go: Callable, named := "") -> AthletePoster:
	var tap := Button.new()
	tap.name = "Tap"
	tap.theme_type_variation = "RowOverlay"
	for state: StringName in [&"hover", &"pressed", &"hover_pressed", &"focus"]:
		tap.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	tap.accessibility_name = named if named != "" else headline
	tap.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	tap.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tap.pressed.connect(func():
		Sfx.click()
		go.call())
	add_child(tap)
	return self


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	resized.connect(_place)
	ready.connect(_place)


func _make() -> void:
	_inks = FightPoster.inks(look)
	material = _paper()
	_back = _layer(Control.new())
	_back.draw.connect(_draw_back)
	_layer(_worn(0.26))
	# Com mais de dois, os de fora ficam atrás dos do meio.
	var order := range(people.size())
	order.sort_custom(func(i: int, j: int) -> bool: return absf(i - (people.size() - 1) * 0.5) > absf(j - (people.size() - 1) * 0.5))
	_faces.resize(people.size())
	for i: int in order:
		var px := 410 if people.size() == 1 else 300
		var face: Portrait
		if people[i] is Fighter:
			face = FightKit.cutout(world, people[i], px)
		else:
			face = FightKit.staff_portrait(people[i], px, look["c1"])
			face.cutout = true
			# Sozinho e em cores, o retrato pintado da comissão destoa do papel: sai impresso em preto.
			face.inked = people.size() == 1
		face.name = "AthleteHeroPortrait" if people.size() == 1 else "Crew%d" % i
		face.bust = people.size() == 1
		if people.size() == 1 and face.belt:
			face.set_profile_belt()
		face.mouse_filter = Control.MOUSE_FILTER_IGNORE
		face.custom_minimum_size = Vector2.ZERO
		_faces[i] = face
		add_child(face)
	if emblem != null:
		emblem.mouse_filter = Control.MOUSE_FILTER_IGNORE
		emblem.custom_minimum_size = Vector2.ZERO
		add_child(emblem)
	_sheet = _layer(Control.new(), false)
	_sheet.material = _paper()
	_sheet.draw.connect(func(): _sheet.draw_rect(Rect2(Vector2.ZERO, _sheet.size), Color.WHITE))
	if flag != "":
		_flag_view = UIKit.flag(flag, 34)
		_flag_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_flag_view)
	_type = _layer(Control.new())
	_type.draw.connect(_draw_type)
	_place()


func _layer(c: Control, full := true) -> Control:
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if full:
		c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(c)
	return c


func _paper() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = FightPoster.SHEET
	m.set_shader_parameter(&"paper", FightPoster.PAPER)
	m.set_shader_parameter(&"block", _inks["block"])
	m.set_shader_parameter(&"torn", torn)
	return m


func _worn(amount: float) -> ColorRect:
	var wear := ColorRect.new()
	var m := ShaderMaterial.new()
	m.shader = FightPoster.WORN
	m.set_shader_parameter(&"paper", FightPoster.PAPER)
	m.set_shader_parameter(&"amount", amount)
	m.set_shader_parameter(&"inner", torn)
	wear.material = m
	wear.resized.connect(func(): m.set_shader_parameter(&"extent", wear.size))
	return wear


func _place() -> void:
	if _type == null or size.x < 8.0 or size.y < 8.0:
		return
	# No cartaz baixo (celular deitado) a folha encolhe, para o rosto continuar sendo o assunto.
	_unit = clampf(minf(size.x / (400.0 if brief else 556.0), size.y / (240.0 if brief else 460.0)), 0.5, 1.35)
	var u := _unit
	var low := (166.0 if over[0] != "" or over[1] != "" else 138.0) * u
	_fold = roundf(size.y - low)
	var n := _faces.size()
	var side := minf(size.x * 0.86, (_fold - 22.0 * u) / 0.93)
	if n > 1:
		side = minf((_fold - 46.0 * u) / 0.915, size.x / (1.0 + 0.62 * (n - 1)) * 1.12)
	for i in n:
		var mid := size.x * 0.5 if n == 1 else lerpf(side * 0.46, size.x - side * 0.46, float(i) / (n - 1))
		_faces[i].size = Vector2(side, side).round()
		_faces[i].position = Vector2(mid - side * 0.5, _fold - side * (0.965 if n == 1 else 0.915)).round()
	if emblem != null:
		var wide := size.x * 0.84
		emblem.size = Vector2(wide, wide * 0.36).round()
		emblem.position = Vector2((size.x - wide) * 0.5, (_fold + 30.0 * u - wide * 0.36) * 0.5).round()
	_sheet.position = Vector2(0, _fold)
	_sheet.size = Vector2(size.x, size.y - _fold)
	for one: Array in [[self, Vector2.ZERO], [_sheet, _sheet.position]]:
		var mat := (one[0] as Control).material as ShaderMaterial
		mat.set_shader_parameter(&"extent", size)
		mat.set_shader_parameter(&"origin", one[1])
		mat.set_shader_parameter(&"fold", _fold)
	if _flag_view != null:
		_flag_view.scale = Vector2.ONE * u
		_flag_view.size = _flag_view.get_combined_minimum_size()
		_flag_view.position = Vector2(20.0 * u, 52.0 * u)
	queue_redraw()
	_back.queue_redraw()
	_type.queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color.WHITE)


func _draw_back() -> void:
	if look.has("ropes"):
		FightPoster.ropes(_back, Vector2(size.x, _fold), Color(_inks["on"], 0.18))
		return
	var tex := OrgLook.mark(look, 400, true) if look.has("ident") else null
	if tex == null:
		return
	var full := tex.get_size()
	var k := minf(_fold * 0.94 / full.y, size.x * 0.94 / full.x)
	var s := full * k
	_back.draw_texture_rect(tex, Rect2(Vector2((size.x - s.x) * 0.5, (_fold - s.y) * 0.46), s), false, Color(_inks["on"], 0.11))


func _draw_type() -> void:
	var on: Color = _inks["on"]
	var second: Color = _inks["second"]
	var u := _unit
	var pad := 20.0 * u
	var room := size.x - pad * 2.0
	# Sozinha, a linha do alto pode atravessar a folha.
	var left := room * (1.0 if high[1] == "" else 0.34)
	_line(Rect2(pad, 16.0 * u, left, 30.0 * u), high[0], 32.0, on, 92.0)
	_line(Rect2(size.x - pad - room * 0.34, 16.0 * u, room * 0.34, 30.0 * u), high[1], 32.0, on, 92.0, HORIZONTAL_ALIGNMENT_RIGHT)
	var y := _fold + 10.0 * u
	if over[0] != "" or over[1] != "":
		_line(Rect2(pad, y, room * 0.46, 26.0 * u), over[0], 29.0, FightPoster.INK, 92.0)
		_line(Rect2(pad + room * 0.5, y, room * 0.5, 26.0 * u), over[1], 26.0, second, 84.0, HORIZONTAL_ALIGNMENT_RIGHT)
		y += 28.0 * u
	var accent := PaperStrip._accented(headline)
	var tall := 92.0 if brief else 102.0
	_line(Rect2(pad, y + (7.0 * u if accent else 0.0), room, 78.0 * u), headline, tall - 12.0 if accent else tall, FightPoster.INK, 118.0)
	if picked:
		TapeBox.paint(_type.get_canvas_item(), Rect2(pad - 4.0, y + 79.0 * u, room + 8.0, 9.0 * u), UIColors.L_RED, 3.0, 0.0, 0.0, false)
	y += (86.0 if brief else 82.0) * u
	var each := room * (0.36 if foot[1] != "" else (0.62 if foot[2] != "" else 1.0))
	var used := _line(Rect2(pad, y, each, 26.0 * u), foot[0], 27.0, FightPoster.INK, 78.0)
	_line(Rect2(pad + room * 0.36, y, room * 0.16, 26.0 * u), foot[1], 27.0, second, 74.0, HORIZONTAL_ALIGNMENT_CENTER)
	# A linha da direita fica com o que a da esquerda deixou.
	var rest := minf(room * 0.46, room - used - 16.0 * u)
	_line(Rect2(size.x - pad - rest, y, rest, 26.0 * u), foot[2], 27.0, FightPoster.INK, 74.0, HORIZONTAL_ALIGNMENT_RIGHT)


func _line(box: Rect2, words: String, height: float, tint: Color, widest: float, side := HORIZONTAL_ALIGNMENT_LEFT) -> float:
	return PosterLabel.print_line(_type, box, words.to_upper(), maxi(11, roundi(height * _unit)), tint, widest, side) if words != "" else 0.0
