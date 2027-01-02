extends RefCounted
## Pintura da lona numa malha só: o anel, as placas coladas nele, os patrocinadores com a cor de cada um e a placa do
## centro. As letras são contorno de fonte (`TextMesh`), nítidas a qualquer distância, e tudo sai num desenho só.
##
## As medidas e as cores vêm de quadros de transmissão: lona azul-clara quase lisa, anel escuro a 60% do caminho até a
## grade, uma marca por lado entre o anel e a grade, quatro menores dentro dele e uma placa escura de 1,5 por 2,8 m no meio.
## As marcas são inventadas; no mundo real entram o patrocinador e o site da casa (`FightStage2D._ads`).
##
## As cores são escritas como aparecem na tela. `paint` desfaz a luz do palco, que é a mesma para a lona e para a tinta.

const INK := preload("res://scripts/ui/fight2d/floor_ink.gdshader")
const HOUSE := ["VÉRTICE", "IMPACTO", "GARRA", "MURALHA", "NORTE", "COMETA"]
## Até onde o anel chega, em fração da distância do centro à grade, e a largura da faixa dele.
const RING := 0.60
const BAND := 0.36
## Lona das noites de MMA, medida nos quadros: (165, 200, 232).
const CLOTH := Color("#A5C8E8")
const NAVY := Color("#1B2836")
const PLATE := Color("#2B2D31")
## Marca: [placa ("" quando é só letra na lona), letra, forma, desenho ao lado do nome, letra inclinada].
const STYLE := {
	"VÉRTICE": ["#1F63B4", "#F5F8FB", "reta", "pico", 0.0],
	"IMPACTO": ["#D3212F", "#F8F4F1", "lance", "", 0.20],
	"GARRA": ["#16191C", "#C6E62E", "reta", "garra", 0.12],
	"MURALHA": ["#F2C029", "#17191C", "lance", "muro", 0.0],
	"NORTE": ["", "#1C2A3A", "lisa", "agulha", 0.0],
	"COMETA": ["", "#D02C36", "lisa", "cometa", 0.20],
}
## Espuma dos postes e do tubo de cima: [cor da capa, letra]. Nos quadros cada poste é de uma cor só, a do patrocinador.
const FOAM := {
	"VÉRTICE": ["#1B54AE", "#F4F7FA"],
	"IMPACTO": ["#B8202C", "#F8F4F1"],
	"GARRA": ["#B7D02E", "#14171A"],
	"MURALHA": ["#EDBC26", "#14171A"],
	"NORTE": ["#17191D", "#EDF0F2"],
	"COMETA": ["#E0671C", "#F8F4F1"],
}
const SPARE_FOAM := [["#1B54AE", "#F4F7FA"], ["#17191D", "#EDF0F2"], ["#EDBC26", "#14171A"], ["#B8202C", "#F8F4F1"], ["#E9ECEF", "#1B3F86"], ["#1E7A58", "#F4F8F2"], ["#E0671C", "#F8F4F1"]]
## Para as marcas que não estão na tabela (patrocínio do jogador, casas do mundo real).
const SPARE := [["#1F63B4", "#F5F8FB", "reta"], ["#16191C", "#F2F2EE", "lance"], ["", "#1C2A3A", "lisa"], ["#D3212F", "#F8F4F1", "lance"],
	["", "#22543A", "lisa"], ["#0F7A5C", "#F4F8F2", "reta"], ["#E5721F", "#17191C", "lance"]]

var _pos := PackedVector3Array()
var _ink := PackedColorArray()
var _pc := false
## Lugar do que está sendo pintado: origem, direita e alto da letra no plano da lona (x, z).
var _at := Vector2.ZERO
var _right := Vector2.RIGHT
var _up := Vector2.UP
var _words: Array = []
## Cantos de cada marca, para a prova conferir que nada encosta na grade nem se sobrepõe.
var boxes: Array[PackedVector2Array] = []
static var _glyphs := {}
static var _prints := {}
## Octógono de academia (sparring): nome da casa → as duas cores dela. Lona, postes e tubo só com ela, sem patrocinador.
static var gyms := {}
## Impressão fora da lona: a cor sai como está escrita, sem desfazer a luz do chão.
var _raw := false
## Letra de painel de LED: a mesma fonte clara para todas as marcas.
var _thin := false


