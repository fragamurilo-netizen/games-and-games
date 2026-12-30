extends Tela
## Sala da presidência: metas do conselho, contas, setores e a história do estúdio.

func topo() -> Control:
	return abas("aba", [["mesa", "Mesa"], ["contas", "Contas"], ["setores", "Setores"], ["historia", "História"], ["trofeus", "Conquistas"]], "mesa")


func monta() -> Control:
	match est.get("aba", "mesa"):
		"contas": return _contas()
		"setores": return _setores()
		"historia": return _historia()
		"trofeus": return _conquistas()
	return _mesa()


# ---------------------------------------------------------------- mesa

func _mesa() -> Control:
	var a := m.resumo_ano(m.ano())
	return MesaPresidencia.nova(jogo, _avisos(), m.metas.map(func(t): return [t.txt] + _andamento(t, a)))


func _andamento(t: Dictionary, a: Dictionary) -> Array:
	match t.tipo:
		"filmes": return [float(a.filmes) / t.alvo, "%d até agora" % a.filmes]
		"critica": return [clampf(a.critica / t.alvo, 0, 1) if a.filmes else 0.0, "média %d até agora" % int(a.critica) if a.filmes else "nenhuma estreia ainda"]
		"bilheteria": return [clampf(a.bilheteria / t.alvo, 0, 1), "%s até agora" % m.dinheiro(a.bilheteria)]
		"premio": return [1.0 if a.premios >= 1 else 0.0, "%d até agora" % a.premios]
		"lucro": return [1.0 if a.faturou > a.gastou else clampf(a.faturou / maxf(0.001, a.gastou), 0, 0.98), "saldo de %s" % m.dinheiro(a.faturou - a.gastou)]
	return [0.0, ""]


func _avisos() -> Array:
	var v := []
	for f in m.meus():
		var falta := m.motivo_sem_sinal(f) if f.fase == "desenvolvimento" else ""
		if f.fase == "desenvolvimento": v.append(["claquete", "%s: %s" % [f.titulo, falta if falta else "tudo pronto, falta o sinal verde."], jogo.abrir_filme.bind(f.id), Ui.BOM if falta == "" else Ui.MEDIO])
		elif f.fase == "pos" and not f.corte.get("seu", false): v.append(["tesoura", "%s está na montagem. O corte ainda é o da equipe." % f.titulo, func(): jogo.filme_sel = f.id; jogo.ir("montagem"), Ui.CINZA])
		elif f.fase == "pronto" and f.data < 0: v.append(["bilhete", "%s está pronto e sem data de estreia." % f.titulo, func(): jogo.filme_sel = f.id; jogo.ir("mercado"), Ui.RUIM])
	for s in m.series.values():
		if s.fase == "projeto" or s.fase == "desenvolvimento": v.append(["tv", "%s precisa de elenco e de um canal." % s.titulo, jogo.abrir_obra.bind(s.id), Ui.MEDIO])
	var novos: Array = m.olheiros.relatorios.filter(func(r): return r.estado == "novo")
	if novos: v.append(["binoculo", "%d relatório%s de olheiro para ler." % [novos.size(), "s" if novos.size() > 1 else ""], func(): jogo.estado("olheiros").aba = "caderno"; jogo.ir("olheiros"), Ui.MEDIO])
	for s in m.olheiros.equipe: if s.missao.is_empty(): v.append(["binoculo", "%s está sem busca marcada." % s.nome, func(): jogo.estado("olheiros").merge({"aba": "buscas", "olheiro": s.id}, true); jogo.ir("olheiros"), Ui.CINZA])
	if m.meus("desenvolvimento").is_empty() and m.meus().filter(func(f): return f.fase in Producao.FASES).size() < 2: v.append(["lapis", "Nenhuma história em desenvolvimento. Há %d roteiros à venda." % m.roteiros.size(), func(): jogo.ir("roteiros"), Ui.MEDIO])
	if m.estudio.caixa < m.custo_fixo() * 10: v.append(["dinheiro", "O caixa cobre só %d semanas de estrutura." % int(maxf(0.0, m.estudio.caixa) / m.custo_fixo()), func(): muda("aba", "contas"), Ui.RUIM])
	return v


