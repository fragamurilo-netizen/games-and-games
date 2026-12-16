class_name StateMap
extends Control
## Tela do mapa do estado de Costa Verde (tecla M): a imagem assada (mapa.dat) com arrastar e
## zoom, nomes das cidades, vilas, bairros, rios, lagos, ilhas, marcos e rodovias, e o jogador.
## De perto desenha também as ruas e os prédios gerados de cada célula. O minimapa do HUD usa
## draw_world() para mostrar o mapa gerado fora da fatia de Porto Aurora.

const MIN_ZOOM := 0.012        ## px por metro (o estado inteiro na tela)
const MAX_ZOOM := 3.0
const DETAIL_ZOOM := 0.45      ## a partir daqui entram ruas e prédios das células
const SEA := Color("0d2a3f")
const ROAD_COL := [Color("c9c4b8"), Color("e8dcc0"), Color("a39e94"), Color("f2c46b"), Color("f5a84a"),
	Color("b08a62"), Color("8a8580"), Color("bdbdbd"), Color("a88d6c"), Color("d0d0d0")]
const BUILDING_COL := Color("6f6a64")

var game: Node
var costa: CostaVerde
var tex: ImageTexture
var zoom := 0.05
var center := Vector2.ZERO
var f_title: Font
var f_body: Font
var _hover := ""
var _rpress := Vector2.INF       # onde o botão direito desceu (clique sem arrastar marca destino)
var _labels: Array = []          # [texto, Vector2 mundo, tipo]

static var _cell_meshes: Dictionary = {}   # Vector2i -> ArrayMesh 2D (ruas e prédios)


func setup(g: Node, cv: CostaVerde) -> void:
	game = g
	costa = cv
	name = "MapaDoEstado"
	# pai é um CanvasLayer: âncoras E margens, senão o tamanho fica 0 e o mapa sai cortado no canto
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	f_title = load("res://assets/fonts/BarlowCondensed-Bold.ttf")
	f_body = load("res://assets/fonts/Barlow-SemiBold.ttf")
	tex = cv.map_texture()
	_collect_labels()


func _collect_labels() -> void:
	var m: Dictionary = costa.data.meta
	for c: Dictionary in m.get("cidades", []):
		_labels.append([String(c["nome"]), _v2(c["c"]), "vila" if c.get("vila", false) else "cidade"])
	for d: Dictionary in m.get("bairros", []):
		if String(d["nome"]) != String(d["cidade"]):
			_labels.append([String(d["nome"]), _v2(d["c"]), "bairro"])
	for r: Dictionary in m.get("rios", []):
		var pts: Array = r["pts"]
		if not pts.is_empty():
			var p: Array = pts[pts.size() / 2]
			_labels.append([String(r["nome"]), Vector2(float(p[0]), float(p[1])), "agua"])
	for l: Dictionary in m.get("lagos", []):
		var s := Vector2.ZERO
		for p: Array in l["pts"]:
			s += Vector2(float(p[0]), float(p[1]))
		_labels.append([String(l["nome"]), s / maxf((l["pts"] as Array).size(), 1.0), "agua"])
	for i: Dictionary in m.get("ilhas", []):
		_labels.append([String(i["nome"]), _v2(i["c"]), "ilha"])
	for k: Dictionary in m.get("marcos", []):
		_labels.append([String(k["nome"]), _v2(k["c"]), "marco"])
	for r: Dictionary in m.get("rodovias", []):
		if String(r.get("id", "")) != "":
			_labels.append([String(r["id"]), _v2(r["c"]), "rodovia"])


static func _v2(a: Array) -> Vector2:
	return Vector2(float(a[0]), float(a[1]))


# ------------------------------------------------------------------ abrir e fechar

func open() -> void:
	visible = true
	position = Vector2.ZERO
	size = get_viewport_rect().size
	var p: Vector3 = game.player.global_position
	center = Vector2(p.x, p.z)
	zoom = 0.08
	get_tree().paused = true
	queue_redraw()


func close() -> void:
	visible = false
	get_tree().paused = false


func _input(ev: InputEvent) -> void:
	if not visible:
		return
	if ev.is_action_pressed("mapa") or ev.is_action_pressed("pausar") \
			or ev is InputEventJoypadButton and ev.pressed and (ev as InputEventJoypadButton).button_index == JOY_BUTTON_B:
		close()
		get_viewport().set_input_as_handled()
	elif ev is InputEventJoypadButton and ev.pressed and (ev as InputEventJoypadButton).button_index == JOY_BUTTON_A:
		# controle: marca (ou tira) o destino na mira do centro
		_toggle_waypoint(size * 0.5)
		get_viewport().set_input_as_handled()
	elif ev is InputEventJoypadButton and ev.pressed and (ev as InputEventJoypadButton).button_index == JOY_BUTTON_RIGHT_STICK:
		var p: Vector3 = game.player.global_position
		center = Vector2(p.x, p.z)
		queue_redraw()
		get_viewport().set_input_as_handled()


