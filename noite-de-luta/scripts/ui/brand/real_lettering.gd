extends RefCounted
## Letreiros criados para as fichas sem imagem oficial validada. Os traços
## decorativos e as composições são próprios. Só os nomes vêm das entidades.
const IDS := ["eagle", "shooto", "future", "imortal", "contenders", "rcc", "fmd", "tko", "alash", "wwfc"]


static func _type(text: String, spec: Array, box: Rect2, ink: String) -> String:
	return OrgEmblems._letters(text, spec, box, ink)


static func _cut(path: String, color: String) -> String:
	return '<path d="%s" fill="%s"/>' % [path, color]


static func texture(e: Dictionary, variant: String) -> Texture2D:
	var light := variant == "lona"
	var mono := variant == "branco"
	var ink := "#101A2B" if light else "#FFFFFF"
	var accent := "#FFFFFF" if mono else String(e.cores.destaque)
	var second := "#FFFFFF" if mono else String(e.cores.get("destaque2", accent))
	var h := 120
	var shape := ""
	match String(e.id):
		"eagle":
			h = 158
			shape = _cut("M0 12L120 28L151 67L90 38L32 30Z M320 12L200 28L169 67L230 38L288 30Z M136 21L160 9L184 21L160 51Z", accent)
			shape += _type("EAGLE", [920,128,0,0.01], Rect2(5,65,310,62), ink)
			shape += _type("FC", [840,118,0,0.28], Rect2(108,134,104,21), accent)
			shape += _cut("M10 137H122V146H25Z M198 137H310L295 146H198Z", accent)
		"shooto":
			h = 144
			shape = _cut("M3 71L32 19H95L125 71L95 124H32Z", accent)
			shape += _type("S", [920,118,0.24], Rect2(30,37,68,70), "#111827" if mono else "#FFFFFF")
			shape += _type("SHOOTO", [900,84,0.12], Rect2(133,21,183,62), ink)
			shape += _type("BRASIL", [740,110,0.10,0.30], Rect2(138,86,174,30), ink)
		"future":
			h = 86
			shape = _cut("M7 5H204L190 16H2Z M232 5H258L236 81H210Z M269 5H285L263 81H247Z M293 5H303L281 81H271Z", accent)
			shape += _type("FUTURE", [900,97,0.25], Rect2(2,22,207,44), ink)
			shape += _type("FC", [870,94,0.20], Rect2(282,53,36,30), ink)
		"imortal":
			h = 152
			shape = _cut("M56 44L160 3L264 44L160 22Z M56 110L136 129V117L14 99Z M264 110L184 129V117L306 99Z", accent)
			shape += _type("IMORTAL", [900,91,0,0.04], Rect2(7,46,306,50), ink)
			shape += _type("FC", [895,95,0,0.08], Rect2(140,103,40,34), accent)
		"contenders":
			h = 114
			shape = _cut("M14 40L49 8H292L304 28H62L50 40Z M306 74L271 106H28L16 86H258L270 74Z", accent)
			shape += _type("CONTENDERS", [915,84,0.14], Rect2(1,34,318,46), ink)
		"rcc":
			shape = _cut("M14 108L44 9H68L38 108Z M1 108L31 9H37L7 108Z", accent)
			shape += _type("RCC", [920,112,0.28,-0.01], Rect2(51,8,268,100), ink)
		"fmd":
			h = 155
			shape = _cut("M2 5L160 27L318 5L301 34H19Z M18 44H39V116L18 102Z M302 44H281V116L302 102Z", accent)
			shape += _type("FMD", [900,122,0,0.04], Rect2(52,43,216,69), ink)
			shape += _type("FULL METAL DOJO", [780,117,0,0.10], Rect2(17,122,286,29), ink)
		"tko":
			h = 144
			shape = _type("TK", [940,119,0.20,-0.03], Rect2(2,2,206,98), ink)
			shape += _type("O", [940,119,0.20], Rect2(202,2,112,98), accent)
			shape += _type("MMA", [820,120,0.2,0.25], Rect2(98,109,124,28), ink)
			shape += _cut("M10 110H92L88 124H6Z M232 110H307L303 124H228Z", accent)
		"alash":
			h = 160
			shape = _cut("M110 36L136 8L160 30L184 8L210 36L184 24L160 46L136 24Z M12 128H74L82 138H20Z M308 128H246L238 138H300Z", second)
			shape += _type("ALASH", [920,115,0,0.08], Rect2(4,51,312,60), ink)
			shape += _type("PRIDE", [820,120,0,0.2], Rect2(83,119,154,31), accent if not light else ink)
		"wwfc":
			h = 110
			shape = _type("WWFC", [910,121,0.21,-0.02], Rect2(4,8,312,71), ink)
			shape += _cut("M4 87H198L175 102H4Z", second)
			shape += _cut("M204 87H312V102H181Z", accent)
	if shape.is_empty():
		return null
	var img := Image.new()
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="320" height="%d">%s</svg>' % [h, shape]
	if img.load_svg_from_string(svg, 1.6) != OK:
		return null
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)
