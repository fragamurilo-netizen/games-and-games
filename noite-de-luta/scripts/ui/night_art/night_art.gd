extends Control
## Arte própria de cada noite (4.21.0). Os cartazes do UFC mudam de ideia a cada edição: tinta,
## metal, fumaça, a cidade ao fundo, o ouro da disputa. Aqui a ideia sai do que a noite é (cinturão,
## revanche, rixa, cidade, países dos dois) e o desenho sai da semente do evento, então a mesma
## noite tem sempre o mesmo cartaz. Tudo é desenhado pelo jogo: nenhuma peça oficial é copiada e
## nada aqui sorteia na carreira.

const PAINT := preload("res://scripts/ui/night_art/night_art.gdshader")
const Skyline := preload("res://scripts/ui/night_art/night_skyline.gd")
const Editorial := preload("res://scripts/ui/event_type_kit.gd")

enum Concept { SHARDS, BRUSH, ECLIPSE, SMOKE, RAYS, CUT, MARBLE, CRACK, CAGE, FIRE }
const NAMES := ["Estilhaços", "Pinceladas", "Eclipse", "Fumaça", "Raios", "Corte", "Mármore e ouro", "Vidro rachado", "Octógono", "Fogo"]
## Ideias que combinam com cada noite. A semana gira a lista: duas noites seguidas não repetem.
const TITLE_POOL := [Concept.MARBLE, Concept.ECLIPSE, Concept.SHARDS, Concept.FIRE, Concept.CAGE]
const FEUD_POOL := [Concept.CRACK, Concept.CUT, Concept.FIRE]
const OPEN_POOL := [Concept.BRUSH, Concept.CAGE, Concept.SMOKE, Concept.RAYS, Concept.CUT, Concept.ECLIPSE, Concept.SHARDS]
## Composição do cartaz inteiro: onde ficam os dois, os nomes e o resto do card.
enum Layout { FACEOFF, COLUMN, SIDES, GIANT, SLANT, PRINT, MONO, DOUBLE, FRAME }
const TITLE_LAYOUTS := [Layout.FACEOFF, Layout.FRAME, Layout.GIANT, Layout.SIDES, Layout.DOUBLE]
const FEUD_LAYOUTS := [Layout.COLUMN, Layout.SLANT, Layout.FACEOFF, Layout.MONO]
const OPEN_LAYOUTS := [Layout.SLANT, Layout.MONO, Layout.GIANT, Layout.PRINT, Layout.COLUMN, Layout.SIDES, Layout.DOUBLE, Layout.FACEOFF]
const DUOS := [
	["#C8401F", "#12707C", "#FFC56B"], ["#6A2BB8", "#C21F4E", "#FF9FC0"], ["#B07A2C", "#33485F", "#FFE0A0"],
	["#C2185B", "#0A84A8", "#8FF0FF"], ["#3E7D2C", "#1F3B5C", "#D9F56B"], ["#A31621", "#3A3F4B", "#F2F4F8"],
	["#D9661F", "#5B1E6E", "#FFD28A"], ["#0F6B5C", "#8E1F2F", "#F5D9A6"],
]
const GOLD := Color("#EBC476")

static var _grain: ImageTexture
## Fundos já pintados. A arte é parada: pintar uma vez poupa o celular de refazer a conta a cada quadro.
static var _baked := {}
const BAKED_KEEP := 14
const BAKED_PX := 800.0
var plan: Dictionary = {}


