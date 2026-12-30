class_name MesaViagem
extends Control
## A sede escolhida na sala de viagens: o mapa de parede com a linha da última viagem, o fichário de cidades, o calendário com o
## ano e, na mesa, o cartão-postal e a ficha da praça. Até duas cidades ficam presas com alfinete e entram na ficha lado a lado.

const QUADRO := Rect2(330, 60, 1260, 610)     ## miolo do mapa de parede na pintura de 1920 por 1080
const PINOS := [Color("b8352c"), Color("2c6f9a"), Color("3c7a44")]
const TINTA := Color("2a241c")
const CINZA := Color("6b5f4c")
const VERMELHO := Color("a5262e")

var est := {}                  ## {ano, cidade, iso, pinos, local}
var fixa := false              ## com a partida andando, o ano não se escolhe
var ao_mudar := Callable()
var mapa: Mapa
var busca: LineEdit
var _aux := Mundo.new()
var _linhas := []              ## [[id, botão, texto simples da busca], ...]
var _rola: ScrollContainer
var _fichario: PanelContainer
var _calendario: Calendario
var _postais: Control
var _ficha: PanelContainer
var _corpo: VBoxContainer
var _selo: Control
var _alto := 286.0
var _vista := ""


static func nova(estado: Dictionary, prende: Callable, acao := Callable(), ano_fixo := false) -> MesaViagem:
	var x := MesaViagem.new()
	x.est = estado
	x.ao_mudar = acao
	x.fixa = ano_fixo
	x.mouse_filter = MOUSE_FILTER_IGNORE
	if not estado.has("pinos"): estado.pinos = []
	x.mapa = Mapa.novo(100)
	x.mapa.papel = true
	x.mapa.titulo = "ONDE ABRIR AS PORTAS" if not ano_fixo else "A CASA PELO MUNDO"
	x.mapa.clique = func(iso):
		if iso in Sedes.paises(): x.escolher(Sedes.inicial(iso))
	prende.call(x.mapa, QUADRO)
	return x


func _ready() -> void:
	if Ui.cel: return
	_monta_fichario()
	_calendario = Calendario.novo(est, fixa, _muda_ano)
	add_child(_calendario)
	_postais = Control.new()
	_postais.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_postais)
	_corpo = Ui.coluna([], 7)
	_ficha = Pecas.folha(_corpo, 17)
	add_child(_ficha)
	_ficha.minimum_size_changed.connect(_encolhe, CONNECT_DEFERRED)
	_selo = Control.new()
	_selo.mouse_filter = MOUSE_FILTER_IGNORE
	_selo.draw.connect(_carimba)
	add_child(_selo)
	resized.connect(_arruma)
	_arruma()
	_dados()


## No celular: a cidade escolhida, o postal com o carimbo, o calendário e a ficha, um embaixo do outro. O mapa fica parado em cima.
func em_pe(dono: Control, jogo) -> Control:
	if not est.has("pinos"): est.pinos = []
	mapa = Mapa.novo(330)
	mapa.papel = true
	mapa.titulo = ""
	mapa.clique = func(iso): if iso in Sedes.paises(): escolher(Sedes.inicial(iso))
	_troca = Ui.clicavel(Ui.linha([], 10), func(): _lista(dono, jogo), false, 12, Ui.PAINEL)
	_calendario = Calendario.novo(est, fixa, _muda_ano)
	_postais = Control.new()
	_postais.mouse_filter = MOUSE_FILTER_IGNORE
	_postais.custom_minimum_size.y = 236
	_corpo = Ui.coluna([], 9)
	_ficha = Pecas.folha(_corpo, 15)
	_selo = Control.new()
	_selo.mouse_filter = MOUSE_FILTER_IGNORE
	_selo.draw.connect(_carimba)
	_selo.position = Vector2(312, 182)
	_postais.add_child(_selo)
	var c := Ui.coluna([_troca, _postais, Ui.espaco(8), _calendario, Ui.espaco(2), _ficha], 8)
	c.ready.connect(_dados)
	return c


