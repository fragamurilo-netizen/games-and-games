extends Tela
## Aeroporto do estúdio: os festivais do mundo, as locações em cartão-postal e o passaporte com tudo o que a casa já viveu fora.

const PASSAPORTE := Color("efe3c8")


func topo() -> Control:
	return abas("aba", [["festivais", "Festivais"], ["locacoes", "Locações"], ["passaporte", "Passaporte"]], "festivais")


func monta() -> Control:
	if est.get("fest", "") != est.get("fest_visto", ""):   # veio da Sala de prêmios
		est.aba = "festivais"
		est.fest_visto = est.fest
	match est.get("aba", "festivais"):
		"locacoes": return _locacoes()
		"passaporte": return _passaporte()
	return _festivais()


static func postal_do(c: Dictionary) -> String:
	return Postal.FESTIVAIS.get(c.id, c.id)


func _rota(mp: Mapa, lat: float, lon: float, cor: Color) -> void:
	var casa: Dictionary = Banco.paises.get(m.estudio.pais, {"lat": 0.0, "lon": 0.0})
	mp.rotas.append([casa.lat, casa.lon, lat, lon, cor])


func _sede(mp: Mapa) -> void:
	var casa: Dictionary = Banco.paises.get(m.estudio.pais, {"lat": 0.0, "lon": 0.0})
	mp.marcas.append({"lat": casa.lat, "lon": casa.lon, "cor": Color.WHITE, "r": 4.0, "txt": "%s\nSede do estúdio" % m.estudio.nome})


## Cartão-postal com moldura branca e o nome do lugar escrito em cima.
static func cartao(id: String, nome: String, w: float, iso := "", tam := 0, ano := 2027) -> Control:
	var im := Postal.no(id, w, ano)
	var l := Ui.fixa(Pecas.fonte(Ui.rot(nome, 12), "Lobster"), Color.WHITE)
	var px := tam if tam else int(w * 0.13)
	while px > 11 and l.get_theme_font("font").get_string_size(Fala.t(nome), HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > w - 20: px -= 1
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.65))
	l.add_theme_constant_override("shadow_offset_y", 2)
	l.add_theme_constant_override("shadow_outline_size", 6)
	im.add_child(l)
	l.set_anchors_and_offsets_preset(PRESET_BOTTOM_LEFT, PRESET_MODE_MINSIZE, 8)
	l.grow_vertical = GROW_DIRECTION_BEGIN
	if iso != "":
		var b := Bandeira.no(iso, maxf(12.0, w * 0.06))
		im.add_child(b)
		b.set_anchors_and_offsets_preset(PRESET_TOP_RIGHT, PRESET_MODE_MINSIZE, 8)
		b.grow_horizontal = GROW_DIRECTION_BEGIN
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Ui.caixa(Color("fbf8f0"), 2, 6))
	p.add_child(im)
	p.mouse_filter = MOUSE_FILTER_IGNORE
	p.size_flags_horizontal = SIZE_SHRINK_BEGIN
	p.size_flags_vertical = SIZE_SHRINK_BEGIN
	return p


# ---------------------------------------------------------------- festivais

