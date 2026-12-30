class_name NoiteEstreia
extends Noite
## A estreia: limusine, tapete vermelho, fotógrafos e plateia; depois as críticas, o público e a renda do primeiro fim de semana.

const PORTA := Vector2(19.9, 13.2)
const PARADA := Vector2(19.9, 20.6)

var f: Dictionary
var corpo: VBoxContainer
var fotografos: Array[Figurante] = []
var fas: Array[Figurante] = []
var carro: Sprite2D
var flash_forte := 0.0
var _placar: HBoxContainer


func monta() -> void:
	f = m.filmes[p.filme]
	cena.mundo = Rect2(-8, -4, 60, 46)
	cena.dens = 1.8
	cena.dens_piso = 1.3
	cena.relevo = [6.0, 25.5]
	cena.passo = 0.7
	for x in [12.0, 16.0, 20.0, 24.0, 28.0]: cena.lampadas.append([x, 13.2, 5.6, Color(1.0, 0.78, 0.46)])
	cena.lampadas.append([20.0, 18.0, 13.0, Color(0.95, 0.62, 0.36)])
	for x in [2.0, 38.0]: cena.lampadas.append([x, 26.0, 9.0, Color(0.9, 0.62, 0.38)])
	cena.piso("estreia|%d" % (0 if m.ano() < 1962 else 1), _rua)
	for q in [[-7.5, 1, 13, 9, 9.0, "4b4660"], [33.6, 2, 15, 9, 12.0, "57506a"]]: cena.objeto("vizinho|%s" % str(q), q[0], q[1], [q[2], q[3], q[4]], _vizinho.bind(q), true)
	cena.predio("palacio", 8, 3, {"ano": m.ano(), "letreiro": f.titulo, "casa": "PALÁCIO"})
	for k in 5:
		for l in [17.9, 22.2]: cena.objeto("cordao", l, 14.0 + k * 2.2, [0.3, 2.2, 1.0], _cordao, false)
	for l in [13.0, 27.0]: cena.objeto("holofote", l, 24.4, [1.4, 1.4, 2.0], func(i: Iso): i.sombra(0, 0, 1.4, 1.4, 1.4); i.caixa(0.2, 0.2, 0, 1.0, 1.0, 0.6, Color("30343f")); i.cilindro(0.7, 0.7, 0.6, 0.55, 0.9, Color("6b7282"), Color("fff6d8")))
	var r := RandomNumberGenerator.new()
	r.seed = hash(f.id)
	# A lotação da calçada acompanha a expectativa.
	var n := int(clampf(16.0 + f.hype * 0.5, 16, 64))
	for i in n:
		var esq := i % 2 == 0
		var g := plateia(i % 14, false)
		g.gx = r.randf_range(9.5, 17.2) if esq else r.randf_range(23.2, 31.0)
		g.gy = r.randf_range(15.2, 23.4)
		g.ritmo = r.randf_range(0.9, 1.7)
		g.faz(["parado", "acena", "aplaude", "acena"][r.randi() % 4], 0.0 if esq else 180.0)
		fas.append(g)
	for i in 8:
		var esq := i % 2 == 0
		var g := plateia(20 + i % 4, false)
		g.gx = 17.3 if esq else 22.9
		g.gy = 16.6 + (i / 2) * 1.5
		g.faz("flash", 0.0 if esq else 180.0)
		fotografos.append(g)
	carro = cena.objeto("limusine", 0, 0, [7.4, 2.2, 1.7], _limusine, true, true)
	carro.position = CenaIso.tela(-14, 28)
	cena.define_hora(21.0)
	cena.acende(cena.luz.merged({"ceu": Color(0.1, 0.12, 0.24), "cor": Color(0.2, 0.26, 0.5), "rebate": Color(0.16, 0.09, 0.05)}, true))
	enquadra(18.5, 17.5, 3.4, 1.42, true)
	brilho.fachos = [[Vector2.ZERO, 0.0, Color("ffe9b8")], [Vector2.ZERO, 2.1, Color("cfe2ff")]]
	corpo = Ui.enche(Ui.coluna([], 12))
	_placar = Ui.linha([], 18)
	var onde := "Palácio, %s" % m.data_txt()
	lado.add_child(cabeca(f.titulo, "Noite de estreia. %s" % onde))
	lado.add_child(_placar)
	lado.add_child(corpo)
	passo(2.6, _chega_carro)
	for x in _convidados(): passo(3.4, _desfila.bind(x))
	passo(2.4, _apaga)
	var rs := _escolhe_resenhas()
	for i in rs.size(): passo(3.2, _critica.bind(rs, i))
	passo(3.0, _publico)
	passo(3.6, _bilheteria)


