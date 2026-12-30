class_name Diretoria
extends RefCounted
## A diretoria cuida da empresa, enquanto o elenco negocia os créditos de uma obra.
## Uma consulta jamais consome o sorteio da partida ou contrata alguém por acidente.

const CARGOS := {
	"executivo": ["Produção executiva", "producao", 1.4, "coordena imprevistos e pode autorizar pequenas despesas"],
	"desenvolvimento": ["Desenvolvimento", "roteiro", 1.1, "traz propostas de roteiro e prepara tratamentos"],
	"leitura": ["Leitura de roteiros", "roteiro", 0.62, "reduz a incerteza dos pareceres"],
	"casting": ["Direção de elenco", "elenco", 1.05, "forma duplas e melhora o acesso ao elenco"],
	"olheiro": ["Pesquisa de talentos", "elenco", 0.75, "orienta testes e abre vagas de descoberta"],
	"producao": ["Direção de produção", "producao", 1.12, "planeja diárias e reduz o risco do set"],
	"financas": ["Finanças", "", 1.15, "refina as projeções de caixa e sinaliza déficits"],
	"juridico": ["Jurídico", "", 1.20, "negocia licenças mais vantajosas"],
	"arte": ["Direção de arte", "arte", 1.0, "amplia a seleção de cartazes"],
	"foto": ["Fotografia", "producao", 1.0, "ajuda a preparar a luz e o set"],
	"montagem": ["Montagem", "pos", 0.91, "melhora o acabamento das cenas"],
	"som": ["Som", "pos", 0.85, "ajuda a finalizar a mixagem"],
	"distribuicao": ["Distribuição", "marketing", 1.26, "melhora a campanha e a venda por território"],
	"imprensa": ["Imprensa", "marketing", 0.83, "amplia a presença nos canais de divulgação"]
}
const FONTES := ["Anúncio", "Indicação", "Abordagem direta"]
const VINCULOS := ["Equipe fixa", "Consultoria", "Por obra"]
const METODOS := [
	["Elenco primeiro", "Concentraria as cenas em duas locações e manteria a dupla principal.", "Juntaria os exteriores em uma diária. O filme fica mais íntimo.", "Relações", "drama"],
	["Força da imagem", "Faria testes abertos e protegeria a locação do clímax.", "Trocaria a estrela por uma revelação e manteria os ensaios.", "Descoberta", "suspense"],
	["Prazo e caixa", "Negociaria a distribuição antes de montar a equipe.", "Entregaria uma versão mais curta e venderia uma janela local.", "Autonomia", "comedia"],
	["Oficina de atores", "Começaria pela leitura em dupla e rodaria em ordem de emoção.", "Usaria o próprio galpão. Troco deslocamentos por ensaios.", "Formação", "romance"]
]
const PLANOS := ["Produção enxuta", "Rodagem completa", "Coprodução"]
const DECISOES := ["Risco", "Prazo", "Adiar", "Alternativa"]


static func preparar(m: Mundo) -> void:
	var d := m.diretoria
	for k in ["equipe", "vagas", "historico", "ideias", "planos", "direitos", "ex", "consultas"]:
		if not d.has(k): d[k] = []
	d.merge({"limite": 0, "palcos": 1, "contador": 0, "filtros": {}, "fundo": 0.0, "catalogo": {}, "selecionada": "", "ultimo": -1})


static func nova_empresa(m: Mundo) -> void:
	var anterior := m.diretoria
	m.diretoria = {}
	preparar(m)
	for k in ["historico", "ex", "ideias", "contador"]: m.diretoria[k] = anterior.get(k, m.diretoria[k])
	registrar(m, "Empresa", "Nova sede de trabalho em %s." % m.estudio.nome)


static func registrar(m: Mundo, tipo: String, texto: String, obra := "", pessoa := "") -> void:
	var d := m.diretoria
	d.historico.push_front({"s": m.semana, "tipo": tipo, "texto": texto, "obra": obra, "pessoa": pessoa, "empresa": m.estudio.nome})
	# Arquiva só os movimentos antigos de rotina, preservando as escolhas importantes.
	if d.historico.size() > 4096: d.historico.pop_back()


static func escala(m: Mundo) -> float:
	return m.indice() * (0.04 + 0.96 * Banco.custo_pais(m.estudio.pais))


static func _id(m: Mundo, prefixo: String) -> String:
	m.diretoria.contador += 1
	return prefixo + str(m.diretoria.contador)