## Controle: analógico esquerdo anda pelo mapa, gatilhos dão zoom (R2 aproxima, L2 afasta).
func _process(delta: float) -> void:
	if not visible or not Pad.active:
		return
	var ls := Pad.stick(false)
	var d := Pad.dev()
	var z := 0.0
	if d >= 0:
		z = Input.get_joy_axis(d, JOY_AXIS_TRIGGER_RIGHT) - Input.get_joy_axis(d, JOY_AXIS_TRIGGER_LEFT)
	if ls == Vector2.ZERO and absf(z) < 0.1:
		return
	center += ls * 700.0 * delta / maxf(zoom, MIN_ZOOM)
	if absf(z) >= 0.1:
		zoom = clampf(zoom * pow(2.2, z * delta), MIN_ZOOM, MAX_ZOOM)
	_hover = costa.place_name(Vector3(center.x, 0, center.y))
	queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_SIZE_CHANGED and visible:
		size = get_viewport_rect().size
		queue_redraw()


func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_RIGHT:
		var rb := ev as InputEventMouseButton
		if rb.pressed:
			_rpress = rb.position
		elif _rpress != Vector2.INF and rb.position.distance_to(_rpress) < 6.0:
			_toggle_waypoint(rb.position)
			_rpress = Vector2.INF
	if ev is InputEventMouseButton and ev.pressed:
		var mb := ev as InputEventMouseButton
		var k := 1.0
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			k = 1.25
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			k = 0.8
		if k != 1.0:
			# o ponto embaixo do mouse fica parado
			var before := _to_world(mb.position)
			zoom = clampf(zoom * k, MIN_ZOOM, MAX_ZOOM)
			center += before - _to_world(mb.position)
			queue_redraw()
	elif ev is InputEventMouseMotion:
		var mm := ev as InputEventMouseMotion
		if mm.button_mask & (MOUSE_BUTTON_MASK_LEFT | MOUSE_BUTTON_MASK_RIGHT):
			center -= mm.relative / zoom
		var w := _to_world(mm.position)
		_hover = costa.place_name(Vector3(w.x, 0, w.y))
		queue_redraw()


func _to_screen(w: Vector2) -> Vector2:
	return size * 0.5 + (w - center) * zoom


func _to_world(s: Vector2) -> Vector2:
	return center + (s - size * 0.5) / zoom


# ------------------------------------------------------------------ desenho

func _draw() -> void:
	var d := costa.data
	draw_rect(Rect2(Vector2.ZERO, size), SEA)
	var x0 := _to_screen(Vector2(d.x0, d.z0))
	draw_texture_rect(tex, Rect2(x0, Vector2(d.w, d.h) * d.res * zoom), false)
	if zoom >= DETAIL_ZOOM:
		var a := _to_world(Vector2.ZERO)
		var b := _to_world(size)
		var c0 := CostaVerde.cell_of(Vector3(a.x, 0, a.y))
		var c1 := CostaVerde.cell_of(Vector3(b.x, 0, b.y))
		if (c1.x - c0.x + 1) * (c1.y - c0.y + 1) <= 120:
			draw_set_transform(size * 0.5 - center * zoom, 0.0, Vector2(zoom, zoom))
			for cz in range(c0.y, c1.y + 1):
				for cx in range(c0.x, c1.x + 1):
					var mesh := cell_mesh(costa, Vector2i(cx, cz))
					if mesh:
						draw_mesh(mesh, null)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	_draw_labels()
	_draw_waypoint()
	_draw_player()
	if Pad.active:
		_draw_pad_cross()
	# barra de baixo
	draw_rect(Rect2(0, size.y - 46, size.x, 46), Color(0.03, 0.04, 0.05, 0.8))
	var hint := "Arraste para mover  ·  Roda do mouse aproxima  ·  Botão direito marca o destino  ·  M ou Esc fecha"
	if Pad.active:
		hint = "Analógico move  ·  %s aproxima, %s afasta  ·  %s marca o destino  ·  %s volta para você  ·  %s fecha" % [
			Pad.label("rt"), Pad.label("lt"), Pad.label("a"), Pad.label("rs"), Pad.label("b")]
	draw_string(f_body, Vector2(28, size.y - 17), hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color(0.85, 0.86, 0.86))
	if _hover != "":
		draw_string(f_title, Vector2(size.x - 28, size.y - 15), _hover, HORIZONTAL_ALIGNMENT_RIGHT, size.x * 0.5, 22, Color(1, 1, 1))
	draw_string(f_title, Vector2(28, 52), "ESTADO DE COSTA VERDE", HORIZONTAL_ALIGNMENT_LEFT, -1, 34, Color(1, 1, 1))
	_draw_scale()


