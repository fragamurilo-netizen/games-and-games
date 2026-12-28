extends Node
## Gestos de cada esporte, isolados e de perto, em grade (uma linha por gesto, uma coluna por instante).
## bash tools/run.sh --foto gesto_shot --g=chute,passe --out=/tmp/g.jpg [--n=8] [--lado=1] [--w=320]
## Cada gesto é disparado do mesmo jeito que o esporte dispara (mesmo clipe ou trilha, mesma velocidade e tempo do
## contato). Os instantes vão de "t0" a "t1" do gesto; a bola (quando há) fica no ponto do contato.
## A linha amarela do quadro é o instante do contato.
## --q=0 usa céu liso e qualidade baixa: 54 quadros em 40 s sem placa de vídeo, em vez de quatro minutos.

const SPEC := {"sexo": "m", "altura": 1.84, "musculo": 0.8, "gordura": 0.25, "cabelo": "curto2", "pele": "#b87a50"}
const KIT := {"top_sleeve": -1.0, "top_hem": -0.3, "top_col": Color("#0a8f3c"), "bot_leg": 0.3, "bot_col": Color("#1540a0"), "sock": 0.15}

var w: Node3D
var built: Dictionary
var ball: MeshInstance3D
var stick: Node3D


func _ready() -> void:
	var args := {"g": "chute", "out": "/tmp/gesto.jpg", "n": "8", "lado": "1", "w": "300"}
	for s in OS.get_cmdline_user_args():
		if "=" in s:
			args[s.trim_prefix("--").get_slice("=", 0)] = s.get_slice("=", 1)
	if args.has("q"):
		Gfx.apply(int(args["q"]))      # 0 a 4: com 0 a grade sai várias vezes mais depressa
	AthleteBody.warm_up()
	w = Node3D.new()
	add_child(w)
	if args.has("q"):
		_simples()
	else:
		Stage.studio(w)
	var fl := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(30, 30)
	fl.mesh = pm
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color("#4f7a3a")
	fl.material_override = fm
	w.add_child(fl)
	built = AthleteBody.build(SPEC)
	ball = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.11
	sm.height = 0.22
	ball.mesh = sm
	var bm := StandardMaterial3D.new()
	bm.albedo_color = Color("#f2f2f2")
	ball.material_override = bm
	w.add_child(ball)
	var cam := Camera3D.new()
	w.add_child(cam)
	cam.fov = 34
	cam.make_current()
	var names: PackedStringArray = str(args["g"]).split(",")
	var n := int(args["n"])
	var cw := int(args["w"])
	var rows: Array = []
	for g in names:
		if not G.has(g):
			print("sem gesto ", g)
			continue
		rows.append(await _row(g, G[g], n, cam, int(args["lado"]), cw))
	if rows.is_empty():
		get_tree().quit(1)
		return
	var fw: int = rows[0][0].get_width()
	var fh: int = rows[0][0].get_height()
	var out := Image.create(fw * n, fh * rows.size(), false, Image.FORMAT_RGB8)
	for r in rows.size():
		for c in n:
			out.blit_rect(rows[r][c], Rect2i(0, 0, fw, fh), Vector2i(c * fw, r * fh))
	out.save_jpg(str(args["out"]), 0.88)
	print("grade em ", args["out"])
	OS.kill(OS.get_process_id())


## Cena barata: sem o céu de nuvens, que é quase todo o custo do estúdio na placa de vídeo por software.
func _simples() -> void:
	var we := WorldEnvironment.new()
	var e := Environment.new()
	we.environment = e
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.52, 0.62, 0.74)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.72, 0.79, 0.9)
	e.ambient_light_energy = 0.65
	e.tonemap_mode = Environment.TONE_MAPPER_AGX
	w.add_child(we)
	var sol := DirectionalLight3D.new()
	sol.rotation_degrees = Vector3(-42, 30, 0)
	sol.light_energy = 1.9
	sol.shadow_enabled = true
	w.add_child(sol)


