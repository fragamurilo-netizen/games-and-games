class_name Lights
extends Node3D
## Luz de verdade das quadras: nos ginásios, duas luzes quase a pino vindas das treliças de refletores (sombras
## curtas e macias que se cruzam), refletores nas treliças com poça de luz no centro e brilho no verniz, reflexo do
## teto escuro com as fileiras de refletores, ambiente baixo; em toda cena, sombra de contato nos pés e sob o corpo
## de cada atleta (decalques). Stage.sky cria um nó destes em toda cena; o ginásio avisa onde ficam as treliças (Lights.mark).
## Qualidade (Stage.quality): 0 uma luz a pino com sombra e mancha de contato sob o corpo; 1 e 2 duas luzes cruzadas
## com sombra, refletores sem sombra (2 ou 4 por treliça) e contato também em cada pé. A partir de Alto,
## mãos, joelhos e cotovelos acompanham o apoio no chão durante mergulhos, quedas e acrobacias.

const KIT_OFF := ["natacao", "sunga", "polo", "neoprene", "remo", "vela"]
const SCRIPT_OFF := ["boat_race", "sail", "slalom", "surf", "climb", "climb_speed", "equestrian", "dirt"]

static var _blob: Texture2D
var indoor := false
var sun: DirectionalLight3D
var bounce: DirectionalLight3D
const Turf := preload("res://scripts/venue/turf_close.gd")
var turf: Turf
var _ground_level := -INF
var _ground_tint := Color.WHITE
var env: Environment
var _sport: Node = null
var _marks: Dictionary = {}          # atleta -> decalques reutilizados pelos apoios visíveis
var _seen: Dictionary = {}
var _sky_time := 0.0
var _open_air := false
var _off := false
var _court := false
var _built := false
var _compat := false
var _contact: MultiMesh
var _used := 0
const MAX_CONTACTS := 256


## O ginásio guarda onde ficam as treliças de luz. rows: pares [a, b] (espaço do pai), yc altura da treliça,
## hw e hd meia quadra, H altura do teto.
static func mark(parent: Node3D, rows: Array, yc: float, hw: float, hd: float, H: float) -> void:
	var m := Node3D.new()
	m.name = "LuzDoGinasio"
	m.set_meta("luz", {"rows": rows, "yc": yc, "hw": hw, "hd": hd, "H": H})
	m.add_to_group("podium_luz")
	parent.add_child(m)


## Arquibancadas ao ar livre: guarda os cantos da frente, para medir a área de jogo cercada por elas.
static func mark_out(parent: Node3D, pts: Array) -> void:
	var m := Node3D.new()
	m.name = "Arquibancada"
	m.set_meta("pts", pts)
	m.add_to_group("podio_fora")
	parent.add_child(m)


static func make(parent: Node3D, s: DirectionalLight3D, e: Environment, inside: bool) -> Lights:
	var l := Lights.new()
	l.name = "Luzes"
	l.sun = s
	l.env = e
	l.indoor = inside
	l._open_air = e.background_mode == Environment.BG_SKY
	parent.add_child(l)
	return l


func _ready() -> void:
	# Ler os ossos depois do avanço da animação, inclusive na câmera lenta.
	process_priority = 10
	_compat = RenderingServer.get_current_rendering_method() == "gl_compatibility"
	_sport = _find_sport()
	if _sport != null:
		var ev: Dictionary = _sport.get("ev") if _sport.get("ev") is Dictionary else {}
		_court = str(ev.get("script", "")) in ["team", "volley", "basket", "racket"]
		_off = str(ev.get("kit", "")) in KIT_OFF or str(ev.get("script", "")) in SCRIPT_OFF
	if indoor:
		_rig.call_deferred()
	else:
		_probe_out.call_deferred()


func _find_sport() -> Node:
	var p := get_parent()
	while p != null and not (p is Sport):
		p = p.get_parent()
	return p


