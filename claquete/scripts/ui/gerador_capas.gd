class_name GeradorCapas
extends BoxContainer
## O gerador de capas do ateliê: uma parede de cortiça com provas presas por tachinha, todas diferentes e com a nota do departamento.
## Dá para pedir outra década ou outro gênero, segurar partes da prancheta, guardar as melhores, pedir variações de uma e cruzar duas.

const LARGURA := 176          ## em que as provas são desenhadas
const CINEMA := "*cinema"   ## só as escolas de composição realista
const NOMES_NOTA := [[88, "Obra de parede"], [72, "Vende bem"], [55, "Cumpre o papel"], [0, "Precisa de trabalho"]]

var t: Tela
var f := {}
var d := {}                   ## o que o filme oferece ao cartaz
var base := {}                ## a capa que está na prancheta
var g := {}                   ## o que a pessoa já pediu para este filme
var prancheta: Callable       ## recebe a capa que vai para a prancheta
var usa: Callable             ## recebe a capa que vira a oficial
var cabeca: Callable          ## monta a escolha do filme

var _folhas := {}             ## chave da textura -> Folha
var _parede: HFlowContainer
var _lado: VBoxContainer
var _conta: Label
var _larga: TextureRect
var _montado := false
var _folha: FolhaCel          ## celular: a capa tocada, de perto


static func palavra(nota: float) -> String:
	for x in NOMES_NOTA: if nota >= x[0]: return x[1]
	return ""


func _ready() -> void:
	add_theme_constant_override("separation", 18)
	if g.is_empty(): g.merge({"levas": [], "leva": -1, "sel": {}, "estilo": CINEMA, "ano": 0, "genero": d.genero, "comp": "", "segura": [], "n": 12 if Ui.cel else 24, "aba": "leva", "ordem": "parede", "par": {}})
	g.segura = t.est.get("presas|" + f.id, g.segura)
	t.est["presas|" + f.id] = g.segura
	Fabrica.pronta.connect(_chegou)
	if g.levas.is_empty(): _nova_leva()
	_monta()


func _exit_tree() -> void:
	if Fabrica.pronta.is_connected(_chegou): Fabrica.pronta.disconnect(_chegou)


func guardadas() -> Array:
	if not f.has("provas"): f.provas = []
	return f.provas


func _leva() -> Array:
	return g.levas[g.leva].capas if g.leva >= 0 and g.leva < g.levas.size() else []


# ---------------------------------------------------------------- pedidos

## O filme visto pelo gerador: pode fingir outra década e outro gênero.
func _pedido() -> Dictionary:
	if f.id == "avulsa":
		d = Cartaz.avulsa(t.m, t.est.avulsa)
		return d
	var x := d.duplicate()
	if g.ano > 0: x.ano = g.ano
	x.genero = g.genero
	return x


func _op() -> Dictionary:
	var es := {}
	if g.estilo == CINEMA: es = {"familia": "cinema"}
	for x in Banco.capas.estilos: if x.nome == g.estilo: es = x
	return {"estilo": es, "comp": g.comp, "base": base, "segura": g.segura, "olho": t.m.nivel("arte"), "tecnica": g.get("tecnica", "")}


func _poe_leva(nome: String, capas: Array) -> void:
	g.levas = g.levas.slice(maxi(0, g.levas.size() - 11))
	var vistas := {}
	for x in capas:
		if nome != "Campanha completa": Cartaz._herda(x.e, base, g.segura)
		var k := Cartaz.assinatura(x.e)
		x.repete = vistas.has(k)
		vistas[k] = true
	g.levas.append({"nome": nome, "capas": capas})
	g.leva = g.levas.size() - 1
	g.aba = "leva"
	g.sel = {}
	g.par = {}


func _nova_leva() -> void:
	_poe_leva("%d propostas" % g.n, Cartaz.leva(_pedido(), hash([d.id, d.titulo, g.levas.size(), g.get("sorte", 0)]), g.n, _op()))
	g.sorte = g.get("sorte", 0) + 1


func _do_roteiro() -> void:
	_poe_leva("O objeto de cena", Cartaz.ideias(_pedido(), base, g.segura))
	_monta()


## O mesmo filme em todas as versões: teaser, uma por personagem, arte, outra época e edições para casa.
func _campanha() -> void:
	_poe_leva("Campanha completa", Versoes.campanha(_pedido(), g.sel.e if g.sel else base, randi(), t.m.ano()))
	_monta()


