extends RefCounted
## Consultas de carreira. Só lê contratos e medições já apurados.
## Cada linha guarda a obra, a pessoa ou a temporada para voltar à origem.

const PERGUNTAS := {
	"perdas": ["Onde perdi espectadores?", "Maior queda entre exibições consecutivas da mesma obra. No cinema comparamos ingressos semanais. Na TV comparamos a audiência dos episódios. A queda não prova que as mesmas pessoas abandonaram a obra."],
	"recusas": ["Quem quase contratei?", "Propostas e testes sem crédito no filme. Mostramos apenas estreias posteriores ao último contato datado. Uma conversa interrompida não comprova recusa."],
	"expansoes": ["Quem pagou a expansão?", "Repasses líquidos das salas nas 13 semanas até cada investimento. São fontes possíveis. O saldo mistura vendas, capital e empréstimos, por isso a atribuição é uma hipótese."],
	"producao": ["Em que filme economizamos?", "Orçamento direto da casa na reunião, descontada a cota do sócio, menos gastos diretos pagos. Exclui juros e manutenção. Prazo até a estreia. A presença da direção de produção não prova causalidade."],
	"equipe": ["Quem ficou na equipe?", "Pessoas com contrato na diretoria. Pagamentos em dólares da época, número de projetos aprovados e avaliação da contratação. Os finalistas sem contrato ficam no anuário."],
	"pareceres": ["O parecer se confirmou?", "Comparamos a primeira faixa de talento do relatório ao teste de câmera posterior. O teste também é uma estimativa. Uma faixa larga é mais fácil de acertar."],
	"carreira": ["O que assinei?", "Créditos de fundação e parceiros nas obras lançadas. Pessoas distintas por filme, sem contar o titular. Filmes mostram bilheteria e séries mostram audiência média, sem confundir com renda pessoal."],
	"temporadas": ["Que canal reteve público?", "Temporadas da casa. Audiência do último episódio dividida pela estreia. Um valor superior a 100% indica crescimento. Licenças do canal em dólares da época, sem vendas externas."],
	"canais": ["Qual plataforma lidera?", "Séries em exibição nesta semana. Média da audiência por título em cada canal. Na TV de arquivo a audiência é estimada, nas séries da partida é simulada."],
	"festivais": ["Onde ganhamos prêmios?", "Troféus de filmes e temporadas da casa, por festival ou cerimônia. Só entram resultados já anunciados na partida."]
}


static func apurar(m: Mundo, tipo: String) -> Array:
	match tipo:
		"perdas": return _perdas(m)
		"recusas": return _recusas(m)
		"expansoes": return _expansoes(m)
		"producao": return _producao(m)
		"equipe": return _equipe(m)
		"pareceres": return _pareceres(m)
		"carreira": return _carreira(m)
		"temporadas": return _temporadas(m)
		"canais": return _canais(m)
		"festivais": return _festivais(m)
	return []


static func _linha(titulo: String, valor: String, texto: String, obra := "", pessoa := "") -> Dictionary:
	return {"titulo": titulo, "valor": valor, "texto": texto, "obra": obra, "pessoa": pessoa, "n": 0.0}


static func _maior(v: Array) -> Array:
	v.sort_custom(func(a, b): return a.n > b.n)
	return v


static func _queda(v: Array) -> int:
	var pior := -1
	var perda := 0.0
	for i in range(1, v.size()):
		var d: float = v[i - 1] - v[i]
		if d > perda:
			pior = i
			perda = d
	return pior


