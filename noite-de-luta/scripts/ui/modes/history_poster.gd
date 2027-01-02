class_name HistoryPoster
extends FightPoster
## Uma luta histórica na parede: o ano no alto, os dois impressos e a edição no pé. Cada época tem a tinta dela. O
## esparadrapo conta os objetivos já cumpridos.

## A tinta de cada período de `History.eras`, da primeira noite até hoje.
const INKS := [Color("#7C4A1E"), Color("#5B5A1E"), Color("#1F3B66"), Color("#24522F"), Color("#5A2148"), Color("#17505A"), Color("#1A6E74"), Color("#3A3672")]

var done := 0:
	set(v):
		done = v
		if _type != null:
			_type.queue_redraw()
var goals := 6
## A luta que está aberta ao lado.
var chosen := false:
	set(v):
		chosen = v
		if _type != null:
			_type.queue_redraw()


static func look_of(w: GameWorld, ev: FightEvent, era: int) -> Dictionary:
	var out := OrgLook.of_event(w, ev).duplicate()
	out["stripe"] = INKS[clampi(era, 0, INKS.size() - 1)]
	return out


static func hang(w: GameWorld, row: Dictionary) -> HistoryPoster:
	var b: Bout = w.bouts.values()[0]
	var p := HistoryPoster.new()
	p.a = w.fighter(b.a)
	p.b = w.fighter(b.b)
	p.title = str(int(row.year))
	p.date = row.event
	p.look = look_of(w, w.events.values()[0], int(row.era))
	p._print(w, null, true)
	return p


func _draw_type() -> void:
	super()
	var u := _unit
	if chosen:
		var line := Rect2(20.0 * u, _fold + 178.0 * u, size.x - 40.0 * u, 42.0 * u)
		TapeBox.paint(_type.get_canvas_item(), line.grow_individual(8.0 * u, 2.0 * u, 8.0 * u, 2.0 * u), UIColors.L_RED, 6.0 * u)
		_line(line, date, 46.0, Color.WHITE, 84.0)
	if done <= 0:
		return
	var words := "%d/%d" % [done, goals]
	var px := roundi(50.0 * u)
	var font := Fonts.cut(880.0, 92.0)
	var wide := font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var box := Rect2(size.x - wide - 52.0 * u, 22.0 * u, wide + 36.0 * u, 58.0 * u)
	_type.draw_set_transform(box.get_center(), deg_to_rad(2.0))
	TapeBox.paint(_type.get_canvas_item(), Rect2(-box.size * 0.5, box.size), UIColors.L_RED if done >= goals else PAPER.lightened(0.5), 5.0 * u)
	_type.draw_string(font, Vector2(-wide * 0.5, px * PosterLabel.CAP * 0.5), words, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color.WHITE if done >= goals else INK)
	_type.draw_set_transform(Vector2.ZERO)
