class_name RingEntry3D
extends RefCounted
## A chegada ao ringue na vista 3D (4.36): põe o atleta, a equipe e a câmera em cada trecho do `RingEntry`, abre as
## cordas do meio no ringue e o portão na jaula e sobe a luz do ringue quando ele entra.

const Gait := preload("res://scripts/ui/fight2d/gait_3d.gd")
const Capture := preload("res://scripts/ui/fight2d/capture_layer.gd")
## Até onde a porta da jaula abre, em graus: encosta na passarela, fora do caminho de quem sobe.
const AJAR := 108.0

var view: FightView3D
var site := {}
## Metades das duas cordas do meio do lado do corredor: [[peça, peça], altura de repouso, altura aberta].
var _halves: Array = []
var _half_len := 1.0
var _side := 1.0
## O portão da jaula, do lado do corredor: o painel fechado, a raiz e a folha do aberto. A porta gira para a passarela.
var _gate: Array = []
var _door: Node3D
var _leaf: Node3D
var _open := 0.0
var _cut := -2
var _star := Vector3.ZERO


func setup(host: FightView3D) -> void:
	view = host
	site = RingEntry.site(host._oct * cos(PI / 8.0), host._bowl.walkway, host._bowl.ground)
	var toward := Vector3(-float(site.barrier), 0, 0)
	var best: Array = []
	for fs: Array in host._fence:
		var parts: Array = fs[0]
		if parts.is_empty() or (fs[1] as Vector3).distance_to(toward) > 0.6:
			continue
		best = fs
		break
	if best.is_empty():
		return
	var parts: Array = best[0]
	if host.brain.ring:
		if parts.size() < 4 or not (parts[1] as MeshInstance3D).mesh is CylinderMesh:
			return
		_side = ((parts[1] as MeshInstance3D).mesh as CylinderMesh).height
		_half_len = _side * 0.5
		for j: int in [1, 2]:
			var whole: MeshInstance3D = parts[j]
			var pair: Array = []
			for n in 2:
				var cable := CylinderMesh.new()
				cable.top_radius = (whole.mesh as CylinderMesh).top_radius
				cable.bottom_radius = cable.top_radius
				cable.height = _half_len
				cable.radial_segments = 8
				var half := MeshInstance3D.new()
				half.mesh = cable
				half.material_override = whole.material_override
				whole.get_parent().add_child(half)
				pair.append(half)
			_halves.append([pair, whole.position.y, RingEntry.ROPE_LOW if j == 1 else RingEntry.ROPE_HIGH])
			parts[j] = pair[0]
			parts.append(pair[1])
			whole.queue_free()
		gap(0.0)
	elif not host._gateway.is_empty():
		_gate = host._gateway.wall


## Abre (1) ou fecha (0) a passagem: as duas cordas do meio se afastam em V, o portão da jaula gira para fora.
func gap(open: float) -> void:
	_open = open
	if not _gate.is_empty():
		if _door == null and open > 0.02:
			var g := view._gateway
			var made: Array = g.trim.doorway(view, g.wall, g.foot, float(g.width), bool(g.detailed))
			_door = made[0]
			_leaf = made[1]
		if _door != null:
			_leaf.rotation.y = -deg_to_rad(AJAR) * smoothstep(0.0, 1.0, open)
			_swap()
	var x := -float(site.barrier)
	for row: Array in _halves:
		var y0 := float(row[1])
		var mid := Vector3(x, lerpf(y0, float(row[2]), open), 0)
		for n in 2:
			var end := Vector3(x, y0, (-0.5 if n == 0 else 0.5) * _side)
			var along := mid - end
			var up := along.normalized()
			var side := up.cross(Vector3.RIGHT).normalized()
			var b := Basis(side, up * (along.length() / _half_len), side.cross(up).normalized())
			(row[0][n] as MeshInstance3D).transform = Transform3D(b, (end + mid) * 0.5)


## Depois do teste de visibilidade da grade: com o portão aberto o painel fechado não volta.
func after_fence() -> void:
	if _door != null:
		_swap()


func _swap() -> void:
	var ajar := _open > 0.02
	# O teste da grade já disse se este lado está na frente da lente.
	_door.visible = ajar and not view.gate_hidden
	if ajar:
		for m: Node3D in _gate:
			m.visible = false
	for m: Node3D in view._gateway.foot:
		m.visible = not ajar


