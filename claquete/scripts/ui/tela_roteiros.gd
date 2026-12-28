extends HBoxContainer

var jogo
var m: Mundo
static var enc := {"titulo": "", "g": 0, "g2": 0, "tema": 0, "autor": 1}


func _ready() -> void:
	add_theme_constant_override("separation", 18)
	var lista := Ui.coluna([], 10)
	for r in m.roteiros:
		lista.add_child(Ui.painel(_cartao(r)))
	add_child(Ui.enche(Ui.coluna([Ui.tit("Roteiros à venda"), Ui.rot("A leitura é a estimativa da sua equipe. Quanto melhor o departamento de roteiros, menor o erro.", 15, Ui.CINZA, false, true), Ui.rola(lista)]), 1.8))
	add_child(Ui.cresce(_encomenda()))


func _cartao(r: Dictionary) -> Control:
	var gen: String = Banco.genero(r.genero) + (" e " + Banco.genero(r.genero2).to_lower() if r.genero2 else "")
	var elenco: Array = r.papeis.map(func(p): return "%s (%s, %d a %d anos)" % [p.nome, p.tipo, p.idade_min, p.idade_max])
	var txt := Ui.coluna([Ui.linha([Ui.tit(r.titulo, 28), Ui.rot(gen, 15, Color(Banco.generos[r.genero].cor).darkened(0.25), true)], 12), Ui.rot(r.enredo, 16, Ui.TINTA, false, true),
		Ui.rot("Papéis: " + ", ".join(elenco) + ".", 14, Ui.CINZA, false, true), Ui.rot("Tema: %s. Texto de %s." % [Banco.roteiros.temas[r.tema].nome.to_lower(), r.autor], 14, Ui.CINZA)], 4)
	var b := Ui.bot("Comprar por " + m.dinheiro(r.preco), func(): _comprar(r.id), false)
	b.disabled = r.preco > m.estudio.caixa
	var nota := Ui.tit(str(r.leitura), 44, Ui.cor_nota(r.leitura))
	nota.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var ln := Ui.rot("leitura", 14, Ui.CINZA)
	ln.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	return Ui.linha([Ui.cresce(txt), Ui.coluna([nota, ln, b], 2)], 20)


func _comprar(id: String) -> void:
	var f := m.comprar_roteiro(id)
	if f:
		jogo.abrir_filme(f.id)


func _encomenda() -> Control:
	var gs := Banco.generos.keys()
	var ts: Array = Banco.roteiros.temas.keys()
	var c := Ui.coluna([Ui.tit("Encomendar um roteiro", 30), Ui.rot("Você escolhe a ideia e uma equipe escreve. Leva de 5 a 9 semanas.", 15, Ui.CINZA, false, true)], 10)
	var nome := LineEdit.new()
	nome.placeholder_text = "Título (vazio: a equipe escolhe)"
	nome.max_length = 40
	nome.text = enc.titulo
	nome.text_changed.connect(func(t): enc.titulo = t)
	c.add_child(nome)
	var dica := Ui.rot("", 15, Ui.CINZA, false, true)
	var b := Ui.bot("Encomendar", func():
		var g2: String = "" if enc.g2 == 0 else gs[enc.g2 - 1]
		var f := m.encomendar(enc.titulo, gs[enc.g], "" if g2 == gs[enc.g] else g2, ts[enc.tema], enc.autor)
		if f:
			enc.titulo = ""
			jogo.abrir_filme(f.id), true)
	var ver := func():
		var a := Roteiro.afinidade(ts[enc.tema], gs[enc.g])
		dica.text = ["Tema e gênero costumam brigar.", "Combinação neutra.", "Tema e gênero combinam bem."][a + 1]
		dica.add_theme_color_override("font_color", [Ui.RUIM, Ui.CINZA, Ui.BOM][a + 1])
		b.text = "Encomendar por " + m.dinheiro(m.custo_encomenda(enc.autor))
		b.disabled = m.custo_encomenda(enc.autor) > m.estudio.caixa
	var campo := func(rotulo: String, itens: Array, ch: String):
		var o := Ui.opcoes(itens, enc[ch], func(i): enc[ch] = i; ver.call())
		c.add_child(Ui.coluna([Ui.rot(rotulo, 15, Ui.CINZA), o], 3))
	campo.call("Gênero", gs.map(func(g): return Banco.genero(g)), "g")
	campo.call("Segundo gênero", ["Nenhum"] + gs.map(func(g): return Banco.genero(g)), "g2")
	campo.call("Tema", ts.map(func(t): return Banco.roteiros.temas[t].nome), "tema")
	campo.call("Quem escreve", ["Estreante, US$ 250 mil", "Profissional, US$ 1 mi", "Consagrado, US$ 3,2 mi"], "autor")
	c.add_child(dica)
	c.add_child(b)
	ver.call()
	var p := Ui.painel(c, 20)
	p.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	return p