func _row(g: String, d: Dictionary, n: int, cam: Camera3D, lado: int, cw: int) -> Array:
	var a := Athlete.create(SPEC, KIT, built)
	w.add_child(a)
	# depois de entrar na árvore: senão o atleta anda sozinho com o tempo real das fotos e o clipe corre adiantado
	a.set_process(false)
	var m := Mover.new(a, Vector3.ZERO, 0.0)
	m.face = Vector3(0, 0, 5)
	m.stance = str(d.get("stance", "base"))
	var b: Variant = d.get("bola")
	ball.visible = b != null
	if b != null:
		ball.position = b
	if d.has("taco"):
		stick = MeshInstance3D.new()
		var bx := BoxMesh.new()
		bx.size = Vector3(0.03, 0.68, 0.02) if str(d["taco"]) == "raquete" else Vector3(0.03, 0.9, 0.03)
		(stick as MeshInstance3D).mesh = bx
		var hold := Node3D.new()
		hold.add_child(stick)
		stick.position = Vector3(0, 0.34, 0)
		a.hold(1, hold)
	for f in 40:
		m.step(1.0 / 60.0)
		a.advance(1.0 / 60.0)
	var go: Callable = d["go"]
	var st: Dictionary = {"m": m, "a": a, "t": 0.0}
	go.call(st)
	var t0 := float(d.get("t0", 0.0))
	var t1 := float(d.get("t1", 0.8))
	var tc := float(d.get("tc", -1.0))
	var shots: Array = []
	var dist := float(d.get("dist", 3.6))
	var tt := 0.0
	var k := 0
	var frames := 0
	while k < n:
		var want := t0 + (t1 - t0) * pow(k / maxf(n - 1, 1), float(d.get("curva", 1.0)))
		while tt + 1e-4 < want:
			var dt := minf(1.0 / 60.0, want - tt)
			if d.has("tick"):
				(d["tick"] as Callable).call(st, dt)
			m.step(dt, not d.has("tick"))
			a.advance(dt)
			tt += dt
			st["t"] = tt
			frames += 1
		# a câmera segue o quadril (o goleiro sai do lugar no mergulho)
		var hb := a.bone_pos(0)
		var hp := Vector3(hb.x, maxf(hb.y, 0.75) + float(d.get("cy", 0.0)), hb.z)
		var side := Vector3(0.25, 0.25, 1.0).normalized() if d.has("frente") else (Vector3(lado, 0.0, 0.12) if d.has("perfil") else Vector3(0.92 * lado, 0.0, 0.42))
		cam.global_position = hp + side * dist + Vector3(0, 0.25, 0)
		cam.look_at(hp)
		for i in 2:
			await get_tree().process_frame
		if OS.has_environment("DBG"):
			print("foto ", want, " clip ", a.clip, " ", snappedf(a.clip_t, 0.01), " mao ", a.bone_pos(8), " esq ", a.sk.get_bone_global_pose(8).origin)
		var img := get_viewport().get_texture().get_image()
		var ch := img.get_height()
		var x0 := (img.get_width() - cw) / 2
		var fr := img.get_region(Rect2i(x0, 0, cw, ch))
		fr.convert(Image.FORMAT_RGB8)
		if tc >= 0.0 and absf(want - tc) < (t1 - t0) / maxf(n - 1, 1) * 0.5:
			fr.fill_rect(Rect2i(0, ch - 6, cw, 6), Color(1, 0.85, 0))
		if k == 0:
			fr.fill_rect(Rect2i(0, 0, cw, 4), Color(0.2, 0.6, 1))
		shots.append(fr)
		k += 1
	# fica escondido, e não solto: soltar o último corpo joga fora os shaders prontos, e a linha seguinte paga 15 s de novo
	a.visible = false
	if st.has("u"):
		(st["u"] as Node3D).visible = false
		(st["g"] as Node).free()
	await get_tree().process_frame
	print(g, ": ", frames, " quadros")
	return shots


# ------------------------------------------------------------------ gestos, chamados como os esportes chamam
static func _tsport() -> TeamSport:
	return TeamSport.new()