func _festivais() -> Control:
	var cs := Banco.festivais.filter(func(c): return int(c.desde) <= m.ano() + 1)
	cs = cs.filter(func(c): return int(c.desde) <= m.ano() or m.semana % 52 > int(c.semana))
	if cs.is_empty(): return vazio("Ainda não há festivais", "O primeiro grande festival de cinema nasce em Veneza, em 1932. Até lá, o filme se prova nas salas.")
	cs.sort_custom(func(a, b): return Viagens.semanas_ate(m, a) < Viagens.semanas_ate(m, b))
	var c: Dictionary = cs[0]
	for x in cs: if x.id == est.get("fest", ""): c = x
	est.fest = c.id
	est.fest_visto = c.id
	var meus := {}
	for f in m.filmes.values():
		if f.get("fest_fase", "") in ["inscrito", "selecionado"]: meus[f.festival] = f
	var lado := Ui.coluna([], 3)
	for x in cs:
		var n := Viagens.semanas_ate(m, x)
		var sub := "nesta semana" if n == 0 else "em %s" % Mundo.semanas_txt(n)
		var cor := Ui.CINZA
		if meus.has(x.id):
			sub = "%s, %s" % [meus[x.id].titulo, "na competição" if meus[x.id].fest_fase == "selecionado" else "inscrito"]
			cor = Ui.AMARELO
		elif n <= 3: sub += ", seleção fechada"
		lado.add_child(Ui.clicavel(Ui.linha([Trofeu.no(x.id, 44), Ui.cresce(Ui.coluna([Ui.linha([Bandeira.no(x.iso, 11), Ui.cresce(Ui.corta(Ui.rot(_curto(x), 15, Ui.TINTA, true)))], 6), Ui.corta(Ui.rot(sub, 13, cor))], 1))], 8), _escolhe.bind(x.id), x.id == c.id, 5))
	var mp := Mapa.novo(330)
	Ui.enche(mp)
	_rota(mp, c.lat, c.lon, Ui.destaque.lightened(0.2))
	_sede(mp)
	for x in cs:
		mp.marcas.append({"lat": x.lat, "lon": x.lon, "r": 3.5 + float(x.peso) / 22.0 + (2.0 if x.id == c.id else 0.0), "cor": Ui.AMARELO if meus.has(x.id) else (Ui.destaque if x.id == c.id else Color("e2e8ee") if x.peso >= 84 else Ui.APAGADO.lightened(0.2)),
			"txt": "%s\n%s, desde %d\n%s" % [x.nome, x.premio, int(x.desde), "Nesta semana" if Viagens.semanas_ate(m, x) == 0 else "Em %s" % Mundo.semanas_txt(Viagens.semanas_ate(m, x))], "acao": _escolhe.bind(x.id)})
	return mestre("fest", rola("fests", lado), Ui.linha([Ui.enche(Ui.coluna([mp, _festival(c, meus.get(c.id, {}))], 12)), lateral(_vencedores(c), 250)], 18), 262)


static func _curto(c: Dictionary) -> String:
	return "Mostra de SP" if c.id == "mostrasp" else String(c.nome).trim_prefix("Festival de ").trim_prefix("Festival do ")


func _escolhe(id: String) -> void:
	est.fest = id
	est.fest_visto = id
	entra()
	refaz()


func _festival(c: Dictionary, meu: Dictionary) -> Control:
	var n := Viagens.semanas_ate(m, c)
	var info := Ui.coluna([Ui.linha([Bandeira.no(c.iso, 18), Ui.tit(c.nome, 32)], 10), Ui.linha([Pecas.estrelas(float(c.peso), 15), Ui.rot(c.premio, 15, Ui.CINZA)], 10),
		Ui.rot("%s. O júri gosta de %s." % ["É nesta semana" if n == 0 else "Em %s, %s" % [Mundo.semanas_txt(n), m.data_curta(m.semana + n)], ", ".join(c.bom.map(func(g): return Banco.genero(g).to_lower()))], 15, Ui.TINTA, false, true)], 5)
	info.custom_minimum_size.x = 250
	Ui.cresce(info)
	var post := cartao(postal_do(c), "", 224.0, "", 0, m.ano())
	var tr := Trofeu.no(c.id, 122)
	post.get_child(0).add_child(tr)
	tr.set_anchors_and_offsets_preset(PRESET_BOTTOM_RIGHT, PRESET_MODE_MINSIZE, 4)
	tr.grow_horizontal = GROW_DIRECTION_BEGIN
	tr.grow_vertical = GROW_DIRECTION_BEGIN
	return Ui.linha([post, info, Ui.cresce(_comitiva(c, meu) if meu else _inscricao(c), 1.5)], 18)


