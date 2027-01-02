class_name HumanDress
extends RefCounted
## Materiais e peças do corpo humano da luta 3D: pele com a ficha do atleta, tatuagem, olhos,
## cabelo e barba em camadas de fio, roupa e luva de MMA.

const SKIN := preload("res://scripts/ui/fight2d/human_skin.gdshader")
const BloodMaps := preload("res://scripts/ui/fight2d/blood_maps.gd")
const EYE := preload("res://scripts/ui/fight2d/human_eye.gdshader")
const HAIR := preload("res://scripts/ui/fight2d/human_hair.gdshader")
const CLOTH := preload("res://scripts/ui/fight2d/human_cloth.gdshader")
const GLOVE := preload("res://scripts/ui/fight2d/human_glove.gdshader")
const Quality := preload("res://scripts/ui/fight2d/fight_quality.gd")
const KitPrint := preload("res://scripts/ui/fight2d/kit_print.gd")
const KitBrands := preload("res://scripts/ui/fight2d/kit_brands.gd")
## Dobras do tecido simulado no Blender (tools/corpo3d/calcao, docs/CORPO_ESTUDIO.md).
const FOLDS := preload("res://assets/corpo3d/dobras.png")
const STRANDS := preload("res://assets/corpo3d/fios.png")
const CURLS := preload("res://assets/corpo3d/cachos.png")
const FOLDS_SHADE := preload("res://assets/corpo3d/dobras_sombra.png")

## O sorteio que pele, cabelo e pano leem (ruido.gdshaderinc). Vale para todo material desses shaders, sem cada um pedir.
const NOISE := preload("res://assets/corpo3d/ruido.png")

## Folga extra sobre o molde justo (dm) e abertura lateral, em fração da coxa.
## O comprimento vem de Wardrobe.block, compartilhado com o uniforme 2D.
const CUTS := {
	"board": Vector2(0.40, 0.0), "medio": Vector2(0.30, 0.0), "duplo": Vector2(0.26, 0.10),
	"curto": Vector2(0.20, 0.0), "fenda": Vector2(0.31, 0.30), "thai": Vector2(0.36, 0.24),
	"vale": Vector2(0.014, 0.0), "sunga": Vector2(0.008, 0.0),
}
## Camadas de fio por nível de qualidade.
const LAYERS := [5, 7, 14, 18]

var body: Human3D
var r: Rig2D
var staff: bool
## Pele, barba e linha do cabelo medidas na foto (`HumanScan.skin`), quando o atleta tem.
var scan := {}
## O retrato que o jogo mostra, lido por `HumanPortrait`: pele, cor e contorno do cabelo.
var portrait := {}
var scan_gain := GAIN
const StudioPortrait := preload("res://scripts/generation/studio_portrait.gd")
static var _maps := {}
static var _ink_cache := {}


static func _static_init() -> void:
	for shader: Shader in [SKIN, HAIR, CLOTH, HumanStrands.SHADER, preload("res://scripts/ui/fight2d/walk_hat.gdshader")]:
		shader.set_default_texture_parameter(&"noise_map", NOISE)


func _init(b: Human3D, rig: Rig2D) -> void:
	body = b
	r = rig
	staff = r.outfit in ["ref", "polo", "suit", "ring"]
	portrait = HumanPortrait.pack(String(r.face.get("portrait_key", ""))) if not staff or r.outfit == "ring" else {}
	if portrait.has("mapa"):
		scan = {"tom": _skin_seen(portrait.tom), "mapa": portrait.mapa, "pelo": portrait.pelo}
		for key: String in ["barba", "cabelo"]:
			if portrait.has(key):
				scan[key] = fiber_unlit(portrait[key])
		if portrait.has("fio_claro"):
			scan["cabelo"] = painted(portrait.fio_claro)
		if portrait.has("barba_clara"):
			scan["barba"] = painted(portrait.barba_clara)
		# O ruivo na máquina zero some contra a pele e a leitura não acha a cor: ela vem da barba.
		if scan.has("barba") and not scan.has("cabelo") and (portrait.barba as Color).s > 0.55 and (portrait.barba as Color).v > 0.42:
			scan["cabelo"] = (scan.barba as Color).lerp(scan.tom, 0.35)
		return
	scan = HumanScan.skin(String(r.face.get("real_key", ""))).duplicate()
	if not scan.is_empty():
		# A foto de estúdio mostra a pele iluminada; o que vai no material é a cor sem a luz.
		scan.tom = _skin_unlit(scan.tom)
		if scan.has("barba"):
			scan.barba = hair_tone(_unlit(scan.barba))
	if scan.has("cabelo"):
		# A cor do cabelo é a da ficha, conferida em várias fotos. A medida só entra quando a ficha
		# diz claro e a foto diz escuro (atleta sem estudo próprio).
		if not (r.hair.get_luminance() > 0.30 and (scan.cabelo as Color).get_luminance() < 0.30):
			scan.erase("cabelo")


## Quanto da cor vista na foto é da pele e não da luz do estúdio (o mesmo de `scan_gain` na pele).
const GAIN := Vector3(0.80, 0.735, 0.70)


static func _unlit(c: Color) -> Color:
	var l := c.srgb_to_linear()
	return Color(l.r * GAIN.x, l.g * GAIN.y, l.b * GAIN.z).linear_to_srgb()


## Verde e azul que a pele devolve para cada parte de vermelho, da mais escura à mais clara. Medida de
## espectrofotômetro (L* 26 a 72). As fichas foram pintadas bem mais alaranjadas do que isso.
const PIGMENT := [Vector3(0.047, 0.575, 0.435), Vector3(0.062, 0.550, 0.398), Vector3(0.085, 0.517, 0.345),
	Vector3(0.113, 0.499, 0.311), Vector3(0.153, 0.502, 0.308), Vector3(0.201, 0.525, 0.326),
	Vector3(0.260, 0.561, 0.375), Vector3(0.328, 0.615, 0.437), Vector3(0.437, 0.700, 0.550)]
## Quanto a cor da ficha cede para a cor medida. O resto é o que separa uma pessoa da outra.
const PIGMENT_PULL := 0.72
## Medido com tools/rosto_confere.gd --luz=arena: com a cor medida a pele saía um quarto mais clara que no retrato e
## amarelada, porque os refletores somam e a curva de tom tira mais vermelho do que verde.
const UNDER_LIGHTS := Vector3(0.90, 0.805, 0.790)

## Ganho por canal que leva o tom `l` (linear) à cor de pele medida, com a mesma claridade.
static func pigment(l: Color) -> Vector3:
	var y := l.r * 0.2126 + l.g * 0.7152 + l.b * 0.0722
	var real := 0.047 + 0.39 * pow(clampf(y / 0.54, 0.0, 1.0), 0.82)
	var aim: Vector3 = PIGMENT[-1]
	for i in PIGMENT.size() - 1:
		var a: Vector3 = PIGMENT[i]
		var b: Vector3 = PIGMENT[i + 1]
		if real <= b.x:
			aim = a.lerp(b, clampf((real - a.x) / (b.x - a.x), 0.0, 1.0))
			break
	var g := lerpf(1.0, aim.y * l.r / maxf(l.g, 0.0005), PIGMENT_PULL)
	var b := lerpf(1.0, aim.z * l.r / maxf(l.b, 0.0005), PIGMENT_PULL)
	var k := y / maxf(l.r * 0.2126 + l.g * g * 0.7152 + l.b * b * 0.0722, 0.0005)
	return Vector3(k, g * k, b * k)


## Tom lido no retrato, sem a luz do estúdio e na cor medida. Guarda o ganho para o mapa do rosto.
func _skin_unlit(c: Color) -> Color:
	var l := c.srgb_to_linear()
	l = Color(l.r * GAIN.x, l.g * GAIN.y, l.b * GAIN.z)
	var k := pigment(l)
	var out := lit_down(Color(l.r * k.x, l.g * k.y, l.b * k.z).linear_to_srgb())
	# No Compatibility o mapa chega ao material em sRGB, sem virar linear. Com o ganho linear a foto escurecia e esverdeava.
	scan_gain = Vector3(out.r / maxf(c.r, 0.02), out.g / maxf(c.g, 0.02), out.b / maxf(c.b, 0.02))
	return out


## Como a jaula devolve o tom do material, canal por canal: `teto * (1 - exp(-(força * tom ^ curva + sobra)))`.
## Medido com tools/semelhanca_sheet.gd --tons: erro médio de 5 em 255 no vermelho e no verde e 8 no azul.
const SEEN_TOP := Vector3(0.988, 0.819, 0.650)
const SEEN_FORCE := Vector3(4.282, 3.731, 6.703)
const SEEN_CURVE := Vector3(1.655, 1.369, 1.719)
const SEEN_REST := Vector3(0.086, 0.0, 0.073)


## O tom de material que aparece na luta com a cor `c`, a da pele na foto oficial. A televisão mostra a pele um pouco
## mais escura e menos viva que o estúdio.
func _skin_seen(c: Color) -> Color:
	var out := skin_seen(c)
	scan_gain = Vector3(out.r / maxf(c.r, 0.02), out.g / maxf(c.g, 0.02), out.b / maxf(c.b, 0.02))
	return out


static func skin_seen(c: Color) -> Color:
	var y := c.r * 0.3 + c.g * 0.6 + c.b * 0.1
	var out := Color.BLACK
	for i in 3:
		var want: float = (y + (c[i] - y) * 1.05) * 0.97
		out[i] = pow(maxf(-log(maxf(1.0 - want / SEEN_TOP[i], 0.02)) - SEEN_REST[i], 0.0001) / SEEN_FORCE[i], 1.0 / SEEN_CURVE[i])
	# Na pele mais escura a conta deixaria o azul perto de zero, e a sombra viraria laranja.
	out.g = maxf(out.g, out.r * 0.52)
	out.b = maxf(out.b, out.r * 0.36)
	# Na pele clara o vermelho chega ao teto antes, e a parte mais iluminada saía esverdeada.
	out.g = minf(out.g, out.r * 0.82)
	out.b = minf(out.b, out.r * 0.72)
	return out


## Preto, castanho e grisalho: o azul do contraluz do estúdio virava barba roxa. O cabelo tingido fica como está.
static func neutral_fibre(c: Color) -> Color:
	return Color(maxf(c.r, c.g * 1.06), c.g, minf(c.b, c.g * 0.90), c.a) if c.s < 0.30 and c.get_luminance() < 0.5 else c


