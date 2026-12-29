class_name Pauta
extends RefCounted
## Uma ideia pode ficar anos na gaveta. Um tratamento ou uma decisão monetária tem um único registro.

const CAMPOS := ["titulo", "premissa", "sinopse", "personagens", "cenas", "clima", "limites", "notas"]
const COLUNAS := ["Título de trabalho", "Premissa", "Sinopse", "Personagens · um nome por linha", "Cenas · uma por linha", "Clima e referências", "O que precisa ficar", "Notas de revisão"]
const GENEROS := ["drama", "suspense", "comedia", "romance", "terror", "acao", "aventura", "fantasia", "historico", "musical", "ficcao", "policial"]


static func criar(m: Mundo, exemplo := false) -> Dictionary:
	var i := {"id": Diretoria._id(m, "i"), "s": m.semana, "estado": "Em pauta", "genero": "drama", "lingua": Banco.paises[m.estudio.pais].get("lingua", "en"),
		"loc": "", "motivo": "", "teto": Diretoria.escala(m) * (0.11 if m.estudio.get("sala", false) else 4.0), "versoes": [], "escolhida": -1, "filme": "", "origens": [], "volta": -1}
	for k in CAMPOS: i[k] = ""
	if exemplo:
		var poa: bool = m.estudio.pais == "BR"
		i.merge({"titulo": "O Último Rolo", "genero": "suspense", "loc": "poa" if poa else "la", "lingua": "pt" if poa else "en", "motivo": "projetor",
			"premissa": "Na última sessão de um cinema de %s, uma projecionista encontra uma gravação que contradiz a memória da família." % ("Porto Alegre" if poa else "Los Angeles"),
			"sinopse": "Inês prepara a última sessão. Entre os rolos, há uma lata com a data " + ("da enchente" if poa else "do terremoto") + ".\nNa projeção, o pai que diz ter partido naquela noite aparece comprando dois ingressos.\nInês precisa decidir se deixa a fita correr até o último quadro.",
			"personagens": "Inês\nVicente\nRaul\nLúcia", "clima": "Suspense íntimo, poeira no feixe de luz e ruído do projetor.", "limites": "O público precisa enxergar a reação de Inês antes da revelação."}, true)
	m.diretoria.ideias.push_front(i)
	m.diretoria.selecionada = i.id
	return i


static func atual(m: Mundo) -> Dictionary:
	for i in m.diretoria.ideias:
		if i.id == m.diretoria.selecionada: return i
	return {}


static func livre(i: Dictionary) -> bool:
	return not i.is_empty() and i.estado == "Em pauta" and i.filme == ""


static func cruzar(m: Mundo, a: Dictionary, b: Dictionary) -> Dictionary:
	if a == b or not livre(a) or not livre(b): return {}
	var nova := criar(m)
	nova.origens = [a.id, b.id]
	for k in CAMPOS:
		nova[k] = String(a[k]) + (" / " if k == "titulo" else "\n") + String(b[k])
	for k in ["teto", "lingua", "loc", "genero", "motivo"]: nova[k] = a[k]
	nova.genero2 = b.genero
	return nova


static func prazo(m: Mundo) -> int:
	return 2 if Diretoria.pessoa(m, "desenvolvimento") else 4


static func valor(m: Mundo, i: Dictionary) -> float:
	return maxf(0.00001, minf(0.012 * Diretoria.escala(m), i.teto * 0.04))


static func tratar(m: Mundo, i: Dictionary, autor: String) -> String:
	if not livre(i) or i.premissa.strip_edges() == "": return "Escreva uma premissa antes de encomendar o tratamento."
	var p := m.pessoa(autor)
	if not p or not Elenco.ativo(m, autor): return "Esse profissional já não está disponível."
	var v: float = valor(m, i) * (0.65 + p.talento / 140.0)
	if v > m.estudio.caixa: return "Saldo insuficiente para a encomenda."
	if i.versoes.any(func(x): return x.autor_id == autor and x.estado == "Escrevendo"): return "Essa pessoa já trabalha nesta ideia."
	var estilo := absi(hash(autor + i.id + str(i.versoes.size()))) % 4
	var em := m.semana + prazo(m)
	var proposta: String = ["Inverto o ponto de vista. A pessoa que parecia esconder algo abre o filme.", "Começo pelo desfecho e volto à primeira escolha que levou até ele.", "Vou concentrar o conflito em duas pessoas e uma única noite.", "Quero um plano longo para o confronto. O silêncio fecha a última cena."][estilo]
	var vrs := {"autor": p.nome, "autor_id": autor, "pronta": em, "texto": proposta, "estado": "Escrevendo", "custo": v, "estilo": estilo, "premissa": i.premissa, "notas": i.notas}
	i.versoes.append(vrs)
	m.pagar(v)
	Diretoria.registrar(m, "Encomenda", "%s · %s, entrega em %s por %s." % [i.titulo, p.nome, m.data_curta(em), m.dinheiro(v)], "", autor)
	return "Tratamento encomendado."