## A cor que o pano precisa ter para sair na tela como `c` debaixo da luz do palco.
static func paint(c: Color, pc: bool) -> Color:
	return Color(_dye(c.r, pc) * 0.985, _dye(c.g, pc), _dye(c.b, pc) * 1.05, c.a)


static func _dye(t: float, pc: bool) -> float:
	if pc:
		return 0.62 * pow(t, 1.7) + 0.35 * pow(t, 16.0)
	return 0.62 * pow(t, 1.7) + 0.35 * pow(t, 16.0)


## [placa, letra, forma, desenho, inclinação] de uma marca, sempre a mesma para o mesmo nome.
static func brand(word: String) -> Array:
	if gyms.has(word):
		return ["", "#" + (gyms[word][0] as Color).darkened(0.25).to_html(false), "lisa", "", 0.0]
	if STYLE.has(word):
		return STYLE[word]
	var spare: Array = SPARE[absi(hash(word)) % SPARE.size()]
	return [spare[0], spare[1], spare[2], "", 0.0]


## Os nomes que dividem a lona, sem repetir: os da casa primeiro e depois as marcas inventadas.
static func names(ads: Array) -> Array:
	if alone(ads):
		return [ads[0]]
	var out: Array = []
	for word: Variant in ads + HOUSE:
		var name := String(word).strip_edges()
		if name != "" and not out.has(name):
			out.append(name)
	return out


## O octógono é de uma academia, e a casa não divide a lona com ninguém.
static func alone(ads: Array) -> bool:
	return not ads.is_empty() and gyms.has(ads[0])


func build(view: FightView3D, ap: float, segments: int, plate: bool, fine: bool) -> MeshInstance3D:
	_pc = view._adv
	var brain := view.brain
	var ring: bool = brain.ring
	var list := names(brain._ads)
	var league: String = (view._logo if not view._logo.is_empty() else "CagePulse MMA").to_upper()
	if not ring:
		_ring_line(ap, segments, league, fine)
	# Um patrocinador por lado, entre o anel e a grade, para quem vê da câmera principal (+z).
	var outer := (0.5 * (RING + 1.0) + 0.012) * ap
	var deep := (1.0 - RING) * ap
	var gym := alone(brain._ads)
	for k in 8:
		if gym and k % 4 != 0:
			continue
		var turn := PI * 0.25 * k
		if ring:
			_ring_mark(k, turn, ap, String(list[k % list.size()]))
			continue
		# Nos lados retos a letra vai direto na lona; nas diagonais, em placa de cor.
		var word := String(list[(k * 2 + int(k >= 3)) % list.size()])
		_stand(turn, outer, k)
		_sponsor(word, Vector2(minf(0.40 * ap, 7.4), deep * (0.235 if k % 2 != 0 else 0.215)), k % 2 != 0)
	if not ring and not gym:
		for k: int in [1, 3, 5, 7]:
			_stand(PI * 0.25 * k, 0.445 * ap, k)
			_sponsor(String(list[(k + 2) % list.size()]), Vector2(0.235 * ap, 0.055 * ap), false, true)
	if plate:
		_centre(ap, ring)
		for w: Array in _words:
			_word(w[0], UfcTv.heavy(), w[1], w[2], w[3])
	var out := MeshInstance3D.new()
	out.mesh = _mesh(Vector3.UP)
	out.position.y = 0.019
	out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	out.material_override = material(view)
	return out


func _mesh(facing: Vector3) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	if _pos.is_empty():
		return mesh
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _pos
	var up := PackedVector3Array()
	up.resize(_pos.size())
	up.fill(facing)
	arrays[Mesh.ARRAY_NORMAL] = up
	arrays[Mesh.ARRAY_COLOR] = _ink
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


static func material(view: FightView3D, art: Texture2D = null, tint := Color.WHITE) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = INK
	m.set_shader_parameter("marks", view._surface_mat.get_shader_parameter("marks"))
	m.set_shader_parameter("marks_at", view._surface_mat.get_shader_parameter("marks_at"))
	m.set_shader_parameter("ap", view._surface_mat.get_shader_parameter("ap"))
	if art != null:
		m.set_shader_parameter("art", art)
		m.set_shader_parameter("has_art", true)
		m.set_shader_parameter("tint", tint)
	return m


# --- O desenho ---------------------------------------------------------------------------

## Põe a origem no lado `turn`, à distância `far`, com a letra em pé para a câmera principal.
func _stand(turn: float, far: float, k: int) -> void:
	_at = Vector2(sin(turn), cos(turn)) * far
	var yaw := turn if k < 3 or k > 5 else turn + PI
	_right = Vector2(cos(yaw), -sin(yaw))
	_up = Vector2(-sin(yaw), -cos(yaw))