func _inscricao(c: Dictionary) -> Control:
	var l := Ui.coluna([], 6)
	var fs := m.meus().filter(func(f): return Viagens.pode_inscrever(f))
	var hoje: Array = m.filmes.values().filter(func(f): return f.get("circuito", []).any(func(x): return x.fest == c.id))
	if not Viagens.aberto(m, c):
		l.add_child(Ui.rot("A seleção deste ano já fechou.", 16, Ui.TINTA, true))
	elif fs.is_empty():
		l.add_child(Ui.rot("Nenhum filme para mostrar", 17, Ui.TINTA, true))
		l.add_child(Ui.rot("Dá para inscrever filmes na pós-produção ou prontos, antes da estreia.", 15, Ui.CINZA, false, true))
	else:
		l.add_child(Ui.rot("Inscrever um filme custa %s" % m.dinheiro(0.08 * m.indice()), 14, Ui.CINZA))
		if Viagens.exclusivo(c): l.add_child(Ui.rot("Exige a primeira exibição. Reserva as salas e a venda de direitos até a sessão.", 14, Ui.MEDIO, false, true))
		for f in fs.slice(0, 3):
			var ch := Viagens.chance(m, f, c)
			var tarde: bool = f.data >= 0 and f.data < m.semana + Viagens.semanas_ate(m, c)
			var sub := "Estreia antes do festival" if tarde else "%d%% de chance de seleção" % int(round(ch * 100))
			l.add_child(Ui.painel(Ui.linha([Poster.novo(m, f, 38), Ui.cresce(Ui.coluna([Ui.corta(Ui.rot(f.titulo, 16, Ui.TINTA, true)), Ui.rot(sub, 14, Ui.MEDIO if tarde else Ui.cor_nota(ch * 100.0))], 1)), Ui.bot("Inscrever", _inscreve.bind(f, c))], 10), 6, Ui.PAINEL2))
	for f in hoje.slice(0, 2):
		for x in f.circuito: if x.fest == c.id: l.add_child(Pecas.corpo_icone("trofeu", "%s esteve aqui em %d: %s" % [f.titulo, m.ano0 + int(x.s) / 52, _passou(x)], Ui.CINZA, 14))
	return l


static func _passou(x: Dictionary) -> String:
	var t := "%d min de aplauso" % x.palmas if x.palmas else "silêncio na sala"
	return t + (", vendido para %d %s" % [x.vendas.size(), "país" if x.vendas.size() == 1 else "países"] if x.vendas else "")


func _inscreve(f: Dictionary, c: Dictionary) -> void:
	if m.inscrever(f, c.id): f.comitiva = 0
	else: jogo.avisar("Confira o caixa, as licenças e a exigência de primeira exibição.")
	refaz()


func _comitiva(c: Dictionary, f: Dictionary) -> Control:
	var l := Ui.coluna([Ui.linha([Poster.novo(m, f, 38), Ui.cresce(Ui.coluna([Ui.corta(Ui.rot(f.titulo, 17, Ui.TINTA, true)), Ui.rot("Na competição" if f.fest_fase == "selecionado" else "Inscrito, %d%% de chance" % int(round(Viagens.chance(m, f, c) * 100)), 14, Ui.BOM if f.fest_fase == "selecionado" else Ui.CINZA)], 1)), Ui.rot("Quem viaja?", 14, Ui.CINZA)], 10)], 6)
	var g := Ui.grade(2, [], 6)
	for k in 4:
		var q: Array = Viagens.COMITIVAS[k]
		var custo := Viagens.custo_comitiva(m, c, k)
		var b := Ui.clicavel(Ui.coluna([Ui.corta(Ui.rot(q[0], 14, Ui.TINTA, true)), Ui.rot("sem custo" if k == 0 else m.dinheiro(custo), 13, Ui.CINZA)], 0), func():
			if not Viagens.levar(m, f, k): jogo.avisar("Não há dinheiro para essa comitiva.")
			refaz(), int(f.get("comitiva", 0)) == k, 7, Ui.PAINEL2)
		b.tooltip_text = q[1]
		g.add_child(Ui.cresce(b))
	l.add_child(g)
	if f.get("reserva_festival", 0) > m.semana:
		l.add_child(Ui.bot("Desistir da sessão e perder a taxa", func(): m.retirar_festival(f); m.salvar(); refaz()))
	l.add_child(Ui.rot(Viagens.COMITIVAS[int(f.get("comitiva", 0))][1], 13, Ui.CINZA, false, true))
	return l