## Usar a refletância da tinta ou da madeira que ficou por cima. Trabalhar
## em luz linear evita emprestar à grama escura o mesmo brilho da areia.
func surface(mat: ShaderMaterial, height: float) -> void:
	if height < _ground_level or (not indoor and bounce == null):
		return
	_ground_level = height
	var col: Color = mat.get_shader_parameter("col")
	var col2: Color = mat.get_shader_parameter("col2")
	var reflectance := col.srgb_to_linear().lerp(col2.srgb_to_linear(), 0.32)
	var value := reflectance.get_luminance()
	# As paredes, o entorno e o céu ainda contribuem com luz neutra.
	var mean := Color(value, value, value).lerp(reflectance, 0.38)
	_ground_tint = (mean / maxf(0.04, maxf(mean.r, maxf(mean.g, mean.b)))).linear_to_srgb()
	if bounce == null:
		return
	var sky := env.sky.sky_material as ShaderMaterial
	var hour := str(env.get_meta("hora", "dia"))
	var storm := float(sky.get_shader_parameter("storm"))
	var white: Color = {"dia": Color("#f1f8ff"), "manha": Color("#ffefdd"), "tarde": Color("#ffe1ce")}.get(hour, Color.WHITE)
	# O sol baixo aquece o chão, enquanto o céu devolve luz azul às
	# laterais em sombra. Sob chuva o componente difuso volta ao neutro.
	white = white.lerp(Color("#e6edff"), storm)
	bounce.light_color = white.lerp(_ground_tint, 0.30)
	bounce.light_energy = lerpf(0.48, 0.75, smoothstep(0.035, 0.60, value)) * lerpf(1.0, 0.63, storm)
	bounce.rotation_degrees.x = lerpf(18.0, 34.0, smoothstep(0.045, 0.48, value))
	sky.set_shader_parameter("chao", (mean * 0.55 + Color(0.034, 0.037, 0.044)).linear_to_srgb())


# ------------------------------------------------------------------ refletores do ginásio

