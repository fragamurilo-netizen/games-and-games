class_name Noite
extends Control
## Uma noite especial em tela cheia: o palco isométrico à esquerda, o que está acontecendo à direita, e um roteiro de passos que
## anda sozinho ou no clique. As contas já foram feitas pela simulação: aqui só se revela o que ela decidiu.

const LADO := 452.0

var jogo
var m: Mundo
var p: Dictionary
var cena: CenaIso
var brilho: Brilhos
var lado: VBoxContainer        ## o miolo da coluna da direita
var pe: BoxContainer          ## botões
var passos := []               ## [[segundos até o próximo, Callable], ...]
var no := -1
var falta := 0.0
var acabou := false
var pular := "Pular a noite"
var _vozes: Array[AudioStreamPlayer] = []


func _init() -> void:
	theme = Ui.no_escuro(Ui.tema)
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP


func comeca(jogo_, p_: Dictionary) -> Noite:
	return Ui.no_escuro(_abre_noite.bind(jogo_, p_))


func _abre_noite(jogo_, p_: Dictionary) -> Noite:
	jogo = jogo_
	m = jogo.m
	p = p_
	var ceu := TextureRect.new()
	var g := GradientTexture2D.new()
	g.gradient = Gradient.new()
	var cs := ceu_cores()
	g.gradient.set_color(0, cs[0])
	g.gradient.set_color(1, cs[1])
	g.fill_to = Vector2(0, 1)
	ceu.texture = g
	ceu.set_anchors_preset(PRESET_FULL_RECT)
	add_child(ceu)
	cena = CenaIso.new()
	cena.solar = Solar.ligado()
	cena.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(cena)
	brilho = Brilhos.new()
	add_child(brilho)
	var pn := PanelContainer.new()
	pn.add_theme_stylebox_override("panel", Ui.caixa(Color("12151c"), 0, 26))
	pn.set_anchors_preset(PRESET_RIGHT_WIDE)
	pn.offset_left = -LADO
	add_child(pn)
	lado = Ui.coluna([], 12)
	pe = Ui.linha([], 10)
	if Ui.cel: _painel_cel(pn)
	else: pn.add_child(Ui.coluna([Ui.enche(lado), pe], 14))
	for i in 5:
		var v := AudioStreamPlayer.new()
		v.bus = Sons.canal("Cena")
		add_child(v)
		_vozes.append(v)
	Trilha.cala(self)
	monta()
	segue()
	return self


## Celular: o palco em cima e o que acontece embaixo, com os botões presos no pé.
const PARTE := 0.56           ## altura da tela que fica com o painel
var _rolo: ScrollContainer
func _painel_cel(pn: PanelContainer) -> void:
	var s := Ui.caixa(Color("12151c"), 0, 0)
	s.corner_radius_top_left = 22
	s.corner_radius_top_right = 22
	s.shadow_color = Color(0, 0, 0, 0.5)
	s.shadow_size = 16
	pn.add_theme_stylebox_override("panel", s)
	pn.set_anchors_preset(PRESET_FULL_RECT)
	pn.anchor_top = 1.0 - PARTE
	pn.offset_left = 0
	_rolo = ScrollContainer.new()
	_rolo.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_rolo.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_rolo.size_flags_vertical = SIZE_EXPAND_FILL
	lado.size_flags_horizontal = SIZE_EXPAND_FILL
	lado.size_flags_vertical = SIZE_EXPAND_FILL
	_rolo.add_child(lado)
	pn.add_child(Ui.margem(Ui.coluna([_rolo, pe], 10), 18, 18, 18, int(Cel.pe) + 12))
	lado.minimum_size_changed.connect(_encaixa_cel, CONNECT_DEFERRED)
	resized.connect(_encaixa_cel)


func _encaixa_cel() -> void:
	Cel.cabe(lado, size.x - 36.0)
	for b in pe.get_children(): if b is Button: b.size_flags_horizontal = SIZE_EXPAND_FILL
	for b in pe.get_children(): if not b is Button: b.visible = false


func ceu_cores() -> Array:
	return [Color("070a18"), Color("2a2140")]


## Cada noite monta o palco e enche a lista de passos.
func monta() -> void:
	pass


func passo(seg: float, faz: Callable) -> void:
	passos.append([seg, faz])


func segue() -> void:
	if acabou: return
	no += 1
	if no >= passos.size():
		Ui.no_escuro(fim)
		return
	falta = passos[no][0]
	Ui.no_escuro(passos[no][1])
	_botoes()


func _botoes() -> void:
	Ui.limpar(pe)
	if acabou: return
	Ui.no_escuro(func():
		pe.add_child(Ui.bot_ic("avante", segue, "Ir para o próximo momento", 18, "Avançar"))
		pe.add_child(Ui.espaco())
		pe.add_child(Ui.bot(pular, pula)))
	if Ui.cel: _encaixa_cel()