func _draw_labels() -> void:
	var view := Rect2(Vector2(-200, -40), size + Vector2(400, 80))
	for l: Array in _labels:
		var kind: String = l[2]
		var size_px := 0
		var col := Color(1, 1, 1)
		match kind:
			"cidade":
				size_px = int(clampf(26.0 + zoom * 60.0, 26.0, 46.0))
			"vila":
				size_px = 15 if zoom > 0.03 else 0
				col = Color(0.95, 0.93, 0.86)
			"bairro":
				size_px = 15 if zoom > 0.14 else 0
				col = Color(0.92, 0.92, 0.9)
			"agua":
				size_px = 15 if zoom > 0.03 else 0
				col = Color(0.62, 0.84, 1.0)
			"ilha":
				size_px = 14 if zoom > 0.025 else 0
				col = Color(0.9, 0.95, 0.85)
			"marco":
				size_px = 13 if zoom > 0.09 else 0
				col = Color(1.0, 0.86, 0.6)
			"rodovia":
				size_px = 13 if zoom > 0.04 else 0
		if size_px == 0:
			continue
		var sp := _to_screen(l[1])
		if not view.has_point(sp):
			continue
		var font := f_title if kind in ["cidade", "rodovia"] else f_body
		var text: String = (l[0] as String).to_upper() if kind == "cidade" else l[0]
		var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x
		var at := sp - Vector2(w * 0.5, -size_px * 0.35)
		if kind == "rodovia":
			draw_rect(Rect2(at - Vector2(5, size_px * 0.95), Vector2(w + 10, size_px * 1.3)), Color("1d6b3a"))
			draw_rect(Rect2(at - Vector2(5, size_px * 0.95), Vector2(w + 10, size_px * 1.3)), Color(1, 1, 1, 0.9), false, 1.5)
		elif kind == "marco":
			draw_circle(sp, 3.5, col)
			at.y -= 10
		draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, 5, Color(0, 0, 0, 0.6))
		draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px, col)


## Botão direito sem arrastar: marca o destino do GPS ali (ou tira, se clicar perto dele).
func _toggle_waypoint(sp: Vector2) -> void:
	var hud: Node = game.get("hud")
	if hud == null or not hud.has_method("set_waypoint"):
		return
	var cur: Vector3 = hud.get("waypoint")
	if cur != Vector3.INF and _to_screen(Vector2(cur.x, cur.z)).distance_to(sp) < 14.0:
		hud.call("set_waypoint", Vector3.INF)
	else:
		var w := _to_world(sp)
		hud.call("set_waypoint", Vector3(w.x, 0.0, w.y))
	queue_redraw()


func _draw_pad_cross() -> void:
	var c := size * 0.5
	var col := Color(1, 1, 1, 0.85)
	for d: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		draw_line(c + d * 6.0, c + d * 18.0, Color(0, 0, 0, 0.5), 4.0, true)
		draw_line(c + d * 6.0, c + d * 18.0, col, 2.0, true)


func _draw_waypoint() -> void:
	var hud: Node = game.get("hud")
	if hud == null:
		return
	var wp: Vector3 = hud.get("waypoint")
	if wp == Vector3.INF:
		return
	var sp := _to_screen(Vector2(wp.x, wp.z))
	var col := Color("ff5d8f")
	draw_colored_polygon(PackedVector2Array([sp, sp + Vector2(-9, -16), sp + Vector2(9, -16)]), col)
	draw_circle(sp + Vector2(0, -20), 11.0, col)
	draw_circle(sp + Vector2(0, -20), 4.0, Color.WHITE)


