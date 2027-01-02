extends Control
## Nó do retrato realista: corpo atrás, malha da cabeça na frente. Vive só
## dentro do SubViewport que fotografa o retrato, ou na prévia de estúdio.

const Bank := preload("res://scripts/generation/face_bank.gd")
const Bodies := preload("res://scripts/generation/body_bank.gd")
const SHADER := preload("res://assets/portrait/studio/rosto.gdshader")

var framing := Bodies.FRAMING
var params: Dictionary
var pages: Dictionary
var _points := PackedVector2Array()
var _uv := PackedVector2Array()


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
	var body: Control = Bodies.draw_at(px, params, pages, textures)
	if body != null:
		body.show_behind_parent = true
		add_child(body)
	var m := ShaderMaterial.new()
	m.shader = SHADER
	var masks := Bank.masks()
	m.set_shader_parameter(&"parts_mask", masks[0])
	m.set_shader_parameter(&"detail_mask", masks[1])
	m.set_shader_parameter(&"relief_mask", masks[2])
	for key: String in ["base_map", "eyes_map", "nose_map", "mouth_map", "age_map", "hair_map", "beard_map"]:
		if textures.has(key):
			m.set_shader_parameter(key, textures[key])
	var base: Image = pages.base_map
	m.set_shader_parameter(&"low_lod", Bank.low_level(base.get_width()))
	m.set_shader_parameter(&"has_hair", pages.get("hair_map") != null)
	m.set_shader_parameter(&"has_beard", pages.get("beard_map") != null)
	if params.cap >= 0:
		m.set_shader_parameter(&"hair_rect", Bank.rect_of(Bank.people[params.cap].cabelo))
	if params.whiskers >= 0:
		m.set_shader_parameter(&"beard_rect", Bank.rect_of(Bank.people[params.whiskers].barba))
		m.set_shader_parameter(&"lip_shave", float(params.get("lip_shave", 0.0)))
		m.set_shader_parameter(&"beard_mean", float(Bank.people[params.whiskers].pelos.get("luz", 0.22)))
	var p: Vector4i = params.parts
	m.set_shader_parameter(&"tint_base", Bank.tone_of(p.x))
	m.set_shader_parameter(&"tint_eyes", Bank.tone_of(p.y))
	m.set_shader_parameter(&"tint_nose", Bank.tone_of(p.z))
	m.set_shader_parameter(&"tint_lips", Bank.tone_of(p.w))
	for key: String in ["pigment", "iris", "hair", "hair_mean", "beard", "brow_tone", "lip_color", "fuzz", "marks", "scar_track", "optics", "key_light", "lids", "healing", "mentum", "planes", "orientation"]:
		m.set_shader_parameter(key, params[key])
	m.set_shader_parameter(&"eye_focus", params.get("eye_focus", Vector2.ZERO))
	var ink: Image = params.get("ink_face")
	if ink != null:
		m.set_shader_parameter(&"has_ink", true)
		m.set_shader_parameter(&"ink_map", ImageTexture.create_from_image(ink))
	if pages.get("tracos") != null:
		m.set_shader_parameter(&"traits_map", textures.tracos)
		m.set_shader_parameter(&"traits", 1.0)
	# O disco da íris fica no plano da fotografia, mesmo quando a malha
	# contrai as pálpebras. O raio acompanha a largura da fenda palpebral.
	if params.has("eye_focus"):
		m.set_shader_parameter(&"corneas", _outline(shape[468], shape[473]))
		var widths := Vector2(shape[33].distance_to(shape[133]), shape[263].distance_to(shape[362]))
		var radii := widths * (0.206 / Bank.LADO)
		m.set_shader_parameter(&"iris_radius", radii.clampf(0.0172, 0.0206))
	# Projeção lateral depois da rotação e da expressão. O contorno
	# não herda os pequenos degraus do recorte dos doadores.
	m.set_shader_parameter(&"project", Vector3(px * framing.x, px * 0.5, px * framing.y))
	m.set_shader_parameter(&"chin_at", params.chin)
	m.set_shader_parameter(&"neck_half", Bodies.neck_half(params))
	m.set_shader_parameter(&"left_line", _outline(shape[132], shape[172]))
	m.set_shader_parameter(&"right_line", _outline(shape[361], shape[397]))
	m.set_shader_parameter(&"low_line", _outline(shape[149], shape[378]))
	material = m
	_points.resize(shape.size())
	_uv.resize(shape.size())
	for i in shape.size():
		var q := shape[i] / Bank.LADO
		_points[i] = Vector2(0.5 + (q.x - 0.5) * framing.x, framing.y + q.y * framing.x) * px
		_uv[i] = Bank.canon[i] / Bank.LADO


func _outline(a: Vector2, b: Vector2) -> Vector4:
	return Vector4(a.x, a.y, b.x, b.y) / Bank.LADO


func _draw() -> void:
	if not _points.is_empty():
		RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), Bank.triangles, _points, PackedColorArray([Color.WHITE]), _uv)
