extends HBoxContainer

const POR_PAGINA := 40
const NOMES := {"atuacao": "Atuação", "carisma": "Carisma", "versatilidade": "Versatilidade", "humor": "Humor", "fisico": "Preparo físico", "voz": "Voz e canto",
	"visao": "Visão", "elenco": "Direção de elenco", "ritmo": "Ritmo", "tecnica": "Técnica", "publico": "Apelo de público"}
const ORDENS := ["Fama", "Encaixe ou talento", "Cachê, do menor", "Nome"]
static var filtro := {"papel": 0, "sexo": 0, "genero": 0, "busca": "", "livres": false, "topam": true, "ordem": 0, "pagina": 0, "chave": ""}
var jogo
var m: Mundo
var f := {}
var papel := {}
var lista: VBoxContainer
var ficha: PanelContainer
var pagina: HBoxContainer
var oferta := {"cache": 0.0, "pct": 0.0}


func _ready() -> void:
	add_theme_constant_override("separation", 18)
	var esq := Ui.coluna([], 10)
	if jogo.escalando:
		f = m.filmes[jogo.escalando.filme]
		var i: int = jogo.escalando.papel
		papel = f.papeis[i] if i >= 0 else {}
		var ch := "%s/%d" % [f.id, i]
		if filtro.chave != ch:
			filtro.merge({"chave": ch, "pagina": 0, "ordem": 1, "livres": true, "topam": true, "genero": 0, "busca": ""}, true)
		var alvo := "a direção" if i < 0 else "%s, %s de %d a %d anos" % [papel.nome, papel.tipo, papel.idade_min, papel.idade_max]
		esq.add_child(Ui.linha([Ui.cresce(Ui.coluna([Ui.tit(f.titulo), Ui.rot("Escolhendo %s." % alvo, 16, Ui.CINZA)], 0)), Ui.bot("Voltar ao filme", jogo.abrir_filme.bind(f.id))]))
	else:
		if filtro.chave != "":
			filtro.merge({"chave": "", "pagina": 0, "ordem": 0, "livres": false}, true)
		esq.add_child(Ui.tit("Talentos do cinema"))
	esq.add_child(_filtros())
	lista = Ui.coluna([], 0)
	esq.add_child(Ui.enche(Ui.painel(Ui.rola(lista), 8)))
	pagina = Ui.linha()
	esq.add_child(pagina)
	add_child(Ui.enche(esq, 1.55))
	ficha = Ui.painel(Ui.rot(""), 20)
	add_child(Ui.enche(ficha))
	_listar()
	_ficha()


func _filtros() -> Control:
	var l := HFlowContainer.new()
	var muda := func(ch: String): return func(v): filtro[ch] = v; filtro.pagina = 0; _listar()
	var b := LineEdit.new()
	b.placeholder_text = "Buscar por nome ou país"
	b.custom_minimum_size.x = 210
	b.text = filtro.busca
	b.text_changed.connect(muda.call("busca"))
	l.add_child(b)
	if not f:
		l.add_child(Ui.opcoes(["Atores e atrizes", "Direção"], filtro.papel, muda.call("papel")))
		l.add_child(Ui.opcoes(["Todos", "Mulheres", "Homens"], filtro.sexo, muda.call("sexo")))
	l.add_child(Ui.opcoes(["Qualquer gênero"] + Banco.generos.keys().map(func(g): return "Forte em " + Banco.genero(g).to_lower()), filtro.genero, muda.call("genero")))
	l.add_child(Ui.opcoes(ORDENS.map(func(o): return "Ordem: " + o.to_lower()), filtro.ordem, muda.call("ordem")))
	for x in [["livres", "Só livres"]] + ([["topam", "Só quem conversa"]] if f else []):
		var c := CheckBox.new()
		c.text = x[1]
		c.button_pressed = filtro[x[0]]
		c.toggled.connect(muda.call(x[0]))
		l.add_child(c)
	return l