var _troca: Control
func _lista(dono: Control, jogo) -> void:
	var bs := []
	var folha: FolhaCel
	var q := LineEdit.new()
	q.placeholder_text = "Procurar cidade ou país"
	q.clear_button_enabled = true
	var l := Ui.coluna([], 4)
	var c := Ui.coluna([q, l], 10)
	folha = FolhaCel.sobre(dono, jogo, "Onde abrir as portas", c)
	var ids: Array = Sedes.cidades().keys()
	ids.sort_custom(func(a, b): return (a.begins_with(Sedes.REGIONAIS) as int) * 2 + int(Banco.simples(_nome(a)) > Banco.simples(_nome(b))) < (b.begins_with(Sedes.REGIONAIS) as int) * 2 + int(Banco.simples(_nome(b)) > Banco.simples(_nome(a))))
	var regiao := false
	for id in ids:
		if id.begins_with(Sedes.REGIONAIS) and not regiao:
			regiao = true
			l.add_child(Ui.margem(Ui.rot("Um país inteiro", 15, Ui.CINZA, true), 4, 10, 0, 2))
		var iso: String = Sedes.cidades()[id].iso
		var x := Ui.clicavel(Ui.linha([Bandeira.no(iso, 18), Ui.cresce(Ui.rot(_nome(id), 17, Ui.TINTA, true)), Ui.rot("" if regiao else Banco.pais(iso), 14, Ui.CINZA)], 11), func():
			escolher(id)
			folha.fecha(), id == est.cidade, 11, Color(Ui.PAINEL2, 0.55))
		bs.append([x, Banco.simples(_nome(id) + " " + Banco.pais(iso))])
		l.add_child(x)
	q.text_changed.connect(func(t):
		var s := Banco.simples(t.strip_edges())
		for x in bs: x[0].visible = s == "" or x[1].contains(s))
	folha._mede()


func _mostra_troca() -> void:
	var l: Control = _troca.find_children("*", "BoxContainer", true, false)[0]
	Ui.limpar(l)
	var iso: String = Sedes.cidades()[est.cidade].iso
	for x in [Bandeira.no(iso, 24), Ui.cresce(Ui.coluna([Ui.rot(_nome(est.cidade), 19, Ui.TINTA, true), Ui.rot(Banco.pais(iso), 14, Ui.CINZA)], -1)), Ui.rot("Trocar", 15, Ui.sobre_painel(Ui.destaque), true), Icone.no("avante", 16, Ui.APAGADO)]: l.add_child(x)


## O que é da parede segue o mapa pintado; o que é da mesa fica entre ele e a barra do pé.
func _arruma() -> void:
	if size.x < 10.0: return
	var s := maxf(size.x / 1920.0, size.y / 1080.0)
	var q := Rect2((size - Vector2(1920, 1080) * s) * 0.5 + QUADRO.position * s, QUADRO.size * s)
	var pe := size.y - 70.0
	mapa.folga = maxf(0.0, 64.0 - q.position.y)
	mapa.queue_redraw()
	var w := clampf(q.position.x - 44.0, 200.0, 280.0)
	_fichario.position = Vector2(maxf(20.0, q.position.x - 24.0 - w), 82)   # em janela quadrada a parede acaba antes
	_fichario.size = Vector2(w, 318)
	_calendario.position = Vector2(minf(q.end.x + 24.0, size.x - 20.0 - w), 82)
	_calendario.larg = w
	_calendario.encolhe()
	var y0 := minf(q.end.y - 10.0, pe - 286.0)
	_postais.position = Vector2(q.position.x + 62.0, y0 + 30.0)
	_ficha.position = Vector2(q.position.x + 432.0, y0)
	_alto = minf(pe - y0, 330.0)
	_encolhe()
	_selo.position = _ficha.position + Vector2(492.0, _alto - 68.0)


## Texto que quebra linha estica a folha antes de saber a largura; depois ela volta à medida da mesa.
func _encolhe() -> void:
	_ficha.size = Vector2(690 if est.pinos.size() > 1 else 566, _alto)


func _muda_ano(n: int) -> void:
	est.ano = clampi(n, Mundo.ANO_MIN, Mundo.ANO_MAX)
	_dados()


func escolher(id: String) -> void:
	if not Sedes.cidades().has(id): return
	var de: Dictionary = Sedes.cidades()[est.cidade]
	var para: Dictionary = Sedes.cidades()[id]
	var outra: bool = est.cidade != id
	if outra: mapa.viaja(Vector2(de.lat, de.lon), Vector2(para.lat, para.lon))
	est.cidade = id
	est.iso = para.iso
	_dados()
	if not outra: return
	Sons.toque("carimbo", 0.6)
	if Ui.calmo: return
	_selo.scale = Vector2.ONE * 1.9
	_selo.modulate.a = 0.0
	var t := _selo.create_tween().set_parallel()
	t.tween_property(_selo, "scale", Vector2.ONE, 0.16).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	t.tween_property(_selo, "modulate:a", 1.0, 0.1)