func _rig() -> void:
	if _built or not is_inside_tree():
		return
	_built = true
	var root: Node = _sport if _sport != null else get_parent()
	var mk: Node3D = null
	for n: Node in get_tree().get_nodes_in_group("podium_luz"):
		if root.is_ancestor_of(n) and not n.is_queued_for_deletion():
			mk = n
			break
	if mk == null:
		# ginásio sem treliças conhecidas (velódromo, salões): sol bem de cima, sombra curta e macia
		sun.rotation_degrees.x = -61.0
		sun.shadow_blur = 2.4
		return
	var d: Dictionary = mk.get_meta("luz")
	var site := Lugares.site_of(root)
	var warm: Color = [Color(1.0,0.968,0.925), Color("#ffefdb"), Color("#f5fbff"), Color("#fff3ed"), Color("#ffe6cb")][site]
	var cool: Color = [Color(0.866,0.932,1.0), Color("#e6edff"), Color("#cbeeff"), Color("#d9e3ff"), Color("#e0f7ff")][site]
	var xf := mk.global_transform
	var q := Stage.quality
	var shadow_level := Gfx.shadow_level()
	var yc: float = d["yc"]
	var hw: float = d["hw"]
	var hd: float = d["hd"]
	var rows: Array = d["rows"]
	if rows.is_empty():
		return
	var c := xf * Vector3.ZERO
	# Sombras: uma luz quase a pino vinda de cada treliça (direcional, que é a sombra barata e estável aqui): duas
	# sombras curtas e macias que se cruzam debaixo do atleta, como sob uma bateria de refletores. Na qualidade
	# baixa fica só uma.
	var ax := (xf.basis * ((rows[0][1] as Vector3) - (rows[0][0] as Vector3))).normalized()
	var keys: Array = [sun]
	if q >= 1:
		var k2 := DirectionalLight3D.new()
		get_parent().add_child(k2)
		keys.append(k2)
	for i in keys.size():
		var kl := keys[i] as DirectionalLight3D
		# Cada sombra sai do lado da treliça real, mesmo se o salão
		# estiver girado. A altura do teto determina a abertura do par.
		var row: Array = rows[i % rows.size()]
		var src := xf * (row[0] as Vector3).lerp(row[1], 0.39 if i == 0 else 0.61)
		var ray := c - src
		var lateral := Vector3(ray.x, 0, ray.z) / maxf(1.0, absf(ray.y))
		# O segundo banco cruza a quadra com um ângulo mais baixo.
		# O piso recebe menos luz direta e a face vertical, mais.
		var aim := Vector3.DOWN + lateral.limit_length(0.88 if i == 0 else 1.08)
		kl.global_basis = Basis.looking_at(aim.normalized(), ax)
		# O banco principal manda na cena: rosto com lado claro e lado escuro, e uma sombra que prende o corpo ao piso.
		kl.light_energy = (1.55 if i == 0 else 0.50) if keys.size() == 2 else 1.75
		kl.light_volumetric_fog_energy = 0.0
		# A fileira de luz direta é mais quente que o recorte do lado oposto.
		kl.light_color = warm if i == 0 else cool
		# cada direcional faz as vezes de uma fileira inteira: o reflexo dela no piso é largo e fraco, não um sol
		kl.light_specular = 0.46 if i == 0 else 0.34
		if shadow_level >= Gfx.ALTA:
			kl.light_angular_distance = clampf(rad_to_deg(atan2(0.19 if i == 0 else 0.27, ray.length())), 0.42, 1.22)
		kl.shadow_enabled = true
		kl.shadow_blur = 1.85 if shadow_level >= Gfx.ALTA else 2.6
		if shadow_level >= Gfx.ALTA:
			kl.shadow_normal_bias = 0.61 if shadow_level >= Gfx.ULTRA else 0.70
			kl.shadow_bias = 0.033
			kl.directional_shadow_blend_splits = true
			kl.directional_shadow_split_1 = 0.09 if i == 0 else 0.24
			kl.directional_shadow_split_2 = 0.24
			kl.directional_shadow_split_3 = 0.51
		kl.shadow_opacity = 0.96 if i == 0 else 0.84
		kl.directional_shadow_max_distance = maxf(hw, hd) * 2.6 + 20.0
		kl.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if shadow_level >= Gfx.ALTA and i == 0 else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	if env.sky != null and env.sky.sky_material is ShaderMaterial:
		var sm := env.sky.sky_material as ShaderMaterial
		var first := rows[0][0] as Vector3
		var last := rows[0][1] as Vector3
		var row_height := maxf(first.y - 0.28, 1.0)
		var count := clampi(int(first.distance_to(last) / (2.1 if q >= 2 else 3.4)), 4, 26)
		sm.set_shader_parameter("ginasio", 1.0)
		sm.set_shader_parameter("row_axis", Vector2(ax.x, ax.z).normalized())
		sm.set_shader_parameter("row_length", first.distance_to(last) / row_height)
		sm.set_shader_parameter("row_count", float(count))
		sm.set_shader_parameter("rows_off", Vector2(first.x + last.x, first.z + last.z).length() / (2.0 * row_height))
		sm.set_shader_parameter("lamps", 17.0)
		if site != 0:
			sm.set_shader_parameter("bank_a", warm)
			sm.set_shader_parameter("bank_b", cool)
			sm.set_shader_parameter("frieze", Lugares.SEATS[site][1])
	for n: Node in get_parent().get_children():
		if n is DirectionalLight3D and not (n in keys):
			var fill := n as DirectionalLight3D
			# Cruzar os dois refletores fracos com o eixo das treliças.
			# Sem mais passes de sombras ou luz especular sobre o verniz.
			var right := fill.light_color.r < fill.light_color.b
			var side := 1.0 if right else -1.0
			var across := Vector3(ax.x,0,ax.z).normalized()
			if not across.is_zero_approx():
				fill.global_basis = Basis.looking_at((side*across + Vector3.DOWN*0.37).normalized(),Vector3.UP)
			fill.light_energy = 0.46 if right else 0.40
			fill.light_specular = 0.18
			fill.light_volumetric_fog_energy = 0.0
	# A cor do piso entra na luz difusa. Reservar a imagem do teto para o reflexo.
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55,0.60,0.68).lerp(_ground_tint,0.19)
	if site != 0:
		env.ambient_light_color = env.ambient_light_color.lerp(Lugares.SEATS[site][0], 0.075)
	env.ambient_light_energy = 0.38
	env.tonemap_exposure = 1.13
	# o clarão do refletor no verniz não vira névoa por cima dos atletas
	env.glow_hdr_threshold = 1.9
	env.glow_intensity = 0.24
	var lado := (xf.basis * Vector3(hw, 0, hd)).abs()
	RenderingServer.global_shader_parameter_set("quadra_luz", Vector4(c.x, c.z, lado.x, lado.z))
	_haze(yc)
	Gfx.tune(env, false)
	if q < 1:
		return
	_probe(xf, d)
	# refletores sem sombra nas treliças: poça de luz no centro (a borda da quadra fica mais escura), brilho dos
	# refletores no verniz e a arquibancada mais apagada que o jogo
	var n := 4 if q >= 2 else 2
	var reach := minf(hw, hd)
	for r: Array in rows:
		var a := xf * (r[0] as Vector3)
		var b := xf * (r[1] as Vector3)
		for k in n:
			var p := a.lerp(b, (k + 0.5) / n) + Vector3.DOWN * 0.32
			var tgt := c + ax * (p - c).dot(ax) * 0.55
			var sp := SpotLight3D.new()
			add_child(sp)
			sp.global_position = p
			sp.look_at(tgt, Vector3.UP if absf((tgt - p).normalized().y) < 0.99 else Vector3.FORWARD)
			var dist := p.distance_to(tgt)
			sp.spot_range = dist * 2.4
			sp.spot_angle = clampf(rad_to_deg(atan2(reach * 1.34, dist)), 29.0, 57.0)
			sp.spot_angle_attenuation = 1.9
			sp.spot_attenuation = 0.9
			sp.light_energy = pow(dist, 0.9) * 0.066 * 8.0 / float(rows.size() * n)
			sp.light_color = Color(1.0,0.976,0.948).lerp(Color(0.88,0.94,1),float(k)/(n-1))
			if site != 0:
				sp.light_color = warm.lerp(cool, float(k) / (n - 1))
			sp.light_size = clampf(dist*0.021,0.15,0.61) if q >= 2 else 0.0
			sp.light_specular = 0.55
			sp.shadow_enabled = false
			sp.light_volumetric_fog_energy = 1.6


