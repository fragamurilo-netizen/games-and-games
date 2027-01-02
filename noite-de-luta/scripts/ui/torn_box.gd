@tool
class_name TornBox
extends StyleBox
## Folha de papel escuro rasgada no alto (e no pé, nos diálogos): a caixa de tudo que abre por cima da tela. O
## rasgo mostra o miolo mais claro do papel, como nos cartazes. Em vetor, sem imagem no pacote.

@export var color := Color("#161617")
## Altura do rasgo em px.
@export var deep := 9.0
## Rasga também o pé.
@export var both := false


static func make(c: Color, mx: int, top: int, low: int, two := false) -> TornBox:
	var b := TornBox.new()
	b.color = c
	b.both = two
	b.content_margin_left = mx
	b.content_margin_right = mx
	b.content_margin_top = top
	b.content_margin_bottom = low
	return b


func _draw(ci: RID, rect: Rect2) -> void:
	if rect.size.x < 4.0 or rect.size.y < deep * 2.0:
		return
	var body := rect.grow_individual(0, -deep, 0, -deep if both else 0.0)
	RenderingServer.canvas_item_add_rect(ci, body, color)
	_edge(ci, rect, body.position.y, -1.0)
	if both:
		_edge(ci, rect, body.end.y, 1.0)


## A tira do rasgo: o papel da folha e, na ponta, a fibra clara.
func _edge(ci: RID, rect: Rect2, base: float, way: float) -> void:
	var fiber := color.lerp(Color("#E0D8C6"), 0.62)
	for pass_: Array in [[0, fiber], [1, color]]:
		var points := PackedVector2Array()
		var tones := PackedColorArray()
		var order := PackedInt32Array()
		var x := rect.position.x
		var i := 0
		while true:
			var at := minf(x, rect.end.x)
			var up := _tear(i) * deep
			if pass_[0] == 1:
				up = maxf(0.0, up - 1.2 - 2.2 * _tear(i * 3 + 7))
			points.append(Vector2(at, base + way * up))
			points.append(Vector2(at, base - way * 1.0))
			tones.append(pass_[1])
			tones.append(pass_[1])
			if i > 0:
				var k := i * 2
				order.append_array([k - 2, k - 1, k, k, k - 1, k + 1])
			if x >= rect.end.x:
				break
			x += 4.0
			i += 1
		RenderingServer.canvas_item_add_triangle_array(ci, order, points, tones)


## Entre 0 e 1: uma linha que sobe e desce devagar, com dentes miúdos. Sempre a mesma: a folha não treme.
static func _tear(i: int) -> float:
	var v := sin(float(i * 53 + 17)) * 43758.5453
	v -= floorf(v)
	var slow := 0.5 + 0.28 * sin(i * 0.071 + 0.6) + 0.22 * sin(i * 0.19 + 2.1)
	return clampf(0.72 * slow + 0.28 * v, 0.0, 1.0)
