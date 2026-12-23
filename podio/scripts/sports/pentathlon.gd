extends "res://scripts/sports/fencing.gd"
## Pentatlo moderno, no formato com obstáculos: esgrima de um toque contra todos, 70 m com
## obstáculos, 200 m livre e laser run (corrida com tiro). Os pontos das três primeiras definem
## quem larga na frente no fim, e quem cruza primeiro ganha.

const LEGS := ["ESGRIMA", "OBSTÁCULOS", "NATAÇÃO", "LASER RUN"]
const SUBS := ["Um toque decide cada assalto, contra os sete rivais", "Seis obstáculos, valendo tempo", "200 m livre", "Três voltas e três séries de cinco alvos"]
# pista de obstáculos: s ao longo dela, z = s + OZ
const OZ := -33.0
const OX := 27.0
const OL := 2.7
const OB := [["degraus", 6.0], ["muro", 17.0], ["argolas", 22.0], ["trave", 34.0], ["barras", 45.0], ["rampa", 57.0]]
const STEP := 1.4
const RING0 := 23.0
const RING := 1.9
const PIVOT := 4.7
const ROPE := 1.9
const BAR0 := 45.6
const BAR := 0.5
const BARS := 12
const BAR_Y := 2.62
const WALL := 1.45
const RR := 3.3                    # raio da rampa curva
const TOP := 3.3
# piscina
const PC := Vector3(-41, 1.38, 4)
const PL := 25.0
const PW := 2.0
const SWK := 4.0                   # um segundo na tela vale quatro no relógio
# volta do laser run
const RL := 13.0
const RAD := 9.5
const LAP := 4.0 * RL + TAU * RAD
const RANGE := 4.6
const LZK := 8.0
const SHOTS := 3

var leg := 0
var mode := "jogo"                 # jogo ou troca (quadro de pontos)
var mt := 0.0
var total: Array[int] = []
var part: Array = []               # pontos de cada parte: [esgrima, obstáculos, natação, laser]
var wins: Array[int] = []
var order: Array = []              # adversários da esgrima
var bout := 0
var O: Array = []                  # corredores nos obstáculos
var S: Array = []                  # nadadores
var L: Array = []                  # laser run
var clk := 0.0
var rings: Array = []              # argolas por raia
var buzz: Array = []
var water: AguaPiscina
var rh: Rhythm
var my_q := 0.7
var turn := -1.0
var aimp := Vector2.ZERO
var sway := Vector2.ZERO
var flash := 0.0
var spots: Array = []              # luzes dos alvos por estação
var splash: Array = []
var cap := 0.0


func _casting() -> Array:
	var out: Array = []
	for k: String in ["remo", "esgrima", "natacao"]:
		for p: Dictionary in people:
			out.append([p, k])
	return out


func _suit(i: int) -> Athlete:
	return ath[i]


func _swimmer(i: int) -> Athlete:
	return ath[2 * people.size() + i]


# ------------------------------------------------------------------ cenário

func _setup() -> void:
	hype_base = 0.3
	intro_len = 6.5
	stage = "b"
	var n := people.size()
	for i in n:
		total.append(0)
		wins.append(0)
		part.append([0, 0, 0, 0])
		if i != me:
			order.append(i)
	for i in range(order.size() - 1, 0, -1):
		var j := rng.randi() % (i + 1)
		var tmp: int = order[i]
		order[i] = order[j]
		order[j] = tmp
	var ceu := Stage.sky(self, "tarde", -118.0)
	Stage.ground(self, "mato", Vector2(900, 900), Vector3(0, -0.06, 0))
	Stage.ground(self, "grama", Vector2(118, 82), Vector3(-9, -0.02, 0))
	_stands()
	_piste()
	_course()
	_pool(ceu["sun"])
	_loop()
	Stage.hills(self, 420.0, 70.0)
	Stage.skyline(self, Vector3(-120, 0, -330), 420)
	fx = Fx.burst(self, "faisca", 24)
	for i in n:
		_equip(ath[n + i], 0 if i == me else 1)
		(ath[n + i].get_meta("arma") as Node3D).visible = false
		Gear.goggles(_swimmer(i))
		var g := _laser_gun()
		_suit(i).add_child(g)
		_suit(i).set_meta("laser", g)
		g.visible = false
	_start_fence()
	_show_leg()


func _stands() -> void:
	var o := {"seat": Color("#c8452e"), "seat2": Color("#e08a2c"), "base": 1.3, "fill": 0.9}
	for k: Array in [[Vector3(38, 0, 41), Vector3(-56, 0, 41), 11], [Vector3(-56, 0, -36), Vector3(40, 0, -36), 13], [Vector3(41, 0, -34), Vector3(41, 0, 38), 11], [Vector3(-60, 0, 38), Vector3(-60, 0, -34), 11]]:
		o["seed"] = int((k[0] as Vector3).x) + 77
		Stage.stand(self, k[0], k[1], k[2], o.merged({"inv": true}))
	Stage.boards(self, Vector3(-56, 0, -35.2), Vector3(40, 0, -35.2), 1.0, 0)
	Stage.boards(self, Vector3(38, 0, 40.2), Vector3(-56, 0, 40.2), 1.0, 1)
	Stage.boards(self, Vector3(40.2, 0, -34), Vector3(40.2, 0, 38), 1.0, 2)
	Stage.boards(self, Vector3(-59.2, 0, 38), Vector3(-59.2, 0, -34), 1.0, 3)
	var cs: Array = []
	for p: Dictionary in people:
		cs.append(p["pais"])
	Stage.flags(self, Vector3(-14, 0, 28), Vector3(4, 0, 0), cs, 7.0)
	var tr: Array = []
	for i in 26:
		tr.append(Vector3(-80 + i * 6.4 + rng.randf() * 3.0, 0, -58 - rng.randf() * 20.0))
	Stage.trees(self, tr, "arvore", 4)


func _piste() -> void:
	Stage.patch(self, "liso", Venues.oval(RL, RAD - 1.6), 0.0, {"col": Color("#22305f"), "col2": Color("#22305f")})
	var b := Build.new()
	b.color(Stage.NAVY, 0.6)
	b.box(Vector3(0, 0.14, 0), Vector3(18.6, 0.28, 3.4))
	b.color(Stage.CORAL, 0.5)
	b.box(Vector3(0, 0.284, 0), Vector3(18.6, 0.01, 3.4))
	b.color(Color("#c9ced8"), 0.35)
	b.box(Vector3(0, 0.292, 0), Vector3(14.0, 0.012, 1.7))
	add_child(b.node())
	var it: Array = []
	for x: float in [-7.0, -5.0, -2.0, 0.0, 2.0, 5.0, 7.0]:
		it.append(["l", x, -0.85, x, 0.85])
	Stage.lines(self, it, 0.06, Color("#1b2244"), 0.302)
	Stage.label(self, "PÓDIO 2028", Vector3(0, 0.29, 1.3), 0.45, Color.WHITE, Vector3(-90, 0, 0))
	for i in 2:
		var m := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(1.4, 0.55, 0.3)
		m.mesh = bm
		m.position = Vector3(-1.1 if i == 0 else 1.1, 0.75, -2.3)
		var sm := StandardMaterial3D.new()
		sm.albedo_color = Color("#30343f")
		sm.emission_enabled = true
		sm.emission = Color("#ff2a2a") if i == 0 else Color("#2aff5a")
		sm.emission_energy_multiplier = 0.0
		m.material_override = sm
		add_child(m)
		lamps.append(sm)


func _lane_x(k: int) -> float:
	return OX + (k + 0.5) * OL


func _course() -> void:
	Stage.ground(self, "liso", Vector2(OL * 4 + 1.6, 72), Vector3(OX + OL * 2, 0.0, 0.5), {"col": Color("#27408f"), "col2": Color("#223a84")})
	var it: Array = []
	for k in 5:
		it.append(["l", OX + k * OL, OZ - 1.0, OX + k * OL, OZ + 57.0])
	it.append(["l", OX, OZ, OX + OL * 4, OZ])
	Stage.lines(self, it, 0.06, Color("#ffffff"), 0.012)
	var b := Build.new()
	var steel := Color("#d9dde6")
	for k in 4:
		var x := _lane_x(k)
		# colchões
		b.color(Color("#1f6fc0"), 0.8)
		for q: Array in [[5.2, 13.2], [22.6, 31.0], [33.6, 41.4], [45.0, 52.4]]:
			b.box(Vector3(x, 0.05, OZ + (float(q[0]) + float(q[1])) * 0.5), Vector3(OL - 0.18, 0.1, float(q[1]) - float(q[0])))
		# degraus inclinados
		for j in 5:
			var sg := 1.0 if j % 2 == 0 else -1.0
			var c := Vector3(x + sg * 0.55, 0.30, OZ + 6.0 + j * STEP)
			b.color(Color("#f3b32c") if j % 2 == 0 else Color("#e8553c"), 0.6)
			b.box(c, Vector3(0.72, 0.5, 0.7), Basis(Vector3.BACK, sg * 0.42))
		# muro
		b.color(Color("#e8553c"), 0.6)
		b.box(Vector3(x, WALL * 0.5, OZ + 17.0), Vector3(OL - 0.3, WALL, 0.34))
		b.color(Color("#f6f7fa"), 0.6)
		b.box(Vector3(x, WALL - 0.04, OZ + 17.0), Vector3(OL - 0.28, 0.1, 0.38))
		# trave
		b.color(Color("#f3b32c"), 0.6)
		b.box(Vector3(x, 0.55, OZ + 37.5), Vector3(0.16, 0.14, 7.2))
		b.color(steel, 0.35)
		for q: float in [34.4, 37.5, 40.6]:
			b.box(Vector3(x, 0.27, OZ + q), Vector3(0.5, 0.5, 0.12))
		# escada horizontal
		for sg: float in [-1.0, 1.0]:
			b.color(Color("#2a3350"), 0.4)
			b.cyl(Vector3(x + sg * 0.62, BAR_Y, OZ + 45.0), Vector3(x + sg * 0.62, BAR_Y, OZ + 52.0), 0.035)
			for q: float in [45.0, 52.0]:
				b.cyl(Vector3(x + sg * 0.62, 0, OZ + q), Vector3(x + sg * 0.62, BAR_Y, OZ + q), 0.045)
		b.color(Color("#f3b32c"), 0.35)
		for j in BARS:
			b.cyl(Vector3(x - 0.62, BAR_Y, OZ + BAR0 + j * BAR), Vector3(x + 0.62, BAR_Y, OZ + BAR0 + j * BAR), 0.02, 8)
		# rampa curva e plataforma da chegada
		var seg := 14
		b.color(Color("#f6f7fa"), 0.45)
		for j in seg:
			var a0 := deg_to_rad(78.0) * j / seg
			var a1 := deg_to_rad(78.0) * (j + 1) / seg
			var w := OL * 0.5 - 0.02
			b.color(Color("#f6f7fa") if j < seg - 2 else Color("#e8553c"), 0.45)
			b.quad(Vector3(x + w, RR * (1 - cos(a1)), OZ + 57 + RR * sin(a1)), Vector3(x - w, RR * (1 - cos(a1)), OZ + 57 + RR * sin(a1)), Vector3(x - w, RR * (1 - cos(a0)), OZ + 57 + RR * sin(a0)), Vector3(x + w, RR * (1 - cos(a0)), OZ + 57 + RR * sin(a0)))
	var ez := OZ + 57 + RR * sin(deg_to_rad(78.0))
	var ey := RR * (1 - cos(deg_to_rad(78.0)))
	b.color(Color("#e8553c"), 0.5)
	b.box(Vector3(OX + OL * 2, (ey + TOP) * 0.5, ez + 0.06), Vector3(OL * 4, TOP - ey, 0.12))
	b.color(Stage.NAVY, 0.6)
	b.box(Vector3(OX + OL * 2, TOP - 0.1, ez + 1.6), Vector3(OL * 4 + 0.3, 0.2, 3.1))
	for sg: float in [0.0, 1.0]:
		b.box(Vector3(OX + sg * OL * 4, TOP * 0.5, ez + 1.6), Vector3(0.2, TOP, 3.1))
	b.box(Vector3(OX + OL * 2, TOP * 0.5, ez + 3.1), Vector3(OL * 4 + 0.3, TOP, 0.12))
	# estrutura das argolas
	b.color(Color("#2a3350"), 0.4)
	for q: float in [22.2, 29.6]:
		for sg: float in [0.0, 1.0]:
			b.cyl(Vector3(OX + sg * OL * 4, 0, OZ + q), Vector3(OX + sg * OL * 4, PIVOT + 0.25, OZ + q), 0.09)
		Stage.truss(b, Vector3(OX, PIVOT + 0.3, OZ + q), Vector3(OX + OL * 4, PIVOT + 0.3, OZ + q), 0.4, 0.035)
	for k in 5:
		b.cyl(Vector3(OX + k * OL, PIVOT + 0.2, OZ + 22.2), Vector3(OX + k * OL, PIVOT + 0.2, OZ + 29.6), 0.05)
	for j in 4:
		b.cyl(Vector3(OX, PIVOT, OZ + RING0 + j * RING), Vector3(OX + OL * 4, PIVOT, OZ + RING0 + j * RING), 0.04)
	# pórtico da largada
	for sg: float in [0.0, 1.0]:
		b.cyl(Vector3(OX + sg * OL * 4, 0, OZ - 3.4), Vector3(OX + sg * OL * 4, 3.6, OZ - 3.4), 0.09)
	b.color(Stage.CORAL, 0.5)
	b.box(Vector3(OX + OL * 2, 3.7, OZ - 3.4), Vector3(OL * 4 + 0.3, 0.7, 0.16))
	add_child(b.node())
	Stage.label(self, "OBSTÁCULOS", Vector3(OX + OL * 2, 3.7, OZ - 3.5), 0.5, Color.WHITE, Vector3(0, 180, 0))
	for k in 4:
		var rr: Array = []
		for j in 4:
			var g := Build.new()
			g.color(Color("#e9e4d6"), 0.8)
			g.cyl(Vector3.ZERO, Vector3(0, -ROPE + 0.2, 0), 0.014, 6)
			g.color(Color("#e8553c"), 0.4)
			g.ring(Vector3(0, -ROPE + 0.09, 0), 0.105, 0.017, Vector3(0, 0, 1), 22, 8)
			var nd := g.node()
			nd.position = Vector3(_lane_x(k), PIVOT, OZ + RING0 + j * RING)
			add_child(nd)
			rr.append({"n": nd, "a": 0.0, "v": 0.0, "held": false})
		rings.append(rr)
		var bz := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.22
		cm.bottom_radius = 0.26
		cm.height = 0.12
		bz.mesh = cm
		bz.position = Vector3(_lane_x(k), TOP + 0.95, ez + 1.5)
		var bm := StandardMaterial3D.new()
		bm.albedo_color = Color("#e3202c")
		bm.emission_enabled = true
		bm.emission = Color("#ff3a3a")
		bm.emission_energy_multiplier = 0.15
		bz.material_override = bm
		add_child(bz)
		buzz.append(bm)
		var pd := Build.new()
		pd.color(Color("#d9dde6"), 0.4)
		pd.cyl(Vector3(0, -0.95, 0), Vector3(0, -0.05, 0), 0.07)
		var pn := pd.node()
		pn.position = bz.position
		add_child(pn)


