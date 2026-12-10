class_name GymLogo
extends RefCounted
## Logos das academias (1.50): um símbolo de verdade (bicho, elmo, punho, coroa...) desenhado em
## camadas com contorno grosso, sombra e luz, como os logos de equipe de esporte, dentro de uma
## moldura (selo redondo, brasão, mascote com faixa, hexágono, octógono ou monograma).
##
## O desenho sai em SVG montado aqui e rasterizado pelo próprio Godot (`Image.load_svg_from_string`),
## com cache por cor, símbolo, moldura e tamanho. As letras (nome em arco, faixa, sigla) não vão no
## SVG: o `TeamBadge` escreve por cima com a Saira, nos lugares que `layout` devolve.
##
## Tudo inventado: nenhum logo de academia de verdade. Coordenadas da moldura em 200x200; as do
## símbolo em 100x100 (os simétricos guardam só a metade da esquerda e saem espelhados).

## Os símbolos, na ordem dos botões da criação.
const ICONS := ["lobo", "leao", "aguia", "cobra", "touro", "urso", "tubarao", "escorpiao", "felino", "punho", "elmo",
	"kabuto", "coroa", "raio", "montanha", "fenix"]
const ICON_NAMES := {"lobo": "Lobo", "leao": "Leão", "aguia": "Águia", "cobra": "Cobra", "touro": "Touro", "urso": "Urso",
	"tubarao": "Tubarão", "escorpiao": "Escorpião", "felino": "Onça", "punho": "Luva", "elmo": "Elmo", "kabuto": "Samurai",
	"coroa": "Coroa", "raio": "Raio", "montanha": "Montanha", "fenix": "Fênix"}
## As molduras.
const STYLES := ["selo", "brasao", "mascote", "hexagono", "octogono", "monograma"]
const STYLE_NAMES := {"selo": "Selo", "brasao": "Brasão", "mascote": "Mascote", "hexagono": "Hexágono", "octogono": "Octógono",
	"monograma": "Monograma"}

## O símbolo pelo nome da equipe (como as academias de verdade: o bicho ou a coisa do nome).
const ICON_WORDS := {
	"lobo": ["lobo", "wolf", "volk", "matilha", "coyote", "dingo", "wolfhound", "lupo", "loup", "pack", "fianna", "kurt", "börü", "ookami"],
	"leao": ["leão", "leões", "leao", "lion", "lev ", "leone", "león", "simba", "arslan", "shir"],
	"aguia": ["águia", "aguia", "eagle", "falc", "sokol", "yastreb", "berkut", "condor", "hawk", "gavião", "kea", "carcará", "burevestnik",
		"kookaburra", "orel", "aquila", "harpia", "taka", "kartal"],
	"cobra": ["cobra", "sucuri", "snake", "rattlesnake", "víbora", "viper", "naja", "jiboia", "serpente", "taniwha", "anaconda"],
	"touro": ["touro", "bull", "bisão", "bison", "búfalo", "buffalo", "minotauro", "toro", "byk", "mustang", "tur "],
	"urso": ["urso", "bear", "medved", "orso", "oso", "kuma", "grizzly", "golden bear"],
	"tubarao": ["tubarão", "tubarao", "shark", "barracuda", "maré", "tide", "saltwater", "harbor", "harbour", "bayou", "gulf", "docklands", "mangue",
		"pororoca", "akula", "tasman", "maritime"],
	"escorpiao": ["escorpião", "escorpiao", "scorpion", "skorpion", "badlands", "mesa", "deserto", "desert", "caatinga", "sertão", "red centre", "outback"],
	"felino": ["pantera", "panther", "jaguar", "onça", "onca", "tigre", "tiger", "lince", "lynx", "rys", "puma", "leopard", "bars", "cerrado", "tigr"],
	"punho": ["punho", "fist", "martelo", "hammer", "molot", "bigorna", "anvil", "iron", "aço", "steel", "forge", "forja", "ferro", "granito", "granite",
		"brickyard", "steelworks", "rust", "copper", "ironbound", "ironbark", "ironside", "ironbridge", "black country", "grindhouse", "kremen", "punch"],
	"elmo": ["spartan", "gladius", "coliseu", "legado", "vanguarda", "sentinela", "bastião", "fortaleza", "muralha", "centurião", "legião", "saxon",
		"viking", "varyag", "vityaz", "guerreiro", "warrior", "rubezh", "bogatyr", "clã", "clan", "quilombo", "tribo"],
	"kabuto": ["samurai", "ronin", "shinsei", "tenka", "bushido", "shogun", "katana", "dojo", "kensei", "hwarang", "musashi"],
	"coroa": ["king", "rei", "royal", "coroa", "korol", "imperial", "monarca", "império", "kingsway", "albion", "crown", "reino", "tsar"],
	"raio": ["trov", "thunder", "raio", "relâmpago", "storm", "shtorm", "tempest", "furac", "ciclone", "redline", "faísca", "spark", "volt", "grom",
		"zarya", "brasa", "alfa", "nova era"],
	"montanha": ["montanha", "mountain", "rocky", "alps", "ural", "kavkaz", "sierra", "highland", "big sky", "ruapehu", "hoverla", "karpaty", "gunib",
		"atlas", "pennine", "moorland", "tundra", "taiga", "sibir", "baikal", "polyus", "timberline", "andi", "khunzakh", "serra", "pico", "cascade",
		"laurentian", "yukon", "kauri", "pounamu", "jequitibá", "aroeira", "raiz", "sever", "polar", "kedr"],
	"fenix": ["fênix", "fenix", "phoenix", "aurora", "sol ", "sun", "vulc", "fogo", "fire", "chama", "flame", "nascente", "zênite", "hélios", "amur"],
}

