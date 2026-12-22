extends FieldEvent
## Provas aéreas julgadas: saltos ornamentais (plataforma, trampolim, sincronizado), ginástica de
## trampolim e salto sobre a mesa. Um botão: aperta na hora do impulso, segura para girar grupado
## e solta para abrir. A marca na barra mostra como o corpo vai chegar.

# nome, meias-voltas, sentido (1 frente, -1 trás), de costas, piruetas, forma, dificuldade
const PLATAFORMA := [
	["Mortal e meio à frente carpado", 3, 1, false, 0.0, "carpado", 1.6],
	["Duplo e meio à frente", 5, 1, false, 0.0, "grupado", 2.4],
	["Duplo e meio de costas", 5, -1, true, 0.0, "grupado", 2.9],
	["Triplo e meio à frente carpado", 7, 1, false, 0.0, "carpado", 3.0],
	["Triplo e meio invertido", 7, 1, true, 0.0, "grupado", 3.2],
	["Mortal e meio de costas, duas piruetas e meia", 3, -1, true, 2.5, "livre", 3.4],
	["Triplo e meio de costas", 7, -1, true, 0.0, "grupado", 3.3],
	["Quádruplo e meio à frente", 9, 1, false, 0.0, "grupado", 3.7],
]
const TRAMPOLIM := [
	["Mortal e meio à frente carpado", 3, 1, false, 0.0, "carpado", 1.7],
	["Duplo e meio à frente carpado", 5, 1, false, 0.0, "carpado", 2.4],
	["Duplo e meio de costas", 5, -1, true, 0.0, "grupado", 2.8],
	["Duplo e meio invertido", 5, 1, true, 0.0, "grupado", 2.8],
	["Triplo e meio à frente", 7, 1, false, 0.0, "grupado", 3.0],
	["Duplo e meio à frente com uma pirueta", 5, 1, false, 1.0, "carpado", 3.2],
	["Triplo e meio invertido", 7, 1, true, 0.0, "grupado", 3.4],
]
const CAMA := [
	["Triplo mortal à frente", 6, 1, 0.5, "grupado", 1.8], ["Duplo de costas com dupla pirueta", 4, -1, 2.0, "livre", 1.4], ["Duplo à frente carpado", 4, 1, 0.5, "carpado", 1.3],
	["Duplo de costas estendido", 4, -1, 1.0, "livre", 1.3], ["Triplo de costas", 6, -1, 0.0, "grupado", 1.6], ["Rudi out", 4, 1, 1.5, "carpado", 1.4],
	["Duplo de costas carpado", 4, -1, 0.0, "carpado", 1.1], ["Miller", 4, -1, 3.0, "livre", 1.8],
]
const MESA := [
	["Reversão com mortal grupado", 720.0, 0.0, 0.0, "grupado", 4.0], ["Tsukahara carpado", 720.0, 180.0, 0.0, "carpado", 4.4], ["Tsukahara com pirueta", 720.0, 180.0, 1.0, "livre", 4.8],
	["Reversão com mortal e pirueta", 720.0, 0.0, 1.5, "carpado", 5.2], ["Tsukahara com dupla pirueta", 720.0, 180.0, 2.0, "livre", 5.6], ["Reversão com duplo mortal", 1080.0, 0.0, 0.0, "grupado", 6.4],
]
const OPEN := {"hip": Vector3.ZERO, "spine": Vector3(-4, 0, 0), "head": Vector3(-6, 0, 0), "al": Vector3(176, 2, 0), "ar": Vector3(176, 2, 0), "el": 2.0, "er": 2.0, "tl": Vector3(0, 0, 0), "tr": Vector3(0, 0, 0), "kl": 0.0, "kr": 0.0, "alk": 55.0, "ark": 55.0}
const DOWN := {"hip": Vector3.ZERO, "spine": Vector3(-2, 0, 0), "head": Vector3(0, 0, 0), "al": Vector3(10, 6, 0), "ar": Vector3(10, 6, 0), "el": 6.0, "er": 6.0, "tl": Vector3(2, 0, 0), "tr": Vector3(2, 0, 0), "kl": 2.0, "kr": 2.0, "alk": 50.0, "ark": 50.0}
const TUCK := {"hip": Vector3.ZERO, "spine": Vector3(52, 0, 0), "head": Vector3(26, 0, 0), "al": Vector3(62, 8, 0), "ar": Vector3(62, 8, 0), "el": 58.0, "er": 58.0, "tl": Vector3(128, 5, 0), "tr": Vector3(128, 5, 0), "kl": 134.0, "kr": 134.0, "alk": 50.0, "ark": 50.0}
const PIKE := {"hip": Vector3.ZERO, "spine": Vector3(48, 0, 0), "head": Vector3(20, 0, 0), "al": Vector3(96, 2, 0), "ar": Vector3(96, 2, 0), "el": 14.0, "er": 14.0, "tl": Vector3(118, 1, 0), "tr": Vector3(118, 1, 0), "kl": 2.0, "kr": 2.0, "alk": 55.0, "ark": 55.0}
const TWIST := {"hip": Vector3.ZERO, "spine": Vector3(-2, 0, 0), "head": Vector3(4, 20, 0), "al": Vector3(70, -22, 0), "ar": Vector3(62, -18, 0), "el": 118.0, "er": 122.0, "tl": Vector3(2, 0, 0), "tr": Vector3(2, 0, 0), "kl": 2.0, "kr": 2.0, "alk": 55.0, "ark": 55.0}
const KSPIN := {"grupado": 3.2, "carpado": 2.5, "livre": 1.7}

