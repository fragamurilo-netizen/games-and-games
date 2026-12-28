extends Control
## Encarada filmada (4.21.0): os dois da luta principal entram, param nariz com nariz com o dirigente
## no meio, cada um faz o jeito dele, e no fim viram para os fotógrafos. É cena 3D ao vivo, com
## cortes de câmera, flashes e tarja de transmissão. `advance` anda a cena em qualquer passo.

const Actor := preload("res://scripts/ui/faceoff/faceoff_actor.gd")
const NightArt := preload("res://scripts/ui/night_art/night_art.gd")
const Type := preload("res://scripts/ui/night_art/night_type.gd")
const Editorial := preload("res://scripts/ui/event_type_kit.gd")
const Quality := preload("res://scripts/ui/fight2d/fight_quality.gd")
const Studio := preload("res://scripts/ui/fight2d/athlete_studio_3d.gd")
const Desk := preload("res://scripts/systems/scale_desk.gd")
const NightPoster := preload("res://scripts/ui/night_art/night_poster.gd")

const LENGTH := 17.0
## Instante em que cada plano começa.
const CUTS := [0.0, 2.9, 5.6, 8.0, 10.4, 13.2]
const WALK := 2.5

var clock := 0.0
var playing := true
var hot := false
var _w: GameWorld
var _ev: FightEvent
var _bout: Bout
var _pair: Array = []
var _cast: Array = []
var _host: RefCounted
var _vp: SubViewport
var _cam: Camera3D
var _flash: DirectionalLight3D
var _plan: Dictionary = {}
var _jeito := [0, 0]
var _over: Control
var _pops: Array = []
var _heard := {}
var _gap := 0.34


static func ready_for(w: GameWorld, b: Bout) -> bool:
	return b != null and w.fighter(b.a) != null and w.fighter(b.b) != null


static func open(w: GameWorld, ev: FightEvent, b: Bout) -> void:
	if UIManager.has_modal() or not ready_for(w, b):
		return
	var room := UILayout.viewport
	var tall := room.y > room.x
	var wide := minf(room.x - 100.0, 640.0) if tall else minf(minf(room.x - 160.0, 1020.0), (room.y - 260.0) * 16.0 / 9.0)
	var film: Control = new()
	film.custom_minimum_size = Vector2(maxf(240.0, wide), roundf(maxf(240.0, wide) * (1.25 if tall else 0.5625)))
	film.set_up(w, ev, b)
	var v := UIKit.vbox(UITokens.S2)
	v.set_meta(&"pc_wide", true)
	var hold := CenterContainer.new()
	hold.add_child(film)
	v.add_child(hold)
	var row := UIKit.hbox(UITokens.S2)
	for it: Array in [["Ver de novo", film.restart], ["Fechar", UIManager.close_modal]]:
		var btn := UIKit.button(it[0], "GhostButton", it[1])
		btn.size_flags_horizontal = SIZE_EXPAND_FILL
		row.add_child(btn)
	v.add_child(row)
	UIManager.show_modal(v)


func set_up(w: GameWorld, ev: FightEvent, b: Bout) -> void:
	name = "FaceoffFilm"
	clip_contents = true
	mouse_filter = MOUSE_FILTER_IGNORE
	_w = w
	_ev = ev
	_bout = b
	_pair = [w.fighter(b.a), w.fighter(b.b)]
	_plan = NightArt.of(w, ev, b)
	hot = Rivalry.heat(w, _pair[0], _pair[1]) >= 35.0
	for i in 2:
		_jeito[i] = maxi(0, Signature.HABITS.find(Signature.habit(_pair[i])))


func restart() -> void:
	clock = 0.0
	playing = true
	_heard.clear()


func _ready() -> void:
	var level := Quality.current()
	var hold := SubViewportContainer.new()
	hold.stretch = true
	hold.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(hold)
	hold.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_vp = SubViewport.new()
	_vp.own_world_3d = true
	_vp.handle_input_locally = false
	_vp.msaa_3d = Quality.MSAA[level]
	hold.add_child(_vp)
	_build_set(level)
	for i in 2:
		HumanPortrait.ensure(_pair[i], _w, Callable())
		_cast.append(Actor.athlete(_w, _pair[i], i, _vp_root()))
	_host = Actor.staff(_promoter(), _vp_root(), 1.80)
	# As luzes de fotógrafo já nascem marcadas, com semente da noite: a cena é sempre a mesma.
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([_ev.id, _bout.a, _bout.b, "encarada"])
	var at := 1.2
	while at < LENGTH - 0.4:
		_pops.append([at, rng.randf(), rng.randf(), rng.randf_range(0.5, 1.0)])
		at += rng.randf_range(0.10, 0.55) if at > 3.0 else rng.randf_range(0.3, 0.8)
	_over = Control.new()
	_over.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_over)
	_over.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_over.draw.connect(_paint)
	if AudioManager != null and AppSettings.sound:
		AudioManager.crowd_start(0.5)
	advance(0.0)