var G := {
	"festa_joelhos": {"t1": 3.0, "cy": -0.1, "frente": true, "go": func(s: Dictionary) -> void: (s["m"] as Mover).act(Comemora.DESLIZE)},
	"festa_soco": {"t1": 2.6, "cy": 0.1, "dist": 4.0, "frente": true, "go": func(s: Dictionary) -> void:
		(s["m"] as Mover).act(Comemora.SOCO)
		(s["m"] as Mover).leap(0.34, 0.52)},
	"festa_ceu": {"t1": 3.0, "frente": true, "go": func(s: Dictionary) -> void: (s["m"] as Mover).act(Comemora.CEU)},
	"festa_coracao": {"t1": 3.0, "frente": true, "go": func(s: Dictionary) -> void: (s["m"] as Mover).act(Comemora.CORACAO)},
	"festa_frio": {"t1": 3.0, "frente": true, "go": func(s: Dictionary) -> void: (s["m"] as Mover).act(Comemora.FRIO)},
	"festa_abraco": {"t1": 2.2, "go": func(s: Dictionary) -> void: (s["m"] as Mover).act(Comemora.ABRACO)},
	"chute": {"bola": Vector3(-0.05, 0.11, 0.55), "t0": -0.05, "t1": 0.55, "tc": 0.163,
		"go": func(s: Dictionary) -> void: (s["m"] as Mover).act(Plays.KICK, 0.35 - 0.163, 0.35 - 0.163 + 0.6, null, 0.35, 1.0)},
	"passe": {"bola": Vector3(-0.05, 0.11, 0.45), "t0": -0.05, "t1": 0.42, "tc": 0.129,
		"go": func(s: Dictionary) -> void: (s["m"] as Mover).act(Plays.PASS_IN, 0.35 - 0.129, 0.35 - 0.129 + 0.42, null, 0.35, 1.0)},
	"goleiro": {"stance": "goleiro", "t0": 0.0, "t1": 1.3, "tc": 0.35, "dist": 5.0, "frente": true,
		"go": func(s: Dictionary) -> void:
			(s["m"] as Mover).act(Plays.dive(2.0, 0.7), 0.0, 1.3, null, 0.35, 1.0)},
	"goleiro_alto": {"stance": "goleiro", "t0": 0.0, "t1": 1.3, "tc": 0.35, "dist": 5.0, "frente": true,
		"go": func(s: Dictionary) -> void:
			(s["m"] as Mover).act(Plays.dive(-1.6, 1.8), 0.0, 1.3, null, 0.35, 1.0)},
	"hand_chute": {"t0": 0.0, "t1": 0.72, "tc": 0.29,
		"go": func(s: Dictionary) -> void:
			(s["m"] as Mover).leap(0.42, 0.26)
			(s["m"] as Mover).act(Plays.HAND_SHOT, 0.35 - 0.29 * 1.1, 0.35 - 0.29 * 1.1 + 0.79, null, 0.35, 1.1)},
	"hand_passe": {"t0": 0.0, "t1": 0.35, "tc": 0.15,
		"go": func(s: Dictionary) -> void: (s["m"] as Mover).act(Plays.HAND_PASS, 0.35 - 0.15 * 1.25, 0.35 - 0.15 * 1.25 + 0.44, null, 0.35, 1.25)},
	"dardo": {"t0": 0.0, "t1": 0.8, "tc": 0.15, "go": func(s: Dictionary) -> void: (s["m"] as Mover).act(Gestos.keys("dardo"), 0.0)},
	"peso": {"t0": 0.0, "t1": 1.2, "curva": 1.8, "tc": 0.16, "go": func(s: Dictionary) -> void: (s["m"] as Mover).act(Arremessos.keys("peso"), 0.0)},
	"disco": {"t0": 0.0, "t1": 1.2, "curva": 1.8, "tc": 0.17, "go": func(s: Dictionary) -> void: (s["m"] as Mover).act(Arremessos.keys("disco"), 0.0)},
	"martelo": {"t0": 0.0, "t1": 1.2, "curva": 1.8, "tc": 0.17, "go": func(s: Dictionary) -> void: (s["m"] as Mover).act(Arremessos.keys("martelo"), 0.0)},
	"lateral": {"t0": 0.0, "t1": 0.55, "tc": 0.17,
		"go": func(s: Dictionary) -> void: (s["m"] as Mover).act(TeamSport.THROW, 0.0, -1.0, null, 0.35, 1.0)},
	"basq_arremesso": {"t0": 0.0, "t1": 1.2, "tc": 0.62, "go": _lance.bind("arremesso", 0.62, 2.0)},
	"lance_livre": {"t0": 0.0, "t1": 1.1, "tc": 0.66, "go": _lance.bind("livre", 0.66, 1.0)},
	"bandeja": {"t0": 0.0, "t1": 1.2, "tc": 0.8, "dist": 5.0, "go": _lance.bind("bandeja", 0.8, 1.0)},
	"toco": {"t0": 0.0, "t1": 0.75, "tc": 0.24,
		"go": func(s: Dictionary) -> void:
			(s["m"] as Mover).leap(0.48, 0.24)
			(s["m"] as Mover).act(Plays.BLOCK, 0.0, -1.0, null, 0.35, 1.2)},
	"rebote": {"bola": Vector3(0, 3.05, 0.3), "t0": 0.0, "t1": 0.6, "tc": 0.30, "cy": 0.4,
		"go": func(s: Dictionary) -> void:
			(s["m"] as Mover).leap(0.5, 0.30)
			(s["m"] as Mover).act(Plays.REBOUND, 0.0, 0.6, Vector3(0, 3.05, 0.3), 0.30, 1.05)},
	"passe_peito": {"t0": 0.0, "t1": 0.42, "tc": 0.2, "go": _lance.bind("passe_peito", 0.2, 1.0)},
	"volei_saque": {"t0": 0.0, "t1": 1.3, "tc": 0.52, "cy": 0.3,
		"go": func(s: Dictionary) -> void:
			(s["m"] as Mover).hands = 1
			(s["m"] as Mover).act(Volley._bounded(Gestos.keys("cortada")), 0.0, 0.9, null, 0.35, 0.35 / 0.52)
			(s["m"] as Mover).leap(0.38, 0.52)},
	"cortada": {"bola": Vector3(-0.2, 3.05, 0.45), "t0": 0.0, "t1": 1.3, "tc": 0.5, "cy": 0.4,
		"go": func(s: Dictionary) -> void:
			var m: Mover = s["m"]
			m.hands = 1
			m.ct_off = [Vector3.ZERO, Vector3(0, -0.10, -0.06)]
			m.leap(0.62, 0.5)
			m.act(Volley._bounded(Gestos.keys("cortada")), 0.0, 0.9, Vector3(-0.2, 3.05, 0.45), 0.35, 0.35 / 0.5)},
	"manchete": {"bola": Vector3(0, 0.62, 0.62), "t0": 0.0, "t1": 0.8, "tc": 0.35, "stance": "baixa",
		"go": func(s: Dictionary) -> void:
			var m: Mover = s["m"]
			m.ct_off = [Vector3(0.04, -0.10, 0.02), Vector3(-0.04, -0.10, 0.02)]
			m.act(Volley.DIG, 0.0, -1.0, Vector3(0, 0.62, 0.62), 0.35)},
	"levantamento": {"bola": Vector3(0, 2.05, 0.2), "t0": 0.0, "t1": 0.8, "tc": 0.35,
		"go": func(s: Dictionary) -> void:
			var m: Mover = s["m"]
			m.ct_off = [Vector3(0.12, -0.02, -0.05), Vector3(-0.12, -0.02, -0.05)]
			m.act(Plays.SET, 0.0, -1.0, Vector3(0, 2.05, 0.2), 0.35)},
	"bloqueio": {"t0": 0.0, "t1": 0.85, "tc": 0.30, "stance": "rede", "cy": 0.4,
		"go": func(s: Dictionary) -> void:
			(s["m"] as Mover).hands = 2
			(s["m"] as Mover).leap(0.62, 0.30)
			(s["m"] as Mover).act(Volley.BLOCK, 0.0)},
	"sinal": {"t0": 0.0, "t1": 1.0, "tc": 0.5, "stance": "rede",
		"go": func(s: Dictionary) -> void: (s["m"] as Mover).act(Volley.SIGNAL, 0.0, 9.0)},
	"tenis_fore": {"taco": "raquete", "bola": Vector3(-0.85, 0.95, 0.55), "t0": 0.0, "t1": 0.8, "tc": 0.35, "tick": _stroke.bind("fore"), "go": _k0},
	"tenis_back": {"taco": "raquete", "bola": Vector3(0.8, 0.95, 0.55), "t0": 0.0, "t1": 0.8, "tc": 0.35, "tick": _stroke.bind("back"), "go": _k0},
	"tenis_smash": {"taco": "raquete", "t0": 0.0, "t1": 0.8, "tc": 0.35, "cy": 0.3, "tick": _stroke.bind("smash"), "go": _k0},
	"tenis_saque": {"taco": "raquete", "t0": 0.0, "t1": 1.2, "tc": 0.8, "cy": 0.3, "tick": _serve.bind("tenis"), "go": _k0},
	"badminton_saque": {"taco": "raquete", "t0": 0.0, "t1": 1.2, "tc": 0.8, "tick": _serve.bind("badminton"), "go": _k0},
	"jab": {"perfil": true, "stance": "base", "t0": 0.0, "t1": 0.6, "tc": 0.2, "go": _fight.bind("jab_e", 1.6), "tick": _fight_tick},
	"direto": {"perfil": true, "t0": 0.0, "t1": 0.7, "tc": 0.25, "go": _fight.bind("direto_d", 1.4), "tick": _fight_tick},
	"gancho": {"perfil": true, "t0": 0.0, "t1": 0.75, "tc": 0.3, "go": _fight.bind("gancho_e", 1.3), "tick": _fight_tick},
	"uper": {"perfil": true, "t0": 0.0, "t1": 0.78, "tc": 0.3, "go": _fight.bind("uper_e", 1.3), "tick": _fight_tick},
	"golpe_rosto": {"perfil": true, "t0": 0.0, "t1": 0.8, "go": _fight.bind("guarda", 1.0), "tick": _dor.bind(true)},
	"judo_seoi": {"t0": 0.0, "t1": 1.2, "tc": 0.96, "dist": 4.4, "cy": -0.2, "go": _judo_go.bind("left"), "tick": _judo},
	"judo_osoto": {"t0": 0.0, "t1": 1.2, "tc": 0.96, "dist": 4.4, "cy": -0.2, "go": _judo_go.bind("right"), "tick": _judo},
	"judo_uchi": {"t0": 0.0, "t1": 1.2, "tc": 0.96, "dist": 4.4, "cy": -0.2, "go": _judo_go.bind("up"), "tick": _judo},
	"judo_tai": {"t0": 0.0, "t1": 1.2, "tc": 0.96, "dist": 4.4, "cy": -0.2, "go": _judo_go.bind("down"), "tick": _judo},
	"golpe_corpo": {"perfil": true, "t0": 0.0, "t1": 0.8, "go": _fight.bind("guarda", 1.0), "tick": _dor.bind(false)},
}