## Piscina montada acima do chão, com paredes em volta e deque.
func _pool(sun: DirectionalLight3D) -> void:
	var n := 8
	var hx := PL * 0.5
	var hz := n * PW * 0.5 + 0.4
	var y := PC.y + 0.12
	var b := Build.new()
	b.color(Color("#d6dde4"), 0.5)
	var ox := 2.4
	for r: Array in [[-hx - ox, -hz - ox, hx + ox, -hz], [-hx - ox, hz, hx + ox, hz + ox], [-hx - ox, -hz, -hx, hz], [hx, -hz, hx + ox, hz]]:
		b.quad(PC + Vector3(r[0], 0.12, r[1]), PC + Vector3(r[2], 0.12, r[1]), PC + Vector3(r[2], 0.12, r[3]), PC + Vector3(r[0], 0.12, r[3]))
	b.color(Color("#3aa7d8"), 0.4)
	var dn := Vector3(0, -y + 0.02, 0)
	var c := [PC + Vector3(-hx, 0.12, -hz), PC + Vector3(hx, 0.12, -hz), PC + Vector3(hx, 0.12, hz), PC + Vector3(-hx, 0.12, hz)]
	for i in 4:
		b.quad(c[i], c[(i + 1) % 4], c[(i + 1) % 4] + dn, c[i] + dn)
	b.color(Color("#48b4e0"), 0.4)
	b.quad(c[0] + dn, c[1] + dn, c[2] + dn, c[3] + dn)
	# parede de fora
	b.color(Stage.NAVY, 0.6)
	for s: float in [-1.0, 1.0]:
		b.box(Vector3(PC.x, y * 0.5 - 0.02, PC.z + s * (hz + ox)), Vector3(PL + 2 * ox, y, 0.12))
		b.box(Vector3(PC.x + s * (hx + ox), y * 0.5 - 0.02, PC.z), Vector3(0.12, y, 2 * (hz + ox)))
	b.color(Stage.TEAL, 0.5)
	for s: float in [-1.0, 1.0]:
		b.box(Vector3(PC.x, y - 0.12, PC.z + s * (hz + ox + 0.03)), Vector3(PL + 2 * ox, 0.16, 0.14))
	b.color(Color("#123a78"), 0.6)
	for k in n:
		var z := _pz(k)
		b.box(Vector3(PC.x, 0.03, z), Vector3(PL - 3.0, 0.02, 0.22))
		for s: float in [-1.0, 1.0]:
			b.box(Vector3(PC.x + s * (hx - 1.5), 0.03, z), Vector3(0.22, 0.022, 0.8))
	for k in n:
		var z := _pz(k)
		b.color(Color("#f2f4f8"), 0.5)
		b.box(Vector3(PC.x - hx - 0.42, y + 0.3, z), Vector3(0.62, 0.6, 0.55))
		b.color(Hud.CORAL, 0.5)
		b.box(Vector3(PC.x - hx - 0.40, y + 0.615, z), Vector3(0.6, 0.03, 0.5), Basis(Vector3.FORWARD, 0.1))
	for k in n + 1:
		var z := PC.z + (k - n * 0.5) * PW
		for i in 62:
			var x := PC.x - hx + 0.2 + (PL - 0.4) * (i + 0.5) / 62.0
			b.color(Color("#e8332e") if absf(x - PC.x) > hx - 4.0 else (Color("#2457c8") if i % 2 else Color("#ffffff")), 0.4)
			b.tube([Vector3(x - 0.17, PC.y + 0.01, z), Vector3(x + 0.17, PC.y + 0.01, z)], 0.05, 6)
	add_child(b.node())
	Stage.label(self, "PENTATLO MODERNO", Vector3(PC.x, 0.72, PC.z + hz + ox + 0.08), 0.8, Color.WHITE, Vector3.ZERO)
	for k in n:
		Stage.label(self, str(k + 1), Vector3(PC.x - hx - 0.74, y + 0.32, _pz(k)), 0.4, Hud.NAVY, Vector3(0, -90, 0), "numero")
		var f := Fx.burst(self, "agua", 40)
		f.one_shot = false
		f.explosiveness = 0.1
		f.lifetime = 0.5
		f.emitting = false
		splash.append(f)
	water = AguaPiscina.nova(self, Vector2(PL, 2.0 * hz), PC, {"sol": sun, "ceu": Color(0.62, 0.62, 0.66), "raias": range(n + 1).map(func(k: int) -> float: return PC.z + (k - n * 0.5) * PW)})
	water.sozinha = false


func _pz(k: int) -> float:
	return PC.z + (k - 3.5) * PW


func _loop() -> void:
	var a := Venues.oval(RL, RAD + 1.6)
	Stage.patch(self, "tartan", a, -0.005, {"col": Color("#c9593a"), "col2": Color("#b04a2f")})
	Stage.patch(self, "tartan", PackedVector2Array([Vector2(-9.5, -RAD - 1.4), Vector2(9.5, -RAD - 1.4), Vector2(9.5, -RAD - 6.6), Vector2(-9.5, -RAD - 6.6)]), 0.004, {"col": Color("#2f6fb8"), "col2": Color("#2a65aa")})
	var it: Array = []
	for r: float in [RAD - 1.55, RAD + 1.55]:
		it.append(["l", -RL, r, RL, r])
		it.append(["l", -RL, -r, RL, -r])
		it.append(["c", -RL, 0.0, r, 90.0, 270.0])
		it.append(["c", RL, 0.0, r, -90.0, 90.0])
	Stage.lines(self, it, 0.06, Color.WHITE, 0.01)
	Stage.lines(self, [["l", 0.0, RAD - 1.55, 0.0, RAD + 1.55]], 0.22, Color.WHITE, 0.014)
	var b := Build.new()
	for k in 8:
		var x := _st_x(k)
		b.color(Color("#f2f4f8"), 0.5)
		b.box(Vector3(x, 0.84, -RAD - RANGE - 0.62), Vector3(0.9, 0.05, 0.42))
		b.color(Color("#2a3350"), 0.5)
		for s: float in [-0.38, 0.38]:
			b.cyl(Vector3(x + s, 0, -RAD - RANGE - 0.62), Vector3(x + s, 0.83, -RAD - RANGE - 0.62), 0.022, 8)
		b.box(Vector3(x, 0.7, -RAD - RANGE - 10.0), Vector3(0.1, 1.4, 0.1))
		b.box(Vector3(x, 1.42, -RAD - RANGE - 10.0), Vector3(1.25, 0.42, 0.14))
	b.color(Stage.NAVY, 0.6)
	b.box(Vector3(0, 1.4, -RAD - RANGE - 11.2), Vector3(19, 2.8, 0.2))
	b.color(Stage.CORAL, 0.6)
	b.box(Vector3(0, 2.86, -RAD - RANGE - 11.2), Vector3(19, 0.14, 0.26))
	# pórtico da chegada
	b.color(Stage.NAVY, 0.6)
	for s: float in [-1.0, 1.0]:
		b.box(Vector3(0, 1.9, RAD + s * 1.95), Vector3(0.3, 3.8, 0.3))
	b.color(Stage.CORAL, 0.5)
	b.box(Vector3(0, 4.0, RAD), Vector3(0.36, 0.7, 4.2))
	add_child(b.node())
	Stage.label(self, "CHEGADA", Vector3(-0.2, 4.0, RAD), 0.52, Color.WHITE, Vector3(0, -90, 0))
	Stage.label(self, "MUNDIAIS 2028", Vector3(0, 2.25, -RAD - RANGE - 11.08), 0.7, Color.WHITE)
	var sp := SphereMesh.new()
	sp.radius = 0.085
	sp.height = 0.06
	for k in 8:
		Stage.label(self, str(k + 1), Vector3(_st_x(k), 0.35, -RAD - RANGE - 9.93), 0.42, Color.WHITE, Vector3.ZERO, "numero")
		var row: Array = []
		for j in 5:
			var m := MeshInstance3D.new()
			m.mesh = sp
			m.rotation.x = PI / 2
			m.position = Vector3(_st_x(k) + (j - 2) * 0.23, 1.42, -RAD - RANGE - 9.92)
			var sm := StandardMaterial3D.new()
			sm.albedo_color = Color("#0c0e14")
			sm.emission_enabled = true
			sm.emission = Color("#35ff6a")
			sm.emission_energy_multiplier = 0.0
			m.material_override = sm
			add_child(m)
			row.append(sm)
		spots.append(row)


func _st_x(k: int) -> float:
	return 7.0 - k * 2.0


func _laser_gun() -> Node3D:
	var b := Build.new()
	b.color(Color("#2a2d36"), 0.35)
	b.box(Vector3(0, 0.05, 0.1), Vector3(0.028, 0.032, 0.3))
	b.color(Stage.CORAL, 0.4)
	b.cyl(Vector3(0, 0.025, 0.02), Vector3(0, 0.025, 0.22), 0.013, 8)
	b.color(Color("#3a4a6a"), 0.6)
	b.box(Vector3(0, -0.015, -0.01), Vector3(0.036, 0.11, 0.05), Basis(Vector3.RIGHT, 0.25))
	return b.node()


# ------------------------------------------------------------------ andamento

func _play() -> void:
	hud.say(LEGS[0], SUBS[0], Hud.GOLD, 1.7)
	live = true
	mode = "jogo"
	_bout()


func _show_leg() -> void:
	var n := people.size()
	for i in n:
		_suit(i).visible = leg == 3 or (leg == 1 and int(O[i]["lane"]) >= 0)
		ath[n + i].visible = leg == 0
		_swimmer(i).visible = leg == 2


func _tick(dt: float) -> void:
	st_t += dt
	mt += dt
	if mode == "troca":
		if mt > 5.2 or (mt > 1.2 and Ctl.hit("a")):
			mode = "jogo"
			mt = 0.0
			leg += 1
			_enter()
		else:
			_troca_cam()
		return
	match leg:
		0: _fence(dt)
		1: _obst(dt)
		2: _swim_tick(dt)
		3: _laser(dt)


func _leg_done(vals: Array) -> void:
	for i in people.size():
		part[i][leg] = int(vals[i])
		total[i] += int(vals[i])
	note("fim de %s: %s, total %s" % [LEGS[leg], str(vals), str(total)])
	mode = "troca"
	mt = 0.0
	slow = 1.0
	hype = 0.6
	Sfx.play("ok", 0.5)


func _enter() -> void:
	hud.say(LEGS[leg], SUBS[leg], Hud.GOLD, 1.8)
	clk = 0.0
	st_t = 0.0
	match leg:
		1: _start_obst()
		2: _start_swim()
		3: _start_laser()
	_show_leg()


