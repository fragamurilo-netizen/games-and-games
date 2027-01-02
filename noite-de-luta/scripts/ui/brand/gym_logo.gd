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
## Os novos entram no fim (o save guarda o índice em `Team.logo_icon`).
const ICONS := ["lobo", "leao", "aguia", "cobra", "touro", "urso", "tubarao", "escorpiao", "felino", "punho", "elmo",
	"kabuto", "coroa", "raio", "montanha", "fenix", "dragao", "bulldog", "espadas", "tigre",
	"coruja", "labareda", "rino", "lotus", "corvo", "orbita", "tridente", "louva", "vespa", "cavalo", "oni", "bisao", "estrela", "mar", "gema", "torre"]
const ICON_NAMES := {"lobo": "Lobo", "leao": "Leão", "aguia": "Águia", "cobra": "Cobra", "touro": "Touro", "urso": "Urso",
	"tubarao": "Tubarão", "escorpiao": "Escorpião", "felino": "Onça", "punho": "Luva", "elmo": "Elmo", "kabuto": "Samurai",
	"coroa": "Coroa", "raio": "Raio", "montanha": "Montanha", "fenix": "Fênix", "dragao": "Dragão", "bulldog": "Buldogue",
	"espadas": "Espadas", "tigre": "Tigre",
	"coruja": "Coruja", "labareda": "Chama", "rino": "Rinoceronte", "lotus": "Lótus", "corvo": "Corvo", "orbita": "Órbita", "tridente": "Tridente", "louva": "Louva-a-deus", "vespa": "Vespa", "cavalo": "Cavalo", "oni": "Máscara", "bisao": "Bisão", "estrela": "Estrela", "mar": "Onda", "gema": "Cristal", "torre": "Fortaleza"}
## As molduras.
const STYLES := ["selo", "brasao", "mascote", "hexagono", "octogono", "monograma", "asas"]
# Novos perfis são opt-in. STYLES conserva os índices de sorteio de mundos legados.
const EDIT_STYLES := STYLES + ["raio", "vitoria", "arena", "sol", "placa"]
const STYLE_NAMES := {"selo": "Selo", "brasao": "Brasão", "mascote": "Mascote", "hexagono": "Hexágono", "octogono": "Octógono",
	"monograma": "Monograma", "asas": "Asas", "raio":"Raio", "vitoria":"Vitória", "arena":"Arena", "sol":"Poente", "placa":"Placa"}
## As marcas de liga, da organização inventada pelo presidente (1.54; ver OrgEmblems.mark_svg): a
## sigla numa forma chapada, como as marcas das ligas de verdade. O mesmo `Team.logo_style`
## escolhe entre elas quando a equipe é uma organização.
const ORG_STYLES := ["liga_octogono", "liga_escudo", "liga_faixa", "liga_circulo",
	"liga_losango", "liga_hexagono", "liga_sprint", "liga_podio", "liga_ponte", "liga_falco", "liga_sol", "liga_anel"]
const ORG_STYLE_NAMES := {"liga_octogono": "Octógono", "liga_escudo": "Escudo", "liga_faixa": "Faixa", "liga_circulo": "Círculo",
	"liga_losango":"Losango", "liga_hexagono":"Hexágono", "liga_sprint":"Sprint", "liga_podio":"Pódio",
	"liga_ponte":"Viaduto", "liga_falco":"Falcão", "liga_sol":"Sol", "liga_anel":"Órbita"}

