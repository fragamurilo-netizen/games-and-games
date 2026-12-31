extends RefCounted
## Ferramentas de linha de comando: godot --headless --path claquete -- --tool=teste | checar | robo | cena | arte

var falhas := 0
var feitos := 0
var parte := -1          ## só uma das partidas dos bastidores, para rodar em paralelo


func ok(cond: bool, nome: String) -> void:
	feitos += 1
	if not cond:
		falhas += 1
		print("FALHOU: ", nome)


func rodar(nome: String, args: Dictionary, raiz: Node) -> int:
	match nome:
		"teste": return teste(args.get("so", ""), int(args.get("parte", -1)))
		"robo": return load("res://scripts/ferramentas/robo.gd").rodar(args)
		"campanha": return load("res://scripts/ferramentas/teste_campanha.gd").medir(args)
		"arte": return load("res://scripts/ferramentas/arte.gd").new().rodar(args)
		"vagas": return await load("res://scripts/ferramentas/teste_vagas.gd").new().rodar(raiz)
		"cliques": return await load("res://scripts/ferramentas/teste_cliques.gd").new().rodar(raiz, args.get("so", ""))
		"toque": return await load("res://scripts/ferramentas/teste_toque.gd").new().rodar(raiz, args)
		"cena": return await load("res://scripts/ferramentas/cena.gd").new().rodar(raiz, args)
		"checar": return checar("res://scripts")
	print("Ferramenta desconhecida: ", nome)
	return 2


## Compila todos os scripts, inclusive os que nenhuma tela abriu ainda.
func checar(pasta: String) -> int:
	var ruins := 0
	for a in DirAccess.get_files_at(pasta):
		if a.ends_with(".gd"):
			var s = load(pasta + "/" + a)
			if s == null or not s.can_instantiate():
				ruins += 1
				print("não compila: ", pasta, "/", a)
	for d in DirAccess.get_directories_at(pasta): ruins += checar(pasta + "/" + d)
	return mini(ruins, 1)


func _partida(semente: int, semanas: int, ano := 2027, pais := "BR", porte := "medio") -> Mundo:
	var m := Mundo.novo("Robô", porte, ano, pais, semente)
	_toca(m, semanas)
	return m


func _toca(m: Mundo, semanas: int) -> void:
	var robo = load("res://scripts/ferramentas/robo.gd")
	for i in semanas:
		robo._decide(m, 1.0)
		if m.semana % 2 == 0: robo._projetos(m, 1.0)
		if not m.avancar(): break


## --so=dados|regras|talentos|bastidores|series|viagens|jornal|estatisticas|acervo|noites|sets|partidas|campanha roda só um grupo; --parte=0..3 divide os bastidores em quatro e --parte=0..4 as partidas em cinco.
func teste(so := "", parte_ := -1) -> int:
	parte = parte_
	for p in ["dados", "regras", "talentos", "bastidores", "series", "viagens", "jornal", "estatisticas", "acervo", "noites", "sets", "partidas", "mercado", "fundador", "direcao", "diretoria", "trajetoria", "oficina", "mirins", "exibicao", "conjunto", "selo", "rivais", "novidades", "estrelato", "atalhos", "vivencia", "decisoes", "marca", "sons", "idiomas", "loja", "campanha"]: if so in ["", p]: call("_" + p)
	if feitos == 0: return 2
	print("%d verificações, %d falhas" % [feitos, falhas])
	return 1 if falhas else 0


## A base mundial e as tabelas do jogo apontam para coisas que existem.
func _dados() -> void:
	ok(Banco.G.size() > 40000, "a base tem mais de 40 mil pessoas")
	ok(Banco.F.size() > 37000 and Banco.S.size() > 11000, "a base tem filmes e séries")
	var ruins := 0
	for i in Banco.G.size():
		if Banco.g_nasc[i] > 2008: ruins += 1
	ok(ruins == 0, "ninguém menor de 18 anos em 2027 (%d)" % ruins)
	for g in Banco.GEN: ok(Banco.generos.has(g), "gênero %s existe" % g)
	for c in Banco.roteiros.cenas: ok(Banco.roteiros.tipos.has(c.tipo), "tipo da cena %s existe" % c.id)
	for l in Banco.locacoes: ok(Banco.paises.has(l.iso), "país da locação %s existe" % l.id)
	for c in Banco.cerimonias: for k in c.galeria.values(): ok(Banco.galeria.has(k), "galeria %s existe" % k)
	for f in Banco.festivais: ok(f.galeria == "" or Banco.galeria.has(f.galeria), "galeria do %s existe" % f.nome)
	for i in Banco.capas.fontes: ok(ResourceLoader.exists("res://assets/fontes/%s.ttf" % String(i).get_slice(":", 0)), "fonte %s existe" % i)


