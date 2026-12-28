class_name LegendArt
extends Control
## Arte de LENDA dos aposentados. `scene` é o cenário dourado atrás do atleta no cartaz da ficha,
## `plate` é a placa com louros sobre o pé do cartaz e `badge` é o selo das listas.

const Status := preload("res://scripts/systems/legend_status.gd")
const GOLD := Color("#E9BE63")
const LIGHT := Color("#FFF0C2")
const DEEP := Color("#8A5A17")
const DARK := Color("#17110A")
const REFERENCE := 32
const BIGGEST := 300

enum Kind { SCENE, PLATE, BADGE }

var kind := Kind.SCENE
var word := ""
var note := ""


static func make(k: Kind, text: String, small := "") -> LegendArt:
	var a := LegendArt.new()
	a.kind = k
	a.word = text
	a.note = small
	a.name = ["LegendScene", "LegendPlate", "LegendBadge"][k]
	a.mouse_filter = Control.MOUSE_FILTER_IGNORE
	a.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	if k == Kind.PLATE:
		a.custom_minimum_size = Vector2(236, 62)
		a.accessibility_name = text
	elif k == Kind.BADGE:
		a.custom_minimum_size = Vector2(maxf(92.0, 44.0 + text.length() * 13.0), 28)
		a.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		a.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		a.accessibility_name = text
	a.resized.connect(a.queue_redraw)
	return a


## Selo para as linhas de lista. Nulo para quem não é lenda.
static func badge(w: GameWorld, f: Fighter) -> LegendArt:
	return make(Kind.BADGE, Status.word()) if Status.of(w, f) else null


func _draw() -> void:
	match kind:
		Kind.SCENE: _scene()
		Kind.PLATE: _plate()
		Kind.BADGE: _badge()


func _font() -> Font:
	return get_theme_font(&"font", &"Section")


## Maior letra que cabe na largura. Mede uma vez só, num corpo de referência: experimentar tamanho por
## tamanho guardava as letras de cada um na memória da fonte, e a ficha de uma lenda gastava gigabytes.
func _fitted(text: String, wide: float, top: int) -> int:
	var one := _font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, REFERENCE).x / REFERENCE
	return clampi(mini(top, floori(wide / maxf(0.01, one))), 9, BIGGEST)


func _scene() -> void:
	var s := size
	var from := Vector2(s.x * 0.74, s.y * 0.52)
	draw_rect(Rect2(Vector2.ZERO, s), Color(0.10, 0.068, 0.024, 0.80))
	# Raios que saem de trás da cabeça, alternando claro e escuro.
	var far := s.length()
	for i in 26:
		if i % 2 == 1:
			continue
		var a := TAU * i / 26.0
		var b := TAU * (i + 0.86) / 26.0
		var c := Color(GOLD, 0.20)
		draw_polygon(PackedVector2Array([from, from + Vector2.from_angle(a) * far, from + Vector2.from_angle(b) * far]),
			PackedColorArray([c, Color(GOLD, 0.015), Color(GOLD, 0.015)]))
	for i in 9:
		draw_circle(from, s.y * (0.60 - 0.055 * i), Color(LIGHT, 0.020), true, -1.0, true)
	# A palavra ocupa o cartaz inteiro, atrás do atleta.
	var px := _fitted(word, s.x * 1.02, int(s.y * 0.62))
	var wide := _font().get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	draw_string(_font(), Vector2((s.x - wide) * 0.5, s.y * 0.56 + px * 0.34), word, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color(GOLD, 0.17))
	draw_string_outline(_font(), Vector2((s.x - wide) * 0.5, s.y * 0.56 + px * 0.34), word, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 2, Color(LIGHT, 0.13))
	# Poeira dourada sempre no mesmo lugar.
	for i in 46:
		var p := Vector2(fposmod(i * 0.6180339, 1.0) * s.x, fposmod(i * 0.3819660 + 0.13 * (i % 5), 1.0) * s.y)
		draw_circle(p, 0.9 + 0.5 * (i % 4), Color(LIGHT, 0.10 + 0.07 * (i % 5)), true, -1.0, true)
	draw_rect(Rect2(0, 0, s.x, 4), GOLD)
	draw_rect(Rect2(0, 6, s.x, 1), Color(GOLD, 0.5))


## Ramo de louro: `side` -1 à esquerda da palavra, 1 à direita.
func _laurel(at: Vector2, tall: float, side: float, color: Color) -> void:
	var stem := PackedVector2Array()
	for i in 9:
		var t := i / 8.0
		stem.append(at + Vector2(side * sin(t * PI * 0.62) * tall * 0.34, tall * (0.5 - t)))
	draw_polyline(stem, color, maxf(1.0, tall * 0.035), true)
	for i in range(1, 8):
		var axis := (stem[i + 1] - stem[i - 1]).normalized()
		for turn: float in [-0.75, 0.75]:
			var d := axis.rotated(turn)
			var n := d.orthogonal()
			var long := tall * (0.21 - 0.008 * i)
			draw_colored_polygon(PackedVector2Array([stem[i], stem[i] + d * long * 0.5 + n * long * 0.20, stem[i] + d * long, stem[i] + d * long * 0.5 - n * long * 0.20]), color)


func _slab(r: Rect2, cut: float) -> PackedVector2Array:
	return PackedVector2Array([r.position + Vector2(cut, 0), Vector2(r.end.x, r.position.y), r.end - Vector2(cut, 0), Vector2(r.position.x, r.end.y)])


func _metal(r: Rect2, cut: float) -> void:
	var shape := _slab(r, cut)
	draw_polygon(shape, PackedColorArray([LIGHT, GOLD, DEEP, GOLD]))
	draw_colored_polygon(_slab(r.grow(-maxf(1.5, r.size.y * 0.055)), cut * 0.92), DARK)


func _plate() -> void:
	var r := Rect2(Vector2.ZERO, size)
	_metal(r, size.y * 0.24)
	var room := size.x - size.y * 1.9
	var up := size.y * (0.60 if note != "" else 0.70)
	var px := _fitted(word, room, int(size.y * 0.56))
	var wide := _font().get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var x := (size.x - wide) * 0.5
	draw_string(_font(), Vector2(x + 1, up + 2), word, HORIZONTAL_ALIGNMENT_LEFT, -1, px, DEEP)
	draw_string(_font(), Vector2(x, up), word, HORIZONTAL_ALIGNMENT_LEFT, -1, px, LIGHT)
	if note != "":
		var small := _fitted(note, room, int(size.y * 0.24))
		var w2 := _font().get_string_size(note, HORIZONTAL_ALIGNMENT_LEFT, -1, small).x
		draw_string(_font(), Vector2((size.x - w2) * 0.5, size.y * 0.86), note, HORIZONTAL_ALIGNMENT_LEFT, -1, small, GOLD)
	_laurel(Vector2(size.y * 0.72, size.y * 0.5), size.y * 0.66, -1.0, GOLD)
	_laurel(Vector2(size.x - size.y * 0.72, size.y * 0.5), size.y * 0.66, 1.0, GOLD)


func _badge() -> void:
	_metal(Rect2(Vector2.ZERO, size), size.y * 0.22)
	var px := _fitted(word, size.x - size.y * 1.35, int(size.y * 0.62))
	var wide := _font().get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	_laurel(Vector2(size.y * 0.62, size.y * 0.5), size.y * 0.66, -1.0, GOLD)
	draw_string(_font(), Vector2(size.y * 0.80 + (size.x - size.y * 1.05 - wide) * 0.5, size.y * 0.5 + px * 0.36), word, HORIZONTAL_ALIGNMENT_LEFT, -1, px, LIGHT)
