class_name ArenaLight
extends RefCounted
## Luz de arena da luta 3D: um céu desenhado com os painéis do teto, a galeria escura e o rebote da
## lona. Ele dá o ambiente e o reflexo de tudo; as luzes direcionais fazem o recorte e a sombra.

static var _skies := {}


## Mapa panorâmico (meia volta por linha): painéis brancos no alto, luz fria da galeria no
## horizonte e a lona clara embaixo.
static func sky(gallery: Color, canvas: Color, tunnel := false, studio := false) -> Sky:
	var key := [gallery.to_html(), canvas.to_html(), tunnel, studio]
	if _skies.has(key):
		return _skies[key]
	var w := 512 if studio else 192
	var h := w / 2
	var img := Image.create(w, h, false, Image.FORMAT_RGBF)
	for y in h:
		var el := PI * 0.5 - PI * (y + 0.5) / h
		for x in w:
			var az := TAU * (x + 0.5) / w
			var c := Color(0.010, 0.013, 0.022)
			if el < 0.0:
				var k := smoothstep(0.0, -0.45, el)
				c = c.lerp(canvas * (0.10 if tunnel else 0.34), k)
			else:
				# Anel de painéis da grade de luz e o miolo aberto do teto.
				var ring := exp(-pow((el - 0.98) / 0.17, 2.0))
				var panel := smoothstep(0.15, 0.55, cos(az * 8.0)) * 0.85 + 0.15
				if studio:
					# Três refletores com aba por setor e uma faixa contínua
					# de retorno. A alta faixa dinâmica aparece na luva e na pele.
					var beam := smoothstep(.12,.78,cos(az*24.))
					var bank := exp(-pow((el-.96)/.063,2.0))
					panel *= .89 + 1.28*beam*bank
					# Reflexos frios das duas fileiras baixas, interrompidos
					# nos portões laterais da jaula.
					var grid := smoothstep(.25,.80,cos(az*16.0+.44))
					var side := exp(-pow((el-.35)/.053,2.0))
					c += Color(.74,.82,1.) * side * grid * (.20+.46*beam)
					var bar := exp(-pow((el-.52)/.029,2.0))
					c += gallery * bar * (.32 + .91*smoothstep(.58,.96,cos(az*16.)))
				var mid := exp(-pow((el - 1.42) / 0.16, 2.0))
				var top := Color(1.0, 0.965, 0.91) * ((3.4 * ring * panel + 1.5 * mid) * (0.35 if tunnel else 1.0))
				var low := exp(-pow((el - 0.24) / 0.09, 2.0)) * smoothstep(0.3, 0.9, cos(az * 5.0 + 0.7))
				c += top + gallery * (0.75 * low) + gallery * 0.05 * exp(-el * 3.0)
			img.set_pixel(x, y, Color(c.r, c.g, c.b))
	var mat := PanoramaSkyMaterial.new()
	mat.panorama = ImageTexture.create_from_image(img)
	mat.filter = true
	var s := Sky.new()
	s.sky_material = mat
	s.radiance_size = Sky.RADIANCE_SIZE_256 if studio else Sky.RADIANCE_SIZE_128
	s.process_mode = Sky.PROCESS_MODE_QUALITY
	# Evitar reter os mapas de todas as casas ao simular vários eventos.
	if _skies.size() >= 6:
		_skies.erase(_skies.keys()[0])
	_skies[key] = s
	return s


static func environment(level: int, gallery: Color, canvas: Color) -> Environment:
	const Quality := preload("res://scripts/ui/fight2d/fight_quality.gd")
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#030304")
	env.sky = sky(gallery, canvas, false, level == Quality.ULTRA or (ArenaRender.full() and level >= Quality.HIGH))
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.40
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.0
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.12
	env.adjustment_saturation = 1.04
	if AppSettings.cinema and level >= Quality.HIGH:
		env.glow_enabled = true
		env.glow_intensity = 0.5
		env.glow_bloom = 0.02
		env.glow_hdr_threshold = 1.1
	return env
