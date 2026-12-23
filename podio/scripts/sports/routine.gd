extends Sport
## Séries com música e notas: solo, trave, barra fixa, paralelas assimétricas, fita e nado artístico.
## Cada elemento pede uma ou mais teclas no tempo da música; a execução é a média dos acertos.

const Bn := preload("res://scripts/athlete/bones.gd")
const G := 9.8
# solo: nome, batidas, clipe, corrida antes (batidas), valor, teclas [deslocamento, tecla]
const SOLO := [
	["Pose de abertura", 4.0, "danca", 0.0, 0.2, [[1, "a"], [2, "right"], [3, "left"]]],
	["Rodante e mortal", 5.0, "rodante_mortal", 2.4, 0.9, [[0, "right"], [1, "right"], [2.4, "a"], [3.5, "a"], [4.7, "down"]]],
	["Pirueta", 4.0, "pirueta", 0.0, 0.5, [[1, "left"], [2, "up"], [3, "right"]]],
	["Grand jeté", 2.5, "grand_jete", 0.6, 0.6, [[0.6, "up"], [1.6, "a"]]],
	["Reversão e flic", 5.0, "reversao", 2.4, 0.9, [[0, "right"], [1, "right"], [2.4, "a"], [3.4, "a"], [4.5, "down"]]],
	["Arabesque", 4.0, "arabesque", 0.0, 0.4, [[1, "up"], [2, "left"], [3.4, "b"]]],
	["Mortal com giro", 5.0, "salto_giro", 0.0, 0.8, [[1, "left"], [2, "a"], [4, "down"]]],
	["Estrela sem as mãos", 4.0, "mortal_lado", 0.0, 0.8, [[1, "up"], [1.8, "a"], [3.0, "down"]]],
	["Última passada", 6.0, "rodante_mortal", 3.0, 1.2, [[0, "right"], [1, "right"], [2, "right"], [3, "a"], [4.2, "a"], [5.6, "down"]]],
	["Pose final", 4.0, "final", 0.0, 0.2, [[1, "a"], [2.5, "b"]]],
]
const TRAVE := [
	["Entrada", 3.0, "equilibrio", 0.0, 0.2, [[1, "up"], [2, "a"]]],
	["Avião", 5.0, "arabesque", 0.0, 0.5, [[1, "up"], [2.5, "b"], [4, "b"]]],
	["Salto grupado", 4.0, "salto_parado", 0.0, 0.5, [[1.2, "down"], [2, "a"], [3, "down"]]],
	["Grand jeté", 3.0, "grand_jete", 0.6, 0.7, [[0.6, "up"], [1.6, "a"], [2.6, "down"]]],
	["Pirueta", 4.0, "giro", 0.0, 0.6, [[1, "a"], [2, "b"], [3, "a"]]],
	["Flic para trás", 3.5, "mortal_tras", 0.0, 1.0, [[0.6, "down"], [1.4, "a"], [2.4, "down"]]],
	["Equilíbrio", 5.0, "equilibrio", 0.0, 0.4, [[1, "up"], [2.5, "b"], [4, "up"]]],
	["Mortal para trás", 3.5, "mortal_tras2", 0.0, 1.1, [[0.6, "down"], [1.5, "a"], [2.6, "down"]]],
	["Saída em duplo mortal", 4.0, "saida", 0.0, 1.2, [[0.6, "down"], [1.2, "a"], [3.0, "down"]]],
]
const FITA := [
	["Abertura", 4.0, "danca", 0.0, 0.3, [[0.5, "left"], [1.5, "right"], [2.5, "left"], [3.4, "right"]]],
	["Pirueta em espiral", 4.0, "pirueta", 0.0, 0.7, [[0.5, "a"], [1.5, "up"], [2.5, "a"], [3.4, "down"]]],
	["Grand jeté", 3.0, "grand_jete", 0.8, 0.7, [[0.8, "up"], [1.7, "a"], [2.6, "down"]]],
	["Serpentinas", 4.0, "danca", 0.0, 0.5, [[0.5, "up"], [1, "down"], [1.5, "up"], [2, "down"], [3, "a"]]],
	["Equilíbrio", 5.0, "arabesque", 0.0, 0.7, [[1, "up"], [2, "right"], [3, "left"], [4, "b"]]],
	["Roda da fita", 4.0, "estrela", 0.0, 0.6, [[0.6, "left"], [1.6, "a"], [2.8, "right"]]],
	["Lançamento", 5.0, "lanca", 0.0, 1.2, [[1, "a"], [2.4, "right"], [4, "a"]]],
	["Salto com giro", 5.0, "salto_giro", 0.0, 0.8, [[0.6, "left"], [2, "a"], [3, "right"], [4, "down"]]],
	["Pirueta longa", 4.0, "giro", 0.0, 0.9, [[0.5, "a"], [1.5, "b"], [2.5, "a"], [3.4, "b"]]],
	["Pose final", 4.0, "final", 0.0, 0.3, [[1, "a"], [2.4, "b"]]],
]
const NADO := [
	["Entrada", 6.0, "bracos", 0.0, 0.4, [[1, "left"], [2, "right"], [3, "left"], [4, "right"], [5, "up"]]],
	["Pernas em vertical", 7.0, "vertical", 0.0, 1.0, [[1, "down"], [2.5, "a"], [4, "b"], [5.5, "down"]]],
	["Estrela", 6.0, "estrela_n", 0.0, 0.7, [[1, "left"], [2, "right"], [3, "a"], [4.5, "b"]]],
	["Braços em ritmo", 6.0, "bracos", 0.0, 0.5, [[0.5, "up"], [1.5, "left"], [2.5, "right"], [3.5, "up"], [4.5, "a"]]],
	["Espacate invertido", 7.0, "espacate", 0.0, 1.1, [[1, "down"], [2.5, "left"], [3.5, "right"], [5, "a"], [6, "down"]]],
	["Impulso", 5.0, "impulso", 0.0, 1.2, [[1, "down"], [2, "a"], [3.5, "up"]]],
	["Pernas de balé", 6.0, "bale", 0.0, 0.8, [[1, "left"], [2, "a"], [3, "right"], [4, "a"], [5, "b"]]],
	["Impulso final", 6.0, "impulso", 0.0, 1.2, [[1, "down"], [2, "a"], [3.5, "up"], [5, "a"]]],
]
# barra: tipo, giros gastos
const BARRA := [
	["Kipe e parada", 1, "gigante", 0.3], ["Gigante", 1, "gigante", 0.2], ["Gigante com pirueta", 1, "pirueta", 0.6], ["Tkatchev", 1, "tkatchev", 1.0], ["Gigante", 1, "gigante", 0.2],
	["Kovacs", 1, "kovacs", 1.3], ["Gigante com pirueta", 1, "pirueta", 0.6], ["Tkatchev", 1, "tkatchev", 1.0], ["Gigante acelerado", 1, "gigante", 0.2], ["Saída em duplo mortal", 1, "saida", 1.2],
]
const PARALELAS := [
	["Parada", 1, "gigante", 0.3], ["Gigante", 1, "gigante", 0.2], ["Troca para a barra baixa", 1, "troca", 0.8], ["Gigante curto", 1, "gigante", 0.4], ["Troca para a barra alta", 1, "troca", 0.8],
	["Pirueta na parada", 1, "pirueta", 0.7], ["Tkatchev", 1, "tkatchev", 1.1], ["Gigante acelerado", 1, "gigante", 0.2], ["Saída em duplo mortal", 1, "saida", 1.2],
]

