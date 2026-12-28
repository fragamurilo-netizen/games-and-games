extends Tela
## Ilha de edição: a ordem das cenas na película, o ritmo, a duração, o final e a sessão-teste com plateia.

var f := {}


func _filmes() -> Array:
	return m.meus("pos") + m.meus("pronto")


func monta() -> Control:
	var fs := _filmes()
	if fs.is_empty():
		return vazio("A ilha está vazia", "O material chega aqui quando as filmagens terminam.", Ui.bot("Ver os filmes", func(): jogo.ir("filmes")))
	f = filme_em_foco(fs)
	if f.corte.is_empty(): f.corte = Producao.corte_padrao(m, f)
	var lado := Ui.coluna([], 6)
	for x in fs:
		lado.add_child(Ui.clicavel(Ui.linha([Poster.novo(m, x, 44), Ui.cresce(Ui.coluna([Ui.corta(Ui.rot(x.titulo, 15, Ui.TINTA, true)), Ui.rot("Pronto" if x.fase == "pronto" else "Fecha em %d sem." % maxi(1, int(x.prazo.pos) - int(x.semana_fase)), 13, Ui.BOM if x.fase == "pronto" else Ui.MEDIO)], 0))], 10), func(): muda("filme", x.id), x.id == f.id, 6, Ui.PAINEL))
	var aba := Ui.linha([abas("ver", [["corte", "O corte do filme"], ["trailer", "O trailer"]], "corte")])
	if est.ver == "trailer": return dividir(rola("fs", lado), Ui.coluna([aba, SalaTrailer.monta(self, f)], 12), 236)
	return dividir(rola("fs", lado), Ui.coluna([aba, _visor(), _pelicula(), Ui.enche(Ui.linha([Ui.enche(_mesa(), 1.0), Ui.enche(_plateia(), 1.15)], 26))], 14), 236)


func _pode() -> bool:
	return f.fase == "pos"


func _visor() -> Control:
	var no := Producao.nota_corte(m, f)
	var mg := 12.0 - 2.0 * m.nivel("pos")
	var tot := 0
	for c in f.cenas: if c.corte: tot += 1
	var tx := Ui.coluna([Ui.tit(f.titulo, 44), Ui.rot("%s. Montagem de %s." % [Pecas.generos(f), m.pessoa(f.equipe.montagem.id).get("nome", "equipe da casa")], 15, Ui.CINZA)], 0)
	Ui.cresce(tx)
	return Ui.linha([tx, Pecas.numero(_dur(f.corte.dur), "duração", Ui.TINTA, 44), Pecas.numero("%d de 8" % tot, "cenas-chave", Ui.TINTA, 44), Pecas.numero("%d a %d" % [maxf(1, no - mg), minf(99, no + mg)], "nota do corte", Ui.cor_nota(no), 44)], 34)


static func _dur(min_: float) -> String:
	return "%dh%02d" % [int(min_) / 60, int(min_) % 60]


## A película com as oito cenas. Clicar tira ou devolve a cena ao filme.
func _pelicula() -> Control:
	var l := Ui.linha([], 3)
	for i in f.cenas.size():
		var c: Dictionary = f.cenas[i]
		var q := TextureRect.new()
		q.texture = Quadro.textura(m, f, i, 320)
		q.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		q.custom_minimum_size = Vector2(110, 82)
		var col := Ui.coluna([q, Ui.linha([Ui.corta(Ui.rot(c.nome, 13, Ui.TINTA if c.corte else Ui.APAGADO, true)), Ui.rot(str(int(c.nota)), 15, Ui.cor_nota(c.nota), true)], 4)], 3)
		var troca := func():
			if not _pode(): return
			c.corte = not c.corte
			f.corte.seu = true
			m.salvar()
			refaz()
		var p := Ui.clicavel(col, troca, false, 5, Color("0c0e13"))
		Ui.cresce(p, 1.35 if c.slot == 5 else (1.15 if c.slot in [0, 6] else 1.0))
		p.tooltip_text = "%s\n%s" % [c.texto, "Clique para %s" % ("tirar do filme" if c.corte else "devolver ao filme")] if _pode() else c.texto
		if not c.corte: p.modulate = Color(1, 1, 1, 0.38)
		l.add_child(p)
	return Ui.coluna([_furos(), l, _furos()], 0)


