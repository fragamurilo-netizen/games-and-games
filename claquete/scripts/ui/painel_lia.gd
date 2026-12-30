class_name PainelLia
extends PanelContainer
## Gaveta da assistente, à direita. Três abas: o que fazer agora, o que ela toca sozinha e o que já fez.
## Todo gasto aparece no botão; gasto pesado pede um segundo clique.

const LARGO := 452.0
var jogo
var m: Mundo
var aba := "agora"
var resposta := {}
var falou := ""
var _confirma := ""


static func novo(j) -> PainelLia:
	var p := PainelLia.new()
	p.jogo = j
	p.m = j.m
	p.visible = false
	p.set_anchors_and_offsets_preset(PRESET_RIGHT_WIDE)
	p.offset_top = Hud.ALTO
	p.offset_left = -LARGO
	var s := Ui.caixa(Ui.PAINEL, 0, 0)
	s.border_width_left = 1
	s.border_color = Ui.BORDA
	s.shadow_color = Color(0, 0, 0, 0.35)
	s.shadow_size = 22
	if Ui.cel:
		p.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		p.offset_top = Cel.topo + 6.0
		s.border_width_left = 0
		s.border_width_top = 1
		s.corner_radius_top_left = 22
		s.corner_radius_top_right = 22
		s.shadow_size = 60
	p.add_theme_stylebox_override("panel", s)
	return p


## O teclado do celular empurra o campo de pedido para cima.
func _process(_dt: float) -> void:
	if not Ui.cel or not visible or not DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD): return
	offset_bottom = -DisplayServer.virtual_keyboard_get_height() * get_parent_area_size().y / maxf(1.0, get_window().size.y)


func abre() -> void:
	visible = true
	resposta = {}
	falou = ""
	atualiza()
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.14)


func fecha() -> void:
	visible = false


func atualiza() -> void:
	if not visible: return
	var rolagem := 0
	for s in find_children("*", "ScrollContainer", true, false): rolagem = s.scroll_vertical
	Ui.limpar(self)
	var ts := Assistente.tarefas(m)
	var corpo: Control
	match aba:
		"agora": corpo = _agora(ts)
		"piloto": corpo = _piloto()
		_: corpo = _diario()
	var n := ts.filter(func(t): return t.urg != "ideia").size()
	var rola := Ui.rola(corpo)
	var c := Ui.coluna([_topo(ts), Ui.guias([["agora", "Agora (%d)" % n if n else "Agora"], ["piloto", "Deixar comigo"], ["diario", "O que já fiz"]], aba, func(v): aba = v; atualiza()), Ui.enche(rola), _pedido()], 12)
	add_child(Ui.margem(c, 14 if Ui.cel else 18, 16, 14 if Ui.cel else 16, 16 + int(Cel.pe)))
	if Ui.cel:
		rola.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
		Cel.cabe(corpo, get_parent_area_size().x - 28.0)
	if rolagem: rola.set_deferred("scroll_vertical", rolagem)


func _topo(ts: Array) -> Control:
	var t := TextureRect.new()
	t.texture = Fabrica.busto(Hud.lia(), {"idade": 38, "roupa": "blazer", "expr": "sorriso"}, 116, 126)
	t.custom_minimum_size = Vector2(78, 84)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var txt := falou
	if txt == "":
		var n := ts.filter(func(x): return x.urg == "agora").size()
		txt = "Tudo em dia. Deixe o tempo correr." if ts.is_empty() else ("Nada urgente. Separei algumas ideias." if n == 0 else ("Uma coisa precisa de você agora." if n == 1 else "%d coisas precisam de você agora." % n))
	var fala := Ui.rot(txt, 16, Ui.TINTA, false, true)
	var x := Ui.bot_ic("fechar", fecha, "Fechar", 16)
	x.size_flags_vertical = SIZE_SHRINK_BEGIN
	return Ui.linha([t, Ui.cresce(Ui.coluna([Ui.tit("Lia, sua assistente", 25), fala], 2)), x], 12)


func _agora(ts: Array) -> Control:
	var c := Ui.coluna([], 10)
	if resposta:
		c.add_child(Ui.linha([Ui.rot("Sobre o seu pedido", 14, Ui.CINZA, true), Ui.espaco(), Ui.bot("Ver tudo", func(): resposta = {}; falou = ""; atualiza())]))
		for t in resposta.tarefas: c.add_child(_cartao(t))
		if resposta.lugar: c.add_child(Ui.bot("Abrir " + jogo.CURTOS[resposta.lugar][0], _ir.bind(resposta.lugar, resposta.aba, "", "")))
		return c
	var faz := ts.filter(func(t): return t.faz != "" and t.urg != "ideia" and t.faz != "emprestar")
	if faz.size() > 1:
		var custo: float = faz.reduce(func(a, t): return a + t.custo, 0.0)
		c.add_child(_acao("Fazer tudo por mim" + ("  ·  " + m.dinheiro(custo) if custo > 0.0 else ""), "tudo", custo, func(): _tudo(faz), true))
	var urg := ""
	for t in ts:
		if t.urg != urg:
			urg = t.urg
			c.add_child(Ui.margem(Ui.rot({"agora": "Precisa de você", "bom": "Vale a pena", "ideia": "Ideias"}[urg], 14, Ui.CINZA, true), 0, 4, 0, 0))
		c.add_child(_cartao(t))
	if ts.is_empty(): c.add_child(Ui.rot("Quando um filme precisar de gente, de data ou de dinheiro, o aviso aparece aqui.", 15, Ui.CINZA, false, true))
	return c