var kind := "solo"
var E: Array = []                  # elementos com b0, b1, soma, n
var cur := -1
var rh: Rhythm
var last_q := 1.0
var sum_q := 0.0
var cnt := 0
var exec := 0.0
var diff := 0.0
var span := [12.8, 14.9]
var yaw := 0.0
var yaw_to := 0.0
var team: Array[Athlete] = []
var bars: Array = []               # [y, z]
var on_bar := 0
var fall := 0.0
var ribbon: Array[Vector3] = []
var rib_prev: Array[Vector3] = []
var rib_mesh: ImmediateMesh
var stick: Node3D
var stick_v := Vector3.ZERO
var stick_free := false
var end_t := -1.0
var fx: GPUParticles3D
var fxs: Array = []
var body_L := 1.2
var pops := 0
var flick := 0.0
var el_done := false
var lean := 0.0
var leanv := 0.0
var beam_y := 1.25


func _casting() -> Array:
	kind = str(ev["p"]["tipo"])
	var out: Array = [[people[me], str(ev["kit"])]]
	if kind == "nado":
		for m: Dictionary in Roster.mates(people[me], 7, "ginasta"):
			out.append([m, str(ev["kit"])])
	return out


func A(_i := -1) -> Athlete:
	return ath[0]


func _setup() -> void:
	span = ev["p"]["faixa"]
	hype_base = 0.16
	intro_len = 5.0
	team.assign(ath)
	var src: Array = {"solo": SOLO, "trave": TRAVE, "fita": FITA, "nado": NADO, "barra": BARRA, "paralelas": PARALELAS}[kind]
	var b := 4.0
	for s: Array in src:
		if kind in ["barra", "paralelas"]:
			var L := 4.0
			var keys: Array = {"gigante": [[0.0, "right"], [2.0, "up"]], "pirueta": [[0.0, "right"], [1.6, "a"], [2.4, "b"]], "tkatchev": [[0.0, "right"], [1.2, "a"], [2.9, "a"]],
				"kovacs": [[0.0, "right"], [1.1, "a"], [2.0, "b"], [3.0, "a"]], "troca": [[0.0, "right"], [1.0, "a"], [2.6, "a"]], "saida": [[0.0, "right"], [1.1, "a"], [2.0, "b"], [4.0, "down"]]}[s[2]]
			E.append({"n": s[0], "b0": b, "b1": b + L, "c": s[2], "run": 0.0, "v": s[3], "keys": keys, "q": 0.0, "k": 0})
			b += L
		else:
			E.append({"n": s[0], "b0": b, "b1": b + float(s[1]), "c": s[2], "run": s[3], "v": s[4], "keys": s[5], "q": 0.0, "k": 0})
			b += float(s[1])
	var notes: Array = []
	for i in E.size():
		for k: Array in E[i]["keys"]:
			notes.append({"b": float(E[i]["b0"]) + float(k[0]), "k": k[1], "e": i})
	var f := {"solo": 1.9, "trave": 1.55, "fita": 1.75, "nado": 1.7, "barra": 1.9, "paralelas": 1.9}[kind] as float
	rh = Rhythm.new(func(i: int) -> Dictionary: return {} if i >= notes.size() else (notes[i] as Dictionary).duplicate(), _judge, f * byd(0.88, 1.0, 1.1))
	rh.window = byd(0.22, 0.18, 0.15)
	match kind:
		"nado":
			_pool()
		_:
			_gym()
	_rest()


func _gym() -> void:
	var seat := {"solo": ["#ff5a4f", "#7a4bd8"], "trave": ["#17c3b2", "#2457c8"], "fita": ["#e85aa0", "#7a4bd8"], "barra": ["#2457c8", "#ffb52e"], "paralelas": ["#7a4bd8", "#17c3b2"]}[kind] as Array
	Stage.arena(self, 14, 12, 15, {"height": 14.0, "seat": Color(str(seat[0])), "seat2": Color(str(seat[1]))})
	Stage.sky(self, "interno", 30)
	Stage.ground(self, "lona", Vector2(30, 26), Vector3.ZERO, {"col": Color("#3b3f8f"), "col2": Color("#363a86")})
	var b := Build.new()
	match kind:
		"solo", "fita":
			var c := Color("#4aa3e8") if kind == "solo" else Color("#e9b8dc")
			b.color(c.darkened(0.25), 0.9)
			b.box(Vector3(0, 0.05, 0), Vector3(14, 0.1, 14))
			add_child(b.node())
			Stage.ground(self, "lona", Vector2(13.9, 13.9), Vector3(0, 0.102, 0), {"col": c, "col2": c.darkened(0.05)})
			Stage.lines(self, [["r", -6, -6, 6, 6]], 0.10, Color.WHITE, 0.108)
		"trave":
			b.color(Color("#3a8ae0"), 0.9)
			b.box(Vector3(0, 0.1, 1.5), Vector3(5, 0.2, 14))
			b.color(Color("#d8b888"), 0.75)
			b.box(Vector3(0, 1.25 - 0.065, 0), Vector3(0.10, 0.13, 5.0))
			b.color(Color("#d0d4de"), 0.3)
			for s: float in [-1.7, 1.7]:
				b.cyl(Vector3(0, 0.2, s), Vector3(0, 1.12, s), 0.055, 12)
				b.box(Vector3(0, 0.24, s), Vector3(1.3, 0.08, 0.18))
			add_child(b.node())
		"barra", "paralelas":
			b.color(Color("#3a8ae0"), 0.9)
			b.box(Vector3(0, 0.1, 0), Vector3(5, 0.2, 14))
			b.color(Color.WHITE, 0.9)
			b.box(Vector3(0, 0.202, 0), Vector3(2.6, 0.004, 13))
			bars = [[2.85, 0.0]] if kind == "barra" else [[2.65, 0.0], [1.95, 1.85]]
			for br: Array in bars:
				b.color(Color("#d8dce6") if kind == "barra" else Color("#e0c090"), 0.25)
				b.cyl(Vector3(-1.2, br[0], br[1]), Vector3(1.2, br[0], br[1]), 0.015 if kind == "barra" else 0.022, 10)
				b.color(Color("#c8ccd8"), 0.3)
				for s: float in [-1.2, 1.2]:
					b.cyl(Vector3(s, 0.2, br[1]), Vector3(s, float(br[0]) + 0.05, br[1]), 0.03, 10)
					b.cyl(Vector3(s, br[0], br[1]), Vector3(s * 1.7, 0.2, float(br[1]) - 1.8), 0.008, 5)
					b.cyl(Vector3(s, br[0], br[1]), Vector3(s * 1.7, 0.2, float(br[1]) + 1.8), 0.008, 5)
			add_child(b.node())
	fx = Fx.burst(self, "magnesio", 30)
	if kind == "fita":
		_ribbon_make()