func _troca_cam() -> void:
	match leg:
		0: cam.to(Vector3(5.5, 3.2, 7.4), Vector3(0, 1.0, -0.5), 44, 1.2)
		1: cam.to(Vector3(OX - 7, 5.6, OZ + 54), Vector3(OX + 5, 3.4, OZ + 61.5), 46, 1.4)
		2: cam.to(PC + Vector3(4, 5.0, 15), PC, 46, 1.2)


func _table() -> Array:
	var rows: Array = []
	for i in people.size():
		rows.append({"p": people[i], "valor": total[i], "txt": str(total[i])})
	return Sport.rank(rows)


# ------------------------------------------------------------------ 1. esgrima

func _start_fence() -> void:
	var n := people.size()
	for i in n:
		if i == me:
			continue
		var k := order.find(i)
		var a := ath[n + i]
		a.position = Vector3(-5.4 + k * 1.8, 0, -4.3)
		a.rotation.y = 0.0
		a.play("parado", {"from": k * 0.7})
	foe = order[0]
	home = [ath[n + me]]
	away = [ath[n + foe]]
	_reset()


func _bout() -> void:
	foe = order[bout]
	away = [ath[people.size() + foe]]
	_reset()
	for i in 2:
		var a: Athlete = F[i]["a"]
		(a.get_meta("arma") as Node3D).visible = true
	st = "guarda"
	st_t = 0.0
	clock = 14.0
	pts = [0, 0]


func _fence(dt: float) -> void:
	for i in 2:
		lit[i] = maxf(0.0, lit[i] - dt)
		(lamps[i] as StandardMaterial3D).emission_energy_multiplier = 5.0 if lit[i] > 0.0 else 0.0
	match st:
		"guarda":
			if st_t > (1.9 if bout == 0 else 0.7):
				st = "luta"
				Sfx.play("apito", 0.3)
				hud.pop("ALLEZ!", Hud.GOLD, Vector2(hud.W * 0.5, hud.H * 0.34), 1.3)
		"luta":
			clock -= dt
			_player()
			_ai(dt)
			for i in 2:
				_move(i, dt)
				if st != "luta":
					break
			_hits()
			if clock <= 0.0 and st == "luta":
				_point(3, "SEM TOQUE")
		"toque":
			for i in 2:
				_move(i, dt)
			if st_t > 0.3:
				slow = 1.0
			if st_t > 1.25:
				_next_bout()
				return
	_pose()
	super._cams()


func _point(i: int, txt: String) -> void:
	# toque duplo não vale: volta à guarda
	st = "toque"
	st_t = 0.0
	slow = 0.35
	for k in 2:
		if i == 2 or i == k:
			lit[k] = 1.4
	if i < 2:
		pts[i] = 1
	Sfx.play("buzina", 0.6)
	Sfx.play("esgrima", 0.6)
	hud.pop("VITÓRIA" if i == 0 else ("DERROTA" if i == 1 else txt), Hud.GOLD if i != 1 else Hud.CORAL, Vector2(hud.W * 0.5, hud.H * 0.32), 1.7)
	cheer(0.6 if i == 0 else 0.35)
	note("assalto %d: %s" % [bout + 1, txt + " " + str(i)])


func _next_bout() -> void:
	if pts[0] == 0 and pts[1] == 0 and clock > 0.0:
		# duplo: repete o assalto com o tempo que resta
		var c := clock
		_bout()
		clock = maxf(c, 6.0)
		return
	if pts[0] == 1:
		wins[me] += 1
	elif pts[1] == 1:
		wins[foe] += 1
	var a: Athlete = away[0]
	(a.get_meta("arma") as Node3D).visible = false
	a.position = Vector3(-5.4 + bout * 1.8, 0, -4.3)
	a.rotation.y = 0.0
	a.play("parado")
	bout += 1
	if bout < order.size():
		_bout()
		return
	# os outros assaltos da rodada
	var n := people.size()
	for i in n:
		for j in range(i + 1, n):
			if i != me and j != me:
				wins[i if rng.randf() < clampf(0.5 + (power(i) - power(j)) * 0.9, 0.12, 0.88) else j] += 1
	var v: Array = []
	for i in n:
		v.append(250 + (wins[i] - 5) * 15)
	hud.say("%d VITÓRIAS" % wins[me], "em %d assaltos" % order.size(), Hud.GOLD, 1.8)
	(home[0].get_meta("arma") as Node3D).visible = false
	home[0].play("comemorar_pulo" if wins[me] > 3 else "parado", {"blend": 0.3})
	_leg_done(v)


# ------------------------------------------------------------------ 2. obstáculos

func _start_obst() -> void:
	O = []
	var lane := 1
	for i in people.size():
		var k := -1
		if i == me:
			k = 0
		elif lane < 4:
			k = lane
			lane += 1
		O.append({"lane": k, "s": -0.5, "v": 0.0, "st": "pronto", "t": 0.0, "o": 0, "k": 0, "y": 0.0, "dx": 0.0, "done": -1.0, "lean": 0.0, "lv": 0.0, "ph": 0.0, "q": -1.0, "press": "", "slip": 0.0, "side": "", "sub": "", "plan": 0.0, "from": 0.0, "nz": rng.randf() * 9.0, "react": rng.randf_range(0.1, 0.3)})
		_ob_pose(i)
	for m: StandardMaterial3D in buzz:
		m.emission_energy_multiplier = 0.15
	cam.cut(Vector3(OX - 4.6, 2.0, OZ + 3.4), Vector3(OX + 4.6, 1.2, OZ - 0.6), 48)
	st = "largada"


func _side_hit() -> String:
	if Ctl.hit("left") or (Ctl.pad and Ctl.hit("l")):
		return "left"
	if Ctl.hit("right") or (Ctl.pad and Ctl.hit("r")):
		return "right"
	return ""


func _obst(dt: float) -> void:
	if st == "largada":
		if st_t > 2.2:
			st = "corrida"
			clk = 0.0
			Sfx.play("buzina", 0.6)
			hud.pop("JÁ!", Hud.GOLD, Vector2(hud.W * 0.5, hud.H * 0.34), 1.8)
	else:
		clk += dt
		var all := true
		for i in people.size():
			_ob(i, dt)
			all = all and float(O[i]["done"]) > 0.0
		_ropes(dt)
		var dn: float = O[me]["done"]
		if dn > 0.0 and (all or clk > dn + 2.6) or clk > 75.0:
			var v: Array = []
			for i in people.size():
				var tt: float = O[i]["done"]
				if tt < 0.0:
					tt = clk + (60.0 - float(O[i]["s"])) / 2.2 + 1.0
				O[i]["done"] = tt
				v.append(maxi(200, roundi(330.0 - (tt - 24.0) * 3.0)))
			_leg_done(v)
			return
	for i in people.size():
		_ob_pose(i)
	_ob_cam()


func _go(r: Dictionary, s: String) -> void:
	r["st"] = s
	r["t"] = 0.0


func _fall(i: int, back: String) -> void:
	var r: Dictionary = O[i]
	r["back"] = back
	_go(r, "queda")
	r["falls"] = int(r.get("falls", 0)) + 1
	if i == me:
		hud.pop("CAIU! VOLTA AO OBSTÁCULO", Hud.CORAL)
		Sfx.play("queda", 0.7)
		Sfx.aww(0.4)
		cam.shake = 0.25


func _skill(i: int) -> float:
	return clampf(power(i) + rng.randfn(0.0, 0.16), 0.0, 1.0)


func _ob(i: int, dt: float) -> void:
	var r: Dictionary = O[i]
	var mine := i == me
	r["t"] = float(r["t"]) + dt
	var tt: float = r["t"]
	match r["st"]:
		"pronto":
			if clk > (0.05 if mine else float(r["react"])):
				_go(r, "corre")
		"corre":
			_ob_run(i, dt)
		"muro":
			var q: float = r["q"]
			var u := tt / lerpf(1.55, 0.62, q)
			r["s"] = lerpf(float(r["from"]), 18.3, u if q > 0.5 else smoothstep(0.0, 1.0, u))
			r["y"] = u
			if u >= 1.0:
				_leave(r, lerpf(2.6, 6.0, q))
				if mine:
					Sfx.play("passo", 0.6)
		"degraus":
			_steps(i, tt)
		"argolas":
			_rings(i, dt)
		"trave":
			_beam(i, dt)
		"barras":
			_bars(i, dt)
		"rampa":
			var q: float = r["q"]
			if r["sub"] == "sobe":
				if tt > 0.42:
					if q < 0.2:
						r["o"] = 5
						r["back"] = "corre"
						_go(r, "queda")
						r["slide"] = true
						if mine:
							hud.pop("NÃO ALCANÇOU A BORDA", Hud.CORAL)
							Sfx.play("queda", 0.6)
					else:
						r["sub"] = "puxa"
						r["t"] = 0.0
						if mine:
							Sfx.play("soco", 0.4)
			elif tt > lerpf(1.7, 0.7, q):
				_go(r, "botao")
		"botao":
			if tt > 0.34:
				r["done"] = clk
				_go(r, "fim")
				if int(r["lane"]) >= 0:
					(buzz[r["lane"]] as StandardMaterial3D).emission_energy_multiplier = 4.0
				if mine:
					Sfx.play("buzina", 0.6)
					var pos := 1
					for o: Dictionary in O:
						if float(o["done"]) > 0.0 and o != r:
							pos += 1
					hud.say(Sport.fmt_time(clk), "%dº tempo até agora" % pos, Hud.GOLD, 2.0)
					cheer(0.9 if pos == 1 else 0.6)
					note("obstáculos em %.2f, quedas %d" % [clk, int(r.get("falls", 0))])
		"queda":
			if r.has("slide"):
				r["s"] = maxf(53.0, float(r["s"]) - dt * 5.0)
			if tt > (1.25 if r["back"] != "corre" else 1.0):
				r.erase("slide")
				r["q"] = -1.0
				r["press"] = ""
				r["lean"] = 0.0
				r["lv"] = 0.0
				r["v"] = 0.0
				r["ph"] = -0.9
				if r["back"] == "argolas":
					r["sub"] = "vai"
					r["from"] = r["s"]
				_go(r, r["back"])


func _leave(r: Dictionary, v: float) -> void:
	r["v"] = v
	r["o"] = int(r["o"]) + 1
	r["q"] = -1.0
	r["y"] = 0.0
	r["k"] = 0
	r["press"] = ""
	r["sub"] = ""
	_go(r, "corre")


func _ob_run(i: int, dt: float) -> void:
	var r: Dictionary = O[i]
	var mine := i == me
	var top := (5.75 if mine else 5.35 + 0.5 * power(i)) * (0.97 + 0.05 * float(P(i)["forca"]))
	r["v"] = move_toward(float(r["v"]), top, dt * 7.5)
	r["s"] = float(r["s"]) + float(r["v"]) * dt
	var o: Array = OB[r["o"]]
	var gap := float(o[1]) - float(r["s"])
	match o[0]:
		"muro", "rampa":
			var ideal := 1.15 if o[0] == "muro" else 0.75
			if float(r["q"]) < 0.0:
				if mine:
					if Ctl.hit("a") and gap < 4.5:
						var e := absf(gap - ideal)
						r["q"] = clampf(1.0 - maxf(0.0, e - 0.22) / 1.3, 0.0, 1.0)
						var q: float = r["q"]
						hud.pop("PERFEITO" if q > 0.95 else ("BOM" if q > 0.5 else ("CEDO DEMAIS" if gap > ideal else "TARDE")), Hud.TEAL if q > 0.95 else (Hud.GOLD if q > 0.5 else Hud.CORAL))
				elif gap < ideal:
					r["q"] = clampf(0.45 + 0.6 * _skill(i), 0.0, 1.0)
			if (float(r["q"]) >= 0.0 and gap <= ideal) or gap < 0.35:
				if float(r["q"]) < 0.0:
					r["q"] = 0.1
					if mine:
						hud.pop("ATRASADO", Hud.CORAL)
				r["from"] = r["s"]
				r["sub"] = "sobe"
				_go(r, o[0])
				if mine:
					Sfx.play("vento_passa", 0.4)
		_:
			if gap <= (0.9 if o[0] == "degraus" else (0.0 if o[0] != "argolas" else 0.4)):
				r["k"] = 0
				r["from"] = r["s"]
				r["sub"] = "vai"
				r["ph"] = -0.9
				r["lean"] = 0.0
				r["lv"] = 0.0
				r["plan"] = 0.0
				r["press"] = ""
				_go(r, o[0])


