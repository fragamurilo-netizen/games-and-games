extends Tela
## Estrelato: quem está subindo, a escada da fama com todo mundo que o jogo inventou e o plano de carreira de quem é da casa.

const COR_DEGRAU := ["7f8794", "62b8d9", "5fbf8f", "a7c95a", "f0b429", "ef7d3c", "e0523f"]


func topo() -> Control:
	return abas("aba", [["alta", "Em alta"], ["escada", "Escada da fama"], ["plano", "Plano de fama (%d)" % _da_casa().size()]], "alta")


func monta() -> Control:
	match est.get("aba", "alta"):
		"escada": return _escada()
		"plano": return _plano()
	return _alta()


func _cor(id: String) -> Color:
	return Color(COR_DEGRAU[Estrelato.degrau(m.fama(id))])


## Quanto a fama mexeu, com seta de cor. A palavra acompanha o número para não depender da cor.
func _mexeu(v: float) -> Control:
	return Ui.rot("%s no ano" % Ui.sinal(snappedf(v, 1.0)) if absf(v) >= 0.5 else "estável", 14, Ui.BOM if v >= 0.5 else (Ui.RUIM if v <= -0.5 else Ui.CINZA), true)


func _cartoes(ids: Array, sub: Callable, larg := 148.0) -> Control:
	var g := Ui.fluxo([], 12)
	for id in ids:
		var c := Pecas.cartao(m, id, _abre.bind(id), {"w": larg, "sub": sub.call(id)})
		g.add_child(c)
	Pecas.enche_fila(g, larg)
	return g


func _abre(id: String) -> void:
	jogo.abrir_pessoa(id)


# ---------------------------------------------------------------- em alta

func _alta() -> Control:
	var esq := Ui.coluna([], 22)
	var topo_ := Estrelato.em_alta(m, 1)
	if topo_: esq.add_child(_destaque(topo_[0]))
	var alta := Estrelato.em_alta(m, 13).slice(1)
	if alta: esq.add_child(secao("Subindo agora", _cartoes(alta, func(id): return "%s · %s" % [Estrelato.nome_degrau(m, id), Ui.sinal(snappedf(Estrelato.variacao(m, id), 1.0))])))
	var ap := Estrelato.apostas(m, 10)
	if ap: esq.add_child(secao("Quase ninguém conhece ainda", Ui.coluna([Ui.rot("Os nomes pequenos que o seu departamento de elenco acha grandes. A leitura pode errar.", 15, Ui.CINZA, false, true), _cartoes(ap, func(id): return "talento perto de %d" % int(Elenco.talento_visto(m, id).v))], 8)))
	if topo_.is_empty(): esq.add_child(Ui.rot("O primeiro ano está começando. As subidas e quedas aparecem conforme a carreira de cada um anda.", 16, Ui.CINZA, false, true))
	var dir := Ui.coluna([], 20)
	var r := Ui.coluna([], 4)
	var tops := Estrelato.inventados(m)
	tops.sort_custom(func(a, b): return m.fama(a) > m.fama(b))
	for i in mini(10, tops.size()):
		var id: String = tops[i]
		r.add_child(Pecas.pessoa(m, id, jogo, "%s, fama %d" % [Estrelato.nome_degrau(m, id), int(m.fama(id))], Ui.tit(str(i + 1), 26, Ui.AMARELO if i < 3 else Ui.CINZA), 42, false, _abre.bind(id)))
	dir.add_child(secao("As maiores estrelas inventadas", r))
	var cr := Estrelato.crias(m)
	var c2 := Ui.coluna([], 4)
	for id in cr: c2.add_child(Pecas.pessoa(m, id, jogo, "fama %d antes do seu filme, %d hoje" % [int(m.vivo(id).fama_antes), int(m.fama(id))], null, 42, false, _abre.bind(id)))
	if cr.is_empty(): c2.add_child(Ui.rot("Dê um papel a um nome pequeno. Se o público gostar, ele aparece aqui com o tamanho do salto.", 15, Ui.CINZA, false, true))
	dir.add_child(secao("Estrelas que você fez", c2))
	return Ui.linha([Ui.enche(rola("alta", esq)), lateral(rola("alta_lado", dir), 380)], 26)


