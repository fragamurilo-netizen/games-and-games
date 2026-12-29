class_name SailRace
extends Sport
## Vela: bote de uma pessoa, windsurf com fólio e skiff de dupla (trapézio e balão, duas voltas no percurso). Largada em linha, barla-sota (portão de cima e chegada) e
## regras de verdade: não dá para velejar contra o vento, rajada empurra e quem fica atrás pega vento sujo.
## O vento é o do dia (`Clima` e `Ar.vento`): ronda, sopra mais de um lado da raia e cada rajada abre em leque. A linha de
## largada nunca sai no esquadro e a ponta mais perto do portão vale metros. Quem escapa volta e larga de novo.
## Preferência: boreste sobre bombordo, sotavento sobre barlavento, quem vai na frente sobre quem vem atrás e, na boia,
## quem está por dentro. Quem desrespeita ou toca a boia deve uma volta de punição.
## {left}{right} leme, {up}{down} peso do corpo para fora, {a} vira de bordo sozinho (de novo no anel: virada perfeita),
## {b} bombeia a vela e, antes da largada, segura o barco. {y} paga a punição na hora que o jogador quiser.

const Agua := preload("res://scripts/venue/props_agua.gd")
const POLAR := {
	"skiff": [[0, 0.0], [28, 0.05], [38, 0.45], [47, 0.73], [60, 0.86], [90, 1.0], [120, 0.92], [145, 0.72], [165, 0.60], [180, 0.55]],
	"balao": [[0, 0.0], [60, 0.05], [90, 0.60], [105, 1.05], [128, 1.28], [145, 1.18], [160, 0.86], [180, 0.58]],
	"bote": [[0, 0.0], [25, 0.02], [35, 0.30], [43, 0.50], [60, 0.58], [90, 0.66], [120, 0.70], [145, 0.66], [165, 0.60], [180, 0.56]],
	"prancha": [[0, 0.0], [35, 0.10], [45, 0.85], [52, 1.12], [70, 1.35], [100, 1.50], [130, 1.45], [145, 1.25], [160, 0.75], [180, 0.45]],
}
const CLS := {
	"skiff": {"W": 7.0, "D": 175.0, "up": 47.0, "down": 146.0, "turn": 1.05, "tau": 1.4, "heel": 27.0, "r": 2.7, "K": 7.0, "pernas": 4, "pb": 18.0, "sombra": 32.0},
	"bote": {"W": 7.0, "D": 190.0, "up": 43.0, "down": 162.0, "turn": 0.95, "tau": 1.9, "heel": 26.0, "r": 2.3, "K": 8.0},
	"prancha": {"W": 8.0, "D": 420.0, "up": 53.0, "down": 142.0, "turn": 1.0, "tau": 1.5, "heel": 24.0, "r": 1.7, "K": 5.0},
}
const GATE := 16.0
const LINE := 34.0
const ESPERA := 22.0               # contagem antes da largada (s)

var tipo := "bote"
var Q: Dictionary
var D := 190.0
var sea: Sea
var run: Array = []
var gun := -20.0
var phi0 := 0.0
var fem := false
var cam_y := 0.0
var early := false
var last_place := 99
var buoys: Array = []
var _bt := 0.0
var _plan := 1.0
var _said := -1
var W0 := 7.0                      # vento médio do dia na raia (m/s)
var tende := 0.0                   # para onde o vento ronda ao longo da regata (rad)
var bom := 0.0                     # lado com mais vento: +1 o da lancha, -1 o da boia, com a força
var vicio := 0.0                   # inclinação da linha de largada (rad); + adianta a ponta da lancha
var pernas := 2
var par := 1                       # tripulantes por barco
var aviso := ""                    # preferência de agora, para o placar
var aviso_c := Color.WHITE


func _setup() -> void:
	tipo = str(ev["p"]["tipo"])
	Q = CLS[tipo]
	D = float(Q["D"])
	fem = ev["sexo"] == "f"
	pernas = int(Q.get("pernas", 2))
	_vento_do_dia()
	var sky := str(ev["p"].get("ceu", "dia"))
	Stage.sky(self, sky, 60.0)
	sea = Sea.make(self, {"alt": 0.42 if tipo == "bote" else 0.34, "comp": 21.0, "dir": PI, "vento": Vector2(0, -W0), "carneiros": 0.75, "mexida": 1.0,
		"fundo": Color("#0a344e"), "raso": Color("#23858f")})
	phi0 = rng.randf() * TAU
	for i in 7:
		sea.gusts.append(_new_gust(rng.randf_range(-40.0, D + 60.0)))
	_world()
	var onde := _lugares()
	for i in people.size():
		run.append(_boat(i))
		run[i]["p"] = onde[i]
		# A apresentação já respeita o bordo de largada de cada barco.
		run[i]["hd"] = wind_from(run[i]["p"]) + deg_to_rad(float(Q["up"])) * float(run[i]["tk"])
		run[i]["slack"] = 0.6
		_place(i, 0.0)
	intro_len = 6.0
	hype_base = 0.2


func _casting() -> Array:
	par = 2 if str(ev["p"]["tipo"]) == "skiff" else 1
	if par == 1:
		return super._casting()
	var out: Array = []
	for p: Dictionary in people:
		# timoneiro e proeiro
		out.append([p, str(ev["kit"])])
		out.append([Roster.mates(p, 1, "tecnico")[0], str(ev["kit"])])
	return out


func athlete_of(i: int) -> Athlete:
	return ath[i * par] if i >= 0 and i * par < ath.size() else null


## Vento da raia: a força vem do dia, sempre do portão para a linha, porque a comissão monta o percurso pelo vento.
func _vento_do_dia() -> void:
	var c := Clima.hoje
	W0 = float(Q["W"]) * clampf(0.80 + 0.11 * float(c.get("vento", 1.8)), 0.82, 1.24)
	c["vento"] = snappedf(W0, 0.1)
	c["rumo"] = -PI * 0.5
	Ar.define(float(c["temp"]), float(c["umid"]), float(c.get("alt", 0.0)), Vector3(0, 0, -W0), maxf(0.34, float(c.get("rajada", 0.3))), int(rng.randi() % 100000))
	tende = deg_to_rad(rng.randf_range(3.0, 9.0)) * (1.0 if rng.randf() < 0.5 else -1.0)
	bom = rng.randf_range(0.35, 1.0) * (1.0 if rng.randf() < 0.5 else -1.0)
	vicio = deg_to_rad(rng.randf_range(3.0, 8.5)) * (1.0 if rng.randf() < 0.5 else -1.0)


## Altura da linha de largada e chegada em x.
func _linha(x: float) -> float:
	return tan(vicio) * x


## Lugar de cada um antes do sinal: todos em boreste, mirando um ponto da linha. Quem lê bem a raia briga pela ponta boa.
func _lugares() -> Array:
	var dy := 30.0 if tipo == "bote" else (62.0 if tipo == "prancha" else 44.0)
	var alvo: Array = []
	for i in people.size():
		if i != me:
			var ler := clampf(dom(i, "tatica_vela"), 0.0, 1.0)
			alvo.append([lerpf(rng.randf_range(-24.0, 24.0), signf(vicio) * rng.randf_range(16.0, 29.0), ler * 0.7), i])
	alvo.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	# o jogador começa no meio do pelotão e escolhe a ponta que quiser
	var vaga := rng.randi_range(3, 6)
	alvo.insert(vaga, [float(alvo[vaga][0]) - 1.0, me])
	for k in range(1, alvo.size()):
		alvo[k][0] = maxf(float(alvo[k][0]), float(alvo[k - 1][0]) + 6.0)
	alvo[-1][0] = minf(float(alvo[-1][0]), 31.0)
	for k in range(alvo.size() - 2, -1, -1):
		alvo[k][0] = minf(float(alvo[k][0]), float(alvo[k + 1][0]) - 6.0)
	var out: Array = []
	out.resize(people.size())
	for q: Array in alvo:
		var x := float(q[0])
		out[q[1]] = Vector2(x - dy * tan(deg_to_rad(float(Q["up"]))) * 0.96, _linha(x) - dy)
	return out


func _new_gust(z: float) -> Vector4:
	var k := rng.randf_range(0.26, 0.42) if rng.randf() < 0.68 else rng.randf_range(-0.30, -0.18)
	var w := 60.0 if tipo == "bote" else 110.0
	return Vector4(rng.randf_range(-w, w), z, rng.randf_range(14, 26) * (1.0 if tipo == "bote" else 1.7), k)


# ------------------------------------------------------------------ cenário

func _world() -> void:
	var far := Node3D.new()
	add_child(far)
	far.position = Vector3(0, -6, D * 0.5)
	Stage.hills(far, 900.0, 150.0, Color("#5f7f66"), 11, "mar")
	Stage.skyline(self, Vector3(560, 0, D * 0.3), 420, 46, 6)
	Stage.ground(self, "areia", Vector2(60, 900), Vector3(500, 0.3, D * 0.3))
	var b := Build.new()
	# cais com arquibancada ao lado da chegada
	b.color(Color("#b9b3a6"), 0.9)
	b.box(Vector3(63, 0.0, -6), Vector3(24, 2.4, 62))
	b.color(Hud.NAVY, 0.6)
	b.box(Vector3(50.8, 0.85, -6), Vector3(0.3, 0.8, 62))
	add_child(b.node())
	# lancha da comissão numa ponta da linha, mastro com a bandeira laranja
	var lancha := Veleiros.comissao()
	add_child(lancha)
	buoys.append([lancha, LINE + 4.0, _linha(LINE + 4.0), 0.55, 0.35])
	Stage.stand(self, Vector3(55, 1.2, 22), Vector3(55, 1.2, -34), 11, {"base": 0.8})
	var cd := ["BRA", "USA", "AUS", "GBR", "NED", "FRA", "ITA", "NZL", "ESP", "GER"]
	Stage.flags(self, Vector3(52.0, 1.2, -36), Vector3(0, 0, 6.2), cd, 8.0)
	var marcas := [[-LINE, _linha(-LINE), Color("#ff7a1f")], [-GATE, D, Color("#ffd21f")], [GATE, D, Color("#ffd21f")]]
	if pernas > 2:
		marcas += [[-GATE, float(Q["pb"]), Color("#ff4f8b")], [GATE, float(Q["pb"]), Color("#ff4f8b")]]
	for q: Array in marcas:
		var n := Veleiros.boia(q[2])
		add_child(n)
		buoys.append([n, float(q[0]), float(q[1]), 0.35, 1.0])
	# barcos de apoio assistindo
	var rg := RandomNumberGenerator.new()
	rg.seed = 9
	for i in 12:
		var n := Veleiros.inflavel([Hud.CORAL, Hud.TEAL, Hud.GOLD][i % 3], 1 + i % 2)
		add_child(n)
		n.rotation.y = rg.randf() * TAU
		var side := -1.0 if i % 2 else 1.0
		buoys.append([n, side * (rg.randf_range(80, 105) + (0.0 if tipo == "bote" else 75.0)), rg.randf_range(30.0, D), 0.20, 0.8])


