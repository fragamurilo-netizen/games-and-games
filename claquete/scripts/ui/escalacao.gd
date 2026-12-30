class_name Escalacao
extends VBoxContainer
## Contratar todo mundo de uma vez: um nome por cargo vazio, no estilo escolhido. O cadeado segura quem agradou,
## a seta traz a próxima opção e um botão só fecha todos os contratos.

static var W: float:
	get: return 170.0 if Ui.cel else 128.0
var jogo
var m: Mundo
var f: Dictionary
var estilo := "equilibrio"
var quais := "todos"
var listas := {}
var pula := {}
var presos := {}
var fora := {}


static func abre(j, filme: Dictionary) -> void:
	var e := Escalacao.new()
	e.jogo = j
	e.m = j.m
	e.f = filme
	e.estilo = j.prefs.get_value("geral", "estilo_elenco", "equilibrio")
	e.add_theme_constant_override("separation", 12)
	for c in Producao.falta_cargos(filme): e.listas[c] = Atalhos.candidatos(e.m, filme, c)
	e._mostra()
	j.janela(e, 1180, true)


func _vale(c: String) -> bool:
	return quais == "todos" or (quais == "elenco") == c.begins_with("p")


func _mostra() -> void:
	Ui.limpar(self)
	fora = Atalhos.proposta(f, listas, estilo, pula, presos)
	var abertos := listas.keys().filter(_vale)
	var total := 0.0
	for c in fora: if _vale(c): total += fora[c].pede
	add_child(Ui.linha([Ui.cresce(Ui.tit("Contratar para %s" % f.titulo, 40)), Ui.bot_ic("fechar", jogo._fecha_camada, "Fechar", 18)]))
	var est := Ui.fluxo([], 7)
	for k in Atalhos.ESTILOS:
		var b := Ui.bot(Atalhos.ESTILOS[k][0], func():
			estilo = k
			pula = {}
			jogo._preferencia("estilo_elenco", k)
			_mostra(), k == estilo)
		b.tooltip_text = Atalhos.ESTILOS[k][1]
		est.add_child(b)
	add_child(est)
	add_child(Ui.linha([Ui.cresce(Ui.rot(Atalhos.ESTILOS[estilo][1] + " Prenda no cadeado quem você já quer.", 15, Ui.CINZA, false, true)),
		Ui.escolha([["todos", "Todos"], ["elenco", "Só elenco"], ["equipe", "Só equipe"]], quais, func(v): quais = v; _mostra())], 12))
	var g := Ui.fluxo([], 12)
	for c in abertos: g.add_child(_carta(c))
	var r := Ui.rola(g)
	if not Ui.cel: r.custom_minimum_size.y = minf(560.0, 292.0 * ceilf(abertos.size() / 8.0))
	add_child(r)
	var livre := Assistente.livre(m)
	var n := abertos.filter(func(c): return fora.has(c)).size()
	var vai := Ui.bot("Contratar %s por %s" % ["uma pessoa" if n == 1 else "%d pessoas" % n, m.dinheiro(total)], _fecha, true)
	vai.disabled = n == 0
	vai.add_theme_font_size_override("font_size", 16 if Ui.cel else 19)
	var conta := "Os cachês levam %d%% da verba de %s. Ninguém recebe antes do sinal verde." % [int(total / maxf(0.0001, f.orcamento) * 100.0), m.dinheiro(f.orcamento)]
	if total > livre: conta = "Os cachês passam do caixa livre, que é de %s. Tente o estilo Economia." % m.dinheiro(livre)
	if Ui.cel:
		add_child(Ui.rot(conta, 14, Ui.RUIM if total > livre else Ui.CINZA, false, true))
		var pes := Ui.linha([Ui.bot_ic("dado", _outros, "Troca quem não está preso", 20), Ui.cresce(vai)], 8)
		var folha := get_parent_control()
		while folha and not folha is FolhaCel: folha = folha.get_parent_control()
		if folha: folha.troca_pe(pes)
		else: add_child(Ui.pe(pes))
		return
	add_child(Ui.linha([Ui.cresce(Ui.rot(conta, 15, Ui.RUIM if total > livre else Ui.CINZA, false, true)), Ui.bot_ic("dado", _outros, "Troca quem não está preso", 18, "Outras opções"), vai], 10))


func _carta(c: String) -> Control:
	var x: Dictionary = fora.get(c, {})
	var cab := Ui.coluna([Ui.corta(Ui.rot(Producao.nome_cargo(f, c), 14, Ui.TINTA, true))], 0)
	if c.begins_with("p"):
		var p: Dictionary = f.papeis[c.substr(1).to_int()]
		cab.add_child(Ui.corta(Ui.rot("%s, %d a %d" % [Roteiro.TIPOS_PAPEL[p.tipo], p.idade_min, p.idade_max], 12, Ui.CINZA)))
	else: cab.add_child(Ui.rot("Equipe", 12, Ui.CINZA))
	var col := Ui.coluna([cab], 4)
	if x.is_empty():
		var v := CenterContainer.new()
		v.custom_minimum_size = Vector2(W, W * Pecas.CARTAO)
		v.add_child(Ui.larg(Ui.rot("Ninguém aceita com esta verba", 14, Ui.CINZA, false, true), W - 16))
		col.add_child(Ui.painel(v, 0, Ui.PAINEL2))
	else:
		col.add_child(Pecas.cartao(m, x.id, func(): _prende(c), {"w": W, "nota": x.encaixe, "marcado": presos.has(c), "sub": m.dinheiro(x.pede)}))
		var preso := presos.has(c)
		var troca := Ui.bot_ic("avante", func(): pula[c] = int(pula.get(c, 0)) + 1; _mostra(), "Próxima opção", 15)
		troca.disabled = preso or listas[c].size() < 2
		col.add_child(Ui.linha([Ui.cresce(Ui.bot_ic("cadeado" if preso else "cadeado_aberto", _prende.bind(c), "Soltar" if preso else "Segurar esta pessoa", 15)), Ui.cresce(troca)], 4))
	return Ui.larg(col, W + 6)


func _prende(c: String) -> void:
	if presos.has(c): presos.erase(c)
	else: presos[c] = fora[c]
	_mostra()


func _outros() -> void:
	for c in listas: if _vale(c) and not presos.has(c): pula[c] = int(pula.get(c, 0)) + 1
	_mostra()


func _fecha() -> void:
	var p := {}
	for c in fora: if _vale(c): p[c] = fora[c]
	var n := Atalhos.contratar(m, f, p)
	m.salvar()
	jogo._fecha_camada()
	jogo.atualizar()
	jogo.avisar("%s em %s." % ["Uma pessoa contratada" if n == 1 else "%d pessoas contratadas" % n, f.titulo])