## O símbolo pelo nome da equipe (como as academias de verdade: o bicho ou a coisa do nome).
const ICON_WORDS := {
	"coruja": ["coruja", "owl"],
	"labareda": ["chama", "flame"],
	"rino": ["rhino", "rinoceronte"],
	"lotus": ["lotus", "lótus"],
	"corvo": ["corvo", "raven", "gralha"],
	"orbita": ["orbital", "órbita", "cosmos"],
	"tridente": ["tridente", "trident", "neptune", "netuno"],
	"louva": ["louva", "mantis"],
	"vespa": ["vespa", "wasp", "hornet", "abelha"],
	"cavalo": ["cavalo", "equino", "mustang", "horse"],
	"oni": ["oni ", "máscara", "mask"],
	"bisao": ["bisão", "bison", "bisao"],
	"estrela": ["estrela", "star ", "astra"],
	"mar": ["onda", "oceano", "surf", "wave"],
	"gema": ["cristal", "gema", "diamante"],
	"torre": ["torre", "torres", "castelo"],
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
	"tigre": ["tigre", "tiger", "tigr", "bengal"],
	"felino": ["pantera", "panther", "jaguar", "onça", "onca", "jaguatirica", "lince", "lynx", "rys", "puma", "leopard", "bars", "cerrado"],
	"dragao": ["dragão", "dragao", "dragon", "drakon", "ryu", "wyvern", "serpe", "taniwha"],
	"bulldog": ["bulldog", "buldogue", "pitbull", "mastiff", "bulldogue", "rottweiler", "black shuck", " dog"],
	"espadas": ["gladius", "cimitarra", "espada", "sword", "katana", "sabre", "blade", "lâmina", "legião", "legion", "templário", "templar", "cavaleiro", "knight"],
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


## As molduras que a equipe pode usar: as de liga para a organização do presidente.
static func styles_for(t: Team) -> Array:
	return ORG_STYLES if t != null and t.kind == "organizacao" else EDIT_STYLES


static func is_league(style: String) -> bool:
	return ORG_STYLES.has(style)


## A forma da marca de liga (OrgEmblems.MARK_FRAMES) de uma moldura de liga.
static func league_frame(style: String) -> String:
	return style.trim_prefix("liga_")


static func style_name(style: String) -> String:
	return String(ORG_STYLE_NAMES.get(style, STYLE_NAMES.get(style, style)))


## A moldura: a escolhida (`Team.logo_style`) ou a que vem do formato antigo do escudo.
static func style_of(t: Team) -> String:
	if t == null:
		return "brasao"
	if t.kind == "organizacao":
		return String(ORG_STYLES[posmod(t.logo_style, ORG_STYLES.size())]) if t.logo_style >= 0 else "liga_octogono"
	if t.logo_style >= 0 and t.logo_style < EDIT_STYLES.size():
		return String(EDIT_STYLES[t.logo_style])
	return String(["brasao", "monograma", "selo", "octogono", "hexagono", "mascote"][clampi(t.crest_shape, 0, 5)])


# --- Cores -----------------------------------------------------------------------------------

## As cores do logo: o campo (c1), o acabamento (c2), o bicho e a sombra dele, o contorno e o
## detalhe (olho, bico, língua).
static func palette(c1: Color, c2: Color) -> Dictionary:
	var ink := Color("#101014")
	var m := c2
	if UIColors.contrast(c2, c1) < 2.2:
		m = Color("#F4F1EA") if c1.get_luminance() < 0.55 else Color("#18181C")
	# Bicho preto: um grafite, para a sombra (mais escura) e a luz aparecerem.
	if m.get_luminance() < 0.08:
		m = Color("#3A3B42")
	var shade := m.darkened(0.3) if m.get_luminance() > 0.25 else m.darkened(0.42)
	var light := m.lightened(0.55) if m.get_luminance() < 0.8 else Color("#FFFFFF")
	var acc := Color("#F2B632")
	if UIColors.contrast(acc, m) < 1.6:
		acc = Color("#D7263D")
	var trim := c2 if UIColors.contrast(c2, c1) >= 1.5 else (Color("#F4F1EA") if c1.get_luminance() < 0.55 else Color("#18181C"))
	var deep := shade.darkened(0.35) if m.get_luminance() > 0.25 else m.darkened(0.45)
	if UIColors.contrast(deep, m) < 1.3:
		deep = ink.lightened(0.15)
	var gold := Color("#E7B84A")
	if UIColors.contrast(gold, c1) < 1.4:
		gold = Color("#F6E2A0") if c1.get_luminance() < 0.55 else Color("#8A6516")
	return {"c1": c1, "c2": trim, "m": m, "mid": m.lerp(shade, 0.5), "shade": shade, "deep": deep, "light": light, "ink": ink,
		"acc": acc, "white": Color("#FFFFFF") if m.get_luminance() < 0.85 else Color("#F2EEE4"), "gold": gold}


static func _h(c: Color) -> String:
	return "#" + c.to_html(false)


# --- Textura ---------------------------------------------------------------------------------

## O logo pronto, rasterizado em `px` (quadrado). `mode`: 0 = só a moldura (miniatura com a sigla),
## 1 = com o símbolo.
static func texture(t: Team, px: int, mode: int = 1) -> Texture2D:
	if t != null and not t.logo_art.is_empty():
		return LogoArt.of_team(t, px, 2 if mode > 0 else 0)
	if t != null and is_league(style_of(t)):
		return OrgEmblems.mark_texture(t.short.to_upper(), league_frame(style_of(t)), t.color1, t.color2, px)
	return texture_for(icon_of(t), style_of(t), t.color1 if t != null else Color("#333333"), t.color2 if t != null else Color("#DDDDDD"), px, mode)


static func texture_for(icon: String, style: String, c1: Color, c2: Color, px: int, mode: int = 1) -> Texture2D:
	if is_league(style):
		# Marca de liga sem a sigla: 1,2 de largura por 1 de altura (`px` é a altura).
		return OrgEmblems.mark_texture("", league_frame(style), c1, c2, px)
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
		"raio", "arena":
			return {"short": Rect2(0.28, 0.682, 0.44, 0.14), "short_fs": 0.138}
		"vitoria", "placa", "asas":
			return {"band": Rect2(0.13, 0.735, 0.74, 0.13), "band_fs": 0.105}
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
		+ '<linearGradient id="gls" x1="0" y1="0" x2="0.35" y2="1"><stop offset="0" stop-color="#FFFFFF" stop-opacity="0.30"/><stop offset="0.42" stop-color="#FFFFFF" stop-opacity="0.06"/><stop offset="0.6" stop-color="#000000" stop-opacity="0"/><stop offset="1" stop-color="#000000" stop-opacity="0.22"/></linearGradient>'
		+ '<linearGradient id="band" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="%s"/><stop offset="1" stop-color="%s"/></linearGradient></defs>' % [_h(c1.darkened(0.15)), _h(c1.darkened(0.45))])