## Ar do ginásio: do nível Alto para cima, os refletores e as placas de LED acendem uma névoa bem fina.
func _haze(yc: float) -> void:
	if not Gfx.at(Gfx.ALTA):
		return
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = float(Gfx.pick([0.0,0.0,0.00065,0.0014,0.0022]))
	env.volumetric_fog_albedo = Color(0.92, 0.95, 1.0)
	env.volumetric_fog_anisotropy = 0.35
	env.volumetric_fog_length = maxf(70.0, yc * 5.0)
	env.volumetric_fog_detail_spread = 1.5
	env.volumetric_fog_ambient_inject = 0.0
	env.volumetric_fog_sky_affect = 0.0


## Reflexo do lugar: uma foto do próprio ginásio, tirada uma vez, vira o reflexo do piso, das placas e da água, e também
## a luz ambiente (o piso claro ilumina por baixo, a arquibancada escura não). Os atletas ficam de fora da foto.
func _probe(xf: Transform3D, d: Dictionary) -> void:
	if not Gfx.at(Gfx.ALTA):
		return
	_hide_athletes()
	var H := float(d["H"])
	var hw := float(d["hw"])
	var hd := float(d["hd"])
	var p := _new_probe()
	p.box_projection = true
	p.interior = true
	# caixa do tamanho da área de jogo até a parede da frente da arquibancada: é nela que o reflexo se encaixa
	p.size = Vector3(hw * 2.0 + 14.0, H, hd * 2.0 + 14.0)
	p.blend_distance = 6.0
	p.global_transform = xf * Transform3D(Basis.IDENTITY, Vector3(0, H * 0.5 - 0.5, 0))
	p.origin_offset = Vector3(0, 3.0 - H * 0.5, 0)