## A mesma conta para a raiz do cabelo e da barba, pintada na pele.
static func _root_seen(c: Color) -> Color:
	c = neutral_fibre(c)
	var y := maxf(c.r * 0.3 + c.g * 0.6 + c.b * 0.1, 0.01)
	var left := -log(maxf(1.0 - y * 0.86 / SEEN_TOP.y, 0.04)) - SEEN_REST.y
	# Entre os fios chega menos luz: a raiz clara precisa de mais pigmento para não virar um fundo preto.
	var l := clampf(pow(maxf(left, 0.0001) / SEEN_FORCE.y, 1.0 / SEEN_CURVE.y) * lerpf(1.0, 1.75, smoothstep(0.14, 0.28, y)), 0.022, 0.9)
	# Um pouco menos verde: sem isto a barba castanha saía oliva.
	return Color(minf(l * c.r / y, 1.0), minf(l * c.g * 0.975 / y, 1.0), minf(l * c.b * 1.01 / y, 1.0))


## A luz da arena e a curva de tom escurecem o que é escuro e tiram mais azul que vermelho: fio cinza aparece
## castanho, e castanho aparecia ruivo. É a conta de volta, medida com fios cinza sob os refletores: da cor que
## se quer ver para a do material. Primeiro o fio pintado na pele, depois o das camadas, que recebem mais luz.
## Só metade da conta: no lado iluminado a curva já não muda o matiz, e a correção inteira deixava o fio cinza.
const FIBER_LIFT := Vector3(0.016, 0.045, 0.072)
const FIBER_PAINT := Vector3(0.780, 0.780, 0.735)
const FIBER_SHELL := 0.68


## No fio claro a curva já não come o azul: com a conta inteira o loiro escuro saía verde-oliva.
static func fiber_lift(seen: Color) -> Vector3:
	return FIBER_LIFT.lerp(Vector3(0.012, -0.006, 0.032), smoothstep(0.10, 0.30, seen.r * 0.3 + seen.g * 0.6 + seen.b * 0.1))


static func painted(seen: Color) -> Color:
	var lift := fiber_lift(seen)
	return Color((seen.r + lift.x) * FIBER_PAINT.x, (seen.g + lift.y) * FIBER_PAINT.y, (seen.b + lift.z) * FIBER_PAINT.z)


static func shelled(seen: Color) -> Color:
	return Color(painted(seen) * FIBER_SHELL, 1.0)


## A amostra da ficha é o fio claro de vitrine; na cabeça, com sombra entre as mechas, ele se vê mais escuro.
static func worn(swatch: Color) -> Color:
	return Color(swatch.r * 0.47 + 0.075, swatch.g * 0.47 + 0.058, swatch.b * 0.47 + 0.047)


## O fio escuro da foto de estúdio puxa para o castanho da luz: no ginásio ele volta a ser neutro.
static func fiber_unlit(c: Color) -> Color:
	var l := c.srgb_to_linear()
	var y := l.r * 0.3 + l.g * 0.6 + l.b * 0.1
	var k := lerpf(0.45, 0.95, smoothstep(0.006, 0.06, y))
	return Color(lerpf(y, l.r, k) * 0.86, lerpf(y, l.g, k) * 0.84, lerpf(y, l.b, k) * 0.84).linear_to_srgb()


## Mapa em memória, pela metade da medida nos perfis Desempenho e Equilibrado.
static func _map(name: String) -> Texture2D:
	var small := Quality.of("texturas") < 2
	var key := name + ("-m" if small else "")
	if not _maps.has(key):
		var tex: Texture2D = load("res://assets/corpo3d/%s.png" % name)
		if small:
			var img := tex.get_image()
			if img.is_compressed():
				img.decompress()
			img.clear_mipmaps()
			img.resize(1024, 1024, Image.INTERPOLATE_BILINEAR)
			img.generate_mipmaps()
			tex = ImageTexture.create_from_image(img)
		_maps[key] = tex
	return _maps[key]


func skin() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SKIN
	m.set_shader_parameter("complexion", Vector2(float(r.face.get("skin_gloss", 1.0)), float(r.face.get("skin_flush", 0.72))))
	var f := r.face
	m.set_shader_parameter("detail", _map("pele"))
	m.set_shader_parameter("relief", _map("relevo_female" if r.fem else "relevo_male"))
	m.set_shader_parameter("tone", tone(r.skin))
	m.set_shader_parameter("dm", body.unit)
	if not scan.is_empty():
		m.set_shader_parameter("tone", scan.tom)
		if scan.has("mapa"):
			m.set_shader_parameter("face_map", scan.mapa)
			m.set_shader_parameter("scanned", 1.0)
			m.set_shader_parameter("scan_gain", scan_gain * (portrait.get("ganho", Vector3.ONE) as Vector3))
			if portrait.has("fino"):
				m.set_shader_parameter("face_fine", portrait.fino)
				m.set_shader_parameter("crisp", 1.0)
			if portrait.has("mapa"):
				m.set_shader_parameter("fine_map", 1.0)
				m.set_shader_parameter("pure_map", float(portrait.get("puro", 0.0)))
			else:
				_sharpen(m)
	# Três campos de altura em uma única leitura. O atlas de 512 já
	# tem o tamanho do celular e é compartilhado por atletas do mesmo sexo.
	var build := HumanShape.Build.profile(r)
	# Quem leva a placa tem o corpo de quem treina, sem o corte de dia de luta.
	var toned := .42 if r.outfit == "ring" else 0. if staff else 1.
	var cut := lerpf(.10, float(build.skin_cut), toned)
	m.set_shader_parameter("profiles", preload("res://assets/corpo3d/perfis_female.png") if r.fem else preload("res://assets/corpo3d/perfis_male.png"))
	m.set_shader_parameter("relief_weights", build.relief * toned)
	m.set_shader_parameter("regional", Vector4(build.core,build.back,build.arms,build.legs))
	m.set_shader_parameter("padding", float(build.pad))
	# O controle da ficha varia a vascularização em atletas secos.
	# O tecido subcutâneo esconde até as veias de quem tem muita massa magra.
	var fat := float(f.get("body_fat", .16))
	var dry := 1. - smoothstep(.124 if r.fem else .091, .205 if r.fem else .167, fat)
	var veins := 0. if staff else clampf(r.veins, 0., 1.) * dry
	m.set_shader_parameter("body_look", Vector4(cut, veins, clampf(r.body_hair, 0., 1.), float(f.get("age", 28))))
	m.set_shader_parameter("skin_phase", float(int(f.get("texture_seed", 0)) % 89) / 89.0)
	m.set_shader_parameter("flesh", _flesh(hair_tone(r.hair)))
	var fine := Quality.of("corpo") >= Quality.BALANCED
	m.set_shader_parameter("fine_skin", fine)
	if fine:
		# Gotas e caminhos do suor. A folha do computador tem o dobro da medida.
		m.set_shader_parameter("water_map", PcAssets.take("imagem/suor.webp", "res://assets/corpo3d/suor.webp"))
	if not staff and r.outfit in ["", "walk"]:
		var maps := BloodMaps.get_all(int(Quality.of("texturas") < 1))
		for key: String in maps:
			m.set_shader_parameter(key, maps[key])
	m.set_shader_parameter("shoes", staff)
	m.set_shader_parameter("coat", 0.09 if r.outfit in ["walk", "ref", "polo", "suit"] else 0.0)
	if not staff and r.outfit in ["", "walk"]:
		m.set_shader_parameter("trunks", lining_limits(shorts_cut()))
	head_fields(m)
	if threaded(false):
		# A franja é de fio: a da foto, pintada na testa, apareceria duas vezes.
		m.set_shader_parameter("photo_root", 0.0)
	var slit := int(f.get("brow_slit", 0))
	m.set_shader_parameter("brow_style", brow_style(r))
	m.set_shader_parameter("lash_k", 1.0 if r.fem else 0.0)
	m.set_shader_parameter("bust_cover", float(r.fem and r.outfit == ""))
	var gloss: Color = f.get("lip_tint", Color.WHITE)
	m.set_shader_parameter("lip_look", Color(gloss.lightened(0.35), clampf(float(f.get("lip_tint_k", 0.0)), 0.0, 1.0) * 0.6))
	if r.outfit == "ring":
		m.set_shader_parameter("glam", 1.0)
		# Com o retrato a boca já tem a cor dela: o batom só puxa um pouco.
		m.set_shader_parameter("lip_look", Color(1.0, 0.56, 0.60, 0.26 if portrait.has("mapa") else 0.78))
	m.set_shader_parameter("brow_trim", Vector3(0.0, float(slit % 10 > 0), float(slit >= 10)))
	m.set_shader_parameter("brow_tint", (f.get("brow_col", r.hair) as Color).darkened(0.45 if r.outfit == "ring" and not portrait.has("mapa") else 0.1))
	if not staff and r.outfit in ["", "walk", "suit"] and not f.is_empty():
		var ink := ink_layer(r)
		if ink != null:
			m.set_shader_parameter("ink_map", ink)
			m.set_shader_parameter("inked", true)
			# Folha de dois para um: só as faixas do corpo. Mais alta que isso, com a parte de baixo.
			m.set_shader_parameter("ink_fit", InkSkin.BODY if ink.has_meta("more") else 1.0)
	return m


## Com a foto do atleta no aparelho, o mapa ganha a nitidez dela; se ainda não foi feito, entra
## sozinho quando ficar pronto.
func _sharpen(m: ShaderMaterial) -> void:
	var slug := String(r.face.get("real_key", ""))
	var img := HumanPhoto.ready(slug)
	if img != null:
		img.generate_mipmaps()
		m.set_shader_parameter("face_map", ImageTexture.create_from_image(img))
		m.set_shader_parameter("fine_map", 1.0)
	elif HumanPhoto.possible(slug):
		var ref: WeakRef = weakref(m)
		HumanPhoto.request(slug, func(tex: Texture2D) -> void:
			var mat: ShaderMaterial = ref.get_ref()
			if mat != null:
				mat.set_shader_parameter("face_map", tex)
				mat.set_shader_parameter("fine_map", 1.0))


