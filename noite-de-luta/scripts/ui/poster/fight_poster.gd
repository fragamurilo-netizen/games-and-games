class_name FightPoster
extends Control
## O cartaz da luta, de papel: a tinta da liga chapada no alto, os dois atletas impressos em preto e os nomes em
## tipo de madeira. Cada competição tem a cor e a marca dela (OrgLook), então nenhum cartaz repete o da outra.
## Muda de arranjo com o formato do espaço: em pé empilha os nomes, deitado põe um de cada lado.

const SHEET := preload("res://scripts/ui/poster/cartaz.gdshader")
const WORN := preload("res://scripts/ui/poster/gasto.gdshader")
const Flag := preload("res://scripts/ui/components/nation_flag.gd")
const PAPER := Color("#E0D8C6")
const INK := Color("#121113")

var world: GameWorld
var a: Fighter
var b: Fighter
var look := {}
## Linhas impressas: data no alto, lugar, e o pé (categoria, cinturão).
var date := ""
## A luta já aconteceu.
var over := false
var place := ""
var foot := ""
var title := ""
## Sem rasgo: dentro de listas e folhas o papel é cortado reto.
var torn := Vector4(0, 7, 0, 9)
## Quanto do cartaz fica para os nomes (1 = o arranjo normal).
var small := false
## Quem venceu (0 ou 1), depois da luta: o nome do outro perde tinta.
var won := -1
## A luta ainda se monta: o que vai escrito no lugar de quem falta, com a silhueta em cima. ["Quem será", "o campeão?"]
var seats: Array = []

var _sheet: Control
var _back: Control
var _type: Control
var _wear: ColorRect
var _faces: Array[Portrait] = []
## De que lado fica cada rosto.
var _sides: Array[int] = []
var _fold := 0.0
var _unit := 1.0
var _inks := {}
## Onde cada nome foi escrito, para a fita de quem está escolhido.
var _names: Array[Rect2] = []
var _name_px := 0


static func of_bout(w: GameWorld, bout: Bout, ev: FightEvent, compact := false) -> FightPoster:
	var p := FightPoster.new()
	if bout != null:
		p.a = w.fighter(bout.a)
		p.b = w.fighter(bout.b)
		# O atleta da casa vem sempre à esquerda, na primeira linha.
		if p.b != null and w.is_user_fighter(p.b) and not w.is_user_fighter(p.a):
			var other := p.a
			p.a = p.b
			p.b = other
		p.foot = _foot(bout.title, bout.interim, bout.division)
		if bout.status == "feita" and p.a != null and p.b != null:
			p.over = true
			p.won = [p.a.id, p.b.id].find(bout.winner())
			p.foot = " · ".join([I18n.t("Cinturão") if bout.title else "", RosterKit._middle_text(w, bout, p.a, p.b)].filter(func(x: String) -> bool: return x != ""))
	return p._print(w, ev, compact)


## O cartaz de uma luta que ainda é proposta.
static func of_offer(w: GameWorld, offer: Dictionary, compact := false) -> FightPoster:
	var p := FightPoster.new()
	p.a = w.fighter(int(offer.fighter))
	p.b = w.fighter(int(offer.opp))
	p.foot = _foot(bool(offer.get("title", false)), bool(offer.get("interim", false)), p.a.division if p.a != null else "")
	return p._print(w, w.event(int(offer.event)), compact)


## Dois atletas sem um card por trás: a luta do ano, a rivalidade, o sonho de uma revanche. `open_seats` escreve no
## lugar de quem ainda não foi escolhido.
static func of_pair(w: GameWorld, fa: Fighter, fb: Fighter, name_: String, low: String, look_ := {}, compact := false, open_seats := []) -> FightPoster:
	var p := FightPoster.new()
	p.a = fa
	p.b = fb
	p.seats = open_seats
	p.foot = low
	p.title = name_
	p.look = look_
	return p._print(w, null, compact)


