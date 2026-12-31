class_name Central
extends Control
## Todos os lugares do estúdio numa sala de cinema: três películas cruzam a sala e a tela mostra o lugar em foco,
## com o que espera por você lá. Abre com M, com o último carretel do menu ou pelo nome do estúdio.

const Q := 166.0
const VAO := 9.0
const PONTA := 44.0
const FURO := 13.0
const Y0 := 327.0            ## alto da primeira película
const ENTRE := 5.0
const FILAS := [[0, 1], [2, 3], [4]]      ## etapas de cada película, na ordem de Principal.GRUPOS
var jogo
var quadros: Array[QuadroLugar] = []
var foco := ""
var _tela_g: TextureRect
var _antes: TextureRect
var _nome: Label
var _frase: Label
var _lista: VBoxContainer
var _tarefas := []
var _pontas := []             ## [retângulo, etapa] de cada ponta colorida


static func abrir(j) -> void:
	j.define_veloc(0)
	var s := SalaPintada.abrir(j, "projecao")
	var c := Central.new()
	c.jogo = j
	s.pagina.add_child(c)
	c.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	s.tecla = c.tecla
	s.pe([Ui.bot("Voltar ao jogo", j._fecha_camada, true), Ui.rot("Setas escolhem, Enter abre, M fecha.", 14, Ui.CINZA), Ui.espaco(), Ui.bot("Procurar", func(): j._fecha_camada(); j.busca()), Ui.bot("Guia da semana", func(): j._fecha_camada(); j.guia()), Ui.bot("Pausa", j.menu_pausa)])
	c._monta()


func _alto() -> float: return roundf(Q * 9.0 / 16.0) + 46.0 + FURO * 2.0


func _monta() -> void:
	_tarefas = Assistente.tarefas(jogo.m).filter(func(x): return not Assistente.cuida(jogo.m, x.area))
	var av := Assistente.avisos(jogo.m)
	# a tela: casa à esquerda, pintura no meio, o que há no lugar à direita
	var casa := _casa()
	add_child(casa)
	casa.position = Vector2(252, 58)
	casa.size = Vector2(290, 250)
	var moldura := PanelContainer.new()
	var est := Ui.caixa(Color("0b080c"), 3, 5)
	est.shadow_color = Color(1.0, 0.93, 0.80, 0.16)
	est.shadow_size = 26
	moldura.add_theme_stylebox_override("panel", est)
	var pilha := Control.new()
	pilha.custom_minimum_size = Vector2(432, 243)
	pilha.clip_contents = true
	for i in 2:
		var t := TextureRect.new()
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		t.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		pilha.add_child(t)
		if i == 0: _antes = t
		else: _tela_g = t
	moldura.add_child(pilha)
	add_child(moldura)
	moldura.position = Vector2(560, 56)
	_nome = Ui.fixa(Ui.tit("", 46), Color("f7ecd5"))
	_frase = Ui.fixa(Ui.rot("", 16, Ui.TINTA, false, true), Color("d9cbb2"))
	_lista = Ui.coluna([], 4)
	var lado := Ui.coluna([_nome, _frase, Ui.espaco(2), _lista], 3)
	add_child(lado)
	lado.position = Vector2(1026, 52)
	lado.size = Vector2(322, 250)
	# as películas
	var y := Y0
	for f in FILAS:
		var n := 0
		for e in f: n += jogo.GRUPOS[e][1].size()
		var x: float = (size.x - (n * (Q + VAO) + f.size() * (PONTA + VAO) - VAO)) * 0.5
		for e in f:
			_pontas.append([Rect2(x, y + FURO, PONTA, _alto() - FURO * 2.0), e])
			x += PONTA + VAO
			for k in jogo.GRUPOS[e][1]:
				var q := QuadroLugar.novo(jogo, k, Q)
				q.conta(av)
				q.position = Vector2(x, y + FURO)
				q.size = q.custom_minimum_size
				var abre_lugar: Callable = q.acao
				q.acao = func(): jogo._fecha_camada(); abre_lugar.call()
				q.mouse_entered.connect(mostra.bind(k))
				q.focus_entered.connect(mostra.bind(k))
				add_child(q)
				quadros.append(q)
				x += Q + VAO
		y += _alto() + ENTRE
	queue_redraw()
	var ini: String = jogo.local
	if ini == "":
		ini = _tarefas[0].lugar if _tarefas else "filmes"
	mostra(ini)
	for q in quadros: if q.id == ini and is_inside_tree(): q.grab_focus()
	if not Ui.calmo: _entra()


## As películas entram correndo, uma de cada lado.
func _entra() -> void:
	var onde := []
	for q in quadros: onde.append(q.position.x)
	var t := create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	for i in quadros.size():
		var q := quadros[i]
		var fila := int((q.position.y - Y0) / _alto())
		var de := 90.0 if fila % 2 == 0 else -90.0
		q.position.x += de
		q.modulate.a = 0.0
		t.tween_property(q, "position:x", onde[i], 0.42).set_delay(0.03 * fila)
		t.tween_property(q, "modulate:a", 1.0, 0.25).set_delay(0.03 * fila)
	Sons.toque("pelicula")