static func _perdas(m: Mundo) -> Array:
	var lista := []
	for f in m.lancados():
		var extrato: Array = f.get("extrato_salas", [])
		var i := _queda(extrato.map(func(x): return x.ingressos))
		if i < 1: continue
		var a: Dictionary = extrato[i - 1]
		var b: Dictionary = extrato[i]
		var diferenca: float = a.ingressos - b.ingressos
		var lugar := ""
		var queda := 0.0
		for iso in a.locais:
			var d: float = a.locais[iso][1] - b.locais.get(iso, [0, 0.0])[1]
			if d > queda:
				queda = d
				lugar = " Maior perda em %s, %s ingressos." % [Banco.pais(iso), Mundo.gente_txt(d)]
		var texto := "%s a %s  ·  %s para %s ingressos. As sessões passaram de %s a %s e a ocupação de %d%% a %d%%." % [
			m.data_curta(a.semana), m.data_curta(b.semana), Mundo.gente_txt(a.ingressos), Mundo.gente_txt(b.ingressos),
			Dados.milhar(a.sessoes), Dados.milhar(b.sessoes), roundi(100 * a.ocupacao), roundi(100 * b.ocupacao)]
		var l := _linha(f.titulo, "−%d%%" % roundi(diferenca * 100 / a.ingressos), texto + lugar, f.id)
		l.n = diferenca
		lista.append(l)
	for s in m.series.values():
		for t in s.temporadas:
			var i := _queda(t.aud)
			if i < 1: continue
			var d: float = t.aud[i - 1] - t.aud[i]
			var txt := "T%d  ·  E%d para E%d, %s a %s espectadores." % [t.n, i, i + 1, Mundo.gente_txt(t.aud[i - 1]), Mundo.gente_txt(t.aud[i])]
			var k := i - int(t.get("estimados", 0))
			if k >= 0 and k < t.get("abandono", []).size(): txt += " No episódio %d, %s saíram antes do fim." % [i + 1, Mundo.gente_txt(t.abandono[k])]
			else: txt += " Registro legado, sem medida de conclusão."
			var l := _linha(s.titulo, "−%d%%" % roundi(d * 100 / t.aud[i - 1]), txt, s.id)
			l.merge({"temporada": t.n - 1, "ep": i})
			l.n = d
			lista.append(l)
	return _maior(lista)


static func _recusas(m: Mundo) -> Array:
	var dados := {}
	for f in m.filmes.values():
		for cargo in f.get("testes", {}):
			var teste: Dictionary = f.testes[cargo]
			for id in teste.ids: dados[id + "|" + f.id] = [teste.s, "Teste de elenco"]
	for chave in m.negociacoes:
		var neg: Dictionary = m.negociacoes[chave]
		if not neg.ofertas: continue
		var op: Dictionary = neg.ofertas[-1]
		dados[chave] = [op.get("s", -1), "Oferta de %s para um pedido de %s" % [m.dinheiro(op.oferta), m.dinheiro(op.pedido)]]
	var v := []
	for chave in dados:
		var id := String(chave).get_slice("|", 0)
		var fid := String(chave).get_slice("|", 1)
		var f: Dictionary = m.filmes.get(fid, {})
		if not f or id in Producao.gente(f) or id == f.autor: continue
		var pessoa := m.pessoa(id)
		if not pessoa: continue
		var dia: int = dados[chave][0]
		var depois := []
		if dia >= 0:
			for credito in Elenco.carreira(m, id):
				var o := m.obra(credito.id)
				if o and o.semana_abs > dia: depois.append(o)
		depois.sort_custom(func(a, b): return a.bil > b.bil)
		var quando := m.data_curta(dia) if dia >= 0 else "Contato sem data"
		var txt := "%s  ·  %s em %s." % [quando, dados[chave][1], f.titulo]
		if depois:
			txt += " Depois vieram %d títulos. Maior renda em %s (%d), %s%s." % [depois.size(), depois[0].titulo, depois[0].ano,
				m.dinheiro(depois[0].bil), " estimados" if depois[0].est else ""]
		elif dia >= 0: txt += " Sem nova estreia de cinema registrada."
		var l := _linha(pessoa.nome, "Fama %d" % roundi(m.fama(id)), txt, depois[0].id if depois else fid, id)
		l.n = m.fama(id)
		v.append(l)
	return _maior(v)


