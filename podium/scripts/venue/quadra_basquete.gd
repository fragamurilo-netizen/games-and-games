class_name QuadraBasquete
## Quadra de basquete de arena: assoalho em dois tons de verniz, garrafão e faixa de fora tingidos (dá para ver as réguas por
## baixo da tinta), símbolo do Podium no centro e o nome nas quatro margens. Piso escuro em volta, para a quadra ser o ponto
## mais claro da imagem. O que é desenho (símbolo e letras) entra como decalque: recebe o mesmo verniz e o mesmo reflexo do piso.

const MARINHO := Color("#10294a")
const MARINHO2 := Color("#0c2140")
const BORDO := Color("#0b1626")          # piso de borracha em volta
const FAIXA := 1.9                       # largura da faixa tingida em volta das linhas
const PISO := 1 << 10                    # camada só do chão: o decalque não pinta o tênis de quem pisa nele
const MADEIRA := 1 << 11                 # só o assoalho sem tinta


## Quadra inteira, coberta. hw e hl: meia largura e meio comprimento.
static func arena(w: Sport, hw: float, hl: float) -> void:
	# ao ar livre a quadra é pintada sobre o cimento, sem réguas nem verniz
	var k := "madeira" if Lugares.madeira(w.ev, true) else "lona"
	var brilho := {"verniz": 1.0} if k == "madeira" else {}
	var fora := Lugares.tons(w.ev, "f", MARINHO, MARINHO2).merged(brilho)
	var pintado := Lugares.tons(w.ev, "p", MARINHO, MARINHO2).merged(brilho)
	var dentro := Lugares.tons(w.ev, "d", Color("#dcae78"), Color("#bb8850"), 0.17).merged(brilho)
	var arco := Lugares.tons(w.ev, "a", Color("#bd8147"), Color("#9d6532"), 0.17).merged(brilho)
	Stage.ground(w, "lona", Vector2(hw * 2 + 8, hl * 2 + 8), Vector3.ZERO, Lugares.tons(w.ev, "e", BORDO, Color("#09121f")))
	_piso(Stage.ground(w, k, Vector2((hw + FAIXA) * 2, (hl + FAIXA) * 2), Vector3(0, 0.003, 0), fora))
	_piso(Stage.ground(w, k, Vector2(hw * 2, hl * 2), Vector3(0, 0.006, 0), dentro), MADEIRA)
	for s: float in [-1.0, 1.0]:
		# por dentro do arco o verniz é mais escuro
		_piso(Stage.patch(w, k, _arco(hl, s), 0.009, arco), MADEIRA)
		_piso(Stage.patch(w, k, _garrafao(hl, s), 0.012, pintado))
	_piso(Stage.patch(w, k, _disco(1.8), 0.012, pintado))
	if not Sport.draw_anim:
		return
	# símbolo gigante, só um tom mais escuro que a madeira, e o colorido no círculo central
	_marca(w, "simbolo_branco", Vector3(0, 0, 0), 12.4, 90.0, Color(0.42, 0.23, 0.10, 0.38), MADEIRA)
	_marca(w, "simbolo", Vector3(0, 0, 0), 2.35, 90.0, Color.WHITE)
	for s: float in [-1.0, 1.0]:
		_marca(w, "marca_branca", Vector3(0, 0, s * (hl + FAIXA * 0.5)), 1.02, 0.0 if s < 0 else 180.0, Color(0.95, 0.97, 1.0))
		for z: float in [-0.52, 0.52]:
			_marca(w, "marca_branca", Vector3(s * (hw + FAIXA * 0.5), 0, z * hl), 0.90, 90.0, Color(0.95, 0.97, 1.0))


## Meia quadra de rua do 3x3: símbolo atrás do arco e nome nas margens.
static func rua(w: Sport, hw: float, hl: float) -> void:
	Stage.ground(w, "asfalto", Vector2(68, 74), Vector3(0, -0.05, -7))
	_piso(Stage.ground(w, "lona", Vector2(hw * 2 + 6, hl + 6), Vector3(0, 0, -hl / 2), Lugares.tons(w.ev, "f", Color("#e0603a"), Color("#d85a36"), 0.04)))
	_piso(Stage.ground(w, "lona", Vector2(hw * 2, hl), Vector3(0, 0.004, -hl / 2), Lugares.tons(w.ev, "d", Color("#2a4fa8"), Color("#274a9e"), 0.05)))
	_piso(Stage.patch(w, "lona", _garrafao(hl, -1.0), 0.008, Lugares.tons(w.ev, "p", Color("#d84a3a"), Color("#cf4637"), 0.05)))
	if not Sport.draw_anim:
		return
	_marca(w, "simbolo_branco", Vector3(0, 0, -1.55), 2.3, 90.0, Color(0.98, 0.98, 1.0, 0.9))
	for s: float in [-1.0, 1.0]:
		_marca(w, "marca_branca", Vector3(s * (hw + 1.2), 0, -hl * 0.5), 1.0, 90.0, Color(1.0, 0.96, 0.92))


