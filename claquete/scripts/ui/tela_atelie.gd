extends Tela
## Ateliê: a capa do filme numa prancheta de verdade. Dá para arrastar, girar a roda, trocar tudo e pedir provas ao departamento.

const MODOS := [["gerador", "Gerador de capas"], ["folha", "Prancheta"], ["parede", "Na parede"], ["mini", "De longe"]]
const PAINEIS := [["ideia", "Ideias"], ["campanha", "Campanha"], ["comp", "Composição"], ["fundo", "Cenário"], ["gente", "Personagens"], ["simbolo", "Símbolo"], ["titulo", "Título"], ["texto", "Textos"], ["cor", "Cores"], ["luz", "Luz"], ["fim", "Acabamento"]]
const EXPRS := {"neutro": "Neutra", "sorriso": "Sorriso", "riso": "Riso", "charme": "Charme", "serio": "Séria", "determinado": "Decidida", "furia": "Fúria", "medo": "Medo", "grito": "Grito", "surpresa": "Surpresa", "tristeza": "Tristeza"}
var LARG := 250.0 if Ui.cel else 456.0

var f := {}
var d := {}          ## o que o filme oferece ao cartaz
var e := {}          ## a capa na prancheta
var _nota := {}
var _folha: Control
var _aval: Control
var _tex: Texture2D
var _pega := ""      ## o que o mouse segura: titulo, motivo ou gente:N
var _de := Vector2.ZERO
var _mudou := false


func _filmes() -> Array:
	var v := m.filmes.values().filter(func(x): return not x.get("empresa_anterior", false) and (x.fase != "catalogo" or x.lancado > m.semana - 52))
	v.sort_custom(func(a, b): return _vez(a) < _vez(b))
	return v


func _vez(x: Dictionary) -> int:
	return {"pronto": 0, "pos": 1, "filmagem": 2, "pre": 3, "desenvolvimento": 4, "cartaz": 5}.get(x.fase, 6)


func topo() -> Control:
	_abre()
	if Ui.cel: return Ui.guias([["gerador", "Gerador"]] + MODOS.slice(1), est.ver, func(v): jogo.rola_pagina(0); muda("ver", v))
	return Ui.escolha(MODOS, est.ver, func(v): muda("ver", v), 15)


## Escolhe o filme, ou a capa avulsa quando não há nenhum, e põe a capa dele na prancheta.
func _abre() -> void:
	var fs := _filmes()
	if fs.is_empty() or (est.get("filme", "") == "avulsa" and est.get("veio", "") == jogo.filme_sel):
		if not est.has("avulsa"):
			var sorte := Caderno._sorte()
			var g: String = Banco.capas.generos.keys()[sorte.randi() % Banco.capas.generos.size()]
			est.avulsa = {"titulo": Nomes.titulo(sorte, {"genero": g}, m.ano()), "genero": g, "ano": m.ano(), "semente": sorte.randi(), "loc": "", "epoca": "atual", "provas": []}
		var a: Dictionary = est.avulsa
		f = {"id": "avulsa", "titulo": a.titulo, "genero": a.genero, "papeis": [], "capa": {}, "capa_nota": 0.0, "data": -1, "lancado": -1, "fase": "desenvolvimento", "provas": a.provas}
		d = Cartaz.avulsa(m, a)
		est.filme = "avulsa"
		est.veio = jogo.filme_sel
	else:
		f = filme_em_foco(fs)
		d = Cartaz.dados(m, f)
	var k: String = "capa|" + f.id
	if not est.has(k):
		est[k] = (Cartaz.sugerir(d, hash(d.titulo)) if f.id == "avulsa" else Cartaz.de(m, f)).duplicate(true)
		est["hist|" + f.id] = [est[k].duplicate(true)]
		est["pos|" + f.id] = 0
		if f.capa_nota <= 0.0: est.ver = "gerador"
	if not est.has("ver"): est.ver = "folha"
	e = est[k]
	if not est.has("presas|" + f.id): est["presas|" + f.id] = []


func _escolhe_filme(id: String) -> void:
	est.filme = id
	if id == "avulsa": est.veio = jogo.filme_sel
	else: jogo.filme_sel = id
	jogo.atualizar()


func _lista_filmes() -> OptionButton:
	var o := OptionButton.new()
	o.clip_text = true
	o.set_meta("cel_quer", 150.0)
	var fs := _filmes()
	for i in fs.size():
		o.add_item(fs[i].titulo)
		o.set_item_metadata(i, fs[i].id)
		if fs[i].id == f.id: o.select(i)
	o.add_item("Capa avulsa, sem filme")
	o.set_item_metadata(fs.size(), "avulsa")
	if f.id == "avulsa": o.select(fs.size())
	o.item_selected.connect(func(i): _escolhe_filme(o.get_item_metadata(i)))
	return o


func monta() -> Control:
	_abre()
	if est.ver == "gerador":
		var g := GeradorCapas.new()
		g.t = self
		g.f = f
		g.d = d
		g.base = e
		var kg: String = "gerador|" + f.id
		if not est.has(kg): est[kg] = {}
		g.g = est[kg]
		g.cabeca = _lista_filmes
		g.prancheta = func(x: Dictionary):
			est.ver = "folha"
			_guarda_hist(x.duplicate(true))
			jogo.atualizar()
		g.usa = func(x: Dictionary, nota: float):
			_guarda_hist(x.duplicate(true))
			_aprova(est["capa|" + f.id], nota)
		return g
	if Ui.cel: return _monta_cel()
	var esq := _coluna()
	var dir := _opcoes()
	dir.custom_minimum_size.x = 512
	dir.size_flags_horizontal = SIZE_FILL
	return Ui.linha([esq, Ui.enche(_prancheta()), dir], 20)


## No celular: o papel em cima, as peças de cada parte numa fileira logo embaixo, e a nota no fim.
func _monta_cel() -> Control:
	_aval = Ui.coluna([], 9)
	var usar := Ui.bot("Guardar como imagem", _exporta, true) if f.id == "avulsa" else Ui.bot("Usar esta capa", func(): _aprova(e, float(_nota.get("nota", 60.0))), true)
	var c := Ui.coluna([Ui.cresce(_lista_filmes()), _prancheta()], 12)
	if est.ver == "folha":
		var p: String = est.get("painel", "ideia")
		var ab := Fichas.nova(PAINEIS, p, func(v): muda("painel", v))
		ab.set_meta("nome", "partes")
		c.add_child(ab)
		c.add_child(_corpo_opcoes(p))
	c.add_child(Ui.painel(Ui.coluna([_aval] + ([Ui.rot("A capa em uso tem nota %d." % int(f.capa_nota), 13, Ui.CINZA)] if f.capa_nota > 0 else []), 9), 14))
	c.add_child(Ui.pe(usar))
	return c


