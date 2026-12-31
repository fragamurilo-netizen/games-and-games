class_name HudCel
extends Control
## A moldura do jogo no celular: em cima, a casa e o caixa; embaixo, as cinco etapas do estúdio e Tudo, com Avançar no meio.
## Na primeira tela ela traz também o Inicio, com o lote, o próximo passo, as produções e o diário.

const ALTO := 58.0
const BAIXO := 66.0
const ETAPAS := [["Estúdio", "casa", Color("e3b04b")], ["Gente", "pessoas", Color("b79af0")], ["Criar", "claquete", Color("35b3a4")], ["Lançar", "bilhete", Color("e0506a")], ["Mundo", "globo", Color("6aa7e0")], ["Tudo", "grade", Color("f7b93a")]]
const N := 5                    ## etapas de verdade; a sexta aba junta todas

var jogo
var m: Mundo
var inicio: InicioCel
var carreteis = null            ## só existe no computador
var _topo: PanelContainer
var _dentro_topo: MarginContainer
var _barra: PanelContainer
var _abas: Array[Aba] = []
var botao: Avancar
var caixa_l: Label
var _caixa_sub: Label
var _ult := 0.0
var _delta := 0.0
var _semana := -1


static func novo(j) -> HudCel:
	var h := HudCel.new()
	h.jogo = j
	h.m = j.m
	h.set_anchors_preset(PRESET_FULL_RECT)
	h.mouse_filter = MOUSE_FILTER_IGNORE
	return h


static func alto() -> float: return ALTO + Cel.topo
static func baixo() -> float: return BAIXO + Cel.pe
func lado() -> float: return 0.0
func recolhe() -> bool: return inicio != null and inicio.recolhe()


func _ready() -> void:
	_ult = m.estudio.caixa
	inicio = InicioCel.novo(jogo)
	add_child(inicio)
	_topo = PanelContainer.new()
	add_child(_topo)
	_topo.set_anchors_and_offsets_preset(PRESET_TOP_WIDE)
	_dentro_topo = MarginContainer.new()
	_topo.add_child(_dentro_topo)
	_barra = PanelContainer.new()
	var s := Ui.caixa(Ui.BARRA, 0)
	s.border_width_top = 1
	s.border_color = Ui.LINHA
	s.shadow_color = Color(0, 0, 0, 0.35)
	s.shadow_size = 8
	_barra.add_theme_stylebox_override("panel", s)
	add_child(_barra)
	var l := BoxContainer.new()
	l.add_theme_constant_override("separation", 0)
	for i in ETAPAS.size():
		if i == 3:
			var vao := Control.new()
			vao.custom_minimum_size.x = 86
			vao.mouse_filter = MOUSE_FILTER_IGNORE
			l.add_child(vao)
		var a := Aba.new()
		a.nome = ETAPAS[i][0]; a.icone = ETAPAS[i][1]; a.cor = ETAPAS[i][2]
		a.acao = etapa.bind(i)
		_abas.append(a)
		l.add_child(Ui.cresce(a))
	_barra.add_child(l)
	botao = Avancar.new()
	botao.hud = self
	add_child(botao)
	resized.connect(_mede)
	_mede()
	atualiza()


func _mede() -> void:
	_topo.offset_bottom = alto()
	_barra.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	_barra.offset_top = -baixo()
	for a in _abas: a.pe = Cel.pe
	botao.size = Vector2(84, 92)
	botao.position = Vector2((size.x - 84.0) * 0.5, size.y - baixo() - 26.0)
	inicio.position = Vector2(0, alto())
	inicio.size = Vector2(size.x, size.y - alto() - baixo())


# ---------------------------------------------------------------- em cima

func _placa(vidro: bool) -> void:
	var s := Ui.caixa(Ui.BARRA if vidro else Color(Ui.BARRA, 0.55), 0)
	s.border_width_bottom = 2 if vidro else 0
	s.border_color = Color("9a6a20") if not Ui.claro else Color("d9b36a")
	_topo.add_theme_stylebox_override("panel", s)