func _spot(p: Vector2) -> Vector3:
	var q := _at + _right * p.x + _up * p.y
	return Vector3(q.x, 0.0, q.y)


func _fill(points: PackedVector2Array, c: Color) -> void:
	var tri := Geometry2D.triangulate_polygon(points)
	var dye := c if _raw else paint(c, _pc)
	for i in range(0, tri.size(), 3):
		var a := points[tri[i]]
		var b := points[tri[i + 1]]
		var d := points[tri[i + 2]]
		# De frente para cima, no sentido que o motor espera.
		if (b - a).cross(d - a) > 0.0:
			var t := b
			b = d
			d = t
		for p: Vector2 in [a, b, d]:
			_pos.append(_spot(p))
			_ink.append(dye)


func _plate(size: Vector2, shape: String, c: Color) -> void:
	var h := size * 0.5
	var cut := h.y * 0.62 if shape == "lance" else 0.0
	_fill(PackedVector2Array([Vector2(-h.x - cut, -h.y), Vector2(h.x - cut, -h.y), Vector2(h.x + cut, h.y), Vector2(-h.x + cut, h.y)]), c)


## Letras de um nome, centradas em `mid`, na maior altura que cabe em `box`. Devolve o tamanho que ocuparam.
func _word(text: String, font: Font, mid: Vector2, box: Vector2, c: Color, lean := 0.0) -> Vector2:
	var key := "%s|%d|%s" % [text, font.get_instance_id(), _thin]
	if not _glyphs.has(key):
		var mesh := TextMesh.new()
		mesh.text = text
		mesh.font = font
		mesh.font_size = 100
		mesh.pixel_size = 0.01
		mesh.depth = 0.0
		mesh.curve_step = 3.0 if not _thin else 9.0
		var made := mesh.get_mesh_arrays()
		var flat := PackedVector2Array()
		if not made.is_empty() and made[Mesh.ARRAY_VERTEX] != null:
			var verts: PackedVector3Array = made[Mesh.ARRAY_VERTEX]
			var order: PackedInt32Array = made[Mesh.ARRAY_INDEX]
			for i: int in order:
				flat.append(Vector2(verts[i].x, verts[i].y))
		_glyphs[key] = flat
	var shape: PackedVector2Array = _glyphs[key]
	if shape.is_empty():
		return Vector2.ZERO
	var low := Vector2(INF, INF)
	var high := -low
	for p in shape:
		low = low.min(p)
		high = high.max(p)
	var size := high - low
	var wide := size.x + lean * size.y
	var k := minf(box.x / maxf(wide, 0.001), box.y / maxf(size.y, 0.001))
	var dye := c if _raw else paint(c, _pc)
	var half := (low + high) * 0.5
	for p in shape:
		var q := p - half
		_pos.append(_spot(mid + Vector2(q.x + lean * q.y, q.y) * k))
		_ink.append(dye)
	return Vector2(wide, size.y) * k


static func _face(word: String) -> Font:
	# Nome com letra de outro alfabeto fica na fonte que tem todas elas.
	for ch in word:
		if ch.unicode_at(0) > 0x24F:
			return UfcTv.heavy()
	match word:
		"IMPACTO", "GARRA", "MURALHA":
			return preload("res://assets/fonts/Anton-Regular.ttf")
		"VÉRTICE", "COMETA":
			return preload("res://assets/fonts/Barlow-Bold.ttf")
		"NORTE":
			return preload("res://assets/fonts/BarlowSemiCondensed-Bold.ttf")
	return preload("res://assets/fonts/BarlowCondensed-ExtraBold.ttf")


## Um patrocinador na lona: a placa quando ele tem uma, o desenho e o nome.
func _sponsor(word: String, room: Vector2, boxed: bool, small := false) -> void:
	var style := brand(word)
	var backed: bool = boxed and String(style[0]) != ""
	var ink := Color(String(style[1]))
	if not backed and (boxed or String(style[0]) != ""):
		# Sem placa a letra clara sumiria no pano claro: usa a cor da placa da marca.
		ink = Color(String(style[0])) if String(style[0]) != "" else ink
		if word == "MURALHA" or word == "GARRA":
			ink = Color("#1D2126")
	_mark(word, room, ink, true, Color(String(style[0])) if backed else Color.TRANSPARENT, String(style[2]), small)


