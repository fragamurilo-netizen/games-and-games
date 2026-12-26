class_name AthleteInterview
extends RefCounted
## Entrevista na zona mista, acessível pelo resultado. Só o busto do
## entrevistado é remontado. A prova, o replay e a câmera da arena
## permanecem intactos enquanto o jogador escolhe o que dizer.

const Lines = preload("res://scripts/core/interview_lines.gd")
const BUTTON := "resposta_"
const EXIT := "fim_entrevista"
const TEAM_JACKET := ["natacao", "sunga", "polo", "boxe", "boxe_azul"]

var active := false
var selected := 0
var answered := false
var script_data := {}
var _elapsed := 0.0
var _talk_time := 0.0
var _view: SubViewport
var _camera: Camera3D
var _portrait := Portrait.new()
var _athlete: Athlete
var _mic: Node3D
var _job := -1
var _outfit := ""
var _color := Brand.GREEN
var _height := 1.75
var _aim := Vector3.ZERO
var _approach := 0.0


func open(g: Node) -> bool:
	close()
	var last := {}
	if g.sport != null and not g.sport.report.games.is_empty():
		last = g.sport.report.games.back()
	script_data = Lines.build(g.ev, g.results, g.attempt, g.training(), g.flash_rec, last)
	if script_data.is_empty():
		return false
	active = true
	answered = false
	selected = 0
	_elapsed = 0.0
	_talk_time = 0.0
	_approach = 0.0
	_color = Brand.place(str(g.ev["esporte"]))
	if DisplayServer.get_name() != "headless" and not Cast.stub and not g.get_viewport().disable_3d:
		var p: Dictionary = script_data["player"]
		_outfit = str(script_data["kit"])
		# Na saída da água e do ringue o atleta já vestiu a camisa da seleção.
		if _outfit in TEAM_JACKET:
			_outfit = "mira"
		_job = Cast.start([Cast.spec_of(p, Kits.make(_outfit, p)[0])])
		_studio(g)
		if Cast.ready(_job):
			_seat()
	return true


func close() -> void:
	active = false
	if _job >= 0:
		Cast.wait(_job)
		_job = -1
	_portrait.stop()
	_portrait = Portrait.new()
	if is_instance_valid(_view):
		_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
		_view.queue_free()
	_view = null
	_camera = null
	_athlete = null
	_mic = null
	script_data = {}


func step(g: Node, dt: float) -> void:
	if not active:
		return
	_elapsed += dt
	var hit := str(g._hover) if g._clicked else ""
	if Ctl.hit("back") or Ctl.hit("y") or hit == EXIT or (answered and Ctl.hit("ok")):
		close()
		return
	if not answered:
		var step_y := int(Ctl.hit("down") or Ctl.hit("right")) - int(Ctl.hit("up") or Ctl.hit("left"))
		selected = posmod(selected + step_y + int(g._wheel) + int(hit == "proxima_resposta"), 3)
		if str(g._hover).begins_with(BUTTON) and (g._hover_new or g._clicked):
			selected = clampi(int(str(g._hover).trim_prefix(BUTTON)), 0, 2)
		if Ctl.hit("ok") or hit == "dizer" or hit.begins_with(BUTTON):
			answered = true
			if _athlete != null:
				_speak()
	if answered:
		_talk_time += dt
	if _view != null:
		if _athlete == null and Cast.ready(_job):
			_seat()
		if _athlete != null:
			_frame(dt)