## Sem roda de mouse, o tamanho do que foi tocado por último muda nestes botões.
var _ultimo := ""
var _mira: Control
func _botoes_mira() -> void:
	if not is_instance_valid(_mira): return
	Ui.limpar(_mira)
	if _ultimo == "":
		_mira.add_child(Ui.ao_lado(Ui.rot("Arraste o título, o símbolo ou as pessoas no papel.", 13, Ui.CINZA), HORIZONTAL_ALIGNMENT_CENTER))
		return
	var nome := "Título" if _ultimo == "titulo" else ("Símbolo" if _ultimo == "motivo" else "Pessoa")
	var l := Ui.linha([Ui.espaco(), Ui.bot("−", _aumenta.bind(-1.0)), Ui.ao_lado(Ui.larg(Ui.rot(nome, 14, Ui.TINTA, true), 78), HORIZONTAL_ALIGNMENT_CENTER), Ui.bot("+", _aumenta.bind(1.0)), Ui.espaco()], 8)
	for b in l.get_children(): if b is Button: b.custom_minimum_size.x = 56
	_mira.add_child(l)


func _aumenta(roda: float) -> void:
	_escala(_ultimo, roda)
	_grava()


func _escala(s: String, roda: float) -> bool:
	if s == "titulo": e.tam = clampf(e.tam + roda * 0.05, 0.5, 1.6)
	elif s == "motivo": e.mt = clampf(e.mt * (1.0 + roda * 0.07), 0.2, 2.4)
	elif s.begins_with("gente:"): _ajuste(s.get_slice(":", 1).to_int(), Vector2.ZERO, 1.0 + roda * 0.06)
	else: return false
	return true


# ---------------------------------------------------------------- filme e avaliação

func _coluna() -> Control:
	_aval = Ui.coluna([], 9)
	var usar := Ui.bot("Guardar como imagem", _exporta, true) if f.id == "avulsa" else Ui.bot("Usar esta capa", func(): _aprova(e, float(_nota.get("nota", 60.0))), true)
	var c := Ui.coluna([_lista_filmes(), rola("aval", _aval), usar], 12)
	if f.capa_nota > 0: c.add_child(Ui.rot("A capa em uso tem nota %d." % int(f.capa_nota), 13, Ui.CINZA))
	c.custom_minimum_size.x = 268
	c.size_flags_horizontal = SIZE_FILL
	return c


func _aprova(x: Dictionary, nota: float) -> void:
	f.capa = x.duplicate(true)
	f.capa_nota = nota
	m._obras.erase(f.id)
	m.salvar()
	jogo.avisar("Capa de %s aprovada, com nota %d." % [f.titulo, int(f.capa_nota)])
	jogo.atualizar()


func _avalia() -> void:
	var info: Dictionary = Fabrica.dados(Capa.chave(e, 520))
	if info.is_empty() or not is_instance_valid(_aval): return
	_nota = Cartaz.avaliar(m, d, e, info)
	Ui.limpar(_aval)
	_aval.add_child(Ui.linha([Ui.selo(_nota.nota, 74), Ui.coluna([Ui.tit(GeradorCapas.palavra(_nota.nota), 26), Ui.rot("nota do departamento", 13, Ui.CINZA)], -2)], 12))
	var avisos := Cartaz.conferir(e, info)
	if avisos:
		_aval.add_child(Ui.rot(" · ".join(avisos.map(func(k): return Cartaz.AVISOS[k])), 13, Ui.MEDIO, true, true))
	_aval.add_child(Ui.bot("Corrigir título" if avisos else "Comparar títulos", _revisar.bind(info)))
	for x in _nota.itens:
		_aval.add_child(Ui.coluna([Ui.linha([Ui.cresce(Ui.rot(x[0], 14, Ui.TINTA, true)), Ui.rot(str(int(x[1])), 14, Ui.cor_nota(x[1]), true)]), Ui.barra(x[1], Ui.cor_nota(x[1]), 5), Ui.rot(x[2], 13, Ui.CINZA, false, true)], 2))


# ---------------------------------------------------------------- prancheta

func _prancheta() -> Control:
	var modo: String = est.get("ver", "folha")
	var meio: Control
	match modo:
		"parede": meio = _parede()
		"mini": meio = _miniaturas()
		_: meio = _papel()
	var pos: int = est["pos|" + f.id]
	var des := Ui.bot_ic("voltar", _volta.bind(-1), "Desfazer", 16)
	des.disabled = pos <= 0
	var ref := Ui.bot_ic("avante", _volta.bind(1), "Refazer", 16)
	ref.disabled = pos >= est["hist|" + f.id].size() - 1
	var barra := Ui.linha([des, ref, Ui.bot("Surpreenda-me", func(): _troca(Cartaz.sugerir(d, randi()))), Ui.espaco(), Ui.bot_ic("salvar", _exporta, "Guardar como imagem", 17)], 6)
	return Ui.coluna([Ui.enche(meio), barra], 10)


func _papel() -> Control:
	_folha = Control.new()
	_folha.custom_minimum_size = Vector2(LARG, LARG * 1.5)
	_folha.size_flags_horizontal = SIZE_SHRINK_CENTER
	_folha.size_flags_vertical = SIZE_SHRINK_CENTER
	_tex = Capa.textura(e, 520)
	_folha.draw.connect(func():
		_folha.draw_rect(Rect2(Vector2(7, 9), _folha.size), Color(0, 0, 0, 0.4))
		_folha.draw_texture_rect(_tex, Rect2(Vector2.ZERO, _folha.size), false)
		if est.get("margem", false):
			var r := Rect2(Cartaz.SEGURA.position * LARG * 0.5, Cartaz.SEGURA.size * LARG * 0.5)
			_folha.draw_rect(r, Color(0.2, 0.97, 0.8, 0.82), false, 1.5)
			_folha.draw_line(Vector2(LARG * 0.5, 0), Vector2(LARG * 0.5, LARG * 1.5), Color(0.2, 0.97, 0.8, 0.3))
		var q := _alca(_pega if _pega != "" else _sob(_folha.get_local_mouse_position()))
		if q.size.x > 0.0: _folha.draw_rect(q, Color(1, 1, 1, 0.75), false, 1.5))
	_folha.gui_input.connect(_mexe)
	_folha.mouse_exited.connect(_folha.queue_redraw)
	_folha.mouse_default_cursor_shape = CURSOR_MOVE
	_folha.tooltip_text = ""
	if Ui.cel: _folha.mouse_filter = MOUSE_FILTER_PASS
	if not Fabrica.pronta.is_connected(_chegou): Fabrica.pronta.connect(_chegou)
	_avalia.call_deferred()
	if Ui.cel:
		_mira = Ui.coluna([], 0)
		_botoes_mira()
		return Ui.coluna([_folha, _mira], 14)
	return Ui.coluna([Ui.enche(Control.new()), _folha, Ui.enche(Control.new())], 0)


func _chegou(chave: String) -> void:
	if is_instance_valid(_folha): _folha.queue_redraw()
	if chave == Capa.chave(e, 520): _avalia()