func _vencedores(c: Dictionary) -> Control:
	var h := Premios.historia(m, c, "filme")
	var l := Ui.coluna([], 5)
	for x in h.slice(0, 24):
		var dir_: String = m.pessoa(x[3][0]).get("nome", "") if x[3] else ""
		var t := Ui.rot(x[2], 14, Ui.AMARELO if x[4] else Ui.TINTA, true, true)
		t.max_lines_visible = 2
		l.add_child(Ui.clicavel(Ui.linha([Poster.novo(m, x[1], 42), Ui.cresce(Ui.coluna([Ui.rot(str(x[0]), 13, Ui.destaque.lightened(0.3), true), t, Ui.corta(Ui.rot(dir_, 12, Ui.CINZA))], 0))], 9), jogo.abrir_obra.bind(x[1]), x[4], 4))
	if h.is_empty(): l.add_child(Ui.rot("Ainda sem vencedores registrados.", 14, Ui.CINZA, false, true))
	return Ui.enche(Ui.coluna([Ui.tit("Quem já venceu", 24, Ui.destaque.lightened(0.3)), Ui.enche(rola("venc|" + c.id, l))], 6))


# ---------------------------------------------------------------- locações

func _locacoes() -> Control:
	var tipos := [["", "Todas"], ["cidade", "Cidade"], ["cidade_velha", "Cidade antiga"], ["praia", "Praia"], ["deserto", "Deserto"], ["neve", "Neve"], ["selva", "Selva"], ["castelo", "Castelos"], ["ruinas", "Ruínas"], ["campo", "Campo"]]
	var tp: String = est.get("tipo", "")
	var ls := Banco.locacoes.filter(func(l): return tp == "" or l.visual == tp)
	var sel: Dictionary = ls[0]
	for x in ls: if x.id == est.get("loc", "rio"): sel = x
	var mp := Mapa.novo(300)
	Ui.enche(mp, 1.0)
	_rota(mp, sel.lat, sel.lon, Ui.destaque.lightened(0.2))
	for v in m.viagens.indo:
		var q := Banco.locacao(v.loc)
		_rota(mp, q.lat, q.lon, Color(Ui.AMARELO, 0.8))
	_sede(mp)
	for x in ls:
		var foi := Viagens.visitada(m, x.id)
		mp.marcas.append({"lat": x.lat, "lon": x.lon, "r": 8.0 if x.id == sel.id else 5.0, "cor": Ui.destaque if x.id == sel.id else (Ui.BOM if foi else Color("dfe5ea")), "txt": "%s, %s\n%s" % [x.nome, Banco.pais(x.iso), x.frase], "acao": func(): entra(); muda("loc", x.id)})
	var fila := Ui.fluxo([], 10)
	for x in ls:
		var b := Ui.clicavel(cartao(x.id, x.nome, 172.0 if Ui.cel else 146.0, x.iso, 19, m.ano()), func(): entra(); muda("loc", x.id), x.id == sel.id and not Ui.cel, 3)
		b.size_flags_horizontal = SIZE_SHRINK_BEGIN
		fila.add_child(b)
	if Ui.cel: return mestre("loc", Ui.coluna([mp, Ui.guias(tipos, tp, func(v): muda("tipo", v)), fila], 12), _local(sel))
	return Ui.linha([Ui.enche(Ui.coluna([mp, Ui.escolha(tipos, tp, func(v): muda("tipo", v), 14), Ui.enche(rola("postais", fila), 1.1)], 10)), lateral(_local(sel), 430)], 20)


