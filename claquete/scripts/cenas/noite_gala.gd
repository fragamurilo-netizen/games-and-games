class_name NoiteGala
extends Noite
## A noite dos prêmios: o palco, os indicados no telão, o envelope e quem sobe para buscar a estatueta. No fim, o estúdio discursa.

const PALCO := Vector2(16.0, 8.6)
const ALTO := 1.1
const DISCURSOS := {"equipe": ["Agradecer à equipe", "Quem fez o filme gosta mais do estúdio"], "publico": ["Falar com o público", "Mais gente segue o estúdio"], "cinema": ["Defender o cinema", "Prestígio para o estúdio"], "proximo": ["Anunciar o próximo filme", "Expectativa para o que vem aí"]}

var q: Dictionary
var cats := []
var corpo: VBoxContainer
var placar: Label
var ganhos := 0
var telao: Node2D
var plat: Array[Figurante] = []
var no_palco: Figurante
var falou := ""
var _lista: VBoxContainer


static func achar(m: Mundo, p: Dictionary) -> Dictionary:
	for x in m.premiacoes: if x.cerimonia == p.get("cerimonia", "") and x.ano == p.get("ano", 0): return x
	return m.premiacoes[0] if m.premiacoes else {}


func ceu_cores() -> Array:
	return [Color("0a0608"), Color("1c0d14")]


func monta() -> void:
	q = achar(m, p)
	var fest: bool = q.get("festival", false)
	# As categorias do estúdio, da menor para a maior, e a principal para fechar a noite.
	var meu := func(c): return c.indicados.any(func(x): return x.meu)
	cats = q.cats.filter(func(c): return meu.call(c) or c.cat in ["filme", "serie_drama"])
	cats.reverse()
	cats.sort_custom(func(a, b): return _peso(a) < _peso(b))
	if cats.size() > 8: cats = cats.slice(cats.size() - 8)
	cena.mundo = Rect2(0, 0, 34, 34)
	cena.dens = 1.8
	cena.dens_piso = 1.8
	cena.relevo = [8.0, 12.75]
	cena.passo = 0.5
	for x in [6.0, 26.0]: cena.lampadas.append([x, 5.0, 7.0, Color(1.0, 0.7, 0.4)])
	for k in 9: cena.lampadas.append([4.0 + k * 3.2, 11.6, 2.6, Color(1.0, 0.8, 0.5)])
	cena.lampadas.append([16.0, 24.0, 17.0, Color(0.42, 0.22, 0.26)])
	cena.acende({"sol": Vector3(0.3, 0.62, 0.72).normalized(), "cor": Color(1.75, 1.45, 1.05), "ceu": Color(0.15, 0.115, 0.17), "rebate": Color(0.1, 0.05, 0.05), "noite": 1.0, "foco": Vector4(PALCO.x, PALCO.y - 2.0, 6.5, 14.0)})
	var moderno: bool = m.ano() >= 1990
	cena.piso("gala|%s" % moderno, _sala.bind(moderno), 12.0)
	for l in [5.2, 27.2]:
		var t := Sprite2D.new()
		t.texture = Trofeu.textura(q.cerimonia, 300)
		t.scale = Vector2.ONE * 0.42
		t.offset = Vector2(0, -150)
		t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		t.position = CenaIso.tela(l, 4.6)
		t.offset.y -= ALTO * CenaIso.ESC / t.scale.y
		cena.objetos.add_child(t)
	telao = Node2D.new()
	telao.transform = Transform2D(Vector2(Iso.KX, Iso.KY) * 0.25, Vector2(0, 0.25), CenaIso.tela(8.0, 2.02, 9.4))
	cena.chao.add_child(telao)
	cena.objeto("pulpito", 22.0, 8.6, [1.3, 0.9, 1.4], func(i: Iso):
		i.caixa(0, 0, ALTO, 1.3, 0.8, 1.05, Color("7a1f33")); i.caixa(-0.1, -0.05, ALTO + 1.05, 1.5, 0.95, 0.12, Color("c99a3e")))
	var ap := plateia(31, true)
	_poe(ap, 22.7, 8.3, 90.0, "microfone")
	var r := RandomNumberGenerator.new()
	r.seed = 9
	for fila in 5:
		var y := 16.4 + fila * 2.3
		for k in 18:
			var x := 4.4 + k * 1.3
			if x > 14.2 and x < 17.8: continue
			cena.objeto("poltrona", x - 0.45, y - 0.1, [0.95, 0.95, 1.1], _poltrona)
			var convidado: bool = fila == 0 and k == 7 and not m.fundador.is_empty()
			if r.randf() < 0.1 and not convidado: continue
			var g := boneco(Fundador.ID, x, y) if convidado else plateia((k * 5 + fila * 3) % 16, true)
			g.gx = x
			g.gy = y + 0.25
			g.ritmo = r.randf_range(0.9, 1.6)
			g.faz("senta", 270.0)
			plat.append(g)
	enquadra(15.5, 12.5, 1.6, 1.36, true)
	corpo = Ui.enche(Ui.coluna([], 12))
	placar = Ui.rot("", 17, Ui.AMARELO, true)
	lado.add_child(Ui.linha([Trofeu.no(q.cerimonia, 92.0), Ui.cresce(cabeca(q.nome, "%d. %s" % [q.ano, "Sessão de encerramento do festival." if fest else "%d categorias na noite." % q.cats.size()]))], 14))
	lado.add_child(placar)
	lado.add_child(corpo)
	passo(2.4, _abertura)
	for c in cats:
		passo(3.6, _indicados.bind(c))
		passo(1.5, _envelope.bind(c))
		passo(4.4, _vence.bind(c))