## Carimbo redondo de entrada, sobre o canto da ficha.
func _carimba() -> void:
	var a := Color(VERMELHO, 0.66)
	var nome := _nome(est.cidade).to_upper()
	_selo.draw_set_transform(Vector2.ZERO, -0.21)
	_selo.draw_arc(Vector2.ZERO, 57, 0, TAU, 64, a, 3.0, true)
	_selo.draw_arc(Vector2.ZERO, 50, 0, TAU, 64, a, 1.2, true)
	var tam := 23
	while tam > 10 and Ui.titulo.get_string_size(Fala.t(nome), HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x > 92: tam -= 1
	_selo.draw_string(Ui.titulo, Vector2(-60, tam * 0.38), Fala.t(nome), HORIZONTAL_ALIGNMENT_CENTER, 120, tam, a)
	_selo.draw_string(Ui.forte, Vector2(-60, -21), Fala.t("SEDE" if not fixa else "MATRIZ"), HORIZONTAL_ALIGNMENT_CENTER, 120, 11, a)
	_selo.draw_string(Ui.forte, Vector2(-60, 32), str(int(est.ano)), HORIZONTAL_ALIGNMENT_CENTER, 120, 13, a)
	for x in [-1.0, 1.0]: _selo.draw_line(Vector2(-34, 15 * x), Vector2(34, 15 * x), a, 1.0, true)
	_selo.draw_set_transform(Vector2.ZERO)


# ---------------------------------------------------------------- fichário

func _monta_fichario() -> void:
	busca = LineEdit.new()
	busca.placeholder_text = "Procurar cidade ou país"
	busca.clear_button_enabled = true
	busca.text = est.get("busca", "")
	for e in ["normal", "focus"]:
		var s := Ui.caixa(Color("fffaf0"), 2, 6, VERMELHO if e == "focus" else Color("b9a57e"))
		busca.add_theme_stylebox_override(e, s)
	busca.add_theme_color_override("font_color", TINTA)
	busca.add_theme_color_override("font_placeholder_color", Color(CINZA, 0.8))
	busca.add_theme_color_override("caret_color", TINTA)
	busca.add_theme_color_override("clear_button_color", CINZA)
	busca.add_theme_font_size_override("font_size", 15)
	busca.text_changed.connect(func(t): est.busca = t; _filtra())
	busca.text_submitted.connect(func(_t):
		for x in _linhas:
			if x[1].visible:
				escolher(x[0])
				return)
	var l := Ui.coluna([], 0)
	var ids: Array = Sedes.cidades().keys()
	var cidades := ids.filter(func(id): return not id.begins_with(Sedes.REGIONAIS))
	var paises := ids.filter(func(id): return id.begins_with(Sedes.REGIONAIS))
	cidades.sort_custom(func(a, b): return Banco.simples(Sedes.nome(a)) < Banco.simples(Sedes.nome(b)))
	paises.sort_custom(func(a, b): return Banco.simples(Sedes.nome(a)) < Banco.simples(Sedes.nome(b)))
	for g in [["Cidades", cidades], ["Um país inteiro", paises]]:
		l.add_child(Ui.margem(Ui.fixa(Pecas.maquina_forte(g[0], 13, VERMELHO), VERMELHO), 4, 8 if g[0] != "Cidades" else 0, 0, 2))
		for id in g[1]:
			var b := _linha(id)
			_linhas.append([id, b, Banco.simples(Sedes.nome(id) + " " + Banco.pais(Sedes.cidades()[id].iso))])
			l.add_child(b)
	_rola = Ui.rola(l)
	_fichario = Pecas.folha(Ui.coluna([busca, Ui.enche(_rola)], 8), 12, Color("f1e6cb"))
	_fichario.draw.connect(_percevejo)
	add_child(_fichario)
	_filtra()


func _percevejo() -> void:
	var c := Vector2(_fichario.size.x * 0.5, 2.0)
	_fichario.draw_circle(c + Vector2(2, 3), 7.0, Color(0, 0, 0, 0.35), true, -1, true)
	_fichario.draw_circle(c, 7.0, Color("c79a3a"), true, -1, true)
	_fichario.draw_circle(c - Vector2(2, 2), 2.4, Color(1, 1, 1, 0.75), true, -1, true)


func _linha(id: String) -> Button:
	var c: Dictionary = Sedes.cidades()[id]
	var b := Button.new()
	b.flat = false
	b.text = Banco.pais(c.iso) if id.begins_with(Sedes.REGIONAIS) else c.nome
	b.icon = Bandeira.tex(c.iso)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.clip_text = true
	b.focus_mode = FOCUS_CLICK
	b.add_theme_constant_override("icon_max_width", 21)
	b.add_theme_constant_override("h_separation", 8)
	b.add_theme_font_size_override("font_size", 14)
	for k in ["icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_focus_color", "icon_hover_pressed_color"]: b.add_theme_color_override(k, Color.WHITE)
	b.tooltip_text = "%s, %s" % [c.nome, Banco.pais(c.iso)] if not id.begins_with(Sedes.REGIONAIS) else "%s, para uma cidade fora da lista" % Banco.pais(c.iso)
	b.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	b.pressed.connect(escolher.bind(id))
	return b


func _pinta_linhas() -> void:
	for x in _linhas:
		var sim: bool = x[0] == est.cidade
		for e in ["normal", "hover", "pressed", "focus"]:
			var s := Ui.caixa(Color(VERMELHO, 0.92) if sim else Color(TINTA, 0.0 if e in ["normal", "focus"] else 0.10), 2, 0)
			s.content_margin_left = 6; s.content_margin_right = 4; s.content_margin_top = 3; s.content_margin_bottom = 3
			x[1].add_theme_stylebox_override(e, s)
		for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]: x[1].add_theme_color_override(c, Color("fff6e2") if sim else TINTA)
		if sim and _vista != x[0] and x[1].visible:
			_vista = x[0]
			_ao_meio.call_deferred(x[1])