var kind := "plataforma"
var list: Array = []
var pick := 0
var trick: Array = []
var st := "espera"
var st_t := 0.0
var ring := -1.0
var q := 0.0
var ang := 0.0
var target := 540.0
var tw := 0.0
var roll0 := 0.0
var ws := 100.0
var tuck := 0.0
var air_t := 0.0
var T := 1.7
var p0 := Vector3.ZERO
var v0 := Vector3.ZERO
var com := Vector3.ZERO
var yaw := 0.0
var err := 0.0
var fx: GPUParticles3D
var dust: GPUParticles3D
var board: Node3D
var bend := 0.0
var bendv := 0.0
var H0 := 10.0
var used: Array = []
var judges: Array = []
var partner: Athlete = null
var bounce := 0
var total := 0.0
var htop := 0.0
var fell := false
var run_z := -24.0
var warm := 0


func _casting() -> Array:
	var out := super._casting()
	if ev["p"].get("dupla", false):
		out.append([Roster.mates(P(), 1, "ginasta")[0], str(ev["kit"])])
	return out


func _setup() -> void:
	kind = str(ev["p"]["tipo"])
	tries = int(ev["p"].get("rodadas", 4))
	span = ev["p"]["faixa"]
	sum_mode = kind in ["plataforma", "trampolim"]
	unit = "pontos"
	dec = 2 if kind != "mesa" else 3
	foul_chance = 0.0
	quiet = true
	wait_len = 4.2
	hype_base = 0.16
	list = {"plataforma": PLATAFORMA, "trampolim": TRAMPOLIM, "cama": CAMA, "mesa": MESA}[kind]
	for i in ath.size():
		if i != me:
			ath[i].visible = false
	if ev["p"].get("dupla", false):
		partner = ath[ath.size() - 1]
		partner.visible = true
	match kind:
		"plataforma", "trampolim":
			_pool()
		"cama":
			_gym_cama()
		"mesa":
			_gym_mesa()
	pick = 1 if kind != "cama" else 0


var water: AguaPiscina            # piscina dos saltos


func _pool() -> void:
	H0 = 10.0 if kind == "plataforma" else 3.0
	water = Venues.pool(self, 25.0, 21.0, 5.0, {"rows": 12, "agua": {"causticas": 0.4, "mexida": 0.3}})
	water.sozinha = false
	fx = Fx.burst(self, "agua", 160)
	var b := Build.new()
	var z := -10.5
	b.color(Color("#e6ebf0"), 0.6)
	# torre
	b.box(Vector3(0, 4.9, z - 4.6), Vector3(1.6, 9.8, 1.2))
	for y: float in [5.0, 7.5, 10.0]:
		var x := 0.0 if y == 10.0 else (3.4 if y == 5.0 else -3.4)
		b.color(Color("#e6ebf0"), 0.6)
		b.box(Vector3(x, y - 0.12, z - 1.3), Vector3(2.6, 0.22, 5.8))
		if x != 0.0:
			b.box(Vector3(x * 0.5, y - 0.2, z - 4.4), Vector3(absf(x) + 1.5, 0.3, 1.4))
		b.color(Stage.NAVY, 0.8)
		b.box(Vector3(x, y - 0.005, z - 1.3), Vector3(2.5, 0.02, 5.7))
		b.color(Stage.CORAL, 0.6)
		b.box(Vector3(x, y - 0.12, z + 1.62), Vector3(2.62, 0.24, 0.03))
		b.color(Color("#c8ccd8"), 0.3)
		for s: float in [-1.25, 1.25]:
			b.cyl(Vector3(x + s, y + 0.95, z - 4.1), Vector3(x + s, y + 0.95, z + 0.2), 0.022, 8)
			for zz: float in [-4.1, -2.0, 0.2]:
				b.cyl(Vector3(x + s, y, z + zz), Vector3(x + s, y + 0.95, z + zz), 0.022, 8)
	for x: float in [-6.6, -8.8, 6.6, 8.8]:
		b.color(Color("#9aa4b4"), 0.5)
		b.box(Vector3(x, 1.4, z - 2.4), Vector3(0.7, 2.8, 1.6))
	add_child(b.node())
	for x: float in [-6.6, -8.8, 6.6, 8.8]:
		var bb := Build.new()
		bb.color(Color("#d8e2ea"), 0.35)
		bb.box(Vector3(0, -0.02, 1.9), Vector3(0.5, 0.045, 4.9))
		bb.color(Stage.TEAL, 0.7)
		bb.box(Vector3(0, 0.005, 1.9), Vector3(0.46, 0.01, 4.8))
		var n := bb.node()
		n.position = Vector3(x, 2.95, z - 2.7)
		add_child(n)
		if x == -6.6:
			board = n
	p0 = Vector3(0, 10.0, z + 1.55) if kind == "plataforma" else Vector3(-6.6, 2.97, z + 1.55)


func _mats(b: Build) -> void:
	b.color(Color("#3a62c8"), 0.85)