func _peso(c: Dictionary) -> int:
	return {"filme": 9, "serie_drama": 8, "direcao": 7, "ator": 6, "atriz": 6, "filme_comedia": 6, "serie_comedia": 6, "roteiro": 5, "roteiro_adap": 5, "internacional": 5, "ator_coad": 4, "atriz_coad": 4}.get(c.cat, 1 if not q.get("festival", false) else 9)


func _poe(g: Figurante, x: float, y: float, graus: float, pose := "parado") -> void:
	g.gx = x
	g.gy = y
	g.gz = ALTO
	g.faz(pose, graus)


func _titulo(c: Dictionary) -> String:
	return Banco.categorias.get(c.cat, c.cat)


func _gente(c: Dictionary) -> bool:
	var k: String = c.cat
	return k.contains("ator") or k.contains("atriz") or k == "direcao"


# ---------------------------------------------------------------- momentos

func _abertura() -> void:
	acorde([0, 4, 7, 12], "metais", -12.0)
	_conta_placar()
	var n := cats.filter(func(c): return c.indicados.any(func(x): return x.meu)).size()
	mostra(Ui.coluna([Ui.rot("%s concorre em %d categoria%s." % [m.estudio.nome, n, "" if n == 1 else "s"], 20, Ui.TINTA, true, true), Ui.rot("Os envelopes já estão no palco. Ninguém mais mexe nos votos.", 16, Ui.CINZA, false, true)], 6), corpo)
	_tela_do_palco(q.nome, [])
	for g in plat: g.faz("aplaude_s", 270.0)


func _conta_placar() -> void:
	placar.text = "Prêmios do estúdio hoje: %d" % ganhos


func _indicados(c: Dictionary) -> void:
	for g in plat: g.faz("senta", 270.0)
	if no_palco and is_instance_valid(no_palco): _sai(no_palco)
	no_palco = null
	_lista = Ui.coluna([], 8)
	for x in _mostrados(c): _lista.add_child(_cartao(c, x))
	mostra(Ui.coluna([Ui.tit(_titulo(c), 36, Ui.AMARELO), _lista], 10), corpo)
	_tela_do_palco(_titulo(c), c.indicados.slice(0, 5).map(func(x): return x.obra))
	som("pizzicato", -8.0)


## Cinco na lista, sempre com o vencedor e o do estúdio entre eles.
func _mostrados(c: Dictionary) -> Array:
	var v: Array = c.indicados.slice(0, 5)
	for x in c.indicados.slice(5): if x.meu or x == _vencedor(c): v[4] = x
	return v


func _cartao(c: Dictionary, x: Dictionary) -> Control:
	var gente: bool = _gente(c) and x.pessoa != ""
	var img: Control = Retrato.novo(m, x.pessoa, 58, 74) if gente else Poster.novo(m, x.obra, 50)
	var nome: String = m.pessoa(x.pessoa).get("nome", x.titulo) if gente else x.titulo
	var sub: String = x.titulo if gente else (m.pessoa(x.pessoa).get("nome", "") if x.pessoa != "" else "")
	var tn := Ui.rot(nome, 18, Ui.AMARELO if x.meu else Ui.TINTA, true, true)
	tn.max_lines_visible = 2
	var t := Ui.coluna([tn], 0)
	if sub != "": t.add_child(Ui.corta(Ui.rot(sub, 14, Ui.CINZA)))
	t.size_flags_vertical = SIZE_SHRINK_CENTER
	var pn := Ui.painel(Ui.linha([img, Ui.cresce(t)], 12), 7, Ui.PAINEL)
	pn.set_meta("obra", x.obra)
	pn.set_meta("pessoa", x.pessoa)
	return pn


func _envelope(c: Dictionary) -> void:
	_tela_do_palco("E o prêmio vai para...", [])
	for i in 9: get_tree().create_timer(i * 0.14).timeout.connect(func(): som("tarola", -20.0 + i))
	if _lista == null: _indicados(c)


