class_name LibraryRow
extends OptionRow
## Uma criação na lista da Oficina: a miniatura (quando o tipo tem), o nome e o que é dela agora. Passar o
## mouse só realça; é o toque que escolhe, senão ir até os botões trocaria a escolha no caminho.

var id := ""
var thumb: Texture2D:
	set(v):
		thumb = v
		queue_redraw()
var _near := false
var _face_key := 0


static func make(row: Dictionary, now: String, act: Callable) -> LibraryRow:
	var r := LibraryRow.new()
	r.kind = Kind.GO
	r.id = row.id
	r.title = row.nome
	r.hint = ""
	if row.origem == "pacote":
		r.hint = I18n.t("Do pacote %s.") % row.pacote
	elif String(row.autor) != "":
		r.hint = I18n.t("De %s.") % row.autor
	r.values = [[0, now]]
	r._act = act
	r._tell()
	return r


## A miniatura é um retrato do jogo: chega quando fica pronta.
func face(spec: Dictionary) -> void:
	_face_key = Portraits.want(spec, 72, self)
	thumb = Portraits.texture(_face_key)


func _on_texture(tex: Texture2D) -> void:
	thumb = tex


func _retry() -> void:
	pass


func _exit_tree() -> void:
	if _face_key != 0 and thumb == null:
		Portraits.release(_face_key, self)


func _init() -> void:
	super()
	mouse_exited.connect(func():
		_near = false
		queue_redraw())


func _hover() -> void:
	_near = true
	queue_redraw()


func _draw() -> void:
	if _near and _stuck() <= 0.0 and not DisplayServer.is_touchscreen_available():
		draw_rect(Rect2(-12.0, 2.0, size.x + 24.0, size.y - 4.0), Color(UIColors.TEXT, 0.07))
	if thumb == null:
		super._draw()
		return
	if _grow > 0.0:
		TapeBox.paint(get_canvas_item(), Rect2(Vector2.ZERO, size).grow_individual(0, -2, 0, -2), UIColors.L_RED, 6.0, 0.0, 0.0, true, Vector2(12, 12), _grow)
	var ink := Color.WHITE if _grow > 0.0 else UIColors.TEXT
	var px := 22 if AppSettings.only_3d() else 24
	var tall_ := size.y - 10.0
	var wide := tall_ * thumb.get_width() / maxf(1.0, thumb.get_height())
	draw_texture_rect(thumb, Rect2(0, 5.0, wide, tall_), false)
	var box := _value_box()
	write(title, Rect2(wide + 16.0, 0, size.x - wide - 16.0 - (box.size.x if value_name() != "" else 0.0), size.y), px, 640.0, ink, HORIZONTAL_ALIGNMENT_LEFT)
	if value_name() != "":
		write(value_name(), box, px, 560.0, Color(ink, 0.72), HORIZONTAL_ALIGNMENT_RIGHT)


func _value_box() -> Rect2:
	return Rect2(size.x - 150.0, 0.0, 150.0, size.y)