## Efeito de cada alavanca, com o resto fixo.
func _regras() -> void:
	var m := Mundo.novo("Teste", "medio", 2027, "BR", 3)
	var antes: float = m.estudio.caixa
	var r: Dictionary = m.roteiros[0]
	var f := m.comprar_roteiro(r.id)
	ok(is_equal_approx(m.estudio.caixa, antes - r.preco), "comprar roteiro desconta o preço")
	ok(not m.sinal_verde(f), "sem elenco não há sinal verde")
	var s := Elenco.sugerir(m, f, "p0", 3)
	ok(s.size() > 0, "o departamento de elenco sugere alguém")
	if s:
		ok(m.propor(f, s[0][0], "p0", {"cache": s[0][2] * 0.05}).r != "aceito", "oferta ridícula é recusada")
		m.negociacoes.clear()
		ok(m.propor(f, s[0][0], "p0", {"cache": s[0][2] * 1.4}).r == "aceito", "oferta acima do pedido é aceita")
	m.escalar_tudo(f)
	ok(Producao.falta(f).is_empty(), "a equipe fecha sozinha")
	ok(m.sinal_verde(f), "com a equipe fechada o sinal verde sai")
	ok(m.comprometido() > 0.0, "o que falta gastar aparece como comprometido")
	for i in 80:
		if f.fase == "pronto": break
		while not m.pendencias.is_empty(): m.decidir(0)
		m.estudio.caixa += 5.0
		m.avancar()
	ok(f.fase == "pronto", "o filme fica pronto")
	ok(f.cenas.all(func(c): return c.filmada >= 0), "todas as cenas foram filmadas")
	var x := f.duplicate(true)
	var y := f.duplicate(true)
	x.marketing = {"trailer": 0.5}
	y.marketing = {"trailer": 8.0}
	ok(Bilheteria.conhecimento(m, y) > Bilheteria.conhecimento(m, x), "mais campanha aumenta o conhecimento")
	y = f.duplicate(true)
	y.publico_nota = 97.0
	ok(Bilheteria.potencial(m, y) > Bilheteria.potencial(m, f), "público mais satisfeito aumenta o potencial")
	y = f.duplicate(true)
	y.capa_nota = 95.0
	x = f.duplicate(true)
	x.capa_nota = 20.0
	ok(Bilheteria.potencial(m, y) > Bilheteria.potencial(m, x), "capa boa ajuda a bilheteria")
	y = f.duplicate(true)
	for k in y.alocacao: y.alocacao[k] = 1.0 if k == "acao" else 0.0
	ok(Producao.nota_verba(m, y, "cenarios") < Producao.nota_verba(m, f, "cenarios"), "tirar a verba dos cenários piora os cenários")
	ok(Banco.indice(1950) < Banco.indice(2000), "o dinheiro de 1950 valia menos em número")
	_trailer(m, f)


## Montagem automática, notas, trilha e efeito do trailer, em todas as épocas e gêneros.
func _trailer(m: Mundo, f: Dictionary) -> void:
	ok(Trailer.pode(f), "filme filmado pode ter trailer")
	var semana := m.semana
	for e in [[1922, "mudo"], [1950, "classico"], [1972, "moderno"], [1994, "video"], [2027, "atual"]]:
		ok(Trailer.era(e[0]) == e[1], "a época do trailer de %d é %s" % e)
	for seg in Trailer.DURACOES:
		var tr := Trailer.montar(m, f, {"seg": seg, "semente": 7})
		var d := Trailer.duracao(tr.cortes)
		ok(d > seg * 0.7 and d < seg * 1.35, "trailer de %d segundos dura %.0f" % [seg, d])
		ok(tr.cortes.all(func(c): return c.t != "quadro" or f.cenas[c.cena].filmada >= 0), "só entra cena filmada")
		ok(tr.cortes.any(func(c): return c.t == "titulo"), "o trailer mostra o título")
	for g in Banco.trailers.promessas:
		var tr := Trailer.montar(m, f, {"promessa": g, "semente": 3})
		ok(tr.nota > 30.0, "promessa %s monta um trailer decente (%d)" % [g, int(tr.nota)])
		var notas := Som.partitura(tr.cortes, Trailer.musica(f, tr), "atual")
		ok(notas.size() > 60 and notas.all(func(q): return Som.NOTAS.has(q[1])), "a trilha de %s só usa instrumentos que existem" % g)
	var a := Trailer.montar(m, f, {"semente": 5})
	var b := Trailer.montar(m, f, {"semente": 5})
	ok(hash(a.cortes) == hash(b.cortes), "a mesma semente monta o mesmo trailer")
	var bom := f.duplicate(true)
	bom.trailer = Trailer.montar(m, bom, {"semente": 5})
	var ruim := bom.duplicate(true)
	ruim.trailer.cortes = ruim.trailer.cortes.filter(func(c): return c.t not in ["titulo", "data", "cartela", "credito"])
	for c in ruim.trailer.cortes: c.dur = 3.0
	Trailer.avaliar(m, ruim, ruim.trailer)
	ok(ruim.trailer.nota < bom.trailer.nota - 8.0, "sem título e sem ritmo a nota cai")
	ok(Trailer.soltar(m, bom) and not Trailer.soltar(m, bom), "o trailer sai uma vez só")
	ruim.trailer.solto = semana
	ok(Trailer.peso(bom) > Trailer.peso(ruim), "trailer melhor faz a campanha render mais")


