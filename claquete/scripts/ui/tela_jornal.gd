extends Tela
## Banca de jornal: a edição da semana no jeito da época, o que o público escreve e a linha do tempo do cinema.

const TINTA := Color("1e1a16")
const APAGADA := Color("6a6256")
const PAPEIS := {"papel": Color("e9e0cb"), "cor": Color("f3efe4"), "portal": Color.WHITE, "site": Color("fbfbfa")}
const RETICULA := "shader_type canvas_item;
uniform vec4 papel : source_color = vec4(0.91, 0.88, 0.8, 1.0);
uniform vec4 tinta : source_color = vec4(0.12, 0.1, 0.09, 1.0);
uniform float passo = 3.2;
void fragment() {
	vec4 t = texture(TEXTURE, UV);
	float l = pow(dot(t.rgb, vec3(0.299, 0.587, 0.114)), 0.8);
	vec2 q = mat2(vec2(0.7071, 0.7071), vec2(-0.7071, 0.7071)) * FRAGCOORD.xy * 3.14159 / passo;
	float d = sin(q.x) * sin(q.y) * 0.5 + 0.5;
	float v = smoothstep(0.28, 0.72, l * 1.1 + (d - 0.5) * 0.62);
	COLOR = vec4(mix(tinta.rgb, papel.rgb, v), t.a);
}"
static var _ret_mat: ShaderMaterial
var modo := "papel"


func topo() -> Control:
	return abas("aba", [["jornal", "Edição da semana"], ["publico", Critica.era(m.ano()).nome], ["tomate", "Tomatômetro"], ["tempo", "Linha do tempo"]], "jornal")


func monta() -> Control:
	match est.get("aba", "jornal"):
		"publico": return _publico()
		"tomate": return Tomatometro.pagina(self)
		"tempo": return _tempo()
	return _edicao()


# ---------------------------------------------------------------- peças de papel

func _txt(t: String, tam: int, cor := TINTA, fonte := "", quebra := true) -> Label:
	var l := Ui.rot(t, tam, cor, false, quebra)
	if fonte == "" and modo in ["portal", "site"]: fonte = "LibreFranklin"
	if fonte == "forte": l.add_theme_font_override("font", Ui.fonte_peso(700))
	elif fonte == "LibreFranklin": l.add_theme_font_override("font", Ui.fonte_peso(430))
	else: l.add_theme_font_override("font", load("res://assets/fontes/%s.ttf" % (fonte if fonte != "" else "PlayfairDisplay")))
	return l


func _fio(cor := TINTA, alt := 1.0) -> ColorRect:
	var c := ColorRect.new()
	c.color = cor
	c.custom_minimum_size.y = alt
	c.mouse_filter = MOUSE_FILTER_IGNORE
	return c


## Foto de jornal: preto e branco em retícula até os anos 60, colorida depois. Rosto só de gente inventada.
func _foto(arte: Array, w: float, h: float) -> Control:
	if arte.is_empty(): return null
	var t: Control
	match arte[0]:
		"cartaz":
			t = Poster.novo(m, arte[1], minf(w, h / 1.5))
			t.size_flags_horizontal = SIZE_SHRINK_CENTER
		"cena":
			t = _imagem(Quadro.textura(m, m.filmes[arte[1]], int(arte[2]), 640), w, minf(h, w * 0.5625))
		"episodio":
			var s: Dictionary = m.series[arte[1]]
			t = _imagem(Series.quadro(m, s, s.temporadas[-1].n, maxi(0, s.temporadas[-1].aud.size() - 1), 512), w, minf(h, w * 0.5625))
		"postal": t = _imagem(Postal.textura(arte[1], 640, m.ano()), w, minf(h, w * 0.667))
		"trofeu":
			t = Trofeu.no(arte[1], h)
			t.size_flags_horizontal = SIZE_SHRINK_CENTER
		"retrato":
			t = Retrato.novo(m, arte[1], minf(w, h * 0.8), h)
			t.size_flags_horizontal = SIZE_SHRINK_CENTER
	if t and modo == "papel" and arte[0] != "retrato":
		if _ret_mat == null:
			_ret_mat = ShaderMaterial.new()
			_ret_mat.shader = Shader.new()
			_ret_mat.shader.code = RETICULA
		t.material = _ret_mat
	return t


func _imagem(tex: Texture2D, w: float, h: float) -> TextureRect:
	var t := TextureRect.new()
	t.texture = tex
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	t.custom_minimum_size = Vector2(w, h)
	t.clip_contents = true
	t.mouse_filter = MOUSE_FILTER_IGNORE
	return t


func _abre(d: Dictionary) -> Callable:
	if d.filme != "": return jogo.abrir_obra.bind(d.filme)
	if d.quem != "": return jogo.abrir_pessoa.bind(d.quem)
	return Callable()


