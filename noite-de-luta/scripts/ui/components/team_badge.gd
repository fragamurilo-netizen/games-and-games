@tool
class_name TeamBadge
extends Control
## Selo da equipe: escudo nas duas cores com a sigla. Equipes de lutadores não têm escudo de
## clube; o selo é o "logo da camiseta da academia".
##
## O formato (`Team.crest_shape`) e o desenho na segunda cor (`Team.crest_pattern`) se escolhem
## (ou se sorteiam) na criação da carreira; as equipes do mundo ganham os seus na criação dele.

## Formatos do escudo, na ordem dos botões da criação.
const SHAPES := ["clássico", "pontudo", "redondo", "octógono", "hexágono", "flâmula"]
## Desenhos na segunda cor.
const PATTERNS := ["faixa", "metades", "divisa", "chefe", "aro", "palas", "quartos", "liso"]

var team: Team = null:
	set(v):
		team = v
		queue_redraw()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## O escudo clássico (o de sempre).
static func shield(r: Rect2) -> PackedVector2Array:
	return outline(r, 0)


## O contorno de um formato dentro do quadrado `r`.
static func outline(r: Rect2, shape: int) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var w := r.size.x
	var h := r.size.y
	var at := func(x: float, y: float) -> Vector2: return r.position + Vector2(w * x, h * y)
	match shape:
		1:
			# Pontudo: topo reto e as laterais descendo em curva até a ponta.
			pts.append(at.call(0.1, 0.05))
			pts.append(at.call(0.9, 0.05))
			pts.append(at.call(0.9, 0.42))
			for i in range(1, 10):
				var t := float(i) / 10.0
				pts.append(at.call(lerpf(0.9, 0.5, t), lerpf(0.42, 0.97, t * t * 0.35 + t * 0.65)))
			pts.append(at.call(0.5, 0.97))
			for i in range(9, 0, -1):
				var t := float(i) / 10.0
				pts.append(at.call(lerpf(0.1, 0.5, t), lerpf(0.42, 0.97, t * t * 0.35 + t * 0.65)))
			pts.append(at.call(0.1, 0.42))
		2:
			for i in 40:
				var a := TAU * float(i) / 40.0
				pts.append(at.call(0.5 + cos(a) * 0.46, 0.5 + sin(a) * 0.46))
		3:
			# Octógono de cantos cortados (a cara de cartaz do jogo).
			var k := 0.15
			for p: Array in [[0.04 + k, 0.04], [0.96 - k, 0.04], [0.96, 0.04 + k], [0.96, 0.96 - k], [0.96 - k, 0.96], [0.04 + k, 0.96], [0.04, 0.96 - k], [0.04, 0.04 + k]]:
				pts.append(at.call(float(p[0]), float(p[1])))
		4:
			for p: Array in [[0.5, 0.03], [0.92, 0.26], [0.92, 0.74], [0.5, 0.97], [0.08, 0.74], [0.08, 0.26]]:
				pts.append(at.call(float(p[0]), float(p[1])))
		5:
			# Flâmula: retângulo com a ponta de baixo recortada.
			for p: Array in [[0.12, 0.04], [0.88, 0.04], [0.88, 0.97], [0.5, 0.8], [0.12, 0.97]]:
				pts.append(at.call(float(p[0]), float(p[1])))
		_:
			pts.append(at.call(0.08, 0.04))
			pts.append(at.call(0.92, 0.04))
			pts.append(at.call(0.92, 0.52))
			for i in range(1, 12):
				var a := lerpf(0.0, PI, float(i) / 12.0)
				pts.append(r.position + Vector2(w * 0.5 + cos(a) * w * 0.42, h * 0.52 + sin(a) * h * 0.44))
			pts.append(at.call(0.08, 0.52))
	return pts