func _steps(i: int, tt: float) -> void:
	var r: Dictionary = O[i]
	var k := int(r["k"])
	var want := "left" if (k + 1) % 2 == 0 else "right"
	if i == me:
		var h := _side_hit()
		if h != "" and tt > 0.10 and k < 4:
			r["press"] = h
	elif r["press"] == "" and k < 4:
		if float(r["plan"]) <= 0.0:
			r["plan"] = 0.34 + 0.22 * (1.0 - _skill(i)) * rng.randf()
		if tt > float(r["plan"]):
			r["press"] = want if rng.randf() < 0.965 + 0.03 * power(i) else "x"
			r["plan"] = 0.0
	var tgt := 6.0 + k * STEP
	var prev := float(r["from"])
	var u := clampf(tt / 0.36, 0, 1)
	r["s"] = lerpf(prev, tgt, u)
	r["y"] = u
	if u < 1.0:
		return
	if k == 4:
		if tt > 0.40:
			r["v"] = 5.0
			_leave(r, 5.2)
		return
	if r["press"] == "":
		return
	if r["press"] != want:
		r["from"] = float(r["s"]) - 0.6
		_fall(i, "degraus")
		return
	r["k"] = k + 1
	r["from"] = tgt
	r["press"] = ""
	r["t"] = 0.0
	if i == me:
		Sfx.play("passo", 0.6, 1.0 + 0.06 * k)


func _ring_dx(r: Dictionary) -> float:
	return sin(0.62 * sin(float(r["ph"]))) * (ROPE + 0.2)


func _rings(i: int, dt: float) -> void:
	var r: Dictionary = O[i]
	var k := int(r["k"])
	var tt: float = r["t"]
	var lane := int(r["lane"])
	match r["sub"]:
		"vai":
			var u := clampf(tt / 0.42, 0, 1)
			r["y"] = u
			if u >= 1.0:
				r["sub"] = "balanca"
				r["t"] = 0.0
				r["ph"] = -0.9
				r["plan"] = 0.0
				if lane >= 0:
					rings[lane][k]["held"] = true
				if i == me:
					Sfx.play("ferro", 0.25, 1.5)
		"balanca":
			r["ph"] = float(r["ph"]) + dt * 4.4
			var ph := fposmod(float(r["ph"]) + PI, TAU) - PI
			var ok := absf(ph - PI / 2) < byd(0.95, 0.78, 0.62)
			r["ok"] = ok
			var go := false
			r["slip"] = maxf(0.0, float(r["slip"]) - dt)
			if i == me:
				if Ctl.hit("a") and float(r["slip"]) <= 0.0:
					if ok:
						go = true
					else:
						r["slip"] = 0.5
						hud.pop("SOLTE NA FRENTE DO BALANÇO", Hud.CORAL)
						Sfx.play("erro", 0.4)
			else:
				if float(r["plan"]) <= 0.0:
					r["plan"] = 1.0 + rng.randf() * 0.5 + (TAU if rng.randf() < 0.10 * (1.2 - power(i)) else 0.0)
				go = float(r["ph"]) > float(r["plan"])
			if float(r["ph"]) > 6.0 * TAU:
				if lane >= 0:
					rings[lane][k]["held"] = false
				r["s"] = RING0 + k * RING - 0.8
				_fall(i, "argolas")
				return
			r["s"] = RING0 + k * RING + _ring_dx(r)
			if go:
				if lane >= 0:
					rings[lane][k]["held"] = false
				r["from"] = r["s"]
				r["t"] = 0.0
				if i == me:
					Sfx.play("vento_passa", 0.3, 1.3)
				if k == 3:
					r["sub"] = "solta"
				else:
					r["k"] = k + 1
					r["sub"] = "vai"
		"solta":
			var u := clampf(tt / 0.5, 0, 1)
			r["y"] = u
			r["s"] = lerpf(float(r["from"]), 30.9, u)
			if u >= 1.0:
				if i == me:
					Sfx.play("queda", 0.3, 1.4)
				_leave(r, 4.0)
	if r["st"] == "argolas" and r["sub"] == "vai":
		r["s"] = lerpf(float(r["from"]), RING0 + int(r["k"]) * RING + sin(0.62 * sin(-0.9)) * (ROPE + 0.2), clampf(float(r["t"]) / 0.42, 0, 1))


func _ropes(dt: float) -> void:
	for k in 4:
		for j in 4:
			var g: Dictionary = rings[k][j]
			if not g["held"]:
				g["v"] = float(g["v"]) + (-5.2 * float(g["a"]) - 0.7 * float(g["v"])) * dt
				g["a"] = float(g["a"]) + float(g["v"]) * dt
	for r: Dictionary in O:
		if int(r["lane"]) >= 0 and r["st"] == "argolas" and r["sub"] == "balanca":
			var g: Dictionary = rings[r["lane"]][r["k"]]
			g["a"] = 0.62 * sin(float(r["ph"]))
			g["v"] = 0.62 * cos(float(r["ph"])) * 4.4 * 0.5
	for k in 4:
		for j in 4:
			(rings[k][j]["n"] as Node3D).rotation.x = -float(rings[k][j]["a"])


func _beam(i: int, dt: float) -> void:
	var r: Dictionary = O[i]
	var lean: float = r["lean"]
	var tt: float = r["t"]
	if i == me:
		r["nz"] = float(r["nz"]) + dt
		var nz: float = r["nz"]
		var push := (sin(nz * 2.3) + 0.7 * sin(nz * 3.7 + 1.0)) * byd(1.3, 2.0, 2.6)
		r["lv"] = float(r["lv"]) + (lean * 3.4 + push + Ctl.dir.x * 8.5 - float(r["lv"]) * 1.6) * dt
		r["lean"] = lean + float(r["lv"]) * dt
		if absf(float(r["lean"])) > 1.0:
			_fall(i, "trave")
			return
	else:
		r["nz"] = float(r["nz"]) + dt
		r["lean"] = 0.4 * sin(float(r["nz"]) * 3.0) * (1.2 - power(i))
		if float(r["plan"]) <= 0.0:
			r["plan"] = 1.0 if rng.randf() > 0.08 * (1.3 - power(i)) else 0.5
		if float(r["plan"]) < 1.0 and float(r["s"]) > 37.0:
			r["plan"] = 1.0
			_fall(i, "trave")
			return
	var v := lerpf(4.7, 2.2, smoothstep(0.1, 0.9, absf(float(r["lean"])))) * (1.0 if i == me else 0.86 + 0.1 * power(i))
	r["v"] = v * smoothstep(0.0, 0.25, tt)
	r["s"] = float(r["s"]) + float(r["v"]) * dt
	r["y"] = minf(1.0, tt / 0.2)
	if float(r["s"]) > 41.0:
		_leave(r, 5.0)


func _bars(i: int, dt: float) -> void:
	var r: Dictionary = O[i]
	var tt: float = r["t"]
	var k := int(r["k"])
	r["slip"] = maxf(0.0, float(r["slip"]) - dt)
	if r["sub"] == "vai":
		var u := clampf(tt / 0.36, 0, 1)
		r["y"] = u
		r["s"] = lerpf(float(r["from"]), BAR0 - 0.05, u)
		if u >= 1.0:
			r["sub"] = "pega"
			r["t"] = 0.0
			r["side"] = "left"
		return
	if r["sub"] == "solta":
		var u := clampf(tt / 0.34, 0, 1)
		r["y"] = u
		r["s"] = lerpf(float(r["from"]), 52.4, u)
		if u >= 1.0:
			_leave(r, 4.4)
		return
	var want := "right" if r["side"] == "left" else "left"
	var go := false
	if i == me:
		var h := _side_hit()
		if h != "" and float(r["slip"]) <= 0.0:
			if h == want:
				if tt > 0.13:
					go = true
			else:
				r["slip"] = 0.4
				hud.pop("ALTERNE AS MÃOS", Hud.CORAL)
				Sfx.play("erro", 0.3)
	else:
		if float(r["plan"]) <= 0.0:
			r["plan"] = lerpf(0.36, 0.23, _skill(i))
		go = tt > float(r["plan"])
	if go:
		r["k"] = k + 1
		r["side"] = want
		r["t"] = 0.0
		r["plan"] = 0.0
		if i == me:
			Sfx.play("ferro", 0.2, 1.2 + 0.03 * k)
		if k + 1 >= BARS:
			r["k"] = BARS - 1
			r["from"] = r["s"]
			r["sub"] = "solta"
			return
	# o corpo segue a mão que avança
	var goal := BAR0 + (float(r["k"]) - 0.5) * BAR
	r["s"] = lerpf(float(r["s"]), goal, 1.0 - exp(-dt * 13.0))


func _hang(a: Athlete, hl: Vector3, hr: Vector3, hip: Vector3, tilt: float, knees := 24.0, blend := 0.12) -> void:
	a.set_rig({"hip": hip, "rot": Vector3(tilt, 0, 0), "spine": Vector3(-6, 0, 0), "head": Vector3(-14, 0, 0),
		"hl": hl, "hr": hr, "hlp": Vector3(0.7, 0, -0.6), "hrp": Vector3(-0.7, 0, -0.6), "hlf": Vector3(0, 1, 0.2), "hrf": Vector3(0, 1, 0.2), "hln": Vector3(0, 0, 1), "hrn": Vector3(0, 0, 1),
		"tl": Vector3(knees, 5, 0), "kl": knees * 1.7, "tr": Vector3(knees * 0.6, 5, 0), "kr": knees * 2.1}, blend)
	a.grip = [1.0, 1.0]