func _info() -> Dictionary:
	var i: Dictionary = Fabrica.dados(Capa.chave(e, 520))
	return i if i else Fabrica.dados(Capa.chave(e, 240))


## O que está embaixo do ponteiro.
func _sob(p: Vector2) -> String:
	if p.x < 0 or p.y < 0 or p.x > _folha.size.x or p.y > _folha.size.y: return ""
	var u := p / LARG * 2.0
	var i := _info()
	if i.is_empty(): return ""
	var presas: Array = est["presas|" + f.id]
	if Capa.area_titulo(e, i.titulo).grow(0.03).has_point(u): return "" if "comp" in presas else "titulo"
	if e.motivo != "" and u.distance_to(Vector2(e.mx, e.my)) < e.mt * 0.5 and e.comp in ["motivo", "vista", "letras", "silhueta"]: return "" if "simbolo" in presas else "motivo"
	for k in range(i.get("quem", []).size() - 1, -1, -1):
		var r: Rect2 = i.rostos[k]
		if r.grow(r.size.x * 0.35).merge(Rect2(r.position + Vector2(-r.size.x * 0.4, r.size.y), Vector2(r.size.x * 1.8, r.size.y * 1.4))).has_point(u): return "" if "gente" in presas else "gente:%d" % i.quem[k]
	if e.motivo != "" and u.distance_to(Vector2(e.mx, e.my)) < e.mt * 0.5: return "" if "simbolo" in presas else "motivo"
	return ""


func _alca(q: String) -> Rect2:
	var i := _info()
	var k := LARG / 2.0
	if q == "" or i.is_empty(): return Rect2()
	if q == "titulo":
		var area := Capa.area_titulo(e, i.titulo)
		return Rect2(area.position * k, area.size * k)
	if q == "motivo": return Rect2((Vector2(e.mx, e.my) - Vector2.ONE * e.mt * 0.5) * k, Vector2.ONE * e.mt * k)
	var n := q.get_slice(":", 1).to_int()
	var j: int = i.get("quem", []).find(n)
	return Rect2(i.rostos[j].position * k, i.rostos[j].size * k) if j >= 0 else Rect2()


func _mexe(ev: InputEvent) -> void:
	if Ui.cel and _pega != "": _folha.accept_event()      # segurando uma peça, a página não rola
	if ev is InputEventMouseButton:
		var roda := 1.0 if ev.button_index == MOUSE_BUTTON_WHEEL_UP else (-1.0 if ev.button_index == MOUSE_BUTTON_WHEEL_DOWN else 0.0)
		if roda != 0.0 and ev.pressed:
			_folha.accept_event()
			if not _escala(_sob(ev.position), roda): return
			_mudou = true
			_rapido()
			_pausa()
		elif ev.button_index == MOUSE_BUTTON_LEFT:
			if ev.pressed:
				_pega = _sob(ev.position)
				_de = ev.position
				if Ui.cel and _pega != "":
					Dedo.preso = true
					_folha.accept_event()
					_ultimo = _pega
					_botoes_mira.call_deferred()
			elif _pega != "":
				_pega = ""
				if _mudou: _grava()
	elif ev is InputEventMouseMotion:
		if _pega == "":
			_folha.queue_redraw()
			return
		var v: Vector2 = (ev.position - _de) / LARG * 2.0
		if v.length() < 0.012: return
		_de = ev.position
		_mudou = true
		if _pega == "titulo": e.ty = clampf(e.ty + v.y / 3.0, 0.06, 0.95)
		elif _pega == "motivo":
			e.mx = clampf(e.mx + v.x, 0.0, 2.0)
			e.my = clampf(e.my + v.y, 0.0, 3.0)
		else: _ajuste(_pega.get_slice(":", 1).to_int(), v, 1.0)
		_rapido()


func _ajuste(i: int, v: Vector2, z: float) -> void:
	if not e.has("pos"): e.pos = {}
	var a: Array = e.pos.get(i, [0.0, 0.0, 1.0])
	e.pos[i] = [snappedf(a[0] + v.x, 0.005), snappedf(a[1] + v.y, 0.005), clampf(a[2] * z, 0.4, 2.6)]


## Durante o arrasto, uma prova menor basta.
func _rapido() -> void:
	if Fabrica._espera.size() > 1: return
	_tex = Capa.textura(e, 240)
	_folha.queue_redraw()


var _relogio: SceneTreeTimer
func _pausa() -> void:
	_relogio = get_tree().create_timer(0.35)
	var r := _relogio
	r.timeout.connect(func(): if r == _relogio and _mudou: _grava())


func _grava() -> void:
	_mudou = false
	_troca(e)


## Troca a capa da prancheta e guarda no histórico.
func _troca(nova: Dictionary) -> void:
	_guarda_hist(nova)
	refaz()


func _guarda_hist(nova: Dictionary) -> void:
	var k: String = "capa|" + f.id
	var h: Array = est["hist|" + f.id]
	var p: int = est["pos|" + f.id]
	Cartaz._herda(nova, h[p], est["presas|" + f.id])
	h.resize(p + 1)
	h.append(nova.duplicate(true))
	if h.size() > 60: h.pop_front()
	est["pos|" + f.id] = h.size() - 1
	est[k] = nova


func _volta(q: int) -> void:
	var h: Array = est["hist|" + f.id]
	est["pos|" + f.id] = clampi(est["pos|" + f.id] + q, 0, h.size() - 1)
	est["capa|" + f.id] = h[est["pos|" + f.id]].duplicate(true)
	refaz()


func _poe(campo: String, v: Variant) -> void:
	e[campo] = v
	_troca(e)


func _exporta() -> void:
	var pasta := OS.get_system_dir(OS.SYSTEM_DIR_PICTURES)
	if pasta == "" or not DirAccess.dir_exists_absolute(pasta): pasta = OS.get_user_data_dir()
	var arq := "%s/%s.png" % [pasta, String(f.titulo).validate_filename()]
	var im: Image = Capa.monta(e, 1000).img
	jogo.avisar("Imagem guardada em %s" % arq if im.save_png(arq) == OK else "Não foi possível gravar em %s" % pasta)