func _furos() -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(10, 14)
	c.draw.connect(func():
		c.draw_rect(Rect2(Vector2.ZERO, c.size), Color("0c0e13"))
		var x := 8.0
		while x < c.size.x - 10:
			c.draw_style_box(Ui.caixa(Color("2b3343"), 2), Rect2(x, 3, 12, 8))
			x += 24.0)
	return c


func _mesa() -> Control:
	var g: Dictionary = Banco.generos[f.genero]
	var c := Ui.coluna([], 16)
	var ideal := Producao.dur_ideal(m, f)
	c.add_child(_regua("Ritmo", ["Contemplativo", "Acelerado"], f.corte.ritmo, 0, 100, float(g.ritmo) - 12, float(g.ritmo) + 12, func(v): f.corte.ritmo = v, func(v): return "lento" if v < 30 else ("calmo" if v < 48 else ("firme" if v < 66 else ("rápido" if v < 82 else "frenético")))))
	c.add_child(_regua("Duração", ["Curta", "Longa"], f.corte.dur, 60, 230, ideal - 12, ideal + 12, func(v): f.corte.dur = int(v), func(v): return _dur(v)))
	var fl := Ui.fluxo([], 6)
	for k in Producao.FINAIS:
		var x: Array = Producao.FINAIS[k]
		var ef := []
		if x[1]: ef.append("%s com a crítica" % Ui.sinal(x[1]))
		if x[2]: ef.append("%s com o público" % Ui.sinal(x[2]))
		var troca := func():
			if not _pode(): return
			f.corte.final = k
			f.corte.seu = true
			m.salvar()
			refaz()
		fl.add_child(Ui.clicavel(Ui.coluna([Ui.rot(x[0], 15, Ui.TINTA, true), Ui.rot(", ".join(ef) if ef else "Sem mudar nada", 13, Ui.CINZA)], 0), troca, f.corte.final == k, 9, Ui.PAINEL))
	c.add_child(secao("O final", fl))
	if _pode():
		c.add_child(Ui.linha([Ui.bot("Corte da equipe", func(): f.corte = Producao.corte_padrao(m, f); m.salvar(); refaz()), Ui.rot("Alguém da sua equipe monta do jeito que costuma funcionar.", 13, Ui.CINZA, false, true)], 12))
	else: c.add_child(Pecas.corpo_icone("cadeado", "Corte fechado. As cópias já estão prontas.", Ui.CINZA, 15))
	c.add_child(Ui.bot("Desenhar a capa", func(): jogo.ir("atelie")))
	return rola("mesa", c)


## Régua com a faixa que o gênero costuma pedir marcada ao fundo.
func _regua(nome: String, pontas: Array, v: float, a: float, b: float, i0: float, i1: float, muda_: Callable, diz: Callable) -> Control:
	var val := Ui.rot(diz.call(v), 16, Ui.TINTA, true)
	var fundo := Control.new()
	fundo.custom_minimum_size = Vector2(100, 8)
	fundo.draw.connect(func():
		var w := fundo.size.x - 16.0
		fundo.draw_style_box(Ui.caixa(Color(Ui.BOM, 0.42), 3), Rect2(8 + w * clampf((i0 - a) / (b - a), 0, 1), 1, w * (clampf((i1 - a) / (b - a), 0, 1) - clampf((i0 - a) / (b - a), 0, 1)), 6)))
	fundo.tooltip_text = "Faixa que costuma funcionar neste gênero"
	var s := Ui.desliza(v, a, b, 1, func(x): muda_.call(x); val.text = diz.call(x))
	s.editable = _pode()
	s.drag_ended.connect(func(x):
		if x:
			f.corte.seu = true
			m.salvar()
			refaz.call_deferred())
	return Ui.coluna([Ui.linha([Ui.tit(nome, 24, Ui.destaque.lightened(0.3)), Ui.espaco(), val]), fundo, s, Ui.linha([Ui.rot(pontas[0], 13, Ui.CINZA), Ui.espaco(), Ui.rot(pontas[1], 13, Ui.CINZA)])], 1)


