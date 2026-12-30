class_name Camarim
extends RefCounted
## A mesa de elenco tem quatro listas e uma página por intérprete.
const CREME := Color("f0e3c7")
static var PAPEL: Color:
	get: return Ui.sup("25252b")
const COBRE := Color("e5b88d")
const ABAS := [["companhia", "Em atividade"], ["prazos", "Compromissos"], ["contatos", "Conversas"], ["memorial", "Memorial"]]


static func abrir(jogo: Node) -> void:
	jogo.pessoa_sel = ""
	jogo.escalando = {}
	jogo.estado("elenco").oficio = "camarim"
	jogo.ir("elenco")


static func topo(t: Tela) -> Control:
	return Ui.linha([Ui.bot("Buscar elenco", func():
		t.est.oficio = "ator"
		t.jogo.atualizar()), t.abas("sala", ABAS, "companhia")], 14)


static func listar(t: Tela) -> Control:
	var m := t.m
	var sala: String = t.est.get("sala", "companhia")
	var ids := []
	match sala:
		"prazos": ids = m.trajetos.prazos.keys()
		"memorial": ids = m.trajetos.memorial.duplicate()
		"contatos": ids = m.novatos.keys().filter(func(x): return m.vivo(x).has("conversas"))
		_: ids = m.novatos.keys().filter(func(x): return Trajetoria.pode_conversar(m, x) and int(m.novatos[x].bits) & 1)
	var col := Ui.coluna([], 14)
	var ordens := [["retrato", "Destaques"], ["pop", "Popularidade"], ["rep", "Reputação"], ["rel", "Relação com a casa"], ["jovem", "Mais jovens"]]
	var ordem: String = t.est.get("ordem_sala", "retrato")
	var selo := Ui.rot("CADERNO DE ELENCO     /     %s     •     %d NOMES" % [m.ano(), ids.size()], 14, COBRE, true)
	var linha := Ui.linha([Ui.cresce(selo)], 14)
	if sala == "companhia":
		var valores := {}
		for id in ids:
			match ordem:
				"pop": valores[id] = Trajetoria.popularidade(m, id)
				"rep": valores[id] = Trajetoria.reputacao(m, id)
				"rel": valores[id] = m.vivo(id).rel
				"jovem": valores[id] = -Elenco.idade(m, id)
				_: valores[id] = (80 if id in m.favoritos else 0) + 0.42 * Trajetoria.popularidade(m, id) + 0.58 * Trajetoria.reputacao(m, id)
		ids.sort_custom(func(a, b): return valores[a] > valores[b])
		linha.add_child(Ui.escolha(ordens, ordem, func(v): t.muda("ordem_sala", v), 14))
	elif sala == "prazos": ids.sort_custom(func(a, b): return m.trajetos.prazos[a].ate < m.trajetos.prazos[b].ate)
	elif sala == "contatos": ids.sort_custom(func(a, b): return m.vivo(a).conversas[0].s > m.vivo(b).conversas[0].s)
	col.add_child(linha)
	var texto: String = {"companhia": "Escolha um intérprete fictício para conversar, testar em câmera ou negociar um papel.",
		"prazos": "Dê sinal verde ao filme ou inicie o piloto até a data combinada. A escalação por si só não cumpre o compromisso.",
		"memorial": "Carreiras encerradas por falecimento. Os registros históricos incluem os artistas acompanhados pela sua produtora.",
		"contatos": "As conversas mais recentes aparecem primeiro. Cada pessoa se lembra do que ficou combinado."}[sala]
	col.add_child(Ui.rot(texto, 16, Ui.CINZA, false, true))
	if ids.is_empty():
		col.add_child(Tela.vazio({"memorial": "Nenhum registro até aqui", "prazos": "Nenhum papel prometido", "contatos": "Sem conversas ainda"}.get(sala, "Nenhum nome em atividade"), "As próximas entradas aparecerão aqui ao longo da carreira."))
		return col
	var g := Ui.fluxo([], 14)
	g.add_theme_constant_override("v_separation", 18)
	var limite := int(t.est.get("n_" + sala, 42))
	for id in ids.slice(0, limite): g.add_child(_cartao(t, id, sala))
	var lista := Ui.coluna([g], 15)
	if ids.size() > limite: lista.add_child(Ui.bot("Mais nomes", func(): t.muda("n_" + sala, limite + 42)))
	col.add_child(Ui.enche(Tela.rola("camarim_" + sala, lista)))
	return col