## A capa ao lado do que estreia na mesma época: é assim que o público vai ver.
func _parede() -> Control:
	var outros := Rivais.proximos(m, f.data if f.data >= 0 else m.semana + 4, 5).filter(func(o): return o.id != f.id)
	outros.sort_custom(func(a, b): return a.bil > b.bil)
	var fichas := outros.slice(0, 6).map(func(o): return Poster.ficha(m, o))
	fichas.insert(mini(3, fichas.size()), e)
	var c := Control.new()
	c.custom_minimum_size = Vector2(384, 400) if Ui.cel else Vector2(500, 600)
	var ts := fichas.map(func(x): return Capa.textura(x, 360 if x == e else 240))
	for t in ts: t.changed.connect(c.queue_redraw)
	c.draw.connect(func():
		var W := c.size.x
		var H := c.size.y
		c.draw_rect(Rect2(0, 0, W, H), Color("3a2226"))
		for i in int(W / 26) + 1: c.draw_rect(Rect2(i * 26, 0, 13, H * 0.86), Color("44282d"))
		c.draw_rect(Rect2(0, H * 0.86, W, H * 0.14), Color("1c1416"))
		c.draw_rect(Rect2(0, H * 0.86, W, 7), Color("c9a25a"))
		var larg := W / 4.0 - (14.0 if Ui.cel else 26.0)
		for i in ts.size():
			var linha_ := 0 if i < 4 else 1
			var n := 4 if linha_ == 0 else ts.size() - 4
			var x := W * 0.5 + (i - (0 if linha_ == 0 else 4) - (n - 1) * 0.5) * (larg + (12.0 if Ui.cel else 24.0)) - larg * 0.5
			var y := 34.0 + linha_ * (larg * 1.5 + 40.0)
			if y + larg * 1.5 > H * 0.86: continue
			c.draw_rect(Rect2(x - 7, y - 7, larg + 14, larg * 1.5 + 14), Color("c9a25a"))
			c.draw_rect(Rect2(x - 4, y - 4, larg + 8, larg * 1.5 + 8), Color("20130f"))
			c.draw_texture_rect(ts[i], Rect2(x, y, larg, larg * 1.5), false)
			c.draw_polygon(PackedVector2Array([Vector2(x + larg * 0.5 - 14, y - 26), Vector2(x + larg * 0.5 + 14, y - 26), Vector2(x + larg + 6, y + larg * 0.75), Vector2(x - 6, y + larg * 0.75)]), PackedColorArray([Color(1, 0.94, 0.75, 0.24), Color(1, 0.94, 0.75, 0.24), Color(1, 0.94, 0.75, 0), Color(1, 0.94, 0.75, 0)])))
	_tex = Capa.textura(e, 520)
	if not Fabrica.pronta.is_connected(_chegou): Fabrica.pronta.connect(_chegou)
	_avalia.call_deferred()
	return Ui.enche(c)


## Miniaturas em tamanhos de vitrine, celular e lista.
func _miniaturas() -> Control:
	var l := Ui.linha([Ui.espaco()], 30)
	if Ui.cel: l.add_theme_constant_override("separation", 14)
	for w in ([140.0, 84.0, 50.0, 28.0] if Ui.cel else [190.0, 110.0, 64.0, 34.0]):
		var t := TextureRect.new()
		t.texture = Capa.textura(e, 240 if w > 100 else 96)
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.custom_minimum_size = Vector2(w, w * 1.5)
		t.size_flags_vertical = SIZE_SHRINK_CENTER
		l.add_child(t)
	l.add_child(Ui.espaco())
	Capa.textura(e, 520)
	if not Fabrica.pronta.is_connected(_chegou): Fabrica.pronta.connect(_chegou)
	_avalia.call_deferred()
	return Ui.enche(Ui.coluna([Ui.enche(l), Ui.ao_lado(Ui.rot("Se o título some na menor, ninguém vai achar o filme numa lista.", 14, Ui.CINZA), HORIZONTAL_ALIGNMENT_CENTER)], 8))


# ---------------------------------------------------------------- opções

func _opcoes() -> Control:
	var p: String = est.get("painel", "ideia")
	return Ui.coluna([Ui.escolha(PAINEIS, p, func(v): muda("painel", v), 14, true), rola("op|" + p, _corpo_opcoes(p))], 10)


func _corpo_opcoes(p: String) -> Control:
	var corpo_: Control
	match p:
		"campanha": corpo_ = _campanha()
		"comp": corpo_ = _vitrine("comp", _comps())
		"fundo": corpo_ = _cenario()
		"gente": corpo_ = _gente()
		"simbolo": corpo_ = _simbolo()
		"titulo": corpo_ = _titulo()
		"texto": corpo_ = _textos()
		"cor": corpo_ = _cores()
		"luz": corpo_ = _luz()
		"fim": corpo_ = _acabamento()
		_: corpo_ = _ideias()
	return corpo_


func _cenario() -> Control:
	var mundo: bool = est.get("cenario", "") == "mundo"
	var cab := Ui.linha([Ui.escolha([["", "Cenários"], ["mundo", "Lugares do mundo"]], "mundo" if mundo else "", func(v): muda("cenario", v), 14)], 10)
	var tab := {}
	if mundo:
		var ls := Banco.locacoes.filter(func(l): return Postal.LUGARES.has(l.id) and Postal.existe(l.id, m.ano()))
		ls.sort_custom(func(a, b): return int(a.id == f.loc) * 2 + int(a.iso == d.iso) > int(b.id == f.loc) * 2 + int(b.iso == d.iso))
		for l in ls: tab["postal_" + l.id] = l.nome
	else:
		if Cartaz.marco(d): tab["postal_" + f.loc] = Banco.locacao(f.loc).nome
		tab.merge(_primeiro(Fundos.NOMES, Cartaz.fundos_de(d) + Banco.capas.generos[f.genero].fundo))
		cab.add_child(Ui.bot("Outro desenho", func(): e.semente = randi() & 0xffffff; _troca(e)))
	return Ui.coluna([cab, _vitrine("fundo", tab)], 10)


func _primeiro(tab: Dictionary, antes: Array) -> Dictionary:
	var v := {}
	for k in antes: if tab.has(k): v[k] = tab[k]
	for k in tab: v[k] = tab[k]
	return v


func _comps() -> Dictionary:
	var v := {}
	for k in Banco.capas.composicoes:
		if int(Banco.capas.composicoes[k][1]) <= e.pers.size(): v[k] = Banco.capas.composicoes[k][0]
	return v


## Opções mostradas na própria capa: cada quadrinho é a prancheta com aquela troca.
func _vitrine(campo: String, tab: Dictionary, w := 112.0) -> Control:
	var g := Ui.fluxo([], 6)
	g.add_theme_constant_override("v_separation", 8)
	for k in tab:
		var x := e.duplicate()
		x[campo] = k
		var t := TextureRect.new()
		t.texture = Capa.textura(x, 160)
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.custom_minimum_size = Vector2(w, w * 1.5)
		g.add_child(Ui.clicavel(Ui.coluna([t, Ui.larg(Ui.corta(Ui.rot(tab[k] if tab[k] is String else tab[k][0], 13)), w)], 3), _poe.bind(campo, k), e.get(campo, tab.keys()[0]) == k, 4, Ui.PAINEL))
	return _fileira(campo, g) if Ui.cel else g


## Celular: as opções correm para o lado, para o papel continuar à vista.
func _fileira(nome: String, g: Container) -> Control:
	var l := Ui.linha([], 8)
	for x in g.get_children():
		g.remove_child(x)
		l.add_child(x)
	g.free()
	var s := InicioCel.de_lado(l)
	var k := "_x_op_" + nome
	if est.has(k): (func(): if is_instance_valid(s): s.scroll_horizontal = est[k]).call_deferred()
	s.get_h_scroll_bar().value_changed.connect(func(v): est[k] = int(v))
	return s


