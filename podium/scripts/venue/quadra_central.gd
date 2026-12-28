class_name QuadraCentral
extends Node3D
## Quadra central do tênis: piso oficial num plano só (quadra_tenis.gdshader), anel de arquibancada fechado nos quatro cantos com
## camarotes e anel de cima, cobertura nos lados que não fazem sombra na quadra, lonas de fundo, telões e a equipe da beira da quadra.

const HX := 11.4                     # da linha do centro até a mureta lateral
const HZ := 21.4                     # até a mureta do fundo
const CANTO := 4.6
const MURO := 2.3
const FILAS := 14

var perto: Node3D                    # cabeceira atrás da câmera: some quando a câmera entra nela
var piso: ShaderMaterial
var tipo := "dura"                   # dura, saibro ou grama
var _marcas := PackedVector4Array()
var _riscos := PackedVector4Array()


static func monta(parent: Node3D, title: String, tarde: bool, tipo := "dura", ev := {}) -> Dictionary:
	var q := new()
	q.name = "QuadraCentral"
	parent.add_child(q)
	q.tipo = tipo
	q._piso(tarde)
	if tipo == "dura":
		q.piso.set_shader_parameter("quadra", Lugares.cor(ev, "d", q.piso.get_shader_parameter("quadra")))
		q.piso.set_shader_parameter("fora", Lugares.cor(ev, "f", q.piso.get_shader_parameter("fora")))
	# as placas vêm antes do anel: são elas que carregam os anúncios no material que a faixa de LED do anel também usa
	Stage.boards(q, Vector3(-HX + 0.05, 0, HZ - CANTO), Vector3(-HX + 0.05, 0, -HZ + CANTO), 0.95, 1)
	Stage.boards(q, Vector3(HX - 0.05, 0, -HZ + CANTO), Vector3(HX - 0.05, 0, HZ - CANTO), 0.95, 2)
	q._anel(parent)
	return q._beira(parent, title)


# ------------------------------------------------------------------ piso

func _piso(tarde: bool) -> void:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(HX * 2.0 + 1.0, HZ * 2.0 + 1.0)
	mi.mesh = pm
	piso = ShaderMaterial.new()
	piso.shader = load("res://assets/shaders/quadra_tenis.gdshader")
	piso.set_shader_parameter("quadra", Color("#234a86") if not tarde else Color("#43387c"))
	piso.set_shader_parameter("fora", Color("#23584d") if not tarde else Color("#27573f"))
	piso.set_shader_parameter("tinta", Color("#e9ebe8"))
	piso.set_shader_parameter("relevo", Build.relief({"saibro": "mat_saibro", "grama": "grama"}.get(tipo, "mat_sintetico")))
	piso.set_shader_parameter("superficie", ["dura", "saibro", "grama"].find(tipo))
	if tipo == "saibro":
		piso.set_shader_parameter("quadra", Color("#a65f45"))
		piso.set_shader_parameter("fora", Color("#99563c"))
	elif tipo == "grama":
		piso.set_shader_parameter("quadra", Color("#4c7a2c"))
		piso.set_shader_parameter("fora", Color("#3c6a28"))
	mi.material_override = piso
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	if tipo == "grama":
		return      # grama não se pinta
	# letreiros pintados atrás das linhas de fundo e nas laterais
	for s: float in [-1.0, 1.0]:
		_letra("JOGOS MUNDIAIS 2028", Vector3(0, 0.003, 17.9 if s > 0.0 else -16.4), 0.0, 1.05, Color(1, 1, 1, 0.80))
		_letra("PODIUM", Vector3(s * 8.3, 0.003, 0), -90.0 * s, 0.8, Color(1, 1, 1, 0.72))


func _letra(txt: String, p: Vector3, giro: float, alt: float, col: Color) -> void:
	var t := TextMesh.new()
	t.text = txt
	t.font = load("res://assets/fonts/destaque.ttf")
	t.font_size = 64
	t.pixel_size = alt / 46.0
	t.depth = 0.0
	t.curve_step = 1.5
	var mi := MeshInstance3D.new()
	mi.mesh = t
	var m := ShaderMaterial.new()
	m.shader = load("res://assets/shaders/letra_piso.gdshader")
	m.set_shader_parameter("col", col)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(giro)) * Basis(Vector3.RIGHT, -PI * 0.5), p)
	add_child(mi)


## A bola quicou aqui, vindo na direção v: fica a marca de feltro.
func quique(p: Vector3, v: Vector3) -> void:
	if absf(p.x) > HX or absf(p.z) > HZ:
		return
	for i in _marcas.size():
		_marcas[i].w *= 0.93
	_marcas.append(Vector4(p.x, p.z, atan2(v.x, v.z), clampf(0.30 + v.length() * 0.014, 0.35, 0.8)))
	if _marcas.size() > 24:
		_marcas = _marcas.slice(1)
	piso.set_shader_parameter("marcas", _marcas)
	piso.set_shader_parameter("n_marcas", _marcas.size())