func _gym_cama() -> void:
	Stage.arena(self, 17, 12, 15, {"height": 15.0, "seat": Color("#e8483c"), "seat2": Color("#ffb52e")})
	Stage.sky(self, "interno", 30)
	Stage.ground(self, "lona", Vector2(36, 26), Vector3.ZERO, {"col": Color("#23408e"), "col2": Color("#1f3a82")})
	for x: float in [0.0, 7.5]:
		var b := Build.new()
		b.color(Color("#d8dce8"), 0.35)
		for s: float in [-1.0, 1.0]:
			b.cyl(Vector3(x - 1.55, 1.13, 2.6 * s), Vector3(x + 1.55, 1.13, 2.6 * s), 0.04, 10)
			b.cyl(Vector3(x + 1.52 * s, 1.13, -2.6), Vector3(x + 1.52 * s, 1.13, 2.6), 0.04, 10)
			for zz: float in [-1.6, 1.6]:
				b.cyl(Vector3(x + 1.52 * s, 1.13, zz), Vector3(x + 1.52 * s, 0.0, zz + 0.5), 0.035, 8)
				b.cyl(Vector3(x + 1.52 * s, 1.13, zz), Vector3(x + 1.52 * s, 0.0, zz - 0.5), 0.035, 8)
		b.color(Color("#2f6fe0"), 0.85)
		for s: float in [-1.0, 1.0]:
			b.box(Vector3(x + 1.38 * s, 1.17, 0), Vector3(0.34, 0.05, 5.3))
			b.box(Vector3(x, 1.17, 2.42 * s), Vector3(3.1, 0.05, 0.36))
			b.box(Vector3(x, 1.1, 3.9 * s), Vector3(3.1, 0.22, 2.4))
			b.color(Color("#d8dce8"), 0.35)
			b.cyl(Vector3(x - 1.4, 0, 4.8 * s), Vector3(x - 1.4, 1.0, 4.8 * s), 0.035, 8)
			b.cyl(Vector3(x + 1.4, 0, 4.8 * s), Vector3(x + 1.4, 1.0, 4.8 * s), 0.035, 8)
			b.color(Color("#2f6fe0"), 0.85)
		add_child(b.node())
		var bed := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(2.44, 4.5)
		pm.subdivide_width = 10
		pm.subdivide_depth = 16
		bed.mesh = pm
		var sm := ShaderMaterial.new()
		var sh := Shader.new()
		sh.code = "shader_type spatial; render_mode cull_disabled; uniform vec3 hit; varying vec2 u; void vertex(){ float d = length(VERTEX.xz - hit.xz); vec2 e = 1.0 - abs(UV * 2.0 - 1.0); VERTEX.y += hit.y * exp(-d * 1.1) * smoothstep(0.0, 0.5, min(e.x, e.y)); u = VERTEX.xz; } void fragment(){ vec2 c = abs(u); float cr = step(abs(max(c.x, c.y * 0.99) - 0.5), 0.025) + step(min(c.x, c.y), 0.025) * step(max(c.x, c.y), 0.35); float w = step(0.25, fract(u.x * 26.0)) * step(0.25, fract(u.y * 26.0)); ALBEDO = mix(vec3(0.82, 0.86, 0.92) * (0.75 + 0.25 * w), vec3(0.85, 0.12, 0.12), clamp(cr, 0.0, 1.0)); ROUGHNESS = 0.8; }"
		sm.shader = sh
		bed.material_override = sm
		bed.position = Vector3(x, 1.155, 0)
		add_child(bed)
		if x == 0.0:
			board = bed
	p0 = Vector3(0, 1.155, 0)
	H0 = 0.0


func _gym_mesa() -> void:
	Stage.arena(self, 12, 24, 14, {"height": 14.0, "seat": Color("#1fb8a8"), "seat2": Color("#2457c8")})
	Stage.sky(self, "interno", 30)
	Stage.ground(self, "lona", Vector2(26, 50), Vector3.ZERO, {"col": Color("#5a3fc0"), "col2": Color("#5238b4")})
	var b := Build.new()
	b.color(Color("#e6e9f4"), 0.85)
	b.box(Vector3(0, 0.02, -14), Vector3(1.05, 0.05, 26))
	b.color(Color("#3a8ae0"), 0.85)
	b.box(Vector3(0, 0.1, 6.0), Vector3(3.0, 0.2, 9.0))
	b.color(Color.WHITE, 0.8)
	for s: float in [-1.0, 1.0]:
		b.box(Vector3(0.75 * s, 0.203, 6.0), Vector3(0.05, 0.004, 9.0))
	b.color(Color("#c8ccd8"), 0.3)
	b.cyl(Vector3(0, 0, 0.35), Vector3(0, 1.1, 0.35), 0.12, 14)
	b.box(Vector3(0, 0.05, 0.35), Vector3(0.9, 0.1, 1.1))
	b.color(Color("#e0503c"), 0.7)
	b.box(Vector3(0, 1.22, 0.3), Vector3(0.95, 0.2, 1.05))
	b.color(Color("#c8402e"), 0.7)
	b.box(Vector3(0, 1.18, -0.28), Vector3(0.95, 0.28, 0.2))
	add_child(b.node())
	var sb := Build.new()
	sb.color(Color("#e8d8b0"), 0.6)
	sb.box(Vector3(0, 0.12, 0), Vector3(0.6, 0.03, 1.2), Basis(Vector3.RIGHT, -0.13))
	sb.color(Color("#2a5ad0"), 0.6)
	sb.box(Vector3(0, 0.03, 0), Vector3(0.6, 0.04, 1.2))
	board = sb.node()
	board.position = Vector3(0, 0.04, -1.5)
	add_child(board)
	dust = Fx.burst(self, "magnesio", 24)
	H0 = 1.3


# ------------------------------------------------------------------ fluxo

func _intro_cam(u: float) -> void:
	match kind:
		"plataforma", "trampolim":
			cam.to(Vector3(12, 3.0 + u * 2, 8), Vector3(p0.x, H0 * 0.6, -9), 50, 3.0)
			if pt < 0.05:
				_stand(0.0)
		"cama":
			cam.to(Vector3(-6 + u, 2.0, 7), Vector3(0, 2.4, 0), 48, 3.0)
			_bounce_pose(0.0)
		_:
			cam.to(Vector3(4.5 - u, 1.7, -4), Vector3(0, 1.2, -1), 48, 3.0)