# ---------------------------------------------------------------- contas

const TINTA := MesaPresidencia.TINTA
const CINZA := MesaPresidencia.CINZA
const VERDE := MesaPresidencia.VERDE
const VERMELHO := MesaPresidencia.VERMELHO


func _contas() -> Control:
	var livre: float = m.estudio.caixa - m.comprometido()
	var c := Ui.coluna([], 14)
	var cima := Ui.linha([], 8 if Ui.cel else 26)
	for x in [[m.dinheiro(m.estudio.caixa), "em caixa", TINTA if m.estudio.caixa >= 0 else VERMELHO], [m.dinheiro(m.comprometido()), "já prometido às produções", Color("8a5a10")], [m.dinheiro(livre), "livre", VERDE if livre >= 0 else VERMELHO]]:
		cima.add_child(Ui.cresce(Ui.coluna([Ui.fixa(Ui.tit(x[0], 28 if Ui.cel else 48), x[2]), Pecas.maquina(x[1].get_slice(" às", 0) if Ui.cel else x[1], 13 if Ui.cel else 14, CINZA, not Ui.cel)], -4)))
	c.add_child(cima)
	c.add_child(_ponte())
	var fs := m.filmes.values().filter(func(f): return f.gasto > 0.0)
	fs.sort_custom(func(a, b): return m.lucro(a) > m.lucro(b))
	var linhas := Ui.coluna([_linha_conta(null, "Filme", "Gastou", "Recebeu", "Resultado", TINTA)], 0)
	var tg := 0.0
	var tr := 0.0
	for f in fs:
		tg += f.gasto
		tr += f.receita
		var l := m.lucro(f)
		linhas.add_child(Pecas.linha_papel(_linha_conta(f, f.titulo, m.dinheiro(f.gasto), m.dinheiro(f.receita), m.dinheiro(l), VERDE if l >= 0 else (VERMELHO if f.fase == "catalogo" else CINZA)), jogo.abrir_filme.bind(f.id), "Abrir %s" % f.titulo))
	if fs.is_empty(): linhas.add_child(Pecas.maquina("Nenhum filme gastou dinheiro ainda.", 15, CINZA))
	var fio := ColorRect.new()
	fio.color = Color(TINTA, 0.7)
	fio.custom_minimum_size.y = 2
	linhas.add_child(fio)
	linhas.add_child(Ui.margem(_linha_conta(null, "Total", m.dinheiro(tg), m.dinheiro(tr), m.dinheiro(tr - tg), VERDE if tr >= tg else VERMELHO), 4, 4, 4, 2))
	c.add_child(_titulo_papel("Resultado de cada filme"))
	c.add_child(linhas)
	var folha := Pecas.folha(rola("contas", Ui.margem(c, 20 if Ui.cel else 22, 4, 4 if Ui.cel else 16, 10)), 14, Color("f4ead0"))
	folha.draw.connect(func():       # margem vermelha de papel contábil
		for x in [22.0, 26.0]: folha.draw_line(Vector2(x, 2), Vector2(x, folha.size.y - 2), Color(VERMELHO, 0.35), 1.2))
	var fora := PanelContainer.new()
	fora.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	fora.clip_contents = true
	fora.add_child(Pecas.arte("mesa", true))
	fora.add_child(Ui.margem(Ui.linha([Ui.enche(folha, 1.75), Ui.enche(rola("banco", _banco()), 1.0)], 22), 18, 14, 16, 16))
	return fora


static func _titulo_papel(t: String) -> Control:
	return Ui.fixa(Ui.tit(t, 25), TINTA)


