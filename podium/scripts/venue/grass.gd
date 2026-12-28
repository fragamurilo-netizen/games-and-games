class_name Grass
extends RefCounted
## Grama 3D em cascas (assets/shaders/grama3d.gdshader). Stage.ground e Stage.patch avisam aqui cada piso criado:
## os de grama ganham as camadas de lâminas, e os pisos que ficam por cima (terra, areia, quadra, outro gramado mais
## alto, arquibancadas) viram uma máscara para a grama de baixo não furar o que está em cima.
## Altura em `over`: {"alt": metros} (0 desliga). Sem `alt`, só o piso "grama" na altura do campo ganha lâminas.
## Outras chaves de `over` para gramado: "cel" (tamanho da touceira), "corte" (0 faixas, 1 xadrez, 2 liso),
## "gasto" (lista de Vector4 x, z, raio x, raio z com as áreas gastas).

const Turf := preload("res://scripts/venue/turf_close.gd")
const MOWING := ["Por partida", "Transversal", "Xadrez", "Diagonal", "Losangos", "Longitudinal", "Natural"]
static var mowing := 0

# Padrão, eixo, escala do corte, altura em mm, arrasto e restituição.
const PITCHES := [
	[0, Vector2(0,1), 1.00, 28, 0.42, 1.00, "#46602f","#546f38"],
	[1, Vector2(0,1), 1.12, 25, 0.39, 1.03, "#345c32","#4b753e"],
	[0, Vector2(0.7071,0.7071), 1.20, 23, 0.365, 1.05, "#356331","#4b793d"],
	[1, Vector2(0.7071,0.7071), 1.10, 27, 0.41, 1.01, "#335c35","#4d723d"],
	[0, Vector2(1,0), 0.91, 30, 0.45, 0.97, "#486432","#57733e"],
	[2, Vector2(1,0), 1.00, 34, 0.49, 0.93, "#475c29","#4b6f37"],
]


static func pitch(seed_id: int) -> Array:
	return PITCHES[posmod(seed_id,PITCHES.size()) if mowing == 0 else clampi(mowing-1,0,PITCHES.size()-1)]


static func cut_options(seed_id: int, over: Dictionary) -> Dictionary:
	var v := pitch(seed_id)
	var o := over.duplicate()
	o.merge({"corte":v[0],"dir":v[1],"scale":v[2],"alt":v[3]*0.001,"col":Color(v[6]),"col2":Color(v[7])})
	return o


const LAWN := 0.028                # altura do gramado de jogo
const KEYS := ["kind", "col", "col2", "scale", "dir", "corte", "alt", "cel", "gasto", "gasto_n", "furo", "field_noise"]

static var _shader: Shader
static var _noise: ImageTexture
static var floors: Array = []      # {mi, poly, y, box, sh (material das cascas ou null), n}
static var _asked := false


static func shader() -> Shader:
	if _shader == null:
		_shader = load("res://assets/shaders/grama3d.gdshader")
	return _shader


## Uma tabela R8 compartilhada pelos três níveis de relva. Cada consulta
## bilinear substitui os quatro sorteios dos cantos da célula no fragmento.
static func field_noise() -> ImageTexture:
	if _noise == null:
		var generator := RandomNumberGenerator.new()
		generator.seed = 305081
		var bytes := PackedByteArray()
		bytes.resize(256 * 256)
		for i in range(0, bytes.size(), 4):
			bytes.encode_u32(i, generator.randi())
		var img := Image.create_from_data(256, 256, false, Image.FORMAT_R8, bytes)
		img.generate_mipmaps()
		_noise = ImageTexture.create_from_image(img)
	return _noise


static func on() -> bool:
	return Stage.quality >= 1 and Sport.draw_anim


