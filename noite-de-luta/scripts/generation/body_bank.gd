extends RefCounted
## Banco de corpos dos retratos (3.86): pessoas comuns e atletas de verdade no
## porte, do magrinho ao barrigudo, em vez de um físico só esticado. Cada corpo
## vem inteiro, com máscara de pele e roupa e as juntas medidas.
## A régua é a altura da cabeça, contada a partir do queixo.

const Bank := preload("res://scripts/generation/face_bank.gd")
const DIR := "res://data/retratos/"
# Escala da cabeça e margem de cima no quadro, medidas nas fotos oficiais:
# olhos a 0,36 do alto, queixo a 0,70, cabelo quase encostando na borda.
const FRAMING := Vector2(0.893, 0.019)
const SHADER := preload("res://assets/portrait/studio/corpo.gdshader")

static var _lock := Mutex.new()
static var _loaded := false
static var bodies: Array = []
static var belts: Array = []
## As folhas de corpo abertas por último, no tamanho das listas. Um punhado de corpos veste o elenco inteiro de um peso.
const KEEP := 4
static var _open := {}


static func ready() -> bool:
	if not _loaded:
		_lock.lock()
		if not _loaded:
			var text := FileAccess.get_file_as_string(DIR + "corpos.json")
			var data: Variant = JSON.parse_string(text) if not text.is_empty() else null
			if data is Dictionary:
				belts = data.get("cintos", [])
				bodies = data.corpos
			_loaded = true
		_lock.unlock()
	return not bodies.is_empty()


static func _tone(b: Dictionary) -> Vector3:
	return Vector3(b.cor[0], b.cor[1], b.cor[2])


## Escolhe a pessoa de porte mais próximo. Peso, massa muscular e gordura
## mandam; o tom de pele e a pose só desempatam. `pose` vazia aceita qualquer.
static func recipe(person: int, f: Dictionary, look: Dictionary, params: Dictionary, age: int) -> Dictionary:
	if not ready():
		return {}
	var fem := bool(f.fem)
	var kg := float(look.get("body_kg", 60.0 if fem else 79.0))
	if not look.has("body_kg") and look.has("wt"):
		kg = lerpf(52.0, 72.0, float(look.wt)) if fem else lerpf(58.0, 112.0, float(look.wt))
	var cm := float(look.get("body_h", 164.0 if fem else 178.0))
	var physique: Vector4 = params.physique
	var body := choose(person, fem, kg, cm, physique.y, physique.w, params.pigment, age)
	if not body.is_empty():
		# As medidas do editor moldam o corpo escolhido, sem trocar de pessoa.
		var dna: Dictionary = f.dna
		body.shoulders += 0.045 * float(dna.get("shoulders", 0.0)) + 0.025 * float(dna.get("delts", 0.0))
		body.waist += 0.045 * float(dna.get("waist", 0.0)) + 0.030 * float(dna.get("abdomen", 0.0))
		body.tall += 0.022 * float(dna.get("torso", 0.0))
		body.neck += 0.012 * float(dna.get("neck", 0.0)) + 0.008 * float(dna.get("neck_width", 0.0))
		if params.has("eye_focus"):
			# O ponto de implantação desce mais nos perfis longilíneos.
			# Ficha e corpo inteiro partilham a origem na mandíbula.
			var tall := clampf((cm - (160.0 if fem else 173.0)) / 18.0, 0.0, 1.0)
			body.rise -= (0.023 if fem else 0.011) + 0.012 * tall
			body.neck *= (0.964 if fem else 0.940) - 0.013 * tall
		body["neck_length"] = clampf(float(dna.get("neck", 0.0)), -1.0, 1.0)
		body["slope"] = 0.11 * float(dna.get("slope", 0.0))
		body["arms"] = 0.05 * float(dna.get("arms", 0.0)) + 0.04 * float(dna.get("biceps", 0.0))
	return body


