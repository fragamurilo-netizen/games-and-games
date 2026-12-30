class_name Atalhos
extends RefCounted
## Botões que fazem a tarefa por você. Cada lugar tem os seus; todos usam os mesmos comandos e custos de quem faz à mão.
## Um atalho é {id, txt, dica, custo, faz}. `faz` devolve o que contar ou "" quando não deu.

## Como preencher os cargos: [nome, o que procura]
const ESTILOS := {
	"equilibrio": ["Equilíbrio", "Quem mais combina com o papel, dentro da verba."],
	"estrelas": ["Nomes famosos", "Rostos que levam gente ao cinema. Sai mais caro."],
	"premio": ["Talento puro", "Os melhores artistas que aceitam, famosos ou não."],
	"revelacoes": ["Revelações", "Gente pouco conhecida e com futuro."],
	"economia": ["Economia", "Quem faz bem o papel pelo menor cachê."],
	"inventados": ["Só inventados", "Artistas que o jogo criou. Um papel pode mudar a vida deles."]}


static func _a(id: String, txt: String, dica: String, faz: Callable, custo := 0.0) -> Dictionary:
	return {"id": id, "txt": txt, "dica": dica, "faz": faz, "custo": custo}


## Tarefas da Lia que servem de atalho, sem repetir a regra em dois lugares.
static func _da_lia(m: Mundo, ts: Array, tipo: String, filme := "") -> Dictionary:
	for t in ts: if t.faz == tipo and (filme == "" or t.filme == filme): return t
	return {}