func _provar() -> void:
	var provas := []
	for x in _leva():
		var info := Fabrica.dados(Capa.chave(x.e, LARGURA))
		if not info:
			t.jogo.avisar("Espere todas as provas ficarem prontas.")
			return
		var y := Cartaz.corrigir(x.e, info, g.segura, x.get("repete", false))
		provas.append({"e": y, "txt": Cartaz.conceito(y)})
	_poe_leva("Revisão · originais na leva anterior", provas)
	_monta()


func _gera() -> void:
	_nova_leva()
	_monta()


func _varia() -> void:
	if g.sel.is_empty(): return
	if is_instance_valid(_folha): _folha.fecha()
	_poe_leva("Parecidas com a escolhida", Cartaz.variacoes(_pedido(), g.sel.e, randi(), 18, _op()))
	_monta()


## Primeira vez marca a capa; a segunda, escolhida na parede, gera as filhas das duas.
func _cruza() -> void:
	if g.sel.is_empty(): return
	g.par = {} if g.par == g.sel else g.sel
	if is_instance_valid(_folha): _folha.fecha()
	_monta_lado()
	_marca()


func _toca(x: Dictionary, duplo: bool) -> void:
	if g.par and g.par != x:
		var a: Dictionary = g.par.e
		_poe_leva("Filhas de duas capas", Cartaz.mistura(_pedido(), a, x.e, randi(), 18))
		_monta()
		return
	g.sel = x
	if Ui.cel:
		_marca()
		_abre_capa()
		return
	if duplo:
		prancheta.call(_sem_caixa(x.e))
		return
	_monta_lado()
	_marca()


func _guarda(x: Dictionary) -> void:
	var v := guardadas()
	var k := _onde(v, x.e)
	if k >= 0: v.remove_at(k)
	else: v.append(x.e.duplicate(true))
	if Ui.cel: _abre_capa()
	else: _monta_lado()
	_marca()
	_diz()


## Fita, disco e moldura mostram a capa; para a prancheta vai só o papel.
static func _sem_caixa(e: Dictionary) -> Dictionary:
	var x := e.duplicate(true)
	x.erase("caixa")
	return x


static func _onde(v: Array, e: Dictionary) -> int:
	for i in v.size(): if hash(v[i]) == hash(e): return i
	return -1


# ---------------------------------------------------------------- montagem

func _monta() -> void:
	if Ui.cel:
		if _montado: t.refaz.call_deferred()
		else: _monta_cel()
		return
	Ui.limpar(self)
	_folhas.clear()
	add_child(_comandos())
	add_child(Ui.enche(_mural()))
	_lado = Ui.coluna([], 9)
	_lado.custom_minimum_size.x = 300
	add_child(_lado)
	_monta_lado()
	_confere()


## Celular: o filme e o pedido em cima, a cortiça embaixo, "Gerar capas" preso no pé. Tocar numa capa abre ela de perto.
func _monta_cel() -> void:
	_montado = true
	vertical = true
	_folhas.clear()
	add_theme_constant_override("separation", 12)
	add_child(Ui.linha([Ui.cresce(cabeca.call()), Ui.bot_ic("ajustes", _abre_pedido, "", 18, "Pedido")], 8))
	add_child(_mural())
	var gera := Ui.bot("Gerar capas", _gera, true)
	gera.icon = Icone.tex("dado", 22, Ui.ESCURO)
	add_child(Ui.pe(gera))
	_confere()


func _abre_pedido() -> void:
	var c := _comandos()
	var fecha := func(q: Callable): return func():
		if is_instance_valid(_folha): _folha.fecha()
		q.call()
	var corrige := Ui.bot("Revisar leva", fecha.call(_provar))
	corrige.disabled = g.aba != "leva" or not _leva()
	c.add_child(Ui.bot("Usar o objeto de cena do roteiro", fecha.call(_do_roteiro)))
	c.add_child(corrige)
	c.add_child(Ui.bot("Campanha completa", fecha.call(_campanha)))
	_folha = FolhaCel.abrir(t.jogo, "Pedido ao departamento", c, true, Ui.bot("Gerar capas", fecha.call(_gera), true))