func _destaque(id: String) -> Control:
	var p := m.pessoa(id)
	var v := Estrelato.variacao(m, id)
	var tx := Ui.coluna([Ui.fixa(Ui.rot("A SUBIDA DO ANO", 14, Ui.AMARELO, true), Ui.AMARELO), Ui.fixa(Ui.tit(p.nome, 54)),
		Ui.linha([Bandeira.no(p.pais, 15), Ui.fixa(Ui.rot("%s, %d anos" % [Banco.pais(p.pais), Elenco.idade(m, id)], 16), Color("d5dbe4"))], 8),
		Ui.fixa(Ui.rot("Saiu de %d para %d de fama e agora é %s." % [int(m.fama(id) - v), int(m.fama(id)), Estrelato.nome_degrau(m, id).to_lower()], 17, Ui.CLARO, false, true))], 6)
	var bs := Ui.linha([Ui.bot("Abrir a ficha", _abre.bind(id), true)], 8)
	tx.add_child(bs)
	Ui.cresce(tx)
	tx.size_flags_vertical = SIZE_SHRINK_CENTER
	var cv: Array = p.get("curva", []).duplicate()
	cv.append([m.ano() + 1 if cv and cv[-1][0] == m.ano() else m.ano(), m.fama(id)])
	return Ui.painel(Ui.linha([Retrato.novo(m, id, 176, 214, {"expr": "sorriso", "cor": _cor(id).darkened(0.35)}), tx], 24), 16, Color("171b24"))


# ---------------------------------------------------------------- escada

func _escada() -> Control:
	var todos := Estrelato.inventados(m, est.get("quem", "atores") == "atores")
	var por := []
	for i in Estrelato.DEGRAUS.size(): por.append([])
	todos.sort_custom(func(a, b): return m.fama(a) > m.fama(b))
	for id in todos: por[Estrelato.degrau(m.fama(id))].append(id)
	var c := Ui.coluna([], 10)
	for i in range(Estrelato.DEGRAUS.size() - 1, -1, -1):
		var d: Array = Estrelato.DEGRAUS[i]
		var cor := Color(COR_DEGRAU[i])
		var marca_ := ColorRect.new()
		marca_.color = cor
		marca_.custom_minimum_size = Vector2(6, 0)
		var tx := Ui.larg(Ui.coluna([Ui.tit(d[2], 30), Ui.rot("fama a partir de %d" % int(d[0]) if i else "fama abaixo de 15", 14, Ui.CINZA), Ui.rot(d[3], 15, Ui.TINTA, false, true)], 2), 300)
		var fila := Ui.linha([], 6)
		for id in por[i].slice(0, 9):
			var b := Ui.clicavel(Retrato.novo(m, id, 62, 78), _abre.bind(id), false, 3, Ui.PAINEL2)
			b.tooltip_text = "%s, fama %d" % [m.pessoa(id).nome, int(m.fama(id))]
			fila.add_child(b)
		if por[i].is_empty(): fila.add_child(Ui.rot("Ninguém chegou aqui ainda.", 15, Ui.CINZA))
		var n := Pecas.numero(str(por[i].size()), "pessoa" if por[i].size() == 1 else "pessoas", Ui.TINTA, 32)
		n.custom_minimum_size.x = 70
		c.add_child(Ui.painel(Ui.linha([marca_, tx, n, Ui.cresce(fila)], 16), 10, Ui.PAINEL))
	var quem := Ui.escolha([["atores", "Elenco"], ["todos", "Elenco e equipe"]], est.get("quem", "atores"), func(v): muda("quem", v))
	return Ui.coluna([Ui.linha([Ui.cresce(Ui.rot("Só personagens inventados pelo jogo, todos adultos. Cada um faz a própria carreira, mesmo longe do seu estúdio.", 16, Ui.CINZA, false, true)), quem], 16), Ui.enche(rola("escada", c))], 12)


# ---------------------------------------------------------------- plano de fama

func _da_casa() -> Array:
	var v := m.novatos.keys().filter(func(id): return Estrelato.pode_promover(m, id))
	v.sort_custom(func(a, b): return m.fama(a) > m.fama(b))
	v.erase(Fundador.ID)
	if m.novatos.has(Fundador.ID): v.push_front(Fundador.ID)
	return v


func _plano() -> Control:
	var v := _da_casa()
	if v.is_empty(): return vazio("Ninguém para promover ainda", "Contrate alguém na Casa de talentos ou escale um personagem inventado em um filme seu. Depois, monte aqui o caminho até o estrelato.", Ui.bot("Ver quem está em alta", func(): muda("aba", "alta"), true))
	var id: String = est.get("alvo", v[0])
	if id not in v: id = v[0]
	var lista := Ui.coluna([], 4)
	for x in v.slice(0, 60): lista.add_child(Pecas.pessoa(m, x, jogo, "%s, fama %d" % [Estrelato.nome_degrau(m, x), int(m.fama(x))], null, 44, x == id, func(): muda("alvo", x)))
	return mestre("alvo", rola("plano_lista", lista), rola("plano", painel(self, id)), 320)