## Olheiros: busca, relatório, teste de câmera e contrato de revelação.
func _talentos() -> void:
	for q in [[1950, "US"], [2027, "BR"]]:
		var n := "%d %s" % q
		var m := Mundo.novo("Teste", "medio", q[0], q[1], 5)
		m.estudio.caixa += 500.0
		ok(m.olheiros.equipe.size() == 1 and m.olheiros.candidatos.size() == 4, "o estúdio começa com um olheiro e quatro candidatos, " + n)
		var s: Dictionary = m.olheiros.equipe[0]
		var fonte: String = Olheiros.fontes(m.ano(), "ator")[0]
		ok(Olheiros.enviar(m, s.id, {"iso": q[1], "fonte": fonte, "papel": "ator", "semanas": 30}), "o olheiro sai em busca, " + n)
		ok(not Olheiros.enviar(m, s.id, {"iso": q[1], "fonte": fonte, "papel": "ator", "semanas": 30}), "quem está viajando não sai de novo, " + n)
		for i in 32:
			while not m.pendencias.is_empty(): m.decidir(0)
			m.avancar()
		var rs: Array = m.olheiros.relatorios
		ok(rs.size() >= 3, "trinta semanas de busca rendem relatórios (%d), %s" % [rs.size(), n])
		ok(s.missao.is_empty(), "a busca termina no prazo, " + n)
		ok(rs.all(func(r): return Elenco.idade(m, r.quem) >= 18), "ninguém menor de idade nos relatórios, " + n)
		ok(rs.all(func(r): return absf(Elenco.talento_visto(m, r.quem).v - m.pessoa(r.quem).talento) < 34.0), "o olheiro erra, mas não inventa, " + n)
		if q[0] == 1950: ok(Olheiros.ocultos(1950, 1).get("US", []).size() > 200, "em 1950 há muita gente real por descobrir")
		var id: String = rs[0].quem
		var antes: int = Elenco.talento_visto(m, id).margem
		ok(Olheiros.testar(m, id) and int(Elenco.talento_visto(m, id).margem) <= antes, "o teste de câmera diminui a dúvida, " + n)
		m.estudio.prestigio = 70.0
		var pd := Olheiros.pedido(m, id, 3)
		ok(Olheiros.assinar(m, id, {"anos": 3, "salario": pd.salario * 1.5}).r == "assinado", "boa oferta assina o contrato de revelação, " + n)
		ok(Olheiros.folha(m) > s.salario, "o contratado entra na folha, " + n)
		Olheiros.matricular(m, id, "atuacao")
		var a0 := Elenco.atrib(m, id, "atuacao")
		for i in 20:
			while not m.pendencias.is_empty(): m.decidir(0)
			m.avancar()
		ok(Elenco.atrib(m, id, "atuacao") > a0, "aula melhora a interpretação, " + n)
		var f := m.comprar_roteiro(m.roteiros[0].id)
		ok(Olheiros.teste_aberto(m, f, "p0").size() == Olheiros.TESTE_ABERTO, "o teste aberto traz a fila inteira, " + n)
		m.salvar("teste")
		ok(Mundo.abrir("teste").olheiros.casa.has(id), "o contrato fica salvo, " + n)
	DirAccess.remove_absolute(Mundo.PASTA + "/teste.sav")