## Deixa a cidade escolhida no meio da lista. A lista só tem medida depois do primeiro quadro.
func _ao_meio(b: Button) -> void:
	await get_tree().process_frame
	if is_instance_valid(b) and is_instance_valid(_rola) and not _rola.get_global_rect().encloses(b.get_global_rect()): _rola.scroll_vertical = int(b.position.y - _rola.size.y * 0.5 + b.size.y)


func _filtra() -> void:
	var q := Banco.simples(busca.text.strip_edges())
	for x in _linhas: x[1].visible = q == "" or x[2].contains(q)


# ---------------------------------------------------------------- mapa, postais e ficha

func _dados() -> void:
	var z: Dictionary = Sedes.cidades()[est.cidade]
	est.pinos.erase(est.cidade)
	mapa.marcas = []
	mapa.cores = {}
	for i in Sedes.paises(): mapa.cores[i] = Color("cfa565")
	var ids: Array = [est.cidade] + est.pinos
	for k in Sedes.cidades():
		if k in ids or k.begins_with(Sedes.REGIONAIS): continue
		var l: Dictionary = Sedes.cidades()[k]
		mapa.marcas.append({"lat": l.lat, "lon": l.lon, "txt": "%s\n%s" % [l.nome, Banco.pais(l.iso)], "cor": Color("d9a93c"), "r": 3.6, "acao": escolher.bind(k)})
	for i in range(ids.size() - 1, -1, -1):
		var l: Dictionary = Sedes.cidades()[ids[i]]
		mapa.cores[l.iso] = Color("cfa565").lerp(PINOS[i].lightened(0.12), 0.62)
		mapa.marcas.append({"lat": l.lat, "lon": l.lon, "cor": PINOS[i], "r": 7.0 if i == 0 else 5.6, "etiqueta": _nome(ids[i]), "txt": "", "acao": escolher.bind(ids[i])})
	mapa._marca = -1
	mapa.queue_redraw()
	_calendario.mostra(est.ano)
	if _troca: _mostra_troca()
	_pinta_linhas()
	_monta_postais(ids)
	Ui.limpar(_corpo)
	_selo.visible = ids.size() == 1
	_selo.queue_redraw()
	if ids.size() == 1: _uma(z)
	else: _lado_a_lado(ids)
	if ao_mudar.is_valid(): ao_mudar.call()


static func arte(id: String) -> String:
	if Postal.LUGARES.has(id): return id
	for l in Banco.locacoes: if l.iso == Sedes.cidades()[id].iso and Postal.LUGARES.has(l.id): return l.id
	return ""