## Monta o quadro da chegada: quem entra, quem já espera no canto, a equipe e a luz.
func stage(data: Dictionary, who: int, at: float) -> void:
	var brain := view.brain
	var fig: Dictionary = view._figs[who]
	var r: Rig2D = fig.rig
	var keep := [r.pose, r.dir, r.px, r.plant]
	r.pose = brain._relaxed(r)
	r.dir = 1.0
	r.px = 0.0
	r.plant = false
	var u := float(r.joints(0.0, 0.0, 1.0).U)
	var pace := view._pace(data)
	var stop_x := view._aisle.track(Walkout.WALK_S, pace, String(data.ent))
	var scene := RingEntry.solve(r, u, String(data.ent), brain.ring, who, at, site, stop_x, pace)
	fig.root.transform = scene.root
	fig.root.visible = true
	view._pose_fighter(fig, 0.0, {"walk": scene.walk, "acts": {"na": 0.0, "fa": 0.0}})
	r.pose = keep[0]
	r.dir = keep[1]
	r.px = keep[2]
	r.plant = keep[3]
	var inside := float(scene.inside)
	_star = (scene.root as Transform3D) * ((scene.walk.hip as Vector3) + Vector3(0, 1.9 * u, 0))
	gap(RingEntry.opening(at, brain.ring))
	# Quem entrou primeiro espera no canto dele, solto, olhando o outro chegar.
	var other: Dictionary = view._figs[1 - who]
	other.root.visible = who == int(brain._wk.order[1])
	if other.root.visible:
		# Fica como terminou a chegada dele: mesma pose de pé, no canto, respirando. A pose de luta puxava o corpo
		# para a posição do palco e ele ficava torto, apoiado no ar.
		var o: Rig2D = other.rig
		var od: Dictionary = brain._wk.cast[1 - who]
		var was := [o.pose, o.dir, o.px, o.plant]
		o.pose = brain._relaxed(o)
		o.dir = 1.0
		o.px = 0.0
		o.plant = false
		var uo := float(o.joints(0.0, 0.0, 1.0).U)
		var pace_o := view._pace(od)
		var rest := RingEntry.solve(o, uo, String(od.ent), brain.ring, 1 - who, RingEntry.total(brain.ring) + at, site,
			view._aisle.track(Walkout.WALK_S, pace_o, String(od.ent)), pace_o)
		other.root.transform = rest.root
		view._pose_fighter(other, 0.0, {"walk": rest.walk, "acts": {"na": 0.0, "fa": 0.0}})
		o.pose = was[0]
		o.dir = was[1]
		o.px = was[2]
		o.plant = was[3]
	_crew(data, at, inside, stop_x)
	_light(at, inside, bool(data.champ))


## Onde cada um da equipe fica depois que ele sobe, em volta do pé da escada: [x, z, para onde vira (graus)].
const POSTS := {"coach": [-2.6, -4.4, -18.0], "aide": [-6.4, -5.8, -30.0], "security": [1.6, -6.6, -120.0]}