func _linha_conta(f: Variant, a: String, b: String, c: String, d: String, cor: Color) -> Control:
	var cab := f == null
	if Ui.cel:
		if a == "Filme": return Ui.espaco(1)
		var t := Ui.cresce(Ui.coluna([Ui.corta(Pecas.maquina_forte(a, 15, TINTA)), Pecas.maquina("%s gastos, %s recebidos" % [b, c], 12, CINZA)], 0))
		var r := Pecas.maquina_forte(d, 15, cor)
		r.size_flags_vertical = SIZE_SHRINK_CENTER
		var li := Ui.linha(([Poster.novo(m, f, 26)] if f else []) + [t, r], 9)
		li.set_meta("cel_fixo", true)
		return li
	var l := Ui.linha([], 10)
	if f: l.add_child(Poster.novo(m, f, 22))
	elif a == "Filme" or a == "Total": l.add_child(Ui.larg(Control.new(), 22 if a == "Filme" else 0))
	var nome := Pecas.maquina_forte(a, 15, TINTA) if not cab or a == "Total" else Pecas.maquina(a, 14, CINZA, false)
	nome.size_flags_vertical = SIZE_SHRINK_CENTER
	l.add_child(Ui.cresce(Ui.corta(nome)))
	for x in [[b, 118, TINTA], [c, 118, TINTA], [d, 124, cor]]:
		var t := Pecas.maquina(x[0], 14, CINZA, false) if a == "Filme" else (Pecas.maquina_forte(x[0], 15, x[2]) if x[1] == 124 else Pecas.maquina(x[0], 15, x[2], false))
		t.size_flags_vertical = SIZE_SHRINK_CENTER
		l.add_child(Ui.larg(Ui.ao_lado(t), x[1]))
	return l


## O caminho do dinheiro nas próximas 26 semanas: cada degrau é uma entrada ou uma saída, desenhado a caneta.
func _ponte() -> Control:
	var rec := 0.0
	for r in m.recebiveis: rec += r.valor * minf(1.0, 26.0 / maxf(1.0, float(r.semanas))) if r.has("semanas") else r.valor
	var passos := [["Hoje", m.estudio.caixa, true], ["Filmes já vendidos", rec, false], ["Estrutura", -m.custo_fixo() * 26.0, false], ["Produções", -m.comprometido(), false], ["Juros", -m.juros() * 26.0, false]]
	var fim := 0.0
	for x in passos: fim += float(x[1])
	passos.append(["Daqui a 26 semanas", fim, true])
	var c := Control.new()
	c.custom_minimum_size = Vector2(300, 178)
	c.mouse_filter = MOUSE_FILTER_IGNORE
	c.draw.connect(func():
		var f: Font = load("res://assets/fontes/CourierPrime.ttf")
		var forte: Font = load("res://assets/fontes/CourierPrimeBold.ttf")
		var alto := 0.0001
		var baixo := 0.0
		var ac := 0.0
		for x in passos:
			ac = float(x[1]) if x[2] else ac + float(x[1])
			alto = maxf(alto, ac)
			baixo = minf(baixo, ac)
		var r := Rect2(0, 22, c.size.x, c.size.y - 64)
		var y := func(v: float) -> float: return r.end.y - r.size.y * (v - baixo) / (alto - baixo)
		var w := r.size.x / passos.size()
		ac = 0.0
		var zero: float = y.call(0.0)
		c.draw_line(Vector2(0, zero), Vector2(r.size.x, zero), Color(TINTA, 0.7), 1.4)
		for i in passos.size():
			var x: Array = passos[i]
			var antes := 0.0 if x[2] else ac
			ac = float(x[1]) if x[2] else ac + float(x[1])
			var a: float = y.call(maxf(antes, ac))
			var b: float = maxf(a + 2.0, y.call(minf(antes, ac)))
			var cor: Color = MesaPresidencia.CANETA if x[2] and ac >= 0.0 else (VERDE if float(x[1]) >= 0.0 else VERMELHO)
			var q := Rect2(i * w + w * 0.18, a, w * 0.64, b - a)
			c.draw_rect(q, Color(cor, 0.16))
			var k := 0.0
			while k < q.size.x:           # hachura de caneta
				c.draw_line(Vector2(q.position.x + k, q.end.y), Vector2(q.position.x + k, q.position.y), Color(cor, 0.35), 1.1, true)
				k += 5.0
			c.draw_rect(q, cor, false, 1.8)
			if i < passos.size() - 1:
				var ny: float = y.call(ac)
				for t in int(w * 0.36 / 6.0): c.draw_line(Vector2(q.end.x + t * 6.0, ny), Vector2(q.end.x + t * 6.0 + 3.0, ny), Color(TINTA, 0.5), 1.0)
			if Ui.cel:     # em pé não cabe a cifra inteira em cima de cada degrau: milhões sem a moeda
				var mi := float(x[1])
				var curto := (("%.1f" % mi) if absf(mi) >= 0.95 else "%.2f" % mi).replace(".", ",").replace("-", "−")
				c.draw_string(forte, Vector2(i * w - 6, a - 6), Fala.t(curto), HORIZONTAL_ALIGNMENT_CENTER, w + 12, 13, cor)
				c.draw_multiline_string(f, Vector2(i * w, r.end.y + 15), Fala.t(["Hoje", "Vendas", "Casa", "Filmes", "Juros", "Em 26 sem."][i]), HORIZONTAL_ALIGNMENT_CENTER, w, 12, 2, TINTA)
				continue
			var txt: String = ("" if x[2] or float(x[1]) <= 0.0 else "+") + m.dinheiro(x[1])
			c.draw_string(forte, Vector2(i * w - 6, a - 6), Fala.t(txt), HORIZONTAL_ALIGNMENT_CENTER, w + 12, 14, cor)
			c.draw_multiline_string(f, Vector2(i * w + 2, r.end.y + 16), Fala.t(x[0]), HORIZONTAL_ALIGNMENT_CENTER, w - 4, 13, 2, TINTA))
	return Ui.coluna([_titulo_papel("Próximas 26 semanas, em milhões" if Ui.cel else "Próximas 26 semanas, sem contar estreias novas"), c], 2)