static func pessoa(m: Mundo, cargo: String) -> Dictionary:
	for p in m.diretoria.get("equipe", []):
		if p.cargo == cargo and p.inicio <= m.semana and p.fim >= m.semana: return p
	return {}


static func nivel(m: Mundo, dep: String) -> int:
	var habilidade := 0
	for p in m.diretoria.get("equipe", []):
		if CARGOS[p.cargo][1] == dep and p.inicio <= m.semana and p.fim >= m.semana:
			habilidade += int(p.nota)
	return 2 if habilidade >= 145 else (1 if habilidade >= 48 else 0)


static func folha(m: Mundo) -> float:
	var v := 0.0
	for p in m.diretoria.get("equipe", []):
		if p.inicio <= m.semana and p.fim >= m.semana: v += p.salario
	return v + maxf(0, m.diretoria.get("palcos", 1) - 1) * 0.002 * escala(m)


static func vagas_livres(m: Mundo) -> int:
	if not m.estudio.get("sala", false): return 99
	return maxi(0, 1 + int(m.estudio.caixa / maxf(0.00001, 0.28 * escala(m))) - m.diretoria.equipe.size())


static func abrir_vaga(m: Mundo, cargo: String, fonte := 0) -> Dictionary:
	if not CARGOS.has(cargo) or fonte not in [0, 1, 2]: return {}
	var d := m.diretoria
	for v in d.vagas:
		if v.cargo == cargo and v.fonte == fonte and v.ate >= m.semana: return v
	var vaga := {"id": _id(m, "v"), "cargo": cargo, "fonte": fonte, "ate": m.semana + 4, "lista": []}
	var inicio := m.rng.randi_range(0, METODOS.size() - 1)
	for i in 3:
		var sexo := "F" if m.rng.randf() < 0.5 else "M"
		var idade := m.rng.randi_range(23, 59)
		var p := m.novo_talento("roteiro", m.estudio.pais, sexo, idade, [58, 66, 76][fonte])
		var metodo := (inicio + i) % METODOS.size()
		var nota := clampi(int(p.talento), 40, 95)
		var pedido: float = (0.0014 + 0.0028 * pow(nota / 85.0, 2)) * float(CARGOS[cargo][2]) * escala(m) * [1.0, 1.06, 1.22][fonte]
		var id := _id(m, "rh")
		p.id = id
		var curriculo := {"id": id, "perfil": p, "nome": p.nome, "cargo": cargo, "metodo": metodo, "nota": nota, "idade": idade,
			"pedido": pedido, "conversa": 0, "pretensao": 100, "minimo": m.rng.randi_range(86, 99) + fonte * 3,
			"fonte": fonte, "vinculo": 0, "semanas": 52, "bonus": 0, "credito": true, "autonomia": 1, "inicio_em": [0, 1, 3][fonte],
			"tentativas": 0, "estado": "Disponível", "moral": 70, "pedidos": 0, "treino": 0, "projetos": [], "origem": vaga.id,
			"obras": m.rng.randi_range(1, maxi(3, idade - 20)), "amostra": "", "plano": "", "resultado": "", "avisou": false}
		vaga.lista.append(curriculo)
	d.vagas.push_front(vaga)
	registrar(m, "Vaga", "%s · %s. Três finalistas até %s." % [CARGOS[cargo][0], FONTES[fonte], m.data_curta(vaga.ate)])
	return vaga


static func entrevistar(m: Mundo, p: Dictionary, ideia: Dictionary, corte := false) -> void:
	if p.estado in ["Recusou", "Contratado"]: return
	var titulo: String = ideia.get("titulo", "").strip_edges()
	var teto: float = ideia.get("teto", 0.12 * escala(m))
	if titulo == "": titulo = "Projeto sem título"
	p.conversa = maxi(p.conversa, 2 if corte else 1)
	p.amostra = titulo
	p.plano = "%s  %s" % [m.dinheiro(teto * (0.8 if corte else 1.0)), METODOS[p.metodo][2 if corte else 1]]
	p.proposta = teto * (0.8 if corte else 1.0)
	p.ideia = ideia.get("id", "")


static func salario(p: Dictionary) -> float:
	return p.pedido * p.pretensao / 100.0 * [1.0, 0.62, 1.30][p.vinculo]


