extends RefCounted
## Põe qualquer decisão do jogo na mesa, para a foto e para o teste: por(m, "favor:sobrinho"). Falso quando não deu.

const RIVAIS := ["assedio", "roteiro", "parceria", "aposta", "cutucada", "data"]
const SOLTAS := ["cobranca", "censura", "janela", "janela:muitas", "campanha", "serie:vender", "serie:renovar", "talento:renovar", "talento:rever", "talento:emprestar"]
const FASES := {"favor": "desenvolvimento", "crise": "filmagem", "casal": "filmagem", "denuncia": "filmagem"}


static func todas() -> Array:
	var v := []
	for e in Banco.eventos: v.append("producao:" + e.id)
	for x in Banco.vivencia: v.append("vida:" + x.id)
	for k in [["favor", "favores"], ["crise", "crises"], ["denuncia", "denuncias"], ["casal", "cartas_casal"]]:
		for d in Banco.bastidores[k[1]]: v.append("%s:%s" % [k[0], d.id])
	for s in RIVAIS: v.append("rival:" + s)
	return v + SOLTAS


## O filme da cena, na fase pedida, com um casal inventado e adulto nos dois primeiros papéis.
static func filme(m: Mundo, fase: String, mais := {}) -> Dictionary:
	var chave := "ferramenta_%s_%s%s" % [fase, mais.get("genero", ""), mais.get("publico", "")]   # o mesmo filme serve para as próximas decisões
	if m.has_meta(chave) and m.filmes.has(m.get_meta(chave)):
		var g: Dictionary = m.filmes[m.get_meta(chave)]
		g.merge({"fase": fase, "eventos_vistos": []}, true)
		if g.papeis[0].ator != "" and g.papeis[1].ator != "": return g
	var f := {}
	for i in 60:
		f = Producao.criar(m, Roteiro.criar(m, {"publico": "16"}.merged(mais, true)))
		if f.papeis.size() > 2 and f.papeis.all(func(x): return not Mirins.papel(x)): break
	m.filmes[f.id] = f
	f.orcamento = Producao.orc_ideal(m, f) * 0.6
	m.escalar_tudo(f)
	var ela := Bastidores.inventar(m, "ator", m.estudio.pais, "F", 29, 42.0)
	var ele := Bastidores.inventar(m, "ator", m.estudio.pais, "M", 32, 42.0)
	while not Bastidores.combinam(m, ela, ele):
		ela = Bastidores.inventar(m, "ator", m.estudio.pais, "F", 29, 42.0)
		ele = Bastidores.inventar(m, "ator", m.estudio.pais, "M", 32, 42.0)
	for i in 2: f.papeis[i].merge({"ator": [ela, ele][i], "cache": 0.004 * m.indice()}, true)
	f.fase = fase
	f.autor = ""
	f.semana_fase = 2
	f.prazo = Producao.prazos(m, f)
	f.merge({"critica": 66.0, "base_critica": 66.0, "base_publico": 68.0, "publico_nota": 70.0, "qualidade": 67.0}, true)
	f.corte.dur = 112
	f.gasto = f.orcamento * 0.4
	if fase in ["cartaz", "catalogo"]: f.merge({"bilheteria": 60.0 * m.indice(), "lancado": m.semana - 6}, true)
	m.set_meta(chave, f.id)
	return f