## O que nasce na pele de cada um e não muda com a luta: raiz do cabelo raspado, coroa calva, sardas e pelo de
## braço e perna. Sai da semente do rosto e da cor do fio, então a mesma pessoa é sempre igual.
func _flesh(strand: Color) -> Vector4:
	var f := r.face
	var roll := RandomNumberGenerator.new()
	roll.seed = hash([int(f.get("texture_seed", 0)), "pele"])
	var age := float(f.get("age", 28))
	var light := strand.get_luminance()
	var dark := 1.0 - smoothstep(0.10, 0.42, light)
	var root := 0.0
	var crown_bare := 0.0
	if r.bald and not r.fem:
		# Uns passam a navalha no dia da luta, outros já têm dois dias de raiz.
		root = lerpf(0.16, 0.52, roll.randf()) * lerpf(0.45, 1.0, dark)
		crown_bare = 1.0 if roll.randf() < lerpf(0.15, 0.80, smoothstep(26.0, 42.0, age)) else 0.0
		crown_bare *= roll.randf_range(0.65, 1.0)
	elif bool(r.hair_shape.get("buzz", false)) and float(r.hair_shape.get("op", 1.0)) < 0.5:
		root = 0.34 * lerpf(0.45, 1.0, dark)
	# Sarda vem com pele clara e fio ruivo ou loiro.
	var fair := smoothstep(0.60, 0.80, r.skin.v) * (1.0 - smoothstep(0.32, 0.50, r.skin.s))
	var red := smoothstep(0.42, 0.62, strand.s) * smoothstep(0.30, 0.50, strand.v)
	var spots := fair * maxf(red * roll.randf_range(0.5, 1.0), 0.75 * smoothstep(0.72, 1.0, roll.randf()))
	var limbs := 0.0 if r.fem or r.outfit not in ["", "walk"] else clampf(0.30 + 0.75 * r.body_hair + roll.randf_range(-0.2, 0.2), 0.08, 1.0)
	return Vector4(root, crown_bare, spots, limbs)


## Comprimento, arco, inclinação e espessura da sobrancelha no espaço da pele.
static func brow_style(r: Rig2D) -> Vector4:
	var f := r.face
	return Vector4(clampf(float(f.get("brow_len", 0.46)) * 0.258, 0.093, 0.12),
		clampf(float(f.get("brow_arch", 0.028)) * 0.429, 0.008, 0.027),
		clampf(float(f.get("brow_tilt", 0.014)) * 0.33, -0.011, 0.017),
		clampf(float(f.get("brow_t", 0.062)) * 0.33, 0.016, 0.030) * (0.62 if r.fem else 1.0))


## A cor da ficha foi escolhida para o desenho 2D. Sob a luz real a pele precisa de menos brilho.
static func tone(c: Color) -> Color:
	# Sob refletor a ficha precisa de menos brilho; o matiz vem da cor de pele medida.
	var l := Color.from_hsv(c.h, c.s, c.v * lerpf(0.96, 0.76, smoothstep(0.50, 0.92, c.v))).srgb_to_linear()
	var k := pigment(l)
	return lit_down(Color(l.r * k.x, l.g * k.y, l.b * k.z).linear_to_srgb())


static func lit_down(c: Color) -> Color:
	return Color(c.r * UNDER_LIGHTS.x, c.g * UNDER_LIGHTS.y, c.b * UNDER_LIGHTS.z, c.a)


## As mechas soltas cobrem a cabeça toda? No mullet e no penteado para trás o alto continua a ser o fio curto.
static func _veiled(face: Dictionary) -> bool:
	return face.has("solto") and float((face.solto.get("corte", {}) as Dictionary).get("de", 0.0)) == 0.0


func head_fields(m: ShaderMaterial) -> void:
	var hs := HumanLocks.shape(r)
	m.set_shader_parameter("ultra_groom", (not staff or r.outfit == "ring") and Quality.of("corpo") == Quality.ULTRA)
	var f := r.face
	var g := HairShape.growth(int(f.get("hair_seed", 0)))
	var gray := float(f.get("gray", 0.0))
	m.set_shader_parameter("whorl", Vector4(float(f.get("whorl_angle", 0.0)), float(f.get("fiber_scale", 1.0)),
			float(f.get("temple_bias", 0.0)), float(f.get("crown_flow", 0.0))))
	m.set_shader_parameter("scalp_growth", g)
	m.set_shader_parameter("scalp_silver", Vector2(gray, float(r._hair_style.get("wing", 0.0))))
	if r.bald and not r.fem:
		# A navalha apaga o fio, não a linha dele: testa e entradas continuam as da ficha.
		m.set_shader_parameter("hair_d", Vector4(clampf(7.36 - float(f.get("hairline", -0.58)) * 1.15, 7.84, 8.26),
				clampf(float(f.get("recession", 0.0)) + 0.25, 0.0, 1.0), 0.0, 0.0))
	if _veiled(f):
		m.set_shader_parameter("under_locks", 1.0)
		var tones := lock_tones(r, portrait)
		# Com a risca no meio o alto da cabeça é a raiz pintada: na cor da ponta escura ele virava uma mancha preta.
		m.set_shader_parameter("lock_root", (tones[0] as Color).lerp(tones[1], 0.9).lightened(0.05) if r.outfit == "ring" else tones[0])
	_strands(m, hs, g)
	if not r.bald and not hs.is_empty():
		var top := float(hs.get("top", 0.1))
		var side := float(hs.get("side", 0.06))
		var buzz: bool = hs.get("buzz", false)
		var tied := r.tie > 0 or int(hs.get("bun", 0)) != HairShape.BUN_NONE or bool(hs.get("strands", false))
		if tied:
			top = minf(top, 0.09)
			side = minf(side, 0.06)
			var knot := int(hs.get("bun", 0))
			if knot != HairShape.BUN_NONE and knot != HairShape.BUN_PUFFS and int(hs.get("rows", 0)) == 0:
				m.set_shader_parameter("tie", Vector4(0.05, 8.35, 0.0, 1.0) if knot == HairShape.BUN_TOP else Vector4(-0.42, 7.50, 0.0, 1.0))
		# `top` está em raios da cabeça; no molde, do olho ao cocuruto são 1.15 dm.
		var k := 1.15 if buzz or tied else 1.15 * float(r.face.get("hair_volume", 1.0))
		if buzz:
			top = minf(top, 0.05)
			side = minf(side, 0.04)
		m.set_shader_parameter("hair_a", Vector4(top * k, side * k, float(hs.get("front", 0.1)), float(hs.get("lift", 0.0))))
		if _veiled(f):
			# As mechas soltas já fazem o volume; a raiz da testa sai rente, sem topete.
			m.set_shader_parameter("hair_a", Vector4(0.05, 0.035, 0.0, 0.0))
		# Linha da testa, entradas e coroa rala: as mesmas medidas do retrato.
		m.set_shader_parameter("hair_d", Vector4(clampf(7.36 - float(r.face.get("hairline", -0.58)) * 1.15, 7.84, 8.26),
			clampf(float(r.face.get("recession", 0.0)), 0.0, 1.0),
			clampf(float(r.face.get("crown", 0.0)), 0.0, 1.0) * float(bool(r.face.get("balding", false))), 0.0))
		var rows := int(hs.get("rows", 0))
		var drawn_back := r.fem and rows > 0 and rows < 5
		if drawn_back:
			# Duas ou três tranças puxam o cabelo todo para trás; não são carreiras com o couro à mostra.
			rows = 0
			m.set_shader_parameter("tie", Vector4(-0.42, 7.35, 0.0, 1.0))
		m.set_shader_parameter("hair_b", Vector4(0.0 if drawn_back or (r.fem and tied) else float(hs.get("fd", 0)), float(bool(hs.get("ridge", false))), float(bool(hs.get("flat", false))), float(hs.get("part", 0))))
		if rows == 0 and not drawn_back and bool(hs.get("strands", false)):
			rows = 9
		# Cabelo liso com onda medida na foto fica abaixo de meio; o cacho é 1.
		m.set_shader_parameter("hair_c", Vector4(1.0 if bool(hs.get("curly", false)) else 0.45 * clampf(float(hs.get("wave", 0.0)), 0.0, 1.0), rows, clampf(float(hs.get("op", 1.0)), 0.25, 1.0), float(bool(hs.get("lu", false)))))
	var p := r.beard_recipe
	if r.beard_kind != HairShape.BD_NONE and not p.is_empty():
		m.set_shader_parameter("beard_a", Vector4(float(p.get("ch", 0.2)), float(p.get("sd", 0.0)), float(p.get("jw", 0.0)), float(p.get("cn", 0.0))))
		# No shader, bigode acima de 2 desce pelos cantos da boca: só a ferradura e o fu manchu fazem isso.
		var lip_hair := int(p.get("mu", 0))
		m.set_shader_parameter("beard_b", Vector4(float(lip_hair if lip_hair in [3, 7] else mini(lip_hair, 2)), float(p.get("so", 0.0)), float(p.get("nk", 0.0)), float(p.get("ln", 0.0))))
		m.set_shader_parameter("beard_c", Vector4(float(p.get("op", 0.9)), float(p.get("pt", 0.0)), float(p.get("sh", 0.0)), 0.0))
		m.set_shader_parameter("beard_cut", Vector4(float(p.get("fd", 0.0)), float(p.get("bend", 0.0)), float(p.get("wave", 0.0)), float(p.get("cleft", 0.0))))
		m.set_shader_parameter("beard_growth", Vector4(float(f.get("beard_flow", 0.0)), float(f.get("beard_grain", 1.0)),
				float(int(f.get("beard_seed", 0)) & 1023) / 1024.0, float(p.get("tri", 0.0))))
		m.set_shader_parameter("beard_silver", Vector3(maxf(gray, float(p.get("salt", 0.0))), float(p.get("wing", 0.0)), float(p.get("chin_salt", 0.0))))
	m.set_shader_parameter("soft_line", 1.0 if r.fem else 0.0)
	if scan.has("pelo") and (not r.fem or bool(hs.get("buzz", false))):
		m.set_shader_parameter("fur_map", scan.pelo)
		m.set_shader_parameter("furred", 1.0)
		var measured: Dictionary = portrait if portrait.has("franja") else scan
		if measured.has("franja") and not r.bald:
			# O corte da ficha encosta na linha da testa lida na foto: a quina da têmpora sai contínua.
			var line := HumanPortrait.brow_line(measured)
			var a: Vector4 = m.get_shader_parameter("hair_a")
			var d: Vector4 = m.get_shader_parameter("hair_d")
			m.set_shader_parameter("hair_d", Vector4(line.x + a.z * 0.10, (line.y - line.x - 0.06) / 0.26, d.z, d.w))
	if portrait.has("pelo"):
		m.set_shader_parameter("whole_fur", 2.0 if portrait.has("puro") else 1.0)
		m.set_shader_parameter("beard_off", float(portrait.get("dourada", 0.0)))
		# Bigode ou cavanhaque: a foto dá a densidade, mas o desenho da ficha diz onde pode haver pelo.
		m.set_shader_parameter("partial_beard", float(not portrait.has("puro") and r.beard_kind in [HairShape.BD_MUSTACHE, HairShape.BD_GOATEE]))
	var bound := r.tie > 0 or int(hs.get("bun", 0)) != HairShape.BUN_NONE or int(hs.get("rows", 0)) > 0
	# Preso também: na foto oficial quem luta de trança ou coque já está de trança ou coque.
	if not r.bald and not body.crown.is_empty() and (not bound or (portrait.has("puro") and r.tie > 0)):
		m.set_shader_parameter("hair_rim", body.crown.contorno)
		m.set_shader_parameter("under_locks", float(portrait.has("casco") and not HumanPortrait.nape_only(hs) and float(r.hair_shape.get("back", 0.0)) >= 0.2 and not bool(r.hair_shape.get("strands", false)) and int(r.hair_shape.get("bun", 0)) == 0))
		m.set_shader_parameter("rimmed", 1.0)
		# O retrato mostra fio onde a ficha dizia só sombra de máquina. Na navalha a cabeça fica como a foto: quase lisa.
		var c: Vector4 = m.get_shader_parameter("hair_c")
		m.set_shader_parameter("hair_c", Vector4(c.x, c.y, maxf(c.z, 0.92) if c.z > 0.5 else c.z, c.w))
	if portrait.has("fio_claro") and not portrait.has("puro") and m.get_shader_parameter("fur_map") != null and not bound:
		# O cabelo visto na foto vale fio por fio na testa e na têmpora, na pele e nas camadas.
		var lit: Color = portrait.fio_foto
		var true_c: Color = portrait.fio_claro
		m.set_shader_parameter("face_map", portrait.mapa)
		m.set_shader_parameter("photo_root", 1.0)
		m.set_shader_parameter("photo_lit", lit.r * 0.3 + lit.g * 0.6 + lit.b * 0.1)
		m.set_shader_parameter("photo_skin", portrait.tom.r * 0.3 + portrait.tom.g * 0.6 + portrait.tom.b * 0.1)
		m.set_shader_parameter("root_gain", FIBER_PAINT)
		m.set_shader_parameter("root_lift", fiber_lift(true_c))
		m.set_shader_parameter("root_scale", Vector3(true_c.r / maxf(lit.r, 0.02), true_c.g / maxf(lit.g, 0.02), true_c.b / maxf(lit.b, 0.02)))
		var root_lift := fiber_lift(true_c)
		m.set_shader_parameter("root_c", Vector3(true_c.r + root_lift.x, true_c.g + root_lift.y, true_c.b + root_lift.z) * FIBER_PAINT)
	m.set_shader_parameter("hair_tint", cooled(scan.get("cabelo", hair_tone(r.hair))))
	m.set_shader_parameter("beard_tint", painted(portrait.barba_clara) if portrait.has("barba_clara") else scan.get("barba", hair_tone(r.beard)))
	if portrait.has("puro"):
		# A raiz pintada na pele leva a cor do fio que nasce nela, e a pele devolve mais luz que ele.
		if portrait.has("cabelo"):
			m.set_shader_parameter("hair_tint", _root_seen(portrait.cabelo))
		if portrait.has("barba"):
			m.set_shader_parameter("beard_tint", _root_seen(portrait.barba))