## Pedaço de papel que leva à ficha de quem é notícia.
func _toque(c: Control, d: Dictionary) -> Control:
	var ac := _abre(d)
	if not ac.is_valid(): return c
	c.mouse_filter = MOUSE_FILTER_STOP
	c.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	c.tooltip_text = "Abrir a ficha"
	c.gui_input.connect(func(e): if Ui.tocou(e): ac.call())
	return c


# ---------------------------------------------------------------- a edição

func _edicao() -> Control:
	var ss := Jornal.semanas(m)
	if ss.is_empty(): return vazio("A primeira edição ainda está na gráfica", "Volte na semana que vem.")
	var i := clampi(int(est.get("atras", 0)), 0, ss.size() - 1)
	var ed := Jornal.edicao(m, ss[i])
	var tit := Jornal.titulo(ed.ano)
	modo = tit.modo
	var corpo_: Control = _portal(ed, tit) if modo == "portal" else (_site(ed, tit) if modo == "site" else _papel(ed, tit))
	var folha := PanelContainer.new()
	var sb := Ui.caixa(PAPEIS[modo], 0 if modo in ["papel", "cor"] else 6, 0)
	sb.shadow_color = Color(0, 0, 0, 0.5)
	sb.shadow_size = 12
	folha.add_theme_stylebox_override("panel", sb)
	folha.add_child(Ui.margem(corpo_, 34 if modo in ["papel", "cor"] else 0, 22 if modo in ["papel", "cor"] else 0))
	folha.custom_minimum_size.x = 940
	folha.size_flags_horizontal = SIZE_SHRINK_CENTER
	return Ui.linha([Ui.enche(rola("edicao|%d" % ss[i], Ui.margem(folha, 8, 6))), lateral(_lado(ss, i), 300)], 16)


func _lado(ss: Array, i: int) -> Control:
	var nav := Ui.linha([Ui.bot_ic("voltar", muda.bind("atras", mini(i + 1, ss.size() - 1)), "Edição anterior", 16), Ui.cresce(Ui.ao_lado(Ui.rot(m.data_txt(ss[i]), 15, Ui.TINTA, true), HORIZONTAL_ALIGNMENT_CENTER)), Ui.bot_ic("avante", muda.bind("atras", maxi(0, i - 1)), "Edição seguinte", 16)], 6)
	var c := Ui.coluna([nav], 14)
	c.add_child(_entrevista())
	var l := Ui.coluna([], 2)
	for k in mini(ss.size(), 60):
		var ns := Jornal.da_semana(m, ss[k])
		if ns.is_empty(): continue
		var t := Ui.rot(Jornal._frases(ns[0].txt)[0].trim_suffix("."), 14, Ui.TINTA, k == i, true)
		t.max_lines_visible = 2
		l.add_child(Ui.clicavel(Ui.coluna([Ui.rot(m.data_curta(ss[k]), 12, Ui.CINZA), t], 0), muda.bind("atras", k), k == i, 6))
	c.add_child(Ui.enche(secao("Edições anteriores", Ui.enche(rola("arquivo", l)))))
	return Ui.enche(c)


func _entrevista() -> Control:
	var fs := Jornal.falaveis(m)
	var l := Ui.coluna([Ui.tit("Falar com a imprensa", 24, Ui.destaque.lightened(0.3))], 8)
	if fs.is_empty():
		l.add_child(Ui.rot("Quando houver um filme em produção ou em cartaz, a redação vai querer conversar.", 14, Ui.CINZA, false, true))
		return Ui.painel(l, 14)
	var f: Dictionary = fs[0]
	for x in fs: if x.id == est.get("sobre", ""): f = x
	var esp := Jornal.espera(m, "falou")
	l.add_child(Ui.linha([Poster.novo(m, f, 52), Ui.cresce(Ui.coluna([Ui.opcoes(fs.map(func(x): return x.titulo), fs.find(f), func(k): muda("sobre", fs[k].id)), Ui.medidor("Assunto", clampf(f.hype, 0, 100), 78)], 6))], 10))
	if m.bastidores.has("imprensa"): l.add_child(Ui.medidor("Imprensa", m.bastidores.imprensa, 90))
	if esp > 0: l.add_child(Ui.rot("A redação volta a ligar em %s." % Mundo.semanas_txt(esp), 14, Ui.CINZA, false, true))
	else:
		for k in Banco.jornal.tons:
			var t: Dictionary = Banco.jornal.tons[k]
			var b := Ui.clicavel(Ui.coluna([Ui.rot(t.nome, 15, Ui.TINTA, true), Ui.rot(t.txt, 13, Ui.CINZA, false, true)], 0), func():
				jogo.avisar(Jornal.falar(m, f, k))
				est.atras = 0
				refaz(), false, 8, Ui.PAINEL2)
			l.add_child(b)
	return Ui.painel(l, 14)


# ---------------------------------------------------------------- jornal impresso

