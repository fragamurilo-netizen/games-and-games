class_name BeachSafety
extends Node3D
## Segurança na praia (cap. 12.5): bandeiras do salva-vidas e resgate de quem se afoga.
##
## · Bandeira em cada posto, pela condição do mar (`Ocean.flag`: verde, amarela, vermelha), e
##   bandeira vermelha na boca de cada corrente de retorno sempre que o mar não está calmo. Elas
##   balançam com o vento. Com vermelha os moradores não entram no mar e quem está nadando sai.
## · Resgate: quando o jogador ou um morador fica sem fôlego, o salva-vidas de plantão mais perto
##   larga o posto, corre pela areia, nada até a pessoa e reboca de volta para a areia. Sem
##   salva-vidas (noite, folga) ninguém vem.
##
## Acesso por `BeachSafety.current`.

static var current: BeachSafety

var res: CityBuilder.Result
var sim: SimWorld
var game: Node                    # GameRoot (pode faltar nos testes)
var flags: Array = []             # [{root: Node3D, pivot: Node3D, cloth: MeshInstance3D, rip: bool}]
var color := ""
var _cond := ""
var rescue: Dictionary = {}       # {guard: Person, victim: Person|null (jogador), phase, shore, home}
var _look_t := 0.0
var _t := 0.0
var _rng := RandomNumberGenerator.new()


static func build(parent: Node3D, r: CityBuilder.Result, s: SimWorld, g: Node = null) -> BeachSafety:
	var b := BeachSafety.new()
	b.name = "SegurancaPraia"
	parent.add_child(b)
	b.setup(r, s, g)
	return b


func setup(r: CityBuilder.Result, s: SimWorld, g: Node) -> void:
	current = self
	res = r
	sim = s
	game = g
	_rng.seed = 911
	if Ocean.current == null:
		return
	for uid in res.index.by_activity.get("vigiar_praia", []):
		var o: Dictionary = res.index.objects[uid]
		var p: Vector3 = o["pos"]
		_make_flag(p + Vector3(2.6, 0, 0), false)
	for rp: Dictionary in Ocean.current.rips:
		var land: Vector2 = (rp["o"] as Vector2) - (rp["s"] as Vector2) * 7.0
		_make_flag(Vector3(land.x, 0, land.y), true)
	_refresh()


func _cfg(k: String, d: float) -> float:
	return float(Ocean.current.cfg.get("salva_vidas", {}).get(k, d)) if Ocean.current else d


# ------------------------------------------------------------------ bandeiras

func _make_flag(at: Vector3, rip: bool) -> void:
	var root := Node3D.new()
	root.name = "bandeira_retorno" if rip else "bandeira"
	add_child(root)
	root.position = Vector3(at.x, res.terrain.height(at.x, at.z), at.z)
	var pole := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.035
	cm.bottom_radius = 0.045
	cm.height = 3.4
	cm.radial_segments = 10
	pole.mesh = cm
	pole.material_override = Mats.surface({"a": "#d9d6cf", "m": 0.6, "r": 0.4})
	pole.position.y = 1.5     # 20 cm enterrado na areia
	root.add_child(pole)
	var pivot := Node3D.new()
	pivot.position.y = 3.05
	root.add_child(pivot)
	var cloth := MeshInstance3D.new()
	var pm := PlaneMesh.new()               # pano que ondula no vértice (flag.gdshader)
	pm.orientation = PlaneMesh.FACE_X
	pm.size = Vector2(0.95, 0.62)
	pm.subdivide_width = 14
	pm.subdivide_depth = 6
	cloth.mesh = pm
	cloth.position = Vector3(0, 0, 0.5)
	cloth.set_instance_shader_parameter("flag_phase", float(flags.size()) * 1.37)
	pivot.add_child(cloth)
	flags.append({"root": root, "pivot": pivot, "cloth": cloth, "rip": rip})


func _refresh() -> void:
	var oc := Ocean.current
	color = oc.flag()
	_cond = oc.condition
	var cols: Dictionary = oc.cfg.get("bandeira_cores", {})
	for f: Dictionary in flags:
		var c := color
		if f["rip"]:
			c = "vermelha"
			(f["root"] as Node3D).visible = oc.condition != "calmo"
		(f["cloth"] as MeshInstance3D).material_override = _cloth_mat(str(cols.get(c, "#c0392b")))


static var _cloth_mats := {}


static func _cloth_mat(hex: String) -> ShaderMaterial:
	if not _cloth_mats.has(hex):
		var m := ShaderMaterial.new()
		m.shader = load("res://assets/shaders/flag.gdshader")
		m.set_shader_parameter("cloth_color", Color(hex))
		_cloth_mats[hex] = m
	return _cloth_mats[hex]


func is_red() -> bool:
	return color == "vermelha"