## O fundo opaco preserva a dispersão da luz na pele.
## Cada câmera usa o próprio mundo, sem luzes nem nós no ambiente da prova.
func _studio(g: Node) -> void:
	_view = SubViewport.new()
	_view.world_3d = World3D.new()
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_view.msaa_3d = Gfx.pick([Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X])
	var height := mini(int(g.get_viewport().get_texture().get_height()), int(Gfx.pick([600, 810, 1080])))
	_view.size = Vector2i(roundi(height * _width(g.hud) / g.hud.H), height)
	g.add_child(_view)
	var wall := Node2D.new()
	wall.draw.connect(_draw_wall.bind(wall))
	var backdrop := CanvasLayer.new()
	backdrop.layer = -1
	_view.add_child(backdrop)
	backdrop.add_child(wall)
	var env := Environment.new()
	env.background_mode = Environment.BG_CANVAS
	env.background_canvas_max_layer = 0
	env.background_color = Brand.INK
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#CBD9EA")
	env.ambient_light_energy = 0.57
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_agx_contrast = 1.42
	env.tonemap_agx_white = 9.1
	env.ssao_enabled = Gfx.at(Gfx.ALTA)
	env.ssao_radius = 0.08
	env.ssao_intensity = 1.4
	_camera = Camera3D.new()
	_view.world_3d.environment = env
	_camera.near = 0.35
	_camera.far = 4.0
	_view.add_child(_camera)
	_camera.make_current()
	_lamp(Vector3(-32, -36, 0), Color("#fff2e7"), 1.56)
	_lamp(Vector3(-12, 35, 0), Color("#d2e2ff"), 0.56)
	_lamp(Vector3(-22, 149, 0), Color("#accffa"), 2.18)


func _draw_wall(wall: Node2D) -> void:
	var size := wall.get_viewport_rect().size
	var w := size.x
	var k := size.y / 900.0
	var top := _color.darkened(0.38)
	wall.draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(w, 0), size, Vector2(0, size.y)]),
		PackedColorArray([top, top, Brand.INK2, Brand.INK2]))
	var logo := Brand.tex("marca_branca", 23.0*k)
	# Parede de imprensa com a identidade dos Jogos.
	for row in 8:
		for col in 5:
			var x0 := (col + (0.20 if row % 2 == 0 else -0.30)) * w / 4.0
			if x0 > 0 and x0 + Brand.width("marca_branca", 23.0 * k) < w:
				var rect := Rect2(x0, (141.0 + row * 90.0) * k, Brand.width("marca_branca", 23.0*k), 23.0*k)
				wall.draw_texture_rect(logo, rect, false, Color(1, 1, 1, 0.21))


func _lamp(rot: Vector3, tint: Color, energy: float) -> void:
	var l := DirectionalLight3D.new()
	l.rotation_degrees = rot
	l.light_color = tint
	l.light_energy = energy
	l.light_specular = 0.54
	_view.add_child(l)


func _seat() -> void:
	Cast.wait(_job)
	_job = -1
	var p: Dictionary = script_data["player"]
	_athlete = Cast.make(p, _outfit, false, absi(Person.Story.identity(p)))
	_view.add_child(_athlete)
	_athlete.set_process(false)
	_athlete.showcase()
	_athlete.rotation.y = 0.18
	_athlete.held[0] = true       # sem acenos de apresentação na frente do microfone
	_athlete.face.mood = "feliz" if script_data["podium"] else "sereno"
	_athlete.face.mood_k = 0.36
	_height = _athlete.height()
	_microphone()
	_frame(0.0)
	if answered:
		_speak()


func _speak() -> void:
	var choice: Dictionary = script_data["options"][selected]
	_athlete.face.blink()
	_athlete.feel(str(choice["mood"]), 0.67, 2.2)
	_athlete.say("%s %s" % [choice["lead"], choice["tail"]])
	# O rosto segue as sílabas da resposta. O clipe entra só no tronco.
	if not Hud.calm and Clips.has("falando"):
		_athlete.play_overlay("falando", {"speed": 0.8})
		_athlete.overlay_target = 0.4


