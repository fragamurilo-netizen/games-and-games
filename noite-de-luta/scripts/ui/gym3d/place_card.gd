extends Button
## Entrada de um lugar na tela inicial do atleta: a foto de dentro, o nome e o que há para fazer lá hoje.
const RED := Color("#D20A0A")
const INK := Color("#111216")
## Foto tirada na última visita, por lugar. Enquanto não existe, vale a do jogo.
static var seen := {}

var title := ""
var line := ""
var open_n := -1 ## caixinhas cheias; -1 não desenha
var total := 0
var news := 0
var photo: Texture2D
var _bold := Fonts.cut(900.0, 68.0)
var _mid := Fonts.ui(600, 88)


static func make(key: String, still: String, name: String, text: String, tall: float, cb: Callable) -> Button:
	var b := new()
	b.title = name
	b.line = text
	b.photo = seen.get(key) if seen.get(key) is Texture2D else (load(still) as Texture2D if ResourceLoader.exists(still) else null)
	b.custom_minimum_size.y = tall
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(func() -> void:
		Sfx.click()
		cb.call())
	return b


func _init() -> void:
	focus_mode = Control.FOCUS_ALL
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	clip_contents = true
	auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	for style: String in ["normal", "hover", "pressed", "disabled", "focus"]:
		add_theme_stylebox_override(style, StyleBoxEmpty.new())
	for s: Signal in [mouse_entered, mouse_exited, focus_entered, focus_exited, button_down, button_up]:
		s.connect(queue_redraw)


func _draw() -> void:
	var lit := is_hovered() or has_focus()
	var foot := clampf(size.y * 0.34, 58.0, 76.0)
	var view := Rect2(0, 0, size.x, size.y - foot)
	draw_rect(Rect2(Vector2.ZERO, size), INK)
	if photo != null:
		var ts := photo.get_size()
		var crop := view.size / maxf(view.size.x / ts.x, view.size.y / ts.y) * (0.965 if lit else 1.0)
		draw_texture_rect_region(photo, view, Rect2((ts - crop) * Vector2(0.5, 0.42), crop), Color.WHITE if not button_pressed else Color(0.8, 0.8, 0.8))
	if lit:
		draw_rect(Rect2(0, view.size.y - 4, size.x, 4), RED)
	var x := 20.0
	var right := size.x - 20.0
	# Seta.
	var c := Vector2(right - 8, size.y - foot * 0.5)
	draw_polyline(PackedVector2Array([c + Vector2(-6, -10), c + Vector2(4, 0), c + Vector2(-6, 10)]), Color.WHITE, 3.2, true)
	right -= 34.0
	if open_n >= 0:
		for i in total:
			var r := Rect2(right - 20.0 * (total - i), size.y - foot * 0.5 - 10, 13, 20)
			if i < open_n:
				draw_rect(r, Color.WHITE)
			else:
				draw_rect(r.grow(-1), Color(1, 1, 1, 0.45), false, 2.0)
		right -= 20.0 * total + 14.0
	if news > 0:
		draw_circle(Vector2(right - 14, size.y - foot * 0.5), 15, RED, true, -1.0, true)
		draw_string(_bold, Vector2(right - 29, size.y - foot * 0.5 + 7), str(mini(news, 99)), HORIZONTAL_ALIGNMENT_CENTER, 30, 20, Color.WHITE)
		right -= 40.0
	var room := right - x
	var px := UfcTv.fit(_bold, title.to_upper(), 30, room)
	if line == "":
		draw_string(_bold, Vector2(x, size.y - foot * 0.5 + px * 0.36), title.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color.WHITE)
	else:
		draw_string(_bold, Vector2(x, size.y - foot * 0.5 + px * 0.10), title.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color.WHITE)
		draw_string(_mid, Vector2(x, size.y - foot * 0.5 + px * 0.10 + 21), line, HORIZONTAL_ALIGNMENT_LEFT, room, 18, Color(1, 1, 1, 0.78))
