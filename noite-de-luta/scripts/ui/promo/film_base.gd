extends "res://scripts/ui/fightweek/week_act.gd"
## O que as cenas filmadas da promoção têm em comum: a tarja de quem está no quadro, o ponto de olhar e a faixa de resposta.
const FRONT := PI * 0.5 ## olhando para a câmera
const SILVER := Color("#D5D7DB")

var _strap := {} ## {"name", "line", "side", "t", "stay"}
var _plate := {} ## {"text", "tint", "ink", "t"}


func _tick(delta: float) -> void:
	if not _strap.is_empty():
		_strap.t = float(_strap.t) + delta
		if float(_strap.t) > float(_strap.stay) + 0.35:
			_strap = {}
	if not _plate.is_empty():
		_plate.t = float(_plate.t) + delta


## Altura dos olhos de alguém parado, sem a oscilação da pose.
func eyes_of(who: RefCounted) -> Vector3:
	return Vector3(who.at.x, 1.66 * M * who.root.scale.y, who.at.y)


## Parte do quadro livre da tarja e da legenda.
func clear_area() -> Rect2:
	return Rect2(0.02, 0.10, 0.96, 0.60) if tall() else Rect2(0.06, 0.03, 0.88, 0.80)


func tag(name: String, line: String, side := 2, stay := 3.6) -> void:
	_strap = {"name": name, "line": line, "side": side, "t": 0.0, "stay": stay}


func untag() -> void:
	_strap = {}
	_plate = {}


func answer(text: String, tint: Color, ink := Color.WHITE) -> void:
	_plate = {"text": text, "tint": tint, "ink": ink, "t": 0.0}


func bright(c: Color) -> Color:
	while c.get_luminance() < 0.40:
		c = c.lightened(0.15)
	return c


func _paint(s: float) -> void:
	if _strap.is_empty() or said != "":
		return
	var t := float(_strap.t)
	var open := 1.0 - pow(1.0 - clampf((t - 0.05) / 0.32, 0.0, 1.0), 3.0)
	var gone := 1.0 - smoothstep(float(_strap.stay), float(_strap.stay) + 0.3, t)
	var wide := minf(size.x - 32.0 * s, 560.0 * s)
	var x := (size.x - wide) * 0.5 if tall() else 46.0 * s
	var h := 74.0 * s
	var y := size.y - (190.0 if tall() else 128.0) * s
	var side := int(_strap.side)
	var ink: Color = GOLD if side == 2 else bright(art.get("left" if side == 0 else "right", RED))
	draw_rect(Rect2(x, y, wide * open, h), Color(0.045, 0.047, 0.055, 0.90 * gone))
	draw_rect(Rect2(x, y, 5.0 * s, h), Color(ink, gone))
	if open < 0.97:
		return
	PosterLabel.print_line(self, Rect2(x + 20.0 * s, y + 6.0 * s, wide - 36.0 * s, 40.0 * s), String(_strap.name).to_upper(), roundi(36.0 * s), Color(1, 1, 1, gone), 104.0)
	draw_string(Fonts.saira(510, 92), Vector2(x + 20.0 * s, y + 63.0 * s), String(_strap.line), HORIZONTAL_ALIGNMENT_LEFT, wide - 36.0 * s, roundi(18.0 * s), Color(1, 1, 1, 0.78 * gone))
	if _plate.is_empty():
		return
	var go := 1.0 - pow(1.0 - clampf(float(_plate.t) / 0.24, 0.0, 1.0), 3.0)
	var box := Rect2(x, y - 50.0 * s, wide * go, 46.0 * s)
	draw_rect(box, Color(_plate.tint, (_plate.tint as Color).a * gone))
	if go > 0.95:
		PosterLabel.print_line(self, Rect2(x + 20.0 * s, box.position.y + 3.0 * s, wide - 36.0 * s, 40.0 * s), String(_plate.text).to_upper(), roundi(36.0 * s), Color(_plate.ink, gone), 110.0)


const GOLD := Color("#E2BF45")