var water: AguaPiscina            # piscina do nado artístico


func _pool() -> void:
	water = Venues.pool(self, 30.0, 22.0, 3.0, {"rows": 12, "agua": {"causticas": 0.5, "mexida": 0.4}})
	water.sozinha = false
	for i in team.size():
		var f := Fx.burst(self, "agua", 26)
		fxs.append(f)
		Gear.goggles(team[i]) if false else null


func _ribbon_make() -> void:
	var b := Build.new()
	b.color(Color.WHITE, 0.4)
	b.cyl(Vector3(0, 0, -0.06), Vector3(0, 0, 0.5), 0.006, 6)
	stick = b.node()
	add_child(stick)
	var mi := MeshInstance3D.new()
	rib_mesh = ImmediateMesh.new()
	mi.mesh = rib_mesh
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 0.5
	mi.material_override = m
	mi.custom_aabb = AABB(Vector3(-20, -2, -20), Vector3(40, 20, 40))
	add_child(mi)
	for i in 46:
		ribbon.append(Vector3(0, 1.0, 0.105 * i))
		rib_prev.append(Vector3(0, 1.0, 0.105 * i))


func _rest() -> void:
	var a := A()
	match kind:
		"solo", "fita":
			a.position = Vector3(-3.5, 0.108, -3.5)
			yaw = 45.0
			yaw_to = yaw
			a.rotation_degrees.y = yaw
			a.play("parado")
		"trave":
			a.position = Vector3(0, beam_y, -2.0)
			a.play("parado")
		"barra", "paralelas":
			body_L = _reach()
			_on_bar(0.0, 0.0)
		"nado":
			_swim(0.0)


func _reach() -> float:
	# distância do quadril à palma com os braços esticados para cima
	var a := A()
	a.set_rig(Air_open(), 0.0)
	a.advance(0.01)
	return (a.palm(0) - a.global_transform.origin).y * 0.985


static func Air_open() -> Dictionary:
	return {"hip": Vector3.ZERO, "spine": Vector3(-3, 0, 0), "head": Vector3(-4, 0, 0), "al": Vector3(176, 3, 0), "ar": Vector3(176, 3, 0), "el": 1.0, "er": 1.0, "tl": Vector3(0, 0, 0), "tr": Vector3(0, 0, 0), "kl": 0.0, "kr": 0.0, "alk": 55.0, "ark": 55.0}


func _intro_cam(u: float) -> void:
	match kind:
		"nado":
			cam.to(Vector3(-9 + 3 * u, 4.5 - u, 11), Vector3(0, 0, 0), 44, 3.0)
			_swim(0.0)
		"barra", "paralelas":
			cam.to(Vector3(5.5, 1.8, 5.0 - u), Vector3(0, 2.0, 0), 46, 3.0)
			_on_bar(sin(pt * 2.2) * 14.0, 0.0)
		_:
			var p := A().position
			cam.to(p + Vector3(3.0 - u, 1.5, 3.4), p + Vector3(0, 0.95, 0), 42, 3.0)


func _play() -> void:
	Sfx.music({"solo": "samba", "fita": "valsa", "nado": "valsa", "trave": "tensao", "barra": "tensao", "paralelas": "tensao"}[kind], 0.8)
	cam.cut(cam.pos, cam.at, cam.zoom)


func _judge(n: Dictionary, q: float, g: String) -> void:
	last_q = q
	cnt += 1
	sum_q += q
	var e: Dictionary = E[n["e"]]
	e["q"] = float(e["q"]) + q
	e["k"] = int(e["k"]) + 1
	if g == "perfeito":
		Sfx.play("ok", 0.35)
		if rh.streak % 8 == 0:
			cheer(0.4)
	elif q <= 0.0:
		flick = 1.0
		leanv += (0.9 if rng.randf() < 0.5 else -0.9) * 0.8
		Sfx.play("erro", 0.25)


func _close_el(i: int) -> void:
	var e: Dictionary = E[i]
	var q := float(e["q"]) / maxf(1.0, (e["keys"] as Array).size())
	diff += float(e["v"]) * (1.0 if q > 0.35 else 0.0)
	exec += 1.0 - q
	if q > 0.92 and float(e["v"]) > 0.5:
		hud.pop(str(e["n"]).to_upper() + "!", Hud.GOLD, Vector2(hud.W * 0.5, hud.H * 0.22), 1.1)
		cheer(0.45)
	elif q < 0.35:
		hud.pop("FALHOU", Hud.CORAL, Vector2(hud.W * 0.5, hud.H * 0.22), 1.1)
		Sfx.aww(0.5)
		exec += 1.0


func _tick(dt: float) -> void:
	if water != null and Sport.draw_anim:
		water.avancar(dt)
	if end_t >= 0.0:
		end_t += dt
		if kind == "fita":
			_ribbon(dt)
		if kind == "nado":
			_swim(dt)
		_cams(dt)
		if end_t > 2.4:
			_finish()
		return
	rh.step(dt)
	flick = maxf(0.0, flick - dt * 1.6)
	var b := rh.pos
	var i := cur
	while i + 1 < E.size() and b >= float(E[i + 1]["b0"]):
		if i >= 0:
			_close_el(i)
		i += 1
		cur = i
		_start_el(i)
	if cur == E.size() - 1 and b >= float(E[cur]["b1"]) + 0.6:
		_close_el(cur)
		end_t = 0.0
		cheer(0.9)
		if kind not in ["nado", "fita", "solo"]:
			A().play("comemorar_pulo", {"blend": 0.4})
		return
	match kind:
		"nado":
			_swim(dt)
		"barra", "paralelas":
			_bar_tick()
		_:
			_dance(dt)
	if kind == "fita":
		_ribbon(dt)
	_cams(dt)