func _begin(_n: int) -> void:
	st = "escolha" if kind != "cama" else "aquece"
	st_t = 0.0
	ring = -1.0
	judges = []
	tuck = 0.0
	fell = false
	A().visible = true
	A().hip_offset = Vector3.ZERO
	if partner != null:
		partner.visible = true
	if kind == "cama":
		bounce = 0
		total = 0.0
		warm = 0
		air_t = 0.0
		T = 1.0
		p0.y = 1.155
	else:
		while pick in used:
			pick = (pick + 1) % list.size()
		trick = list[pick]
		_ready_pose()
		cam.cut(cam.pos, cam.at, cam.zoom)


func _ready_pose() -> void:
	trick = list[pick]
	if kind == "mesa":
		run_z = -24.0
		A().position = Vector3(0, 0.045, run_z)
		A().rotation.y = 0
		A().play("parado")
	else:
		yaw = 180.0 if trick[3] else 0.0
		_stand(0.0)


## Parado na borda e o balanço dos braços antes do impulso (u 0..1).
func _stand(u: float) -> void:
	var back: bool = not trick.is_empty() and trick.size() == 7 and trick[3]
	var c := sin(clampf(u, 0, 1) * PI) * 0.5 + 0.5 * smoothstep(0.35, 0.8, u) * (1.0 - smoothstep(0.85, 1.0, u))
	var arm := lerpf(172.0, -28.0, smoothstep(0.1, 0.6, u))
	arm = lerpf(arm, 165.0, smoothstep(0.68, 1.0, u))
	for a: Athlete in ([A(), partner] if partner != null else [A()]):
		var k := a.hip_h
		var toe := 0.11 if back else -0.10
		a.rotation_degrees = Vector3(0, 180.0 if back else 0.0, 0)
		a.position = p0 + Vector3(0, bend, 0) + (Vector3(_off(a), 0, 0))
		var up := smoothstep(0.86, 1.0, u)
		a.set_rig({"hip": Vector3(0, k * (0.99 - 0.26 * c + 0.05 * up), toe - 0.12 * c), "spine": Vector3(28.0 * c, 0, 0), "head": Vector3(-10 * c, 0, 0),
			"al": Vector3(arm, 5, 0), "ar": Vector3(arm, 5, 0), "el": 4.0, "er": 4.0, "fl": Vector3(0.07, 0.085 + 0.08 * up, toe), "fr": Vector3(-0.07, 0.085 + 0.08 * up, toe), "flf": Vector3(0.1, -up, 1), "frf": Vector3(-0.1, -up, 1)}, 0.15)


func _off(a: Athlete) -> float:
	if partner == null:
		return 0.0
	return -0.62 if a == A() else 0.62


func _tick(dt: float) -> void:
	if water != null and Sport.draw_anim:
		water.avancar(dt)
	st_t += dt
	if board != null and kind == "trampolim":
		bendv += (-bend * 340.0 - bendv * 5.0) * dt
		bend += bendv * dt
		board.rotation.x = -bend / 4.3
	match st:
		"escolha":
			var ch := 0
			if Ctl.hit("right") or Ctl.hit("down"):
				ch = 1
			if Ctl.hit("left") or Ctl.hit("up"):
				ch = -1
			if ch != 0:
				Sfx.play("ui_move", 0.5)
				pick = posmod(pick + ch, list.size())
				while pick in used:
					pick = posmod(pick + ch, list.size())
				_ready_pose()
			if (Ctl.hit("a") and st_t > 0.4) or st_t > 25.0:
				st_t = 0.0
				if kind == "mesa":
					st = "corre"
				else:
					st = "impulso"
					ring = 0.0
		"impulso":
			ring += dt / byd(1.25, 1.1, 0.95)
			_stand(minf(ring, 1.0))
			if kind == "trampolim" and ring > 0.35 and ring < 1.0:
				bend = lerpf(bend, -0.42 * sin(clampf((ring - 0.35) / 0.65, 0, 1) * PI * 0.8), 0.2)
				bendv = 0.0
			if (Ctl.hit("a") and st_t > 0.25) or ring > 1.2:
				_launch(_ringq())
		"corre":
			_run(dt)
		"mesa":
			_table_phase(dt)
		"ar":
			_air(dt)
		"aquece", "lona":
			_bed(dt)
		"agua", "pousou":
			_landed(dt)
	_cams(dt)


func _ringq() -> float:
	var e := absf(ring - 1.0)
	var qq := clampf(1.0 - (e - 0.03) / byd(0.34, 0.26, 0.21), 0.0, 1.0)
	ring = -1.0
	if qq > 0.93:
		hud.pop("PERFEITO!", Hud.GOLD)
		Sfx.play("perfeito", 0.5)
	elif qq > 0.55:
		hud.pop("BOM", Hud.TEAL)
	else:
		hud.pop("FORA DE HORA", Hud.CORAL)
	return qq


func _launch(qq: float) -> void:
	q = qq
	st = "ar"
	st_t = 0.0
	air_t = 0.0
	ang = 0.0
	tuck = 0.0
	roll0 = 0.0
	var vy := lerpf(1.9, 2.9, q) if kind == "plataforma" else lerpf(4.4, 6.3, q)
	var dirz := 1.0
	v0 = Vector3(0, vy, 1.15 * dirz)
	com = p0 + Vector3(0, 1.0, 0.0)
	set_meta("o", com)
	T = (vy + sqrt(vy * vy + 19.6 * (com.y - 1.15))) / 9.8
	target = 180.0 * float(trick[1])
	tw = float(trick[4])
	_spin(target - 0.0, str(trick[5]))
	Sfx.play("trampolim" if kind == "trampolim" else "passo", 0.9)
	slow = byd(0.42, 0.5, 0.6)