func _partidas() -> void:
	if parte <= 0: _repete()
	var casos := [[1931, "US"], [1968, "FR"], [1999, "KR"], [2027, "BR"]]
	for q in casos if parte < 0 else ([] if parte == 0 else [casos[parte - 1]]):
		var w := _partida(11, 156, q[0], q[1])
		var n := "%d %s" % q
		ok(is_finite(w.estudio.caixa), "caixa finito, " + n)
		ok(w.estudio.prestigio >= 0 and w.estudio.prestigio <= 100, "prestígio na faixa, " + n)
		ok(w.vivos.keys().all(func(id): return w.fama(id) >= 1 and w.fama(id) <= 100), "fama na faixa, " + n)
		ok(w.filmes.values().all(func(f): return f.fase in Producao.NOME_FASE), "fases válidas, " + n)
		ok(w.lancados().all(func(f): return f.publico_nota > 0 and not f.resenhas.is_empty()), "todo filme lançado tem nota e resenha, " + n)
		ok(not Rivais.parada(w, w.semana, 5).is_empty(), "há filmes em cartaz, " + n)
		ok(w.anuario.size() == 3 or w.fim != "", "o anuário fecha todo ano, " + n)


## Mesma semente, mesma história: base para reproduzir qualquer erro relatado.
func _repete() -> void:
	var a := _partida(7, 40)
	var b := _partida(7, 40)
	ok(is_equal_approx(a.estudio.caixa, b.estudio.caixa) and a.contador == b.contador, "partidas com a mesma semente são iguais")
	a.salvar("teste")
	var c := Mundo.abrir("teste")
	_toca(a, 30)
	_toca(c, 30)
	ok(is_equal_approx(a.estudio.caixa, c.estudio.caixa), "partida salva continua igual à original")
	DirAccess.remove_absolute(Mundo.PASTA + "/teste.sav")


## Bastidores: nada acontece desligado; ligado, só personagens inventados entram em romance, favor ou polêmica.
func _bastidores() -> void:
	var limpo := Mundo.novo("Teste", "medio", 2027, "BR", 11)
	_toca(limpo, 30)
	ok(limpo.bastidores.casais.is_empty() and limpo.bastidores.crises.is_empty() and limpo.bastidores.coluna.is_empty(), "bastidores desligados ficam quietos")
	var robo = load("res://scripts/ferramentas/robo.gd")
	var casos := [[2027, "BR", 1], [1974, "BR", 2], [1948, "US", 3], [1968, "FR", 4]]
	for q in casos if parte < 0 else [casos[parte]]:
		var m := Mundo.novo("Teste", "gigante", q[0], q[1], q[2], 2)
		var visto := {}
		for i in 160:
			for f in m.meus("desenvolvimento"):
				if f.has("adulto") or Producao.gente(f).size() or i % 3: continue
				for t in Banco.bastidores.tons: if Censura.impede(m, f, t) == "" and m.rng.randf() < 0.5: Censura.definir(m, f, t.id, m.rng.randi_range(1, 3)); break
			while not m.pendencias.is_empty():
				var p: Dictionary = m.pendencias[0]
				if p.tipo not in ["bastidor", "censura"]:
					robo._decide(m, 1.0)
					break
				visto[p.get("sub", "censura")] = visto.get(p.get("sub", "censura"), 0) + 1
				ok(p.titulo != "" and not (p.titulo + p.texto).contains("{"), "carta sem buraco no texto: " + p.texto)
				ok(p.get("quem", []).all(func(id): return m.pessoa(id).get("ficticio", false) or id == p.get("parente", {}).get("id", "")), "carta só com gente inventada: " + p.titulo)
				ok(m.decidir(m.rng.randi() % p.opcoes.size()) != "", "decisão com resposta: " + p.titulo)
			if i % 2 == 0: robo._projetos(m, 1.0)
			for c in Bastidores.abertas(m):
				var a: String = m.sortear(Banco.bastidores.acoes.keys())
				if Bastidores.impede(m, c, a) == "": ok(Bastidores.agir(m, c, a) != "", "ação responde: " + a)
			if m.pendencias.is_empty() and not m.avancar(): break
			m.estudio.caixa = maxf(m.estudio.caixa, 60.0 * m.indice())
		var b: Dictionary = m.bastidores
		ok(b.casais.all(func(c): return m.pessoa(c.a).ficticio and m.pessoa(c.b).ficticio and m.ano() - int(m.pessoa(c.a).nasc) >= 21 and m.ano() - int(m.pessoa(c.b).nasc) >= 21), "casais só entre inventados adultos em %d" % q[0])
		ok(b.coluna.all(func(n): return n.quem.all(func(id): return m.pessoa(id).get("ficticio", false))), "coluna social só com inventados em %d" % q[0])
		for f in m.filmes.values():
			if Censura.sensual(f): ok(Producao.cargos(f).all(func(c): return Producao.quem(f, c) == "" or not (c.begins_with("p") or c == "direcao") or m.pessoa(Producao.quem(f, c)).get("ficticio", false)), "filme sensual só com elenco e direção inventados")
		print("  bastidores %d %s: %s, casais %d, crises %d, favores %d, filmes adultos %d, clima %d, ética %d, imprensa %d, prestígio %d" % [q[0], q[1], visto, b.casais.size(), b.crises.size(), b.favores.size(), m.filmes.values().filter(func(f): return f.has("adulto") and f.lancado >= 0).size(), b.clima, b.etica, b.imprensa, m.estudio.prestigio])


