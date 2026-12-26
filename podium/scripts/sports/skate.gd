class_name SkateRun
extends FieldEvent
## Pista de manobras: skate street, skate park e BMX freestyle. A pista é um relevo de verdade: a gravidade puxa,
## a rampa lança e a aterrissagem precisa estar alinhada. Notas de 0 a 100.
## Street: 2 voltas (vale a melhor) mais 3 manobras (valem as 2 melhores). Park: 3 voltas. BMX: 2 voltas.

## A +82 graus sobre a tábua, o quadril direito fica na frente (+Z).
const Rider = preload("res://scripts/sports/rider_pose.gd")
const STANCE := {"hip": Vector3(0, 0.86, 0), "rot": Vector3(0, 82, 0), "spine": Vector3(16, -22, 0), "head": Vector3(-6, -46, 0), "hr": Vector3(0.22, 1.08, 0.52), "hl": Vector3(-0.22, 1.12, -0.50),
	"fr": Vector3(0.0, 0.19, 0.24), "fl": Vector3(0.0, 0.19, -0.27), "frf": Vector3(0.95, 0, 0.35), "flf": Vector3(1, 0, 0.0), "frp": Vector3(0.9, 0.2, 0.5), "flp": Vector3(0.9, 0.2, -0.3)}
const FLIPS := {"": ["Kickflip", 6.0, 0.42], "l": ["Heelflip", 6.5, 0.42], "r": ["Pop shove-it", 5.0, 0.38], "u": ["Hardflip", 8.5, 0.52], "d": ["360 flip", 10.0, 0.58]}
const GRABS := {"": "Indy", "l": "Melon", "r": "Mute", "u": "Nosegrab", "d": "Stalefish"}
const B_FLIPS := {"": ["Tailwhip", 9.0, 0.62], "l": ["Barspin", 6.0, 0.45], "r": ["Decade", 9.5, 0.7], "u": ["Frontflip", 13.0, 0.95], "d": ["Backflip", 11.0, 0.9]}
# Nome, valor, tempo, voltas em torno do eixo vertical e do eixo longo.
const TECH := {
	"": ["Double kickflip",12.0,0.70,0.0,2.0],
	"l": ["Inward heelflip",10.0,0.57,0.5,-1.0],
	"r": ["Varial kickflip",8.0,0.50,-0.5,1.0],
	"u": ["Laser flip",13.5,0.66,-1.0,-1.0],
	"d": ["360 shove-it",8.0,0.50,1.0,0.0],
}
const EXT_GRABS := {"":"Benihana","u":"Japan","d":"Tailgrab","l":"Method","r":"Crail"}
const HANDS := {
	"Indy":["hl",Vector3(0.12,0.15,-0.02)], "Melon":["hr",Vector3(-0.12,0.15,0.02)],
	"Mute":["hr",Vector3(0.12,0.15,0.10)], "Nosegrab":["hr",Vector3(0,0.20,0.40)],
	"Stalefish":["hl",Vector3(-0.12,0.15,-0.12)], "Tailgrab":["hl",Vector3(0,0.19,-0.37)],
	"Method":["hr",Vector3(-0.11,0.15,0.10)], "Crail":["hl",Vector3(0.04,0.17,0.35)],
	"Benihana":["hl",Vector3(0.01,0.17,-0.36)], "Japan":["hr",Vector3(0.10,0.16,0.25)]
}
const B_GRABS := {"": "No-hander", "l": "Can-can", "r": "Turndown", "u": "Superman", "d": "Tuck no-hander"}

var tipo := "rua"
var bmx := false
var p := Vector3.ZERO
var v := Vector3.ZERO
var n := Vector3.UP
var mode := "chao"                 # chao, ar, trilho, caiu, fim
var fall_fast := false             # queda em velocidade: rola com o embalo antes de parar
var fall_stage := 0                # 0 caindo, 1 se recompondo
var board_p := Vector3.ZERO        # o skate (ou a bicicleta) segue sozinho depois da queda
var board_v := Vector3.ZERO
var board_roll := 0.0
var mt := 0.0
var clock := 30.0
var run_len := 30.0
var best_trick := false            # tentativa de uma manobra só
var moves: Array = []
var total := 0.0
var charge := 0.0
var spin := 0.0                    # graus girados no ar
var spin_v := 0.0
var flip := {}                     # {nome, pts, dur, t, k}
var grab := {}                     # {nome, t}
var air_top := 0.0
var air_y0 := 0.0
var air_parts: Array = []          # partes já feitas neste voo
var vert := false                  # voo de quarter: volta para a mesma rampa
var rail := {}
var rail_t := 0.0
var rails: Array = []
var yaw := 0.0                     # direção no chão
var cam_yaw := 0.0
var fakie := 0.0
var roll_distance := 0.0
var roll_speed := 0.0
var board: Node3D
var dust: GPUParticles3D
var spark: GPUParticles3D
var up := Vector3.UP
var fw := Vector3.BACK
var spawn := Vector3.ZERO
var crouch := 0.0
var push_t := 0.0
var push_weight := 0.0
var push_phase := 0.0
var lean := 0.0
var compression := 0.0
var rebound := 0.0
var pop_buffer := 0.0
var pop_key := ""
var ride_side := 0.0
var bound := Vector2(9, 20)
var man := {}                      # manual (empinada): {t, bal, dr, dt}
var bal := 0.0                     # equilíbrio no trilho
var bal_d := 0.0
var cb_h := 0.0                    # altura somada na sequência
var cb_err := 0.0
var used := {}                     # quantas vezes cada manobra já entrou na nota
var switch := false                # andando com o pé trocado
## Encaixe no trilho pela direção: nome, pontos, inclinação do shape (bico para cima é negativo).
const GRINDS := {"": ["50-50", 5.0, 0.0], "u": ["Nosegrind", 7.5, 0.30], "d": ["5-0", 7.0, -0.30], "l": ["Smith", 8.5, 0.16], "r": ["Feeble", 8.0, -0.12]}
var line_size := 0
var link_time := 0.0
var last_trick := ""
var landing := 0.0
var stick_time := 0.0
var clean_catch := false
var air_read := 0.0
var _leg := 0
var _bt := 0.0
var _h: Callable


func _casting() -> Array:
	return [[P(), str(ev["kit"])]]


func A(_i := -1) -> Athlete:
	return ath[0]


func _setup() -> void:
	tipo = str(ev["p"]["tipo"])
	bmx = tipo == "bmx"
	unit = "pontos"
	dec = 2
	foul_chance = 0.0
	wait_len = 2.6
	span = [58.0, 93.0]
	tries = {"rua": 5, "park": 3, "bmx": 2}[tipo]
	run_len = {"rua": 30.0, "park": 32.0, "bmx": 36.0}[tipo]
	Stage.sky(self, "tarde" if tipo != "park" else "dia", 40.0)
	match tipo:
		"rua": _street()
		"park": _park()
		"bmx": _bmx()
	board = Gear.bike("bmx", Person.col(P()["pais"], 0)) if bmx else _deck(Person.col(P()["pais"], 0), Person.col(P()["pais"], 1))
	add_child(board)
	Gear.helmet(A(), "skate", Person.col(P()["pais"], 0))
	dust = Fx.burst(self, "poeira", 14)
	spark = Fx.burst(self, "faisca", 24)
	_spawn()
	_place(0.0)


# ------------------------------------------------------------------ pistas

func H(x: float, z: float) -> float:
	return _h.call(x, z)


func _base(half: Vector2, col: Color, col2: Color) -> void:
	var m := Stage.floor_mat("concreto", {"col": col, "col2": col2, "park": {"rua":1,"park":2,"bmx":3}[tipo]})
	Terrain.mesh(self, _h, Rect2(-half, half * 2.0), 0.16, m)
	Stage.ground(self, "concreto", Vector2(160, 160), Vector3(0, -0.12, 0))
	for sg: float in [-1.0, 1.0]:
		Stage.stand(self, Vector3(sg * (half.x + 3.5), 0, sg * half.y), Vector3(sg * (half.x + 3.5), 0, -sg * half.y), 12, {})
		Stage.stand(self, Vector3(-sg * half.x, 0, sg * (half.y + 4.0)), Vector3(sg * half.x, 0, sg * (half.y + 4.0)), 8, {})
	Stage.skyline(self, Vector3(0, 0, -130), 300, 34, 4)
	var pal: Array = []
	for i in 22:
		var a := TAU * i / 22.0
		pal.append(Vector3(cos(a) * (half.x + 26.0), 0, sin(a) * (half.y + 26.0)))
	Stage.trees(self, pal, "palmeira", 5)
	preload("res://scripts/venue/perimeter.gd").park(self,half,tipo)


func _coping(b: Build, pts: Array, closed := false) -> void:
	b.color(Color("#c9ced8"), 0.25)
	b.tube(pts, 0.036, 14, closed)


