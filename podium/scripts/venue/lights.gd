class_name Lights
extends Node3D
## Luz de verdade das quadras: nos ginásios, duas luzes quase a pino vindas das treliças de refletores (sombras
## curtas e macias que se cruzam), refletores nas treliças com poça de luz no centro e brilho no verniz, reflexo do
## teto escuro com as fileiras de refletores, ambiente baixo; em toda cena, sombra de contato nos pés e sob o corpo
## de cada atleta (decalques). Stage.sky cria um nó destes em toda cena; o ginásio avisa onde ficam as treliças (Lights.mark).
## Qualidade (Stage.quality): 0 uma luz a pino com sombra e mancha de contato sob o corpo; 1 e 2 duas luzes cruzadas
## com sombra, refletores sem sombra (2 ou 4 por treliça) e mancha de contato também em cada pé.

const KIT_OFF := ["natacao", "sunga", "polo", "neoprene", "remo", "vela"]
const SCRIPT_OFF := ["boat_race", "sail", "slalom", "surf", "climb", "climb_speed", "equestrian", "dirt"]

static var _blob: Texture2D
static var _blob_orm: Texture2D
var indoor := false
var sun: DirectionalLight3D
var env: Environment
var _sport: Node = null
var _marks: Dictionary = {}          # atleta -> [decal pé e, decal pé d, decal corpo]
var _off := false
var _court := false
var _built := false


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
	parent.add_child(l)
	return l