## [o que vai antes do símbolo, onde vai o símbolo [cx, cy, lado] ou null, o que vai por cima].
## Cada moldura tem contorno grosso, aro de metal com luz, filete na cor de acabamento, rebites ou
## estrelas e um brilho de vidro por cima do campo.
static func _frame(style: String, p: Dictionary, mode: int) -> Array:
	var ink := _h(p["ink"])
	var c2 := _h(p["c2"])
	var c1d := _h((p["c1"] as Color).darkened(0.45))
	var gloss := '<path d="%s" fill="#FFFFFF" fill-opacity="0.08"/>'
	var crests := {
		"raio":"M9 27H191L159 72H186L138 130H166L100 195L34 130H62L14 72H41Z",
		"vitoria":"M7 15L48 41L100 7L152 41L193 15L172 146L100 196L28 146Z",
		"arena":"M10 55Q100 -35 190 55V152Q100 218 10 152Z",
		"sol":"M7 121A93 93 0 0 1 193 121ZM13 131H187L181 144H19ZM28 154H172L158 167H42ZM57 177H143L121 190H79Z",
		"placa":"M8 24H50L63 9H137L150 24H192V166H147L132 185H68L53 166H8Z"}
	if style in crests:
		var path: String = crests[style]
		var back := '<path d="%s" stroke="%s" stroke-width="5" stroke-linejoin="round" fill="url(#met)"/>' % [path, ink]
		if style == "sol":
			back += '<path d="M13 120A87 87 0 0 1 187 120Z" fill="url(#fld)"/>'
			return [back, [100.0, 87.0, 148.0], ""]
		back += '<path d="%s" transform="translate(9 9) scale(.91)" stroke="%s" stroke-width="3" fill="url(#glow)"/>' % [path, ink]
		back += '<path d="M43 53L100 76L157 53L100 108ZM47 84L100 109L153 84L100 128Z" fill="%s" opacity=".22"/>' % c2
		var ribbon := style in ["vitoria", "placa"]
		var overlay := _ribbon(18.0, 182.0, 147.0, 26.0, p) if ribbon else ""
		return [back, [100.0, 91.0 if ribbon else 82.0, 120.0 if ribbon else 109.0], overlay]
	match style:
		"avulso":
			return ["", [100.0, 100.0, 178.0], ""]
		"selo":
			var a := '<circle cx="100" cy="100" r="98" fill="%s"/><circle cx="100" cy="100" r="94" fill="url(#met)"/>' % ink
			a += '<circle cx="100" cy="100" r="94" fill="none" stroke="#FFFFFF" stroke-opacity="0.35" stroke-width="1.2"/>'
			a += '<circle cx="100" cy="100" r="88" fill="%s"/><circle cx="100" cy="100" r="86" fill="url(#band)"/>' % ink
			a += '<circle cx="100" cy="100" r="83" fill="none" stroke="%s" stroke-opacity="0.55" stroke-width="0.9" stroke-dasharray="2.2 2.6"/>' % c2
			a += '<circle cx="100" cy="100" r="66" fill="%s"/><circle cx="100" cy="100" r="63.5" fill="url(#met)"/>' % ink
			a += '<circle cx="100" cy="100" r="60" fill="%s"/><circle cx="100" cy="100" r="58.5" fill="url(#glow)"/>' % ink
			a += _rays(100.0, 100.0, 58.0, 24, p)
			for sx: float in [-1.0, 1.0]:
				a += _star(100.0 + sx * 75.0, 100.0, 6.5, ink)
				a += _star(100.0 + sx * 75.0, 100.0, 5.0, c2)
			var top := gloss % "M 100 41.5 A 58.5 58.5 0 0 1 158.5 100 L 140 100 A 40 40 0 0 0 100 60 Z"
			return [a, [100.0, 100.0, 102.0] if mode >= 1 else null, top]
		"brasao":
			var sh := "M 22 14 L 178 14 L 178 92 C 178 140 146 170 100 192 C 54 170 22 140 22 92 Z"
			var mid := "M 28 20 L 172 20 L 172 92 C 172 136 143 163 100 185 C 57 163 28 136 28 92 Z"
			var inner := "M 33 25 L 167 25 L 167 92 C 167 132 140 158 100 179 C 60 158 33 132 33 92 Z"
			var a := '<path d="%s" fill="%s" stroke="%s" stroke-width="7" stroke-linejoin="round"/><path d="%s" fill="url(#met)"/>' % [sh, ink, ink, sh]
			a += '<path d="%s" fill="none" stroke="#FFFFFF" stroke-opacity="0.35" stroke-width="1.2"/>' % sh
			a += '<path d="%s" fill="%s"/><path d="%s" fill="url(#fld)"/>' % [mid, ink, inner]
			a += _rays_clip("bcl", inner, 100.0, 92.0, 120.0, 18, p)
			a += '<path d="M 33 25 L 167 25 L 167 44 L 33 44 Z" fill="%s" fill-opacity="0.55"/>' % c1d
			a += '<path d="M 33 44 L 167 44" stroke="%s" stroke-width="1.6"/>' % c2
			for k in 3:
				a += _star(76.0 + k * 24.0, 34.5, 4.6, c2)
			a += gloss % "M 33 25 L 120 25 L 60 158 C 44 146 33 124 33 92 Z"
			for sx: float in [26.0, 174.0]:
				a += _rivet(sx, 20.0, 2.6, p)
			var b := _ribbon(16.0, 184.0, 145.0, 26.0, p)
			return [a, [100.0, 86.0, 112.0] if mode >= 1 else null, b if mode >= 1 else ""]
		"mascote":
			var a := '<circle cx="100" cy="90" r="82" fill="%s"/>' % ink
			a += _gear(100.0, 90.0, 80.0, 75.0, 40, "url(#met)")
			a += '<circle cx="100" cy="90" r="72" fill="%s"/><circle cx="100" cy="90" r="69" fill="url(#met)"/>' % ink
			a += '<circle cx="100" cy="90" r="66" fill="%s"/><circle cx="100" cy="90" r="64.5" fill="url(#glow)"/>' % ink
			a += _rays(100.0, 90.0, 64.0, 20, p)
			a += '<circle cx="100" cy="90" r="69" fill="none" stroke="#FFFFFF" stroke-opacity="0.3" stroke-width="1"/>'
			a += _star(100.0, 14.0, 7.5, ink) + _star(100.0, 14.0, 5.8, c2)
			var b := _ribbon(8.0, 192.0, 148.0, 30.0, p)
			return [a, [100.0, 84.0, 132.0] if mode >= 1 else null, b if mode >= 1 else ""]
		"hexagono":
			var hx := "M 100 4 L 184 52 L 184 148 L 100 196 L 16 148 L 16 52 Z"
			var hm := "M 100 11 L 178 56 L 178 144 L 100 189 L 22 144 L 22 56 Z"
			var hi := "M 100 17 L 173 59 L 173 141 L 100 183 L 27 141 L 27 59 Z"
			var a := '<path d="%s" fill="%s" stroke="%s" stroke-width="6" stroke-linejoin="round"/><path d="%s" fill="url(#met)"/>' % [hx, ink, ink, hx]
			a += '<path d="%s" fill="none" stroke="#FFFFFF" stroke-opacity="0.35" stroke-width="1.2"/>' % hx
			a += '<path d="%s" fill="%s"/><path d="%s" fill="url(#fld)"/>' % [hm, ink, hi]
			a += _rays_clip("hcl", hi, 100.0, 80.0, 110.0, 18, p)
			a += '<path d="M 27 128 L 100 104 L 173 128 L 173 141 L 100 183 L 27 141 Z" fill="%s"/>' % ink
			a += '<path d="M 27 132 L 100 109 L 173 132 L 173 141 L 100 183 L 27 141 Z" fill="url(#met)"/>'
			a += '<path d="M 27 140 L 100 117 L 173 140 L 173 141 L 100 183 L 27 141 Z" fill="url(#band)"/>'
			a += gloss % "M 100 17 L 173 59 L 173 75 L 27 120 L 27 59 Z"
			for v: Vector2 in [Vector2(100, 11), Vector2(178, 56), Vector2(178, 144), Vector2(100, 189), Vector2(22, 144), Vector2(22, 56)]:
				a += _rivet(v.x, v.y, 2.6, p)
			return [a, [100.0, 76.0, 106.0] if mode >= 1 else null, ""]
		"octogono":
			var o1 := _oct(100.0, 100.0, 97.0)
			var o2 := _oct(100.0, 100.0, 91.0)
			var o3 := _oct(100.0, 100.0, 80.0)
			var o4 := _oct(100.0, 100.0, 76.5)
			var a := '<path d="%s" fill="%s"/><path d="%s" fill="url(#met)"/>' % [o1, ink, o2]
			a += '<path d="%s" fill="none" stroke="#FFFFFF" stroke-opacity="0.35" stroke-width="1.2"/>' % o2
			# Os acolchoados da grade: uma faixa escura em cada lado.
			a += '<path d="%s" fill="none" stroke="%s" stroke-opacity="0.35" stroke-width="5"/>' % [_oct(100.0, 100.0, 85.5), ink]
			a += '<path d="%s" fill="%s"/><path d="%s" fill="url(#glow)"/>' % [o3, ink, o4]
			# A grade do octógono (losangos de alambrado) por trás do símbolo.
			a += '<clipPath id="ocl"><path d="%s"/></clipPath><g clip-path="url(#ocl)" stroke="%s" stroke-opacity="0.16" stroke-width="1.1">' % [o4, c2]
			for k in 15:
				var x := -40.0 + k * 20.0
				a += '<line x1="%.1f" y1="0" x2="%.1f" y2="200"/><line x1="%.1f" y1="200" x2="%.1f" y2="0"/>' % [x, x + 200.0, x, x + 200.0]
			a += "</g>"
			for k in 8:
				var ang := PI / 8.0 + k * TAU / 8.0
				a += _rivet(100.0 + cos(ang) * 91.0, 100.0 + sin(ang) * 91.0, 2.8, p)
			var b := '<rect x="24" y="142" width="152" height="30" rx="3" fill="%s"/><rect x="27" y="145" width="146" height="24" rx="2" fill="url(#met)"/>' % ink
			b += '<path d="M 29 147.5 L 171 147.5" stroke="#FFFFFF" stroke-opacity="0.4" stroke-width="1.2"/>'
			return [a, [100.0, 88.0, 110.0] if mode >= 1 else null, b if mode >= 1 else ""]
		"monograma":
			var sh := "M 100 50 L 172 64 L 172 120 C 172 154 140 178 100 194 C 60 178 28 154 28 120 L 28 64 Z"
			var mid := "M 100 55.5 L 167 68.5 L 167 120 C 167 151 138 173 100 188 C 62 173 33 151 33 120 L 33 68.5 Z"
			var inner := "M 100 60 L 163 72 L 163 120 C 163 148 136 169 100 183 C 64 169 37 148 37 120 L 37 72 Z"
			var a := '<path d="%s" fill="%s" stroke="%s" stroke-width="7" stroke-linejoin="round"/><path d="%s" fill="url(#met)"/>' % [sh, ink, ink, sh]
			a += '<path d="%s" fill="none" stroke="#FFFFFF" stroke-opacity="0.35" stroke-width="1.2"/>' % sh
			a += '<path d="%s" fill="%s"/><path d="%s" fill="url(#fld)"/>' % [mid, ink, inner]
			a += '<clipPath id="mclip"><path d="%s"/></clipPath><g clip-path="url(#mclip)">' % inner
			for k in 3:
				var x0 := 48.0 + k * 40.0
				a += '<path d="M %.1f 184 L %.1f 59 L %.1f 59 L %.1f 184 Z" fill="#000000" fill-opacity="0.13"/>' % [x0 - 40.0, x0 + 14.0, x0 + 26.0, x0 - 28.0]
			a += "</g>"
			a += '<path d="M 56 168 L 144 168" stroke="%s" stroke-opacity="0.7" stroke-width="1.4"/>' % c2
			a += _star(100.0, 168.0, 5.0, c2)
			return [a, [100.0, 34.0, 76.0] if mode >= 1 else null, ""]
		"asas":
			# Escudo redondo com asas abertas dos dois lados e a faixa embaixo.
			var a := _wings(p)
			a += '<circle cx="100" cy="88" r="62" fill="%s"/><circle cx="100" cy="88" r="58" fill="url(#met)"/>' % ink
			a += '<circle cx="100" cy="88" r="58" fill="none" stroke="#FFFFFF" stroke-opacity="0.35" stroke-width="1.2"/>'
			a += '<circle cx="100" cy="88" r="52" fill="%s"/><circle cx="100" cy="88" r="50" fill="url(#glow)"/>' % ink
			a += _rays(100.0, 88.0, 50.0, 18, p)
			a += _star(100.0, 22.0, 7.0, ink) + _star(100.0, 22.0, 5.4, c2)
			var b := _ribbon(18.0, 182.0, 146.0, 28.0, p)
			return [a, [100.0, 86.0, 98.0] if mode >= 1 else null, b if mode >= 1 else ""]
	return ["", null, ""]


