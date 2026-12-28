class_name Retrato
extends Control
## Foto livre do Wikimedia Commons quando existe; senão, um cartão com as iniciais.

const CORES := ["33506b", "6b4a33", "3f5d4a", "5a3f63", "7a3b3b", "3d5f66", "66593a", "4b4f78"]
var pessoa := {}
var foto: Texture2D


static func novo(p: Dictionary, largura := 48) -> Retrato:
	var r := Retrato.new()
	r.pessoa = p
	r.custom_minimum_size = Vector2(largura, largura * 1.25)
	r.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	r.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	r.clip_contents = true
	if p.get("foto", "") != "":
		var c: String = "res://assets/fotos/%s.webp" % p.foto
		if ResourceLoader.exists(c):
			r.foto = load(c)
	return r


func _draw() -> void:
	var a := Rect2(Vector2.ZERO, size)
	if foto:
		draw_texture_rect(foto, a, false)
		return
	draw_rect(a, Color(CORES[absi(str(pessoa.id).hash()) % CORES.size()]))
	var partes: PackedStringArray = str(pessoa.nome).split(" ", false)
	var ini := partes[0].left(1) + (partes[-1].left(1) if partes.size() > 1 else "")
	var t := int(size.y * 0.62)
	var larg := Ui.titulo.get_string_size(ini, HORIZONTAL_ALIGNMENT_LEFT, -1, t).x
	draw_string(Ui.titulo, Vector2((size.x - larg) / 2.0, size.y * 0.5 + t * 0.34), ini.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, t, Color(1, 1, 1, 0.92))
