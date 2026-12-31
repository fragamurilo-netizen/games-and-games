extends RefCounted
## A campanha tem de dar para vencer. Um jogador automático abre cada lata e joga com a Lia cuidando da casa, fazendo à mão
## só o que a lata ensina. Uso avulso: --tool=teste --so=campanha · para medir prazos: --tool=campanha [--lata=id] [--n=3]


## O que a pessoa faria com as próprias mãos nesta semana, lata por lata.
static func _maos(m: Mundo, id: String) -> void:
	for lugar in ["roteiros", "filmes", "rivais"]: Campanha.evento(m, "visita:" + lugar)
	for f in m.meus():
		if f.fase in ["pos", "pronto"]:
			if f.testado.is_empty() and f.data < 0: m.testar_publico(f)
			if not f.corte.get("seu", false): f.corte.seu = true
		if f.get("fest_fase", "") in ["inscrito", "selecionado"] and int(f.get("comitiva", 0)) == 0: Viagens.levar(m, f, 1)
	match id:
		"faro": _faro(m)
		"nobre": _serie(m)
		"casa": _casa(m)


static func _faro(m: Mundo) -> void:
	for r in m.olheiros.relatorios.slice(0, 12):
		if r.estado != "novo" or m.olheiros.casa.size() >= mini(2, Olheiros.vagas(m)): continue
		Olheiros.testar(m, r.quem)
		var q := Olheiros.pedido(m, r.quem, 2)
		if q.luvas > m.estudio.caixa * 0.2 or Olheiros.assinar(m, r.quem, {"anos": 2, "salario": q.salario * 1.3}).r != "assinado": r.estado = "guardado"
	for f in m.meus("desenvolvimento"):
		if Producao.gente(f).any(func(x): return m.olheiros.casa.has(x)): continue
		for i in f.papeis.size():
			var livre: Array = m.olheiros.casa.keys().filter(func(x): return m.pessoa(x).get("papel", "ator") == "ator" and Elenco.conflito(m, x, m.semana, m.semana + 30).is_empty())
			if livre.is_empty(): break
			if Producao.quem(f, "p%d" % i) != "": m.dispensar(f, "p%d" % i)
			m.contratar(f, livre[0], "p%d" % i, {"cache": Olheiros.da_casa(m, livre[0]).cache, "pct": 0.0})
			if Producao.quem(f, "p%d" % i) == livre[0]: break


static func _serie(m: Mundo) -> void:
	if m.series.is_empty():
		Series.criar(m, {"genero": "drama", "formato": "curta"})
	for s in m.series.values():
		if s.fase == "desenvolvimento":
			Series.escalar(m, s)
			Series.gravar_piloto(m, s)


static func _casa(m: Mundo) -> void:
	if not Selo.tem(m): Selo.fundar(m, "popular")
	if m.diretoria.equipe.size() <= int(Campanha.de(m).get("exec0", 0)) and m.semana % 4 == 1:
		var vaga := Diretoria.abrir_vaga(m, "desenvolvimento")
		if vaga:
			Diretoria.entrevistar(m, vaga.lista[0], Pauta.criar(m, true), true)
			Diretoria.propor(m, vaga, vaga.lista[0])


static func _decide(m: Mundo) -> void:
	while not m.pendencias.is_empty():
		var p: Dictionary = m.pendencias[0]
		var k := 0
		match String(p.tipo):
			"producao", "janela", "campanha": k = Assistente.escolha(m, p)
			"serie":
				if p.get("acao", "") == "renovar":
					for i in p.opcoes.size(): if p.opcoes[i].get("sim", false): k = i; break
		m.decidir(k)


## Joga uma lata até o prazo. Devolve a partida, as estrelas e a semana em que cada objetivo caiu.
static func jogar(id: String, semente := 0) -> Dictionary:
	var m := Campanha.comecar(id, semente)
	for a in Regras.LIA.tudo[1]: Assistente.entregar(m, a, true)
	var quando := {}
	var pronta := -1
	for s in int(Campanha.lata(id).prazo) + 1:
		_maos(m, id)
		_decide(m)
		for o in Campanha.conferir(m): quando[o.id] = Campanha.semanas_usadas(m)
		if pronta < 0 and Campanha.pronta(m): pronta = Campanha.semanas_usadas(m)
		if m.fim != "" or Campanha.prazo(m) == 0: break
		if not m.avancar(): break
	return {"m": m, "estrelas": Campanha.estrelas(m), "quando": quando, "pronta": pronta}