func _rail(b: Build, a: Vector3, c: Vector3, nome: String, box := 0.0) -> void:
	rails.append({"a": a, "b": c, "nome": nome})
	if box > 0.0:
		return
	b.color(Color("#d8a020"), 0.3)
	b.cyl(a, c, 0.032, 16)
	var L := a.distance_to(c)
	for i in int(L / 1.8) + 1:
		var q := a.lerp(c, clampf((i * 1.8 + 0.2) / L, 0, 1))
		var base := Vector3(q.x, H(q.x,q.z), q.z)
		b.color("#c3a043",0.33).cyl(base,q,0.025,12)
		b.color("#555c62",0.32).box(base+Vector3.UP*0.011,Vector3(0.16,0.022,0.13))
		for s: float in [-1.0,1.0]:
			var bolt := base+Vector3(s*0.056,0.02,0)
			b.cyl(bolt,bolt+Vector3.UP*0.014,0.010,6)


func _street() -> void:
	bound = Vector2(9.4, 18.6)
	_h = func(x: float, z: float) -> float:
		var ax := absf(x)
		var y := 0.0
		if z < -4.0:
			y = 1.2
		elif ax < 2.5 and z < -1.9:
			y = 1.2 - 0.2 * (floorf((z + 4.0) / 0.35) + 1.0)
			y = maxf(y, 0.0)
		elif ax < 3.1 and z < -1.4:
			y = 1.2
		elif ax >= 3.1 and z < -0.4:
			y = 1.2 * (1.0 - smoothstep(0.0, 1.0, (z + 4.0) / 3.6))
		# mureta ao lado da escada
		if ax >= 2.5 and ax < 3.1 and z > -4.6 and z < -1.0:
			y = 1.2 + 0.42 - maxf(0.0, (z + 4.0)) * 0.42
			y = maxf(y, 0.0)
		# caixa com rampa dos dois lados
		var fx := Terrain.ramp(3.6 - ax, 0.0, 1.4)
		var fz := Terrain.ramp(4.2 - absf(z - 7.0), 0.0, 2.6)
		y = maxf(y, 0.85 * minf(fx, fz))
		# borda baixa
		if x > 5.6 and x < 6.4 and z > 3.0 and z < 9.5:
			y = maxf(y, 0.38)
		y += Terrain.quarter(18.6 - z, 2.3, 1.9)
		y += Terrain.quarter(z + 18.6, 2.1, 1.6)
		return maxf(y, Terrain.ramp(ax, 8.6, 10.4) * 1.5 + (1.2 if z < -4.0 else 0.0)) if ax > 8.6 else y
	_base(Vector2(11, 20.6), Color("#c7c2b8"), Color("#a9a59d"))
	var b := Build.new()
	_rail(b, Vector3(0, 1.92, -4.4), Vector3(0, 0.62, -1.0), "corrimão")
	_rail(b, Vector3(-6.0, 0.42, 3.0), Vector3(-6.0, 0.42, 9.5), "barra")
	_rail(b, Vector3(6.0, 0.41, 3.0), Vector3(6.0, 0.41, 9.5), "borda", 1.0)
	_rail(b, Vector3(0, 1.22, 5.2), Vector3(0, 1.22, 8.8), "trilho da caixa")
	_rail(b, Vector3(2.8, 1.62, -4.5), Vector3(2.8, 0.42, -1.1), "mureta", 1.0)
	_rail(b, Vector3(-2.8, 1.62, -4.5), Vector3(-2.8, 0.42, -1.1), "mureta", 1.0)
	_coping(b, [Vector3(-8.6, 1.9, 18.6), Vector3(8.6, 1.9, 18.6)])
	_coping(b, [Vector3(-8.6, 2.8, -18.6), Vector3(8.6, 2.8, -18.6)])
	b.color(Hud.CORAL, 0.5)
	for q: Array in [[5.6, 3.0, 9.5], [6.4, 3.0, 9.5]]:
		b.box(Vector3(q[0], 0.36, (float(q[1]) + float(q[2])) * 0.5), Vector3(0.05, 0.05, 6.5))
	b.color(Hud.TEAL, 0.5)
	for i in 6:
		b.box(Vector3(0, 1.21 - 0.2 * i, -3.98 + 0.35 * i), Vector3(5.0, 0.03, 0.05))
	add_child(b.node())
	spawn = Vector3(0, 0, -12)


func _park() -> void:
	bound = Vector2(9.0, 15.0)
	_h = func(x: float, z: float) -> float:
		var d := -Terrain.rbox(Vector2(x, z), Vector2(9.0, 15.0), 5.0)
		var y := Terrain.quarter(d, 2.6, 2.1)
		var s := Terrain.rbox(Vector2(x, z + 1.0), Vector2(3.4, 0.35), 0.3)
		y = maxf(y, Terrain.quarter(s, 1.8, 1.45))
		var c := Vector2(x + 4.6, z - 7.0).length() - 0.7
		return maxf(y, Terrain.quarter(c, 1.5, 1.0))
	_base(Vector2(11.5, 17.5), Color("#8fc3cf"), Color("#74a9b8"))
	var b := Build.new()
	var o: Array = []
	for i in 72:
		var a := TAU * i / 72.0
		var dir := Vector2(cos(a), sin(a))
		var lo := 0.0
		var hi := 24.0
		for k in 22:
			var mid := (lo + hi) * 0.5
			if Terrain.rbox(dir * mid, Vector2(9, 15), 5.0) < 0.0:
				lo = mid
			else:
				hi = mid
		o.append(Vector3(dir.x * lo, 2.12, dir.y * lo))
	_coping(b, o, true)
	for sg: float in [-1.0, 1.0]:
		_coping(b, [Vector3(-3.4, 1.47, -1.0 + 0.35 * sg), Vector3(3.4, 1.47, -1.0 + 0.35 * sg)])
	add_child(b.node())
	for i in o.size():
		rails.append({"a": o[i], "b": o[(i + 1) % o.size()], "nome": "borda", "liga": true})
	rails.append({"a": Vector3(-3.4, 1.5, -1.0), "b": Vector3(3.4, 1.5, -1.0), "nome": "crista"})
	spawn = Vector3(0, 0, -11)


func _bmx() -> void:
	bound = Vector2(12.0, 21.0)
	_h = func(x: float, z: float) -> float:
		var ax := absf(x)
		var y := Terrain.quarter(21.0 - absf(z), 3.0, 2.5)
		# caixa central: subida, vão e recepção
		if ax < 3.2:
			var u := absf(z)
			if u < 6.4:
				var k := Terrain.ramp(6.4 - u, 0.0, 4.4)
				y = maxf(y, 1.75 * k * k * (1.6 - 0.6 * k))
		# espinha à direita, meio cano à esquerda
		if x > 5.0:
			var s := Terrain.rbox(Vector2(x - 8.5, z), Vector2(3.2, 0.3), 0.3)
			y = maxf(y, Terrain.quarter(s, 2.3, 1.8))
		return maxf(y, Terrain.quarter(12.0 + x, 2.6, 2.0))
	_base(Vector2(14.0, 23.6), Color("#d9b98f"), Color("#c39f73"))
	var b := Build.new()
	for sg: float in [-1.0, 1.0]:
		_coping(b, [Vector3(-12, 2.52, 21.0 * sg), Vector3(14, 2.52, 21.0 * sg)])
		_coping(b, [Vector3(5.4, 1.82, 0.3 * sg), Vector3(11.6, 1.82, 0.3 * sg)])
		b.color(Hud.CORAL, 0.6)
		b.box(Vector3(0, 1.76, 2.0 * sg), Vector3(6.4, 0.03, 0.12))
	_coping(b, [Vector3(-12, 2.02, -21), Vector3(-12, 2.02, 21)])
	add_child(b.node())
	spawn = Vector3(0, 0, -15)


