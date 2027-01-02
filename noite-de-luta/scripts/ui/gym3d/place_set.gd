extends Node3D
## Oficina dos lugares por onde o atleta anda. Cada lugar descreve paredes, aparelhos e lâmpadas em METROS; aqui isso
## vira poucos lotes de desenho, com a luz e a sombra de contato assadas na montagem. Nada disso mexe no mundo.
const M := ArenaBowl.METER
enum { PAINT, RUBBER, MAT, WOOD, BRICK, CONCRETE, METAL, LEATHER, GLOW, CLOTH, WALL, SHEET_ROOF, VINYL, TILE, COURT }
const SURFACE := preload("res://scripts/ui/gym3d/place_surface.gdshader")

## Largura (X), altura e profundidade (Z) do salão, com o meio do piso na origem.
var size := Vector3(16, 4.6, 12)
var level := 1
## Lâmpadas: {"p": Vector3, "c": Color, "e": força, "r": alcance, "cone": abertura do refletor apontado para o piso, em
## radianos (0 = ilumina para todo lado)}
var lamps: Array[Dictionary] = []
## Volumes que seguram a pessoa no lugar: {"c": Vector2, "h": Vector2} ou {"c": Vector2, "r": raio}. Em metros.
var solids: Array[Dictionary] = []
## Onde dá para fazer alguma coisa: {"id","name","at": Vector2,"face": rumo,"r": raio,"mark": Vector2 do aparelho}
var spots: Array[Dictionary] = []
## Grades e ringues em volta de um centro: x e z do meio e o raio.
var fences: Array[Vector3] = []
## Tudo que escurece o piso e a parede perto: [centro, meia medida].
var shades: Array[Array] = []
## Objetos com nó próprio (saco, corda, manopla): nome -> Node3D.
var props := {}
var tone := Color(1.0, 0.95, 0.88)
var ambience := Color(0.30, 0.32, 0.36)
var _boxes: Array = [[], [], []]
var _tubes: Array = [[], [], []]
var _balls: Array = [[], [], []]
var _sheets: Array[Dictionary] = []


# --- Peças -----------------------------------------------------------------------------------

func box(at: Vector3, span: Vector3, tint: Color, mat := PAINT, turn := 0.0, roll := 0.0) -> void:
	var b := Basis(Vector3.UP, turn) * Basis(Vector3.BACK, roll)
	_boxes[0].append(Transform3D(b.scaled_local(span * M), at * M))
	_boxes[1].append(tint)
	_boxes[2].append(mat)


func tube(a: Vector3, b: Vector3, r: float, tint: Color, mat := METAL) -> void:
	var pose := ArenaSet.aim_beam(a * M, b * M)
	pose.basis = pose.basis.scaled_local(Vector3(r * M, 1.0, r * M))
	_tubes[0].append(pose)
	_tubes[1].append(tint)
	_tubes[2].append(mat)


func ball(at: Vector3, span: Vector3, tint: Color, mat := LEATHER) -> void:
	_balls[0].append(Transform3D(Basis.IDENTITY.scaled_local(span * M), at * M))
	_balls[1].append(tint)
	_balls[2].append(mat)


## Caixa que também ocupa lugar: faz sombra no piso e a pessoa não atravessa.
func block(at: Vector3, span: Vector3, tint: Color, mat := PAINT, turn := 0.0) -> void:
	box(at, span, tint, mat, turn)
	shade(at, span, turn)
	wall(Vector2(at.x, at.z), Vector2(span.x, span.z) * 0.5, turn, at.y + span.y * 0.5)


func shade(at: Vector3, span: Vector3, turn := 0.0) -> void:
	var c := absf(cos(turn))
	var s := absf(sin(turn))
	shades.append([at, Vector3((span.x * c + span.z * s) * 0.5, span.y * 0.5, (span.x * s + span.z * c) * 0.5)])


## `top`: altura do volume. A câmera passa por cima do que é baixo.
func wall(c: Vector2, h: Vector2, turn := 0.0, top := 9.0) -> void:
	solids.append({"c": c, "h": h, "t": turn, "y": top})


func post(c: Vector2, r: float) -> void:
	solids.append({"c": c, "r": r})


func spot(id: String, name: String, at: Vector2, mark: Vector2, r := 1.1) -> void:
	spots.append({"id": id, "name": name, "at": at, "mark": mark, "face": (mark - at).angle() if mark != at else 0.0, "r": r})


func lamp(p: Vector3, c := Color(1.0, 0.95, 0.88), e := 1.0, r := 6.0, cone := 0.0) -> void:
	lamps.append({"p": p, "c": c, "e": e, "r": r, "cone": cone})