func _local(l: Dictionary) -> Control:
	var foi := Viagens.visitada(m, l.id)
	var indo := Viagens.a_caminho(m, l.id)
	var custo: float = Viagens.fator(m, l.id) * float(l.custo) * (0.12 + 0.88 * Banco.custo_pais(l.iso)) * (1.0 if l.iso == m.estudio.pais else 1.12) / maxf(0.01, Banco.custo_pais(m.estudio.pais))
	var c := Ui.coluna([cartao(l.id, l.nome, 416.0, l.iso, 46, m.ano()), Ui.rot(l.frase, 17, Ui.TINTA, false, true)], 10)
	c.add_child(Ui.linha([Pecas.numero("%d%%" % int(round(custo * 100)), "do custo de casa", Ui.BOM if custo < 0.95 else (Ui.TINTA if custo < 1.25 else Ui.MEDIO), 38), Pecas.numero("%s km" % _mil(Viagens.distancia(m, l.lat, l.lon) * 20015.0), "de distância", Ui.TINTA, 38)], 26))
	c.add_child(Ui.rot("Combina com %s." % ", ".join(l.bom.map(func(g): return Banco.genero(g).to_lower())), 15, Ui.CINZA, false, true))
	if foi: c.add_child(Pecas.corpo_icone("ok", "Visitada. %s" % Viagens.ACHADOS[int(m.viagens.visitas[l.id].achado)], Ui.BOM, 15))
	elif indo: c.add_child(Pecas.corpo_icone("aviao", "Equipe no lugar. Volta em %s." % m.data_curta(int(indo.volta)), Ui.AMARELO, 15))
	else:
		c.add_child(Ui.bot("Visitar por %s" % m.dinheiro(Viagens.custo_visita(m, l)), func():
			if not Viagens.visitar(m, l.id): jogo.avisar("Não há dinheiro para a viagem." if m.viagens.indo.size() < 3 else "Já há três equipes na estrada.")
			refaz(), true))
		c.add_child(Ui.rot("%s %s. Quem conhece o lugar filma lá por 12%% menos." % ["De navio, leva" if Viagens.navio(m.ano()) and l.iso != m.estudio.pais else "Leva", Mundo.semanas_txt(Viagens.semanas_visita(m, l))], 14, Ui.CINZA, false, true))
	var ff := Viagens.filmados(m, l.id)
	if ff: c.add_child(secao("Rodados aqui", Ui.fluxo(ff.map(func(f): return Ui.clicavel(Poster.novo(m, f, 58), jogo.abrir_obra.bind(f.id), false, 3)), 8)))
	var hist := m.meus("desenvolvimento").filter(func(f): return f.tecnica == "live")
	if hist:
		var h := Ui.coluna([], 5)
		for f in hist.slice(0, 3):
			var ja: bool = l.id in f.locais
			var sub := "A história se passa aqui" if f.loc == l.id else ("Cenário parecido com %s" % Banco.locacao(f.loc).nome if Banco.locacao(f.loc).get("visual", "") == l.visual else "A história se passa em %s" % Banco.locacao(f.loc).get("nome", "outro lugar"))
			h.add_child(Ui.painel(Ui.linha([Poster.novo(m, f, 34), Ui.cresce(Ui.coluna([Ui.corta(Ui.rot(f.titulo, 15, Ui.TINTA, true)), Ui.corta(Ui.rot(sub, 13, Ui.BOM if f.loc == l.id else Ui.CINZA))], 1)), Ui.bot("Tirar" if ja else "Filmar aqui", _marca_local.bind(f, l.id))], 9), 6, Ui.PAINEL2))
		c.add_child(secao("Projetos em desenvolvimento", h))
	return rola("local|" + l.id, c)


static func _mil(v: float) -> String:
	var n := int(round(v / 10.0)) * 10
	return "%d.%03d" % [n / 1000, n % 1000] if n >= 1000 else str(n)


func _marca_local(f: Dictionary, id: String) -> void:
	if id in f.locais: f.locais.erase(id)
	else:
		f.locais.append(id)
		if f.locais.size() > 3: f.locais.pop_front()
	refaz()


# ---------------------------------------------------------------- passaporte

