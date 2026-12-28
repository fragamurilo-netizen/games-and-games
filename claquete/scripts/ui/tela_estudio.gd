extends HBoxContainer

var jogo
var m: Mundo


func _ready() -> void:
	add_theme_constant_override("separation", 18)
	var e := Ui.coluna([Ui.tit("Departamentos")], 12)
	for d in Banco.mercado.departamentos:
		var info: Dictionary = Banco.mercado.departamentos[d]
		var n := m.nivel(d)
		var b := Ui.bot("Nível máximo" if n >= 5 else "Subir por " + m.dinheiro(m.custo_melhoria(d)), func():
			if m.melhorar(d):
				m.salvar()
				jogo.avisar("%s chegou ao nível %d." % [info.nome, m.nivel(d)])
				jogo.atualizar())
		b.disabled = n >= 5 or m.custo_melhoria(d) > m.estudio.caixa
		e.add_child(Ui.linha([Ui.cresce(Ui.coluna([Ui.rot("%s, nível %d" % [info.nome, n], 17, Ui.TINTA, true), Ui.rot(info.efeito, 15, Ui.CINZA, false, true)], 1)), b]))
	e.add_child(Ui.separador())
	e.add_child(Ui.tit("Finanças", 32))
	e.add_child(Ui.rot("Despesa fixa: %s por semana. Dívida: %s, a 9%% ao ano. Crédito disponível: %s." % [m.dinheiro(m.custo_fixo()), m.dinheiro(m.estudio.divida), m.dinheiro(m.limite_credito())], 16, Ui.TINTA, false, true))
	var passo := maxf(5.0, snappedf(m.limite_credito() / 3.0, 5.0))
	var a := Ui.bot("Pegar %s" % m.dinheiro(minf(passo, m.limite_credito())), func(): m.emprestar(passo); m.salvar(); jogo.atualizar())
	a.disabled = m.limite_credito() < 1.0
	var q := Ui.bot("Quitar o que der", func(): m.quitar(m.estudio.divida); m.salvar(); jogo.atualizar())
	q.disabled = m.estudio.divida <= 0 or m.estudio.caixa <= 0
	e.add_child(Ui.linha([a, q]))
	if m.historico.size() > 1:
		e.add_child(Ui.rot("Caixa ao longo do tempo", 15, Ui.CINZA))
		e.add_child(Grafico.novo(m.historico.map(func(h): return h.caixa), true, m.dinheiro, 170))
	add_child(Ui.enche(Ui.painel(Ui.rola(e), 22), 1.6))
	var d := Ui.coluna([Ui.tit("Estúdios por prestígio", 30)], 7)
	var todos := m.rivais.values().map(func(r): return [r.nome, r.prestigio, false, r.id]) + [[m.estudio.nome, m.estudio.prestigio, true, "jogador"]]
	todos.sort_custom(func(x, y): return x[1] > y[1])
	for t in todos:
		var fs := m.filmes.values().filter(func(f): return f.estudio == t[3] and f.lancado > m.semana - 52)
		var soma: float = fs.reduce(func(s, f): return s + f.bilheteria, 0.0)
		d.add_child(Ui.linha([Ui.tit(str(int(t[1])), 28, Ui.VINHO2), Ui.cresce(Ui.coluna([Ui.rot(t[0], 16, Ui.VINHO2 if t[2] else Ui.TINTA, true), Ui.rot("%d filmes em 12 meses, %s" % [fs.size(), m.dinheiro(soma)], 14, Ui.CINZA)], 0))]))
	d.add_child(Ui.separador())
	d.add_child(Ui.bot("Salvar e voltar ao menu", func(): m.salvar(); jogo.mostrar_menu()))
	add_child(Ui.enche(Ui.painel(Ui.rola(d), 20)))
