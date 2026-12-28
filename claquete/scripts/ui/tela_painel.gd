extends HBoxContainer

var jogo
var m: Mundo


func _ready() -> void:
	add_theme_constant_override("separation", 18)
	var esq := Ui.coluna([], 14)
	var prod := Ui.coluna([Ui.tit("Em andamento", 30)])
	var ativos := m.meus().filter(func(f): return f.fase not in ["catalogo", "cancelado"])
	if ativos.is_empty():
		prod.add_child(Ui.rot("Nenhum filme em andamento. Comece comprando ou encomendando um roteiro.", 16, Ui.CINZA, false, true))
		prod.add_child(Ui.linha([Ui.bot("Ver roteiros", func(): jogo.ir("roteiros"), true)]))
	for f in ativos.slice(0, 5):
		prod.add_child(Ui.clicavel(_filme(f), jogo.abrir_filme.bind(f.id)))
	esq.add_child(Ui.painel(prod))
	var nots := Ui.coluna([], 6)
	for n in m.noticias.slice(0, 40):
		var idade := m.semana - int(n.s)
		var q := Ui.rot("esta semana" if idade == 0 else "há %d sem." % idade, 14, Ui.CINZA)
		q.custom_minimum_size.x = 92
		nots.add_child(Ui.linha([q, Ui.rot(n.txt, 15, Ui.TINTA, _meu(n), true)]))
	esq.add_child(Ui.enche(Ui.painel(Ui.coluna([Ui.tit("Notícias", 30), Ui.rola(nots)]))))
	add_child(Ui.enche(esq, 1.5))

	var dir := Ui.coluna([], 14)
	var top := Ui.coluna([Ui.tit("Mais vistos da semana", 30)], 5)
	for i in mini(5, m.campeao_semana.size()):
		var f: Dictionary = m.filmes.get(m.campeao_semana[i], {})
		if f:
			top.add_child(Ui.clicavel(Ui.linha([Ui.tit(str(i + 1), 26, Ui.VINHO2), Ui.corta(Ui.rot(f.titulo, 16, Ui.TINTA, true)), Ui.rot(m.dinheiro(f.semanas_bil.back()), 15)]), jogo.ir.bind("mercado")))
	dir.add_child(Ui.painel(top))
	var moda := Ui.coluna([Ui.tit("O que o público quer", 30)], 4)
	var gs := m.demanda.keys()
	gs.sort_custom(func(a, b): return m.demanda[a] > m.demanda[b])
	for g in gs.slice(0, 3) + gs.slice(-2):
		var v: float = m.demanda[g]
		moda.add_child(Ui.linha([Ui.cresce(Ui.rot(Banco.genero(g))), Ui.rot("%+d%%" % roundi((v - 1.0) * 100), 16, Ui.BOM if v >= 1 else Ui.RUIM, true)]))
	dir.add_child(Ui.painel(moda))
	var metas := Ui.coluna([], 5)
	for k in Mundo.METAS:
		var feito := m.conquistas.has(k)
		metas.add_child(Ui.linha([Ui.rot("Feito" if feito else "Falta", 14, Ui.BOM if feito else Ui.CINZA, feito), Ui.rot(Mundo.METAS[k], 15, Ui.TINTA, false, true)]))
	dir.add_child(Ui.enche(Ui.painel(Ui.coluna([Ui.tit("Metas", 30), Ui.rola(metas)]))))
	add_child(Ui.enche(dir))


func _meu(n: Dictionary) -> bool:
	return n.tipo == "estudio" or (n.filme != "" and m.filmes.has(n.filme) and m.filmes[n.filme].estudio == "jogador")


func _filme(f: Dictionary) -> Control:
	var det: String = Producao.NOME_FASE[f.fase]
	var pct := 0.0
	if f.fase in Producao.FASES:
		var tot := 0
		var ja := 0
		for i in 3:
			var n: String = Producao.FASES[i]
			tot += int(f.prazo[n])
			if i < Producao.FASES.find(f.fase): ja += int(f.prazo[n])
		pct = 100.0 * (ja + f.semana_fase) / tot
		det += ", faltam %d semanas" % (tot - ja - f.semana_fase)
	elif f.fase == "pronto":
		pct = 100.0
		if f.data >= 0: det = "Estreia em " + m.data_txt(f.data)
	elif f.fase == "cartaz":
		pct = 100.0
		det += ", %s acumulados" % m.dinheiro(f.bilheteria)
	var b := ProgressBar.new()
	b.value = pct
	b.show_percentage = false
	b.custom_minimum_size.y = 6
	return Ui.linha([Poster.novo(m, f, 44), Ui.cresce(Ui.coluna([Ui.rot(f.titulo, 17, Ui.TINTA, true), Ui.rot(det, 15, Ui.CINZA), b], 3))])
