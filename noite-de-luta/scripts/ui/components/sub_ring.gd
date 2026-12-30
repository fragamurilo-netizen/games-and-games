extends Control
## O anel da finalização: um octógono no meio da tela, a barra de quem ataca caçando a de quem
## defende e o cabo de guerra na base. Lê o `SubDuel` e desenha, sem decidir nada.

const RED := Color("#ef3648")
const BLUE := Color("#3f8cff")
const STEEL := Color("#aeb6c4")
const DARK := Color("#0b0e14")
const GOLD := Color("#ffd274")

var player := -1
var gamepad := false
var _duel: SubDuel
var _hold := ""
var _lead := 0.0
var _show := 0.0
var _pulse := 0.0
var _meter := 0.5
var _end := -1
var _names := ["", ""]
var _keep := {}


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hide()


func setup(e: FightEngine) -> void:
	player = e.control_side
	_names = [e.f[0].short_name().to_upper(), e.f[1].short_name().to_upper()]


## `ahead`: fração de passo que o motor ainda não fez, para a barra correr lisa a 60 quadros.
func sync(e: FightEngine, dt: float) -> void:
	var now := e.direct_duel
	if now != null:
		if _duel != now:
			_meter = now.meter
		_duel = now
		_end = -1
		_hold = String(Styles.sub(e.direct_submission).get("name", ""))
		_lead = clampf(e._pilot.accumulator, 0.0, 0.05)
		_meter = lerpf(_meter, now.meter, 1.0 - exp(-dt * 14.0))
		_show = minf(1.0, _show + dt * 6.0)
	elif _duel != null:
		_end = 1 if _duel.tapped() else 0
		_meter = move_toward(_meter, float(_end), dt * 3.0)
		_show -= dt * 1.8
		if _show <= 0.0:
			_show = 0.0
			_duel = null
	_pulse += dt
	visible = _show > 0.0 and _duel != null
	if visible:
		queue_redraw()


func active() -> bool:
	return _duel != null and _end < 0


## Ponto do octógono na volta `u` (0 à direita, no sentido do relógio), com lados na vertical.
static func point(u: float, radius: float) -> Vector2:
	var a := fposmod(u, 1.0) * TAU
	var wedge := TAU / 8.0
	var off := fposmod(a + wedge * 0.5, wedge) - wedge * 0.5
	return Vector2.from_angle(a) * radius * cos(wedge * 0.5) / cos(off)


static func _path(from: float, wide: float, radius: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	out.append(point(from, radius))
	# Os cantos do octógono entram inteiros, para a barra dobrar em quina.
	var corner := ceilf(from * 8.0 - 0.5 + 0.02) + 0.5
	while corner / 8.0 < from + wide - 0.002:
		out.append(point(corner / 8.0, radius))
		corner += 1.0
	out.append(point(from + wide, radius))
	return out


func _band(center: Vector2, from: float, wide: float, radius: float, w: float, color: Color) -> void:
	var line := _path(from, wide, radius)
	for k in line.size():
		line[k] += center
	draw_polyline(line, color, w, true)


func _badge(at: Vector2, r: float, side: int, text: String) -> void:
	var color := RED if side == 0 else BLUE
	draw_circle(at, r * 1.16, Color(DARK, 0.95), true, -1.0, true)
	draw_circle(at, r, color.darkened(0.18), true, -1.0, true)
	draw_arc(at, r, 0.0, TAU, 40, Color.WHITE, maxf(2.0, r * 0.10), true)
	var font := Fonts.ui(900, 74)
	var n := maxi(10, roundi(r * (0.95 if text.length() < 3 else 0.72)))
	var wide := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, n).x
	draw_string(font, at + Vector2(-wide * 0.5, (font.get_ascent(n) - font.get_descent(n)) * 0.5), text, HORIZONTAL_ALIGNMENT_LEFT, -1, n, Color.WHITE)


func _tag(side: int) -> String:
	return "P1" if side == player else "CPU"


