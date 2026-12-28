class_name SalaTrailer
extends RefCounted
## Sala do trailer dentro da ilha de edição: projetor, promessa, notas, a fita com todos os cortes e a mesa de cada corte.

const TELA := 545.0
const TROCAVEIS := {"quadro": "Imagem", "cartela": "Letreiro", "credito": "Nome", "titulo": "Título", "data": "Data", "estudio": "Marca da casa", "preto": "Silêncio"}


static func monta(t: Tela, f: Dictionary) -> Control:
	var m: Mundo = t.m
	if not Trailer.pode(f): return Tela.vazio("Pouco material", "O trailer precisa de pelo menos quatro cenas filmadas.")
	if f.get("trailer", {}).is_empty() or not f.trailer.has("cortes"): f.trailer = Trailer.montar(m, f, {"revela": 1})
	var tr: Dictionary = f.trailer
	var c := Ui.coluna([Ui.linha([_projetor(t, f, tr), Ui.enche(_direita(t, f, tr))], 22), _fita(t, f, tr), Ui.enche(_mesa(t, f, tr))], 12)
	return Ui.enche(c)


static func livre(tr: Dictionary) -> bool:
	return int(tr.get("solto", -1)) < 0


static func _sel(t: Tela, tr: Dictionary) -> int:
	return clampi(int(t.est.get("corte", 1)), 0, tr.cortes.size() - 1)


static func _mudou(t: Tela, f: Dictionary) -> void:
	Trailer.avaliar(t.m, f, f.trailer)
	t.m.salvar()
	t.refaz()


static func _projetor(t: Tela, f: Dictionary, tr: Dictionary) -> Control:
	var x := TocaTrailer.novo(t.m, f, tr, {"parado": true})
	x.custom_minimum_size = Vector2(TELA, TELA / 16.0 * 9.0 + 40)
	x.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	x.mudou_corte.connect(func(k): t.est.ao_vivo = k)
	var s := 0.0
	for i in _sel(t, tr): s += tr.cortes[i].dur
	x.t = s + minf(0.7, tr.cortes[_sel(t, tr)].dur * 0.5)
	return x


static func _direita(t: Tela, f: Dictionary, tr: Dictionary) -> Control:
	var m: Mundo = t.m
	var c := Ui.coluna([], 10)
	var ver := Ui.bot("Assistir na sala escura", func(): TocaTrailer.abre(t.jogo, f, tr), true)
	var cab := Ui.linha([Ui.cresce(Ui.coluna([Ui.tit(f.titulo, 34), Ui.rot("%d cortes, %d segundos, trilha de %s" % [tr.cortes.size(), roundi(Trailer.duracao(tr.cortes)), Banco.generos[Trailer.genero(f, tr.promessa)].nome.to_lower()], 15, Ui.CINZA)], 0)), Pecas.numero(str(int(tr.nota)), "nota do trailer", Ui.cor_nota(tr.nota), 48)], 18)
	c.add_child(cab)
	var notas := Ui.grade(2, [], 6)
	notas.add_theme_constant_override("h_separation", 26)
	for x in tr.itens:
		var l := Ui.cresce(Ui.coluna([Ui.linha([Ui.cresce(Ui.rot(x[0], 15, Ui.TINTA, true)), Ui.rot(str(int(x[1])), 15, Ui.cor_nota(x[1]), true)]), Ui.barra(x[1], Ui.cor_nota(x[1]), 5), Ui.rot(x[2], 13, Ui.CINZA, false, true)], 2))
		notas.add_child(l)
	c.add_child(notas)
	if livre(tr):
		var op := {"promessa": tr.promessa, "seg": tr.seg, "revela": tr.revela, "semente": tr.semente}
		var refaz := func(novo: Dictionary) -> void:
			f.trailer = Trailer.montar(m, f, op.merged(novo, true))
			t.est.corte = 1
			_mudou(t, f)
		var ps: Array = Banco.trailers.promessas.keys()
		var pr := Ui.opcoes(ps.map(func(k): return Banco.trailers.promessas[k].nome), ps.find(tr.promessa), func(i): refaz.call({"promessa": ps[i]}))
		pr.tooltip_text = Banco.trailers.promessas[tr.promessa].desc
		var ds: Array = Trailer.DURACOES.keys()
		var du := Ui.opcoes(ds.map(func(k): return Trailer.DURACOES[k]), ds.find(int(tr.seg)), func(i): refaz.call({"seg": ds[i]}))
		var re := Ui.opcoes(Trailer.REVELA, int(tr.revela), func(i): refaz.call({"revela": i}))
		c.add_child(Ui.linha([Ui.coluna([Ui.rot("O que ele promete", 13, Ui.CINZA), pr], 2), Ui.coluna([Ui.rot("Duração", 13, Ui.CINZA), du], 2), Ui.coluna([Ui.rot("Quanto conta", 13, Ui.CINZA), re], 2)], 14))
		var solta := Ui.bot("Soltar o trailer", func():
			if Trailer.soltar(m, f): t.jogo.avisar("O trailer de %s está nas salas." % f.titulo if m.ano() < 2006 else "O trailer de %s está no ar." % f.titulo)
			t.jogo.atualizar()
			t.refaz())
		solta.tooltip_text = "Vale para a campanha inteira e não dá para mexer depois."
		c.add_child(Ui.linha([ver, Ui.bot("Montar outra versão", func(): refaz.call({"semente": randi()})), solta], 10))
	else:
		c.add_child(Ui.linha([ver, Pecas.corpo_icone("ok", "No ar desde %s. %s" % [m.data_curta(tr.solto), _vistas(m, tr)], Ui.BOM, 15)], 16))
	return Tela.rola("sala_trailer", c)


