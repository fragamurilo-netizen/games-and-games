extends RefCounted
## A trava dos menores de idade: atores mirins e adolescentes existem, são inventados e ficam fora de romance, escândalo,
## favores, denúncias e temas adultos até completar 18 anos. Se este arquivo falhar, o jogo não sai.


static func rodar(t: Variant) -> void:
	var ok: Callable = t.ok
	var m := Mundo.novo("Vaga-lume", "medio", 2012, "US", 4417, 2)
	_roteiros(ok, m)
	_gente(ok, m)
	_escalacao(ok, m)
	_capas(ok, m)
	_franquias(ok, m)
	_tempo(ok, m)


static func _roteiros(ok: Callable, m: Mundo) -> void:
	var com := 0
	var herois := 0
	var ruins := []
	for i in 900:
		var r := Roteiro.criar(m, {"autor": "", "base": 55.0})
		for p in r.papeis:
			if int(p.idade_min) < 18 and int(p.idade_max) >= 18: ruins.append("faixa atravessa os 18")
			if int(p.idade_min) < Mirins.MIN: ruins.append("novo demais")
		if not Mirins.tem(r): continue
		com += 1
		if r.mirim == "heroi": herois += 1
		if not Mirins.cabe(r): ruins.append("gênero ou classificação: %s %s %s" % [r.genero, r.genero2, r.publico])
		if r.genero in ["romance", "terror", "suspense", "policial", "acao"] or r.publico in ["16", "18"]: ruins.append("tema proibido")
		for c in r.cenas: if c.tipo in ["romance", "luta", "susto"] or not Mirins.cena_cabe(c): ruins.append("cena " + c.id)
		if r.cenas.size() < 7: ruins.append("faltam cenas")
	ok.call(ruins.is_empty(), "papéis de menor só em história que cabe: " + ", ".join(ruins.slice(0, 5)))
	ok.call(com > 25 and herois > 3, "há filmes com jovens no elenco (%d, %d protagonistas)" % [com, herois])


static func _gente(ok: Callable, m: Mundo) -> void:
	var v := m.novatos.keys().filter(func(id): return Mirins.menor(m, id))
	ok.call(v.size() >= Mirins.EM_CASA, "a agência tem jovens")
	for id in v:
		m.novatos[id].fama = 80.0   # nem a fama abre a porta
		var p := m.pessoa(id)
		ok.call(p.get("ficticio", false) and p.get("mirim", false) and int(p.bits) == 1, "jovem é sempre inventado e só atua")
		ok.call(not Bastidores.pode(m, id) and not id in Bastidores.colunaveis(m), "fora da coluna social")
		ok.call(not Trajetoria.pode_conversar(m, id) and Trajetoria.opcoes(m, id).is_empty(), "fora das conversas de camarim")
		ok.call(Olheiros.assinar(m, id, {"anos": 3, "salario": 9.0}).r == "recusado", "a família assina filme por filme")
		ok.call(not Constituicao.elegivel(p, m.ano()), "sem preparo de corpo")
		var f := Fisico.em(Figurino.ficticia(p, m.ano()), Figurino.idade(p, m.ano()))
		ok.call(f.has("crianca") and float(f.get("busto", 0.0)) <= 0.0 and float(f.get("batom", 0.0)) == 0.0 and float(f.get("barba", 0.0)) == 0.0, "desenho de criança ou adolescente")
	for a in v:
		for b in Bastidores.colunaveis(m).slice(0, 6) + v.slice(0, 4):
			ok.call(Bastidores.juntar(m, a, b, "namoro", "").is_empty() and Bastidores.juntar(m, b, a, "boato", "").is_empty(), "nunca forma casal")
	for id in Elenco.procurar(m, {"cargo": "ator", "quantos": 4000, "idade_min": 5}): ok.call(not Mirins.menor(m, id), "a busca comum não mostra menores")


static func _filme(m: Mundo) -> Dictionary:
	for i in 400:
		var r := Roteiro.criar(m, {"autor": "", "base": 60.0, "genero": ["aventura", "fantasia", "drama"][i % 3], "genero2": "", "publico": "livre"})
		if not Mirins.tem(r): continue
		var f := Producao.criar(m, r)
		m.filmes[f.id] = f
		return f
	return {}