func _exit_tree() -> void:
	if AppSettings.sound:
		AudioManager.crowd_stop(0.6)


func _process(delta: float) -> void:
	if playing:
		advance(minf(delta, 0.1))


func advance(dt: float) -> void:
	clock += dt
	if clock >= LENGTH:
		clock = LENGTH
		playing = false
	_act(clock)
	_shoot(clock)
	_sound(clock)
	if _over != null:
		_over.queue_redraw()


func _vp_root() -> Node3D:
	return _vp.get_node("Palco") as Node3D


# --- Palco -----------------------------------------------------------------------------------------

func _build_set(level: int) -> void:
	var root := Node3D.new()
	root.name = "Palco"
	_vp.add_child(root)
	_cam = Camera3D.new()
	root.add_child(_cam)
	var env := ArenaLight.environment(level, Color("#8FA6C8"), Color("#B9B6BE"))
	env.ambient_light_energy = 0.40
	env.tonemap_exposure = 1.08
	_cam.environment = env
	_cam.keep_aspect = Camera3D.KEEP_HEIGHT
	_cam.near = 0.05
	_cam.current = true
	var floor_mat := StandardMaterial3D.new()
	floor_mat.albedo_color = Color("#0E1015")
	floor_mat.roughness = 0.34
	floor_mat.metallic = 0.25
	var ground := PlaneMesh.new()
	ground.size = Vector2(20, 10)
	_mesh(root, ground, floor_mat, Vector3(0, 0, 0.5))
	# Painel de LED com a arte própria da noite, a marca da casa e os nomes.
	var wall := QuadMesh.new()
	wall.size = Vector2(17.0, 5.0)
	var led := StandardMaterial3D.new()
	led.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	led.albedo_texture = _panel()
	led.albedo_color = Color(0.80, 0.80, 0.80)
	_mesh(root, wall, led, Vector3(0, 2.55, -2.3))
	# O painel dobra para a frente nas pontas: por cima do ombro não aparece mais o fim do cenário.
	for side: float in [-1.0, 1.0]:
		var wing := MeshInstance3D.new()
		var sheet := QuadMesh.new()
		sheet.size = Vector2(9.0, 5.0)
		wing.mesh = sheet
		var dim := led.duplicate() as StandardMaterial3D
		dim.albedo_color = Color(0.50, 0.50, 0.52)
		dim.uv1_scale = Vector3(0.42, 1.0, 1.0)
		dim.uv1_offset = Vector3(0.0 if side < 0.0 else 0.58, 0.0, 0.0)
		wing.material_override = dim
		wing.rotation.y = -side * deg_to_rad(62.0)
		wing.position = Vector3(side * (8.48 + 4.5 * cos(deg_to_rad(62.0))), 2.55, -2.3 + 4.5 * sin(deg_to_rad(62.0)))
		root.add_child(wing)
	var strip := StandardMaterial3D.new()
	strip.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for i in 2:
		var bar := BoxMesh.new()
		bar.size = Vector3(8.4, 0.05, 0.05)
		var glow := strip.duplicate() as StandardMaterial3D
		glow.albedo_color = (_plan.left if i == 0 else _plan.right) * 1.5
		_mesh(root, bar, glow, Vector3(-4.2 if i == 0 else 4.2, 0.06, -2.15))
	var key := DirectionalLight3D.new()
	root.add_child(key)
	key.light_color = Color("#FFF2E2")
	key.light_energy = 1.75
	key.look_at_from_position(Vector3(0.9, 3.2, 3.4), Vector3.ZERO)
	Studio.key_light(key, level, 9.0)
	for i in 2:
		# O recorte de cada lado vem na cor do canto, por trás.
		var rim := SpotLight3D.new()
		root.add_child(rim)
		var x := -2.6 if i == 0 else 2.6
		rim.look_at_from_position(Vector3(x, 2.9, -1.7), Vector3(-x * 0.10, 1.35, 0))
		rim.light_color = (_plan.left if i == 0 else _plan.right).lerp(Color.WHITE, 0.55)
		rim.light_energy = 5.0
		rim.spot_range = 7.0
		rim.spot_angle = 34.0
	_flash = DirectionalLight3D.new()
	root.add_child(_flash)
	_flash.light_color = Color("#F2F6FF")
	_flash.light_energy = 0.0
	_flash.look_at_from_position(Vector3(-0.8, 1.7, 4.0), Vector3(0, 1.4, 0))