static func lista(m: Mundo, lugar: String, filme := "") -> Array:
	var v := []
	var ts := Assistente.tarefas(m)
	var f: Dictionary = m.filmes.get(filme, {})
	var poe := func(tipo: String, id: String, txt: String, dica: String, so := ""):
		var t := _da_lia(m, ts, tipo, so)
		if t: v.append(_a(id, txt, dica, func(): return Assistente.fazer(m, t), t.custo))
	match lugar:
		"roteiros":
			var rs := Assistente.historias(m)
			if rs:
				v.append(_a("comprar", "Comprar a melhor história", "\"%s\" é o roteiro à venda que mais combina com a casa e com o caixa." % rs[0].titulo, func(): return Assistente.fazer(m, {"faz": "historia", "roteiro": rs[0].id, "filme": ""}), rs[0].preco))
				v.append(_a("tocar", "Comprar e produzir por mim", "Compra \"%s\" e deixa a Lia cuidar de tudo: equipe, filmagem, capa, trailer e estreia." % rs[0].titulo, func():
					var x := m.comprar_roteiro(rs[0].id)
					if x.is_empty(): return ""
					x.auto = true
					return "A Lia vai tocar \"%s\" até a estreia. Dá para assumir quando quiser." % x.titulo, rs[0].preco))
		"filmes":
			if f.is_empty(): return []
			if f.fase == "desenvolvimento":
				if Producao.falta(f): v.append(_a("escalar", "Contratar todo mundo", "Mostra um nome para cada cargo vazio. Você troca quem quiser e fecha todos com um clique.", Callable()))
				poe.call("agenda", "agenda", "Trocar quem não pode", "Substitui quem tem outro trabalho nas datas da filmagem.", f.id)
				poe.call("verba", "verba", "Ajustar a verba", "Põe a verba perto do que a história pede, sem apertar o caixa.", f.id)
				poe.call("texto", "texto", "Pedir revisão", "Manda reescrever a parte mais fraca do roteiro.", f.id)
				poe.call("sinal", "sinal", "Dar o sinal verde", "Começa a produção nesta semana.", f.id)
			if f.fase not in ["cartaz", "catalogo", "cancelado"]: v.append(_auto(f))
		"montagem":
			if f.is_empty(): return []
			poe.call("trailer", "trailer", "Montar e publicar trailer", "Monta uma versão que não entrega o final.", f.id)
			poe.call("teste", "teste", "Fazer sessão-teste", "Mostra o filme a uma plateia.", f.id)
			poe.call("capa", "capa", "Fazer capa nova", "Pede doze provas e fica com a melhor.", f.id)
			if f.fase == "pronto" and f.data < 0: v.append(_auto(f))
		"atelie": poe.call("capa", "capa", "Doze provas e a melhor fica", "Só troca se a nota subir.", filme)
		"mercado":
			var es := ts.filter(func(t): return t.faz == "estreia")
			if es: v.append(_a("estreias", "Marcar %s" % ("a estreia" if es.size() == 1 else "as %d estreias" % es.size()), "Escolhe data, salas, países e campanha com o melhor resultado previsto.", func(): return _todos(m, es)))
			var pr := ts.filter(func(t): return t.faz in ["trailer", "capa"])
			if pr: v.append(_a("preparar", "Preparar capas e trailers", "Resolve o que falta nos filmes prontos antes de estrear.", func(): return _todos(m, pr)))
		"viagens":
			var fs := ts.filter(func(t): return t.faz == "festival")
			if fs: v.append(_a("festivais", "Inscrever nos festivais certos", "Leva cada filme pronto ao festival em que ele tem mais chance.", func(): return _todos(m, fs), fs.reduce(func(a, t): return a + t.custo, 0.0)))
		"olheiros": v.append_array(_talentos(m))
		"estrelato":
			var p := _promocoes(m)
			if p: v.append(_a("promover", "Promover a casa inteira", "Escolhe a ação que mais ajuda cada pessoa que pode ser promovida agora.", func():
				var n := 0
				for x in p: n += int(Estrelato.promover(m, x[0], x[1]) != "")
				return "%s em campanha. Veja no jornal o que rendeu." % ("Uma pessoa" if n == 1 else "%d pessoas" % n) if n else "", p.reduce(func(a, x): return a + Estrelato.custo(m, x[1]), 0.0)))
		"diretoria":
			var c := vagas_diretoria(m)
			if c: v.append(_a("diretoria", "Contratar %s" % ("a chefia que falta" if c.size() > 1 else Diretoria.CARGOS[c[0]][0].to_lower()), "Abre a seleção, entrevista três finalistas por cargo e assina com o melhor que cabe na folha.", func(): return diretoria(m)))
		"escritorio":
			poe.call("emprestar", "emprestar", "Pegar o empréstimo", "Dá fôlego de oito semanas.")
			poe.call("quitar", "quitar", "Quitar a dívida", "Paga tudo e para de correr juro.")
			var fazer := ts.filter(func(t): return t.faz != "" and t.urg != "ideia" and t.faz != "emprestar" and t.custo < Assistente.livre(m) * 0.7)
			if fazer: v.append(_a("tudo", "Resolver %s" % ("a pendência" if fazer.size() == 1 else "as %d pendências" % fazer.size()), "Faz tudo o que a Lia listou como urgente ou bom.", func(): return _todos(m, fazer), fazer.reduce(func(a, t): return a + t.custo, 0.0)))
		"series":
			var s := m.series.values().filter(func(x): return x.get("estudio", "jogador") == "jogador" and x.fase == "desenvolvimento")
			for x in s.slice(0, 1):
				if x.papeis.any(func(p): return p.ator == ""): v.append(_a("elenco", "Contratar o elenco de %s" % x.titulo, "Preenche todos os papéis vazios da série.", func():
					Series.escalar(m, x)
					return "Elenco de %s fechado." % x.titulo if x.papeis.all(func(p): return p.ator != "") else "Alguns papéis de %s ficaram sem ninguém." % x.titulo))
				if Series.impedimento_piloto(m, x) == "": v.append(_a("piloto", "Escalar e gravar o piloto", "Fecha o elenco e grava o primeiro episódio de %s." % x.titulo, func():
					Series.escalar(m, x)
					return "O piloto de %s está sendo gravado." % x.titulo if Series.gravar_piloto(m, x) else "", x.custo_ep * 2.0))
		"selo":
			var bons: Array = Selo.mercado(m).get("filmes", []).filter(func(x): return x.estado == "aberto" and x.pede < Assistente.livre(m) * 0.25)
			bons.sort_custom(func(a, b): return a.burburinho > b.burburinho)
			if bons: v.append(_a("ofertar", "Disputar o melhor filme", "Oferece o preço pedido por \"%s\"." % bons[0].titulo, func():
				var x := Selo.ofertar(m, bons[0], 1.0)
				return "\"%s\" é seu." % x.titulo if x else "Outra casa levou \"%s\"." % bons[0].titulo, bons[0].pede))
	return v


static func _auto(f: Dictionary) -> Dictionary:
	if f.get("auto", false): return _a("auto", "Assumir este filme", "A Lia está cuidando de tudo neste filme. Clique para voltar a decidir.", func():
		f.auto = false
		return "O filme %s é seu de novo." % f.titulo)
	return _a("auto", "Fazer o filme por mim", "A Lia cuida deste filme até a estreia: equipe, sinal verde, imprevistos, capa, trailer, festival e data.", func():
		f.auto = true
		return "A Lia vai tocar %s até a estreia. Deixe o tempo correr." % f.titulo)