static func _lance(s: Dictionary, nome: String, em: float, salto: float) -> void:
	(s["m"] as Mover).gesto(nome, {"em": em, "salto": salto})


static func _k0(s: Dictionary) -> void:
	s["k"] = 0.0


## Como racket._pose: k corre de 0 a 0,8 (contato em 0,35).
static func _stroke(s: Dictionary, dt: float, kind: String) -> void:
	var a: Athlete = s["a"]
	s["k"] = float(s["k"]) + dt
	var keys: Array = {"fore": Strokes.FOREHAND, "back": Strokes.BACKHAND, "smash": Strokes.SMASH}[kind]
	var r := Strokes.one(a, keys, minf(float(s["k"]), 0.8), null, 0.5)
	a.set_rig(r, 0.10)


## Como racket._serve: 0,8 s de preparo (k de 0 a 0,35) e depois a batida.
static func _serve(s: Dictionary, dt: float, kind: String) -> void:
	var a: Athlete = s["a"]
	s["k"] = float(s["k"]) + dt
	var u := float(s["k"]) / 0.8
	var k := clampf(u, 0, 1.0) * 0.35 if u < 1.0 else minf(0.35 + (float(s["k"]) - 0.8), 0.8)
	var r := Strokes.one(a, Strokes.SERVE if kind == "tenis" else Strokes.FOREHAND, k, null, 0.5)
	a.set_rig(r, 0.10)