static func _expansoes(m: Mundo) -> Array:
	var v := []
	for e in m.mercado_vivo.get("expansoes", []):
		var txt := "%s  ·  %s  ·  %s em caixa antes do pagamento." % [m.data_curta(e.s), e.empresa, m.dinheiro(e.caixa)]
		var fid := ""
		if e.repasses:
			var a: Dictionary = e.repasses[0]
			fid = a.id
			var total: float = e.repasses.reduce(func(soma, x): return soma + x.valor, 0.0)
			txt += " %d filmes trouxeram %s. %s respondeu por %s, o equivalente a %d%% do custo." % [e.repasses.size(), m.dinheiro(total),
				m.filmes.get(fid, {}).get("titulo", fid), m.dinheiro(a.valor), roundi(a.valor / e.valor * 100.0)]
			if e.caixa - a.valor < e.valor: txt += " Sem esse repasse, faltaria caixa, mantidos os demais movimentos."
		else: txt += " Sem repasses de salas registrados no período."
		var l := _linha(e.setor, m.dinheiro(e.valor), txt, fid)
		l.obras = e.repasses
		v.append(l)
	return v


static func _producao(m: Mundo) -> Array:
	var v := []
	for f in m.lancados():
		var p: Dictionary = f.get("plano_inicial", {})
		if not p: continue
		var orcado: float = (p.bruto + p.equipe + p.campanha) * (1 - p.externo)
		var direcao := []
		for profissional in m.diretoria.equipe + m.diretoria.ex:
			if profissional.cargo == "producao" and f.id in profissional.projetos: direcao.append(profissional.nome)
		var txt := "%s  ·  %s previstos e %s pagos. A estreia levou %d semanas, com %d previstas. %s." % [
			m.data_curta(f.lancado), m.dinheiro(orcado), m.dinheiro(f.gasto), f.lancado - p.s, p.semanas,
			"Direção de produção de " + ", ".join(direcao) if direcao else "Sem direção de produção registrada"]
		var l := _linha(f.titulo, m.dinheiro(orcado - f.gasto), txt, f.id)
		l.n = orcado - f.gasto
		v.append(l)
	return _maior(v)


static func _equipe(m: Mundo) -> Array:
	var v := []
	for p in m.diretoria.equipe + m.diretoria.ex:
		if p.get("motivo", "") in ["Finalista", "Prazo vencido"]: continue
		var situacao := "%s em %s" % [p.motivo, m.data_curta(p.semana)] if p.has("motivo") else "Contrato de %s a %s" % [m.data_curta(p.inicio), m.data_curta(p.fim)]
		var txt := "%s  ·  %s  ·  %d projetos. Avaliação de contratação %d." % [Diretoria.CARGOS[p.cargo][0], situacao, p.projetos.size(), p.nota]
		if p.get("treino", 0): txt += " Formação em andamento."
		var l := _linha(p.nome, m.dinheiro(p.pago), txt, p.projetos.back() if p.projetos else "")
		l.obras = p.projetos.map(func(id): return {"id": id})
		v.append(l)
	return v


static func _pareceres(m: Mundo) -> Array:
	var v := []
	var vistos := {}
	var relatorios: Array = m.olheiros.get("relatorios", []).duplicate()
	relatorios.reverse()
	for r in relatorios:
		var e := m.vivo(r.quem)
		var p := m.pessoa(r.quem)
		if not p or not e.get("testado", false) or not e.has("visto") or vistos.has(r.quem): continue
		vistos[r.quem] = true
		var desvio := absf(float(e.visto.v) - r.v)
		var txt := "%s  ·  A faixa do relatório era de %d a %d. A avaliação após o teste ficou em %d, com margem de %d pontos." % [
			m.data_curta(r.s), roundi(r.v - r.mg), roundi(r.v + r.mg), roundi(e.visto.v), roundi(e.visto.mg)]
		v.append(_linha(p.nome, "Na faixa" if desvio <= r.mg else "Fora da faixa", txt, "", r.quem))
	return v