## As peças do desenho na segunda cor, antes do recorte pelo escudo.
static func _pieces(r: Rect2, pattern: int) -> Array:
	var s := r.size.x
	var at := func(x: float, y: float) -> Vector2: return r.position + Vector2(s * x, s * y)
	var quad := func(x0: float, y0: float, x1: float, y1: float) -> PackedVector2Array:
		return PackedVector2Array([at.call(x0, y0), at.call(x1, y0), at.call(x1, y1), at.call(x0, y1)])
	match pattern:
		1:
			return [quad.call(0.5, -0.1, 1.1, 1.1)]
		2:
			return [PackedVector2Array([at.call(-0.1, 0.56), at.call(0.5, 0.84), at.call(1.1, 0.56), at.call(1.1, 0.72), at.call(0.5, 1.0), at.call(-0.1, 0.72)])]
		3:
			return [quad.call(-0.1, -0.1, 1.1, 0.27)]
		5:
			return [quad.call(0.2, -0.1, 0.3, 1.1), quad.call(0.7, -0.1, 0.8, 1.1)]
		6:
			return [quad.call(-0.1, -0.1, 0.5, 0.5), quad.call(0.5, 0.5, 1.1, 1.1)]
		4, 7:
			return []
		_:
			return [PackedVector2Array([at.call(0.58, 0), at.call(0.78, 0), at.call(0.42, 1), at.call(0.22, 1)])]


## O símbolo do logo, pelo nome da equipe (como as academias de verdade: bicho, raio, montanha,
## coroa) ou, sem pista no nome, louros, estrela, luva ou octógono.
const GLYPH_WORDS := {
	"coroa": ["king", "rei", "royal", "coroa", "korol", "imperial", "spartan", "gladius", "coliseu", "samurai", "viking", "varyag", "vityaz", "fianna", "saxon", "legado"],
	"asas": ["falc", "eagle", "águia", "aguia", "sokol", "yastreb", "berkut", "condor", "hawk", "kea", "carcará", "burevestnik", "kookaburra", "kozak"],
	"garras": ["pantera", "jaguar", "tiger", "tigre", "leõ", "leo", "lion", "rys", "coyote", "wolf", "lobo", "dingo", "bulldog", "pitbull", "medved", "bear", "cobra", "dragão", "dragon", "taniwha", "wolfhound", "rattlesnake", "mustang"],
	"raio": ["trov", "thunder", "raio", "storm", "shtorm", "tempest", "furac", "vulc", "redline", "molot"],
	"montanha": ["montanha", "mountain", "rocky", "alps", "ural", "kavkaz", "sierra", "highland", "big sky", "ruapehu", "hoverla", "karpaty", "gunib", "granit", "atlas", "pennine", "moorland", "tundra", "taiga", "sibir", "baikal", "polyus", "timberline", "andi", "khunzakh"],
}


static func glyph_of(t: Team) -> String:
	if t == null:
		return "louros"
	var n := t.name.to_lower()
	for g: String in GLYPH_WORDS:
		for k: String in GLYPH_WORDS[g]:
			if n.contains(k):
				return g
	return ["louros", "estrela", "luva", "octogono"][absi(hash(t.name)) % 4]