## Ajusta as chaves de gramado em `over` antes de virar material (lista de áreas gastas e padrão de altura).
static func prep(kind: String, y: float, over: Dictionary) -> Dictionary:
	var id: int = Stage.FLOORS[kind][0]
	if id != 2 and id != 9:
		return over
	var o := over.duplicate()
	if o.has("gasto"):
		var g: Array = o["gasto"]
		var arr := PackedVector4Array()
		for i in 6:
			arr.append(g[i] if i < g.size() else Vector4(0, 0, 1, 1))
		o["gasto"] = arr
		o["gasto_n"] = mini(g.size(), 6)
	if not o.has("alt"):
		o["alt"] = LAWN if id == 2 and y > -0.03 else 0.0
	if not o.has("cel"):
		o["cel"] = clampf(float(o["alt"]) * 0.55, 0.014, 0.05)
	if not on():
		o["alt"] = 0.0
	return o


## Registra um piso (qualquer tipo) e, se for grama com altura, cria as cascas.
static func add(mi: MeshInstance3D, poly: PackedVector2Array, y: float) -> void:
	_prune()
	var e := {"mi": mi, "poly": poly, "y": y, "box": _bounds(poly), "sh": null, "n": -1}
	floors.append(e)
	var m := mi.material_override as ShaderMaterial
	if m == null or not on():
		return
	var a: Variant = m.get_shader_parameter("alt")
	if a == null or float(a) <= 0.0:
		return
	e["sh"] = shells(mi, m)
	# A malha de perto acompanha somente os gramados planos. Nos
	# contornos de terra, nas encostas e nos greens ficam as cascas.
	if Gfx.at(Gfx.ALTA) and Stage.quality >= 2 and mi.mesh is PlaneMesh and m.get_shader_parameter("kind") == 2:
		var turf := Turf.new()
		turf.setup((mi.mesh as PlaneMesh).size, e.sh, KEYS)
		mi.add_child(turf)
		e["turf"] = turf
		var lights := mi.get_parent().get_node_or_null("Luzes") as Lights
		if lights != null and is_zero_approx(y) and mi.position.is_zero_approx():
			lights.turf = turf
	_ask()


## Área onde a grama não cresce (arquibancada, piso feito sem Stage.ground). O nó só serve para saber a cena.
static func cut(node: Node3D, poly: PackedVector2Array, y := 50.0) -> void:
	_prune()
	floors.append({"mi": node, "poly": poly, "y": y, "box": _bounds(poly), "sh": null, "n": -1})
	_ask()


## Cascas de lâminas sobre a malha de um piso de grama. Serve também para malhas próprias (estrada, trilha).
static func shells(mi: MeshInstance3D, base: ShaderMaterial, extra: Dictionary = {}) -> ShaderMaterial:
	var sm := ShaderMaterial.new()
	sm.shader = shader()
	for k: String in KEYS:
		var v: Variant = base.get_shader_parameter(k)
		if v != null:
			sm.set_shader_parameter(k, v)
	for k: String in extra:
		sm.set_shader_parameter(k, extra[k])
	var alt := float(sm.get_shader_parameter("alt"))
	var n := clampi(int(alt / 0.011) + 4, 5, 14)
	if Stage.quality < 2:
		n = maxi(4, int(n * 0.6))
		sm.set_shader_parameter("longe", 0.0)
	sm.set_shader_parameter("camadas", float(n))
	sm.set_shader_parameter("flat_patch", mi.mesh is PlaneMesh and (mi.mesh as PlaneMesh).orientation == PlaneMesh.FACE_Y)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mi.mesh
	mm.instance_count = n
	for i in n:
		mm.set_instance_transform(i, Transform3D.IDENTITY)
	var s := MultiMeshInstance3D.new()
	s.multimesh = mm
	s.material_override = sm
	s.extra_cull_margin = alt + absf(float(extra.get("base_dy", 0.0)))
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.add_child(s)
	return sm


## Linhas pintadas: se a linha cai num gramado com lâminas, a tinta sobe junto com a grama.
static func paint(line: MeshInstance3D, parent: Node, pt: Vector2, y: float, color: Color) -> void:
	if not on():
		return
	var best: Dictionary = {}
	for e: Dictionary in floors:
		if not is_instance_valid(e["mi"]) or (e["mi"] as Node).get_parent() != parent:
			continue
		if float(e["y"]) > y + 0.001 or not (e["box"] as Rect2).has_point(pt) or not Geometry2D.is_point_in_polygon(pt, e["poly"]):
			continue
		if best.is_empty() or float(e["y"]) > float(best["y"]):
			best = e
	if best.is_empty() or best["sh"] == null:
		return
	shells(line, best["sh"], {"tinta": Color(color.r, color.g, color.b, 1.0), "base_dy": float(best["y"]) - y})