static func _fight(s: Dictionary, c: String, sp: float) -> void:
	(s["a"] as Athlete).play(c, {"blend": 0.07, "loop": false, "speed": sp})
	(s["a"] as Athlete).clip_loop = false


static func _fight_tick(s: Dictionary, _dt: float) -> void:
	var a: Athlete = s["a"]
	if OS.has_environment("DBG"):
		print(a.mode, " ", a.clip, " ", snappedf(a.clip_t, 0.01), " emo=", a.emo, " ", a.emo_w, " ", a.bone_pos(8))


## Judô: os dois corpos no mesmo referencial, como grapple._pose_pair (quem ataca olha para +Z).
func _judo_go(s: Dictionary, k: String) -> void:
	var g: Node = load("res://scripts/sports/grapple.gd").new()
	g._build_moves()
	s["ks"] = g.TH[k][1]
	s["g"] = g
	var u := Athlete.create(SPEC, {"top_sleeve": -1.0, "top_hem": -0.3, "top_col": Color("#e8e8e8"), "bot_leg": 0.3, "bot_col": Color("#e8e8e8"), "sock": 0.15}, built)
	w.add_child(u)
	u.set_process(false)
	s["u"] = u
	(s["a"] as Athlete).position = Vector3.ZERO


func _judo(s: Dictionary, dt: float) -> void:
	var g: Node = s["g"]
	var ta: Array = []
	var ua: Array = []
	for k: Array in s["ks"]:
		ta.append([k[0], k[1]])
		ua.append([k[0], k[2]])
	var tt := float(s["t"]) + dt
	var a: Athlete = s["a"]
	var u: Athlete = s["u"]
	a.set_rig(g._hs(a, Athlete.sample_keys(ta, tt)), 0.06)
	u.set_rig(g._hs(u, Athlete.sample_keys(ua, tt)), 0.06)
	u.advance(dt)
	if tt >= float(s["ks"][-1][0]) + 0.05 and not s.has("fim"):
		s["fim"] = true


## Como o estado "dor" de fight.gd (gancho de esquerda: a cabeça vira).
static func _dor(s: Dictionary, _dt: float, hi: bool) -> void:
	var a: Athlete = s["a"]
	var rt := float(s["t"])
	var rw := smoothstep(0.0, 0.06, rt) * (1.0 - smoothstep(0.10, 0.30, rt))
	var sd := 1.0
	if hi:
		a.layers = {1: Vector3(-8.0 * rw, 6.0 * sd * rw, 4.0 * sd * rw), 2: Vector3(-10.0 * rw, 8.0 * sd * rw, 0), 3: Vector3(-14.0 * rw, 16.0 * sd * rw, 6.0 * sd * rw), 4: Vector3(-16.0 * rw, 20.0 * sd * rw, 0)}
		a.hip_offset = Vector3(0, -0.02 * rw, 0)
	else:
		a.layers = {1: Vector3(20.0 * rw, 0, 6.0 * sd * rw), 2: Vector3(16.0 * rw, 0, 0), 4: Vector3(-10.0 * rw, 0, 0)}
		a.hip_offset = Vector3(0, -0.07 * rw, 0)