func _vencedor(c: Dictionary) -> Dictionary:
	for x in c.indicados: if x.obra == c.vence and (c.pessoa == "" or x.pessoa == c.pessoa): return x
	return c.indicados[0]


func _vence(c: Dictionary) -> void:
	var g := _vencedor(c)
	var meu: bool = c.meu
	if meu:
		ganhos += 1
		_conta_placar()
	for x in _lista.get_children():
		var sim: bool = x.get_meta("obra") == g.obra and x.get_meta("pessoa") == g.pessoa
		if not sim: x.modulate = Color(1, 1, 1, 0.35)
		else:
			x.add_theme_stylebox_override("panel", Ui.caixa(Color("3a2f12"), 4, 7, Ui.AMARELO))
			x.get_child(0).add_child(Trofeu.no(q.cerimonia, 58.0))
	_lista.add_child(Ui.rot(_comentario(c, g), 16, Ui.TINTA if meu else Ui.CINZA, meu, true))
	_tela_do_palco(g.titulo, [g.obra])
	som("prato", -8.0 if meu else -14.0)
	acorde([0, 4, 7, 12] if meu else [0, 4, 7], "metais" if meu else "cordas", -10.0 if meu else -14.0)
	for i in plat.size(): plat[i].faz("aplaude_s", 270.0)
	Sons.toque("aplauso", 1.0 if meu else 0.5, "Cena")
	if meu: brilho.confete(Vector2((size.x - LADO) * 0.5, 40), 150)
	var quem: String = g.pessoa
	if quem == "" and m.filmes.has(g.obra): quem = m.filmes[g.obra].equipe.direcao.id
	if quem == "" or int(m.pessoa(quem).get("morte", 0)) > 0 and int(m.pessoa(quem).morte) <= m.ano(): return
	var b := boneco(quem, 16.0, 20.0, q.ano)
	if b == null: return
	no_palco = b
	b.veloc = 4.6
	b.ritmo = 2.2
	b.vai([Vector2(16, 12.6)] as Array[Vector2], "anda", func():
		b.gz = ALTO
		b.vai([PALCO] as Array[Vector2], "anda", func(): b.faz("trofeu", 45.0)))


func _sai(b: Figurante) -> void:
	b.veloc = 4.0
	b.vai([Vector2(28.6, 6.0)] as Array[Vector2], "anda", b.queue_free)


func _comentario(c: Dictionary, g: Dictionary) -> String:
	if c.meu and c.mudou: return "É do estúdio! Na vida real, quem venceu foi %s." % c.no_lugar
	if c.meu: return "É do estúdio! A plateia inteira olha para a sua fileira."
	var meu: Array = c.indicados.filter(func(x): return x.meu)
	if meu.is_empty(): return "%s leva o prêmio principal da noite." % g.titulo
	return "%s fica com a indicação. %s" % [meu[0].titulo, "Faltou pouco." if c.indicados.find(meu[0]) == 1 else "Sorriso ensaiado para a câmera."]


## O telão no fundo do palco: título e cartazes, no plano da parede.
func _tela_do_palco(t: String, obras: Array) -> void:
	for x in telao.get_children(): x.queue_free()
	var l := Ui.tit(t, 104 if t.length() < 26 else 74, Color("fff3d6"))
	l.size = Vector2(1280, 120)
	l.position = Vector2(0, 8 if obras else 200)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	telao.add_child(l)
	var w := 190.0 if obras.size() > 1 else 250.0
	var x0 := 640.0 - (obras.size() * (w + 34) - 34) * 0.5
	for i in obras.size():
		var c := Poster.novo(m, obras[i], w)
		c.position = Vector2(x0 + i * (w + 34), 150 if obras.size() > 1 else 132)
		c.size = c.custom_minimum_size
		c.mouse_filter = MOUSE_FILTER_IGNORE
		telao.add_child(c)


# ---------------------------------------------------------------- fim da noite

func fim() -> void:
	if acabou: return
	ganhos = q.cats.filter(func(c): return c.meu).size()
	_conta_placar()
	if no_palco and is_instance_valid(no_palco) and ganhos == 0: _sai(no_palco)
	var meus := {}
	for c in q.cats: if c.meu: meus[c.vence] = true
	_tela_do_palco(q.nome, meus.keys().slice(0, 5))
	_resumo()
	super()