func _spin(R: float, form: String) -> void:
	var f := 0.60
	var k: float = KSPIN[form]
	ws = R / (T * (f * k + 1.0 - f)) * lerpf(0.93, 1.02, q)


func _air(dt: float) -> void:
	var form := str(trick[trick.size() - 2])
	var left := maxf(0.0, T - air_t)
	tuck = move_toward(tuck, 1.0 if Ctl.held("a") else 0.0, dt * 6.5)
	ang += ws * lerpf(1.0, KSPIN[form], tuck) * dt
	air_t += dt
	com = (get_meta("o") as Vector3) + v0 * air_t + Vector3(0, -4.9 * air_t * air_t, 0)
	_pose_air(form)
	if left <= 0.0:
		_touch()


func _proj() -> float:
	return ang + ws * maxf(0.0, T - air_t) - target


func _pose_air(form: String) -> void:
	var u := clampf(air_t / T, 0, 1)
	var shape: Dictionary = {"grupado": TUCK, "carpado": PIKE, "livre": TWIST}[form]
	var open := OPEN if kind != "cama" else DOWN
	if kind == "mesa":
		open = Moves.mix(OPEN, DOWN, smoothstep(0.05, 0.3, u))
	elif kind != "cama":
		# braços sobem de novo para a entrada
		open = Moves.mix(OPEN, DOWN, smoothstep(0.02, 0.15, u) * (1.0 - smoothstep(0.62, 0.86, u)))
	var r := Moves.mix(open, shape, smoothstep(0, 1, tuck))
	var tu := smoothstep(0.12, 0.80, u)
	if tw > 0.0 and form != "livre" and tuck < 0.5:
		r = Moves.mix(r, TWIST, 0.7 * sin(tu * PI))
	var sgn := 1.0
	if kind in ["plataforma", "trampolim", "cama"]:
		sgn = float(trick[2])
	r["rot"] = Vector3(ang * sgn, 0, 0)
	r["roll"] = roll0 + tw * 360.0 * tu
	for a: Athlete in ([A(), partner] if partner != null else [A()]):
		a.position = com + Vector3(_off(a), 0, 0)
		a.set_rig(r, 0.08)


func _touch() -> void:
	err = wrapf(ang - target, -180.0, 180.0)
	if absf(ang - target) > 180.0:
		err = 180.0
	slow = 1.0
	st_t = 0.0
	if kind == "cama":
		_bed_land()
		return
	if kind == "mesa":
		_mat_land()
		return
	st = "agua"
	var e := absf(err)
	var big := clampf(e / 40.0, 0.0, 1.0)
	for a: Athlete in ([A(), partner] if partner != null else [A()]):
		fx.amount_ratio = lerpf(0.12, 1.0, big)
		var pm := fx.process_material as ParticleProcessMaterial
		pm.initial_velocity_max = lerpf(2.2, 6.5, big)
		pm.spread = lerpf(12.0, 50.0, big)
		Fx.at(fx, Vector3(a.position.x, -0.05, com.z))
		water.bate(Vector3(a.position.x, -0.12, com.z), lerpf(0.7, 3.0, big), lerpf(0.28, 0.6, big))
	Sfx.play("mergulho_limpo" if e < 9 else "mergulho", 0.9)
	var sc := _judge(10.0 - e * 0.115 - (1.0 - q) * 1.4)
	var pts := sc * float(trick[6])
	if partner != null:
		pts = minf(pts * 1.0, 120.0)
	var good := sc / 3.0 >= 8.5
	hud.say("%s PONTOS" % Sport.num(pts, 2), "Entrada %s · dificuldade %s" % ["limpa" if e < 9 else ("boa" if e < 20 else "torta"), Sport.num(trick[6], 1)], Hud.GOLD if good else Hud.WHITE, 3.0)
	cheer(clampf(sc / 30.0, 0.2, 1.0))
	if sc < 15:
		Sfx.aww(0.6)
	used.append(pick)
	done(pts)


## Cinco notas de 0 a 10; caem a maior e a menor.
func _judge(base: float) -> float:
	judges = []
	for i in 5:
		judges.append(clampf(snappedf(base + rng.randfn(0, 0.28), 0.5), 0, 10))
	var s := judges.duplicate()
	s.sort()
	return s[1] + s[2] + s[3]


func _landed(dt: float) -> void:
	if kind in ["plataforma", "trampolim"]:
		v0.y -= 9.8 * air_t if false else 0.0
		com.y -= maxf(1.5, 11.0 - st_t * 16.0) * dt
		com.z += 0.4 * dt
		for a: Athlete in ([A(), partner] if partner != null else [A()]):
			a.position = Vector3(a.position.x, com.y, com.z)
			if com.y < -1.6:
				a.visible = false


# ------------------------------------------------------------------ mesa de salto

func _run(dt: float) -> void:
	var a := A()
	var v := lerpf(2.5, 8.2, smoothstep(0.0, 1.8, st_t))
	run_z += v * dt
	a.run_at(v)
	a.position = Vector3(0, 0.045, run_z)
	var left := (-1.75 - run_z) / 8.2
	if left < 0.75 and ring < 0.0:
		ring = 0.0
	if ring >= 0.0:
		ring = 1.0 - left / 0.75
		slow = lerpf(1.0, byd(0.55, 0.65, 0.8), clampf(ring * 1.5, 0, 1))
		if Ctl.hit("a") or left <= -0.05:
			q = _ringq()
			Sfx.play("trampolim", 0.8)
			st = "mesa"
			st_t = 0.0
			ring = 0.0
			slow = byd(0.34, 0.42, 0.52)
			roll0 = 0.0