static func por(m: Mundo, nome: String) -> bool:
	m.pendencias.clear()
	m.estudio.caixa = maxf(m.estudio.caixa, 40.0 * m.indice())
	var t := nome.get_slice(":", 0)
	var id := nome.get_slice(":", 1) if ":" in nome else ""
	if t == "vida" and not m.fundador.has("vida"):   # partida jogada pelo robô, ou de antes de existir história de vida
		if not m.fundador: Fundador.comecar(m, Fundador.opcoes(m.estudio.pais, m.ano()), true)
		m.fundador.vida = Vivencia._nova_vida(m)
		m.fundador.efeitos = Vivencia.soma(m.fundador)
	match t:
		"producao":
			for e in Banco.eventos: if e.id == id: m.pendencias.append(Producao.imprevisto(m, filme(m, e.fase), e))
		"vida":
			for x in Banco.vivencia:
				if x.id != id: continue
				if x.has("fase"): filme(m, x.fase)
				if x.has("dupla") and not m.novatos.has(m.fundador.vida.get("dupla", "")): m.fundador.vida.dupla = Bastidores.inventar(m, "direcao", m.estudio.pais, "F", 34, 30.0)
				if x.has("mentor") and m.fundador.mentores.is_empty(): m.fundador.mentores = ["Dona Celeste"]
				m.pendencias.append(Vivencia.cartao(m, m.fundador, x))
		"favor":
			var fases: Array = Bastidores._modelo("favores", id).fase
			var f := filme(m, fases[0])
			if id == "carro": f.papeis[0].ator = ""
			Bastidores._novo_favor(m, id)
			if id == "carro": m.remove_meta("ferramenta_%s_" % fases[0])
		"crise":
			var d := Bastidores._modelo("crises", id)
			filme(m, d.get("fase", "filmagem"), {"genero": d.generos[0]} if d.has("generos") else {})
			m.bastidores.crises.clear()
			Bastidores._nova_crise(m, id)
		"denuncia":
			filme(m, "filmagem")
			Bastidores._nova_denuncia(m, id)
		"casal":
			var d := Bastidores._modelo("cartas_casal", id)
			var f := filme(m, "filmagem")
			m.bastidores.casais.clear()
			for k in m.bastidores.vistos.keys(): if String(k).begins_with(id): m.bastidores.vistos.erase(k)
			if d.fase != "": Bastidores.juntar(m, f.papeis[0].ator, f.papeis[1].ator, d.fase, f.id)
			Bastidores._nova_carta(m, id)
		"cobranca":
			if por(m, "favor:envelope"): m.decidir(0)
			Bastidores._cobra(m, m.bastidores.favores[0])
		"censura":
			m.bastidores.nivel = 2
			for tom in Banco.bastidores.tons:
				var f := filme(m, "desenvolvimento", {"genero": tom.generos[0]} if tom.get("generos", []) else {})
				f.erase("adulto")
				Censura.definir(m, f, tom.id, 3)
				if f.has("adulto"): f.adulto.ousadia = 9   # em país livre quase nada é cortado: aqui interessa a carta
				Censura.examinar(m, f)
				if m.pendencias: break
		"janela":
			m.remove_meta("ferramenta_catalogo_12") if m.has_meta("ferramenta_catalogo_12") else null
			var f := filme(m, "catalogo", {"publico": "12"})
			m._oferecer_janela(f)
			if id == "muitas" and m.pendencias:
				var ops: Array = m.pendencias[0].opcoes
				while ops.size() < 8: ops.append(ops[-1 if ops.size() > 4 else 0].duplicate())
		"campanha":
			var f := filme(m, "cartaz")
			var cats := {}
			for k in ["filme", "direcao", "atriz", "roteiro"]: cats[k] = [{"obra": f.id, "titulo": f.titulo, "meu": true, "real": false, "nota": 80.0, "pessoa": f.papeis[0].ator if k == "atriz" else ""}]
			m.temporada.oscar = {"ano": m.ano(), "cats": cats, "campanha": 0.0}
			for c in Banco.cerimonias: if c.id == "oscar": m.pendencias = [Premios.convite_campanha(m, c, 4)]
		"rival": _rival(m, id)
		"serie": _serie(m, id)
		"talento": _talento(m, id)
	return not m.pendencias.is_empty()


static func _rival(m: Mundo, sub: String) -> void:
	var c: Dictionary = {}
	for x in Concorrentes.casas(m):
		if c.is_empty() or not x.carteira.is_empty() and c.carteira.is_empty(): c = x
	c.merge({"rixa": 20.0 if sub == "parceria" else 60.0, "respeito": 60.0, "caixa": maxf(c.caixa, 900.0 * m.indice())}, true)
	match sub:
		"assedio":
			for i in 2: m.soma_fama(filme(m, "desenvolvimento").papeis[i].ator, 30.0)
		"parceria": filme(m, "desenvolvimento").socio.nome = ""
		"cutucada": filme(m, "cartaz")
		"aposta", "data":
			var f := filme(m, "pronto")
			Concorrentes.dados(m).duelos.clear()
			for x in Concorrentes.casas(m):
				for id in x.carteira:
					var o := m.obra(id)
					if o.is_empty() or o.semana_abs < m.semana + 5 or o.semana_abs > m.semana + 20 or int(o.semana_abs) % 52 > 46: continue
					c = x
					f.data = int(o.semana_abs)
			c.merge({"rixa": 60.0, "respeito": 60.0, "caixa": maxf(c.caixa, 900.0 * m.indice())}, true)
	Concorrentes._tenta(m, sub, c)


static func _serie(m: Mundo, acao: String) -> void:
	var s := Series.criar(m, {"formato": "semanal", "genero": "drama"})
	Series.escalar(m, s)
	s.piloto = 71.0
	s.fase = "oferta"
	Series._ofertas(m, s)
	if acao == "vender": return
	Series.decidir(m, m.pendencias.pop_front(), {"canal": "Canal 9", "lic": s.custo_ep * 1.3, "alc": 1.0, "meta": "audiência"})
	for i in 300:
		m.semana += 1
		Series.semana(m, s)
		if s.fase == "decisao": break


static func _talento(m: Mundo, acao: String) -> void:
	var id := Bastidores.inventar(m, "ator", m.estudio.pais, "F", 27, 46.0)
	m.olheiros.casa.clear()
	m.mexe(id).rel = 60.0
	var preco := Elenco.preco(m, id)
	m.olheiros.casa[id] = {"desde": m.semana - 26, "ate": m.semana + 8, "anos": 3, "salario": preco * 0.02, "cache": preco * 0.6, "curso": "", "desde_curso": m.semana, "lingua": "", "imprensa": 0, "emprestado": -1, "revisto": -99, "aulas": 0}
	var c: Dictionary = m.olheiros.casa[id]
	if acao != "renovar": c.ate = m.semana + 90
	if acao == "rever": c.cache = preco * 0.2
	for i in 6000:
		Olheiros._semana_casa(m, id)
		if m.pendencias or acao != "emprestar": break