static var _cache := {}


## O símbolo da equipe: o escolhido (`Team.logo_icon`) ou o que o nome pede.
static func icon_of(t: Team) -> String:
	if t == null:
		return "punho"
	if t.logo_icon >= 0 and t.logo_icon < ICONS.size():
		return String(ICONS[t.logo_icon])
	return icon_for_name(t.name)


static func icon_for_name(n0: String) -> String:
	var n := " " + n0.to_lower() + " "
	for g: String in ICON_WORDS:
		for k: String in ICON_WORDS[g]:
			if n.contains(k):
				return g
	return String(["punho", "lobo", "aguia", "felino", "touro", "elmo", "raio", "leao"][absi(hash(n0)) % 8])


## A moldura: a escolhida (`Team.logo_style`) ou a que vem do formato antigo do escudo.
static func style_of(t: Team) -> String:
	if t == null:
		return "brasao"
	if t.logo_style >= 0 and t.logo_style < STYLES.size():
		return String(STYLES[t.logo_style])
	return String(["brasao", "monograma", "selo", "octogono", "hexagono", "mascote"][clampi(t.crest_shape, 0, 5)])


# --- Cores -----------------------------------------------------------------------------------

## As cores do logo: o campo (c1), o acabamento (c2), o bicho e a sombra dele, o contorno e o
## detalhe (olho, bico, língua).
static func palette(c1: Color, c2: Color) -> Dictionary:
	var ink := Color("#101014")
	var m := c2
	if UIColors.contrast(c2, c1) < 2.2:
		m = Color("#F4F1EA") if c1.get_luminance() < 0.55 else Color("#18181C")
	var shade := m.darkened(0.3) if m.get_luminance() > 0.25 else m.lightened(0.28)
	var light := m.lightened(0.55) if m.get_luminance() < 0.8 else Color("#FFFFFF")
	var acc := Color("#F2B632")
	if UIColors.contrast(acc, m) < 1.6:
		acc = Color("#D7263D")
	var trim := c2 if UIColors.contrast(c2, c1) >= 1.5 else (Color("#F4F1EA") if c1.get_luminance() < 0.55 else Color("#18181C"))
	return {"c1": c1, "c2": trim, "m": m, "shade": shade, "light": light, "ink": ink, "acc": acc}


static func _h(c: Color) -> String:
	return "#" + c.to_html(false)


# --- Textura ---------------------------------------------------------------------------------

## O logo pronto, rasterizado em `px` (quadrado). `mode`: 0 = só a moldura (miniatura com a sigla),
## 1 = com o símbolo.
static func texture(t: Team, px: int, mode: int = 1) -> Texture2D:
	return texture_for(icon_of(t), style_of(t), t.color1 if t != null else Color("#333333"), t.color2 if t != null else Color("#DDDDDD"), px, mode)


static func texture_for(icon: String, style: String, c1: Color, c2: Color, px: int, mode: int = 1) -> Texture2D:
	var key := "%s|%s|%s|%s|%d|%d" % [icon, style, c1.to_html(false), c2.to_html(false), px, mode]
	if _cache.has(key):
		return _cache[key]
	if _cache.size() > 260:
		_cache.clear()
	var img := Image.new()
	var err := img.load_svg_from_string(svg(icon, style, c1, c2, mode), float(px) / 200.0)
	var tex: Texture2D = null
	if err == OK:
		img.generate_mipmaps()
		tex = ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex


## Onde vão as letras (em 0..1 do quadrado): "arc" = nome em arco (raio, sobe/desce), "band" =
## faixa com o nome, "letters" = sigla grande, "short" = sigla pequena embaixo do símbolo.
static func layout(style: String) -> Dictionary:
	match style:
		"selo":
			return {"arc": 0.375, "arc_fs": 0.095}
		"brasao":
			return {"band": Rect2(0.08, 0.725, 0.84, 0.13), "band_fs": 0.105}
		"mascote":
			return {"band": Rect2(0.05, 0.74, 0.9, 0.14), "band_fs": 0.11}
		"hexagono":
			return {"short": Rect2(0.3, 0.7, 0.4, 0.13), "short_fs": 0.13}
		"octogono":
			return {"band": Rect2(0.15, 0.72, 0.7, 0.12), "band_fs": 0.1}
		"monograma":
			return {"letters": Rect2(0.2, 0.43, 0.6, 0.3), "letters_fs": 0.25}
	return {}


# --- SVG -------------------------------------------------------------------------------------

static func svg(icon: String, style: String, c1: Color, c2: Color, mode: int = 1) -> String:
	var p := palette(c1, c2)
	var s := PackedStringArray()
	s.append('<svg xmlns="http://www.w3.org/2000/svg" width="200" height="200" viewBox="0 0 200 200">')
	s.append(_defs(p))
	var frame := _frame(style, p, mode)
	s.append(frame[0])
	if mode >= 1 and frame[1] is Array:
		var place: Array = frame[1]
		s.append(_icon_svg(icon, p, float(place[0]), float(place[1]), float(place[2])))
	s.append(frame[2])
	s.append("</svg>")
	return "".join(s)