## Plano grande (piso, parede, teto): `a` e `b` são os lados, em metros, a partir de `from`.
func plane(from: Vector3, a: Vector3, b: Vector3, tint: Color, mat: int, second := Color(0.4, 0.4, 0.4), cell := 0.5) -> void:
	_sheets.append({"o": from, "a": a, "b": b, "tint": tint, "mat": mat, "second": second, "cell": cell})


## Papel contínuo: o perfil `line` (metros, do alto da parede para a frente do piso) esticado para o lado em `across`. A luz corre
## macia na curva, sem a emenda das chapas.
func sweep(line: PackedVector3Array, across: Vector3, tint: Color, mat: int, cell := 0.35) -> void:
	var nx := maxi(1, ceili(across.length() / (cell * (1.6 if level == 0 else 1.0))))
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var index := PackedInt32Array()
	for y in line.size():
		var along := (line[mini(y + 1, line.size() - 1)] - line[maxi(y - 1, 0)]).normalized()
		var n := along.cross(across.normalized()).normalized()
		for x in nx + 1:
			var p := line[y] + across * (float(x) / nx)
			points.append(p * M)
			normals.append(n)
			var c := light_at(p, n) * 0.5
			colors.append(Color(c.r, c.g, c.b, 1.0))
	for y in line.size() - 1:
		for x in nx:
			var i := y * (nx + 1) + x
			index.append_array([i, i + 1, i + nx + 1, i + 1, i + nx + 2, i + nx + 1])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = index
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var coat := surface_material(true)
	coat.set_shader_parameter("kind", mat)
	coat.set_shader_parameter("tint", tint)
	coat.set_shader_parameter("second", tint)
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = coat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)


## Letreiro na parede. `turn` gira em torno do eixo vertical (0 = de frente para +Z).
func words(at: Vector3, text: String, tall: float, tint: Color, turn := 0.0, glow := false, font: Font = null) -> Label3D:
	var s := Label3D.new()
	s.font = font if font != null else UfcTv.heavy()
	s.font_size = 96
	s.pixel_size = tall * M / 96.0
	s.outline_size = 0
	s.modulate = tint if glow else tint * Color(0.82, 0.82, 0.84)
	s.text = text
	s.position = at * M
	s.rotation.y = turn
	s.alpha_cut = Label3D.ALPHA_CUT_DISABLED
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	s.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	add_child(s)
	return s


## Foto, cartaz ou escudo: quadro com textura, iluminado como o resto.
func picture(at: Vector3, span: Vector2, tex: Texture2D, turn := 0.0, tint := Color(0.92, 0.92, 0.92), cut := false) -> MeshInstance3D:
	var quad := QuadMesh.new()
	quad.size = span * M
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.albedo_color = tint
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if cut:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var n := MeshInstance3D.new()
	n.mesh = quad
	n.material_override = mat
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.position = at * M
	n.rotation.y = turn
	add_child(n)
	return n


## Recorte de uma prancha (bandeira, arte de cartaz). `part` em fração da imagem.
func slice(at: Vector3, span: Vector2, tex: Texture2D, part: Rect2, turn := 0.0, tint := Color(0.86, 0.86, 0.86)) -> MeshInstance3D:
	var n := picture(at, span, tex, turn, tint)
	var mat: StandardMaterial3D = n.material_override
	mat.uv1_offset = Vector3(part.position.x, part.position.y, 0)
	mat.uv1_scale = Vector3(part.size.x, part.size.y, 1)
	return n


## Clarão em volta da lâmpada ou da janela.
func halo(at: Vector3, span: Vector2, tint: Color, turn := 0.0) -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.albedo_texture = FightView3D._halo()
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var quad := QuadMesh.new()
	quad.size = span * M
	var n := MeshInstance3D.new()
	n.mesh = quad
	n.material_override = mat
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.position = at * M
	n.rotation.y = turn
	add_child(n)


## Facho de sol entrando pela janela.
func shaft(from: Vector3, to: Vector3, tint: Color, near := 0.4, far := 1.2, power := 0.30) -> void:
	if not AppSettings.cinema:
		return
	var spread := Vector2(near, far) * M
	var mat := ArenaSet.beam_material(tint, spread, level >= 2)
	mat.set_shader_parameter(&"power", power if level >= 2 else power * 0.35)
	var n := MeshInstance3D.new()
	n.mesh = ArenaSet.beam_mesh(spread, level >= 2)
	n.material_override = mat
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(n)
	n.transform = ArenaSet.aim_beam(from * M, to * M)


# --- Luz assada ------------------------------------------------------------------------------