func _papel(ed: Dictionary, tit: Dictionary) -> Control:
	var P := modo == "papel"
	var cor_t := TINTA if P else Color("c8232c")
	var c := Ui.coluna([], 10)
	c.add_child(Ui.linha([_txt("Ano %d, nº %s" % [ed.ano - 1918, _mil(ed.numero)], 13, APAGADA, "", false), Ui.espaco(), _txt(tit.lema, 13, APAGADA, "", false), Ui.espaco(), _txt(tit.preco, 13, APAGADA, "", false)]))
	c.add_child(Ui.ao_lado(_txt(tit.nome, 92 if tit.fonte != "Anton" else 104, cor_t, tit.fonte, false), HORIZONTAL_ALIGNMENT_CENTER))
	c.add_child(_fio(TINTA, 3))
	c.add_child(Ui.linha([_txt(Banco.pais(m.estudio.pais), 14, TINTA, "", false), Ui.espaco(), _txt(m.data_txt(ed.s), 14, TINTA, "", false), Ui.espaco(), _txt("Edição semanal", 14, TINTA, "", false)]))
	c.add_child(_fio())
	var ms: Array = ed.materias
	if ms.size(): c.add_child(_manchete(ms[0]))
	c.add_child(_fio())
	var cols := Ui.linha([], 0)
	var grupos := [Ui.coluna([], 14), Ui.coluna([], 14), Ui.coluna([], 14)]
	# cada peça vai para a coluna mais curta até ali, como na mesa de paginação
	var alt := [0.0, 0.0]
	var k := 0
	for d in ms.slice(1, 9):
		var g := 0 if alt[0] <= alt[1] else 1
		grupos[g].add_child(_nota_papel(d, 326.0, k < 4))
		alt[g] += 60.0 + d.titulo.length() * 1.5 + (d.linha.length() + " ".join(d.corpo.slice(0, 3 if k < 4 else 2)).length()) * 0.55 + (90.0 if k < 4 and not d.arte.is_empty() else 0.0)
		k += 1
	for a in Jornal.anuncios(ed.ano, hash(ed.s), 3):
		var g := 0 if alt[0] <= alt[1] else 1
		if k > 2 and alt[g] > 900.0: break
		grupos[g].add_child(_anuncio(a, 326.0))
		alt[g] += 130.0
		k += 1
	grupos[2].add_child(_bilheteria_papel(ed))
	grupos[2].add_child(_gosto(ed))
	grupos[2].add_child(_cinemas(ed))
	for i in 3:
		grupos[i].custom_minimum_size.x = 270
		cols.add_child(Ui.cresce(grupos[i]))
		if i < 2:
			var v := ColorRect.new()
			v.color = Color(TINTA, 0.35)
			v.custom_minimum_size.x = 1
			cols.add_child(Ui.margem(v, 14, 0))
	c.add_child(cols)
	return c


func _manchete(d: Dictionary) -> Control:
	var ft := _foto(d.arte, 600.0, 338.0)
	var tx := Ui.coluna([], 7)
	tx.add_child(_txt(String(d.chapeu).to_upper(), 14, APAGADA if modo == "papel" else Color("c8232c"), "forte"))
	tx.add_child(_txt(d.titulo, 44 if d.titulo.length() < 60 else 35, TINTA, "AbrilFatface" if modo == "papel" else "Anton"))
	if d.linha != "": tx.add_child(_txt(d.linha, 18, APAGADA))
	for p in d.corpo: tx.add_child(_txt(p, 15))
	Ui.cresce(tx)
	if ft == null: return _toque(tx, d)
	var q := Ui.coluna([ft], 4)
	q.custom_minimum_size.x = 600 if d.arte[0] not in ["cartaz", "trofeu", "retrato"] else 260
	return _toque(Ui.linha([q, tx], 24), d)


func _nota_papel(d: Dictionary, w: float, com_foto: bool) -> Control:
	var c := Ui.coluna([], 5)
	c.add_child(_txt(String(d.chapeu).to_upper(), 12, APAGADA if modo == "papel" else Color("c8232c"), "forte"))
	c.add_child(_txt(d.titulo, 23, TINTA, "AbrilFatface" if modo == "papel" else "DMSerifDisplay"))
	var ft: Control = _foto(d.arte, w, 184.0) if com_foto else null
	if ft and d.arte[0] in ["cartaz", "retrato", "trofeu"]:
		var t := Ui.coluna([], 5)
		if d.linha != "": t.add_child(_txt(d.linha, 14, APAGADA))
		for p in d.corpo.slice(0, 3): t.add_child(_txt(p, 14))
		ft.size_flags_horizontal = SIZE_SHRINK_BEGIN
		c.add_child(Ui.linha([ft, Ui.cresce(t)], 12))
	else:
		if ft: c.add_child(ft)
		if d.linha != "": c.add_child(_txt(d.linha, 15, APAGADA))
		for p in d.corpo.slice(0, 3 if com_foto else 2): c.add_child(_txt(p, 14))
	c.add_child(_fio(Color(TINTA, 0.35)))
	return _toque(c, d)