## O desenho e o nome, centrados, com ou sem placa atrás.
func _mark(word: String, room: Vector2, ink: Color, drawn := true, plate := Color.TRANSPARENT, shape := "lisa", small := false) -> void:
	var style := brand(word)
	var backed := plate.a > 0.0
	var pad := Vector2(room.y * 0.34, room.y * 0.20) if backed else Vector2.ZERO
	var inner := room - pad * 2.0
	var icon := String(style[3]) if drawn else ""
	var side := inner.y * (1.02 if icon != "" else 0.0)
	var gap := inner.y * (0.24 if icon != "" else 0.0)
	# O nome define a largura da placa: placa grande com palavra curta parecia um remendo.
	var start := _pos.size()
	var got := _word(I18n.t(word), _face(word) if not _thin else preload("res://assets/fonts/Barlow-Bold.ttf"), Vector2.ZERO, Vector2(inner.x - side - gap, inner.y), ink, 0.0 if _thin else float(style[4]))
	if got == Vector2.ZERO:
		return
	if icon != "":
		side = got.y * 1.02
		gap = got.y * 0.24
	var whole := got.x + side + gap
	var shift := Vector2((side + gap) * 0.5, 0.0)
	var letters := _pos.slice(start)
	var dyes := _ink.slice(start)
	_pos.resize(start)
	_ink.resize(start)
	var block := Vector2(whole, got.y) + pad * 2.0
	if backed:
		_plate(block, shape, plate)
		if shape == "lance" and not small:
			# Filete solto embaixo, no mesmo corte da placa.
			var was := _at
			_at += _up * (-block.y * 0.5 - room.y * 0.085)
			_plate(Vector2(block.x, room.y * 0.045), "lance", plate)
			_at = was
	if icon != "":
		_icon(icon, Vector2(-whole * 0.5 + side * 0.5, 0.0), got.y, ink)
	var move := _right * shift.x + _up * shift.y
	for p in letters:
		_pos.append(p + Vector3(move.x, 0.0, move.y))
	_ink.append_array(dyes)
	var h := block * 0.5
	var corners := PackedVector2Array()
	for p: Vector2 in [Vector2(-h.x, -h.y), Vector2(h.x, -h.y), h, Vector2(-h.x, h.y)]:
		corners.append(_at + _right * p.x + _up * p.y)
	boxes.append(corners)


func _icon(kind: String, mid: Vector2, tall: float, c: Color) -> void:
	var shapes: Array = []
	match kind:
		"pico":
			shapes = [[Vector2(-0.52, -0.5), Vector2(-0.10, 0.5), Vector2(0.06, 0.12), Vector2(-0.20, -0.5)], [Vector2(-0.06, -0.5), Vector2(0.18, 0.08), Vector2(0.52, -0.5)]]
		"garra":
			for i in 3:
				var x := -0.34 + 0.33 * i
				shapes.append([Vector2(x - 0.02, 0.5 - 0.06 * i), Vector2(x + 0.16, 0.44 - 0.06 * i), Vector2(x + 0.10, 0.02), Vector2(x - 0.08, -0.5 + 0.05 * i), Vector2(x - 0.03, 0.0)])
		"muro":
			shapes = [[Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(0.5, 0.46), Vector2(0.26, 0.46), Vector2(0.26, 0.20), Vector2(0.12, 0.20), Vector2(0.12, 0.46), Vector2(-0.12, 0.46),
				Vector2(-0.12, 0.20), Vector2(-0.26, 0.20), Vector2(-0.26, 0.46), Vector2(-0.5, 0.46)]]
		"agulha":
			shapes = [[Vector2(0.0, 0.5), Vector2(0.20, 0.0), Vector2(-0.02, 0.06)], [Vector2(0.0, -0.5), Vector2(-0.20, 0.0), Vector2(0.02, -0.06)],
				[Vector2(0.5, 0.0), Vector2(0.24, 0.06), Vector2(0.24, -0.06)], [Vector2(-0.5, 0.0), Vector2(-0.24, 0.06), Vector2(-0.24, -0.06)]]
		"cometa":
			var head := []
			for i in 14:
				head.append(Vector2(0.24, -0.16) + Vector2.from_angle(TAU * i / 14.0) * 0.26)
			shapes = [head, [Vector2(0.00, 0.04), Vector2(-0.52, 0.44), Vector2(0.14, 0.14)], [Vector2(-0.06, -0.10), Vector2(-0.50, 0.16), Vector2(-0.02, -0.02)],
				[Vector2(0.20, 0.14), Vector2(-0.14, 0.50), Vector2(0.32, 0.12)]]
	for shape: Array in shapes:
		var points := PackedVector2Array()
		for p: Vector2 in shape:
			points.append(mid + p * tall)
		_fill(points, c)


