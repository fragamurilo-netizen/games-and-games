extends RefCounted
## Toda decisão do jogo precisa de ilustração própria, saídas legíveis e uma resposta para cada escolha.

const D := preload("res://scripts/ferramentas/decisoes.gd")


static func rodar(t: Variant) -> void:
	var ok: Callable = t if t is Callable else t.ok
	Banco.carregar()
	var m := Mundo.novo("Luz", "medio", 2027, "BR", 77, 2, Fundador.opcoes())
	var artes := {}
	var faltou := []
	var sem_arte := []
	var mudo := []
	var cru := []
	var longo := []
	var calado := []
	for nome in D.todas():
		if not D.por(m, nome):
			faltou.append(nome)
			continue
		var p: Dictionary = m.pendencias[0]
		var a := Decisao.arte(p)
		if not Gravura.existe(a): sem_arte.append(nome + " > " + a)
		artes[a] = artes.get(a, []) + [nome]
		if p.titulo == "" or p.texto == "" or "{" in p.titulo + p.texto or "%" in String(p.titulo) + String(p.texto).replace("%.", "").replace("% ", ""): cru.append(nome)
		if Decisao.NOMES.get(Decisao.assunto(p), "") == "" or not Decisao.CORES.has(Decisao.assunto(p)): cru.append(nome + " (assunto)")
		for i in p.opcoes.size():
			var j := Decisao.em_jogo(m, p, p.opcoes[i])
			if j[0].is_empty() and j[1] == "" and p.tipo != "bastidor": mudo.append("%s/%d" % [nome, i])
			for x in j[0]: if x[1] == "" or String(x[1]).length() > 34: longo.append("%s/%d: %s" % [nome, i, x[1]])
			if String(j[1]).length() > 96 or String(p.opcoes[i].t).length() > 50: longo.append("%s/%d: %s | %s" % [nome, i, p.opcoes[i].t, j[1]])
		# Cada saída, uma por vez, na mesma partida.
		for i in p.opcoes.size():
			if i > 0 and not D.por(m, nome): break
			if i >= m.pendencias[0].opcoes.size(): break
			if m.decidir(i) == "" and p.tipo not in ["talento"]: calado.append("%s/%d" % [nome, i])
	ok.call(faltou.is_empty(), "Todas as %d decisões aparecem: %s" % [D.todas().size(), ", ".join(faltou)])
	ok.call(sem_arte.is_empty(), "Cada decisão tem ilustração: " + ", ".join(sem_arte))
	var rep := []
	for a in artes: if artes[a].size() > 1 and a not in ["g_janela"]: rep.append("%s em %s" % [a, "/".join(artes[a])])
	ok.call(rep.is_empty(), "Nenhuma ilustração se repete em decisões diferentes: " + ", ".join(rep))
	ok.call(cru.is_empty(), "Título, texto e assunto prontos: " + ", ".join(cru))
	ok.call(mudo.is_empty(), "Toda saída diz o que põe em jogo: " + ", ".join(mudo))
	ok.call(longo.is_empty(), "Os textos cabem no bilhete: " + "; ".join(longo))
	ok.call(calado.is_empty(), "Toda escolha recebe resposta: " + ", ".join(calado))
	_troca(ok)


## Olhar o estúdio antes de responder deixa mexer nas coisas: a decisão não pode quebrar nem pagar duas vezes.
static func _troca(ok: Callable) -> void:
	var m := Mundo.novo("Luz", "medio", 2027, "BR", 78, 2, Fundador.opcoes())
	D.por(m, "rival:assedio")
	var x: Dictionary = m.pendencias[0].ctx
	m.filmes[x.f].papeis[x.p].merge({"ator": "", "cache": 0.0}, true)
	ok.call(m.decidir(0) != "" and m.filmes[x.f].papeis[x.p].cache == 0.0, "Cobrir a oferta por quem já saiu não cobra nada")
	D.por(m, "rival:parceria")
	var f: Dictionary = m.filmes[m.pendencias[0].ctx.f]
	f.socio.nome = "Outra casa"
	m.decidir(0)
	ok.call(f.socio.nome == "Outra casa", "A sociedade fechada antes continua valendo")
	D.por(m, "rival:data")
	f = m.filmes[m.pendencias[0].ctx.f]
	f.data += 12
	var data: int = f.data
	var caixa: float = m.estudio.caixa
	m.decidir(0)
	ok.call(f.data == data and m.estudio.caixa == caixa, "Quem já mudou a data não recebe para mudar de novo")
	D.por(m, "producao:" + Banco.eventos[0].id)
	m.cancelar(m.filmes[m.pendencias[0].filme])
	ok.call(m.pendencias.is_empty(), "Cancelar o filme encerra a decisão dele")
	_promessa_ao_casal(ok)


static func _promessa_ao_casal(ok: Callable) -> void:
	for cumpre in [true, false]:
		var m := Mundo.novo("Luz", "medio", 2027, "BR", 79, 2, Fundador.opcoes())
		D.por(m, "casal:familia")
		var c: Dictionary = m.pendencias[0].ctx
		m.decidir(0)
		var antes: float = m.vivo(c.x).rel
		var x: Dictionary = m.bastidores.promessas[0]
		ok.call(Assistente.promessas(m).size() == 1 and Assistente.tarefas(m).any(func(t): return String(t.id).begins_with("promessa|")), "A Lia lembra a promessa feita ao casal")
		if cumpre:
			var f := D.filme(m, "pre", {"genero": "drama"})
			f.papeis[0].ator = c.x
			f.papeis[1].ator = c.y
			f.sinal = m.semana + 2
			Bastidores._promessas(m)
			ok.call(m.bastidores.promessas.is_empty() and m.vivo(c.x).rel > antes, "Reunir o casal cumpre a promessa")
		else:
			m.semana = int(x.ate) + 1
			Bastidores._promessas(m)
			ok.call(m.bastidores.promessas.is_empty() and m.vivo(c.x).rel < antes, "Promessa esquecida cobra o preço")