## A ideia da noite: conceito, cores e quem domina o cartaz. Igual toda vez que alguém pergunta.
static func of(w: GameWorld, ev: FightEvent, main: Bout) -> Dictionary:
	var salt := hash([ev.id, ev.week, ev.name, ev.city])
	var ident := Promotions.identity(w, ev)
	var house := String(ident.get("league", ident.key))
	var fa: Fighter = w.fighter(main.a) if main != null else null
	var fb: Fighter = w.fighter(main.b) if main != null else null
	var paired := fa != null and fb != null
	var belt := main != null and (main.title or main.interim or main.bmf)
	var feud := paired and Rivalry.heat(w, fa, fb) >= 35.0
	var again := paired and _met(fa, fb)
	var pool: Array = TITLE_POOL if belt else (FEUD_POOL if feud or again else OPEN_POOL)
	var concept := int(pool[posmod(ev.week + hash(house), pool.size())])
	var forms: Array = TITLE_LAYOUTS if belt else (FEUD_LAYOUTS if feud or again else OPEN_LAYOUTS)
	var layout := int(forms[posmod(ev.week + hash(house) / 7, forms.size())])
	var duo: Array = DUOS[posmod(salt >> 3, DUOS.size())]
	var left := Color(String(duo[0]))
	var right := Color(String(duo[1]))
	var accent := Color(String(duo[2]))
	match posmod(salt >> 7, 4):
		0:
			if paired and fa.nation != fb.nation:
				left = _flag_ink(fa.nation, left, [])
				right = _flag_ink(fb.nation, right, [left])
		1:
			left = UIColors.CORNER_RED
			right = UIColors.CORNER_BLUE
			accent = Color("#F3F5FA")
		2:
			left = _flag_ink(ev.nation, left, [])
			right = _flag_ink(ev.nation, right, [left])
	if OrgMarks.logo(ident) == null:
		# Fora do UFC a cor da casa abre o cartaz: ONE, PFL e as regionais seguem reconhecíveis.
		var look := OrgLook.of(ident)
		var own: Color = look.stripe
		if own.s > 0.25:
			left = _strong(own)
			if absf(angle_difference(left.h * TAU, right.h * TAU)) < 0.4:
				right = left.darkened(0.55)
		accent = look.get("accent", accent)
	if belt or ev.ppv:
		accent = GOLD
	# O destaque também escreve: precisa ler sobre fundo escuro.
	while accent.get_luminance() < 0.42:
		accent = accent.lightened(0.18)
	# O campeão (ou quem está mais alto no ranking) aparece maior; noite parelha deixa os dois iguais.
	var star := -1
	if paired:
		var ra := _standing(w, fa)
		var rb := _standing(w, fb)
		if absi(ra - rb) >= 3 or ra == 0 or rb == 0:
			star = 0 if ra < rb else (1 if rb < ra else -1)
	var number := ""
	for bit: String in (ev.name.split(" ") if ev.ppv else PackedStringArray()):
		if bit.trim_suffix(":").is_valid_int():
			number = bit.trim_suffix(":")
	return {"concept": concept, "layout": layout, "tone": posmod(salt >> 13, 4), "left": left, "right": right, "accent": accent, "belt": belt, "feud": feud, "again": again,
		"star": star, "number": number, "city": ev.city, "nation": ev.nation, "seed": float(posmod(salt, 997)) / 997.0,
		"slant": lerpf(-0.42, 0.42, float(posmod(salt >> 11, 100)) / 99.0),
		"skyline": not ev.city.is_empty() and concept != Concept.CAGE and (concept in [Concept.SMOKE, Concept.ECLIPSE, Concept.FIRE] or posmod(salt >> 5, 3) == 0)}


static func _met(a: Fighter, b: Fighter) -> bool:
	for h: Dictionary in a.history:
		if int(h.get("opp", -1)) == b.id:
			return true
	return false


static func _standing(w: GameWorld, f: Fighter) -> int:
	if int(w.champions.get(f.division, -1)) == f.id:
		return 0
	var r := w.rank_of(f)
	return r if r >= 1 else 20


## A cor mais viva da bandeira que ainda não está no cartaz.
static func _flag_ink(nation: String, fallback: Color, used: Array) -> Color:
	var best := fallback
	var score := 0.35
	for hex: String in (DataDB.nation(nation).get("flag", {}) as Dictionary).get("c", []):
		var c := Color(hex)
		var fresh := true
		for u: Color in used:
			if absf(angle_difference(c.h * TAU, u.h * TAU)) < 0.5:
				fresh = false
		if fresh and c.s * c.v > score:
			score = c.s * c.v
			best = c
	return _strong(best)


## Nem lavada nem apagada: a cor precisa sustentar um fundo escuro com letra branca por cima.
static func _strong(c: Color) -> Color:
	return Color.from_hsv(c.h, clampf(c.s, 0.45 if c.s > 0.12 else c.s, 0.92), clampf(c.v, 0.48, 0.84))


## Põe a arte no fundo do palco e devolve o plano, para a luz e o tamanho dos atletas seguirem.
static func mount(st: Control, w: GameWorld, ev: FightEvent, main: Bout) -> Dictionary:
	var art := new() as Control
	art.plan = of(w, ev, main)
	art.name = "NightArt"
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.clip_contents = true
	st.add_child(art)
	st.move_child(art, 0)
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return art.plan


## Tamanho e altura de um lado do cartaz: x = escala, y = quanto desce (fração do retrato).
static func frame(p: Dictionary, right: bool) -> Vector2:
	var star := int(p.get("star", -1))
	if star < 0:
		return Vector2(1.0, 0.0)
	return Vector2(1.07, 0.0) if star == int(right) else Vector2(0.92, 0.0)


## A luz de recorte do atleta tem a cor do lado dele no cartaz.
static func light(face: Control, p: Dictionary, right: bool) -> void:
	BrandBackdrop.corner_light(face, right)
	var glow := face.get_child(face.get_child_count() - 1) as TextureRect
	if glow != null:
		glow.modulate = Color((p.right if right else p.left).lightened(0.42), 0.62)