## Edições do jornal em quatro épocas, entrevista e publicação.
func _jornal() -> void:
	for ano in [1922, 1968, 2001, 2027]:
		var m := Mundo.novo("Teste", "medio", ano, "BR", 9)
		var r := Roteiro.criar(m, {"genero": "comedia"})
		var f := Producao.criar(m, r)
		m.filmes[f.id] = f
		m.noticia("estreia", "%s estreia com casa cheia. A fila deu a volta no quarteirão." % f.titulo, f.id)
		for i in 6: m.avancar()
		f.fase = "pre"
		var ss := Jornal.semanas(m)
		ok(ss.size() > 0, "%d: há edições" % ano)
		for s in ss:
			var ed := Jornal.edicao(m, s)
			ok(ed.materias.size() >= 3, "%d: a edição de %s tem matérias (%d)" % [ano, m.data_curta(s), ed.materias.size()])
			for d in ed.materias: ok(d.titulo != "" and not String(d.titulo).contains("%") and not " ".join(d.corpo).contains("%s"), "%d: matéria bem escrita: %s" % [ano, d.titulo])
			ok(ed.parada.all(func(x): return x.obra.semana_abs <= s), "%d: a parada não adianta o futuro" % ano)
		var v: float = f.hype
		ok(Jornal.falar(m, f, "misterio") != "" and f.hype > v, "%d: entrevista rende assunto" % ano)
		ok(Jornal.falar(m, f, "misterio") == "" and Jornal.espera(m, "falou") > 0, "%d: a redação precisa de descanso" % ano)
		v = f.hype
		ok(Jornal.publicar(m, f, "bastidor") != "" and f.hype > v, "%d: publicação rende assunto" % ano)
		for a in Jornal.anuncios(ano, 3, 3): ok(Motivos.NOMES.has(a.ic) or MotivosMais.NOMES.has(a.ic), "anúncio com desenho: %s" % a.nome)


## Rankings, história por década e caminhos entre pessoas, conferidos contra a base.
func _estatisticas() -> void:
	for ano in [1935, 1999, 2027]:
		var m := Mundo.novo("Teste", "medio", ano, "BR", 5)
		var t0 := Time.get_ticks_msec()
		var b := Dados.base(m)
		ok(b.all(func(x): return x[Dados.ANO] <= ano), "%d: nenhum filme do futuro entra na conta" % ano)
		for q in Dados.QUEM:
			var pors: Array = Dados.DE_FILME if q == "filmes" else Dados.DE_GENTE
			for por in pors:
				var r := Dados.ranking(m, q, por, {}, 20)
				ok(por == "premios" or r.size() > 0, "%d: ranking de %s por %s tem gente" % [ano, q, por])
				for i in range(1, r.size()): if r[i - 1].v < r[i].v: ok(false, "%d: ranking de %s por %s fora de ordem" % [ano, q, por])
				ok(r.all(func(x): return x.nome != ""), "%d: ranking de %s por %s com nomes" % [ano, q, por])
		var h := Dados.historia(m)
		var n := 0
		for d in h:
			n += h[d].n
			ok(h[d].gen.reduce(func(a, c): return a + c, 0) == h[d].n, "%d: gêneros da década de %d fecham a conta" % [ano, d])
		ok(n == b.filter(func(x): return x[Dados.ANO] >= 1910).size(), "%d: as décadas somam todos os filmes" % ano)
		var g := Elenco.procurar(m, {"cargo": "ator", "quantos": 12})
		for i in range(1, g.size()):
			var c := Dados.caminho(m, g[0], g[i])
			for k in range(1, c.size(), 2):
				var o := m.obra(c[k])
				ok((c[k - 1] in o.elenco or o.diretor == c[k - 1] or not o.meu) and (c[k + 1] in o.elenco or not o.meu), "%d: elo %s existe" % [ano, o.titulo])
				ok(o.ano <= ano, "%d: elo do passado" % ano)
		print("  %d em %d ms" % [ano, Time.get_ticks_msec() - t0])
	var m2 := Mundo.novo("Teste", "medio", 2027, "BR", 5)
	var topo := Dados.ranking(m2, "filmes", "bil", {}, 3)
	ok(topo[0].v * m2.indice() < 9000.0, "o recorde corrigido fica em patamar conhecido (%s)" % m2.dinheiro(topo[0].v * m2.indice()))