func _monta_postais(ids: Array) -> void:
	for x in _postais.get_children(): if x != _selo: _postais.remove_child(x); x.queue_free()
	for i in range(ids.size() - 1, -1, -1):
		var id: String = ids[i]
		var l: Dictionary = Sedes.cidades()[id]
		var nome := _nome(id)
		var a := arte(id)
		var w := 326.0 if i == 0 else 214.0
		if Ui.cel: w = 300.0 if ids.size() == 1 else (222.0 if i == 0 else 190.0)
		var c: Control = load("res://scripts/ui/tela_viagens.gd").cartao(a, nome, w, l.iso, 0, est.ano) if a else _sem_foto(l.iso, nome, w)
		c.rotation_degrees = [-2.4, 5.0, -6.5][i]
		c.position = [Vector2(0, 0), Vector2(-122, -46), Vector2(176, -152)][i]
		if Ui.cel: c.position = Vector2(34, 18) if ids.size() == 1 else [Vector2(6, 22), Vector2(184, 44)][i]
		_postais.add_child(c)
		if Ui.cel: _postais.move_child(_selo, -1)


## País sem lugar desenhado: a bandeira ocupa o cartão.
func _sem_foto(iso: String, nome: String, w: float) -> Control:
	var t := TextureRect.new()
	t.texture = Bandeira.tex(iso)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	t.custom_minimum_size = Vector2(w, w * 2.0 / 3.0)
	t.modulate = Color(0.93, 0.9, 0.84)
	var l := Ui.fixa(Pecas.fonte(Ui.rot(nome, int(w * 0.1)), "Lobster"), Color.WHITE)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	l.add_theme_constant_override("shadow_outline_size", 7)
	t.add_child(l)
	l.set_anchors_and_offsets_preset(PRESET_BOTTOM_LEFT, PRESET_MODE_MINSIZE, 10)
	l.grow_vertical = GROW_DIRECTION_BEGIN
	return Pecas.folha(t, 6, Color("fbf8f0"))


func _valor(v: float, iso: String) -> String:
	return Sedes.valor(_aux, v, iso, est.ano, est.get("local", false))


static func _milhar(n: int) -> String:
	var t := str(n)
	return t if n < 1000 else t.left(-3) + "." + t.right(3)


static func _nome(id: String) -> String:
	return Banco.pais(Sedes.cidades()[id].iso) if id.begins_with(Sedes.REGIONAIS) else Sedes.nome(id)


func _moeda(ids: Array) -> Control:
	if not ids.any(func(id): return Sedes.cambio(Sedes.cidades()[id].iso, est.ano) > 0): return null
	return Cabine.tiras([[false, "US$"], [true, "Moeda local"]], est.get("local", false), func(v):
		est.local = v
		_dados.call_deferred())


