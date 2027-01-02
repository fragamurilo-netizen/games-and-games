extends Control
## Na lona: o número do juiz, o eixo do corpo e o quanto falta para ficar de pé. Lê a contagem de `boxing_rules.gd` e
## desenha, sem decidir nada. O corpo do desenho tomba para o mesmo lado da tela em que o polegar precisa segurar.

const INK := Color("#0b0e14")
const STEEL := Color("#aeb6c4")
const GOLD := Color("#ffd274")
const OPEN := Color("#65e2bf")
const ALERT := Color("#ff4961")
## Abertura do mostrador, em graus para cada lado, e as faixas do eixo na régua de `_balance`.
const SWING := 62.0
const STEADY := 0.34
const EDGE := 0.66

var player := -1
## A contagem é a de quem está no controle. Na do rival aparece só o número.
var _mine := false
## Faixa do pé da tela ocupada pelos comandos.
var foot := 0.0
var _count := {}
var _number := 0
var _show := 0.0
var _pop := 0.0
var _time := 0.0
var _up := 0.0
var _lean := 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hide()


func sync(rules: RefCounted, dt: float) -> void:
	_time += dt
	var live: bool = rules != null and rules.counting()
	if live:
		_count = rules.count
		_mine = int(_count.side) == player
		var now: int = rules.number()
		if now != _number:
			_number = now
			_pop = 1.0
		_up = float(_count.up)
		_lean = lerpf(_lean, float(_count.lean), 1.0 - exp(-dt * 22.0))
		_show = minf(1.0, _show + dt * 2.6)
	else:
		_show = maxf(0.0, _show - dt * 2.2)
		if _show <= 0.0:
			_number = 0
			_lean = 0.0
			_up = 0.0
	_pop = maxf(0.0, _pop - dt * 3.4)
	visible = _show > 0.0
	if visible:
		queue_redraw()


func _draw() -> void:
	if _count.is_empty():
		return
	var short := minf(size.x, size.y)
	var u := short / 720.0
	var alpha := smoothstep(0.0, 1.0, _show)
	if _mine:
		_haze(alpha * (1.0 - 0.72 * _up))
	_numeral(u, alpha)
	if not _mine:
		return
	var ready := float(_count.t) >= float(_count.wait)
	var center := Vector2(size.x * 0.5, size.y - foot - 92.0 * u)
	_dial(center, 176.0 * u, u, alpha * (1.0 if ready else 0.45), ready)
	var text := "De pé! Respire até o oito" if _up >= 1.0 else ("Segure o corpo no eixo" if ready else "Ache as pernas...")
	var font := Fonts.ui(880, 74)
	var n := roundi(25 * u)
	var line := I18n.t(text).to_upper()
	var wide := font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, n).x
	var at := Vector2(size.x * 0.5 - wide * 0.5, center.y + 62.0 * u)
	draw_string_outline(font, at, line, HORIZONTAL_ALIGNMENT_LEFT, -1, n, roundi(7 * u), Color(INK, 0.85 * alpha))
	draw_string(font, at, line, HORIZONTAL_ALIGNMENT_LEFT, -1, n, Color(OPEN if _up >= 1.0 else Color.WHITE, alpha))


## A vista escurece pelas bordas e pulsa. Clareia à medida que ele se levanta.
func _haze(k: float) -> void:
	var beat := 0.5 + 0.5 * sin(_time * 5.2)
	var dark := Color(0.02, 0.0, 0.0, clampf(k * (0.70 + 0.12 * beat), 0.0, 1.0))
	var clear := Color(dark, 0.0)
	var w := size.x
	var h := size.y - foot
	var deep := Vector2(w * 0.38, h * 0.36)
	draw_polygon([Vector2.ZERO, Vector2(w, 0), Vector2(w, deep.y), Vector2(0, deep.y)], [dark, dark, clear, clear])
	draw_polygon([Vector2(0, h - deep.y), Vector2(w, h - deep.y), Vector2(w, h), Vector2(0, h)], [clear, clear, dark, dark])
	draw_polygon([Vector2.ZERO, Vector2(deep.x, 0), Vector2(deep.x, h), Vector2(0, h)], [dark, clear, clear, dark])
	draw_polygon([Vector2(w - deep.x, 0), Vector2(w, 0), Vector2(w, h), Vector2(w - deep.x, h)], [clear, dark, dark, clear])