## O pé deslizou de a até b: no saibro fica o risco varrido, com o pó amontoado no fim.
func risco(a: Vector3, b: Vector3) -> void:
	if a.distance_to(b) < 0.25:
		return
	_riscos.append(Vector4(a.x, a.z, b.x, b.z))
	if _riscos.size() > 20:
		_riscos = _riscos.slice(1)
	piso.set_shader_parameter("riscos", _riscos)
	piso.set_shader_parameter("n_riscos", _riscos.size())


# ------------------------------------------------------------------ arquibancada

## Contorno arredondado, no sentido em que ArchOut.bowl percorre: [ponto da mureta, normal para fora].
static func _contorno() -> Array:
	var pts: Array = []
	var m := 5 if Stage.quality >= 2 else 3
	for c: Array in [[1.0, -1.0, -90.0], [1.0, 1.0, 0.0], [-1.0, 1.0, 90.0], [-1.0, -1.0, 180.0]]:
		var o := Vector3((HX - CANTO) * float(c[0]), 0, (HZ - CANTO) * float(c[1]))
		for k in m + 1:
			var t := deg_to_rad(float(c[2]) + 90.0 * k / m)
			var nr := Vector3(cos(t), 0, sin(t))
			pts.append([o + nr * CANTO, nr])
	return pts


func _anel(parent: Node3D) -> void:
	Lights.mark_out(parent, [Vector3(-HX, 0, -HZ), Vector3(HX, 0, HZ)])
	var pts := _contorno()
	var m := pts.size() / 4
	perto = Node3D.new()
	add_child(perto)
	var azul := Color("#1e4a78")
	var verde := Color("#2a7a6a")
	var so := {"base": MURO, "seat": azul, "seat2": verde, "wall": Color("#0f2747"), "faixas": false}
	# trechos em sequência: direita (sem cobertura, é de lá que vem o sol), perto (sem), esquerda e fundo (com cobertura)
	var ordem := pts.duplicate()
	var fim := [ordem[0]]
	var trechos := [
		[ordem.slice(m - 2, m + 2), false, self],
		[ordem.slice(m + 1, m * 3 - 1), false, perto],
		[ordem.slice(m * 3 - 2, m * 4) + fim + ordem.slice(1, m - 1), true, self],
	]
	for t: Array in trechos:
		var nos: Array = t[0]
		var pai: Node3D = t[2]
		var bd := Build.new()
		var gl := Build.new()
		var seats: Array = []
		for i in nos.size() - 1:
			var a: Array = nos[i]
			var b: Array = nos[i + 1]
			if (a[0] as Vector3).distance_to(b[0]) < 0.01:
				continue
			seats.append_array(Stage._stand_part(bd, b[0], a[0], b[1], a[1], FILAS, so))
		seats.append_array(ArchOut.grand(pai, bd, gl, nos, false, {"rows": FILAS, "base": MURO, "anel2": 8, "roof": t[1], "seat": azul, "seat2": verde, "wall": so["wall"], "luz": true, "vao": 7.0, "faixa": true}))
		pai.add_child(bd.node(null, true))
		pai.add_child(gl.node(Arch.glass(), false))
		Stage.crowd(pai, seats, 0.93, 5 + nos.size())


func _process(_dt: float) -> void:
	# Também cobre câmeras externas e a troca de lente com a prova parada.
	sync_camera(get_viewport().get_camera_3d())


## A teleobjetiva pode ficar atrás das primeiras fileiras. Usar a
## posição final da lente, já com o afastamento e a mola da transmissão.
func sync_camera(cam: Camera3D) -> void:
	if cam != null and perto != null:
		var p := to_local(cam.global_position)
		var corner := clampf(absf(p.x) - (HX - CANTO), 0.0, CANTO)
		var wall := HZ - CANTO + sqrt(maxf(0.0, CANTO * CANTO - corner * corner))
		perto.visible = p.z < wall - 0.4 or p.y > 26.0


# ------------------------------------------------------------------ beira da quadra