## Ao ar livre, dentro de arquibancadas: a mesma foto única faz a sombra do céu que a arquibancada tapa e a luz que
## sobe do piso. Fora delas (rua, água, montanha) vale o céu inteiro.
func _probe_out() -> void:
	if not is_inside_tree() or not Gfx.at(Gfx.ALTA) or _off:
		return
	var root: Node = _sport if _sport != null else get_parent()
	var box := AABB()
	var n := 0
	for m: Node in get_tree().get_nodes_in_group("podio_fora"):
		if root.is_ancestor_of(m) and not m.is_queued_for_deletion():
			for v: Vector3 in m.get_meta("pts"):
				var q := (m.get_parent() as Node3D).global_transform * v
				box = AABB(q, Vector3.ZERO) if n == 0 else box.expand(q)
				n += 1
	if n < 4 and not (n == 2 and minf(box.size.x, box.size.z) > 30.0):
		return
	if minf(box.size.x, box.size.z) < 10.0 or maxf(box.size.x, box.size.z) > 400.0:
		return
	_hide_athletes()
	var p := _new_probe()
	# só de dia a foto também dá a luz ambiente; com sol baixo o campo inteiro cai na sombra da arquibancada e ficaria
	# escuro demais para jogar, então vale a luz do céu
	if str(env.get_meta("hora", "dia")) != "dia":
		p.ambient_mode = ReflectionProbe.AMBIENT_DISABLED
	p.size = Vector3(box.size.x + 8.0, 60.0, box.size.z + 8.0)
	p.blend_distance = 5.0
	p.global_position = box.get_center() + Vector3(0, 24.0, 0)
	p.origin_offset = Vector3(0, -21.0, 0)


func _new_probe() -> ReflectionProbe:
	var p := ReflectionProbe.new()
	p.update_mode = ReflectionProbe.UPDATE_ONCE
	p.cull_mask = 1
	p.enable_shadows = false
	p.ambient_mode = ReflectionProbe.AMBIENT_ENVIRONMENT
	p.max_distance = 400.0
	p.mesh_lod_threshold = 12.0          # malhas simples bastam: a foto tem poucos pixels
	add_child(p)
	return p


func _hide_athletes() -> void:
	if _sport != null:
		for a: Variant in _sport.get("ath"):
			if is_instance_valid(a) and not _marks.has(a):
				_separate(a)
				if not _off:
					_marks[a] = []


## Nenhum apoio pode pintar a própria roupa. Essa separação também
## vale em cenas sem sonda de reflexão, como quadras de treino.
func _separate(a: Node) -> void:
	for v: Node in a.find_children("*", "VisualInstance3D", true, false):
		var visual := v as VisualInstance3D
		if visual.layers & 1:
			visual.layers = (visual.layers & ~1) | 2


# ------------------------------------------------------------------ sombra de contato

## Só a cor. Com uma segunda textura (oclusão e aspereza) no mesmo decalque, o Godot deixava de desenhar a mancha.
static func blob() -> Texture2D:
	if _blob == null:
		_blob = _radial(Color(0, 0, 0), Color(0, 0, 0))
	return _blob


static func _radial(c0: Color, c1: Color) -> Texture2D:
	var g := Gradient.new()
	g.set_color(0, Color(c0, 1.0))
	g.set_color(1, Color(c1, 0.0))
	g.add_point(0.3, Color(c0.lerp(c1, 0.15), 0.85))
	g.add_point(0.62, Color(c0.lerp(c1, 0.6), 0.32))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = 64
	t.height = 64
	return t


## O renderizador de compatibilidade não tem decalques. Na quadra,
## um lote único reúne as manchas do corpo, da sola e de cada apoio.
## Não usar o plano em rampas, onde a superfície pode ficar inclinada.
func _flat_stamp(center: Vector3, axis: Vector3, size: Vector3, opacity: float) -> void:
	if _used >= MAX_CONTACTS:
		return
	if _contact == null:
		var mat := StandardMaterial3D.new()
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.vertex_color_use_as_albedo = true
		mat.albedo_texture = blob()
		var plane := PlaneMesh.new()
		plane.size = Vector2.ONE
		plane.material = mat
		_contact = MultiMesh.new()
		_contact.transform_format = MultiMesh.TRANSFORM_3D
		_contact.use_colors = true
		_contact.mesh = plane
		_contact.instance_count = MAX_CONTACTS
		_contact.visible_instance_count = 0
		var batch := MultiMeshInstance3D.new()
		batch.name = "Apoios"
		batch.multimesh = _contact
		batch.top_level = true
		batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(batch)
	var angle := atan2(axis.x, axis.z) if axis.length_squared() > 0.00001 else 0.0
	var basis := Basis(Vector3.UP, angle).scaled_local(Vector3(size.x, 1.0, size.z))
	_contact.set_instance_transform(_used, Transform3D(basis, center))
	_contact.set_instance_color(_used, Color(1, 1, 1, opacity * 0.56))
	_used += 1