## O anel: faixa escura com letra miúda e, na frente e no fundo, a placa da liga colada por dentro.
func _ring_line(ap: float, segments: int, league: String, fine: bool) -> void:
	var far := RING * ap
	var half := PI / segments
	var tiny := league + "   ·   "
	for k in segments:
		_stand(TAU * k / segments, far, 0)
		var wide := (far + BAND * 0.5) * tan(half)
		var slim := (far - BAND * 0.5) * tan(half)
		_fill(PackedVector2Array([Vector2(-wide, -BAND * 0.5), Vector2(wide, -BAND * 0.5), Vector2(slim, BAND * 0.5), Vector2(-slim, BAND * 0.5)]), Color("#23272D"))
		if segments > 12:
			continue
		if fine:
			for n: float in [-0.66, 0.0, 0.66]:
				_word(tiny.strip_edges().trim_suffix("·").strip_edges(), UfcTv.mid(), Vector2(slim * n, 0.0), Vector2(slim * 0.40, BAND * 0.40), Color("#AEB7C0"))
		else:
			for n in 11:
				_plate_at(Vector2(slim * (n - 5) * 0.175, 0.0), Vector2(slim * 0.095, BAND * 0.16), Color("#7C8791"))
	if segments > 12:
		return
	for back in [false, true]:
		var turn := PI if back else 0.0
		_stand(turn, far - BAND * 0.5 - 0.66, 4 if back else 0)
		# Do lado do anel a placa é mais larga; a ponta entra a 45 graus.
		var side := (far - BAND * 0.5) * tan(half)
		var near := -0.66 if not back else 0.66
		var long := side * 0.86
		_fill(PackedVector2Array([Vector2(-long, near), Vector2(long, near), Vector2(long - 1.20, -near), Vector2(-long + 1.20, -near)]), Color("#15171A"))
		var room := Vector2((long - 1.35) * 2.0, 0.70)
		_word(league, UfcTv.heavy(), Vector2.ZERO, room, Color("#D9B25A"), 0.16)


func _plate_at(mid: Vector2, size: Vector2, c: Color) -> void:
	var was := _at
	_at += _right * mid.x + _up * mid.y
	_plate(size, "reta", c)
	_at = was


## No ringue de boxe: nome nos quatro lados e nos quatro cantos, sem anel.
func _ring_mark(k: int, turn: float, ap: float, word: String) -> void:
	var corner := k % 2 != 0
	_stand(turn, (1.02 if corner else 0.74) * ap, k)
	_sponsor(word, Vector2((0.50 if corner else 0.62) * ap, (0.13 if corner else 0.15) * ap), corner)


## Capa e letra de uma marca nos postes e no tubo.
static func foam(word: String) -> Array:
	return FOAM[word] if FOAM.has(word) else SPARE_FOAM[absi(hash(word)) % SPARE_FOAM.size()]


static func _vinyl(word: String, pc: bool) -> Array:
	var coat := foam(word)
	return [word, paint(Color(String(coat[0])), pc), paint(Color(String(coat[1])), pc)]