static func _cartao(t: Tela, id: String, sala: String) -> Control:
	var m := t.m
	var p := m.pessoa(id)
	var w := 174 if Ui.cel else 198      # no celular cabem dois por linha
	var foto := Retrato.novo(m, id, w, roundi(w * 1.14))
	var nome := Ui.corta(Ui.tit(p.nome, 28, CREME))
	nome.tooltip_text = p.nome
	var base := Ui.coluna([foto], 2)
	var anos := "%d anos" % Elenco.idade(m, id)
	if Trajetoria.morte(m, id): anos = "%d a %d" % [p.nasc, p.morte]
	var local := Ui.linha([Bandeira.no(p.pais, 13), Ui.cresce(Ui.corta(Ui.rot(Banco.pais(p.pais) + "  ·  " + anos, 13, Ui.CINZA)))], 6)
	var info := Ui.coluna([nome, local], 4)
	if m.trajetos.prazos.has(id):
		var pr: Dictionary = m.trajetos.prazos[id]
		info.add_child(Ui.rot(("Principal" if pr.tipo == "principal" else "Elenco") + " até " + m.data_curta(pr.ate), 13, COBRE, true))
	elif sala == "contatos":
		info.add_child(Ui.rot(m.data_curta(m.vivo(id).conversas[0].s) + "   ·   Relação %+.0f" % m.vivo(id).rel, 13, COBRE))
	elif sala == "memorial":
		info.add_child(Ui.rot("Ficção" if p.ficticio else "Arquivo histórico", 14, COBRE))
	else:
		info.add_child(Ui.rot("Reputação %d   Público %d" % [roundi(Trajetoria.reputacao(m, id)), roundi(Trajetoria.popularidade(m, id))], 13, Ui.destaque, true, Ui.cel))
	base.add_child(Ui.margem(info, 9, 5, 9, 10))
	var acao := func():
		t.est.ficha = "conversa" if Trajetoria.pode_conversar(m, id) else "trajeto"
		t.jogo.abrir_pessoa(id)
	return Ui.clicavel(Ui.larg(base, w), acao, false, 3, Ui.PAINEL)


static func indicadores(m: Mundo, id: String) -> Control:
	var e := m.vivo(id)
	var l := Ui.linha([], 20)
	for x in [["Reputação", "%.0f" % Trajetoria.reputacao(m, id), "Qualidade dos trabalhos e reconhecimento do júri", CREME],
			["Popularidade", "%.0f" % Trajetoria.popularidade(m, id), "Fama somada à repercussão recente, que diminui com o tempo", Ui.destaque],
			["Relação", "%+.0f" % e.rel, "Confiança no estúdio, de −100 a +100", Ui.BOM if e.rel >= 0 else Ui.RUIM],
			["Prêmios", str(Elenco.premios_ate(m, id).size()), "Vitórias registradas até esta data", COBRE]]:
		var a := Ui.coluna([Ui.tit(x[1], 36, x[3]), Ui.rot(x[0], 14, Ui.CINZA)], 0)
		a.tooltip_text = x[2]
		l.add_child(Ui.cresce(a))
	return Ui.painel(l, 12, Ui.PAINEL)