## A equipe para com ele no corredor, incentiva o aquecimento e vai para o posto dela quando ele sobe: o técnico e o
## auxiliar ao lado da escada, o segurança de olho no público. No boxe o auxiliar sobe e segura as cordas.
func _crew(data: Dictionary, at: float, inside: float, stop_x: float) -> void:
	var brain := view.brain
	var m := RingEntry.marks(brain.ring)
	var foot := -float(site.foot)
	var ground := float(site.ground)
	for g: Dictionary in data.crew:
		var role := String(g.get("role", ""))
		var rig: Rig2D = g.rig
		var fig: Dictionary = view._guest(rig, -2.0, true)
		var keep := [rig.pose, rig.dir, rig.px, rig.plant]
		rig.pose = brain._relaxed(rig)
		rig.dir = 1.0
		rig.px = 0.0
		rig.plant = false
		var u := float(rig.joints(0.0, 0.0, 1.0).U)
		var spot: Array = FightView3D.CREW.get(role, [0.0, 0.0])
		var from := Transform3D(Basis.IDENTITY, Vector3(stop_x + float(spot[0]), ground, float(spot[1])))
		var post: Array = POSTS.get(role, [-2.6, -4.4, 0.0])
		var to := Transform3D(Basis(Vector3.UP, deg_to_rad(float(post[2]))), Vector3(foot + float(post[0]), ground, float(post[1])))
		var root := from
		var walk := {}
		if role == "aide" and brain.ring and at > float(m[0]):
			# Na plataforma, de lado para a passagem: uma mão ergue a corda de cima e o pé pisa a de baixo.
			var on := smoothstep(float(m[0]) + RingEntry.CLIMB * 0.35, float(m[1]), at) * (1.0 - smoothstep(float(m[2]) + 0.5, float(m[2]) + 1.4, at))
			root = Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(-float(site.barrier) - 1.55, 0.03, 3.3))
			walk = Cena3D.stand(rig, u, at, 1)
			_hold_ropes(walk, u, on)
		else:
			var go := _move(rig, u, role, from, to, at, RingEntry.WARM + {"coach": 0.5, "aide": 0.9, "security": -0.6}.get(role, 0.5))
			root = go[0]
			walk = go[1]
		# Todos acompanham o atleta com o olhar, cada um do seu jeito; o segurança olha mais para o público.
		var to_star := (root.affine_inverse() * _star)
		var gaze := Vector3(to_star.x, clampf(to_star.y - 6.5, -2.0, 6.0) * 0.25, to_star.z).normalized()
		var own := 0.35 if role != "security" else 0.25 + 0.75 * smoothstep(-0.2, 0.5, sin(at * 0.9))
		# Quando ele passa para trás, o pescoço desiste aos poucos.
		walk.look = Cena3D._turn(gaze, walk.look, lerpf(1.0, own, smoothstep(-0.45, 0.0, gaze.x)))
		if role == "coach":
			_cheer(walk, at, inside, _star.distance_to(root.origin) < 16.0)
		elif role == "aide" and not brain.ring:
			_clap(walk, at + 0.4, Walkout._gesture(fposmod(at + 2.0, 8.6), 0.2, 0.7, 2.4, 3.0))
		fig.root.transform = root
		view._pose_fighter(fig, 0.0, {"walk": walk, "acts": {"na": 0.0, "fa": 0.0}})
		rig.pose = keep[0]
		rig.dir = keep[1]
		rig.px = keep[2]
		rig.plant = keep[3]


## Espera em `from`, anda até `to` a partir de `start` e fica lá: [raiz, pose].
static func _move(rig: Rig2D, u: float, role: String, from: Transform3D, to: Transform3D, at: float, start: float) -> Array:
	var pick := int(Gait.WAIT.get(role, 0))
	var way := to.origin - from.origin
	var far := Vector2(way.x, way.z).length()
	var pace := Gait.pace(rig, u, role)
	var last := far / pace
	var t := at - start
	var here := func(k: float) -> Transform3D: return Transform3D(Basis(Vector3.UP, atan2(-way.z, way.x)), from.origin + way * k)
	var stop := func(moved: float) -> Dictionary: return Gait.solve(rig, u, role, moved, 0.0, 0.0, 0.0, 0.0, 0.0)
	const TURN := 0.55
	if t <= -TURN:
		return [from, Cena3D.stand(rig, u, at, pick)]
	var me := str(rig.get_instance_id())
	if t < 0.0:
		# Vira para o caminho com os pés, sem girar em cima deles. A raiz gira junto: trocada de uma vez, o tronco e os braços
		# davam um tranco.
		var k := 1.0 + t / TURN
		var ahead: Transform3D = here.call(0.0)
		var root := _turning(from, ahead, k)
		return [root, Cena3D.step(Cena3D.rebase(Cena3D.stand(rig, u, at, pick), from, root), Cena3D.rebase(stop.call(0.0), ahead, root), k, u, me + "vira")]
	if t < last:
		return [here.call(t / last), stop.call(pace * t)]
	var there: Transform3D = here.call(1.0)
	var k := (t - last) / TURN
	var rest := Cena3D.stand(rig, u, at, pick)
	if k >= 1.0:
		return [to, rest]
	var root := _turning(there, to, k)
	return [root, Cena3D.step(Cena3D.rebase(stop.call(far), there, root), Cena3D.rebase(rest, to, root), k, u, me + "posto")]


static func _turning(a: Transform3D, b: Transform3D, k: float) -> Transform3D:
	var soft := smoothstep(0.0, 1.0, k)
	return Transform3D(Basis(a.basis.get_rotation_quaternion().slerp(b.basis.get_rotation_quaternion(), soft)), a.origin.lerp(b.origin, soft))


