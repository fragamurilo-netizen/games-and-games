class_name BodyScope
extends Node3D
## Raio X da luta 3D, só para quem trabalha no jogo: esqueleto, juntas, cápsulas de colisão, contato, caminho das mãos e
## dos pés e o estado da animação, por cima da luta de verdade. Abre com `-- --raio-x` no jogo ou no fight_strip.
##
## Junta verde está folgada, amarela perto do limite e vermelha além dele, com as mesmas contas de `biomech_3d.gd` e da
## sonda `biomecanica_probe.gd`. Cápsula vermelha entrou na do outro. Bola branca é o golpe que encostou.

const LooseBody := preload("res://scripts/ui/fight2d/loose_body_3d.gd")
const Steady := preload("res://scripts/ui/fight2d/steady_3d.gd")
const Solid := preload("res://scripts/ui/fight2d/solid_bodies_3d.gd")
const HIP := LooseBody.HIP
const NECK := LooseBody.NECK
const HEAD := LooseBody.HEAD
const SH := LooseBody.SH
const EL := LooseBody.EL
const WR := LooseBody.WR
const HP := LooseBody.HP
const KN := LooseBody.KN
const AN := LooseBody.AN
const TO := LooseBody.TO
const TRAIL := 26
const SKIN: Array[Color] = [Color("#FF8A6B"), Color("#6BB7FF")]
const LOOSE := Color("#4BE08A")
const TIGHT := Color("#FFD24B")
const OVER := Color("#FF3B3B")
## Ponta que deixa rastro: as duas mãos e os dois pés.
const TIPS: Array[int] = [WR, WR + 1, AN, AN + 1]

var _view: FightView3D
var _mesh := ImmediateMesh.new()
var _paths: Array = [[[], [], [], []], [[], [], [], []]]
var _hits: Array = []
var _signs: Array[Label3D] = []
var _last_act: Dictionary = {}


static func wanted() -> bool:
	return "--raio-x" in OS.get_cmdline_user_args()


func setup(view: FightView3D) -> void:
	_view = view
	var body := MeshInstance3D.new()
	body.mesh = _mesh
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.extra_cull_margin = 200.0
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.vertex_color_use_as_albedo = true
	paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	paint.no_depth_test = true
	paint.render_priority = 100
	body.material_override = paint
	add_child(body)
	for i in 2:
		var sign_ := Label3D.new()
		sign_.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		sign_.no_depth_test = true
		sign_.fixed_size = true
		sign_.pixel_size = 0.0011
		sign_.font_size = 19
		sign_.outline_size = 7
		sign_.modulate = SKIN[i]
		sign_.render_priority = 101
		add_child(sign_)
		_signs.append(sign_)


func frame(dt: float) -> void:
	_mesh.clear_surfaces()
	var bodies: Array = [PackedVector3Array(), PackedVector3Array()]
	var size := [1.0, 1.0]
	for i in 2:
		var fig: Dictionary = _view._figs[i]
		_signs[i].visible = bool(fig.root.visible) and fig.has("joints")
		if _signs[i].visible:
			bodies[i] = Steady.points(fig)
			size[i] = float(fig.joints.U)
	if (bodies[0] as PackedVector3Array).size() < 17 or (bodies[1] as PackedVector3Array).size() < 17:
		for sign_ in _signs:
			sign_.visible = false
		return
	var caps: Array = []
	for i in 2:
		var p: PackedVector3Array = bodies[i]
		var line := p[HIP].direction_to(p[NECK])
		caps.append(Solid._full(p, size[i], p[SH].direction_to(p[SH + 1]).cross(line) * -1.0, [line, line]))
	_mesh.surface_begin(Mesh.PRIMITIVE_LINES)
	var deep := _capsules(caps, size)
	for i in 2:
		_skeleton(i, bodies[i], size[i])
		_trail(i, bodies[i])
	_contacts(bodies, size, dt)
	_mesh.surface_end()
	# Cada letreiro cresce para fora da dupla, do lado em que o atleta aparece na tela.
	var right := _view._cam.global_basis.x
	var first := ((bodies[0] as PackedVector3Array)[HEAD] - (bodies[1] as PackedVector3Array)[HEAD]).dot(right) < 0.0
	for i in 2:
		var left := first == (i == 0)
		_signs[i].horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if left else HORIZONTAL_ALIGNMENT_LEFT
		_signs[i].offset.x = -46.0 if left else 46.0
		_signs[i].position = (bodies[i] as PackedVector3Array)[HEAD] + Vector3.UP * 1.35 * size[i]
		_signs[i].text = _state(i, bodies[i], deep)


