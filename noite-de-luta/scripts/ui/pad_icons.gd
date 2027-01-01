class_name PadIcons
extends RefCounted
## Desenho dos botões do controle que está ligado: DualSense e DualShock, Xbox, Switch ou um
## controle qualquer. Tudo é traço nosso, nenhuma imagem de fabricante.
## `PadIcons.make("accept")` devolve um Control que troca sozinho quando o controle muda.

enum Family { XBOX, PLAYSTATION, SWITCH }

const SHAPES := {"quadrado": Color("#e58ac4"), "triangulo": Color("#4fd2a6"), "xis": Color("#8fb0f2"), "circulo": Color("#f2707c")}
const XBOX := {"A": Color("#7ccb5a"), "B": Color("#ee5d57"), "X": Color("#58a6f0"), "Y": Color("#f0c14a")}
const INK := Color("#12151b")
const RIM := Color("#8b93a2")
const FACE := Color("#f2f4f8")
## Nome do comando na tela para a peça física, na posição de um controle comum.
const ALIAS := {"accept": "sul", "cancel": "leste", "back": "leste", "page_left": "l1", "page_right": "r1", "options": "start", "view": "select"}
const LABELS := {
	Family.XBOX: {"sul": "A", "leste": "B", "oeste": "X", "norte": "Y", "l1": "LB", "r1": "RB", "l2": "LT", "r2": "RT", "l3": "LS", "r3": "RS", "start": "Menu", "select": "View"},
	Family.PLAYSTATION: {"sul": "xis", "leste": "circulo", "oeste": "quadrado", "norte": "triangulo", "l1": "L1", "r1": "R1", "l2": "L2", "r2": "R2", "l3": "L3", "r3": "R3", "start": "Options", "select": "Create"},
	Family.SWITCH: {"sul": "B", "leste": "A", "oeste": "Y", "norte": "X", "l1": "L", "r1": "R", "l2": "ZL", "r2": "ZR", "l3": "LS", "r3": "RS", "start": "+", "select": "-"},
}


class Glyph:
	extends Control
	var key := "sul"
	var family := -1

	func _init(k: String, px: int) -> void:
		key = k
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(PadIcons.width(k, px), px)

	func _enter_tree() -> void:
		if not Input.joy_connection_changed.is_connected(_changed):
			Input.joy_connection_changed.connect(_changed)

	func _exit_tree() -> void:
		if Input.joy_connection_changed.is_connected(_changed):
			Input.joy_connection_changed.disconnect(_changed)

	func _changed(_id: int, _on: bool) -> void:
		queue_redraw()

	func _draw() -> void:
		PadIcons.paint(self, key, size * 0.5, minf(size.y, custom_minimum_size.y), family)


static func make(command: String, px: int = 30) -> Control:
	return Glyph.new(String(ALIAS.get(command, command)), px)


## Pelo nome que o sistema dá ao controle. Sem controle ligado, vale o desenho mais comum.
static func family_of(joy_name: String) -> Family:
	var n := joy_name.to_lower()
	for word in ["dualsense", "dualshock", "playstation", "ps5", "ps4", "ps3", "sony"]:
		if word in n:
			return Family.PLAYSTATION
	# "Wireless Controller" puro é como o Android e o macOS mostram os da Sony.
	if n.strip_edges() == "wireless controller":
		return Family.PLAYSTATION
	for word in ["nintendo", "switch", "joy-con", "joycon", "pro controller"]:
		if word in n:
			return Family.SWITCH
	return Family.XBOX


static func family(device: int = -1) -> Family:
	var ids := Input.get_connected_joypads()
	if ids.is_empty():
		return Family.PLAYSTATION
	return family_of(Input.get_joy_name(device if device in ids else ids[0]))


static func label(command: String, fam: int = -1) -> String:
	var key := String(ALIAS.get(command, command))
	return String(LABELS[family() if fam < 0 else fam].get(key, key.to_upper()))


static func width(key: String, px: float) -> float:
	if key in ["l1", "r1", "l2", "r2"]:
		return px * 1.30
	return px * 1.75 if key in ["start", "select"] else px