static func conversa(t: Tela, id: String) -> Control:
	var m := t.m
	var p := m.pessoa(id)
	var e := m.vivo(id)
	var meio := Ui.coluna([indicadores(m, id)], 14)
	var lista := Ui.coluna([], 12)
	var pr: Dictionary = m.trajetos.prazos.get(id, {})
	var historico: Array = e.get("conversas", [])
	var destaque := Ui.coluna([Ui.rot("CAMARIM     /     " + m.data_curta(m.semana).to_upper(), 13, COBRE, true)], 9)
	if historico and (m.semana == historico[0].s or m.semana < int(e.get("voltar", 0))):
		destaque.add_child(Ui.rot(historico[0].eu, 15, Ui.CINZA, false, true))
		destaque.add_child(Ui.rot("“%s”" % historico[0].fala, 21, CREME, false, true))
	else:
		destaque.add_child(Ui.rot("“%s”" % Trajetoria.convite(m, id), 21, CREME, false, true))
	lista.add_child(Ui.painel(destaque, 18, PAPEL))
	if e.get("testado", false):
		lista.add_child(Ui.bot("Rever a prova de câmera", func(): t.muda("ficha", "ensaio")))
	if pr:
		var pedido := "o papel principal" if pr.tipo == "principal" else "um papel no elenco"
		lista.add_child(Ui.rot("Você prometeu %s. Dê sinal verde ao filme ou inicie o piloto até %s." % [pedido, m.data_txt(pr.ate)], 17, COBRE, true, true))
	elif m.semana < int(e.get("voltar", 0)):
		lista.add_child(Ui.rot("Próxima reunião a partir de " + m.data_txt(e.voltar) + ".", 16, Ui.CINZA))
	else:
		lista.add_child(Ui.rot("SUA RESPOSTA", 13, Ui.destaque, true))
		for op in Trajetoria.opcoes(m, id):
			var sem_caixa: bool = op[0] == "teste" and m.estudio.caixa < Olheiros.custo_teste(m)
			var escolhe := func():
				if Trajetoria.responder(m, id, op[0]):
					m.salvar()
					t.jogo.atualizar()
			var resposta := Ui.coluna([Ui.rot(op[1], 16, Ui.TINTA, true, true), Ui.rot(op[2] + (" · Sem verba" if sem_caixa else ""), 14, Ui.CINZA, false, true)], 5)
			if sem_caixa: lista.add_child(Ui.painel(resposta, 11))
			else: lista.add_child(Ui.clicavel(resposta, escolhe, false, 11, Ui.PAINEL))
	if historico:
		lista.add_child(Ui.tit("Caderno de conversas", 29, CREME))
		for h in historico:
			lista.add_child(Ui.rot("%s    ·    relação %+.0f" % [m.data_curta(h.s), h.efeito], 14, Ui.destaque))
			lista.add_child(Ui.rot("Você   " + h.eu, 15, Ui.CINZA, false, true))
			lista.add_child(Ui.rot("%s   %s" % [p.nome, h.fala], 16, Ui.TINTA, false, true))
			lista.add_child(Ui.separador())
	meio.add_child(Ui.enche(Tela.rola("conversa_" + id, lista)))
	return meio