## Mapa dos fios e o caminho deles sobre o crânio. O penteado escolhe de onde saem: do redemoinho, atrás do
## alto da cabeça; da testa, quando o cabelo vai para trás; da ponta da risca; ou do elástico, no cabelo preso.
func _strands(m: ShaderMaterial, hs: Dictionary, g: Vector4) -> void:
	var skull := Vector3(0.42, 7.50, 0.0)
	var from := Vector3(-0.42, 0.9075, clampf(float(r.face.get("crown_flow", 0.0)) * 2.0 + 0.05 * g.x, -0.16, 0.16))
	var twist := (0.45 + 0.45 * absf(g.y)) * (1.0 if g.x >= 0.0 else -1.0)
	var bun := int(hs.get("bun", HairShape.BUN_NONE))
	if bun != HairShape.BUN_NONE and bun != HairShape.BUN_PUFFS:
		from = (Vector3(0.05, 8.35, 0.0) if bun == HairShape.BUN_TOP else Vector3(-0.42, 7.50, 0.0)) - skull
		twist = 0.0
	elif int(hs.get("part", 0)) > 0 and not bool(hs.get("buzz", false)):
		from = Vector3(0.93, 0.16, 0.40 + 0.087 * g.x)
		twist = 0.0
	elif int(hs.get("flow", -1)) == 0 or float(hs.get("lift", 0.0)) > 0.0:
		from = Vector3(0.98, 0.10, 0.05 * g.x)
		twist = 0.0
	elif not bool(hs.get("curly", false)) and hs.has("sweep"):
		# O fio sai do redemoinho e vai para o lado em que a franja cai na foto.
		from.z -= 0.85 * float(hs.sweep)
	from = from.normalized()
	m.set_shader_parameter("swept", float(from.x > 0.5))
	m.set_shader_parameter("strand_from", Vector4(from.x, from.y, from.z, twist))
	var coil := int(hs.get("fiber", 0)) == 3
	if bool(hs.get("curly", false)) or coil:
		# Crespo baixo tem rolinho de 3 mm; o cacho solto chega a 8.
		var tight := coil and float(hs.get("top", 0.1)) < 0.12
		m.set_shader_parameter("strand_map", CURLS)
		m.set_shader_parameter("strand_run", Vector3(2.7, 2.7, 16.0) if tight else Vector3(1.6, 1.6, 10.0))
		return
	# O fio do mapa tem perto de 4 cm. Cabelo curto repete mais vezes, e o fio aparece no tamanho dele.
	var run := func(length: float) -> float: return clampf(0.20 / maxf(0.04, length * 1.15), 1.0, 2.6)
	m.set_shader_parameter("strand_map", STRANDS)
	m.set_shader_parameter("strand_run", Vector3(run.call(float(hs.get("top", 0.1))), run.call(float(hs.get("side", 0.06))), 9.0 if Quality.of("corpo") >= Quality.HIGH else 6.0))


static func hair_tone(c: Color) -> Color:
	# Nem o cabelo preto é preto puro: o fio devolve um pouco de castanho.
	# O loiro da ficha é amarelo; sob o refletor azulado ele ficaria verde, então puxa para o dourado.
	var h := lerpf(c.h, 0.095, 0.75) if c.h > 0.095 and c.h < 0.2 else c.h
	# A cor da ficha vem do retrato, com o flash atravessando o fio. No ginásio o cabelo escuro volta
	# a ser quase preto; o ruivo e o loiro, que já nascem claros, ficam como estão.
	# A cor é misturada pronta (não pelo matiz): num preto quase puro o matiz não quer dizer nada.
	var v := c.v * lerpf(0.95, 0.68, smoothstep(0.55, 0.85, c.s) * smoothstep(0.35, 0.6, c.v))
	var lit := Color.from_hsv(h, c.s * 0.9, clampf(v, 0.19, 0.70))
	var night := Color.from_hsv(0.07, 0.30, 0.12 + 0.22 * v).lerp(lit, 0.18)
	return lit.lerp(night, 1.0 - smoothstep(0.36, 0.56, c.v))


func eyes() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = EYE
	m.set_shader_parameter("iris_l", r._other_iris if r._other_iris_side > 0.0 else r.eye_col)
	m.set_shader_parameter("iris_r", r._other_iris if r._other_iris_side < 0.0 else r.eye_col)
	var pattern := int(r.face.get("cranial_seed", 0))
	var size := clampf(float(r.face.get("iris_scale", 1.0)), .91, 1.09)
	m.set_shader_parameter("stroma", Vector3(size,float(pattern & 1023)/1023.,float((pattern >> 10) & 1023)/1023.))
	return m


## Protetor bucal na cor do corner durante a luta, dentes na entrada e na equipe.
func teeth() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	# Dentro da boca os refletores chegam só pela fresta dos lábios.
	m.roughness = 0.54
	m.metallic_specular = 0.14
	var guard := not staff and r.outfit == ""
	m.albedo_color = r.corner.lerp(Color("#6B555C"), 0.54).darkened(0.54) if guard else Color("#A69A89")
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


func tongue() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("#592932")
	m.roughness = 0.35
	return m


## A raiz e as pontas partilham o mesmo limite sob os refletores.
## Preserva as diferenças de matiz quando o pigmento da ficha é muito claro.
static func fiber_tone(pigment: Color) -> Color:
	# A camada de fios devolve quase o dobro da luz da pele: sem esta conta o castanho escuro aparecia ruivo.
	var c := pigment * minf(0.56, 0.30 / maxf(pigment.get_luminance(), 0.01))
	return Color(c.r * 0.97, c.g * 1.03, c.b, 1.0)


## Como a jaula devolve a claridade do fio, na mesma conta de `SEEN_TOP` (teto, força, curva e sobra), e o quanto ela
## esquenta a cor. Medido com tools/semelhanca_sheet.gd --fios. `fio` e `pelo` são o cabelo e a barba fio por fio;
## `camada` e `pelo_camada`, os dos perfis leves; `mecha`, o cabelo solto e a trança.
const FIBRE_BACK := {
	"fio": [Vector4(0.707, 7.241, 2.373, 0.047), 1.0],
	"pelo": [Vector4(0.723, 2.762, 1.799, 0.056), 0.8],
	"camada": [Vector4(0.809, 4.618, 1.444, 0.049), 1.4],
	"pelo_camada": [Vector4(1.000, 1.167, 1.408, 0.061), 1.0],
	"mecha": [Vector4(0.831, 6.581, 1.630, 0.038), 0.6],
}


## O pigmento que aparece na luta com a cor `c`, a do cabelo na foto oficial.
static func fibre_back(c: Color, kind: String) -> Color:
	var k: Vector4 = FIBRE_BACK[kind][0]
	var cast: float = FIBRE_BACK[kind][1]
	c = neutral_fibre(c)
	var y := maxf(c.r * 0.3 + c.g * 0.6 + c.b * 0.1, 0.01)
	var left := -log(maxf(1.0 - y * 0.92 / k.x, 0.04)) - k.w
	var l := clampf(pow(maxf(left, 0.0004) / k.y, 1.0 / k.z), 0.02, 0.92)
	return Color(clampf(l * c.r / y * (1.0 - 0.07 * cast), 0.0, 1.0), clampf(l * c.g / y * (1.0 + 0.02 * cast), 0.0, 1.0), clampf(l * c.b / y * (1.0 + 0.06 * cast), 0.0, 1.0))


## Raiz, fio e ponta das mechas soltas (`hair_fall.gd`), já como pigmento. `corte.cor` traz as três cores como se veem no
## retrato; sem ela vale a cor do fio que a foto mostra, com a raiz um pouco mais fechada.
const LOCK_PAINT := 0.42


