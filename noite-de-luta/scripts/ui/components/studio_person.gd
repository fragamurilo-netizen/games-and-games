extends Control
## Retrato de uma pessoa do PersonBank: a foto inteira, com o cabelo, a barba,
## o pescoço e os ombros dela, sobre a malha comum de FaceBank. O vértice leva
## a posição na foto (UV) e a posição na cabeça média (COLOR), que é onde ficam
## cicatriz, ferimento e tatuagem de qualquer atleta. Vive só dentro do
## SubViewport que fotografa o retrato, ou na prévia de estúdio.

const Bank := preload("res://scripts/generation/face_bank.gd")
const People := preload("res://scripts/generation/person_bank.gd")
const Bodies := preload("res://scripts/generation/body_bank.gd")
const SHADER := preload("res://assets/portrait/studio/pessoa.gdshader")
const INK_AREA := Bodies.INK_AREA
## Pontos da borda da malha em cada lado do quadro da cabeça.
const SIDE := 9

static var _border := PackedInt32Array()
static var _ring := PackedInt32Array()

var framing := Bodies.FRAMING
var params: Dictionary
var pages: Dictionary
var _points := PackedVector2Array()
var _uv := PackedVector2Array()
var _atlas := PackedColorArray()
var _triangles := PackedInt32Array()


## A malha vai até a borda do quadro da cabeça média; a foto oficial é um pouco
## maior. A faixa que sobra liga cada ponto da borda ao limite da foto.
static func _frame() -> void:
	if not _ring.is_empty():
		return
	var center := Vector2.ONE * Bank.LADO * 0.5
	var list := []
	for i in Bank.points:
		var p := Bank.canon[i]
		if p.x < 0.5 or p.y < 0.5 or p.x > Bank.LADO - 0.5 or p.y > Bank.LADO - 0.5:
			list.append([(p - center).angle(), i])
	list.sort()
	var ids := PackedInt32Array()
	for item: Array in list:
		ids.append(item[1])
	var ring := PackedInt32Array()
	var n := ids.size()
	for k in n:
		var next := (k + 1) % n
		ring.append_array([ids[k], ids[next], Bank.points + k, ids[next], Bank.points + next, Bank.points + k])
	_border = ids
	_ring = ring


func build(px: int) -> void:
	_frame()
	var who: Dictionary = params.pessoa
	var id := int(who.id)
	var flip := bool(who.flip)
	var photo: Image = pages.base_map
	var mesh: PackedVector2Array = params.mesh if params.has("mesh") else People.mesh_of(params)
	Bank.anchor_head(params, mesh)
	var from := People.points_of(id)
	var lent := People.points_of(int(who.other)) if int(who.other) >= 0 else from
	var lo := Vector2(0.5 - 0.5 / framing.x, -framing.y / framing.x) * Bank.LADO
	var side := Bank.LADO / framing.x
	var n := Bank.points
	var total := n + _border.size()
	_points.resize(total)
	_uv.resize(total)
	_atlas.resize(total)
	for i in n:
		var to := i if not flip else People.twin(i)
		var at := mesh[to]
		if flip:
			# Uns vinte pontos não têm par exato do outro lado: o par do par é um vizinho. Eles ficam onde a foto os
			# pôs e só acompanham o que o vizinho andou. Sem isto a alça do top quebrava em zigue-zague.
			var near := from[People.twin(to)]
			at += Vector2(near.x - from[i].x, from[i].y - near.y)
		_points[i] = (at - lo) / side * px
		_uv[i] = (from[i] - lo) / side
		var second := (lent[i] - lo) / side
		_atlas[i] = Color(Bank.canon[to].x / Bank.LADO, Bank.canon[to].y / Bank.LADO, second.x, second.y)
	for k in _border.size():
		var i := _border[k]
		var c := Bank.canon[i]
		var out := c
		if c.x < 0.5:
			out.x = lo.x
		elif c.x > Bank.LADO - 0.5:
			out.x = lo.x + side
		else:
			out.x = lerpf(lo.x, lo.x + side, c.x / Bank.LADO)
		if c.y < 0.5:
			out.y = lo.y
		elif c.y > Bank.LADO - 0.5:
			out.y = lo.y + side
		else:
			out.y = lerpf(lo.y, lo.y + side, c.y / Bank.LADO)
		_uv[n + k] = (out - lo) / side
		if flip:
			out.x = 2.0 * lo.x + side - out.x
		_points[n + k] = (out - lo) / side * px
		_atlas[n + k] = Color(clampf(out.x / Bank.LADO, 0.0, 1.0), clampf(out.y / Bank.LADO, 0.0, 1.0), _uv[n + k].x, _uv[n + k].y)
	_triangles = Bank.triangles + _ring
	material = _material(px, photo)


func _material(px: int, photo: Image) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter(&"photo", ImageTexture.create_from_image(photo))
	m.set_shader_parameter(&"parts", ImageTexture.create_from_image(pages.parts_map))
	var masks := Bank.masks()
	if pages.get("second_map") != null:
		m.set_shader_parameter(&"has_second", true)
		m.set_shader_parameter(&"second_map", ImageTexture.create_from_image(pages.second_map))
		m.set_shader_parameter(&"zones", masks[0])
		m.set_shader_parameter(&"lend_mouth", float(params.pessoa.mouth))
	m.set_shader_parameter(&"detail_mask", masks[1])
	m.set_shader_parameter(&"relief_mask", masks[2])
	if pages.get("age_map") != null:
		var old: Image = pages.age_map
		m.set_shader_parameter(&"age_map", ImageTexture.create_from_image(old))
		m.set_shader_parameter(&"age_lod", Bank.low_level(old.get_width()))
	var mask: Image = params.get("ink_mask")
	if mask != null:
		var view := Bodies.portrait_area(params.chin)
		m.set_shader_parameter(&"has_ink", true)
		m.set_shader_parameter(&"ink_map", ImageTexture.create_from_image(mask))
		# A tinta é pintada na folha do corpo. Quando o corpo sai espelhado, a letra e o lado se acertam aqui, como em
		# corpo.gdshader.
		var side := -1.0 if bool((params.body as Dictionary).get("mirror", false)) else 1.0
		m.set_shader_parameter(&"ink_view", Vector4((view.position.x * side - INK_AREA.position.x) / INK_AREA.size.x, (view.position.y - INK_AREA.position.y) / INK_AREA.size.y,
			view.size.x * side / INK_AREA.size.x, view.size.y / INK_AREA.size.y))
	var face: Image = params.get("ink_face")
	if face != null:
		m.set_shader_parameter(&"has_face_ink", true)
		m.set_shader_parameter(&"face_ink", ImageTexture.create_from_image(face))
	for key: String in ["pigment", "marks", "scar_track", "healing", "garment"]:
		m.set_shader_parameter(key, params[key])
	var who: Dictionary = params.pessoa
	m.set_shader_parameter(&"photo_tone", who.tom)
	m.set_shader_parameter(&"hair_from", who.fio)
	m.set_shader_parameter(&"dye", who.tinta)
	m.set_shader_parameter(&"gray", float(who.grisalho))
	m.set_shader_parameter(&"cauli", float(params.lids.z))
	m.set_shader_parameter(&"seed", float(params.fuzz.w))
	m.set_shader_parameter(&"session", float(params.key_light.w))
	m.set_shader_parameter(&"side", px)
	return m


func _draw() -> void:
	if not _points.is_empty():
		RenderingServer.canvas_item_add_triangle_array(get_canvas_item(), _triangles, _points, _atlas, _uv)