func _ideias() -> Control:
	var lote: int = est.get("lote", 0)
	var g := Ui.fluxo([], 8)
	var presas: Array = est["presas|" + f.id]
	for x in Cartaz.leva(d, hash([f.id, lote]), 9, {"olho": m.nivel("arte"), "base": e, "segura": presas}):
		var t := TextureRect.new()
		t.texture = Capa.textura(x.e, 240)
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.custom_minimum_size = Vector2(146, 219)
		t.tooltip_text = x.txt
		g.add_child(Ui.clicavel(t, func(): _troca(x.e), false, 4, Ui.PAINEL))
	var painel := Ui.coluna([Ui.fluxo([Ui.bot("Outras nove", func(): muda("lote", lote + 1)), Ui.bot("Abrir o gerador", func(): est.ver = "gerador"; jogo.atualizar(), true)], 8)], 10)
	var pagina := int(est.get("pagina_acervo", 0))
	var tv: bool = est.get("referencia_tv", false)
	var guias := Cartaz.AcervoArte.referencias(d, tv, m.ano(), pagina)
	if Banco.artes.get("guias", {}):
		painel.add_child(Ui.linha([Ui.cresce(Ui.rot("Inspirar-se no acervo", 17, Ui.TINTA, true)), Ui.escolha([[false, "Cinema"], [true, "TV"]], tv, func(v): muda("referencia_tv", v), 14)]))
		if not guias:
			painel.add_child(Ui.rot("Ainda não há referências dessa categoria em %d." % m.ano(), 14, Ui.CINZA, false, true))
	if guias:
		painel.add_child(Ui.rot("Veja como a composição e as cores de cada obra ficam no seu cartaz. Clique para aplicar.", 14, Ui.CINZA, false, true))
		var opcoes := Ui.grade(3, [], 7)
		for q in guias:
			var estudo: Array = Banco.artes.guias[q]
			var nova := Cartaz.AcervoArte.assinar(e.duplicate(true), q, false, [], m.ano(), false)
			Cartaz._herda(nova, e, presas)
			var tex := _amostra(Capa.textura(nova, 160), 140, 210)
			var nome := Ui.corta(Ui.rot(estudo[6], 13, Ui.TINTA, true))
			var legenda := Ui.corta(Ui.rot("%d · %s" % [estudo[7], Banco.pais(estudo[9])], 12, Ui.CINZA))
			var b := Ui.clicavel(Ui.coluna([tex, nome, legenda], 2), _troca.bind(nova), e.get("referencia", "") == q, 5, Ui.PAINEL)
			b.tooltip_text = "%s (%d)
%s" % [estudo[6], estudo[7], estudo[5]]
			opcoes.add_child(b)
		painel.add_child(opcoes)
		painel.add_child(Ui.bot("Mais referências", func(): muda("pagina_acervo", pagina + 1)))
	if Ui.cel:      # as provas primeiro, depois os atalhos e o acervo
		painel.add_child(_fileira("ideias", g))
		painel.move_child(painel.get_child(-1), 0)
		return painel
	painel.add_child(Ui.rot("Clique numa prova para trazer para a prancheta.", 13, Ui.CINZA, false, true))
	painel.add_child(g)
	return painel


func _gente() -> Control:
	var c := Ui.coluna([], 10)
	var sel: int = clampi(est.get("pers", 0), 0, maxi(0, e.pers.size() - 1))
	var l := Ui.fluxo([], 6)
	for i in d.pers.size():
		var p: Dictionary = d.pers[i]
		var j := -1
		for z in e.pers.size(): if e.pers[z].get("nome", "") == p.nome: j = z
		var q: Dictionary = e.pers[j] if j >= 0 else p
		var t := TextureRect.new()
		t.texture = Fabrica.busto(q.f, q.op.merged({"pose": "parado"}, true), 116, 140)
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.custom_minimum_size = Vector2(74, 90)
		if j < 0: t.modulate = Color(1, 1, 1, 0.35)
		var cx := Ui.coluna([t, Ui.larg(Ui.corta(Ui.rot(p.nome, 12)), 74)], 2)
		l.add_child(Ui.clicavel(cx, func():
			if j < 0:
				e.pers = e.pers + [p.duplicate(true)]
				est.pers = e.pers.size() - 1
				_troca(e)
			else: muda("pers", j), j >= 0 and j == sel, 4, Ui.PAINEL))
	c.add_child(l)
	if e.pers.is_empty() or Banco.capas.composicoes[e.comp][1] == 0:
		c.add_child(Ui.rot("Esta composição não usa gente. Escolha outra em Composição.", 14, Ui.MEDIO, false, true))
	if e.pers.is_empty(): return c
	var P: Dictionary = e.pers[sel]
	var mexe_ := func(k: String, v: Variant):
		var n = e.pers.duplicate(true)
		n[sel].op[k] = v
		e.pers = n
		_troca(e)
	c.add_child(Ui.linha([Ui.cresce(Ui.tit(P.get("nome", "Personagem"), 26)), Ui.bot("Para a frente", func():
		var n: Array = e.pers.duplicate(true)
		n.push_front(n.pop_at(sel))
		e.pers = n
		est.pers = 0
		_troca(e)), Ui.bot("Tirar", func():
		if e.pers.size() < 2: return
		var n: Array = e.pers.duplicate(true)
		n.remove_at(sel)
		e.pers = n
		est.pers = 0
		_troca(e))], 6))
	c.add_child(Ui.rot("Expressão", 14, Ui.CINZA))
	var ex := Ui.fluxo([], 5)
	for k in EXPRS:
		var b := Ui.bot(EXPRS[k], mexe_.bind("expr", k))
		b.add_theme_font_size_override("font_size", 13)
		if P.op.get("expr", "") == k: Ui.marca(b, true)
		ex.add_child(b)
	c.add_child(ex)
	c.add_child(_desliza("Virar o rosto", float(P.op.get("vira", 0.0)), -40, 40, 1, func(v): mexe_.call("vira", v), func(v): return "%d°" % int(v)))
	c.add_child(_desliza("Idade", float(P.op.idade), 18, 90, 1, func(v): mexe_.call("idade", v), func(v): return "%d anos" % int(v)))
	if e.comp in ["corpo", "linha", "silhueta"]:
		c.add_child(Ui.rot("Pose", 14, Ui.CINZA))
		var ps := Corpo.POSES.keys()
		c.add_child(Ui.opcoes(ps.map(func(x): return String(x).capitalize()), maxi(0, ps.find(P.op.get("pose", "parado"))), func(i): mexe_.call("pose", ps[i])))
	c.add_child(Ui.rot("Figurino", 14, Ui.CINZA))
	var ro := Ui.fluxo([], 5)
	for k in Corpo.ROUPAS:
		var t2 := TextureRect.new()
		var op2: Dictionary = P.op.duplicate()
		op2.roupa = k
		op2.pose = "parado"
		t2.texture = Fabrica.busto(P.f, op2, 100, 120)
		t2.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t2.custom_minimum_size = Vector2(62, 75)
		ro.add_child(Ui.clicavel(t2, mexe_.bind("roupa", k), P.op.roupa == k, 3, Ui.PAINEL))
	c.add_child(ro)
	return c