func _line(a: Vector3, b: Vector3, c: Color) -> void:
	_mesh.surface_set_color(c)
	_mesh.surface_add_vertex(a)
	_mesh.surface_set_color(c)
	_mesh.surface_add_vertex(b)


func _ring(at: Vector3, axis: Vector3, r: float, c: Color, parts := 10) -> void:
	var x := axis.cross(Vector3.UP if absf(axis.y) < 0.9 else Vector3.RIGHT).normalized() * r
	var y := axis.cross(x).normalized() * r
	for n in parts:
		var a := TAU * float(n) / parts
		var b := TAU * float(n + 1) / parts
		_line(at + x * cos(a) + y * sin(a), at + x * cos(b) + y * sin(b), c)


func _ball(at: Vector3, r: float, c: Color) -> void:
	for axis: Vector3 in [Vector3.UP, Vector3.RIGHT, Vector3.BACK]:
		_ring(at, axis, r, c, 12)


## Os volumes que impedem um corpo de entrar no outro. Devolve a maior entrada, em cabeças.
func _capsules(caps: Array, size: Array) -> float:
	var girth: Array = _view._floor._solid.girth
	var worst := 0.0
	var inside := [{}, {}]
	for a in Solid.PARTS:
		for b in Solid.PARTS:
			var ca := Solid.CAPS[a]
			var cb := Solid.CAPS[b]
			var near := Geometry3D.get_closest_points_between_segments(caps[0][ca.x], caps[0][ca.y], caps[1][cb.x], caps[1][cb.y])
			var room := lerpf(girth[0][a].x, girth[0][a].y, Solid._along(near[0], caps[0][ca.x], caps[0][ca.y])) * float(size[0]) \
				+ lerpf(girth[1][b].x, girth[1][b].y, Solid._along(near[1], caps[1][cb.x], caps[1][cb.y])) * float(size[1])
			var into := (room - near[0].distance_to(near[1])) / float(size[0])
			if into > 0.12:
				inside[0][a] = true
				inside[1][b] = true
				worst = maxf(worst, into)
	for i in 2:
		for n in Solid.PARTS:
			var c := Solid.CAPS[n]
			var from: Vector3 = caps[i][c.x]
			var to: Vector3 = caps[i][c.y]
			var tone := Color(OVER, 0.9) if inside[i].has(n) else Color(SKIN[i], 0.5)
			var axis := from.direction_to(to)
			if from.distance_to(to) < 0.01:
				continue
			_ring(from, axis, girth[i][n].x * float(size[i]), tone)
			_ring(to, axis, girth[i][n].y * float(size[i]), tone)
			_ring(from.lerp(to, 0.5), axis, (girth[i][n].x + girth[i][n].y) * 0.5 * float(size[i]), tone)
	return worst


static func _tone(v: float, near: float, most: float) -> Color:
	return LOOSE if v < near else (TIGHT if v <= most else OVER)


func _skeleton(i: int, p: PackedVector3Array, u: float) -> void:
	var white := Color(1, 1, 1, 0.95)
	for pair: Array in [[HIP, NECK], [NECK, HEAD], [SH, SH + 1], [HP, HP + 1], [SH, EL], [SH + 1, EL + 1], [EL, WR], [EL + 1, WR + 1],
			[HP, KN], [HP + 1, KN + 1], [KN, AN], [KN + 1, AN + 1], [AN, TO], [AN + 1, TO + 1]]:
		_line(p[pair[0]], p[pair[1]], white)
	var now := bends(_view._figs[i], p)
	_ball(p[HIP], 0.17 * u, _tone(maxf(now.waist, now.twist * 0.45), 16.0, 28.0))
	_ball(p[NECK], 0.13 * u, _tone(now.neck, 58.0, 80.0))
	for s in 2:
		_ball(p[EL + s], 0.11 * u, _tone(rad_to_deg((p[EL + s] - p[SH + s]).angle_to(p[WR + s] - p[EL + s])), 140.0, 152.0))
		_ball(p[KN + s], 0.13 * u, _tone(rad_to_deg((p[KN + s] - p[HP + s]).angle_to(p[AN + s] - p[KN + s])), 135.0, 155.0))
		_ball(p[AN + s], 0.09 * u, LOOSE if p[TO + s].y < 0.10 * u else TIGHT)