static func _foot(belt: bool, interim: bool, division: String) -> String:
	var prize := I18n.t("Cinturão") if belt else (I18n.t("Cinturão interino") if interim else "")
	return " · ".join([prize, Matchmaker.division_short(division)].filter(func(x: String) -> bool: return x != ""))


func _print(w: GameWorld, ev: FightEvent, compact: bool) -> FightPoster:
	world = w
	small = compact
	if compact:
		torn = Vector4(0, 3, 0, 4)
	if ev != null:
		look = OrgLook.of_event(w, ev)
		date = GameWorld.fight_date_text(ev.week, false, ev.weekday())
		place = ev.city
		title = RealOrgs.title_of(w, ev, false).get_slice(" · ", 0)
		if compact:
			title = _short(title, look)
			# Na parede, depois da noite, o pé diz como acabou em vez da data.
			if over:
				date = foot
	elif compact and date == "":
		date = foot
	_make()
	return self


## O cartaz inteiro vira botão. `named` é o que o leitor de tela diz.
func open(go: Callable, named := "") -> FightPoster:
	var tap := Button.new()
	tap.name = "Tap"
	tap.theme_type_variation = "CoverOverlay"
	# A chapa de foco do tema cobriria o cartaz: quem marca o escolhido no controle é a moldura do ControllerNav.
	tap.add_theme_stylebox_override(&"focus", StyleBoxEmpty.new())
	tap.accessibility_name = named if named != "" else _spoken()
	tap.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	tap.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# O foco é uma moldura por cima do papel: um fundo cheio esconderia a foto.
	var ring := StyleBoxFlat.new()
	ring.draw_center = false
	ring.border_color = Color.WHITE
	ring.set_border_width_all(4)
	tap.add_theme_stylebox_override(&"focus", ring)
	tap.pressed.connect(func():
		Sfx.click()
		go.call())
	add_child(tap)
	return self


## Cada metade do cartaz abre a ficha do atleta daquele lado.
func meet() -> FightPoster:
	for i in 2:
		if (a if i == 0 else b) != null:
			add_child(Half.new().of(self, i))
	return self


## O pé cortado reto: o papel continua no card impresso embaixo (CardBill).
func cut_low() -> FightPoster:
	torn.w = 0.0
	for one: Control in [self, _sheet]:
		(one.material as ShaderMaterial).set_shader_parameter(&"torn", torn)
	_place()
	return self


## O resultado chegou com o cartaz na tela: quem perdeu gasta a tinta (`won` já diz quem venceu).
func fade_loser() -> void:
	for i in _faces.size():
		if won >= 0 and _sides[i] != won:
			_faces[i].modulate.a = 0.42
	_type.queue_redraw()


func _spoken() -> String:
	var who := "%s vs %s" % [a.display_name(), b.display_name()] if a != null and b != null else ""
	return " · ".join([title, who, foot, date].filter(func(x: String) -> bool: return x != ""))


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	resized.connect(_place)
	ready.connect(_place)


## As tintas do cartaz. A casa de marca vermelha imprime em preto com o vermelho só no detalhe: na tela, vermelho
## cheio é a tecla que se aperta.
static func inks(look: Dictionary) -> Dictionary:
	var stripe: Color = look.get("stripe", Color("#D20A0A"))
	var c1: Color = look.get("c1", stripe)
	var c2: Color = look.get("c2", INK)
	var pick := stripe
	for c: Color in [stripe, c1, c2]:
		if c.get_luminance() > 0.05 and c.get_luminance() < 0.72 and c.s > 0.25:
			pick = c
			break
	var red := pick.s > 0.5 and (pick.h < 0.045 or pick.h > 0.94)
	var block := Color("#161517") if red else pick
	# A tinta no papel perde um pouco da cor: nada de cor de tela.
	if not red:
		block = Color.from_hsv(block.h, minf(block.s, 0.86), clampf(block.v, 0.22, 0.86))
	var second := pick.darkened(0.12)
	# Amarelo e areia somem no papel: o detalhe sai em preto.
	if second.get_luminance() > 0.30:
		second = INK
	return {"block": block, "on": OrgLook.ink_on(block) if block.get_luminance() > 0.34 else PAPER.lightened(0.35), "second": second}