func _beira(parent: Node3D, title: String) -> Dictionary:
	var b := Build.new()
	var sit: Array = []
	var stand: Array = []
	# palitos de simples e faixa central da rede
	b.color(Color("#d8dce6"), 0.4).mat("metal_pintado")
	for s: float in [-1.0, 1.0]:
		b.cyl(Vector3(5.03 * s, 0, 0), Vector3(5.03 * s, 1.07, 0), 0.02, 8)
		b.cyl(Vector3(6.4 * s, 0, 0), Vector3(6.4 * s, 1.07, 0), 0.05, 14)
		b.box(Vector3(6.4 * s, 1.09, 0), Vector3(0.14, 0.04, 0.14))
	b.color(PropsRaquetes.WHITE, 0.8).mat("lona")
	b.box(Vector3(0, 0.46, 0), Vector3(0.05, 0.92, 0.012))
	# cadeira do árbitro e os bancos dos dois jogadores, do mesmo lado
	sit.append(PropsRaias.high_chair(b, Props.xf(Vector3(-7.35, 0, 0), 90.0), 1.9))
	for s: float in [-1.0, 1.0]:
		_banco(b, Props.xf(Vector3(-9.6, 0, 3.1 * s), 90.0), Stage.CORAL if s > 0.0 else Color("#2a5ad0"))
	# juízes de linha encostados na lona do fundo e na lateral
	for x: float in [-4.115, 0.0, 4.115]:
		stand.append(Props.facing(Vector3(x, 0, -HZ + 0.9), Vector3(x, 0, 0)))
	for z: float in [-11.885, -6.4]:
		stand.append(Props.facing(Vector3(HX - 0.9, 0, z), Vector3(0, 0, z)))
	for s: float in [-1.0, 1.0]:
		stand.append(Props.facing(Vector3(7.7 * s, 0, -HZ + 1.0), Vector3(0, 0, 0)))
		PropsRaquetes.towel_box(b, Props.xf(Vector3(6.2 * s, 0, -HZ + 0.7), 0.0), Color("#17c3b2"))
	# fotógrafos no fosso da lateral direita e câmeras
	var ph := Props.photo_row(b, Vector3(HX - 0.8, 0, -4.4), Vector3(HX - 0.8, 0, -1.2), 4, Vector3(0, 0, 0))
	stand.append(Props.tv_cam(b, Props.facing(Vector3(-2.2, 0, -HZ + 1.1), Vector3(0, 0, 0)), 1.2))
	stand.append(Props.tv_cam(b, Props.facing(Vector3(HX - 0.9, 0, 2.2), Vector3(0, 0, 0))))
	add_child(b.node())
	Props.people(self, sit, true, 41)
	Props.people(self, stand, false, 43)
	Props.people(self, ph, true, 44)
	# letreiro parado nas lonas do fundo: atrás da bola nada pisca
	for x: float in [-4.6, 4.6]:
		Stage.label(self, "JOGOS MUNDIAIS 2028", Vector3(x, 1.35, -HZ + 0.03), 0.50, Color(0.92, 0.95, 1.0, 0.62)).shaded = true
		var l := Stage.label(perto, "JOGOS MUNDIAIS 2028", Vector3(x, 1.35, HZ - 0.03), 0.50, Color(0.92, 0.95, 1.0, 0.62), Vector3(0, 180, 0))
		l.shaded = true
	# placar e velocímetro presos na mureta do fundo
	var board := Props.scoreboard(self, Props.facing(Vector3(-5.6, MURO + 0.12, -HZ - 0.2), Vector3(0, MURO + 0.12, 14)), 3.9, 1.55, 0.0, title)
	var speed := Props.scoreboard(self, Props.facing(Vector3(5.6, MURO + 0.12, -HZ - 0.2), Vector3(0, MURO + 0.12, 14)), 2.4, 1.2, 0.0, "SAQUE")
	Props.board_text(speed, "v", "--- km/h", Vector2(0, -0.1), 0.42, Color("#ffd23d"))
	return {"board": board, "speed": speed, "quadra": self}


## Banco do jogador: poltrona, tampo de sombra discreto, bolsa de raquetes, garrafas e toalha.
static func _banco(b: Build, t: Transform3D, cor: Color) -> void:
	var old := b.xf
	b.at(t)
	b.color(Color("#e8eaec"), 0.5).mat("metal_pintado")
	b.rbox(Vector3(0, 0.40, 0), Vector3(1.5, 0.07, 0.5), 0.03)
	b.rbox(Vector3(0, 0.78, -0.27), Vector3(1.5, 0.55, 0.06), 0.03)
	for x: float in [-0.66, 0.66]:
		b.beam(Vector3(x, 0, 0.2), Vector3(x, 0.40, 0.2), 0.05, 0.05, Vector3.RIGHT)
		b.beam(Vector3(x, 0, -0.26), Vector3(x, 1.05, -0.28), 0.05, 0.05, Vector3.RIGHT)
	b.color(cor, 0.9).mat("tecido")
	b.rbox(Vector3(0.38, 0.455, 0.02), Vector3(0.46, 0.04, 0.46), 0.018)
	b.rbox(Vector3(0.38, 0.80, -0.225), Vector3(0.44, 0.40, 0.03), 0.014)
	# bolsa comprida de raquetes, com dois cabos para fora
	b.color(cor.darkened(0.45), 0.7).mat("lona")
	b.rbox(Vector3(1.35, 0.17, 0.05), Vector3(0.80, 0.32, 0.34), 0.10)
	b.color(Color("#e6e8ea"), 0.7).mat("couro")
	for z: float in [-0.02, 0.09]:
		b.cyl(Vector3(1.68, 0.26, z), Vector3(1.94, 0.31, z), 0.016, 10)
	b.at(old)
	Props.cooler(b, t * Transform3D(Basis.IDENTITY, Vector3(-1.25, 0, 0)))
	for k in 3:
		Props.bottle(b, t * Vector3(-0.55 + 0.13 * k, 0.0, 0.42), Stage.TEAL if k % 2 else Stage.CORAL)