func _mesh(root: Node3D, m: Mesh, mat: Material, at: Vector3) -> void:
	var it := MeshInstance3D.new()
	it.mesh = m
	it.material_override = mat
	it.position = at
	root.add_child(it)


func _panel() -> Texture2D:
	var px := Vector2(1904, 560)
	var vp := SubViewport.new()
	vp.size = Vector2i(px)
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	vp.disable_3d = true
	add_child(vp)
	var hold := Control.new()
	hold.size = px
	vp.add_child(hold)
	var plan := NightArt.mount(hold, _w, _ev, _bout)
	# A silhueta da cidade apagaria o painel atrás dos dois.
	plan.skyline = false
	plan.number = ""
	plan.belt = false
	var ident := Promotions.identity(_w, _ev)
	var logo := OrgMarks.logo(ident, true)
	if logo == null:
		logo = OrgLook.mark(OrgLook.of(ident), 256)
	if logo != null:
		# Marca repetida como painel de entrevista. O miolo fica para os nomes.
		for row in 4:
			for i in 11:
				if row in [1, 2] and i in [3, 4, 5, 6, 7]:
					continue
				var mark := TextureRect.new()
				mark.texture = logo
				mark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				mark.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				mark.position = Vector2(px.x * (0.014 + 0.0902 * i), px.y * (0.05 + 0.235 * row))
				mark.size = Vector2(px.x * 0.068, px.y * 0.13)
				mark.modulate.a = 0.85
				hold.add_child(mark)
	var face := Editorial.font("headline", ident)
	for i in 2:
		hold.add_child(Type.make((_pair[i] as Fighter).short_name(), face, Rect2(px.x * (0.30 if i == 0 else 0.53), px.y * 0.46, px.x * 0.17, px.y * 0.12), Color(1, 1, 1, 0.95)))
	hold.add_child(Type.make(RealOrgs.title_of(_w, _ev, false), face, Rect2(px.x * 0.32, px.y * 0.385, px.x * 0.36, px.y * 0.05), plan.accent))
	return vp.get_texture()


## O dirigente fictício da casa: o mesmo rosto que entrega o cinturão na luta.
func _promoter() -> Rig2D:
	var ident := Promotions.identity(_w, _ev)
	var org := String(ident.get("league", ident.get("key", "")))
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([org, "dirigente"])
	var host := Rig2D.referee(rng)
	var p := Desk.profile(org, String(ident.get("name", "")))
	var look := {"staff_role": "promotor"}
	if p.fem:
		look["fem"] = 1
	host.face = FaceGen.features(p.face, p.eth, p.age, look)
	host.skin = host.face.skin
	host.hair = host.face.hair
	host.beard = host.face.get("beard_col", host.hair)
	host._read_face()
	host.dress_staff("promotor")
	host.shirt = Color("#1D222C")
	host.shorts = Color("#161A22")
	host.trim = Color("#CDAD63")
	return host


# --- Atuação ---------------------------------------------------------------------------------------

## Caminhada: desacelera até a marca. Devolve [x, velocidade].
func _track(t: float, side: float) -> Array:
	var u := clampf(t / WALK, 0.0, 1.0)
	var run := 2.15
	# Velocidade constante e freio no último terço.
	var ease := u * 1.2 if u < 0.6 else 0.72 + 0.28 * (1.0 - pow(1.0 - (u - 0.6) / 0.4, 2.0))
	var pace := (1.2 if u < 0.6 else 0.28 * 2.0 * (1.0 - (u - 0.6) / 0.4) / 0.4) * run / WALK if u < 1.0 else 0.0
	return [side * (_gap + run * (1.0 - ease)), pace]


