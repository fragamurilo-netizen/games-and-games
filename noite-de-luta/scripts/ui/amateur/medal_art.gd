extends RefCounted
## A medalha com a fita da competição, desenhada do mesmo jeito no prego do mural, na súmula e na ficha do atleta.
const METAL := [Color("#E2B33C"), Color("#B9C0C6"), Color("#B9773F")]
const INK := Color("#121110")


## Cor da fita a partir da tinta do cartaz: as pretas ganham outra para não sumir.
static func tape(kind: String, tone: Color) -> Color:
	if tone.get_luminance() >= 0.02:
		return tone
	return Color("#1C1C20") if kind == "mun" else Color("#C9A24A")


## `hook` é onde a fita prende; `c`, o centro do disco; `k`, a escala (disco de 24 de raio).
static func paint(on: CanvasItem, hook: Vector2, c: Vector2, k: float, ribbon: Color, place: int) -> void:
	var metal: Color = METAL[clampi(place - 1, 0, 2)]
	on.draw_circle(c + Vector2(4, 6) * k, 25.0 * k, Color(0, 0, 0, 0.32))
	for sd: float in [-1.0, 1.0]:
		on.draw_colored_polygon(PackedVector2Array([hook + Vector2(sd * 3, -2) * k, hook + Vector2(sd * 13, 0) * k, c + Vector2(sd * 9, -18) * k, c + Vector2(sd * -3, -18) * k]), ribbon if sd < 0 else ribbon.darkened(0.28))
	on.draw_rect(Rect2(c + Vector2(-9, -27) * k, Vector2(18, 7) * k), metal.darkened(0.3))
	on.draw_circle(c, 24.0 * k, metal.darkened(0.32), true, -1.0, true)
	on.draw_circle(c, 21.0 * k, metal, true, -1.0, true)
	on.draw_arc(c, 17.0 * k, 0, TAU, 40, metal.darkened(0.34), 2.0 * k, true)
	on.draw_arc(c, 19.5 * k, PI * 0.95, PI * 1.55, 14, metal.lightened(0.5), 2.0 * k, true)
	var f := Fonts.cut(900.0, 96.0)
	var t := str(place)
	var px := roundi(24 * k)
	on.draw_string(f, c + Vector2(-f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x * 0.5, px * 0.35), t, HORIZONTAL_ALIGNMENT_LEFT, -1, px, metal.darkened(0.55))