## Retrato, degraus e ações. A ficha da pessoa usa o mesmo painel.
static func painel(t: Tela, id: String) -> Control:
	var m: Mundo = t.m
	var p := m.pessoa(id)
	var fama := m.fama(id)
	var d := Estrelato.degrau(fama)
	var cab := Ui.linha([Retrato.novo(m, id, 150, 186)], 20)
	var tx := Ui.coluna([Ui.tit(p.nome, 46), Ui.rot("%s, fama %d" % [Estrelato.nome_degrau(m, id), int(fama)], 18, Ui.TINTA, true)], 4)
	tx.add_child(_degraus(fama))
	if d < Estrelato.DEGRAUS.size() - 1: tx.add_child(Ui.rot("Faltam %d pontos para virar %s. %s" % [ceili(Estrelato.DEGRAUS[d + 1][0] - fama), String(Estrelato.DEGRAUS[d + 1][1 if p.sexo == "F" else 2]).to_lower(), "Filme que o público ama vale mais que qualquer campanha."], 15, Ui.CINZA, false, true))
	tx.size_flags_vertical = SIZE_SHRINK_CENTER
	cab.add_child(Ui.cresce(tx))
	var c := Ui.coluna([cab], 18)
	var aviso: String = t.est.get("plano_msg|" + id, "")
	if aviso: c.add_child(Ui.painel(Pecas.corpo_icone("megafone", aviso, Ui.TINTA, 16), 12, Ui.PAINEL2))
	var g := Ui.grade(2, [], 10)
	for k in Estrelato.ACOES:
		var a: Array = Estrelato.ACOES[k]
		if m.ano() < int(a[4]): continue
		var veto := Estrelato.veto(m, id, k)
		var b := Ui.bot(m.dinheiro(Estrelato.custo(m, k)) if veto == "" else veto, func():
			t.est["plano_msg|" + id] = Estrelato.promover(m, id, k)
			m.salvar()
			t.jogo.atualizar(), veto == "")
		b.disabled = veto != ""
		b.size_flags_horizontal = SIZE_SHRINK_BEGIN
		var corpo := Ui.coluna([Ui.rot(a[0], 18, Ui.TINTA, true), Ui.rot(a[1], 14, Ui.CINZA, false, true), b], 6)
		g.add_child(Ui.cresce(Ui.painel(Ui.linha([Icone.no(a[5], 26, Ui.destaque), Ui.cresce(corpo)], 12), 12, Ui.PAINEL)))
	c.add_child(Tela.secao("Plano de fama", Ui.coluna([Ui.rot("Um passo a cada dez semanas. Imagem cansa.", 15, Ui.CINZA), g], 8)))
	var cv: Array = p.get("curva", []).duplicate()
	cv.append([m.ano() + 1 if cv and cv[-1][0] == m.ano() else m.ano(), fama])
	if cv.size() > 2: c.add_child(Tela.secao("Fama ano a ano", Grafico.linha([{"nome": p.nome, "v": cv, "cor": Grafico.SERIE[3]}], {"alt": 160, "min": 0.0, "max": 100.0, "area": true, "fmt": func(v): return str(int(v))})))
	return c


static func _degraus(fama: float) -> Control:
	var x := Control.new()
	x.custom_minimum_size = Vector2(300, 40)
	x.draw.connect(func():
		var n: int = Estrelato.DEGRAUS.size()
		var w := x.size.x / n
		var d := Estrelato.degrau(fama)
		for i in n:
			var r := Rect2(i * w, 6, w - 4, 10)
			x.draw_rect(r, Ui.CAMPO)
			var k := 1.0 if i < d else (Estrelato.caminho(fama) if i == d else 0.0)
			x.draw_rect(Rect2(r.position, Vector2(r.size.x * k, 10)), Color(COR_DEGRAU[i]))
			x.draw_string(Ui.texto, Vector2(i * w, 34), Fala.t(Estrelato.DEGRAUS[i][2]), HORIZONTAL_ALIGNMENT_LEFT, w - 4, 12, Ui.TINTA if i == d else Ui.CINZA))
	return x
