class_name Folhinha
extends Control
## A folha do ano na sala de produção: o que passou está riscado à caneta e o que vem, marcado com hora.
## Escolher uma semana estica o barbante até ela; a ficha ao lado leva o tempo até lá ou abre a lata que volta.

const TINTA := Color("2a211a")
const CINZA := Color("6b5b46")
const VERMELHO := Color("b3261e")
const CANETA := Color("27406f")
const CREME := Color("f7ecd5")
const QUADRO := Rect2(262, 20, 890, 712)                             ## o quadro de cortiça, na página de 1600 por 900
const FICHA := Rect2(1168, 26, 416, 704)
const DENTRO := Rect2(52.0 / 1200.0, 40.0 / 960.0, 1096.0 / 1200.0, 868.0 / 960.0)   ## a folha dentro do quadro pintado
const MESA := 750.0                                                  ## onde o aparador começa
const LATA := Vector2(224, 50)
const ESTACOES := {"Começo do ano": "t_comeco", "Antes do verão": "t_primavera", "Verão no hemisfério norte": "t_verao", "Baixa de setembro": "t_setembro", "Outono dos festivais": "t_outono", "Festas de fim de ano": "t_festas"}

var jogo
var m: Mundo
var ano := 0
var sel := 0                   ## semana escolhida, contada desde o começo da partida
var copias := {}               ## semana -> cópia guardada
var marcas := {}               ## semana -> o que cai nela, no ano à vista
var _sala: SalaPintada
var _quadro: TextureRect
var _folha: Folha
var _fio: Fio
var _ficha: PanelContainer
var _corpo: VBoxContainer
var _placa: Control
var _latas: Array[Lata] = []
var _canhotos: Array[Canhoto] = []


static func abrir(j, semana := -99999, latas := {}) -> Folhinha:
	j.define_veloc(0)
	var s := SalaPintada.abrir(j, "producao", true)
	var f := Folhinha.new()
	f.jogo = j
	f.m = j.m
	f._sala = s
	f.sel = j.m.semana if semana == -99999 else semana
	f.copias = latas.duplicate()
	if Ui.cel:
		f._monta_cel()
		Sons.toque("papel")
		return f
	s.pagina.add_child(f)
	f.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	f.mouse_filter = MOUSE_FILTER_IGNORE
	s.tecla = f.tecla
	s.pe([Ui.bot("Voltar ao jogo", j._fecha_camada), Ui.rot("Setas escolhem a semana, Enter confirma, Page Up e Page Down trocam o ano.", 14, Ui.CINZA), Ui.espaco(), Ui.bot("Opções de tempo", j.opcoes.bind("tempo")), Ui.bot("Pausa", j.menu_pausa)])
	f._monta()
	for b in s.pagina.find_children("*", "BaseButton", true, false): b.focus_mode = FOCUS_NONE   # as setas são da folha
	Sons.toque("papel")
	return f


func _monta() -> void:
	if copias.is_empty():
		for x in Opcoes.copias(m): copias[int(x.semana)] = x
		var futuro := Opcoes.adiante(m)
		if futuro: copias[int(futuro.semana)] = futuro
	_quadro = TextureRect.new()
	_quadro.texture = Telao.pintura("folhinha", true)
	_quadro.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_quadro.stretch_mode = TextureRect.STRETCH_SCALE
	_quadro.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_quadro)
	_folha = Folha.new()
	_folha.f = self
	add_child(_folha)
	_corpo = Ui.coluna([], 9)
	_ficha = Pecas.folha(_corpo, 20, Color("f6edd8"))
	_ficha.clip_contents = false
	add_child(_ficha)
	_ficha.minimum_size_changed.connect(_mede_ficha, CONNECT_DEFERRED)   # texto que quebra linha estica a ficha antes de saber a largura
	_ficha.draw.connect(_alfinete)
	_monta_latas()
	_monta_canhotos()
	_fio = Fio.new()
	_fio.f = self
	_fio.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_fio)
	resized.connect(_arruma)
	_arruma()
	ano = -1
	escolhe(sel, false)
	if not Ui.calmo: _entra()


## Celular: datas próximas numa fileira, a folha do ano com dois meses por linha e as latas no fim. Tocar numa semana abre a ficha dela.
var _aberta: FolhaCel
func _monta_cel() -> void:
	if copias.is_empty():
		for x in Opcoes.copias(m): copias[int(x.semana)] = x
		var futuro := Opcoes.adiante(m)
		if futuro: copias[int(futuro.semana)] = futuro
	_folha = Folha.new()
	_folha.f = self
	_folha.custom_minimum_size = Vector2(0, 956)
	_folha.set_meta("cel_fixo", true)
	var papel := Pecas.folha(_folha, 0, Color("f6edd8"))
	papel.set_meta("cel_fixo", true)
	_folha.resized.connect(_folha.arruma)
	var c := Ui.coluna([], 14)
	var ds := Ui.linha([], 8)
	for d in AgendaCasa.destinos(m).slice(0, 7):
		var x := Canhoto.novo(m, d)
		x.acao = escolhe.bind(int(d.s))
		x.custom_minimum_size = Vector2(186, 84)
		ds.add_child(x)
	Ui.no_escuro(func():
		if ds.get_child_count(): c.add_child(Ui.coluna([Ui.tit("Próximas datas", 22), InicioCel.de_lado(ds)], 6))
		c.add_child(papel)
		var ss := copias.keys()
		ss.sort()
		ss.reverse()
		if ss:
			var ls := Ui.linha([], 14)
			for s in ss:
				var l := Lata.new()
				l.dados = copias[s]
				l.m = m
				l.acao = escolhe.bind(s)
				l.custom_minimum_size = LATA
				ls.add_child(l)
			c.add_child(Ui.coluna([Ui.tit("Voltar no tempo", 22), Ui.rot("Cada lata guarda uma semana.", 14, Ui.CINZA), InicioCel.de_lado(ls)], 6)))
	custom_minimum_size.y = 0
	c.add_child(self)
	_corpo = Ui.coluna([], 9)
	ano = -1
	var bs := [Ui.bot("Até algo importante", func():
		jogo._fecha_camada()
		jogo.pular(), true), Ui.bot("Opções de tempo", jogo.opcoes.bind("tempo"))]
	_sala.em_pe("Calendário", "", c, bs)
	_abre_ano(m.ano0 + sel / 52)
	await get_tree().process_frame
	await get_tree().process_frame
	if not is_instance_valid(_folha) or not _folha.is_inside_tree(): return
	var mes := mini(11, int(posmod(sel, 52) * 7 / 30.4))
	if mes > 3: _sala.rolo.scroll_vertical = int(papel.position.y + _folha.meses[mes].position.y - 120.0)


