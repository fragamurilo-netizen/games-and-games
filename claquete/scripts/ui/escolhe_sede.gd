class_name EscolheSede
extends HBoxContainer
## Mapa consultivo, também usado ao transferir a sede. Nenhuma visita é debitada.

const AGUA := EditorFundador.AGUA
const CORES := [Color("95dbca"), Color("f39b87"), Color("a0b7f3")]
var est := {}
var auxiliar := Mundo.new()
var lado: VBoxContainer
var fichas: VBoxContainer
var busca: LineEdit
var ao_mudar: Callable
var fixa := false
var mapa: Mapa
var selecao: VBoxContainer
var resultados: VBoxContainer


static func nova(estado: Dictionary, acao := Callable(), ano_fixo := false) -> EscolheSede:
	var x := EscolheSede.new()
	x.est = estado
	x.ao_mudar = acao
	x.fixa = ano_fixo
	return x


func _ready() -> void:
	add_theme_constant_override("separation", 20)
	if not est.has("pinos"): est.pinos = []
	lado = Ui.coluna([], 11)
	fichas = Ui.coluna([], 12)
	add_child(Ui.enche(lado, 0.86))
	add_child(Ui.enche(fichas, 1.25))
	mapa = Mapa.novo(185)
	mapa.clique = func(iso):
		if iso in Sedes.paises(): escolher(Sedes.inicial(iso))
	lado.add_child(Ui.enche(mapa))
	busca = LineEdit.new()
	busca.placeholder_text = "Buscar país ou cidade"
	busca.clear_button_enabled = true
	busca.text = est.get("busca", "")
	busca.text_changed.connect(func(txt): est.busca = txt; _listar())
	busca.text_submitted.connect(func(_txt):
		var ids := _filtrar()
		if ids: escolher(ids[0]))
	var linha := Ui.linha([Ui.cresce(busca)])
	if not fixa:
		var ano := SpinBox.new()
		ano.min_value = Mundo.ANO_MIN
		ano.max_value = Mundo.ANO_MAX
		ano.value = est.ano
		ano.custom_minimum_size.x = 118
		ano.value_changed.connect(func(n): est.ano = int(n); _dados())
		linha.add_child(Ui.rot("Ano", 16, Ui.CINZA))
		linha.add_child(ano)
	lado.add_child(linha)
	resultados = Ui.coluna([], 5)
	lado.add_child(resultados)
	selecao = Ui.coluna([], 9)
	lado.add_child(selecao)
	lado.add_child(Ui.rot("Os pontos indicam cidades. Clique no país ou busque sua sede. A opção regional usa a média do mercado.", 14, Ui.CINZA, false, true))
	_dados()
	_listar()


func _filtrar() -> Array:
	var q := Banco.simples(busca.text.strip_edges())
	if not q: return []
	var ids := []
	for id in Sedes.cidades():
		var l: Dictionary = Sedes.cidades()[id]
		if q == l.iso.to_lower() or Banco.simples(l.nome + " " + Banco.pais(l.iso)).contains(q): ids.append(id)
	return ids


func _listar() -> void:
	Ui.limpar(resultados)
	if not busca.text.strip_edges(): return
	var ids := _filtrar()
	if ids.is_empty(): resultados.add_child(Ui.rot("Sem correspondência.", 15, Ui.CINZA))
	else:
		var op := Ui.opcoes(ids.map(func(id): return Sedes.nome(id) + "  ·  " + Sedes.cidades()[id].iso), 0, func(_i): pass)
		op.fit_to_longest_item = false
		op.clip_text = true
		resultados.add_child(Ui.linha([Ui.cresce(op), Ui.bot("Ver no mapa", func(): escolher(ids[op.selected]))]))


func escolher(id: String) -> void:
	if not Sedes.cidades().has(id): return
	est.cidade = id
	est.iso = Sedes.cidades()[id].iso
	_dados()