func _abre_capa() -> void:
	if not g.sel: return
	_lado = Ui.coluna([], 10)
	_monta_lado()
	var pe := Cel.tira_pe(_lado)
	if is_instance_valid(_folha) and _folha.is_inside_tree() and _folha.get_meta("capa", false):
		_folha.troca(_lado)
		_folha.troca_pe(pe)
		return
	_folha = FolhaCel.abrir(t.jogo, "", _lado, true, pe)
	_folha.set_meta("capa", true)


## No celular a opção só fica anotada; a leva nasce no botão.
func _mudou_pedido() -> void:
	if not Ui.cel: _gera()


func _rotulo(txt: String, c: Control) -> VBoxContainer:
	return Ui.coluna([Ui.rot(txt, 13, Ui.CINZA), c], 2)


func _comandos() -> Control:
	var c := Ui.coluna([], 11)
	var solta: bool = f.id == "avulsa"
	var av: Dictionary = t.est.get("avulsa", {})
	if solta: c.add_child(_rotulo("Título", Caderno.campo(d.titulo, func(): return Nomes.titulo(Caderno._sorte(), {"genero": d.genero}, d.ano), func(x): av.titulo = x)))
	var anos := [0]
	for a in range(1920, 2021, 10): anos.append(a)
	c.add_child(_rotulo("Cartaz com cara de", _lista(anos.map(func(a): return [a, "%d, %s" % [t.m.ano(), "hoje" if solta else "ano do filme"] if a == 0 else "Anos %d" % a]), int(g.ano) - int(g.ano) % 10, func(v):
		g.ano = v + 4 if v else 0
		if solta: av.ano = g.ano if v else t.m.ano()
		if g.estilo != "": g.estilo = CINEMA
		_mudou_pedido())))
	var ls := [[CINEMA, "Realistas de cinema"], ["", "Vários estilos"]]
	var da_epoca := Cartaz.estilos(g.ano if g.ano else int(d.ano))
	for x in da_epoca: ls.append([x.nome, x.nome])
	for x in Banco.capas.estilos: if x not in da_epoca: ls.append([x.nome, x.nome + " (outra época)"])
	c.add_child(_rotulo("Estilo e escola de cartaz", _lista(ls, g.estilo, func(v): g.estilo = v; _mudou_pedido())))
	if solta:
		c.add_child(_rotulo("Gênero", _lista(Banco.capas.generos.keys().map(func(k): return [k, Banco.genero(k)]), av.genero, func(v): av.genero = v; _mudou_pedido())))
		c.add_child(_rotulo("Quando se passa", _lista(Banco.roteiros.epocas.keys().map(func(k): return [k, Banco.roteiros.epocas[k].nome]), av.epoca, func(v): av.epoca = v; _mudou_pedido())))
		c.add_child(_rotulo("Onde se passa", _lista([["", "Em lugar nenhum"]] + Banco.locacoes.map(func(l): return [l.id, l.nome]), av.loc, func(v): av.loc = v; _mudou_pedido())))
	else: c.add_child(_rotulo("Clima de", _lista(Banco.capas.generos.keys().map(func(k): return [k, Banco.genero(k) + (" (o do filme)" if k == d.genero else "")]), g.genero, func(v): g.genero = v; _mudou_pedido())))
	var cs := [["", "Todas as composições"]]
	for k in Banco.capas.composicoes: if int(Banco.capas.composicoes[k][1]) <= d.pers.size(): cs.append([k, Banco.capas.composicoes[k][0]])
	c.add_child(_rotulo("Composição", _lista(cs, g.comp, func(v): g.comp = v; _mudou_pedido())))
	c.add_child(_rotulo("Técnica de impressão", _lista([["", "A que combinar"]] + Impressao.NOMES.keys().slice(1).map(func(k): return [k, Impressao.NOMES[k]]), g.get("tecnica", ""), func(v): g.tecnica = v; _mudou_pedido())))
	# partes seguras da prancheta
	var mini := TextureRect.new()
	mini.texture = Capa.textura(base, 160)
	mini.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mini.custom_minimum_size = Vector2(74, 111)
	mini.size_flags_vertical = SIZE_SHRINK_BEGIN
	var partes := Ui.fluxo([], 4)
	for k in Cartaz.PARTES:

		var b := Ui.bot(Cartaz.PARTES[k][0], func():
			if k in g.segura: g.segura.erase(k)
			else: g.segura.append(k)
			if Ui.cel: Ui.marca(partes.get_child(Cartaz.PARTES.keys().find(k)), k in g.segura)
			else: _monta())
		b.add_theme_font_size_override("font_size", 13)
		if k in g.segura: b.icon = Icone.tex("cadeado", 13, Ui.ESCURO)
		Ui.marca(b, k in g.segura)
		partes.add_child(b)
	c.add_child(Ui.painel(Ui.coluna([Ui.rot("Manter da prancheta", 13, Ui.CINZA), Ui.linha([mini, Ui.cresce(partes)], 10)], 6), 10))
	if Ui.cel:
		c.add_child(_rotulo("Quantas por vez", Ui.escolha([[12, "12"], [24, "24"], [36, "36"]], g.n, func(v): g.n = v, 14)))
		return c
	c.add_child(_rotulo("Quantas por vez", Ui.escolha([[12, "12"], [24, "24"], [36, "36"], [60, "60"]], g.n, func(v): g.n = v, 14)))
	var rol := Tela.rola("gerador", c)
	var gera := Ui.bot("Gerar capas", _gera, true)
	gera.icon = Icone.tex("dado", 22, Ui.ESCURO)
	gera.add_theme_font_size_override("font_size", 19)
	var corrige := Ui.bot("Revisar leva", _provar)
	corrige.disabled = g.aba != "leva" or not _leva()
	var tudo := Ui.coluna([cabeca.call(), Ui.linha([Ui.cresce(Ui.bot("Do roteiro", _do_roteiro)), Ui.cresce(corrige)], 5), rol, Ui.bot_ic("mais", _campanha, "Teaser, uma por personagem, cartaz de arte, outra época, fita, disco e parede, a partir da capa marcada", 17, "Campanha completa"), gera], 9)
	tudo.custom_minimum_size.x = 268
	return tudo