func _ready() -> void:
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
		sun.rotation_degrees.x = -78.0
		sun.shadow_blur = 2.4
		return
	var d: Dictionary = mk.get_meta("luz")
	var xf := mk.global_transform
	var q := Stage.quality
	var yc: float = d["yc"]
	var hw: float = d["hw"]
	var hd: float = d["hd"]
	var rows: Array = d["rows"]
	var kk := 1.0
	var c := xf * Vector3.ZERO
	# Sombras: uma luz quase a pino vinda de cada treliça (direcional, que é a sombra barata e estável aqui): duas
	# sombras curtas e macias que se cruzam debaixo do atleta, como sob uma bateria de refletores. Na qualidade
	# baixa fica só uma.
	var ax := xf.basis * (Vector3.RIGHT if hw >= hd else Vector3.BACK)        # eixo das treliças
	var keys: Array = [sun]
	if q >= 1:
		var k2 := DirectionalLight3D.new()
		get_parent().add_child(k2)
		keys.append(k2)
	for i in keys.size():
		var kl := keys[i] as DirectionalLight3D
		var side := 1.0 if i == 0 else -1.0
		var aim := Vector3.DOWN * 2.5 + ax.cross(Vector3.UP).normalized() * side + ax * 0.35 * side
		kl.basis = Basis.looking_at(aim.normalized(), ax)
		kl.light_energy = kk * ((1.08 if i == 0 else 0.7) if keys.size() == 2 else 1.5)
		# A fileira de luz direta é mais quente que o recorte do lado oposto.
		kl.light_color = Color(1.0,0.968,0.925) if i == 0 else Color(0.866,0.932,1.0)
		# cada direcional faz as vezes de uma fileira inteira: o reflexo dela no piso é largo e fraco, não um sol
		kl.light_specular = 0.46 if i == 0 else 0.34
		if q >= 2:
			kl.light_angular_distance = 0.68 if i == 0 else 1.20
		kl.shadow_enabled = true
		kl.shadow_blur = 1.85 if q >= 2 else 2.6
		if q >= 2:
			kl.shadow_normal_bias = 0.70 if Gfx.at(Gfx.ULTRA) else 0.79
			kl.shadow_bias = 0.039
			kl.directional_shadow_blend_splits = true
			kl.directional_shadow_split_1 = 0.09 if i == 0 else 0.24
			kl.directional_shadow_split_2 = 0.24
			kl.directional_shadow_split_3 = 0.51
		kl.shadow_opacity = 0.9
		kl.directional_shadow_max_distance = maxf(hw, hd) * 2.6 + 20.0
		kl.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if q >= 2 and i == 0 else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	if env.sky != null and env.sky.sky_material is ShaderMaterial:
		var sm := env.sky.sky_material as ShaderMaterial
		var r0 := xf.affine_inverse() * (xf * (rows[0][0] as Vector3))
		sm.set_shader_parameter("ginasio", 1.0)
		sm.set_shader_parameter("rows_x", 1.0 if absf(ax.x) > absf(ax.z) else 0.0)
		sm.set_shader_parameter("rows_off", absf(r0.z if hw >= hd else r0.x) / maxf(yc, 1.0))
		sm.set_shader_parameter("lamps", 14.0)
	for n: Node in get_parent().get_children():
		if n is DirectionalLight3D and not (n in keys):
			(n as DirectionalLight3D).light_energy *= 0.3
	# o céu do ginásio (teto com fileiras de lâmpadas) iluminava tudo por igual e apagava as sombras: agora ele só
	# serve de reflexo, e o ambiente é uma luz baixa e fria que sobe do piso e da arquibancada
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55,0.60,0.68)
	env.ambient_light_energy = 0.45
	env.tonemap_exposure = 1.08
	# o clarão do refletor no verniz não vira névoa por cima dos atletas
	env.glow_hdr_threshold = 1.9
	env.glow_intensity = 0.24
	var lado := (xf.basis * Vector3(hw, 0, hd)).abs()
	RenderingServer.global_shader_parameter_set("quadra_luz", Vector4(c.x, c.z, lado.x, lado.z))
	_haze(yc)
	if q < 1:
		return
	_probe(xf, d)
	# refletores sem sombra nas treliças: poça de luz no centro (a borda da quadra fica mais escura), brilho dos
	# refletores no verniz e a arquibancada mais apagada que o jogo
	var n := 4 if q >= 2 else 2
	var reach := maxf(hw, hd)
	for r: Array in rows:
		var a := xf * (r[0] as Vector3)
		var b := xf * (r[1] as Vector3)
		for k in n:
			var p := a.lerp(b, lerpf(0.12, 0.88, (k + 0.5) / n)) + Vector3.DOWN * 1.2
			var tgt := Vector3(lerpf(p.x, c.x, 0.6), c.y, lerpf(p.z, c.z, 0.6))
			var sp := SpotLight3D.new()
			add_child(sp)
			sp.global_position = p
			sp.look_at(tgt, Vector3.UP if absf((tgt - p).normalized().y) < 0.99 else Vector3.FORWARD)
			var dist := p.distance_to(tgt)
			sp.spot_range = dist * 2.4
			sp.spot_angle = clampf(rad_to_deg(atan2(reach * 0.75, dist)), 30.0, 58.0)
			sp.spot_angle_attenuation = 1.6
			sp.spot_attenuation = 0.9
			sp.light_energy = kk * pow(dist, 0.9) * 0.13 * 8.0 / float(rows.size() * n)
			sp.light_color = Color(1.0,0.976,0.948).lerp(Color(0.88,0.94,1),float(k)/n)
			sp.light_size = clampf(dist*0.021,0.15,0.61) if q >= 2 else 0.0
			sp.light_specular = 0.55
			sp.shadow_enabled = false
			sp.light_volumetric_fog_energy = 1.6


## Ar do ginásio: do nível Ultra para cima, os refletores e as placas de LED acendem uma névoa bem fina.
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
	sun.light_volumetric_fog_energy = 0.0          # as duas direcionais fazem as sombras, não o facho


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
			if is_instance_valid(a):
				for v: Node in (a as Node).find_children("*", "VisualInstance3D", true, false):
					(v as VisualInstance3D).layers = 2


# ------------------------------------------------------------------ sombra de contato

static func blob() -> Texture2D:
	if _blob == null:
		_blob = _radial(Color(0, 0, 0), Color(0, 0, 0))
	return _blob


