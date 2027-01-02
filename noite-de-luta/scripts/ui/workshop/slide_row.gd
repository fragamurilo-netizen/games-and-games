class_name SlideRow
extends OptionRow
## Uma régua de ajuste fino, na letra e na fita das linhas de Opções. O risco no trilho marca o padrão do jogo:
## a mão que passa perto encaixa nele, e a barra cheia mostra quanto se andou dali.

const NUMBER_W := 74.0
const EDGE := 32.0
const SNAP := 0.022

var field := {}
var amount := 0.0


static func make(f: Dictionary, v: float, act: Callable) -> SlideRow:
	var r := SlideRow.new()
	r.kind = Kind.GAUGE
	r.title = DesignSpec.word(f.nome)
	r.hint = I18n.t(f.dica) if String(f.dica) != "" else ""
	r.field = f
	r.amount = v
	r._act = act
	r._tell()
	return r


func set_value(now: Variant) -> void:
	amount = clampf(float(now), field.min, field.max)
	_tell()


func value() -> Variant:
	return amount


func value_name() -> String:
	return DesignSpec.number(field, amount) if not field.is_empty() else ""


func nudge(dir: int) -> void:
	# `toque`: quanto anda cada toque, quando o número é uma medida que se acerta de um em um.
	var by := float(field.get("toque", maxf(float(field.passo), (float(field.max) - float(field.min)) / 40.0)))
	var to := amount + dir * by
	# Passar pelo padrão para nele.
	if signf(amount - float(field.ini)) * signf(to - float(field.ini)) < 0.0:
		to = field.ini
	_move(to)


func _slide(x: float) -> void:
	var rail := _rail()
	var k := clampf((x - rail.position.x) / rail.size.x, 0.0, 1.0)
	_move(float(field.ini) if absf(k - _part(field.ini)) < SNAP else lerpf(field.min, field.max, k))


func _move(to: float) -> void:
	to = DesignSpec.value(field, to)
	if is_equal_approx(to, amount):
		return
	amount = to
	_tell()
	_act.call(amount)


func _part(v: float) -> float:
	return (v - float(field.min)) / maxf(0.0001, float(field.max) - float(field.min))


func _rail() -> Rect2:
	return _value_box().grow_individual(-EDGE, 0.0, -EDGE, 0.0)


func _draw() -> void:
	if size.x < 40.0:
		return
	if _stuck() > 0.0:
		TapeBox.paint(get_canvas_item(), Rect2(Vector2.ZERO, size).grow_individual(0, -2, 0, -2), UIColors.L_RED, 6.0, 0.0, 0.0, true, Vector2(12, 12), _grow)
	var ink := Color.WHITE if _grow > 0.0 else UIColors.TEXT
	var box := _value_box()
	var mid := size.y * 0.5
	var px := 22 if AppSettings.only_3d() else 24
	write(title, Rect2(0, 0, box.position.x - NUMBER_W - 8.0, size.y), px, 640.0, ink, HORIZONTAL_ALIGNMENT_LEFT)
	write(value_name(), Rect2(box.position.x - NUMBER_W, 0, NUMBER_W - 6.0, size.y), px, 780.0, ink, HORIZONTAL_ALIGNMENT_RIGHT)
	_arrow(Vector2(box.position.x + 13.0, mid), -1.0, Color(ink, 0.85 if amount > float(field.min) else 0.25))
	_arrow(Vector2(box.end.x - 13.0, mid), 1.0, Color(ink, 0.85 if amount < float(field.max) else 0.25))
	var rail := _rail()
	var home := roundf(rail.position.x + rail.size.x * _part(field.ini))
	var x := roundf(rail.position.x + rail.size.x * _part(amount))
	draw_rect(Rect2(rail.position.x, mid - 2.0, rail.size.x, 4.0), Color(ink, 0.26))
	draw_rect(Rect2(home - 1.0, mid - 9.0, 2.0, 18.0), Color(ink, 0.55))
	draw_rect(Rect2(minf(home, x), mid - 2.0, absf(x - home), 4.0), ink)
	draw_rect(Rect2(x - 5.0, mid - 12.0, 10.0, 24.0), ink)