## Raios de luz saindo do centro, bem fracos (o fundo dos logos de esporte).
static func _rays(cx: float, cy: float, r: float, n: int, p: Dictionary) -> String:
	var d := ""
	for k in n:
		var a0 := TAU * float(k) / float(n)
		var a1 := a0 + TAU / float(n) * 0.5
		d += "M %.1f %.1f L %.1f %.1f L %.1f %.1f Z " % [cx, cy, cx + cos(a0) * r, cy + sin(a0) * r, cx + cos(a1) * r, cy + sin(a1) * r]
	var col := "#FFFFFF" if (p["c1"] as Color).get_luminance() < 0.6 else "#000000"
	return '<path d="%s" fill="%s" fill-opacity="0.06"/>' % [d, col]


static func _rays_clip(id: String, clip: String, cx: float, cy: float, r: float, n: int, p: Dictionary) -> String:
	return '<clipPath id="%s"><path d="%s"/></clipPath><g clip-path="url(#%s)">%s</g>' % [id, clip, id, _rays(cx, cy, r, n, p)]


## Rebite de metal (bolinha com luz em cima).
static func _rivet(x: float, y: float, r: float, p: Dictionary) -> String:
	return '<circle cx="%.1f" cy="%.1f" r="%.1f" fill="%s"/><circle cx="%.1f" cy="%.1f" r="%.1f" fill="%s"/><circle cx="%.1f" cy="%.1f" r="%.1f" fill="#FFFFFF" fill-opacity="0.7"/>' % [
		x, y, r + 0.9, _h(p["ink"]), x, y, r, _h((p["c2"] as Color).darkened(0.1)), x - r * 0.3, y - r * 0.35, r * 0.38]