static func _vistas(m: Mundo, tr: Dictionary) -> String:
	var n := "%.1f milhões" % tr.vistas if tr.vistas >= 1.95 else "%d mil" % roundi(tr.vistas * 1000.0)
	return "%s %s." % [n, "de visualizações" if m.ano() >= 2006 else "de pessoas viram nas salas"]


## A fita: cada corte tem a largura do tempo que dura.
static func _fita(t: Tela, f: Dictionary, tr: Dictionary) -> Control:
	var l := Ui.linha([], 2)
	var sel := _sel(t, tr)
	for i in tr.cortes.size():
		var c: Dictionary = tr.cortes[i]
		var w: float = clampf(c.dur * 34.0, 44.0 if c.t == "quadro" else 78.0, 190.0)
		var q := Control.new()
		q.custom_minimum_size = Vector2(w, 70)
		q.clip_contents = true
		if c.t == "quadro" and c.cena >= 0:
			var x := TextureRect.new()
			x.texture = Quadro.textura(t.m, f, c.cena, 200, {"plano": c.plano, "foco": c.foco, "semente": c.sem, "adereco": Banco.trailers.adereco.get(f.cenas[c.cena].set, "")})
			x.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			x.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
			x.mouse_filter = Control.MOUSE_FILTER_IGNORE
			q.add_child(x)
			x.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		else:
			var r := Ui.rot({"titulo": f.titulo, "preto": ""}.get(c.t, c.txt), 12, Color("f2ead8") if c.t != "titulo" else Ui.AMARELO, true, true)
			r.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			r.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			r.mouse_filter = Control.MOUSE_FILTER_IGNORE
			q.add_child(r)
			r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		q.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var p := Ui.clicavel(q, func(): t.muda("corte", i), i == sel, 3, Color("0c0e13"))
		p.tooltip_text = "%s, %.1f s" % [TROCAVEIS.get(c.t, c.t), c.dur]
		l.add_child(p)
	var s := ScrollContainer.new()
	s.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	s.custom_minimum_size.y = 88
	s.add_child(l)
	(func():
		if not s.is_inside_tree(): return
		await s.get_tree().process_frame
		if is_instance_valid(s) and sel < l.get_child_count(): s.scroll_horizontal = int(l.get_child(sel).position.x - s.size.x * 0.4)).call_deferred()
	return s


