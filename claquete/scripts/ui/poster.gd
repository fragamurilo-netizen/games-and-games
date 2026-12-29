class_name Poster
extends TextureRect
## Cartaz de qualquer obra na tela: o do jogador, o de um filme real ou o de um filme inventado pela temporada.

static var _fichas := {}


## o: filme do jogador, obra no formato comum ou id.
static func novo(m: Mundo, o: Variant, largura := 150.0) -> Poster:
	if o is String: o = m.filmes[o] if m.filmes.has(o) else m.obra(o)
	var p := Poster.new()
	p.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	p.stretch_mode = TextureRect.STRETCH_SCALE
	p.custom_minimum_size = Vector2(largura, largura * 1.5)
	p.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	p.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if o.is_empty(): return p
	p.texture = Capa.textura(ficha(m, o), resolucao(largura))
	return p


static func resolucao(largura: float) -> int:
	for w in [96, 160, 240, 360, 520]:
		if largura <= w * 0.8: return w
	return 720


static func ficha(m: Mundo, o: Dictionary) -> Dictionary:
	if o.has("papeis") or o.get("meu", false): return Cartaz.de(m, o)
	var chave := "%s|%d|%s" % [o.id, int(o.get("serie", false)), o.titulo]
	if not _fichas.has(chave):
		if _fichas.size() > 3000: _fichas.clear()
		_fichas[chave] = Cartaz.de(m, o)
	return _fichas[chave]


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(1, 1, 1, 0.14), false, 1.0)