static func _lista(itens: Array, atual: Variant, acao: Callable) -> OptionButton:
	var i := 0
	for k in itens.size(): if itens[k][0] == atual: i = k
	var o := Ui.opcoes(itens.map(func(x): return x[1]), i, func(k): acao.call(itens[k][0]))
	o.clip_text = true
	o.fit_to_longest_item = false
	return o


func _cab_cel(ant: Button, prox: Button) -> Control:
	var quais := Ui.escolha([["leva", "Leva %d de %d" % [g.leva + 1, g.levas.size()]], ["guardadas", "Guardadas (%d)" % guardadas().size()]], g.aba, func(x): g.aba = x; g.sel = {}; _monta(), 14)
	var nota := Ui.bot("Pela nota", func(): g.ordem = "parede" if g.ordem == "nota" else "nota"; _monta())
	nota.add_theme_font_size_override("font_size", 14)
	Ui.marca(nota, g.ordem == "nota")
	_conta.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var c := Ui.coluna([Ui.linha([quais, Ui.espaco(), nota], 6)], 8)
	var l := Ui.linha([Ui.cresce(_conta)], 6)
	if g.levas.size() > 1:
		l.add_child(ant)
		l.add_child(prox)
	else:
		ant.free()
		prox.free()
	c.add_child(l)
	return c


func _mural() -> Control:
	var v: Array = _leva() if g.aba == "leva" else guardadas().map(func(e): return {"e": e, "txt": Cartaz.conceito(e)})
	_conta = Ui.rot("", 14, Ui.CINZA)
	var ant := Ui.bot_ic("voltar", func(): g.leva -= 1; g.sel = {}; _monta(), "Leva anterior", 15)
	ant.disabled = g.leva <= 0
	var prox := Ui.bot_ic("avante", func(): g.leva += 1; g.sel = {}; _monta(), "Leva seguinte", 15)
	prox.disabled = g.leva >= g.levas.size() - 1
	var cab: Control = _cab_cel(ant, prox) if Ui.cel else Ui.linha([Ui.escolha([["leva", "Leva %d de %d" % [g.leva + 1, g.levas.size()]], ["guardadas", "Guardadas (%d)" % guardadas().size()]], g.aba, func(x): g.aba = x; g.sel = {}; _monta(), 14), ant, prox, Ui.cresce(_conta), Ui.escolha([["parede", "Como saíram"], ["nota", "Pela nota"]], g.ordem, func(x): g.ordem = x; _arruma(), 14)], 6)
	if g.aba != "leva" and is_instance_valid(ant):
		ant.visible = false
		prox.visible = false
	_parede = Ui.fluxo([], 14 if Ui.cel else 20)
	_parede.add_theme_constant_override("v_separation", 14)
	_parede.alignment = FlowContainer.ALIGNMENT_CENTER
	var k := 0
	for x in v:
		var fo := Folha.new(x, k)
		fo.tocou.connect(func(duplo): _toca(x, duplo))
		_folhas[Capa.chave(x.e, LARGURA)] = fo
		fo.tex = Capa.textura(x.e, LARGURA)
		_parede.add_child(fo)
		k += 1
	var corpo: Control = Ui.margem(_parede, 16, 18, 4, 18)
	if v.is_empty(): corpo = Tela.vazio("Nenhuma capa guardada", "Abra uma leva, escolha as que têm futuro e guarde aqui para comparar.")
	if Ui.cel:
		var tudo := PanelContainer.new()
		tudo.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
		tudo.add_child(Cortica.new())
		tudo.add_child(corpo)
		return Ui.coluna([cab, tudo], 10)
	var fundo := Cortica.new()
	Ui.enche(fundo)
	var rol := Tela.rola("mural|%s|%d" % [g.aba, g.leva], corpo)
	rol.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	fundo.add_child(rol)
	return Ui.coluna([cab, fundo], 8)