## Aro serrilhado (como engrenagem/medalha).
static func _gear(cx: float, cy: float, ro: float, ri: float, n: int, fill: String) -> String:
	var d := ""
	for k in n * 2:
		var a := TAU * float(k) / float(n * 2)
		var rr := ro if k % 2 == 0 else ri
		d += ("M" if k == 0 else " L") + " %.1f %.1f" % [cx + cos(a) * rr, cy + sin(a) * rr]
	return '<path d="%s Z" fill="%s"/>' % [d, fill]


## Asas abertas atrás do escudo da moldura "asas": penas em leque, de metal, com contorno.
static func _wings(p: Dictionary) -> String:
	var ink := _h(p["ink"])
	var s := ""
	for sd: float in [-1.0, 1.0]:
		var g := '<g transform="translate(100 0) scale(%.0f 1)">' % sd
		# Cinco penas, da de cima (a mais longa) para a de baixo.
		for k in 5:
			var y0 := 52.0 + k * 15.0
			var ln := 92.0 - k * 9.0
			var tip := Vector2(-ln, y0 - 26.0 + k * 3.0)
			var d := "M -40 %.1f C %.1f %.1f %.1f %.1f %.1f %.1f C %.1f %.1f %.1f %.1f -40 %.1f Z" % [
				y0, -60.0, y0 - 4.0, tip.x + 14.0, tip.y + 4.0, tip.x, tip.y, tip.x + 10.0, tip.y + 12.0, -64.0, y0 + 14.0, y0 + 14.0]
			g += '<path d="%s" fill="%s" stroke="%s" stroke-width="5" stroke-linejoin="round"/>' % [d, ink, ink]
			g += '<path d="%s" fill="url(#met)"/>' % d
			g += '<path d="M -44 %.1f C %.1f %.1f %.1f %.1f %.1f %.1f" fill="none" stroke="#FFFFFF" stroke-opacity="0.45" stroke-width="1.2"/>' % [
				y0 + 3.0, -62.0, y0 + 1.0, tip.x + 18.0, tip.y + 8.0, tip.x + 6.0, tip.y + 4.0]
		s += g + "</g>"
	return s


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