func _bilheteria_papel(ed: Dictionary) -> Control:
	var c := Ui.coluna([_txt("As mais vistas da semana", 23, TINTA, "AbrilFatface"), _fio()], 4)
	for i in ed.parada.size():
		var x: Dictionary = ed.parada[i]
		var meu: bool = x.obra.meu
		var t := Ui.corta(_txt(x.obra.titulo, 15, Color("b0202a") if meu else TINTA, "", false))
		var li := Ui.linha([Ui.larg(_txt(str(i + 1), 17, APAGADA, "AbrilFatface", false), 22), Ui.cresce(t), _txt(m.dinheiro(x.renda), 14, TINTA, "", false)], 6)
		c.add_child(_toque(li, {"filme": x.obra.id, "quem": ""}))
	return c


func _gosto(ed: Dictionary) -> Control:
	var t: Array = ed.termometro
	return Ui.coluna([_fio(Color(TINTA, 0.35)), _txt("O gosto do público", 23, TINTA, "AbrilFatface"),
		_txt("Em alta: %s." % ", ".join(t.slice(0, 3).map(func(x): return Banco.genero(x[0]).to_lower())), 15), _txt("Em baixa: %s." % ", ".join(t.slice(-3).map(func(x): return Banco.genero(x[0]).to_lower())), 15, APAGADA)], 4)


## Tijolinhos de cinema: o que está passando, com sala e horário inventados.
func _cinemas(ed: Dictionary) -> Control:
	var salas := ["Cine Palácio", "Cine Colombo", "Cine Aurora", "Cine Estrela do Sul", "Cine Guarany", "Cine Metrópole"]
	var c := Ui.coluna([_fio(Color(TINTA, 0.35)), _txt("Hoje nas salas", 23, TINTA, "AbrilFatface")], 6)
	var g := Ui.grade(3, [], 8)
	for i in mini(6, ed.parada.size()):
		var o: Dictionary = ed.parada[i].obra
		var ps := Poster.novo(m, o, 98)
		if modo == "papel" and _ret_mat: ps.material = _ret_mat
		var h := absi(hash([o.id, ed.s]))
		g.add_child(_toque(Ui.coluna([ps, _txt(salas[(i + ed.s) % salas.size()], 12, TINTA, "", false), _txt("%dh, %dh e %dh" % [14 + h % 2, 17 + h % 2, 20 + h % 2], 11, APAGADA, "", false)], 1), {"filme": o.id, "quem": ""}))
	c.add_child(g)
	return c


## Reclame de produto inventado, no estilo da época.
func _anuncio(a: Dictionary, w: float) -> Control:
	var P := modo == "papel"
	var fundo := Color(TINTA, 0.0) if P else Color.from_hsv(absi(hash(a.nome)) % 100 / 100.0, 0.55, 0.86)
	var tinta := TINTA if P else Color.WHITE
	var im := TextureRect.new()
	var ic: String = a.ic
	im.texture = Fabrica.textura("anuncio|%s|%s" % [ic, P], func() -> Image:
		var s := Svg.new()
		if P: Motivos.desenha(s, ic, Color("2a241e"), Color("d8ccb0"), Color("15110e"))
		else: Motivos.desenha(s, ic, Color.WHITE, Color("ffd45a"), Color("22303f"))
		return s.imagem(180, 180, Rect2(-0.68, -0.68, 1.36, 1.36)))
	im.custom_minimum_size = Vector2(92, 92)
	im.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	im.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var tx := Ui.coluna([_txt(a.nome, 25, tinta, "Limelight" if m.ano() < 1950 else ("Lobster" if m.ano() < 1995 else "BowlbyOne")), _txt(a.txt, 15, tinta)], 3)
	Ui.cresce(tx)
	tx.size_flags_vertical = SIZE_SHRINK_CENTER
	var p := PanelContainer.new()
	var sb := Ui.caixa(fundo, 0, 12, TINTA if P else Color.TRANSPARENT)
	if P: sb.set_border_width_all(3)
	p.add_theme_stylebox_override("panel", sb)
	p.add_child(Ui.linha([im, tx], 12))
	p.custom_minimum_size.x = w
	return p


static func _mil(n: int) -> String:
	return "%d.%03d" % [n / 1000, n % 1000] if n >= 1000 else str(n)


# ---------------------------------------------------------------- portal dos anos 90 e 2000

