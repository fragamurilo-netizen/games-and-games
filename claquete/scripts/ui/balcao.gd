class_name Balcao
extends VBoxContainer
## O balcão da loja: a carreira completa em cima, os extras embaixo. Só existe na edição da Play (Loja.eu).

var jogo
var _aviso: Label


static func abrir(j) -> void:
	if Loja.eu == null: return
	if j.m: j.define_veloc(0)
	var b := Balcao.new()
	b.jogo = j
	if Ui.cel: FolhaCel.abrir(j, "Loja", b, true, null, "Game Overdrive Studios")
	else: j.janela(b, 640.0, true)


## O fim da parte grátis: a carreira fica guardada e tudo continua aberto para olhar.
static func fim_da_parte_gratis(j) -> void:
	j.define_veloc(0)
	var fs: int = j.m.lancados().size()
	var c := Ui.coluna([_capa("premios", 170.0), Ui.rot("%s completou dois anos e a parte grátis termina aqui." % j.m.estudio.nome, 18, Ui.TINTA, true, true),
		Ui.rot("Sua carreira está guardada. A carreira completa libera todos os anos que vêm, em todas as carreiras, com um pagamento só e sem anúncios.", 16, Ui.CINZA, false, true)], 12)
	var nums := Ui.linha([], 8)
	for x in [["Caixa", j.m.dinheiro(j.m.estudio.caixa)], ["Filmes", str(fs)], ["Prestígio", str(roundi(float(j.m.estudio.prestigio)))]]: nums.add_child(Ui.cresce(Ui.dado(x[0], x[1], Ui.TINTA, 17)))
	c.add_child(Ui.painel(Ui.como_esta(nums), 12))
	var b := Balcao.new()
	b.jogo = j
	b._recados(c)
	var pe := Ui.coluna([Ui.bot(_rotulo(), func(): Loja.eu.compra(Loja.COMPLETA), true), Ui.bot("Voltar ao estúdio", j._fecha_camada)], 8)
	c.add_child(b)
	Loja.eu.mudou.connect(func(): if is_instance_valid(b) and b.is_inside_tree() and Loja.eu.completa: j._fecha_camada())
	if Ui.cel: FolhaCel.abrir(j, "A história continua", c, true, pe)
	else:
		c.add_child(pe)
		j.janela(c, 640.0, true)
	b.ouve()


static func _rotulo() -> String:
	var p := Loja.eu.preco(Loja.COMPLETA)
	return "Liberar a carreira completa" + ("  ·  " + p if p else "")


static func _capa(k: String, alto: float) -> Control:
	var t := TextureRect.new()
	t.texture = Telao.mini(k, true)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	t.custom_minimum_size.y = alto
	t.clip_contents = true
	return t


func _ready() -> void:
	add_theme_constant_override("separation", 14)
	if get_child_count() == 0 and _aviso == null:
		_monta()
		ouve()


func ouve() -> void:
	Loja.eu.recado.connect(_diz)
	Loja.eu.mudou.connect(_monta_se)


func _exit_tree() -> void:
	if Loja.eu.recado.is_connected(_diz): Loja.eu.recado.disconnect(_diz)
	if Loja.eu.mudou.is_connected(_monta_se): Loja.eu.mudou.disconnect(_monta_se)


func _recados(onde: Control) -> void:
	_aviso = Ui.rot("", 15, Ui.AMARELO, true, true)
	_aviso.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_aviso.visible = false
	onde.add_child(_aviso)


func _diz(t: String) -> void:
	if not is_instance_valid(_aviso): return
	_aviso.text = t
	_aviso.visible = t != ""


func _monta_se() -> void: if get_child_count(): _monta()


func _monta() -> void:
	var dito := _aviso.text if is_instance_valid(_aviso) else ""
	Ui.limpar(self)
	_recados(self)
	_diz(dito)
	if Loja.eu.ensaio: add_child(Ui.painel(Ui.rot("Loja de teste: os botões funcionam e nada é cobrado.", 14, Ui.CINZA, false, true), 10))
	add_child(_completa())
	add_child(Ui.sobretitulo("Extras para a sua carreira", Ui.destaque, 13))
	for x in Loja.EXTRAS: add_child(_extra(x))
	add_child(Ui.rot("Os extras são opcionais e entram na carreira aberta. Tudo no jogo pode ser conquistado sem eles.", 14, Ui.CINZA, false, true))
	add_child(Ui.bot("Restaurar compras", func(): Loja.eu.restaura()))


func _completa() -> Control:
	var l: Loja = Loja.eu
	var c := Ui.coluna([_capa("portao", 128.0), Ui.tit("Carreira completa", 30)], 8)
	if l.completa:
		c.add_child(Ui.rot("Liberada. Todas as carreiras seguem sem limite de anos.", 16, Ui.BOM, true, true))
		return Ui.painel(c, 14)
	for t in ["Todos os anos depois dos dois primeiros, em todas as carreiras", "Um pagamento só, sem assinatura e sem anúncios"]:
		var v := Icone.no("ok", 18, Ui.BOM)
		v.size_flags_vertical = SIZE_SHRINK_BEGIN
		c.add_child(Ui.linha([v, Ui.cresce(Ui.rot(t, 16, Ui.TINTA, false, true))], 9))
	if jogo.m: c.add_child(Ui.rot("Esta carreira usou %d das %d semanas grátis." % [mini(jogo.m.semana, Loja.LIVRES), Loja.LIVRES], 14, Ui.CINZA, false, true))
	if l.pendente: c.add_child(Ui.rot("Pagamento pendente. A compra entra assim que o Google confirmar.", 14, Ui.AMARELO, false, true))
	c.add_child(Ui.bot(_rotulo(), func(): l.compra(Loja.COMPLETA), true))
	return Ui.painel(c, 14)


func _extra(x: Array) -> Control:
	var m: Mundo = jogo.m
	var sub: String = x[2]
	if m and x[0] != "carta_prestigio": sub = "%s em caixa. %s" % [m.dinheiro(Loja.valor(m, x[0])), Fala.t(x[2])]
	var tx := Ui.cresce(Ui.coluna([Ui.rot(x[1], 17, Ui.TINTA, true, true), Ui.rot(sub, 14, Ui.CINZA, false, true)], 1))
	var p := Loja.eu.preco(x[0])
	var b := Ui.bot(p if p else "Comprar", func(): Loja.eu.compra(x[0]))
	b.size_flags_vertical = SIZE_SHRINK_CENTER
	b.custom_minimum_size.x = 92
	b.disabled = m == null
	var ic := HudCel._bolinha(x[5])
	ic.size_flags_vertical = SIZE_SHRINK_CENTER
	return Ui.painel(Ui.linha([ic, tx, b], 12), 11)