func _banco() -> Control:
	var c := Ui.coluna([], 14)
	var P := Pecas
	var lim := m.limite_credito()
	var folha := Ui.coluna([Gravura.nova("banco", 104, 3), P.maquina_forte("BANCO", 20), P.maquina("Dívida de %s, a 9%% ao ano. Juros de %s por semana." % [m.dinheiro(m.estudio.divida), m.dinheiro(m.juros())] if m.estudio.divida > 0 else "Nenhuma dívida em aberto.", 15), P.maquina("Limite disponível: %s." % m.dinheiro(lim), 15)], 10)
	var val := P.maquina_forte("", 17)
	var v0: float = est.get("quer", snappedf(lim * 0.3, 0.001))
	est.quer = minf(v0, lim)
	val.text = m.dinheiro(est.quer)
	folha.add_child(Ui.linha([Ui.cresce(P.maquina("Pegar emprestado", 14, P.CINZA_PAPEL)), val]))
	folha.add_child(Ui.desliza(est.quer, 0, maxf(0.001, lim), maxf(0.0001, lim / 100.0), func(x): est.quer = x; val.text = m.dinheiro(x)))
	folha.add_child(P.bot_papel("Assinar", func():
		if est.quer <= 0.0: return
		m.emprestar(est.quer)
		m.salvar()
		jogo.avisar("O banco depositou %s." % m.dinheiro(est.quer))
		est.erase("quer")
		jogo.atualizar()))
	if m.estudio.divida > 0:
		for q in [0.25, 1.0]:
			var v: float = minf(m.estudio.divida * q, maxf(0.0, m.estudio.caixa))
			if v > 0.0: folha.add_child(P.bot_papel("Pagar %s" % m.dinheiro(v), func(): m.quitar(v); m.salvar(); jogo.atualizar()))
	c.add_child(Ui.margem(P.folha(folha, 20), 2, 4, 8, 10))
	var r := Ui.coluna([], 4)
	r.add_child(P.maquina_forte("A RECEBER", 18))
	for x in m.recebiveis.slice(0, 12): r.add_child(Ui.linha([Ui.cresce(Ui.corta(P.maquina(m.obra(x.filme).get("titulo", "Contrato"), 14, TINTA, false))), P.maquina_forte("%s em %d sem." % [m.dinheiro(x.valor), int(x.get("semanas", 1))], 14, VERDE)]))
	if m.recebiveis.is_empty(): r.add_child(P.maquina("Nada a receber por enquanto.", 14, CINZA))
	c.add_child(Ui.margem(P.folha(r, 18, Color("e9eef0")), 2, 4, 8, 10))
	return c