static func _glyph(ci: CanvasItem, g: String, c: Vector2, rad: float, col: Color) -> void:
	match g:
		"coroa":
			var pts := PackedVector2Array([c + Vector2(-rad, rad * 0.55), c + Vector2(-rad, -rad * 0.35), c + Vector2(-rad * 0.5, rad * 0.1), c + Vector2(0, -rad * 0.7),
				c + Vector2(rad * 0.5, rad * 0.1), c + Vector2(rad, -rad * 0.35), c + Vector2(rad, rad * 0.55)])
			ci.draw_colored_polygon(pts, col)
			for x: float in [-rad, 0.0, rad]:
				ci.draw_circle(c + Vector2(x, -rad * (0.7 if x == 0.0 else 0.35) - rad * 0.12), rad * 0.13, col)
		"asas":
			for sd: float in [-1.0, 1.0]:
				for k in 4:
					var y := -rad * 0.45 + k * rad * 0.28
					var l := rad * (1.0 - k * 0.18)
					ci.draw_colored_polygon(PackedVector2Array([c + Vector2(sd * rad * 0.12, y + rad * 0.12), c + Vector2(sd * l, y - rad * 0.08), c + Vector2(sd * (l - rad * 0.12), y + rad * 0.12), c + Vector2(sd * rad * 0.12, y + rad * 0.26)]), col)
			ci.draw_circle(c + Vector2(0, -rad * 0.2), rad * 0.16, col)
		"garras":
			for k in 3:
				var x := (k - 1) * rad * 0.48
				ci.draw_colored_polygon(PackedVector2Array([c + Vector2(x + rad * 0.32, -rad * 0.9), c + Vector2(x + rad * 0.1, -rad * 0.9), c + Vector2(x - rad * 0.3, rad * 0.9), c + Vector2(x - rad * 0.12, rad * 0.75)]), col)
		"raio":
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(rad * 0.25, -rad), c + Vector2(-rad * 0.55, rad * 0.12), c + Vector2(-rad * 0.02, rad * 0.12),
				c + Vector2(-rad * 0.3, rad), c + Vector2(rad * 0.55, -rad * 0.18), c + Vector2(rad * 0.02, -rad * 0.18)]), col)
		"montanha":
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-rad, rad * 0.6), c + Vector2(-rad * 0.3, -rad * 0.65), c + Vector2(0.05 * rad, -rad * 0.05),
				c + Vector2(rad * 0.35, -rad * 0.4), c + Vector2(rad, rad * 0.6)]), col)
			ci.draw_line(c + Vector2(-rad * 1.05, rad * 0.75), c + Vector2(rad * 1.05, rad * 0.75), col, maxf(1.0, rad * 0.12))
		"estrela":
			var st := PackedVector2Array()
			for k in 10:
				var a := -PI / 2.0 + k * PI / 5.0
				st.append(c + Vector2(cos(a), sin(a)) * (rad if k % 2 == 0 else rad * 0.42))
			ci.draw_colored_polygon(st, col)
		"luva":
			ci.draw_circle(c + Vector2(0, -rad * 0.2), rad * 0.62, col)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-rad * 0.5, rad * 0.05), c + Vector2(rad * 0.5, rad * 0.05), c + Vector2(rad * 0.42, rad * 0.95), c + Vector2(-rad * 0.42, rad * 0.95)]), col)
			ci.draw_circle(c + Vector2(-rad * 0.62, rad * 0.05), rad * 0.26, col)
			ci.draw_line(c + Vector2(-rad * 0.42, rad * 0.62), c + Vector2(rad * 0.42, rad * 0.62), Color(0, 0, 0, 0.35), maxf(1.0, rad * 0.1))
		"octogono":
			var o := PackedVector2Array()
			for k in 9:
				var a := PI / 8.0 + k * TAU / 8.0
				o.append(c + Vector2(cos(a), sin(a)) * rad)
			ci.draw_polyline(o, col, maxf(1.5, rad * 0.2), true)
			var o2 := PackedVector2Array()
			for k in 9:
				var a := PI / 8.0 + k * TAU / 8.0
				o2.append(c + Vector2(cos(a), sin(a)) * rad * 0.55)
			ci.draw_polyline(o2, col, maxf(1.0, rad * 0.1), true)
		_:
			# Louros: duas ramas de folhas em arco, abertas em cima.
			for sd: float in [1.0, -1.0]:
				for k in 8:
					var a := deg_to_rad(96.0 + k * 20.0)
					var p := c + Vector2(cos(a) * sd, sin(a)) * rad
					var tang := Vector2(-sin(a) * sd, cos(a)).normalized()
					var outv := (p - c).normalized()
					var leaf := PackedVector2Array()
					for q in 10:
						var tq := TAU * q / 10.0
						leaf.append(p + tang * cos(tq) * rad * 0.2 + outv * sin(tq) * rad * 0.1)
					ci.draw_colored_polygon(leaf, col)