## Mesma mancha no canal de oclusão (R) e aspereza (G): debaixo do pé o verniz também perde o reflexo.
static func blob_orm() -> Texture2D:
	if _blob_orm == null:
		_blob_orm = _radial(Color(0.05, 1.0, 0.0), Color(1.0, 0.6, 0.0))
	return _blob_orm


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


func _decal(size: Vector3) -> Decal:
	var d := Decal.new()
	d.texture_albedo = blob()
	d.texture_orm = blob_orm()
	d.size = size
	d.upper_fade = 0.5
	d.lower_fade = 0.5
	d.normal_fade = 0.4
	d.cull_mask = 1
	add_child(d)
	return d


func _process(_dt: float) -> void:
	if _off or _sport == null or not Sport.draw_anim:
		return
	var list: Array = _sport.get("ath")
	var seen := {}
	var feet := Stage.quality >= 1
	var lens := get_viewport().get_camera_3d()
	for v: Variant in list:
		if not is_instance_valid(v):
			continue
		var a := v as Athlete
		if a == null or a.sk == null:
			continue
		seen[a] = true
		var m: Array = _marks.get(a, [])
		if m.is_empty():
			m = [_decal(Vector3(0.26, 0.22, 0.34)), _decal(Vector3(0.26, 0.22, 0.34)), _decal(Vector3(1.0, 0.5, 1.0))]
			_marks[a] = m
		var vis := a.is_visible_in_tree()
		# Numa bandeja ou bloqueio a origem do atleta sobe. A sombra
		# permanece no piso. Preservar a cota do terreno em ladeiras e rampas.
		var g := 0.0 if _court else a.global_position.y
		if not vis or (lens != null and lens.is_position_behind(a.global_position) and lens.global_position.distance_squared_to(a.global_position) > 4.0):
			for shadow: Decal in m:
				shadow.visible = false
			continue
		var hp := a.sk.global_transform * a.sk.get_bone_global_pose(0).origin
		var body := m[2] as Decal
		body.visible = vis
		if vis:
			var lift := clampf((hp.y - g - a.hip_h * 0.5) / 1.6, 0.0, 1.0)
			body.global_position = Vector3(hp.x, g + 0.05, hp.z)
			body.size = Vector3(0.95, 0.5, 0.95) * (1.0 + lift * 0.6)
			body.modulate = Color(1, 1, 1, (0.62 if indoor else 0.45) * (1.0 - lift))
		for s in 2:
			var dc := m[s] as Decal
			dc.visible = vis and feet
			if not dc.visible:
				continue
			var b := Bn.PE_E if s == 0 else Bn.PE_D
			var bx := a.sk.global_transform * a.sk.get_bone_global_pose(b)
			var p := bx.origin
			var f := bx.basis * Vector3(0, 0, 1)
			f.y = 0.0
			if f.length() < 0.01:
				f = Vector3.FORWARD
			# Durante o impulso o calcanhar sobe antes dos dedos. Mover o
			# centro de pressão para a ponta e reduzir a área de contato.
			var toe := a.bone_pos(Bn.DEDOS_PE_E if s == 0 else Bn.DEDOS_PE_D)
			var heel_y := p.y - 0.068
			var toe_y := toe.y - 0.025
			var tilt := smoothstep(0.012, 0.135, heel_y - toe_y)
			var up := smoothstep(0.006, 0.235, minf(heel_y, toe_y) - g)
			dc.visible = up < 0.995
			if not dc.visible:
				continue
			var contact := (p + f.normalized() * 0.052).lerp(toe, tilt)
			dc.global_position = Vector3(contact.x, g + 0.02, contact.z)
			dc.size = Vector3(0.235 + up * 0.16, 0.22, lerpf(0.365, 0.175, tilt) + up * 0.12)
			dc.rotation = Vector3(0, atan2(f.x, f.z), 0)
			dc.modulate = Color(1, 1, 1, (1.0 if indoor else 0.85) * (1.0 - up))
	for a: Variant in _marks.keys():
		if not seen.has(a):
			for d: Decal in _marks[a]:
				d.queue_free()
			_marks.erase(a)


const Bn = preload("res://scripts/athlete/bones.gd")