static func choose(person: int, fem: bool, kg: float, cm: float, muscle: float, fat: float, pigment: Vector3, age: int) -> Dictionary:
	var bulk := kg / pow(cm / 100.0, 2.0)
	var goal := pigment.dot(Vector3(0.299, 0.587, 0.114))
	var choice := -1
	var best := INF
	for i in bodies.size():
		var b: Dictionary = bodies[i]
		if bool(b.fem) != fem:
			continue
		var tone := _tone(b).dot(Vector3(0.299, 0.587, 0.114))
		var own := float(b.kg) / pow((1.65 if fem else 1.78), 2.0)
		var score := absf(own - bulk) * 0.20 + absf(float(b.ms) - muscle) * 3.4 + absf(float(b.bf) - fat) * 7.5
		score += absf(tone - goal) * 2.2 + maxf(0.0, absf(tone - goal) - 0.2) * 8.0
		if b.id.contains("veterano"):
			score += 0.9 if age < 36 else -0.35
		# Preferência fixa de cada pessoa: dois atletas iguais no papel ainda
		# recebem corpos diferentes, e o mesmo atleta não troca à toa.
		score += float(hash([person, "corpo", b.id]) & 0xffff) / 65535.0 * 1.7
		if score < best:
			best = score
			choice = i
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([person, "corpo"])
	if choice < 0:
		return {}
	var out := {"id": choice, "mirror": rng.randf() < 0.5, "shoulders": 1.0 + rng.randf_range(-0.045, 0.045) + (muscle - float(bodies[choice].ms)) * 0.10,
		"waist": 1.0 + rng.randf_range(-0.03, 0.03) + clampf((fat - float(bodies[choice].bf)) * 0.45, -0.07, 0.07),
		"tall": 1.0 + rng.randf_range(-0.02, 0.02) + clampf((cm - (165.0 if fem else 178.0)) * 0.0016, -0.03, 0.03)}
	_proportion(out, bodies[choice], fem, kg, muscle, rng)
	return out


## Cabeça, pescoço e ombros na proporção medida em 411 fotos oficiais de homens
## e 149 de mulheres. A foto do corpo vem com a cabeça de outra pessoa e quase
## sempre com pescoço comprido: aqui o corpo cresce até a distância real entre
## os ombros, sobe até o trapézio ficar na altura certa e o pescoço engrossa.
static func _proportion(body: Dictionary, b: Dictionary, fem: bool, kg: float, muscle: float, rng: RandomNumberGenerator) -> void:
	var weight := clampf(inverse_lerp(50.0, 75.0, kg) if fem else inverse_lerp(57.0, 120.0, kg), 0.0, 1.0)
	var span := lerpf(1.06, 1.16, weight) if fem else lerpf(1.11, 1.32, weight)
	var own := absf(_joint(b, 0).x - _joint(b, 1).x)
	var scale := clampf(span / maxf(0.5, own), 0.98, 1.18) * rng.randf_range(0.985, 1.015)
	body["scale"] = scale
	# Meia largura do contorno 0,12 cabeça abaixo do queixo.
	var goal := (lerpf(0.290, 0.335, weight) if fem else lerpf(0.375, 0.465, weight)) + rng.randf_range(-0.022, 0.022)
	var line: Array = b.perfil
	# Corpo sem pescoço, com o ombro na altura do queixo: em vez de subir, desce.
	var at := -0.8 * maxf(0.0, float(line[0]) * scale - goal)
	for i in range(1, line.size()):
		var a := float(line[i - 1]) * scale
		var c := float(line[i]) * scale
		if a < goal and c >= goal:
			at = (i - 1 + clampf((goal - a) / maxf(0.001, c - a), 0.0, 1.0)) * 0.02 * scale
			break
	body["rise"] = clampf(at - 0.12, -0.11 if at < 0.0 else 0.0, 0.20)
	body["neck"] = (lerpf(0.184, 0.197, weight) if fem else lerpf(0.204, 0.226, weight)) + (muscle - 0.55) * 0.02 + rng.randf_range(-0.007, 0.007)


static func pages(body: Dictionary, px: int) -> Dictionary:
	if body.is_empty():
		return {}
	var b: Dictionary = bodies[body.id]
	if px > 256:
		return _sheets(b, Bank.tile)
	_lock.lock()
	var got: Dictionary = _open.get(body.id, {})
	_lock.unlock()
	if got.is_empty():
		got = _sheets(b, 512)
	_lock.lock()
	_open.erase(body.id)
	_open[body.id] = got
	while _open.size() > KEEP:
		_open.erase(_open.keys()[0])
	_lock.unlock()
	return got


static func _sheets(b: Dictionary, side: int) -> Dictionary:
	return {"body_map": Bank.image(b.folha, side, "corpos"), "bust_map": Bank.image(b.recorte, side, "corpos"), "body_parts": Bank.image(b.mascara, 0, "corpos")}


## Tatuagens no lugar certo deste corpo: as juntas dizem onde estão peito,
## ombro e antebraço em cada pose. `area` em alturas de cabeça.
## Quadro da folha de tinta do retrato, em alturas de cabeça a partir do queixo. Começa acima dele: o pescoço sobe por trás da
## mandíbula.
const INK_AREA := Rect2(-0.70, -0.16, 1.40, 0.84)