func _table_phase(dt: float) -> void:
	var a := A()
	var L := 0.40
	var u := clampf(st_t / L, 0, 1)
	com = Vector3(0, 1.0, -1.5).lerp(Vector3(0, 2.25, 0.18), u) + Vector3(0, sin(u * PI) * 0.12, 0)
	ang = lerpf(8.0, 178.0, u * u * 0.4 + u * 0.6)
	roll0 = float(trick[2]) * smoothstep(0.1, 0.95, u)
	var r := OPEN.duplicate()
	r["rot"] = Vector3(ang, 0, 0)
	r["roll"] = roll0
	a.position = com
	a.set_rig(r, 0.10)
	ring = st_t / L
	var press := Ctl.hit("a") and st_t > 0.12
	if press or st_t > L * 1.18:
		if u < 0.72 and press:
			q *= 0.4
		var q2 := _ringq()
		q = (q + q2) * 0.5
		Sfx.play("passo", 0.8, 0.7)
		Fx.at(dust, Vector3(0, 1.4, 0.2))
		com = Vector3(0, 2.25, 0.18)
		ang = 192.0
		roll0 = float(trick[2])
		st = "ar"
		st_t = 0.0
		air_t = 0.0
		v0 = Vector3(0, lerpf(2.6, 4.1, q), lerpf(2.7, 3.4, q))
		set_meta("o", com)
		T = (v0.y + sqrt(v0.y * v0.y + 19.6 * (com.y - 1.12))) / 9.8
		target = float(trick[1])
		tw = float(trick[3])
		_spin(target - ang, str(trick[4]))
		slow = byd(0.36, 0.44, 0.54)


func _mat_land() -> void:
	st = "pousou"
	var e := absf(err)
	var a := A()
	var g := Vector3(0, 0.2, com.z)
	Sfx.play("queda", 0.6 if e < 25 else 1.0)
	Fx.at(dust, g + Vector3(0, 0.1, 0))
	a.rotation_degrees = Vector3(0, fposmod(roll0 + tw * 360.0, 360.0), 0)
	var s := signf(err) * (1.0 if fposmod(roll0 + tw * 360.0, 360.0) < 90.0 else -1.0)
	fell = e > 38.0
	if fell:
		a.position = g
		a.play_keys([[0.0, {"hip": Vector3(0, 0.62, 0), "rot": Vector3(12 * s, 0, 0), "spine": Vector3(30, 0, 0), "al": Vector3(60, 40, 0), "ar": Vector3(60, 40, 0), "tl": Vector3(70, 10, 0), "kl": 80.0, "tr": Vector3(70, 10, 0), "kr": 80.0}],
			[0.35, {"hip": Vector3(0, 0.20, 0.35 * s), "rot": Vector3(50 * s, 0, 0), "spine": Vector3(20, 0, 0), "al": Vector3(90 * s, 30, 0), "ar": Vector3(90 * s, 30, 0), "tl": Vector3(60, 12, 0), "kl": 70.0, "tr": Vector3(50, 12, 0), "kr": 60.0}],
			[1.0, {"hip": Vector3(0, 0.16, 0.45 * s), "rot": Vector3(35 * s, 0, 0), "spine": Vector3(20, 0, 0), "al": Vector3(60 * s, 30, 0), "ar": Vector3(60 * s, 30, 0), "tl": Vector3(70, 12, 0), "kl": 80.0, "tr": Vector3(60, 12, 0), "kr": 90.0}]], {"blend": 0.08})
	else:
		var st_z := 0.0 if e < 9.0 else (0.32 if e < 20 else 0.7) * s
		a.position = g
		a.play_keys([[0.0, _crouch(0.62, 0.0)], [0.14, _crouch(0.52, 0.0)], [0.55, _crouch(0.72, st_z)], [1.0, _salute(st_z)], [3.0, _salute(st_z)]], {"blend": 0.08})
	var E := 9.8 - clampf((e - 4.0) * 0.05, 0.0, 3.2) - (1.0 - q) * 1.0 - (1.0 if fell else 0.0) + rng.randf_range(-0.08, 0.08)
	E = clampf(E, 5.0, 9.9)
	var pts: float = float(trick[5]) + E
	if e < 9.0:
		hud.say("CRAVOU! %s" % Sport.num(pts, 3), "%s · execução %s" % [trick[0], Sport.num(E, 3)], Hud.GOLD, 3.0)
	else:
		hud.say(Sport.num(pts, 3), ("QUEDA · " if fell else "") + "%s · execução %s" % [trick[0], Sport.num(E, 3)], Hud.CORAL if fell else Hud.WHITE, 3.0)
	if fell:
		Sfx.aww(0.8)
	else:
		cheer(clampf((E - 7.0) / 2.6, 0.3, 1.0))
	done(pts)


func _crouch(h: float, z: float) -> Dictionary:
	var f := A().hip_h
	return {"hip": Vector3(0, h * f, -0.10 + z), "spine": Vector3(34 * (1.0 - h) * 2.0, 0, 0), "head": Vector3(-8, 0, 0), "al": Vector3(75, 28, 0), "ar": Vector3(75, 28, 0), "el": 10.0, "er": 10.0, "fl": Vector3(0.10, 0.085, z), "fr": Vector3(-0.10, 0.085, z if absf(z) < 0.5 else z * 0.6), "flf": Vector3(0.2, 0, 1), "frf": Vector3(-0.2, 0, 1)}