static func mudar(m: Mundo, i: Dictionary, acao: String) -> String:
	if not livre(i):
		if acao == "Retomar" and i.estado in ["Arquivada", "Em espera"]:
			i.estado = "Em pauta"
			return "De volta à mesa."
		return "A proposta está encerrada."
	match acao:
		"Arquivar": i.estado = "Arquivada"
		"Adiar":
			i.estado = "Em espera"
			i.volta = m.semana + 4
		"Vender":
			if i.premissa.strip_edges().length() < 24 or not i.versoes.any(func(x): return x.estado == "Para ler"):
				return "Uma compradora pede premissa e tratamento concluído."
			var v: float = valor(m, i) * (1.05 + float(m.estudio.prestigio) * 0.012)
			i.estado = "Vendida"
			i.venda = v
			m.receber(v)
		_: return ""
	Diretoria.registrar(m, "Ideia", "%s · %s." % [i.titulo, i.estado])
	return "Decisão registrada."


static func debater(m: Mundo, i: Dictionary, plano: int) -> Dictionary:
	# Projeções explícitas, sem consulta a valores futuros de elenco ou bilheteria.
	var bruto: float = i.teto * [0.7, 1.0, 1.20][plano]
	var externo := 0.4 if plano == 2 else 0.0
	var cedido := 0.42 if plano == 2 else 0.0
	var duracao: int = [15, 25, 28][plano] + (0 if Diretoria.pessoa(m, "producao") else 2)
	var equipe := 0.35 * bruto
	var campanha := bruto * 0.15
	var fixo := m.custo_fixo() + m.juros()
	var obrig := m.comprometido()
	var inicio: float = m.estudio.caixa - obrig
	var total := (bruto + equipe + campanha) * (1.0 - externo) + fixo * duracao + minf(duracao, m.estudio.get("parcelas", 0)) * Fundador.parcela(m)
	var equilibrio := total / (0.43 * (1.0 - cedido))
	var fatia: float = m.fatia(m.estudio.pais)
	var potencial: float = bruto * (2.2 + 1.2 * sqrt(fatia) + m.estudio.prestigio * 0.012 + (0.15 if Diretoria.pessoa(m, "distribuicao") else 0.0))
	var erro := clampf(0.65 - 0.04 * Fundador.nivel(m, "financas") - (0.14 if Diretoria.pessoa(m, "financas") else 0.0), 0.25, 0.8)
	var fluxo := []
	for k in range(duracao + 1):
		var progress := float(k) / duracao
		var gastos := (bruto + equipe) * (1.0 - externo) * (0.15 * minf(1, progress * 4) + 0.60 * clampf((progress - 0.25) * 2, 0, 1) + 0.25 * clampf((progress - 0.75) * 4, 0, 1))
		var saldo := inicio - gastos - fixo * k - mini(k, m.estudio.get("parcelas", 0)) * Fundador.parcela(m)
		if k == duracao: saldo -= campanha * (1.0 - externo)
		fluxo.append([k, saldo])
	var cenarios := []
	for fator in [1.0 - erro, 1.0, 1.0 + erro]:
		cenarios.append(potencial * float(fator) * 0.43 * (1.0 - cedido) - total)
	return {"tipo": plano, "s": m.semana, "bruto": bruto, "externo": externo, "cedido": cedido, "semanas": duracao, "total": total, "equilibrio": equilibrio, "saldo": inicio - total,
		"fluxo": fluxo, "cenarios": cenarios, "margem": erro, "ideia": i.id, "equipe": equipe, "campanha": campanha, "fixo": fixo}