static func propor(m: Mundo, vaga: Dictionary, p: Dictionary, obra := "") -> String:
	if vaga not in m.diretoria.vagas or p not in vaga.lista or vaga.ate < m.semana: return "O prazo desta vaga acabou."
	if p.estado in ["Recusou", "Contratado"]: return "Esta negociação já terminou."
	if p.vinculo == 2 and (not m.filmes.has(obra) or m.filmes[obra].fase in ["cancelado", "cartaz", "catalogo"]):
		return "Selecione uma obra ativa para esse vínculo."
	if p.vinculo != 1 and vagas_livres(m) == 0: return "A sala comporta uma contratação. Use consultoria ou amplie a sede."
	var valor := salario(p)
	var luvas: float = valor * p.bonus
	if m.estudio.caixa - m.comprometido() < luvas + (m.custo_fixo() + valor) * 4.0:
		return "O caixa livre não cobre o bônus e as quatro primeiras semanas."
	var pontos: float = (3 if p.credito else -4) + p.bonus * 2 + p.autonomia + (3 if p.conversa > 0 else 0) + m.fundador.get("experiencia", {}).get("negociacao", 0)
	if p.vinculo == 1: pontos -= 5
	if p.semanas < 26: pontos -= 3
	if p.pretensao + pontos < p.minimo:
		p.tentativas += 1
		if p.tentativas >= 3:
			p.estado = "Recusou"
			registrar(m, "Recusa", "%s encerrou a negociação de %s." % [p.nome, CARGOS[p.cargo][0]], "", p.id)
			return "A negociação acabou após três ofertas abaixo do pedido."
		p.estado = "Pede pelo menos %d%% ou mais autonomia e bônus." % ceili(p.minimo - pontos)
		return p.estado
	m.pagar(luvas)
	p.estado = "Contratado"
	p.salario = valor
	p.obra = obra if p.vinculo == 2 else ""
	p.inicio = m.semana + 1 + p.inicio_em
	p.fim = p.inicio + p.semanas - 1
	p.assinou = m.semana
	p.pago = luvas
	if p.vinculo == 1: p.nota = int(p.nota * 0.8)
	m.diretoria.equipe.append(p.duplicate(true))
	m.diretoria.vagas.erase(vaga)
	for outro in vaga.lista:
		if outro.id != p.id: _arquivo(m, outro, "Finalista")
	registrar(m, "Contratação", "%s · %s, %s por semana, %s." % [p.nome, CARGOS[p.cargo][0], m.dinheiro(valor), VINCULOS[p.vinculo]], p.obra, p.id)
	return "Contrato assinado. %s começa em %s." % [p.nome, m.data_curta(p.inicio)]


static func _arquivo(m: Mundo, p: Dictionary, motivo: String) -> void:
	m.diretoria.ex.push_front({"nome": p.nome, "id": p.id, "cargo": p.cargo, "semana": m.semana, "motivo": motivo, "plano": p.plano, "nota": p.nota, "pago": p.get("pago", 0.0), "projetos": p.projetos.duplicate()})
	if m.diretoria.ex.size() > 400: m.diretoria.ex.pop_back()


static func gerir(m: Mundo, p: Dictionary, acao: String) -> String:
	if p not in m.diretoria.equipe: return "Contrato encerrado."
	match acao:
		"dispensar":
			var multa: float = p.salario * mini(4, maxi(0, p.fim - m.semana)) if p.vinculo == 0 else 0.0
			if multa > m.estudio.caixa: return "Sem caixa para a rescisão."
			m.pagar(multa)
			p.pago += multa
			_saida(m, p, "Rescisão")
			return "Rescisão de %s paga." % m.dinheiro(multa)
		"promover":
			if p.get("promocao", -26) + 26 > m.semana: return "A última promoção foi recente."
			p.salario *= 1.15
			p.nota = mini(98, p.nota + 3)
			p.moral = 95
			p.promocao = m.semana
		"renovar":
			if p.fim - m.semana > 13: return "A renovação abre no último trimestre."
			p.fim += 52
			p.salario *= 1.07
			p.avisou = false
			p.moral = mini(100, p.moral + 10)
		"treinar":
			if p.treino > m.semana or p.salario * 2 > m.estudio.caixa: return "Sem disponibilidade ou saldo para o curso."
			m.pagar(p.salario * 2)
			p.pago += p.salario * 2
			p.treino = m.semana + 4
		_: return ""
	registrar(m, "Equipe", "%s · %s. Salário semanal de %s." % [p.nome, acao, m.dinheiro(p.salario)], "", p.id)
	return "Alteração registrada."