## Acervo: movimentos, prateleiras, prêmios, coleção e sabatina.
func _acervo() -> void:
	var a := Banco.artes
	ok(a.filmes.size() == Banco.F.size() and a.series.size() == Banco.S.size(), "cada obra do catálogo tem uma indicação visual")
	var erros := []
	for g in a.guias.values():
		if not Banco.capas.paletas.has(g[0]) or not Fundos.nome(g[1]) or not Motivos.TODOS.has(g[2]) or not Banco.capas.fontes.has(g[3]) or Banco.capas.composicoes.get(g[4], ["", 0, ""])[2] not in ["longe","conceito"]: erros.append(g[6])
	for t in a.temas:
		if not Motivos.TODOS.has(t[0]) or not Fundos.nome(t[1]): erros.append(t)
	ok(erros.is_empty(), "elementos conhecidos nos estudos e temas %s" % str(erros.slice(0,5)))
	var arquivista := Mundo.novo("Acervo", "medio", 2027, "BR", 34)
	var rng_acervo := arquivista.rng.state
	for q in ["Q220741","Q1079","Q61448040","Q106582931","Q189505","Q790457"]:
		var obra := arquivista.obra(q)
		var e := Cartaz.de(arquivista, obra)
		ok(e.estudo and e.referencia == q and e.titulo == obra.titulo and e == Cartaz.de(arquivista, obra), "arte da obra identificada e reproduzível " + q)
		Capa.fontes(e)
		var prova := Capa.monta(e, 120)
		ok(prova.img.get_size() == Vector2i(120, 180) and prova.titulo.size.x > 0.0, "capa completa em miniatura " + q)
	ok(rng_acervo == arquivista.rng.state, "abrir cartazes preserva a partida")
	for x in Banco.movimentos.movimentos:
		ok(int(x.de) < int(x.ate) and x.txt.length() > 40 and x.regiao in Banco.movimentos.regioes, "movimento %s completo" % x.nome)
		ok(Acervo.gente_do(x).size() >= 2, "movimento %s tem gente da base" % x.nome)
	for ano in [1923, 1964, 2027]:
		var m := Mundo.novo("Teste", "medio", ano, "BR", 5)
		for x in Acervo.movimentos(m):
			var v := Acervo.filmes_do(m, x)
			ok(ano < 2027 or v.size() > 0, "%d: %s tem filmes" % [ano, x.nome])
			ok(v.all(func(i): return Banco.F[i][3] <= ano and Banco.F[i][3] >= int(x.de) and Banco.F[i][3] <= int(x.ate)), "%d: %s sem filme fora da época" % [ano, x.nome])
		for e in Acervo.estantes(m):
			var v := Acervo.prateleira(m, e.o)
			ok(v.all(func(id): return m.obra(id).ano <= ano), "%d: prateleira %s sem futuro" % [ano, e.nome])
			var u := {}
			for id in v: u[id] = true
			ok(u.size() == v.size(), "%d: prateleira %s sem repetição" % [ano, e.nome])
		ok(Acervo.prateleira(m, {}).size() == 14, "%d: a prateleira principal enche" % ano)
		for s in 25:
			var q := Acervo.sabatina(m, s)
			ok(q.size() == Acervo.PERGUNTAS, "%d: sabatina %d tem dez perguntas (%d)" % [ano, s, q.size()])
			for p in q:
				var u := {}
				for o in p.ops: u[o] = true
				ok(u.size() == 4 and p.certa >= 0 and p.certa < 4 and "" not in p.ops, "%d: opções válidas em %s" % [ano, p.p])
	var m := Mundo.novo("Teste", "medio", 2027, "BR", 5)
	var ids := Acervo.prateleira(m, {"quantos": 3})
	Acervo.querer(m, ids[0])
	ok(ids[0] in m.acervo.quer, "filme entra na lista para ver")
	Acervo.avaliar(m, ids[0], 4.5)
	ok(ids[0] not in m.acervo.quer and m.acervo.notas[ids[0]] == 4.5, "a nota tira o filme da lista")
	var antes: float = m.estudio.seguidores
	Acervo.fecha_sabatina(m, 9)
	ok(m.estudio.seguidores > antes and Acervo.pode_sabatina(m) == Acervo.DESCANSO, "a sabatina rende admiradores e pede descanso")
	var pol := Acervo.prateleira(m, {"pais": "KR", "de": 2019, "ate": 2019, "quantos": 1})
	ok(Acervo.premios(m, m.obra(pol[0])).size() >= 3, "o filme coreano de 2019 mais lembrado tem prêmios")