static func _defs(p: Dictionary) -> String:
	var c1: Color = p["c1"]
	var c2: Color = p["c2"]
	return ('<defs><linearGradient id="fld" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="%s"/><stop offset="0.55" stop-color="%s"/><stop offset="1" stop-color="%s"/></linearGradient>' % [_h(c1.lightened(0.18)), _h(c1), _h(c1.darkened(0.32))]
		+ '<radialGradient id="glow" cx="0.5" cy="0.42" r="0.6"><stop offset="0" stop-color="%s"/><stop offset="1" stop-color="%s"/></radialGradient>' % [_h(c1.lightened(0.22)), _h(c1.darkened(0.3))]
		+ '<linearGradient id="met" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="%s"/><stop offset="0.35" stop-color="%s"/><stop offset="0.6" stop-color="%s"/><stop offset="1" stop-color="%s"/></linearGradient>' % [_h(c2.lightened(0.4)), _h(c2), _h(c2.darkened(0.28)), _h(c2.lightened(0.12))]
		+ '<linearGradient id="band" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="%s"/><stop offset="1" stop-color="%s"/></linearGradient></defs>' % [_h(c1.darkened(0.15)), _h(c1.darkened(0.45))])


## [o que vai antes do símbolo, onde vai o símbolo [cx, cy, lado] ou null, o que vai por cima].
static func _frame(style: String, p: Dictionary, mode: int) -> Array:
	var ink := _h(p["ink"])
	var c2 := _h(p["c2"])
	var c1d := _h((p["c1"] as Color).darkened(0.45))
	var gloss := '<path d="%s" fill="#FFFFFF" fill-opacity="0.07"/>'
	match style:
		"selo":
			var a := '<circle cx="100" cy="100" r="98" fill="%s"/><circle cx="100" cy="100" r="93" fill="url(#met)"/>' % ink
			a += '<circle cx="100" cy="100" r="86" fill="url(#band)"/><circle cx="100" cy="100" r="86" fill="none" stroke="%s" stroke-width="2"/>' % c2
			a += '<circle cx="100" cy="100" r="62" fill="%s"/><circle cx="100" cy="100" r="59" fill="url(#glow)"/><circle cx="100" cy="100" r="64" fill="none" stroke="%s" stroke-width="2.5"/>' % [ink, c2]
			for sx: float in [-1.0, 1.0]:
				a += _star(100.0 + sx * 74.0, 100.0, 6.0, c2)
			var top := gloss % "M 100 41 A 59 59 0 0 1 159 100 L 141 100 A 41 41 0 0 0 100 59 Z"
			return [a, [100.0, 100.0, 104.0] if mode >= 1 else null, top]
		"brasao":
			var sh := "M 22 14 L 178 14 L 178 92 C 178 140 146 170 100 192 C 54 170 22 140 22 92 Z"
			var inner := "M 31 23 L 169 23 L 169 92 C 169 134 141 160 100 181 C 59 160 31 134 31 92 Z"
			var a := '<path d="%s" fill="%s" stroke="%s" stroke-width="7" stroke-linejoin="round"/><path d="%s" fill="url(#met)"/><path d="%s" fill="url(#fld)"/>' % [sh, ink, ink, sh, inner]
			a += '<path d="M 31 23 L 169 23 L 169 40 L 31 40 Z" fill="%s" fill-opacity="0.35"/>' % c1d
			a += gloss % "M 31 23 L 120 23 L 60 160 C 44 146 31 124 31 92 Z"
			var b := _ribbon(16.0, 184.0, 145.0, 26.0, p)
			return [a, [100.0, 82.0, 116.0] if mode >= 1 else null, b if mode >= 1 else ""]
		"mascote":
			var a := '<circle cx="100" cy="90" r="80" fill="%s"/><circle cx="100" cy="90" r="75" fill="url(#met)"/><circle cx="100" cy="90" r="68" fill="url(#glow)"/>' % ink
			a += '<path d="M 100 22 L 108 30 L 92 30 Z" fill="%s"/>' % c2
			var b := _ribbon(8.0, 192.0, 148.0, 30.0, p)
			return [a, [100.0, 84.0, 134.0] if mode >= 1 else null, b if mode >= 1 else ""]
		"hexagono":
			var hx := "M 100 4 L 184 52 L 184 148 L 100 196 L 16 148 L 16 52 Z"
			var hi := "M 100 15 L 175 58 L 175 142 L 100 185 L 25 142 L 25 58 Z"
			var a := '<path d="%s" fill="%s" stroke="%s" stroke-width="6" stroke-linejoin="round"/><path d="%s" fill="url(#met)"/>' % [hx, ink, ink, hx]
			a += '<path d="%s" fill="url(#fld)"/>' % hi
			a += '<path d="M 25 128 L 100 104 L 175 128 L 175 142 L 100 185 L 25 142 Z" fill="%s"/>' % ink
			a += '<path d="M 25 132 L 100 109 L 175 132 L 175 142 L 100 185 L 25 142 Z" fill="url(#met)"/>'
			a += '<path d="M 25 140 L 100 117 L 175 140 L 175 142 L 100 185 L 25 142 Z" fill="url(#band)"/>'
			a += gloss % "M 100 15 L 175 58 L 175 75 L 25 120 L 25 58 Z"
			return [a, [100.0, 76.0, 108.0] if mode >= 1 else null, ""]
		"octogono":
			var o1 := _oct(100.0, 100.0, 97.0)
			var o2 := _oct(100.0, 100.0, 90.0)
			var o3 := _oct(100.0, 100.0, 80.0)
			var o4 := _oct(100.0, 100.0, 76.0)
			var a := '<path d="%s" fill="%s"/><path d="%s" fill="url(#met)"/><path d="%s" fill="%s"/><path d="%s" fill="url(#glow)"/>' % [o1, ink, o2, o3, ink, o4]
			# A grade do octógono por trás do símbolo.
			for k in 7:
				var x := 40.0 + k * 20.0
				a += '<line x1="%.1f" y1="30" x2="%.1f" y2="170" stroke="%s" stroke-opacity="0.12" stroke-width="1.2"/>' % [x, x, c2]
			for k in 7:
				var y := 40.0 + k * 20.0
				a += '<line x1="30" y1="%.1f" x2="170" y2="%.1f" stroke="%s" stroke-opacity="0.12" stroke-width="1.2"/>' % [y, y, c2]
			var b := '<rect x="26" y="142" width="148" height="28" rx="3" fill="%s"/><rect x="29" y="145" width="142" height="22" rx="2" fill="url(#met)"/>' % ink
			return [a, [100.0, 86.0, 112.0] if mode >= 1 else null, b if mode >= 1 else ""]
		"monograma":
			var sh := "M 100 50 L 172 64 L 172 120 C 172 154 140 178 100 194 C 60 178 28 154 28 120 L 28 64 Z"
			var inner := "M 100 59 L 164 71 L 164 120 C 164 148 136 170 100 184 C 64 170 36 148 36 120 L 36 71 Z"
			var a := '<path d="%s" fill="%s" stroke="%s" stroke-width="7" stroke-linejoin="round"/><path d="%s" fill="url(#met)"/><path d="%s" fill="url(#fld)"/>' % [sh, ink, ink, sh, inner]
			a += '<clipPath id="mclip"><path d="%s"/></clipPath><g clip-path="url(#mclip)">' % inner
			for k in 3:
				var x0 := 48.0 + k * 40.0
				a += '<path d="M %.1f 184 L %.1f 59 L %.1f 59 L %.1f 184 Z" fill="#000000" fill-opacity="0.13"/>' % [x0 - 40.0, x0 + 14.0, x0 + 26.0, x0 - 28.0]
			a += "</g>"
			return [a, [100.0, 32.0, 74.0] if mode >= 1 else null, ""]
	return ["", null, ""]