static func lock_tones(r: Rig2D, shown: Dictionary) -> Array:
	var given: Array = (r.face.get("corte", {}) as Dictionary).get("cor", [])
	var seen: Color = shown.get("fio_claro", shown.get("cabelo", worn(r.hair)))
	var out := [seen.darkened(0.22), seen, seen.lightened(0.04)]
	for i in given.size():
		out[i] = Color(String(given[i]))
	for i in 3:
		# O reflexo do fio clareia e lava a cor: o pigmento é mais fechado e mais vivo do que se vê.
		var c: Color = out[i]
		var l := c.r * 0.3 + c.g * 0.6 + c.b * 0.1
		out[i] = Color(maxf(0.0, lerpf(l, c.r, 1.3)) * LOCK_PAINT, maxf(0.0, lerpf(l, c.g, 1.3)) * LOCK_PAINT, maxf(0.0, lerpf(l, c.b, 1.3)) * LOCK_PAINT, 1.0)
	return out


## Cor das camadas de fio: a da foto quando ela mostra o fio, senão a da ficha.
func shell_tone(beard: bool) -> Color:
	var mean := "barba" if beard else "cabelo"
	if portrait.has("puro") and portrait.has(mean):
		return fibre_back(portrait[mean], "pelo_camada" if beard else "camada")
	var key := "barba_clara" if beard else "fio_claro"
	if portrait.has(key):
		return shelled(portrait[key])
	if beard and scan.has("barba"):
		return fiber_tone(scan.barba)
	if not beard and scan.has("cabelo"):
		return fiber_tone(scan.cabelo)
	return shelled(worn(r.beard if beard else r.hair))


func hair(beard: bool) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = HAIR
	head_fields(m)
	m.set_shader_parameter("beard", beard)
	m.set_shader_parameter("detail_fibers", Quality.of("corpo") >= Quality.HIGH)
	m.set_shader_parameter("root_tone", Color((scan.get("tom", tone(r.skin)) as Color) * FIBER_SHELL, 1.0))
	_pigments(m, beard)
	return m


func _pigments(m: ShaderMaterial, beard: bool) -> void:
	m.set_shader_parameter("dm", body.unit)
	m.set_shader_parameter("tint", shell_tone(beard))
	if beard:
		return
	if portrait.has("cor_fios"):
		m.set_shader_parameter("hair_photo", portrait.cor_fios)
		m.set_shader_parameter("dyed", 1.0)
	var flow := int(r.hair_shape.get("flow", -1))
	m.set_shader_parameter("comb", 1.0 if flow == 0 or int(r.hair_shape.get("part", 0)) > 0 else (0.75 if float(r.hair_shape.get("front", 0.0)) > 0.35 else 0.35))
	if int(r.hair_shape.get("dz", 0)) > 0:
		var dye: Color = r.hair_shape.get("dc", r.hair)
		m.set_shader_parameter("tips", Color(dye, 0.95))


## Cor do fio solto: a média do cabelo inteiro na foto, puxada para a claridade do fio iluminado. As camadas pediam a cor
## mais fechada porque uma fazia sombra na outra; aqui a sombra entre os fios já é desenhada.
static func thread(seen: Color, lit: Color) -> Color:
	var a := seen.r * 0.3 + seen.g * 0.6 + seen.b * 0.1
	var b := lit.r * 0.3 + lit.g * 0.6 + lit.b * 0.1
	# O claro saía rosado: a luz soma vermelho e a lona devolve azul. O preto continua neutro.
	var c := painted(seen)
	var fair := Color(seen.r * 0.84, seen.g * 0.80, seen.b * 0.68)
	c = cooled(c.lerp(fair, smoothstep(0.10, 0.26, a)))
	return Color(c * clampf(maxf(a, b) / maxf(a, 0.02), 1.0, 1.35), 1.0)


## Castanho de pouca cor: o refletor e a luz que atravessa o fio somam vermelho, e o moreno da foto saía quase ruivo.
## O preto, o loiro e o ruivo de verdade ficam como estão.
static func cooled(c: Color) -> Color:
	var a := c.r * 0.3 + c.g * 0.6 + c.b * 0.1
	var k := smoothstep(0.09, 0.15, a) * (1.0 - smoothstep(0.25, 0.34, a)) * (1.0 - smoothstep(1.42, 1.54, c.r / maxf(c.g, 0.01)))
	return Color(c.r * (1.0 - 0.09 * k), c.g * (1.0 + 0.05 * k), c.b * (1.0 + 0.10 * k), c.a)


func threaded(beard: bool) -> bool:
	return HumanStrands.wanted(r, HumanStrands.Kind.BEARD if beard else HumanStrands.Kind.HAIR)


## Material dos fios de HumanStrands: o mesmo corte e as mesmas cores das camadas.
func strands(kind: HumanStrands.Kind) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = HumanStrands.SHADER
	head_fields(m)
	m.set_shader_parameter("root_tone", Color((scan.get("tom", tone(r.skin)) as Color) * FIBER_SHELL, 1.0))
	_pigments(m, kind == HumanStrands.Kind.BEARD)
	if kind == HumanStrands.Kind.HAIR and portrait.has("cabelo") and int(r.hair_shape.get("dz", 0)) == 0:
		m.set_shader_parameter("tint", thread(portrait.cabelo, portrait.get("fio_claro", portrait.cabelo)))
	var dyed: Array = (r.face.get("corte", {}) as Dictionary).get("cor", [])
	if kind == HumanStrands.Kind.HAIR and dyed.size() > 1:
		# O fio curto do alto tem a cor das mechas que nascem ao lado dele.
		m.set_shader_parameter("tint", thread(Color(String(dyed[0])).lerp(Color(String(dyed[1])), 0.6), Color(String(dyed[1]))))
	elif portrait.has("puro") and kind != HumanStrands.Kind.BROW:
		var beard := kind == HumanStrands.Kind.BEARD
		var mean := "barba" if beard else "cabelo"
		if portrait.has(mean) and (beard or int(r.hair_shape.get("dz", 0)) == 0):
			# O pelo solto pega mais luz que a raiz: com a mesma cor a barba escura parecia grisalha.
			var seen: Color = portrait[mean]
			var fair := 0.66 if beard else 1.0
			if not beard:
				# A média da foto inclui o vão escuro entre as mechas; o fio em si é mais claro.
				seen = seen.lerp(portrait.fio_claro, 0.45)
			m.set_shader_parameter("tint", fibre_back(seen, "pelo" if beard else "fio") * fair)
	if kind == HumanStrands.Kind.BROW:
		var slit := int(r.face.get("brow_slit", 0))
		m.set_shader_parameter("brow_style", brow_style(r))
		m.set_shader_parameter("brow_trim", Vector2(float(slit % 10 > 0), float(slit >= 10)))
		m.set_shader_parameter("tips", Color(0, 0, 0, 0))
		if scan.has("mapa"):
			m.set_shader_parameter("face_map", scan.mapa)
			m.set_shader_parameter("brow_photo", 2.0 if portrait.has("puro") else 1.0)
			var seen: Color = portrait.get("tom", scan.tom)
			m.set_shader_parameter("photo_skin", seen.r * 0.3 + seen.g * 0.6 + seen.b * 0.1)
			m.set_shader_parameter("root_gain", scan_gain)
		else:
			m.set_shader_parameter("tint", (r.face.get("brow_col", r.hair) as Color).darkened(0.1))
	return m