## Direção e elenco, do menor papel ao maior: quem abre o cartaz chega por último.
func _convidados() -> Array:
	var v := []
	for i in range(mini(f.papeis.size(), 5) - 1, -1, -1):
		var a: String = f.papeis[i].ator
		if a != "" and not v.any(func(x): return x[0] == a) and not _ausente(a): v.append([a, "Vive %s" % f.papeis[i].nome])
	var d: String = f.equipe.direcao.id
	if d != "" and not v.any(func(x): return x[0] == d) and not _ausente(d): v.push_front([d, "Direção"])
	if m.fundador and not v.any(func(x): return x[0] == Fundador.ID):
		v.push_front([Fundador.ID, "Produção" if f.get("produtor", "") == Fundador.ID else "Fundação do estúdio"])
	return v


func _ausente(id: String) -> bool:
	var q := m.pessoa(id)
	return q.is_empty() or (int(q.get("morte", 0)) > 0 and int(q.morte) <= m.ano())


func _escolhe_resenhas() -> Array:
	var l: Array = f.resenhas
	if l.size() <= 4: return l.duplicate()
	return [l[l.size() / 2], l[l.size() - 1], l[1], l[0]] if f.critica >= 60 else [l[l.size() / 2], l[0], l[l.size() - 2], l[l.size() - 1]]


# ---------------------------------------------------------------- momentos

func _chega_carro() -> void:
	mostra(Ui.linha([Poster.novo(m, f, 188), Ui.cresce(Ui.coluna([
		Ui.rot(_lotacao(), 18, Ui.TINTA, true, true),
		Ui.medidor("Expectativa", f.hype, 86),
		Ui.rot("A cidade parou para ver quem vem. O elenco chega primeiro, a crítica sai logo depois da sessão.", 15, Ui.CINZA, false, true)], 12))], 18), corpo)
	acorde([0, 7, 12], "metais", -14.0)
	carro.position = CenaIso.tela(-10, 26.2)
	create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT).tween_property(carro, "position", CenaIso.tela(14.5 + 3.7, 26.2 + 1.1), 1.9)


func _lotacao() -> String:
	if f.hype >= 70: return "Rua fechada: a multidão dobra o quarteirão."
	if f.hype >= 40: return "Calçada cheia e fotógrafos a postos."
	return "Pouca gente na calçada. O filme vai ter de convencer sozinho."


func _desfila(x: Array) -> void:
	var fama := m.fama(x[0])
	var q := m.pessoa(x[0])
	var t := Ui.tit(q.nome, 36, Ui.AMARELO)
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	mostra(Ui.coluna([Retrato.novo(m, x[0], 250, 310), t, Ui.rot(x[1], 18, Ui.TINTA, true), Ui.rot(_reacao(fama), 15, Ui.CINZA, false, true)], 6), corpo)
	flash_forte = 2.6 * clampf(fama / 70.0, 0.35, 1.2)
	som("prato", -20.0)
	acorde([[0, 4, 7], [5, 9, 12], [7, 11, 14], [0, 4, 7]][no % 4], "piano", -12.0)
	var g := boneco(x[0], PARADA.x, 25.6)
	if g == null: return
	g.veloc = 2.6
	g.ritmo = 1.7
	g.vai([PARADA] as Array[Vector2], "anda", func():
		g.faz("acena", 45.0)
		await get_tree().create_timer(1.7).timeout
		if is_instance_valid(g): g.vai([Vector2(PARADA.x, 17.0), PORTA] as Array[Vector2], "anda", g.queue_free))


