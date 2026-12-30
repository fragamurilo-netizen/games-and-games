extends Tela
## Ilha de edição: a ordem das cenas na película, o ritmo, a duração, o final e a sessão-teste com plateia.

const Negativo := preload("res://scripts/sim/negativo.gd")
var f := {}


const VER := [["corte", "Montagem"], ["ritmo", "Ritmo e teste"], ["efeitos", "Efeitos"], ["trailer", "Trailer"]]


func topo() -> Control:
	return abas("ver", VER, "corte") if Ui.cel and _filmes() else null


func _filmes() -> Array:
	return m.meus("pos") + m.meus("pronto")


func monta() -> Control:
	var fs := _filmes()
	if fs.is_empty():
		return vazio("A ilha está vazia", "O material chega aqui quando as filmagens terminam.", Ui.bot("Ver os filmes", func(): jogo.ir("filmes")))
	f = filme_em_foco(fs)
	if f.corte.is_empty():
		# Fallback de save anterior ao corte da equipe. Consultar a ilha não consome a semente.
		f.corte = {"ritmo": Banco.generos[f.genero].ritmo, "dur": f.dur, "final": "roteiro", "seu": false}
	var lado := Ui.coluna([], 6)
	for x in fs:
		lado.add_child(Ui.clicavel(Ui.linha([Poster.novo(m, x, 44), Ui.cresce(Ui.coluna([Ui.corta(Ui.rot(x.titulo, 15, Ui.TINTA, true)), Ui.rot("Pronto" if x.fase == "pronto" else "Fecha em %d sem." % maxi(1, int(x.prazo.pos) - int(x.semana_fase)), 13, Ui.BOM if x.fase == "pronto" else Ui.MEDIO)], 0))], 10), func(): muda("filme", x.id), x.id == f.id, 6, Ui.PAINEL))
	var aba := Ui.linha(([] if Ui.cel else [abas("ver", VER, "corte")]) + [Ui.espaco(), Ui.bot("Assistir ao filme", func(): FilmeSet.assistir(self, f), true)])
	if Ui.cel: Ui.pe(aba.get_child(1))
	if est.ver == "efeitos":
		return trilho("fs", lado, Ui.coluna([aba,_pelicula(),Ui.enche(IlhaEfeitos.filme(self,f,_selecionada()))],12),216)
	if est.ver == "trailer": return trilho("fs", lado, Ui.coluna([aba, SalaTrailer.monta(self, f)], 12), 236)
	if _pode() and est.ver == "corte":
		var auto: bool = f.corte.get("cobertura_auto", true)
		var opcao := Ui.bot("Cobertura automática" if auto else "Planos originais", func():
			f.corte.cobertura_auto = not auto
			_guardar())
		opcao.tooltip_text = "Alterne entre os planos escolhidos e uma montagem com reações e detalhes da mesma tomada. Cortes com duas tomadas ficam como você montou."
		aba.add_child(opcao)
		aba.move_child(opcao, aba.get_child_count() - 2)
		if Ui.cel: Ui.pe(opcao)
	var painel := Ui.linha([Ui.enche(_mesa(), 1.0), Ui.enche(_plateia(), 1.15)], 26) if est.ver == "ritmo" else _ilha()
	return trilho("fs", lado, Ui.coluna([aba, _visor(), _pelicula(), Ui.enche(painel)], 10), 216)


func _pode() -> bool:
	return f.fase == "pos"


func _visor() -> Control:
	var no := Producao.nota_corte(m, f)
	var mg := 12.0 - 2.0 * m.nivel("pos")
	var tot := 0
	for c in f.cenas: if c.corte: tot += 1
	var tx := Ui.coluna([Ui.corta(Ui.tit(f.titulo, 36)), Ui.corta(Ui.rot("%s. Montagem de %s." % [Pecas.generos(f), m.pessoa(f.equipe.montagem.id).get("nome", "equipe da casa")], 15, Ui.CINZA))], 0)
	Ui.cresce(tx)
	var nums := [Pecas.numero(_dur(f.corte.dur), "duração", Ui.TINTA, 44), Pecas.numero("%d de %d" % [tot, f.cenas.size()], "cenas-chave", Ui.TINTA, 44), Pecas.numero("%d a %d" % [maxf(1, no - mg), minf(99, no + mg)], "nota do corte", Ui.cor_nota(no), 44)]
	if Ui.cel: return Ui.coluna([tx, Ui.linha(nums, 20)], 6)
	return Ui.linha([tx] + nums, 34)


static func _dur(min_: float) -> String:
	return "%dh%02d" % [int(min_) / 60, int(min_) % 60]