## "Northern Cage Championship 154" não cabe no cartaz pequeno: a sigla e o número. A marca já está impressa no fundo,
## então "LGC Fight Night 154" perde só ela e não se confunde com a LGC 154.
static func _short(words: String, look_: Dictionary) -> String:
	var logo := String(look_.get("logo", ""))
	var number := words.get_slice(" ", words.get_slice_count(" ") - 1)
	if words.length() <= 15 or logo == "" or not number.is_valid_int():
		return words
	var rest := words.trim_prefix(logo + " ")
	return rest if rest != words and rest.length() <= 15 else "%s %s" % [logo, number]


func _make() -> void:
	_inks = inks(look)
	material = _paper_material()
	_back = Control.new()
	_back.draw.connect(_draw_back)
	_layer(_back)
	_cast()
	_sheet = Control.new()
	_sheet.material = _paper_material()
	_sheet.draw.connect(func(): _sheet.draw_rect(Rect2(Vector2.ZERO, _sheet.size), Color.WHITE))
	_layer(_sheet, false)
	_type = Control.new()
	_type.draw.connect(_draw_type)
	_layer(_type)
	_wear = ColorRect.new()
	var m := ShaderMaterial.new()
	m.shader = WORN
	m.set_shader_parameter(&"paper", PAPER)
	m.set_shader_parameter(&"amount", 0.34 if small else 0.52)
	_wear.material = m
	_layer(_wear)
	_place()


## Quem está no cartaz, impresso entre a tinta da liga e a folha dos nomes.
func _cast() -> void:
	for i in 2:
		var f := a if i == 0 else b
		if f != null or not seats.is_empty():
			_face(i, world, f)


func _face(i: int, w: GameWorld, f: Fighter) -> void:
	var face := Portrait.new()
	face.cutout = true
	face.inked = true
	face.flip = i == 1
	face.zoom = 1.06
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if f != null:
		face.setup(Portraits.spec_of(w, f), 128 if small else 300)
	else:
		face.nobody()
	face.custom_minimum_size = Vector2.ZERO
	_faces.append(face)
	_sides.append(i)
	add_child(face)


func _layer(c: Control, full := true) -> void:
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if full:
		c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(c)


func _paper_material() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SHEET
	m.set_shader_parameter(&"paper", PAPER)
	m.set_shader_parameter(&"block", _inks["block"])
	m.set_shader_parameter(&"torn", torn)
	return m


func _wide() -> bool:
	return size.x > size.y * 1.28


func _place() -> void:
	if _type == null or size.x < 8.0 or size.y < 8.0:
		return
	var wide := _wide()
	_unit = size.y / 470.0 if wide else size.x / 556.0
	var low := (150.0 if wide else (236.0 if small else 224.0)) * _unit
	_fold = roundf(size.y - low)
	# As cabeças param embaixo da edição, da data e da cidade; deitado, cada um fica numa ponta e o meio é da liga.
	var side := minf(size.x * (0.44 if wide else 0.66), (_fold - (26.0 if wide else 60.0) * _unit) / 0.915)
	if small:
		side = minf(size.x * 0.86, (_fold - 76.0 * _unit) / 0.915)
	for i in _faces.size():
		var out := side * (0.47 if wide else (0.34 if small else 0.40))
		var mid := out if _sides[i] == 0 else size.x - out
		if _faces.size() == 1:
			mid = size.x * 0.5
		_faces[i].size = Vector2(side, side).round()
		_faces[i].position = Vector2(mid - side * 0.5, _fold - side * 0.915).round()
	_sheet.position = Vector2(0, _fold)
	_sheet.size = Vector2(size.x, size.y - _fold)
	for one: Array in [[self, Vector2.ZERO], [_sheet, _sheet.position]]:
		var mat := (one[0] as Control).material as ShaderMaterial
		mat.set_shader_parameter(&"extent", size)
		mat.set_shader_parameter(&"origin", one[1])
		mat.set_shader_parameter(&"fold", _fold)
	(_wear.material as ShaderMaterial).set_shader_parameter(&"extent", size)
	(_wear.material as ShaderMaterial).set_shader_parameter(&"inner", torn)
	(_wear.material as ShaderMaterial).set_shader_parameter(&"fold", _fold)
	queue_redraw()
	_back.queue_redraw()
	_type.queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color.WHITE)