func _ob_pose(i: int) -> void:
	var r: Dictionary = O[i]
	if int(r["lane"]) < 0 or not Sport.draw_anim:
		return
	var a := _suit(i)
	var h := a.hip_h
	var x := _lane_x(int(r["lane"]))
	var z := OZ + float(r["s"])
	var u: float = r["y"]
	var tt: float = r["t"]
	a.rotation = Vector3.ZERO
	a.position = Vector3(x, 0, z)
	a.grip = [0.3, 0.3]
	var tuck := {"spine": Vector3(16, 0, 0), "head": Vector3(-10, 0, 0), "al": Vector3(120, 16, 0), "el": 40.0, "ar": Vector3(120, 16, 0), "er": 40.0, "tl": Vector3(70, 6, 0), "kl": 80.0, "tr": Vector3(20, 6, 0), "kr": 50.0}
	match r["st"]:
		"pronto":
			if a.clip != "parado" or a.mode != 0:
				a.play("parado", {"blend": 0.2})
		"corre":
			a.run_at(float(r["v"]))
		"degraus":
			var k := int(r["k"])
			var sg := 1.0 if k % 2 == 0 else -1.0
			var x0 := 0.0 if k == 0 else -sg * 0.42
			var y0 := 0.0 if k == 0 else 0.55
			a.position = Vector3(x + lerpf(x0, sg * 0.42, u), lerpf(y0, 0.55, u) + sin(PI * u) * 0.28, z)
			var lead := ["l", "r"] if sg > 0 else ["r", "l"]
			var w := sin(PI * minf(u, 1.0))
			var rg := {"hip": Vector3(0, h * lerpf(0.88, 0.98, w), 0), "rot": Vector3(12, 0, -sg * 6.0), "spine": Vector3(8, 0, sg * 4.0), "head": Vector3(-6, 0, 0)}
			rg["t" + str(lead[0])] = Vector3(lerpf(28, 62, w), 4, 0)
			rg["k" + str(lead[0])] = lerpf(46.0, 40.0, w)
			rg["t" + str(lead[1])] = Vector3(lerpf(34, -34, w), 6, 0)
			rg["k" + str(lead[1])] = lerpf(92.0, 46.0, w)
			rg["a" + str(lead[0])] = Vector3(lerpf(10, -40, w), 34, 0)
			rg["e" + str(lead[0])] = 60.0
			rg["a" + str(lead[1])] = Vector3(lerpf(20, 70, w), 30, 0)
			rg["e" + str(lead[1])] = 70.0
			a.set_rig(rg, 0.12)
		"muro":
			var wz := OZ + 17.0
			var hop := sin(PI * clampf(u, 0, 1))
			var hy := h + (WALL - h + 0.62) * smoothstep(0.0, 0.42, u) * (1.0 - smoothstep(0.62, 1.0, u))
			var rg := {"hip": Vector3(0, hy, 0), "rot": Vector3(18.0 + 24.0 * hop, 0, 14.0 * hop), "spine": Vector3(10, 0, 0), "head": Vector3(-16, 0, 0),
				"tl": Vector3(20.0 + 72.0 * hop, 8, 0), "kl": 30.0 + 62.0 * hop, "tr": Vector3(10.0 + 66.0 * hop, 8, 0), "kr": 30.0 + 80.0 * hop}
			if u > 0.14 and u < 0.72:
				rg.merge({"hl": Vector3(0.24, WALL + 0.03, wz - z), "hr": Vector3(-0.24, WALL + 0.03, wz - z), "hlp": Vector3(0.8, 0.3, -0.6), "hrp": Vector3(-0.8, 0.3, -0.6), "hlf": Vector3(0.2, -0.2, 1), "hrf": Vector3(-0.2, -0.2, 1), "hln": Vector3(0, -1, 0), "hrn": Vector3(0, -1, 0)})
			else:
				rg.merge({"al": Vector3(70, 20, 0), "el": 30.0, "ar": Vector3(70, 20, 0), "er": 30.0})
			a.set_rig(rg, 0.12)
			a.grip = [0.0, 0.0]
		"argolas":
			var k := int(r["k"])
			if r["sub"] == "balanca":
				var th := 0.62 * sin(float(r["ph"]))
				var dir := Vector3(0, -cos(th), sin(th))
				var ring := Vector3(0, PIVOT, OZ + RING0 + k * RING - z) + dir * (ROPE - 0.02)
				var th2 := th * 1.25
				var hip := ring + Vector3(0, -cos(th2), sin(th2)) * (h * 1.16)
				_hang(a, ring + Vector3(0.05, 0, 0), ring + Vector3(-0.05, 0, 0), hip, -rad_to_deg(th2), 18.0 + 34.0 * maxf(0.0, sin(float(r["ph"]))))
			elif r["sub"] == "vai":
				# de uma argola à outra: uma mão ainda sai de trás, a outra já busca a da frente
				var th := 0.62 * sin(-0.9)
				var nr := Vector3(0, PIVOT - cos(th) * ROPE, OZ + RING0 + k * RING + sin(th) * ROPE)
				var hy1 := PIVOT - cos(th) * ROPE - h * 1.14
				var hy0 := h if k == 0 else hy1 + 0.30
				var y := lerpf(hy0, hy1, u) + sin(PI * u) * (0.35 if k == 0 else 0.12)
				var hd := nr - a.position
				var reach := Vector3(-0.05, minf(hd.y, y + h * 1.1), minf(hd.z, 0.75))
				_hang(a, reach + Vector3(0.12, 0, -0.1) if u > 0.6 or k == 0 else Vector3(0.16, y + h * 0.95, -0.3), reach, Vector3(0, y, 0), lerpf(-14.0, 12.0, u), 46.0)
			else:
				a.position.y = (PIVOT - ROPE - h * 1.9) * (1.0 - u) + sin(PI * u) * 0.25
				a.set_rig(tuck.merged({"hip": Vector3(0, h * lerpf(1.0, 0.82, u), 0), "rot": Vector3(-8, 0, 0)}), 0.14)
		"trave":
			var lean: float = r["lean"]
			a.position.y = 0.62 * minf(1.0, u)
			var ph := float(r["s"]) / 1.5
			var c := sin(TAU * ph)
			var c2 := cos(TAU * ph)
			var rg := {"hip": Vector3(lean * 0.10, h * 0.95, 0), "rot": Vector3(8, 0, -lean * 22.0), "spine": Vector3(2, 0, lean * 26.0), "head": Vector3(8, 0, -lean * 6.0),
				"al": Vector3(10, 78.0 - lean * 34.0, 0), "el": 14.0, "ar": Vector3(10, 78.0 + lean * 34.0, 0), "er": 14.0,
				"fl": Vector3(0.02, 0.085 + maxf(0.0, c2) * 0.16, c * 0.36), "fr": Vector3(-0.02, 0.085 + maxf(0.0, -c2) * 0.16, -c * 0.36), "flf": Vector3(0.05, 0, 1), "frf": Vector3(-0.05, 0, 1)}
			a.set_rig(rg, 0.14)
			a.grip = [0.0, 0.0]
		"barras":
			if r["sub"] == "vai":
				var y := lerpf(h, BAR_Y - h * 1.17, u) + sin(PI * u) * 0.12
				_hang(a, Vector3(0.2, y + h * 1.12, 0.12), Vector3(-0.2, y + h * 1.12, 0.12), Vector3(0, y, 0), 0.0, 30.0)
			elif r["sub"] == "solta":
				a.position.y = (BAR_Y - h * 2.0) * (1.0 - u)
				a.set_rig(tuck.merged({"hip": Vector3(0, h * lerpf(1.0, 0.84, u), 0)}), 0.14)
			else:
				var k := int(r["k"])
				var lf: bool = r["side"] == "left"
				var w := clampf(tt / 0.2, 0, 1)
				var za := OZ + BAR0 + k * BAR - z       # mão que acabou de avançar
				var zb := za - BAR
				var zf := lerpf(za - 2.0 * BAR, za, w)
				var up := sin(PI * w) * 0.08
				var mv := Vector3(0.2 if lf else -0.2, BAR_Y - 0.03 - up, zf)
				var hold := Vector3(-0.2 if lf else 0.2, BAR_Y - 0.03, zb)
				var sw := sin(PI * w) * (1.0 if lf else -1.0)
				_hang(a, mv if lf else hold, hold if lf else mv, Vector3(sw * 0.05, BAR_Y - h * 1.16, -0.02), -6.0 + 10.0 * w, 26.0, 0.08)
				a.rig["rot"] = Vector3(-6.0 + 10.0 * w, 16.0 * (-1.0 if lf else 1.0) * (0.4 + 0.6 * w), 5.0 * sw)
		"rampa":
			var q: float = r["q"]
			var edge := OZ + 57 + RR * sin(deg_to_rad(78.0))
			if r["sub"] == "sobe":
				var w := clampf(tt / 0.42, 0, 1)
				var ang := deg_to_rad(52.0) * w
				var s0: float = r["from"]
				var zz := lerpf(OZ + s0, OZ + 57 + RR * sin(ang), clampf(w * 1.2, 0, 1))
				var ar := asin(clampf((zz - OZ - 57.0) / RR, 0.0, 0.95))
				a.position = Vector3(x, RR * (1.0 - cos(ar)), zz)
				a.rotation.x = -ar * 0.42
				a.run_at(5.6)
			else:
				var w := clampf(tt / lerpf(1.7, 0.7, q), 0, 1)
				var zz := lerpf(OZ + 57 + RR * sin(deg_to_rad(52.0)), edge - 0.24, smoothstep(0.0, 0.25, w))
				zz = lerpf(zz, edge + 0.55, smoothstep(0.62, 1.0, w))
				var hy := lerpf(RR * (1.0 - cos(deg_to_rad(52.0))) + h, TOP - 0.62, smoothstep(0.0, 0.25, w))
				hy = lerpf(hy, TOP + 0.28, smoothstep(0.3, 0.7, w))
				hy = lerpf(hy, TOP + h * 0.9, smoothstep(0.7, 1.0, w))
				a.position = Vector3(x, 0, zz)
				var ez := edge + 0.1 - zz
				var rg := {"hip": Vector3(0, hy, 0), "rot": Vector3(lerpf(-6, 34, smoothstep(0.3, 0.65, w)) * (1.0 - smoothstep(0.75, 1.0, w)), 0, 0), "spine": Vector3(8, 0, 0), "head": Vector3(-18, 0, 0),
					"tl": Vector3(20.0 + 80.0 * smoothstep(0.45, 0.75, w) * (1.0 - smoothstep(0.85, 1.0, w)), 10, 0), "kl": 30.0 + 80.0 * smoothstep(0.45, 0.75, w) * (1.0 - smoothstep(0.85, 1.0, w)), "tr": Vector3(12, 6, 0), "kr": 34.0}
				if w < 0.82:
					rg.merge({"hl": Vector3(0.25, TOP + 0.02, ez), "hr": Vector3(-0.25, TOP + 0.02, ez), "hlp": Vector3(0.7, 0.2, -0.7), "hrp": Vector3(-0.7, 0.2, -0.7), "hlf": Vector3(0, 0, 1), "hrf": Vector3(0, 0, 1), "hln": Vector3(0, -1, 0), "hrn": Vector3(0, -1, 0)})
				else:
					rg.merge({"al": Vector3(40, 14, 0), "el": 40.0, "ar": Vector3(40, 14, 0), "er": 40.0})
				a.set_rig(rg, 0.12)
				a.grip = [0.2, 0.2]
		"botao", "fim":
			var edge := OZ + 57 + RR * sin(deg_to_rad(78.0))
			var w := clampf(tt / 0.3, 0, 1) if r["st"] == "botao" else 1.0
			a.position = Vector3(x, TOP, edge + lerpf(0.55, 0.95, w))
			if r["st"] == "botao" or tt < 0.35:
				a.set_rig({"hip": Vector3(0, h * 0.95, 0), "spine": Vector3(14, 0, 0), "hr": Vector3(-0.1, 1.05, 0.5), "hl": Vector3(0.1, 1.05, 0.5), "hrf": Vector3(0, -0.3, 1), "hlf": Vector3(0, -0.3, 1), "hrn": Vector3(0, -1, 0), "hln": Vector3(0, -1, 0), "fl": Vector3(0.12, 0.085, 0.1), "fr": Vector3(-0.12, 0.085, -0.15), "flf": Vector3(0, 0, 1), "frf": Vector3(-0.2, 0, 1)}, 0.12)
			elif a.mode != 0 or not a.clip in ["comemorar_pulo", "parado"]:
				a.play("comemorar_pulo" if i == me else "parado", {"blend": 0.3})
		"queda":
			if a.clip != "agachar_saltar" or a.mode != 0:
				a.play("agachar_saltar", {"blend": 0.15, "speed": Clips.length("agachar_saltar") / 1.6})
			a.position.y = 0.08


func _ob_cam() -> void:
	var r: Dictionary = O[me]
	var x := _lane_x(0)
	var z := OZ + float(r["s"])
	if st == "largada":
		cam.to(Vector3(OX - 3.6, 2.2, OZ - 3.0), Vector3(OX + 3.4, 1.1, OZ + 3.4), 48, 1.4)
		return
	match r["st"]:
		"argolas", "barras":
			cam.to(Vector3(x - 5.6, 2.3, z - 2.2), Vector3(x + 0.6, 1.9, z + 0.9), 44, 4.0)
		"trave":
			cam.to(Vector3(x - 1.0, 2.5, z - 4.4), Vector3(x + 0.3, 1.2, z + 1.6), 46, 4.0)
		"rampa", "botao", "fim":
			cam.to(Vector3(x - 6.0, 4.4, OZ + 53.0), Vector3(x + 1.2, 2.6, OZ + 60.0), 44, 3.0)
		_:
			cam.to(Vector3(x - 4.0, 2.6, z - 5.0), Vector3(x + 0.7, 1.1, z + 2.6), 46, 4.5)


# ------------------------------------------------------------------ 3. natação

func _start_swim() -> void:
	S = []
	for i in people.size():
		var k: int = [3, 4, 2, 5, 1, 6, 0, 7][(i - me + 8) % 8]
		var tt := lerpf(135.0, 121.5, clampf((power(i) - 0.35) / 0.65, 0, 1.05)) + rng.randfn(0.0, 0.8)
		S.append({"lane": k, "s": 0.0, "v": 0.0, "st": "bloco", "t": 0.0, "done": -1.0, "ph": rng.randf(), "goal": tt / SWK, "react": rng.randf_range(0.22, 0.36), "lap": 0, "br": -1, "tq": 0.6})
		var a := _swimmer(i)
		a.position = Vector3(PC.x - PL * 0.5 - 0.34, PC.y + 0.75, _pz(k))
		a.rotation.y = PI / 2
		a.play("parado", {"from": rng.randf()})
	st = "marcas"
	st_t = 0.0
	cap = rng.randf_range(2.6, 3.4)
	my_q = 0.7
	turn = -1.0
	rh = Rhythm.new(func(i: int) -> Dictionary: return {"b": 1.0 + i, "k": "left" if i % 2 == 0 else "right"}, _stroke, 2.15)
	rh.window = 0.2
	rh.perfect = 0.065
	cam.cut(PC + Vector3(-5.5, 2.6, 14.0), PC + Vector3(-11, 0.8, 2.0), 46)


func _stroke(_n: Dictionary, q: float, g: String) -> void:
	my_q = lerpf(my_q, q, 0.17)
	Sfx.play("bracada", 0.55 if q > 0 else 0.3, rng.randf_range(0.9, 1.1))
	if g in ["ruim", "perdeu"]:
		my_q = maxf(0.15, my_q - 0.02)


func _swim_tick(dt: float) -> void:
	var all := true
	if st == "marcas":
		if st_t > 1.3 and st_t - dt <= 1.3:
			for i in people.size():
				var a := _swimmer(i)
				var h := a.hip_h / 0.95
				a.set_rig({"hip": Vector3(0, 0.74 * h, -0.2), "rot": Vector3(100, 0, 0), "spine": Vector3(22, 0, 0), "head": Vector3(10, 0, 0), "hl": Vector3(0.16, 0.03, 0.2), "hr": Vector3(-0.16, 0.03, 0.2), "hlp": Vector3(0.6, 0, -1), "hrp": Vector3(-0.6, 0, -1), "hlf": Vector3(0, -1, 0.4), "hrf": Vector3(0, -1, 0.4), "hln": Vector3(0, -0.2, -1), "hrn": Vector3(0, -0.2, -1),
					"fl": Vector3(0.11, 0.075, 0.08), "fr": Vector3(-0.11, 0.12, -0.3), "flf": Vector3(0, -0.1, 1), "frf": Vector3(0, -0.6, 1)}, 0.4)
		if st_t > cap:
			st = "prova"
			clk = 0.0
			Sfx.play("bipe_fino")
			hud.pop("JÁ!", Hud.GOLD, Vector2(hud.W * 0.5, hud.H * 0.34), 1.8)
		all = false
	else:
		clk += dt
		for i in people.size():
			_swim_one(i, dt)
			all = all and float(S[i]["done"]) > 0.0
	water.avancar(dt)
	var dn: float = S[me]["done"]
	if dn > 0.0 and (all or clk > dn + 2.4):
		var v: Array = []
		for i in people.size():
			var tt: float = S[i]["done"]
			if tt < 0.0:
				tt = clk + (2.0 * PL - float(S[i]["s"])) / 1.5
			S[i]["done"] = tt
			(splash[S[i]["lane"]] as GPUParticles3D).emitting = false
			v.append(maxi(200, roundi(250.0 + (150.0 - tt * SWK) * 3.0)))
		_leg_done(v)
		return
	_swim_cam()