func _draw_player() -> void:
	var p: Vector3 = game.player.global_position
	var sp := _to_screen(Vector2(p.x, p.z))
	var cam: CameraRig = game.camera
	var f := cam.forward_flat()
	var ang := atan2(f.z, f.x)
	var pts := PackedVector2Array([Vector2(13, 0), Vector2(-8, 8), Vector2(-4, 0), Vector2(-8, -8)])
	for i in pts.size():
		pts[i] = sp + pts[i].rotated(ang)
	draw_circle(sp, 15.0, Color(1, 0.42, 0.29, 0.25))
	draw_colored_polygon(pts, Color("ff6b4a"))
	draw_polyline(pts + PackedVector2Array([pts[0]]), Color(1, 1, 1), 2.0)


func _draw_scale() -> void:
	var m := 1000.0
	for cand: float in [100.0, 250.0, 500.0, 1000.0, 2000.0, 5000.0, 10000.0]:
		if cand * zoom >= 80.0:
			m = cand
			break
	var px := m * zoom
	var at := Vector2(size.x - 28 - px, 60)
	draw_line(at, at + Vector2(px, 0), Color(1, 1, 1), 3.0)
	var txt := ("%d km" % int(m / 1000.0)) if m >= 1000.0 else ("%d m" % int(m))
	draw_string(f_body, at + Vector2(0, -8), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(1, 1, 1))


# ------------------------------------------------------------------ células (ruas e prédios em 2D)

static func cell_mesh(cv: CostaVerde, k: Vector2i) -> ArrayMesh:
	## Malha 2D (metros x, z) com as vias e os prédios gerados da célula; feita uma vez e guardada.
	if _cell_meshes.has(k):
		return _cell_meshes[k]
	var verts := PackedVector2Array()
	var cols := PackedColorArray()
	for rd: Dictionary in cv.data.roads_in_cell(k.x, k.y):
		var pts: PackedVector3Array = rd["pts"]
		var fl: PackedByteArray = rd["flags"]
		var hw: float = rd["hw"]
		var col: Color = ROAD_COL[int(rd["cls"]) % ROAD_COL.size()]
		for i in pts.size() - 1:
			if (fl[i] & fl[i + 1] & WorldData.V_TUNNEL) != 0:
				continue
			var a := Vector2(pts[i].x, pts[i].z)
			var b := Vector2(pts[i + 1].x, pts[i + 1].z)
			var t := (b - a).normalized()
			var n := Vector2(-t.y, t.x) * hw
			# estica um pouco nas pontas para não abrir fresta nas curvas
			a -= t * hw * 0.5
			b += t * hw * 0.5
			verts.append_array([a - n, a + n, b + n, a - n, b + n, b - n])
			for q in 6:
				cols.append(col)
	for bd: Dictionary in cv.data.buildings_in_cell(k.x, k.y):
		var c := Vector2(float(bd["x"]), float(bd["z"]))
		if CostaVerde.cell_of(Vector3(c.x, 0, c.y)) != k:
			continue
		var rot: float = bd["rot"]
		# Basis(UP, rot): X local vai para (cos, -sin) e Z local para (sin, cos) no plano x,z
		var ux := Vector2(cos(rot), -sin(rot)) * float(bd["w"]) * 0.5
		var uz := Vector2(sin(rot), cos(rot)) * float(bd["d"]) * 0.5
		var p0 := c - ux - uz
		var p1 := c + ux - uz
		var p2 := c + ux + uz
		var p3 := c - ux + uz
		verts.append_array([p0, p1, p2, p0, p2, p3])
		var shade := BUILDING_COL.lightened(clampf(float(bd["floors"]) * 0.025, 0.0, 0.35))
		for q in 6:
			cols.append(shade)
	var mesh: ArrayMesh = null
	if not verts.is_empty():
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = verts
		arr[Mesh.ARRAY_COLOR] = cols
		mesh = ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	_cell_meshes[k] = mesh
	if _cell_meshes.size() > 600:
		_cell_meshes.erase(_cell_meshes.keys()[0])
	return mesh


static func draw_world(ci: CanvasItem, cv: CostaVerde, origin: Vector2, center: Vector3) -> void:
	## Para o minimapa (que já desenha em metros, relativo a "origin"): fundo do mapa do estado e
	## as ruas e prédios das células em volta de "center". Ainda não ligado no hud.gd.
	if cv == null or not cv.ready_ok:
		return
	var d := cv.data
	ci.draw_texture_rect(cv.map_texture(), Rect2(Vector2(d.x0, d.z0) - origin, Vector2(d.w, d.h) * d.res), false)
	var c0 := CostaVerde.cell_of(center)
	for dz in range(-1, 2):
		for dx in range(-1, 2):
			var mesh := cell_mesh(cv, c0 + Vector2i(dx, dz))
			if mesh:
				ci.draw_mesh(mesh, null, Transform2D(0.0, -origin))