func _resumo() -> void:
	var l := Ui.coluna([], 4)
	for c in q.cats:
		var g := _vencedor(c)
		var nome: String = m.pessoa(g.pessoa).get("nome", g.titulo) if _gente(c) and g.pessoa != "" else g.titulo
		l.add_child(Ui.linha([Ui.larg(Ui.rot(_titulo(c), 14, Ui.CINZA, false, true), 150), Ui.cresce(Ui.corta(Ui.rot(nome, 15, Ui.AMARELO if c.meu else Ui.TINTA, true)))], 8))
	var v := Ui.coluna([], 14)
	if ganhos > 0 and q.get("discurso", "") == "":
		var d := Ui.grade(2, [], 6)
		for k in DISCURSOS:
			if k == "proximo" and Premios.proximo_filme(m).is_empty(): continue
			d.add_child(Ui.cresce(Ui.clicavel(Ui.coluna([Ui.rot(DISCURSOS[k][0], 16, Ui.TINTA, true, true), Ui.rot(DISCURSOS[k][1], 13, Ui.CINZA, false, true)], 0), func(): falou = Premios.discurso(m, q, k); som("prato", -10.0); _resumo(), false, 9, Ui.PAINEL2)))
		v.add_child(Tela.secao("O microfone é seu", d))
	elif falou != "": v.add_child(Tela.secao("Seu discurso", Ui.rot(falou, 16, Ui.TINTA, false, true)))
	v.add_child(Tela.secao("Quem venceu", l))
	mostra(Ui.enche(Tela.rola("gala", v)), corpo)


func saidas() -> Array:
	return [Ui.bot("Ver a sala de prêmios", func(): fecha("premios")), Ui.espaco(), Ui.bot("Continuar", fecha, true)]


# ---------------------------------------------------------------- desenho

static func _sala(i: Iso, moderno: bool) -> void:
	i.mat = "feltro"
	i.topo(0, 0, 34, 34, 0, Color("2c1a22"))
	for y in range(14, 34, 2): i.topo(3.2, y, 29, y + 1.0, 0, Color("331f28"))
	i.topo(14.6, 12, 17.4, 34, 0, Color("a3152c"))
	i.topo(14.8, 12, 17.2, 34, 0, Color("b91d35"))
	# parede do fundo, cortina e telão
	i.face_y(0, 34, 2, 0, 11.5, Color("4a1420"))
	for k in 34: i.face_y(k, k + 0.5, 2.0, 0, 11.5, Color("641a2a") if k < 7 or k > 24 else Color("38101a"))
	i.face_y(7.6, 24.4, 2.0, 2.4, 9.8, Color("d8ab4c") if not moderno else Color("20242f"))
	i.face_y(8.0, 24.0, 2.01, 2.8, 9.4, Color("23304f") if moderno else Color("5b1424"))
	i.na_y(8.0, 2.01, 9.4)
	i.s.forma(Svg.ret(0, 0, 16 * i.e, 6.6 * i.e), i.s.radial(Vector2(8, 3.3) * i.e, 9 * i.e, [[0.0, Color(1, 1, 1, 0.22)], [1.0, Color(1, 1, 1, 0.0)]]))
	i.s.fecha()
	# sanefa
	i.na_y(0, 2.0, 11.5)
	for k in 17:
		i.s.pinta("M%s %sQ%s %s %s %sZ" % [Svg.f(k * 2 * i.e), Svg.f(0), Svg.f((k * 2 + 1) * i.e), Svg.f(2.6 * i.e), Svg.f((k * 2 + 2) * i.e), Svg.f(0)], Color("7d2034"))
		i.s.traco(Svg.reta([Vector2(k * 2, 0) * i.e, Vector2(k * 2 + 2, 0) * i.e], false), Color("d8ab4c"), 0.16 * i.e)
	i.s.fecha()
	i.mat = "assoalho"
	# palco com degraus e luzes na beirada
	i.caixa(2.4, 2.1, 0, 27.4, 9.0, ALTO, Color("5a3a24"), Color("a8713f"))
	if i.geo == null: for k in 13: i.topo(2.4, 2.6 + k * 0.66, 29.8, 2.64 + k * 0.66, ALTO, Color("8f5d33"))
	for k in 3: i.caixa(14.2, 11.1, 0, 3.6, 1.5 - k * 0.5, ALTO * (k + 1) / 3.0, Color("7d1a2c"), Color("b91d35"))
	for k in 24:
		if k in [10, 11, 12]: continue
		i.s.pinta(Svg.oval(i.p(3.0 + k * 1.16, 11.12, ALTO * 0.55), 0.15 * i.e, 0.15 * i.e), Color("ffe2a0"))
	# paredes laterais
	i.face_y(0, 34, 34, 0, 0.3, Color("180c12"))


static func _poltrona(i: Iso) -> void:
	i.mat = "feltro"
	var c := Color("7a1b2e")
	i.caixa(0.05, 0.1, 0.0, 0.85, 0.65, 0.42, c.darkened(0.15), c)
	i.caixa(0.05, 0.75, 0.0, 0.85, 0.16, 0.95, c)