# ------------------------------------------------------------------ solo, trave e fita

func _start_el(i: int) -> void:
	var e: Dictionary = E[i]
	el_done = false
	if kind in ["nado", "barra", "paralelas"]:
		return
	var a := A()
	_commit()
	e["st"] = 0
	if kind in ["solo", "fita"]:
		# aponta para onde há espaço no tablado
		var far := 7.5 if float(e["run"]) > 1.5 else 3.0
		var p := Vector2(a.position.x, a.position.z)
		var best := yaw
		var bs := -1e9
		for k in 16:
			var y := 22.5 * k
			var d := Vector2(sin(deg_to_rad(y)), cos(deg_to_rad(y)))
			var q := p + d * far
			var s := -maxf(0, absf(q.x) - 5.0) * 4.0 - maxf(0, absf(q.y) - 5.0) * 4.0 - absf(wrapf(y - yaw, -180, 180)) * 0.008
			if s > bs:
				bs = s
				best = y
		yaw_to = best
	if float(e["run"]) <= 0.0:
		_el_clip(e)
	else:
		a.play("corrida" if kind != "trave" else "trote", {"blend": 0.15})


func _el_clip(e: Dictionary) -> void:
	var a := A()
	e["st"] = 1
	var c := str(e["c"])
	var L := (float(e["b1"]) - float(e["b0"]) - float(e["run"])) / rh.freq
	match c:
		"final":
			a.play_keys([[0.0, {"hip": Vector3(0, a.hip_h, 0), "al": Vector3(30, 20, 0), "ar": Vector3(30, 20, 0), "fl": Vector3(0.09, 0.085, 0), "fr": Vector3(-0.09, 0.085, 0)}],
				[0.9, {"hip": Vector3(0, a.hip_h * 0.62, -0.05), "spine": Vector3(-14, 25, 0), "head": Vector3(-14, 0, 0), "al": Vector3(168, 24, 0), "ar": Vector3(60, 60, 0), "el": 8.0, "er": 8.0, "fl": Vector3(0.12, 0.085, 0.34), "fr": Vector3(-0.12, 0.14, -0.42), "frf": Vector3(0, -0.7, 0.7)}],
				[4.0, {"hip": Vector3(0, a.hip_h * 0.60, -0.05), "spine": Vector3(-18, 28, 0), "head": Vector3(-18, 0, 0), "al": Vector3(172, 20, 0), "ar": Vector3(70, 70, 0), "el": 5.0, "er": 5.0, "fl": Vector3(0.12, 0.085, 0.34), "fr": Vector3(-0.12, 0.14, -0.42), "frf": Vector3(0, -0.7, 0.7)}]], {"blend": 0.3})
		"giro", "lanca", "saida":
			pass
		_:
			var len := Clips.length(c)
			a.root_motion = true
			a.play(c, {"blend": 0.14, "loop": false, "speed": clampf(len / L, 0.6, 1.7)})
			a.clip_loop = false


## Traz o deslocamento do clipe para a posição do atleta.
func _commit() -> void:
	var a := A()
	if a.root_motion:
		var h := a.pose.hip * a.hip_h
		a.position += a.basis * Vector3(h.x if kind != "trave" else 0.0, 0, h.z)
		var f := a.pose.q[0] * Vector3(0, 0, 1)
		if kind != "trave" and absf(f.y) < 0.8:
			yaw = fposmod(yaw + rad_to_deg(atan2(f.x, f.z)), 360.0)
		a.root_motion = false
		a.rotation_degrees.y = yaw