func _uma(c: Dictionary) -> void:
	var z := Sedes.ficha(est.cidade, est.ano)
	var topo := Ui.linha([Bandeira.no(z.iso, 21), Ui.cresce(Ui.corta(Pecas.maquina_forte(_nome(est.cidade), 23)))], 10)
	var mo := _moeda([est.cidade])
	if mo: topo.add_child(mo)
	var comparar := Pecas.bot_papel("Fixar e comparar", func():
		est.pinos.append(est.cidade)
		if est.pinos.size() > (1 if Ui.cel else 2): est.pinos.pop_front()
		_escolhe_outra())
	comparar.add_theme_font_size_override("font_size", 13)
	comparar.tooltip_text = "Prende esta cidade no mapa. Clique em outra para ver as duas lado a lado."
	topo.add_child(comparar)
	_corpo.add_child(topo)
	_corpo.add_child(Pecas.maquina(c.frase, 14, CINZA))
	var fin := Ui.linha([], 8)
	for par in [["Aluguel por semana", z.aluguel], ["Salário típico, semana", z.folha], ["Diária de rodagem", z.diaria]]:
		fin.add_child(Ui.cresce(Ui.coluna([Pecas.maquina(par[0], 12, CINZA, false), Pecas.maquina_forte(_valor(par[1], z.iso), 20)], -2)))
	_corpo.add_child(fin)
	if est.get("local", false) and Sedes.cambio(z.iso, est.ano) > 0:
		_corpo.add_child(Pecas.maquina("US$ 1 = %s %s em %d" % [Sedes.CAMBIO[z.iso][0], str(Sedes.cambio(z.iso, est.ano)).replace(".", ","), est.ano], 12, CINZA))
	_corpo.add_child(Cabine.Pontos.new())
	var g := Ui.grade(2, [], 18)
	g.add_theme_constant_override("v_separation", 3)
	g.add_child(Ui.cresce(_medida("Infraestrutura", z.infra / 100.0, "%d de 100" % z.infra)))
	g.add_child(Ui.cresce(_medida("Público no mundo", clampf(z.fatia * 3.2, 0.01, 1.0), ("%.1f%%" % (100 * z.fatia)).replace(".", ","))))
	g.add_child(Ui.cresce(_dado("Profissionais", _milhar(z.profissionais))))
	g.add_child(Ui.cresce(_dado("Fala-se", ", ".join(z.linguas.map(func(x): return Banco.lingua(x))))))
	_corpo.add_child(g)
	var tres := Ui.coluna([], 5)
	for par in [["Dinheiro", z.fontes], ["Salas", z.circuitos], ["Depois das salas", z.janelas if z.janelas else "nada ainda: o filme vive e morre no cinema"]]:
		var t := RichTextLabel.new()
		t.bbcode_enabled = true
		t.fit_content = true
		t.scroll_active = false
		t.mouse_filter = MOUSE_FILTER_IGNORE
		t.add_theme_font_override("normal_font", load("res://assets/fontes/CourierPrime.ttf"))
		t.add_theme_font_override("bold_font", load("res://assets/fontes/CourierPrimeBold.ttf"))
		for k in ["normal_font_size", "bold_font_size"]: t.add_theme_font_size_override(k, 13)
		t.add_theme_color_override("default_color", TINTA)
		t.text = "[b]%s[/b]  %s" % [par[0], String(par[1]).to_lower() if par[0] != "Depois das salas" else par[1]]
		tres.add_child(t)
	if Ui.cel: _corpo.add_child(tres)
	else: _corpo.add_child(Ui.linha([Ui.cresce(tres), Ui.larg(Control.new(), 118)], 6))   # o vazio é do carimbo


## Depois de prender, a sede vai para outra cidade parecida: a mais próxima em custo, só para a comparação já aparecer.
func _escolhe_outra() -> void:
	var c: Dictionary = Sedes.cidades()[est.cidade]
	var melhor := ""
	var dif := INF
	for id in Sedes.cidades():
		if id in est.pinos or id.begins_with(Sedes.REGIONAIS): continue
		var x := absf(Sedes.aluguel(id, est.ano) / maxf(Sedes.aluguel(est.cidade, est.ano), 0.000001) - 1.0) + (0.4 if Sedes.cidades()[id].iso == c.iso else 0.0)
		if x < dif:
			dif = x
			melhor = id
	escolher(melhor)


func _dado(nome: String, v: String) -> Control:
	return Ui.linha([Pecas.maquina(nome, 13, CINZA, false), Ui.cresce(Ui.ao_lado(Ui.corta(Pecas.maquina_forte(v, 14))))], 8)


func _medida(nome: String, parte: float, v: String) -> Control:
	var b := Control.new()
	b.custom_minimum_size = Vector2(46, 12)
	b.size_flags_vertical = SIZE_SHRINK_CENTER
	Ui.cresce(b)
	b.draw.connect(func():
		b.draw_rect(Rect2(0, 3, b.size.x, 6), Color(TINTA, 0.14))
		b.draw_rect(Rect2(0, 3, b.size.x * parte, 6), PINOS[1]))
	return Ui.linha([Pecas.maquina(nome, 13, CINZA, false), b, Pecas.maquina_forte(v, 14)], 8)