## Luz que chega num ponto, olhando para `n`. Lâmpada com queda suave e sombra de contato dos volumes perto.
func light_at(p: Vector3, n: Vector3) -> Color:
	var sum := ambience * (0.72 + 0.28 * n.y)
	for l: Dictionary in lamps:
		var d: Vector3 = (l.p as Vector3) - p
		var far := d.length()
		var reach := float(l.r)
		if far > reach * 2.2:
			continue
		var fall := 1.0 / (1.0 + pow(far / reach * 1.9, 2.0))
		var way := d / maxf(far, 0.001)
		var face := maxf(0.0, n.dot(way) * 0.82 + 0.18)
		var cone := float(l.get("cone", 0.0))
		if cone > 0.0:
			fall *= smoothstep(cos(cone), cos(cone * 0.62), way.y)
		sum += (l.c as Color) * (float(l.e) * fall * face)
	return sum


func _cover(p: Vector3, n: Vector3) -> float:
	var open := 1.0
	for s: Array in shades:
		var c: Vector3 = s[0]
		var h: Vector3 = s[1]
		var d := (p - c).abs() - h
		var gap := Vector3(maxf(0.0, d.x), maxf(0.0, d.y), maxf(0.0, d.z)).length()
		var reach := 0.16 + 0.42 * minf(1.1, h.y)
		if gap < reach:
			# Só escurece quem olha para o volume: a parede de costas para ele não recebe nada.
			var toward := maxf(0.25, n.dot((c - p).normalized()) + 0.45)
			open *= 1.0 - 0.62 * pow(1.0 - gap / reach, 1.6) * minf(1.0, toward)
	return open


## Cantos do salão: onde parede, piso e teto se encontram chega menos luz.
func _corner(p: Vector3, n: Vector3) -> float:
	var half := size * 0.5
	var k := 1.0
	for gap: float in [half.x - absf(p.x) if absf(n.x) < 0.5 else 9.0, half.z - absf(p.z) if absf(n.z) < 0.5 else 9.0, p.y if absf(n.y) < 0.5 else 9.0, size.y - p.y if absf(n.y) < 0.5 else 9.0]:
		k *= 1.0 - 0.40 * exp(-maxf(0.0, gap) * 2.6)
	return k


# --- Montagem --------------------------------------------------------------------------------

func flush() -> void:
	for s: Dictionary in _sheets:
		_sheet(s)
	_sheets.clear()
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = 1.0
	cylinder.bottom_radius = 1.0
	cylinder.height = 1.0
	cylinder.rings = 0
	cylinder.radial_segments = 12 if level == 0 else 18
	var orb := SphereMesh.new()
	orb.radius = 0.5
	orb.height = 1.0
	orb.radial_segments = 18
	orb.rings = 9
	_batch(_boxes, BoxMesh.new(), true)
	_batch(_tubes, cylinder, false)
	_batch(_balls, orb, false)
	_boxes = [[], [], []]
	_tubes = [[], [], []]
	_balls = [[], [], []]


func surface_material(sheet: bool) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SURFACE
	m.set_shader_parameter("sheet", sheet)
	m.set_shader_parameter("unit", M)
	m.set_shader_parameter("fine", 0.0 if level == 0 else 1.0)
	return m


func _batch(lot: Array, mesh: Mesh, bevel: bool) -> void:
	var poses: Array = lot[0]
	if poses.is_empty():
		return
	# Em lotes por região: o que está atrás da câmera não é desenhado.
	var groups := {}
	for i in poses.size():
		var o: Vector3 = (poses[i] as Transform3D).origin / M
		var key := Vector2i(floori(o.x / 6.0), floori(o.z / 6.0))
		if not groups.has(key):
			groups[key] = []
		groups[key].append(i)
	var coat := surface_material(false)
	if not bevel:
		coat.set_shader_parameter("fine", 0.0)
	for key: Vector2i in groups:
		var ids: Array = groups[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.use_custom_data = true
		mm.mesh = mesh
		mm.instance_count = ids.size()
		for n in ids.size():
			var i: int = ids[n]
			var t: Transform3D = poses[i]
			var mat := int(lot[2][i])
			mm.set_instance_transform(n, t)
			mm.set_instance_color(n, lot[1][i])
			var at := t.origin / M
			# A peça recebe a luz de cima e de frente, na altura em que está.
			var lit := light_at(at, Vector3(0, 0.8, 0.6).normalized()) * _cover_piece(at)
			mm.set_instance_custom_data(n, Color(lit.r * 0.5, lit.g * 0.5, lit.b * 0.5, float(mat)))
		var node := MultiMeshInstance3D.new()
		node.multimesh = mm
		node.material_override = coat
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if level >= 2 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)


func _cover_piece(at: Vector3) -> float:
	return lerpf(0.72, 1.0, smoothstep(0.0, 1.1, at.y))