## Pescoço, cintura (para o lado) e torção do tronco sobre a bacia, em graus.
static func bends(fig: Dictionary, p: PackedVector3Array) -> Dictionary:
	var body: Human3D = fig.body
	var at: Basis = (fig.root as Node3D).transform.basis
	var chest := (at * (body._world[Body3D.B_CHEST] as Transform3D).basis).orthonormalized()
	var pel := (at * (body._world[Body3D.B_PELVIS] as Transform3D).basis).orthonormalized()
	var trunk := p[HIP].direction_to(p[NECK])
	var way := chest.x.slide(pel.y)
	var skull := (at * (body._world[Body3D.B_HEAD] as Transform3D).basis).orthonormalized()
	return {"neck": rad_to_deg(chest.x.angle_to(skull.x)), "waist": absf(rad_to_deg(atan2(trunk.dot(pel.z), trunk.dot(pel.y)))),
		"twist": absf(rad_to_deg(pel.x.signed_angle_to(way.normalized(), pel.y))) if way.length() > 0.2 else 0.0}


func _trail(i: int, p: PackedVector3Array) -> void:
	for n in TIPS.size():
		var path: Array = _paths[i][n]
		if not path.is_empty() and (path[-1] as Vector3).distance_to(p[TIPS[n]]) > 4.0:
			path.clear()
		path.append(p[TIPS[n]])
		if path.size() > TRAIL:
			path.pop_front()
		for k in range(1, path.size()):
			_line(path[k - 1], path[k], Color(SKIN[i], float(k) / path.size() * 0.9))


## O golpe certo marca onde o punho ou o pé estava ao tocar no outro.
func _contacts(bodies: Array, size: Array, dt: float) -> void:
	var act: Dictionary = _view.brain._act
	if bool(act.get("hit", false)) and not is_same(act, _last_act):
		_last_act = act
		var side := int(act.get("side", -1))
		if side in [0, 1]:
			var p: PackedVector3Array = bodies[side]
			var q: PackedVector3Array = bodies[1 - side]
			var best := p[WR]
			var least := INF
			for n: int in [WR, WR + 1, EL, EL + 1, KN, KN + 1, AN, AN + 1]:
				for m: int in [HEAD, NECK, HIP, KN, KN + 1]:
					if p[n].distance_to(q[m]) < least:
						least = p[n].distance_to(q[m])
						best = p[n]
			_hits.append([best, 0.7, float(size[side])])
	for hit: Array in _hits:
		hit[1] = float(hit[1]) - dt
		_ball(hit[0], (0.16 + 0.35 * (0.7 - float(hit[1]))) * float(hit[2]), Color(1, 1, 1, clampf(float(hit[1]) * 2.0, 0.0, 1.0)))
	_hits = _hits.filter(func(h: Array) -> bool: return float(h[1]) > 0.0)


func _state(i: int, p: PackedVector3Array, deep: float) -> String:
	var st: FightStage2D = _view.brain
	var act: Dictionary = st._act
	var b: Dictionary = act.get("b", {})
	var kind := String(act.get("type", ""))
	var doing := "livre"
	if kind != "":
		doing = "%s %s %d%%" % [kind if int(act.get("side", -1)) == i else "(%s)" % kind, String(b.get("k", b.get("gk", ""))), roundi(float(act.get("p", 0.0)) * 100.0)]
	var place := String(st.st.get("pos", ""))
	if place == "chao":
		place += "/" + String(st.st.get("g", "")) + (" cima" if int(st.st.get("top", -1)) == i else " baixo")
	var layers: Array[String] = []
	if float(_view._tie.weight) > 0.01:
		layers.append("pegada %.1f" % _view._tie.weight)
	if float(_view._floor.weight) > 0.01:
		layers.append("lona %.1f" % _view._floor.weight)
	if _view._loose[i] != null:
		layers.append("corpo solto")
	if _view._rising[i] != null:
		layers.append("levantada")
	var now := bends(_view._figs[i], p)
	return "%s · %s\n%s\npescoço %d  cintura %d  torção %d%s" % [place, doing, ", ".join(layers) if not layers.is_empty() else "guarda gravada", roundi(now.neck), roundi(now.waist), roundi(now.twist),
		"\nentrou %.2f" % deep if deep > 0.12 else ""]