# ---------------------------------------------------------------- setores

## O prédio em corte: cada setor é uma sala, e o nível acende as luzes dela.
const SALAS := [Rect2(0.0512, 0.1442, 0.2889, 0.3802), Rect2(0.3556, 0.1442, 0.2889, 0.3802), Rect2(0.6599, 0.1442, 0.2889, 0.3802), Rect2(0.0512, 0.5523, 0.2889, 0.3802), Rect2(0.3556, 0.5523, 0.2889, 0.3802), Rect2(0.6599, 0.5523, 0.2889, 0.3802)]
const SALA_DE := {"roteiro": ["roteiros", 0.2, 0.2, 0.62], "elenco": ["elenco", 0.0, 0.1, 0.78], "producao": ["filmes", 0.2, 0.12, 0.7], "pos": ["montagem", 0.05, 0.12, 0.76], "marketing": ["mercado", 0.14, 0.0, 0.72], "arte": ["atelie", 0.28, 0.14, 0.7]}


## Celular: cada sala do prédio vira um andar, com a pintura, as luzes do nível e a obra que o leva adiante.
func _setores_cel() -> Control:
	var c := Ui.coluna([Ui.rot("A estrutura custa %s por semana. Cada nível aumenta essa conta." % m.dinheiro(m.custo_fixo()), 14, Ui.CINZA, false, true)], 12)
	for k in Banco.mercado.departamentos:
		var d: Dictionary = Banco.mercado.departamentos[k]
		var n := m.nivel(k)
		var custo := m.custo_melhoria(k)
		var sala := Control.new()
		sala.custom_minimum_size.y = 128
		sala.clip_contents = true
		sala.mouse_filter = MOUSE_FILTER_IGNORE
		sala.add_child(_sala(k, Rect2(0, 0, 1, 1)))
		var luzes := _lustres(n, Rect2(0, 0, 1, 1))
		luzes.anchor_bottom = 0.45
		sala.add_child(luzes)
		var b := Ui.bot("Ampliar por %s" % m.dinheiro(custo) if n < 5 else "No topo", func():
			if m.melhorar(k):
				m.salvar()
				Cel.treme()
				jogo.avisar("%s chegou ao nível %d." % [d.nome, m.nivel(k)])
				jogo.atualizar())
		b.disabled = n >= 5 or custo > m.estudio.caixa
		var tx := Ui.coluna([Ui.linha([Ui.cresce(Ui.tit(d.nome, 27)), Ui.rot("nível %d de 5" % n, 14, Ui.legivel(Ui.AMARELO), true)], 8), Ui.rot(d.efeito, 14, Ui.CINZA, false, true), b], 6)
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		var p := Ui.painel(Ui.coluna([sala, Ui.margem(tx, 13, 8, 13, 12)], 0), 0)
		p.clip_contents = true
		c.add_child(p)
	return c


func _setores() -> Control:
	if Ui.cel: return _setores_cel()
	var predio := Control.new()
	predio.custom_minimum_size = Vector2(1000, 600)
	predio.mouse_filter = MOUSE_FILTER_IGNORE
	var ks: Array = Banco.mercado.departamentos.keys()
	for i in mini(6, ks.size()): predio.add_child(_sala(ks[i], SALAS[i]))
	predio.add_child(Pecas.arte("predio"))
	for i in mini(6, ks.size()):
		predio.add_child(_lustres(m.nivel(ks[i]), SALAS[i]))
		predio.add_child(_placa_sala(ks[i], SALAS[i]))
	var conta := Ui.sombreia(Ui.fixa(Ui.rot("A estrutura custa %s por semana. Cada nível aumenta essa conta." % m.dinheiro(m.custo_fixo()), 15), Color("fff0d8")))
	predio.add_child(conta)
	conta.set_anchors_and_offsets_preset(PRESET_CENTER_BOTTOM, PRESET_MODE_MINSIZE, 2)
	conta.grow_horizontal = GROW_DIRECTION_BOTH
	return Ui.enche(predio)