static func parecer(m: Mundo, p: Dictionary, cargo: String, pergunta: int) -> String:
	var h := Diretoria.pessoa(m, cargo)
	var quem: String = h.nome if h else "Parecer preliminar"
	var v := m.dinheiro(p.equilibrio)
	var a: Array
	match cargo:
		"financas":
			a = ["Faltariam %s antes de estrear." % m.dinheiro(-p.saldo) if p.saldo < 0 else "Ficam %s antes das primeiras receitas." % m.dinheiro(p.saldo),
				"Cada semana extra custa ao menos %s." % m.dinheiro(p.fixo), "Quatro semanas consomem %s de despesas fixas." % m.dinheiro(p.fixo * 4),
				"Reserve a folha e limite a rodagem a %s." % m.dinheiro(maxf(0.0, m.estudio.caixa - m.comprometido() - p.fixo * p.semanas) / 1.5)]
		"distribuicao":
			a = ["A bilheteria precisa chegar a %s para cobrir o plano." % v, "Com campanha, miramos %s." % m.data_curta(m.semana + p.semanas),
				"A data iria para %s. Reveja os rivais antes de fechar." % m.data_curta(m.semana + p.semanas + 4), "Uma parceira assume 40% dos custos, mas fica com 42% da receita."]
		_:
			a = ["Ainda há %s para escalar a equipe." % m.dinheiro(p.equipe), "O plano demanda %d semanas. A organização do set pode poupar até duas." % p.semanas,
				"Use o intervalo para ensaiar. Uma nova versão leva %d semanas." % prazo(m), "Enxugue locações e preserve o clímax. A verba para campanha é de %s." % m.dinheiro(p.campanha)]
	return "%s · %s" % [quem, a[pergunta]]


static func aprovar(m: Mundo, i: Dictionary, plano: int) -> Dictionary:
	if not livre(i) or i.titulo.strip_edges().is_empty() or i.premissa.strip_edges().is_empty() or i.teto <= 0 or plano not in [0, 1, 2]: return {}
	var p := debater(m, i, plano)
	var v: Dictionary = i.versoes[i.escolhida] if i.escolhida >= 0 and i.escolhida < i.versoes.size() else {}
	if v and v.estado != "Para ler": return {}
	var op := {"autor": v.get("autor_id", m.fundador.get("id", "")), "titulo": i.titulo.strip_edges(), "lingua": i.lingua, "loc": i.loc,
		"genero": i.genero, "genero2": i.get("genero2", ""), "epoca": "atual", "motivo": i.motivo}
	if i.motivo == "projetor": op.sexo = "F"
	if v:
		op.tom = [35, 52, 62, 28][v.estilo]
		op.base = 18.0 + float(m.pessoa(v.autor_id).talento) * 0.58
	else:
		op.base = 45.0 + Fundador.nivel(m, "criatividade") * 4 + m.nivel("roteiro") * 2 + Vivencia.efeito(m, "roteiro")
	var r := Roteiro.criar(m, op)
	r.preco = 0.0
	r.premissa = i.premissa
	r.sinopse = Array((i.sinopse if not i.sinopse.is_empty() else i.premissa).split("\n", false))
	if v: r.sinopse.append(v.texto)
	var cenas := String(i.cenas).split("\n", false)
	for k in mini(cenas.size(), r.cenas.size()):
		r.cenas[k].texto = cenas[k]
		r.cenas[k].autoral = true
	var f := Producao.criar(m, r)
	var nomes := String(i.personagens).split("\n", false)
	for k in mini(nomes.size(), f.papeis.size()): m.batizar(f, k, nomes[k].strip_edges())
	f.argumento = i.duplicate(true)
	f.orcamento = p.bruto
	f.reescrita_ate = m.semana + (1 if v else prazo(m))
	Fundador.escrever(m, f)
	if plano == 2:
		f.socio = {"nome": "Consórcio regional", "iso": m.estudio.pais, "parte": p.externo, "fica": p.cedido, "txt": "Financia 40% e recebe 42%."}
	f.plano_inicial = p.duplicate(true)
	for tr in i.versoes: f.gasto += tr.custo
	m.filmes[f.id] = f
	i.filme = f.id
	i.estado = "Aprovada"
	m.diretoria.planos.append({"filme": f.id, "titulo": f.titulo, "s": m.semana, "decisao": plano, "previsto": p.total, "sem": p.semanas})
	Diretoria.registrar(m, "Aprovação", "%s · %s. Teto de rodagem de %s." % [i.titulo, Diretoria.PLANOS[plano], m.dinheiro(p.bruto)], f.id)
	m.noticia("estudio", "%s iniciou o desenvolvimento de %s." % [m.estudio.nome, i.titulo], f.id)
	return f