func _passaporte() -> Control:
	var cs := Viagens.carimbos(m)
	var pais := {}
	for x in cs: pais[x.iso] = pais.get(x.iso, 0) + 1
	var mp := Mapa.novo(330)
	var teto := 1
	for iso in pais: teto = maxi(teto, pais[iso])
	for iso in pais:
		mp.valores[iso] = 0.35 + 0.65 * pais[iso] / float(teto)
		mp.dicas[iso] = "%s\n%d %s" % [Banco.pais(iso), pais[iso], "carimbo" if pais[iso] == 1 else "carimbos"]
	for x in cs:
		var o: Dictionary = Premios.festival(x.id) if x.tipo in ["festival", "premio"] else Banco.locacao(x.id)
		_rota(mp, o.lat, o.lon, Color(COR_CARIMBO[x.tipo].lightened(0.25), 0.7))
	_sede(mp)
	var tot := {"km": 0.0, "palmas": 0, "vendas": {}, "adiante": 0.0}
	for x in cs:
		var o: Dictionary = Premios.festival(x.id) if x.tipo in ["festival", "premio"] else Banco.locacao(x.id)
		tot.km += Viagens.distancia(m, o.lat, o.lon) * 40030.0
	for f in m.filmes.values():
		for x in f.get("circuito", []):
			tot.palmas += int(x.palmas)
			tot.adiante += float(x.adiante)
			for iso in x.vendas: tot.vendas[iso] = 1
	var nums := Ui.coluna([Pecas.numero(str(pais.size()), "país visitado" if pais.size() == 1 else "países visitados", Ui.TINTA, 54), Pecas.numero(_mil(tot.km) + " km", "rodados pela casa", Ui.TINTA, 38),
		Pecas.numero("%d min" % tot.palmas, "de aplauso em festivais", Ui.TINTA, 38), Pecas.numero(str(tot.vendas.size()), "países compraram filmes em festivais", Ui.TINTA, 38), Pecas.numero(m.dinheiro(tot.adiante), "em contratos fechados lá", Ui.BOM if tot.adiante > 0 else Ui.TINTA, 38)], 10)
	mp.custom_minimum_size = Vector2(380, 270)
	if Ui.cel:
		var l := Ui.linha([], 12)
		for x in nums.get_children():
			nums.remove_child(x)
			l.add_child(x)
		nums.free()
		return Ui.coluna([_caderneta(cs), l, mp], 16)
	return Ui.linha([Ui.enche(_paginas(cs), 2.5), Ui.enche(Ui.coluna([mp, rola("numeros", nums)], 14))], 20)


const COR_CARIMBO := {"visita": Color("2f6fa8"), "filmagem": Color("a8402f"), "festival": Color("5a4a9a"), "premio": Color("b5862a")}
const NOME_CARIMBO := {"visita": "VISITA", "filmagem": "FILMAGEM", "festival": "FESTIVAL", "premio": "PREMIADO"}


## O passaporte aberto: nove carimbos em cada folha, os mais novos primeiro. As setas viram a página.
func _paginas(cs: Array) -> Control:
	const POR_FOLHA := 9
	var duplas := maxi(1, ceili(cs.size() / float(POR_FOLHA * 2)))
	var pg := clampi(int(est.get("pagina", 0)), 0, duplas - 1)
	var folhas := Ui.linha([], 60)
	for lado in 2:
		if cs.is_empty() and lado == 0:      # folha de rosto de quem ainda não viajou
			var rosto := Ui.coluna([Ui.ao_lado(Pecas.maquina_forte("Passaporte em branco", 23, Color("2f5a78"), true), HORIZONTAL_ALIGNMENT_CENTER), Ui.ao_lado(Pecas.maquina("Visite uma locação, filme fora do estúdio ou leve um filme a um festival. Cada viagem deixa um carimbo aqui.", 17, Color("3a3020")), HORIZONTAL_ALIGNMENT_CENTER)], 10)
			rosto.alignment = BoxContainer.ALIGNMENT_CENTER
			folhas.add_child(Ui.enche(Ui.margem(rosto, 50, 0, 50, 0)))
			continue
		var g := Ui.grade(3, [], 4)
		var de := (pg * 2 + lado) * POR_FOLHA
		for i in POR_FOLHA: g.add_child(_carimbo(cs[de + i], de + i) if de + i < cs.size() else _vaga(i))
		var meio := CenterContainer.new()
		meio.add_child(g)
		folhas.add_child(Ui.enche(meio))
	var c := Ui.coluna([Ui.enche(folhas)], 4)
	if duplas > 1:
		var ant := Pecas.bot_papel("Página anterior", func(): muda("pagina", pg - 1))
		var seg := Pecas.bot_papel("Virar a página", func(): muda("pagina", pg + 1))
		ant.disabled = pg == 0
		seg.disabled = pg == duplas - 1
		c.add_child(Ui.linha([Ui.espaco(), ant, Ui.larg(Control.new(), 60), seg, Ui.espaco()], 14))
	var razao := AspectRatioContainer.new()
	razao.ratio = 1480.0 / 940.0
	razao.add_child(Pecas.pintado("passaporte", Rect2(0.045, 0.06, 0.91, 0.86), c))
	return razao


