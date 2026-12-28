extends RefCounted
## Ferramentas de linha de comando: godot --headless --path claquete -- --tool=teste | balanco | fotos

var falhas := 0
var feitos := 0


func ok(cond: bool, nome: String) -> void:
	feitos += 1
	if not cond:
		falhas += 1
		print("FALHOU: ", nome)


func rodar(nome: String, args: Dictionary, raiz: Node) -> int:
	match nome:
		"teste": return teste()
		"balanco": return balanco(args)
		"arte": return load("res://scripts/ferramentas/arte.gd").new().rodar(args)
		"cena": return await load("res://scripts/ferramentas/cena.gd").new().rodar(raiz, args)
		"fotos": return await load("res://scripts/ferramentas/fotos.gd").new().rodar(raiz, args)
	print("Ferramenta desconhecida: ", nome)
	return 2


func teste() -> int:
	# Mesma semente, mesma história: base para reproduzir qualquer erro relatado.
	var a := _partida(7, 60)
	var b := _partida(7, 60)
	ok(is_equal_approx(a.estudio.caixa, b.estudio.caixa) and a.contador == b.contador, "partidas com a mesma semente são iguais")
	# Salvar no meio não pode mudar o futuro.
	a.salvar("teste")
	var c := Mundo.abrir("teste")
	var ra := Robo.new(a)
	var rc := Robo.new(c)
	for i in 30:
		ra.semana(); a.avancar()
		rc.semana(); c.avancar()
	ok(is_equal_approx(a.estudio.caixa, c.estudio.caixa), "partida salva continua igual à original")
	DirAccess.remove_absolute(Mundo.PASTA + "/teste.sav")

	var m := Mundo.novo("Teste", "medio", 3)
	ok(m.filmes.values().any(func(f): return f.fase == "catalogo"), "o mundo já tem filmes antigos no começo")
	ok(m.semana == 52 and m.ano() == 2027, "começa em janeiro de 2027")
	var antes: float = m.estudio.caixa
	var r: Dictionary = m.roteiros[0]
	var f := m.comprar_roteiro(r.id)
	ok(is_equal_approx(m.estudio.caixa, antes - r.preco), "comprar roteiro desconta o preço")
	ok(not m.sinal_verde(f), "sem elenco não há sinal verde")
	var astro := ""
	for id in m.vivos:
		if Elenco.serve(m, id, f.papeis[0]) and Elenco.livre(m, id) and Elenco.avaliar(m, id, f, f.papeis[0]).aceita_conversar:
			astro = id
			break
	var av := Elenco.avaliar(m, astro, f, f.papeis[0])
	ok(m.propor(f, astro, 0, av.pedido * 0.1, 0.0).r != "aceito", "oferta ridícula é recusada")
	ok(m.propor(f, astro, 0, av.pedido * 1.3, 0.0).r != "contra", "oferta acima do pedido não vira contraproposta")
	var g := m.comprar_roteiro(m.roteiros[0].id)
	ok(m.propor(g, astro, 0, 9999.0, 0.0).r == "aceito" or not Elenco.avaliar(m, astro, g, g.papeis[0]).aceita_conversar, "oferta enorme é aceita")

	# Efeito de cada alavanca, com o resto fixo.
	var x := _filme_pronto(m)
	var y := x.duplicate(true)
	y.marketing.digital = 60.0
	ok(Bilheteria.conhecimento(m, y) > Bilheteria.conhecimento(m, x), "mais campanha aumenta o conhecimento")
	y = x.duplicate(true)
	y.publico = 95.0
	ok(Bilheteria.potencial(m, y) > Bilheteria.potencial(m, x), "público mais satisfeito aumenta o potencial")
	y = x.duplicate(true)
	y.alocacao = {"cenarios": 0.0, "efeitos": 0.0, "fotografia": 0.0, "musica": 0.0, "acao": 1.0}
	y.genero = "drama"; x.genero = "drama"; x.alocacao = Banco.generos.drama.pesos.duplicate()
	ok(Producao.nota_producao(m, x) > Producao.nota_producao(m, y), "distribuir a verba conforme o gênero rende mais")
	ok(Elenco.cache_base(95) > Elenco.cache_base(70) * 5, "fama alta custa muito mais")

	# Anos de partida sem estado inválido.
	for s in [11, 12, 13]:
		var w := _partida(s, 260)
		ok(is_finite(w.estudio.caixa), "caixa finito, semente %d" % s)
		ok(w.vivos.values().all(func(v): return v.fama >= 8 and v.fama <= 99), "fama dentro da faixa, semente %d" % s)
		ok(w.premiacoes.size() >= 4, "há premiação todo ano, semente %d" % s)
		ok(w.filmes.values().all(func(q): return q.fase in Producao.NOME_FASE), "fases válidas, semente %d" % s)
		ok(w.filmes.values().all(func(q): return q.fase != "catalogo" or q.publico > 0), "todo filme lançado tem nota, semente %d" % s)
		ok(w.cartaz().size() >= 3, "há filmes em cartaz, semente %d" % s)
	print("%d verificações, %d falhas" % [feitos, falhas])
	return 1 if falhas else 0