## Camadas do cabelo ou da barba, só com os triângulos da região. Vazio quando não há fio com volume.
func fibers(head: Array, beard: bool) -> Array:
	if threaded(beard):
		# Com fio de verdade a camada só fazia touca: quem cobre o couro entre os fios é a raiz pintada na pele.
		return []
	var seen := not body.crown.is_empty()
	if beard:
		# A equipe do córner fica sem camada: a barba aparada sai da raiz pintada na pele. Com seis camadas ela virava musgo no plano fechado.
		if r.beard_kind == HairShape.BD_NONE or r.beard_kind == HairShape.BD_STUBBLE or r.duty in WalkHat3D.CREW:
			return []
	elif r.bald or r.hair_shape.is_empty() or (bool(r.hair_shape.get("buzz", false)) and float(r.hair_shape.get("op", 1.0)) < 0.5 and not seen):
		# A máquina zero é só a sombra da raiz na pele.
		return []
	var c0: PackedFloat32Array = head[Mesh.ARRAY_CUSTOM0]
	var idx: PackedInt32Array = head[Mesh.ARRAY_INDEX]
	var tags: PackedColorArray = head[Mesh.ARRAY_COLOR]
	var n := c0.size() / 4
	var use := PackedByteArray()
	use.resize(n)
	for i in n:
		var x := c0[i * 4]
		var y := c0[i * 4 + 1]
		if tags[i].b > 0.6:
			continue
		if beard:
			use[i] = int(x > 0.5 and y < 7.4 and y > 5.75)
		else:
			use[i] = int(y > 6.45 and (x < 1.05 or y > 7.7) and (y > 7.0 or x < 0.95))
	var map := PackedInt32Array()
	map.resize(n)
	map.fill(-1)
	var keep := PackedInt32Array()
	var tri := PackedInt32Array()
	for i in range(0, idx.size(), 3):
		if use[idx[i]] and use[idx[i + 1]] and use[idx[i + 2]]:
			for k in 3:
				var q := idx[i + k]
				if map[q] < 0:
					map[q] = keep.size()
					keep.append(q)
				tri.append(map[q])
	if tri.is_empty():
		return []
	var layers: int = LAYERS[Quality.of("corpo")]
	# O árbitro divide o quadro com os lutadores a luta inteira: cabelo e barba dele não são de figurante.
	var extra := staff and r.outfit != "ring" and not r.duty in ["arbitro", "medico"]
	if staff:
		layers = mini(layers, 6 if extra else 12)
	if not beard and bool(r.hair_shape.get("buzz", false)):
		layers = mini(layers, 5)
	if beard and r.beard_length < 0.05:
		layers = mini(layers, 7)
	var v0: PackedVector3Array = head[Mesh.ARRAY_VERTEX]
	var n0: PackedVector3Array = head[Mesh.ARRAY_NORMAL]
	var b0: PackedInt32Array = head[Mesh.ARRAY_BONES]
	var w0: PackedFloat32Array = head[Mesh.ARRAY_WEIGHTS]
	var v := PackedVector3Array()
	var nn := PackedVector3Array()
	var cs := PackedColorArray()
	var cc := PackedFloat32Array()
	var bs := PackedInt32Array()
	var ws := PackedFloat32Array()
	for q in keep:
		v.append(v0[q])
		nn.append(n0[q])
		cs.append(tags[q])
		cc.append_array([c0[q * 4], c0[q * 4 + 1], c0[q * 4 + 2], 0.0])
		bs.append_array(b0.slice(q * 4, q * 4 + 4))
		ws.append_array(w0.slice(q * 4, q * 4 + 4))
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	var av := PackedVector3Array()
	var an := PackedVector3Array()
	var ac := PackedColorArray()
	var a0 := PackedFloat32Array()
	var ab := PackedInt32Array()
	var aw := PackedFloat32Array()
	var ai := PackedInt32Array()
	for l in layers:
		var base := av.size()
		av.append_array(v)
		an.append_array(nn)
		ac.append_array(cs)
		ab.append_array(bs)
		aw.append_array(ws)
		# As camadas se juntam perto da ponta, onde o vão entre elas apareceria no contorno.
		var h := 1.0 - pow(1.0 - float(l + 1) / layers, 1.5)
		var c := cc.duplicate()
		for i in keep.size():
			c[i * 4 + 3] = h
		a0.append_array(c)
		var t := tri.duplicate()
		for i in t.size():
			t[i] += base
		ai.append_array(t)
	# A silhueta da barba vista de perfil expõe o vão entre as camadas.
	# Fitas da raiz à ponta cobrem o queixo usando só índices da malha
	# existente. O mesmo recorte do fio serve nos dois lados da fita.
	if beard and r.beard_length > 0.092:
		var tip := (layers - 1) * keep.size()
		var root := (layers / 4) * keep.size()
		for i in range(0, tri.size(), 6):
			var a := tri[i]
			var b := tri[i + 1]
			if cc[a * 4 + 1] < 6.67 and cc[a * 4] > 0.75:
				var c := tri[i + 2]
				ai.append_array([a + root, b + root, b + tip, a + root, b + tip, a + tip,
						a + root, c + root, c + tip, a + root, c + tip, a + tip])
	# Fitas entre as camadas do topo. Perto do contorno a câmera vê
	# os intervalos entre as cascas. Usar os mesmos vértices orientados
	# ao longo da mecha para preencher esses vãos sem duplicar ossos.
	if not beard and not extra and not bool(r.hair_shape.get("buzz", false)):
		var tip := (layers - 1) * keep.size()
		var root := (layers / 5) * keep.size()
		for i in range(0,tri.size(),6):
			var a := tri[i]
			if cc[a*4+1] < 7.73:
				continue
			var b := tri[i+1]
			var c := tri[i+2]
			ai.append_array([a+root,b+root,b+tip, a+root,b+tip,a+tip,
					a+root,c+root,c+tip, a+root,c+tip,a+tip])
	# Fios soltos com dois segmentos, na mesma superfície das camadas.
	# Herdam o peso ósseo da raiz. A ponta curva e a espessura são
	# resolvidas pelo material já na pose atual. Sem sorteio na carreira.
	var loose := not extra and Quality.of("corpo") >= Quality.HIGH
	if beard:
		loose = loose and r.beard_length > 0.066
	else:
		loose = loose and not bool(r.hair_shape.get("buzz", false)) and int(r.hair_shape.get("rows", 0)) == 0 and r.tie == 0
	if loose:
		var ultra := Quality.of("corpo") == Quality.ULTRA
		var budget := 1040 if ultra else 640
		var seed_value := int(r.face.get("beard_seed" if beard else "hair_seed", 0))
		var roots := PackedInt32Array()
		for q in keep.size():
			var x := cc[q * 4]
			var y := cc[q * 4 + 1]
			var z := cc[q * 4 + 2]
			if beard:
				if y > 6.75 or (x > 1.18 and y > 6.47 and absf(z) < 0.26):
					continue
			elif y < 7.62 or (y < 7.87 and x > 1.06):
				continue
			roots.append(q)
		# Amostrar toda a área elegível, até nos modelos mais densos.
		var count := mini(roots.size() * (3 if ultra else 1), budget)
		var stride := float(roots.size()) / maxi(1, count)
		for sample in count:
			var q := roots[int(sample * stride)]
			var off := q * 4
			var base := av.size()
			var salt := sample * 827 if ultra else 0
			var phase := float(hash(q ^ seed_value ^ salt) & 255) / 255.0
			var bones := bs.slice(off, off + 4)
			var weights := ws.slice(off, off + 4)
			for j in 5:
				av.append(v[q])
				an.append(nn[q])
				ac.append(Color(phase, 0.5 if j == 4 else float(j % 2), cs[q].b))
				ab.append_array(bones)
				aw.append_array(weights)
				# Altura negativa identifica o fio, positiva a camada.
				a0.append_array([cc[off], cc[off + 1], cc[off + 2], -1.08 if j == 4 else (-0.76 if j > 1 else -0.41)])
			ai.append_array([base, base + 1, base + 2, base + 1, base + 3, base + 2, base + 2, base + 3, base + 4])
	arr[Mesh.ARRAY_VERTEX] = av
	arr[Mesh.ARRAY_NORMAL] = an
	arr[Mesh.ARRAY_COLOR] = ac
	arr[Mesh.ARRAY_CUSTOM0] = a0
	arr[Mesh.ARRAY_BONES] = ab
	arr[Mesh.ARRAY_WEIGHTS] = aw
	arr[Mesh.ARRAY_INDEX] = ai
	return arr


## Barra na coxa, folga, fenda e altura do cós do calção do atleta.
func shorts_cut() -> Vector4:
	# kit_width dá a escala do bordado. O caimento tem regulagem independente.
	var length := clampf(r.kit_length, 0.82, 1.12)
	var ease := clampf(r.kit_fit, 0.65, 1.30)
	if r.boxing:
		return Vector4(0.92 + (length - 1.0) * (0.25 if length > 1.0 else 0.66), 0.40 * ease, 0.0, -0.33)
	var kit: Vector2 = CUTS.get(r.kit_cut, CUTS.medio)
	var block := Wardrobe.block(maxi(0, Wardrobe.CUT_IDS.find(r.kit_cut)), r.fem)
	var hem := clampf(block.x * 0.68 * length, 0.30, 0.95)
	# Ao encurtar, limitar a abertura para que ela não chegue ao
	# quadril mesmo com o joelho alto. O modelo duplo só curva a barra.
	var slit := minf(kit.y * length, (hem - 0.26) / 0.85) if kit.y > 0.1 else kit.y
	# O cós assenta na crista do quadril, abaixo do umbigo, como em quem luta de bermuda. Em cima do umbigo ele encurtava o tronco.
	# Nelas a bermuda solta cai mais rente: com a folga deles, a perna do short virava uma saia.
	var loose := kit.x * ease * (0.72 if r.fem and kit.x > 0.1 else 1.0)
	return Vector4(hem, loose, slit, -0.235 if r.fem else (-0.20 if r.kit_cut == "thai" else -0.18))


## Altura no molde neutro, em dm. O recuo começa sob o elástico e
## termina antes da abertura mais alta da barra, mesmo com o joelho alto.
func lining_limits(cut: Vector4) -> Vector2:
	if r.outfit == "walk":
		return Vector2(0.5 - cut.w * 5.35, 0.486 - 2.2 * (cut.x - cut.z * 0.35))
	var seat := 0.486 - cut.w * 5.404 - 0.041
	# No modelo duplo quem encosta na coxa é o forro, que desce além da barra de fora: medido pela barra, a coxa dobrada furava o forro.
	if r.kit_cut == "duplo" and not r.boxing:
		return Vector2(seat, 0.486 - 4.181 * (liner_hem(cut) - 0.015) - 0.28)
	var tight := cut.y < 0.024
	var rise := 0.015 if tight else 0.104
	var slit := cut.z * (0.85 if cut.z > 0.1 else 0.35)
	# Na compressão, a pele retoma todo o volume 2,8 cm abaixo da
	# barra. O recorte termina 2,2 cm antes, coberto pela malha.
	var liner := 0.486 - 4.181 * (cut.x - slit - rise) - (0.28 if tight else 0.08)
	return Vector2(seat, liner)


## Entre os dois pontos de apoio de um painel, o tecido passa por cima
## da depressão. Mede o relevo no corpo já individualizado. Os extremos
## do recorte, o vão das pernas e o contorno lateral ficam livres.
func bridge(d: HumanData, p: PackedVector3Array) -> PackedVector3Array:
	const ROWS := 42
	var out := p.duplicate()
	var front := PackedFloat32Array()
	var back := PackedFloat32Array()
	front.resize(ROWS)
	back.resize(ROWS)
	var span: Array = d.info.parts.cloth
	var first := -0.81 if r.fem else -0.23
	var cloth := d.cloth
	var ids := d.rpos
	var cut := shorts_cut()
	var slack := smoothstep(0.025,0.18,cut.y)
	var scale := float(ROWS - 1) / (0.33-first)
	var section := PackedInt32Array()
	for i in range(span[0],span[1]):
		var k := ids[i]
		var y := cloth[k].y
		if y < first or y > 0.33 or absf(d.pos[k].z) > 1.02:
			continue
		var row := clampi(roundi((y-first)*scale),0,ROWS-1)
		front[row] = maxf(front[row],p[k].x)
		back[row] = maxf(back[row],-p[k].x)
		section.append(k)
	# Preencher os intervalos entre anéis antes de projetar o recorte.
	for line in [front,back]:
		for pass_ in 3:
			var prev: PackedFloat32Array = line.duplicate()
			for i in range(1,ROWS-1):
				var mid := (prev[i-1]+prev[i+1])*.5
				line[i] = lerpf(prev[i],mid,.58) if prev[i] > 0.0 else mid
	for k in section:
		var y := cloth[k].y
		var x := d.pos[k].x
		var z := absf(d.pos[k].z)
		var cup := smoothstep(-0.788,-0.699,y) * (1.0-smoothstep(-0.536,-0.448,y))
		# Quanto mais solto o calção, mais ele passa reto de um glúteo ao outro e de uma coxa à outra. Colado no
		# sulco, o pano parecia pintado no corpo e engolia a marca da traseira.
		var low := lerpf(0.016, 0.115, slack)
		var seat := smoothstep(-0.21,-0.04 - 0.07*slack,y) * (1.0-smoothstep(low,low + 0.171,y))
		var weight := maxf(cup if x > 0.0 else 0.0, seat * lerpf(0.25, 0.96 if x < 0.0 else 0.82, slack))
		weight *= (1.0-smoothstep(lerpf(.14, .34, slack),lerpf(.90, 1.0, slack),z)) * smoothstep(.08,.57,absf(x))
		if weight <= 0.0:
			continue
		var row := clampf((y-first)*scale,0.0,ROWS-1.001)
		var i := floori(row)
		var line := front if x > 0.0 else back
		var gap := lerpf(line[i],line[i+1],row-i) - absf(p[k].x)
		out[k].x += signf(x) * weight * clampf(gap,0.0,lerpf(0.35, 0.62, slack)*body.unit)
	if r.fem:
		_seat_straps(d, p, out)
	return out