func _abre_ficha() -> void:
	_corpo = Ui.coluna([], 9)
	_escreve()
	var papel := Pecas.folha(_corpo, 16, Color("f6edd8"))
	if is_instance_valid(_aberta) and not _aberta.is_queued_for_deletion(): _aberta.troca(papel)
	else: _aberta = FolhaCel.sobre(_sala, jogo, "", papel)


func _monta_latas() -> void:
	var nome := Ui.fixa(Ui.tit("VOLTAR NO TEMPO", 25), Color("ffdf9a"))
	var txt := "Cada lata guarda uma semana." if copias else ("A primeira lata chega na semana que vem." if Opcoes.ler(jogo, "copias") else "As cópias estão desligadas em Opções, Salvamento.")
	_placa = Ui.coluna([nome, Ui.fixa(Ui.rot(txt, 14, Ui.TINTA, false, true), Color("d9cbb2"))], 0)
	_placa.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_placa)
	var ss := copias.keys()
	ss.sort()
	for i in ss.size():
		var l := Lata.new()
		l.dados = copias[ss[i]]
		l.m = m
		l.acao = escolhe.bind(ss[i])
		l.ordem = i
		add_child(l)
		_latas.append(l)


func _monta_canhotos() -> void:
	for d in AgendaCasa.destinos(m).slice(0, 7):
		var c := Canhoto.novo(m, d)
		c.acao = vai.bind(int(d.s), str(d.nome))
		c.mouse_entered.connect(func(): _folha.aponta(int(d.s)))
		c.mouse_exited.connect(func(): _folha.aponta(-99999))
		add_child(c)
		_canhotos.append(c)


func _arruma() -> void:
	if size.x < 10.0: return
	var k := _sala.pagina.scale.x
	var mesa := minf(_sala.telao.ponto(Vector2(0, 900.0 / 1080.0)).y / k, size.y - 150.0)
	var o := Vector2(maxf(0.0, (size.x - 1600.0) * 0.5), maxf(0.0, (mesa - MESA) * 0.5))
	_quadro.position = QUADRO.position + o
	_quadro.size = QUADRO.size
	_folha.position = _quadro.position + QUADRO.size * DENTRO.position
	_folha.size = QUADRO.size * DENTRO.size
	_folha.arruma()
	_fio.position = _folha.position
	_fio.size = _folha.size
	_ficha.position = FICHA.position + o
	_mede_ficha()
	for i in _latas.size():
		_latas[i].size = LATA
		_latas[i].casa = Vector2(o.x + 16.0 + (6.0 if i % 2 else 0.0), mesa + 8.0 - (LATA.y - 6.0) * (i + 1))
		_latas[i].position = _latas[i].casa
	_placa.position = Vector2(o.x + 20.0, minf(mesa - 66.0, (_latas[-1].position.y - 62.0) if _latas else mesa - 120.0))
	_placa.size = Vector2(228, 0)
	var n := _canhotos.size()
	if n == 0: return
	var w := minf(220.0, (1322.0 - 10.0 * (n - 1)) / n)
	for i in n:
		_canhotos[i].casa = Vector2(o.x + QUADRO.position.x + i * (w + 10.0), mesa + 3.0)
		_canhotos[i].position = _canhotos[i].casa
		_canhotos[i].size = Vector2(w, 82)


func _mede_ficha() -> void:
	_ficha.size = FICHA.size


func _alfinete() -> void:
	var c := Vector2(_ficha.size.x * 0.5, 5)
	_ficha.draw_circle(c + Vector2(4, 6), 7, Color(0, 0, 0, 0.35), true, -1.0, true)
	_ficha.draw_circle(c, 8, Color("d8a531"), true, -1.0, true)
	_ficha.draw_circle(c - Vector2(2.5, 3), 2.6, Color(1, 1, 1, 0.75), true, -1.0, true)


## As latas descem na pilha e os canhotos sobem do couro.
func _entra() -> void:
	for l in _latas:
		l.position.y -= 26.0
		l.modulate.a = 0.0
		var t := l.create_tween().set_parallel()
		t.tween_property(l, "position:y", l.casa.y, 0.22).set_delay(0.05 * l.ordem).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		t.tween_property(l, "modulate:a", 1.0, 0.1).set_delay(0.05 * l.ordem)
	for i in _canhotos.size():
		var c := _canhotos[i]
		c.position.y += 40.0
		c.modulate.a = 0.0
		var t := c.create_tween().set_parallel()
		t.tween_property(c, "position:y", c.casa.y, 0.26).set_delay(0.03 * i).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		t.tween_property(c, "modulate:a", 1.0, 0.14).set_delay(0.03 * i)


# ---------------------------------------------------------------- escolher