## Noites de estreia e de prêmio: as duas cenas abrem, andam do começo ao fim e o discurso vale uma vez só.
func _noites() -> void:
	var m := Mundo.novo("Teste", "gigante", 1985, "BR", 8)
	var robo = load("res://scripts/ferramentas/robo.gd")
	var viu := {}
	for i in 420:
		for p in m.pendencias:
			if p.tipo in ["estreia", "festa"]: viu[p.tipo] = p.duplicate()
		if viu.size() == 2: break
		robo._decide(m, 1.0)
		if m.semana % 2 == 0: robo._projetos(m, 1.0)
		if not m.avancar(): break
	ok(viu.size() == 2, "em oito anos há estreia e festa (%s)" % str(viu.keys()))
	if viu.has("festa"):
		var q := NoiteGala.achar(m, viu.festa)
		ok(q.cerimonia == viu.festa.cerimonia and q.ano == viu.festa.ano, "a festa abre o quadro certo")
		var antes: float = m.estudio.seguidores
		ok(Premios.discurso(m, q, "publico") != "" and m.estudio.seguidores > antes, "o discurso traz admiradores")
		ok(Premios.discurso(m, q, "cinema") == "", "um discurso por noite")
		q.erase("discurso")
		for k in NoiteGala.DISCURSOS:
			if k == "proximo" and Premios.proximo_filme(m).is_empty(): continue
			ok(Premios.discurso(m, q, k) != "", "o discurso %s tem resposta" % k)
			q.erase("discurso")


## Viagens, locações e festivais.
func _viagens() -> void:
	for l in Banco.locacoes: ok(Postal.LUGARES.has(l.id), "cartão-postal de %s existe" % l.id)
	for f in Banco.festivais: ok(Postal.LUGARES.has(Postal.FESTIVAIS.get(f.id, f.id)), "cartão-postal do %s existe" % f.nome)
	var m := Mundo.novo("Teste", "gigante", 1950, "BR", 4)
	var r := Roteiro.criar(m, {"genero": "drama"})
	var f := Producao.criar(m, r)
	m.filmes[f.id] = f
	f.locais = ["paris"]
	var antes := Producao.custo_local(m, f)
	ok(Viagens.visitar(m, "paris"), "a visita a Paris começa")
	ok(not Viagens.visitar(m, "paris"), "não se visita o mesmo lugar duas vezes")
	ok(Viagens.semanas_visita(m, Banco.locacao("paris")) > 2, "em 1950 a viagem é de navio")
	for i in 12:
		while not m.pendencias.is_empty(): m.decidir(0)
		m.avancar()
	ok(Viagens.visitada(m, "paris") and Producao.custo_local(m, f) < antes, "quem conhece Paris filma lá por menos")
	var c := Premios.festival("cannes")
	f.merge({"fase": "pronto", "critica": 88.0, "publico_nota": 80.0}, true)
	ok(m.inscrever(f, "cannes") and not Viagens.pode_inscrever(f), "filme inscrito em Cannes")
	ok(Viagens.levar(m, f, 3) and int(f.comitiva) == 3, "a comitiva viaja")
	var caixa: float = m.estudio.caixa
	Viagens.sessao(m, f, c)
	ok(f.circuito.size() == 1 and f.circuito[0].palmas > 0, "filme bom é aplaudido")
	ok(f.vendas.size() > 3 and m.estudio.caixa > caixa, "contratos internacionais entram no caixa")
	ok(Viagens.carimbos(m).size() == 3, "o passaporte tem a visita, a filmagem e o festival")


func _series() -> void:
	for q in [[1962, "US", "semanal"], [1985, "BR", "novela"], [2027, "KR", "curta"]]:
		var m := Mundo.novo("Teste", "gigante", q[0], q[1], 9)
		ok(Series.canais(m).size() >= 3, "três canais ou mais em %d" % q[0])
		var s := Series.criar(m, {"formato": q[2], "genero": "drama"})
		Series.escalar(m, s)
		ok(Series.gravar_piloto(m, s), "piloto gravado")
		var virou := false
		for i in 110:
			while not m.pendencias.is_empty():
				var p: Dictionary = m.pendencias[0]
				ok(p.opcoes.size() >= 1 and not p.texto.contains("{"), "decisão de série completa")
				m.decidir(0)
			if s.fase == "no_ar" and not virou and Series.impede_virada(m, s, "casamento") == "":
				var antes: float = s.temporadas[-1].aud[-1]
				Series.virar(m, s, "casamento")
				virou = true
				m.avancar()
				ok(s.temporadas[-1].aud[-1] > antes, "virada na trama levanta a audiência")
				continue
			m.avancar()
			m.estudio.caixa = maxf(m.estudio.caixa, 50.0 * m.indice())
		ok(virou and s.temporadas.size() >= 1 and s.temporadas.all(func(t): return t.notas.size() == t.aud.size()), "temporada completa em %d" % q[0])
		for k in 6: ok(Series.cena(s, 1, k).quem.all(func(x): return x < s.papeis.size()), "cena usa papel que existe")
		print("  série %d %s: %s, %d temporadas, média %s, saldo %s" % [q[0], q[2], s.canal, s.temporadas.size(), s.temporadas.map(func(t): return snappedf(t.media, 0.1)), m.dinheiro(s.receita - s.gasto)])


