extends VBoxContainer

var jogo
var m: Mundo


func _ready() -> void:
	add_child(Ui.tit("Prêmio Lumen"))
	add_child(Ui.rot("Indicados no fim de fevereiro, vencedores em março. Só concorrem filmes lançados no ano anterior.", 15, Ui.CINZA))
	var c := Ui.coluna([], 14)
	if m.indicados.has("cat"):
		var x := Ui.coluna([Ui.tit("Indicados de %d" % m.indicados.ano, 30)], 8)
		for k in m.indicados.cat:
			var nomes := []
			for i in m.indicados.cat[k]:
				if m.filmes.has(i.f):
					nomes.append((m.pessoa(i.p).nome + ", por " if i.p else "") + m.filmes[i.f].titulo)
			x.add_child(Ui.coluna([Ui.rot(Mundo.CATEGORIAS[k], 16, Ui.TINTA, true), Ui.rot("; ".join(nomes), 15, Ui.CINZA, false, true)], 1))
		c.add_child(Ui.painel(x))
	for q in m.premiacoes:
		var x := Ui.coluna([Ui.tit("Vencedores de %d" % q.ano, 30)], 6)
		for k in q.cat:
			var v: Dictionary = q.cat[k]
			var r := Ui.rot(Mundo.CATEGORIAS[k], 15, Ui.CINZA)
			r.custom_minimum_size.x = 230
			var meu: bool = v.estudio == "jogador"
			x.add_child(Ui.linha([r, Ui.rot((v.nome + ", por " if v.nome else "") + v.titulo, 16, Ui.VINHO2 if meu else Ui.TINTA, true, true), Ui.rot(m.nome_estudio(v.estudio), 15, Ui.CINZA)]))
		c.add_child(Ui.painel(x))
	add_child(Ui.rola(c))