static func rodar(t) -> void:
	Banco.carregar()
	var arq := Campanha.ARQ
	Campanha.ARQ = "user://teste_campanha.cfg"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Campanha.ARQ))
	Campanha.esquece()
	var d := Campanha.dados()
	t.ok(d.latas.size() == 7 and d.abertura.size() >= 3 and d.final.size() >= 3, "campanha: sete latas, abertura e final")
	var herancas := []
	for l in d.latas:
		var ids := []
		for o in l.objetivos:
			t.ok(o.id not in ids and o.txt != "" and o.dica != "", "campanha: objetivo %s de %s tem nome próprio, texto e dica" % [o.id, l.id])
			ids.append(o.id)
			if o.has("lugar"): t.ok(load("res://scripts/principal.gd").LUGARES.has(o.lugar), "campanha: %s aponta um lugar que existe (%s)" % [o.id, o.lugar])
		t.ok(l.objetivos.filter(func(o): return o.get("bonus", false)).size() == 2, "campanha: %s tem dois objetivos de bônus" % l.id)
		t.ok(Regras.HERANCAS.has(l.heranca) and l.heranca not in herancas and int(Regras.HERANCAS[l.heranca][2]) == Campanha.numero(l.id), "campanha: herança de %s" % l.id)
		herancas.append(l.heranca)
		for q in l.abre + l.fecha: t.ok(FileAccess.file_exists("res://assets/vida/%s.cena" % q.arte), "campanha: pintura %s existe" % q.arte)
		t.ok(Sedes.cidades().has(l.cidade), "campanha: cidade de %s" % l.id)
	for q in d.abertura + d.final: t.ok(FileAccess.file_exists("res://assets/vida/%s.cena" % q.arte), "campanha: pintura %s existe" % q.arte)
	# só a primeira lata começa aberta, e cada uma abre a seguinte
	t.ok(Campanha.aberta_para_jogar("rolo") and not Campanha.aberta_para_jogar("set") and Campanha.herancas().is_empty(), "campanha: começa só com a primeira lata")
	for l in d.latas:
		var r := jogar(l.id)
		var m: Mundo = r.m
		t.ok(m.estudio.cidade == l.cidade, "campanha: %s começa na cidade certa (%s)" % [l.id, m.estudio.cidade])
		t.ok(m.ano() >= int(l.ano), "campanha: %s começa no ano certo" % l.id)
		t.ok(r.pronta >= 0, "campanha: %s dá para vencer no prazo (faltou %s)" % [l.id, Campanha.proximo(m).get("id", "")])
		t.ok(r.pronta < int(l.prazo) * 0.85, "campanha: %s sobra folga no prazo (pronta na semana %d de %d)" % [l.id, r.pronta, int(l.prazo)])
		t.ok(not Campanha.perdeu(m), "campanha: %s não emperra com a casa viva" % l.id)
		if r.pronta >= 0:
			var g := Campanha.fechar(m)
			t.ok(g.estrelas >= 1 and g.primeira and g.heranca == l.heranca, "campanha: %s entrega estrela e herança" % l.id)
			t.ok(Campanha.estrelas_de(l.id) == g.estrelas and not Campanha.ativa(m), "campanha: %s fica gravada" % l.id)
	t.ok(Campanha.completa() and Campanha.herancas().size() == 7, "campanha: as sete latas fecham a campanha")
	# jogar de novo não tira estrela nem entrega a herança outra vez
	var antes := Campanha.estrelas_de("rolo")
	var de_novo := jogar("rolo", 99)
	if de_novo.pronta >= 0:
		var g := Campanha.fechar(de_novo.m)
		t.ok(not g.primeira and g.heranca == "" and Campanha.estrelas_de("rolo") >= antes, "campanha: repetir uma lata só melhora a ficha")
	# o guia de uma carreira livre usa a mesma lista, sem prêmio
	var livre := Mundo.novo("Guia", "medio", 2027, "BR", 5)
	t.ok(not Campanha.ativa(livre), "campanha: carreira livre sem guia não tem missão")
	Campanha.ligar_guia(livre)
	t.ok(Campanha.ativa(livre) and not Campanha.e_lata(livre) and Campanha.proximo(livre).id == "roteiros" and Campanha.prazo(livre) == -1, "campanha: guia ligado numa carreira livre, sem prazo")
	t.ok(livre.casa() == "auto" and de_novo.m.casa() == Campanha.VAGA, "campanha: a lata tem vaga própria")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Campanha.ARQ))
	Campanha.ARQ = arq
	Campanha.esquece()


## Mede: em que semana cada objetivo cai, com várias sementes.
static func medir(o: Dictionary) -> int:
	Banco.carregar()
	Campanha.ARQ = "user://teste_campanha.cfg"
	for l in Campanha.latas():
		if o.get("lata", l.id) != l.id: continue
		for k in int(o.get("n", "3")):
			var r := jogar(l.id, 0 if k == 0 else 1000 + k * 37)
			var m: Mundo = r.m
			var txt := []
			for x in l.objetivos: txt.append("%s%s=%s" % ["*" if x.get("bonus", false) else "", x.id, r.quando.get(x.id, "-")])
			var ls := m.lancados()
			print("%-6s s%-5d %d estrelas · pronta %3d de %3d · caixa %s (de %s) · %s%s" % [l.id, k, r.estrelas, r.pronta, int(l.prazo), m.dinheiro(m.estudio.caixa), m.dinheiro(Campanha.de(m).caixa0), " ".join(txt), " · FIM " + m.fim if m.fim else ""])
			for f in ls: print("        %-30s crít %2d púb %2d renda %.2fx capa %d fest %s/%s prêmios %d" % [String(f.titulo).left(30), int(f.critica), int(f.publico_nota), f.bilheteria / maxf(0.0001, Producao.custo_total(f)), int(f.capa_nota), f.festival, f.get("fest_fase", ""), f.premios.size()])
	return 0