## Pano da vela: frente (testa) no mastro, UV x para trás e y para cima.
static func _cloth(H: float, foot: float, rake: float, head: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nu := 12
	var nv := 18
	for j in nv + 1:
		var v := j / float(nv)
		var ch := lerpf(foot, head, pow(v, 1.12)) + foot * 0.13 * sin(PI * v)
		for i in nu + 1:
			var u := i / float(nu)
			st.set_uv(Vector2(u, v))
			st.set_normal(Vector3.RIGHT)
			st.add_vertex(Vector3(0, v * H, -rake * v * H - u * ch - 0.04))
	for j in nv:
		for i in nu:
			var a := j * (nu + 1) + i
			for w: int in [a, a + 1, a + nu + 1, a + 1, a + nu + 2, a + nu + 1]:
				st.add_index(w)
	return st.commit()


func _boat(i: int) -> Dictionary:
	var cod := str(people[i]["pais"])
	var cabos: Array = []
	var c := Person.col(cod, 0)
	var c2 := Person.col(cod, 1)
	var n := Node3D.new()
	add_child(n)
	var rig := Node3D.new()
	n.add_child(rig)
	var s := MeshInstance3D.new()
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/shaders/vela.gdshader")
	m.render_priority = 2        # o pano é translúcido: sem isto o mar, também translúcido, apagava a parte abaixo do horizonte
	m.set_shader_parameter("bandeira", Stage.flag_tex(cod))
	s.material_override = m
	rig.add_child(s)
	var r := Build.new()
	var velas: Array = []
	if tipo == "skiff":
		n.add_child(Agua.skiff(c, c2, cod))
		# trapézio dos dois, extensão da cana, escota da grande e escota do balão
		for q: Array in [[Color("#d7dbe2"), 0.004], [Color("#d7dbe2"), 0.004], [Color("#17191f"), 0.012], [Color("#f0c030"), 0.0055], [Color("#ff5a3c"), 0.0055]]:
			var cb := Veleiros.cabo(q[0], q[1])
			n.add_child(cb)
			cabos.append(cb)
		rig.position = Vector3(0, 0.44, 0.85)
		r.color(Color("#1a1c22"), 0.3).mat("polido")
		r.tube([Vector3.ZERO, Vector3(0, 4.2, -0.10), Vector3(0, 7.9, -0.42)], [0.042, 0.038, 0.018], 14, false, -1.0)
		r.tube([Vector3(0, 0.72, -0.03), Vector3(0, 0.68, -2.72)], 0.030, 14)
		s.mesh = _cloth(6.9, 2.55, 0.050, 1.05)
		s.position = Vector3(0, 0.86, -0.03)
		m.set_shader_parameter("cor", Color("#eef0f3"))
		m.set_shader_parameter("cor2", c)
		m.set_shader_parameter("quadro", Vector4(0.16, 0.46, 0.64, 0.56))
		for q: Array in [[Vector3(0, 0.50, 2.35), 5.5, 1.75, 0.272, 0.06, Color("#f3f4f6"), c], [Vector3(0.05, 0.50, 4.12), 7.1, 4.3, 0.455, 0.10, c, c2]]:
			var pano := MeshInstance3D.new()
			pano.mesh = _cloth(float(q[1]), float(q[2]), float(q[3]), float(q[4]))
			pano.position = q[0]
			var mp := ShaderMaterial.new()
			mp.shader = m.shader
			mp.render_priority = 2
			mp.set_shader_parameter("cor", q[5])
			mp.set_shader_parameter("cor2", q[6])
			mp.set_shader_parameter("quadro", Vector4(0, 0, 0, 0) if velas.is_empty() else Vector4(0.24, 0.30, 0.76, 0.56))
			mp.set_shader_parameter("bandeira", Stage.flag_tex(cod))
			pano.material_override = mp
			n.add_child(pano)
			velas.append([pano, mp, Vector3(0, 1, -float(q[3])).normalized()])
	elif tipo == "bote":
		n.add_child(Veleiros.dinghy(c, c2, cod))
		# extensão da cana e a escota: mão, cabine, retranca, popa e a sobra no fundo
		for q: Array in [[Color("#17191f"), 0.011], [Color("#f0c030"), 0.0055], [Color("#f0c030"), 0.0055], [Color("#f0c030"), 0.0055], [Color("#f0c030"), 0.0055]]:
			var cb := Veleiros.cabo(q[0], q[1])
			n.add_child(cb)
			cabos.append(cb)
		rig.position = Vector3(0, 0.42, 0.95)
		# mastro em duas peças que afina, retranca, burro, esteira e roldanas da escota
		r.color(Color("#c9ced8"), 0.3).mat("metal_escovado")
		r.tube([Vector3.ZERO, Vector3(0, 2.9, -0.10), Vector3(0, 5.9, -0.25)], [0.032, 0.030, 0.020], 14, false, -1.0)
		r.tube([Vector3(0, 0.62, -0.03), Vector3(0, 0.58, -2.66)], 0.0255, 14)
		r.color(Color("#1b1d23"), 0.5).mat("plastico")
		r.tube([Vector3(0, 2.86, -0.10), Vector3(0, 2.98, -0.103)], 0.034, 14)
		r.rbox(Vector3(0, 0.62, -0.055), Vector3(0.05, 0.07, 0.09), 0.012)
		r.tube([Vector3(0, 0.57, -2.64), Vector3(0, 0.57, -2.70)], 0.029, 12)
		for z: float in [-1.02, -2.10]:
			r.cyl(Vector3(-0.013, 0.535, z), Vector3(0.013, 0.535, z), 0.028, 14)
		r.color(Color("#e6e9ee"), 0.8).mat("tecido")
		r.tube([Vector3(0, 0.12, -0.035), Vector3(0, 0.595, -0.62)], 0.006, 6)
		r.tube([Vector3(0.012, 0.12, -0.035), Vector3(0.012, 0.595, -0.62)], 0.006, 6)
		r.tube([Vector3(0, 0.51, -2.10), Vector3(0, 0.50, -1.02)], 0.0055, 6)
		s.mesh = _cloth(5.05, 2.45, 0.042, 0.12)
		s.position = Vector3(0, 0.78, -0.03)
		m.set_shader_parameter("cor", Color("#f5f6f8"))
		m.set_shader_parameter("cor2", c)
		m.set_shader_parameter("quadro", Vector4(0.14, 0.50, 0.62, 0.60))
	else:
		n.add_child(Veleiros.prancha(c, c2))
		rig.position = Vector3(0, 0.18, 0.18)
		r.color(Color("#20242c"), 0.3).mat("polido")
		r.tube([Vector3(0, 0.08, -0.01), Vector3(0, 2.4, -0.30), Vector3(0, 4.95, -0.62)], [0.024, 0.022, 0.012], 12, false, -1.0)
		for sg: float in [-1.0, 1.0]:
			r.tube([Vector3(0, 1.42, -0.12), Vector3(0.24 * sg, 1.42, -0.55), Vector3(0.25 * sg, 1.40, -1.2), Vector3(0, 1.36, -2.12)], 0.016, 7)
		s.mesh = _cloth(4.7, 1.95, 0.125, 0.55)
		s.position = Vector3(0, 0.22, -0.02)
		m.set_shader_parameter("cor", c)
		m.set_shader_parameter("cor2", c2)
		m.set_shader_parameter("filme", 1.0)
		m.set_shader_parameter("quadro", Vector4(0.16, 0.44, 0.56, 0.54))
	rig.add_child(r.node())
	for k in par:
		var a := ath[i * par + k]
		a.get_parent().remove_child(a)
		n.add_child(a)
		Gear.vest(a, [Hud.CORAL, Color("#f2f4f7"), Hud.GOLD, Hud.TEAL][i % 4])
		if tipo != "bote":
			Gear.helmet(a, "skate", c2)
	var k := 0.945 + 0.065 * clampf((dom(i, "velejo") - 0.35) / 0.65, 0.0, 1.05)
	if i == me:
		k = k * float(ev["p"].get("eu", 1.0)) + byd(0.03, 0.0, -0.012)
	return {"n": n, "rig": rig, "cabos": cabos, "velas": velas, "mat": m, "p": Vector2.ZERO, "hd": -0.7, "v": 1.2, "heel": 0.0, "hike": 0.4, "side": 1.0, "E": 1.0, "leg": 0, "done": -1.0, "k": k,
		"auto": 0.0, "to": 0.0, "roll": 0.0, "perf": 0.0, "tk": 1.0, "tt": rng.randf_range(0, 8), "aim": rng.randf_range(-7.0, 7.0), "over": 0.0, "down": 0.0, "pump": 0.0, "W": 7.0, "a": 0.0,
		"late": rng.randf_range(0.0, 1.7) * (1.35 - dom(i, "largada")), "largou": false, "escapou": false, "deve": 0.0, "giro": 0.0, "briga": 0.0, "foge": -1, "juiz": 0.0, "plana": 0.0, "voa": false, "bs": 0.0, "kite": 0.0, "ika": false, "voltas": 0, "quer": 0.0,
		"cede": rng.randf_range(0.85, 1.1) * lerpf(0.85, 1.1, clampf(dom(i, "tatica_vela"), 0.0, 1.0)), "vira": lerpf(0.9, 1.08, clampf(dom(i, "cambada"), 0.0, 1.0)), "firme": clampf(dom(i, "contrapeso"), 0.0, 1.05), "ler": clampf(dom(i, "vento"), 0.0, 1.05), "tat": clampf(dom(i, "tatica_vela"), 0.0, 1.05), "dirty": 0.0, "wet": 0.0, "wob": rng.randf() * TAU, "turn": 0.0, "slack": 0.0, "bp": false}


# ------------------------------------------------------------------ vento e física

## De onde o vento vem (0 = do portão de cima): ronda com o tempo, pende para um lado ao longo da regata e abre em leque
## dentro de cada rajada.
func wind_from(p: Vector2) -> float:
	var v := Ar.vento(Vector3(p.x, 8.0, p.y), sea.t + 40.0 + p.x * 0.10)
	var phi := atan2(-v.x, -v.z) + tende * smoothstep(0.0, 130.0, gun)
	for g: Vector4 in sea.gusts:
		var d := p - Vector2(g.x, g.y)
		if absf(d.x) < g.z and absf(d.y) < g.z:
			phi -= 0.42 * g.w * d.x / g.z * exp(-d.length_squared() / (g.z * g.z * 0.5))
	return phi


func wind_at(p: Vector2) -> float:
	var v := Ar.vento(Vector3(p.x, 8.0, p.y), sea.t + 40.0 + p.x * 0.10).length() / maxf(W0, 0.1)
	return W0 * lerpf(1.0, v, 0.40) * (1.0 + sea.gust(p.x, p.y)) * (1.0 + 0.07 * bom * clampf(p.x / 55.0, -1.2, 1.2))


func polar(deg: float, qual := "") -> float:
	var t: Array = POLAR[tipo if qual == "" else qual]
	for i in range(1, t.size()):
		if deg <= float(t[i][0]):
			return lerpf(float(t[i - 1][1]), float(t[i][1]), (deg - float(t[i - 1][0])) / (float(t[i][0]) - float(t[i - 1][0])))
	return float(t[-1][1])


## Quanto peso para fora equilibra o barco agora.
func need(r: Dictionary) -> float:
	var g := pow(float(r["W"]) / float(Q["W"]), 2.0)
	var a := absf(rad_to_deg(float(r["a"])))
	var x := 0.52 * pow(g, 0.8) * lerpf(1.0, 0.25, smoothstep(70.0, 160.0, a)) * smoothstep(15.0, 38.0, a)
	# o balão puxa o skiff para o lado: orçar com ele em cima pede os dois pendurados
	return clampf(x + 0.62 * float(r["kite"]) * (1.0 - smoothstep(112.0, 146.0, a)) + 0.16 * float(r["kite"]), 0.0, 1.0)


func _move(i: int, dt: float) -> void:
	var r: Dictionary = run[i]
	var p: Vector2 = r["p"]
	var W := wind_at(p) * (1.0 - float(r["dirty"]))
	r["W"] = W
	var phi := wind_from(p)
	var a := wrapf(float(r["hd"]) - phi, -PI, PI)
	r["a"] = a
	var deg := absf(rad_to_deg(a))
	if float(r["down"]) > 0.0:
		# barco virado: a pessoa sobe na bolina e desvira
		r["down"] = float(r["down"]) - dt
		r["v"] = maxf(0.0, float(r["v"]) - dt * 2.5)
		r["heel"] = lerpf(float(r["heel"]), 1.45 if float(r["down"]) > 1.4 else 0.1, 1.0 - exp(-dt * 3.0))
		r["over"] = 0.0
		return
	var fin := float(r["done"]) > 0.0
	# leme
	var st := 0.0
	var want_hike := float(r["hike"])
	if i == me and not fin:
		st = Ctl.dir.x * -1.0
		want_hike = clampf(want_hike + Ctl.dir.y * dt * 1.25, 0.0, 1.0)
		want_hike = lerpf(want_hike, need(r), 1.0 - exp(-dt * byd(1.6, 0.45, 0.0)))
		_me_tack(r, a, deg, dt)
		if st != 0.0:
			r["auto"] = 0.0
		if Ctl.hit("y") and float(r["deve"]) > 0.0:
			r["deve"] = 0.001
	else:
		st = _brain(i, r, p, phi, a, deg, dt)
		want_hike = lerpf(want_hike, need(r) + 0.12 * sin(gun * 1.1 + i * 2.0) * (1.2 - float(r["firme"])), 1.0 - exp(-dt * lerpf(1.5, 3.0, float(r["firme"]))))
	var rate := float(Q["turn"])
	if float(r["auto"]) > 0.0:
		var e := wrapf(phi + float(r["to"]) - float(r["hd"]), -PI, PI)
		# gira pelo lado que passa a proa (cambada) ou a popa (jaibe) pelo vento
		st = float(r["dirt"]) * 1.25
		r["auto"] = float(r["auto"]) - dt
		if absf(e) < 0.08:
			r["auto"] = 0.0
			st = 0.0
	elif st == 0.0 and deg > float(Q["up"]) - 9.0 and deg < float(Q["up"]) + 13.0 and sobe(r) and gun > 0.0 and i == me:
		# no contravento o barco procura sozinho o melhor ângulo quando o vento roda
		st = clampf(wrapf(phi + signf(a) * deg_to_rad(float(Q["up"])) - float(r["hd"]), -PI, PI) * 2.0, -0.4, 0.4)
	elif deg < 20.0 and float(r["v"]) < 0.9:
		st = signf(a) * 0.6 if a != 0.0 else 0.6      # parado contra o vento: a proa cai
	r["turn"] = lerpf(float(r["turn"]), st, 1.0 - exp(-dt * 6.0))
	var trim := athlete_plan(i)
	var grip := clampf(0.45 + float(r["v"]) / 3.0, 0.45, 1.0) * (1.0 - 0.17 * trim)
	if float(r["deve"]) > 0.0:
		r["deve"] = float(r["deve"]) - dt
		if float(r["deve"]) <= 0.0:
			r["giro"] = TAU
			r["auto"] = 0.0
			r["voltas"] = int(r["voltas"]) + 1
			r["roda"] = -1.0 if a > 0.0 else 1.0
	if float(r["giro"]) > 0.0:
		# volta de punição: uma cambada e um jaibe sem parar
		var g := minf(float(r["giro"]), 2.15 * dt)
		r["giro"] = float(r["giro"]) - g
		r["hd"] = wrapf(float(r["hd"]) + float(r["roda"]) * g, -PI, PI)
		r["turn"] = float(r["roda"])
		if i == me and float(r["giro"]) <= 0.0:
			hud.pop("PUNIÇÃO PAGA", Hud.TEAL)
	else:
		r["hd"] = wrapf(float(r["hd"]) + float(r["turn"]) * rate * grip * float(r["vira"]) * dt, -PI, PI)
	r["hike"] = want_hike
	# equilíbrio
	var w := -signf(a) if a != 0.0 else 1.0
	r["side"] = move_toward(float(r["side"]), w, dt * (2.1 if tipo == "bote" else 2.6))
	var bal := need(r) - want_hike * absf(float(r["side"]))
	var tgt := deg_to_rad(float(Q["heel"])) * bal * 1.9 + deg_to_rad(3.0)
	r["heel"] = lerpf(float(r["heel"]), tgt, 1.0 - exp(-dt * 2.6))
	var err := maxf(0.0, absf(float(r["heel"]) - deg_to_rad(3.0)) - deg_to_rad(4.0))
	var eff := 1.0 - 0.42 * clampf(err / deg_to_rad(24.0), 0.0, 1.0)
	if float(r["heel"]) > deg_to_rad(33.0) and i == me:
		r["over"] = float(r["over"]) + dt
		if float(r["over"]) > 1.6 * ease_k():
			r["motivos"] = str(r.get("motivos", "")) + "VIROU; "
			r["down"] = 4.2 if tipo == "bote" else (3.4 if tipo == "prancha" else 5.0)
			r["ika"] = false
			hud.pop("VIROU!", Hud.CORAL)
			Sfx.play("mergulho", 1.0)
			Sfx.aww(0.7)
			cam.shake = 0.5
			return
	else:
		r["over"] = maxf(0.0, float(r["over"]) - dt * 2.0)
	# velocidade: curva polar da classe, com a onda ajudando na descida
	var dirv := Vector2(sin(float(r["hd"])), cos(float(r["hd"])))
	var slope := (sea.h(p.x + dirv.x, p.y + dirv.y) - sea.h(p.x - dirv.x, p.y - dirv.y)) * 0.5
	var tv := _pano(i, r, deg, dt) * W * eff * float(r["k"]) * (1.0 + 0.035 * trim)
	var pump := false
	if i == me and not fin:
		pump = Ctl.held("b") and gun > 0.0 and float(r["E"]) > 0.02
		r["slack"] = move_toward(float(r["slack"]), 1.0 if Ctl.held("b") and gun <= 0.0 else 0.0, dt * 2.5)
	elif gun > 0.0:
		pump = float(r["bp"])
		r["slack"] = move_toward(float(r["slack"]), 0.0, dt * 2.0)
	else:
		r["slack"] = move_toward(float(r["slack"]), float(r["bs"]), dt * 3.0)
	tv *= _classe(i, r, W, deg, eff, slope, pump, dt)
	if pump:
		r["E"] = maxf(0.0, float(r["E"]) - dt * 0.12)
		r["pump"] = float(r["pump"]) + dt * 1.9
	else:
		r["E"] = minf(1.0, float(r["E"]) + dt * 0.035)
	if float(r["perf"]) > 0.0:
		r["perf"] = float(r["perf"]) - dt
		tv *= 1.10
	if float(r["giro"]) > 0.0:
		tv *= 0.40
	if fin:
		tv *= 0.45
	tv *= 1.0 - 0.96 * float(r["slack"])
	var tau := float(Q["tau"]) * (1.7 if tv < float(r["v"]) else 1.0) * (0.35 if float(r["slack"]) > 0.6 and gun < 0.0 else 1.0)      # vela aquartelada freia o barco
	r["v"] = maxf(0.0, lerpf(float(r["v"]), tv, 1.0 - exp(-dt / tau)) - slope * (1.9 if tipo == "bote" else 0.5) * dt * clampf(float(r["v"]), 0, 1))
	p += dirv * float(r["v"]) * dt
	# deriva para o lado de baixo no contravento
	var lee := Vector2(-sin(phi), -cos(phi))
	p += lee * dt * 0.10 * (1.0 - smoothstep(60.0, 120.0, deg)) * minf(float(r["v"]), 1.0)
	r["p"] = p
	if OS.has_environment("DBG") and gun > 0.0 and not fin:
		var q: Array = r.get("med", [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0])
		if signf(a) != float(r.get("sa", 0.0)):
			r["sa"] = signf(a)
			r["nb"] = int(r.get("nb", 0)) + 1
		for x: Array in [[0, dt], [1, eff * dt], [2, W * dt], [3, float(r["dirty"]) * dt], [4, float(r["v"]) / maxf(0.3, polar(deg) * W) * dt], [5, dt if bool(r["voa"]) else 0.0], [6, dt if pump else 0.0]]:
			q[x[0]] = float(q[x[0]]) + float(x[1])
		r["med"] = q


## Está numa perna contra o vento?
func sobe(r: Dictionary) -> bool:
	return int(r["leg"]) % 2 == 0


## Rendimento do pano nesta hora. No skiff, mistura as velas de contravento com o balão, que leva uns segundos para subir ou descer.
func _pano(i: int, r: Dictionary, deg: float, dt: float) -> float:
	if tipo != "skiff":
		return polar(deg)
	if i == me and Ctl.hit("x") and gun > 0.0 and float(r["done"]) < 0.0:
		r["ika"] = not bool(r["ika"])
		hud.pop("SOBE O BALÃO!" if r["ika"] else "ARRIA O BALÃO!", Hud.TEAL, Vector2(-1, -1), 0.8)
		Sfx.play("vento_passa", 0.8, 0.8)
		note("balão " + ("sobe" if r["ika"] else "desce"))
	var k := float(r["kite"])
	r["kite"] = move_toward(k, 1.0 if bool(r["ika"]) else 0.0, dt / (2.4 if bool(r["ika"]) else 1.8))
	k = float(r["kite"])
	return lerpf(polar(deg), polar(deg, "balao"), k) * (0.84 if k > 0.01 and k < 0.99 else 1.0)


## O que é próprio de cada classe: planeio e surfe no bote, voo no fólio da prancha. Devolve o multiplicador da velocidade.
func _classe(i: int, r: Dictionary, W: float, deg: float, eff: float, slope: float, pump: bool, dt: float) -> float:
	var v := float(r["v"])
	var eu := i == me and phase == "play"
	if tipo == "prancha":
		# o fólio só tira a prancha da água com velocidade; na calmaria, na curva fechada ou no vento sujo ela cai
		if not bool(r["voa"]):
			if v > (3.7 if pump else 4.3) and absf(float(r["turn"])) < 0.75:
				r["voa"] = true
				if eu and gun > 0.0:
					hud.pop("VOANDO", Hud.TEAL, Vector2(-1, -1), 0.7)
		elif v < 3.2 or eff < 0.62:
			r["voa"] = false
			if eu and gun > 0.0 and float(r["done"]) < 0.0:
				hud.pop("CAIU DO FÓLIO: bombeie {b}".replace("{b}", Ctl.label("b")), Hud.CORAL, Vector2(-1, -1), 0.9)
				Sfx.play("mergulho", 0.4, 1.3)
		return (1.0 if bool(r["voa"]) else 0.78) * (1.13 if pump else 1.0)
	# casco: com vento por trás, barco plano e uma onda para descer, ele sobe e plana
	var pode := deg > 82.0 and eff > 0.88 and absf(float(r["turn"])) < 0.6 and W > float(Q["W"]) * 0.88 and v > W * 0.42
	var antes := float(r["plana"])
	if pode and (slope < -0.035 or W > float(Q["W"]) * 1.18 or antes > 0.35):
		r["plana"] = minf(1.0, antes + dt * (1.5 if slope < 0.0 and pump else 0.7))
	else:
		r["plana"] = maxf(0.0, antes - dt * (0.9 if pode else 1.8))
	if eu and antes < 0.6 and float(r["plana"]) >= 0.6 and gun - float(r.get("plt", -9.0)) > 8.0:
		r["plt"] = gun
		hud.pop("PLANANDO", Hud.TEAL, Vector2(-1, -1), 0.7)
	var m := 1.0 + (0.17 if tipo == "bote" else 0.10) * float(r["plana"])
	if pump:
		# regra 42: bombear só vale para pegar onda. O juiz do bote de apoio está olhando
		m *= 1.12 if deg > 85.0 and slope < 0.02 else 1.05
		var j0 := float(r["juiz"])
		r["juiz"] = j0 + dt * (0.34 if deg > 85.0 else 0.50)
		if eu and j0 < 0.6 and float(r["juiz"]) >= 0.6:
			hud.pop("JUIZ DE OLHO: pare de bombear", Hud.GOLD, Vector2(-1, -1), 0.9)
		if float(r["juiz"]) >= 1.0:
			r["juiz"] = 0.2
			_pune(i, "bombeou demais (regra 42)")
	else:
		r["juiz"] = maxf(0.0, float(r["juiz"]) - dt * 0.14)
	return m


## Deve uma volta. O jogador escolhe a hora, dentro de alguns segundos; o rival paga logo.
func _pune(i: int, motivo: String) -> void:
	var r: Dictionary = run[i]
	if float(r["deve"]) > 0.0 or float(r["giro"]) > 0.0 or float(r["done"]) > 0.0 or gun < 0.0:
		return
	r["deve"] = 9.0 if i == me else rng.randf_range(0.8, 2.6)
	r["motivos"] = str(r.get("motivos", "")) + motivo.left(14) + "; "
	if i == me:
		hud.pop("PUNIÇÃO: " + motivo, Hud.CORAL, Vector2(-1, -1), 0.8)
		Sfx.play("apito", 0.8)
		note("punição: " + motivo)


## Cambada e jaibe automáticos do jogador, com o anel do tempo certo.
func _me_tack(r: Dictionary, a: float, deg: float, dt: float) -> void:
	if float(r["auto"]) > 0.0:
		r["roll"] = float(r["roll"]) + dt
		var cross := deg if float(r["jaibe"]) < 0.5 else 180.0 - deg
		if Ctl.hit("a") and float(r["roll"]) > 0.15 and float(r["rolled"]) < 0.5:
			r["rolled"] = 1.0
			if cross < 16.0 * ease_k():
				r["perf"] = 2.4 + 1.2 * clampf(dom(me, "cambada"), 0.0, 1.0)
				r["v"] = float(r["v"]) * 1.0 + 0.5
				hud.pop("VIRADA PERFEITA", Hud.GOLD)
				cheer(0.45)
			else:
				hud.pop("CEDO" if signf(a) == float(r["from"]) else "TARDE", Hud.WHITE, Vector2(-1, -1), 0.8)
	elif Ctl.hit("a") and gun > -ESPERA + 3.0 and float(r["giro"]) <= 0.0:
		_turn_over(r, a, deg)
		r["roll"] = 0.0
		r["rolled"] = 0.0
		Sfx.play("vento_passa", 0.7)


func _turn_over(r: Dictionary, a: float, deg: float) -> void:
	var s := signf(a) if a != 0.0 else 1.0
	r["from"] = s
	r["jaibe"] = 1.0 if deg > 92.0 else 0.0
	var t := clampf(deg, float(Q["up"]), 90.0) if deg <= 92.0 else clampf(deg, 95.0, float(Q["down"]))
	r["to"] = -s * deg_to_rad(t)
	r["dirt"] = -s if deg <= 92.0 else s
	r["auto"] = 4.5


## Rival: sente a rodada do vento, escolhe o bordo, calcula a layline e desvia. Devolve o leme.
func _brain(i: int, r: Dictionary, p: Vector2, phi: float, a: float, deg: float, dt: float) -> float:
	r["tt"] = float(r["tt"]) + dt
	var leg := int(r["leg"])
	var hd := float(r["hd"])
	if float(r["done"]) > 0.0:
		return clampf(wrapf(PI * 0.86 - hd, -PI, PI), -0.5, 0.5)
	var lin := _linha(p.x)
	if gun < 0.0:
		# antes do tiro: segura o barco para cruzar a linha em cima da hora
		var left := -gun + float(r["late"])
		var vz := maxf(0.4, polar(float(Q["up"])) * float(r["W"]) * cos(deg_to_rad(float(Q["up"]))) * (0.78 if tipo == "prancha" else 1.0))
		var falta := lin - p.y - (0.8 if tipo != "prancha" else 1.6) - float(r["v"]) * 0.35
		r["bs"] = 1.0 if falta / vz + float(Q["tau"]) * 0.45 * (1.0 - clampf(float(r["v"]) / (vz * 1.4), 0.0, 1.0)) < left or falta < 0.0 and gun < -0.25 else 0.0
		if p.x > 34.0:
			r["tk"] = -1.0
	elif bool(r["escapou"]) or not bool(r["largou"]) and p.y > lin + 0.6:
		return clampf(wrapf(PI - hd, -PI, PI) * 2.0, -1.15, 1.15)      # escapou: volta para trás da linha
	var up_leg := leg % 2 == 0
	var pb := float(Q.get("pb", 0.0))
	var tgt := Vector2(clampf(float(r["aim"]), -6.0, 6.0), D + 1.5)
	if not up_leg:
		tgt = Vector2(float(r["aim"]), -8.0) if leg == pernas - 1 else Vector2(clampf(float(r["aim"]), -7.0, 7.0), pb - 3.0)
	# passou por fora do portão: dá a volta e entra de novo
	var fora := absf(p.x) > GATE - 0.3
	if up_leg and p.y > D - (2.0 if fora else -0.3) or not up_leg and leg < pernas - 1 and p.y < pb + (2.0 if fora else -0.3):
		r["refaz"] = true
	if bool(r.get("refaz", false)):
		tgt.y = D - 13.0 if up_leg else pb + 13.0
		if up_leg and p.y < D - 6.0 or not up_leg and p.y > pb + 6.0:
			r["refaz"] = false
	var br := atan2(tgt.x - p.x, tgt.y - p.y)
	var tk := float(r["tk"])
	var go := br
	var up := deg_to_rad(float(Q["up"]) + (0.0 if i % 2 else 1.5))
	var dn := PI - deg_to_rad(float(Q["down"]))
	var b := wrapf(br - phi, -PI, PI)
	if absf(b) < up:
		var lay := tk * b < -up + deg_to_rad(3.0)
		# cada um lê a rondada com a sua experiência e puxa mais para o lado bom da raia
		var header := tk * phi > deg_to_rad(lerpf(9.0, 4.5, float(r["ler"]))) and float(r["tt"]) > 10.0 + 8.0 * (1.0 - float(r["ler"])) and tgt.y - p.y > 40.0
		var lim := (52.0 if tipo == "bote" else (95.0 if tipo == "prancha" else 58.0)) * (1.0 + 0.45 * float(r["tat"]) * signf(bom + tende * 6.0) * tk)
		var out := tk * p.x > lim
		if (lay or header or out) and float(r["tt"]) > 3.0 and gun > 2.0 and _livre(i, p, phi - tk * up, float(r["v"]) * 0.8):
			tk = -tk
			r["tt"] = 0.0
		go = phi + tk * up
	elif PI - absf(b) < dn:
		var c := wrapf(b - PI, -PI, PI)
		if (tk * c < -dn + deg_to_rad(3.0) and float(r["tt"]) > 3.0 or float(r["tt"]) > (16.0 + i % 4) and tgt.distance_to(p) > 60.0) and _livre(i, p, phi + PI - tk * dn, float(r["v"])):
			tk = -tk
			r["tt"] = 0.0
		go = phi + PI + tk * dn
	r["tk"] = tk
	if tipo == "skiff" and i != me:
		r["ika"] = _quer_balao(r, p, absf(rad_to_deg(wrapf(go - phi, -PI, PI))))
	r["quer"] = rad_to_deg(wrapf(go - phi, -PI, PI))
	if tipo == "prancha":
		r["bp"] = float(r["E"]) > 0.75 or bool(r["bp"]) and float(r["E"]) > 0.15 or not bool(r["voa"]) and float(r["E"]) > 0.05
	else:
		r["bp"] = not up_leg and float(r["E"]) > 0.2 and float(r["juiz"]) < (0.15 if not bool(r["bp"]) else 0.52 + 0.2 * float(r["tat"]))
	# regra: quem não tem a preferência desvia; quem tem só desvia para não bater
	var rr := float(Q["r"])
	var vi := Vector2(sin(hd), cos(hd)) * float(r["v"])
	for j in run.size():
		if j == i:
			continue
		var o: Dictionary = run[j]
		var d: Vector2 = (o["p"] as Vector2) - p
		var L := d.length()
		if L > rr * 8.0:
			continue
		var dr := Vector2(sin(float(o["hd"])), cos(float(o["hd"])))
		var vr := dr * float(o["v"]) - vi
		var fecha := clampf(-vr.dot(d) / maxf(vr.length_squared(), 0.05), 0.0, 6.0)
		var passa := (d + vr * fecha).length()                # a que distância os dois se cruzam
		# quem já começou a desviar segue desviando até o outro passar
		var foge := int(r["foge"]) == j
		if fecha >= 5.5 or (passa > rr * (3.3 if foge else 2.1) * float(r["cede"]) or fecha <= 0.0) and L > rr * 1.5:
			if foge:
				r["foge"] = -1
			continue
		var rel := wrapf(atan2(d.x, d.y) - hd, -PI, PI)
		var give := _cede(i, j) != ""
		if give and signf(a) != signf(float(o["a"])):
			# bordos opostos: arriba e passa por trás da popa do outro
			var q: Vector2 = d + dr * float(o["v"]) * fecha - dr * rr * 2.6
			go = lerp_angle(go, atan2(q.x, q.y), 0.9)
			r["foge"] = j
		elif give or L < rr * 1.5 and absf(rel) < 1.5:
			go += -signf(rel if rel != 0.0 else 1.0) * (0.8 if give else 0.35) * clampf(1.35 - L / (rr * 5.0), 0.2, 1.0) * float(r["cede"])
	# boia no caminho: contorna com folga
	for y: float in ([D, pb] if pernas > 2 else [D]):
		for sg: float in [-1.0, 1.0]:
			var d := Vector2(sg * GATE, y) - p
			var L := d.length()
			var rel := wrapf(atan2(d.x, d.y) - hd, -PI, PI)
			if L < 13.0 and absf(rel) < 1.3 and absf(sin(rel)) * L < 2.4:
				# chegando ao portão, folga para o lado de dentro; depois dele, para o lado em que já está passando
				var entra := up_leg and y == D and p.y < D or not up_leg and y == pb and p.y > pb
				go += (-sg * (1.0 if y > p.y else -1.0) if entra else -signf(rel)) * 0.8 * (1.0 - L / 17.0)
	var e := wrapf(go - hd, -PI, PI)
	# para trocar de bordo no contravento passa sempre pela proa, na descida pela popa
	var ga := wrapf(go - phi, -PI, PI)
	var fim := a + e
	if deg > 100.0 and absf(ga) > 1.6 and absf(fim) < PI and signf(fim) != signf(a):
		e += signf(a) * TAU
	elif deg < 100.0 and absf(ga) < 1.6 and absf(fim) > PI:
		e -= signf(e) * TAU
	return clampf(e * 3.0, -1.15, 1.15)


## Por que o barco i tem de dar passagem ao j ("" = não tem). Regras 10 a 13, 18 e 21 da vela.
func _cede(i: int, j: int) -> String:
	var r: Dictionary = run[i]
	var o: Dictionary = run[j]
	if float(r["giro"]) > 0.0:
		return "quem paga punição sai do caminho"
	if float(o["giro"]) > 0.0:
		return ""
	if bool(r["escapou"]) != bool(o["escapou"]) and gun > 0.0:
		return "quem volta para a linha dá passagem" if bool(r["escapou"]) else ""
	# regra 13: passou a proa pelo vento, sai da frente até firmar no novo bordo
	var limite := deg_to_rad(float(Q["up"]) - 12.0)
	var vira_r := absf(float(r["a"])) < limite and float(r["v"]) > 0.8
	var vira_o := absf(float(o["a"])) < limite and float(o["v"]) > 0.8
	if vira_r != vira_o:
		return "quem vira de bordo dá passagem" if vira_r else ""
	var d: Vector2 = (r["p"] as Vector2) - (o["p"] as Vector2)
	var mesmo := signf(float(r["a"])) == signf(float(o["a"]))
	var comp := float(Q["r"]) * 1.7                  # um barco de comprimento
	var pr := Vector2(sin(float(o["hd"])), cos(float(o["hd"])))
	var frente := d.dot(pr)
	# espaço na boia: vale a três barcos dela, lado a lado, menos em bordos opostos no contravento
	if int(r["leg"]) == int(o["leg"]) and (mesmo or not sobe(r)) and absf(frente) < comp:
		var y := D if sobe(r) else (float(Q.get("pb", -99.0)) if int(r["leg"]) < pernas - 1 else -99.0)
		var bx := GATE * signf((r["p"] as Vector2).x)
		var dr := (r["p"] as Vector2).distance_to(Vector2(bx, y))
		var dj := (o["p"] as Vector2).distance_to(Vector2(bx, y))
		if minf(dr, dj) < comp * 3.0 and absf(dr - dj) > 0.4:
			return "espaço na boia é de quem está por dentro" if dr > dj else ""
	if not mesmo:
		return "bombordo dá passagem a boreste" if float(r["a"]) < 0.0 else ""
	if frente < -comp:
		return "quem vem atrás dá passagem"
	if frente > comp:
		return ""
	var phi := wind_from(o["p"])
	return "barlavento dá passagem a sotavento" if d.dot(Vector2(sin(phi), cos(phi))) > 0.0 else ""


## Balão em cima na descida, com espaço para arriar antes do portão de baixo.
func _quer_balao(r: Dictionary, p: Vector2, rumo: float) -> bool:
	if sobe(r) or bool(r.get("refaz", false)) or rumo < 105.0:
		return false
	return int(r["leg"]) == pernas - 1 or p.y > float(Q["pb"]) + 11.0 + 6.0 * float(r["cede"])


## Antes de virar: o novo rumo cruza de perto com alguém nos próximos segundos?
func _livre(i: int, p: Vector2, rumo: float, v: float) -> bool:
	var vi := Vector2(sin(rumo), cos(rumo)) * v
	for j in run.size():
		if j == i:
			continue
		var o: Dictionary = run[j]
		var d: Vector2 = (o["p"] as Vector2) - p
		if d.length() > float(Q["r"]) * 8.0:
			continue
		var vr := Vector2(sin(float(o["hd"])), cos(float(o["hd"]))) * float(o["v"]) - vi
		var u := clampf(-vr.dot(d) / maxf(vr.length_squared(), 0.05), 0.0, 5.0)
		if (d + vr * u).length() < float(Q["r"]) * 1.7:
			return false
	return true


func _meet(dt: float) -> void:
	var rr := float(Q["r"])
	aviso = ""
	for i in run.size():
		var r: Dictionary = run[i]
		r["briga"] = maxf(0.0, float(r["briga"]) - dt)
		var phi := wind_from(r["p"])
		var up := Vector2(sin(phi), cos(phi))
		var cone := float(Q.get("sombra", 26.0))
		var dirt := 0.0
		for j in run.size():
			if i == j:
				continue
			var o: Dictionary = run[j]
			var d: Vector2 = (o["p"] as Vector2) - (r["p"] as Vector2)
			var L := d.length()
			# sombra: o pano de quem está a barlavento deixa um cone de vento fraco e torcido atrás dele
			var along := d.dot(up)
			if along > 0.6 and along < cone and absf(d.dot(Vector2(up.y, -up.x))) < 1.5 + along * 0.15:
				dirt = maxf(dirt, 0.30 * (1.0 - along / (cone + 2.0)))
			if i == me and L < rr * 6.0 and gun > 0.0 and float(r["done"]) < 0.0 and float(o["done"]) < 0.0:
				_olha(r, o, d, L, i, j)
			if j > i and L < rr and L > 0.01:
				var push := d / L * (rr - L) * 0.5
				r["p"] = (r["p"] as Vector2) - push
				o["p"] = (o["p"] as Vector2) + push
				var vr := Vector2(sin(float(o["hd"])), cos(float(o["hd"]))) * float(o["v"]) - Vector2(sin(float(r["hd"])), cos(float(r["hd"]))) * float(r["v"])
				if gun > 0.0 and L < rr * 0.86 and -vr.dot(d) / L > 0.7:
					_touch(i, j)
		r["dirty"] = lerpf(float(r["dirty"]), dirt, 1.0 - exp(-dt * 5.0))
		# tocar a boia do portão também custa uma volta
		if gun > 0.0 and float(r["briga"]) <= 0.0 and absf(absf((r["p"] as Vector2).x) - GATE) < 0.75:
			for y: float in ([D, float(Q["pb"])] if pernas > 2 else [D]):
				if absf((r["p"] as Vector2).y - y) < 0.9:
					r["briga"] = 4.0
					_pune(i, "tocou a boia (regra 31)")


## Aviso para o jogador: quem tem a preferência no encontro que vem aí.
func _olha(r: Dictionary, o: Dictionary, d: Vector2, L: float, i: int, j: int) -> void:
	var vr := Vector2(sin(float(r["hd"])), cos(float(r["hd"]))) * float(r["v"])
	var vo := Vector2(sin(float(o["hd"])), cos(float(o["hd"]))) * float(o["v"])
	var rel := vo - vr
	var fecha := -rel.dot(d) / maxf(rel.length_squared(), 0.05)
	if fecha < 0.0 or fecha > 4.5 or (d + rel * fecha).length() > float(Q["r"]) * 1.5 and L > float(Q["r"]) * 1.6:
		return
	var m := _cede(i, j)
	if m != "":
		aviso = "DÊ PASSAGEM: " + m
		aviso_c = Hud.CORAL
	elif aviso == "" and _cede(j, i) != "":
		aviso = "PREFERÊNCIA SUA: mantenha o rumo"
		aviso_c = Hud.TEAL


func _touch(i: int, j: int) -> void:
	var r: Dictionary = run[i]
	var o: Dictionary = run[j]
	if float(r["briga"]) > 0.0 or float(o["briga"]) > 0.0 or float(r["done"]) > 0.0 or float(o["done"]) > 0.0 or float(r["down"]) > 0.0 or float(o["down"]) > 0.0:
		return
	r["briga"] = 4.0
	o["briga"] = 4.0
	r["v"] = float(r["v"]) * 0.8
	o["v"] = float(o["v"]) * 0.8
	if i == me or j == me:
		cam.shake = 0.3
		Sfx.play("skate_bate", 0.7, 0.6)
	var m := _cede(i, j)
	var culpado := i
	if m == "":
		m = _cede(j, i)
		culpado = j
	if m == "":
		return
	if OS.has_environment("RASTRO"):
		print("TOQUE %.1f %s culpado %s a %.0f/%.0f perna %d/%d p %s v %.1f/%.1f" % [gun, m, people[culpado]["pais"], rad_to_deg(float(r["a"])), rad_to_deg(float(o["a"])), r["leg"], o["leg"], str(r["p"]), r["v"], o["v"]])
	_pune(culpado, m)
	if (i == me or j == me) and culpado != me:
		hud.pop("Preferência sua: %s punido" % str(people[culpado]["pais"]), Hud.TEAL, Vector2(-1, -1), 0.8)


# ------------------------------------------------------------------ prova

func _intro_cam(u: float) -> void:
	var p: Vector2 = run[me]["p"] if not run.is_empty() else Vector2.ZERO
	cam.to(Vector3(p.x + lerpf(26, 8, u), lerpf(9, 2.4, u), p.y + lerpf(-16, 6.5, u)), Vector3(p.x, 1.6, p.y), 44, 2.5)


func _play() -> void:
	gun = -ESPERA
	hud.say("LARGADA EM LINHA", "Cruze entre a boia laranja e a lancha só depois do sinal", Hud.GOLD, 2.6)


func _tick(dt: float) -> void:
	var was := gun
	gun += dt
	for g in sea.gusts.size():
		var q := sea.gusts[g]
		q.y -= dt * W0 * 0.62
		if q.y < -70.0:
			q = _new_gust(D + 70.0)
		sea.gusts[g] = q
	if was < 0.0:
		for s: int in [5, 4, 3, 2, 1]:
			if was < -s and gun >= -s:
				Sfx.play("bipe")
		if gun >= 0.0:
			Sfx.play("buzina", 0.8)
			hud.say("JÁ!", "", Hud.GOLD, 0.8)
			for i in run.size():
				var q: Vector2 = run[i]["p"]
				if q.y > _linha(q.x) + 0.2:
					run[i]["escapou"] = true
					if i == me:
						early = true
						hud.pop("ESCAPOU: volte para trás da linha", Hud.CORAL, Vector2(-1, -1), 0.7)
						Sfx.play("apito", 0.8)
						note("escapou")
	for i in run.size():
		var r: Dictionary = run[i]
		var p0: Vector2 = r["p"]
		_move(i, dt)
		_legs(i, r, p0)
	_meet(dt)
	var me_p: Vector2 = run[me]["p"]
	sea.step(dt, Vector3(me_p.x, 0, me_p.y))
	for i in run.size():
		_place(i, dt)
	for q: Array in buoys:
		# [nó, x, z, quanto afunda, quanto acompanha a inclinação da onda]
		(q[0] as Node3D).position = Vector3(float(q[1]), sea.h(float(q[1]), float(q[2])) - float(q[3]), float(q[2]))
		var nn := sea.normal(float(q[1]), float(q[2]), 1.2 if float(q[4]) > 0.5 else 3.5)
		(q[0] as Node3D).rotation.x = nn.z * float(q[4])
		(q[0] as Node3D).rotation.z = -nn.x * float(q[4])
	var m: Dictionary = run[me]
	var pl := _order_idx().find(me) + 1
	if gun > 12.0 and pl < last_place and pl <= 3 and float(m["done"]) < 0.0:
		cheer(0.55)
	last_place = pl
	var W := float(m["W"]) / float(Q["W"])
	Sfx.loop("vento", clampf(0.10 + 0.32 * (W - 0.6), 0.05, 0.4), 0.8 + 0.3 * W)
	Sfx.loop("corredeira", 0.05 + 0.03 * float(m["v"]), 0.8 + 0.04 * float(m["v"]))
	if OS.has_environment("RASTRO") and int(gun) != int(was):
		var tx := "RASTRO %3d " % int(gun)
		for i in run.size():
			var q: Vector2 = run[i]["p"]
			tx += "%s%d(%d,%d %d° %.1f) " % ["*" if i == me else "", int(run[i]["leg"]), int(q.x), int(q.y), int(rad_to_deg(float(run[i]["a"]))), run[i]["v"]]
		print(tx)
	hype_base = 0.2 + (0.5 * smoothstep(D * 0.6, 0.0, me_p.y) if int(m["leg"]) == pernas - 1 else 0.0)
	if float(m["done"]) > 0.0 and gun > float(m["done"]) + 4.0 or gun > 330.0:
		Sfx.stop_loops()
		if OS.has_environment("DBG"):
			print("PLACAR %s vento %.1f linha %.0f tende %.0f bom %.1f" % [ev["id"], W0, rad_to_deg(vicio), rad_to_deg(tende), bom])
			for i in run.size():
				print("PLACAR   %s%s forca %.2f k %.3f fez %.1f perna %d voltas %d %s" % [people[i]["pais"], " (eu)" if i == me else "", power(i), run[i]["k"], run[i]["done"], run[i]["leg"], run[i]["voltas"], str(run[i].get("motivos", "")) + " larga %.1f topo %.1f bordos %d x0 %d | " % [run[i].get("t_larga", -1.0), run[i].get("t_topo", -1.0), run[i].get("nb", 0), 0] + str((run[i].get("med", []) as Array).map(func(x: float) -> String: return "%.2f" % (x / maxf(1.0, float(run[i]["med"][0])))))])
		finish(_rows(true), 1.2)
	_cams(dt)


func _legs(i: int, r: Dictionary, p0: Vector2) -> void:
	var p: Vector2 = r["p"]
	if float(r["done"]) > 0.0 or gun < 0.0:
		return
	if not bool(r["largou"]):
		var l0 := _linha(p0.x)
		var l1 := _linha(p.x)
		if bool(r["escapou"]) and p.y < l1 - 0.2:
			r["escapou"] = false
			if i == me:
				hud.pop("LIVRE: pode largar", Hud.TEAL)
		if p0.y <= l0 and p.y > l1:
			if absf(p.x) < LINE + 4.0:
				r["largou"] = true
				r["t_larga"] = gun
				if i == me and gun < 2.0:
					hud.pop("GRANDE LARGADA  +%s s" % Sport.num(gun, 1), Hud.GOLD, Vector2(-1, -1), 0.9)
					cheer(0.5)
			elif i == me:
				hud.pop("A largada é entre a boia laranja e a lancha", Hud.CORAL)
		if p0.y < D and p.y >= D and i == me:
			hud.pop("Você não largou: volte à linha", Hud.CORAL)
		return
	var leg := int(r["leg"])
	if leg % 2 == 0 and p0.y < D and p.y >= D:
		if absf(p.x) < GATE + (3.0 if i != me else 0.0):
			r["leg"] = leg + 1
			r["t_topo"] = gun
			r["tt"] = 0.0
			r["tk"] = 1.0 if i % 2 else -1.0
			r["aim"] = clampf(-float(r["aim"]) * 1.6, -20.0, 20.0)
			if i == me:
				var pl := _order_idx().find(me) + 1
				hud.say("PORTÃO DE CIMA", "Passou em %dº. %s" % [pl, "Agora com o vento a favor até a chegada" if leg + 1 == pernas - 1 else "Desça até o portão rosa"], Hud.GOLD if pl <= 3 else Hud.WHITE, 2.4)
				Sfx.play("sino", 0.7)
				cheer(0.6)
		elif i == me:
			hud.pop("Passe ENTRE as boias amarelas", Hud.CORAL)
	elif leg % 2 == 1 and leg < pernas - 1 and p0.y > float(Q["pb"]) and p.y <= float(Q["pb"]):
		if absf(p.x) < GATE + (3.0 if i != me else 0.0):
			r["leg"] = leg + 1
			r["tt"] = 0.0
			r["tk"] = 1.0 if (i + leg) % 2 else -1.0
			r["aim"] = rng.randf_range(-7.0, 7.0)
			if i == me:
				var pl := _order_idx().find(me) + 1
				hud.say("PORTÃO DE BAIXO", "Passou em %dº. Mais uma subida" % pl, Hud.GOLD if pl <= 3 else Hud.WHITE, 2.2)
				Sfx.play("sino", 0.7)
		elif i == me:
			hud.pop("Passe ENTRE as boias rosa", Hud.CORAL)
	elif leg == pernas - 1 and p0.y > _linha(p0.x) and p.y <= _linha(p.x):
		if absf(p.x) < LINE + 2.0:
			r["done"] = gun
			var pos := 0
			for q: Dictionary in run:
				if float(q["done"]) > 0.0:
					pos += 1
			r["fim_t"] = 0.0
			r["nota"] = 1.0 if pos == 1 else (0.5 if pos <= 3 else -0.4)
			note("chega %d" % pos)
			if pos == 1:
				cheer(1.0)
				Sfx.play("buzina", 0.6)
			if i == me:
				hud.say("%dº LUGAR" % pos, Sport.fmt_time(gun * float(Q["K"]), 0), Hud.GOLD if pos <= 3 else Hud.WHITE, 2.6)
		elif i == me:
			hud.pop("A chegada fica entre a boia laranja e a lancha", Hud.CORAL)


## Com o resultado no ar os barcos continuam velejando e o mar continua vivo.
func _after(dt: float) -> void:
	super._after(dt)
	if not draw_anim:
		return
	gun += dt
	for i in run.size():
		_move(i, dt)
	var me_p: Vector2 = run[me]["p"]
	sea.step(dt, Vector3(me_p.x, 0, me_p.y))
	for i in run.size():
		_place(i, dt)
	_cams(dt)


func _prog(r: Dictionary) -> float:
	var y: float = (r["p"] as Vector2).y
	var leg := int(r["leg"])
	var pb := float(Q.get("pb", 0.0))
	var antes := 0.0 if leg == 0 else D + (leg - 1) * (D - pb)
	if not bool(r["largou"]) and gun > 0.0 and bool(r["escapou"]):
		return minf(0.0, y) - 1.0
	return antes + ((y - (pb if leg > 0 else 0.0)) if leg % 2 == 0 else D - y)


## Metros da regata inteira, na conta de `_prog`.
func _todo() -> float:
	return D + (pernas - 1) * (D - float(Q.get("pb", 0.0))) + float(Q.get("pb", 0.0))


func _order_idx() -> Array:
	var o: Array = range(run.size())
	o.sort_custom(func(a: int, b: int) -> bool:
		var da := float(run[a]["done"])
		var db := float(run[b]["done"])
		if da > 0.0 or db > 0.0:
			return da > 0.0 and (db < 0.0 or da < db)
		return _prog(run[a]) > _prog(run[b]))
	return o


# ------------------------------------------------------------------ corpo e barco

func _place(i: int, dt: float) -> void:
	var r: Dictionary = run[i]
	if not draw_anim:
		return
	var p: Vector2 = r["p"]
	var n: Node3D = r["n"]
	var side := float(r["side"])
	var hd := float(r["hd"])
	var v := float(r["v"])
	var foil := (0.55 + 0.45 * smoothstep(4.6, 7.4, v)) * float(bool(r["voa"])) if tipo == "prancha" else 0.0
	r["fly"] = lerpf(float(r.get("fly", 0.0)), foil, 1.0 - exp(-dt * 2.2))
	foil = float(r["fly"])
	var y := sea.h(p.x, p.y)
	var nn := sea.normal(p.x, p.y, 1.6 if tipo != "prancha" else 1.0)
	var up := nn.slerp(Vector3.UP, 0.35 + 0.6 * foil)
	var f := Vector3(sin(hd), 0, cos(hd))
	f = (f - up * f.dot(up)).normalized()
	var B := Basis(up.cross(f), up, f)
	var heel := float(r["heel"]) * side
	if tipo == "prancha":
		heel = -absf(float(r["hike"])) * 0.16 * side * foil + float(r["heel"]) * 0.35 * side
	var trim := -0.02 - (0.035 * smoothstep(2.5, 5.0, v) + 0.035 * float(r["plana"])) * (1.0 - foil)
	n.transform = Transform3D(B * Basis(Vector3.RIGHT, trim) * Basis(Vector3.BACK, heel), Vector3(p.x, y - (0.12 if tipo != "prancha" else 0.05) + 0.62 * foil + 0.05 * foil * sin(gun * 1.7 + i), p.y))
	# espuma
	var d := Vector3(sin(hd), 0, cos(hd))
	var q := Vector3(p.x, 0, p.y)
	if v > 0.8 and dt > 0.0:
		if tipo != "prancha":
			var k := clampf(v / 4.5, 0.2, 1.0)
			sea.foam(q - d * 2.2, 0.55, 0.55 * k + 0.2)
			var sx := Vector3(d.z, 0, -d.x)
			if float(r["plana"]) > 0.4:
				sea.foam(q - d * 3.0, 0.9, 0.7 * float(r["plana"]))
				sea.foam(q + d * 0.2 + sx * 1.1, 0.42, 0.8 * float(r["plana"]))
				sea.foam(q + d * 0.2 - sx * 1.1, 0.42, 0.8 * float(r["plana"]))
			if v > 2.0:
				sea.foam(q + d * 0.9 + sx * 0.75, 0.34, 0.75 * k)
				sea.foam(q + d * 0.9 - sx * 0.75, 0.34, 0.75 * k)
		else:
			sea.foam(q - d * 1.0, lerpf(0.55, 0.42, foil), 0.7)
	# vela: abre conforme o ângulo do vento
	var a := float(r["a"])
	var deg := absf(rad_to_deg(a))
	var rig: Node3D = r["rig"]
	var luff := maxf(1.0 - smoothstep(16.0, 34.0, deg), float(r["slack"]) * 0.8)
	var open := lerpf(9.0, 82.0 if tipo == "bote" else (46.0 if tipo == "skiff" else 52.0), smoothstep(38.0, 175.0, deg))
	open = lerpf(open, minf(deg, 80.0), float(r["slack"])) + (4.0 * sin(float(r["pump"]) * TAU) if float(r["pump"]) > 0.0 and Ctl.held("b") and i == me else 0.0)
	if float(r["down"]) > 0.0:
		luff = 0.6
	var by := -side * deg_to_rad(open)       # retranca para o lado de baixo
	var rake := 0.0
	var tilt := 0.0
	if tipo == "prancha":
		tilt = side * (0.10 + 0.24 * float(r["hike"]))
		rake = -0.10 * foil
	rig.rotation = Vector3.ZERO
	rig.basis = Basis(Vector3.BACK, -tilt) * Basis(Vector3.RIGHT, rake) * Basis(Vector3.UP, -by)
	var m: ShaderMaterial = r["mat"]
	m.set_shader_parameter("barriga", -side * (0.34 if tipo != "prancha" else 0.24) * clampf(float(r["W"]) / float(Q["W"]), 0.6, 1.3))
	m.set_shader_parameter("bate", clampf(luff, 0.0, 1.0))
	if tipo == "skiff":
		var k := float(r["kite"])
		for w in 2:
			var pano: MeshInstance3D = r["velas"][w][0]
			var mp: ShaderMaterial = r["velas"][w][1]
			var eixo: Vector3 = r["velas"][w][2]
			var abre := (minf(open, 34.0) + 5.0) if w == 0 else lerpf(30.0, 52.0, smoothstep(110.0, 160.0, deg))
			pano.basis = Basis(eixo, side * deg_to_rad(abre))
			mp.set_shader_parameter("bate", clampf(luff + (0.0 if w == 0 else 1.2 * (1.0 - k) + 1.0 - smoothstep(70.0, 100.0, deg)), 0.0, 1.0))
			mp.set_shader_parameter("barriga", -side * (0.22 if w == 0 else 1.7 * k))
			if w == 1:
				pano.visible = k > 0.03 and not bool(r.get("some", false))
				pano.scale = Vector3(1, maxf(0.05, smoothstep(0.0, 1.0, k)), lerpf(0.35, 1.0, k))
		_dupla(i, r, side)
		return
	_body(i, r, rig, side)


func _body(i: int, r: Dictionary, rig: Node3D, side: float) -> void:
	var a := ath[i]
	var k := a.hip_h / 0.95
	var hk := float(r["hike"]) * absf(side)
	var cross := 1.0 - absf(side)
	if tipo == "bote":
		var yaw := -side * PI * 0.5
		a.transform = Transform3D(Basis(Vector3.UP, yaw), Vector3(side * lerpf(0.10, 0.56, absf(side)), 0.30, -0.62))
		var s := signf(side) if side != 0.0 else 1.0
		var out := lerpf(0.0, 0.42, hk)
		var lean := lerpf(6.0, 74.0, hk) * (1.0 - cross)
		# mão da vela na frente do peito, mão do leme na cana (popa = X local -side)
		var ch := Vector3(0, 0.12 + 0.50 * k * cos(deg_to_rad(lean)), -out - 0.50 * k * sin(deg_to_rad(lean)))
		var till := Vector3(-s * 0.34, 0.26 + 0.05 * hk, 0.10 - out * 0.6)
		var sheet := ch + Vector3(s * 0.10, 0.02 + 0.03 * sin(gun * 5.0), 0.34)
		var g := {"hip": Vector3(0, 0.12 + 0.16 * cross, -out), "rot": Vector3(-lean + 30.0 * cross, 0, 0), "spine": Vector3(lerpf(4, 16, hk) + 24.0 * cross, 0, 0), "head": Vector3(lerpf(0, 26, hk), -s * 34.0 * (1.0 - cross), 0),
			"fl": Vector3(0.10, -0.08, 0.46 * k), "fr": Vector3(-0.10, -0.08, 0.46 * k), "flf": Vector3(0, 0.55, 0.8), "frf": Vector3(0, 0.55, 0.8), "flp": Vector3(0.15, 1, 0.2), "frp": Vector3(-0.15, 1, 0.2),
			"hlp": Vector3(0.7, -0.6, -0.3), "hrp": Vector3(-0.7, -0.6, -0.3), "hlf": Vector3(0, 0.2, 1), "hrf": Vector3(0, 0.2, 1), "hln": Vector3(0, -1, 0.2), "hrn": Vector3(0, -1, 0.2)}
		g["hl"] = sheet if s > 0.0 else till
		g["hr"] = till if s > 0.0 else sheet
		if float(r["down"]) > 0.0:
			g["hip"] = Vector3(0, 0.55, -0.1)
			g["rot"] = Vector3(10, 0, 0)
		_festeja(a, r, g, 0 if s > 0.0 else 1)
		a.set_rig(g, 0.18)
		_cabos(a, r, rig, 0 if s > 0.0 else 1)
		return
	# windsurf: em pé na borda, pendurado na retranca
	var s := signf(side) if side != 0.0 else 1.0
	var yaw := -side * PI * 0.5
	var lean := lerpf(4.0, 30.0, hk) * (1.0 - cross)
	var o := Vector3(side * 0.34, 0.17, -0.52)
	a.transform = Transform3D(Basis(Vector3.UP, yaw), o)
	var inv := a.transform.affine_inverse()
	var hf := inv * (rig.transform * Vector3(0.20 * s, 1.42, -0.52))
	var hb := inv * (rig.transform * Vector3(0.25 * s, 1.41, -1.02))
	var bx := -sin(deg_to_rad(lean)) * 0.92 * k
	var by := cos(deg_to_rad(lean)) * 0.90 * k - 0.10 * hk
	if float(r["pump"]) > 0.0 and i == me and Ctl.held("b"):
		by -= 0.10 * absf(sin(float(r["pump"]) * TAU))
	var g := {"hip": Vector3(0, by, bx), "rot": Vector3(-lean * 0.8, 0, 0), "spine": Vector3(8, 0, 0), "head": Vector3(lean * 0.6, s * 40.0 * (1.0 - cross), 0),
		"fl": Vector3(0.24, 0.09, 0.02), "fr": Vector3(-0.24, 0.09, 0.02), "flf": Vector3(0.35, 0, 1), "frf": Vector3(-0.35, 0, 1), "flp": Vector3(0.4, 0.3, 1), "frp": Vector3(-0.4, 0.3, 1),
		"hlp": Vector3(0.6, -0.8, -0.3), "hrp": Vector3(-0.6, -0.8, -0.3), "hlf": Vector3(0, 0.3, 1), "hrf": Vector3(0, 0.3, 1), "hln": Vector3(0, -1, 0.1), "hrn": Vector3(0, -1, 0.1)}
	g["hl"] = hf if s > 0.0 else hb
	g["hr"] = hb if s > 0.0 else hf
	if float(r["down"]) > 0.0:
		g["hip"] = Vector3(0, 0.3, -0.7)
		g["rot"] = Vector3(-60, 0, 0)
	_festeja(a, r, g, 1 if s > 0.0 else 0)
	a.set_rig(g, 0.2)


## Skiff: os dois em pé na ponta da asa, pendurados no trapézio. O proeiro sai primeiro e cuida da escota; o timoneiro, da cana.
func _dupla(i: int, r: Dictionary, side: float) -> void:
	var s := signf(side) if side != 0.0 else 1.0
	var cross := 1.0 - absf(side)
	var cb: Array = r["cabos"]
	var kite := float(r["kite"])
	for q in 2:
		var a := ath[i * 2 + q]
		var k := a.hip_h / 0.95
		var hk := clampf(float(r["hike"]) * 1.9 - (0.55 if q == 0 else 0.0), 0.0, 1.0) * smoothstep(0.55, 1.0, absf(side))
		var lean := lerpf(6.0, 74.0, hk)
		var agacha := maxf(cross, 1.0 - smoothstep(0.05, 0.35, hk))
		var z := lerpf(-1.05, -1.75, kite) if q == 0 else lerpf(-0.30, -1.05, kite)
		a.transform = Transform3D(Basis(Vector3.UP, -side * PI * 0.5), Vector3(side * lerpf(0.25, 1.36, absf(side)), lerpf(0.42, 0.55, absf(side)), z))
		var ca := cos(deg_to_rad(lean))
		var sa := sin(deg_to_rad(lean))
		var dentro := Vector3(0, sa, ca)              # do corpo para o barco
		var acima := Vector3(0, ca, -sa)              # dos pés para a cabeça
		var hip := (acima * 0.93 * k).lerp(Vector3(0, 0.50 * k, -0.16), agacha)
		var peito := hip + acima.lerp(Vector3(0, 0.94, 0.34), agacha) * 0.27 * k
		var g := {"hip": hip, "rot": Vector3(lerpf(-lean * 0.96, 8.0, agacha), 0, 0), "spine": Vector3(lerpf(5.0, 26.0, agacha), 0, 0), "head": Vector3(lerpf(lean * 0.30, -14.0, agacha), s * 42.0 * (1.0 - cross), 0),
			"fl": Vector3(0.15, 0.09, 0.02), "fr": Vector3(-0.15, 0.09, 0.02 + 0.12 * agacha), "flf": Vector3(0.25, 0, 1), "frf": Vector3(-0.25, 0, 1), "flp": Vector3(0.3, 0.4, 1), "frp": Vector3(-0.3, 0.4, 1),
			"hlp": Vector3(0.6, -0.7, -0.3), "hrp": Vector3(-0.6, -0.7, -0.3), "hlf": Vector3(0, 0.2, 1), "hrf": Vector3(0, 0.2, 1), "hln": Vector3(0, -1, 0.2), "hrn": Vector3(0, -1, 0.2)}
		# popa = X local -s
		var popa := "hr" if s > 0.0 else "hl"
		var proa := "hl" if s > 0.0 else "hr"
		if q == 0:
			g[popa] = peito + Vector3(-s * 0.30, 0, 0) + dentro * 0.20 - acima * 0.20
			g[proa] = peito + Vector3(s * 0.10, 0, 0) + dentro * 0.30 - acima * 0.12
		else:
			g[popa] = peito + Vector3(-s * 0.07, 0, 0) + dentro * 0.34 - acima * 0.06
			g[proa] = peito + Vector3(s * 0.08, 0, 0) + dentro * 0.44 + acima * 0.02
		if float(r["down"]) > 0.0:
			g["hip"] = Vector3(0, 0.55, -0.1)
			g["rot"] = Vector3(10, 0, 0)
		_festeja(a, r, g, 0 if s > 0.0 else 1, q == 0)
		a.set_rig(g, 0.18)
		var preso := a.transform * (hip + dentro * 0.13 + acima * 0.06)
		Veleiros.estica(cb[q], Vector3(0, 6.05, 0.62), preso)
	var inv := (r["n"] as Node3D).global_transform.affine_inverse()
	var mp := 1 if s > 0.0 else 0
	Veleiros.estica(cb[2], Vector3(0.10 * s, 0.52, -1.95), inv * ath[i * 2].palm(mp))
	var rig: Node3D = r["rig"]
	var escota := inv * ath[i * 2 + 1].palm(mp)
	Veleiros.estica(cb[3], rig.transform * Vector3(0, 0.70, -1.35), escota)
	var balao: MeshInstance3D = r["velas"][1][0]
	(cb[4] as Node3D).visible = kite > 0.5
	if kite > 0.5:
		Veleiros.estica(cb[4], balao.transform * Vector3(0, 0.05, -4.25), inv * ath[i * 2 + 1].palm(1 - mp))


## Escota e extensão da cana seguem as mãos de verdade. mao = lado que segura a escota.
func _cabos(a: Athlete, r: Dictionary, rig: Node3D, mao: int) -> void:
	var cb: Array = r["cabos"]
	var inv := (r["n"] as Node3D).global_transform.affine_inverse()
	var leme := inv * a.palm(1 - mao)
	var vela := inv * a.palm(mao)
	var cana := Vector3(0, 0.485, -0.99)
	Veleiros.estica(cb[0], cana, leme + (leme - cana).normalized() * 0.22)
	var solta: bool = r.has("fim_t") and float(r["nota"]) >= 0.4 or float(r["down"]) > 0.0
	Veleiros.estica(cb[1], Vector3(0, 0.40, 0.03), vela if not solta else Vector3(0.12, 0.17, -0.55))
	Veleiros.estica(cb[2], Vector3(0, 0.42, 0.03), rig.transform * Vector3(0, 0.52, -1.02))
	Veleiros.estica(cb[3], rig.transform * Vector3(0, 0.52, -2.10), Vector3(0, 0.49, -2.0))
	Veleiros.estica(cb[4], vela if not solta else Vector3(0.12, 0.17, -0.55), Vector3(-0.10, 0.16, -0.75))


## Cruzada a linha, uma mão continua no barco e a outra fica livre para a reação.
func _festeja(a: Athlete, r: Dictionary, g: Dictionary, mao: int, conta := true) -> void:
	a.grip = [0.9, 0.9]
	if not r.has("fim_t"):
		return
	if conta:
		r["fim_t"] = float(r["fim_t"]) + get_process_delta_time()
	if float(r["nota"]) >= 0.4:
		Reage.punho_no_ar(a, g, mao, float(r["fim_t"]), 0.3, 3.0 if float(r["nota"]) >= 0.7 else 1.4)
	else:
		Reage.desanimo(g, float(r["fim_t"]))


# ------------------------------------------------------------------ câmera, placar e robô

func _cams(dt: float) -> void:
	var r: Dictionary = run[me]
	var p: Vector2 = r["p"]
	var want := float(r["hd"])
	cam_y = lerp_angle(cam_y, want, 1.0 - exp(-dt * 1.7)) if gun > -ESPERA + 0.5 else want
	var d := Vector3(sin(cam_y), 0, cos(cam_y))
	var sx := Vector3(d.z, 0, -d.x)
	var q := Vector3(p.x, sea.h(p.x, p.y) * 0.4 + (0.6 * float(r.get("fly", 0.0))), p.y)
	if float(r["done"]) > 0.0:
		cam.to(q + d * 7.5 + sx * 4.0 + Vector3.UP * 2.2, q + Vector3.UP * 1.6, 44, 2.0)
		return
	_abre_vista(p)
	var w := float(r["side"])
	var back := 8.6 if tipo == "bote" else (7.6 if tipo == "prancha" else 11.0)
	# com o balão em cima a câmera passa para sotavento, onde ele aparece inteiro
	var ld := lerpf(2.6, -4.6, float(r["kite"]))
	cam.to(q - d * back + sx * w * ld + Vector3.UP * (3.7 + 0.6 * float(r["kite"])), q + d * 7.0 + sx * w * lerpf(0.6, -1.2, float(r["kite"])) + Vector3.UP * 1.7, 52 + float(r["v"]) * (1.2 if tipo == "bote" else 0.7), 6.0)


## Na confusão da boia, o pano de um rival entre a câmera e o barco do jogador some para não tapar a vista.
func _abre_vista(p: Vector2) -> void:
	if not draw_anim:
		return
	var de := Vector2(cam.position.x, cam.position.z)
	var eixo := p - de
	var L := maxf(eixo.length(), 0.1)
	eixo /= L
	for i in run.size():
		if i == me:
			continue
		var q: Vector2 = (run[i]["p"] as Vector2) - de
		var ao := q.dot(eixo)
		var lado := absf(q.dot(Vector2(eixo.y, -eixo.x)))
		var tapa := ao > -2.5 and ao < L - 1.0 and lado < (3.2 if bool(run[i].get("some", false)) else 2.5)
		if tapa != bool(run[i].get("some", false)):
			run[i]["some"] = tapa
			(run[i]["rig"] as Node3D).visible = not tapa
			for v: Array in run[i]["velas"]:
				(v[0] as Node3D).visible = not tapa


func _chase() -> Array:
	if run.is_empty() or phase == "intro":
		return []
	var p: Vector2 = run[me]["p"]
	return [Vector3(p.x, sea.h(p.x, p.y), p.y), cam_y, 6.0, 2.4]


func _rows(final := false) -> Array:
	var rows: Array = []
	var o := _order_idx()
	var lead := _prog(run[o[0]])
	var last := 0.0
	for i: int in o:
		var r: Dictionary = run[i]
		var dn := float(r["done"])
		if final and dn < 0.0:
			dn = maxf(last + 0.4, gun + (_todo() - _prog(r)) / (W0 * (0.52 if tipo == "bote" else 0.80)))
		last = maxf(last, dn)
		var g := lead - _prog(r)
		rows.append({"p": people[i], "valor": dn * float(Q["K"]), "txt": Sport.fmt_time(dn * float(Q["K"]), 0) if dn > 0.0 else ("+%d m" % int(g) if g > 1.0 else "")})
	return rows


func _hud(h: Hud) -> void:
	if phase == "intro" or run.is_empty():
		return
	var r: Dictionary = run[me]
	var dn := float(r["done"])
	if gun < 0.0:
		h.clock("%d" % int(ceilf(-gun)), "Largada")
	else:
		h.clock(Sport.fmt_time((gun if dn < 0.0 else dn) * float(Q["K"]), 0), ("Contra o vento" if sobe(r) else "Com o vento a favor") + ("" if pernas <= 2 else "  ·  perna %d de %d" % [int(r["leg"]) + 1, pernas]))
		h.board(str(ev["prova"]), _rows())
	if phase != "play" or dn > 0.0:
		return
	# rosa dos ventos: o barco aponta para cima, a fatia escura é onde não dá para velejar
	var c := Vector2(h.W - 150, 250)
	var a := float(r["a"])
	h.draw_circle(c, 84, Color(0.07, 0.10, 0.22, 0.72))
	var up := deg_to_rad(float(Q["up"]) - 6.0)
	var wa := a - PI * 0.5                      # direção de onde vem o vento na tela
	var pts := PackedVector2Array([c])
	for k in 13:
		var t := wa + lerpf(-up, up, k / 12.0)
		pts.append(c + Vector2(cos(t), sin(t)) * 80.0)
	h.draw_colored_polygon(pts, Color(Hud.CORAL, 0.42))
	h.draw_arc(c, 82, 0, TAU, 48, Color(1, 1, 1, 0.5), 2.0, true)
	var tip := c + Vector2(cos(wa), sin(wa)) * 30.0
	var tail := c + Vector2(cos(wa), sin(wa)) * 76.0
	var W := float(r["W"]) / float(Q["W"])
	var wc := Hud.GOLD if W > 1.12 else (Color(0.7, 0.8, 0.95) if W < 0.9 else Color.WHITE)
	h.draw_line(tail, tip, wc, 5.0, true)
	var nx := (tail - tip).normalized()
	var ny := Vector2(-nx.y, nx.x)
	h.draw_colored_polygon(PackedVector2Array([tip - nx * 12.0, tip + ny * 9.0 + nx * 6.0, tip - ny * 9.0 + nx * 6.0]), wc)
	h.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -22), c + Vector2(9, 4), c + Vector2(7, 20), c + Vector2(-7, 20), c + Vector2(-9, 4)]), Color.WHITE)
	h.text(c + Vector2(0, 112), "Vento %d nós" % int(float(r["W"]) * 1.94 * 1.2), 22, wc, "texto", 0, 4)
	# próxima marca
	var embaixo := not sobe(r) and int(r["leg"]) < pernas - 1
	var larga := gun < 0.0 or not bool(r["largou"])
	var g := Vector3(0, 2.6, D if sobe(r) else (float(Q["pb"]) if embaixo else 0.0))
	if larga:
		var lx := clampf((r["p"] as Vector2).x, -LINE, LINE)
		g = Vector3(lx, 1.0, _linha(lx))
	if not cam.is_position_behind(g):
		var sp := cam.unproject_position(g) * (Vector2(h.W, h.H) / h.get_viewport_rect().size)
		sp = sp.clamp(Vector2(540, 130), Vector2(h.W - 330, h.H - 240))
		var dist := Vector2(g.x, g.z).distance_to(r["p"])
		h.draw_arc(sp, 17, 0, TAU, 24, Hud.GOLD, 3.0, true)
		h.text(sp + Vector2(0, -26), "%s  %d m" % ["Linha" if larga else ("Portão" if sobe(r) or embaixo else "Chegada"), int(dist)], 20, Hud.GOLD, "texto", 0, 4)
	var x := h.W * 0.5
	var nd := need(r)
	h.bar(Rect2(x - 330, h.H - 112, 310, 16), float(r["hike"]), Hud.TEAL if absf(nd - float(r["hike"])) < 0.16 else Hud.CORAL, Vector2(clampf(nd - 0.14, 0, 1), clampf(nd + 0.14, 0, 1)), Vector2(clampf(nd - 0.05, 0, 1), clampf(nd + 0.05, 0, 1)), "Peso para fora")
	h.bar(Rect2(x + 20, h.H - 112, 310, 16), float(r["E"]), Hud.TEAL if float(r["E"]) > 0.25 else Hud.CORAL, Vector2(-1, -1), Vector2(-1, -1), "Fôlego  ·  %s nós" % Sport.num(float(r["v"]) * 1.94, 1))
	if float(r["auto"]) > 0.0 and float(r.get("rolled", 1.0)) < 0.5:
		var deg := absf(rad_to_deg(a))
		var cross := deg if float(r["jaibe"]) < 0.5 else 180.0 - deg
		var turned := signf(a) != float(r["from"])
		h.ring(clampf(1.0 - cross / 60.0, 0.0, 1.0) if not turned else 1.0, cross < 16.0 * ease_k(), "a", "Virada")
	_hud_tatica(h, r, x)
	if float(r["down"]) > 0.0:
		h.hint("Desvirando o barco", h.H - 50, 24)
	elif float(r["deve"]) > 0.0:
		h.hint("Você deve uma volta: {y} paga agora, ou ela começa sozinha em %d s" % int(ceilf(float(r["deve"]))), h.H - 50, 24)
	elif gun < 0.0:
		h.hint("{b} solta a vela e segura o barco  ·  {left}{right} leme  ·  cruze a linha no zero", h.H - 50, 23)
	else:
		h.hint("{left}{right} leme  ·  {a} vira de bordo  ·  {up}{down} peso para fora  ·  {b} bombeia" + ("  ·  {x} balão" if tipo == "skiff" else ""), h.H - 50, 23)