static func _carreira(m: Mundo) -> Array:
	var v := []
	for x in m.fundador.get("filmografia", []):
		if x.get("serie", false):
			var s: Dictionary = m.series.get(x.id, {})
			if not s or x.temporada > s.temporadas.size(): continue
			var t: Dictionary = s.temporadas[x.temporada - 1]
			var descricao := "%s  ·  %s  ·  %s  ·  %s." % [m.data_curta(x.s), x.estudio, ", ".join(x.funcoes), t.canal]
			var item := _linha(x.titulo, Mundo.gente_txt(t.media) if t.aud else "Estreia", descricao, x.id)
			item.merge({"temporada": x.temporada - 1, "ep": 0})
			v.append(item)
			continue
		var f: Dictionary = m.filmes.get(x.id, {})
		if not f: continue
		var equipe := Producao.gente(f)
		equipe.erase(Fundador.ID)
		var revelados := []
		for id in equipe:
			var creditos: Array = m.vivo(id).get("filmes", [])
			if m.novatos.get(id, {}).get("de_olheiro", false) and creditos and creditos[0] == f.id:
				revelados.append(m.pessoa(id).nome)
		var txt := "%s  ·  %s  ·  %s. %d parceiros em cena e na equipe." % [m.data_curta(x.s), x.estudio, ", ".join(x.funcoes), equipe.size()]
		if revelados: txt += " Primeiros créditos de " + ", ".join(revelados) + "."
		v.append(_linha(f.titulo, m.dinheiro(f.bilheteria), txt, f.id))
	return v


static func _temporadas(m: Mundo) -> Array:
	var v := []
	for s in m.series.values():
		for t in s.temporadas:
			if not t.aud or t.aud[0] <= 0: continue
			var txt := "%s  ·  %d  ·  %d episódios medidos, média de %s. Estreia com %s e última exibição com %s." % [
				t.get("canal", s.canal), t.ano, t.aud.size(), Mundo.gente_txt(t.media), Mundo.gente_txt(t.aud[0]), Mundo.gente_txt(t.aud[-1])]
			if t.has("receita"): txt += " Licenças de %s." % m.dinheiro(t.receita)
			var n: float = t.aud[-1] / t.aud[0]
			var l := _linha("%s  ·  T%d" % [s.titulo, t.n], "%d%%" % roundi(100 * n), txt, s.id)
			l.n = n
			l.merge({"temporada": t.n - 1, "ep": t.aud.size() - 1})
			v.append(l)
	return _maior(v)


static func _canais(m: Mundo) -> Array:
	var por := {}
	for item in Series.parada(m, 1000000):
		var o: Dictionary = item[0]
		if not o.estudio: continue
		var l: Dictionary = por.get_or_add(o.estudio, {"obras": [], "estimadas": 0, "total": 0.0})
		l.obras.append({"id": o.id, "audiencia": item[1]})
		l.total += item[1]
		if o.real: l.estimadas += 1
	var v := []
	for canal in por:
		var p: Dictionary = por[canal]
		var n: float = p.total / p.obras.size()
		var txt := "%d títulos, %d estimados e %d simulados. Maior audiência em %s." % [p.obras.size(), p.estimadas,
			p.obras.size() - p.estimadas, m.obra(p.obras[0].id).titulo]
		var l := _linha(canal, Mundo.gente_txt(n), txt, p.obras[0].id)
		l.n = n
		l.obras = p.obras
		v.append(l)
	return _maior(v)


static func _festivais(m: Mundo) -> Array:
	var por := {}
	for x in Premios.estante(m):
		var p: Array = por.get_or_add(x.nome, [])
		p.append({"id": x.obra, "ano": x.ano, "texto": "%d  ·  %s" % [x.ano, Banco.categorias.get(x.cat, x.cat)]})
	var v := []
	for nome in por:
		var obras: Array = por[nome]
		var l := _linha(nome, str(obras.size()), "De %d a %d. Última premiação em %s." % [
			obras[-1].ano, obras[0].ano, m.obra(obras[0].id).titulo], obras[0].id)
		l.obras = obras
		l.n = obras.size()
		v.append(l)
	return _maior(v)