## Escreve `txt` em arco (de cima, centrado em `ang0`) no raio `rad`.
func _arc_text(font: Font, txt: String, c: Vector2, rad: float, fs: int, col: Color, top: bool) -> void:
	var total := 0.0
	var ws: Array = []
	for ch in txt:
		var cw := font.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		ws.append(cw)
		total += cw
	var span := total / rad
	var a := (-PI / 2.0 - span / 2.0) if top else (PI / 2.0 + span / 2.0)
	for i in txt.length():
		var cw: float = ws[i]
		var mid := a + (cw * 0.5 / rad) * (1.0 if top else -1.0)
		var pos := c + Vector2(cos(mid), sin(mid)) * rad
		var rot := mid + (PI / 2.0 if top else -PI / 2.0)
		draw_set_transform(pos, rot, Vector2.ONE)
		draw_char(font, Vector2(-cw * 0.5, fs * 0.35), txt[i], fs, col)
		a += (cw / rad) * (1.0 if top else -1.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw() -> void:
	var s := minf(size.x, size.y)
	var r := Rect2((size.x - s) * 0.5, (size.y - s) * 0.5, s, s)
	var c1 := team.color1 if team != null else UIColors.SURFACE_3
	var c2 := team.color2 if team != null else UIColors.LINE
	var shape := team.crest_shape if team != null else 0
	var pattern := team.crest_pattern if team != null else 0
	var big := s >= 44.0
	var font := get_theme_font(&"font", &"Title")
	# Logo grande e redondo: o selo das academias (aro com o nome em volta e o símbolo no meio).
	if s >= 72.0 and shape == 2 and team != null:
		var c := r.get_center()
		draw_circle(c, s * 0.48, c2)
		draw_circle(c, s * 0.455, c1)
		draw_circle(c, s * 0.33, c2)
		draw_circle(c, s * 0.31, c1)
		var fs0 := int(maxf(7.0, s * 0.085))
		var ink0 := UIColors.on_color(c1)
		_arc_text(font, team.name.to_upper(), c, s * 0.39, fs0, ink0, true)
		var city := team.city.to_upper() if team.city != "" else team.short
		_arc_text(font, city, c, s * 0.39, fs0, ink0, false)
		_glyph(self, glyph_of(team), c + Vector2(0, -s * 0.06), s * 0.15, c2)
		var fs1 := int(s * 0.12)
		var tw1 := font.get_string_size(team.short, HORIZONTAL_ALIGNMENT_LEFT, -1, fs1)
		draw_string(font, Vector2(c.x - tw1.x * 0.5, c.y + s * 0.2), team.short, HORIZONTAL_ALIGNMENT_LEFT, -1, fs1, ink0)
		draw_arc(c, s * 0.48, 0.0, TAU, 64, Color(0, 0, 0, 0.35), maxf(1.0, s * 0.02), true)
		return
	var poly := outline(r, shape)
	draw_colored_polygon(poly, c1)
	for band: PackedVector2Array in _pieces(r, pattern):
		for piece in Geometry2D.intersect_polygons(poly, band):
			draw_colored_polygon(piece, c2)
	if pattern == 4:
		# Aro: o mesmo formato por dentro, num fio da segunda cor.
		var inner := outline(r.grow(-s * 0.09), shape)
		inner.append(inner[0])
		draw_polyline(inner, c2, maxf(1.5, s * 0.05), true)
	var edge := poly.duplicate()
	edge.append(poly[0])
	# Fio de acabamento na segunda cor (como a borda bordada de um patch).
	var trim := outline(r.grow(-s * 0.045), shape)
	trim.append(trim[0])
	draw_polyline(trim, Color(c2, 0.9), maxf(1.0, s * 0.022), true)
	if pattern == 7:
		draw_polyline(edge, c2, maxf(1.5, s * 0.06), true)
	draw_polyline(edge, Color(0, 0, 0, 0.35), maxf(1.0, s * 0.03), true)
	if team == null or team.short == "":
		return
	var ink := UIColors.on_color(c1)
	var cy := 0.5 if shape in [2, 3, 4] else (0.46 if shape == 5 else 0.5)
	if big:
		# Logo grande: o símbolo em cima e a sigla numa faixa embaixo.
		var gc := Vector2(r.get_center().x, r.position.y + s * 0.34)
		_glyph(self, glyph_of(team), gc + Vector2(s * 0.012, s * 0.012), s * 0.17, Color(0, 0, 0, 0.3))
		_glyph(self, glyph_of(team), gc, s * 0.17, ink)
		var fsb := int(s * 0.2)
		var twb := font.get_string_size(team.short, HORIZONTAL_ALIGNMENT_LEFT, -1, fsb)
		var by := r.position.y + s * 0.66
		var band := Rect2(r.position.x + s * 0.16, by - fsb * 0.95, s * 0.68, fsb * 1.25)
		draw_rect(band, c2)
		draw_string(font, Vector2(r.get_center().x - twb.x * 0.5, by), team.short, HORIZONTAL_ALIGNMENT_LEFT, -1, fsb, UIColors.on_color(c2))
		return
	var fs := int(s * (0.3 if shape in [2, 4] else 0.34))
	var txt := team.short
	var tw := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
	var pos := Vector2(r.get_center().x - tw.x * 0.5, r.position.y + s * cy + fs * 0.32)
	draw_string(font, pos + Vector2(0, maxf(1.0, s * 0.02)), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0, 0, 0, 0.35))
	draw_string(font, pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, ink)
