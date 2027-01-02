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

var symbol_only := false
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


static var _font: Font = null
const UFC_WHITE := "res://assets/brand/ufc/ufc_branco.png"
static var _ufc_cache := {}


## A marca branca já reduzida (as mipmaps da importação perdem o vazado das letras em tamanho pequeno).
static func _ufc_tex(w: int) -> Texture2D:
	var k := clampi(int(ceil(float(w) * 2.0 / 32.0)) * 32, 32, 512)
	if not _ufc_cache.has(k):
		var img: Image = (load(UFC_WHITE) as Texture2D).get_image()
		img.decompress()
		img.convert(Image.FORMAT_RGBA8)
		img.resize(k, int(round(float(k) * img.get_height() / img.get_width())), Image.INTERPOLATE_LANCZOS)
		_ufc_cache[k] = ImageTexture.create_from_image(img)
	return _ufc_cache[k]


static func logo_font() -> Font:
	if _font == null:
		# A Saira da marca, pesada e comprimida (como BrandLogo.font, sem puxar a UI inteira).
		var f := FontVariation.new()
		f.base_font = load("res://assets/fonts/Saira-Variable.ttf")
		f.variation_opentype = {"weight": 860.0, "width": 78.0}
		f.spacing_glyph = 1
		_font = Fonts.add_fallbacks(f, 860.0, 78.0)
	return _font