func _filme_pronto(m: Mundo) -> Dictionary:
	for f in m.filmes.values():
		if f.fase == "catalogo":
			return f.duplicate(true)
	return {}


func _partida(semente: int, semanas: int, inicio := "medio") -> Mundo:
	var m := Mundo.novo("Robô", inicio, semente)
	var r := Robo.new(m)
	for i in semanas:
		r.semana()
		if not m.avancar():
			break
	return m


func _mediana(v: Array) -> float:
	v.sort()
	return v[v.size() / 2] if v else 0.0


func balanco(args: Dictionary) -> int:
	var anos := int(args.get("anos", "8"))
	var n := int(args.get("partidas", "8"))
	for ini in ([args.inicio] if args.has("inicio") else Banco.mercado.inicios.keys()):
		var caixas := []
		var prest := []
		var faliu := 0
		var ret := []
		for s in n:
			var m := _partida(100 + s, anos * 52, ini)
			caixas.append(m.estudio.caixa - m.estudio.divida)
			prest.append(m.estudio.prestigio)
			faliu += int(m.fim != "")
			for f in m.meus("catalogo"):
				ret.append(f.receita / f.gasto)
			if s == 0 and args.has("filmes"):
				for f in m.meus("catalogo"):
					print("  %-32s %-9s custo %6.1f mk %5.1f %-8s roteiro %2d dir %2d elenco %2d prod %2d | crít %2d púb %2d conhec %.2f abert %6.1f total %6.1f receita/gasto %.2f" % [f.titulo, f.genero, Producao.custo_total(f), f.marketing.values().reduce(func(a, b): return a + b, 0.0), f.estreia,
						f.q_roteiro, f.dir_nota, f.elenco_nota, f.prod_nota, f.critica, f.publico, f.get("con", 0), f.semanas_bil[0] if f.semanas_bil else 0.0, f.bilheteria, f.receita / f.gasto])
			if s == 0 and ini == "medio":
				_mercado(m)
		var lucrou := ret.filter(func(v): return v > 1.0).size()
		print("%-13s caixa mediano %8.1f | prestígio %5.1f | falências %d/%d | %d filmes, retorno mediano %.2f, %d%% com lucro" % [ini, _mediana(caixas), _mediana(prest), faliu, n, ret.size(), _mediana(ret), 100 * lucrou / maxi(1, ret.size())])
	return 0


func _mercado(m: Mundo) -> void:
	print("Mercado dos rivais, por gênero (filmes, orçamento, bilheteria mediana, maior, retorno, crítica mediana)")
	for g in Banco.generos:
		var fs := m.filmes.values().filter(func(f): return f.genero == g and f.fase == "catalogo" and f.estudio != "jogador")
		print("  %-10s %3d  %6.1f  %7.1f  %7.1f  %5.2f  %3d" % [g, fs.size(), _mediana(fs.map(func(f): return Producao.custo_total(f))), _mediana(fs.map(func(f): return f.bilheteria)),
			fs.map(func(f): return f.bilheteria).max() if fs else 0.0, _mediana(fs.map(func(f): return f.receita / f.gasto)), _mediana(fs.map(func(f): return f.critica))])
	var cr := m.filmes.values().filter(func(f): return f.critica > 0).map(func(f): return f.critica)
	cr.sort()
	print("  crítica: 10%% %d, 50%% %d, 90%% %d, máx %d" % [cr[cr.size() / 10], cr[cr.size() / 2], cr[cr.size() * 9 / 10], cr.back()])