func _limites() -> Array:
	return [0, m.semana + 103 + 52 - (m.semana + 103) % 52 - 1]


func escolhe(s: int, som := true) -> void:
	var l := _limites()
	s = clampi(s, l[0], l[1])
	var a := m.ano0 + s / 52
	if a != ano: _abre_ano(a)
	if som and s != sel: Sons.toque("escolhe", 0.5)
	sel = s
	_folha.queue_redraw()
	if Ui.cel:
		_abre_ficha()
		return
	for x in _latas: x.marca(int(x.dados.semana) == sel)
	_escreve()
	_fio.estica()


func _abre_ano(a: int) -> void:
	var antes := ano
	ano = a
	marcas.clear()
	for x in AgendaCasa.marcados(m, m.semana_abs(a, 0), m.semana_abs(a, 51)): marcas.get_or_add(int(x.s), []).append(x)
	if antes < 0 or Ui.calmo: return
	Sons.toque("passa", 0.6)
	_folha.modulate.a = 0.0
	_folha.create_tween().tween_property(_folha, "modulate:a", 1.0, 0.2)


## Page Up e as setas do alto: o mesmo dia no outro ano.
func outro_ano(n: int) -> void:
	escolhe(sel + 52 * n)


func pode_ano(n: int) -> bool:
	var l := _limites()
	return m.semana_abs(ano + n, 51) >= l[0] and m.semana_abs(ano + n, 0) <= l[1]


func tecla(e: InputEvent) -> bool:
	match e.keycode:
		KEY_DOWN: escolhe(sel + 1)
		KEY_UP: escolhe(sel - 1)
		KEY_RIGHT: escolhe(_folha.vizinho(sel, 1))
		KEY_LEFT: escolhe(_folha.vizinho(sel, -1))
		KEY_PAGEUP: outro_ano(-1)
		KEY_PAGEDOWN: outro_ano(1)
		KEY_HOME: escolhe(m.semana)
		KEY_ENTER, KEY_KP_ENTER: confirma()
		KEY_5, KEY_KP_5: jogo._fecha_camada()
		_: return false
	return true


func confirma() -> void:
	if sel > m.semana: vai(sel)
	elif copias.has(sel): volta(copias[sel].vaga)
	else: Sons.toque("nega", 0.6)


func vai(s: int, nome := "") -> void:
	if s <= m.semana: return
	if nome == "":
		var v: Array = marcas.get(s, []).filter(func(x): return not x.miudo)
		nome = v[0].nome if v else m.data_txt(s).get_slice(" de ", 0) + " de " + m.data_txt(s).get_slice(" de ", 1)
	jogo._fecha_camada()
	jogo.ir_ate(nome, s)


func volta(vaga: String) -> void:
	Sons.toque("rolo")
	Opcoes.voltar(jogo, vaga)


# ---------------------------------------------------------------- a ficha da semana

static func quando(n: int) -> String:
	if n == 0: return "ESTA SEMANA"
	var t := Mundo.semanas_txt(absi(n)) if absi(n) < 52 else ("%d ano%s" % [absi(n) / 52, "" if absi(n) < 104 else "s"] + (" e %s" % Mundo.semanas_txt(absi(n) % 52) if absi(n) % 52 else ""))
	return ("DAQUI A " if n > 0 else "HÁ ") + t.to_upper()


static func estacao(s: int) -> String:
	var t := Bilheteria.temporada(posmod(s, 52))
	var d := roundi((float(t.mult) - 1.0) * 100.0)
	return "%s: %s" % [t.nome, "salas na média do ano" if absi(d) < 5 else "salas %d%% mais %s" % [absi(d), "cheias" if d > 0 else "vazias"]]


## A vinheta da ficha: o compromisso mais importante da semana ou, sem nenhum, a estação do cinema.
static func cena(v: Array, s: int, hoje: int) -> String:
	var bons := v.filter(func(x): return not x.miudo and x.t not in ["rival", "historia"])
	if bons.is_empty(): return ESTACOES.get(Bilheteria.temporada(posmod(s, 52)).nome, "t_comeco")
	var x: Dictionary = bons[0]
	match x.t:
		"estreia": return "bilheteria" if s <= hoje else "multidao"
		"filme": return "cabine" if x.curto.begins_with("Pronto") else "camera"
		"premio": return "premio" if x.peso > 90.0 else "estatueta"
		"casa": return "porta" if x.peso > 80.0 else "m_aniversario"
	return {"festival": "palma", "serie": "folhetim", "pessoal": "agencia", "prazo": "caderno"}[x.t]


func _escreve() -> void:
	Ui.limpar(_corpo)
	var n := sel - m.semana
	var data := m.data_txt(sel)
	var cor := VERMELHO if n > 0 else (CANETA if n < 0 else Color("84600a"))
	var tarja := PanelContainer.new()
	tarja.add_theme_stylebox_override("panel", Ui.caixa(cor, 2, 5))
	tarja.add_child(Ui.linha([Pecas.maquina_forte(quando(n), 15, CREME), Ui.espaco(), Pecas.maquina_forte(data.right(4), 15, CREME)]))
	var dia := Ui.fixa(Ui.tit("%s DE %s" % [data.get_slice(" de ", 0), data.get_slice(" de ", 1).to_upper()], 46), TINTA)
	_corpo.add_child(tarja)
	_corpo.add_child(Gravura.nova(cena(marcas.get(sel, []), sel, m.semana), 124.0, 2.0))
	_corpo.add_child(Ui.coluna([dia, Pecas.maquina(estacao(sel), 12, CINZA)], -3))
	_corpo.add_child(_risco())
	var lista := Ui.coluna([], 1)
	for x in marcas.get(sel, []): lista.add_child(_item(x))
	if lista.get_child_count() == 0:
		lista.add_child(Pecas.maquina("Nada marcado aqui." if n >= 0 else "Nenhum registro desta semana.", 14, CINZA))
	lista.add_child(Ui.margem(Pecas.maquina(_contas(n), 12, CINZA), 6, 6, 6, 0))
	var rol := Ui.rola(lista)
	rol.size_flags_vertical = SIZE_EXPAND_FILL
	if Ui.cel: rol.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_corpo.add_child(rol)
	_corpo.add_child(_risco())
	_corpo.add_child(_acoes(n))
	for b in _corpo.find_children("*", "BaseButton", true, false): b.focus_mode = FOCUS_NONE