func _monta_topo() -> void:
	Ui.limpar(_dentro_topo)
	for x in [["left", 10], ["right", 10], ["top", 5 + Cel.topo], ["bottom", 5]]: _dentro_topo.add_theme_constant_override("margin_" + x[0], int(x[1]))
	_topo.offset_bottom = alto()
	_topo.custom_minimum_size.y = alto()
	var no_inicio: bool = jogo.local == ""
	_placa(no_inicio)
	var l := Ui.linha([], 8)
	if no_inicio:
		var d: Dictionary = m.estudio.get("marca", {"nome": m.estudio.nome})
		var nome := Ui.corta(Ui.tit(m.estudio.nome.to_upper(), 25))
		var c := Ui.coluna([nome, Pecas.estrelas(float(m.estudio.prestigio), 13.0)], -1)
		c.size_flags_vertical = SIZE_SHRINK_CENTER
		var marca := Emblema.ficha(d if d.get("nome", "") else d.merged({"nome": m.estudio.nome}, true), 42)
		marca.size_flags_vertical = SIZE_SHRINK_CENTER
		l.add_child(Ui.cresce(Ui.clicavel(Ui.linha([marca, Ui.cresce(c)], 9), func(): etapa(0), false, 2)))
	else:
		var volta := Ui.bot_ic("voltar", jogo.recua, "Voltar", 21)
		l.add_child(volta)
		var grupo := ""
		for g in jogo.GRUPOS: if jogo.local in g[1]: grupo = g[0]
		var nome := Ui.corta(Ui.sombreia(Ui.tit(jogo.CURTOS[jogo.local][0], 30)))
		var c := Ui.coluna([Ui.sombreia(Ui.sobretitulo(grupo, Ui.destaque, 11)), nome], -6)
		c.size_flags_vertical = SIZE_SHRINK_CENTER
		l.add_child(Ui.cresce(c))
	l.add_child(_dinheiro())
	if no_inicio: l.add_child(Ui.bot_ic("engrenagem", jogo.menu_pausa, "Salvar, opções e sair", 20))
	else:
		var v: Array = jogo.tela_no.atalhos_cel() if is_instance_valid(jogo.tela_no) else []
		if v:
			var b := Ui.bot_ic("varinha", _fazer_por_mim, "Tarefas que a Lia faz por você aqui", 20)
			l.add_child(b)
	_dentro_topo.add_child(l)


func _dinheiro() -> Control:
	caixa_l = Ui.ao_lado(Ui.tit(m.dinheiro(m.estudio.caixa), 24, Ui.RUIM if m.estudio.caixa < 0.0 else Ui.TINTA))
	_caixa_sub = Ui.ao_lado(Ui.rot("%s%s" % ["+" if _delta > 0.0 else "", m.dinheiro(_delta)] if absf(_delta) > 0.004 else "em caixa", 12, Ui.BOM if _delta > 0.004 else Ui.CINZA))
	var c := Ui.coluna([caixa_l, _caixa_sub], -4)
	c.size_flags_vertical = SIZE_SHRINK_CENTER
	return Ui.clicavel(c, func():
		jogo.estado("escritorio").aba = "contas"
		jogo.ir("escritorio"), false, 5)


## Atalhos do lugar aberto: a Lia faz a tarefa e mostra antes quanto custa.
func _fazer_por_mim() -> void:
	var tela = jogo.tela_no
	var v: Array = tela.atalhos_cel()
	var c := Ui.coluna([], 6)
	for a in v:
		c.add_child(FolhaCel.item(_bolinha("varinha"), a.txt + ("  ·  " + m.dinheiro(a.custo) if a.custo > 0.0 else ""), a.dica, func():
			jogo._fecha_camada()
			tela.usa_cel(a)))
	FolhaCel.abrir(jogo, "Fazer por mim", c, true, null, jogo.CURTOS[jogo.local][0])


