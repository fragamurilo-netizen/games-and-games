class_name Gravura
extends Control
## Ilustração pintada de um momento da vida ou de uma ambição: nasce em tools/telao/vida.js e mora em assets/vida.
## Enche o espaço sem deformar, com cantos redondos. "longe" deixa em sépia o que ainda não aconteceu.

const PASTA := "res://assets/vida/"
var raio := 6.0
var longe := false
var _tex: Texture2D


static func nova(nome: String, alto := 100.0, raio_ := 6.0) -> Gravura:
	var g := Gravura.new()
	g.custom_minimum_size.y = alto
	g.raio = raio_
	g.mouse_filter = MOUSE_FILTER_IGNORE
	g.troca(nome)
	return g


static func existe(nome: String) -> bool:
	return FileAccess.file_exists(PASTA + nome + ".cena")


static func pintura(nome: String, ja := false) -> ImageTexture:
	var arq := Fala.pintura(PASTA + nome)
	return Fabrica.textura("vida|" + nome, func():
		var im := Image.new()
		if im.load_webp_from_buffer(FileAccess.get_file_as_bytes(arq)) != OK: return Image.create_empty(16, 9, false, Image.FORMAT_RGB8)
		im.generate_mipmaps()
		return im, ja)


func troca(nome: String) -> void:
	if nome == "":
		_tex = null
		queue_redraw()
		return
	_tex = pintura(nome)
	if not _tex.changed.is_connected(queue_redraw): _tex.changed.connect(queue_redraw)
	queue_redraw()


func _init() -> void:
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	resized.connect(queue_redraw)


func _draw() -> void:
	if size.x < 4 or size.y < 4 or _tex == null: return
	var v := _contorno(Rect2(Vector2.ZERO, size), raio)
	var ts := _tex.get_size()
	if ts.x < 8:
		draw_colored_polygon(v, Color(0, 0, 0, 0.3))
		return
	var k := maxf(size.x / ts.x, size.y / ts.y)
	var vista := size / (ts * k)
	var uv := PackedVector2Array()
	for p in v: uv.append(Vector2(0.5, 0.5) + (p / size - Vector2(0.5, 0.5)) * vista)
	draw_colored_polygon(v, Color(0.62, 0.55, 0.47) if longe else Color.WHITE, uv, _tex)
	if longe: draw_colored_polygon(v, Color(0.16, 0.11, 0.08, 0.42))
	v.append(v[0])
	draw_polyline(v, Color(0, 0, 0, 0.45), 1.6, true)


static func _contorno(r: Rect2, q: float) -> PackedVector2Array:
	var v := PackedVector2Array()
	q = minf(q, minf(r.size.x, r.size.y) * 0.5)
	for c in [[r.position + Vector2(q, q), PI], [Vector2(r.end.x - q, r.position.y + q), PI * 1.5], [r.end - Vector2(q, q), 0.0], [Vector2(r.position.x + q, r.end.y - q), PI * 0.5]]:
		for i in 6: v.append(c[0] + Vector2.from_angle(c[1] + PI * 0.1 * i) * q)
	return v