# ---------------------------------------------------------------- notas

func _chegou(chave: String) -> void:
	if _folhas.has(chave): _confere()
	if is_instance_valid(_larga) and g.sel and chave == Capa.chave(g.sel.e, 520): _larga.texture = Capa.textura(g.sel.e, 520)


## Dá nota ao que já foi desenhado; com a leva inteira pronta, aponta a melhor.
func _confere() -> void:
	var falta := 0
	var melhor: Folha
	for k in _folhas:
		var fo: Folha = _folhas[k]
		var info: Dictionary = Fabrica.dados(k)
		if info.is_empty():
			falta += 1
			continue
		if not fo.x.has("nota"):
			var a := Cartaz.avaliar(t.m, d, fo.x.e, info)
			fo.x.nota = a.nota
			fo.x.itens = a.itens
			fo.x.alertas = Cartaz.conferir(fo.x.e, info, fo.x.get("repete", false))
			fo.queue_redraw()
		if melhor == null or fo.x.nota > melhor.x.nota: melhor = fo
	if falta == 0 and melhor and not g.sel:
		g.sel = melhor.x
		_monta_lado()
	for fo in _folhas.values(): fo.melhor = falta == 0 and fo == melhor and _folhas.size() > 1
	if falta == 0 and g.ordem == "nota": _arruma()
	_marca()
	_diz(falta)


func _diz(falta := 0) -> void:
	if not is_instance_valid(_conta): return
	if falta > 0: _conta.text = "  Desenhando: %d de %d" % [_folhas.size() - falta, _folhas.size()]
	elif g.par: _conta.text = "  Agora clique na capa que vai cruzar com a marcada"
	elif g.aba == "leva" and g.leva >= 0: _conta.text = "  " + g.levas[g.leva].nome
	else: _conta.text = ""


func _marca() -> void:
	var v := guardadas()
	for fo in _folhas.values():
		fo.sel = g.sel and is_same(fo.x, g.sel)
		fo.par = g.par and is_same(fo.x, g.par)
		fo.guardada = _onde(v, fo.x.e) >= 0
		fo.queue_redraw()
	_diz(_folhas.values().filter(func(fo): return not fo.x.has("nota")).size())


func _arruma() -> void:
	var v := _folhas.values()
	if g.ordem == "nota": v.sort_custom(func(a, b): return a.x.get("nota", 0.0) > b.x.get("nota", 0.0))
	else: v.sort_custom(func(a, b): return a.ordem < b.ordem)
	for i in v.size(): _parede.move_child(v[i], i)


# ---------------------------------------------------------------- a escolhida