## Shape de 8,1 polegadas. Uma seção côncava dá apoio às bordas dos
## tênis. As pontas sobem antes de fechar, com o nose um pouco mais longo.
func _deck(c: Color, c2: Color) -> Node3D:
	var b := Build.new()
	var prev: Array = []
	var rows := 48 if Stage.quality > 0 else 26
	for i in rows+1:
		var z := lerpf(-0.406,0.419,float(i)/rows)
		var edge := absf(z) - (0.013 if z>0 else 0.0)
		var bend := clampf((edge-0.239)/0.167,0.0,1.0)
		var tip := clampf((edge-0.306)/0.100,0.0,1.0)
		var half := 0.103 * sqrt(maxf(0.001,1.0-tip*tip))
		var lift := bend*bend*(0.064 if z>0 else 0.055)
		var verts := []
		for j in 9:
			var u := float(j-4)/4.0
			verts.append(Vector3(half*u,0.103+lift+0.009*u*u*(1.0-tip),z))
		var drop := Vector3.DOWN * 0.011
		if i > 0:
			for j in 8:
				b.color("#23252a",0.90).mat("borracha")
				b.quad(prev[j],prev[j+1],verts[j+1],verts[j])
				b.color(c2 if j in [0,7] or absf(z+0.12)<0.026 else c,0.43).mat("vinil")
				b.quad(prev[j]+drop,verts[j]+drop,verts[j+1]+drop,prev[j+1]+drop)
			for j in [0,8]:
				var l: Vector3 = prev[j] if j==0 else verts[j]
				var r: Vector3 = verts[j] if j==0 else prev[j]
				for ply in 3:
					var h := drop*float(ply)/3.0
					b.color("#ad6938" if ply==1 else "#e3b778",0.58).mat("madeira")
					b.quad(l+h,r+h,r+h+drop/3.0,l+h+drop/3.0)
		if i==0 or i==rows:
			b.color("#bf8854")
			for j in 8:
				var q := j if i==0 else 7-j
				var l: Vector3 = verts[q if i==0 else q+1]
				var r: Vector3 = verts[q+1 if i==0 else q]
				b.quad(l,l+drop,r+drop,r)
		prev = verts
	for z: float in [-0.207,0.207]:
		b.color("#9ba1a7",0.39).mat("metal_escovado")
		b.box(Vector3(0,0.087,z),Vector3(0.056,0.012,0.069))
		b.cyl(Vector3(0,0.085,z+0.023*signf(z)),Vector3(0,0.030,z),0.011,12)
		b.tube([Vector3(-0.077,0.029,z),Vector3(0,0.034,z),Vector3(0.077,0.029,z)],[0.010,0.017,0.010],12)
		b.color(c2,0.57).mat("vinil")
		b.cyl(Vector3(0,0.046,z),Vector3(0,0.066,z),0.014,16)
		for x: float in [-1.0,1.0]:
			b.color("#5e646b",0.38).mat("metal_escovado")
			for d: float in [-0.024,0.024]:
				b.cyl(Vector3(x*0.021,0.09,z+d),Vector3(x*0.021,0.1045,z+d),0.0039,8)
			var axle := Vector3(x,0,0)
			var hub := Vector3(x*0.087,0.029,z)
			b.cyl(hub-axle*0.029,hub+axle*0.019,0.004,10)
			b.color("#e3dbbf",0.61).mat("vinil")
			b.cyl(hub-axle*0.014,hub+axle*0.014,0.029,26)
			b.ring(hub+axle*0.013,0.025,0.0035,axle,26,7)
			b.color(c,0.51)
			b.ring(hub+axle*0.014,0.0185,0.0025,axle,26,6)
			b.color("#33373b",0.35).mat("metal_escovado")
			b.cyl(hub+axle*0.014,hub+axle*0.016,0.011,18)
			b.color("#b3b9ba",0.24).mat("metal_escovado")
			b.cyl(hub+axle*0.015,hub+axle*0.021,0.0065,6)
	return b.node()


func _spawn() -> void:
	p = Vector3(spawn.x, H(spawn.x, spawn.z), spawn.z)
	v = Vector3(0, 0, 3.4)
	yaw = 0.0
	cam_yaw = 0.0
	n = Vector3.UP
	up = Vector3.UP
	fw = Vector3.BACK
	_leg = 0


func _begin(i: int) -> void:
	mode = "chao"
	mt = 0.0
	moves = []
	total = 0.0
	line_size = 0
	link_time = 0.0
	last_trick = ""
	flip = {}
	grab = {}
	air_parts = []
	rail = {}
	man = {}
	used = {}
	cb_h = 0.0
	cb_err = 0.0
	switch = false
	push_t = 0.0
	push_weight = 0.0
	push_phase = 0.0
	compression = 0.0
	rebound = 0.0
	pop_buffer = 0.0
	ride_side = 0.0
	crouch = 0.0
	charge = 0.0
	best_trick = tipo == "rua" and i >= 2
	clock = run_len if not best_trick else 13.0
	_spawn()
	if best_trick:
		hud.say("MELHOR MANOBRA %d/3" % (i - 1), "Uma manobra só. Valem as duas melhores.", Hud.GOLD, 1.4)
	else:
		hud.say("VOLTA %d" % (i + 1), "%d segundos" % int(run_len), Hud.GOLD, 1.2)


func _tick(dt: float) -> void:
	mt += dt
	if mode == "chao" and man.is_empty():
		link_time = maxf(0.0, link_time - dt)
		if link_time <= 0.0:
			line_size = 0
	if acting:
		clock -= dt
		if clock <= 0.0 and mode in ["chao", "caiu"]:
			_close()
	match mode:
		"chao": _ground(dt)
		"ar": _air(dt)
		"trilho": _grind(dt)
		"caiu":
			# quem cai em velocidade não para na hora: rola com o embalo e só depois freia e se levanta
			var rolling := fall_fast and mt < 0.85
			v = v.move_toward(Vector3.ZERO, dt * (3.2 if rolling else 8.0))
			p.x += v.x * dt
			p.z += v.z * dt
			p.y = move_toward(p.y, H(p.x, p.z), dt * 6.0)
			board_v = board_v.move_toward(Vector3.ZERO, dt * 2.6)
			board_p += board_v * dt
			board_p.y = H(board_p.x, board_p.z) + 0.05
			board_roll += board_v.length() * dt * 3.4
			if fall_stage == 0 and mt > (0.95 if fall_fast else 1.15):
				fall_stage = 1
				if draw_anim:
					A().play("agachado", {"blend": 0.35})
			if mt > 2.0 and acting:
				_spawn()
				mode = "chao"
				mt = 0.0
		"fim":
			_ground(dt)
	_bounds()
	_place(dt)
	var sp := v.length()
	Sfx.loop("rola_skate" if not bmx else "roda", (0.12 + 0.07 * sp) if mode in ["chao", "fim"] and sp > 0.6 else 0.0, 0.7 + sp * 0.05)
	Sfx.loop("corrimao", 0.8 if mode == "trilho" else 0.0, 1.0)


func _bounds() -> void:
	var lx := bound.x + 1.0
	var lz := bound.y + 1.0
	if absf(p.x) > lx:
		p.x = signf(p.x) * lx
		v.x = -v.x * 0.4
	if absf(p.z) > lz:
		p.z = signf(p.z) * lz
		v.z = -v.z * 0.4


var _dbg_fall := float(OS.get_environment("QUEDA")) if OS.has_environment("QUEDA") else -1.0   # teste: cai aos N segundos de chão

func _ground(dt: float) -> void:
	var stop := mode == "fim"
	if _dbg_fall >= 0.0 and acting:
		_dbg_fall -= dt
		if _dbg_fall < 0.0 and v.length() > 3.4:
			_wipe("TESTE")
			return
		_dbg_fall = maxf(_dbg_fall, 0.0)
	n = Terrain.normal(_h, p.x, p.z)
	var sp := v.length()
	var steer := 0.0 if stop else -Ctl.dir.x
	# Curva pelo peso nos eixos. A velocidade limita o quanto dá para
	# fechar sem escorregar. A transferência de lado leva alguns quadros.
	var grip := 1.0 - 0.23*smoothstep(6.0,11.5,sp)
	ride_side = move_toward(ride_side,steer,dt*(10.8 if bmx else 14.0)*grip)
	steer = ride_side
	if not bmx and Ctl.hit("x") and (charge>0.04 or Ctl.up("a")):
		pop_buffer = 0.16
		pop_key = _key()+("+" if Ctl.held("l") else "")
	else:
		pop_buffer = maxf(0.0,pop_buffer-dt)
	var flat := n.y > 0.94
	if not man.is_empty():
		_manual(dt, sp, flat)
		if mode != "chao":
			return
	if sp > 0.3:
		# curva com os eixos: fecha mais devagar quando está rápido e raspa um pouco de velocidade
		v = v.rotated(n.normalized(), steer * dt * (1.0 - 0.17 * game_plan) * (3.1 if not bmx else 2.6) * lerpf(1.12, 0.80, clampf((sp - 3.0) / 7.0, 0.0, 1.0)))
		v *= 1.0 - absf(steer) * (0.07 - 0.029 * game_plan) * dt
	if man.is_empty() and not bmx and not stop and flat and sp > 2.0 and mt > 0.05 and Ctl.hit("b"):
		_man_start()
	lean = lerpf(lean, -steer, 1.0 - exp(-dt * 8.0))
	# remada ou pedalada: sozinho até a velocidade de cruzeiro; para cima força mais
	var top := (6.4 if not bmx else 7.8) + (1.5 if Ctl.dir.y > 0.3 else 0.0) - (4.0 if Ctl.dir.y < -0.4 else 0.0)
	if stop:
		top = 0.0
	if not man.is_empty():
		push_t = 0.0
		v *= 1.0 - 0.10 * dt
	elif flat:
		var d := v.normalized() if sp > 0.2 else Vector3(sin(yaw), 0, cos(yaw))
		if sp < top:
			v += d * dt * (3.6 if not Ctl.held("a") else 1.2)
			push_t += dt
		else:
			v -= d * dt * (0.9 if not stop else 4.0) * minf(1.0, sp)
			push_t = 0.0
	else:
		push_t = 0.0
		# Flexão na descida e extensão na subida, sem ganhar velocidade
		# mantendo uma tecla presa durante a volta inteira.
		var grade := clampf(v.y / maxf(1.0, sp), -1.0, 1.0)
		var loaded := maxf(0.0,-grade) * crouch
		var release := maxf(0.0,grade) * (1.0-crouch)
		v *= 1.0 + dt * (0.04 + 0.23 * (loaded + release) - 0.045*crouch*maxf(grade,0.0))
	v += (Vector3.DOWN * 9.8 - n * (Vector3.DOWN * 9.8).dot(n)) * dt
	v *= 1.0 - 0.035 * dt
	v = v.limit_length(11.5)
	crouch = lerpf(crouch, 1.0 if Ctl.held("a") and not stop else 0.0, 1.0 - exp(-dt * 11.0))
	if Ctl.held("a"):
		charge = minf(charge + dt * 2.2, 1.0)
	var q := p + v * dt
	var h := H(q.x, q.z)
	if h - q.y > 0.30 and h - p.y > 0.24:
		# bateu num degrau
		if sp > 5.0 and not stop:
			_wipe("BATEU NO OBSTÁCULO")
			return
		v = Vector3(-v.x, 0, -v.z) * 0.35
		return
	if Ctl.up("a") and not stop:
		_launch(true)
		return
	charge = charge if Ctl.held("a") else 0.0
	if h < q.y - 0.05 - 0.02 * sp:
		p = q
		_launch(false)
		return
	p = Vector3(q.x, h, q.z)
	var n2 := Terrain.normal(_h, p.x, p.z)
	var s2 := v.length()
	v = v - n2 * v.dot(n2)
	if v.length() > 0.05:
		v = v.normalized() * lerpf(v.length(), s2, 0.985)
	if Vector2(v.x, v.z).length() > 0.25:
		yaw = atan2(v.x, v.z)