# ---------------------------------------------------------------- sessão-teste

func _plateia() -> Control:
	var custo := 0.12 * m.indice()
	var t: Dictionary = f.testado
	var c := Ui.coluna([], 10)
	var b := Ui.bot("%s por %s" % ["Nova sessão" if t else "Fazer uma sessão-teste", m.dinheiro(custo)], func():
		m.testar_publico(f)
		m.salvar()
		refaz(), t.is_empty())
	b.disabled = custo > m.estudio.caixa
	c.add_child(Ui.linha([Ui.cresce(Ui.tit("Sessão-teste", 26, Ui.destaque.lightened(0.3))), b]))
	c.add_child(_sala(t))
	if t:
		var l := Ui.coluna([], 5)
		var bs := []
		for s in t.seg: bs.append([Banco.mercado.segmentos[s].nome, t.seg[s], Ui.cor_nota(t.seg[s]).darkened(0.1)])
		l.add_child(Grafico.barras(bs, {"max": 100.0, "nome": 96, "num": 26, "fmt": func(v): return str(int(v))}))
		var fa := Ui.coluna([], 5)
		for x in t.falas: fa.add_child(Pecas.fonte(Ui.rot("“%s”" % x, 19, Ui.TINTA, false, true), "Caveat"))
		c.add_child(Ui.linha([Ui.cresce(l), Ui.cresce(fa, 1.2)], 20))
		c.add_child(Ui.rot("Sessão de %s. Quem mexe no corte depois precisa testar de novo." % m.data_curta(t.s), 13, Ui.CINZA, false, true))
	else: c.add_child(Ui.rot("Uma plateia comum vê o filme antes de todo mundo. O teste mostra quem gostou, o que incomodou e deixa a previsão de bilheteria bem mais precisa.", 15, Ui.CINZA, false, true))
	return rola("teste", c)


## A sala vista da tela: cada poltrona é uma pessoa, e a cor diz o quanto gostou.
func _sala(t: Dictionary) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(300, 190)
	Ui.cresce(c)
	var ks: Array = Banco.mercado.segmentos.keys()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(f.id) + int(t.get("s", 0))
	var gente := []
	for fila in 6:
		for k in 13 + fila * 2:
			var s: String = ks[rng.randi() % ks.size()]
			gente.append([fila, k, 13 + fila * 2, clampf(t.seg[s] + rng.randfn(0, 13), 2, 98) if t else -1.0, s, rng.randf()])
	c.draw.connect(func():
		var W := c.size.x
		c.draw_style_box(Ui.caixa(Color("0d1016"), 5), Rect2(Vector2.ZERO, c.size))
		var luz := PackedVector2Array([Vector2(W * 0.28, 0), Vector2(W * 0.72, 0), Vector2(W, 190), Vector2(0, 190)])
		c.draw_polygon(luz, PackedColorArray([Color(0.75, 0.82, 1, 0.16), Color(0.75, 0.82, 1, 0.16), Color(0.75, 0.82, 1, 0.0), Color(0.75, 0.82, 1, 0.0)]))
		for g in gente:
			var y: float = 26.0 + g[0] * 27.0
			var larg: float = W * (0.62 + g[0] * 0.066)
			var x: float = (W - larg) * 0.5 + larg * (g[1] + 0.5) / g[2]
			var e: float = 0.72 + g[0] * 0.09
			c.draw_style_box(Ui.caixa(Color("4a1622").lerp(Color("7a2334"), g[0] / 6.0), 4), Rect2(x - 11 * e, y + 1, 22 * e, 21 * e))
			var cor: Color = Color("5c6677") if g[3] < 0 else Ui.cor_nota(g[3])
			c.draw_circle(Vector2(x, y + 1), 7.2 * e, cor, true, -1, true)
			c.draw_circle(Vector2(x, y + 16 * e), 9.5 * e, cor.darkened(0.35), true, -1, true)
			c.draw_style_box(Ui.caixa(Color("5b1a29").lerp(Color("8c2a3d"), g[0] / 6.0), 4), Rect2(x - 11 * e, y + 13 * e, 22 * e, 13 * e)))
	return c