static func _noise() -> ImageTexture:
	if _grain == null:
		var n := FastNoiseLite.new()
		n.seed = 421
		n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		n.frequency = 0.022
		n.fractal_octaves = 3
		_grain = ImageTexture.create_from_image(n.get_seamless_image(256, 256))
	return _grain


func _ready() -> void:
	var paint := TextureRect.new()
	paint.name = "Paint"
	paint.mouse_filter = MOUSE_FILTER_IGNORE
	paint.show_behind_parent = true
	paint.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	paint.texture = _plain()
	add_child(paint)
	paint.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	if AppSettings.poster_art != "sem":
		_bake.call_deferred(paint)


## As duas cores da noite, sem desenho. É o fundo de "Sem arte" e o que aparece até a pintura ficar pronta.
func _plain() -> GradientTexture2D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	g.colors = PackedColorArray([plan.left.darkened(0.45), plan.left.lerp(plan.right, 0.5).darkened(0.78), plan.right.darkened(0.45)])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.width = 128
	t.height = 2
	return t


func _bake(paint: TextureRect) -> void:
	for i in 4:
		if size.x >= 40.0 and size.y >= 40.0:
			break
		await get_tree().process_frame
		if not is_inside_tree():
			return
	if size.x < 40.0 or size.y < 40.0 or DisplayServer.get_name() == "headless":
		return
	var aspect := snappedf(size.x / size.y, 0.05)
	var key := hash([plan.concept, plan.left, plan.right, plan.accent, plan.seed, plan.slant, aspect])
	if _baked.has(key):
		paint.texture = _baked[key]
		return
	var vp := SubViewport.new()
	vp.size = Vector2i(Vector2(BAKED_PX, BAKED_PX / aspect) if aspect >= 1.0 else Vector2(BAKED_PX * aspect, BAKED_PX))
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	var fill := ColorRect.new()
	fill.size = Vector2(vp.size)
	fill.material = _material(aspect)
	vp.add_child(fill)
	add_child(vp)
	await RenderingServer.frame_post_draw
	if not is_inside_tree() or not is_instance_valid(vp):
		return
	var done := vp.get_texture().get_image()
	vp.queue_free()
	if done == null or done.is_empty():
		return
	while _baked.size() >= BAKED_KEEP:
		_baked.erase(_baked.keys()[0])
	_baked[key] = ImageTexture.create_from_image(done)
	if is_instance_valid(paint):
		paint.texture = _baked[key]


func _material(aspect: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = PAINT
	m.set_shader_parameter("concept", int(plan.concept))
	m.set_shader_parameter("left_ink", plan.left)
	m.set_shader_parameter("right_ink", plan.right)
	m.set_shader_parameter("accent", plan.accent)
	m.set_shader_parameter("grain", _noise())
	m.set_shader_parameter("seed", plan.seed)
	m.set_shader_parameter("slant", plan.slant)
	m.set_shader_parameter("aspect", aspect)
	return m


func _draw() -> void:
	var s := size
	if s.x < 40.0 or s.y < 40.0 or AppSettings.poster_art == "sem":
		return
	var accent: Color = plan.accent
	if String(plan.number) != "" and not bool(plan.skyline):
		var font := Editorial.font("headline", {})
		var px := int(minf(s.y * 0.86, s.x * 1.25 / maxf(1.0, String(plan.number).length() * 0.5)))
		var wide := font.get_string_size(String(plan.number), HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		var at := Vector2((s.x - wide) * 0.5, s.y * 0.40 + px * 0.36)
		draw_string_outline(font, at, String(plan.number), HORIZONTAL_ALIGNMENT_LEFT, -1, px, 5, Color(accent, 0.50))
		draw_string(font, at, String(plan.number), HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color(0.02, 0.024, 0.035, 0.42))
	if bool(plan.skyline):
		Skyline.draw(self, String(plan.city), Rect2(0, 0, s.x, s.y), plan.left.lerp(plan.right, 0.5), accent)
	if bool(plan.belt):
		# Disputa de cinturão: filete duplo de ouro, com os cantos cortados como a placa do cinturão.
		for step in 2:
			var d := 7.0 + step * 5.0
			var c := 16.0 - step * 3.0
			draw_polyline(PackedVector2Array([Vector2(d + c, d), Vector2(s.x - d - c, d), Vector2(s.x - d, d + c), Vector2(s.x - d, s.y),
				]), Color(accent, 0.75 - step * 0.4), 2.0 - step, true)
			draw_polyline(PackedVector2Array([Vector2(d + c, d), Vector2(d, d + c), Vector2(d, s.y)]), Color(accent, 0.75 - step * 0.4), 2.0 - step, true)