func _portal(ed: Dictionary, tit: Dictionary) -> Control:
	var azul := Color("0a3a8a")
	var c := Ui.coluna([], 0)
	var cab := PanelContainer.new()
	cab.add_theme_stylebox_override("panel", Ui.caixa(azul, 0, 14))
	cab.add_child(Ui.linha([_txt(tit.nome, 34, Color.WHITE, tit.fonte, false), Ui.espaco(), Ui.coluna([Ui.ao_lado(_txt(m.data_txt(ed.s), 13, Color.WHITE, "", false)), Ui.ao_lado(_txt("%s visitas hoje" % _mil(4100 + absi(hash(ed.s)) % 90000), 13, Color("ffd45a"), "VT323", false))], 0)]))
	c.add_child(cab)
	var menu_ := PanelContainer.new()
	menu_.add_theme_stylebox_override("panel", Ui.caixa(Color("f2a900"), 0, 5))
	menu_.add_child(Ui.linha(["Capa", "Cinema", "TV", "Bilheteria", "Fóruns", "Sala de bate-papo", "Papel de parede", "Fale conosco"].map(func(t): return _txt(t, 13, Color("16244a"), "LibreFranklin", false)), 22))
	c.add_child(menu_)
	var ms: Array = ed.materias
	var esq := Ui.coluna([], 12)
	if ms.size():
		var d: Dictionary = ms[0]
		var ft := _foto(d.arte, 330.0, 200.0)
		var tx := Ui.coluna([_txt(d.titulo, 25, azul, "forte")], 5)
		if d.linha != "": tx.add_child(_txt(d.linha, 15, APAGADA))
		for p in d.corpo.slice(0, 4): tx.add_child(_txt(p, 14))
		tx.add_child(_txt("Leia mais", 14, Color("c8232c"), "", false))
		esq.add_child(_toque(Ui.linha([ft, Ui.cresce(tx)] if ft else [Ui.cresce(tx)], 14), d))
	var ans := Jornal.anuncios(ed.ano, hash(ed.s), 2)
	if ans.size():
		var an := _anuncio(ans[0], 700.0)
		esq.add_child(an)
	var g := Ui.grade(2, [], 14)
	for d in ms.slice(1, 9):
		var b := Ui.coluna([_barra_portal(d.chapeu)], 6)
		var ft := _foto(d.arte, 74.0, 96.0)
		var tx := Ui.coluna([_txt(d.titulo, 15, azul, "forte"), _txt(d.linha if d.linha != "" else (d.corpo[1] if d.corpo.size() > 1 else d.corpo[0]), 13)], 3)
		b.add_child(Ui.linha([ft, Ui.cresce(tx)] if ft else [Ui.cresce(tx)], 10))
		g.add_child(_toque(Ui.cresce(b), d))
	esq.add_child(g)
	var dir := Ui.coluna([_barra_portal("Top 10 da bilheteria")], 5)
	for i in ed.parada.size():
		var x: Dictionary = ed.parada[i]
		dir.add_child(_toque(Ui.linha([Ui.larg(_txt("%d." % (i + 1), 13, APAGADA, "", false), 22), Ui.cresce(Ui.corta(_txt(x.obra.titulo, 13, Color("c8232c") if x.obra.meu else azul, "", false))), _txt(m.dinheiro(x.renda), 12, TINTA, "", false)], 4), {"filme": x.obra.id, "quem": ""}))
	dir.add_child(_barra_portal("Enquete"))
	dir.add_child(_txt("Qual gênero faz falta nas salas?", 14))
	var tot := 0.0
	for x in ed.termometro.slice(0, 5): tot += x[1]
	for x in ed.termometro.slice(0, 5):
		var br := ColorRect.new()
		br.color = Color("f2a900")
		br.custom_minimum_size = Vector2(150.0 * x[1] / tot * 2.4, 12)
		br.size_flags_vertical = SIZE_SHRINK_CENTER
		dir.add_child(Ui.linha([Ui.larg(_txt(Banco.genero(x[0]), 13, TINTA, "", false), 96), br, _txt("%d%%" % int(round(100 * x[1] / tot)), 12, APAGADA, "", false)], 6))
	dir.add_child(_barra_portal("Vem aí"))
	for o in Rivais.proximos(m, ed.s + 5, 4).filter(func(o): return o.semana_abs > ed.s).slice(0, 5): dir.add_child(_toque(Ui.linha([Poster.novo(m, o, 34), Ui.cresce(Ui.coluna([_txt(o.titulo, 13, azul), _txt(m.data_curta(o.semana_abs), 12, APAGADA, "", false)], 0))], 8), {"filme": o.id, "quem": ""}))
	dir.custom_minimum_size.x = 250
	c.add_child(Ui.margem(Ui.linha([Ui.cresce(esq), dir], 22), 20, 16))
	c.add_child(Ui.margem(Ui.ao_lado(_txt("Melhor visualizado em 800 x 600", 12, APAGADA, "VT323", false), HORIZONTAL_ALIGNMENT_CENTER), 8, 8))
	return c


func _barra_portal(t: String) -> Control:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Ui.caixa(Color("dbe4f3"), 0, 4))
	p.add_child(_txt(t, 13, Color("0a3a8a"), "forte", false))
	return p


# ---------------------------------------------------------------- site de hoje

