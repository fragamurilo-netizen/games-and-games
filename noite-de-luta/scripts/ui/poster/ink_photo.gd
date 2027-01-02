class_name InkPhoto
extends Control
## Foto do próprio jogo atrás de um menu, impressa em duas tintas (`duas_tintas.gdshader`) e rasgada nos
## lados pedidos. Trocar de foto cola a nova por cima, da esquerda para a direita.

const INK := preload("res://scripts/ui/poster/duas_tintas.gdshader")

## Ponto da foto (0 a 1) que não pode sair do quadro quando as proporções não batem.
var focus := Vector2(0.5, 0.4)
## Rasgo por lado em px: esquerda, cima, direita, baixo.
var torn := Vector4.ZERO
var shade := 0.0:
	set(v):
		shade = v
		_tune()
## Faixa do alto que escurece para o que vai por cima dela, em px.
var roof := 0.0
## Aproximação lenta da câmera. Só no computador: no celular a tela parada economiza bateria.
var drift := false
var _plates: Array[Control] = []


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true


func paste(tex: Texture2D, at := Vector2(-1, -1), animate := true, zoom := 1.0) -> void:
	if tex == null:
		return
	if not _plates.is_empty() and _plates[-1].get_meta(&"tex") == tex:
		return
	var plate := Control.new()
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	plate.set_meta(&"tex", tex)
	plate.set_meta(&"focus", focus if at.x < 0.0 else at)
	plate.set_meta(&"zoom", zoom)
	var mat := ShaderMaterial.new()
	mat.shader = INK
	plate.material = mat
	plate.draw.connect(_print.bind(plate))
	plate.resized.connect(plate.queue_redraw)
	add_child(plate)
	_plates.append(plate)
	_tune()
	var moving := animate and Anim.on() and _plates.size() > 1 and is_visible_in_tree()
	if moving:
		mat.set_shader_parameter(&"reveal", 0.0)
		var tw := plate.create_tween().set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
		tw.tween_method(func(v: float): mat.set_shader_parameter(&"reveal", v), 0.0, 1.0, 0.26)
		tw.tween_callback(_drop_old)
	else:
		_drop_old()
	if drift and Anim.on():
		var slow := plate.create_tween()
		slow.tween_method(func(v: float):
			plate.set_meta(&"zoom", v)
			plate.queue_redraw(), zoom, zoom * 1.055, 16.0)


## Reenquadra a foto que já está na tela.
func frame(at: Vector2, zoom: float) -> void:
	if _plates.is_empty():
		return
	_plates[-1].set_meta(&"focus", at)
	_plates[-1].set_meta(&"zoom", zoom)
	_plates[-1].queue_redraw()


func _drop_old() -> void:
	while _plates.size() > 1:
		var old: Control = _plates.pop_front()
		old.queue_free()


func _tune() -> void:
	for p in _plates:
		var mat := p.material as ShaderMaterial
		mat.set_shader_parameter(&"torn", torn)
		mat.set_shader_parameter(&"shade", shade)
		mat.set_shader_parameter(&"roof", roof)


func _print(plate: Control) -> void:
	var s := plate.size
	if s.x < 2.0 or s.y < 2.0:
		return
	(plate.material as ShaderMaterial).set_shader_parameter(&"extent", s)
	var tex: Texture2D = plate.get_meta(&"tex")
	var full := tex.get_size()
	var k := maxf(s.x / full.x, s.y / full.y) * float(plate.get_meta(&"zoom"))
	var view := s / k
	var at: Vector2 = plate.get_meta(&"focus")
	# O assunto fica no mesmo ponto do quadro em que está na foto; só a sobra é cortada.
	plate.draw_texture_rect_region(tex, Rect2(Vector2.ZERO, s), Rect2((full - view) * at, view))
