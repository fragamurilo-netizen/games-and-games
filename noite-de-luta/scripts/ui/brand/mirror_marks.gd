class_name MirrorMarks
extends RefCounted
## Marcas autorais do mundo espelhado. As três ligas e a promotora de Saitama
## têm desenhos exclusivos. Nos emblemas regionais cada casa tem seu próprio
## letreiro, símbolo, formato e cores. Nenhuma textura da liga real é reutilizada.

static var _cache: Dictionary = {}


static func mark(id: String) -> Dictionary:
	if not MirrorBrands.BRANDS.has(id):
		return {}
	var row: Array = MirrorBrands.BRANDS[id]
	var pack := ModPacks.league(id)
	return {"s":pack.get("sigla", row[2]), "sub":row[3], "f":row[4], "m":row[5], "c1":pack.get("painel", row[6]), "c2":pack.get("cor", row[7]),
		"c3":pack.get("cor", row[7]), "mc":"c3", "ink":"#FFFFFF", "r1":row[1], "r2":"MMA"}


## `draft`: a marca que está sendo montada na Oficina.
static func texture(id: String, variant := "cor", draft := {}) -> Texture2D:
	if not MirrorBrands.BRANDS.has(id):
		return null
	var own := ModPacks.logo(id)
	if own != null:
		return own
	var mono := variant == "branco"
	var m: Dictionary = draft if not draft.is_empty() else mark(id)
	if id not in ["ufc", "pfl", "one", "rizin"] or m.s != MirrorBrands.BRANDS[id][2]:
		return PromoMarks.texture(m, 184, mono)
	var key := "|".join([id, variant, m.c1, m.c2])
	if _cache.has(key):
		return _cache[key]
	var ink := String(m.c1) if variant == "cor" else "#FFFFFF"
	var accent := "#FFFFFF" if mono else String(m.c2)
	var shape := ""
	var height := 100
	match id:
		"ufc":
			height = 72
			# Vanta. Letras de traço único com as pontas retas. Os dois A não têm travessa e repetem
			# o V de cabeça para baixo, e a cunha acesa dentro do V é o único destaque.
			shape = ('<g transform="scale(.952)"><path fill="%s" d="M2 6H20L38 52L56 6H74L47 66H29Z' % ink
				+ ' M66 66L93 6H111L138 66H120L102 20L84 66Z'
				+ ' M146 66V6H163L195 44V6H211V66H194L162 28V66Z'
				+ ' M218 6H272V21H253V66H237V21H218Z'
				+ ' M262 66L289 6H307L334 66H316L298 20L280 66Z"/>'
				+ '<path fill="%s" d="M31 6H45L38 25Z"/></g>' % accent)
		"pfl":
			height = 156
			# Summit. A silhueta dos cumes se repete no negativo do vale.
			shape = ('<path fill="%s" d="M11 54L94 22L109 29L153 2L218 54H180L151 28L115 53Z' % accent
				+ ' M191 17L217 10L310 54H238Z"/>'
				+ OrgEmblems._letters("SCL", [900,128,0.04,0.04], Rect2(6,64,308,90), ink))
		"one":
			height = 122
			# Um sol sobre o horizonte entre as lâminas vazadas de KAI.
			shape = ('<path fill="%s" d="M2 10H34V51L83 10H125L66 60L112 112H72L34 68V112H2Z' % ink
				+ ' M105 112L164 10H195L250 112H214L178 41L141 112Z M264 10H314L306 24V98L314 112H264L272 98V24Z"/>'
				+ '<path fill="%s" d="M158 103A20 20 0 0 1 198 103Z M155 109H201V116H155Z"/>' % accent)
		"rizin":
			height = 132
			shape = (OrgEmblems._letters("KIBA", [920,117,0.22,0.045], Rect2(4,24,312,84), ink)
				+ '<path fill="%s" d="M58 15L306 2L267 15ZM261 115L18 130L56 115Z"/>' % accent)
	var img := Image.new()
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="320" height="%d">%s</svg>' % [height, shape]
	if img.load_svg_from_string(svg, 2.0) != OK:
		return null
	img.generate_mipmaps()
	_cache[key] = ImageTexture.create_from_image(img)
	return _cache[key]