static func _escalacao(ok: Callable, m: Mundo) -> void:
	for n in 6:
		var f := _filme(m)
		var of := {"cache": 90.0, "pct": 0.0, "nome": false, "bonus": 0.0}
		for tom in Banco.bastidores.tons: ok.call(Censura.definir(m, f, tom.id, 1) != "" and not f.has("adulto"), "nenhum tom adulto: " + tom.id)
		ok.call(f not in Bastidores._ativos(m), "o filme fica fora dos bastidores")
		for k in f.papeis.size():
			var pap: Dictionary = f.papeis[k]
			var jovem := Mirins.papel(pap)
			var ids := Elenco.procurar(m, {"cargo": "p%d" % k, "papel": pap, "filme": f, "ordem": "encaixe", "quantos": 60, "idade_min": 5})
			ok.call(ids.size() >= 3 and ids.all(func(id): return Mirins.menor(m, id) == jovem and Elenco.serve(m, id, "p%d" % k, pap)), "cada papel só recebe a idade certa")
			if jovem: ok.call(ids.all(func(id): return m.novatos.has(id)), "gente real nunca entra em papel de menor")
			var outro: String = (Bastidores.colunaveis(m) if jovem else m.novatos.keys().filter(func(id): return Mirins.menor(m, id)))[0]
			ok.call(Elenco.propor(m, outro, f, "p%d" % k, of).r == "encerrado" and not Elenco.avaliar(m, outro, f, "p%d" % k).aceita, "proposta trocada não passa")
			var aberto := Olheiros.teste_aberto(m, f, "p%d" % k)
			ok.call(aberto.all(func(id): return Mirins.menor(m, id) == jovem), "teste aberto respeita a idade")
		ok.call(int(Producao.prazos(m, f).filmagem) >= 4 + Mirins.semanas(f), "jornada curta alonga a filmagem")


static func _capas(ok: Callable, m: Mundo) -> void:
	var ruins := {}
	for n in 5:
		var f := _filme(m)
		var d := Cartaz.dados(m, f)
		for i in 60:
			var e := Cartaz.sugerir(d, 91 * i + n)
			if not Mirins.capa_cabe(e.comp): ruins[e.comp] = true
		for x in Versoes.campanha(d, Cartaz.sugerir(d, n), n, m.ano()):
			if not Mirins.capa_cabe(x.e.get("comp", "")) or x.txt == Versoes.NOMES.meianoite: ruins[x.txt] = true
		var i := 0
		var ps: Array = f.papeis.duplicate()
		for p in d.pers:
			var pap: Dictionary = ps.filter(func(q): return q.nome == p.nome)[0]
			if Mirins.papel(pap) != (float(p.op.idade) < 18.0): ruins["idade no cartaz"] = true
			if Mirins.papel(pap) and (p.op.expr not in Mirins.EXPR or p.op.pose not in Mirins.POSES): ruins["pose no cartaz"] = true
			i += 1
	ok.call(ruins.is_empty(), "capas com menores ficam só no que cabe: " + ", ".join(ruins.keys()))


static func _franquias(ok: Callable, m: Mundo) -> void:
	var ruins := []
	m.estudio.caixa = 9000.0
	for n in 4:
		var f := _filme(m)
		f.fase = "catalogo"
		f.lancado = m.semana - 60 if n < 3 else m.semana - 700
		f.critica = 70.0
		f.publico_nota = 72.0
		for tipo in Franquias.TIPOS:
			var novo := Franquias.criar(m, f, tipo, {"papel": 1, "genero": ["terror", "romance", "aventura"][n % 3]})
			if novo.is_empty(): continue
			for p in novo.papeis: if int(p.idade_min) < 18 and int(p.idade_max) >= 18: ruins.append(tipo + ": faixa")
			if Mirins.tem(novo) and (not Mirins.cabe(novo) or novo.cenas.any(func(c): return not Mirins.cena_cabe(c))): ruins.append(tipo + ": tema")
	ok.call(ruins.is_empty(), "sequências, prelúdios e derivados guardam a trava: " + ", ".join(ruins.slice(0, 6)))


## Quatro anos de partida com jovens famosos: nenhum aparece na coluna, em casal, carta, crise ou favor antes dos 21.
static func _tempo(ok: Callable, m: Mundo) -> void:
	m.estudio.caixa = 9000.0
	var de := m.novatos.keys().filter(func(id): return Mirins.menor(m, id))
	for id in de: m.mexe(id).filmes = ["x"]
	var ruins := {}
	for s in 210:
		m.pendencias.clear()
		m.avancar()
		for c in m.bastidores.casais: for id in [c.a, c.b]: if m.novatos.has(id) and m.ano() - int(m.novatos[id].nasc) < Bastidores.MIN_IDADE: ruins["casal"] = true
		for n in m.bastidores.coluna.slice(0, 6): for id in n.quem: if m.novatos.has(id) and m.ano() - int(m.novatos[id].nasc) < 18: ruins["coluna"] = true
	ok.call(ruins.is_empty(), "nada de coluna social com menores: " + ", ".join(ruins.keys()))
	var cresceu := de.filter(func(id): return m.novatos.has(id) and not Mirins.menor(m, id))
	ok.call(cresceu.size() > 0 and cresceu.all(func(id): return not m.novatos[id].get("mirim", false)), "aos 18 a carreira adulta começa")
	ok.call(m.novatos.keys().filter(func(id): return Mirins.menor(m, id)).size() >= Mirins.EM_CASA, "a agência se renova")