func _reacao(fama: float) -> String:
	if fama >= 80: return "A calçada vem abaixo. Não se ouve mais nada além do nome."
	if fama >= 55: return "Gritos dos dois lados do cordão e uma parede de flashes."
	if fama >= 30: return "Os fotógrafos pedem mais uma pose."
	return "Um rosto novo para quase todo mundo aqui fora."


func _apaga() -> void:
	brilho.fachos.clear()
	create_tween().tween_property(cena, "modulate", Color(0.5, 0.5, 0.62), 1.2)
	enquadra(20, 10.0, 5.0, 1.7)
	som("projetor", -16.0)
	Sons.toque("sino", 0.6, "Cena")
	mostra(Ui.coluna([Ui.tit("Luzes apagadas", 40), Ui.rot("A sala cheia, o projetor ligado e %s de filme pela frente." % _duracao(), 17, Ui.CINZA, false, true)], 6), corpo)


func _duracao() -> String:
	var d := int(m.obra(f.id).get("dur", 0))
	return "%dh%02d" % [d / 60, d % 60] if d > 0 else "um rolo"


func _critica(rs: Array, i: int) -> void:
	if i == 0:
		mostra(Ui.coluna([], 10), corpo)
		create_tween().tween_property(cena, "modulate", Color(0.8, 0.8, 0.88), 0.8)
		_tomate("critica")
	var r: Dictionary = rs[i]
	var cr: Dictionary = Banco.publico.criticos[r.c]
	var tx := Pecas.maquina(r.txt, 14)
	tx.max_lines_visible = 5
	var fo := Pecas.folha(Ui.linha([Tomatometro.icone("fresco" if r.nota >= Tomate.FRESCO else "podre", 44), Ui.cresce(Ui.coluna([tx, Pecas.maquina_forte("%s, %s" % [cr.nome, cr.veiculo], 13, Pecas.CINZA_PAPEL, true)], 4))], 10), 12)
	corpo.get_child(0).add_child(fo)
	while corpo.get_child(0).get_child_count() > 3: _tira(corpo.get_child(0))
	fo.modulate.a = 0.0
	create_tween().tween_property(fo, "modulate:a", 1.0, 0.3)
	som("tique", -6.0)
	som("piano", -10.0, 1.5 if r.nota >= 70 else (1.0 if r.nota >= 50 else 0.63))


func _tira(c: Container) -> void:
	var x := c.get_child(0)
	c.remove_child(x)
	x.queue_free()


## O número sobe na tela e o tomate (ou a pipoca) só aparece quando ele para.
func _tomate(qual: String) -> void:
	var t := Tomate.de(m, f)
	var v: int = t.pct if qual == "critica" else t.pip
	var ic := Tomatometro.icone(t.estado if qual == "critica" else Tomate.pipoca(t.pip), 72)
	var num := Ui.tit("0%", 62)
	_placar.add_child(Ui.linha([ic, Ui.coluna([num, Ui.rot("Tomatômetro" if qual == "critica" else "Pipocômetro", 15, Ui.CINZA, true)], 0)], 10))
	conta(num, v, func(x): return "%d%%" % int(x))
	ic.modulate.a = 0.0
	ic.pivot_offset = Vector2(36, 36)
	ic.scale = Vector2(1.7, 1.7)
	var tw := create_tween()
	tw.tween_interval(1.1)
	tw.tween_property(ic, "modulate:a", 1.0, 0.12)
	tw.parallel().tween_property(ic, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK)