## Tabela datilografada: uma coluna por cidade, com o melhor número de cada linha sublinhado.
func _lado_a_lado(ids: Array) -> void:
	var fs: Array = ids.map(func(id): return Sedes.ficha(id, est.ano))
	var cab := Ui.linha([Ui.cresce(Pecas.maquina_forte("Lado a lado", 20))], 8)
	var mo := _moeda(ids)
	if mo: cab.add_child(mo)
	_corpo.add_child(cab)
	var g := Ui.grade(ids.size() + 1, [], 12)
	if Ui.cel: Ui.como_esta(g)
	g.add_theme_constant_override("v_separation", 5)
	g.add_child(Ui.larg(Control.new(), 104 if Ui.cel else 132))
	for i in ids.size():
		var c := Ui.coluna([Ui.linha([Bandeira.no(fs[i].iso, 14), Ui.cresce(Ui.corta(Ui.fixa(Pecas.maquina_forte(_nome(ids[i]), 15 if ids.size() > 2 else 17, PINOS[i]), PINOS[i])))], 6)], 3)
		if i > 0:
			var vai := Pecas.bot_papel("Ficar" if Ui.cel else "Ficar aqui", func():
				est.pinos.append(est.cidade)
				est.pinos.erase(ids[i])
				escolher(ids[i]))
			var x := Pecas.bot_papel("×", func(): est.pinos.erase(ids[i]); _dados())
			x.tooltip_text = "Soltar %s" % _nome(ids[i])
			for b in [vai, x]: b.add_theme_font_size_override("font_size", 13)
			c.add_child(Ui.linha([vai, x], 4))
		else: c.add_child(Ui.fixa(Pecas.maquina("sede escolhida", 13, CINZA, false), CINZA))
		g.add_child(Ui.cresce(c))
	for r in [["Aluguel, semana", "aluguel", -1], ["Salário, semana", "folha", -1], ["Diária" if Ui.cel else "Diária de rodagem", "diaria", -1], ["Público" if Ui.cel else "Público no mundo", "fatia", 1], ["Profissionais", "profissionais", 1], ["Infraestrutura", "infra", 1]]:
		g.add_child(Ui.larg(Pecas.maquina(String(r[0]).trim_suffix(", semana") if Ui.cel else r[0], 13, CINZA, Ui.cel), 104 if Ui.cel else 0))
		var melhor: float = fs.map(func(f): return float(f[r[1]]) * r[2]).max()
		for f in fs:
			var v: float = f[r[1]]
			var txt: String = _valor(v, f.iso) if r[2] < 0 else (("%.1f%%" % (100 * v)).replace(".", ",") if r[1] == "fatia" else _milhar(int(v)))
			var sim := is_equal_approx(v * r[2], melhor)
			g.add_child(Ui.cresce(Ui.fixa(Pecas.maquina_forte(txt, 15) if sim else Pecas.maquina(txt, 15, TINTA, false), Color("23683a") if sim else TINTA)))
	_corpo.add_child(g)


# ================================================================ calendário de parede