## Desenha a peça centrada em `at`. `h` é a altura do botão.
static func paint(on: CanvasItem, key: String, at: Vector2, h: float, fam: int = -1, dim: float = 1.0) -> void:
	key = String(ALIAS.get(key, key))
	if fam < 0:
		fam = family()
	var text := String(LABELS[fam].get(key, ""))
	var r := h * 0.47
	var ink := Color(INK, 0.92 * dim)
	var rim := Color(RIM, dim)
	var face := Color(FACE, dim)
	if key in ["sul", "leste", "oeste", "norte"]:
		on.draw_circle(at, r, ink, true, -1.0, true)
		on.draw_arc(at, r - h * 0.03, 0.0, TAU, 40, rim, maxf(1.5, h * 0.055), true)
		if fam == Family.PLAYSTATION:
			_shape(on, text, at, r * 0.50, Color(SHAPES[text], dim), maxf(2.0, h * 0.085))
		else:
			_text(on, text, at, h * 0.62, Color(XBOX[text], dim) if fam == Family.XBOX else face)
	elif key in ["l1", "r1", "l2", "r2", "start", "select"]:
		var w := width(key, h)
		var box := StyleBoxFlat.new()
		box.bg_color = ink
		box.border_color = rim
		box.set_border_width_all(maxi(1, roundi(h * 0.05)))
		box.set_corner_radius_all(roundi(h * (0.18 if key[1] == "1" else 0.32)))
		on.draw_style_box(box, Rect2(at - Vector2(w, h * 0.80) * 0.5, Vector2(w, h * 0.80)))
		_text(on, text, at, h * (0.50 if text.length() <= 2 else 0.38), face)
	elif key.begins_with("dpad"):
		var arm := h * 0.17
		var half := h * 0.44
		on.draw_rect(Rect2(at - Vector2(arm, half), Vector2(arm, half) * 2.0), rim)
		on.draw_rect(Rect2(at - Vector2(half, arm), Vector2(half, arm) * 2.0), rim)
		on.draw_rect(Rect2(at - Vector2(arm, half) + Vector2.ONE * 2.0, (Vector2(arm, half) - Vector2.ONE * 2.0) * 2.0), ink)
		on.draw_rect(Rect2(at - Vector2(half, arm) + Vector2.ONE * 2.0, (Vector2(half, arm) - Vector2.ONE * 2.0) * 2.0), ink)
	else:
		# Analógicos: "le" e "ld", com a direção depois ("ld_cima", "ld_gira"), e os cliques L3 e R3.
		on.draw_circle(at, r, ink, true, -1.0, true)
		on.draw_arc(at, r - h * 0.03, 0.0, TAU, 40, rim, maxf(1.5, h * 0.05), true)
		on.draw_circle(at, r * 0.62, Color("#2b313c", dim), true, -1.0, true)
		if key in ["l3", "r3"]:
			_text(on, text, at, h * 0.40, face)
			return
		_text(on, "L" if key.begins_with("le") else "R", at, h * 0.42, face)
		var way := key.get_slice("_", 1) if "_" in key else ""
		if way == "gira":
			on.draw_arc(at, r * 1.05, -2.4, 0.9, 24, Color("#ffd274", dim), maxf(2.0, h * 0.08), true)
			_tip(on, at + Vector2.from_angle(0.9) * r * 1.05, Vector2.from_angle(0.9 + PI * 0.5), h * 0.15, Color("#ffd274", dim))
		elif not way.is_empty():
			var v: Vector2 = {"frente": Vector2.RIGHT, "tras": Vector2.LEFT, "cima": Vector2.UP, "baixo": Vector2.DOWN,
				"no": Vector2(-0.707, -0.707), "ne": Vector2(0.707, -0.707), "so": Vector2(-0.707, 0.707), "se": Vector2(0.707, 0.707)}.get(way, Vector2.RIGHT)
			_tip(on, at + v * r * 1.02, v, h * 0.18, Color("#ffd274", dim))


static func _tip(on: CanvasItem, at: Vector2, way: Vector2, px: float, color: Color) -> void:
	var side := way.orthogonal() * px * 0.9
	on.draw_colored_polygon(PackedVector2Array([at + way * px, at - way * px * 0.35 + side, at - way * px * 0.35 - side]), color)


static func _text(on: CanvasItem, text: String, at: Vector2, px: float, color: Color) -> void:
	var font := Fonts.ui(880, 74)
	var n := maxi(8, roundi(px))
	var wide := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, n).x
	on.draw_string(font, at + Vector2(-wide * 0.5, (font.get_ascent(n) - font.get_descent(n)) * 0.5), text, HORIZONTAL_ALIGNMENT_LEFT, -1, n, color)


static func _shape(on: CanvasItem, kind: String, at: Vector2, r: float, color: Color, w: float) -> void:
	match kind:
		"quadrado":
			on.draw_rect(Rect2(at - Vector2.ONE * r * 0.82, Vector2.ONE * r * 1.64), color, false, w)
		"triangulo":
			var p := PackedVector2Array()
			for k in 4:
				p.append(at + Vector2(0, r * 0.12) + Vector2.UP.rotated(TAU * k / 3.0) * r * 1.12)
			on.draw_polyline(p, color, w, true)
		"xis":
			on.draw_line(at - Vector2.ONE * r * 0.78, at + Vector2.ONE * r * 0.78, color, w, true)
			on.draw_line(at + Vector2(r, -r) * 0.78, at + Vector2(-r, r) * 0.78, color, w, true)
		_:
			on.draw_arc(at, r * 0.92, 0.0, TAU, 32, color, w, true)