func _publico() -> void:
	_tomate("publico")
	var seg := []
	for s in f.seg: seg.append([Banco.mercado.segmentos[s].nome, f.seg[s], Ui.cor_nota(f.seg[s]).darkened(0.1)])
	seg.sort_custom(func(a, b): return a[1] > b[1])
	mostra(Ui.coluna([Ui.rot(_saida(), 19, Ui.TINTA, true, true), Tela.secao("Quem gostou", Grafico.barras(seg, {"max": 100.0, "nome": 104, "num": 30, "fmt": func(v): return str(int(round(v)))}))], 14), corpo)
	create_tween().tween_property(cena, "modulate", Color.WHITE, 0.8)
	enquadra(18.5, 17.5, 3.4, 1.42)
	for g in fas: if is_instance_valid(g): g.faz("celebra" if f.publico_nota >= 72 and g.pose != "aplaude" else ("aplaude" if f.publico_nota >= 50 else "parado"), g.olha)
	som("prato", -12.0)
	if f.publico_nota >= 50: Sons.toque("aplauso", 0.9 if f.publico_nota >= 72 else 0.45, "Cena")


func _saida() -> String:
	var v: float = f.publico_nota
	if v >= 80: return "A plateia aplaudiu de pé até o último crédito."
	if v >= 66: return "Saíram sorrindo e já combinando de voltar com alguém."
	if v >= 50: return "Aplausos educados. Metade gostou, metade olhou o relógio."
	return "Muita gente saiu antes dos créditos."


func _bilheteria() -> void:
	var renda: float = f.semanas_bil[0] if f.semanas_bil else 0.0
	var num := Ui.tit("0", 76, Ui.AMARELO)
	conta(num, renda, func(v): return m.dinheiro(v), 2.2)
	var c := Ui.coluna([num, Ui.rot("na primeira semana, no mundo todo", 15, Ui.CINZA)], 0)
	var l := Ui.coluna([c], 12)
	var par: Array = Rivais.parada(m, m.semana, 10)
	var eu := -1
	for i in par.size(): if par[i].obra.id == f.id: eu = i
	if eu >= 0: l.add_child(Ui.rot("%dº lugar entre os mais vistos da semana" % (eu + 1), 20, Ui.BOM if eu < 3 else Ui.TINTA, true, true))
	var custo := Producao.custo_total(f)
	if custo > 0: l.add_child(Ui.rot("Já rendeu nas salas %d%% do que custou para fazer (%s)." % [int(round(renda / custo * 100.0)), m.dinheiro(custo)], 16, Ui.CINZA, false, true))
	var li := Ui.coluna([], 3)
	for i in par.size():
		if i >= (5 if eu < 5 else 4) and i != eu: continue
		var x: Dictionary = par[i]
		li.add_child(Pecas.obra(m, x.obra, jogo, m.dinheiro(x.renda) if x.has("renda") else "", Ui.tit("%dº" % (i + 1), 24, Ui.AMARELO if i == eu else Ui.CINZA), 30.0, func(): pass))
	l.add_child(Tela.secao("Mais vistos da semana", li))
	mostra(l, corpo)
	acorde([0, 4, 7, 12] if eu >= 0 and eu < 3 else [0, 7], "metais" if eu >= 0 and eu < 3 else "cordas", -12.0)
	if eu == 0: brilho.confete(Vector2(560, 0), 120)


func fim() -> void:
	if acabou: return
	if _placar.get_child_count() == 0: _tomate("critica")
	if _placar.get_child_count() == 1: _publico()
	_bilheteria()
	super()


func saidas() -> Array:
	return [Ui.bot("Ver as críticas e a conta", func(): jogo.filme_sel = f.id; jogo.estado("filmes").aba = "balanco"; fecha("filmes")), Ui.espaco(), Ui.bot("Continuar", fecha, true)]


func _process(dt: float) -> void:
	super(dt)
	for i in brilho.fachos.size(): brilho.fachos[i][0] = na_tela([13.7, 27.7][i], 25.1, 1.5)
	flash_forte = maxf(0.0, flash_forte - dt)
	if flash_forte > 0.0 and randf() < dt * 16.0:
		var g: Figurante = fotografos[randi() % fotografos.size()]
		brilho.flash(na_tela(g.gx, g.gy, 1.7))
		Sons.toque_raro("flash", 0.5, 0.22, "Cena")


