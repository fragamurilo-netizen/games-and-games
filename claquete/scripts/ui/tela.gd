class_name Tela
extends Control
## Base das telas de cada lugar. A tela descreve o que mostra em monta(); refaz() reconstrói sem perder a rolagem.

var jogo
var m: Mundo
var est := {}              ## o que a pessoa escolheu neste lugar; sobrevive a sair e voltar
var _raiz: Control
var _barra_alta: MarginContainer
var _barra_nova := false


func _ready() -> void:
	refaz()


## Cada tela devolve o conteúdo inteiro. Lugar que ainda não tem tela própria avisa que está em obras.
func monta() -> Control:
	return vazio("Em obras", "O prédio já está no lote, mas este lugar ainda não abriu.", Ui.bot("Voltar ao estúdio", func(): jogo.voltar()))


## Peças que aparecem na barra do lugar, ao lado do nome.
func topo() -> Control:
	return null


## A barra fica fora da tela, mas é redesenhada com ela: a aba aberta é sempre a sublinhada e as contagens não envelhecem.
func cabeca() -> Control:
	var t := topo()
	if t == null: return null
	_barra_alta = MarginContainer.new()
	_barra_alta.add_child(t)
	_barra_nova = true
	return _barra_alta


func refaz() -> void:
	var rol := rolagens()
	if is_instance_valid(_barra_alta) and not _barra_nova:
		Ui.limpar(_barra_alta)
		var t := topo()
		if t: _barra_alta.add_child(t)
	_barra_nova = false
	Ui.limpar(self)
	_raiz = monta()
	add_child(_raiz)
	_raiz.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	if rol.size(): repoe.call_deferred(rol)


func rolagens() -> Dictionary:
	var v := {}
	for s in find_children("*", "ScrollContainer", true, false):
		if s.has_meta("nome"): v[s.get_meta("nome")] = s.scroll_vertical
	return v


func repoe(v: Dictionary) -> void:
	if not is_inside_tree(): return
	await get_tree().process_frame
	for s in find_children("*", "ScrollContainer", true, false):
		if s.has_meta("nome") and v.has(s.get_meta("nome")): s.scroll_vertical = v[s.get_meta("nome")]


## Área com rolagem que lembra a posição pelo nome.
static func rola(nome: String, filho: Control) -> ScrollContainer:
	var s := Ui.rola(filho)
	s.set_meta("nome", nome)
	return s


func muda(k: String, v: Variant) -> void:
	est[k] = v
	refaz()


## Fileira de abas presa a uma chave do estado. itens: [[valor, texto], ...]
func abas(k: String, itens: Array, padrao: Variant) -> Control:
	if not est.has(k) or itens.all(func(x): return x[0] != est[k]): est[k] = padrao
	return Ui.guias(itens, est[k], func(v): muda(k, v))


## O filme que a tela mostra: quem chega de outro lugar traz o seu, quem troca aqui manda.
func filme_em_foco(fs: Array) -> Dictionary:
	if est.get("veio", "") != jogo.filme_sel: est.filme = jogo.filme_sel
	var f := {}
	for x in fs: if x.id == est.get("filme", ""): f = x
	if f.is_empty():
		f = fs[0]
		for x in fs: if x.fase == "pronto" and x.data < 0: f = x
	est.filme = f.id
	est.veio = f.id
	jogo.filme_sel = f.id
	return f


## Coluna da esquerda com largura fixa e o resto do espaço para o conteúdo.
static func dividir(esq: Control, dir: Control, largura := 380.0, sep := 18) -> HBoxContainer:
	esq.custom_minimum_size.x = largura
	esq.size_flags_horizontal = Control.SIZE_FILL
	esq.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return Ui.linha([esq, Ui.enche(dir)], sep)


## Coluna de apoio com largura fixa, para ficar à direita do conteúdo.
static func lateral(c: Control, w: float) -> Control:
	c.custom_minimum_size.x = w
	c.size_flags_horizontal = Control.SIZE_FILL
	return c


static func secao(titulo: String, filho: Control, extra: Control = null) -> VBoxContainer:
	var cab := Ui.linha([Ui.tit(titulo, 24)])
	if extra:
		cab.add_child(Ui.espaco())
		cab.add_child(extra)
	return Ui.coluna([cab, filho], 6)


static func vazio(titulo: String, txt: String, bot: Control = null) -> Control:
	var c := Ui.coluna([Ui.tit(titulo, 34), Ui.larg(Ui.rot(txt, 17, Ui.CINZA, false, true), 460)], 8)
	if bot:
		bot.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		c.add_child(bot)
	var x := CenterContainer.new()
	x.add_child(c)
	return Ui.enche(x)


## Fala curta de quem trabalha no lugar.
static func fala(nome: String, ficha: Dictionary, op: Dictionary, txt: String, bot: Control = null) -> Control:
	var t := TextureRect.new()
	t.texture = Fabrica.busto(ficha, op, 116, 126)
	t.custom_minimum_size = Vector2(76, 82)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var c := Ui.coluna([Ui.rot(nome, 13, Ui.CINZA, true), Ui.rot(txt, 15, Ui.TINTA, false, true)], 2)
	Ui.cresce(c)
	if bot:
		bot.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		c.add_child(bot)
	return Ui.painel(Ui.linha([t, c], 12), 12)


static func dinheiro_curto(m_: Mundo, v: float) -> String:
	return m_.dinheiro(v)