func _desliza(nome: String, v: float, a: float, b: float, passo: float, solta: Callable, fmt := Callable()) -> Control:
	var diz := func(x) -> String: return fmt.call(x) if fmt.is_valid() else ("%.2f" % x).replace(".", ",")
	var val := Ui.larg(Ui.ao_lado(Ui.rot(diz.call(v), 14, Ui.TINTA, true)), 70)
	var s := Ui.desliza(v, a, b, passo, func(x): val.text = diz.call(x))
	Ui.cresce(s)
	s.drag_ended.connect(func(m_): if m_: solta.call(s.value))
	return Ui.linha([Ui.larg(Ui.rot(nome, 14, Ui.CINZA), 118), s, val], 8)


func _simbolo() -> Control:
	var c := Ui.coluna([], 10)
	c.add_child(_desliza("Tamanho", e.mt, 0.2, 2.4, 0.02, func(v): _poe("mt", v)))
	var cs := Ui.linha([Ui.larg(Ui.rot("Cor", 14, Ui.CINZA), 118)], 6)
	var co := Capa.cores(e)
	for i in 4: cs.add_child(_bolinha(co[i], e.mc == i, func(): _poe("mc", i)))
	c.add_child(cs)
	var g := Ui.fluxo([], 6)
	g.add_child(Ui.clicavel(Ui.coluna([_quadrado("", co), Ui.larg(Ui.rot("Nenhum", 12), 76)], 2), _poe.bind("motivo", ""), e.motivo == "", 4, Ui.PAINEL))
	var tab := _primeiro(Motivos.TODOS, Cartaz.motivos_de(d) + Banco.capas.generos[f.genero].motivo)
	for k in tab: g.add_child(Ui.clicavel(Ui.coluna([_quadrado(k, co), Ui.larg(Ui.corta(Ui.rot(tab[k], 12)), 76)], 2), _poe.bind("motivo", k), e.motivo == k, 4, Ui.PAINEL))
	c.add_child(g)
	return c


func _quadrado(k: String, co: Array) -> TextureRect:
	var t := TextureRect.new()
	t.custom_minimum_size = Vector2(76, 76)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	if k == "": return t
	var a: Color = Color("e9e2d2")
	t.texture = Fabrica.textura("motivo|%s" % k, func():
		var s := Svg.new()
		s.em(Vector2(0.5, 0.5), 0.86)
		Motivos.desenha(s, k, a, Color("d58a35"), Color("202735"))
		s.fecha()
		return s.imagem(114, 114, Rect2(0, 0, 1, 1), false))
	return t


func _bolinha(cor: Color, sim: bool, acao: Callable) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(30, 30)
	c.draw.connect(func():
		c.draw_circle(Vector2(15, 15), 13, cor, true, -1, true)
		c.draw_arc(Vector2(15, 15), 14, 0, TAU, 32, Ui.AMARELO if sim else Color(1, 1, 1, 0.35), 2.5 if sim else 1.0, true))
	return Ui.clicavel(c, acao, false, 1)


func _titulo() -> Control:
	var c := Ui.coluna([], 10)
	c.add_child(_campo("titulo", "Título na capa", f.titulo))
	c.add_child(_desliza("Tamanho", e.tam, 0.5, 1.6, 0.02, func(v): _poe("tam", v)))
	c.add_child(_desliza("Altura na folha", e.ty, 0.06, 0.95, 0.01, func(v): _poe("ty", v), func(v): return "%d%%" % int(v * 100)))
	c.add_child(_desliza("Inclinação", e.giro, -18, 18, 0.5, func(v): _poe("giro", v), func(v): return "%d°" % int(v)))
	c.add_child(_desliza("Véu atrás", maxf(0.0, e.veu), 0, 1, 0.02, func(v): _poe("veu", v), func(v): return "%d%%" % int(v * 100)))
	var co := Capa.cores(e)
	var cs := Ui.linha([Ui.larg(Ui.rot("Cor da letra", 14, Ui.CINZA), 118), Ui.clicavel(Ui.rot("Automática", 13, Ui.TINTA), _poe.bind("cor_t", -1), e.cor_t == -1, 5, Ui.PAINEL)], 6)
	for i in 5: cs.add_child(_bolinha(co[i] if i < 4 else Color.WHITE, e.cor_t == i, _poe.bind("cor_t", i)))
	c.add_child(cs)
	c.add_child(Ui.rot("Letra", 14, Ui.CINZA))
	var g := Ui.grade(2, [], 6)
	var bons := Cartaz.combinam(Banco.capas.fontes, f.genero, m.ano(), 1, 2)
	for k in _primeiro(Banco.capas.fontes, bons):
		var t := TextureRect.new()
		t.texture = _amostra_fonte(k)
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		t.custom_minimum_size = Vector2(166 if Ui.cel else 218, 46)
		g.add_child(Ui.clicavel(Ui.coluna([t, Ui.corta(Ui.rot(Banco.capas.fontes[k][0] + (" · combina" if k in bons else ""), 12, Ui.CINZA))], 1), _poe.bind("fonte", k), e.fonte == k, 6, Ui.PAINEL))
	c.add_child(g)
	c.add_child(Ui.rot("Arranjo", 14, Ui.CINZA))
	c.add_child(_vitrine("fmt", Banco.capas.formatos))
	c.add_child(Ui.rot("Efeito", 14, Ui.CINZA))
	c.add_child(_vitrine("efeito", Banco.capas.efeitos))
	return c


func _amostra_fonte(k: String) -> ImageTexture:
	Letras.fonte(k)
	var tx: String = String(e.titulo).left(20)
	return Fabrica.textura("fonte|%s|%s" % [k, tx], func():
		var s := Svg.new()
		s.pinta(Letras.caminho(tx, k, 0.5, Vector2(0, 0), 0.5), Color("eef0f3"))
		return s.imagem(436, 92, Rect2(-2.37, -0.62, 4.74, 1.0), false))


func _campo(k: String, nome: String, padrao: String) -> Control:
	var x := LineEdit.new()
	x.text = e[k]
	x.placeholder_text = padrao
	x.text_submitted.connect(func(t): _poe(k, t if t.strip_edges() != "" or k != "titulo" else padrao))
	x.focus_exited.connect(func(): if is_instance_valid(x) and x.is_inside_tree() and x.text != e[k] and x.text.strip_edges() != "": _poe.call_deferred(k, x.text))
	return Ui.coluna([Ui.rot(nome, 14, Ui.CINZA), x], 3)