func _stamp(pool: Array, index: int, center: Vector3, axis: Vector3, size: Vector3, opacity: float) -> int:
	if opacity < 0.003:
		return index
	if _compat:
		if _court or is_instance_valid(turf) or (_sport as Sport).cushion != null:
			_flat_stamp(center, axis, size, opacity)
		return index
	var d: Decal
	if index >= pool.size():
		d = Decal.new()
		d.texture_albedo = blob()
		d.upper_fade = 0.5
		d.lower_fade = 0.5
		d.normal_fade = 0.4
		d.cull_mask = 1
		add_child(d)
		pool.append(d)
	else:
		d = pool[index]
	if not d.visible:
		d.visible = true
	d.size = size
	var angle := atan2(axis.x, axis.z) if axis.x * axis.x + axis.z * axis.z > 0.00001 else 0.0
	d.global_transform = Transform3D(Basis(Vector3.UP, angle), center)
	d.modulate = Color(1, 1, 1, opacity)
	return index + 1


## O apoio de um segmento vai da articulação até onde a extremidade
## continua próxima do piso. A sombra encurta ao levantar a mão ou a perna.
func _support(pool: Array, index: int, g: float, start: Vector3, end: Vector3, radius: float, limit: float, weight: float) -> int:
	var gap := start.y - g - radius
	if gap > 0.17:
		return index
	var lift := smoothstep(0.0, 0.17, gap)
	var axis := (end - start) * (1.0 - smoothstep(0.03, 0.24, end.y - g - radius))
	axis.y = 0.0
	axis = axis.limit_length(limit)
	var center := start + axis * 0.5
	center.y = g + 0.015
	var width := radius * 4.3 + lift * 0.13
	var span := width + axis.length() * 1.25
	return _stamp(pool, index, center, axis, Vector3(width, 0.22, span), weight * (1.0 - lift))


## A margem cobre o mergulho do goleiro e a largura do apoio. As sombras
## dos refletores continuam projetadas mesmo com o atleta fora da tela.
static func contact_in_view(planes: Array[Plane], center: Vector3) -> bool:
	for plane in planes:
		if plane.distance_to(center) > 3.2:
			return false
	return true