## O passaporte no celular: uma folha só, dois carimbos por fileira.
func _caderneta(cs: Array) -> Control:
	var c := Ui.coluna([Ui.ao_lado(Pecas.maquina_forte("PASSAPORTE", 20, Color("2f5a78")), HORIZONTAL_ALIGNMENT_CENTER)], 12)
	if cs.is_empty(): c.add_child(Ui.ao_lado(Pecas.maquina("Visite uma locação, filme fora do estúdio ou leve um filme a um festival. Cada viagem deixa um carimbo aqui.", 15, Color("5b5140")), HORIZONTAL_ALIGNMENT_CENTER))
	var g := Ui.grade(2, [], 6)
	for i in maxi(6, cs.size()):
		var x: Control = _carimbo(cs[i], i) if i < cs.size() else _vaga(i)
		x.size_flags_horizontal = SIZE_SHRINK_CENTER | SIZE_EXPAND
		g.add_child(x)
	c.add_child(g)
	return Pecas.folha(c, 18, Color("efe6cf"))


## Lugar de um carimbo que ainda não veio.
static func _vaga(i: int) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(139, 116)
	c.mouse_filter = MOUSE_FILTER_IGNORE
	c.draw.connect(func():
		for k in 26: c.draw_arc(c.size * 0.5, 44.0, TAU * k / 26.0, TAU * (k + 0.5) / 26.0, 4, Color("3a3020", 0.2 if i % 2 else 0.15), 1.6, true))
	return c


static func vazio_papel(t: String, txt: String) -> Control:
	return Ui.coluna([Pecas.maquina_forte(t, 22), Pecas.maquina(txt, 16, Pecas.CINZA_PAPEL)], 8)


func _carimbo(x: Dictionary, i: int) -> Control:
	var h := absi(hash([x.id, x.s, x.tipo]))
	var cor: Color = COR_CARIMBO[x.tipo]
	var c := Control.new()
	c.custom_minimum_size = Vector2(139, 116)
	var data := m.data_curta(int(x.s)).to_upper()
	var nome := String(x.nome).trim_prefix("Festival de ").trim_prefix("Festival do ").to_upper()
	c.tooltip_text = "%s\n%s%s" % [x.nome, m.data_txt(int(x.s)), "\n" + m.filmes[x.filme].titulo if x.filme != "" else ""]
	c.draw.connect(func():
		c.draw_set_transform(c.size * 0.5, deg_to_rad((h % 17) - 8.0), Vector2.ONE * 0.86)
		var a := Color(cor, 0.62 + (h % 5) * 0.06)
		var tam := 19
		while tam > 10 and Ui.titulo.get_string_size(Fala.t(nome), HORIZONTAL_ALIGNMENT_LEFT, -1, tam).x > 116: tam -= 1
		match h % 3 if x.tipo != "premio" else 3:
			0:
				c.draw_arc(Vector2.ZERO, 58, 0, TAU, 60, a, 3.0, true)
				c.draw_arc(Vector2.ZERO, 51, 0, TAU, 60, a, 1.2, true)
			1:
				c.draw_rect(Rect2(-72, -40, 144, 80), a, false, 3.0)
				c.draw_rect(Rect2(-66, -34, 132, 68), a, false, 1.0)
			2:
				var p := PackedVector2Array()
				for k in 7: p.append(Vector2.from_angle(TAU * k / 6.0) * Vector2(76, 54))
				c.draw_polyline(p, a, 3.0, true)
			3:
				var p := PackedVector2Array()
				for k in 49: p.append(Vector2.from_angle(TAU * k / 48.0) * (60.0 if k % 2 else 53.0))
				c.draw_polyline(p, a, 2.5, true)
		c.draw_string(Ui.titulo, Vector2(-62, tam * 0.36), Fala.t(nome), HORIZONTAL_ALIGNMENT_CENTER, 124, tam, a)
		c.draw_string(Ui.forte, Vector2(-62, -18), Fala.t(NOME_CARIMBO[x.tipo]), HORIZONTAL_ALIGNMENT_CENTER, 124, 10, a)
		c.draw_string(Ui.forte, Vector2(-62, 27), Fala.t(data), HORIZONTAL_ALIGNMENT_CENTER, 124, 11, a)
		c.draw_set_transform(Vector2.ZERO))
	if x.filme != "":
		c.mouse_default_cursor_shape = CURSOR_POINTING_HAND
		c.gui_input.connect(func(e): if Ui.tocou(e): jogo.abrir_obra(x.filme))
	return c