static func _bolinha(icone: String, cor := Ui.AMARELO) -> Control:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Ui.caixa(Color(cor, 0.16), 8, 9))
	p.add_child(Icone.no(icone, 22, Ui.sobre_painel(cor)))
	return p


# ---------------------------------------------------------------- as etapas

func etapa(i: int) -> void:
	Ui.destaque = ETAPAS[i][2]
	var av := Assistente.avisos(m)
	var c := Ui.coluna([], 2)
	for g in (range(N) if i >= N else [i]):
		if i >= N: c.add_child(Ui.margem(Ui.sobretitulo(jogo.GRUPOS[g][0], Ui.sobre_painel(ETAPAS[g][2]), 12), 4, 10 if g else 0, 0, 2))
		for k in jogo.GRUPOS[g][1]:
			var p := Pulso.lugar(m, k)
			c.add_child(FolhaCel.item(FolhaCel.quadro(k), jogo.CURTOS[k][0], p[0], func():
				jogo._fecha_camada()
				jogo.ir(k), int(av.get(k, 0)), true, {"bom": Ui.BOM, "ruim": Ui.RUIM}.get(p[1], Ui.CINZA)))
	if i == 0 or i >= N:
		c.add_child(Ui.margem(Ui.separador(), 0, 6, 0, 6))
		c.add_child(FolhaCel.item(_bolinha("busca", Ui.CINZA), "Procurar", "Pessoa, filme, lugar ou comando", func(): jogo._fecha_camada(); jogo.busca()))
	FolhaCel.abrir(jogo, ETAPAS[i][0], c)


# ---------------------------------------------------------------- o que o jogo chama

func atualiza() -> void:
	if m.semana != _semana:
		_delta = m.estudio.caixa - _ult if _semana >= 0 else 0.0
		_semana = m.semana
	_ult = m.estudio.caixa
	_monta_topo()
	var av := Assistente.avisos(m)
	for i in N:
		var n := 0
		for k in jogo.GRUPOS[i][1]: n += int(av.get(k, 0))
		_abas[i].espera = n
		_abas[i].aberta = jogo.local in jogo.GRUPOS[i][1]
		_abas[i].queue_redraw()
	inicio.visible = jogo.local == ""
	if inicio.visible: inicio.atualiza()
	botao.queue_redraw()


func modo(no_lote: bool) -> void: inicio.visible = no_lote


## Onde fica, na barra de baixo, a etapa de um lugar; e o botão que faz o tempo andar.
func alvo(lugar: String) -> Rect2:
	for g in N: if lugar in jogo.GRUPOS[g][1]: return _abas[g].get_global_rect().grow_individual(-3, 4, -3, -Cel.pe - 4)
	return Rect2()


func alvo_tempo() -> Rect2:
	return botao.get_global_rect().grow_individual(-6, 0, -6, -12)


func tic(frac: float) -> void:
	inicio.claquete.anda(frac)
	if botao.pct != frac:
		botao.pct = frac
		botao.queue_redraw()


func marca_veloc(_v: int) -> void:
	botao.queue_redraw()
	inicio.viagem()


func viagem() -> void: inicio.viagem()