## Os três quadros usam a mesma ficha física. Interpretar outra idade aqui não muda a partida.
static func prova(t: Tela, id: String) -> Control:
	var m := t.m
	var p := m.pessoa(id)
	var raiz := Ui.coluna([], 15)
	var modo: String = t.est.get("ensaio_modo", "expressoes")
	var luz: String = t.est.get("ensaio_luz", "retrato")
	var tipo := Ui.escolha([["expressoes", "Expressões"], ["idade", "Idades"], ["giro", "Ângulos"]], modo, func(x): t.muda("ensaio_modo", x))
	var luzes := Ui.escolha([["retrato", "Estúdio"], ["drama", "Drama"], ["noite", "Noite"], ["quente", "Âmbar"], ["terror", "Terror"]], luz, func(x): t.muda("ensaio_luz", x), 14)
	raiz.add_child(Ui.linha([tipo, Ui.espaco(), luzes]))
	var quadros := Ui.linha([], 12)
	var idades := [22, 45, 74]
	var nomes := ["A notícia", "A ficha cai", "O alívio"] if modo == "expressoes" else (["22 anos", "45 anos", "74 anos"] if modo == "idade" else ["Esquerda", "De frente", "Direita"])
	for i in 3:
		var opt := {"expr": "neutro", "luz_teste": luz, "roupa": m.roupa_de(p, m.ano())}
		if modo == "idade": opt.ano = int(p.nasc) + idades[i]
		if modo == "giro": opt.giro_teste = [-27, 0, 27][i]
		if modo == "expressoes": opt.expr = ["surpresa", "tristeza", "riso"][i]
		var figura := Retrato.novo(m, id, 206, 236, opt)
		figura.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		figura.size_flags_vertical = Control.SIZE_EXPAND_FILL
		var item := Ui.coluna([figura, Ui.rot("0%d     %s" % [i + 1, nomes[i]], 16, CREME, true)], 8)
		quadros.add_child(Ui.enche(item))
	quadros.custom_minimum_size.y = 312
	raiz.add_child(quadros)
	var visto := Elenco.talento_visto(m, id)
	var lo := maxi(1, roundi(visto.v) - int(visto.margem))
	var hi := mini(99, roundi(visto.v) + int(visto.margem))
	var nota := Ui.tit("Talento estimado   %d a %d" % [lo, hi], 28, CREME)
	raiz.add_child(nota)
	if m.vivo(id).get("testado", false):
		raiz.add_child(Ui.rot("Teste realizado. A estimativa do olheiro já leva em conta a leitura.", 16, Ui.BOM))
	else:
		var custo := Olheiros.custo_teste(m)
		var teste := Ui.bot("Pedir avaliação   ·   " + m.dinheiro(custo), func():
			if Olheiros.testar(m, id):
				m.salvar()
				t.jogo.atualizar(), true)
		teste.disabled = m.estudio.caixa < custo
		raiz.add_child(Ui.linha([teste, Ui.cresce(Ui.rot("A avaliação reduz a incerteza do olheiro. Comparar os quadros é grátis.", 15, Ui.CINZA, false, true))], 16))
	return Tela.rola("prova_" + id, raiz)


static func linha(t: Tela, id: String) -> Control:
	var m := t.m
	var v := m.vivo(id)
	var c := Ui.coluna([indicadores(m, id)], 14)
	var marcos: Array = v.get("trajeto", {}).values()
	if marcos.size() > 1:
		var series := []
		for k in ["rep", "pop"]:
			var pontos := []
			for x in marcos:
				if pontos and pontos[-1][0] == x.s: pontos.pop_back()
				pontos.append([x.s, x[k]])
			if pontos.size() >= 2: series.append({"nome": "Reputação" if k == "rep" else "Popularidade", "v": pontos, "cor": CREME if k == "rep" else Ui.destaque})
		if series: c.add_child(Grafico.linha(series, {"alt": 152, "min": 0.0, "max": 100.0, "fmt": func(x): return str(int(x)), "fmt_x": func(x): return m.data_curta(int(x))}))
	if Trajetoria.morte(m, id): c.add_child(Ui.tit("Em memória   ·   %d a %d" % [m.pessoa(id).nasc, m.pessoa(id).morte], 32, CREME))
	c.add_child(Ui.rot("A crítica e os júris influenciam a reputação. A resposta do público afeta a popularidade e o cachê. As notas representam a simulação.", 15, Ui.CINZA, false, true))
	marcos.reverse()
	for x in marcos:
		var item := Ui.coluna([Ui.rot(m.data_curta(x.s), 14, COBRE), Ui.rot(x.texto, 18, CREME, true, true), Ui.rot("Reputação %+.1f     Popularidade %+.1f" % [x.dr, x.dp], 14, Ui.destaque)], 4)
		if x.obra != "" and m.obra(x.obra): c.add_child(Ui.clicavel(item, t.jogo.abrir_obra.bind(x.obra), false, 10, Ui.PAINEL))
		else: c.add_child(Ui.painel(item, 10))
	if not marcos: c.add_child(Ui.rot("Acompanhe as próximas estreias e indicações aqui. Os créditos anteriores estão na filmografia.", 16, CREME, false, true))
	c.add_child(Ui.bot("Ver filmografia", func(): t.muda("ficha", "filmes")))
	return Tela.rola("linha", c)
