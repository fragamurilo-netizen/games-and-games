class_name Tela
extends Control
## Base das telas de cada lugar. A tela descreve o que mostra em monta(); refaz() reconstrói sem perder a rolagem.

var jogo
var m: Mundo
var est := {}              ## o que a pessoa escolheu neste lugar; sobrevive a sair e voltar
var _raiz: Control
var _barra_alta: MarginContainer
var _barra_nova := false
var _atalhos: BoxContainer
var _chave_item := ""            ## celular: as chaves que abrem um item da lista
var _filtro_no: Control      ## celular: o que vai dentro da folha de filtros
var _filtro_nome := ""
var _filtro_pe := ""
var _folha_filtro: FolhaCel
var _aba_k := ""           ## celular: a chave das abas da tela
var _arma := ""            ## atalho caro que espera o segundo clique


func _ready() -> void:
	refaz()


func _notification(o: int) -> void:
	if o == NOTIFICATION_PREDELETE and is_instance_valid(_filtro_no) and not _filtro_no.is_inside_tree(): _filtro_no.free()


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


## Botões que fazem a tarefa por quem joga, no canto direito do título. Os que não cabem ficam em "Mais".
func atalhos() -> Control:
	_atalhos = Ui.linha([], 8)
	return _atalhos


func _enche_atalhos() -> void:
	Ui.limpar(_atalhos)
	var v := Atalhos.lista(m, str(get_meta("lugar", "")), str(est.get("filme", jogo.filme_sel)))
	if v.is_empty(): return
	_atalhos.add_child(Icone.no("varinha", 18, Ui.legivel(Ui.AMARELO)))
	for a in v.slice(0, 3 if v.size() <= 3 else 2): _atalhos.add_child(_bot_atalho(a))
	if v.size() <= 3: return
	var mais := MenuButton.new()
	mais.flat = false
	mais.text = "Mais %d" % (v.size() - 2)
	mais.size_flags_vertical = SIZE_SHRINK_CENTER
	mais.tooltip_text = "Outras tarefas que podem ser feitas por você aqui"
	var pop := mais.get_popup()
	for i in range(2, v.size()):
		pop.add_item(v[i].txt + ("  ·  " + m.dinheiro(v[i].custo) if v[i].custo > 0.0 else ""), i)
		pop.set_item_tooltip(pop.item_count - 1, v[i].dica)
	pop.id_pressed.connect(func(i): _usa_atalho(v[i]))
	_atalhos.add_child(mais)


func _bot_atalho(a: Dictionary) -> Button:
	var preco: String = "  ·  " + m.dinheiro(a.custo) if a.custo > 0.0 else ""
	var b := Ui.bot("Confirmar %s" % m.dinheiro(a.custo) if _arma == a.id else a.txt + preco, _usa_atalho.bind(a), _arma == a.id)
	b.tooltip_text = a.dica
	b.set_meta("atalho", a.id)
	return b


## Gasto alto pede um segundo clique, como na gaveta da Lia.
func _usa_atalho(a: Dictionary) -> void:
	if a.id == "escalar":
		Escalacao.abre(jogo, m.filmes[str(est.get("filme", jogo.filme_sel))])
		return
	if Opcoes.ler(jogo, "confirmar") and a.custo > maxf(0.0, m.estudio.caixa) * float(Opcoes.ler(jogo, "limite")) / 100.0 and _arma != a.id:
		_arma = a.id
		_enche_atalhos()
		if not _atalhos.get_children().any(func(x): return x.has_meta("atalho") and x.get_meta("atalho") == a.id): jogo.avisar("%s custa %s. Clique de novo para confirmar." % [a.txt, m.dinheiro(a.custo)])
		return
	_arma = ""
	var r: String = a.faz.call()
	if r: Assistente.anotar(m, r)
	m.salvar()
	jogo.atualizar()
	jogo.avisar(r if r else "Não deu para fazer isso agora. Confira o caixa e as datas.")


func refaz() -> void:
	var rol := rolagens()
	if is_instance_valid(_barra_alta) and not _barra_nova:
		Ui.limpar(_barra_alta)
		var t := topo()
		if t: _barra_alta.add_child(t)
	_barra_nova = false
	Ui.limpar(self)
	if is_instance_valid(_filtro_no) and not _filtro_no.is_inside_tree(): _filtro_no.free()
	_chave_item = ""
	_raiz = monta()
	add_child(_raiz)
	_raiz.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	if Ui.cel:
		_raiz.minimum_size_changed.connect(_encaixa_cel, CONNECT_DEFERRED)
		if not resized.is_connected(_encaixa_cel): resized.connect(_encaixa_cel)
		_encaixa_cel()
	else:
		_raiz.minimum_size_changed.connect(jogo._ajusta_pagina)
		jogo._ajusta_pagina()
	if is_instance_valid(_atalhos): _enche_atalhos()
	if Ui.cel: jogo.pe_pagina()
	if rol.size() and not Ui.cel: repoe.call_deferred(rol)


# ---------------------------------------------------------------- celular

## Faz a tela caber na coluna e diz à página a altura que ela tem.
func _encaixa_cel() -> void:
	if not is_instance_valid(_raiz) or not is_inside_tree(): return
	var w: float = size.x if size.x > 50.0 else jogo.size.x - Cel.MARGEM * 2.0
	Cel.cabe(_raiz, w)
	custom_minimum_size.y = _raiz.get_combined_minimum_size().y