func _dance(dt: float) -> void:
	var a := A()
	if cur < 0:
		return
	var e: Dictionary = E[cur]
	var t0 := (rh.pos - float(e["b0"])) / rh.freq
	var Lr := float(e["run"]) / rh.freq
	var c := str(e["c"])
	if int(e["st"]) == 0:
		yaw = lerp_angle(deg_to_rad(yaw), deg_to_rad(yaw_to), 1.0 - exp(-dt * 9.0)) * 180.0 / PI if kind != "trave" else 0.0
		a.rotation_degrees.y = yaw
		var v := 3.6 if kind != "trave" else 0.9
		var np := a.position + a.basis.z * v * dt
		if kind == "trave":
			np.z = clampf(np.z, -2.2, 0.2)
		np.x = clampf(np.x, -5.6, 5.6)
		np.z = clampf(np.z, -5.6, 5.6)
		a.position = np
		if t0 >= Lr:
			_el_clip(e)
		return
	if kind == "trave":
		lean = lean + leanv * dt
		leanv += (lean * 2.4 + sin(t * 1.7) * 0.22 + Ctl.dir.x * 0.0) * dt
		if Ctl.dir.x != 0.0:
			leanv += Ctl.dir.x * 3.4 * dt
		leanv *= 1.0 - dt * 1.4
		if absf(lean) > 1.0:
			lean = 0.0
			leanv = 0.0
			exec += 1.0
			hud.say("DESEQUILÍBRIO", "Um ponto a menos", Hud.CORAL, 1.4)
			Sfx.aww(0.7)
	elif not a.root_motion or a.clip in ["danca", "arabesque", "equilibrio"]:
		yaw = lerp_angle(deg_to_rad(yaw), deg_to_rad(yaw_to), 1.0 - exp(-dt * 5.0)) * 180.0 / PI
		a.rotation_degrees.y = yaw
	var L := (float(e["b1"]) - float(e["b0"])) / rh.freq - Lr
	var u := clampf((t0 - Lr) / L, 0, 1)
	match c:
		"giro":
			var sp := smoothstep(0.12, 0.85, u) * 1080.0
			var up := smoothstep(0.05, 0.18, u) * (1.0 - smoothstep(0.85, 1.0, u))
			var k := a.hip_h
			a.set_rig({"hip": Vector3(0, k * (0.985 + 0.05 * up), 0), "rot": Vector3(0, sp, 0), "spine": Vector3(-4, 0, 0), "al": Vector3(lerpf(20, 160, up), 18, 0), "ar": Vector3(lerpf(20, 160, up), 18, 0), "el": 28.0, "er": 28.0,
				"tl": Vector3(0, 0, 0), "kl": 0.0, "alk": 40.0 * up, "tr": Vector3(70 * up, 30 * up, 0), "kr": 110.0 * up, "ark": 50.0 * up}, 0.15)
		"lanca":
			var k := a.hip_h
			var th := smoothstep(0.1, 0.24, u)
			var cat := smoothstep(0.62, 0.78, u)
			a.set_rig({"hip": Vector3(0, k * (0.98 - 0.35 * sin(clampf((u - 0.25) / 0.45, 0, 1) * PI)), 0), "rot": Vector3(0, 360.0 * smoothstep(0.28, 0.62, u), 0), "spine": Vector3(-8, 0, 0), "head": Vector3(-24, 0, 0), "al": Vector3(40, 60, 0), "ar": Vector3(lerpf(20, 172, maxf(th * (1.0 - smoothstep(0.3, 0.45, u)), cat)), 14, 0), "el": 10.0, "er": 8.0,
				"fl": Vector3(0.10, 0.085, 0.16), "fr": Vector3(-0.10, 0.11, -0.16)} if u < 0.27 or u > 0.63 else {"hip": Vector3(0, k * 0.7, 0), "rot": Vector3(0, 360.0 * smoothstep(0.28, 0.62, u), 0), "spine": Vector3(10, 0, 0), "head": Vector3(-20, 0, 0), "al": Vector3(60, 70, 0), "ar": Vector3(60, 70, 0), "tl": Vector3(60, 4, 0), "kl": 95.0, "tr": Vector3(-8, 4, 0), "kr": 60.0, "ark": 40.0}, 0.2)
			if u > 0.24 and u < 0.7 and not stick_free:
				stick_free = true
				stick_v = Vector3(0, 9.8 * 0.44 * L * 0.5 + 0.3, 0)
			if u >= 0.68:
				stick_free = false
		"saida":
			# duplo mortal da ponta da trave para o colchão
			var fl := clampf((u - 0.22) / 0.55, 0, 1)
			var y := lerpf(beam_y, 0.2, fl) + 4.0 * 1.0 * fl * (1.0 - fl)
			if not e.has("z"):
				e["z"] = a.position.z
			var z0: float = e["z"]
			a.position = Vector3(0, y + (a.hip_h if fl > 0.0 and fl < 1.0 else 0.0), lerpf(z0, 4.6, smoothstep(0.0, 1.0, clampf(u / 0.75, 0, 1))))
			if fl <= 0.0:
				a.set_rig({"hip": Vector3(0, a.hip_h * lerpf(0.98, 0.75, sin(u / 0.22 * PI)), 0), "al": Vector3(lerpf(-30, 160, u / 0.22), 8, 0), "ar": Vector3(lerpf(-30, 160, u / 0.22), 8, 0), "fl": Vector3(0.03, 0.085, 0.1), "fr": Vector3(-0.03, 0.085, -0.1)}, 0.1)
			elif fl < 1.0:
				var r := Moves.mix(Air_open(), {"hip": Vector3.ZERO, "spine": Vector3(50, 0, 0), "head": Vector3(26, 0, 0), "al": Vector3(62, 8, 0), "ar": Vector3(62, 8, 0), "el": 58.0, "er": 58.0, "tl": Vector3(126, 5, 0), "tr": Vector3(126, 5, 0), "kl": 132.0, "kr": 132.0, "alk": 50.0, "ark": 50.0}, sin(clampf(fl * 1.15, 0, 1) * PI))
				r["rot"] = Vector3(720.0 * smoothstep(0.0, 1.0, fl) * 1.0, 0, 0)
				a.set_rig(r, 0.06)
			else:
				var d := smoothstep(0.77, 1.0, u)
				if not e.has("land"):
					e["land"] = 1
					Sfx.play("queda", 0.6)
					Fx.at(fx, a.position + Vector3(0, 0.1, 0))
				a.set_rig({"hip": Vector3(0, a.hip_h * lerpf(0.6, 0.99, d), -0.08 * (1 - d)), "spine": Vector3(30 * (1 - d), 0, 0), "al": Vector3(lerpf(80, 168, d), 15, 0), "ar": Vector3(lerpf(80, 168, d), 15, 0), "fl": Vector3(0.08, 0.085, 0), "fr": Vector3(-0.08, 0.085, 0)}, 0.08)
	# tremor quando erra
	a.layers = {1: Vector3(0, 0, sin(t * 17.0) * 7.0 * flick + lean * 14.0)} if flick > 0.0 or lean != 0.0 else {}


# ------------------------------------------------------------------ fita

func _ribbon(dt: float) -> void:
	var a := A()
	var tip: Vector3
	if stick_free:
		stick_v.y -= G * 0.42 * dt
		stick.position += stick_v * dt
		stick.rotation.x += dt * 9.0
		tip = stick.position + stick.basis.z * 0.5
	else:
		var h := a.palm(1)
		var w := t * 9.0
		var el := a.bone_xf(Bn.MAO_D)
		var d := (h - el.origin).normalized() * 0.7 + Vector3(sin(w), cos(w * 1.0) * 0.8, sin(w * 0.5)) * 0.55
		d = d.normalized()
		var up := Vector3.UP if absf(d.y) < 0.95 else Vector3.RIGHT
		var x := up.cross(d).normalized()
		stick.transform = Transform3D(Basis(x, d.cross(x), d), h)
		a.grip[1] = 1.0
		tip = h + d * 0.5
	var g := Vector3(0, -2.4, 0)
	for i in ribbon.size():
		var p := ribbon[i]
		var v := (p - rib_prev[i]) * 0.965
		rib_prev[i] = p
		ribbon[i] = p + v + g * dt * dt
	for it in 3:
		ribbon[0] = tip
		for i in range(1, ribbon.size()):
			var d := ribbon[i] - ribbon[i - 1]
			var l := d.length()
			if l > 0.105:
				var c := d * ((l - 0.105) / l)
				if i == 1:
					ribbon[i] -= c
				else:
					ribbon[i] -= c * 0.72
					ribbon[i - 1] += c * 0.28
	for i in ribbon.size():
		ribbon[i].y = maxf(ribbon[i].y, 0.13)
	if not Sport.draw_anim:
		return
	rib_mesh.clear_surfaces()
	rib_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in ribbon.size():
		var d := (ribbon[mini(i + 1, ribbon.size() - 1)] - ribbon[maxi(i - 1, 0)]).normalized()
		var s := d.cross((cam.position - ribbon[i]).normalized())
		s = (s.normalized() if s.length() > 0.01 else Vector3.UP).lerp(Vector3.UP, 0.4).normalized() * 0.034
		var col := Hud.CORAL.lerp(Hud.GOLD, i / 46.0) if i % 12 < 9 else Color.WHITE
		for k: float in [-1.0, 1.0]:
			rib_mesh.surface_set_color(col)
			rib_mesh.surface_set_normal(Vector3.UP)
			rib_mesh.surface_add_vertex(ribbon[i] + s * k)
	rib_mesh.surface_end()