## O que o velejador lê na raia: a linha torta, a rondada, o vento sujo e a preferência.
func _hud_tatica(h: Hud, r: Dictionary, x: float) -> void:
	var c := Vector2(h.W - 150, 250)
	if gun < 0.0:
		var m := absf(_linha(LINE * 2.0))
		h.slab(Rect2(x - 300, 30, 600, 78), Color(Hud.NAVY, 0.82), 14)
		h.text(Vector2(x, 54), "LINHA TORTA: a ponta da %s está %d m mais perto do portão" % ["LANCHA" if vicio > 0.0 else "BOIA", int(round(m))], 22, Hud.GOLD, "destaque")
		h.text(Vector2(x, 86), "Mais vento do lado da %s  ·  %d nós, rajadas de %d" % ["lancha" if bom > 0.0 else "boia", int(W0 * 1.94), int(W0 * 1.94 * 1.35)], 20, Hud.WHITE, "texto")
		return
	if aviso != "":
		h.slab(Rect2(x - 290, h.H - 208, 580, 40), Color(aviso_c, 0.88), 12)
		h.text(Vector2(x, h.H - 188), aviso, 22, Hud.WHITE, "destaque")
	var tx := ""
	var cor := Hud.WHITE
	if float(r["dirty"]) > 0.05:
		tx = "VENTO SUJO  -%d%%" % int(round(float(r["dirty"]) * 100.0))
		cor = Hud.CORAL
	elif sobe(r) and float(r["auto"]) <= 0.0:
		var ron := rad_to_deg(wind_from(r["p"])) * signf(float(r["a"]))
		if absf(ron) > 4.0:
			tx = "Rondada %d° %s" % [int(absf(ron)), "contra: pense em virar" if ron > 0.0 else "a favor"]
			cor = Hud.GOLD if ron > 0.0 else Hud.TEAL
	if tipo == "skiff" and tx == "" or tipo == "skiff" and not sobe(r):
		var longe := (r["p"] as Vector2).y - float(Q["pb"])
		if not sobe(r) and not bool(r["ika"]) and (longe > 45.0 or int(r["leg"]) == pernas - 1):
			tx = "Suba o balão: %s" % Ctl.label("x")
			cor = Hud.TEAL
		elif bool(r["ika"]) and (sobe(r) or int(r["leg"]) < pernas - 1 and longe < 34.0):
			tx = "Hora de arriar o balão: %s" % Ctl.label("x")
			cor = Hud.GOLD
	if tx != "":
		h.text(c + Vector2(128, 140), tx, 20, cor, "destaque", 1, 4)