func _draw() -> void:
	if _duel == null:
		return
	var short := minf(size.x, size.y)
	var alpha := smoothstep(0.0, 1.0, _show)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	modulate.a = alpha
	var center := Vector2(size.x * 0.5, size.y * 0.47)
	# Entra um pouco maior e assenta, como uma trava fechando.
	var radius := short * (0.405 if size.x > size.y else 0.415) * lerpf(1.12, 1.0, alpha)
	var band := radius * 0.105
	# Trilho de aço: vão escuro no meio, dois filetes claros nas bordas.
	_band(center, 0.0, 1.0, radius, band * 1.62, Color(DARK, 0.55))
	_band(center, 0.0, 1.0, radius, band * 1.10, Color("#1c222d", 0.80))
	_band(center, 0.0, 1.0, radius + band * 0.68, maxf(2.0, band * 0.13), Color(STEEL, 0.90))
	_band(center, 0.0, 1.0, radius - band * 0.68, maxf(2.0, band * 0.13), Color(STEEL, 0.62))
	for k in 8:
		var u := (k + 0.5) / 8.0
		draw_line(center + point(u, radius - band * 0.68), center + point(u, radius + band * 0.68), Color(STEEL, 0.42), maxf(1.5, band * 0.08), true)
	var attacker := _duel.attacker
	var spots := [0.0, 0.0]
	# Defesa por baixo, ataque por cima. A cor é a do canto, a medalha diz de quem é.
	for i: int in [1, 0]:
		var side := attacker if i == 0 else 1 - attacker
		var at := float(_duel.at[i]) + float(_duel.vel[i]) * _lead * float(_end < 0)
		spots[i] = at
		var wide := float(_duel.span[i])
		var color := RED if side == 0 else BLUE
		var thick := band * (1.02 if i == 0 else 0.86)
		_band(center, at - wide * 0.5, wide, radius, thick * 1.18, Color(DARK, 0.85))
		_band(center, at - wide * 0.5, wide, radius, thick, color)
		_band(center, at - wide * 0.5 + 0.006, wide - 0.012, radius + thick * 0.30, maxf(2.0, thick * 0.16), Color(color.lightened(0.55), 0.85))
	if _duel.cover > 0.05 and _end < 0:
		# Onde uma cobre a outra a pegada acende.
		var from := maxf(-_duel.span[1] * 0.5, SubDuel.gap(spots[1], spots[0]) - float(_duel.span[0]) * 0.5)
		var to := minf(_duel.span[1] * 0.5, SubDuel.gap(spots[1], spots[0]) + float(_duel.span[0]) * 0.5)
		if to > from:
			var heat := 0.45 + 0.35 * sin(_pulse * 16.0)
			_band(center, spots[1] + from, to - from, radius, band * 0.72, Color(GOLD.lerp(Color.WHITE, 0.4), heat * _duel.cover))
	for i: int in [1, 0]:
		var side := attacker if i == 0 else 1 - attacker
		_badge(center + point(spots[i], radius), band * 0.72, side, _tag(side))
	_draw_meter(center, radius, band)


func _draw_meter(center: Vector2, radius: float, band: float) -> void:
	var attacker := _duel.attacker
	var w := radius * 0.96
	var h := band * 0.52
	var at := center + Vector2(-w * 0.5, radius * 0.60)
	var box := Rect2(at, Vector2(w, h))
	draw_rect(box.grow(h * 0.30), Color(DARK, 0.88))
	draw_rect(box.grow(h * 0.30), Color(STEEL, 0.85), false, maxf(1.5, h * 0.09))
	# O vermelho fica sempre à esquerda. Quem ataca vence quando a cor dele toma a barra.
	var share := _meter if attacker == 0 else 1.0 - _meter
	draw_rect(Rect2(box.position, Vector2(w * share, h)), RED)
	draw_rect(Rect2(box.position + Vector2(w * share, 0), Vector2(w * (1.0 - share), h)), BLUE)
	draw_rect(Rect2(box.position, Vector2(w, h * 0.28)), Color(1, 1, 1, 0.20))
	draw_rect(Rect2(box.position + Vector2(w * share - h * 0.10, -h * 0.35), Vector2(h * 0.20, h * 1.70)), Color.WHITE)
	var font := Fonts.ui(860, 74)
	var n := maxi(15, roundi(radius * 0.085))
	for side in 2:
		var wide := font.get_string_size(_names[side], HORIZONTAL_ALIGNMENT_LEFT, -1, n).x
		var x := box.position.x if side == 0 else box.end.x - wide
		_shadowed(font, Vector2(x, box.position.y - h * 0.62), _names[side], n, Color.WHITE)
	var title := I18n.t(_hold).to_upper()
	var line := title
	var tint := GOLD
	if _end >= 0:
		line = I18n.t("Bateu!" if _end == 1 else "Escapou!").to_upper()
		tint = Color.WHITE
	elif attacker == player:
		line = title
	var big := maxi(18, roundi(radius * 0.120))
	var head := Fonts.display()
	var full := head.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, big).x
	while full > w * 1.35 and big > 16:
		big -= 1
		full = head.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, big).x
	_shadowed(head, Vector2(center.x - full * 0.5, box.end.y + h * 0.5 + big * 1.08), line, big, tint)
	if _end >= 0 or player < 0:
		return
	var top := center - Vector2(0, radius * 0.60)
	if attacker == player and _duel.can_switch():
		# A janela é curta: ícone grande, piscando, no lugar para onde os olhos já olham.
		var beat := 1.0 + 0.10 * sin(_pulse * 18.0)
		PadIcons.paint(self, "r3", top, radius * 0.24 * beat)
		_center(I18n.t("Troque a chave").to_upper(), top.y + radius * 0.24, roundi(radius * 0.085), GOLD, center.x)
	elif _duel.age < 2.6:
		PadIcons.paint(self, "le_gira", top, radius * 0.17)
		_center(I18n.t("Cubra a barra do rival" if attacker == player else "Fuja da barra do rival").to_upper(), top.y + radius * 0.19, roundi(radius * 0.080), Color.WHITE, center.x)


func _center(text: String, y: float, n: int, color: Color, x: float) -> void:
	var font := Fonts.ui(860, 74)
	n = maxi(15, n)
	var wide := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, n).x
	_shadowed(font, Vector2(x - wide * 0.5, y), text, n, color)


func _shadowed(font: Font, at: Vector2, text: String, n: int, color: Color) -> void:
	draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, n, maxi(4, n / 5), Color(DARK, 0.85))
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, n, color)