## Cada miniatura representa uma cena. A ordem segue a edição em uso.
## A película é escura nos dois modos.
func _pelicula() -> Control:
	return Ui.no_escuro(_tira)


func _tira() -> Control:
	var l := Ui.linha([], 3)
	for i in Negativo.ordem(f, true):
		var c: Dictionary = f.cenas[i]
		var q := TextureRect.new()
		q.texture = Quadro.textura(m, f, i, 320)
		q.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		q.custom_minimum_size = Vector2(68, 62)
		var col := Ui.coluna([q, Ui.linha([Ui.corta(Ui.fixa(Ui.rot(c.nome, 13, Ui.TINTA, true))), Ui.fixa(Ui.rot(str(int(c.nota)), 15, Ui.TINTA, true), Ui.cor_nota(c.nota))], 4)], 3)
		var p := Ui.clicavel(col, func(): muda("fotograma", i), i == _selecionada(), 4, Color("0c0e13"))
		Ui.cresce(p, Negativo.duracao(c) / 16.0)
		p.tooltip_text = "%s · %.1f s\n%s" % [c.nome, Negativo.duracao(c), c.texto]
		if not c.corte: p.modulate = Color(1, 1, 1, 0.38)
		l.add_child(p)
	var fundo := PanelContainer.new()
	fundo.add_theme_stylebox_override("panel", Ui.caixa(Color("0c0e13"), 0, 0))
	fundo.add_child(l)
	return Ui.coluna([_furos(), fundo, _furos()], 0)


func _furos() -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(10, 14)
	c.draw.connect(func():
		c.draw_rect(Rect2(Vector2.ZERO, c.size), Color("0c0e13"))
		var x := 8.0
		while x < c.size.x - 10:
			c.draw_style_box(Ui.caixa(Ui.BOTAO, 2), Rect2(x, 3, 12, 8))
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
		c.draw_style_box(Ui.caixa(Ui.CAMPO, 5), Rect2(Vector2.ZERO, c.size))
		var luz := PackedVector2Array([Vector2(W * 0.28, 0), Vector2(W * 0.72, 0), Vector2(W, 190), Vector2(0, 190)])
		c.draw_polygon(luz, PackedColorArray([Color(0.75, 0.82, 1, 0.16), Color(0.75, 0.82, 1, 0.16), Color(0.75, 0.82, 1, 0.0), Color(0.75, 0.82, 1, 0.0)]))
		for g in gente:
			var y: float = 26.0 + g[0] * 27.0
			var larg: float = W * (0.62 + g[0] * 0.066)
			var x: float = (W - larg) * 0.5 + larg * (g[1] + 0.5) / g[2]
			var e: float = 0.72 + g[0] * 0.09
			c.draw_style_box(Ui.caixa(Color("4a1622").lerp(Color("7a2334"), g[0] / 6.0), 4), Rect2(x - 11 * e, y + 1, 22 * e, 21 * e))
			var cor: Color = Ui.APAGADO if g[3] < 0 else Ui.cor_nota(g[3])
			c.draw_circle(Vector2(x, y + 1), 7.2 * e, cor, true, -1, true)
			c.draw_circle(Vector2(x, y + 16 * e), 9.5 * e, cor.darkened(0.35), true, -1, true)
			c.draw_style_box(Ui.caixa(Color("5b1a29").lerp(Color("8c2a3d"), g[0] / 6.0), 4), Rect2(x - 11 * e, y + 13 * e, 22 * e, 13 * e)))
	return c


func _selecionada() -> int:
	return clampi(int(est.get("fotograma", 0)), 0, f.cenas.size() - 1)


func _guardar() -> void:
	f.corte.seu = true
	m.salvar()
	refaz()