## Vai direto ao fim. Quem monta a noite cuida para que o fim mostre tudo sozinho.
func pula() -> void:
	no = passos.size()
	Ui.no_escuro(fim)


func fim() -> void:
	if acabou: return
	acabou = true
	Ui.limpar(pe)
	Ui.no_escuro(func(): for b in saidas(): pe.add_child(b))
	if Ui.cel: _encaixa_cel()


func saidas() -> Array:
	return [Ui.espaco(), Ui.bot("Continuar", fecha, true)]


func fecha(lugar := "") -> void:
	jogo.avisar(m.decidir(0))
	m.salvar()
	jogo.atualizar()
	if lugar != "": jogo.ir(lugar)


func _process(dt: float) -> void:
	if acabou or no < 0: return
	falta -= dt
	if falta <= 0.0: segue()


func som(n: String, vol := -8.0, tom := 1.0) -> void:
	for v in _vozes:
		if v.playing: continue
		v.stream = Som.amostra(n)
		v.volume_db = vol
		v.pitch_scale = tom
		v.play()
		return


func acorde(notas: Array, inst := "cordas", vol := -12.0) -> void:
	for n in notas: som(inst, vol, pow(2.0, n / 12.0))


## Troca o miolo da coluna, com uma entrada curta.
func mostra(c: Control, onde: Container = null) -> void:
	if onde == null: onde = lado
	Ui.limpar(onde)
	onde.add_child(c)
	c.modulate.a = 0.0
	create_tween().tween_property(c, "modulate:a", 1.0, 0.25)


## Número que sobe até o valor.
func conta(l: Label, ate: float, fmt: Callable, seg := 1.6) -> void:
	create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT).tween_method(func(v): l.text = fmt.call(v), 0.0, ate, seg)


## Ponto do chão (metros) na tela, para flash e confete.
func na_tela(x: float, y: float, z := 0.0) -> Vector2:
	return cena.palco.position + CenaIso.tela(x, y, z) * cena.zoom


func enquadra(x: float, y: float, z: float, zoom: float, ja := false) -> void:
	cena.zoom_max = 3.0
	if Ui.cel:
		zoom *= 0.62
		cena.zoom_min = minf(cena.zoom_min, zoom)
		cena.centra(CenaIso.tela(x, y, z) + Vector2(0, size.y * PARTE * 0.5 / zoom), zoom, ja)
		return
	cena.centra(CenaIso.tela(x, y, z) + Vector2(LADO * 0.5 / zoom, 0), zoom, ja)


## Pessoa da partida vestida para a festa. Sem aparência conhecida, devolve nulo e a cena segue sem o boneco.
func boneco(id: String, x: float, y: float, semente := 0) -> Figurante:
	var q := m.pessoa(id)
	var fi := Figurino.ficha(q, m.ano())
	if fi.is_empty(): return null
	var r := RandomNumberGenerator.new()
	r.seed = hash([id, semente])
	return cena.anda(Figurante.fino(fi, {"idade": Figurino.idade(q, m.ano()), "roupa": Figurino.gala(fi, r), "fiel": true}, x, y))


## Gente inventada para encher a plateia: poucos moldes, muitas cópias.
func plateia(n: int, gala: bool) -> Figurante:
	var r := RandomNumberGenerator.new()
	r.seed = 400 + n
	var fi := Fisico.sortear(r)
	var ro: String = Figurino.gala(fi, r) if gala else (["vestido", "vestido_flor", "blazer", "camisa"] if fi.fem > 0.5 else ["terno_cinza", "camisa", "sobretudo", "colete"] if m.ano() < 1967 else ["camiseta", "camisa", "moletom", "couro"])[n % 4]
	return cena.anda(Figurante.fino(fi, {"idade": 20 + n * 3 % 38, "roupa": ro}, 0, 0, 60.0))


## Poça de luz no chão, sempre acesa.
func poca(x: float, y: float, raio: float, cor: Color) -> Sprite2D:
	var s := Sprite2D.new()
	var g := GradientTexture2D.new()
	g.gradient = Gradient.new()
	g.gradient.set_color(0, cor)
	g.gradient.set_color(1, Color(cor, 0.0))
	g.fill = GradientTexture2D.FILL_RADIAL
	g.fill_from = Vector2(0.5, 0.5)
	g.fill_to = Vector2(1.0, 0.5)
	g.width = 256
	g.height = 256
	s.texture = g
	s.position = CenaIso.tela(x, y)
	s.scale = Vector2(raio * CenaIso.ESC / 128.0, raio * CenaIso.ESC / 256.0)
	s.material = CenaIso._soma
	cena.chao.add_child(s)
	return s


func cabeca(titulo: String, sub: String) -> Control:
	var t := Ui.tit(titulo, 32 if Ui.cel else 40)
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t.max_lines_visible = 2
	return Ui.coluna([t, Ui.rot(sub, 15, Ui.CINZA, false, true)], 0)