func _act(t: float) -> void:
	var stare := smoothstep(WALK - 0.2, WALK + 0.7, t)
	var pose := smoothstep(13.0, 13.9, t)
	# Quente: um empurra, os dois se desgrudam e o dirigente entra no meio.
	var shove := smoothstep(10.75, 10.95, t) * (1.0 - smoothstep(11.25, 11.9, t)) if hot else 0.0
	var recoil := smoothstep(10.9, 11.15, t) * (1.0 - smoothstep(12.2, 13.4, t)) if hot else 0.0
	var press := smoothstep(3.0, 5.0, t) * (1.0 - smoothstep(12.8, 13.5, t))
	var pusher := posmod(hash([_bout.a, _bout.b]), 2)
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		var a: RefCounted = _cast[i]
		var other: RefCounted = _cast[1 - i]
		var go := _track(t, side)
		var pace := float(go[1])
		var x := float(go[0]) - side * (0.055 if hot else 0.025) * press + side * 0.22 * pose
		if i != pusher:
			x += side * 0.30 * recoil
		var cadence := 0.98
		var habit := int(_jeito[i])
		var br := sin(t * (1.9 + 0.2 * i) + a.phase)
		var sway := 0.34 * sin(t * 0.83 + a.phase * 2.0) * stare
		var dy: float = other.eye_y - a.eye_y
		var level := atan2(dy, 0.62)
		var q := {"walk": 1.0 - stare, "step": t / cadence + 0.25 * i, "stride": pace * 0.6 * cadence * 0.5, "breath": br, "sway": sway,
			"lean": 0.03 + (0.075 if hot else 0.035) * press - 0.20 * recoil * float(i != pusher),
			"look_yaw": 0.035 * sin(t * 0.61 + a.phase), "look_pitch": level * stare - 0.05 - 0.045 * press,
			"frown": 0.22 + 0.45 * stare, "slit": 0.10 + 0.22 * stare, "grit": 0.10 * press,
			"arms": [[Actor.Arm.REST, 0.0], [Actor.Arm.REST, 0.0]]}
		# Piscada curta, fora de fase entre os dois; quem encara sem piscar segura até o fim.
		if habit != 0:
			q.blink = maxf(0.0, 1.0 - absf(fposmod(t + 1.3 * i, 3.7 + 0.4 * i) - 2.0) / 0.075)
		var beat := smoothstep(8.4 if i == 0 else 6.0, 8.9 if i == 0 else 6.5, t) * (1.0 - smoothstep(9.9 if i == 0 else 7.6, 10.4 if i == 0 else 8.1, t))
		var near := 0 if i == 0 else 1
		match habit:
			2, 3:
				q.look_pitch += 0.14 * beat
				q.look_yaw += 0.10 * sin(t * 2.4) * beat
				q.smile = 0.35 * beat
			5:
				q.hop = 0.16 * absf(sin(t * 7.2)) * beat
			6:
				q.arms[1 - near] = [Actor.Arm.POINT, beat * 0.96]
				q.look_pitch += 0.05 * beat
			4, 7:
				q.look_pitch -= 0.10 * beat
			8:
				q.smile = 0.75 * beat
				q.frown = 0.35 * (1.0 - beat)
			9:
				q.mouth = (0.22 + 0.30 * absf(sin(t * 9.3)) * absf(sin(t * 3.1 + 0.4))) * maxf(beat, 0.6 * press * float(sin(t * 0.9 + i) > 0.3))
				q.look_yaw += 0.05 * sin(t * 5.0) * beat
			_:
				q.look_pitch += 0.03 * beat
		if i == pusher and shove > 0.0:
			q.arms = [[Actor.Arm.PUSH, shove], [Actor.Arm.PUSH, shove]]
			q.lean += 0.10 * shove
			q.mouth = 0.35 * shove
		if pose > 0.0:
			# Virado para os fotógrafos: um de punhos em guarda, o outro de braços cruzados.
			var kind: int = Actor.Arm.FIST if (a.phase > PI) == (i == 0) or hot else Actor.Arm.CROSS
			q.arms = [[kind, pose], [kind, pose]]
			q.look_pitch = lerpf(q.look_pitch, -0.05, pose)
			q.lean = lerpf(q.lean, 0.0, pose)
			q.mouth = 0.0
			q.walk = maxf(q.walk, 0.55 * sin(PI * pose))
			q.stride = 0.05 * sin(PI * pose)
		a.act(q)
		var facing := (0.0 if i == 0 else PI) + (-1.0 if i == 0 else 1.0) * 1.12 * pose
		a.node.transform = Transform3D(Basis(Vector3.UP, facing).scaled(Vector3.ONE * a.k), Vector3(x, 0, 0))
	# O dirigente fica atrás, no meio, de olho nos dois, e abre os braços se esquentar.
	var watch := sin(t * 0.7) * 0.42
	var part := maxf(recoil, 0.0)
	_host.act({"breath": sin(t * 1.6), "sway": 0.3 * sin(t * 0.5), "look_yaw": watch * (1.0 - pose), "look_pitch": -0.05, "frown": 0.1, "slit": 0.05,
		"smile": 0.25 * pose, "blink": maxf(0.0, 1.0 - absf(fposmod(t, 4.3) - 1.2) / 0.08), "lean": 0.05 * part,
		"arms": [[Actor.Arm.PUSH, part * 0.8], [Actor.Arm.PUSH, part * 0.8]]})
	var z := lerpf(-0.62, -0.42, part)
	_host.node.transform = Transform3D(Basis(Vector3.UP, -PI * 0.5).scaled(Vector3.ONE * _host.k), Vector3(0.0, 0, z - 0.12 * pose))