func _man_start() -> void:
	man = {"t": 0.0, "bal": rng.randf_range(-0.25, 0.25), "dr": 0.0, "dt": 0.0}
	Sfx.play("skate_bate", 0.3, 1.3)


## Empinada: o corpo se equilibra nas rodas de trás e a sequência continua valendo.
func _manual(dt: float, sp: float, flat: bool) -> void:
	man["t"] = float(man["t"]) + dt
	man["dt"] = float(man["dt"]) - dt
	if float(man["dt"]) <= 0.0:
		man["dt"] = rng.randf_range(0.3, 0.6)
		man["dr"] = rng.randf_range(-0.9, 0.9) * byd(0.6, 1.0, 1.35) / ease_k()
	var b := float(man["bal"])
	b += (b * 1.5 + float(man["dr"]) - Ctl.dir.y * 3.0) * dt
	man["bal"] = b
	if b > 1.0 and mode == "chao":
		_wipe("CAIU PARA TRÁS")
		return
	if b < -1.0 or not Ctl.held("b") or not flat or sp < 1.2:
		_man_end()
		_bank()


func _man_end() -> void:
	var tt := float(man["t"])
	man = {}
	if tt > 0.25:
		air_parts.append(["Manual", 2.0 + 5.0 * minf(tt, 2.0)])


func _launch(jump: bool) -> void:
	if not man.is_empty():
		_man_end()
	var steep := n.y < 0.62 and v.y > 1.2
	vert = steep
	if jump:
		v += (n if not steep else Vector3.UP) * (2.75 + 1.55 * charge) * (1.0 if not steep else 0.7) * (1.0 if not bmx else 0.95)
		Sfx.play("skate_bate", 0.8)
	charge = 0.0
	if steep:
		# sai para cima e volta para a mesma rampa
		var out := Vector3(-n.x, 0, -n.z).normalized()
		v -= out * (v.dot(out) + 0.55)
		p -= out * 0.10
	mode = "ar"
	mt = 0.0
	spin = 0.0
	spin_v = 0.0
	flip = {}
	grab = {}
	air_y0 = p.y
	air_top = p.y
	clean_catch = false
	stick_time = 0.0
	landing = 0.0
	air_read = 0.0


func _key() -> String:
	if Ctl.dir.y > 0.5:
		return "u"
	if Ctl.dir.y < -0.5:
		return "d"
	return "l" if Ctl.dir.x < -0.5 else ("r" if Ctl.dir.x > 0.5 else "")


func _air(dt: float) -> void:
	# Arco balístico com passo central, resistência maior com os braços abertos.
	var drag := (0.002 if bmx else 0.0032) * (1.0 - 0.32*crouch)
	v *= exp(-drag*v.length()*dt)
	p += v * dt + Vector3.DOWN * 4.9 * dt*dt
	v.y -= 9.8 * dt
	air_top = maxf(air_top, p.y)
	crouch = lerpf(crouch, 0.55, 1.0 - exp(-dt * 8.0))
	stick_time = maxf(0.0,stick_time-dt)
	air_read -= dt
	if air_read <= 0.0:
		landing = _time_left()
		air_read = 0.065
	else:
		landing = maxf(0.0,landing-dt)
	if Ctl.hit("r") and stick_time <= 0.0:
		stick_time = 0.45
		clean_catch = landing <= byd(0.32,0.24,0.17) and landing > 0.02 and grab.is_empty() and (flip.is_empty() or float(flip["t"]) > float(flip["dur"])*0.8)
		if clean_catch:
			Ctl.rumble(0.18,0.07,0.06)
	if clean_catch:
		# Abre os braços e nivela o conjunto sem anular uma rotação incompleta.
		spin_v = move_toward(spin_v, 0.0, 2300.0 * dt)
		crouch = lerpf(crouch,0.86,1.0-exp(-12.0*dt))
	else:
		spin_v = lerpf(spin_v, -Ctl.dir.x * (430.0 if not bmx else 360.0), 1.0 - exp(-dt * 9.0))
	spin += spin_v * dt
	if not clean_catch and flip.is_empty() and (Ctl.hit("x") or pop_buffer>0.0):
		var trick := pop_key if pop_buffer>0.0 else _key()+("+" if Ctl.held("l") and not bmx else "")
		pop_buffer = 0.0
		if not grab.is_empty():
			_end_grab()
		var f: Array = TECH[trick.trim_suffix("+")] if trick.ends_with("+") else (B_FLIPS if bmx else FLIPS)[trick]
		flip = {"nome": f[0], "pts": f[1], "dur": float(f[2]), "t": 0.0, "k": trick}
		Sfx.play("vento_passa", 0.4, 1.3)
	if not flip.is_empty():
		flip["t"] = float(flip["t"]) + dt
		if float(flip["t"]) >= float(flip["dur"]):
			air_parts.append([str(flip["nome"]), float(flip["pts"])])
			flip = {}
	if not clean_catch and Ctl.held("y") and flip.is_empty():
		if grab.is_empty():
			var options := B_GRABS if bmx else (EXT_GRABS if Ctl.held("l") else GRABS)
			grab = {"nome": options[_key()], "t": 0.0}
		grab["t"] = float(grab["t"]) + dt
	elif not grab.is_empty():
		_end_grab()
	# trilho
	if Ctl.held("b") and v.y < 1.5 and not bmx and _snap_rail():
		return
	var h := H(p.x, p.z)
	if p.y <= h:
		if h - p.y > 0.45:
			_wipe("BATEU NO OBSTÁCULO")
			return
		p.y = h
		_land()


func _end_grab() -> void:
	if float(grab["t"]) > 0.16:
		air_parts.append([str(grab["nome"]), 3.0 + 6.0 * minf(float(grab["t"]), 1.0)])
	grab = {}


func _snap_rail() -> bool:
	for r: Dictionary in rails:
		var a: Vector3 = r["a"]
		var b: Vector3 = r["b"]
		var d := b - a
		var u := clampf((p - a).dot(d) / d.length_squared(), 0.0, 1.0)
		var q := a + d * u
		var gap := Vector2(p.x - q.x, p.z - q.z).length()
		if gap > 0.62 * ease_k() or p.y < q.y - 0.25 or p.y > q.y + 0.42:
			continue
		var s := v.dot(d.normalized())
		if absf(s) < 1.4 or (s > 0.0 and u > 0.96) or (s < 0.0 and u < 0.04):
			if not r.has("liga"):
				continue
		if absf(s) < 1.4:
			s = 2.6 * (1.0 if s >= 0.0 else -1.0)
		if not flip.is_empty() and float(flip["t"]) < float(flip["dur"]) * 0.75:
			return false
		if not flip.is_empty():
			air_parts.append([str(flip["nome"]), float(flip["pts"])])
			flip = {}
		var turned := int(round(absf(spin) / 90.0)) % 2 == 1
		if absf(spin) > 60.0:
			air_parts.append(["%d" % (int(round(absf(spin) / 90.0)) * 90), absf(spin) / 45.0])
		var gk: Array = GRINDS[_key()] if not turned else ["Boardslide", 7.5, 0.0]
		rail = {"r": r, "u": u, "s": s, "nome": gk[0], "pts": gk[1], "inc": gk[2]}
		bal = rng.randf_range(-0.2, 0.2)
		bal_d = 0.0
		spin = 90.0 if turned else 0.0
		mode = "trilho"
		mt = 0.0
		rail_t = 0.0
		crouch = 0.4
		Sfx.play("ferro", 0.35)
		cheer(0.45)
		return true
	return false