func _salute(z: float) -> Dictionary:
	return {"hip": Vector3(0, A().hip_h, z), "spine": Vector3(-6, 0, 0), "head": Vector3(-6, 0, 0), "al": Vector3(168, 16, 0), "ar": Vector3(168, 16, 0), "el": 4.0, "er": 4.0, "fl": Vector3(0.05, 0.085, z), "fr": Vector3(-0.05, 0.085, z), "flf": Vector3(0.2, 0, 1), "frf": Vector3(-0.2, 0, 1)}


# ------------------------------------------------------------------ cama elástica

func _bounce_pose(d: float) -> void:
	var a := A()
	a.rotation = Vector3.ZERO
	a.position = p0 + Vector3(0, -d, 0)
	(board.material_override as ShaderMaterial).set_shader_parameter("hit", Vector3(0, -d, 0))
	var c := clampf(d / 0.75, 0, 1)
	a.set_rig({"hip": Vector3(0, a.hip_h * (0.99 - 0.12 * c), -0.02), "spine": Vector3(8 * c, 0, 0), "al": Vector3(20 + 130 * (1.0 - c), 14, 0), "ar": Vector3(20 + 130 * (1.0 - c), 14, 0), "el": 5.0, "er": 5.0, "fl": Vector3(0.09, 0.085, 0), "fr": Vector3(-0.09, 0.085, 0)}, 0.08)


## Contato com a lona: afunda e devolve; apertar no ponto mais baixo dá altura.
func _bed(dt: float) -> void:
	if st == "aquece":
		# três saltos de preparação automáticos
		air_t += dt
		if air_t < T:
			var h := 4.9 * air_t * (T - air_t)
			A().position = p0 + Vector3(0, h, 0)
			(board.material_override as ShaderMaterial).set_shader_parameter("hit", Vector3.ZERO)
			var r := DOWN.duplicate()
			r["hip"] = Vector3(0, A().hip_h, 0)
			r["al"] = Vector3(150 * sin(clampf(air_t / T, 0, 1) * PI) + 20, 10, 0)
			r["ar"] = r["al"]
			A().set_rig(r, 0.1)
		else:
			warm += 1
			st = "lona"
			st_t = 0.0
			ring = 0.0
			q = 0.6
			Sfx.play("trampolim", 0.4)
		return
	var L := 0.44
	var d := sin(clampf(st_t / L, 0, 1) * PI) * lerpf(0.55, 0.85, clampf(T - 0.9, 0, 1))
	_bounce_pose(d)
	if warm >= 3:
		slow = byd(0.55, 0.65, 0.78)
		ring = 0.35 + 0.65 * st_t / (L * 0.62)
		if Ctl.hit("a") and ring > 0.5 and not has_meta("ap"):
			var keep := ring
			set_meta("ap", _ringq())
			ring = keep
	if st_t >= L:
		if warm < 3:
			T = [1.0, 1.25, 1.45, 1.55][warm]
			st = "aquece"
			air_t = 0.0
			ring = -1.0
			return
		var qq: float = get_meta("ap") if has_meta("ap") else 0.0
		if has_meta("ap"):
			remove_meta("ap")
		ring = -1.0
		if bounce >= tricks_n():
			_end_routine()
			return
		q = qq
		trick = list[bounce]
		T = lerpf(1.42, 1.86, qq) - 0.10 * clampf(absf(err) / 40.0, 0, 1)
		htop = 4.9 * T * T / 4.0
		ang = 0.0
		tuck = 0.0
		roll0 = 0.0
		st = "ar"
		st_t = 0.0
		air_t = 0.0
		com = p0 + Vector3(0, 1.0, 0)
		set_meta("o", com)
		v0 = Vector3(0, 4.9 * T, 0)
		target = 180.0 * float(trick[1])
		tw = float(trick[3])
		_spin(target, str(trick[4]))
		slow = byd(0.55, 0.65, 0.78)
		(board.material_override as ShaderMaterial).set_shader_parameter("hit", Vector3.ZERO)
		Sfx.play("trampolim", 0.8)


func tricks_n() -> int:
	return int(ev["p"].get("elementos", 8))


func _bed_land() -> void:
	var e := absf(err)
	bounce += 1
	if e > 62.0:
		fell = true
		hud.say("QUEDA", "A série acabou no salto %d" % bounce, Hud.CORAL, 2.6)
		Sfx.aww(0.8)
		_bounce_pose(0.3)
		A().set_rig({"hip": Vector3(0, 0.3, 0), "rot": Vector3(-60, 0, 0), "spine": Vector3(30, 0, 0), "al": Vector3(30, 60, 0), "ar": Vector3(30, 60, 0), "tl": Vector3(70, 15, 0), "kl": 60.0, "tr": Vector3(60, 15, 0), "kr": 70.0}, 0.15)
		st = "fim"
		_result_cama()
		return
	var E := clampf(2.0 - maxf(0.0, e - 5.0) * 0.022, 0.6, 2.0)
	var pts := (E + float(trick[5]) + htop * 0.42) * 1.0
	total += pts
	hud.pop("+%s" % Sport.num(pts, 2), Hud.GOLD if e < 9 else (Hud.TEAL if e < 22 else Hud.CORAL), Vector2(hud.W * 0.5, hud.H * 0.24), 1.3)
	if e < 9:
		cheer(0.35)
	st = "lona"
	Sfx.play("trampolim", 0.5)
	ring = 0.3