# ------------------------------------------------------------------ barra

func _on_bar(phi: float, roll: float, dy := 0.0, r: Dictionary = {}) -> void:
	var a := A()
	var br: Array = bars[on_bar]
	var o := Vector3(0, br[0], br[1])
	var d := Vector3(0, -cos(deg_to_rad(phi)), -sin(deg_to_rad(phi)))
	a.position = o + d * (body_L + dy)
	var g := Air_open() if r.is_empty() else r
	g["rot"] = Vector3(phi, 0, 0)
	g["roll"] = roll
	g["tl"] = Vector3(-8.0 * cos(deg_to_rad(phi)), 1, 0) if r.is_empty() else g["tl"]
	g["tr"] = g["tl"] if r.is_empty() else g["tr"]
	a.set_rig(g, 0.05)
	a.grip = [1.0, 1.0]


## Ângulo do gigante no tempo u (0 = pendurado embaixo): mais rápido embaixo, lento em cima.
func _giant(u: float) -> float:
	return 360.0 * u + 26.0 * sin(TAU * u)


func _bar_tick() -> void:
	var a := A()
	if cur < 0:
		_on_bar(-90.0 * smoothstep(0.0, 1.0, rh.pos / 4.0) * sin(clampf(rh.pos / 4.0, 0, 1) * PI) , 0.0)
		return
	var e: Dictionary = E[cur]
	var u := (rh.pos - float(e["b0"])) / 4.0
	var c := str(e["c"])
	var ph := _giant(minf(u, 1.0))
	var roll := 0.0
	match c:
		"gigante":
			_on_bar(ph, 0.0)
		"pirueta":
			_on_bar(ph, 360.0 * smoothstep(0.36, 0.64, u))
		"tkatchev", "kovacs":
			_release(u, e, c == "kovacs")
		"troca":
			_switch(u, e)
		"saida":
			_dismount(u, e)
	if u >= 0.0 and not e.has("som"):
		e["som"] = 1
		Sfx.play("barra", 0.35, 1.0 + rng.randf() * 0.1)


func _release(u: float, e: Dictionary, saltos: bool) -> void:
	var a := A()
	var u0 := 0.29
	var u1 := 0.74
	if u < u0:
		_on_bar(_giant(u), 0.0)
		return
	if u > u1:
		if not e.has("pega"):
			e["pega"] = 1
			Sfx.play("barra", 0.6)
			Fx.at(fx, a.position + Vector3(0, body_L, 0))
		_on_bar(lerpf(260.0, 360.0, pow((u - u1) / (1.0 - u1), 1.25)), 0.0)
		return
	var w := (u - u0) / (u1 - u0)
	var br: Array = bars[on_bar]
	var o := Vector3(0, br[0], br[1])
	var p0 := _pt(_giant(u0))
	var p1 := _pt(260.0)
	var y := lerpf(p0.y, p1.y, w) + (3.2 if saltos else 2.5) * w * (1.0 - w) * 1.35
	a.position = Vector3(0, maxf(y, 0), lerpf(p0.z, p1.z, w))
	var pike := {"hip": Vector3.ZERO, "spine": Vector3(38, 0, 0), "head": Vector3(-10, 0, 0), "al": Vector3(105, 24, 0), "ar": Vector3(105, 24, 0), "el": 4.0, "er": 4.0, "tl": Vector3(95, 38, 0), "tr": Vector3(95, 38, 0), "kl": 0.0, "kr": 0.0, "alk": 55.0, "ark": 55.0}
	if saltos:
		pike = {"hip": Vector3.ZERO, "spine": Vector3(50, 0, 0), "head": Vector3(26, 0, 0), "al": Vector3(62, 8, 0), "ar": Vector3(62, 8, 0), "el": 58.0, "er": 58.0, "tl": Vector3(126, 5, 0), "tr": Vector3(126, 5, 0), "kl": 132.0, "kr": 132.0, "alk": 50.0, "ark": 50.0}
	var r := Moves.mix(Air_open(), pike, sin(clampf(w * 1.05, 0, 1) * PI))
	var a0 := _giant(u0)
	r["rot"] = Vector3(lerpf(a0, 260.0 + (720.0 if saltos else 0.0) - (0.0 if saltos else 0.0), w) if saltos else a0 + (260.0 - a0) * w - 60.0 * sin(w * PI), 0, 0)
	a.set_rig(r, 0.05)
	if w > 0.2 and not e.has("ah"):
		e["ah"] = 1
		hype = maxf(hype, 0.5)


func _pt(phi: float) -> Vector3:
	var br: Array = bars[on_bar]
	return Vector3(0, br[0], br[1]) + Vector3(0, -cos(deg_to_rad(phi)), -sin(deg_to_rad(phi))) * body_L


func _switch(u: float, e: Dictionary) -> void:
	var a := A()
	if u < 0.25:
		_on_bar(_giant(u), 0.0)
		return
	if u < 0.65:
		var w := (u - 0.25) / 0.40
		if not e.has("p"):
			e["p"] = a.position
			e["de"] = on_bar
		on_bar = 1 - int(e["de"])
		var q := _pt(300.0)
		var p: Vector3 = e["p"]
		a.position = p.lerp(q, w) + Vector3(0, 3.6 * w * (1.0 - w), 0)
		var r := Moves.mix(Air_open(), {"hip": Vector3.ZERO, "spine": Vector3(30, 0, 0), "head": Vector3(0, 0, 0), "al": Vector3(120, 20, 0), "ar": Vector3(120, 20, 0), "el": 4.0, "er": 4.0, "tl": Vector3(70, 20, 0), "tr": Vector3(70, 20, 0), "kl": 0.0, "kr": 0.0, "alk": 55.0, "ark": 55.0}, sin(w * PI))
		r["rot"] = Vector3(lerpf(_giant(0.25), 300.0, w), 180.0 * smoothstep(0.1, 0.9, w) * 0.0, 0)
		a.set_rig(r, 0.05)
		return
	if not e.has("pega"):
		e["pega"] = 1
		Sfx.play("barra", 0.6)
	_on_bar(lerpf(300.0, 360.0, (u - 0.65) / 0.35), 0.0)