func _grind(dt: float) -> void:
	rail_t += dt
	var r: Dictionary = rail["r"]
	var a: Vector3 = r["a"]
	var b: Vector3 = r["b"]
	var L := a.distance_to(b)
	var s := float(rail["s"])
	var d := (b - a) / L
	s += (-9.8 * d.y * 0.8 - signf(s) * 0.7) * dt
	rail["s"] = s
	rail["u"] = float(rail["u"]) + s * dt / L
	p = a.lerp(b, clampf(float(rail["u"]), 0, 1))
	v = d * s
	yaw = atan2(v.x, v.z)
	n = Vector3.UP
	# equilíbrio: a tábua tomba para um lado e o corpo corrige
	if fmod(rail_t, 0.35) < dt:
		bal_d = rng.randf_range(-1.1, 1.1) * byd(0.6, 1.0, 1.35) / ease_k()
	bal += (bal * 1.8 + bal_d + Ctl.dir.x * 3.2) * dt
	if absf(bal) > 1.0 and rail_t > 0.2:
		_wipe("ESCAPOU DO TRILHO")
		return
	if fmod(rail_t, 0.12) < dt:
		Fx.at(spark, p, -v.normalized() + Vector3.UP * 0.5)
	var off := float(rail["u"]) > 1.0 or float(rail["u"]) < 0.0
	if off and r.has("liga") and rail_t < 2.0:
		# a borda do bowl é contínua: passa para o próximo trecho
		var i := rails.find(r)
		var m := 72
		rail["r"] = rails[(i + (1 if s > 0.0 else m - 1)) % m]
		rail["u"] = 0.0 if s > 0.0 else 1.0
		return
	if off or Ctl.hit("a") or absf(s) < 0.6 or rail_t > 2.2:
		air_parts.append(["%s na %s" % [rail["nome"], r["nome"]] if str(r["nome"]) in ["barra", "borda", "mureta", "crista"] else "%s no %s" % [rail["nome"], r["nome"]], float(rail["pts"]) + 7.0 * minf(rail_t, 1.4)])
		var jumped := Ctl.hit("a")
		v.y = 2.3 if jumped else 0.9
		if r.has("liga"):
			var c := Vector3(-p.x, 0, -p.z).normalized()
			v += c * 1.3
			p += c * 0.12
		mode = "ar"
		vert = false
		mt = 0.0
		spin = 0.0
		spin_v = 0.0
		flip = {}
		grab = {}
		air_y0 = p.y
		air_top = p.y


func _land() -> void:
	n = Terrain.normal(_h, p.x, p.z)
	var hit := -v.dot(n)
	if clean_catch:
		hit *= 0.89
	if not grab.is_empty():
		if float(grab["t"]) > 0.1 and Ctl.held("y") and dif > 0 and hit > 3.0:
			_wipe("NÃO SOLTOU A TEMPO")
			return
		_end_grab()
	if not flip.is_empty():
		if float(flip["t"]) < float(flip["dur"]) * (0.86 - 0.12 * (ease_k() - 1.0)):
			_wipe("FALTOU COMPLETAR O GIRO")
			return
		air_parts.append([str(flip["nome"]), float(flip["pts"])])
		flip = {}
	var half := roundf(spin / 180.0)
	var err := absf(spin - half * 180.0)
	if err > byd(72.0, 60.0, 48.0) * lerpf(1.0, ease_k(), 0.4):
		_wipe("ATERRISSOU DE LADO")
		return
	if hit > 8.6:
		_wipe("QUEDA PESADA")
		return
	var turn := int(absf(half)) * 180
	if turn >= 180:
		air_parts.push_front([str(turn), 2.5 + turn / 60.0])
	if int(absf(half)) % 2 == 1:
		switch = not switch
	var hgt := maxf(air_top - maxf(air_y0, p.y), 0.0)
	var flown := mt
	mode = "chao"
	mt = 0.0
	spin = 0.0
	Sfx.play("skate_bate", clampf(0.4 + hit * 0.08, 0.4, 1.0), 0.8)
	Fx.at(dust, p)
	if hit > 5.0:
		cam.shake = 0.18
	rebound = minf(3.2,maxf(hit,0.0)*0.52)
	crouch = maxf(crouch,lerpf(0.38,0.93,smoothstep(1.5,7.2,hit)))
	# velocidade segue a rampa
	var s := v.length()
	v = v - n * v.dot(n)
	if v.length() > 0.1 and n.y < 0.75:
		v = v.normalized() * lerpf(v.length(), s, 0.9)
	if air_parts.is_empty() and hgt > 0.9 and flown > 0.6:
		air_parts.append(["Aéreo", 3.0])
	# Dissipa energia ao pousar atravessado ou fora da inclinação da pista.
	v *= 1.0 - (0.026 if clean_catch else 0.075) * smoothstep(2.0,7.0,hit) - 0.085 * smoothstep(8.0,57.0,err)
	if clean_catch and not air_parts.is_empty() and err < 20.0:
		air_parts[-1][1] *= 1.12
		if acting:
			hud.pop("RECEPÇÃO LIMPA", Hud.TEAL, Vector2(hud.W*0.5,hud.H*0.37))
	cb_h += hgt if not air_parts.is_empty() else 0.0
	cb_err = maxf(cb_err, err)
	# segurou para empinar: a sequência continua
	if not bmx and Ctl.held("b") and n.y > 0.94 and v.length() > 2.0 and acting:
		_man_start()
		return
	_bank()


## Fecha a sequência e dá a nota: soma das manobras, altura, limpeza e variedade.
func _bank() -> void:
	var hgt := cb_h
	var err := cb_err
	cb_h = 0.0
	cb_err = 0.0
	if air_parts.is_empty():
		return
	var name := " + ".join(air_parts.map(func(q: Array) -> String: return q[0]))
	var pts := 0.0
	for q: Array in air_parts:
		# repetir a mesma manobra vale cada vez menos
		var c := int(used.get(q[0], 0))
		used[q[0]] = c + 1
		pts += float(q[1]) * pow(0.72, c)
	if switch and not bmx:
		pts *= 1.10
	if not best_trick:
		var continue_line := link_time > 0.0 and last_trick != name and err < 33.0
		line_size = mini(line_size + 1, 5) if continue_line else 1
		pts *= 1.0 + 0.055 * (line_size-1)
		last_trick = name
		link_time = 2.4
	pts *= 1.0 + 0.16 * (air_parts.size() - 1)
	pts += hgt * 4.0
	pts *= lerpf(1.08, 0.72, clampf(err / 60.0, 0.0, 1.0))
	if err < 10.0 and air_parts.size() > 1 and acting:
		Sfx.play("skate_bate", 0.5, 1.2)
	air_parts = []
	moves.append({"nome": name, "nota": pts})
	total += pts
	note("%s %.1f" % [name, pts])
	if acting:
		hud.pop("%s  +%s" % [name.to_upper(), Sport.num(pts, 1)], Hud.GOLD if pts > 14.0 else Hud.WHITE)
		if pts > 12.0:
			cheer(clampf(pts / 26.0, 0.5, 0.95))
		if best_trick:
			_close()


func score() -> float:
	return clampf(100.0 * (1.0 - exp(-total / (24.0 if best_trick else float({"rua": 135.0, "park": 145.0, "bmx": 84.0}[tipo])))), 0.0, 99.5)


func _close() -> void:
	if not acting:
		return
	if mode == "chao":
		mode = "fim"
	done(snappedf(clampf(score() + rng.randfn(0.0, 1.1), 0.0, 99.0), 0.01), "Melhor manobra" if best_trick else "Fim da volta")


func _wipe(why: String) -> void:
	line_size = 0
	link_time = 0.0
	mode = "caiu"
	mt = 0.0
	flip = {}
	grab = {}
	air_parts = []
	rail = {}
	man = {}
	cb_h = 0.0
	cb_err = 0.0
	spin = 0.0
	total *= 0.9
	p.y = maxf(p.y, H(p.x, p.z))
	var hv := Vector3(v.x, 0, v.z)
	fall_fast = hv.length() > 3.4
	fall_stage = 0
	# o skate sai para o lado e continua rolando; o corpo vai na direção em que vinha
	var side := hv.normalized().cross(Vector3.UP) * (1.0 if rng.randf() < 0.5 else -1.0)
	board_p = p + Vector3(0, 0.05, 0)
	board_v = hv * 0.85 + side * (1.2 + hv.length() * 0.15)
	board_roll = 0.0
	v = hv * (0.72 if fall_fast else 0.5)
	if fall_fast:
		yaw = atan2(hv.x, hv.z)
	Sfx.play("queda", 0.9)
	Sfx.aww(0.5)
	cam.shake = 0.35
	if draw_anim:
		if fall_fast:
			A().play("rolar", {"blend": 0.06, "speed": 1.15})
		else:
			A().play("queda", {"blend": 0.08, "from": 0.35, "speed": 1.5})
	if acting:
		hud.pop(why, Hud.CORAL)
		if best_trick:
			total = 0.0
			after(0.6, _close)