## O logo desenhado (GymLogo) e as letras por cima: nome em arco no selo, nome na faixa do brasão,
## da mascote e do octógono, sigla no hexágono e no monograma. Pequeno (< 30 px) fica só a
## moldura com a sigla; até 72 px, moldura e símbolo sem letras.
func _draw() -> void:
	var s := minf(size.x, size.y)
	if s < 4.0:
		return
	var r := Rect2((size.x - s) * 0.5, (size.y - s) * 0.5, s, s)
	# A liga espelhada tem marca própria, separada do cache de imagens oficiais.
	if team != null and team.is_ufc and MirrorWorld.active():
		var mark := MirrorMarks.texture("ufc", "escuro")
		var sheet := MirrorMarks.mark("ufc")
		draw_rect(r, Color(String(sheet.c1)))
		draw_rect(Rect2(r.position.x, r.end.y - s * 0.06, s, s * 0.06), Color(String(sheet.c2)))
		OrgMarks.draw_centered(self, mark, r.get_center(), s * 0.84 / OrgMarks.aspect(mark))
		return
	# O UFC do presidente (licenciado): a marca oficial branca no quadrado vermelho.
	if team != null and team.is_ufc and AppSettings.real_ufc and ResourceLoader.exists(UFC_WHITE):
		draw_rect(r, Color("#D20A0A"))
		draw_rect(r, Color(0, 0, 0, 0.35), false, maxf(1.0, s * 0.03))
		var lt := _ufc_tex(int(s * 0.82))
		var tw := s * 0.82
		var th := tw * float(lt.get_height()) / float(lt.get_width())
		draw_texture_rect(lt, Rect2(r.get_center() - Vector2(tw, th) * 0.5, Vector2(tw, th)), false)
		return
	# Escudo que um pacote de mods trouxe para a academia.
	var own := ModPacks.gym_logo(team)
	if own != null:
		var fit := own.get_size() * (s / maxf(own.get_width(), own.get_height()))
		draw_texture_rect(own, Rect2(r.get_center() - fit * 0.5, fit), false)
		return
	var k := 2.0
	if is_inside_tree():
		k = clampf(get_viewport().get_screen_transform().get_scale().x * get_global_transform_with_canvas().get_scale().x, 1.0, 3.0) * 1.25
	var px := clampi(int(ceil(s * k / 16.0)) * 16, 32, 512)
	if team != null and not team.logo_art.is_empty():
		var art := team.logo_art.merged({"montagem": "simbolo", "moldura": "nenhuma", "enfeites": [], "camadas": []}, true) if symbol_only and String(team.logo_art.get("simbolo", "lobo")) != "" else team.logo_art
		draw_texture_rect(LogoArt.texture(art, LogoArt.who(team), px, 0 if symbol_only else LogoArt.level(s)), r, false)
		return
	if symbol_only and team != null:
		var icon := GymLogo.texture_for(GymLogo.icon_of(team), "avulso", team.color1, team.color2, px)
		if icon != null:
			draw_texture_rect(icon, r, false)
		return
	var mode := 1 if s >= 30.0 else 0
	var tex: Texture2D
	if team == null:
		tex = GymLogo.texture_for("punho", "brasao", UIColors.SURFACE_3, UIColors.LINE, px, 0)
	else:
		tex = GymLogo.texture(team, px, mode)
	if team != null and GymLogo.is_league(GymLogo.style_of(team)):
		_draw_league(r, px, mode)
		return
	if tex != null:
		draw_texture_rect(tex, r, false)
	if team == null:
		return
	var style := GymLogo.style_of(team)
	var pal := GymLogo.palette(team.color1, team.color2)
	var font := logo_font()
	var short := team.short.to_upper()
	if mode == 0:
		if short == "":
			return
		var cy := 0.6 if style == "monograma" else (0.45 if style == "brasao" else 0.5)
		_text_center(font, short, Vector2(r.get_center().x, r.position.y + s * cy), s * 0.7, int(s * 0.34), UIColors.on_color(team.color1))
		return
	var lay := GymLogo.layout(style)
	if style == "monograma" and short != "":
		var lr: Rect2 = lay["letters"]
		var fs0 := int(s * float(lay["letters_fs"]) * (1.0 if short.length() <= 2 else 0.85))
		var cpos := r.position + (lr.position + lr.size * 0.5) * s
		_text_center(font, short, cpos + Vector2(s * 0.012, s * 0.014), lr.size.x * s, fs0, Color(0, 0, 0, 0.45))
		_text_center(font, short, cpos, lr.size.x * s, fs0, UIColors.on_color(team.color1))
		return
	if s < 72.0:
		return
	var nm := team.name.to_upper()
	if lay.has("arc"):
		var c := r.get_center()
		var ink := pal["c2"] as Color
		if UIColors.contrast(ink, team.color1.darkened(0.3)) < 2.5:
			ink = UIColors.on_color(team.color1.darkened(0.3))
		var fs := int(maxf(7.0, s * float(lay["arc_fs"])))
		while fs > 6 and font.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > s * float(lay["arc"]) * 2.6:
			fs -= 1
		_arc_text(font, nm, c, s * float(lay["arc"]) - fs * 0.35, fs, ink, true)
		var low := team.city.to_upper() if team.city != "" else short
		_arc_text(font, low, c, s * float(lay["arc"]) - fs * 0.35, fs, ink, false)
	elif lay.has("band"):
		var br: Rect2 = lay["band"]
		var col := UIColors.on_color(pal["c2"] as Color)
		var bfs := int(s * float(lay["band_fs"]))
		var txt := nm if font.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, int(bfs * 0.78)).x <= br.size.x * s * 0.8 else short
		var cpos := r.position + (br.position + br.size * 0.5) * s
		_text_center(font, txt, cpos, br.size.x * s * 0.8, bfs, col)
	elif lay.has("short") and short != "":
		var sr: Rect2 = lay["short"]
		var cpos2 := r.position + (sr.position + sr.size * 0.5) * s
		_text_center(font, short, cpos2, sr.size.x * s, int(s * float(lay["short_fs"])), pal["c2"] as Color)


## A organização do presidente: a marca de liga (a sigla numa forma chapada, mais larga que alta).
func _draw_league(r: Rect2, px: int, _mode: int) -> void:
	var s := r.size.x
	var lr := Rect2(r.position + Vector2(0, (s - s / 1.2) * 0.5), Vector2(s, s / 1.2))
	var tex := GymLogo.texture(team, px)
	if tex != null:
		draw_texture_rect(tex, lr, false)


## Escreve `txt` centrado em `c` (no meio da altura), encolhendo até caber em `max_w`.
func _text_center(font: Font, txt: String, c: Vector2, max_w: float, fs: int, col: Color) -> void:
	var f := maxi(6, fs)
	var sz := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, f)
	while f > 6 and sz.x > max_w:
		f -= 1
		sz = font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, f)
	var asc := font.get_ascent(f)
	var desc := font.get_descent(f)
	draw_string(font, Vector2(c.x - sz.x * 0.5, c.y + (asc - desc) * 0.5), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, f, col)
