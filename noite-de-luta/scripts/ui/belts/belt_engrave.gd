class_name BeltEngrave
extends SubViewport
## O que muda de um cinturão para outro do mesmo desenho: a marca da casa, o nome do campeão, a
## categoria e as bandeiras. Desenha tudo uma vez, no lugar certo do atlas, e o shader levanta a marca
## do metal pela transparência. Cada item vem de `marcas`, no cabeçalho do desenho (medidas em mm).
## A metade de cima da imagem guarda o relevo; a de baixo, no mesmo lugar, a cor das bandeiras.

var meta := {}
var look := {}
## name, division, nation, countries (lista para as bandeiras em volta da placa).
var info := {}
var _ink: Ink
var _at := Transform2D.IDENTITY


class Ink:
	extends Control
	var owner_vp: BeltEngrave
	var _flag := FlagView.new()

	func _draw() -> void:
		owner_vp.paint(self, _flag)

	func _notification(what: int) -> void:
		if what == NOTIFICATION_PREDELETE:
			_flag.free()


static func make(p_meta: Dictionary, p_look: Dictionary, p_info: Dictionary, width := 1536) -> BeltEngrave:
	var e := BeltEngrave.new()
	e.meta = p_meta
	e.look = p_look
	e.info = p_info
	e.size = Vector2i(width, width * 4 / 3)
	e.transparent_bg = true
	e.disable_3d = true
	e.gui_disable_input = true
	e.render_target_update_mode = SubViewport.UPDATE_ONCE
	e._ink = Ink.new()
	e._ink.owner_vp = e
	e._ink.size = e.size
	e._ink.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	e.add_child(e._ink)
	return e


func refresh(p_look: Dictionary, p_info: Dictionary) -> void:
	look = p_look
	info = p_info
	_ink.queue_redraw()
	render_target_update_mode = SubViewport.UPDATE_ONCE


func paint(ci: CanvasItem, flag: FlagView) -> void:
	for m: Dictionary in meta.get("marcas", []):
		var tile: Array = meta.azulejos[m.peca]
		var mm: Array = meta.campos[m.peca]
		var k := Vector2(float(tile[2]) * size.x / float(mm[0]), float(tile[3]) * size.y * 0.75 / float(mm[1]))
		var o := Vector2(float(tile[0]) * size.x, float(tile[1]) * size.y * 0.75 + (size.y * 0.5 if String(m.que) in ["bandeira", "pais"] else 0.0))
		var c := o + Vector2(float(mm[0]) * 0.5 + float(m.x), float(mm[1]) * 0.5 - float(m.y)) * k
		_at = Transform2D(Vector2(k.x, 0), Vector2(0, k.y), c) * Transform2D(-float(m.get("ang", 0.0)), Vector2.ZERO)
		ci.draw_set_transform_matrix(_at)
		var box := Vector2(float(m.w), float(m.h))
		match String(m.que):
			"marca":
				_mark(ci, box)
			"nome":
				var who := String(info.get("name", ""))
				_text(ci, (who if not who.is_empty() else "Champion").to_upper(), box, String(m.get("modo", "")) != "alto")
			"categoria":
				# Placa ainda sem dono gravado: a casa assina embaixo.
				var line := String(info.get("division", ""))
				_text(ci, (line if not line.is_empty() else String(look.get("name", ""))).to_upper(), box, String(m.get("modo", "")) != "alto")
			"bandeira":
				_country(ci, flag, String(info.get("nation", "")), box)
			"pais":
				var all: Array = info.get("countries", [])
				if not all.is_empty():
					_country(ci, flag, String(all[int(m.i) % all.size()]), box)
	ci.draw_set_transform_matrix(Transform2D.IDENTITY)


func _mark(ci: CanvasItem, box: Vector2) -> void:
	# Cinturão sem emblema (as entidades do boxe, o desafio do mais duro): só a sigla, grande.
	var word := String(info.get("word", look.get("word", "")))
	if not word.is_empty():
		_words(ci, [word], box, Vector2.ZERO, box.y * .78)
		return
	var tex := _trim(OrgLook.mark(look, 512, true))
	if tex == null:
		_words(ci, _split(String(look.get("name", "")), box), box, Vector2.ZERO, box.y * .6)
		return
	var a := OrgMarks.aspect(tex)
	var s := Vector2(box.y * a, box.y)
	if s.x > box.x:
		s = Vector2(box.x, box.x / a)
	var title := String(look.get("name", ""))
	if s.x > box.x * .54 or box.x < box.y * 1.9 or title.is_empty():
		ci.draw_texture_rect(tex, Rect2(-s * 0.5, s), false)
		return
	# Faixa comprida com emblema compacto: o emblema e, ao lado, o nome da casa por extenso.
	var gap := box.y * .16
	var room := Vector2(box.x - s.x - gap, box.y)
	var lines := _split(title, room)
	var wide := _words(null, lines, room, Vector2.ZERO, room.y * .62)
	var left := -(s.x + gap + wide) * .5
	ci.draw_texture_rect(tex, Rect2(Vector2(left, -s.y * .5), s), false)
	_words(ci, lines, room, Vector2(left + s.x + gap + wide * .5, 0), room.y * .62)