# --- Câmera ----------------------------------------------------------------------------------------

func _shoot(t: float) -> void:
	var cut := 0
	for i in CUTS.size():
		if t >= float(CUTS[i]):
			cut = i
	var u := (t - float(CUTS[cut])) / ((float(CUTS[cut + 1]) if cut + 1 < CUTS.size() else LENGTH) - float(CUTS[cut]))
	var ratio := size.x / maxf(1.0, size.y)
	# Tela em pé enxerga menos para os lados: a câmera recua em vez de cortar alguém.
	var back := maxf(1.0, 1.08 / ratio)
	var ea: float = _cast[0].eye_y
	var eb: float = _cast[1].eye_y
	var mid := (ea + eb) * 0.5
	var from := Vector3.ZERO
	var to := Vector3.ZERO
	var fov := 30.0
	match cut:
		0:
			from = Vector3(lerpf(-0.7, 0.25, u), 1.35, 4.9 * back)
			to = Vector3(0, 1.08, 0)
			fov = 32.0
		1:
			from = Vector3(0.0, mid + 0.02, lerpf(3.0, 2.35, smoothstep(0.0, 1.0, u)) * back)
			to = Vector3(0, mid - 0.10, 0)
			fov = 21.0
		2:
			# Por cima do ombro do azul, no rosto do vermelho.
			from = Vector3(1.02, eb + 0.10, lerpf(1.00, 0.84, u))
			to = Vector3(-_gap + 0.10 * (back - 1.0) * 3.0, ea - 0.07, 0.02)
			fov = 25.0 * minf(back, 1.35)
		3:
			from = Vector3(-1.02, ea + 0.10, lerpf(1.00, 0.84, u))
			to = Vector3(_gap - 0.10 * (back - 1.0) * 3.0, eb - 0.07, 0.02)
			fov = 25.0 * minf(back, 1.35)
		4:
			from = Vector3(lerpf(0.55, -0.35, u), 1.45, 3.1 * back)
			to = Vector3(0, mid - 0.30, 0)
			fov = 29.0
		_:
			from = Vector3(lerpf(-0.25, 0.10, u), 1.28, lerpf(3.9, 3.4, u) * back)
			to = Vector3(0, 1.12, 0)
			fov = 30.0
	# Câmera no ombro: respira um pouco e treme quando o empurrão acontece.
	var jolt := exp(-maxf(0.0, t - 10.9) * 5.0) if hot and t >= 10.9 else 0.0
	from += Vector3(sin(t * 1.7) * 0.010 + sin(t * 31.0) * 0.02 * jolt, sin(t * 2.3 + 1.0) * 0.008 + sin(t * 27.0) * 0.02 * jolt, 0)
	_cam.fov = fov
	_cam.look_at_from_position(from, to)
	var hit := 0.0
	for pop: Array in _pops:
		var age := t - float(pop[0])
		if age >= 0.0 and age < 0.16:
			hit = maxf(hit, float(pop[3]) * exp(-age * 26.0))
	_flash.light_energy = 0.0 if AppSettings.reduce_motion else 1.7 * hit


