extends HBoxContainer

var jogo
var m: Mundo


func _ready() -> void:
	add_theme_constant_override("separation", 18)
	var t := Ui.coluna([], 4)
	for i in m.campeao_semana.size():
		var f: Dictionary = m.filmes.get(m.campeao_semana[i], {})
		if not f: continue
		var n := Ui.tit(str(i + 1), 34, Ui.VINHO2)
		n.custom_minimum_size.x = 30
		var var_sem := ""
		if f.semanas_bil.size() > 1:
			var_sem = "%+d%%" % roundi((f.semanas_bil[-1] / f.semanas_bil[-2] - 1.0) * 100)
		var l := Ui.linha([n, Poster.novo(m, f, 46), Ui.cresce(Ui.coluna([Ui.corta(Ui.rot(f.titulo, 17, Ui.TINTA, true)), Ui.corta(Ui.rot("%s. %s. Semana %d" % [m.nome_estudio(f.estudio), Banco.genero(f.genero), f.cartaz_semana], 14, Ui.CINZA))], 1)),
			_num("na semana", m.dinheiro(f.semanas_bil.back())), _num("variação" if var_sem else "", var_sem if var_sem else "Estreia", 80), _num("total", m.dinheiro(f.bilheteria)), _num("crítica", str(int(f.critica)), 58)])
		if f.estudio == "jogador":
			t.add_child(Ui.clicavel(l, jogo.abrir_filme.bind(f.id), true))
		else:
			var mg := MarginContainer.new()
			for s in ["left", "right", "top", "bottom"]: mg.add_theme_constant_override("margin_" + s, 7)
			mg.add_child(l)
			t.add_child(mg)
	add_child(Ui.enche(Ui.painel(Ui.coluna([Ui.tit("Bilheteria mundial da semana"), Ui.rola(t)])), 1.8))
	var d := Ui.coluna([], 14)
	var prox := m.filmes.values().filter(func(f): return f.fase == "pronto" and f.data >= 0)
	prox.sort_custom(func(a, b): return a.data < b.data)
	var lp := Ui.coluna([], 7)
	for f in prox:
		lp.add_child(Ui.coluna([Ui.rot(f.titulo, 16, Ui.VINHO2 if f.estudio == "jogador" else Ui.TINTA, true, true), Ui.rot("%s, %s, %s" % [m.data_txt(f.data), m.nome_estudio(f.estudio), Banco.genero(f.genero).to_lower()], 14, Ui.CINZA, false, true)], 0))
	if prox.is_empty(): lp.add_child(Ui.rot("Nenhuma estreia marcada.", 15, Ui.CINZA))
	d.add_child(Ui.enche(Ui.painel(Ui.coluna([Ui.tit("Próximas estreias", 30), Ui.rola(lp)]))))
	var rec := m.filmes.values().filter(func(f): return f.bilheteria > 0)
	rec.sort_custom(func(a, b): return a.bilheteria > b.bilheteria)
	var lr := Ui.coluna([], 4)
	for i in mini(12, rec.size()):
		lr.add_child(Ui.linha([Ui.rot("%d." % (i + 1), 15, Ui.CINZA), Ui.corta(Ui.rot(rec[i].titulo, 15, Ui.VINHO2 if rec[i].estudio == "jogador" else Ui.TINTA, rec[i].estudio == "jogador")), Ui.rot(m.dinheiro(rec[i].bilheteria), 15, Ui.TINTA, true)]))
	d.add_child(Ui.enche(Ui.painel(Ui.coluna([Ui.tit("Maiores bilheterias", 30), Ui.rola(lr)]))))
	add_child(Ui.enche(d))


func _num(r: String, v: String, larg := 108) -> Control:
	var c := Ui.coluna([Ui.rot(v, 16, Ui.TINTA, true), Ui.rot(r, 13, Ui.CINZA)], -3)
	c.custom_minimum_size.x = larg
	return c