## A marca sem a folga transparente em volta, para ocupar a janela inteira.
func _trim(tex: Texture2D) -> Texture2D:
	var img := tex.get_image() if tex != null else null
	if img == null or img.is_empty():
		return tex
	if img.is_compressed():
		img.decompress()
	var used := img.get_used_rect()
	if used.size.x < 8 or used.size.y < 8 or used.size == img.get_size():
		return tex
	var cut := AtlasTexture.new()
	cut.atlas = tex
	cut.region = Rect2(used)
	return cut


## Uma ou duas linhas, o que deixar a letra maior.
func _split(title: String, room: Vector2) -> Array:
	var text := title.to_upper()
	var parts := text.split(" ", false)
	if parts.size() < 2:
		return [text]
	var font := OrgLook.title_font(look)
	var best := [text]
	var size_one := minf(room.y * .62, room.x / maxf(.01, font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 96).x / 67.0))
	for i in range(1, parts.size()):
		var a := " ".join(parts.slice(0, i))
		var b := " ".join(parts.slice(i))
		var w := maxf(font.get_string_size(a, HORIZONTAL_ALIGNMENT_LEFT, -1, 96).x, font.get_string_size(b, HORIZONTAL_ALIGNMENT_LEFT, -1, 96).x) / 67.0
		var cap := minf(room.y * .41, room.x / w)
		if cap > size_one * 1.02:
			size_one = cap
			best = [a, b]
	return best


## Linhas na letra da casa, centradas em `at`. Devolve a largura (com `ci` nulo só mede).
func _words(ci: CanvasItem, lines: Array, room: Vector2, at: Vector2, cap_max: float) -> float:
	var font := OrgLook.title_font(look)
	var px := 96
	var cap := px * .70
	var w := 1.0
	for l: String in lines:
		w = maxf(w, font.get_string_size(l, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x)
	var tall := cap_max if lines.size() == 1 else minf(cap_max, room.y * .41)
	var s := minf(tall / cap, room.x / w)
	if ci == null:
		return w * s
	var step := cap * s * 1.34
	for i in lines.size():
		var lw := font.get_string_size(lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		var y := at.y + (float(i) - float(lines.size() - 1) * .5) * step + cap * s * .5
		ci.draw_set_transform_matrix(_at * Transform2D(0.0, Vector2(s, s), 0.0, Vector2(at.x - lw * s * .5, y)))
		ci.draw_string(font, Vector2.ZERO, lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color.WHITE)
	ci.draw_set_transform_matrix(_at)
	return w * s


## O texto nasce em corpo 96 e encolhe para caber, para a letra sair nítida em qualquer placa.
## Branco levanta em metal; preto (`sunk`) entra na placa e é preenchido de esmalte.
func _text(ci: CanvasItem, text: String, box: Vector2, sunk: bool) -> void:
	if text.is_empty():
		return
	var font := UfcTv.heavy()
	var px := 96
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var cap := px * 0.70
	var s := minf(box.y / cap, box.x / maxf(1.0, w))
	ci.draw_set_transform_matrix(_at * Transform2D(0.0, Vector2(s, s), 0.0, Vector2(-w * s * 0.5, cap * s * 0.5)))
	ci.draw_string(font, Vector2.ZERO, text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color.BLACK if sunk else Color.WHITE)


func _country(ci: CanvasItem, flag: FlagView, nation: String, box: Vector2) -> void:
	if nation.is_empty():
		return
	# A bandeira cobre a janela de esmalte inteira; o recorte é do metal.
	var h := maxf(box.y, box.x / 1.5)
	flag.set_nation(nation)
	flag.paint_on(ci, nation, Rect2(-h * 0.75, -h * 0.5, h * 1.5, h))