func allows_swim(rng: RandomNumberGenerator) -> bool:
	## Morador decide se entra no mar: verde sim, amarela metade, vermelha não.
	if color == "vermelha":
		return false
	if color == "amarela":
		return rng.randf() < 0.5
	return true


func _flutter(delta: float) -> void:
	var oc := Ocean.current
	var w := oc.wind
	var yaw := atan2(oc.wind_dir.x, oc.wind_dir.y)
	for i in flags.size():
		var f: Dictionary = flags[i]
		var pv: Node3D = f["pivot"]
		var k := float(i) * 1.37
		pv.rotation.y = yaw + sin(_t * (1.6 + w * 0.25) + k) * clampf(0.5 - w * 0.025, 0.12, 0.5) * 0.5
		(f["cloth"] as MeshInstance3D).set_instance_shader_parameter("flag_wind", w)
		# vento fraco: o pano cai junto do mastro
		pv.rotation.x = clampf(1.2 - w * 0.12, 0.0, 1.1) + sin(_t * 3.1 + k) * 0.05


# ------------------------------------------------------------------ resgate

func on_duty_guards() -> Array:
	var out: Array = []
	if sim == null:
		return out
	for p: Person in sim.people:
		if p.job == "salva_vidas" and p.state == Person.ACT and str(p.goal.get("act", "")) == "vigiar_praia":
			out.append(p)
	return out


func _nearest_guard(at: Vector3) -> Person:
	var best: Person = null
	var bd := _cfg("alcance", 260.0)
	for p: Person in on_duty_guards():
		var d := Vector2(p.pos.x - at.x, p.pos.z - at.z).length()
		if d < bd:
			bd = d
			best = p
	return best


func _player() -> Player:
	return game.player if game and game.get("player") else null


func _victim_pos() -> Vector3:
	var v: Variant = rescue["victim"]
	if v == null:
		return _player().global_position
	return (v as Person).pos


func _look_for_victim() -> void:
	var pl := _player()
	if pl and pl.mode == Player.FOOT and pl.swim.state == Swimmer.SWIM and (pl.swim.drowning > 0.2 or pl.swim.stamina < 0.1):
		_start(null, pl.global_position)
		return
	if sim == null:
		return
	for p: Person in sim.people:
		if p.swim.get("afogando", false) and not p.swim.get("rebocado", false):
			_start(p, p.pos)
			return


func _start(victim: Variant, at: Vector3) -> void:
	var g := _nearest_guard(at)
	if g == null:
		return
	sim._release(g)
	var home := g.pos
	g.goal = {"act": "resgate"}
	g.state = Person.ACT
	g.act_until = Clock.minutes + 600.0
	g.pose = "correr"
	g.seat = 0.0
	g.running = true
	g.label = "Resgatando alguém no mar"
	g.say(sim._line("salva_vidas_resgate"), 4.0)
	rescue = {"guard": g, "victim": victim, "phase": "ir", "home": home, "shore": home}
	if victim is Person:
		(victim as Person).swim["rebocado"] = true
	if game and game.get("hud"):
		game.hud.toast("Apito na praia: o salva-vidas %s entrou no mar." % g.display_name(), "missao")


func _ground_or_float(p: Vector3, swimming: bool) -> float:
	return Swimmer.float_y(p) if swimming else res.terrain.height(p.x, p.z)


func _run_rescue(delta: float) -> void:
	var g: Person = rescue["guard"]
	var victim: Variant = rescue["victim"]
	if victim == null and (_player() == null or _player().mode != Player.FOOT):
		_end(false)
		return
	if victim is Person and not (victim as Person).alive():
		_end(false)
		return
	var oc := Ocean.current
	var vp := _victim_pos()
	if rescue["phase"] == "ir":
		var to := Vector3(vp.x - g.pos.x, 0, vp.z - g.pos.z)
		var col := oc.water_depth_at(g.pos.x, g.pos.z)
		var swimming := col > 0.9
		var spd := _cfg("nado", 2.3) if swimming else _cfg("corrida", 5.4) * (1.0 if col < 0.2 else 0.55)
		g.pose = "nadando" if swimming else "correr"
		if to.length() > 1.2:
			var step := to.normalized() * minf(spd * delta, to.length())
			g.pos += step
			g.yaw = atan2(to.x, to.z)
			g.pos.y = _ground_or_float(g.pos, swimming)
		else:
			rescue["phase"] = "rebocar"
			rescue["shore"] = _shore_from(vp)
			if victim == null:
				_player().swim.tow_to = rescue["shore"]
				_player().swim.tow_speed = _cfg("reboque", 1.4)
	else:
		var shore: Vector3 = rescue["shore"]
		var to := Vector3(shore.x - vp.x, 0, shore.z - vp.z)
		if victim is Person:
			var p := victim as Person
			if to.length() > 0.5:
				p.pos += to.normalized() * minf(_cfg("reboque", 1.4) * delta, to.length())
			var wet := oc.water_depth_at(p.pos.x, p.pos.z)
			p.pose = "nadando" if wet > 0.9 else "em_pe"
			p.pos.y = _ground_or_float(p.pos, wet > 0.9)
			p.yaw = atan2(to.x, to.z)
		# o salva-vidas vai do lado, um pouco à frente
		var side := Vector3(to.z, 0, -to.x).normalized() * 0.7 if to.length() > 0.1 else Vector3.ZERO
		g.pos = Vector3(vp.x, 0, vp.z) + side + (to.normalized() * 0.4 if to.length() > 0.1 else Vector3.ZERO)
		var gw := oc.water_depth_at(g.pos.x, g.pos.z) > 0.9
		g.pos.y = _ground_or_float(g.pos, gw)
		g.pose = "nadando" if gw else "andar"
		g.yaw = atan2(to.x, to.z)
		var done := false
		if victim == null:
			done = _player().swim.state == Swimmer.DRY or to.length() < 1.0
		else:
			done = to.length() < 0.8 or oc.water_depth_at(vp.x, vp.z) < 0.05
		if done:
			_end(true)