## Uma etapa na barra de baixo.
class Aba extends Control:
	var nome := ""
	var icone := ""
	var cor := Color.WHITE
	var espera := 0
	var aberta := false
	var pe := 0.0
	var acao := Callable()
	var _t := 0.0

	func _init() -> void:
		size_flags_vertical = SIZE_EXPAND_FILL
		focus_mode = FOCUS_ALL

	func _gui_input(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
			_t = 1.0 if e.pressed else 0.0
			queue_redraw()
		if Ui.tocou(e) or e.is_action_pressed("ui_accept"):
			accept_event()
			Sons.toque("passa")
			acao.call()

	func _draw() -> void:
		var c := Ui.sobre_painel(cor) if aberta or _t > 0.0 else Ui.CINZA
		var meio := size.x * 0.5
		if aberta: draw_style_box(Ui.caixa(Color(cor, 0.9), 2), Rect2(meio - 17, 0, 34, 3))
		draw_texture_rect(Icone.tex(icone, 25, c), Rect2(meio - 12.5, 11, 25, 25), false)
		var tam := 13 if Ui.forte.get_string_size(Fala.t(nome), HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x <= size.x - 2.0 else 11
		draw_string(Ui.forte, Vector2(0, 54), Fala.t(nome), HORIZONTAL_ALIGNMENT_CENTER, size.x, tam, Ui.TINTA if aberta else Ui.CINZA)
		if espera > 0:
			var t := str(espera)
			var w := maxf(19.0, Ui.forte.get_string_size(Fala.t(t), HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + 10.0)
			var s := StyleBoxFlat.new()
			s.bg_color = Ui.AMARELO
			s.set_corner_radius_all(10)
			draw_style_box(s, Rect2(meio + 6, 5, w, 19))
			draw_string(Ui.forte, Vector2(meio + 6, 19), Fala.t(t), HORIZONTAL_ALIGNMENT_CENTER, w, 12, Ui.ESCURO)


## O botão do meio. Na primeira tela solta o tempo e, com ele correndo, pausa; nos lugares, leva de volta ao começo.
class Avancar extends Control:
	var hud
	var pct := 0.0
	var _aperto := 0.0
	var _desde := 0

	func _init() -> void:
		focus_mode = FOCUS_ALL
		tooltip_text = "Avança até acontecer algo importante. A folhinha ao lado da data escolhe outro prazo."

	func _gui_input(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
			_aperto = 1.0 if e.pressed else 0.0
			queue_redraw()
		if Ui.tocou(e) or e.is_action_pressed("ui_accept"):
			accept_event()
			usa()

	func usa() -> void:
		var j = hud.jogo
		Cel.treme(18)
		if j.local != "": j.fechar()
		elif j.veloc > 0: j.define_veloc(0)
		else: j.pular()

	func _draw() -> void:
		var c := Vector2(size.x * 0.5, 37.0)
		var r := 35.0 - 2.0 * _aperto
		var casa: bool = hud.jogo.local != ""
		var corre: bool = hud.jogo.veloc > 0
		draw_circle(c + Vector2(0, 3), r + 3.0, Color(0, 0, 0, 0.35), true, -1.0, true)
		draw_circle(c, r + 3.0, Ui.BARRA, true, -1.0, true)
		if casa:
			draw_circle(c, r - 2.0, Ui.BOTAO, true, -1.0, true)
			draw_arc(c, r - 2.0, 0, TAU, 64, Ui.BORDA, 1.5, true)
		else:
			draw_circle(c, r, Color("6b4306"), true, -1.0, true)
			for i in 14:      # placa dourada, da luz para a sombra
				var k := i / 13.0
				draw_circle(c + Vector2(0, -1.0 + k * 1.6), (r - 1.5) * (1.0 - k * 0.30), Color("e09a20").lerp(Color("ffd873"), k), true, -1.0, true)
		if corre: draw_arc(c, r - 3.0, -PI * 0.5, -PI * 0.5 + TAU * clampf(pct, 0.0, 1.0), 64, Color("7a1b2c"), 5.0, true)
		var ic := "casa" if casa else ("pausa" if corre else "pular")
		draw_texture_rect(Icone.tex(ic, 30, Ui.TINTA if casa else Ui.ESCURO), Rect2(c - Vector2(15, 15), Vector2(30, 30)), false)
		draw_string(Ui.forte, Vector2(0, 80), Fala.t("Início" if casa else ("Pausar" if corre else "Avançar")), HORIZONTAL_ALIGNMENT_CENTER, size.x, 13, Ui.TINTA)