## As cordas do ringue, de ponta a ponta, atrás de quem luta boxe.
static func ropes(ci: CanvasItem, room: Vector2, tint: Color) -> void:
	var thick := maxf(4.0, room.y * 0.022)
	for k in 4:
		ci.draw_rect(Rect2(0, roundf(room.y * (0.34 + k * 0.17)), room.x, thick), tint)
	for x: float in [0.20, 0.80]:
		ci.draw_rect(Rect2(room.x * x - thick * 0.5, room.y * 0.34 + thick, thick, room.y * 0.51 - thick), Color(tint, tint.a * 0.7))


## Atrás das cabeças: a marca da liga, grande, da cor do próprio bloco um tom acima.
func _draw_back() -> void:
	var on: Color = _inks["on"]
	if look.has("ropes"):
		ropes(_back, Vector2(size.x, _fold), Color(on, 0.20))
		return
	var tex := OrgLook.mark(look, 400 if not small else 128, true)
	if tex != null:
		var full := tex.get_size()
		var alone := _faces.is_empty()
		var h := _fold * (0.52 if alone else 0.80)
		var k := minf(h / full.y, size.x * (0.62 if alone else (0.40 if _wide() else 0.86)) / full.x)
		var s := full * k
		var shade := 0.94 if alone else (0.20 if _wide() else 0.13)
		_back.draw_texture_rect(tex, Rect2(Vector2((size.x - s.x) * 0.5, (_fold - s.y) * 0.5 + 12.0 * _unit), s), false, Color(on, shade))