## O que esperar da carteira: até lá, as contas fixas; no passado, como a casa estava.
func _contas(n: int) -> String:
	if n > 0: return "Contas fixas até lá: %s. Hoje há %s em caixa." % [m.dinheiro(m.custo_fixo() * n), m.dinheiro(m.estudio.caixa)]
	var perto := {}
	for h in m.historico: if int(h.s) <= sel and sel - int(h.s) < 14: perto = h
	if n == 0 or perto.is_empty(): return "%s em caixa, prestígio %d de 100." % [m.dinheiro(m.estudio.caixa), int(m.estudio.prestigio)] if n == 0 else ""
	return "A casa tinha %s em caixa e prestígio %d de 100." % [m.dinheiro(perto.caixa), int(perto.prestigio)]


func _risco() -> Control:
	var r := ColorRect.new()
	r.color = Color(TINTA, 0.22)
	r.custom_minimum_size.y = 1
	return r


## Um compromisso da semana. O clique abre o lugar onde ele se resolve.
func _item(x: Dictionary) -> Control:
	var t: Array = AgendaCasa.TIPOS[x.t]
	var bola := Control.new()
	bola.custom_minimum_size = Vector2(30, 30)
	bola.size_flags_vertical = SIZE_SHRINK_BEGIN
	bola.mouse_filter = MOUSE_FILTER_IGNORE
	var fig := Icone.tex(t[1], 17, CREME)
	bola.draw.connect(func():
		bola.draw_circle(Vector2(15, 15), 14, t[2], true, -1.0, true)
		if fig: bola.draw_texture_rect(fig, Rect2(6.5, 6.5, 17, 17), false))
	var nome := Ui.fixa(Ui.rot(x.nome, 15, TINTA, true, true), TINTA)
	var det := Pecas.maquina(x.det, 12, CINZA)
	var tx := Ui.cresce(Ui.coluna([nome, det], 0))
	var p := Ui.clicavel(Ui.linha([bola, tx], 10), _abre_lugar.bind(x), false, 6, Color(TINTA, 0.0))
	p.tooltip_text = "Abrir %s" % jogo.CURTOS[x.lugar][0] if x.lugar else ""
	return p


func _abre_lugar(x: Dictionary) -> void:
	if x.lugar == "": return
	jogo._fecha_camada()
	if x.filme and m.filmes.has(x.filme) and x.lugar == "filmes":
		jogo.abrir_filme(x.filme)
		return
	if x.aba: jogo.estado(x.lugar).aba = x.aba
	jogo.ir(x.lugar)


func _acoes(n: int) -> Control:
	var c := Ui.coluna([], 8)
	var lata: Dictionary = copias.get(sel, {})
	if lata: c.add_child(Pecas.maquina("Na lata: %s e %s." % [lata.txt.get_slice(", ", 1), lata.txt.get_slice(", ", 2)], 12, CINZA))
	if n > 0:
		if lata: c.add_child(Pecas.bot_papel("Retornar a este ponto da história", volta.bind(lata.vaga)))
		c.add_child(Ui.bot("Avançar até aqui", confirma if not lata else vai.bind(sel), true))
		c.add_child(Pecas.maquina("Para antes se uma decisão esperar por você.", 12, CINZA))
	elif n < 0 and lata:
		c.add_child(Pecas.bot_papel("Voltar para esta semana", volta.bind(lata.vaga)))
		c.add_child(Pecas.maquina("O presente fica guardado em uma lata azul.", 12, CINZA))
	elif n < 0:
		var perto := copias.keys().filter(func(s): return s <= m.semana)
		perto.sort_custom(func(a, b): return absi(a - sel) < absi(b - sel))
		c.add_child(Pecas.maquina("Não há lata desta semana." + (" A mais próxima é de %s." % m.data_curta(perto[0]) if perto else ""), 13, CINZA))
		if perto: c.add_child(Pecas.bot_papel("Ver essa lata", escolhe.bind(perto[0])))
	else:
		c.add_child(Pecas.bot_papel("Avançar até algo importante", func():
			jogo._fecha_camada()
			jogo.pular()))
		c.add_child(Pecas.maquina("Toque numa semana da folha para ver o que cai nela." if Ui.cel else "Escolha uma semana na folha, um canhoto na mesa ou uma lata ao lado.", 13, CINZA))
	if n >= 0:
		c.add_child(_risco())
		c.add_child(Pecas.maquina_forte("No caminho, parar também se", 13, TINTA))
		for x in [["viagem_fase", "um filme mudar de etapa"], ["pausa_vermelho", "o caixa ficar negativo"], ["pausar", "um convite estiver para vencer"]]:
			var q := MesaContrato.Quadradinho.new()
			q.txt = x[1]
			q.sim = bool(Opcoes.ler(jogo, x[0]))
			q.pressed.connect(func():
				q.sim = not q.sim
				q.queue_redraw()
				jogo._preferencia(x[0], q.sim)
				Sons.toque("papel", 0.5))
			c.add_child(q)
	return c


# ================================================================ a folha