func _bot(dt: float) -> void:
	Ctl.bot_btn = {}
	Ctl.bot_dir = Vector2.ZERO
	var r: Dictionary = run[me]
	if float(r["done"]) > 0.0 or float(r["down"]) > 0.0:
		return
	_bt += dt
	var a := float(r["a"])
	var deg := absf(rad_to_deg(a))
	var nd := need(r)
	Ctl.bot_dir.y = clampf((nd - float(r["hike"])) * 6.0, -1, 1) if absf(nd - float(r["hike"])) > 0.05 else 0.0
	if float(r["auto"]) > 0.0:
		var cross := deg if float(r["jaibe"]) < 0.5 else 180.0 - deg
		Ctl.bot_btn["a"] = cross < 9.0
		return
	# o robô pensa como os rivais, mas joga pelas teclas: troca de bordo no botão e bombeia no outro
	var tk := float(r["tk"])
	var st := _brain(me, r, r["p"], wind_from(r["p"]), a, deg, dt)
	Ctl.bot_btn["b"] = float(r["bs"]) > 0.5 if gun < 0.0 else bool(r["bp"])
	if tipo == "skiff" and gun > 1.0:
		Ctl.bot_btn["x"] = _quer_balao(r, r["p"], absf(float(r["quer"]))) != bool(r["ika"]) and not Ctl.held("x")
	Ctl.bot_btn["y"] = float(r["deve"]) > 0.0 and float(r["deve"]) < 7.5
	if tk != float(r["tk"]) and bool(r["largou"]) and signf(a) != float(r["tk"]):
		Ctl.bot_btn["a"] = true
		return
	Ctl.bot_dir.x = clampf(-st, -1, 1) if absf(st) > 0.09 else 0.0