## Todo lugar de cena tem set montado, e os quatro momentos da tomada rodam em três épocas com todos os jeitos de filmar.
func _sets() -> void:
	for x in Banco.roteiros.cenas: ok(CenarioIso.SETS.has(x.set), "set montado para %s" % x.set)
	for nome in CenarioIso.SETS:
		for q in CenarioIso.SETS[nome].m: ok(Mobilia.PLANTA.has(q[0]), "móvel %s existe" % q[0])
	var jeitos: Array = Banco.roteiros.abordagens.keys()
	var n := 0
	for ano in [1922, 1961, 2027]:
		var m := Mundo.novo("Teste", "medio", ano, "BR", 5)
		var f := m.comprar_roteiro(m.roteiros[0].id)
		m.escalar_tudo(f)
		f.fase = "filmagem"
		for nome in CenarioIso.SETS:
			n += 1
			if n % 3 != ano % 3: continue
			f.cenas[0].merge({"set": nome, "ext": not CenarioIso.SETS[nome].has("parede"), "noite": n % 2 == 0, "abordagem": jeitos[n % jeitos.size()], "tipo": Banco.roteiros.tipos.keys()[n % Banco.roteiros.tipos.size()]}, true)
			var s := SetIso.novo({"m": m}, f, 0)
			for i in 8:
				s._proximo()
				s._process(0.5)
			ok(s.atores.size() == f.cenas[0].quem.size() and s.equipe.direcao.nome != "", "set %s de %d roda com o elenco" % [nome, ano])
			s.free()


func _mercado() -> void:
	load("res://scripts/ferramentas/teste_mercado.gd").rodar(self)


func _fundador() -> void:
	load("res://scripts/ferramentas/teste_fundador.gd").rodar(self)


func _exibicao() -> void:
	load("res://scripts/ferramentas/teste_exibicao.gd").rodar(self)


func _conjunto() -> void:
	load("res://scripts/ferramentas/teste_conjunto.gd").rodar(self)


func _selo() -> void:
	load("res://scripts/ferramentas/teste_selo.gd").rodar(self)


func _sons() -> void:
	load("res://scripts/ferramentas/teste_sons.gd").rodar(self)


func _marca() -> void:
	load("res://scripts/ferramentas/teste_marca.gd").rodar(self)


func _atalhos() -> void:
	load("res://scripts/ferramentas/teste_atalhos.gd").rodar(self)


func _decisoes() -> void:
	load("res://scripts/ferramentas/teste_decisoes.gd").rodar(self)


func _vivencia() -> void:
	load("res://scripts/ferramentas/teste_vivencia.gd").rodar(self)


func _estrelato() -> void:
	load("res://scripts/ferramentas/teste_estrelato.gd").rodar(self)


func _rivais() -> void:
	load("res://scripts/ferramentas/teste_rivais.gd").rodar(self)


func _novidades() -> void:
	load("res://scripts/ferramentas/teste_novidades.gd").rodar(self)


func _mirins() -> void:
	load("res://scripts/ferramentas/teste_mirins.gd").rodar(self)


func _oficina() -> void:
	load("res://scripts/ferramentas/teste_oficina.gd").rodar(self)


func _idiomas() -> void:
	load("res://scripts/ferramentas/teste_idiomas.gd").rodar(self)


func _loja() -> void:
	load("res://scripts/ferramentas/teste_loja.gd").rodar(self)


func _campanha() -> void:
	load("res://scripts/ferramentas/teste_campanha.gd").rodar(self)


func _trajetoria() -> void:
	load("res://scripts/ferramentas/teste_trajetoria.gd").rodar(self)


func _direcao() -> void:
	load("res://scripts/ferramentas/teste_direcao.gd").rodar(self)


func _diretoria() -> void:
	load("res://scripts/ferramentas/teste_diretoria.gd").rodar(self)