static func _todos(m: Mundo, ts: Array) -> String:
	var v := []
	for t in ts:
		if t.custo > m.estudio.caixa: continue
		var r := Assistente.fazer(m, t)
		if r == "": continue
		Assistente.anotar(m, r)
		v.append(r)
	return "" if v.is_empty() else (v[0] if v.size() == 1 else "%d tarefas feitas. O resumo está com a Lia, na aba do que já fez." % v.size())


# ---------------------------------------------------------------- elenco e equipe

## Candidatos para cada cargo vazio. Uma consulta só; mudar o estilo reordena sem procurar de novo.
static func candidatos(m: Mundo, f: Dictionary, cargo: String) -> Array:
	var jovem: bool = cargo.begins_with("p") and Mirins.papel(f.papeis[cargo.substr(1).to_int()])
	var v := []
	for s in Elenco.sugerir(m, f, cargo, 60):
		v.append({"id": s[0], "encaixe": s[1], "pede": snappedf(s[2] * 1.05, 0.001), "nota": s[4], "fama": m.fama(s[0]), "talento": float(Elenco.talento_visto(m, s[0]).v), "idade": Elenco.idade(m, s[0]), "inventado": m.novatos.has(s[0]) or jovem})
	return v


static func valor(f: Dictionary, cargo: String, c: Dictionary, estilo: String) -> float:
	var teto: float = maxf(0.0001, f.orcamento * (0.32 * Elenco.peso_cargo(f, cargo) + 0.02))
	var estouro := maxf(0.0, c.pede / teto - 1.0)
	match estilo:
		"estrelas": return c.encaixe * 0.55 + c.fama * 0.95 - estouro * 14.0
		"premio": return c.encaixe * 0.7 + c.talento * 1.1 - estouro * 22.0
		"revelacoes": return c.encaixe * 0.7 + c.talento * 0.7 - maxf(0.0, c.fama - 26.0) * 1.4 - maxf(0.0, c.idade - 34.0) * 0.5 - estouro * 30.0
		"economia": return c.encaixe - c.pede / teto * 55.0
		"inventados": return c.nota + (500.0 if c.inventado else 0.0)
	return c.nota


## Um nome por cargo, sem repetir pessoa. `pula` diz quantas opções pular em cada cargo; `presos` já estão decididos.
static func proposta(f: Dictionary, listas: Dictionary, estilo: String, pula := {}, presos := {}) -> Dictionary:
	var usados := {}
	for id in Producao.gente(f): usados[id] = true
	for c in presos: usados[presos[c].id] = true
	var fora := {}
	for cargo in listas:
		if presos.has(cargo):
			fora[cargo] = presos[cargo]
			continue
		var v: Array = listas[cargo].filter(func(x): return not usados.has(x.id))
		v.sort_custom(func(a, b): return valor(f, cargo, a, estilo) > valor(f, cargo, b, estilo))
		if v.is_empty(): continue
		fora[cargo] = v[int(pula.get(cargo, 0)) % v.size()]
		usados[fora[cargo].id] = true
	return fora


static func contratar(m: Mundo, f: Dictionary, p: Dictionary) -> int:
	var n := 0
	for cargo in p:
		if Producao.quem(f, cargo) != "" or not Elenco.ativo(m, p[cargo].id): continue
		m.contratar(f, p[cargo].id, cargo, {"cache": p[cargo].pede, "pct": 0.0})
		n += 1
	return n


# ---------------------------------------------------------------- diretoria

const ORDEM := ["executivo", "casting", "distribuicao", "arte", "producao", "desenvolvimento", "montagem", "financas", "imprensa", "leitura", "som", "foto", "juridico", "olheiro"]


static func vagas_diretoria(m: Mundo) -> Array:
	if not m.fundador and not m.diretoria.has("equipe"): return []
	var tem: Array = m.diretoria.equipe.map(func(p): return p.cargo)
	var n := int({"independente": 2, "medio": 6}.get(m.estudio.get("porte", ""), ORDEM.size()))
	n = mini(n - tem.size(), Diretoria.vagas_livres(m))
	return ORDEM.filter(func(c): return c not in tem).slice(0, maxi(0, n))


static func diretoria(m: Mundo) -> String:
	var nomes := []
	for cargo in vagas_diretoria(m):
		var v := Diretoria.abrir_vaga(m, cargo)
		var l: Array = v.lista.filter(func(p): return Diretoria.salario(p) * 26.0 < Assistente.livre(m) * 0.12)
		l.sort_custom(func(a, b): return a.nota > b.nota)
		for p in l:
			Diretoria.entrevistar(m, p, {})
			p.pretensao = 108
			p.semanas = 104
			Diretoria.propor(m, v, p)
			if p.estado == "Contratado":
				nomes.append(p.nome)
				break
	if nomes.is_empty(): return "Os finalistas pedem mais do que a folha aguenta agora. As vagas ficaram abertas para você olhar."
	return "%s na chefia." % (nomes[0] + " entra" if nomes.size() == 1 else "%d pessoas entram" % nomes.size())