## Tudo o que dá para mudar no corte escolhido.
static func _mesa(t: Tela, f: Dictionary, tr: Dictionary) -> Control:
	var i := _sel(t, tr)
	var v: Array = tr.cortes
	var c: Dictionary = v[i]
	var pode := livre(tr)
	var b: float = 60.0 / float(Trailer.musica(f, tr).bpm)
	var esq := Ui.coluna([], 8)
	esq.add_child(Ui.linha([Ui.tit("Corte %d, %s" % [i + 1, TROCAVEIS.get(c.t, c.t).to_lower()], 24, Ui.destaque.lightened(0.3)), Ui.espaco(), Ui.rot(Trailer.PARTES.get(c.parte, ""), 14, Ui.CINZA)]))
	if not pode:
		esq.add_child(Pecas.corpo_icone("cadeado", "Este trailer já saiu e não muda mais.", Ui.CINZA, 15))
		return esq
	var dur := Ui.rot("%.1f s" % c.dur, 15, Ui.TINTA, true)
	var d := Ui.desliza(c.dur / b, 0.5, 12.0, 0.5, func(x):
		c.dur = x * b
		dur.text = "%.1f s" % c.dur)
	d.drag_ended.connect(func(x): if x: _mudou.call_deferred(t, f))
	var bate := func(d_: int) -> void:
		var j := i + d_
		if j < 0 or j >= v.size(): return
		var x = v[j]
		v[j] = c
		v[i] = x
		t.est.corte = j
		_mudou(t, f)
	var entra := func(novo: Dictionary) -> void:
		v.insert(i + 1, Trailer._corte(novo.t, novo.get("dur", b * 2.0), c.parte, novo))
		t.est.corte = i + 1
		_mudou(t, f)
	esq.add_child(Ui.linha([Ui.rot("Dura", 14, Ui.CINZA), d, dur], 10))
	var tk: Array = Trailer.TRANS.keys()
	esq.add_child(Ui.linha([Ui.rot("Entra por", 14, Ui.CINZA), Ui.cresce(Ui.opcoes(tk.map(func(k): return Trailer.TRANS[k]), tk.find(c.trans), func(k): c.trans = tk[k]; _mudou(t, f)))], 10))
	esq.add_child(Ui.fluxo([Ui.bot_ic("voltar", func(): bate.call(-1), "Trazer para antes"), Ui.bot_ic("avante", func(): bate.call(1), "Levar para depois"),
		Ui.bot("Imagem nova", func(): entra.call({"t": "quadro", "cena": _livre(f, tr), "plano": "medio"})), Ui.bot("Letreiro", func(): entra.call({"t": "cartela", "txt": "Escreva aqui."})), Ui.bot("Silêncio", func(): entra.call({"t": "preto", "dur": b})),
		Ui.bot("Tirar", func():
			if v.size() > 4: v.remove_at(i)
			t.est.corte = maxi(0, i - 1)
			_mudou(t, f))], 6))
	var dir := Ui.coluna([], 8)
	if c.t == "quadro" and c.cena >= 0:
		var cs := Ui.linha([], 4)
		for k in Trailer.cenas_prontas(f, 2):
			var q := TextureRect.new()
			q.texture = Quadro.textura(t.m, f, k, 200)
			q.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			q.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
			q.custom_minimum_size = Vector2(60, 62)
			Ui.cresce(q)
			var p := Ui.clicavel(Ui.coluna([q, Ui.linha([Ui.corta(Ui.rot(f.cenas[k].nome, 13)), Ui.rot(str(int(f.cenas[k].nota)), 13, Ui.cor_nota(f.cenas[k].nota), true)], 3)], 1), func():
				c.cena = k
				c.foco = 0
				_mudou(t, f), k == c.cena, 4, Ui.PAINEL)
			if int(f.cenas[k].slot) >= 6: p.tooltip_text = "Cena do final do filme: mostrar aqui entrega a história"
			cs.add_child(Ui.cresce(p))
		dir.add_child(cs)
		var gente: Array = f.cenas[c.cena].quem
		var planos: Array = Trailer.enquadra(f, c.cena).map(func(k): return [k, Quadro.PLANOS[k]])
		dir.add_child(Ui.linha([_nome("Plano"), Ui.cresce(Ui.escolha(planos, c.plano, func(k): c.plano = k; _mudou(t, f), 13, true))], 10))
		if gente.size() > 1 and c.plano in ["close", "medio", "ombro", "dois"]:
			dir.add_child(Ui.linha([_nome("Em foco"), Ui.escolha(range(gente.size()).map(func(k): return [k, Nomes.chama(f.papeis[gente[k]])]), int(c.foco), func(k): c.foco = k; _mudou(t, f), 14)], 10))
		dir.add_child(Ui.linha([_nome("Câmera"), Ui.cresce(Ui.escolha(Trailer.MOVS.keys().map(func(k): return [k, Trailer.MOVS[k]]), c.mov, func(k): c.mov = k; _mudou(t, f), 13, true))], 10))
	if c.t in ["cartela", "credito", "data"] or (c.t == "quadro" and Trailer.era(int(tr.get("ano", t.m.ano()))) == "classico"):
		dir.add_child(Ui.linha([_nome("Texto"), Ui.cresce(_campo(c.txt, 60, func(x): c.txt = x; _mudou(t, f)))], 10))
		if c.t in ["credito", "data"]: dir.add_child(Ui.linha([_nome("Linha menor"), Ui.cresce(_campo(c.sub, 60, func(x): c.sub = x; _mudou(t, f)))], 10))
	if c.t == "cartela":
		var fr := Ui.fluxo([], 6)
		for g in Banco.trailers.frases[Trailer.genero(f, tr.promessa)]:
			for x in g: fr.add_child(Ui.clicavel(Ui.rot(Trailer._nomes(f, x), 14), func(): c.txt = Trailer._nomes(f, x); _mudou(t, f), false, 6, Ui.PAINEL))
		dir.add_child(Ui.enche(Tela.rola("frases", fr)))
	if c.t == "titulo": dir.add_child(Ui.linha([Ui.rot("O título usa a letra e a cor da capa.", 15, Ui.CINZA), Ui.bot("Mexer na capa", func(): t.jogo.ir("atelie"))], 14))
	return Ui.linha([Ui.larg(esq, 400), Ui.enche(dir)], 26)


static func _nome(x: String) -> Control:
	return Ui.larg(Ui.rot(x, 14, Ui.CINZA), 84)


## Cena que ainda não apareceu na fita.
static func _livre(f: Dictionary, tr: Dictionary) -> int:
	var ks := Trailer.cenas_prontas(f, 1)
	for k in ks: if tr.cortes.all(func(c): return c.cena != k): return k
	return ks[0]


static func _campo(txt: String, maximo: int, acao: Callable) -> LineEdit:
	var x := LineEdit.new()
	x.text = txt
	x.max_length = maximo
	x.text_submitted.connect(acao)
	x.focus_exited.connect(func(): if x.text != txt: acao.call(x.text))
	return x