static func ink(params: Dictionary) -> Image:
	if params.body.is_empty():
		return null
	return raster(params.ink, params.body, INK_AREA, 512)


static func _joint(b: Dictionary, k: int) -> Vector2:
	return (Vector2(b.juntas[k][0], b.juntas[k][1]) - Vector2(b.queixo[0], b.queixo[1])) / float(b.un)


## Peça do catálogo na foto do corpo. Pescoço, tronco, braço e antebraço são cilindros vistos de frente: o desenho encolhe na
## curva e some atrás dela. Um centímetro de pele é 0,0325 da cabeça média.
const CM := 0.0325

static func _plate(image: Image, pc: Dictionary, dark: float, limb: Array, body: Vector4, flip: float, area: Rect2, k: float) -> bool:
	var art := InkPlate.image(InkPlate.plate_of(pc), 1)
	if art == null:
		return false
	var sx := float(pc.sx) * flip
	var s: Vector2 = limb[0]
	var e: Vector2 = limb[1]
	var wrist: Vector2 = limb[2]
	var mid := Vector2.ZERO
	var down := Vector2.DOWN
	var bend := body.z * 1.25
	var turn := 0.0
	match String(pc.z):
		"neck":
			mid = Vector2(0.0, 0.11)
			bend = body.w * 1.06
			turn = sx * 0.74
		"clav":
			mid = Vector2(0.0, body.x - 0.02)
			turn = sx * 0.42
		"pec":
			mid = Vector2(0.0, body.x + 0.25)
			turn = sx * 0.40
		"chest":
			mid = Vector2(0.0, body.x + 0.24)
		"sternum":
			mid = Vector2(0.0, body.x + 0.34)
		"belly":
			mid = Vector2(0.0, lerpf(body.x, body.y, 0.72))
			bend = body.z * 0.95
		"flank":
			mid = Vector2(0.0, lerpf(body.x, body.y, 0.60))
			bend = body.z * 0.90
			turn = sx * 1.02
		"delt", "sleeve":
			mid = s.lerp(e, 0.22 if pc.z == "delt" else 0.56)
			down = (e - s).normalized()
			bend = 0.175
			turn = sx * 0.66
		"forearm":
			mid = e.lerp(wrist, 0.46)
			down = (wrist - e).normalized()
			bend = 0.14
			turn = sx * 0.62
		_:
			return false
	var side := Vector2(down.y, -down.x)
	var size := InkPlate.size_cm(pc, art) * CM
	if InkPlate.wraps(pc):
		size = Vector2(TAU * bend, TAU * bend * art.get_height() / art.get_width() * float(pc.cm) / float(pc.own))
	var spin := float(pc.angle) * flip
	var step := Vector2(float(pc.x) * flip, float(pc.y)) * CM
	InkSkin.drape(image, art, InkPlate.ink_of(pc, dark, true), size * k, bool(pc.flip) != (flip < 0.0), func(v: Vector2) -> Vector3:
		var q := (v * size).rotated(spin) + step
		var angle := turn + q.x / bend
		var at := (mid + down * q.y + side * sin(angle) * bend - area.position) * k
		return Vector3(at.x, at.y, (1.27 - absf(angle)) * 3.2))
	return true