# ---------------------------------------------------------------- talentos

static func _talentos(m: Mundo) -> Array:
	var v := []
	var o := m.olheiros
	var bons: Array = o.candidatos.duplicate()
	bons.sort_custom(func(a, b): return (a.olho + a.faro) / (0.4 + a.salario / maxf(0.00001, bons[0].salario)) > (b.olho + b.faro) / (0.4 + b.salario / maxf(0.00001, bons[0].salario)))
	if bons and o.equipe.size() < Olheiros.maximo(m):
		v.append(_a("olheiro", "Contratar o melhor olheiro", "%s, olho %d e faro %d, por %s a semana." % [bons[0].nome, bons[0].olho, bons[0].faro, m.dinheiro(bons[0].salario)], func(): return "%s é da equipe." % bons[0].nome if Olheiros.contratar(m, bons[0].id) else ""))
	var livres: Array = o.equipe.filter(func(s): return s.missao.is_empty())
	if livres:
		var custo := 0.0
		for s in livres: custo += Assistente._missao(m, s)[1]
		v.append(_a("viajar", "Mandar %s procurar" % ("o olheiro" if livres.size() == 1 else "os %d olheiros" % livres.size()), "Cada um vai aonde conhece mais gente, por doze semanas.", func(): return Assistente.fazer(m, {"faz": "olheiros", "filme": ""}), custo))
	var al := _melhor_achado(m)
	if al: v.append(_a("assinar", "Assinar com %s" % String(m.pessoa(al.id).nome).get_slice(" ", 0), "%s é o melhor nome do caderno que aceita. Contrato de quatro anos, %s por semana." % [m.pessoa(al.id).nome, m.dinheiro(al.salario)], func(): return Olheiros.assinar(m, al.id, {"anos": 4, "salario": al.salario}).txt, al.luvas))
	var sem: Array = o.casa.keys().filter(func(id): return o.casa[id].curso == "" and Elenco.ativo(m, id) and Olheiros.cursos(m, id).any(func(k): return k != "idioma"))
	if sem: v.append(_a("aulas", "Pôr todo mundo em aula", "Cada contratado começa o curso do seu ponto mais fraco. Custa %s por semana e por pessoa." % m.dinheiro(Olheiros.custo_aula(m)), func():
		for id in sem:
			var ks := Olheiros.cursos(m, id).filter(func(k): return k != "idioma")
			ks.sort_custom(func(a, b): return Elenco.atrib_visto(m, id, Banco.olheiros.cursos[a][1][0]) < Elenco.atrib_visto(m, id, Banco.olheiros.cursos[b][1][0]))
			Olheiros.matricular(m, id, ks[0])
		return "Aulas marcadas para %s." % ("uma pessoa" if sem.size() == 1 else "%d pessoas" % sem.size())))
	return v


static func _melhor_achado(m: Mundo) -> Dictionary:
	if m.olheiros.casa.size() >= Olheiros.vagas(m): return {}
	var melhor := {}
	var nota := 66.0
	for r in m.olheiros.relatorios:
		if r.estado not in ["novo", "guardado"] or m.olheiros.casa.has(r.quem) or not Elenco.ativo(m, r.quem) or Mirins.menor(m, r.quem): continue
		var n := float(Elenco.talento_visto(m, r.quem).v)
		if n <= nota: continue
		var q := Olheiros.pedido(m, r.quem, 4)
		if q.interesse < Olheiros.INTERESSE_MIN or q.luvas > Assistente.livre(m) * 0.1: continue
		nota = n
		melhor = {"id": r.quem, "salario": q.salario, "luvas": q.luvas}
	return melhor


# ---------------------------------------------------------------- fama

static func _promocoes(m: Mundo) -> Array:
	var v := []
	var bolso := Assistente.livre(m) * 0.12
	for id in Estrelato.inventados(m, false):
		if not Estrelato.pode_promover(m, id): continue
		var qual := ""
		for a in ["turne", "revista", "imprensa", "visual", "causa"]:
			if Estrelato.veto(m, id, a) == "" and Estrelato.custo(m, a) <= bolso:
				qual = a
				break
		if qual == "": continue
		bolso -= Estrelato.custo(m, qual)
		v.append([id, qual])
	return v