func _dados() -> void:
	var isos := Sedes.paises()
	var iso: String = Sedes.cidades()[est.cidade].iso
	var cidades := Sedes.opcoes(iso)
	var ids := [est.cidade]
	for k in est.pinos:
		if k != est.cidade: ids.append(k)
	mapa.marcas = []
	mapa.cores = {}
	for i in isos: mapa.cores[i] = Color("3d6068")
	for k in Sedes.cidades():
		var l: Dictionary = Sedes.cidades()[k]
		if k in ids or k.begins_with(Sedes.REGIONAIS): continue
		mapa.marcas.append({"lat": l.lat, "lon": l.lon, "txt": l.nome, "cor": Color("95aaae"), "r": 2.3, "acao": escolher.bind(k)})
	for i in ids.size():
		var l: Dictionary = Sedes.cidades()[ids[i]]
		mapa.cores[l.iso] = CORES[i].darkened(0.27)
		mapa.marcas.append({"lat": l.lat, "lon": l.lon, "txt": l.nome, "cor": CORES[i], "r": 6, "acao": escolher.bind(l.id)})
	mapa._marca = -1
	mapa.queue_redraw()
	Ui.limpar(selecao)
	var pais := Ui.opcoes(isos.map(func(x): return Banco.pais(x)), isos.find(iso), func(i): escolher(Sedes.inicial(isos[i])))
	pais.fit_to_longest_item = false
	pais.clip_text = true
	var local := Ui.opcoes(cidades.map(Sedes.nome), cidades.find(est.cidade), func(i): escolher(cidades[i]))
	local.fit_to_longest_item = false
	local.clip_text = true
	selecao.add_child(Ui.linha([EditorFundador.item("País", pais), EditorFundador.item("Cidade-sede", local)]))
	var fixada: bool = est.cidade in est.pinos
	var fixar := Ui.bot("Desafixar sede" if fixada else "Fixar para comparar", func():
		if fixada: est.pinos.erase(est.cidade)
		elif est.pinos.size() < 2: est.pinos.append(est.cidade)
		_dados())
	fixar.disabled = not fixada and est.pinos.size() >= 2
	var barra := Ui.fluxo([fixar])
	for id in est.pinos:
		barra.add_child(Ui.bot(Sedes.nome(id) + "  ×", func(): est.pinos.erase(id); _dados()))
	selecao.add_child(barra)
	Ui.limpar(fichas)
	var topo := Ui.linha([Ui.tit("Onde abrir as portas  /  %d" % est.ano, 33), Ui.espaco()])
	if ids.any(func(id): return Sedes.cambio(Sedes.cidades()[id].iso, est.ano) > 0):
		topo.add_child(Ui.escolha(["US$", "Moeda local"], int(est.get("local", false)), func(i): est.local = i == 1; _dados(), 14))
	fichas.add_child(topo)
	var colunas := Ui.linha([], 12)
	for i in ids.size(): colunas.add_child(Ui.enche(_ficha(ids[i], i, ids.size() > 1)))
	fichas.add_child(Ui.rola(colunas))
	fichas.add_child(Ui.rot("Valores modelados em dólares da época. Público é a fração do mercado mundial. Contagem nacional da base, sem descobertas futuras. Câmbio médio do Fed quando disponível.", 14, Ui.CINZA, false, true))
	if ao_mudar.is_valid(): ao_mudar.call()


func _ficha(id: String, k: int, compacta: bool) -> Control:
	var z := Sedes.ficha(id, est.ano)
	var cor: Color = CORES[k]
	var dinheiro := func(v): return Sedes.valor(auxiliar, v, z.iso, est.ano, est.get("local", false))
	var v := Ui.coluna([Ui.linha([Bandeira.no(z.iso, 19), Ui.rot(z.iso + ("    SEDE" if k == 0 else "    OPÇÃO"), 14, cor, true)]),
		Ui.corta(Ui.tit(z.nome, 33, cor))], 11)
	if compacta:
		var b := Ui.bot("Escolher sede" if k > 0 else "Selecionada", escolher.bind(id))
		b.disabled = k == 0
		v.add_child(b)
	else: v.add_child(Ui.rot(Sedes.cidades()[id].frase, 15, Ui.TINTA, false, true))
	var fin := Ui.grade(1 if compacta else 3)
	for par in [["Aluguel / semana", z.aluguel], ["Salário típico / sem.", z.folha], ["Diária de rodagem", z.diaria]]:
		fin.add_child(Ui.dado(par[0], dinheiro.call(par[1]), Ui.TINTA, 16))
	v.add_child(Ui.separador())
	v.add_child(fin)
	if est.get("local", false) and Sedes.cambio(z.iso, est.ano) > 0:
		v.add_child(Ui.rot("US$ 1 = %s %s" % [Sedes.CAMBIO[z.iso][0], str(Sedes.cambio(z.iso, est.ano)).replace(".", ",")], 13, cor, false, true))
	v.add_child(Ui.separador())
	var g := Ui.grade(1 if compacta else 2)
	for par in [["Idiomas de trabalho", ", ".join(z.linguas.map(func(x): return Banco.lingua(x)))], ["Público nacional", ("%.2f%%" % (100 * z.fatia)).replace(".", ",")],
		["Profissionais na base", str(z.profissionais)], ["Infraestrutura estimada", "%d de 100" % z.infra], ["Financiamento", z.fontes], ["Salas", z.circuitos], ["Outras janelas", z.janelas]]:
		g.add_child(Ui.cresce(Ui.coluna([Ui.rot(par[0], 14, cor, true, true), Ui.rot(par[1], 15, Ui.TINTA, false, true)], 3)))
	v.add_child(g)
	return Ui.painel(v, 15, Ui.sup("202f3a") if k == 0 else Ui.PAINEL2)