func _draw_type() -> void:
	var on: Color = _inks["on"]
	var second: Color = _inks["second"]
	var u := _unit
	var pad := 20.0 * u
	var room := size.x - pad * 2.0
	if small:
		_line(Rect2(pad, 22.0 * u, room, 52.0 * u), title if title != "" else date, 66.0, on, 88.0)
	elif _wide():
		# Deitado: a edição, a data e a cidade no meio, entre os dois.
		var mid := size.x * 0.30
		var at := Rect2((size.x - mid) * 0.5, 18.0 * u, mid, 44.0 * u)
		_line(at, title, 56.0, on, 100.0, HORIZONTAL_ALIGNMENT_CENTER)
		_line(Rect2(at.position.x, 68.0 * u, mid, 24.0 * u), date, 27.0, on, 80.0, HORIZONTAL_ALIGNMENT_CENTER)
		_line(Rect2(at.position.x, 94.0 * u, mid, 24.0 * u), place, 27.0, on, 80.0, HORIZONTAL_ALIGNMENT_CENTER)
	else:
		# A edição manda no alto; a data e a cidade ficam na outra ponta, em duas linhas.
		var side := room * 0.32
		_line(Rect2(pad, 15.0 * u, room - side - 16.0 * u, 42.0 * u), title, 50.0, on, 96.0)
		_line(Rect2(size.x - pad - side, 15.0 * u, side, 20.0 * u), date, 24.0, on, 76.0, HORIZONTAL_ALIGNMENT_RIGHT)
		_line(Rect2(size.x - pad - side, 37.0 * u, side, 20.0 * u), place, 24.0, on, 76.0, HORIZONTAL_ALIGNMENT_RIGHT)
	var one := a.short_name() if a != null else (String(seats[0]) if not seats.is_empty() else title)
	var two := b.short_name() if b != null else (String(seats[1]) if not seats.is_empty() else I18n.t("Card aberto"))
	var y := _fold + 10.0 * u
	var first := Color(INK, 0.38) if won == 1 or (a == null and not seats.is_empty()) else INK
	var other := Color(INK, 0.38) if won == 0 or (b == null and not seats.is_empty()) else INK
	if _wide():
		var each := room * 0.445
		var h := 92.0 * u
		_names = [Rect2(pad, y, each, h), Rect2(size.x - pad - each, y, each, h)]
		_name_px = roundi(118.0 * u)
		_line(Rect2(pad, y, each, h), one, 118.0, first, 112.0)
		_line(Rect2(size.x - pad - each, y, each, h), two, 118.0, other, 112.0, HORIZONTAL_ALIGNMENT_RIGHT)
		_line(Rect2(size.x * 0.5 - room * 0.035, y, room * 0.07, h), "VS", 38.0, second, 90.0, HORIZONTAL_ALIGNMENT_CENTER)
		y += h
	else:
		var h := 82.0 * u
		_names = [Rect2(pad, y, room, h), Rect2(pad, y + h, room, h)]
		_name_px = roundi(106.0 * u)
		_line(Rect2(pad, y, room, h), one, 106.0, first, 118.0)
		_line(Rect2(pad, y + h, room, h), two, 106.0, other, 118.0, HORIZONTAL_ALIGNMENT_RIGHT)
		y += h * 2.0
	# O pé: cartel de cada um na ponta e a categoria no meio, na segunda tinta.
	var line := Rect2(pad, y + 4.0 * u, room, 30.0 * u)
	if small:
		_line(Rect2(line.position, Vector2(line.size.x, 42.0 * u)), date, 46.0, second, 84.0)
		return
	var end := Vector2(room * 0.24, line.size.y)
	if a != null:
		_line(Rect2(line.position, end), a.record_text(), 27.0, INK, 74.0)
	if b != null:
		_line(Rect2(Vector2(line.end.x - end.x, line.position.y), end), b.record_text(), 27.0, INK, 74.0, HORIZONTAL_ALIGNMENT_RIGHT)
	_line(Rect2(line.position.x + end.x, line.position.y, room - end.x * 2.0, line.size.y), foot, 27.0, second, 74.0, HORIZONTAL_ALIGNMENT_CENTER)


## Um atleta do cartaz: a fita cobre o nome dele quando é a vez de apertar.
class Half extends TapedButton:
	var _poster: FightPoster
	var _at := 0

	func of(poster: FightPoster, side: int) -> Half:
		_poster = poster
		_at = side
		var f := poster.a if side == 0 else poster.b
		name = "Tap%d" % side
		accessibility_name = f.display_name()
		anchor_left = 0.5 * side
		anchor_right = 0.5 * (side + 1)
		anchor_bottom = 1.0
		pressed.connect(func():
			Sfx.click()
			UIManager.push("fighter", {"id": f.id}))
		return self

	func _draw() -> void:
		if _stuck() <= 0.0 or _poster._names.size() < 2:
			return
		var box: Rect2 = _poster._names[_at]
		box.position -= position
		TapeBox.paint(get_canvas_item(), box.grow_individual(10, -2, 10, -2), UIColors.L_RED, 9.0, 0.0, 0.0, true, Vector2.ZERO, _grow)
		var f := _poster.a if _at == 0 else _poster.b
		PosterLabel.print_line(self, box, f.short_name().to_upper(), _poster._name_px, Color.WHITE, 118.0, HORIZONTAL_ALIGNMENT_LEFT if _at == 0 else HORIZONTAL_ALIGNMENT_RIGHT)


func _line(box: Rect2, words: String, height: float, tint: Color, widest: float, side := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	if words != "":
		PosterLabel.print_line(_type, box, words.to_upper(), maxi(11, roundi(height * _unit)), tint, widest, side)