func _ilha() -> Control:
	var k := _selecionada()
	var c: Dictionary = f.cenas[k]
	var cont := Negativo.continuidade(f)
	var janela := Ui.coluna([Ui.corta(Ui.tit(c.nome, 26)), Ui.enche(FilmeSet.visor(self, f, k, 610)), Ui.rot(c.texto, 14, Ui.TINTA, false, true)], 7)
	if c.corte:
		var dados: Dictionary = cont.cenas[k]
		janela.add_child(Ui.rot("Minuto %d · relação %+d" % [dados.min, dados.relacao], 15, Ui.CINZA))
		if c.has("entrega"):
			var nomes: Array = c.get("sabe", []).map(func(i): return Nomes.chama(f.papeis[i]))
			janela.add_child(Ui.rot("%s · %s" % [", ".join(nomes), c.entrega], 14, Ui.CINZA, false, true))
		janela.add_child(Ui.bot("Assistir a partir daqui", func(): FilmeSet.assistir(self, f, "", k)))
	else: janela.add_child(Ui.rot("Fora do corte", 14, Ui.MEDIO))
	var ed := Ui.coluna([], 7)
	ed.add_child(Ui.rot("Mesa de corte · %.1f s" % Negativo.duracao(c), 16, Ui.TINTA, true))
	if _pode():
		var tira := Ui.bot("Retirar cena" if c.corte else "Incluir cena", func():
			c.corte = not c.corte
			_guardar())
		tira.disabled = c.corte and Negativo.ordem(f).size() <= 1
		var mover := func(n: int):
			if Negativo.mover(f, k, n): _guardar()
		ed.add_child(Ui.linha([Ui.bot_ic("voltar", mover.bind(-1), "Mover antes"), Ui.bot_ic("avante", mover.bind(1), "Mover depois"), tira], 6))
		for ponta in ["entrada", "saida"]:
			var pontos := [0, 1, 2, 3, 4]
			var escolha := Ui.opcoes(pontos.map(func(x): return "%d s" % x if x else "Sem corte"), int(c.get(ponta, 0)), func(i):
				c[ponta] = pontos[i]
				_guardar())
			ed.add_child(Ui.linha([Ui.larg(Ui.rot("Aparar início" if ponta == "entrada" else "Aparar fim", 14, Ui.CINZA), 94), Ui.cresce(escolha)]))
		ed.add_child(Ui.opcoes(Negativo.SOM.values(), Negativo.SOM.keys().find(c.get("som", "seco")), func(i):
			c.som = Negativo.SOM.keys()[i]
			_guardar()))
		if c.get("funcao", "") == "reacao" and Negativo.tomada(c).get("direcao", {}).get("plano", "") in ["detalhe", "cobertura"]:
			ed.add_child(Ui.bot("Revelar cedo" if c.get("guardar", false) else "Guardar para o clímax", func():
				c.guardar = not c.get("guardar", false)
				_guardar()))
	else: ed.add_child(Ui.rot("Cópia fechada", 14, Ui.CINZA))
	ed.add_child(FilmeCenas.tomadas(self, f, k, _pode()))
	var notas := Ui.coluna([], 8)
	notas.add_child(Ui.rot("Continuidade", 16, Ui.TINTA, true))
	for aviso in cont.avisos:
		notas.add_child(Ui.clicavel(Ui.rot("%d min · %s" % [aviso.min, aviso.texto], 14, Ui.MEDIO, false, true), func(): muda("fotograma", aviso.cena), false, 5, Ui.PAINEL))
	if not cont.avisos: notas.add_child(Ui.rot("As pistas têm explicação neste corte.", 14, Ui.BOM, false, true))
	var op := Negativo.conserto(f)
	if op:
		notas.add_child(Ui.rot(op.txt, 14, Ui.CINZA, false, true))
		var custo: float = op.custo * (1.0 - float(f.socio.parte))
		var b := Ui.bot("Corrigir por %s" % m.dinheiro(custo), func():
			if Negativo.reparar(m, f): _guardar())
		b.disabled = custo > m.estudio.caixa
		notas.add_child(b)
	notas.add_child(Ui.separador())
	_vozes(notas)
	return Ui.linha([Ui.enche(janela, 1.35), Ui.enche(rola("edicao", ed), 1.05), Ui.enche(rola("continuidade", notas))], 16)


func _vozes(notas: Control) -> void:
	notas.add_child(Ui.rot("Versões", 16, Ui.TINTA, true))
	for nome in Negativo.EDICOES:
		var salva: Dictionary = f.get("versoes", {}).get(nome, {})
		var titulo: String = Negativo.EDICOES[nome]
		notas.add_child(Ui.rot(titulo + (" · %s · %d alertas" % [_dur(salva.corte.dur), salva.avisos] if salva else ""), 14, Ui.CINZA, false, true))
		var l := Ui.fluxo([], 4)
		if _pode():
			l.add_child(Ui.bot("Atualizar" if salva else "Guardar", func():
				if Negativo.guardar(f, nome): _guardar()))
			if salva:
				l.add_child(Ui.bot("Usar", func():
					if Negativo.restaurar(f, nome): _guardar()))
		if salva: l.add_child(Ui.bot_ic("play", func(): FilmeSet.assistir(self, f, nome), "Assistir " + titulo.to_lower()))
		notas.add_child(l)
	notas.add_child(Ui.rot("Vai para a estreia o corte em uso quando a pós terminar. As duas versões ficam guardadas.", 13, Ui.CINZA, false, true))
	notas.add_child(Ui.bot("Ver sessão-teste", func(): muda("ver", "ritmo")))