func _selecao() -> Array:
	var busca: String = filtro.busca.to_lower().strip_edges()
	var gen: String = "" if filtro.genero == 0 else Banco.generos.keys()[filtro.genero - 1]
	var direcao: bool = (f and jogo.escalando.papel < 0) or (not f and filtro.papel == 1)
	var fora := []
	for id in m.vivos:
		var p := m.pessoa(id)
		var v: Dictionary = m.vivos[id]
		if v.aposentado or (p.papel == "diretor") != direcao:
			continue
		if busca and not p.nome.to_lower().contains(busca) and not p.pais.to_lower().contains(busca):
			continue
		if gen and gen not in p.fortes:
			continue
		if filtro.livres and not Elenco.livre(m, id):
			continue
		var it := {"id": id, "p": p, "v": v, "nota": float(p.talento), "cache": Elenco.cache_base(v.fama)}
		if f:
			if papel and (not Elenco.serve(m, id, papel) or f.papeis.any(func(x): return x.ator == id)):
				continue
			it.av = Elenco.avaliar(m, id, f, papel)
			if filtro.topam and not it.av.aceita_conversar:
				continue
			it.nota = Elenco.encaixe(m, id, f, papel) if papel else Elenco.encaixe_direcao(m, id, f)
			it.cache = it.av.pedido
		elif filtro.sexo and p.sexo != ["", "F", "M"][filtro.sexo]:
			continue
		fora.append(it)
	match filtro.ordem:
		0: fora.sort_custom(func(a, b): return a.v.fama > b.v.fama)
		1: fora.sort_custom(func(a, b): return a.nota > b.nota)
		2: fora.sort_custom(func(a, b): return a.cache < b.cache)
		3: fora.sort_custom(func(a, b): return a.p.nome.naturalnocasecmp_to(b.p.nome) < 0)
	return fora


func _listar() -> void:
	Ui.limpar(lista)
	Ui.limpar(pagina)
	var s := _selecao()
	var paginas := maxi(1, ceili(s.size() / float(POR_PAGINA)))
	filtro.pagina = clampi(filtro.pagina, 0, paginas - 1)
	for it in s.slice(filtro.pagina * POR_PAGINA, (filtro.pagina + 1) * POR_PAGINA):
		lista.add_child(Ui.clicavel(_linha(it), func(): jogo.pessoa_sel = it.id; _ficha()))
	if s.is_empty():
		lista.add_child(Ui.rot("Ninguém passa por estes filtros. Tente soltar um deles.", 16, Ui.CINZA))
	pagina.add_child(Ui.rot("%d pessoas" % s.size(), 15, Ui.CINZA))
	pagina.add_child(Ui.espaco())
	var a := Ui.bot("Anterior", func(): filtro.pagina -= 1; _listar())
	a.disabled = filtro.pagina == 0
	var b := Ui.bot("Próxima", func(): filtro.pagina += 1; _listar())
	b.disabled = filtro.pagina >= paginas - 1
	for x in [a, Ui.rot("%d de %d" % [filtro.pagina + 1, paginas], 15), b]: pagina.add_child(x)


func _num(rotulo: String, v: String, cor := Ui.TINTA, larg := 74) -> Control:
	var c := Ui.coluna([Ui.rot(v, 17, cor, true), Ui.rot(rotulo, 13, Ui.CINZA)], -3)
	c.custom_minimum_size.x = larg
	return c


func _linha(it: Dictionary) -> Control:
	var p: Dictionary = it.p
	var livre := Elenco.livre(m, it.id)
	var sub := "%d anos, %s" % [Elenco.idade(m, it.id), p.pais] + ("" if livre else ". Em filmagem")
	var l := Ui.linha([Retrato.novo(p, 38), Ui.cresce(Ui.coluna([Ui.corta(Ui.rot(p.nome, 17, Ui.TINTA, true)), Ui.corta(Ui.rot(sub, 14, Ui.CINZA))], 0)), _num("fama", str(int(it.v.fama))),
		_num("encaixe" if f else "talento", str(int(it.nota)), Ui.cor_nota(it.nota))])
	if f: l.add_child(_num("interesse", "%d%%" % it.av.interesse, Ui.cor_nota(it.av.interesse + 15)))
	l.add_child(_num("pede" if f else "cachê base", m.dinheiro(it.cache), Ui.TINTA, 104))
	return l