static func raster(face: Dictionary, body: Dictionary, area: Rect2, width: int) -> Image:
	var b: Dictionary = bodies[body.id]
	var flip := -1.0 if body.mirror else 1.0
	var dark := clampf(float(face.get("skin_i", 3.0)) / 9.0, 0.0, 1.0)
	var k := width / area.size.x
	var image: Image
	# Juntas por lado da imagem na folha original (0 esquerda, 1 direita).
	var arm := [[_joint(b, 1), _joint(b, 3), _joint(b, 5)], [_joint(b, 0), _joint(b, 2), _joint(b, 4)]]
	for pc: Dictionary in RigInk.for_face(face):
		var zone := String(pc.z)
		var sx := float(pc.get("sx", 1.0)) * flip
		var set: Array = arm[1 if sx > 0.0 else 0]
		var s: Vector2 = set[0]
		var e: Vector2 = set[1]
		var w: Vector2 = set[2]
		var hip := (_joint(b, 6).y + _joint(b, 7).y) * 0.5
		var chest: float = (arm[0][0].y + arm[1][0].y) * 0.5
		var wide := absf(s.x)
		if pc.has("cm"):
			if face.fem and zone in ["pec", "chest", "sternum"] or zone == "forearm" and b.pose == "costas":
				continue
			if image == null:
				image = Image.create(width, roundi(area.size.y * k), false, Image.FORMAT_RGBA8)
				image.fill(Color.WHITE)
			_plate(image, pc, dark, set, Vector4(chest, hip, wide, clampf(float(body.get("neck", 0.18)) / float(body.scale), 0.14, 0.24)), flip, area, k)
			continue
		var at := Vector2.ZERO
		var half := Vector2.ZERO
		var angle := 0.0
		match zone:
			"neck":
				at = Vector2(sx * 0.11, 0.15)
				half = Vector2(0.055, 0.075)
				if pc.m == "rosary":
					# O terço contorna a base do pescoço, não cabe de lado.
					at = Vector2(0.0, 0.24)
					half = Vector2(0.17, 0.13)
			"clav":
				at = Vector2(sx * wide * 0.50, chest - 0.03)
				half = Vector2(0.17, 0.05)
				angle = sx * 0.12
			"pec":
				at = Vector2(sx * wide * 0.47, chest + 0.27)
				half = Vector2(0.18, 0.17)
			"chest":
				at = Vector2(0.0, chest + 0.24)
				half = Vector2(wide * 0.78, 0.18 if pc.m in ["wings", "eagle", "pine_wings"] else 0.09)
			"sternum":
				at = Vector2(0.0, chest + 0.34)
				half = Vector2(0.10, 0.21)
			"belly":
				at = Vector2(0.0, lerpf(chest, hip, 0.70))
				half = Vector2(wide * 0.52, 0.20)
			"flank":
				at = Vector2(sx * wide * 0.62, lerpf(chest, hip, 0.62))
				half = Vector2(0.09, 0.20)
			"delt":
				at = s.lerp(e, 0.22) + Vector2(sx * 0.03, 0.0)
				half = Vector2(0.11, 0.17)
				angle = (e - s).angle() - PI * 0.5
			"sleeve":
				at = s.lerp(e, 0.52) + Vector2(sx * 0.02, 0.0)
				half = Vector2(0.125, s.distance_to(e) * 0.52)
				angle = (e - s).angle() - PI * 0.5
			"forearm":
				if b.pose == "costas":
					continue
				at = e.lerp(w, 0.48)
				half = Vector2(0.095, e.distance_to(w) * 0.44)
				angle = (w - e).angle() - PI * 0.5
			_:
				continue
		if face.fem and (zone in InkStudio.COVERED or zone in ["pec", "chest", "sternum"]):
			continue
		if not area.grow(maxf(half.x, half.y)).has_point(at):
			continue
		var prep := RigInk.prepare(RigInk.motif(pc), float(pc.get("fade", 0.2)), dark)
		if prep.is_empty():
			continue
		var size := Vector2(half.x / maxf(0.1, prep.hw), half.y) * clampf(float(pc.get("scale", 1.0)), 0.55, 1.15) * k
		var art := RigInk.bake(prep, maxf(size.y * 1.45, 13.0), zone)
		if art.is_empty():
			continue
		if image == null:
			image = Image.create(width, roundi(area.size.y * k), false, Image.FORMAT_RGBA8)
			image.fill(Color.WHITE)
		var points: PackedVector2Array = art.p
		var colors: PackedColorArray = art.m
		var origin := (at - area.position) * k
		for i in points.size():
			points[i] = origin + (points[i] * Vector2(size.x * flip, size.y)).rotated(angle)
		for i in range(2, points.size()):
			RigInk.paint_triangle(image, 0, points[i - 2], points[i - 1], points[i], colors[i - 2], colors[i - 1], colors[i], false)
	if image != null:
		image.convert(Image.FORMAT_RGB8)
		image.generate_mipmaps()
	return image


static func neck_of(body: Dictionary) -> float:
	var b: Dictionary = bodies[body.id]
	return (float(b.pescoco[3]) - float(b.pescoco[2])) * 0.5 / float(b.un) * float(body.scale)


## Meia largura do pescoço que o corpo desenha logo abaixo da mandíbula.
static func neck_half(params: Dictionary) -> float:
	if params.body.is_empty():
		return float(params.neck)
	var scale := float(params.body.scale)
	var girth := float(params.body.get("neck", params.neck)) / scale
	return clampf(girth, 0.135, 0.24) * lerpf(1.024, 0.970, float(bool(bodies[params.body.id].fem))) * scale