func _site(ed: Dictionary, tit: Dictionary) -> Control:
	var verm := Color("c4122f")
	var c := Ui.coluna([], 18)
	c.add_child(Ui.linha([_txt(tit.nome, 40, TINTA, tit.fonte, false), Ui.espaco(), Ui.linha(["Cinema", "Séries", "Prêmios", "Festivais", "Bilheteria"].map(func(t): return _txt(t, 15, TINTA, "LibreFranklin", false)), 22), Ui.espaco(), _txt(m.data_txt(ed.s), 13, APAGADA, "LibreFranklin", false)]))
	c.add_child(_fio(verm, 3))
	var ms: Array = ed.materias
	if ms.size():
		var d: Dictionary = ms[0]
		var larga: bool = not d.arte.is_empty() and d.arte[0] in ["cena", "episodio", "postal"]
		var ft := _foto(d.arte, 640.0 if larga else 240.0, 360.0)
		var tx := Ui.coluna([_txt(d.chapeu, 14, verm, "forte"), _txt(d.titulo, 40 if d.titulo.length() < 60 else 32, TINTA, "DMSerifDisplay")], 8)
		if d.linha != "": tx.add_child(_txt(d.linha, 18, APAGADA))
		for p in d.corpo.slice(0, 3 if larga else 5): tx.add_child(_txt(p, 15, TINTA, "LibreFranklin"))
		c.add_child(_toque(Ui.linha([ft, Ui.cresce(tx)] if ft else [Ui.cresce(tx)], 26), d))
	c.add_child(_fio(Color(TINTA, 0.15)))
	var g := Ui.grade(3, [], 22)
	for d in ms.slice(1, 10):
		var larga: bool = not d.arte.is_empty() and d.arte[0] in ["cena", "episodio", "postal"]
		var tx := Ui.coluna([_txt(d.chapeu, 12, verm, "forte"), _txt(d.titulo, 20, TINTA, "DMSerifDisplay"), _txt(d.linha if d.linha != "" else (d.corpo[1] if d.corpo.size() > 1 else d.corpo[0]), 13, APAGADA, "LibreFranklin")], 3)
		tx.get_child(2).max_lines_visible = 4
		var ft := _foto(d.arte, 330.0 if larga else 88.0, 132.0 if not larga else 186.0)
		var it: Control = tx
		if ft: it = Ui.coluna([ft, tx], 8) if larga else Ui.linha([ft, Ui.cresce(tx)], 12)
		it.custom_minimum_size.x = 280
		g.add_child(_toque(Ui.cresce(it), d))
	for a in Jornal.anuncios(ed.ano, hash(ed.s) + 1, (3 - g.get_child_count() % 3) % 3):
		var an := _anuncio(a, 332.0)
		an.size_flags_vertical = SIZE_SHRINK_BEGIN
		g.add_child(an)
	c.add_child(g)
	var par := Ui.coluna([_txt("Bilheteria da semana", 24, TINTA, "DMSerifDisplay")], 6)
	var topo_: float = ed.parada[0].renda if ed.parada else 1.0
	for i in mini(8, ed.parada.size()):
		var x: Dictionary = ed.parada[i]
		var br := ColorRect.new()
		br.color = verm if x.obra.meu else Color("d9d4cc")
		br.custom_minimum_size = Vector2(maxf(3.0, 220.0 * x.renda / topo_), 10)
		br.size_flags_vertical = SIZE_SHRINK_CENTER
		br.size_flags_horizontal = SIZE_SHRINK_BEGIN
		par.add_child(_toque(Ui.linha([Ui.larg(_txt(str(i + 1), 18, APAGADA, "DMSerifDisplay", false), 24), Ui.cresce(Ui.corta(_txt(x.obra.titulo, 15, TINTA, "LibreFranklin", false))), Ui.larg(Ui.linha([br]), 224), Ui.larg(Ui.ao_lado(_txt(m.dinheiro(x.renda), 14, TINTA, "LibreFranklin", false)), 100)], 10), {"filme": x.obra.id, "quem": ""}))
	var alta := Ui.coluna([_txt("O gosto do público", 24, TINTA, "DMSerifDisplay")], 6)
	var tt: Array = ed.termometro
	for x in tt.slice(0, 3) + tt.slice(-3):
		var sobe: bool = x[1] >= 1.0
		alta.add_child(Ui.linha([Ui.cresce(_txt(Banco.genero(x[0]), 15, TINTA, "LibreFranklin", false)), _txt("%+d%%" % int(round((x[1] - 1.0) * 100)), 15, Color("1d7a4a") if sobe else verm, "LibreFranklin", false)]))
	var ans := Jornal.anuncios(ed.ano, hash(ed.s), 1)
	if ans.size(): alta.add_child(_anuncio(ans[0], 320.0))
	alta.custom_minimum_size.x = 290
	c.add_child(_fio(Color(TINTA, 0.15)))
	c.add_child(Ui.linha([Ui.cresce(par), alta], 40))
	return Ui.margem(c, 34, 22)