func _dismount(u: float, e: Dictionary) -> void:
	var a := A()
	if u < 0.28:
		_on_bar(_giant(u), 0.0)
		return
	var w := (u - 0.28) / 0.72
	if not e.has("p"):
		e["p"] = a.position
		a.grip = [0.2, 0.2]
	var p: Vector3 = e["p"]
	var a0 := _giant(0.28)
	if w < 1.0:
		var q := Vector3(0, 0.2 + a.hip_h * 0.9, p.z - 1.9)
		a.position = p.lerp(q, w) + Vector3(0, 6.2 * w * (1.0 - w), 0)
		var r := Moves.mix(Air_open(), {"hip": Vector3.ZERO, "spine": Vector3(-4, 0, 0), "head": Vector3(4, 20, 0), "al": Vector3(60, -10, 0), "ar": Vector3(60, -10, 0), "el": 110.0, "er": 110.0, "tl": Vector3(-6, 0, 0), "tr": Vector3(-6, 0, 0), "kl": 0.0, "kr": 0.0, "alk": 55.0, "ark": 55.0}, sin(w * PI))
		r["rot"] = Vector3(lerpf(a0, 720.0, w), 0, 0)
		r["roll"] = 360.0 * smoothstep(0.15, 0.85, w)
		a.set_rig(r, 0.05)
	else:
		if not e.has("land"):
			e["land"] = 1
			Sfx.play("queda", 0.7)
			Fx.at(fx, Vector3(0, 0.3, p.z - 1.9))
		var d := smoothstep(1.0, 1.3, w)
		a.position = Vector3(0, 0.2, p.z - 1.9)
		a.set_rig({"hip": Vector3(0, a.hip_h * lerpf(0.6, 0.99, d), -0.1 * (1 - d)), "spine": Vector3(34 * (1 - d), 0, 0), "al": Vector3(lerpf(80, 168, d), 15, 0), "ar": Vector3(lerpf(80, 168, d), 15, 0), "fl": Vector3(0.10, 0.085, 0), "fr": Vector3(-0.10, 0.085, 0)}, 0.08)


# ------------------------------------------------------------------ nado artístico

func _slot(i: int, f: int) -> Vector3:
	var n := team.size()
	match f % 4:
		0:
			var a := TAU * i / n
			return Vector3(cos(a) * 2.6, 0, sin(a) * 2.6)
		1:
			return Vector3((i % 4 - 1.5) * 1.7 + (0.85 if i >= 4 else 0.0), 0, -1.1 if i < 4 else 1.1)
		2:
			var s := -1.0 if i % 2 == 0 else 1.0
			return Vector3(s * (0.6 + (i / 2) * 1.15), 0, 2.0 - (i / 2) * 1.35)
		_:
			return Vector3((i - 3.5) * 1.35, 0, sin(i * 0.9) * 0.4)


func _swim(dt: float) -> void:
	var e: Dictionary = E[maxi(cur, 0)]
	var c := str(e["c"])
	var L := float(e["b1"]) - float(e["b0"])
	var u := clampf((rh.pos - float(e["b0"])) / L, 0, 1)
	var env := smoothstep(0.0, 0.2, u) * (1.0 - smoothstep(0.82, 1.0, u))
	for i in team.size():
		var a := team[i]
		var lag := (0.0 if i == 0 else (1.0 - last_q) * 0.05 * (1 + i % 3))
		var uu := clampf(u - lag * 0.2, 0, 1)
		var ee := smoothstep(0.0, 0.2, uu) * (1.0 - smoothstep(0.82, 1.0, uu))
		var p0 := _slot(i, maxi(cur - 1, 0))
		var p1 := _slot(i, maxi(cur, 0))
		var p := p0.lerp(p1, smoothstep(0.0, 0.45, u))
		var bt := rh.pos * PI
		var base := {"hip": Vector3(0, -0.52 + 0.03 * sin(bt), 0), "spine": Vector3(-4, 0, 0), "head": Vector3(-10, 0, 0), "al": Vector3(35, 60, 0), "ar": Vector3(35, 60, 0), "el": 60.0, "er": 60.0, "tl": Vector3(65, 30, 0), "tr": Vector3(65, 30, 0), "kl": 80.0 + 30 * sin(t * 9), "kr": 80.0 - 30 * sin(t * 9), "alk": 20.0, "ark": 20.0}
		var r := base
		var yw := 0.0
		if c in ["bracos", "impulso"] or cur < 0:
			var s := sin(bt)
			var hi := 60.0 + 55.0 * sin(bt * 0.5)
			r = base.duplicate()
			if cur >= 0:
				r["al"] = Vector3(120 + 50 * s, 25 + 20 * s, 0)
				r["ar"] = Vector3(120 - 50 * s if c == "bracos" else 120 + 50 * s, 25 + 20 * s, 0)
				r["el"] = 20.0 + 20 * absf(s)
				r["er"] = 20.0 + 20 * absf(s)
				r["head"] = Vector3(-10, 20 * s, 0)
			if c == "impulso":
				var j := sin(clampf((uu - 0.3) / 0.35, 0, 1) * PI)
				r["hip"] = Vector3(0, -0.52 - 0.25 * sin(clampf(uu / 0.3, 0, 1) * PI) + 0.62 * j, 0)
				r["al"] = Vector3(lerpf(70, 176, j), 10, 0)
				r["ar"] = r["al"]
				if j > 0.1 and not e.has("s%d" % i):
					e["s%d" % i] = 1
					Fx.at(fxs[i], p + Vector3(0, -0.05, 0))
					water.bate(Vector3(p.x, -0.12, p.z), 0.7, 0.35)
					if i == 0:
						Sfx.play("mergulho", 0.4)
		elif c in ["vertical", "espacate"]:
			var open := sin(clampf((uu - 0.3) / 0.45, 0, 1) * PI) if c == "espacate" else 0.0
			var bend := sin(clampf((uu - 0.35) / 0.3, 0, 1) * PI) if c == "vertical" else 0.0
			var inv := base.duplicate()
			inv["hip"] = Vector3(0, -0.10, 0)
			inv["rot"] = Vector3(180, 0, 0)
			inv["spine"] = Vector3(-4, 0, 0)
			inv["head"] = Vector3(0, 0, 0)
			inv["al"] = Vector3(20, 50, 0)
			inv["ar"] = Vector3(20, 50, 0)
			inv["tl"] = Vector3(86 * open, 0, 0)
			inv["tr"] = Vector3(-72 * open, 0, 0)
			inv["kl"] = 0.0
			inv["kr"] = 95.0 * bend
			if bend > 0.0:
				inv["tr"] = Vector3(50 * bend, 0, 0)
			inv["alk"] = 60.0
			inv["ark"] = 60.0
			base["rot"] = Vector3.ZERO
			r = Moves.mix(base, inv, ee)
			yw = 360.0 * smoothstep(0.45, 0.85, u) * (1.0 if c == "vertical" else 0.5)
		else:
			# boiando de costas
			var back := base.duplicate()
			back["hip"] = Vector3(0, -0.16, 0)
			back["rot"] = Vector3(-88, 0, 0)
			back["spine"] = Vector3(-4, 0, 0)
			back["head"] = Vector3(6, 0, 0)
			var leg := clampf(sin(bt * 0.5) * 1.4, 0, 1) if c == "bale" else 0.0
			var spread := 28.0 if c == "estrela_n" else 2.0
			back["al"] = Vector3(170 if c == "estrela_n" else 20, 30 if c == "estrela_n" else 40, 0)
			back["ar"] = back["al"]
			back["el"] = 6.0
			back["er"] = 6.0
			back["tl"] = Vector3(88 * leg, spread, 0)
			back["tr"] = Vector3(0, spread, 0)
			back["kl"] = 0.0
			back["kr"] = 0.0
			back["alk"] = 60.0
			back["ark"] = 60.0
			base["rot"] = Vector3.ZERO
			r = Moves.mix(base, back, ee)
		a.position = p + Vector3(0, -0.16, 0)
		if Sport.draw_anim:
			water.nadador(Vector3(p.x, -0.12, p.z), Vector3(sin(t * 1.3 + i), 0, cos(t * 1.3 + i)) * 0.5, 0.5, 0.25)
		if c == "estrela_n":
			# cabeças para o centro
			var ang := rad_to_deg(atan2(p.x, p.z))
			a.rotation_degrees.y = lerpf(0.0, wrapf(ang, -180, 180), env)
		else:
			a.rotation_degrees.y = yw
		a.set_rig(r, 0.12)
	if dt > 0.0:
		pops += 1