func _end_routine() -> void:
	st = "fim"
	slow = 1.0
	A().position = p0
	A().set_rig(_salute(0.0), 0.3)
	hud.say(Sport.num(total, 2) + " PONTOS", "Série completa", Hud.GOLD, 3.0)
	cheer(0.9)
	_result_cama()


func _result_cama() -> void:
	done(total)


# ------------------------------------------------------------------ câmera e grafismo

func _cams(_dt: float) -> void:
	match kind:
		"plataforma", "trampolim":
			var hi := H0
			if st in ["escolha", "impulso"]:
				cam.to(p0 + Vector3(4.2, 1.5, 2.6), p0 + Vector3(-0.35, 0.95, 0), 40, 3.0)
			elif st == "ar":
				cam.to(Vector3(p0.x + 7.0, lerpf(com.y, hi * 0.5, 0.35) + 0.4, p0.z + 6.8), com - Vector3(0, 0.7, 0), 25, 9.0)
			else:
				cam.to(Vector3(p0.x + 6.0, 2.6, p0.z + 6.8), Vector3(p0.x, 0.3, com.z), 30, 9.0)
		"cama":
			var y := A().position.y
			cam.to(Vector3(-3.4, 1.8 + (y - 1.0) * 0.5, 7.2), Vector3(0.0, 1.75 + maxf(0, y - 1.2) * 0.85, 0), 38, 9.0)
		_:
			var p := A().position
			if st == "escolha":
				cam.to(p + Vector3(1.7, 1.4, 3.2), p + Vector3(-0.3, 1.1, 0), 38, 3.0)
			elif st == "corre":
				cam.to(Vector3(4.2, 1.5, run_z + 3.6), Vector3(0, 1.1, run_z + 0.8), 44, 5.0)
			elif st in ["mesa", "ar"]:
				cam.to(Vector3(5.6, 1.9, 2.2), com + Vector3(0, -0.1, 0.2), 44, 8.0)
			else:
				cam.to(Vector3(2.6, 1.3, p.z + 4.2), p + Vector3(0, 0.95, 0), 38, 3.0)


func _hud(h: Hud) -> void:
	if phase == "fim":
		h.board(str(ev["prova"]), results)
	if phase != "play":
		return
	h.board(str(ev["prova"]), standings() if kind != "cama" or not acting else [])
	if kind == "cama":
		h.clock(Sport.num(total, 2), "SÉRIE %d/%d" % [mini(bounce + 1, tricks_n()), tricks_n()])
	else:
		h.clock("%d/%d" % [mini(attempt + (1 if acting else 0), tries), tries], "SALTO")
	if judges.size() > 0 and st == "agua":
		var srt := judges.duplicate()
		srt.sort()
		for i in 5:
			h.rect(Rect2(h.W * 0.5 - 230 + i * 94, h.H - 150, 84, 58), Hud.NAVY, 10)
			h.text(Vector2(h.W * 0.5 - 188 + i * 94, h.H - 107), Sport.num(judges[i], 1), 34, Hud.WHITE, "numero")
	match st:
		"escolha":
			var r := Rect2(h.W * 0.5 - 390, h.H - 200, 780, 108)
			h.rect(r, Color(Hud.NAVY, 0.92), 14)
			h.text(Vector2(h.W * 0.5, h.H - 150), "◀  %s  ▶" % str(trick[0]), 32, Hud.WHITE, "destaque", 0, 0, 760)
			h.text(Vector2(h.W * 0.5, h.H - 108), "Dificuldade %s" % Sport.num(trick[trick.size() - 1], 1), 26, Hud.GOLD, "destaque")
			h.hint("{left}{right} escolhe o salto  ·  {a} confirma", h.H - 50, 24)
		"impulso", "corre", "mesa", "lona":
			if ring >= 0.0:
				h.ring(ring, absf(ring - 1.0) < 0.08, "a", {"impulso": "PULA!", "corre": "IMPULSO!", "mesa": "MÃOS!", "lona": "EMPURRA!"}[st], Vector2(h.W * 0.72, h.H * 0.5))
			h.hint("{a} quando o anel fechar e continue segurando", h.H - 50, 24)
		"ar":
			var v := clampf(_proj() / 200.0, -1, 1)
			var r := Rect2(h.W * 0.5 - 330, h.H - 128, 660, 28)
			h.rect(r.grow(6), Color(Hud.NAVY, 0.92), 12)
			h.rect(Rect2(r.position.x + 330 - 66, r.position.y, 132, 28), Color(Hud.TEAL, 0.55), 5)
			h.rect(Rect2(r.position.x + 330 - 26, r.position.y, 52, 28), Hud.GOLD, 5)
			h.rect(Rect2(r.position.x + 330 + v * 320 - 5, r.position.y - 9, 10, 46), Color.WHITE, 4)
			h.text(Vector2(h.W * 0.5, h.H - 150), str(trick[0]), 26, Hud.WHITE, "destaque", 0, 6)
			h.hint("Segure {a} para girar e solte quando a marca chegar no dourado", h.H - 50, 24)
		"aquece":
			h.hint("Prepare: {a} no fundo da lona, segure para girar e solte para abrir", h.H - 50, 24)


func _bot(_dt: float) -> void:
	Ctl.bot_btn = {}
	match st:
		"escolha":
			Ctl.bot_btn["a"] = st_t > 0.9
		"impulso", "corre":
			Ctl.bot_btn["a"] = ring > 0.98 + rng.randf() * 0.03
		"mesa":
			Ctl.bot_btn["a"] = ring > 0.98
		"lona":
			Ctl.bot_btn["a"] = ring > 0.98
		"ar":
			Ctl.bot_btn["a"] = _proj() < -14.0 - ws * 0.05