# ---------------------------------------------------------------- o público

func _publico() -> Control:
	var fs := []
	for p in m.redes: if p.filme != "" and p.filme not in fs: fs.append(p.filme)
	var qual: String = est.get("de", "")
	if qual != "" and qual not in fs: qual = ""
	var ps: Array = m.redes.filter(func(p): return qual == "" or p.filme == qual)
	# à esquerda, os filmes com o humor de cada um
	var lado := Ui.coluna([Ui.clicavel(Ui.linha([Icone.no("comentario", 30, Ui.destaque), Ui.cresce(Ui.coluna([Ui.rot("Tudo", 16, Ui.TINTA, true), Ui.rot("%d mensagens" % m.redes.size(), 13, Ui.CINZA)], 0))], 10), muda.bind("de", ""), qual == "", 8)], 3)
	for id in fs.slice(0, 30):
		var o := m.obra(id)
		if o.is_empty(): continue
		lado.add_child(Ui.clicavel(Ui.linha([Poster.novo(m, o, 38), Ui.cresce(Ui.coluna([Ui.corta(Ui.rot(o.titulo, 15, Ui.TINTA, true)), _humor(m.redes.filter(func(p): return p.filme == id))], 6))], 10), muda.bind("de", id), qual == id, 6))
	var feed := Ui.coluna([], 9)
	for p in ps.slice(0, 50): feed.add_child(TelaRede.post(m, p))
	if ps.is_empty(): feed.add_child(Ui.rot("Ninguém escreveu ainda. O público acorda quando o primeiro filme é anunciado.", 16, Ui.CINZA, false, true))
	var dir := Ui.coluna([], 18)
	dir.add_child(_publicar())
	dir.add_child(secao("Humor do público", _humor(ps, true)))
	dir.add_child(secao("Assuntos do momento", _assuntos()))
	return trilho("filmes", lado, Ui.linha([Ui.enche(rola("feed|" + qual, feed)), lateral(rola("rede", dir), 380)], 20), 290)


## Barra dividida: gostou, tanto faz, não gostou.
func _humor(ps: Array, legenda := false) -> Control:
	var n := {"bom": 0, "medio": 0, "ruim": 0}
	for p in ps: n["bom" if p.humor in ["bom", "anuncio", "premio"] else ("ruim" if p.humor == "ruim" else "medio")] += 1
	var tot := maxi(1, ps.size())
	var l := Ui.linha([], 2)
	for k in [["bom", Ui.BOM], ["medio", Ui.MEDIO], ["ruim", Ui.RUIM]]:
		if n[k[0]] == 0: continue
		var c := ColorRect.new()
		c.color = k[1]
		c.custom_minimum_size.y = 14 if legenda else 6
		Ui.cresce(c, float(n[k[0]]))
		l.add_child(c)
	if not legenda: return l
	return Ui.coluna([l, Ui.linha([Pecas.numero("%d%%" % (100 * n.bom / tot), "contentes", Ui.BOM, 34), Pecas.numero("%d%%" % (100 * n.medio / tot), "tanto faz", Ui.MEDIO, 34), Pecas.numero("%d%%" % (100 * n.ruim / tot), "reclamando", Ui.RUIM, 34)], 26)], 8)


func _publicar() -> Control:
	var fs := Jornal.falaveis(m)
	var rede: bool = Critica.era(m.ano()).id == "rede"
	var l := Ui.coluna([Ui.linha([Ui.cresce(Ui.tit("Publicar" if rede else "Escrever ao público", 24, Ui.destaque.lightened(0.3))), Pecas.corpo_icone("pessoas", "%s %s" % [TelaRede.numero(m.estudio.seguidores), "seguem o estúdio" if rede else "admiradores"], Ui.CINZA, 14)])], 8)
	if fs.is_empty(): l.add_child(Ui.rot("Falta um filme em produção para ter assunto.", 14, Ui.CINZA, false, true))
	elif Jornal.espera(m, "postou") > 0: l.add_child(Ui.rot("Já saiu uma publicação nesta semana. Mais que isso cansa.", 14, Ui.CINZA, false, true))
	else:
		var f: Dictionary = fs[0]
		for x in fs: if x.id == est.get("sobre", ""): f = x
		l.add_child(Ui.opcoes(fs.map(func(x): return x.titulo), fs.find(f), func(k): muda("sobre", fs[k].id)))
		var g := Ui.grade(2, [], 6)
		for k in Banco.jornal.posts:
			var t: Dictionary = Banco.jornal.posts[k]
			g.add_child(Ui.cresce(Ui.clicavel(Ui.linha([Icone.no(t.ic, 20, Ui.destaque), Ui.cresce(Ui.rot(t.nome, 14, Ui.TINTA, true, true))], 8), func():
				jogo.avisar(Jornal.publicar(m, f, k))
				refaz(), false, 9, Ui.PAINEL2)))
		l.add_child(g)
	return Ui.painel(l, 14)