static func _ancora(c: Control, r: Rect2) -> void:
	c.anchor_left = r.position.x
	c.anchor_top = r.position.y
	c.anchor_right = r.end.x
	c.anchor_bottom = r.end.y


func _sala(k: String, r: Rect2) -> Control:
	var v: Array = SALA_DE.get(k, ["escritorio", 0.0, 0.0, 1.0])
	var at := AtlasTexture.new()
	at.atlas = Telao.pintura(v[0], true)
	at.region = Rect2(1920.0 * v[1], 1080.0 * v[2], 1920.0 * v[3], 1080.0 * v[3])
	var t := TextureRect.new()
	t.texture = at
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	t.mouse_filter = MOUSE_FILTER_IGNORE
	var luz := lerpf(0.42, 1.12, (m.nivel(k) - 1) / 4.0)
	t.modulate = Color(luz, luz * lerpf(0.94, 1.0, luz), luz * lerpf(1.12, 0.98, luz))
	_ancora(t, r)
	return t


## Cinco pendentes no teto da sala: o nível do setor é quantos estão acesos.
func _lustres(n: int, r: Rect2) -> Control:
	var c := Control.new()
	c.mouse_filter = MOUSE_FILTER_PASS
	c.tooltip_text = "Nível %d de 5" % n
	_ancora(c, Rect2(r.position, Vector2(r.size.x, 0.11)))
	c.draw.connect(func():
		for i in 5:
			var x := c.size.x * (0.1 + 0.2 * i)
			var y := 20.0 + 7.0 * (i % 2)
			c.draw_line(Vector2(x, 0), Vector2(x, y), Color("0d0708"), 2.0, true)
			if i < n:
				c.draw_polygon(PackedVector2Array([Vector2(x - 11, y + 13), Vector2(x + 11, y + 13), Vector2(x + 58, c.size.y + 74), Vector2(x - 58, c.size.y + 74)]), PackedColorArray([Color("ffd98a", 0.38), Color("ffd98a", 0.38), Color("ffd98a", 0.0), Color("ffd98a", 0.0)]))
				for q in [[22.0, 0.10], [15.0, 0.18]]: c.draw_circle(Vector2(x, y + 14), q[0], Color("ffdf9a", q[1]), true, -1.0, true)
			c.draw_colored_polygon(PackedVector2Array([Vector2(x - 5, y), Vector2(x + 5, y), Vector2(x + 15, y + 12), Vector2(x - 15, y + 12)]), Color("d9a548") if i < n else Color("4a3a30"))
			c.draw_circle(Vector2(x, y + 14), 6.0, Color("fff6d6") if i < n else Color("2a2020"), true, -1.0, true))
	return c


func _placa_sala(k: String, r: Rect2) -> Control:
	var d: Dictionary = Banco.mercado.departamentos[k]
	var n := m.nivel(k)
	var custo := m.custo_melhoria(k)
	var b := Ui.bot("Ampliar por %s" % m.dinheiro(custo) if n < 5 else "No topo", func():
		if m.melhorar(k):
			m.salvar()
			jogo.avisar("%s chegou ao nível %d." % [d.nome, m.nivel(k)])
			jogo.atualizar())
	b.disabled = n >= 5 or custo > m.estudio.caixa
	if n < 5 and custo > m.estudio.caixa: b.tooltip_text = "O caixa ainda não cobre essa obra."
	b.size_flags_vertical = SIZE_SHRINK_CENTER
	var efeito := Ui.fixa(Ui.rot(d.efeito, 14, Ui.CLARO, false, true), Color("eadfd2"))
	var p := PanelContainer.new()
	var s := Ui.caixa(Color("150b0e", 0.86), 0, 10)
	s.content_margin_left = 16; s.content_margin_right = 14
	s.border_color = Color("c79a4a", 0.8)
	s.border_width_top = 2
	p.add_theme_stylebox_override("panel", s)
	p.add_child(Ui.coluna([Ui.linha([Ui.cresce(Ui.corta(Ui.fixa(Ui.tit(d.nome, 27)))), b], 8), efeito], 3))
	_ancora(p, r)
	p.anchor_top = r.end.y
	p.grow_vertical = GROW_DIRECTION_BEGIN
	return p