static func _bounds(poly: PackedVector2Array) -> Rect2:
	var r := Rect2(poly[0], Vector2.ZERO)
	for p: Vector2 in poly:
		r = r.expand(p)
	return r


static func _prune() -> void:
	var keep: Array = []
	for e: Dictionary in floors:
		if is_instance_valid(e["mi"]) and not (e["mi"] as Node).is_queued_for_deletion():
			keep.append(e)
	floors = keep


static func _ask() -> void:
	if not _asked:
		_asked = true
		Grass._bake.call_deferred()


static func _scene(nd: Node) -> Node:
	var p := nd
	while p.get_parent() != null and not (p is Sport):
		p = p.get_parent()
	return p


## Máscaras: para cada gramado com lâminas, apaga a grama debaixo dos pisos mais altos da mesma cena.
static func _bake() -> void:
	_asked = false
	_prune()
	for e: Dictionary in floors:
		if e["sh"] == null:
			continue
		var sc := _scene(e["mi"])
		var box: Rect2 = e["box"]
		var cuts: Array = []
		var area := Rect2()
		for f: Dictionary in floors:
			if is_same(f, e) or float(f["y"]) <= float(e["y"]) or not (f["box"] as Rect2).intersects(box) or _scene(f["mi"]) != sc:
				continue
			cuts.append(f)
			var fb: Rect2 = (f["box"] as Rect2).grow(1.5).intersection(box)
			area = fb if cuts.size() == 1 else area.merge(fb)
		if cuts.size() == int(e["n"]):
			continue
		e["n"] = cuts.size()
		var sm: ShaderMaterial = e["sh"]
		if cuts.is_empty() or area.size.x <= 0.0 or area.size.y <= 0.0:
			sm.set_shader_parameter("masc_r", Vector4.ZERO)
			if e.has("turf"):
				e.turf.mask(Vector4.ZERO, null)
			continue
		var cap := 1024.0 if Stage.quality < 2 else 1536.0
		var res := maxf(0.06, maxf(area.size.x, area.size.y) / cap)
		var W := int(ceilf(area.size.x / res)) + 2
		var H := int(ceilf(area.size.y / res)) + 2
		var org := area.position - Vector2(res, res)
		var img := Image.create(W, H, false, Image.FORMAT_R8)
		img.fill(Color.WHITE)
		for f: Dictionary in cuts:
			_fill(img, f["poly"], org, res)
		var tex := ImageTexture.create_from_image(img)
		var region := Vector4(org.x, org.y, 1.0 / (W * res), 1.0 / (H * res))
		sm.set_shader_parameter("mascara", tex)
		sm.set_shader_parameter("masc_r", region)
		if e.has("turf"):
			e.turf.mask(region, tex, cuts)


static func _fill(img: Image, poly: PackedVector2Array, org: Vector2, res: float) -> void:
	var W := img.get_width()
	var H := img.get_height()
	var b := _bounds(poly)
	var n := poly.size()
	var r0 := maxi(0, int(floorf((b.position.y - org.y) / res)))
	var r1 := mini(H - 1, int(ceilf((b.end.y - org.y) / res)))
	for r in range(r0, r1 + 1):
		var z := org.y + (r + 0.5) * res
		var xs := PackedFloat32Array()
		for i in n:
			var a := poly[i]
			var c := poly[(i + 1) % n]
			if (a.y <= z) != (c.y <= z):
				xs.append(a.x + (z - a.y) * (c.x - a.x) / (c.y - a.y))
		xs.sort()
		for k in range(0, xs.size() - 1, 2):
			var c0 := maxi(0, int(floorf((xs[k] - org.x) / res)))
			var c1 := mini(W, int(ceilf((xs[k + 1] - org.x) / res)))
			if c1 > c0:
				img.fill_rect(Rect2i(c0, r, c1 - c0, 1), Color.BLACK)