func _cartao(t: Dictionary) -> Control:
	var l: Array = jogo.LUGARES[t.lugar]
	var c := Ui.coluna([Ui.rot(t.titulo, 17, Ui.TINTA, true, true), Ui.rot(t.txt, 15, Ui.CINZA, false, true)], 3)
	var bs := Ui.fluxo([], 8)
	if t.faz: bs.add_child(_acao(t.bot + ("  ·  " + m.dinheiro(t.custo) if t.custo > 0.0 else ""), t.id, t.custo, func(): _faz(t), t.urg == "agora"))
	bs.add_child(Ui.bot(t.ir, _ir.bind(t.lugar, t.get("aba", ""), t.filme, t.get("sel", ""))))
	c.add_child(Ui.margem(bs, 0, 5, 0, 0))
	var ic := Icone.no(l[4], 22, Ui.legivel(l[1]))
	ic.size_flags_vertical = SIZE_SHRINK_BEGIN
	return Ui.painel(Ui.linha([ic, Ui.cresce(c)], 12), 13, Ui.PAINEL2)


## Botão que gasta dinheiro. Gasto alto, conforme as opções: o primeiro clique só arma.
func _acao(txt: String, id: String, custo: float, fn: Callable, forte := false) -> Button:
	var pesa: bool = Opcoes.ler(jogo, "confirmar") and custo > maxf(0.0, m.estudio.caixa) * float(Opcoes.ler(jogo, "limite")) / 100.0
	if _confirma == id: return Ui.bot("Confirmar gasto de %s" % m.dinheiro(custo), func(): _confirma = ""; fn.call(), true)
	return Ui.bot(txt, func():
		if pesa:
			_confirma = id
			atualiza()
		else: fn.call(), forte)


func _faz(t: Dictionary) -> void:
	falou = Assistente.fazer(m, t)
	if falou == "": falou = "Não consegui fazer isso agora. Vamos ver juntos?"
	else: Assistente.anotar(m, falou)
	if resposta: resposta.tarefas.erase(t)
	m.salvar()
	jogo.atualizar()


func _tudo(ts: Array) -> void:
	var feitos := 0
	for t in ts:
		if t.custo > m.estudio.caixa: continue
		var r := Assistente.fazer(m, t)
		if r:
			Assistente.anotar(m, r)
			feitos += 1
	falou = "Resolvi %s. O que fiz está na última aba." % ("uma tarefa" if feitos == 1 else "%d tarefas" % feitos)
	m.salvar()
	jogo.atualizar()


func _ir(lugar: String, aba_: String, filme: String, sel: String) -> void:
	if filme: jogo.filme_sel = filme
	if aba_: jogo.estado(lugar).aba = aba_
	if sel: jogo.estado(lugar).sel = sel
	fecha()
	if sel or (filme and lugar == "filmes"): jogo.ir_dentro(lugar)
	else: jogo.ir(lugar)


func _piloto() -> Control:
	var c := Ui.coluna([Ui.rot("Marque o que você não quer mais fazer. Eu cuido toda semana, com o dinheiro que sobra, e anoto tudo.", 15, Ui.CINZA, false, true)], 9)
	for a in Assistente.AREAS:
		var x: Array = Assistente.AREAS[a]
		var ch := CheckButton.new()
		ch.button_pressed = Assistente.cuida(m, a)
		ch.toggled.connect(func(sim):
			Assistente.entregar(m, a, sim)
			m.salvar())
		ch.size_flags_vertical = SIZE_SHRINK_CENTER
		c.add_child(Ui.painel(Ui.linha([Ui.cresce(Ui.coluna([Ui.rot(x[0], 16, Ui.TINTA, true), Ui.rot(x[1], 14, Ui.CINZA, false, true)], 1)), ch], 10), 11, Ui.PAINEL2))
	c.add_child(Ui.linha([Ui.cresce(Ui.bot("Cuidar de tudo", func(): for a in Assistente.AREAS: Assistente.entregar(m, a, true); atualiza())), Ui.cresce(Ui.bot("Voltar a decidir tudo", func(): for a in Assistente.AREAS: Assistente.entregar(m, a, false); atualiza()))]))
	return c


func _diario() -> Control:
	var d: Array = m.estudio.get("lia", {}).get("diario", [])
	var c := Ui.coluna([], 9)
	if d.is_empty(): c.add_child(Ui.rot("Ainda não fiz nada por aqui. Peça algo na aba Agora.", 15, Ui.CINZA, false, true))
	for x in d: c.add_child(Ui.coluna([Ui.rot(m.data_txt(x[0]), 13, Ui.APAGADO, true), Ui.rot(x[1], 15, Ui.TINTA, false, true)], 0))
	return c


func _pedido() -> Control:
	var campo := LineEdit.new()
	campo.placeholder_text = "Peça: \"quero um terror\"" if Ui.cel else "Peça com suas palavras: \"quero um terror\""
	campo.text_submitted.connect(_pede)
	return Ui.linha([Ui.cresce(campo), Ui.bot_ic("avante", func(): _pede(campo.text), "Pedir", 16)], 6)


func _pede(t: String) -> void:
	if t.strip_edges() == "": return
	aba = "agora"
	resposta = Assistente.pedir(m, t)
	if resposta.fala == "":
		resposta = {}
		falou = "Não entendi esse pedido. Tente roteiro, equipe, estreia, capa, trailer, festival, talentos ou dinheiro."
	else: falou = resposta.fala
	atualiza()