func _numeral(u: float, alpha: float) -> void:
	if _number <= 0:
		return
	var font := Fonts.condensed(700)
	var n := roundi((178.0 + 52.0 * _pop * _pop) * u)
	var text := str(_number)
	var wide := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, n).x
	var color := ALERT if _number >= 8 else (GOLD if _number >= 5 else Color.WHITE)
	if _mine and _up >= 1.0:
		color = OPEN
	# Atrás de quem caiu a tela está vazia: o número fica ali, sem cobrir o rosto dele nem a mão do juiz.
	var top := 218.0 * u
	var across := 0.19 if int(_count.side) == 0 else 0.81
	var at := Vector2(size.x * across - wide * 0.5, top + font.get_ascent(n) * 0.36)
	draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, n, roundi(18 * u), Color(INK, 0.80 * alpha))
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, n, Color(color, alpha))


## Um corpo que tomba dentro de um arco. O verde é o eixo; por fora do vermelho ele volta ao joelho.
func _dial(center: Vector2, radius: float, u: float, alpha: float, ready: bool) -> void:
	var up := -PI * 0.5
	var arc := func(from: float, to: float, r: float, w: float, color: Color) -> void:
		draw_arc(center, r, up + deg_to_rad(SWING * from), up + deg_to_rad(SWING * to), 40, color, w, true)
	arc.call(-1.12, 1.12, radius, 34.0 * u, Color(INK, 0.78 * alpha))
	arc.call(-1.0, -EDGE, radius, 15.0 * u, Color(ALERT, 0.88 * alpha))
	arc.call(EDGE, 1.0, radius, 15.0 * u, Color(ALERT, 0.88 * alpha))
	arc.call(-EDGE, -STEADY, radius, 15.0 * u, Color(GOLD, 0.66 * alpha))
	arc.call(STEADY, EDGE, radius, 15.0 * u, Color(GOLD, 0.66 * alpha))
	arc.call(-STEADY, STEADY, radius, 15.0 * u, Color(OPEN, 0.92 * alpha))
	# O quanto já levantou enche o arco de dentro, do meio para as pontas.
	arc.call(-1.0, 1.0, radius - 30.0 * u, 9.0 * u, Color(INK, 0.72 * alpha))
	if _up > 0.01:
		arc.call(-_up, _up, radius - 30.0 * u, 7.0 * u, Color(OPEN if _up >= 1.0 else Color.WHITE, 0.95 * alpha))
	var away := absf(_lean)
	var tint := OPEN if away <= STEADY else (GOLD if away < EDGE else ALERT)
	if float(_count.stun) > 0.0:
		tint = ALERT
	var way := Vector2.UP.rotated(deg_to_rad(SWING * clampf(_lean, -1.1, 1.1)))
	# Agachado no começo, comprido quando as pernas esticam.
	var reach := radius * lerpf(0.52, 0.74, _up)
	var hip := center + Vector2(0, lerpf(6.0, -10.0, _up) * u)
	var neck := hip + way * reach * 0.66
	var body := PackedVector2Array([hip, neck])
	draw_polyline(body, Color(INK, 0.9 * alpha), 30.0 * u, true)
	draw_polyline(body, Color(tint, alpha), 19.0 * u, true)
	var head := hip + way * reach * 0.94
	draw_circle(head, 21.0 * u, Color(INK, 0.9 * alpha), true, -1.0, true)
	draw_circle(head, 16.0 * u, Color(tint, alpha), true, -1.0, true)
	for side: float in [-1.0, 1.0]:
		var knee := hip + Vector2(side * lerpf(44.0, 20.0, _up), lerpf(14.0, 26.0, _up)) * u
		var toe := hip + Vector2(side * lerpf(30.0, 24.0, _up), lerpf(34.0, 52.0, _up)) * u
		draw_polyline(PackedVector2Array([hip, knee, toe]), Color(INK, 0.9 * alpha), 22.0 * u, true)
		draw_polyline(PackedVector2Array([hip, knee, toe]), Color(tint, 0.85 * alpha), 12.0 * u, true)
	if ready and _up < 1.0 and away > STEADY * 0.7:
		# Seta para o lado que segura a queda.
		var push := -signf(_lean)
		var tip := center + Vector2(push * (radius + 54.0 * u), -40.0 * u)
		var back := tip - Vector2(push * 30.0 * u, 0)
		draw_colored_polygon(PackedVector2Array([tip, back + Vector2(0, -19 * u), back + Vector2(0, 19 * u)]), Color(Color.WHITE, alpha * (0.55 + 0.45 * sin(_time * 11.0))))