class Calendario extends PanelContainer:
	var est := {}
	var fixa := false
	var _mudou: Callable
	var _ano: Label
	var _fato: Label
	var _quando: Label
	var _desliza: HSlider
	var _decadas := []
	var larg := 230.0

	static func novo(estado: Dictionary, fixa_: bool, mudou: Callable) -> Calendario:
		var c := Calendario.new()
		c.est = estado
		c.fixa = fixa_
		c._mudou = mudou
		return c

	func _ready() -> void:
		var s := Ui.caixa(Color("f7eed8"), 3, 0)
		s.shadow_color = Color(0, 0, 0, 0.45)
		s.shadow_size = 7
		s.shadow_offset = Vector2(2, 4)
		s.content_margin_left = 14; s.content_margin_right = 14; s.content_margin_top = 44; s.content_margin_bottom = 12
		add_theme_stylebox_override("panel", s)
		_ano = Ui.fixa(Ui.tit("", 92, TINTA), TINTA)
		_ano.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_quando = Ui.fixa(Pecas.maquina_forte("", 13, VERMELHO), VERMELHO)
		_fato = Pecas.maquina("", 14, TINTA)
		_fato.size_flags_vertical = SIZE_EXPAND_FILL
		_fato.clip_text = false
		var c := Ui.coluna([], 6)
		if fixa: c.add_child(_ano)
		else:
			var menos := Pecas.bot_papel("‹", func(): _mudou.call(int(est.ano) - 1))
			var mais := Pecas.bot_papel("›", func(): _mudou.call(int(est.ano) + 1))
			for b in [menos, mais]:
				b.size_flags_vertical = SIZE_SHRINK_CENTER
				b.add_theme_font_size_override("font_size", 22)
			menos.tooltip_text = "Um ano antes"
			mais.tooltip_text = "Um ano depois"
			c.add_child(Ui.linha([menos, Ui.cresce(_ano), mais], 0))
			_desliza = Ui.desliza(est.ano, Mundo.ANO_MIN, Mundo.ANO_MAX, 1, func(v): if int(v) != int(est.ano): _mudou.call(int(v)))
			var trilho := Ui.caixa(Color(TINTA, 0.18), 3)
			trilho.content_margin_top = 3; trilho.content_margin_bottom = 3
			_desliza.add_theme_stylebox_override("slider", trilho)
			for e in ["grabber_area", "grabber_area_highlight"]: _desliza.add_theme_stylebox_override(e, Ui.caixa(VERMELHO, 3))
			var bola := Ui._bolinha(VERMELHO, Color("fffaf0"))
			for e in ["grabber", "grabber_highlight", "grabber_disabled"]: _desliza.add_theme_icon_override(e, bola)
			c.add_child(_desliza)
			var g := Ui.grade(6 if Ui.cel else 4, [], 3)
			if Ui.cel: Ui.como_esta(g)
			g.add_theme_constant_override("v_separation", 2)
			for d in range(1920, 2021, 10) + [Mundo.ANO_MAX]:
				var b := Button.new()
				b.text = str(d) if d % 10 == 0 else "hoje"
				b.add_theme_font_size_override("font_size", 13)
				b.pressed.connect(func(): _mudou.call(d))
				b.mouse_default_cursor_shape = CURSOR_POINTING_HAND
				_decadas.append([d, b])
				g.add_child(Ui.cresce(b))
			c.add_child(g)
		c.add_child(Cabine.Pontos.new())
		c.add_child(_quando)
		c.add_child(_fato)
		add_child(c)
		mouse_filter = MOUSE_FILTER_STOP
		minimum_size_changed.connect(encolhe, CONNECT_DEFERRED)

	## A folha tem a altura do que está escrito nela.
	func encolhe() -> void:
		if Ui.cel: return
		size = Vector2(larg, 0)

	func _gui_input(e: InputEvent) -> void:
		if fixa or not (e is InputEventMouseButton and e.pressed): return
		if e.button_index == MOUSE_BUTTON_WHEEL_UP: _mudou.call(int(est.ano) + 1)
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN: _mudou.call(int(est.ano) - 1)

	func mostra(ano: int) -> void:
		_ano.text = str(ano)
		if _desliza: _desliza.set_value_no_signal(ano)
		var achou := 0
		for k in Banco.publico.marcos: if int(k) <= ano and int(k) > achou: achou = int(k)
		_quando.text = "NAQUELE ANO" if achou == ano else ("EM %d" % achou if achou else "ANTES DE TUDO")
		_fato.text = Banco.publico.marcos[str(achou)] if achou else "O cinema ainda é mudo, e quase tudo está por inventar."
		for x in _decadas:
			var sim: bool = ano == x[0] if x[0] == Mundo.ANO_MAX else (ano >= x[0] and ano < x[0] + 10 and ano != Mundo.ANO_MAX)
			for e in ["normal", "hover", "pressed", "focus"]:
				var s := Ui.caixa(VERMELHO if sim else Color(TINTA, 0.0 if e in ["normal", "focus"] else 0.1), 2, 0)
				s.content_margin_top = 9 if Ui.cel else 3; s.content_margin_bottom = 9 if Ui.cel else 3
				x[1].add_theme_stylebox_override(e, s)
			for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]: x[1].add_theme_color_override(c, Color("fff6e2") if sim else CINZA)

	func _draw() -> void:
		draw_style_box(Ui.caixa(VERMELHO, 3), Rect2(0, 0, size.x, 32))
		draw_rect(Rect2(0, 28, size.x, 4), VERMELHO)
		for i in 3: draw_line(Vector2(3, size.y + 2 + i * 2), Vector2(size.x - 3, size.y + 2 + i * 2), Color("d8cba8").darkened(i * 0.12), 1.6)
		var f: Font = load("res://assets/fontes/CourierPrimeBold.ttf")
		draw_string(f, Vector2(0, 21), Fala.t("A HISTÓRIA COMEÇA EM" if not fixa else "HOJE"), HORIZONTAL_ALIGNMENT_CENTER, size.x, 14, Color("fff0d8"))
		for x in [0.2, 0.8]:
			var c := Vector2(size.x * x, 1.0)
			draw_circle(c + Vector2(0, 5), 5.0, Color("5c1016"), true, -1, true)
			draw_line(c + Vector2(0, -11), c + Vector2(0, 5), Color("6f6f76"), 5.0, true)
			draw_line(c + Vector2(-1, -10), c + Vector2(-1, 4), Color("d7d7de"), 2.0, true)