# ---------------------------------------------------------------- história

func _historia() -> Control:
	var v := m.anuario.duplicate()
	v.append(m.resumo_ano(m.ano()))
	var c := Ui.coluna([], 18)
	if v.size() > 2:
		var fx := func(x): return str(int(x))
		c.add_child(Ui.linha([Ui.cresce(secao("Bilheteria por ano", Grafico.colunas(v.map(func(a): return a.bilheteria), {"alt": 170, "rotulos": v.map(func(a): return a.ano), "fmt": func(x): return m.dinheiro(x)}))), Ui.cresce(secao("Crítica média", Grafico.linha([{"nome": "Crítica", "v": v.filter(func(a): return a.filmes > 0).map(func(a): return [a.ano, a.critica]), "cor": Grafico.SERIE[3]}], {"alt": 170, "min": 0.0, "max": 100.0, "fmt": func(x): return str(int(x)), "fmt_x": fx})))], 24))
	v.reverse()
	for a in v: c.add_child(_pagina_do_ano(a))
	return rola("hist", Ui.margem(c, 4, 4, 14, 14))


## Um ano do estúdio como página de álbum: os cartazes colados, os números à máquina e o que o mundo foi ver.
func _pagina_do_ano(a: Dictionary) -> Control:
	var fs := m.lancados().filter(func(f): return m.ano0 + int(f.lancado) / 52 == int(a.ano))
	fs.sort_custom(func(x, y): return x.bilheteria > y.bilheteria)
	var res: float = a.faturou - a.gastou
	var num := Ui.coluna([Ui.fixa(Ui.tit(str(int(a.ano)), 74), VERMELHO)], 1)
	for x in [["%d estreia%s" % [a.filmes, "" if int(a.filmes) == 1 else "s"], "crítica %d" % int(a.critica) if a.filmes else "sem crítica", TINTA], ["Bilheteria", m.dinheiro(a.bilheteria), TINTA], ["Ingressos", Mundo.gente_txt(a.ingressos), TINTA], ["Resultado", m.dinheiro(res), VERDE if res >= 0 else VERMELHO], ["Prêmios", str(int(a.premios)), TINTA]]:
		num.add_child(MesaPresidencia.Conta.nova(x[0], x[1], x[2]))
	var colados := Ui.fluxo([], 14)
	for f in fs.slice(0, 12):
		var cx := Ui.coluna([Poster.novo(m, f, 104), Ui.larg(Ui.corta(Pecas.maquina_forte(f.titulo, 13)), 104), Pecas.maquina(m.dinheiro(f.bilheteria), 13, CINZA, false)], 2)
		colados.add_child(Pecas.linha_papel(cx, jogo.abrir_filme.bind(f.id), "%s\nCrítica %d, %s nas bilheterias" % [f.titulo, int(f.critica), m.dinheiro(f.bilheteria)]))
	if fs.is_empty():
		var g := Gravura.nova("cabine", 150, 3)
		g.longe = true
		g.custom_minimum_size.x = 256
		colados.add_child(Ui.linha([g, Ui.larg(Pecas.maquina("Nenhuma estreia da casa ainda. O projetor espera o primeiro rolo do ano.", 16, CINZA), 250)], 18))
	var mundo := Ui.linha([], 10)
	for t in a.topo:
		var o := m.obra(t[0])
		if o.is_empty(): continue
		mundo.add_child(Pecas.linha_papel(Ui.coluna([Poster.novo(m, o, 78), Ui.larg(Ui.corta(Pecas.maquina(t[1], 12, TINTA, false)), 78)], 2), jogo.abrir_obra.bind(t[0]), t[1]))
	var dir := Ui.coluna([Pecas.maquina_forte("MAIS VISTOS NO MUNDO", 13, CINZA), mundo], 5)
	dir.size_flags_horizontal = SIZE_SHRINK_END
	var p := Pecas.folha(Ui.linha([Ui.larg(num, 250), Ui.cresce(colados), dir], 26), 20, Color("efe4c8"))
	p.draw.connect(func():          # fita adesiva nos cantos
		for x in [Vector2(30, 0), Vector2(p.size.x - 34, 0)]:
			p.draw_set_transform(x, 0.05 if x.x < 100 else -0.06)
			p.draw_rect(Rect2(-32, -8, 64, 18), Color("fff6d0", 0.62))
		p.draw_set_transform(Vector2.ZERO))
	return p