func _textos() -> Control:
	var c := Ui.coluna([], 12)
	c.add_child(_campo("frase", "Frase de cartaz", "Escreva a sua ou escolha abaixo"))
	var fr := Ui.coluna([], 3)
	for x in ["(sem frase)"] + Banco.capas.frases[f.genero]:
		fr.add_child(Ui.clicavel(Ui.rot(x, 14, Ui.TINTA, false, true), _poe.bind("frase", "" if x == "(sem frase)" else x), e.frase == x or (x == "(sem frase)" and e.frase == ""), 6, Ui.PAINEL))
	c.add_child(fr)
	c.add_child(Ui.rot("Nomes no alto", 14, Ui.CINZA))
	var nm := Ui.fluxo([], 5)
	for p in f.papeis:
		if p.ator == "": continue
		var n: String = m.pessoa(p.ator).nome
		var tem: bool = n in e.nomes
		var b := Ui.bot(n, func():
			var v: Array = e.nomes.duplicate()
			if tem: v.erase(n)
			elif v.size() < 4: v.append(n)
			_poe("nomes", v))
		b.add_theme_font_size_override("font_size", 13)
		Ui.marca(b, tem)
		nm.add_child(b)
	c.add_child(nm if nm.get_child_count() else Ui.rot("O elenco ainda não foi escalado.", 14, Ui.CINZA))
	c.add_child(_campo("estreia", "Linha da estreia", "Em breve"))
	for q in [["ficha", "Ficha técnica no rodapé", d.ficha], ["selos", "Louros de festival", d.selos]]:
		var b := CheckBox.new()
		b.text = q[1]
		b.button_pressed = e[q[0]].size() > 0
		b.disabled = q[2].is_empty()
		b.toggled.connect(func(v): _poe(q[0], q[2].duplicate() if v else []))
		c.add_child(b)
	var fs := {"LeagueGothic": "Condensada", "BebasNeue": "Moderna", "LibreFranklin:wght=600": "Bastão", "PlayfairDisplay:wght=700": "Serifa", "SpecialElite": "Máquina", "Cinzel:wght=700": "Romana"}
	c.add_child(Ui.rot("Letra dos nomes", 14, Ui.CINZA))
	c.add_child(Ui.escolha(fs.keys().map(func(k): return [k, fs[k]]), e.fonte2, func(v): _poe("fonte2", v), 13, true))
	return c


func _cores() -> Control:
	var c := Ui.coluna([], 10)
	var co := Capa.cores(e)
	var l := Ui.linha([], 8)
	for i in 4:
		var b := ColorPickerButton.new()
		b.color = co[i]
		b.custom_minimum_size = Vector2(108, 44)
		b.edit_alpha = false
		b.popup_closed.connect(func():
			if b.color.is_equal_approx(co[i]): return
			var v := co.map(func(x): return x.to_html(false))
			v[i] = b.color.to_html(false)
			_poe("cores", v))
		l.add_child(Ui.coluna([b, Ui.rot(["Escuro", "Meio", "Claro", "Destaque"][i], 12, Ui.CINZA)], 2))
	c.add_child(Ui.rot("Suas quatro cores", 14, Ui.CINZA))
	c.add_child(l)
	c.add_child(Ui.bot("Sortear quatro cores em harmonia", func():
		var r := RandomNumberGenerator.new()
		r.randomize()
		_poe("cores", Capa.harmonia(r))))
	c.add_child(Ui.rot("Paletas prontas", 14, Ui.CINZA))
	var bons := Cartaz.combinam(Banco.capas.paletas, f.genero, m.ano(), 2, 3)
	var g := Ui.grade(3, [], 6)
	for k in _primeiro(Banco.capas.paletas, bons):
		var q: Array = Banco.capas.paletas[k]
		var s := Control.new()
		s.custom_minimum_size = Vector2(142, 34)
		s.draw.connect(func(): for i in 4: s.draw_rect(Rect2(i * s.size.x * 0.25, 0, s.size.x * 0.25, 34), Color(q[1][i])))
		g.add_child(Ui.clicavel(Ui.coluna([s, Ui.corta(Ui.rot(q[0] + (" · combina" if k in bons else ""), 12, Ui.CINZA))], 2), func(): e.pal = k; e.cores = []; _troca(e), e.pal == k and e.cores.is_empty(), 4, Ui.PAINEL))
	c.add_child(g)
	return c


func _luz() -> Control:
	var c := Ui.coluna([], 10)
	if e.trato in Capa.CHAPADOS: c.add_child(Ui.rot("Este tratamento usa tinta lisa e não recebe luz. Troque em Acabamento para iluminar o elenco.", 13, Ui.CINZA, false, true))
	for x in [["Luz no elenco", "luz", Luz.NOMES], ["Na frente da lente", "clima", Luz.CLIMAS]]:
		c.add_child(Ui.rot(x[0], 14, Ui.CINZA))
		c.add_child(_vitrine(x[1], x[2]))
	return c


func _acabamento() -> Control:
	var c := Ui.coluna([Ui.bot("Espelhar a composição", func(): _poe("lado", -e.lado)), Ui.rot("Técnica de impressão", 14, Ui.CINZA), _vitrine("tecnica", Impressao.NOMES), Ui.rot("Tratamento das figuras", 14, Ui.CINZA), _vitrine("trato", Banco.capas.tratos), Ui.rot("Textura do papel", 14, Ui.CINZA), _vitrine("textura", Banco.capas.texturas), Ui.rot("Moldura", 14, Ui.CINZA), _vitrine("moldura", Banco.capas.molduras)], 10)
	return c


func _exit_tree() -> void:
	if Fabrica.pronta.is_connected(_chegou): Fabrica.pronta.disconnect(_chegou)


func _amostra(tex: Texture2D, w: float, h: float) -> TextureRect:
	var t := TextureRect.new()
	t.custom_minimum_size = Vector2(w, h)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.texture = tex
	return t


func _medir_prova(x: Dictionary, rotulo: Label, botao: Button) -> void:
	var chave := Capa.chave(x, 380)
	var medir := func(k: String):
		if k != chave or not is_instance_valid(rotulo): return
		var dados := Fabrica.dados(chave)
		var avisos := Cartaz.conferir(x, dados)
		var medidas := ("Contraste %.1f · Letra %.1f px" % [dados.contraste, dados.letra * 52.0]).replace(".", ",")
		rotulo.text = medidas + "
" + ("Sem alertas" if not avisos else Cartaz.AVISOS[avisos[0]])
		rotulo.tooltip_text = "
".join(avisos.map(func(a): return Cartaz.AVISOS[a]))
		botao.disabled = false
	if Fabrica.dados(chave): medir.call(chave)
	else:
		Fabrica.pronta.connect(medir)
		rotulo.tree_exiting.connect(func(): Fabrica.pronta.disconnect(medir))