## Street: melhor volta mais as duas melhores manobras. Park e BMX: melhor volta.
func best(i: int, upto := 99) -> float:
	var m: Array = (marks[i] as Array).slice(0, mini(upto, marks[i].size()))
	if m.is_empty():
		return -1.0
	if tipo != "rua":
		return float(m.max())
	var t2: Array = m.slice(2)
	t2.sort()
	t2.reverse()
	return float(m.slice(0, 2).max()) + (float(t2[0]) if t2.size() > 0 else 0.0) + (float(t2[1]) if t2.size() > 1 else 0.0)


func rival_mark(i: int) -> float:
	var u := clampf((power(i) - 0.35) / 0.65, 0.0, 1.05)
	if rng.randf() < 0.24:
		return rng.randf_range(0.0, 30.0) if tipo == "rua" and attempt >= 2 else rng.randf_range(32.0, 55.0)
	return clampf(lerpf(float(span[0]), float(span[1]), u) + rng.randfn(-3.0, 4.5), 20.0, 98.0)


# ------------------------------------------------------------------ corpo

func _place(dt: float) -> void:
	var a := A()
	var step := minf(dt,1.0/30.0)
	rebound -= (205.0*compression + 21.0*rebound)*step
	compression = clampf(compression + rebound*step,0.0,0.116)
	var k := 1.0 - exp(-dt * 16.0) if dt > 0.0 else 1.0
	var tup := n
	if mode=="chao" and n.y>0.45:
		# O apoio na transição passa pelas rodas da frente e de trás.
		var wheel := 0.49 if bmx else 0.185
		var front := Vector3(sin(yaw),0,cos(yaw))
		var ray := front*wheel
		var dh := H(p.x+ray.x,p.z+ray.z)-H(p.x-ray.x,p.z-ray.z)
		if absf(dh) < 2.8*wheel:
			var slope := front*2.0*wheel+Vector3.UP*dh
			tup = n.slide(slope.normalized()).normalized()
	if mode == "ar":
		tup = up.lerp(Vector3.UP if not vert else up, 0.04).normalized()
		if vert:
			# no quarter o corpo acompanha: sobe de costas, desce de frente para a rampa
			var d := v.normalized()
			tup = (up - d * up.dot(d))
			tup = tup.normalized() if tup.length() > 0.05 else up
	elif mode == "trilho":
		tup = Vector3.UP
	up = up.lerp(tup, k).normalized() if up.dot(tup) > -0.9 else tup
	var hd := v if v.length() > 0.4 else Vector3(sin(yaw), 0, cos(yaw))
	if mode == "ar" and not vert:
		hd = Vector3(v.x, 0, v.z)
	hd = hd - up * hd.dot(up)
	if hd.length() > 0.05:
		hd = hd.normalized()
		if fw.dot(hd) < -0.6 and mode in ["ar", "chao"]:
			fw = -fw       # voltou de costas: continua andando para o outro lado
		fw = fw.lerp(hd, k).normalized() if fw.dot(hd) > -0.9 else hd
	var f := (fw - up * fw.dot(up)).normalized()
	var B := Basis(up.cross(f).normalized(), up, f).orthonormalized()
	if switch and not bmx:
		B = B * Basis(Vector3.UP,PI)
	if spin != 0.0:
		B = B * Basis(Vector3.UP, deg_to_rad(spin))
	B = B * Basis(Vector3.BACK, lean * 0.16 * (1.0 if mode == "chao" else 0.0))
	if mode == "trilho":
		B = B * Basis(Vector3.BACK, -bal * 0.30)
	if mode == "caiu":
		a.transform = Transform3D(Basis(Vector3.UP, yaw), p)
		board.position = board_p
		# rola e gira enquanto tem embalo e assenta de lado (a bicicleta) ou virado (o skate)
		var bk := clampf(board_v.length() / 2.0, 0.0, 1.0)
		board.rotation = Vector3(0, yaw + board_roll * 0.6, lerpf(1.4 if bmx else PI, (1.4 if bmx else PI) + sin(board_roll * 2.0) * 1.2, bk))
		return
	var bb := B
	var bp := p
	var rider := B
	var hop := 0.0
	if not flip.is_empty():
		var u := clampf(float(flip["t"]) / float(flip["dur"]), 0, 1)
		var e := smoothstep(0.0, 1.0, u)
		hop = sin(PI * u)
		var kk: String = flip["k"]
		if bmx:
			match kk:
				"u", "d":
					var R := Basis(Vector3.RIGHT, TAU * e * (1.0 if kk == "u" else -1.0))
					bb = B * R
					rider = bb
					bp = p + B * (Vector3(0, 0.75, 0) - R * Vector3(0, 0.75, 0))
				"l":
					bb = B * Basis(Vector3.UP, sin(TAU * u) * 0.5)
				_:
					bb = B * Basis(Vector3.UP, TAU * e)
		else:
			match kk:
				"+","l+","r+","u+","d+":
					var tech: Array = TECH[kk.trim_suffix("+")]
					var angle := TAU * smoothstep(0.02,0.96,u)
					bb = B * Basis(Vector3.UP,float(tech[3])*angle)*Basis(Vector3.BACK,float(tech[4])*angle)
				"r": bb = B * Basis(Vector3.UP, PI * e)
				"d": bb = B * Basis(Vector3.UP, TAU * e) * Basis(Vector3.BACK, TAU * e)
				"u": bb = B * Basis(Vector3.UP, PI * e) * Basis(Vector3.BACK, TAU * e)
				"l": bb = B * Basis(Vector3.BACK, -TAU * e)
				_: bb = B * Basis(Vector3.BACK, TAU * e)
			bp = p + up * 0.17 * hop
	if mode == "ar" and not bmx and flip.is_empty():
		# batida do tail: o bico sobe primeiro e o pé da frente nivela a tábua
		var pk := clampf(1.0 - mt * 3.6, 0.0, 1.0) if not vert else 0.0
		bb = bb * Basis(Vector3.RIGHT, -0.50 * pk)
		bp += up * 0.12 * pk
	elif mode == "trilho":
		bb = bb * Basis(Vector3.RIGHT, float(rail["inc"]))
	elif not man.is_empty():
		var inc := 0.24 + 0.14 * float(man["bal"])
		bb = bb * Basis(Vector3.RIGHT, -inc)
		bp += up * sin(inc) * 0.21
	if not bmx and not grab.is_empty():
		var reach := smoothstep(0.0,0.22,float(grab.t))
		var tilt := float({"Method":0.67,"Japan":-0.47,"Crail":-0.24}.get(grab.nome,0.0))
		bb = bb * Basis(Vector3.BACK,tilt*reach)
		bp += up * (0.08+0.14*absf(tilt))*reach
	board.transform = Transform3D(bb, bp)
	a.transform = Transform3D(rider, bp if bmx else p)
	if not draw_anim:
		return
	if bmx:
		_bike_pose(a, dt, hop)
	else:
		_skate_pose(a, dt, hop)