static func _oct(cx: float, cy: float, r: float) -> String:
	var d := ""
	for k in 8:
		var a := PI / 8.0 + k * TAU / 8.0
		d += ("M" if k == 0 else " L") + " %.1f %.1f" % [cx + cos(a) * r, cy + sin(a) * r]
	return d + " Z"


static func _star(cx: float, cy: float, r: float, col: String) -> String:
	var d := ""
	for k in 10:
		var a := -PI / 2.0 + k * PI / 5.0
		var rr := r if k % 2 == 0 else r * 0.42
		d += ("M" if k == 0 else " L") + " %.1f %.1f" % [cx + cos(a) * rr, cy + sin(a) * rr]
	return '<path d="%s Z" fill="%s"/>' % [d, col]


## Faixa de cetim com as pontas dobradas por trás (onde vai o nome).
static func _ribbon(x0: float, x1: float, y: float, h: float, p: Dictionary) -> String:
	var ink := _h(p["ink"])
	var dk := _h((p["c2"] as Color).darkened(0.45))
	var s := ""
	for sd: float in [-1.0, 1.0]:
		var xe := x0 if sd < 0.0 else x1
		var xi := xe - sd * 22.0
		var tail := "M %.1f %.1f L %.1f %.1f L %.1f %.1f L %.1f %.1f L %.1f %.1f Z" % [xi, y + 8.0, xe + sd * 6.0, y + 8.0, xe - sd * 4.0, y + h * 0.5 + 8.0, xe + sd * 6.0, y + h + 8.0, xi, y + h + 8.0]
		s += '<path d="%s" fill="%s" stroke="%s" stroke-width="4" stroke-linejoin="round"/>' % [tail, dk, ink]
		s += '<path d="M %.1f %.1f L %.1f %.1f L %.1f %.1f Z" fill="%s"/>' % [xi, y + h, xi, y + h + 8.0, xi + sd * 10.0, y + h, ink]
	var x0i := x0 + 14.0
	var x1i := x1 - 14.0
	var body := "M %.1f %.1f Q 100 %.1f %.1f %.1f L %.1f %.1f Q 100 %.1f %.1f %.1f Z" % [x0i, y, y - 6.0, x1i, y, x1i, y + h, y + h - 6.0, x0i, y + h]
	s += '<path d="%s" fill="url(#met)" stroke="%s" stroke-width="4" stroke-linejoin="round"/>' % [body, ink]
	s += '<path d="M %.1f %.1f Q 100 %.1f %.1f %.1f" fill="none" stroke="#FFFFFF" stroke-opacity="0.35" stroke-width="2"/>' % [x0i + 4.0, y + 4.0, y - 2.0, x1i - 4.0, y + 4.0]
	return s


# --- Símbolos --------------------------------------------------------------------------------