func _sx(s: float) -> float:
	return PC.x - PL * 0.5 + (s if s <= PL else 2.0 * PL - s)


func _swim_one(i: int, dt: float) -> void:
	var r: Dictionary = S[i]
	var a := _swimmer(i)
	var mine := i == me
	var z := _pz(int(r["lane"]))
	r["t"] = float(r["t"]) + dt
	var tt: float = r["t"]
	var dr := 1.0 if int(r["lap"]) == 0 else -1.0
	var f: GPUParticles3D = splash[r["lane"]]
	match r["st"]:
		"bloco":
			if (Ctl.hit("a") or clk > 1.0) if mine else clk > float(r["react"]):
				r["st"] = "voo"
				r["t"] = 0.0
				r["react"] = clk
				if mine:
					hud.pop("REAÇÃO %s s" % Sport.num(clk, 2), Hud.TEAL if clk < 0.3 else Hud.GOLD)
				a.play_keys([[0.0, {"rot": Vector3(72, 0, 0), "spine": Vector3(5, 0, 0), "al": Vector3(110, 10, 0), "ar": Vector3(110, 10, 0), "tl": Vector3(50, 3, 0), "kl": 60.0, "tr": Vector3(10, 3, 0), "kr": 40.0}],
					[0.28, {"rot": Vector3(86, 0, 0), "spine": Vector3(-6, 0, 0), "head": Vector3(10, 0, 0), "al": Vector3(176, 2, 0), "ar": Vector3(176, 2, 0), "tl": Vector3(0, 2, 0), "kl": 6.0, "tr": Vector3(-8, 2, 0), "kr": 10.0}],
					[0.6, {"rot": Vector3(116, 0, 0), "spine": Vector3(6, 0, 0), "head": Vector3(12, 0, 0), "al": Vector3(178, -6, 0), "ar": Vector3(178, -6, 0), "tl": Vector3(2, 1, 0), "kl": 4.0, "tr": Vector3(2, 1, 0), "kr": 4.0}]], {"blend": 0.08})
		"voo":
			var u := clampf(tt / 0.6, 0, 1)
			r["s"] = 3.0 * u
			a.position = Vector3(_sx(float(r["s"])) - 0.3, lerpf(PC.y + 0.75 + a.hip_h * 0.85, PC.y - 0.35, u) + u * (1 - u) - a.hip_h, z)
			if u >= 1.0:
				r["st"] = "sub"
				r["t"] = 0.0
				r["v"] = 2.6
				water.bate(Vector3(_sx(3.0), PC.y, z), 1.5, 0.45)
				Fx.at(f, Vector3(_sx(3.0), PC.y, z))
				if mine or i == 1:
					Sfx.play("mergulho", 0.7)
		"sub":
			r["v"] = lerpf(float(r["v"]), 1.55, 1.0 - exp(-dt * 1.1))
			r["s"] = float(r["s"]) + float(r["v"]) * dt
			var w := clampf(tt / 1.7, 0, 1)
			a.position = Vector3(_sx(float(r["s"])), PC.y - 0.22 - 0.5 * sin(PI * w), z)
			a.rotation.y = PI / 2 * dr
			a.set_rig(Moves.golfinho(tt * 2.1, false), 0.15)
			f.emitting = false
			if w >= 1.0:
				r["st"] = "nado"
				if mine:
					rh.pos = maxf(0.0, floorf(rh.pos))
		"nado":
			var goal := 1.5
			if mine:
				rh.step(dt)
				goal = (1.235 + 0.36 * my_q) * (0.985 + 0.03 * float(P()["forca"])) * byd(1.03, 1.0, 0.985)
				r["ph"] = rh.pos * 0.5
			else:
				# velocidade que falta para chegar no tempo previsto
				goal = clampf((2.0 * PL - float(r["s"])) / maxf(0.6, float(r["goal"]) - clk), 1.2, 1.95) + 0.05 * sin(clk * 0.7 + i)
				r["ph"] = float(r["ph"]) + dt * (1.0 + 0.02 * i)
			r["v"] = lerpf(float(r["v"]), goal, 1.0 - exp(-dt * 1.8))
			r["s"] = float(r["s"]) + float(r["v"]) * dt
			var x := _sx(float(r["s"]))
			a.position = Vector3(x, PC.y - 0.07, z)
			a.rotation.y = PI / 2 * dr
			var ph: float = r["ph"]
			var br := maxf(0.0, sin(TAU * (ph / 3.0) - 1.2)) if fposmod(ph, 3.0) > 2.0 else 0.0
			a.set_rig(Moves.crawl(ph + 0.3, 1.0, br), 0.3)
			f.emitting = Sport.draw_anim
			f.global_position = Vector3(x - dr * 0.75, PC.y, z)
			var p := Vector3(x, PC.y, z)
			water.nadador(p, Vector3(dr * float(r["v"]), 0, 0))
			var n := int(floorf(ph * 2.0))
			if n != int(r["br"]):
				r["br"] = n
				water.bracada(p + Vector3(dr * 0.75, 0, 0.22 * (1 if n % 2 else -1)))
			if mine and int(r["lap"]) == 0:
				var left := PL - float(r["s"])
				if turn < 0.0 and Ctl.hit("a") and left < 5.0:
					turn = clampf(1.0 - maxf(0.0, absf(left - 0.9) - 0.25) / 1.6, 0, 1)
					hud.pop("VIRADA PERFEITA" if turn > 0.95 else ("BOA VIRADA" if turn > 0.45 else "VIRADA RUIM"), Hud.TEAL if turn > 0.95 else (Hud.GOLD if turn > 0.45 else Hud.CORAL))
				r["tq"] = maxf(0.0, turn)
			if int(r["lap"]) == 0 and float(r["s"]) > PL - 0.3:
				r["lap"] = 1
				r["s"] = PL + 0.3
				r["st"] = "vira"
				r["t"] = 0.0
				water.bate(p, 0.8)
				if mine:
					Sfx.play("mergulho", 0.4, 1.2)
			elif float(r["s"]) >= 2.0 * PL - 0.2:
				r["done"] = clk
				r["st"] = "fim"
				f.emitting = false
				water.bate(p, 0.5)
				a.set_rig({"hip": Vector3(0, -0.72, 0), "rot": Vector3(-6, 0, 0), "al": Vector3(20, 70, 0), "el": 40.0, "ar": Vector3(20, 70, 0), "er": 40.0, "tl": Vector3(30, 6, 0), "kl": 40.0, "tr": Vector3(10, 6, 0), "kr": 30.0}, 0.4)
				a.position = Vector3(x + 0.35, PC.y, z)
				if mine:
					var pos := 1
					for o: Dictionary in S:
						if float(o["done"]) > 0.0 and o != r:
							pos += 1
					hud.say("%dº NA PISCINA" % pos, Sport.fmt_time(clk * SWK), Hud.GOLD if pos <= 3 else Hud.WHITE, 2.0)
					cheer(0.9 if pos == 1 else 0.6)
		"vira":
			var u := clampf(tt / 0.6, 0, 1)
			var k := smoothstep(0.0, 0.75, u)
			a.position = Vector3(PC.x + PL * 0.5 - 0.55 - 0.25 * sin(PI * u), PC.y - 0.35, z)
			a.rotation.y = PI / 2
			var bent := 110.0 * sin(PI * minf(k * 1.15, 1)) + 70.0 * k * (1 - smoothstep(0.75, 1.0, u))
			a.set_rig({"hip": Vector3.ZERO, "rot": Vector3(90 + 180 * k, 0, 0), "spine": Vector3(60 * sin(PI * k), 0, 0), "al": Vector3(lerpf(20, 175, k), 10, 0), "ar": Vector3(lerpf(20, 175, k), 10, 0), "tl": Vector3(bent, 5, 0), "kl": 100.0 * sin(PI * minf(k, 0.9)), "tr": Vector3(bent, 5, 0), "kr": 100.0 * sin(PI * minf(k, 0.9))}, 0.1)
			if u >= 1.0:
				r["st"] = "sub"
				r["t"] = 0.0
				r["v"] = 2.0 + 0.6 * float(r["tq"])


func _swim_cam() -> void:
	var r: Dictionary = S[me]
	var z := _pz(int(r["lane"]))
	var x := _sx(float(r["s"]))
	var dr := 1.0 if int(r["lap"]) == 0 else -1.0
	if st == "marcas" or r["st"] in ["bloco", "voo"]:
		cam.to(Vector3(PC.x - 7.0, PC.y + 1.9, z + 6.0), Vector3(PC.x - 11.6, PC.y + 0.9, z), 46, 2.5)
	elif float(r["s"]) > 2.0 * PL - 9.0:
		cam.to(Vector3(PC.x - 5.5, PC.y + 4.4, z + 8.0), Vector3(PC.x - 8.5, PC.y - 0.1, z), 46, 2.4)
	else:
		cam.to(Vector3(x + dr * 4.2, PC.y + 3.1, z + 6.0), Vector3(x + dr * 0.8, PC.y - 0.1, z + 0.3), 44, 5.0)


# ------------------------------------------------------------------ 4. laser run

func _start_laser() -> void:
	L = []
	var best := 0
	for v in total:
		best = maxi(best, v)
	var rk: Array = range(people.size())
	rk.sort_custom(func(a: int, b: int) -> bool: return total[a] * 100 - a > total[b] * 100 - b)
	for i in people.size():
		var g := float(best - total[i]) / LZK
		var pos := rk.find(i)
		L.append({"s": -1.2 * (pos / 3), "v": 0.0, "st": "espera", "t": 0.0, "wait": g, "pulse": 0.25, "lap": 0, "hits": 0, "off": (pos % 3 - 1) * 0.8, "ox": (pos % 3 - 1) * 0.8, "sta": pos, "done": -1.0, "cd": 0.0, "blow": 0.0, "rec": 0.0})
		var a := _suit(i)
		a.play("parado", {"from": rng.randf()})
		(a.get_meta("laser") as Node3D).visible = false
	st = "contagem"
	st_t = 0.0
	aimp = Vector2.ZERO
	cam.cut(Vector3(11, 3.2, 17), Vector3(-2, 1.0, RAD), 46)
	for i in people.size():
		_lz_pose(i)


## Metros até a estação de tiro da volta n, contados da largada (meio da reta da frente).
func _range_s(r: Dictionary, n: int) -> float:
	return RL + PI * RAD + (RL - _st_x(int(r["sta"]))) + n * LAP


func _laser(dt: float) -> void:
	flash = maxf(0.0, flash - dt)
	if st == "contagem":
		if st_t > 2.6:
			st = "prova"
			clk = 0.0
			Sfx.play("buzina", 0.6)
	else:
		clk += dt
		var all := true
		for i in people.size():
			_lz(i, dt)
			all = all and float(L[i]["done"]) > 0.0
		hype_base = 0.4 + 0.45 * clampf(float(L[me]["s"]) / (3.0 * LAP), 0, 1)
		var dn: float = L[me]["done"]
		if dn > 0.0 and (all or clk > dn + 3.0) or clk > 200.0:
			_end()
	for i in people.size():
		_lz_pose(i)
	_lz_cam()