func _frame(dt: float) -> void:
	var head := _portrait.frame(_athlete, dt)
	var unit := _height / 1.75
	_athlete.face.portrait_t = -1.0
	var calm := Hud.calm
	var speaking := answered and _athlete.face.talking()
	if not speaking and _athlete.overlay_target > 0.0:
		_athlete.stop_overlay()
	var nod := 0.0 if calm or not speaking else sin(_talk_time * 4.1) * 0.045
	if not calm and not speaking:
		nod = -0.12 * maxf(0.0, 0.9 - _elapsed)
	var focus := Vector3(0.43, 0.02 + nod, 1.26)
	if speaking and not calm:
		# A resposta pessoal procura a lente. A técnica convida a uma
		# breve pausa pensativa antes de retomar o contato com a repórter.
		var aside := smoothstep(0.12, 0.54, _talk_time) * (1.0 - smoothstep(1.06, 1.66, _talk_time))
		if selected == 2:
			focus = focus.lerp(Vector3(-0.055, -0.035, 1.50), aside)
		elif selected == 1 or not script_data["podium"]:
			focus += Vector3(-0.25, -0.31, 0.0) * aside
	_athlete.portrait_look = head + focus
	_athlete.advance(dt)
	var target := head + Vector3(0.026, -0.129, 0.018) * unit
	_aim = target if dt == 0.0 else _aim.lerp(target, 1.0 - exp(-dt * 3.0))
	_approach = smoothstep(0.0, 1.25, _talk_time) if answered and not calm else 0.0
	var span := (0.73 - 0.076 * _approach) * unit
	_camera.fov = rad_to_deg(2.0 * atan(span / 3.0))
	_camera.look_at_from_position(_aim + Vector3(-0.055, 0.094, 1.5), _aim)
	_mic.position = head + Vector3(0.115, -0.145 + 0.025 * _approach, 0.245) * unit
	_mic.rotation_degrees = Vector3(-17, 0, 31.0 + nod * 28.0)


func _piece(shape: PrimitiveMesh, y: float, c: Color, rough: float) -> void:
	var part := MeshInstance3D.new()
	var material := StandardMaterial3D.new()
	material.albedo_color = c
	material.roughness = rough
	part.mesh = shape
	part.material_override = material
	part.position.y = y
	_mic.add_child(part)


func _microphone() -> void:
	_mic = Node3D.new()
	_view.add_child(_mic)
	var grip := CylinderMesh.new()
	grip.top_radius = 0.018
	grip.bottom_radius = 0.013
	grip.height = 0.31
	_piece(grip, -0.193, Color("#1a1f2c"), 0.39)
	var foam := CapsuleMesh.new()
	foam.radius = 0.037
	foam.height = 0.094
	_piece(foam, 0.0, Color("#222630"), 0.97)
	var flag := BoxMesh.new()
	flag.size = Vector3(0.082, 0.060, 0.071)
	_piece(flag, -0.071, Color("#172b45"), 0.57)
	var logo := Sprite3D.new()
	logo.texture = Brand.tex("marca_branca", 42)
	logo.pixel_size = 0.069 / logo.texture.get_width()
	logo.position = Vector3(0, -0.071, 0.036)
	_mic.add_child(logo)


static func _width(h: Hud) -> float:
	return minf(h.W * 0.48, h.H * 1.12)