func _ficha() -> void:
	Ui.limpar(ficha)
	var id: String = jogo.pessoa_sel
	if id == "" or not m.vivos.has(id):
		ficha.add_child(Ui.rot("Escolha um nome na lista para ver a ficha completa.", 16, Ui.CINZA, false, true))
		return
	var p := m.pessoa(id)
	var v: Dictionary = m.vivos[id]
	var c := Ui.coluna([], 12)
	var situ := "Livre para filmar" if Elenco.livre(m, id) else ("Aposentadoria" if v.aposentado else "Em filmagem até " + m.data_txt(v.ocupado))
	var cab := Ui.coluna([Ui.rot(p.nome, 25, Ui.TINTA, true, true), Ui.rot("%d anos, %s" % [Elenco.idade(m, id), p.pais], 16, Ui.CINZA), Ui.rot(situ, 15, Ui.BOM if Elenco.livre(m, id) else Ui.CINZA), Ui.rot("Fama %d. Relação com você: %d." % [v.fama, v.relacao], 15)], 3)
	c.add_child(Ui.linha([Retrato.novo(p, 128), Ui.cresce(cab)], 16))
	if f and jogo.escalando:
		c.add_child(_negociar(id))
	c.add_child(Ui.rot(p.bio, 15, Ui.TINTA, false, true))
	for a in p.atrib:
		c.add_child(Ui.medidor(NOMES[a], p.atrib[a]))
	c.add_child(Ui.tit("Por gênero", 26))
	var gs: Array = p.generos.keys()
	gs.sort_custom(func(a, b): return p.generos[a] > p.generos[b])
	for g in gs.slice(0, 6):
		c.add_child(Ui.medidor(Banco.genero(g), p.generos[g]))
	if p.filmes:
		c.add_child(Ui.tit("Filmografia", 26))
		for x in p.filmes:
			c.add_child(Ui.rot(x[0] + (" (%d)" % int(x[1]) if x[1] else ""), 15, Ui.TINTA, false, true))
	var novos: Array = v.filmes.filter(func(x): return m.filmes.has(x))
	if novos:
		c.add_child(Ui.tit("Nesta partida", 26))
		novos.reverse()
		for x in novos.slice(0, 8):
			var q: Dictionary = m.filmes[x]
			c.add_child(Ui.rot("%s, %s. Crítica %d, %s." % [q.titulo, m.nome_estudio(q.estudio), q.critica, m.dinheiro(q.bilheteria)], 15, Ui.TINTA, false, true))
	if p.credito:
		c.add_child(Ui.rot("Foto: %s, %s, via Wikimedia Commons." % [p.credito.autor, p.credito.licenca], 13, Ui.CINZA, false, true))
	if p.bio_url:
		c.add_child(Ui.rot("Texto adaptado da Wikipédia, CC BY-SA 4.0.", 13, Ui.CINZA, false, true))
	ficha.add_child(Ui.rola(c))


func _negociar(id: String) -> Control:
	var i: int = jogo.escalando.papel
	var av := Elenco.avaliar(m, id, f, papel)
	var c := Ui.coluna([Ui.tit("Proposta", 28)], 7)
	for t in av.motivos:
		c.add_child(Ui.rot(t.substr(2), 15, Ui.BOM if t.begins_with("+") else Ui.RUIM, false, true))
	var n: Dictionary = m.negociacoes.get(id + "|" + str(f.id), {})
	var trava := ""
	if (f.diretor if i < 0 else papel.ator) != "": trava = "Esta vaga já está preenchida."
	elif not Elenco.livre(m, id): trava = "Em filmagem até %s." % m.data_txt(m.vivos[id].ocupado)
	elif not av.aceita_conversar: trava = "Não tem interesse neste projeto."
	elif n.get("fechada", false): trava = "O agente encerrou a conversa para este filme."
	elif papel and not Elenco.serve(m, id, papel): trava = "Este papel pede outro perfil."
	if trava:
		c.add_child(Ui.rot(trava, 16, Ui.RUIM, true, true))
		return Ui.painel(c, 14, Color("e9ecef"))
	var pede: float = n.get("pedido", av.pedido)
	oferta = {"cache": pede, "pct": 0.0}
	c.add_child(Ui.rot("Interesse de %d%%. O agente pede %s." % [av.interesse, m.dinheiro(pede)], 16, Ui.TINTA, true, true))
	var vc := Ui.rot("", 16, Ui.TINTA, true)
	var vp := Ui.rot("", 16, Ui.TINTA, true)
	var ver := func(): vc.text = m.dinheiro(oferta.cache); vp.text = str(oferta.pct).replace(".", ",") + "%"
	for x in [["Cachê", "cache", pede * 1.5, 0.01, vc], ["Percentual da receita", "pct", 10.0, 0.5, vp]]:
		var s := HSlider.new()
		s.max_value = x[2]; s.step = x[3]; s.value = oferta[x[1]]
		Ui.cresce(s)
		s.size_flags_vertical = SIZE_SHRINK_CENTER
		s.value_changed.connect(func(q): oferta[x[1]] = q; ver.call())
		var r := Ui.rot(x[0], 15, Ui.CINZA)
		r.custom_minimum_size.x = 160
		x[4].custom_minimum_size.x = 96
		c.add_child(Ui.linha([r, s, x[4]]))
	ver.call()
	c.add_child(Ui.linha([Ui.bot("Fazer a proposta", func():
		var r := m.propor(f, id, i, oferta.cache, oferta.pct)
		m.salvar()
		jogo.avisar(r.txt)
		if r.r == "aceito": jogo.abrir_filme(f.id)
		else: _ficha(), true), Ui.rot("O cachê é pago durante a filmagem.", 14, Ui.CINZA, false, true)]))
	return Ui.painel(c, 14, Color("e9ecef"))