func _lz(i: int, dt: float) -> void:
	var r: Dictionary = L[i]
	var mine := i == me
	r["t"] = float(r["t"]) + dt
	var tt: float = r["t"]
	var pul: float = r["pulse"]
	r["cd"] = maxf(0.0, float(r["cd"]) - dt)
	match r["st"]:
		"espera":
			if clk >= float(r["wait"]):
				_go(r, "corre")
				if mine:
					hud.pop("VAI!", Hud.GOLD, Vector2(hud.W * 0.5, hud.H * 0.34), 1.8)
					Sfx.play("apito", 0.4)
		"corre":
			var push := false
			r["blow"] = maxf(0.0, float(r["blow"]) - dt)
			var to_range := _range_s(r, int(r["lap"])) - float(r["s"]) if int(r["lap"]) < SHOTS else 999.0
			if mine:
				push = Ctl.held("a") and float(r["blow"]) <= 0.0
			else:
				push = pul < 0.66 and to_range > 18.0 or (int(r["lap"]) >= SHOTS and pul < 0.98)
			r["pulse"] = clampf(pul + dt * (0.105 if push else (-0.055 if pul > 0.45 else 0.03)), 0.0, 1.0)
			if float(r["pulse"]) >= 1.0 and float(r["blow"]) <= 0.0:
				r["blow"] = 3.0
				r["pulse"] = 0.96
				if mine:
					hud.pop("SEM FÔLEGO", Hud.CORAL)
			var top := 6.0 + (1.25 if push else 0.0) - (1.3 if float(r["blow"]) > 0.0 else 0.0)
			top *= (0.985 + 0.03 * float(P()["forca"])) * byd(1.02, 1.0, 0.985) if mine else 0.95 + 0.09 * power(i)
			var ds := to_range
			if ds < 3.0:
				top = minf(top, 1.6 + ds * 1.6)
			r["v"] = move_toward(float(r["v"]), top, dt * (6.0 if top > float(r["v"]) else 14.0))
			r["s"] = float(r["s"]) + float(r["v"]) * dt
			# desvia de quem está logo à frente na mesma linha
			var want: float = r["ox"]
			for j in people.size():
				if j == i or L[j]["st"] != "corre":
					continue
				var gap := float(L[j]["s"]) - float(r["s"])
				if gap > 0.0 and gap < 2.4 and absf(float(L[j]["off"]) - float(r["off"])) < 0.7:
					want = float(L[j]["off"]) + (0.9 if float(L[j]["off"]) < 0.3 else -0.9)
			r["off"] = move_toward(float(r["off"]), clampf(want, -1.2, 1.2), dt * 1.6)
			if to_range <= 0.05:
				r["hits"] = 0
				r["rec"] = 0.0
				r["cd"] = 0.75
				_go(r, "tiro")
				for m: StandardMaterial3D in spots[r["sta"]]:
					m.emission_energy_multiplier = 0.0
				if mine:
					aimp = Vector2(rng.randf_range(-5, 5), rng.randf_range(-7, -4))
					hud.pop("CINCO ALVOS", Hud.GOLD)
			elif int(r["lap"]) >= SHOTS and float(r["s"]) >= SHOTS * LAP:
				r["done"] = clk - (float(r["s"]) - SHOTS * LAP) / maxf(1.0, float(r["v"]))
				_go(r, "fim")
				var pos := 0
				for o: Dictionary in L:
					if float(o["done"]) > 0.0:
						pos += 1
				r["pos"] = pos
				if pos == 1:
					cheer(1.0)
				if mine:
					note("chegou em %d, laser %.1f" % [pos, clk])
					hud.say("%dº LUGAR" % pos, "pentatlo completo", Hud.GOLD if pos <= 3 else Hud.WHITE, 2.4)
		"tiro":
			r["rec"] = maxf(0.0, float(r["rec"]) - dt * 5.0)
			r["pulse"] = maxf(0.2, pul - dt * 0.055)
			var hit := false
			var fired := false
			if mine:
				var amp := lerpf(1.3, 5.4, pul) * byd(0.8, 1.0, 1.15)
				sway = Vector2(sin(tt * 1.9) + 0.6 * sin(tt * 3.4 + 1.0) + 0.3 * sin(tt * 7.1), sin(tt * 1.6 + 2.0) + 0.6 * sin(tt * 3.0) + 0.3 * sin(tt * 6.3 + 1.0)) * amp
				aimp = (aimp + Vector2(Ctl.aim.x, -Ctl.aim.y) * (9.0 if not Ctl.bot_on else 1.0)).limit_length(13.0)
				if Ctl.hit("a") and float(r["cd"]) <= 0.0:
					fired = true
					hit = (aimp + sway).length() < 3.4
			elif float(r["cd"]) <= 0.0:
				fired = true
				hit = rng.randf() < 0.66 + 0.32 * power(i)
			if fired:
				r["cd"] = 0.62 if mine else lerpf(0.98, 0.68, power(i)) + rng.randf() * 0.25
				r["rec"] = 1.0
				if mine:
					Sfx.play("alvo" if hit else "pistola", 0.6)
					flash = 0.25
					Ctl.rumble(0.3, 0.1, 0.08)
				if hit:
					(spots[r["sta"]][r["hits"]] as StandardMaterial3D).emission_energy_multiplier = 5.0
					r["hits"] = int(r["hits"]) + 1
			if int(r["hits"]) >= 5 or tt > 13.0:
				if tt > 0.4 and float(r["cd"]) < 0.3:
					r["lap"] = int(r["lap"]) + 1
					_go(r, "corre")
					if mine:
						hud.pop("LIMPOU EM %s s" % Sport.num(tt, 1), Hud.TEAL if tt < 6.0 else Hud.GOLD)
						note("tiro %d em %.1f s" % [int(r["lap"]), tt])
						cheer(0.7)
		"fim":
			r["v"] = move_toward(float(r["v"]), 0.0, dt * 2.6)
			r["s"] = float(r["s"]) + float(r["v"]) * dt


## Ponto da volta a s metros da largada e off metros para fora da linha do meio.
func _path(s: float, off: float) -> Transform3D:
	var tf := Venues.oval_point(s - RL, RL, RAD)
	var f := tf.basis.z
	tf.origin += Vector3(-f.z, 0, f.x) * off
	return tf


func _lz_pose(i: int) -> void:
	if not Sport.draw_anim:
		return
	var r: Dictionary = L[i]
	var a := _suit(i)
	var s: float = r["s"]
	# entra e sai da linha de tiro pela lateral da pista
	var off := lerpf(float(r["off"]), RANGE, _side_at(r, s))
	var tf := _path(s, off)
	a.position = tf.origin
	var gun: Node3D = a.get_meta("laser")
	gun.visible = r["st"] == "tiro" and float(r["t"]) > 0.25
	if r["st"] == "tiro":
		var h := a.hip_h / 0.95
		var lift := smoothstep(0.1, 0.55, float(r["t"]))
		if int(r["hits"]) >= 5:
			lift = 0.4
		a.rotation.y = -PI / 2
		var hr := Vector3(-0.72 * h, (1.44 - 0.45 * (1.0 - lift)) * h, 0.08)
		var br := sin(float(r["t"]) * lerpf(3.0, 7.0, float(r["pulse"]))) * 0.012 * float(r["pulse"])
		a.set_rig({"hip": Vector3(0, a.hip_h * 0.985, 0), "spine": Vector3(0, -8, -4), "head": Vector3(0, -66, 0), "fl": Vector3(0.17, 0.085, 0), "fr": Vector3(-0.17, 0.085, 0.03), "flf": Vector3(0.3, 0, 1), "frf": Vector3(-0.4, 0, 1),
			"hr": hr + Vector3(0, br, 0), "hrp": Vector3(0, -1, 0), "hrf": Vector3(-1, -0.2, 0), "hrn": Vector3(0, -0.3, 1), "hl": Vector3(0.21, 0.93 * h, 0.1), "hlp": Vector3(1, 0, -0.5), "hlf": Vector3(-0.2, -0.8, 0.4), "hln": Vector3(-1, 0, 0)}, 0.25)
		a.grip = [0.4, 1.0]
		var d := Vector3(-1, -0.6 * (1.0 - lift), 0).normalized()
		var bx := Vector3.UP.cross(d).normalized()
		gun.transform = Transform3D(Basis(bx, d.cross(bx), d) * Basis(Vector3.RIGHT, -float(r["rec"]) * 0.08), hr + Vector3(0, br, 0))
		return
	a.grip = [0.3, 0.3]
	# a direção acompanha também o desvio para o estande
	var ah := _path(s + 0.3, lerpf(float(r["off"]), RANGE, _side_at(r, s + 0.3)))
	var dv := ah.origin - tf.origin
	a.rotation.y = atan2(dv.x, dv.z)
	if r["st"] == "fim" and float(r["v"]) < 0.3:
		if a.mode != 0 or not a.clip in ["comemorar_pulo", "parado"]:
			a.play("comemorar_pulo" if int(r.get("pos", 9)) <= 3 else "parado", {"blend": 0.3})
		return
	a.run_at(float(r["v"]))


func _side_at(r: Dictionary, s: float) -> float:
	var side := 0.0
	for n in SHOTS:
		side = maxf(side, 1.0 - smoothstep(0.6, 6.0, absf(s - _range_s(r, n))))
	return side


func _lz_cam() -> void:
	var r: Dictionary = L[me]
	var a := _suit(me)
	var p := a.position
	if st == "contagem":
		cam.to(Vector3(8, 2.6, 16), Vector3(-1, 1.0, RAD), 44, 1.5)
		return
	if r["st"] == "tiro":
		if float(r["t"]) < 0.1:
			cam.cut(p + Vector3(2.4, 1.8, 2.2), p + Vector3(0.2, 1.3, -1.0), 42)
		cam.to(p + Vector3(1.7, 1.75, 1.9), p + Vector3(0.1, 1.35, -1.2), 42, 2.0)
		return
	if r["st"] == "fim":
		cam.to(p + Vector3(3.6, 1.6, 3.2), p + Vector3(0, 1.1, 0), 40, 2.5)
		return
	if r["st"] == "espera":
		cam.to(p + Vector3(3.4, 1.7, 3.6), p + Vector3(0.8, 1.0, 0), 42, 2.0)
		return
	var f := Vector3(sin(a.rotation.y), 0, cos(a.rotation.y))
	var side := Vector3(-f.z, 0, f.x)
	# por fora da curva, atrás e de lado
	cam.to(p - f * 4.6 + side * -2.2 + Vector3(0, 2.4, 0), p + f * 2.2 + Vector3(0, 1.0, 0), 48, 4.0)


func _lz_order() -> Array:
	var rows: Array = []
	for i in people.size():
		var r: Dictionary = L[i]
		var v: float = 5000.0 - float(r["done"]) if float(r["done"]) > 0.0 else float(r["s"]) - 0.01 * float(r["wait"]) + 0.1 * int(r["hits"])
		rows.append({"p": people[i], "valor": v, "i": i})
	return Sport.rank(rows)


func _end() -> void:
	if phase == "fim":
		return
	# completa quem ainda corre e soma: quem chega antes sempre termina com mais pontos
	for i in people.size():
		var r: Dictionary = L[i]
		if float(r["done"]) < 0.0:
			r["done"] = clk + (SHOTS * LAP - float(r["s"])) / 6.2 + (SHOTS - int(r["lap"])) * 6.0
		part[i][3] = roundi(1340.0 - (float(r["done"]) - float(r["wait"])) * LZK)
		total[i] += int(part[i][3])
	var rows: Array = []
	for i in people.size():
		rows.append({"p": people[i], "valor": float(total[i]) - float(L[i]["done"]) * 0.001, "txt": "%d pts" % total[i]})
	note("final: %s" % str(total))
	finish(Sport.rank(rows), 1.4)


# ------------------------------------------------------------------ câmera, tela e robô

func _intro_cam(u: float) -> void:
	cam.to(Vector3(lerpf(-26, -4, u), lerpf(17, 3.0, u), lerpf(33, 7.0, u)), Vector3(lerpf(4, 0, u), 1.0, lerpf(-4, 0, u)), 46, 3.0)
	_pose()


func _hud(h: Hud) -> void:
	if phase == "fim":
		h.board("PENTATLO", results)
	if phase != "play":
		return
	if mode == "troca":
		_hud_table(h)
		return
	h.clock("%d/4" % (leg + 1), LEGS[leg])
	match leg:
		0:
			h.score(P(), foe_p(), str(pts[0]), str(pts[1]), "0:%02d" % ceili(maxf(0.0, clock)), "ASSALTO %d DE %d  ·  %d VITÓRIA%s" % [mini(bout + 1, order.size()), order.size(), wins[me], "" if wins[me] == 1 else "S"])
			for i in 2:
				if lit[i] > 0.0:
					h.rect(Rect2(h.W * 0.5 - 500 if i == 0 else h.W * 0.5 + 60, 130, 440, 18), Color("#ff3a3a") if i == 0 else Color("#3aff6a"), 9)
			h.hint("{left}{right} distância  ·  {a} afundo  ·  {b} parada  ·  {x} flecha", h.H - 46, 24)
		1: _hud_obst(h)
		2: _hud_swim(h)
		3: _hud_laser(h)