class Folha extends Control:
	const ALTO := 24.0                  ## tarja com o nome do mês
	var f: Folhinha
	var caixas := {}                    ## semana do ano -> retângulo
	var meses: Array[Rect2] = []
	var _sob := -1                      ## semana do ano sob o ponteiro
	var _aponta := -99999               ## semana mostrada por um canhoto
	var _setas: Array[Button] = []
	var _maq: Font
	var _forte: Font

	func _ready() -> void:
		mouse_filter = MOUSE_FILTER_PASS if Ui.cel else MOUSE_FILTER_STOP
		_maq = load("res://assets/fontes/CourierPrime.ttf")
		_forte = load("res://assets/fontes/CourierPrimeBold.ttf")
		for n in [-1, 1]:
			var b := Pecas.bot_papel("‹" if n < 0 else "›", func(): f.outro_ano(n))
			b.tooltip_text = "Ano anterior (Page Up)" if n < 0 else "Ano seguinte (Page Down)"
			b.name = "Antes" if n < 0 else "Depois"
			b.add_theme_font_size_override("font_size", 22)
			add_child(b)
			_setas.append(b)
		mouse_exited.connect(func():
			_sob = -1
			queue_redraw())

	func arruma() -> void:
		caixas.clear()
		meses.clear()
		var x0 := 10.0 if Ui.cel else 18.0
		var y0 := 60.0
		var vao := Vector2(8, 9) if Ui.cel else Vector2(13, 9)
		var cs := 2 if Ui.cel else 4
		var w := (size.x - x0 * 2.0 - vao.x * (cs - 1)) / cs
		var h := (size.y - y0 - (12.0 if Ui.cel else 36.0) - vao.y * (12 / cs - 1)) / (12 / cs)
		if w < 20.0: return
		for k in 12: meses.append(Rect2(x0 + (k % cs) * (w + vao.x), y0 + (k / cs) * (h + vao.y), w, h))
		var linha := (h - ALTO) / 5.0
		var n := {}
		for s in 52:
			var mes := mini(11, int(s * 7 / 30.4))
			var i: int = n.get(mes, 0)
			n[mes] = i + 1
			caixas[s] = Rect2(meses[mes].position + Vector2(0, ALTO + i * linha), Vector2(w, linha))
		for i in 2:
			_setas[i].size = Vector2(34, 34)
			if Ui.cel:
				_setas[i].size = Vector2(52, 42)
				_setas[i].position = Vector2(10.0 if i == 0 else size.x - 62.0, 9)
				continue
			_setas[i].position = Vector2(size.x * 0.5 + (-112.0 if i == 0 else 78.0), 14)
		queue_redraw()

	func aponta(s: int) -> void:
		_aponta = s
		queue_redraw()

	func onde(p: Vector2) -> int:
		for s in caixas: if caixas[s].has_point(p): return s
		return -1

	## A mesma linha no mês ao lado; se ele for mais curto, a última.
	func vizinho(abs_: int, dx: int) -> int:
		var s := posmod(abs_, 52)
		var mes := mini(11, int(s * 7 / 30.4))
		var linha := 0
		while s - linha - 1 >= 0 and mini(11, int((s - linha - 1) * 7 / 30.4)) == mes: linha += 1
		var alvo := posmod(mes + dx, 12)
		var a := abs_ - s + (52 if mes + dx > 11 else (-52 if mes + dx < 0 else 0))
		var v := []
		for k in 52: if mini(11, int(k * 7 / 30.4)) == alvo: v.append(k)
		return a + v[mini(linha, v.size() - 1)]

	func _gui_input(e: InputEvent) -> void:
		if e is InputEventMouseMotion:
			var s := onde(e.position)
			if s != _sob:
				_sob = s
				mouse_default_cursor_shape = CURSOR_POINTING_HAND if s >= 0 else CURSOR_ARROW
				queue_redraw()
		elif Ui.tocou(e):
			var s := onde(e.position)
			if s < 0: return
			accept_event()
			var abs_: int = f.m.semana_abs(f.ano, s)
			if e.double_click and abs_ == f.sel: f.confirma()
			else: f.escolhe(abs_)
		elif e is InputEventMouseButton and e.pressed and e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			var n := -1 if e.button_index == MOUSE_BUTTON_WHEEL_UP else 1
			if f.pode_ano(n): f.outro_ano(n)
			accept_event()

	func _get_tooltip(p: Vector2) -> String:
		var s := onde(p)
		if s < 0: return ""
		var abs_: int = f.m.semana_abs(f.ano, s)
		var l := [f.m.data_txt(abs_)]
		for x in f.marcas.get(abs_, []): l.append("•  " + x.nome)
		return "\n".join(l)

	func centro(abs_: int) -> Vector2:
		if f.m.ano0 + floori(abs_ / 52.0) != f.ano: return Vector2(-1, -1)
		var r: Rect2 = caixas[posmod(abs_, 52)]
		return Vector2(r.position.x - 1.0, r.get_center().y)

	func _draw() -> void:
		if meses.is_empty(): return
		var m: Mundo = f.m
		for i in 2: _setas[i].disabled = not f.pode_ano(-1 if i == 0 else 1)
		if not Ui.cel: draw_string(Ui.titulo, Vector2(24, 40), Fala.t("AGENDA DA CASA"), HORIZONTAL_ALIGNMENT_LEFT, -1, 30, TINTA)
		if not Ui.cel: draw_string(_maq, Vector2(24, 54), QuadroLugar._cabe(m.estudio.nome, 230, 12), HORIZONTAL_ALIGNMENT_LEFT, 240, 12, CINZA)
		draw_string(Ui.titulo, Vector2(0, 50), str(f.ano), HORIZONTAL_ALIGNMENT_CENTER, size.x, 50, VERMELHO)
		if not Ui.cel: draw_string(_forte, Vector2(size.x - 274, 34), Fala.t("Hoje, %s" % m.data_txt().get_slice(" de 1", 0).get_slice(" de 2", 0)), HORIZONTAL_ALIGNMENT_RIGHT, 250, 14, TINTA)
		if not Ui.cel: draw_string(_maq, Vector2(size.x - 274, 51), Fala.t("semana %d de 52 de %d" % [m.semana % 52 + 1, m.ano()]), HORIZONTAL_ALIGNMENT_RIGHT, 250, 12, CINZA)
		for k in 12:
			var r := meses[k]
			draw_rect(r, Color(1, 1, 1, 0.30))
			draw_rect(Rect2(r.position, Vector2(r.size.x, ALTO)), Color("8c1f2c") if f.ano != m.ano() or k != mini(11, int((m.semana % 52) * 7 / 30.4)) else Color("b3261e"))
			draw_string(Ui.titulo, r.position + Vector2(9, 19), Fala.t(String(Elenco.MESES[k]).to_upper()), HORIZONTAL_ALIGNMENT_LEFT, -1, 19, CREME)
		for s in 52: _linha(s)
		for r in meses: draw_rect(r, Color(TINTA, 0.42), false, 1.2)
		if not Ui.cel: _legenda()

	func _linha(s: int) -> void:
		var m: Mundo = f.m
		var abs_ := m.semana_abs(f.ano, s)
		var r: Rect2 = caixas[s]
		var y := r.get_center().y
		var passou := abs_ < m.semana
		if passou: draw_rect(r, Color(TINTA, 0.055))
		if abs_ == f.sel: draw_rect(r.grow_individual(-1, -1, -1, -1), Color("ffd54a", 0.62))
		elif abs_ == _aponta: draw_rect(r.grow(-1), Color("ffd54a", 0.40))
		elif s == _sob: draw_rect(r.grow(-1), Color(TINTA, 0.10))
		draw_line(r.position + Vector2(0, r.size.y), r.end, Color(TINTA, 0.15), 1.0)
		var mult := float(Bilheteria.temporada(s).mult)
		if mult > 1.1 or mult < 0.9: draw_rect(Rect2(r.position + Vector2(1, 0), Vector2(4, r.size.y)), Color("2f7d4b", 0.85) if mult > 1.1 else Color("9a8f78", 0.75))
		var dia := mini(28, int(s * 7 - mini(11, int(s * 7 / 30.4)) * 30.4) + 1)
		var a := 0.55 if passou else 1.0
		draw_string(Ui.forte, Vector2(r.position.x + 9, y + 5), str(dia), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(TINTA, a))
		if abs_ == m.semana:
			draw_arc(Vector2(r.position.x + 16, y), 12.5, 0.4, TAU + 0.2, 32, VERMELHO, 2.0, true)
		elif passou:
			var g := absi(hash("x%d" % abs_)) % 5 - 2.0
			draw_polyline(PackedVector2Array([Vector2(r.position.x + 5, y + 6 + g * 0.6), Vector2(r.position.x + 15, y - 1), Vector2(r.position.x + 28, y - 8 + g)]), Color(CANETA, 0.8), 1.8, true)
		var x1 := r.end.x - 5.0
		if f.copias.has(abs_):
			_lata(Vector2(x1 - 9.0, y), str(f.copias[abs_].vaga).trim_prefix("c_") == "depois")
			x1 -= 23.0
		var v: Array = f.marcas.get(abs_, []).filter(func(x): return not x.miudo)
		var mais: bool = f.marcas.get(abs_, []).size() > v.size()
		for x in v.slice(1, 4):
			var t := Icone.tex(AgendaCasa.TIPOS[x.t][1], 15, Color(AgendaCasa.TIPOS[x.t][2], a))
			if t: draw_texture_rect(t, Rect2(x1 - 15.0, y - 7.5, 15, 15), false)
			x1 -= 18.0
		if v:
			var c: Color = AgendaCasa.TIPOS[v[0].t][2]
			var t := Icone.tex(AgendaCasa.TIPOS[v[0].t][1], 16, Color(c, a))
			if t: draw_texture_rect(t, Rect2(r.position.x + 33.0, y - 8.0, 16, 16), false)
			var fonte: Font = Ui.forte if v[0].peso >= 60.0 else Ui.texto
			draw_string(fonte, Vector2(r.position.x + 53.0, y + 4.5), _cabe(str(v[0].curto), fonte, x1 - r.position.x - 56.0, 12), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(c, minf(1.0, a + 0.2)))
		elif mais: draw_circle(Vector2(x1 - 6.0, y), 2.0, Color(TINTA, 0.4 * a), true, -1.0, true)

	static func _cabe(t: String, fonte: Font, w: float, tam: int) -> String:
		t = Fala.t(t)
		if fonte.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x <= w: return t
		while t.length() > 1 and fonte.get_string_size(t + "…", HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x > w: t = t.left(-1)
		return t.strip_edges() + "…"

	func _lata(c: Vector2, azul: bool) -> void:
		var aco := Color("9fb4c4") if not azul else Color("5b8fc4")
		draw_circle(c + Vector2(1, 1.5), 8.5, Color(0, 0, 0, 0.28), true, -1.0, true)
		draw_circle(c, 8.5, aco.darkened(0.35), true, -1.0, true)
		draw_circle(c, 7.3, aco, true, -1.0, true)
		draw_arc(c, 5.0, 0, TAU, 20, aco.darkened(0.3), 1.0, true)
		draw_circle(c, 1.8, aco.darkened(0.5), true, -1.0, true)

	func _legenda() -> void:
		var y := size.y - 16.0
		var x := 20.0
		for k in ["estreia", "filme", "serie", "pessoal", "premio", "festival", "prazo", "rival"]:
			var t: Array = AgendaCasa.TIPOS[k]
			var fig := Icone.tex(t[1], 13, t[2])
			if fig: draw_texture_rect(fig, Rect2(x, y - 11.0, 13, 13), false)
			draw_string(Ui.texto, Vector2(x + 16.0, y), Fala.t(t[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, CINZA)
			x += 27.0 + Ui.texto.get_string_size(Fala.t(t[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
		for z in [[Color("2f7d4b", 0.85), "Salas cheias"], [Color("9a8f78", 0.75), "Salas vazias"]]:
			draw_rect(Rect2(x, y - 10.0, 5, 12), z[0])
			draw_string(Ui.texto, Vector2(x + 9.0, y), Fala.t(z[1]), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, CINZA)
			x += 20.0 + Ui.texto.get_string_size(Fala.t(z[1]), HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x


# ================================================================ o barbante

## Barbante vermelho entre hoje e a semana escolhida.
class Fio extends Control:
	var f: Folhinha
	var _k := 1.0
	var _tween: Tween

	func estica() -> void:
		if _tween and _tween.is_valid(): _tween.kill()
		_k = 1.0
		if not Ui.calmo and is_inside_tree():
			_k = 0.0
			_tween = create_tween()
			_tween.tween_method(func(v): _k = v; queue_redraw(), 0.0, 1.0, 0.24).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		queue_redraw()

	func _draw() -> void:
		var folha := f._folha
		if folha == null or folha.caixas.is_empty(): return
		var n: int = f.sel - f.m.semana
		var a := folha.centro(f.m.semana)
		var b := folha.centro(f.sel)
		if n != 0:
			if a.x < 0.0: a = Vector2(4.0 if n > 0 else size.x - 4.0, size.y * 0.5)   # hoje está em outra folha
			var fim := a.lerp(b, _k)
			var c := (a + fim) * 0.5 + Vector2(0, 16.0 + a.distance_to(fim) * 0.13)
			var pts := PackedVector2Array()
			var som := PackedVector2Array()
			for i in 33:
				var t := i / 32.0
				var p := a.lerp(c, t).lerp(c.lerp(fim, t), t)
				pts.append(p)
				som.append(p + Vector2(4, 7) * sin(t * PI))
			draw_polyline(som, Color(0, 0, 0, 0.22), 3.0, true)
			draw_polyline(pts, Color("c02a22"), 2.4, true)
			for i in range(1, 32, 2): draw_line(pts[i], pts[i].lerp(pts[i + 1], 0.55), Color("f08a78", 0.75), 1.0, true)
		if a.x >= 0.0 and f.m.ano() == f.ano: _pino(a, Color("2a5c93"))
		if n != 0 and _k >= 0.99: _pino(b, Color("c2261c"))

	func _pino(p: Vector2, c: Color) -> void:
		draw_circle(p + Vector2(3, 4.5), 5.5, Color(0, 0, 0, 0.3), true, -1.0, true)
		draw_circle(p, 6.5, c.darkened(0.25), true, -1.0, true)
		draw_circle(p - Vector2(0.7, 1), 5.4, c, true, -1.0, true)
		draw_circle(p - Vector2(2.2, 2.6), 1.8, Color(1, 1, 1, 0.8), true, -1.0, true)


# ================================================================ latas e canhotos

## Uma lata de filme deitada na pilha, com a data na fita de papel. A azul guarda o presente de onde a pessoa voltou.
class Lata extends Button:
	var dados := {}
	var m: Mundo
	var acao := Callable()
	var casa := Vector2.ZERO
	var ordem := 0
	var _on := false

	func _ready() -> void:
		mouse_default_cursor_shape = CURSOR_POINTING_HAND
		for e in ["normal", "hover", "pressed", "disabled", "focus"]: add_theme_stylebox_override(e, StyleBoxEmpty.new())
		tooltip_text = "%s\n%s" % [dados.nome, dados.txt]
		pressed.connect(func(): if acao.is_valid(): acao.call())
		mouse_entered.connect(_puxa.bind(10.0))
		mouse_exited.connect(_puxa.bind(0.0))

	func marca(v: bool) -> void:
		if v == _on: return
		_on = v
		_puxa(0.0)
		queue_redraw()

	func _puxa(dx: float) -> void:
		if Ui.cel: return
		var x := casa.x + maxf(dx, 14.0 if _on else 0.0)
		if Ui.calmo or not is_inside_tree(): position.x = x
		else: create_tween().tween_property(self, "position:x", x, 0.12).set_ease(Tween.EASE_OUT)

	func _draw() -> void:
		var w := size.x
		var azul: bool = String(dados.vaga).trim_prefix("c_") == "depois"
		var aco := Color("3f78b3") if azul else Color("a9b3ba")
		var h := size.y - 8.0
		draw_rect(Rect2(6, size.y - 9, w - 8, 8), Color(0, 0, 0, 0.35))
		for i in 48:   # chapa curva: claro perto de um terço, escuro nas pontas
			var t := (i + 0.5) / 48.0
			var luz := exp(-pow((t - 0.3) / 0.16, 2.0)) * 0.55 + exp(-pow((t - 0.78) / 0.08, 2.0)) * 0.18 - pow(absf(t - 0.5) * 2.0, 3.0) * 0.5
			draw_rect(Rect2(t * w - w / 96.0, 5, w / 48.0 + 0.6, h - 3), aco.lightened(luz) if luz > 0.0 else aco.darkened(-luz))
		draw_rect(Rect2(-1, 3, w + 2, 9), aco.darkened(0.12))
		draw_rect(Rect2(-1, 3, w + 2, 2), aco.lightened(0.55))
		draw_rect(Rect2(0, 12, w, 2), Color(0, 0, 0, 0.32))
		draw_rect(Rect2(0, h, w, 2), Color(0, 0, 0, 0.4))
		var fita := Rect2(18, 16, w - 36, 23)
		draw_rect(fita, Color("ffe08a") if _on else Color("f3e7c8"))
		draw_rect(Rect2(fita.position, Vector2(5, fita.size.y)), Color("24567a") if azul else (Color("23683a") if String(dados.vaga).trim_prefix("c_") == "semana" else Color("a02f1e")))
		var n: int = int(dados.semana) - m.semana
		draw_string(Ui.forte, fita.position + Vector2(12, 16), Fala.t(m.data_curta(int(dados.semana))), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, TINTA)
		draw_string(Ui.texto, fita.position + Vector2(0, 16), Fala.t("agora" if n == 0 else ("%d sem." % n if n < 0 else "+%d sem." % n)), HORIZONTAL_ALIGNMENT_RIGHT, fita.size.x - 8, 13, CINZA)
		if is_hovered(): draw_rect(Rect2(0, 3, w, h), Color(1, 1, 1, 0.10))


## Canhoto de viagem: um destino que faz sentido agora. Um clique e o tempo corre até lá.
class Canhoto extends Button:
	var casa := Vector2.ZERO
	var acao := Callable()
	var cor := Color.WHITE
	var fig: Texture2D
	var _nome: Label
	var _data: Label

	static func novo(m: Mundo, d: Dictionary) -> Canhoto:
		var c := Canhoto.new()
		var t: Array = AgendaCasa.TIPOS[d.t]
		c.cor = t[2]
		c.fig = Icone.tex(t[1], 22, CREME)
		c._nome = Ui.fixa(Ui.rot(d.nome, 14, TINTA, true, true), TINTA)
		c._nome.max_lines_visible = 2
		c._nome.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		c._nome.add_theme_constant_override("line_spacing", -3)
		c._data = Ui.fixa(Pecas.maquina("%s, %d sem." % [m.data_curta(int(d.s)).left(-5), int(d.s) - m.semana], 13, CINZA, false), CINZA)
		c.tooltip_text = "Correr o tempo até %s: %s." % [m.data_txt(int(d.s)), d.nome]
		return c

	func _ready() -> void:
		mouse_default_cursor_shape = CURSOR_POINTING_HAND
		for e in ["normal", "hover", "pressed", "disabled", "focus"]: add_theme_stylebox_override(e, StyleBoxEmpty.new())
		for l in [_nome, _data]:
			l.mouse_filter = MOUSE_FILTER_IGNORE
			add_child(l)
		resized.connect(_encaixa)
		_encaixa()
		pressed.connect(func(): if acao.is_valid(): acao.call())
		mouse_entered.connect(_sobe.bind(-7.0))
		mouse_exited.connect(_sobe.bind(0.0))

	func _encaixa() -> void:
		_nome.position = Vector2(46, 9)
		_nome.size = Vector2(size.x - 56, 40)
		_data.position = Vector2(46, 57)
		_data.size = Vector2(size.x - 56, 18)

	func _sobe(dy: float) -> void:
		if Ui.cel: return
		if Ui.calmo or not is_inside_tree(): position.y = casa.y + dy
		else: create_tween().tween_property(self, "position:y", casa.y + dy, 0.12).set_ease(Tween.EASE_OUT)
		queue_redraw()

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var corpo := _recorte(36.0, w, h, false)
		var toco := _recorte(0.0, 36.0, h, true)
		for v in [corpo, toco]:
			var som := PackedVector2Array()
			for q in v: som.append(q + Vector2(2.5, 4.5))
			draw_colored_polygon(som, Color(0, 0, 0, 0.34))
		draw_colored_polygon(corpo, Color("fff6df") if is_hovered() else Color("efe2c2"))
		draw_colored_polygon(toco, cor)
		if fig: draw_texture_rect(fig, Rect2(7, h * 0.5 - 11, 22, 22), false)
		for i in 8: draw_circle(Vector2(36, 13 + i * (h - 26) / 7.0), 1.5, Color("1c3a2f", 0.8), true, -1.0, true)
		draw_line(Vector2(44, 5), Vector2(w - 6, 5), Color(TINTA, 0.16), 1.0)
		draw_line(Vector2(44, h - 5), Vector2(w - 6, h - 5), Color(TINTA, 0.16), 1.0)
		var p := Vector2(w - 16, h - 17)
		draw_colored_polygon(PackedVector2Array([p, p + Vector2(-8, -5), p + Vector2(-8, 5)]), cor)

	## Metade do canhoto, com a mordida redonda na dobra picotada.
	func _recorte(x0: float, x1: float, h: float, esq: bool) -> PackedVector2Array:
		var v := PackedVector2Array()
		var r := 6.0
		if esq:
			v.append(Vector2(x0, 0))
			for i in 7: v.append(Vector2(x1, 0) + Vector2(cos(PI - i * PI / 12.0), sin(PI - i * PI / 12.0)) * r)
			for i in 7: v.append(Vector2(x1, h) + Vector2(cos(-PI * 0.5 - i * PI / 12.0), sin(-PI * 0.5 - i * PI / 12.0)) * r)
			v.append(Vector2(x0, h))
		else:
			for i in 7: v.append(Vector2(x0, 0) + Vector2(cos(PI * 0.5 - i * PI / 12.0), sin(PI * 0.5 - i * PI / 12.0)) * r)
			v.append(Vector2(x1, 0))
			v.append(Vector2(x1, h))
			for i in 7: v.append(Vector2(x0, h) + Vector2(cos(-i * PI / 12.0), sin(-i * PI / 12.0)) * r)
		return v