func _skate_pose(a: Athlete, dt: float, hop: float) -> void:
	var r := STANCE.duplicate()
	var k := a.hip_h / 0.95
	var lo := clampf(crouch, 0, 1)
	var air := 1.0 if mode == "ar" else 0.0
	var pushing := push_t > 0.065 and mode == "chao" and lo < 0.29 and man.is_empty() and not switch
	if pushing and push_weight <= 0.0:
		push_phase = 0.77
	push_weight = move_toward(push_weight, 1.0 if pushing else 0.0, dt * (5.8 if pushing else 7.4))
	if mode != "chao":
		push_weight = 0.0
	var load := smoothstep(0.0, 0.10, compression)
	# Solta os dedos em voo. O cotovelo acompanha a transferência
	# lateral sem dobrar para dentro do peito no pouso.
	r.open_hands = lerpf(-0.37, 0.52, maxf(air, load))
	r.hrp = Vector3(-0.51, -0.76, 0.78)
	r.hlp = Vector3(-0.67, -0.62, -0.81)
	a.grip = [0.19, 0.19]
	r["hip"] = Vector3(-0.04, lerpf(0.88, 0.56, lo) + 0.10 * air + 0.06 * hop, 0)
	r["spine"] = Vector3(lerpf(14, 42, lo), -22 + lean * 14.0, 0)
	var arm := 0.18 * air + 0.10 * lean
	var arc := sin(PI * clampf(mt / 0.78, 0, 1)) * air
	r["hr"] = Vector3(0.16 + 0.13 * hop, lerpf(1.10, 0.86, lo) + arm + 0.26 * arc, 0.56 + 0.13 * arc)
	r["hl"] = Vector3(-0.13 + 0.12 * arc, lerpf(1.12, 0.94, lo) + arm + 0.14 * air - 0.11 * hop, -0.56 - 0.18 * arc)
	for q: String in ["hip", "hr", "hl"]:
		r[q] = (r[q] as Vector3) * k
	var lift := 0.24 * hop
	# o pé fica onde a tábua está, inclinada ou não; no giro ele solta, chuta a borda e espera a tábua voltar
	var rel := a.transform.affine_inverse() * board.transform
	var on := 1.0 - smoothstep(0.0, 0.25, hop)
	if not flip.is_empty() and fposmod(float(flip.t)/float(flip.dur),1.0)>0.50:
		# A tábua é quase simétrica. Após um shove-it de meia volta os pés
		# voltam na posição de contato oposta sobre a madeira.
		if str(flip.k) in ["l+","r+","r","u"]:
			rel.basis *= Basis(Vector3.UP,PI)
	var front_foot := Vector3(0.0, 0.19 + lift + 0.05 * air, 0.23)
	var back_foot := Vector3(0.0, 0.19 + lift, -0.27)
	if hop > 0.0 and not flip.is_empty():
		var u := float(flip["t"]) / float(flip["dur"])
		var kick := sin(PI * clampf(u / 0.45, 0.0, 1.0))
		var sd: float = {"l": 1.0, "l+":1.0, "u+":1.0, "r": 0.0, "d+":0.0}.get(str(flip["k"]), -1.0)
		front_foot += Vector3(0.20 * sd * kick, 0.04 * kick, 0.16 * kick)
		back_foot += Vector3(-0.10 * sd * kick if str(flip["k"]) != "l" else 0.0, 0.05 * kick, 0.0)
	# O centro da sola fica sobre a lixa. A base de cada pé acompanha
	# a inclinação do shape e se solta durante o giro da prancha.
	for i in 2:
		var foot := "fl" if i == 0 else "fr"
		var facing: Vector3 = r[foot + "f"]
		var ankle: Vector3 = a.gp[Athlete.Bn.PE_E if i == 0 else Athlete.Bn.PE_D]
		var across := facing.normalized()
		var support := Vector3(0, 0.113 + ankle.y, -0.256 if i == 0 else 0.225) - across * 0.048 * k
		r[foot] = (back_foot if i == 0 else front_foot).lerp(rel * support, on)
		r[foot + "f"] = across.lerp(rel.basis * across, on).normalized()
		r[foot + "n"] = Vector3.DOWN.lerp(-rel.basis.y, on).normalized()
	if not man.is_empty():
		var mb := float(man["bal"])
		r["hip"] = (r["hip"] as Vector3) + Vector3(0, -0.10, -0.13 - 0.05 * mb)
		r["hr"] = Vector3(0.40, 1.22 + 0.12 * mb, 0.50) * k
		r["hl"] = Vector3(-0.40, 1.22 - 0.12 * mb, -0.50) * k
	elif mode == "trilho":
		r["hr"] = Vector3(0.30, 1.22 + 0.25 * bal, 0.62) * k
		r["hl"] = Vector3(-0.30, 1.22 - 0.25 * bal, -0.62) * k
	if not grab.is_empty():
		var g: Array = HANDS[grab.nome]
		var reach := smoothstep(0.0,0.20,float(grab.t))
		r[g[0]] = (r[g[0]] as Vector3).lerp(rel * (g[1] as Vector3),reach)
		a.grip[0 if g[0] == "hl" else 1] = lerpf(0.19, 0.84, reach)
		r.hip = (r.hip as Vector3).lerp(Vector3(-0.04,0.57,0.0)*k,reach)
		var twist := float({"Crail":-58.0,"Method":12.0,"Japan":-33.0}.get(grab.nome,-20.0))
		r.spine = (r.spine as Vector3).lerp(Vector3(49,twist,lean*14.0),reach)
		if grab.nome == "Benihana":
			r.fl = (r.fl as Vector3).lerp(Vector3(-0.18,0.51,-0.83),reach)
			r.hl = (r.hl as Vector3).lerp(Vector3(0.0,0.24,-0.30),reach)
		elif grab.nome in ["Method","Japan"]:
			r.hl = (r.hl as Vector3).lerp(Vector3(-0.34,1.34,-0.28)*k,reach)
	elif push_weight > 0.0 and mode == "chao" and man.is_empty():
		# remada: o pé de trás desce e empurra o chão
		var cadence := clampf(0.95 + 0.068 * v.length(), 0.96, 1.47)
		push_phase = fposmod(push_phase + dt * cadence, 1.0)
		var c := push_phase
		# No apoio a sola acompanha a velocidade do chão. No retorno,
		# o joelho se recolhe antes de o pé passar à frente do quadril.
		var travel := minf(0.91 * k, 0.50 * v.length() / cadence)
		var ground := clampf(cadence * travel / maxf(v.length(), 0.1), 0.08, 0.50)
		var lift_t := clampf((c-ground)/(1.0-ground),0.0,1.0)
		var z := (0.36 - (c / ground if c < ground else 1.0 - smoothstep(0.0, 1.0, lift_t))) * travel
		var recovery := sin(PI * lift_t)
		var ankle: Vector3 = a.gp[Athlete.Bn.PE_E]
		var y := ankle.y + 0.215 * k * recovery
		var cycle := sin(TAU * c)
		var pitch := -0.27 * smoothstep(0.0, 0.24, lift_t) * (1.0 - smoothstep(0.43, 0.95, lift_t))
		var stroke := {
			"rot":Vector3(7.0, 31.0 + 5.0 * cycle, 0.0),
			"spine":Vector3(22.0 + 4.0 * recovery, -17.0 - 9.0 * cycle, 3.0 * cycle),
			"head":Vector3(-15, -9, 0),
			"hip":Vector3(-0.015, 0.77 + 0.031 * recovery, 0.046 + 0.07 * z) * k,
			"fr":Vector3(0, (r.fr as Vector3).y, 0.155), "frf":Vector3(0.21, 0, 1), "frp":Vector3(0.14, 0.2, 1),
			"fl":Vector3(0.224 + recovery * 0.048, y, z), "flf":Vector3(0.04, pitch, 1), "flp":Vector3(0.26, 0.2, 1),
			"hr":Vector3(-0.32, 0.97 + 0.11 * cycle, 0.16 - 0.39 * z) * k,
			"hl":Vector3(0.41, 0.95 - 0.09 * cycle, 0.1 + 0.41 * z) * k,
			"hrp":Vector3(-0.7, -0.5, -0.7), "hlp":Vector3(0.76, -0.44, -0.72)}
		var blend := smoothstep(0.0, 1.0, push_weight)
		for key: String in stroke:
			r[key] = (r[key] as Vector3).lerp(stroke[key], blend)
		# Levanta a sola ao cruzar a borda, tanto na saída quanto no retorno.
		r.fl.y += 0.125 * sin(PI * blend)
	r.hip += Vector3(lean*0.08,-compression,-compression*0.4)
	r.spine += Vector3(compression*85.0, -clampf(spin_v*0.045,-16.0,16.0), -lean*10.0)
	r.hl += Vector3(-lean*0.06, compression*1.2+lean*0.12,0.0)
	r.hr += Vector3(-lean*0.06, compression*1.2-lean*0.12,0.0)
	if switch:
		r.head = Vector3(-7,54,0)
	a.set_rig(r, 0.075 if mode=="ar" else 0.12)


func _bike_pose(a: Athlete, dt: float, hop: float) -> void:
	if mode == "ar":
		roll_speed *= exp(-dt * 0.085)
	else:
		roll_speed = v.length()
	roll_distance += roll_speed * dt
	if push_t > 0.1 and mode == "chao":
		fakie += v.length() * dt * 0.28
	else:
		fakie = Rider.coast(fakie, dt)
	var r := Rider.cycle(a, fakie, "bmx", 1.0, 0.0)
	var k := a.hip_h / 0.95
	var lo := clampf(crouch, 0, 1)
	r["hip"] = (r["hip"] as Vector3) + Vector3(0, -0.16 * lo * k - compression, -0.10 * lo)
	if hop > 0.0 and not str(flip["k"]) in ["u", "d"]:
		# a bicicleta gira debaixo do corpo encolhido
		var tuck := smoothstep(0.02, 0.56, hop)
		if flip.k == "l":
			# Barspin. Os pés ficam nos pedais e as mãos dão espaço à barra.
			for i in 2:
				var hand := "hl" if i == 0 else "hr"
				var sign_x := 1.0 if i == 0 else -1.0
				r[hand] += Vector3(0.14 * sign_x, 0.16, -0.07) * tuck
				a.grip[i] *= 1.0 - 0.88 * tuck
		else:
			r.fl = r.fl.lerp(Vector3(0.23, 0.72, 0.05), tuck)
			r.fr = r.fr.lerp(Vector3(-0.23, 0.72, -0.05), tuck)
			r.hip = r.hip.lerp(Vector3(0, 1.08 * k, -0.18), tuck)
	if not grab.is_empty():
		var u := smoothstep(0.0, 0.22, float(grab["t"]))
		match str(grab["nome"]):
			"No-hander", "Tuck no-hander":
				a.grip = [0.82 - 0.76*u, 0.82 - 0.76*u]
				r["hl"] = (r["hl"] as Vector3).lerp(Vector3(0.78, 1.35, 0.0) * k, u)
				r["hr"] = (r["hr"] as Vector3).lerp(Vector3(-0.78, 1.35, 0.0) * k, u)
			"Can-can":
				r["fl"] = (r["fl"] as Vector3).lerp(Vector3(-0.55, 0.62, 0.45), u)
			"Superman":
				r["hip"] = (r["hip"] as Vector3).lerp(Vector3(0, 1.18, -0.62) * k, u)
				r["rot"] = Vector3(78, 0, 0)
				r["fl"] = (r["fl"] as Vector3).lerp(Vector3(0.12, 1.22, -1.42) * k, u)
				r["fr"] = (r["fr"] as Vector3).lerp(Vector3(-0.12, 1.22, -1.42) * k, u)
			"Turndown":
				r["rot"] = Vector3(20, 40 * u, 0)
	a.set_rig(r, 0.14)
	Gear.spin(board, "bmx", roll_distance, fakie)