func _hud_table(h: Hud) -> void:
	var w := 900.0
	var x := h.W * 0.5 - w * 0.5
	var y := h.H * 0.5 - 250.0
	h.slab(Rect2(x, y, w, 54), Hud.CORAL, 12)
	h.text(Vector2(x + 28, y + 27), "DEPOIS DE: " + LEGS[leg], 30, Hud.WHITE, "destaque", -1)
	for k in 3:
		h.text(Vector2(x + 500 + k * 105, y + 27), ["ESG", "OBS", "NAT"][k], 22, Hud.WHITE, "texto_forte")
	h.text(Vector2(x + w - 60, y + 27), "PTS", 24, Hud.WHITE, "destaque")
	var rows := _table()
	var top := int(rows[0]["valor"])
	for i in rows.size():
		var p: Dictionary = rows[i]["p"]
		var id := people.find(p)
		var mine := id == me
		var yy := y + 60 + i * 47.0
		h.slab(Rect2(x, yy, w, 43), Color(Hud.NAVY2 if mine else Hud.NAVY, 0.94 if mine else 0.86), 12)
		if mine:
			h.slab(Rect2(x - 6, yy, 10, 43), Hud.GOLD, 12)
		h.text(Vector2(x + 32, yy + 21), str(i + 1), 28, Hud.GOLD if i == 0 else Hud.WHITE, "numero")
		h.flag(p["pais"], Rect2(x + 58, yy + 9, 34, 25))
		h.text(Vector2(x + 106, yy + 21), str(p["sobrenome"]), 27, Hud.GOLD if mine else Hud.WHITE, "texto_forte", -1, 0, 330)
		for k in 3:
			if k <= leg:
				h.text(Vector2(x + 500 + k * 105, yy + 21), str(part[id][k]), 25, Color(1, 1, 1, 1.0 if k == leg else 0.65), "numero")
		h.text(Vector2(x + w - 60, yy + 21), str(total[id]), 30, Hud.GOLD if mine else Hud.WHITE, "numero")
	var gap := top - total[me]
	if leg == 2:
		h.hint("Você larga na frente no laser run" if gap == 0 else "Você larga %d segundos atrás do líder no laser run" % gap, h.H - 60, 28)
	else:
		h.hint("A seguir: %s  ·  {a} continuar" % LEGS[leg + 1].to_lower(), h.H - 60, 28)


func _hud_obst(h: Hud) -> void:
	var rows: Array = []
	for i in people.size():
		if int(O[i]["lane"]) < 0:
			continue
		var dn: float = O[i]["done"]
		rows.append({"p": people[i], "valor": 1000.0 - dn if dn > 0.0 else float(O[i]["s"]), "txt": Sport.fmt_time(dn) if dn > 0.0 else ""})
	h.board("OBSTÁCULOS", Sport.rank(rows))
	var r: Dictionary = O[me]
	h.text(Vector2(h.W - 60, 178), Sport.fmt_time(clk if float(r["done"]) < 0.0 else float(r["done"])), 44, Hud.WHITE, "numero", 1, 8)
	var c := Vector2(h.W * 0.5, h.H - 230)
	match r["st"]:
		"pronto":
			h.hint("Alterne os lados nos degraus e nas barras, {a} no muro, nas argolas e na rampa", h.H - 50, 24)
		"corre":
			var o: Array = OB[r["o"]]
			var gap := float(o[1]) - float(r["s"])
			if o[0] in ["muro", "rampa"]:
				var ideal := 1.15 if o[0] == "muro" else 0.75
				if float(r["q"]) < 0.0:
					h.ring(1.0 - (gap - ideal) / 4.5, absf(gap - ideal) < 0.55, "a", "PULE" if o[0] == "muro" else "SUBA")
				h.hint("{a} no pé do muro" if o[0] == "muro" else "{a} no pé da rampa para alcançar a borda", h.H - 50, 24)
			elif o[0] == "trave":
				h.hint("Trave a seguir: equilibre com {left} {right}", h.H - 50, 24)
			elif o[0] == "argolas":
				h.hint("Argolas a seguir: {a} na frente do balanço", h.H - 50, 24)
			elif o[0] == "barras":
				h.hint("Barras a seguir: alterne {left} {right}", h.H - 50, 24)
			else:
				h.hint("Degraus a seguir: aperte o lado do próximo", h.H - 50, 24)
		"degraus":
			var k := int(r["k"])
			if k < 4 and r["press"] == "":
				var w := "left" if (k + 1) % 2 == 0 else "right"
				h.draw_circle(c, 62, Color(Hud.NAVY, 0.7), true, -1, true)
				h.arrow(c, "◀" if w == "left" else "▶", 40, Hud.GOLD)
			h.hint("{left} {right} o lado do próximo degrau", h.H - 50, 24)
		"argolas":
			if r["sub"] == "balanca":
				var ph := fposmod(float(r["ph"]) + PI, TAU) - PI
				h.ring(1.0 - (PI / 2 - ph) / 2.4 if ph < PI / 2 + 0.9 else -1.0, bool(r.get("ok", false)), "a", "SOLTE")
			h.hint("{a} quando o corpo estiver na frente", h.H - 50, 24)
		"trave":
			var lean: float = r["lean"]
			h.draw_arc(c + Vector2(0, 60), 130, PI * 1.2, PI * 1.8, 40, Color(Hud.NAVY, 0.8), 26, true)
			h.draw_arc(c + Vector2(0, 60), 130, PI * 1.42, PI * 1.58, 20, Hud.TEAL, 14, true)
			var an := PI * 1.5 + clampf(lean, -1, 1) * PI * 0.28
			h.draw_line(c + Vector2(0, 60), c + Vector2(0, 60) + Vector2(cos(an), sin(an)) * 142, Hud.CORAL if absf(lean) > 0.6 else Hud.WHITE, 8, true)
			h.hint("{left} {right} puxa o corpo de volta ao centro", h.H - 50, 24)
		"barras":
			if r["sub"] == "pega":
				h.draw_circle(c, 62, Color(Hud.NAVY, 0.7), true, -1, true)
				h.arrow(c, "▶" if r["side"] == "left" else "◀", 40, Hud.GOLD)
			h.hint("Alterne {left} {right}, uma mão de cada vez", h.H - 50, 24)


func _hud_swim(h: Hud) -> void:
	var rows: Array = []
	for i in people.size():
		var dn: float = S[i]["done"]
		rows.append({"p": people[i], "valor": 1000.0 - dn if dn > 0.0 else float(S[i]["s"]), "txt": Sport.fmt_time(dn * SWK) if dn > 0.0 else ""})
	h.board("200 M LIVRE", Sport.rank(rows))
	var r: Dictionary = S[me]
	h.text(Vector2(h.W - 60, 178), Sport.fmt_time((clk if float(r["done"]) < 0.0 else float(r["done"])) * SWK if st == "prova" else 0.0), 44, Hud.WHITE, "numero", 1, 8)
	if st == "marcas":
		h.hint("Espere o sinal e aperte {a}", -1, 34)
	elif r["st"] == "bloco":
		h.hint("{a} SALTAR!", -1, 44)
	elif r["st"] == "nado":
		rh.draw(h, h.H - 128)
		var left := PL - float(r["s"])
		if int(r["lap"]) == 0 and left < 6.0 and turn < 0.0:
			h.ring(1.0 - (left - 0.9) / 5.0, absf(left - 0.9) < 0.3, "a", "VIRE")
		h.hint("Alterne {left} {right} no ritmo  ·  {a} na parede", h.H - 50, 24)


func _hud_laser(h: Hud) -> void:
	var od := _lz_order()
	var lead: Dictionary = L[od[0]["i"]]
	var me_r: Dictionary = L[me]
	for k in od.size():
		var r: Dictionary = L[od[k]["i"]]
		var tx := ""
		if float(r["done"]) > 0.0:
			tx = "chegou"
		elif st == "contagem" or r["st"] == "espera":
			tx = "+%d s" % roundi(maxf(0.0, float(r["wait"]) * LZK)) if float(r["wait"]) > 0.0 else "0 s"
		elif r["st"] == "tiro":
			tx = "tiro %d/5" % int(r["hits"])
		elif k > 0 and float(lead["done"]) < 0.0:
			tx = "+%d m" % roundi(maxf(0.0, float(lead["s"]) - float(r["s"])) * 6.0)
		od[k]["txt"] = tx
	h.board("LASER RUN", od)
	if me_r["st"] == "espera" and st == "prova":
		h.text(Vector2(h.W * 0.5, h.H * 0.4), "LARGA EM %d" % ceili(float(me_r["wait"]) - clk), 60, Hud.GOLD, "destaque", 0, 10)
	var bpm := roundi(lerpf(105, 192, float(me_r["pulse"])))
	var pc := Hud.TEAL if float(me_r["pulse"]) < 0.55 else (Hud.GOLD if float(me_r["pulse"]) < 0.82 else Hud.CORAL)
	h.bar(Rect2(h.W - 348, 186, 300, 16), float(me_r["pulse"]), pc, Vector2(-1, -1), Vector2(-1, -1), "")
	h.text(Vector2(h.W - 48, 222), "%d batimentos" % bpm, 24, Hud.WHITE, "texto_forte", 1, 5)
	if me_r["st"] == "tiro":
		var R := 175.0
		var c := Vector2(h.W - 290, h.H * 0.5 + 60)
		h.draw_circle(c, R + 40, Color(Hud.NAVY, 0.92), true, -1, true)
		h.draw_circle(c, R + 30, Color("#e8eaf2"), true, -1, true)
		h.draw_circle(c, R * 0.34, Color("#14161e"), true, -1, true)
		h.draw_arc(c, R * 0.34, 0, TAU, 48, Hud.TEAL if flash > 0.0 else Color("#14161e"), 6, true)
		var a := aimp + sway
		var p := Vector2(a.x, -a.y) * R / 10.0
		p = c + p.limit_length(R + 20)
		var on := a.length() < 3.4
		h.draw_arc(p, 17, 0, TAU, 32, Color.BLACK, 5, true)
		h.draw_arc(p, 17, 0, TAU, 32, Hud.TEAL if on else Color.WHITE, 3, true)
		h.draw_circle(p, 3.5, Hud.CORAL, true, -1, true)
		for k in 5:
			var q := c + Vector2((k - 2) * 52, R + 72)
			h.draw_circle(q, 19, Color(Hud.NAVY, 0.9), true, -1, true)
			h.draw_circle(q, 14, Color("#35ff6a") if k < int(me_r["hits"]) else Color(1, 1, 1, 0.18), true, -1, true)
		h.hint("{mouse} mira  ·  {a} atira  ·  o pulso alto balança a mira", h.H - 50, 24)
	else:
		h.hint("Segure {a} para forçar o passo  ·  chegue ao tiro com o pulso baixo", h.H - 50, 24)
		h.text(Vector2(h.W - 48, 254), "volta %d de %d" % [mini(SHOTS, int(float(me_r["s"]) / LAP) + 1), SHOTS], 24, Hud.WHITE, "texto_forte", 1, 5)


func _bot(dt: float) -> void:
	Ctl.bot_btn = {}
	Ctl.bot_dir = Vector2.ZERO
	Ctl.bot_aim = Vector2.ZERO
	if mode == "troca":
		Ctl.bot_btn["a"] = mt > 3.0
		return
	match leg:
		0: super._bot(dt)
		1: _bot_obst()
		2:
			var r: Dictionary = S[me]
			if r["st"] == "bloco" and st == "prova":
				Ctl.bot_btn["a"] = clk > 0.18
			elif r["st"] == "nado":
				rh.bot(0.8, rng)
				Ctl.bot_btn["a"] = int(r["lap"]) == 0 and PL - float(r["s"]) < 1.0
		3:
			var r: Dictionary = L[me]
			if r["st"] == "corre":
				var d := _range_s(r, int(r["lap"])) - float(r["s"]) if int(r["lap"]) < SHOTS else 999.0
				Ctl.bot_btn["a"] = float(r["pulse"]) < 0.68 and d > 20.0 or (int(r["lap"]) >= SHOTS and float(r["pulse"]) < 0.97)
			elif r["st"] == "tiro":
				var e := -aimp - sway * 0.6
				Ctl.bot_aim = Vector2(clampf(e.x, -0.22, 0.22), -clampf(e.y, -0.22, 0.22))
				Ctl.bot_btn["a"] = float(r["cd"]) <= 0.0 and (aimp + sway).length() < 3.0 and int(t * 60) % 6 == 0


func _bot_obst() -> void:
	var r: Dictionary = O[me]
	var tt: float = r["t"]
	match r["st"]:
		"corre":
			var o: Array = OB[r["o"]]
			if o[0] in ["muro", "rampa"] and float(r["q"]) < 0.0:
				Ctl.bot_btn["a"] = float(o[1]) - float(r["s"]) < (1.4 if o[0] == "muro" else 1.0)
		"degraus":
			if tt > 0.36 and int(r["k"]) < 4 and r["press"] == "":
				Ctl.bot_dir.x = -1.0 if (int(r["k"]) + 1) % 2 == 0 else 1.0
		"argolas":
			Ctl.bot_btn["a"] = r["sub"] == "balanca" and float(r["ph"]) > 1.3
		"trave":
			var x := float(r["lean"]) + float(r["lv"]) * 0.35
			Ctl.bot_dir.x = 0.0 if absf(x) < 0.12 else -signf(x)
		"barras":
			if r["sub"] == "pega" and tt > 0.24:
				Ctl.bot_dir.x = 1.0 if r["side"] == "left" else -1.0