## As marcas dos postes ou do tubo, uma por vão. Os dois cantos ficam com a marca vermelha e a azul da noite; se não há
## nenhuma dessa cor, o canto fica com a cor dele e a letra branca. Devolve [nome, capa, letra] por posição.
static func jackets(ads: Array, count: int, red: int, blue: int, pc: bool) -> Array:
	var left := names(ads)
	var out: Array = []
	out.resize(count)
	if alone(ads):
		var coat: Array = gyms[ads[0]]
		var letter := Color("#F4F4F1") if (coat[0] as Color).get_luminance() < 0.55 else Color("#14171A")
		for k in count:
			# Postes da cor da casa, um sim e um não; o tubo de cima todo preto com o nome em dois lados.
			var main := red >= 0 and k % 2 == 0
			out[k] = [String(ads[0]) if red < 0 and k % 4 == 2 else "", paint(coat[0] if main else Color("#17191D"), pc), paint(letter if main else Color("#E6E8EC"), pc)]
		return out
	for corner: Array in [[red, UIColors.CORNER_RED, 0.0], [blue, UIColors.CORNER_BLUE, 0.60]]:
		if int(corner[0]) < 0:
			continue
		var pick := ""
		for word: String in left:
			var c := Color(String(foam(word)[0]))
			if c.s > 0.5 and absf(wrapf(c.h - float(corner[2]), -0.5, 0.5)) < 0.06:
				pick = word
				break
		if pick != "":
			left.erase(pick)
			out[int(corner[0])] = _vinyl(pick, pc)
		else:
			out[int(corner[0])] = [left[0], paint((corner[1] as Color).darkened(0.10), pc), paint(Color("#F8F6F3"), pc)]
			left.remove_at(0)
	# As claras primeiro: as duas vagas do fundo são as que a câmera principal mais mostra.
	left.sort_custom(func(a: String, b: String) -> bool: return Color(String(foam(a)[0])).v > Color(String(foam(b)[0])).v)
	var n := 0
	for step in count:
		var k := (count / 2 - 1 + step) % count
		if out[k] == null:
			out[k] = _vinyl(String(left[n % left.size()]), pc)
			n += 1
	return out


## A marca impressa numa face reta da grade: malha no plano XY, de frente para +Z.
static func print_on(word: String, room: Vector2, ink: Color, icon := true, thin := false) -> ArrayMesh:
	var key := "%s|%.2f|%.2f|%s|%s%s" % [word, room.x, room.y, ink.to_html(), icon, thin]
	if _prints.has(key):
		return _prints[key]
	var art := new()
	art._raw = true
	art._thin = thin
	art._up = Vector2(0, -1)
	art._mark(word, room, ink, icon)
	for i in art._pos.size():
		art._pos[i] = Vector3(art._pos[i].x, -art._pos[i].z, 0.0)
	_prints[key] = art._mesh(Vector3.BACK)
	return _prints[key]


## Uma tarja com várias marcas lado a lado numa malha só, no plano XY: painel de LED da mureta, da galeria e do telão.
static func strip(words: Array, size: Vector2, ink: Color, back := Color.TRANSPARENT, drawn := true) -> ArrayMesh:
	var key := "%s|%.2f|%.2f|%s|%s|%s" % [words, size.x, size.y, ink.to_html(), back.to_html(), drawn]
	if _prints.has(key):
		return _prints[key]
	var art := new()
	art._raw = true
	art._thin = true
	art._up = Vector2(0, -1)
	if back.a > 0.0:
		art._plate(size, "reta", back)
	var cell := size.x / words.size()
	for n in words.size():
		art._at = Vector2(cell * (n + 0.5) - size.x * 0.5, 0.0)
		art._mark(String(words[n]), Vector2(cell * 0.80, size.y * 0.50), ink, drawn)
	# A letra fica um fio à frente da tarja, para as duas não disputarem a mesma profundidade.
	for i in art._pos.size():
		art._pos[i] = Vector3(art._pos[i].x, -art._pos[i].z, 0.0 if back.a > 0.0 and i < 6 else 0.02)
	_prints[key] = art._mesh(Vector3.BACK)
	return _prints[key]


static func plate_size(ap: float, ring: bool) -> Vector2:
	return Vector2(0.34, 0.60) * ap if not ring else Vector2(0.56, 0.62) * ap


## A placa do centro, com um filete claro por dentro e os cantos cortados.
func _centre(ap: float, ring: bool) -> void:
	_at = Vector2.ZERO
	_right = Vector2.RIGHT
	_up = Vector2(0, -1)
	var size := plate_size(ap, ring)
	for step: Array in [[0.0, PLATE], [0.20, Color("#6D737B")], [0.27, PLATE.lightened(0.03)]]:
		var h := size * 0.5 - Vector2.ONE * float(step[0])
		var c := size.x * 0.12 - float(step[0]) * 0.42
		_fill(PackedVector2Array([Vector2(-h.x + c, -h.y), Vector2(h.x - c, -h.y), Vector2(h.x, -h.y + c), Vector2(h.x, h.y - c),
			Vector2(h.x - c, h.y), Vector2(-h.x + c, h.y), Vector2(-h.x, h.y - c), Vector2(-h.x, -h.y + c)]), step[1])


## Uma palavra da placa do centro. Entra por cima dela na hora de pintar.
func caption(text: String, mid: Vector2, box: Vector2, c: Color) -> void:
	_words.append([text, mid, box, c])