## O símbolo em SVG, centrado em (cx, cy) com lado `side` (o desenho é 100x100, ver GymLogoArt):
## sombra no chão, contorno grosso por fora (o "keyline" dos logos de esporte), as camadas, um
## filete claro por dentro do contorno e o brilho de cima, preso à silhueta.
static func _icon_svg(icon: String, p: Dictionary, cx: float, cy: float, side: float) -> String:
	return drawn_svg(GymLogoArt.ICON_DEF.get(icon, GymLogoArt.ICON_DEF["punho"]), "i" + icon, p, cx, cy, side)


## O mesmo para qualquer desenho no formato de GymLogoArt. `uid` dá nome ao recorte dele no arquivo.
static func drawn_svg(d: Dictionary, uid: String, p: Dictionary, cx: float, cy: float, side: float) -> String:
	var k := side / 100.0
	var ink := _h(p["ink"])
	var out := '<g transform="translate(%.2f %.2f) scale(%.4f)">' % [cx - side * 0.5, cy - side * 0.5, k]
	var halves := ['<g>', '<g transform="translate(100 0) scale(-1 1)">'] if bool(d["sym"]) else ['<g>']
	var sil := String(d["sil"])
	# A silhueta inteira (as duas metades), para recortar o brilho.
	var clip := '<clipPath id="%s">' % uid
	clip += '<path d="%s"/>' % sil
	if bool(d["sym"]):
		clip += '<path d="%s" transform="translate(100 0) scale(-1 1)"/>' % sil
	clip += "</clipPath>"
	out += clip
	for hv: String in halves:
		out += hv + '<path d="%s" transform="translate(1.6 2.6)" fill="#000000" fill-opacity="0.38" stroke="#000000" stroke-opacity="0.38" stroke-width="8" stroke-linejoin="round"/></g>' % sil
	for hv: String in halves:
		out += hv + '<path d="%s" fill="%s" stroke="%s" stroke-width="7" stroke-linejoin="round"/></g>' % [sil, ink, ink]
	for hv: String in halves:
		out += hv
		for l: Array in d["layers"]:
			var col := _h(p.get(String(l[0]), p["m"]))
			if l.size() > 2:
				out += '<path d="%s" fill="none" stroke="%s" stroke-width="%.2f" stroke-linecap="round" stroke-linejoin="round"/>' % [l[1], col, float(l[2])]
			else:
				out += '<path d="%s" fill="%s"/>' % [l[1], col]
		out += "</g>"
	# Brilho de cima para baixo e o filete claro junto do contorno, presos à silhueta.
	out += '<g clip-path="url(#%s)"><rect x="0" y="0" width="100" height="100" fill="url(#gls)"/>' % uid
	var edge := sil.trim_suffix("Z").strip_edges() if bool(d["sym"]) else sil
	for hv: String in halves:
		out += hv + '<path d="%s" fill="none" stroke="#FFFFFF" stroke-opacity="0.22" stroke-width="2.2" stroke-linejoin="round" transform="translate(0.6 0.9)"/></g>' % edge
	out += "</g>"
	return out + "</g>"