# ------------------------------------------------------------------ câmera, placar e robô

func _intro_cam(u: float) -> void:
	cam.to(Vector3(lerpf(12, 7, u), lerpf(8, 3.6, u), lerpf(bound.y, 2.0, u)), Vector3(0, 0.9, lerpf(0, -8, u)), 46, 2.5)


func step(dt: float) -> void:
	if phase != "intro":
		var h := Vector2(v.x, v.z)
		if h.length() > 1.6 and mode != "caiu":
			cam_yaw = lerp_angle(cam_yaw, atan2(h.x, h.y), 1.0 - exp(-dt * (2.6 if mode == "chao" else 1.2)))
		var d := Vector3(sin(cam_yaw), 0, cos(cam_yaw))
		var c := p - d * (4.4 if not bmx else 5.4) + Vector3.UP * 1.9
		c.y = maxf(c.y, H(clampf(c.x, -bound.x - 1.5, bound.x + 1.5), clampf(c.z, -bound.y - 1.5, bound.y + 1.5)) + 1.0)
		cam.to(c, p + d * 0.9 + Vector3.UP * 0.85, 54, 6.0)
	super.step(dt)


func _chase() -> Array:
	return [] if phase == "intro" else [p, cam_yaw, 3.2, 1.7]


func _hud(h: Hud) -> void:
	if phase == "intro":
		return
	draw_board(h)
	if phase != "play" or not acting:
		return
	h.clock("%d" % int(ceilf(maxf(clock, 0.0))), "Nota %s" % Sport.num(score(), 1), h.W * 0.5)
	if link_time > 0.0:
		h.text(Vector2(64,h.H-212), "LINHA  ×%d" % line_size, 23, Hud.GOLD, "destaque", -1, 5)
		h.bar(Rect2(64,h.H-188,182,7), link_time / 2.4, Hud.GOLD)
	if mode == "ar":
		var label := str(flip.get("nome", grab.get("nome", "No ar")))
		var good := landing <= byd(0.32,0.24,0.17) and grab.is_empty()
		var landing_tip := "{r} firmar" if not clean_catch else "Recepção preparada"
		h.hint("%s   ·   %d°   ·   %s s   ·   %s" % [label, roundi(absf(spin)), Sport.num(landing,2), landing_tip],h.H-113,23)
		h.bar(Rect2(h.W*0.5-123,h.H-90,246,7),clampf(1.0-landing,0.0,1.0),Hud.TEAL if good else Hud.GOLD)
	for i in mini(moves.size(), 6):
		var m: Dictionary = moves[moves.size() - 1 - i]
		h.text(Vector2(h.W - 60, h.H * 0.46 + i * 30), "%s  %s" % [m["nome"], Sport.num(float(m["nota"]), 1)], 22, Color(Hud.WHITE, 1.0 - i * 0.14), "texto_forte", 1, 5)
	if mode == "trilho":
		h.hint("{left}{right} equilibra  ·  {a} salta para sair", h.H - 52, 24)
	elif not man.is_empty():
		h.hint("{up}{down} equilibra  ·  segure {b}  ·  {a} salta e continua a sequência", h.H - 52, 24)
	elif mode == "ar":
		h.hint("{left}{right} gira  ·  {x} manobra  ·  segure {y} agarra%s" % ("" if bmx else "  ·  {l} técnica  {b} trilho"), h.H - 52, 24)
	else:
		h.hint("{left}{right} vira  ·  segure e solte {a} para saltar" + ("" if bmx else "  ·  {b} empina; no ar, encaixa no trilho"), h.H - 52, 24)
	var e: Variant = bal if mode == "trilho" else (float(man["bal"]) if not man.is_empty() else null)
	if e != null:
		# barra de equilíbrio: de lado no trilho, para a frente e para trás na empinada
		var bx := Vector2(h.W * 0.5, h.H - 150)
		var bad := absf(float(e)) > 0.65
		h.bar(Rect2(bx.x - 130, bx.y, 260, 10), 0.0, Hud.TEAL)
		h.draw_circle(bx + Vector2(clampf(float(e), -1, 1) * 130, 5), 11, Hud.CORAL if bad else Hud.TEAL, true, -1, true)
		h.text(bx + Vector2(0, -16), "Equilíbrio", 22, Hud.WHITE, "texto_forte", 0, 5)
	if charge > 0.05 and mode == "chao":
		h.bar(Rect2(h.W * 0.5 - 110, h.H - 118, 220, 12), charge, Hud.GOLD)


func _time_left() -> float:
	var tt := 0.0
	var q := p
	var w := v
	while tt < 2.5:
		tt += 0.05
		w.y -= 9.8 * 0.05
		q += w * 0.05
		if q.y <= H(q.x, q.z):
			break
	return tt


func _bot(dt: float) -> void:
	Ctl.bot_btn = {}
	Ctl.bot_dir = Vector2.ZERO
	_bt += dt
	if not acting:
		return
	if mode == "ar":
		var left := _time_left()
		var skill := 0.55 + 0.45 * float(P()["forca"])
		if spin_v == 0.0 and mt < 0.05:
			_leg += 1
		if mt < dt * 2.5 and left > 0.55 and _leg % 3 != 1:
			var ks := ["", "l", "d", "r", "u"]
			var kk: String = ks[_leg % 5]
			var need := float((B_FLIPS if bmx else FLIPS)[kk][2])
			if need < left * (0.75 + 0.2 * skill):
				Ctl.bot_dir = {"": Vector2.ZERO, "l": Vector2(-1, 0), "r": Vector2(1, 0), "u": Vector2(0, 1), "d": Vector2(0, -1)}[kk]
				Ctl.bot_btn["x"] = true
				return
		var goal := 180.0 if left + mt > 0.7 else 0.0
		if left + mt > 1.0 and _leg % 2 == 0:
			goal = 360.0
		if spin + spin_v * 0.1 > -goal + 20.0:
			Ctl.bot_dir.x = 1.0
		elif flip.is_empty() and left > 0.32 and _leg % 3 == 1:
			Ctl.bot_btn["y"] = true
		Ctl.bot_btn["b"] = left < 0.4
		return
	if mode == "trilho":
		Ctl.bot_dir.x = clampf(-bal * 2.4, -1, 1)
		return
	if not man.is_empty():
		Ctl.bot_dir.y = clampf(float(man["bal"]) * 2.4, -1, 1)
		Ctl.bot_btn["b"] = float(man["t"]) < 0.9
		return
	if mode != "chao":
		return
	# rota: vai e volta pela pista, passando pelos obstáculos
	var d := Vector2(v.x, v.z).normalized()
	var tx: float = ([0.0, 6.0, 0.0, -6.0] if tipo == "rua" else ([0.0, 3.0, -3.0] if tipo == "park" else [0.0, 0.0, 8.0]))[_leg % (4 if tipo == "rua" else 3)]
	if n.y > 0.9 and d != Vector2.ZERO:
		var look := Vector2(tx - p.x, 5.0 * signf(v.z if absf(v.z) > 0.3 else 1.0)).normalized()
		Ctl.bot_dir.x = clampf(d.angle_to(look) * 2.6, -1, 1)
	Ctl.bot_dir.y = 1.0
	var q := p + Vector3(v.x, 0, v.z) * 0.28
	var want := false
	for r: Dictionary in rails:
		if r.has("liga"):
			continue
		for e: String in ["a", "b"]:
			var c: Vector3 = r[e]
			if Vector2(q.x - c.x, q.z - c.z).length() < 0.9:
				want = true
	if n.y < 0.62 and v.y > 0.0 and H(q.x, q.z) - p.y < 0.9:
		want = true
	if absf(p.x) < 2.4 and tipo == "rua" and v.z > 0.0 and p.z > -4.9 and p.z < -4.2:
		want = true
	Ctl.bot_btn["a"] = not want and (fmod(_bt, 1.6) > 0.5)