func _assuntos() -> Control:
	var v := []
	for f in m.meus():
		if f.fase not in ["catalogo", "cancelado", "desenvolvimento"] and f.hype > 1.0: v.append([f.titulo, f.hype * 0.9, Ui.AMARELO, jogo.abrir_obra.bind(f.id)])
	var par := Rivais.parada(m, m.semana, 8)
	for x in par: v.append([x.obra.titulo, 100.0 * sqrt(x.renda / par[0].renda) * (0.85 if x.semanas > 2 else 1.0), Grafico.SERIE[0], jogo.abrir_obra.bind(x.obra.id)])
	v.sort_custom(func(a, b): return a[1] > b[1])
	return Grafico.barras(v.slice(0, 9), {"nome": 190, "num": 34, "max": 100.0, "fmt": func(x): return str(int(x))})


# ---------------------------------------------------------------- linha do tempo

func _tempo() -> Control:
	var l := Ui.coluna([], 0)
	var decs := []
	for a in range(m.ano() / 10, 191, -1): decs.append([a, "%d" % (a * 10)])
	var dec: int = clampi(est.get("dec", m.ano() / 10), 192, m.ano() / 10)
	for a in range(mini(m.ano(), dec * 10 + 9), dec * 10 - 1, -1):
		var marco: String = Banco.publico.marcos.get(str(a), "")
		var meus := m.lancados().filter(func(f): return m.ano0 + int(f.lancado) / 52 == a)
		var top := Rivais.maiores(m, a, a, 5)
		if a == m.ano(): top = top.filter(func(o): return o.semana_abs <= m.semana)
		if marco == "" and meus.is_empty() and top.is_empty(): continue
		var bola := Control.new()
		bola.custom_minimum_size = Vector2(28, 70 if Ui.cel else 150)
		bola.size_flags_vertical = SIZE_FILL
		var forte: bool = marco != "" or not meus.is_empty()
		bola.draw.connect(func():
			bola.draw_line(Vector2(14, 0), Vector2(14, bola.size.y), Color(Ui.destaque, 0.4), 2)
			bola.draw_circle(Vector2(14, 24), 8 if forte else 5, Ui.AMARELO if meus.size() else Ui.destaque, true, -1, true))
		var c := Ui.coluna([], 8)
		if marco != "": c.add_child(Ui.larg(Ui.rot(marco if a < m.ano() or m.noticias.any(func(n): return n.txt == marco) else "O ano ainda está sendo escrito.", 19, Ui.TINTA, false, true), 500))
		if meus.size() and Ui.cel: c.add_child(Ui.coluna([Ui.rot("Da casa", 14, Ui.AMARELO, true), InicioCel.de_lado(Ui.linha(meus.map(func(f): return Ui.clicavel(Poster.novo(m, f, 62), jogo.abrir_obra.bind(f.id), false, 2)), 6))], 3))
		elif meus.size(): c.add_child(Ui.linha([Ui.rot("Da casa", 14, Ui.AMARELO, true)] + meus.slice(0, 9).map(func(f): return Ui.clicavel(Poster.novo(m, f, 62), jogo.abrir_obra.bind(f.id), false, 2)), 8))
		if m.premiacoes.size():
			var pr := []
			for q in m.premiacoes: if q.ano == a: for x in q.cats: if x.meu: pr.append("%s, %s" % [q.nome, Banco.categorias.get(x.cat, x.cat)])
			if pr: c.add_child(Pecas.corpo_icone("trofeu", "; ".join(pr.slice(0, 4)), Ui.AMARELO, 14))
		Ui.cresce(c)
		var fila := Ui.linha([], 6)
		for o in top: fila.add_child(Ui.clicavel(Poster.novo(m, o, 55 if Ui.cel else 74), jogo.abrir_obra.bind(o.id), false, 3))
		var num := Ui.larg(Ui.ao_lado(Ui.tit(str(a), 44, Ui.TINTA if forte else Ui.CINZA)), 92)
		num.size_flags_vertical = SIZE_SHRINK_BEGIN
		if Ui.cel:
			var ano_ := Ui.tit(str(a), 38, Ui.TINTA if forte else Ui.CINZA)
			c.add_child(ano_)
			c.move_child(ano_, 0)
			c.add_child(fila)
			l.add_child(Ui.linha([bola, Ui.cresce(Ui.margem(c, 0, 0, 0, 18))], 8))
			num.free()
			continue
		l.add_child(Ui.linha([num, bola, c, fila], 14))
	return Ui.coluna([Ui.linha([Ui.escolha(decs, dec, func(v): muda("dec", v), 15), Ui.espaco(), Ui.rot("Os maiores de cada ano", 15, Ui.CINZA)]), Ui.enche(rola("tempo|%d" % dec, l))], 10)