func _process(dt: float) -> void:
	var lens := get_viewport().get_camera_3d()
	var eye := lens.global_position if lens != null else Vector3.ZERO
	if _open_air and Sport.draw_anim:
		# A câmara se move a cada quadro. Alterar o material do Sky
		# invalidaria a iluminação indireta em cada um desses movimentos.
		_sky_time += dt
		RenderingServer.global_shader_parameter_set("sky_motion", Vector4(eye.x, eye.y, eye.z, _sky_time))
	if _off or _sport == null or not Sport.draw_anim:
		return
	var list: Array = _sport.get("ath")
	_seen.clear()
	var feet := Stage.quality >= 1
	var planes: Array[Plane] = []
	if lens != null:
		planes = lens.get_frustum()
	var padding := (_sport as Sport).cushion
	_used = 0
	var elapsed := minf(dt, 0.1) * (_sport as Sport).slow
	var has_turf := is_instance_valid(turf)
	var on_grass := has_turf and (_sport as Sport).phase == "play"
	var ground := turf.global_position.y if has_turf else 0.0
	if not has_turf and padding != null:
		ground = (_sport as Sport).global_position.y + padding.height
	for v: Variant in list:
		if not is_instance_valid(v):
			continue
		var a := v as Athlete
		if a == null or a.sk == null:
			continue
		_seen[a] = true
		if not _marks.has(a):
			_marks[a] = []
			_separate(a)
		var m: Array = _marks[a]
		# Numa bandeja ou bloqueio a origem do atleta sobe. A sombra
		# permanece no piso. Preservar a cota do terreno em ladeiras e rampas.
		var pos := a.global_position
		var g := ground if _court or has_turf or padding != null else pos.y
		var distance := eye.distance_to(pos) if lens != null else 0.0
		if not a.is_visible_in_tree() or not contact_in_view(planes, Vector3(pos.x, g, pos.z)):
			for shadow: Decal in m:
				if shadow.visible:
					shadow.visible = false
			continue
		var xf := a.sk.global_transform
		var hp := xf * a.sk.get_bone_global_pose(Bn.RAIZ).origin
		var chest := xf * a.sk.get_bone_global_pose(Bn.PEITO).origin
		var low := 1.0 - smoothstep(0.24, 0.72, minf(hp.y, chest.y) - g)
		var lift := clampf((hp.y - g - a.hip_h * 0.5) / 1.6, 0.0, 1.0)
		var spine := chest - hp
		spine.y = 0.0
		var center := hp + spine * 0.50 * low
		center.y = g + 0.025
		var width := lerpf(0.95 + lift * 0.57, 0.67, low)
		var span := width + spine.length() * 1.55 * low
		var opacity := lerpf((0.62 if indoor else 0.45) * (1.0 - lift), 0.72, low)
		var used := _stamp(m, 0, center, spine, Vector3(width, 0.42, span), opacity)
		var detail := 1.0 - smoothstep(19.0, 29.0, distance)
		for s in 2:
			if not feet or distance >= 58.0:
				break
			var b := Bn.PE_E if s == 0 else Bn.PE_D
			var p := xf * a.sk.get_bone_global_pose(b).origin
			var toe := xf * a.sk.get_bone_global_pose(Bn.DEDOS_PE_E if s == 0 else Bn.DEDOS_PE_D).origin
			var axis := toe - p
			axis.y = 0.0
			# Centro de pressão entre o calcanhar e os dedos. No impulso
			# ou na aterrissagem, só uma das extremidades toca o chão.
			var heel_y := p.y - 0.068
			var toe_y := toe.y - 0.025
			var tilt := smoothstep(0.012, 0.135, heel_y - toe_y)
			var heel := smoothstep(0.022, 0.125, toe_y - heel_y)
			var up := smoothstep(0.006, 0.235, minf(heel_y, toe_y) - g)
			var sole := p + axis * lerpf(0.37, 1.0, tilt) * (1.0 - heel)
			sole.y = g + 0.016
			var area := Vector3(0.235 + up * 0.16, 0.22, lerpf(0.365, 0.175, maxf(tilt, heel)) + up * 0.12)
			var contact := (1.0 if indoor else 0.85) * (1.0 - up) * (1.0 - smoothstep(42.0, 58.0, distance))
			used = _stamp(m, used, sole, axis, area, contact)
			if on_grass and distance < 34.0:
				turf.step(a.get_instance_id() * 2 + s, sole, minf(heel_y, toe_y) - g, elapsed, distance)
			if detail <= 0.0 or Stage.quality < 2:
				continue
			var knee := xf * a.sk.get_bone_global_pose(Bn.CANELA_E if s == 0 else Bn.CANELA_D).origin
			used = _support(m, used, g, knee, p, 0.072, 0.30, 0.61 * detail)
			if chest.y - g > 1.05:
				continue
			var hand := xf * a.sk.get_bone_global_pose(Bn.MAO_E if s == 0 else Bn.MAO_D).origin
			var elbow := xf * a.sk.get_bone_global_pose(Bn.ANTEBRACO_E if s == 0 else Bn.ANTEBRACO_D).origin
			used = _support(m, used, g, elbow, hand, 0.052, 0.23, 0.59 * detail)
			if hand.y - g <= 0.22:
				var finger := xf * a.sk.get_bone_global_pose(Bn.finger(1 if s == 0 else -1, 2, 1)).origin
				used = _support(m, used, g, hand, finger, 0.044, 0.12, 0.73 * detail)
		for i in range(used, m.size()):
			var unused := m[i] as Decal
			if unused.visible:
				unused.visible = false
	if _contact != null:
		_contact.visible_instance_count = _used
	if has_turf:
		turf.advance(elapsed)
	if _marks.size() == _seen.size():
		return
	for a: Variant in _marks.keys():
		if not _seen.has(a):
			for d: Decal in _marks[a]:
				d.queue_free()
			_marks.erase(a)


const Bn = preload("res://scripts/athlete/bones.gd")