func _monta_lado() -> void:
	if not is_instance_valid(_lado) or _lado.is_queued_for_deletion(): return
	Ui.limpar(_lado)
	if not g.sel:
		_lado.add_child(Tela.vazio("", "Clique numa capa para ver de perto."))
		return
	var x: Dictionary = g.sel
	_larga = TextureRect.new()
	_larga.texture = Capa.textura(x.e, 520) if Fabrica.dados(Capa.chave(x.e, 520)) else Capa.textura(x.e, LARGURA)
	Capa.textura(x.e, 520)
	_larga.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_larga.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_larga.custom_minimum_size = Vector2(230, 345) if Ui.cel else Vector2(170, 255)
	_lado.add_child(Ui.enche(_larga))
	if x.has("nota"):
		_lado.add_child(Ui.linha([Ui.selo(x.nota, 50), Ui.cresce(Ui.coluna([Ui.tit(palavra(x.nota), 24), Ui.rot(Cartaz.conceito(x.e), 13, Ui.CINZA, false, true)], -2))], 10))
		var gr := Ui.grade(2, [], 4)
		gr.add_theme_constant_override("h_separation", 14)
		for q in x.itens: gr.add_child(Ui.cresce(Ui.coluna([Ui.linha([Ui.cresce(Ui.rot(q[0], 13, Ui.CINZA)), Ui.rot(str(int(q[1])), 13, Ui.cor_nota(q[1]), true)], 4), Ui.barra(q[1], Ui.cor_nota(q[1]), 4)], 0)))
		_lado.add_child(gr)
		var pior: Array = x.itens[0]
		for q in x.itens: if q[1] < pior[1]: pior = q
		var avisos: Array = x.get("alertas", [])
		if avisos:
			var text := " · ".join(avisos.map(func(k): return Cartaz.AVISOS[k]))
			_lado.add_child(Ui.rot(text, 13, Ui.MEDIO, false, true))
		else:
			_lado.add_child(Ui.rot(pior[2], 13, Ui.TINTA, false, true))
	var tem := _onde(guardadas(), x.e) >= 0
	var bots := Ui.grade(2, [], 6)
	bots.add_child(Ui.bot_ic("mais", _varia, "18 versões desta capa, cada uma com uma parte trocada", 16, "Variações"))
	bots.add_child(Ui.bot_ic("repetir", _cruza, "Escolha outra capa na parede: nascem filhas com pedaços das duas", 16, "Desistir" if g.par else "Cruzar"))
	bots.add_child(Ui.bot_ic("estrela" if tem else "estrela_o", _guarda.bind(x), "Tirar das guardadas" if tem else "Guardar para comparar depois", 16, "Guardada" if tem else "Guardar"))
	if f.id != "avulsa": bots.add_child(Ui.bot_ic("ok", func():
		if is_instance_valid(_folha): _folha.fecha()
		usa.call(_sem_caixa(x.e), x.get("nota", 60.0)), "Vira a capa oficial sem passar pela prancheta", 16, "Usar já"))
	for b in bots.get_children(): Ui.cresce(b)
	_lado.add_child(bots)
	_lado.add_child(Ui.pe(Ui.bot("Levar para a prancheta", func():
		if is_instance_valid(_folha): _folha.fecha()
		prancheta.call(_sem_caixa(x.e)), true)))


# ---------------------------------------------------------------- peças