## Material de um corpo. `view` é o quadro em alturas de cabeça a partir do
## queixo e `neck` a meia largura do pescoço que a cabeça espera encontrar.
static func material(body: Dictionary, view: Rect2, neck: float, look: Dictionary, textures: Dictionary, ink_tex: Texture2D, ink_area: Rect2) -> ShaderMaterial:
	var b: Dictionary = bodies[body.id]
	var un := float(b.un)
	var scale := float(body.scale)
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter(&"body_map", textures.body_map)
	m.set_shader_parameter(&"bust_map", textures.bust_map)
	m.set_shader_parameter(&"parts_map", textures.body_parts)
	m.set_shader_parameter(&"view", Vector4(view.position.x, view.position.y, view.size.x, view.size.y) / scale)
	var axis := (float(b.pescoco[2]) + float(b.pescoco[3])) * 0.5
	m.set_shader_parameter(&"frame", Vector4(axis, b.queixo[1], un, -1.0 if body.mirror else 1.0))
	m.set_shader_parameter(&"sheet", Vector2(b.tam[0], b.tam[1]))
	m.set_shader_parameter(&"bust_box", Vector4(b.busto[0], b.busto[1], b.busto[2] - b.busto[0], b.busto[3] - b.busto[1]))
	var top := (float(b.pescoco[1]) - float(b.pescoco[0])) * 0.5 / un
	var girth := float(body.get("neck", neck)) / scale
	var shoulder := (_joint(b, 0).y + _joint(b, 1).y) * 0.5
	m.set_shader_parameter(&"build", Vector4(clampf(girth / maxf(0.05, top), 0.74, 1.45), body.shoulders, body.waist, body.tall))
	if look.has("jaw"):
		var jaw: Vector2 = look.jaw / scale
		var off := ((float(b.pescoco[0]) + float(b.pescoco[1])) * 0.5 - axis) / un * (-1.0 if body.mirror else 1.0)
		m.set_shader_parameter(&"jaw", Vector4(jaw.x, jaw.y, off, top))
		var light: Vector4 = look.key_light
		var build: Vector4 = look.physique
		var definition := clampf(0.53 + 0.35 * build.y + 0.18 * build.z - 1.9 * build.w, 0.0, 1.0)
		m.set_shader_parameter(&"cervical", Vector4(definition, float(bool(b.fem)), body.get("neck_length", 0.0), light.x))
		var pose: Vector2 = look.get("pose", Vector2.ZERO)
		m.set_shader_parameter(&"head_turn", pose)
		m.set_shader_parameter(&"session", light.w)
		m.set_shader_parameter(&"jaw_left", look.jaw_left / Vector3(scale, scale, 1.0))
		m.set_shader_parameter(&"jaw_right", look.jaw_right / Vector3(scale, scale, 1.0))
	m.set_shader_parameter(&"unit", scale)
	m.set_shader_parameter(&"rise", float(body.get("rise", 0.0)) / scale)
	m.set_shader_parameter(&"drop", Vector2(body.get("slope", 0.0), body.get("arms", 0.0)))
	m.set_shader_parameter(&"levels", Vector4(shoulder, (float(b.cos) - float(b.queixo[1])) / un, absf(_joint(b, 0).x), _joint(b, 2).y))
	m.set_shader_parameter(&"tint", _tone(b))
	m.set_shader_parameter(&"pigment", look.pigment)
	m.set_shader_parameter(&"cloth_level", Vector2(b.panos[0], b.panos[1]))
	m.set_shader_parameter(&"garment", look.garment)
	m.set_shader_parameter(&"trim", look.trim)
	m.set_shader_parameter(&"finish", Vector4(0.0, 1.0, 0.0, look.get("light", 1.0)))
	m.set_shader_parameter(&"has_ink", ink_tex != null)
	if ink_tex != null:
		m.set_shader_parameter(&"ink_map", ink_tex)
		m.set_shader_parameter(&"ink_box", Vector4(ink_area.position.x, ink_area.position.y, ink_area.size.x, ink_area.size.y))
	return m


## Quadro do retrato quadrado (StudioPortrait.FRAMING), com origem no queixo.
static func portrait_area(chin: Vector2) -> Rect2:
	return Rect2(Vector2(0.5 - 0.5 / FRAMING.x, -FRAMING.y / FRAMING.x) - chin, Vector2.ONE / FRAMING.x)


static func draw_at(px: int, params: Dictionary, _pages: Dictionary, textures: Dictionary) -> Control:
	if params.body.is_empty() or not textures.has("body_map"):
		return null
	var view := ColorRect.new()
	view.size = Vector2(px, px)
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mask: Image = params.get("ink_mask")
	var ink_tex: Texture2D = ImageTexture.create_from_image(mask) if mask != null else null
	view.material = material(params.body, portrait_area(params.chin), params.neck, params, textures, ink_tex, Rect2(-0.70, -0.02, 1.40, 0.70))
	return view