## O auxiliar abre a passagem: o braço de perto sobe com a terceira corda e o corpo pesa sobre a segunda.
static func _hold_ropes(walk: Dictionary, u: float, on: float) -> void:
	if on <= 0.0:
		return
	var up := (walk.na as Array)
	up[0] = (up[0] as Vector3).lerp(Vector3(0.55, 0.42, 0.30), on).normalized()
	up[1] = (up[1] as Vector3).lerp(Vector3(0.80, 0.55, -0.10), on).normalized()
	var down := (walk.fa as Array)
	down[0] = (down[0] as Vector3).lerp(Vector3(0.50, -0.80, -0.20), on).normalized()
	down[1] = (down[1] as Vector3).lerp(Vector3(0.90, -0.42, 0.05), on).normalized()
	walk.spine = ((walk.spine as Vector3) + Vector3(0.22 * on, 0, 0)).normalized()
	walk.hip = (walk.hip as Vector3) - Vector3(0, 0.22 * u * on, 0)


## O técnico não para quieto: bate palma, aponta o que quer e grita com a mão na boca, com pausas no meio.
static func _cheer(walk: Dictionary, at: float, inside: float, near_him: bool) -> void:
	var t := fposmod(at, 9.4)
	_clap(walk, at, Walkout._gesture(t, 0.5, 0.9, 2.5, 3.0))
	var point := Walkout._gesture(t, 3.7, 4.1, 5.2, 5.7) * (1.0 if near_him or inside > 0.5 else 0.6)
	if point > 0.0:
		var arm: Array = walk.na
		var jab := sin(at * 7.0) * 0.10
		arm[0] = Cena3D._turn(arm[0], Vector3(0.80, -0.18 + jab, 0.30), point)
		arm[1] = Cena3D._turn(arm[1], Vector3(0.95, 0.18 + jab * 1.6, 0.05), point)
	var shout := Walkout._gesture(t, 6.4, 6.8, 8.0, 8.5)
	if shout > 0.0:
		for key: String in ["na", "fa"]:
			var flank := 1.0 if key == "na" else -1.0
			var arm: Array = walk[key]
			arm[0] = Cena3D._turn(arm[0], Vector3(0.55, -0.40, flank * 0.62), shout)
			arm[1] = Cena3D._turn(arm[1], Vector3(0.42, 0.86, -flank * 0.55), shout)
		walk.spine = ((walk.spine as Vector3) + Vector3(0.10 * shout, 0, 0)).normalized()


static func _clap(walk: Dictionary, at: float, w: float) -> void:
	if w <= 0.0:
		return
	# A batida é rápida na ida e solta na volta.
	var beat := pow(0.5 + 0.5 * sin(at * 11.0), 1.6)
	for near: bool in [true, false]:
		var flank := 1.0 if near else -1.0
		var arm: Array = walk["na" if near else "fa"]
		arm[0] = Cena3D._turn(arm[0], Vector3(0.46, -0.78, flank * (0.34 + 0.10 * beat)), w)
		arm[1] = Cena3D._turn(arm[1], Vector3(0.74, 0.46, -flank * (0.34 - 0.34 * beat)), w)


## O canhão de luz segue o atleta e o ringue acende quando ele passa pelas cordas.
func _light(at: float, inside: float, champion: bool) -> void:
	var aisle := view._aisle
	var local := _star - Vector3(0, aisle.ground, 0)
	# Na escada a câmera está atrás dele: o canhão vem de trás também. Lá dentro, de frente.
	var front := 1.0 if at < RingEntry.WARM + 0.35 else smoothstep(RingEntry.marks(view.brain.ring)[1] - 0.3, RingEntry.marks(view.brain.ring)[1] + 0.1, at)
	var lamp := local + Vector3(lerpf(-8.0, 9.0, front), 15.0, 6.0)
	aisle._spot.transform = Transform3D(Basis.looking_at(local - lamp), lamp)
	aisle._spot.light_energy = 9.0
	aisle._back.position = local + Vector3(lerpf(4.0, -4.0, front), 3.0, -1.6)
	aisle._fill.position = local + Vector3(lerpf(-5.0, 6.2, front), 4.0, 2.7)
	aisle._fans.set_shader_parameter("star", Vector4(_star.x, 0, 0, 9.5))
	var low := 0.16 if not view._adv or view._quality.level > FightView3D.FightQuality.PERFORMANCE else 0.6
	# O ringue acende aos poucos enquanto ele sobe: a casa vê para onde ele vai antes de ele chegar.
	var marks := RingEntry.marks(view.brain.ring)
	var rise := smoothstep(float(marks[0]), float(marks[1]), at) * 0.38
	view._sun.light_energy = lerpf(low, maxf(low, FightView3D.KEY * (0.72 if champion else 0.62)), maxf(inside, rise)) * view._g_key