func draw(h: Hud) -> void:
	if not active:
		return
	var w := _width(h)
	var k := minf(h.H / 900.0, h.W / 1470.0)
	var pad := Ui.M * k
	var p: Dictionary = script_data["player"]
	var x := w + pad * 0.80
	var rw := h.W - x - pad
	h.rect(Rect2(0, 0, h.W, h.H), Brand.INK, 0)
	h.grad(Rect2(0, 0, w, h.H), _color.darkened(0.38), Brand.INK2, true)
	if _view != null and _athlete != null:
		h.draw_texture_rect(_view.get_texture(), Rect2(0, 0, w, h.H), false)
	h.grad(Rect2(0, 0, w, 166 * k), Color(Brand.INK, 0.77), Color(Brand.INK, 0), true)
	h.grad(Rect2(0, h.H - 310 * k, w, 310 * k), Color(Brand.INK, 0), Color(Brand.INK, 0.89), true)
	h.art("marca_branca", Vector2(pad, 47 * k), 32 * k)
	h.slab(Rect2(w - pad - 194*k, 39*k, 194*k, 44*k), Color(Brand.INK, 0.91), 13*k)
	h.draw_circle(Vector2(w - pad - 170*k, 61*k), 6*k, Brand.RED)
	h.text(Vector2(w - pad - 151*k, 61*k), "ZONA MISTA", 23*k, Hud.WHITE, "destaque", -1)
	var y := h.H - 222 * k
	var lower := Rect2(pad, y, w - 2*pad, 92*k)
	h.slab(lower, Hud.CHALK, 18*k)
	h.flag(p["pais"], Rect2(pad + 20*k, y + 20*k, 69*k, 52*k))
	h.text(Vector2(pad + 108*k, y + 32*k), Person.full(p), 38*k, Brand.INK, "destaque", -1, 0, lower.size.x - 126*k)
	h.text(Vector2(pad + 109*k, y + 67*k), script_data["event"], 19*k, Brand.INK2, "texto_forte", -1, 0, lower.size.x - 128*k)
	h.rect(Rect2(pad, y + 92*k, lower.size.x, 51*k), Brand.INK2, 0)
	h.rect(Rect2(pad, y + 92*k, 6*k, 51*k), Brand.GOLD if script_data["podium"] else Brand.GREEN, 0)
	h.text(Vector2(pad + 21*k, y + 118*k), script_data["result"], 24*k, Hud.WHITE, "destaque", -1, 0, lower.size.x - 42*k)
	h.text(Vector2(x, 67*k), str(script_data["header"]).to_upper(), 23*k, Brand.GOLD, "texto_forte", -1, 0, rw)
	h.text(Vector2(x, 135*k), "Repórter", 27*k, Hud.DIM, "destaque", -1)
	var q := str(script_data["question"])
	var fs := 43.0*k
	while fs > 29*k and (Hud.F["destaque"] as Font).get_multiline_string_size(q, HORIZONTAL_ALIGNMENT_LEFT, rw, int(fs)).y > 170*k:
		fs -= 1
	h.para(Vector2(x, 167*k), q, fs, rw, Hud.WHITE, "destaque")
	if answered:
		_response(h, p, x, rw, k)
	else:
		_options(h, x, rw, k)
	var actions := [["{ok} voltar ao resultado", EXIT]] if answered else [
		["{up}{down} escolher", "proxima_resposta"], ["{ok} responder", "dizer"], ["{back} voltar", EXIT]]
	for action: Array in actions:
		var width := h.hint_w(action[0], 22*k) + 20*k
		h.clickables.append([Rect2(x, h.H - 87*k, width, 61*k), action[1]])
		h.hint_at(Vector2(x, h.H - 56*k), action[0], 22*k, Hud.DIM.lightened(0.2))
		x += width


func _options(h: Hud, x: float, width: float, k: float) -> void:
	h.text(Vector2(x, 357*k), "Como você responde?", 25*k, Hud.WHITE, "texto_forte", -1)
	for i in 3:
		var line: Dictionary = script_data["options"][i]
		var r := Rect2(x, (390.0 + 135.0*i)*k, width, 120*k)
		var on := selected == i
		h.slab(r, Hud.CHALK if on else Brand.INK2, 15*k)
		h.clickables.append([r, BUTTON + str(i)])
		h.text(r.position + Vector2(22, 26)*k, line["title"], 21*k, Brand.INK if on else Brand.GREEN, "texto_forte", -1)
		h.para(r.position + Vector2(22, 48)*k, str(line["lead"]), 24*k, width - 44*k, Brand.INK if on else Hud.WHITE)


func _response(h: Hud, p: Dictionary, x: float, width: float, k: float) -> void:
	var line: Dictionary = script_data["options"][selected]
	h.rect(Rect2(x, 352*k, width, 2*k), Brand.INK2, 0)
	h.text(Vector2(x, 405*k), Person.full(p), 28*k, Brand.GREEN, "destaque", -1, 0, width)
	h.para(Vector2(x, 440*k), "“%s %s”" % [line["lead"], line["tail"]], 29*k, width, Hud.WHITE)
	h.text(Vector2(x, 662*k), "Repórter", 27*k, Hud.DIM, "destaque", -1)
	h.para(Vector2(x, 695*k), line["outro"], 25*k, width, Hud.CHALK)
