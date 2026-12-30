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
	return {"s":pack.get("sigla", row[2]), "sub":row[3], "f":row[4], "m":row[5], "c1":row[6], "c2":row[7],
		"c3":row[7], "mc":"c3", "ink":"#FFFFFF", "r1":row[1], "r2":"MMA"}


static func texture(id: String, variant := "cor") -> Texture2D:
	if not MirrorBrands.BRANDS.has(id):
		return null
	var own := ModPacks.logo(id)
	if own != null:
		return own
	var mono := variant == "branco"
	if id not in ["ufc", "pfl", "one", "rizin"] or ModPacks.league(id).has("sigla"):
		return PromoMarks.texture(mark(id), 184, mono)
	var key := id + "|" + variant
	if _cache.has(key):
		return _cache[key]
	var row: Array = MirrorBrands.BRANDS[id]
	var ink := String(row[6]) if variant == "cor" else "#FFFFFF"
	var accent := "#FFFFFF" if mono else String(row[7])
	var shape := ""
	var height := 100
	match id:
		"ufc":
			# Atlas. A travessa do A foi destacada num triângulo de base
			# aberta. A mesma quina interna marca o F e os dois cantos do C.
			shape = ('<path fill="%s" d="M1 97L57 3H89L122 97H91L70 32L35 97Z' % ink
				+ ' M129 3H214L200 27H157V42H191L178 65H157V97H129Z'
				+ ' M225 3H317L304 27H235V73H304L317 97H225L206 78V35Z"/>'
				+ '<path fill="%s" d="M44 97L68 57L81 97Z M283 34H300L295 43H278Z"/>' % accent)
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
