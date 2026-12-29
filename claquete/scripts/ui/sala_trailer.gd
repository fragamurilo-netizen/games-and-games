class_name SalaTrailer
extends RefCounted
## Sala do trailer dentro da ilha de edição: projetor, promessa, notas, a fita com todos os cortes e a mesa de cada corte.

const TELA := 455.0
const TROCAVEIS := {"quadro": "Imagem", "cartela": "Letreiro", "credito": "Nome", "titulo": "Título", "data": "Data", "estudio": "Marca da casa", "preto": "Silêncio", "louros": "Louros", "classifica": "Classificação"}


static func monta(t: Tela, f: Dictionary) -> Control:
	var m: Mundo = t.m
	if not Trailer.pode(f): return Tela.vazio("Pouco material", "O trailer precisa de pelo menos quatro cenas filmadas.")
	if f.get("trailer", {}).is_empty() or not f.trailer.has("cortes"): f.trailer = Trailer.montar(m, f, {"revela": 1})
	var tr: Dictionary = f.trailer
	var c := Ui.coluna([Ui.linha([_projetor(t, f, tr), Ui.enche(_direita(t, f, tr))], 16), _fita(t, f, tr), Tela.rola("mesa_trailer", _mesa(t, f, tr))], 10)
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
	var cab := Ui.linha([Ui.cresce(Ui.coluna([Ui.corta(Ui.tit(tr.get("titulo", f.titulo), 30)), Ui.rot("%d cortes, %d segundos, trilha de %s" % [tr.cortes.size(), roundi(Trailer.duracao(tr.cortes)), Banco.generos[Trailer.genero(f, tr.promessa)].nome.to_lower()], 15, Ui.CINZA)], 0)), Pecas.numero(str(int(tr.nota)), "nota do trailer", Ui.cor_nota(tr.nota), 48)], 18)
	c.add_child(cab)
	var notas := Ui.grade(2, [], 6)
	notas.add_theme_constant_override("h_separation", 26)
	for x in tr.itens:
		var l := Ui.cresce(Ui.coluna([Ui.linha([Ui.cresce(Ui.rot(x[0], 15, Ui.TINTA, true)), Ui.rot(str(int(x[1])), 15, Ui.cor_nota(x[1]), true)]), Ui.barra(x[1], Ui.cor_nota(x[1]), 5), Ui.rot(x[2], 13, Ui.CINZA, false, true)], 2))
		notas.add_child(l)
	if livre(tr):
		var op := {"promessa": tr.promessa, "seg": tr.seg, "revela": tr.revela, "semente": tr.semente, "peca": tr.get("peca", "principal"),
			"estilo": tr.get("estilo", ""), "alvo": tr.get("alvo", "todos"), "ritmo": tr.get("ritmo", 1.0), "verba": tr.get("verba", 0)}
		var refaz := func(novo: Dictionary) -> void:
			f.trailer = Trailer.montar(m, f, op.merged(novo, true))
			t.est.corte = 1
			_mudou(t, f)
		var ps: Array = Banco.trailers.promessas.keys()
		var pr := Ui.opcoes(ps.map(func(k): return Banco.trailers.promessas[k].nome), ps.find(tr.promessa), func(i): refaz.call({"promessa": ps[i]}))
		pr.tooltip_text = Banco.trailers.promessas[tr.promessa].desc
		var es := Trailer.estilos(m.ano())
		var montagem := Ui.opcoes(es.map(func(k): return Trailer.ESTILOS[k].nome), maxi(0, es.find(op.estilo)), func(i): refaz.call({"estilo": es[i]}))
		montagem.tooltip_text = Trailer.ESTILOS.get(op.estilo, Trailer.ESTILOS.classico).desc
		if op.peca == "spot": montagem.disabled = true
		var tipos := Trailer.disponiveis(f)
		var troca := Ui.opcoes(tipos.map(func(k): return Trailer.PECAS[k]), tipos.find(op.peca), func(i):
			var p: String = tipos[i]
			refaz.call({"peca": p, "seg": {"spot": 15, "teaser": 30}.get(p, 60), "revela": 0 if p in ["spot", "teaser"] else 1}))
		var ds := [15] if op.peca == "spot" else ([30] if op.peca == "teaser" else [60, 90])
		var du := Ui.opcoes(ds.map(func(k): return "%d s" % k), ds.find(int(tr.seg)), func(i): refaz.call({"seg": ds[i]}))
		var re := Ui.opcoes(Trailer.REVELA, int(tr.revela), func(i): refaz.call({"revela": i}))
		var alvos: Array = ["todos"] + Banco.mercado.segmentos.keys()
		var alvo := Ui.opcoes(alvos.map(func(k): return "Todos" if k == "todos" else Banco.mercado.segmentos[k].nome), alvos.find(op.alvo), func(i):
			tr.alvo = alvos[i]
			_mudou(t, f))
		var ritmos := [0.8, 1.0, 1.2]
		var ritmo := Ui.opcoes(["Calmo", "Natural", "Rápido"], ritmos.find(op.ritmo), func(i): refaz.call({"ritmo": ritmos[i]}))
		var valores := [0.0, 0.002, 0.008, 0.02]
		var verba := Ui.opcoes(valores.map(func(x): return m.dinheiro(x * f.orcamento * (1.0 - f.socio.parte))), maxi(0, valores.find(float(op.verba) / maxf(f.orcamento, 0.00001))), func(i):
			tr.verba = valores[i] * f.orcamento
			_mudou(t, f))
		var grid := Ui.grade(4, [], 6)
		for item in [["Peça", troca], ["Tempo", du], ["Montagem", montagem], ["Promessa", pr], ["Revelações", re], ["Público", alvo], ["Ritmo", ritmo], ["Verba extra", verba]]:
			item[1].clip_text = true
			item[1].fit_to_longest_item = false
			grid.add_child(Ui.cresce(Ui.coluna([Ui.rot(item[0], 13, Ui.CINZA), item[1]], 2)))
		c.add_child(grid)
		var solta := Ui.bot("Divulgar", func():
			if Trailer.soltar(m, f):
				m.salvar()
				t.jogo.avisar("A peça de %s está nas salas." % f.titulo if m.ano() < 2006 else "A peça de %s está no ar." % f.titulo)
			else: t.jogo.avisar("Revise a verba e as revelações. Remonte as cenas retiradas do corte.")
			t.jogo.atualizar())
		solta.tooltip_text = "O dinheiro é debitado agora e a versão divulgada fica congelada."
		c.add_child(Ui.fluxo([ver, Ui.bot("Reordenar", func(): refaz.call({"semente": hash([tr.semente, tr.seg, tr.promessa]), "estilo": tr.get("estilo", "")})), solta], 6))
	else:
		c.add_child(Ui.linha([ver, Pecas.corpo_icone("ok", "No ar desde %s. %s" % [m.data_curta(tr.solto), _vistas(m, tr)], Ui.BOM, 15)], 16))
		if tr.has("incremento"):
			c.add_child(Ui.rot("Alcance novo de %s · saturação %d%% · conversão estimada de %.1f%%" % [Mundo.gente_txt(tr.incremento), int(tr.saturacao * 100), tr.conversao * 100], 14, Ui.CINZA, false, true))
		var outros := Ui.fluxo([], 6)
		for k in Trailer.disponiveis(f):
			outros.add_child(Ui.bot("Criar " + Trailer.PECAS[k].to_lower(), func():
				f.trailer = Trailer.montar(m, f, {"peca": k, "seg": {"spot": 15, "teaser": 30}.get(k, 60)})
				t.est.corte = 1
				_mudou(t, f)))
		c.add_child(outros)
	c.add_child(notas)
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
			if tr.get("imagens", {}).has(c.get("fonte", "")):
				var dados := Quadro.enquadrar(tr.imagens[c.fonte], c)
				x.texture = Fabrica.textura(Quadro.chave(dados, 176), func(): return Quadro.desenha(dados, 176))
			else: x.texture = Quadro.textura(t.m, f, c.cena, 176, {"plano": c.plano, "foco": c.foco, "semente": c.sem})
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
		Ui.bot("Imagem nova", func():
			var k := _livre(f, tr)
			if k >= 0: entra.call({"t": "quadro", "cena": k, "plano": "medio"})
			else: t.jogo.avisar("Sem imagem disponível com este limite de revelações.")), Ui.bot("Letreiro", func(): entra.call({"t": "cartela", "txt": "Escreva aqui."})), Ui.bot("Silêncio", func(): entra.call({"t": "preto", "dur": b})),
		Ui.bot("Tirar", func():
			if v.size() > 4: v.remove_at(i)
			t.est.corte = maxi(0, i - 1)
			_mudou(t, f))], 6))
	var dir := Ui.coluna([], 8)
	if c.t == "quadro" and c.cena >= 0:
		dir.add_child(IlhaEfeitos.trailer(t,f,tr,i))
		var cs := Ui.linha([], 4)
		for k in Trailer.cenas_prontas(f, tr.revela):
			var q := TextureRect.new()
			q.texture = Quadro.textura(t.m, f, k, 176)
			q.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			q.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
			q.custom_minimum_size = Vector2(60, 62)
			Ui.cresce(q)
			var p := Ui.clicavel(Ui.coluna([q, Ui.linha([Ui.corta(Ui.rot(f.cenas[k].nome, 13)), Ui.rot(str(int(f.cenas[k].nota)), 13, Ui.cor_nota(f.cenas[k].nota), true)], 3)], 1), func():
				c.cena = k
				c.erase("fx")
				c.foco = 0
				_mudou(t, f), k == c.cena, 4, Ui.PAINEL)
			if int(f.cenas[k].slot) >= 6: p.tooltip_text = "Cena do final do filme: mostrar aqui entrega a história"
			cs.add_child(Ui.cresce(p))
		dir.add_child(cs)
		var gente: Array = f.cenas[c.cena].quem
		var planos: Array = Trailer.enquadra(f, c.cena).map(func(k): return [k, Quadro.PLANOS[k]])
		dir.add_child(Ui.linha([_nome("Plano"), Ui.cresce(Ui.escolha(planos, c.plano, func(k): c.plano = k; _mudou(t, f), 13, true))], 10))
		if gente.size() > 1 and (c.plano in Quadro.DE_FOCO or c.plano in ["dois", "grupo", "carro"]):
			dir.add_child(Ui.linha([_nome("Em foco"), Ui.escolha(range(gente.size()).map(func(k): return [k, Nomes.chama(f.papeis[gente[k]])]), int(c.foco), func(k): c.foco = k; _mudou(t, f), 14)], 10))
		var partes: int = c.get("junto", []).size() + 1
		if Trailer.era(int(tr.get("ano", t.m.ano()))) not in ["mudo", "classico"]:
			dir.add_child(Ui.linha([_nome("Tela"), Ui.escolha([[1, "Inteira"], [2, "Em duas"], [3, "Em três"], [4, "Em quatro"]], partes, func(k):
				var ks := Trailer.cenas_prontas(f, tr.revela)
				c.junto = []
				for j in k - 1:
					var cena: int = ks[(ks.find(c.cena) + j + 1) % ks.size()]
					c.junto.append({"cena": cena, "plano": "close" if f.cenas[cena].quem.size() else "vazio", "foco": 0, "sem": 0, "mov": "aprox"})
				_mudou(t, f), 13)], 10))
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
	return Ui.linha([Ui.larg(esq, 330), Ui.enche(dir)], 26)


static func _nome(x: String) -> Control:
	return Ui.larg(Ui.rot(x, 14, Ui.CINZA), 84)


## Cena que ainda não apareceu na fita.
static func _livre(f: Dictionary, tr: Dictionary) -> int:
	var ks := Trailer.cenas_prontas(f, tr.revela)
	for k in ks: if tr.cortes.all(func(c): return c.cena != k): return k
	return ks[0] if ks else -1


static func _campo(txt: String, maximo: int, acao: Callable) -> LineEdit:
	var x := LineEdit.new()
	x.text = txt
	x.max_length = maximo
	x.text_submitted.connect(acao)
	x.focus_exited.connect(func(): if x.text != txt: acao.call(x.text))
	return x