# ------------------------------------------------------------------ câmera, grafismo e resultado

func _cams(_dt: float) -> void:
	var a := A()
	match kind:
		"nado":
			var s := maxi(cur, 0) % 3
			var o: Vector3 = [Vector3(-3.5, 2.6, 7.0), Vector3(4.5, 1.7, 6.0), Vector3(0.5, 5.5, 6.0)][s]
			cam.to(o, Vector3(0, 0.15, 0), 36, 1.6)
		"barra", "paralelas":
			var p := a.position
			if cur == E.size() - 1 and end_t < 0.0:
				cam.to(Vector3(5.6, 2.0, -1.4), Vector3(0, lerpf(1.8, p.y, 0.5), lerpf(-0.5, p.z, 0.8)), 46, 5.0)
			elif end_t >= 0.0:
				cam.to(p + Vector3(2.6, 1.3, -2.4), p + Vector3(0, 0.95, 0), 40, 3.0)
			else:
				cam.to(Vector3(5.9, 2.3, 2.2), Vector3(0, lerpf(2.7, p.y, 0.28), 0.0 if kind == "barra" else 0.8), 40 if kind == "barra" else 44, 3.0)
		_:
			var h := a.pose.hip * a.hip_h if a.root_motion else Vector3.ZERO
			var p := a.position + a.basis * Vector3(h.x, 0, h.z)
			p.y = 0.1 if kind != "trave" else 1.0
			var o := Vector3(4.2, 1.5, 4.2) if kind != "trave" else Vector3(3.9, 0.9, 1.7)
			if kind != "trave" and cur >= 0 and cur % 2 == 1:
				o = Vector3(-4.4, 1.5, 5.0)
			cam.to(p + o, p + Vector3(0, 1.0 if kind != "trave" else 0.75, 0), 33 if kind != "fita" else 38, 3.2)


func _score() -> Array:
	var n := 0
	for e: Dictionary in E:
		n += 1
	var top := 0.0
	for e: Dictionary in E:
		top += float(e["v"])
	var D := lerpf(3.2, 6.4, diff / maxf(top, 0.1))
	var X := clampf(9.6 - exec * 0.55, 3.0, 9.7)
	return [D, X, D + X]


func _finish() -> void:
	var s := _score()
	var rows: Array = []
	for i in people.size():
		var v: float = s[2]
		if i != me:
			v = lerpf(span[0], span[1], clampf((power(i) - 0.35) / 0.65, 0, 1.05)) + rng.randfn(-0.05, 0.2)
			if rng.randf() < 0.1:
				v -= 1.0
		rows.append({"p": people[i], "valor": v, "txt": Sport.num(v, 3)})
	Sfx.music("", 1.0)
	hud.say(Sport.num(s[2], 3), "Dificuldade %s · execução %s" % [Sport.num(s[0], 1), Sport.num(s[1], 3)], Hud.GOLD, 3.0)
	cheer(0.8)
	finish(Sport.rank(rows), 3.4)


func _hud(h: Hud) -> void:
	if phase == "fim":
		if pt > 1.2:
			h.board(str(ev["prova"]), results)
		return
	if phase != "play":
		return
	var s := _score()
	h.clock(Sport.num(s[2] if cur > 0 else 0.0, 2) if end_t >= 0 else "%d%%" % int(100.0 * sum_q / maxf(1, cnt)), "ACERTO" if end_t < 0 else "NOTA")
	h.name_card(P(), "", str(E[maxi(cur, 0)]["n"]), 48.0, 60.0)
	if end_t < 0.0:
		rh.draw(h, h.H - 96.0)
	if kind == "trave" and end_t < 0.0:
		var r := Rect2(h.W * 0.5 - 220, h.H - 200, 440, 16)
		h.rect(r.grow(5), Color(Hud.NAVY, 0.85), 9)
		h.rect(Rect2(r.position.x + 140, r.position.y, 160, 16), Color(Hud.TEAL, 0.6), 4)
		h.draw_circle(Vector2(h.W * 0.5 + clampf(lean, -1, 1) * 215, r.position.y + 8), 13, Color.WHITE if absf(lean) < 0.6 else Hud.CORAL, true, -1, true)
		h.text(Vector2(h.W * 0.5, h.H - 216), "EQUILÍBRIO  ◀ ▶", 20, Hud.WHITE, "destaque", 0, 5)


func _bot(_dt: float) -> void:
	rh.bot(0.86, rng)
	if kind == "trave":
		Ctl.bot_dir.x = -clampf(lean * 3.0 + leanv * 1.4, -1, 1)