# ---------------------------------------------------------------- conquistas

const QUADRO_DE := {"primeiro": "primeiro", "lucro": "caderno", "acerto": "revelar", "publico": "bilheteria", "dez_mi": "multidao", "premio": "premio", "oscar": "estatueta", "palma": "palma", "historia": "acervo", "olheiro": "m_tapete", "franquia": "intervalo", "mundo": "viagem", "serie": "folhetim", "decada": "lider", "seculo": "porta", "antologica": "camera", "arte": "obra"}


## A parede de quadros: o que já aconteceu está em cor, com a medalha pendurada; o resto espera em sépia.
func _conquistas() -> Control:
	var g := Ui.grade(6, [], 18)
	g.add_theme_constant_override("v_separation", 10)
	for k in Mundo.CONQUISTAS:
		var x: Array = Mundo.CONQUISTAS[k]
		var tem: bool = m.conquistas.has(k)
		var gr := Gravura.nova(QUADRO_DE.get(k, "premio"), 100, 0)
		gr.longe = not tem
		var mold := PanelContainer.new()
		var s := Ui.caixa(Color("c8963e") if tem else Color("3a2a22"), 2, 7, Color("f6dc98") if tem else Color("5a463a"))
		s.shadow_color = Color(0, 0, 0, 0.55); s.shadow_size = 8; s.shadow_offset = Vector2(3, 6)
		mold.add_theme_stylebox_override("panel", s)
		mold.add_child(gr)
		if tem:
			var md := TextureRect.new()
			md.texture = Telao.pintura("medalha", true)
			md.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			md.mouse_filter = MOUSE_FILTER_IGNORE
			gr.add_child(md)
			md.set_anchors_and_offsets_preset(PRESET_TOP_RIGHT)
			md.offset_left = -62; md.offset_right = 4; md.offset_top = -12; md.offset_bottom = 78
		var tx := Ui.coluna([Ui.sombreia(Ui.fixa(Ui.tit(x[0], 24), Color("ffe6b0") if tem else Color("cbbcae"))), Ui.sombreia(Ui.fixa(Ui.rot(x[1], 14, Ui.CLARO, false, true), Color("eadfd2") if tem else Color("b5a89c")))], -1)
		if tem: tx.add_child(Ui.fixa(Ui.rot(m.data_txt(m.conquistas[k]), 13, Ui.CLARO), Color("f0c46a")))
		var cx := Ui.cresce(Ui.coluna([mold, tx], 6))
		g.add_child(cx)
	var parede := PanelContainer.new()       # papel de parede escuro, igual no claro e no escuro
	parede.add_theme_stylebox_override("panel", Ui.caixa(Color("24131a", 0.93), 4, 20, Color("6a4a34", 0.8)))
	parede.add_child(Ui.coluna([Ui.fixa(Ui.tit("%d de %d conquistas" % [m.conquistas.size(), Mundo.CONQUISTAS.size()], 27), Color("ffe6b0")), g], 12))
	return rola("conq", parede)