# ---------------------------------------------------------------- desenho

static func _rua(i: Iso) -> void:
	i.mat = "calcada"
	i.topo(-8, -4, 52, 42, 0, Color("8f8a86"))
	for x in range(-8, 52, 2): i.topo(x, 12, x + 0.06, 25, 0, Color("7f7a77"))
	for y in range(12, 25, 2): i.topo(-8, y, 52, y + 0.06, 0, Color("7f7a77"))
	i.topo(-8, 25, 52, 25.35, 0, Color("c4beb4"))
	i.mat = "asfalto"
	i.topo(-8, 25.35, 52, 34, 0, Color("55585f"))
	i.mat = "faixa"
	for x in range(-8, 52, 4): i.topo(x, 29.4, x + 2.0, 29.65, 0, Color("d8cfa0"))
	i.mat = "calcada"
	i.topo(-8, 34, 52, 42, 0, Color("8f8a86"))
	i.mat = "feltro"
	i.topo(18.1, 12, 22.1, 25.3, 0, Color("6e1020"))
	i.topo(18.3, 12, 21.9, 25.3, 0, Color("b3162f"))
	for y in range(12, 25): i.topo(18.3, y, 21.9, y + 0.12, 0, Color("a01229"))


static func _vizinho(i: Iso, q: Array) -> void:
	var c := Color(q[5])
	i.caixa(0, 0, 0, q[2], q[3], q[4], c)
	i.caixa(-0.15, -0.15, q[4], q[2] + 0.3, q[3] + 0.3, 0.4, c.lightened(0.15))
	i.na_y(0, q[3], q[4])
	for a in int(q[2] / 2.4):
		for b in int(q[4] / 3.0): i.janela(0.9 + a * 2.4, 0.9 + b * 3.0, 1.2, 1.7, (a * 5 + b * 3) % 4 != 0)
	i.s.fecha()


static func _cordao(i: Iso) -> void:
	for y in [0.1, 2.3]:
		i.cilindro(0.15, y, 0, 0.16, 0.06, Color("a57b28")); i.cilindro(0.15, y, 0, 0.05, 0.95, Color("e0b64a"), Color("fff0b8"))
	var pts := []
	for k in 9: pts.append(i.p(0.15, 0.1 + 2.2 * k / 8.0, 0.86 - sin(PI * k / 8.0) * 0.3))
	i.s.traco(Svg.curva(pts), Color("8e1428"), 0.09 * i.e)


static func _limusine(i: Iso) -> void:
	if i.geo or i.noite:
		i.carro(0, 0, Color("16181f"), true, "limusine")
		return
	i.sombra(0, 0, 7.4, 2.0, 1.2)
	var c := Color("16181f")
	i.caixa(0, 0, 0.35, 7.4, 2.0, 0.75, c); i.caixa(1.3, 0.15, 1.1, 5.0, 1.7, 0.6, Color("2b3342"), c.lightened(0.12))
	i.na_y(1.3, 1.85, 1.7)
	for k in 4: i.r2(0.15 + k * 1.2, 0.08, 1.05, 0.44, Color("6f8aa3"))
	i.s.fecha()
	for x in [1.2, 6.1]:
		i.na_y(x, 2.02, 0.62)
		i.s.pinta(Svg.oval(Vector2(0, 0.3) * i.e, 0.36 * i.e, 0.36 * i.e), Color("0c0d10")); i.s.pinta(Svg.oval(Vector2(0, 0.3) * i.e, 0.18 * i.e, 0.18 * i.e), Color("b9c0c9"))
		i.s.fecha()
	if i.noite: i.s.forma(Svg.oval(i.p(8.6, 1.0), 1.8 * i.e, 0.9 * i.e), i.s.radial(i.p(8.6, 1.0), 1.8 * i.e, [[0.0, Color(1, 0.95, 0.75, 0.7)], [1.0, Color(1, 0.9, 0.6, 0.0)]]))