## No molde o pano do ombro passa até 2,7 cm acima do trapézio, e a alça ficava solta no ar. Daqui para cima
## ela assenta no triângulo de pele que cobre.
func _seat_straps(d: HumanData, p: PackedVector3Array, out: PackedVector3Array) -> void:
	var held := d.straps()
	if held.is_empty():
		return
	var ids: PackedInt32Array = held[0]
	var tri: PackedInt32Array = held[1]
	var at: PackedVector3Array = held[2]
	for i in ids.size():
		var k := smoothstep(0.80, 0.90, -d.cloth[ids[i]].y)
		if k <= 0.0:
			continue
		var a := p[tri[i * 3]]
		var b := p[tri[i * 3 + 1]]
		var c := p[tri[i * 3 + 2]]
		var skin := a * at[i].x + b * at[i].y + c * at[i].z
		out[ids[i]] = out[ids[i]].lerp(skin + (b - a).cross(c - a).normalized() * 0.026 * body.unit, k)


## Cortar os painéis antes de enviar a roupa à GPU. O molde inteiro
## inclui mangas e calças até o pé. Preservar os triângulos da transição
## e a margem que a bainha alcança ao frear a coxa.
func panels(arr: Array) -> Array:
	if r.outfit != "":
		return arr
	var cut := shorts_cut()
	var layered := r.kit_cut == "duplo" and not r.boxing
	var start := -1.01 if r.fem else cut.w - 0.01
	var inner_stop := liner_hem(cut) + 0.024 if layered else 0.0
	var stop := cut.x + 0.054
	var c: PackedFloat32Array = arr[Mesh.ARRAY_CUSTOM0]
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var kept := PackedInt32Array()
	var lining := PackedInt32Array()
	for j in range(0, idx.size(), 3):
		var a := idx[j] * 4
		var b := idx[j + 1] * 4
		var d := idx[j + 2] * 4
		if c[a] == 2.0 and c[b] == 2.0 and c[d] == 2.0:
			continue
		var low := minf(c[a+1], minf(c[b+1], c[d+1]))
		var high := maxf(c[a+1], maxf(c[b+1], c[d+1]))
		if low <= stop and high >= start:
			kept.append(idx[j])
			kept.append(idx[j+1])
			kept.append(idx[j+2])
		if layered and high >= cut.x - 0.21 and low <= inner_stop:
			if c[a] == 1.0 and c[b] == 1.0 and c[d] == 1.0:
				lining.append(idx[j])
				lining.append(idx[j+1])
				lining.append(idx[j+2])
	if layered:
		# Só a aba de fora recebe a inércia do tecido livre. Mesmo
		# esqueleto e desenho, com o canal 3 reservado para o forro.
		var remap := {}
		var vertices: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		var uv: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
		var tags: PackedColorArray = arr[Mesh.ARRAY_COLOR]
		var bones: PackedInt32Array = arr[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
		for i in lining:
			if not remap.has(i):
				remap[i] = vertices.size()
				vertices.append(vertices[i])
				normals.append(normals[i])
				uv.append(uv[i])
				tags.append(tags[i])
				for k in 4:
					var p := i*4 + k
					c.append(3.0 if k == 0 else c[p])
					bones.append(bones[p])
					weights.append(weights[p])
			kept.append(remap[i])
		arr[Mesh.ARRAY_VERTEX] = vertices
		arr[Mesh.ARRAY_NORMAL] = normals
		arr[Mesh.ARRAY_TEX_UV] = uv
		arr[Mesh.ARRAY_COLOR] = tags
		arr[Mesh.ARRAY_BONES] = bones
		arr[Mesh.ARRAY_WEIGHTS] = weights
		arr[Mesh.ARRAY_CUSTOM0] = c
	arr[Mesh.ARRAY_INDEX] = kept
	return arr


static func liner_hem(cut: Vector4) -> float:
	return minf(0.89, cut.x * Wardrobe.LINER_END / Wardrobe.BLOCKS[5].x)


func cloth() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = CLOTH
	m.set_shader_parameter("dm", body.unit)
	var cut := shorts_cut()
	var upper := Vector4.ZERO
	var main := r.shorts
	var trim := r.trim
	var stripe := 1.0 if r.kit_stripe else 0.0
	var rough := 0.62
	var shine := 0.32
	if r.outfit in ["ref", "polo", "walk", "suit"]:
		# Sarja, piquê, algodão e lã espalham a luz. Com o brilho do calção a calça do árbitro parecia de couro.
		rough = 0.90 if r.outfit != "suit" else 0.80
		shine = 0.09 if r.outfit != "suit" else 0.14
	elif r.outfit == "ring":
		# Malha de algodão com elastano: fosca. Brilhando, o conjunto parecia de couro.
		rough = 0.84
		shine = 0.13
	if r.outfit == "":
		var weave := Wardrobe.weave(r.kit_fabric)
		# Preservar a faixa especular do cetim de boxe. A trama técnica
		# de MMA espalha a luz, inclusive nas áreas impressas.
		rough = lerpf(0.72, 0.46, weave.y) if r.boxing else lerpf(0.84, 0.64, weave.y)
		shine = lerpf(0.24, 0.40, weave.y) if r.boxing else lerpf(0.16, 0.29, weave.y)
		m.set_shader_parameter("fight_kit", true)
		m.set_shader_parameter("cloth_type", r.kit_fabric)
		m.set_shader_parameter("textile", weave)
		m.set_shader_parameter("emblem", KitPrint.emblem(r.kit_title))
		m.set_shader_parameter("patch", r.kit_label != "")
		m.set_shader_parameter("liner", Wardrobe.lining(main))
		m.set_shader_parameter("liner_end", liner_hem(cut) if r.kit_cut == "duplo" and not r.boxing else 0.0)
		m.set_shader_parameter("boxing_kit", r.boxing)
		m.set_shader_parameter("band_width", 0.16 if r.boxing else (0.112 if r.kit_cut == "thai" else 0.072))
		m.set_shader_parameter("panel", r.kit_panel)
		m.set_shader_parameter("binding", r.kit_piping != 0)
		m.set_shader_parameter("piping", r.piping_color())
	if r.fem:
		upper = Vector4(1.0, 0.0, 0.0, 0.0)
	match r.outfit:
		"ref", "polo":
			cut = Vector4(2.02, 0.22, 0.0, -0.24)
			upper = Vector4(2.0, 0.62, 0.16, 0.0)
			main = Color("#17181C")
			stripe = 0.0
			if r.duty in WalkHat3D.CREW:
				# A camiseta da equipe é a do atleta: por fora da calça, com a barra no quadril.
				# Com a de pano por cima, o cós volta para a cintura: a barra sobe quando ele ergue o braço.
				cut.w = -0.03 if r.tee_look.is_empty() else -0.30
				upper.z = 0.18
			if r.duty in ["arbitro", "medico"]:
				main = Color("#121317") if r.duty == "arbitro" else r.shorts
				m.set_shader_parameter("polo", 1.0)
				m.set_shader_parameter("belted", 1.0)
				m.set_shader_parameter("band_width", 0.082)
				m.set_shader_parameter("emblem", KitPrint.emblem(false))
				m.set_shader_parameter("folds_map", FOLDS)
				m.set_shader_parameter("folds_shade", FOLDS_SHADE)
				m.set_shader_parameter("folds_on", 0.62)
		"suit":
			# O paletó é pano à parte (`shirt_3d.gd`); daqui só se vê a calça.
			cut = Vector4(2.04, 0.20, 0.0, -0.30)
			upper = Vector4(2.0, 1.93, 0.17, 1.0)
			main = r.shorts
			stripe = 0.0
		"ring":
			cut = Vector4(0.20, 0.03, 0.0, -0.18)
			upper = Vector4(1.0, 0.0, 0.0, 0.0)
			main = r.shirt
			stripe = 0.0
			m.set_shader_parameter("promo", true)
			m.set_shader_parameter("belted", 1.0)
			m.set_shader_parameter("band_width", 0.078)
			m.set_shader_parameter("emblem", KitPrint.emblem(false))
		"walk":
			# Camisa ou moletom por fora do calção, com a barra no quadril.
			cut = Vector4(maxf(cut.x, 0.76), 0.27, 0.0, -0.04)
			upper = Vector4(2.0, 0.62 if r.walk_top < 2 else 1.9, 0.18, 0.0)
	if r.outfit == "" and cut.y > 0.1:
		m.set_shader_parameter("folds_map", FOLDS)
		m.set_shader_parameter("folds_shade", FOLDS_SHADE)
		m.set_shader_parameter("folds_on", smoothstep(0.10, 0.30, cut.y))
	m.set_shader_parameter("cut", cut)
	m.set_shader_parameter("upper", upper)
	if r.outfit == "" and upper.x > 0.5:
		m.set_shader_parameter("body_blood", BloodMaps.get_all(int(Quality.of("texturas") < 1)).get("body_blood"))
	m.set_shader_parameter("shoes", staff or (r.outfit == "walk" and not r.boxing))
	m.set_shader_parameter("main_c", main)
	m.set_shader_parameter("trim_c", trim if not staff or r.outfit == "ring" or r.duty in ["arbitro", "medico"] else main.lightened(0.06))
	m.set_shader_parameter("band_c", Color("#ECEBE6") if r.outfit == "ring" else Color("#0C0C0E") if staff else (main if r.outfit == "walk" else trim if r.kit_band else main.lightened(0.05)))
	m.set_shader_parameter("top_c", (r.shirt if staff or r.outfit == "walk" else r.shorts.darkened(0.1)))
	var art := r.kit_pattern - Wardrobe.ALL_OVER + 1 if r.outfit == "" and not r.boxing else 0
	if art > 0:
		var tones := Wardrobe.tones(main, r.kit_thread if r.kit_thread.a > 0.0 else r.trim, r.kit_pattern)
		m.set_shader_parameter("art", art)
		m.set_shader_parameter("art_a", tones[0])
		m.set_shader_parameter("art_b", tones[1])
		m.set_shader_parameter("art_c", tones[2])
		m.set_shader_parameter("art_seed", float(absi(hash([r.kit_label, r.shorts, r.trim, r.face.get("seed", 0)])) % 97) / 97.0)
	var slots := _sponsors(m, main, trim, stripe) if r.outfit == "" and not r.boxing else 0
	# Com a marca na lateral inteira, o desenho da coxa sai: os dois juntos viravam um borrão.
	var print := KitPrint.get_pattern(r.kit_pattern, r.kit_width) if not staff and art < 1 and slots & KitBrands.SIDE == 0 and r.kit_own.is_empty() else null
	if print != null:
		m.set_shader_parameter("print_map", print)
		m.set_shader_parameter("thread", r.kit_thread if r.kit_thread.a > 0.0 else r.trim)
	if r.outfit == "" and r.kit_label != "":
		m.set_shader_parameter("badge", KitLabel.texture(r.kit_label, r.kit_nation, KitLabel.ink(r.shorts)))
	elif r.outfit == "walk" and (r.walk_name if r.walk_name != "" else r.kit_label) != "":
		m.set_shader_parameter("badge", KitLabel.texture(r.walk_name if r.walk_name != "" else r.kit_label, r.kit_nation, KitLabel.ink(r.shirt)))
		m.set_shader_parameter("lettered", true)
	elif r.duty in ["tecnico", "auxiliar"] and r.walk_name != "":
		# A equipe veste o nome do atleta dela.
		m.set_shader_parameter("badge", KitLabel.texture(r.walk_name, r.kit_nation, KitLabel.ink(r.shirt)))
		m.set_shader_parameter("lettered", true)
	elif r.duty == "medico":
		# A função nas costas e, menor, no peito: de qualquer câmera se sabe quem entrou.
		m.set_shader_parameter("badge", KitLabel.texture(MedicKit3D.word_of(), "+", r.trim))
		m.set_shader_parameter("lettered", true)
	if r.tee_print != null and (r.outfit == "walk" or r.duty in ["tecnico", "auxiliar"]):
		m.set_shader_parameter("chest_map", r.tee_print)
		m.set_shader_parameter("chest_on", 1.0)
		m.set_shader_parameter("chest_ink", Color("#23252B") if r.shirt.get_luminance() > 0.45 else Color("#EDEBE4"))
	m.set_shader_parameter("fabric", Vector4(rough, shine, stripe, float(print != null)))
	if r.outfit == "" and not r.kit_own.is_empty():
		ShortsDesign.on_cloth(m, r, cut)
	return m


## Costura as marcas no calção e devolve os lugares usados.
func _sponsors(m: ShaderMaterial, main: Color, trim: Color, stripe: float) -> int:
	if r.kit_brands.is_empty():
		return 0
	var slots := int(r.kit_brands.slots)
	# Na coxa esquerda o nome e a bandeira do atleta têm preferência.
	if r.kit_label != "":
		slots &= ~KitBrands.THIGH
	var sheet := KitBrands.sheet(r.kit_brands.names)
	m.set_shader_parameter("brands", sheet.map)
	m.set_shader_parameter("brand_size", sheet.size)
	m.set_shader_parameter("brand_ink", Wardrobe.badge_ink(main, false))
	m.set_shader_parameter("side_ink", Wardrobe.badge_ink(trim if stripe > 0.5 else main, false))
	m.set_shader_parameter("band_ink", Wardrobe.badge_ink(trim if r.kit_band else main, false))
	m.set_shader_parameter("brand_slots", slots)
	return slots


func glove() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = GLOVE
	m.set_shader_parameter("dm", body.unit)
	m.set_shader_parameter("leather", r.glove)
	m.set_shader_parameter("strap_c", r.corner)
	return m


## A luva nasce da própria mão: dedos de fora, almofada nos nós e tira no punho.
func mitts(src: Array, d: HumanData, pads := true) -> Array:
	var c0: PackedFloat32Array = src[Mesh.ARRAY_CUSTOM0]
	var v0: PackedVector3Array = src[Mesh.ARRAY_VERTEX]
	var n0: PackedVector3Array = src[Mesh.ARRAY_NORMAL]
	var b0: PackedInt32Array = src[Mesh.ARRAY_BONES]
	var w0: PackedFloat32Array = src[Mesh.ARRAY_WEIGHTS]
	var idx: PackedInt32Array = src[Mesh.ARRAY_INDEX]
	var count := v0.size()
	var inside := PackedByteArray()
	inside.resize(count)
	var wrist_line := PackedFloat32Array()
	wrist_line.resize(count)
	var palm := PackedVector3Array()
	palm.resize(count)
	var push := PackedFloat32Array()
	push.resize(count)
	var shade := PackedColorArray()
	shade.resize(count)
	var hem := PackedFloat32Array()
	hem.resize(count)
	var j := d.joints
	var id := d.joint_id
	for s in 2:
		var k := "l-" if s == 0 else "r-"
		var wr: Vector3 = j[id[k + "hand"]]
		var el: Vector3 = j[id[k + "elbow"]]
		var mid: Vector3 = j[id[k + "finger-3-1"]]
		var across: Vector3 = j[id[k + "finger-2-1"]] - j[id[k + "finger-5-1"]]
		var axis := (mid - wr).normalized()
		var fore := (wr - el).normalized()
		var back := (mid - wr).cross(across).normalized() * (1.0 if s == 0 else -1.0)
		# A abertura da palma e o fecho seguem a mão em vez do eixo da câmera.
		var width := across.length()
		var thumb := across.normalized()
		var ends := []
		for f in 5:
			ends.append([j[id["%sfinger-%d-1" % [k, f + 1]]], j[id["%sfinger-%d-2" % [k, f + 1]]]])
		for i in count:
			var p := Vector3(c0[i * 4], c0[i * 4 + 1], c0[i * 4 + 2])
			if p.z * (1.0 if s == 0 else -1.0) < 3.4:
				continue
			var along := (p - wr).dot(fore)
			# Uma fileira além da fita. O material corta a borda em um só
			# plano, em vez de acabar no último triângulo de cada lado.
			if along < -1.06:
				continue
			# Até a metade da primeira falange de cada dedo; do polegar, só a base. A borda é uma distância contínua, com
			# os dedos vizinhos pesados pela proximidade: a malha passa dela uma fileira e o material corta a linha.
			var total := 0.0
			var past := 0.0
			for f in 5:
				var a: Vector3 = ends[f][0]
				var b: Vector3 = ends[f][1]
				var span := a.distance_to(b)
				var t := (p - a).dot(b - a) / (span * span)
				var dist := (p - a - (b - a) * clampf(t, 0.0, 2.5)).length()
				var near := exp(-dist * dist * 45.0) + 0.0000001
				total += near
				past += near * (t - (0.80 if f > 0 else 0.98)) * span
			past /= total
			if past > 0.17:
				continue
			hem[i] = past
			inside[i] = 1
			wrist_line[i] = along
			var side := (p - wr).dot(back)
			var reach := (p - wr).dot(axis) / wr.distance_to(mid)
			palm[i] = Vector3((p - wr).dot(thumb) / width, reach, side)
			var pad := smoothstep(-0.02, 0.10, side) * smoothstep(0.42, 0.78, reach) * (1.0 - smoothstep(1.42, 1.62, reach))
			var wrist := smoothstep(0.02, -0.10, along)
			push[i] = 0.024 + 0.020 * pad + 0.040 * wrist
			shade[i] = Color(pad, wrist, smoothstep(0.02, -0.06, side), 0.0)
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	var map := PackedInt32Array()
	map.resize(count)
	map.fill(-1)
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var cc := PackedFloat32Array()
	var bs := PackedInt32Array()
	var ws := PackedFloat32Array()
	var tri := PackedInt32Array()
	var edge := PackedVector2Array()
	for i in range(0, idx.size(), 3):
		if not (inside[idx[i]] and inside[idx[i + 1]] and inside[idx[i + 2]]):
			continue
		for q in 3:
			var o := idx[i + q]
			if map[o] < 0:
				map[o] = v.size()
				v.append(v0[o] + n0[o] * push[o] * body.unit)
				n.append(n0[o])
				c.append(shade[o])
				edge.append(Vector2(hem[o], 0.0))
				cc.append_array([palm[o].x, palm[o].y, palm[o].z, wrist_line[o]])
				bs.append_array(b0.slice(o * 4, o * 4 + 4))
				ws.append_array(w0.slice(o * 4, o * 4 + 4))
			tri.append(map[o])
	out[Mesh.ARRAY_VERTEX] = v
	out[Mesh.ARRAY_NORMAL] = n
	out[Mesh.ARRAY_COLOR] = c
	out[Mesh.ARRAY_CUSTOM0] = cc
	out[Mesh.ARRAY_BONES] = bs
	out[Mesh.ARRAY_WEIGHTS] = ws
	out[Mesh.ARRAY_INDEX] = tri
	out[Mesh.ARRAY_TEX_UV] = edge
	if pads:
		MmaGlove.pads(body, out)
	return out


## Tatuagens da ficha abertas em faixas (tronco, braço e perna), as mesmas da vista 2D. Com peça na cabeça, na nuca, na mão ou
## no pé a folha ganha a parte de baixo (`InkSkin`) e fica mais densa, porque o rosto é visto de perto.
static func ink_layer(rig: Rig2D) -> Texture2D:
	# As contas da tinta são as mesmas dos retratos, que correm em outras linhas: uma de cada vez. A textura nasce fora
	# da vez, porque pede resposta à linha principal.
	var turn: Mutex = StudioPortrait._ink_turn
	turn.lock()
	var made := _ink_image(rig)
	turn.unlock()
	if made.is_empty() or _ink_cache.has(made[0]):
		return _ink_cache[made[0]] if not made.is_empty() else null
	if _ink_cache.size() > 8:
		_ink_cache.clear()
	var tex := ImageTexture.create_from_image(made[1])
	if made[2]:
		tex.set_meta("more", true)
	_ink_cache[made[0]] = tex
	return tex


## [chave, folha, se tem a parte de baixo]. Vazio sem tatuagem; só a chave quando a folha já existe.
static func _ink_image(rig: Rig2D) -> Array:
	var pieces := RigInk.for_face(rig.face)
	if pieces.is_empty():
		return []
	var level := int(Quality.of("texturas"))
	var key := hash([pieces, rig.fem, int(rig.face.get("skin_i", 3)), level >= Quality.HIGH])
	if _ink_cache.has(key):
		return [key]
	var fine := level >= Quality.HIGH
	var more := pieces.any(func(pc: Dictionary) -> bool: return String(pc.z) in InkSkin.EXTRA)
	var wide := 1024 if fine or more else 512
	var tall := 2048 if fine else 1024
	var image := Image.create(wide, roundi(tall / InkSkin.BODY) if more else tall, false, Image.FORMAT_RGBA8)
	image.fill(Color.WHITE)
	if not Body3D.paint_ink(image, rig, pieces, InkSkin.BODY if more else 1.0):
		return []
	image.convert(Image.FORMAT_RGB8)
	image.generate_mipmaps()
	return [key, image, more]