func _revisar(info: Dictionary) -> void:
	var presas: Array = est["presas|" + f.id]
	var colunas := Ui.linha([], 18)
	var vistas := []
	for i in 3:
		var y := e if i == 0 else Cartaz.corrigir(e, info, presas, false, i == 2, i == 2 or not Cartaz.conferir(e, info))
		if y in vistas: continue
		vistas.append(y)
		var b := Ui.bot(["Manter original", "Aplicar ajuste", "Aplicar alternativa"][i], func():
			jogo._fecha_camada()
			if i != 0: _troca(y))
		b.disabled = i != 0
		var tex := _amostra(Capa.textura(y, 380), 210, 315)
		var rotulo := Ui.rot("Medindo a prova…", 13, Ui.TINTA)
		_medir_prova(y, rotulo, b)
		colunas.add_child(Ui.coluna([tex, rotulo, b]))
	var tip := "A altura da menor linha é medida numa miniatura de 104 px. Você pode desfazer o ajuste na prancheta."
	if presas:
		tip += " Camadas travadas em Campanha — " + ", ".join(presas.map(func(k): return Cartaz.PARTES[k][0])) + "."
	var c := Ui.coluna([Ui.tit("Prova de leitura", 27), colunas, Ui.rot(tip, 14, Ui.MEDIO, false, true)])
	jogo.janela(c, 756, true)


func _travar(k: String) -> void:
	var v: Array = est["presas|" + f.id]
	if k in v: v.erase(k)
	else: v.append(k)
	refaz()


func _campanha() -> Control:
	var presas: Array = est["presas|" + f.id]
	var c := Ui.coluna([Ui.tit("Do roteiro ao cartaz", 22)], 8)
	var obj := Ui.linha([], 8)
	for x in Cartaz.ideias(d, e, presas):
		var tex := _amostra(Capa.textura(x.e, 154), 125, 188)
		var nome: String = Capa.Ensaio.NOMES.get(x.e.get("ideia_visual", ""), "Com trava")
		var b := Ui.clicavel(Ui.coluna([tex, Ui.larg(Ui.rot(nome, 13, Ui.TINTA, false, true), 128)]), _troca.bind(x.e), e.get("ideia_visual", "") == x.e.get("ideia_visual", ""), 7, Ui.PAINEL)
		b.tooltip_text = x.txt
		obj.add_child(b)
	c.add_child(obj)
	c.add_child(Ui.rot("Travar camadas", 14, Ui.CINZA, true))
	var botoes := Ui.fluxo([], 4)
	for k in Cartaz.PARTES:
		var b := Ui.bot(Cartaz.PARTES[k][0], _travar.bind(k))
		b.add_theme_font_size_override("font_size", 13)
		Ui.marca(b, k in presas)
		botoes.add_child(b)
	c.add_child(botoes)
	c.add_child(Ui.escolha([[false, "Livre"], [true, "Área segura"]], est.get("margem", false), func(v): muda("margem", v), 14))
	c.add_child(Ui.rot("Alinhamento do título", 14, Ui.CINZA))
	c.add_child(Ui.escolha([["esq", "Esquerda"], ["", "Centro"], ["dir", "Direita"]], e.get("alinhar", ""), func(v): _poe("alinhar", v), 14))
	if e.comp == "motivo" and e.has("ideia_visual"):
		c.add_child(Ui.rot("Recorte e direção do feixe", 14, Ui.CINZA))
		c.add_child(Ui.escolha([["livre", "Sem máscara"], ["iris", "Íris"], ["janela", "Janela"], ["facho", "Trapézio"]], e.get("recorte", "livre"), func(v): _poe("recorte", v), 14))
		c.add_child(Ui.escolha([[1.0, "Da esquerda"], [-1.0, "Da direita"]], e.lado, func(v): _poe("lado", v), 14))
		c.add_child(_desliza("Perspectiva", e.get("perspectiva", 0), -1, 1, 0.02, func(v): _poe("perspectiva", v)))
		c.add_child(_desliza("Mistura de tintas", e.get("mistura", 0), 0, 1, 0.02, func(v): _poe("mistura", v)))
	if f.id == "avulsa": return c
	c.add_child(Ui.tit("Família de campanha", 21))
	var isos: Array = Banco.paises.keys()
	isos.sort_custom(func(a, b): return Banco.pais(a) < Banco.pais(b))
	var pais: String = est.get("territorio", f.pais)
	var o := Ui.opcoes(isos.map(func(k): return Banco.pais(k)), isos.find(pais), func(i): muda("territorio", isos[i]))
	o.fit_to_longest_item = false
	o.clip_text = true
	o.custom_minimum_size.x = 165
	var titulo := LineEdit.new()
	titulo.max_length = 96
	titulo.placeholder_text = "Título em " + Banco.pais(pais)
	titulo.editable = "texto" not in presas
	c.add_child(Ui.linha([o, Ui.cresce(titulo)]))
	c.add_child(Ui.bot("Comparar formatos de %d" % m.ano(), func(): _familia(Cartaz.familia(e, m.ano(), pais, titulo.text, presas), true), true))
	for k in f.get("familias", {}):
		var v: Array = f.familias[k]
		c.add_child(Ui.bot("%s · %s · %d peças" % [Banco.pais(k), v[0].e.titulo.left(24), v.size()], _familia.bind(v, false)))
	return c


func _familia(v: Array, nova: bool) -> void:
	var col := Ui.linha([], 12)
	var iso: String = v[0].iso
	for x in v:
		var larg := minf(330, 209 * x.aspecto)
		var tex := _amostra(Capa.familia(x, roundi(larg * 2)), larg, 209)
		col.add_child(Ui.coluna([tex, Ui.rot(x.nome, 14, Ui.TINTA, true), Ui.bot("Exportar PNG", _exporta_peca.bind(x))]))
	var barra := Ui.linha([Ui.bot("Fechar", jogo._fecha_camada), Ui.espaco()])
	if nova:
		var txt := "Substituir a família" if iso in f.get("familias", {}) else "Guardar a família"
		barra.add_child(Ui.bot(txt, func():
			if not f.has("familias"): f.familias = {}
			f.familias[iso] = v.duplicate(true)
			m.salvar()
			jogo._fecha_camada()
			refaz(), true))
	jogo.janela(Ui.coluna([Ui.tit("%s · %d" % [Banco.pais(iso), v[0].ano], 27), col, barra], 18), 956, true)


func _exporta_peca(x: Dictionary) -> void:
	var pasta := OS.get_system_dir(OS.SYSTEM_DIR_PICTURES)
	if pasta == "" or not DirAccess.dir_exists_absolute(pasta): pasta = OS.get_user_data_dir()
	var arq := "%s/%s-%s-%s.png" % [pasta, String(x.e.titulo).validate_filename(), x.iso, x.midia]
	jogo.avisar("Imagem guardada em %s" % arq if Capa.peca(x, 1280).save_png(arq) == OK else "Não foi possível gravar em %s" % pasta)