func _sheet(s: Dictionary) -> void:
	var a: Vector3 = s.a
	var b: Vector3 = s.b
	var n := b.cross(a).normalized()
	var cell := float(s.cell) * (1.6 if level == 0 else 1.0)
	var nx := maxi(1, ceili(a.length() / cell))
	var ny := maxi(1, ceili(b.length() / cell))
	var points := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var index := PackedInt32Array()
	for y in ny + 1:
		for x in nx + 1:
			var p: Vector3 = (s.o as Vector3) + a * (float(x) / nx) + b * (float(y) / ny)
			points.append(p * M)
			normals.append(n)
			var c := light_at(p, n) * (_cover(p, n) * _corner(p, n)) * 0.5
			colors.append(Color(c.r, c.g, c.b, 1.0))
	for y in ny:
		for x in nx:
			var i := y * (nx + 1) + x
			index.append_array([i, i + 1, i + nx + 1, i + 1, i + nx + 2, i + nx + 1])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = index
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var coat := surface_material(true)
	coat.set_shader_parameter("kind", int(s.mat))
	coat.set_shader_parameter("tint", s.tint)
	coat.set_shader_parameter("second", s.second)
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = coat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)


# --- Por onde se anda ------------------------------------------------------------------------

## Empurra a pessoa para fora das paredes e dos aparelhos. Tudo em metros.
func keep_out(p: Vector2, r: float, others: Array = []) -> Vector2:
	var half := Vector2(size.x, size.z) * 0.5 - Vector2(r, r)
	p = p.clamp(-half, half)
	for turn in 2:
		for s: Dictionary in solids:
			p = _push(p, r, s)
		for o: Dictionary in others:
			p = _push(p, r, o)
	return p.clamp(-half, half)


static func _push(p: Vector2, r: float, s: Dictionary) -> Vector2:
	if s.has("r"):
		var d: Vector2 = p - (s.c as Vector2)
		var least := r + float(s.r)
		if d.length_squared() < least * least:
			return (s.c as Vector2) + (d.normalized() if d.length() > 0.001 else Vector2.RIGHT) * least
		return p
	var turn := float(s.get("t", 0.0))
	# A rotação do cenário em Y leva +X para -Z: no piso (x, z) o ângulo troca de sinal.
	var q := (p - (s.c as Vector2)).rotated(turn)
	var h: Vector2 = s.h
	var near := q.clamp(-h, h)
	var gap := q - near
	if gap.length_squared() >= r * r:
		return p
	if gap.length_squared() > 0.000001:
		q = near + gap.normalized() * r
	else:
		var side := h - q.abs()
		if side.x < side.y:
			q.x = signf(q.x if q.x != 0.0 else 1.0) * (h.x + r)
		else:
			q.y = signf(q.y if q.y != 0.0 else 1.0) * (h.y + r)
	return (s.c as Vector2) + q.rotated(-turn)


## Primeiro aparelho alto entre o alvo e a câmera: fração do caminho em que ele começa (1 quando está livre).
func clear_line(from: Vector3, to: Vector3) -> float:
	var a := Vector2(from.x, from.z)
	var b := Vector2(to.x, to.z)
	var free := 1.0
	for s: Dictionary in solids:
		if not s.has("h"):
			continue
		var turn := float(s.get("t", 0.0))
		var p := (a - (s.c as Vector2)).rotated(turn)
		var d := (b - a).rotated(turn)
		var h: Vector2 = s.h
		var enter := 0.0
		var out := 1.0
		for axis in 2:
			if absf(d[axis]) < 0.0001:
				if absf(p[axis]) > h[axis]:
					out = -1.0
				continue
			var t1 := (-h[axis] - p[axis]) / d[axis]
			var t2 := (h[axis] - p[axis]) / d[axis]
			enter = maxf(enter, minf(t1, t2))
			out = minf(out, maxf(t1, t2))
		if out <= enter or enter <= 0.0 or enter >= free:
			continue
		if lerpf(from.y, to.y, enter) < float(s.get("y", 9.0)) + 0.12:
			free = enter
	# Grade e cordas: de fora, não se filma através delas.
	for g: Vector3 in fences:
		var c := Vector2(g.x, g.y)
		if a.distance_to(c) <= g.z or b.distance_to(a) < 0.01:
			continue
		var hit := Geometry2D.segment_intersects_circle(a, b, c, g.z)
		if hit >= 0.0:
			free = minf(free, hit)
	return free


## Até onde a câmera pode ir do alvo sem entrar na parede.
func camera_room(from: Vector3, to: Vector3) -> Vector3:
	# Porta, armário e quadro ficam rentes à parede: a lente para um palmo antes.
	var half := size * 0.5 - Vector3(0.30, 0.0, 0.30)
	var d := to - from
	var k := 1.0
	for axis: int in [0, 2]:
		if absf(d[axis]) > 0.0001:
			var limit := half[axis] * signf(d[axis])
			var t := (limit - from[axis]) / d[axis]
			if t >= 0.0:
				k = minf(k, t)
	if d.y > 0.0001:
		k = minf(k, (size.y - 0.2 - from.y) / d.y)
	return from + d * clampf(k, 0.08, 1.0)
