extends Control
## Nó do retrato realista: uma malha só, do alto da cabeça aos ombros. Vive só
## dentro do SubViewport que fotografa o retrato, ou na prévia de estúdio.

const Bank := preload("res://scripts/generation/face_bank.gd")
const Bodies := preload("res://scripts/generation/body_bank.gd")
const SHADER := preload("res://assets/portrait/studio/rosto.gdshader")

var framing := Bodies.FRAMING
var params: Dictionary
var pages: Dictionary
var _points := PackedVector2Array()
var _uv := PackedVector2Array()
var _mouth := PackedVector2Array()
var _mouth_uv := PackedVector2Array()
var _mouth_shade := PackedColorArray()
var _px := 0


func build(px: int) -> void:
	# A mesma pessoa pode servir a mais de uma região: uma textura só.
	var shared := {}
	var textures := {}
	for key: String in pages:
		var img: Image = pages[key]
		if img == null:
			continue
		if not shared.has(img):
			shared[img] = ImageTexture.create_from_image(img)
		textures[key] = shared[img]
	var shape: PackedVector2Array = params.mesh if params.has("mesh") else Bank.mesh_of(params)
	Bank.anchor_head(params, shape)
	var m := ShaderMaterial.new()
	m.shader = SHADER
	var masks := Bank.masks()
	m.set_shader_parameter(&"parts_mask", masks[0])
	m.set_shader_parameter(&"detail_mask", masks[1])
	m.set_shader_parameter(&"relief_mask", masks[2])
	for key: String in ["base_map", "eyes_map", "nose_map", "mouth_map", "age_map", "brow_map", "smile_map", "hair_map", "beard_map"]:
		if textures.has(key):
			m.set_shader_parameter(key, textures[key])
	var base: Image = pages.base_map
	m.set_shader_parameter(&"low_lod", Bank.low_level(base.get_width()))
	m.set_shader_parameter(&"sheet", Vector4(Bank.frame.position.x, Bank.frame.position.y, Bank.frame.size.x, Bank.frame.size.y) / Bank.LADO)
	m.set_shader_parameter(&"has_hair", pages.get("hair_map") != null)
	m.set_shader_parameter(&"has_beard", pages.get("beard_map") != null)
	if params.cap >= 0:
		m.set_shader_parameter(&"hair_rect", Bank.rect_of(Bank.hairs[params.cap].img))
	if params.whiskers >= 0:
		m.set_shader_parameter(&"beard_rect", Bank.rect_of(Bank.beards[params.whiskers].img))
		m.set_shader_parameter(&"lip_shave", float(params.get("lip_shave", 0.0)))
	var p: Vector4i = params.parts
	m.set_shader_parameter(&"tint_base", Bank.tone_of(p.x))
	m.set_shader_parameter(&"tint_eyes", Bank.tone_of(p.y))
	m.set_shader_parameter(&"tint_nose", Bank.tone_of(p.z))
	m.set_shader_parameter(&"tint_lips", Bank.tone_of(p.w))
	m.set_shader_parameter(&"iris_from", Bank.iris_of(p.y))
	m.set_shader_parameter(&"iris_spot", Vector4(Bank.canon[468].x, Bank.canon[468].y, Bank.canon[473].x, Bank.canon[473].y) / Bank.LADO)
	for key: String in ["pigment", "iris", "hair", "hair_mean", "beard", "beard_from", "brow_tone", "lip_color", "fuzz", "marks", "scar_track", "key_light", "lids", "years", "healing", "garment"]:
		m.set_shader_parameter(key, params[key])
	m.set_shader_parameter(&"eye_focus", params.get("eye_focus", Vector2.ZERO))
	m.set_shader_parameter(&"project", Vector3(px * framing.x, px * 0.5, px * framing.y))
	m.set_shader_parameter(&"chin_at", params.chin)
	var mask: Image = params.get("ink_mask")
	m.set_shader_parameter(&"has_ink", mask != null)
	if mask != null:
		m.set_shader_parameter(&"ink_map", ImageTexture.create_from_image(mask))
		m.set_shader_parameter(&"ink_box", Vector4(-0.70, -0.02, 1.40, 0.70))
	material = m
	_px = px
	pose(shape)


## Só a posição dos pontos: é o que muda de um quadro para o outro no retrato vivo.
func pose(shape: PackedVector2Array) -> void:
	var px := _px
	_points.resize(shape.size())
	_uv.resize(shape.size())
	for i in shape.size():
		var q := shape[i] / Bank.LADO
		_points[i] = Vector2(0.5 + (q.x - 0.5) * framing.x, framing.y + q.y * framing.x) * px
		_uv[i] = Bank.uv_of(Bank.canon[i])
	_open_mouth(shape)
	queue_redraw()


## Dentes e fundo da boca, entre os lábios. O recorte vem da foto da expressão e fica preso ao maxilar: o lábio
## que sobe descobre o dente em vez de esticá-lo. UV negativa avisa o shader.
func _open_mouth(shape: PackedVector2Array) -> void:
	_mouth.clear()
	_mouth_uv.clear()
	_mouth_shade.clear()
	var which := int(params.get("mouth_from", -1))
	if which < 0 or not Bank.maps[which].has("boca"):
		return
	var rise: Array = Bank.maps[which].boca[0]
	var full: Array = Bank.maps[which].boca[1]
	var gaps := 0.0
	for k in Bank.MOUTH_TOP.size():
		gaps = maxf(gaps, shape[Bank.MOUTH_LOW[k]].y - shape[Bank.MOUTH_TOP[k]].y)
	if gaps < 2.2:
		return
	var open := clampf(gaps / maxf(8.0, float(full.max())), 0.0, 1.0)
	var shade := Color.WHITE * lerpf(0.55, 1.0, smoothstep(0.1, 0.7, open))
	shade.a = smoothstep(2.2, 5.0, gaps)
	for k in Bank.MOUTH_TOP.size():
		var a := shape[Bank.MOUTH_TOP[k]] / Bank.LADO
		var b := shape[Bank.MOUTH_LOW[k]] / Bank.LADO
		var hidden := (1.0 - open) * clampf(-float(rise[k]) / maxf(4.0, float(full[k])), 0.0, 1.0)
		var shown := clampf((b.y - a.y) * Bank.LADO / maxf(4.0, float(full[k])), 0.0, 1.0)
		var u := float(k) / (Bank.MOUTH_TOP.size() - 1)
		for v in 2:
			var q := a if v == 0 else b
			_mouth.append(Vector2(0.5 + (q.x - 0.5) * framing.x, framing.y + q.y * framing.x) * _px)
			_mouth_uv.append(Vector2(u, clampf(hidden + shown * v, 0.0, 1.0)) - Vector2(2.0, 2.0))
			_mouth_shade.append(shade)


func _draw() -> void:
	if not _points.is_empty():
		RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), Bank.triangles, _points, PackedColorArray([Color.WHITE]), _uv)
	if not _mouth.is_empty():
		var strip := PackedInt32Array()
		for k in Bank.MOUTH_TOP.size() - 1:
			strip.append_array([k * 2, k * 2 + 1, k * 2 + 2, k * 2 + 2, k * 2 + 1, k * 2 + 3])
		RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), strip, _mouth, _mouth_shade, _mouth_uv)