func _shore_from(p: Vector3) -> Vector3:
	## Ponto seco na areia, seguindo o sentido da onda (para a praia) a partir de `p`.
	var oc := Ocean.current
	var q := Vector2(p.x, p.z)
	for i in 120:
		var s := oc._sample(q.x, q.y)
		var dir := Vector2(s.z, s.w)
		if dir.length() < 0.1:
			dir = Vector2(0, -1)
		q += dir.normalized() * 2.0
		if oc.water_depth_at(q.x, q.y) < -0.05:
			q += dir.normalized() * 3.0
			break
	return Vector3(q.x, res.terrain.height(q.x, q.y), q.y)


func _end(ok: bool) -> void:
	var g: Person = rescue["guard"]
	var victim: Variant = rescue["victim"]
	g.running = false
	g.pose = "em_pe"
	g.act_until = Clock.minutes      # a simulação devolve ele ao posto (turno)
	g.pos.y = res.terrain.height(g.pos.x, g.pos.z)
	if victim is Person:
		var p := victim as Person
		p.swim = {}
		p.pos.y = res.terrain.height(p.pos.x, p.pos.z)
		p.act_until = Clock.minutes
		p.pose = "em_pe"
		if ok:
			p.say(sim._line("resgatado"), 5.0)
			p.fear = 0.8
	elif _player():
		var pl := _player()
		pl.swim.tow_to = Vector3.INF
		if ok:
			pl.health = maxf(pl.health, _cfg("saude_resgate", 35.0))
			if game.get("hud"):
				game.hud.toast("%s, salva-vidas, te tirou do mar. Você tosse água na areia." % g.display_name(), "missao")
	rescue = {}


func revive_player() -> bool:
	## O jogador apagou afogado. Com salva-vidas de plantão perto, acorda na areia (massagem e
	## respiração) em vez de em casa. Devolve true se cuidou do caso.
	var pl := _player()
	if pl == null:
		return false
	var g: Person = null
	if not rescue.is_empty() and rescue["victim"] == null:
		g = rescue["guard"]
	else:
		g = _nearest_guard(pl.global_position)
	if g == null:
		return false
	var shore := _shore_from(pl.global_position)
	if not rescue.is_empty():
		rescue["phase"] = "rebocar"
		_end(false)
	pl.swim.tow_to = Vector3.INF
	pl.swim.drowning = 0.0
	pl.swim.stamina = 0.6
	pl.velocity = Vector3.ZERO
	pl.global_position = shore + Vector3(0, 0.2, 0)
	pl.health = _cfg("saude_resgate", 35.0)
	Clock.advance(_cfg("minutos_resgate", 25.0))
	g.pos = shore + Vector3(0.9, 0, 0.3)
	g.yaw = atan2(-0.9, -0.3)
	g.act_until = Clock.minutes + 3.0
	g.say(sim._line("salva_vidas_reanima"), 5.0)
	if game.get("hud"):
		game.hud.toast("Você apagou na água. %s, salva-vidas, te puxou e fez a massagem. Acordou na areia." % g.display_name(), "missao")
	return true


# ------------------------------------------------------------------ quadro a quadro

func _process(delta: float) -> void:
	step(delta)


func step(delta: float) -> void:
	if Ocean.current == null:
		return
	_t += delta
	if Ocean.current.condition != _cond:
		var was := color
		_refresh()
		if was != "" and was != color and game and game.get("hud") and _player() and _player().global_position.z > res.terrain.sand_z - 30.0:
			game.hud.toast("Salva-vidas trocou a bandeira: %s." % color, "missao")
	_flutter(delta)
	if rescue.is_empty():
		_look_t -= delta
		if _look_t <= 0.0:
			_look_t = 0.4
			_look_for_victim()
	else:
		_run_rescue(delta)