## Plano do instante: [posição, alvo, lente, corte]. A câmera baixa ao lado da escada, a de dentro do ringue
## esperando ele passar, a volta em torno dele na saudação e a grua aberta enquanto ele vai para o canto.
func shot(at: float, who: int, h: float, aspect: float) -> Array:
	var ropes: bool = view.brain.ring
	var m := RingEntry.marks(ropes)
	var narrow := clampf(1.25 / maxf(0.5, aspect), 1.0, 1.7)
	var n := 0 if at >= RingEntry.WARM + 0.35 else -1
	if at >= float(m[1]) - 0.25:
		n = 1
	if at >= float(m[2]) + 0.25:
		n = 2
	if at >= float(m[4]) - 0.05:
		n = 3
	if AppSettings.reduce_motion:
		n = 3
	var fresh := n != _cut
	_cut = n
	var sway := Vector3(sin(at * 1.7) * 0.05, sin(at * 5.9) * 0.03 + sin(at * 2.3) * 0.04, sin(at * 2.9 + 1.0) * 0.06)
	if AppSettings.reduce_motion:
		sway = Vector3.ZERO
	var ground := float(site.ground)
	match n:
		-1:
			# De frente e de lado, o corpo inteiro: ele aquecendo com a equipe em volta e o corredor aceso atrás.
			var k := clampf(at / RingEntry.WARM, 0.0, 1.0)
			var glide := smoothstep(.04, .96, k)
			var az := lerpf(.62, .19, glide)
			var reach := lerpf(16.15, 12.6, glide) * narrow
			var pos := Vector3(_star.x + cos(az) * reach, ground + lerpf(3.4, 5.6, glide), sin(az) * reach)
			return [pos + sway, Vector3(_star.x, ground + h * lerpf(.52, .66, glide), 0), 37.0, fresh]
		0:
			# Atrás e ao lado, por cima da mureta: o corpo inteiro e os degraus, com o ringue aceso ao fundo. Ele fica à
			# direita do quadro, livre do painel das últimas lutas. Colada nas costas, a câmera só mostrava os ombros.
			var k := clampf((at - RingEntry.WARM) / (float(m[1]) - RingEntry.WARM), 0.0, 1.0)
			var glide := smoothstep(0.0, 1.0, k)
			var pos := Vector3(-float(site.foot) - lerpf(27.0, 17.0, glide) * narrow, ground + lerpf(6.2, 8.4, glide), 4.4)
			var aside := -1.9 / narrow
			return [pos + sway, Vector3(lerpf(-float(site.foot), _star.x, 0.6), _star.y - 1.7, aside), 32.0, fresh]
		1:
			# De dentro, na altura do peito, vendo ele se abaixar entre as cordas ou cruzar o portão.
			var k := clampf((at - float(m[1])) / (float(m[2]) - float(m[1])), 0.0, 1.0)
			var pos := Vector3(-float(site.barrier) + 12.5 * narrow - 1.5 * k, 4.9, 4.6 - 1.4 * k)
			return [pos + sway, Vector3(-float(site.barrier) + 0.8 + 1.6 * k, lerpf(4.3, _star.y, 0.5), 0), 36.0, fresh]
		2:
			# A volta: começa de frente para ele, de baixo, e abre para o lado com a casa ao fundo.
			var k := clampf((at - float(m[2]) - 0.25) / (float(m[4]) - float(m[2]) - 0.25), 0.0, 1.0)
			var az := lerpf(1.22, 0.08, smoothstep(0.0, 1.0, k))
			var salute := smoothstep(float(m[3]) - .38, float(m[3]) + .92, at)
			var reach := lerpf(18.0, 13.7, smoothstep(0.0, 1.0, k)) * narrow
			var pos := Vector3(_star.x + sin(az) * reach, lerpf(2.6, 4.35, salute), cos(az) * reach)
			return [pos + sway, Vector3(_star.x, h * lerpf(.62, .83, salute), 0), 38.0, fresh]
	# A grua: o ringue inteiro, ele indo para o canto e o outro esperando.
	var k := clampf((at - float(m[4])) / RingEntry.CORNER, 0.0, 1.0)
	var end_x := -RingEntry.CORNER_X if who == 0 else RingEntry.CORNER_X
	var pos := Vector3(end_x * 0.2 - 2.0 * k, 18.0 - 2.5 * k, (32.0 - 3.0 * k) * narrow)
	return [pos + sway * 0.5, Vector3(lerpf(_star.x, end_x, 0.4) * 0.3, 3.4, 0), 37.0, fresh]