## Nome do Podium pintado na sobra em volta das linhas (vôlei, handebol, futsal). folga: metros da linha ao meio do nome.
static func letreiro(w: Node3D, hw: float, hl: float, folga: float, alt := 0.9) -> void:
	if not Sport.draw_anim:
		return
	for s: float in [-1.0, 1.0]:
		_marca(w, "marca_branca", Vector3(0, 0, s * (hl + folga)), alt, 0.0 if s < 0 else 180.0, Color(0.96, 0.98, 1.0, 0.92))
		for z: float in [-0.55, 0.55]:
			_marca(w, "marca_branca", Vector3(s * (hw + folga), 0, z * hl), alt, 90.0, Color(0.96, 0.98, 1.0, 0.92))


static func _piso(mi: MeshInstance3D, mais := 0) -> void:
	mi.layers |= PISO | mais


## A luz espera o cenário ficar pronto. A prova pode fechar antes desse quadro.
static func luz_depois(w: Node3D) -> void:
	var id := w.get_instance_id()
	(func() -> void:
		if is_instance_id_valid(id):
			luz(instance_from_id(id) as Node3D)).call_deferred()


## Luz de arena: quadra forte, plateia na penumbra. Os refletores do ginásio (Lights) já estão montados quando isto roda.
static func luz(w: Node3D) -> void:
	if not is_instance_valid(w) or not Sport.draw_anim:
		return
	RenderingServer.global_shader_parameter_set("crowd_light", 0.45)
	for n: Node in w.find_children("*", "SpotLight3D", true, false):
		(n as SpotLight3D).light_specular *= 0.25
	for n: Node in w.get_children():
		if n is DirectionalLight3D:
			# o clarão de uma direcional no verniz vira uma mancha branca no meio do jogo; o brilho do piso vem do reflexo
			n.light_specular *= 0.05
			n.light_energy *= 1.035
		elif n is WorldEnvironment:
			var e := (n as WorldEnvironment).environment
			e.ambient_light_energy *= 0.99
			e.tonemap_exposure *= 1.03
			# com a folga de fábrica o reflexo passava por trás de braço e perna, e só as placas apareciam no verniz
			e.ssr_depth_tolerance = 0.6
			e.ssr_fade_in = 0.02
			e.ssr_max_steps = int(Gfx.pick([0, 0, 64, 96, 144]))


## Área de dentro da linha de três: cantos retos a 6,6 m do eixo e arco de 6,75 m.
static func _arco(hl: float, s: float) -> PackedVector2Array:
	var hz := s * (hl - 1.575)
	var out := PackedVector2Array([Vector2(-6.6, s * hl)])
	var a0 := atan2(1.415, 6.6)
	for i in 49:
		var a := lerpf(PI - a0, a0, i / 48.0)
		out.append(Vector2(cos(a) * 6.75, hz - s * sin(a) * 6.75))
	out.append(Vector2(6.6, s * hl))
	return out


static func _garrafao(hl: float, s: float) -> PackedVector2Array:
	var a := s * hl
	var b := s * (hl - 5.8)
	return PackedVector2Array([Vector2(-2.45, a), Vector2(-2.45, b), Vector2(2.45, b), Vector2(2.45, a)])


static func _disco(r: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in 64:
		out.append(Vector2(cos(TAU * i / 64.0), sin(TAU * i / 64.0)) * r)
	return out


## Desenho da marca pintado no chão, com h metros de altura; rot 90 lê-se da câmera da TV.
static func _marca(w: Node3D, nome: String, p: Vector3, h: float, rot: float, cor: Color, camada := PISO) -> void:
	var t := Brand.tex(nome, 640.0 if nome.begins_with("simbolo") else 300.0)
	if t == null:
		return
	var d := Decal.new()
	d.texture_albedo = t
	d.size = Vector3(Brand.width(nome, h), 0.2, h)
	d.modulate = cor
	d.upper_fade = 0.0001
	d.lower_fade = 0.0001
	d.cull_mask = camada
	d.position = p
	d.rotation_degrees.y = rot
	w.add_child(d)