func _sound(t: float) -> void:
	if not is_inside_tree() or not AppSettings.sound:
		return
	for it: Array in [[2.4, "uuuh", -13.0], [5.0, "grito", -15.0], [10.95, "explode" if hot else "aplauso", -10.0], [13.6, "aplauso", -12.0]]:
		if t >= float(it[0]) and not _heard.has(it[0]):
			_heard[it[0]] = true
			if t - float(it[0]) < 0.5:
				AudioManager.react(it[1], it[2])


# --- Tarja -----------------------------------------------------------------------------------------

func _paint() -> void:
	var s := _over.size
	var t := clock
	var accent: Color = _plan.accent
	# Vinheta leve nas bordas e o clarão dos fotógrafos entrando pela frente da lente.
	if not AppSettings.reduce_motion:
		for pop: Array in _pops:
			var age := t - float(pop[0])
			if age >= 0.0 and age < 0.12:
				var at := Vector2(s.x * float(pop[1]), s.y * (0.86 + 0.12 * float(pop[2])))
				var glow := (1.0 - age / 0.12) * float(pop[3])
				for ring in 5:
					_over.draw_circle(at, s.y * (0.018 + 0.030 * ring), Color(0.94, 0.97, 1.0, 0.20 * glow))
	var cut := 0.0
	for i in range(1, CUTS.size()):
		cut = maxf(cut, 1.0 - absf(t - float(CUTS[i])) / 0.05)
	if cut > 0.0:
		_over.draw_rect(Rect2(Vector2.ZERO, s), Color(1, 1, 1, 0.35 * cut))
	var ident := Promotions.identity(_w, _ev)
	var big := Editorial.font("headline", ident)
	var small := Editorial.font("label", ident)
	var u := minf(s.y / 720.0, s.x / 800.0)
	_say(small, I18n.t("Encarada").to_upper() + "  ·  " + RealOrgs.title_of(_w, _ev, false).to_upper(), Vector2(28, 44) * u, 22 * u, Color.WHITE, s.x - 56 * u)
	# Cada um é apresentado no plano dele.
	for i in 2:
		var from := 5.9 if i == 0 else 8.3
		var k := smoothstep(from, from + 0.3, t) * (1.0 - smoothstep(from + 1.75, from + 2.0, t))
		if k <= 0.0:
			continue
		var f: Fighter = _pair[i]
		var w := minf(s.x * 0.86, 560 * u)
		var x := lerpf(-w, 28 * u, k)
		var y := s.y - 150 * u
		_over.draw_rect(Rect2(x, y, w, 96 * u), Color(0.03, 0.035, 0.05, 0.88))
		_over.draw_rect(Rect2(x, y, 8 * u, 96 * u), _plan.left if i == 0 else _plan.right)
		_say(big, f.display_name().to_upper(), Vector2(x + 26 * u, y + 46 * u), 42 * u, Color.WHITE, w - 40 * u)
		var info := "%s  ·  %.2f m" % [f.record_text(), f.height_cm * 0.01]
		if f.nickname != "":
			info = "“%s”  ·  %s" % [f.nickname, info]
		_say(small, info, Vector2(x + 26 * u, y + 80 * u), 22 * u, accent, w - 40 * u)
	var end := smoothstep(14.2, 14.7, t)
	if end > 0.0:
		var h := 150 * u
		var y := s.y - h * end
		_over.draw_rect(Rect2(0, y, s.x, h), Color(0.03, 0.035, 0.05, 0.90))
		_over.draw_rect(Rect2(0, y, s.x, 4 * u), accent)
		var a := (_pair[0] as Fighter).short_name().to_upper()
		var b := (_pair[1] as Fighter).short_name().to_upper()
		_say(big, "%s  x  %s" % [a, b], Vector2(28 * u, y + 72 * u), 58 * u, Color.WHITE, s.x - 56 * u, true)
		_say(small, NightPoster.stake(_bout, _plan) + "  ·  " + UIKit.date_dots(_ev.week), Vector2(28 * u, y + 118 * u), 24 * u, accent, s.x - 56 * u, true)


func _say(font: Font, text: String, at: Vector2, px: float, ink: Color, room: float, center := false) -> void:
	var n := maxi(9, int(px))
	var wide := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, n).x
	if wide > room:
		n = maxi(8, int(n * room / wide))
		wide = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, n).x
	if center:
		at.x += (room - wide) * 0.5
	_over.draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, n, maxi(2, n / 9), Color(0, 0, 0, 0.55))
	_over.draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, n, ink)