func _casa() -> Control:
	var m: Mundo = jogo.m
	var marca: Dictionary = m.estudio.get("marca", {"nome": m.estudio.nome})
	var placa := Emblema.placa(marca, Vector2(290, 148), 5)
	var n := Ui.coluna([], 1)
	for x in [[m.data_txt(), true], ["%s em caixa" % m.dinheiro(m.estudio.caixa), false], ["Prestígio %d de 100" % int(m.estudio.prestigio), false]]:
		n.add_child(Ui.fixa(Ui.rot(x[0], 17 if x[1] else 15, Ui.TINTA, x[1]), Color("f7ecd5") if x[1] else Color("c3b49b")))
	return Ui.coluna([placa, n], 10)


func mostra(k: String) -> void:
	if k == foco: return
	foco = k
	_antes.texture = _tela_g.texture
	_tela_g.texture = Telao.mini(k)
	if not Ui.calmo and _antes.texture:
		_tela_g.modulate.a = 0.0
		_tela_g.create_tween().tween_property(_tela_g, "modulate:a", 1.0, 0.18)
	_nome.text = jogo.CURTOS[k][0]
	_frase.text = jogo.CURTOS[k][1]
	Ui.limpar(_lista)
	var ts := _tarefas.filter(func(t): return t.lugar == k)
	if ts.is_empty():
		var p := Pulso.lugar(jogo.m, k)
		_lista.add_child(Ui.fixa(Ui.rot(p[0], 15, Ui.TINTA, true, true), QuadroLugar.TONS.get(p[1], Color("c3b49b")).lightened(0.15)))
	for t in ts.slice(0, 3):
		var ic := TextureRect.new()
		ic.texture = Icone.tex("faisca", 13, Color("ffc94a"))
		ic.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		ic.custom_minimum_size = Vector2(15, 20)
		ic.size_flags_vertical = SIZE_SHRINK_BEGIN
		_lista.add_child(Ui.linha([ic, Ui.cresce(Ui.fixa(Ui.rot(t.titulo, 15, Ui.TINTA, true, true), Color("ffdf9a")))], 7))
	for q in quadros:
		q.apagado = q.id != k
		q.queue_redraw()


func tecla(e: InputEvent) -> bool:
	if e.keycode == KEY_M:
		jogo._fecha_camada()
		return true
	return false


func _draw() -> void:
	var y := Y0
	for i in FILAS.size():
		var h := _alto()
		for s in 6: draw_rect(Rect2(-20, y - s * 2.0, size.x + 40, h + s * 5.0), Color(0, 0, 0, 0.05))
		draw_rect(Rect2(-20, y, size.x + 40, h), Color("1d151a"))
		draw_rect(Rect2(-20, y, size.x + 40, 1), Color(1, 1, 1, 0.14))
		var x := 6.0 + i * 9.0
		while x < size.x:
			for z in [y + 3.0, y + h - 10.0]: draw_style_box(Hud._furo(), Rect2(x, z, 11, 7))
			x += 22.0
		# fotogramas vazios até as bordas, para a película atravessar a sala inteira
		var meus := _pontas.filter(func(p): return absf(p[0].position.y - y - FURO) < 1.0)
		var ini: float = meus[0][0].position.x
		x = ini - VAO - Q
		while x > -Q:
			_vazio(Rect2(x, y + FURO, Q, h - FURO * 2.0))
			x -= Q + VAO
		var ult := quadros.filter(func(q): return absf(q.position.y - y - FURO) < 1.0)
		x = size.x - ini + VAO
		while x < size.x and ult:
			_vazio(Rect2(x, y + FURO, Q, h - FURO * 2.0))
			x += Q + VAO
		y += h + ENTRE
	for p in _pontas:
		var r: Rect2 = p[0]
		var k: Color = Carreteis.ETAPAS[p[1]][2]
		draw_rect(r, k.darkened(0.10))
		draw_set_transform(Vector2(r.get_center().x + 10.0, r.get_center().y), -PI * 0.5)
		var t: String = Carreteis.ETAPAS[p[1]][0].to_upper()
		var w := Ui.titulo.get_string_size(Fala.t(t), HORIZONTAL_ALIGNMENT_LEFT, -1, 28).x
		draw_string(Ui.titulo, Vector2(-w * 0.5, 0), Fala.t(t), HORIZONTAL_ALIGNMENT_LEFT, -1, 28, Color("1c1218"))
		draw_set_transform(Vector2.ZERO)


## Ponta de película: a cruz e os círculos da contagem, quase apagados.
func _vazio(r: Rect2) -> void:
	draw_rect(r, Color("2a1f26"))
	var c := r.get_center()
	var k := Color(1, 0.95, 0.85, 0.07)
	draw_line(Vector2(r.position.x, c.y), Vector2(r.end.x, c.y), k, 1.0)
	draw_line(Vector2(c.x, r.position.y), Vector2(c.x, r.end.y), k, 1.0)
	for q in [30.0, 38.0]: draw_arc(c, q, 0, TAU, 40, k, 1.5, true)
	draw_rect(r, Color(1, 1, 1, 0.05), false, 1.0)