static func _saida(m: Mundo, p: Dictionary, motivo: String) -> void:
	_arquivo(m, p, motivo)
	m.diretoria.equipe.erase(p)
	registrar(m, "Saída", "%s · %s." % [p.nome, motivo], "", p.id)
	if p.moral < 40:
		m.noticia("mercado", "%s abriu uma produtora independente após sair de %s." % [p.nome, m.estudio.nome])


static func semana(m: Mundo) -> void:
	var d := m.diretoria
	for v in d.vagas.duplicate():
		if v.ate >= m.semana: continue
		for p in v.lista: _arquivo(m, p, "Prazo vencido")
		d.vagas.erase(v)
		registrar(m, "Prazo", "Encerrada a seleção de %s." % CARGOS[v.cargo][0])
	for p in d.equipe.duplicate():
		if p.inicio > m.semana: continue
		if p.fim < m.semana or (p.obra != "" and m.filmes.get(p.obra, {}).get("fase", "") in ["cancelado", "cartaz", "catalogo"]):
			_saida(m, p, "Fim do contrato")
			continue
		if p.inicio == m.semana:
			registrar(m, "Primeiro dia", "%s assumiu %s. %s." % [p.nome, CARGOS[p.cargo][0], CARGOS[p.cargo][3]])
			if p.cargo == "desenvolvimento":
				var r := Roteiro.criar(m, {"genero": METODOS[p.metodo][4], "base": p.nota})
				r.preco *= 0.55
				m.roteiros.push_front(r)
				m.noticia("estudio", "%s trouxe o roteiro de %s com desconto. Veja a Casa dos roteiros." % [p.nome, r.titulo])
		p.pago += p.salario
		if p.treino == m.semana: p.nota = mini(98, p.nota + 4)
		if p.fim - m.semana <= 12 and not p.avisou:
			p.avisou = true
			registrar(m, "Renovação", "O contrato de %s termina em %s." % [p.nome, m.data_curta(p.fim)])
		if (m.semana - p.inicio + 1) % 13 == 0:
			p.moral = clampi(p.moral + p.autonomia - (8 if m.estudio.caixa < 0 else 0) - 3 * maxi(0, m.meus("filmagem").size() - 1), 0, 100)
			if p.moral < 35: _saida(m, p, "Aceitou outra proposta")
	for i in d.ideias:
		if i.estado == "Em espera" and i.volta <= m.semana:
			i.estado = "Em pauta"
			registrar(m, "Reunião", "%s voltou à pauta." % i.titulo)
		for v in i.versoes:
			if v.estado == "Escrevendo" and v.pronta <= m.semana:
				v.estado = "Para ler"
				registrar(m, "Tratamento", "%s entregou a versão de %s." % [v.autor, i.titulo])
	for c in d.direitos:
		if c.fim == m.semana - 1: registrar(m, "Direitos", "Voltou ao catálogo · %s, %s, %s." % [c.titulo, c.midia, c.iso], c.filme)


static func delegar(m: Mundo, f: Dictionary, ev: Dictionary) -> bool:
	var teto: int = m.diretoria.limite
	if teto == 0: return false
	var p := pessoa(m, "executivo")
	if p.is_empty() or p.autonomia == 0: return false
	# Delegação só para gastos operacionais que preservem data, elenco, final e relações.
	for op in ev.opcoes:
		var o: Dictionary = op.o
		if int(o.get("semanas", 0)) != 0 or o.has("rel") or o.has("rel_ator") or op.custo <= 0.0: continue
		if op.custo > minf(m.estudio.caixa - m.comprometido(), f.orcamento * teto / 100.0): continue
		m.paga_filme(f, op.custo)
		var texto := Producao.aplicar_evento(m, f, op)
		registrar(m, "Delegação", "%s autorizou %s para %s, dentro do limite de %d%%. %s" % [p.nome, m.dinheiro(op.custo), f.titulo, teto, texto], f.id, p.id)
		return true
	return false


static func montar_equipe(m: Mundo) -> void:
	if not m.fundador or m.estudio.porte != "gigante": return
	for cargo in ["executivo", "desenvolvimento", "distribuicao", "financas", "juridico", "arte"]:
		var vaga := abrir_vaga(m, cargo)
		var p: Dictionary = vaga.lista[0]
		p.semanas = 104
		p.pretensao = 110
		propor(m, vaga, p)