## Comandos presos ao pé da página do celular: o que a tela marcou com Ui.pe().
func pe_cel() -> Control:
	return Cel.tira_pe(_raiz)


## O Voltar do celular dentro da tela: devolve se havia o que fechar aqui antes de sair do lugar.
func recua() -> bool:
	if _chave_item == "" or not est.get("_dentro", false) or est.get("_direto", false): return false
	est._dentro = false
	var y := int(est.get("_y_lista", 0))
	refaz()
	jogo.rola_pagina(y)
	return true


## Lista e detalhe. No computador ficam lado a lado; no celular a lista abre primeiro, tocar num item entra nele e Voltar
## devolve a lista no mesmo ponto. chaves são os estados que os itens da lista mudam.
func mestre(chaves: String, esq: Control, dir: Control, largura := 380.0, sep := 18) -> Control:
	if not Ui.cel: return dividir(esq, dir, largura, sep)
	_chave_item = chaves
	var fica: Control = dir if est.get("_dentro", false) else esq
	(esq if fica == dir else dir).queue_free()
	return Ui.cresce(fica)


## Lista curta que troca o que a tela mostra: coluna no computador, fileira que corre para o lado no celular.
func trilho(nome: String, lista: Control, dir: Control, largura := 260.0, cada := 208.0) -> Control:
	if not Ui.cel: return dividir(rola(nome, lista), dir, largura)
	var l := Ui.linha([], 8)
	for c in lista.get_children():
		lista.remove_child(c)
		if c is Label: c.queue_free()
		else:
			c.custom_minimum_size.x = cada
			l.add_child(c)
	lista.free()
	var s := InicioCel.de_lado(l)
	s.set_meta("nome", nome)
	s.scroll_horizontal_custom_step = 40.0
	if est.has("_x_" + nome): (func(): if is_instance_valid(s): s.scroll_horizontal = est["_x_" + nome]).call_deferred()
	s.get_h_scroll_bar().value_changed.connect(func(v): est["_x_" + nome] = int(v))
	return Ui.coluna([s, Ui.cresce(dir)], 14)


## Filtros: coluna ao lado no computador; no celular, um botão que abre a folha de filtros. Mexer num filtro refaz a tela
## e a folha continua aberta, com a contagem nova no pé.
func filtrado(titulo_: String, esq: Control, dir: Control, largura := 236.0, usados := 0, quantos := "", junto: Control = null) -> Control:
	if not Ui.cel: return dividir(esq, dir, largura)
	_filtro_no = esq
	_filtro_nome = titulo_
	_filtro_pe = quantos if quantos else "Ver o resultado"
	if is_instance_valid(_folha_filtro):
		_folha_filtro.troca(esq)
		_folha_filtro.rotulo_pe(_filtro_pe)
	var b := Ui.bot_ic("ajustes", _abre_filtros, "", 18, titulo_ + ("  ·  %d" % usados if usados else ""))
	Ui.marca(b, usados > 0)
	var l := Ui.linha([junto, b] if junto else [b, Ui.espaco()], 8)
	return Ui.coluna([l, Ui.cresce(dir)], 12)


func _abre_filtros() -> void:
	if not is_instance_valid(_filtro_no): refaz()
	var ok := Ui.bot(_filtro_pe, func(): if is_instance_valid(_folha_filtro): _folha_filtro.fecha(), true)
	_folha_filtro = FolhaCel.abrir(jogo, _filtro_nome, _filtro_no, true, ok)


## Entra no item escolhido numa lista (só muda algo no celular).
func entra() -> void:
	if not Ui.cel: return
	est._y_lista = int(rolagens().get("pagina", 0))
	est._dentro = true
	est._direto = false
	jogo.rola_pagina(0)


func atalhos_cel() -> Array: return Atalhos.lista(m, str(get_meta("lugar", "")), str(est.get("filme", jogo.filme_sel)))


func usa_cel(a: Dictionary) -> void:
	_arma = a.id      # a folha já mostrou o preço
	_usa_atalho(a)


func rolagens() -> Dictionary:
	var v := {}
	if Ui.cel and is_instance_valid(jogo._pagina):
		for s in jogo._pagina.find_children("*", "ScrollContainer", true, false):
			if s.has_meta("nome") and s.get_meta("nome") == "pagina": v.pagina = s.scroll_vertical
		return v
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
	if Ui.cel and k == _aba_k:
		est._dentro = false
		jogo.rola_pagina(0)
	elif Ui.cel and k in _chave_item.split(",", false) and not est.get("_dentro", false): entra()
	refaz()


## Fileira de abas presa a uma chave do estado. itens: [[valor, texto], ...]
func abas(k: String, itens: Array, padrao: Variant) -> Control:
	if not est.has(k) or itens.all(func(x): return x[0] != est[k]): est[k] = padrao
	if _aba_k == "": _aba_k = k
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
static func dividir(esq: Control, dir: Control, largura := 380.0, sep := 18) -> BoxContainer:
	if Ui.cel:
		var v := Ui.coluna([Ui.cresce(esq), Ui.cresce(dir)], 16)
		return v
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
	if Ui.cel: x.custom_minimum_size.y = 420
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