## Camadas de cada símbolo: [tom, caminho]. Tons: m (o bicho), shade, light, ink (contorno e
## detalhe escuro), acc (olho, bico, língua), c1 (a cor do campo). Os simétricos ("sym") guardam a
## metade da esquerda (x de 0 a 50) e saem espelhados.
const ICON_DEF := {
	"lobo": {"sym": true, "sil": "M 50 26 L 41 27 L 26 4 L 17 33 L 7 44 L 15 50 L 4 60 L 16 65 L 11 76 L 30 85 L 50 96 Z",
		"layers": [
			["m", "M 50 26 L 41 27 L 26 4 L 17 33 L 7 44 L 15 50 L 4 60 L 16 65 L 11 76 L 30 85 L 50 96 Z"],
			["shade", "M 17 33 L 29 47 L 33 70 L 30 85 L 11 76 L 16 65 L 4 60 L 15 50 L 7 44 Z"],
			["ink", "M 39 28 L 27 12 L 23 31 Z"],
			["light", "M 50 33 L 45 36 L 50 54 Z"],
			["light", "M 50 56 L 41 58 L 37 70 L 43 84 L 50 89 Z"],
			["ink", "M 28 47 L 44 50 L 42 55 L 33 53 Z"],
			["acc", "M 33 50 L 41 51 L 40 53 L 34 52 Z"],
			["ink", "M 50 68 L 42 68 L 44 74 L 50 77 Z"],
			["ink", "M 50 80 L 44 82 L 46 84 L 50 83 Z"],
		]},
	"leao": {"sym": true, "sil": "M 50 3 L 39 10 L 29 3 L 25 14 L 13 12 L 15 24 L 3 28 L 11 38 L 1 48 L 11 56 L 3 68 L 15 72 L 11 84 L 25 84 L 27 96 L 39 90 L 50 98 Z",
		"layers": [
			["shade", "M 50 3 L 39 10 L 29 3 L 25 14 L 13 12 L 15 24 L 3 28 L 11 38 L 1 48 L 11 56 L 3 68 L 15 72 L 11 84 L 25 84 L 27 96 L 39 90 L 50 98 Z"],
			["m", "M 50 12 L 40 18 L 32 14 L 30 22 L 21 22 L 23 31 L 14 36 L 20 44 L 13 52 L 21 58 L 16 68 L 26 71 L 25 80 L 35 80 L 38 89 L 50 88 Z"],
			["light", "M 50 22 L 38 24 L 29 34 L 27 50 L 32 65 L 40 78 L 50 82 Z"],
			["m", "M 29 34 L 35 47 L 36 63 L 40 78 L 32 65 L 27 50 Z"],
			["ink", "M 31 44 L 44 46 L 42 51 L 34 49 Z"],
			["acc", "M 35 46 L 42 47 L 41 49 L 36 48 Z"],
			["ink", "M 50 55 L 42 55 L 40 59 L 46 65 L 50 65 Z"],
			["ink", "M 50 70 L 43 74 L 44 76 L 50 73 Z"],
			["ink", "M 50 30 L 47 31 L 48 41 L 50 42 Z"],
		]},
	"aguia": {"sym": true, "sil": "M 50 8 L 43 11 L 39 21 L 38 27 L 30 24 L 3 12 L 9 23 L 3 29 L 11 35 L 5 43 L 15 47 L 9 55 L 21 57 L 19 66 L 31 62 L 39 70 L 38 84 L 44 97 L 50 91 Z",
		"layers": [
			["m", "M 50 36 L 38 27 L 30 24 L 3 12 L 9 23 L 3 29 L 11 35 L 5 43 L 15 47 L 9 55 L 21 57 L 19 66 L 31 62 L 39 70 L 38 84 L 44 97 L 50 91 Z"],
			["shade", "M 38 27 L 30 24 L 3 12 L 9 23 L 3 29 L 11 35 L 21 34 L 31 33 L 40 38 Z"],
			["shade", "M 50 60 L 42 60 L 39 70 L 38 84 L 44 97 L 50 91 Z"],
			["light", "M 50 8 L 43 11 L 39 21 L 40 32 L 50 38 Z"],
			["acc", "M 50 22 L 46 23 L 46 29 L 48 32 L 50 30 Z"],
			["ink", "M 42 18 L 48 19 L 47 22 L 43 21 Z"],
			["ink", "M 29 41 L 18 45 L 30 46 Z"],
			["ink", "M 31 50 L 22 56 L 33 54 Z"],
		]},
	"cobra": {"sym": true, "sil": "M 50 5 L 42 7 L 36 15 L 30 27 L 21 40 L 19 52 L 25 63 L 37 71 L 44 78 L 44 83 L 30 86 L 18 94 L 50 98 Z",
		"layers": [
			["m", "M 50 5 L 42 7 L 36 15 L 30 27 L 21 40 L 19 52 L 25 63 L 37 71 L 44 78 L 44 83 L 30 86 L 18 94 L 50 98 Z"],
			["shade", "M 30 27 L 21 40 L 19 52 L 25 63 L 37 71 L 32 58 L 30 44 L 34 32 Z"],
			["shade", "M 44 83 L 30 86 L 18 94 L 50 98 L 50 92 L 32 91 Z"],
			["light", "M 50 30 L 44 34 L 43 56 L 45 74 L 50 80 Z"],
			["ink", "M 50 40 L 44 41 L 44 43 L 50 42 Z"],
			["ink", "M 50 50 L 44 51 L 44 53 L 50 52 Z"],
			["ink", "M 50 60 L 44 61 L 44 63 L 50 62 Z"],
			["ink", "M 29 42 L 37 37 L 40 48 L 33 53 Z"],
			["acc", "M 32 43 L 36 41 L 37 47 L 34 49 Z"],
			["shade", "M 50 7 L 43 9 L 40 17 L 43 25 L 50 27 Z"],
			["acc", "M 42 15 L 47 16 L 46 19 L 43 18 Z"],
			["ink", "M 44 16 L 45 16 L 45 18 L 44 18 Z"],
			["acc", "M 50 26 L 49 26 L 49 32 L 47 35 L 48 36 L 50 34 Z"],
		]},
	"touro": {"sym": true, "sil": "M 50 25 L 40 28 L 34 32 L 24 31 L 12 24 L 3 6 L 6 21 L 13 32 L 24 39 L 19 41 L 24 47 L 32 49 L 34 63 L 38 80 L 43 91 L 50 93 Z",
		"layers": [
			["light", "M 34 32 L 24 31 L 12 24 L 3 6 L 6 21 L 13 32 L 24 39 L 34 38 Z"],
			["shade", "M 24 31 L 12 24 L 3 6 L 9 20 L 16 28 L 26 34 Z"],
			["m", "M 50 25 L 40 28 L 33 35 L 24 39 L 19 41 L 24 47 L 32 49 L 34 63 L 38 80 L 43 91 L 50 93 Z"],
			["shade", "M 33 35 L 24 39 L 19 41 L 24 47 L 32 49 L 34 63 L 38 80 L 36 60 L 37 44 Z"],
			["ink", "M 50 25 L 44 27 L 46 34 L 50 31 Z"],
			["ink", "M 34 51 L 45 55 L 43 59 L 36 57 Z"],
			["acc", "M 37 54 L 43 56 L 42 57 L 38 56 Z"],
			["light", "M 50 69 L 42 71 L 39 83 L 44 92 L 50 93 Z"],
			["ink", "M 44 81 L 48 81 L 47 86 L 44 85 Z"],
		]},
	"urso": {"sym": true, "sil": "M 50 17 L 38 18 C 34 8 18 6 16 18 C 14 26 20 30 22 30 L 18 42 L 17 58 L 23 72 L 35 84 L 50 89 Z",
		"layers": [
			["m", "M 50 17 L 38 18 C 34 8 18 6 16 18 C 14 26 20 30 22 30 L 18 42 L 17 58 L 23 72 L 35 84 L 50 89 Z"],
			["ink", "M 31 17 C 29 12 22 13 22 19 C 22 23 26 25 28 24 Z"],
			["shade", "M 22 30 L 18 42 L 17 58 L 23 72 L 35 84 L 30 68 L 28 50 L 30 34 Z"],
			["light", "M 50 56 L 40 58 L 35 69 L 41 80 L 50 82 Z"],
			["ink", "M 50 58 L 42 58 L 43 64 L 50 67 Z"],
			["ink", "M 33 44 L 43 46 L 41 50 L 34 49 Z"],
			["acc", "M 36 46 L 41 47 L 40 48 L 37 48 Z"],
			["ink", "M 50 72 L 44 75 L 45 76 L 50 74 Z"],
		]},
	"tubarao": {"sym": false, "sil": "M 97 50 L 82 38 L 63 34 L 52 6 L 44 34 L 25 40 L 5 21 L 12 49 L 3 74 L 22 59 L 44 67 L 50 78 L 58 67 L 72 67 L 87 59 L 93 56 Z",
		"layers": [
			["m", "M 97 50 L 82 38 L 63 34 L 52 6 L 44 34 L 25 40 L 5 21 L 12 49 L 3 74 L 22 59 L 44 67 L 50 78 L 58 67 L 72 67 L 87 59 L 93 56 Z"],
			["shade", "M 63 34 L 52 6 L 44 34 Z"],
			["shade", "M 25 40 L 5 21 L 12 49 L 3 74 L 22 59 L 18 50 Z"],
			["light", "M 22 58 L 44 64 L 72 64 L 86 58 L 72 55 L 44 56 Z"],
			["ink", "M 95 52 L 80 60 L 74 58 L 86 54 Z"],
			["light", "M 91 54 L 89 57 L 87 55 L 85 58 L 83 56 L 81 59 L 80 57 L 89 53 Z"],
			["ink", "M 79 42 L 85 44 L 80 46 Z"],
			["ink", "M 66 44 L 64 54 L 66 54 L 68 44 Z"],
			["ink", "M 61 44 L 59 54 L 61 54 L 63 44 Z"],
		]},
	"escorpiao": {"sym": true, "sil": "M 50 2 L 44 6 L 45 14 L 41 20 L 42 30 L 38 36 L 30 38 L 22 32 L 14 34 L 6 26 L 4 14 L 10 4 L 16 12 L 18 20 L 24 24 L 30 28 L 38 30 L 40 42 L 26 44 L 22 50 L 36 50 L 22 58 L 24 64 L 37 58 L 26 70 L 30 74 L 40 66 L 42 76 L 50 80 Z",
		"layers": [
			["m", "M 50 2 L 44 6 L 45 14 L 41 20 L 42 30 L 38 36 L 30 38 L 22 32 L 14 34 L 6 26 L 4 14 L 10 4 L 16 12 L 18 20 L 24 24 L 30 28 L 38 30 L 40 42 L 26 44 L 22 50 L 36 50 L 22 58 L 24 64 L 37 58 L 26 70 L 30 74 L 40 66 L 42 76 L 50 80 Z"],
			["shade", "M 14 34 L 6 26 L 4 14 L 10 4 L 12 16 L 16 24 Z"],
			["shade", "M 50 40 L 42 44 L 40 60 L 42 76 L 50 80 Z"],
			["light", "M 50 42 L 46 46 L 46 70 L 50 74 Z"],
			["acc", "M 50 2 L 46 5 L 47 10 L 50 12 Z"],
			["ink", "M 41 34 L 45 34 L 44 37 Z"],
		]},
	"felino": {"sym": true, "sil": "M 50 23 L 38 22 L 30 9 L 17 9 L 15 25 L 13 40 L 9 52 L 17 64 L 25 76 L 37 86 L 50 90 Z",
		"layers": [
			["m", "M 50 23 L 38 22 L 30 9 L 17 9 L 15 25 L 13 40 L 9 52 L 17 64 L 25 76 L 37 86 L 50 90 Z"],
			["ink", "M 28 13 L 20 13 L 19 24 L 27 20 Z"],
			["shade", "M 15 25 L 13 40 L 9 52 L 17 64 L 25 76 L 37 86 L 29 70 L 25 52 L 21 36 Z"],
			["ink", "M 50 25 L 46 26 L 48 38 L 50 40 Z"],
			["ink", "M 38 25 L 35 27 L 40 35 Z"],
			["ink", "M 26 43 L 42 46 L 40 52 L 31 50 Z"],
			["acc", "M 30 45 L 41 47 L 40 50 L 32 49 Z"],
			["ink", "M 36 46 L 37 46 L 37 50 L 36 50 Z"],
			["light", "M 50 62 L 42 62 L 34 70 L 40 82 L 50 84 Z"],
			["ink", "M 50 57 L 44 57 L 46 62 L 50 64 Z"],
			["ink", "M 50 68 L 40 69 L 40 78 L 50 80 Z"],
			["light", "M 44 69 L 41 69 L 42 78 Z"],
			["ink", "M 22 58 L 28 60 L 24 62 Z"],
		]},
	"punho": {"sym": false, "sil": "M 24 16 C 24 10 30 8 36 8 L 70 8 C 77 8 80 12 80 18 L 82 56 C 82 63 78 68 72 70 L 72 94 L 30 94 L 30 72 C 22 70 18 64 18 56 L 18 34 C 18 26 22 22 24 22 Z",
		"layers": [
			["m", "M 24 16 C 24 10 30 8 36 8 L 70 8 C 77 8 80 12 80 18 L 82 56 C 82 63 78 68 72 70 L 72 94 L 30 94 L 30 72 C 22 70 18 64 18 56 L 18 34 C 18 26 22 22 24 22 Z"],
			["shade", "M 80 18 L 82 56 C 82 63 78 68 72 70 L 72 94 L 64 94 L 64 68 C 72 64 74 58 74 50 L 72 14 Z"],
			["light", "M 30 12 L 66 12 C 70 12 72 14 72 16 L 30 18 Z"],
			["ink", "M 37 12 L 39 12 L 39 40 L 37 40 Z"],
			["ink", "M 51 12 L 53 12 L 53 40 L 51 40 Z"],
			["ink", "M 65 12 L 67 12 L 67 40 L 65 40 Z"],
			["shade", "M 18 40 C 30 40 50 42 58 46 C 62 50 60 56 54 58 C 44 58 28 58 18 56 Z"],
			["ink", "M 20 42 C 32 42 50 44 57 47 L 56 48 C 48 46 32 44 20 44 Z"],
			["acc", "M 28 72 L 74 72 L 74 84 L 28 84 Z"],
			["ink", "M 28 72 L 74 72 L 74 74 L 28 74 Z"],
			["ink", "M 28 82 L 74 82 L 74 84 L 28 84 Z"],
		]},
	"elmo": {"sym": true, "sil": "M 50 1 L 30 5 L 17 15 L 24 21 L 33 20 L 22 33 L 17 55 L 21 80 L 35 94 L 44 88 L 46 60 L 50 60 Z",
		"layers": [
			["acc", "M 50 1 L 30 5 L 17 15 L 24 21 L 50 17 Z"],
			["ink", "M 30 5 L 24 9 L 28 18 Z"],
			["ink", "M 38 3 L 34 5 L 37 17 L 40 17 Z"],
			["m", "M 50 15 L 35 19 L 22 33 L 17 55 L 21 80 L 35 94 L 44 88 L 46 60 L 50 60 Z"],
			["shade", "M 22 33 L 17 55 L 21 80 L 35 94 L 29 76 L 27 52 L 30 36 Z"],
			["light", "M 50 18 L 41 21 L 35 30 L 46 26 L 50 26 Z"],
			["ink", "M 24 45 L 50 44 L 50 53 L 46 53 L 46 88 L 44 88 L 43 56 L 28 57 Z"],
			["shade", "M 50 26 L 47 27 L 47 43 L 50 43 Z"],
		]},
	"kabuto": {"sym": true, "sil": "M 47 34 L 36 22 L 20 6 L 14 1 L 22 14 L 31 28 L 30 40 L 22 52 L 7 62 L 9 69 L 24 63 L 9 74 L 13 80 L 28 72 L 33 86 L 43 92 L 50 92 Z",
		"layers": [
			["acc", "M 47 34 L 36 22 L 20 6 L 14 1 L 22 14 L 31 28 L 44 38 Z"],
			["m", "M 50 24 L 37 28 L 29 38 L 26 52 L 50 52 Z"],
			["shade", "M 37 28 L 29 38 L 26 52 L 33 52 L 33 40 Z"],
			["ink", "M 50 24 L 47 25 L 47 52 L 50 52 Z"],
			["acc", "M 50 30 L 45 33 L 47 40 L 50 42 Z"],
			["m", "M 26 52 L 7 62 L 9 69 L 24 63 L 9 74 L 13 80 L 28 72 L 31 56 Z"],
			["shade", "M 24 63 L 9 74 L 13 80 L 28 72 L 26 62 Z"],
			["ink", "M 50 54 L 32 55 L 31 70 L 36 84 L 44 90 L 50 90 Z"],
			["light", "M 50 74 L 40 74 L 41 77 L 50 77 Z"],
			["shade", "M 47 58 L 36 59 L 35 64 L 46 64 Z"],
		]},
	"coroa": {"sym": true, "sil": "M 50 14 L 42 26 L 34 46 L 22 24 L 18 30 L 20 70 L 16 74 L 16 90 L 50 90 Z",
		"layers": [
			["m", "M 50 14 L 42 26 L 34 46 L 22 24 L 18 30 L 20 70 L 50 70 Z"],
			["shade", "M 22 24 L 18 30 L 20 70 L 28 70 L 26 40 Z"],
			["light", "M 50 18 L 44 28 L 40 44 L 50 30 Z"],
			["m", "M 16 72 L 50 72 L 50 90 L 16 90 Z"],
			["shade", "M 16 84 L 50 84 L 50 90 L 16 90 Z"],
			["acc", "M 50 75 L 45 81 L 50 87 L 55 81 Z"],
			["acc", "M 30 77 L 27 81 L 30 85 L 33 81 Z"],
			["acc", "M 50 52 L 46 58 L 50 64 L 54 58 Z"],
			["ink", "M 16 70 L 50 70 L 50 72 L 16 72 Z"],
		]},
	"raio": {"sym": false, "sil": "M 62 3 L 22 54 L 46 54 L 32 97 L 80 38 L 55 38 L 72 3 Z",
		"layers": [
			["m", "M 62 3 L 22 54 L 46 54 L 32 97 L 80 38 L 55 38 L 72 3 Z"],
			["shade", "M 72 3 L 55 38 L 80 38 L 32 97 L 50 46 L 34 46 L 62 3 Z"],
			["light", "M 62 6 L 30 49 L 36 49 L 64 9 Z"],
			["acc", "M 14 18 L 20 22 L 16 24 Z"],
			["acc", "M 84 64 L 92 66 L 86 70 Z"],
			["acc", "M 88 16 L 94 12 L 92 20 Z"],
		]},
	"montanha": {"sym": false, "sil": "M 2 88 L 30 40 L 40 52 L 58 14 L 78 46 L 86 38 L 98 88 Z",
		"layers": [
			["acc", "M 78 30 m -12 0 a 12 12 0 1 0 24 0 a 12 12 0 1 0 -24 0 Z"],
			["m", "M 2 88 L 30 40 L 40 52 L 58 14 L 78 46 L 86 38 L 98 88 Z"],
			["shade", "M 58 14 L 78 46 L 86 38 L 98 88 L 62 88 L 64 52 Z"],
			["shade", "M 30 40 L 40 52 L 34 88 L 22 88 L 32 56 Z"],
			["light", "M 58 14 L 48 34 L 54 30 L 58 36 L 63 30 L 68 31 Z"],
			["light", "M 30 40 L 23 52 L 28 50 L 32 54 L 36 47 Z"],
			["c1", "M 2 88 L 98 88 L 98 92 L 2 92 Z"],
		]},
	"fenix": {"sym": true, "sil": "M 50 10 L 46 20 L 45 34 L 38 30 L 26 12 L 21 2 L 21 18 L 13 10 L 13 26 L 5 22 L 9 38 L 1 40 L 11 50 L 25 54 L 38 58 L 42 70 L 33 80 L 39 82 L 30 96 L 44 88 L 50 98 Z",
		"layers": [
			["acc", "M 50 60 L 42 70 L 33 80 L 39 82 L 30 96 L 44 88 L 50 98 Z"],
			["m", "M 46 44 L 38 30 L 26 12 L 21 2 L 21 18 L 13 10 L 13 26 L 5 22 L 9 38 L 1 40 L 11 50 L 25 54 L 38 58 L 44 62 Z"],
			["shade", "M 38 30 L 26 12 L 21 2 L 21 18 L 13 10 L 13 26 L 5 22 L 9 38 L 20 40 L 30 44 L 42 48 Z"],
			["m", "M 50 18 L 45 24 L 44 46 L 42 62 L 50 70 Z"],
			["light", "M 50 30 L 47 34 L 47 58 L 50 64 Z"],
			["acc", "M 50 10 L 46 20 L 50 18 Z"],
			["ink", "M 46 25 L 49 25 L 48 27 Z"],
		]},
}


## O símbolo em SVG, centrado em (cx, cy) com lado `side` (o desenho é 100x100).
static func _icon_svg(icon: String, p: Dictionary, cx: float, cy: float, side: float) -> String:
	var d: Dictionary = ICON_DEF.get(icon, ICON_DEF["punho"])
	var k := side / 100.0
	var ink := _h(p["ink"])
	var out := '<g transform="translate(%.2f %.2f) scale(%.4f)">' % [cx - side * 0.5, cy - side * 0.5, k]
	var halves := ['<g>', '<g transform="translate(100 0) scale(-1 1)">'] if bool(d["sym"]) else ['<g>']
	# Contorno grosso por fora (o "keyline" dos logos de esporte), depois as camadas.
	for hv: String in halves:
		out += hv + '<path d="%s" fill="%s" stroke="%s" stroke-width="7" stroke-linejoin="round"/></g>' % [d["sil"], ink, ink]
	for hv: String in halves:
		out += hv
		for l: Array in d["layers"]:
			out += '<path d="%s" fill="%s"/>' % [l[1], _h(p.get(String(l[0]), p["m"]))]
		out += "</g>"
	return out + "</g>"