## Uma prova presa na parede: torta, com sombra, tachinha, nota e legenda. Endireita e cresce quando o ponteiro passa.
class Folha extends Control:
	signal tocou(duplo: bool)
	const L := 158.0
	const TACHAS := [Color("d8433b"), Color("e8b23a"), Color("3f8fd2"), Color("4fae6a"), Color("e7e2d6")]
	var x := {}
	var tex: Texture2D
	var ordem := 0
	var giro := 0.0
	var sel := false
	var par := false
	var guardada := false
	var melhor := false
	var _k := 0.0

	func _init(x_: Dictionary, i: int) -> void:
		x = x_
		ordem = i
		giro = deg_to_rad(fmod(absf(sin(i * 12.9898 + 4.1) * 437.58), 1.0) * 5.0 - 2.5)
		custom_minimum_size = Vector2(L, L * 1.5 + 34)
		mouse_default_cursor_shape = CURSOR_POINTING_HAND
		focus_mode = FOCUS_ALL
		tooltip_text = x.txt
		mouse_entered.connect(_sobe.bind(1.0))
		mouse_exited.connect(_sobe.bind(0.0))
		focus_entered.connect(_sobe.bind(1.0))
		focus_exited.connect(_sobe.bind(0.0))

	func _sobe(a: float) -> void:
		if not is_inside_tree(): return
		z_index = 1 if a > 0.0 else 0
		create_tween().tween_method(func(v): _k = v; queue_redraw(), _k, a, 0.13)

	func _gui_input(ev: InputEvent) -> void:
		if Ui.tocou(ev) or ev.is_action_pressed("ui_accept"):
			accept_event()
			tocou.emit(ev is InputEventMouseButton and ev.double_click)

	func _draw() -> void:
		var h := L * 1.5
		draw_set_transform(Vector2(L * 0.5, 12), giro * (1.0 - _k), Vector2.ONE * (1.0 + 0.045 * _k))
		var r := Rect2(-L * 0.5, 0, L, h)
		draw_rect(Rect2(r.position + Vector2(4, 6) * (1.0 + _k), r.size), Color(0, 0, 0, 0.34))
		draw_rect(r, Color("e9e3d3"))
		if x.has("nota"): draw_texture_rect(tex, r, false)
		else:
			for i in 3: draw_line(Vector2(-L * 0.3, h * (0.74 + i * 0.06)), Vector2(L * (0.3 - 0.1 * i), h * (0.74 + i * 0.06)), Color("b9b09a"), 4)
			draw_arc(Vector2(0, h * 0.36), L * 0.2, 0, TAU, 32, Color("b9b09a"), 3, true)
		draw_polyline(PackedVector2Array([r.position, Vector2(r.end.x, 0), r.end, Vector2(r.position.x, r.end.y), r.position]), Color(0.12, 0.09, 0.07, 0.6), 1.6, true)
		if sel or par: draw_rect(r.grow(3), Ui.AMARELO if sel else Color("6fc3ff"), false, 5)
		draw_circle(Vector2(1.5, 7.5), 6.5, Color(0, 0, 0, 0.35), true, -1, true)
		draw_circle(Vector2(0, 5), 6.5, TACHAS[ordem % TACHAS.size()], true, -1, true)
		draw_circle(Vector2(-2, 3), 2, Color(1, 1, 1, 0.65), true, -1, true)
		if x.has("nota"):
			var o := Vector2(L * 0.5 - 13, h - 11)
			draw_circle(o, 18, Color(0, 0, 0, 0.5), true, -1, true)
			draw_circle(o, 16, Ui.cor_nota(x.nota).darkened(0.45), true, -1, true)
			draw_arc(o, 16, 0, TAU, 32, Ui.cor_nota(x.nota), 2, true)
			draw_string(Ui.titulo, o + Vector2(-16, 7), str(int(round(x.nota))), HORIZONTAL_ALIGNMENT_CENTER, 32, 20, Color.WHITE)
		if guardada: draw_texture_rect(Icone.tex("estrela", 22, Ui.AMARELO), Rect2(L * 0.5 - 26, 5, 22, 22), false)
		draw_set_transform(Vector2.ZERO)
		var txt: String = "a melhor da leva" if melhor else x.txt
		var fo := Ui.forte if melhor else Ui.texto
		draw_string(fo, Vector2(0, h + 29), _curto(txt, fo), HORIZONTAL_ALIGNMENT_CENTER, L, 13, Color("ffe08a") if melhor else Color("efe3cf"))

	func _curto(txt: String, fo: Font) -> String:
		txt = Fala.t(txt)
		while fo.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x > L - 2 and ", " in txt: txt = txt.left(txt.rfind(", "))
		return txt


## Painel de cortiça, desenhado uma vez e repetido.
class Cortica extends Control:
	func _init() -> void:
		clip_contents = true
		texture_repeat = TEXTURE_REPEAT_ENABLED

	func _draw() -> void:
		draw_texture_rect(Fabrica.textura("cortica", _tira, true), Rect2(Vector2.ZERO, size), true)
		for i in 7: draw_rect(Rect2(Vector2.ONE * i, size - Vector2.ONE * i * 2), Color(0, 0, 0, 0.26 - i * 0.035), false, 1)

	static func _tira() -> Image:
		var r := RandomNumberGenerator.new()
		r.seed = 11
		var n := 256
		var im := Image.create_empty(n, n, false, Image.FORMAT_RGBA8)
		im.fill(Color("5a4029"))
		for i in 2600:
			var c := Color("7d5b3b") if i % 3 == 0 else (Color("3f2b1b") if i % 3 == 1 else Color("69492f"))
			var w := r.randi_range(1, 5)
			var h := r.randi_range(1, 4)
			im.fill_rect(Rect2i(r.randi_range(0, n - w), r.randi_range(0, n - h), w, h), im.get_pixel(r.randi() % n, r.randi() % n).lerp(c, r.randf_range(0.25, 0.7)))
		return im
