extends RefCounted
## Agenda de trabalho da pessoa, independente do caixa e da carteira do estúdio.
## A temporada de convites deriva da semente inicial, sem consumir os sorteios do mundo.

const CASAS := ["Ribalta do Sul", "Janela de Agosto", "Oficina Lenço Azul", "Estúdio Três Pátios", "Orla do Norte", "Mostra de Bolso"]
const HISTORIAS := [
	["drama", "A promessa", "Uma antiga sociedade precisa decidir quem fica com o teatro depois da última sessão.", "Dani", "Defender a venda do teatro e esconder o receio de ficar sem trabalho."],
	["suspense", "O telegrama", "Na noite de uma enchente, chega ao hotel uma mensagem assinada por alguém que nunca esteve lá.", "Cris", "Desconfiar de cada hóspede sem revelar o conteúdo da mensagem."],
	["comedia", "A festa", "Duas famílias alugaram o mesmo salão. A orquestra decide manter os dois casamentos.", "Tom", "Convencer os noivos de que o encontro foi combinado."],
	["romance", "O reencontro", "Uma dupla de dança se reencontra para uma última apresentação na cidade onde cresceu.", "Ari", "Ensaiar com um antigo amor sem deixar transparecer a saudade."],
	["aventura", "A travessia", "Um grupo de canoeiros tenta levar um piano pelo rio para a inauguração da escola.", "Vic", "Orientar a travessia depois de perder o mapa."],
	["policial", "O retrato", "A restauração de um quadro revela uma assinatura que muda o rumo de uma investigação.", "Alex", "Depor sobre a procedência da obra e preservar o nome da família."],
	["musical", "A canção", "Uma companhia pega o trem errado e monta um espetáculo na estação enquanto espera a volta.", "Sol", "Reunir os passageiros para o número final."],
	["fantasia", "O relógio", "Um bairro inteiro acorda no dia anterior. Só a equipe do observatório percebe a mudança.", "Sam", "Tentar reproduzir os eventos da véspera sem despertar suspeitas."]]
const LOCAIS := ["da Ilha Clara", "de Santa Aurora", "da Rua do Carmo", "do Vale do Cedro", "da Vila do Sol", "da Ponte Velha", "da Colina Azul", "do Porto Seco", "da Alameda", "da Costa Branca", "da Serra Alta", "do Lago do Meio"]
const ENCARGOS := ["Conciliar os horários de duas equipes e entregar os exteriores antes da chuva.", "Reorganizar a ordem das cenas para reduzir as trocas de cenário.", "Escolher onde concentrar a equipe e defender o corte de uma semana de locação."]
const FASES := {"oferta": "Proposta", "assinado": "Na agenda", "trabalho": "Em produção", "montagem": "Aguardando estreia",
	"estreou": "Lançado", "recusado": "Recusado por você", "expirado": "Prazo encerrado", "encerrado": "Sem acordo", "rescindido": "Rescindido"}
const PERCENTUAIS := [100, 115, 130, 150]
const ADIAMENTOS := [0, 2, 4, 8]


static func preparar(m: Mundo) -> void:
	if not m.fundador or m.fundador.has("agencia"): return
	m.fundador.agencia = {"ativos": [], "historico": [], "obras": {}, "rede": {}, "proxima": m.semana, "ciclo": 0,
		"ganhos": 0.0, "experiencia": 0, "preferencia": "ambos", "recusas": 0, "vencidos": 0}
	_rodada(m, false)


static func _rodada(m: Mundo, publicar := true) -> void:
	var d := m.fundador
	var a: Dictionary = d.agencia
	a.ciclo += 1
	a.proxima = m.semana + (9 if d.reputacao >= 60 or d.contato == "Agentes" else 12)
	if a.preferencia == "pausa": return
	var h := absi(hash("%s|carreira" % m.rng.seed))
	for i in 2:
		var atuar := i == 0
		if a.preferencia == ("producao" if atuar else "atuacao"): continue
		var n: int = (a.ciclo - 1) * 2 + i
		var chave := "ext_%d" % n
		var r := absi(hash("%d/%s" % [h, chave]))
		var estudio: String = CASAS[(h + n) % CASAS.size()]
		if estudio == m.estudio.nome: estudio += " Internacional"
		var rival := ""
		if d.empresas and n % 4 == 1:
			var antiga: Dictionary = d.empresas[0]
			if antiga.get("rival", "") and antiga.nome != m.estudio.nome:
				estudio = antiga.nome
				rival = antiga.rival
		var indice := (h + n * 5 + n / HISTORIAS.size()) % HISTORIAS.size()
		var historia: Array = HISTORIAS[indice]
		var lote := n / (HISTORIAS.size() * LOCAIS.size())
		var titulo: String = historia[1] + " " + LOCAIS[(h / 19 + n / HISTORIAS.size() + indice) % LOCAIS.size()]
		if lote > 0: titulo += " · " + str(lote + 1)
		var parceiro: String = rival if rival else estudio
		var vinculo: int = a.rede.get(parceiro, 0)
		var prestigio: float = d.reputacao * 0.48 + m.fama(Fundador.ID) * 0.52 + vinculo
		var protagonista := prestigio >= 45 or (r % 100) < 18 + prestigio
		var peso := 1.0 if protagonista else 0.52
		var base: float = Elenco.preco(m, Fundador.ID) * peso if atuar else (0.018 + a.experiencia * 0.00045 + d.reputacao * 0.00045) * Diretoria.escala(m)
		var inicio := m.semana + 4 + r % 2
		var duracao := (6 if protagonista else 3) if atuar else 7 + r % 3
		var valor: float = base * (0.92 + (r / 13 % 15) / 100.0 + vinculo * 0.012)
		var limite := 103 + r / 91 % 24 + 3 * Fundador.nivel(m, "negociacao") + int(prestigio / 5)
		var x := {"id": chave, "titulo": titulo, "estudio": estudio, "rival": rival, "parceiro": parceiro, "pais": m.mercado_vivo.get("casas", {}).get(rival, {}).get("pais", m.estudio.pais), "genero": historia[0],
			"historia": historia[2], "atuar": atuar, "papel": historia[3] if atuar else "", "peso": peso,
			"tipo": ("Protagonista" if protagonista else "Coadjuvante") if atuar else "Produção executiva",
			"tarefa": historia[4] if atuar else ENCARGOS[r / 17 % ENCARGOS.size()], "estado": "oferta", "s": m.semana,
			"prazo": m.semana + 3, "inicio": inicio, "de": inicio, "duracao": duracao, "ate": inicio + duracao - 1,
			"base": valor, "valor": valor, "limite": limite, "pct": 100, "bonus": false, "pago": 0.0, "tentativas": 0,
			"metodo": 0, "retorno": "", "chave": r, "eventos": [], "confianca": vinculo}
		a.ativos.append(x)
		if publicar: m.noticia("elenco", "%s oferece %s em %s. Responda em Minha carreira até %s." % [estudio, x.tipo.to_lower(), titulo, m.data_curta(x.prazo)], "", Fundador.ID)


static func buscar(m: Mundo, chave: String) -> Dictionary:
	var a: Dictionary = m.fundador.get("agencia", {})
	for lista in [a.get("ativos", []), a.get("historico", [])]:
		for x in lista:
			if x.id == chave: return x
	return {}


static func conflito(m: Mundo, x: Dictionary, adiar := -1) -> String:
	var de: int = x.de if adiar < 0 else x.inicio + adiar
	var fim: int = de + x.duracao - 1
	for c in m.vivo(Fundador.ID).get("agenda", []):
		if c.filme == x.id or c.ate < de or c.de > fim: continue
		return "%s ocupa sua agenda de %s a %s." % [c.txt, m.data_curta(c.de), m.data_curta(c.ate)]
	return ""


static func _evento(m: Mundo, x: Dictionary, texto: String, valor := 0.0) -> void:
	x.eventos.push_front({"s": m.semana, "txt": texto})
	Fundador.registrar(m, "%s · %s · %s" % [x.estudio, x.titulo, texto], valor, 0, false)


static func _arquivar(m: Mundo, x: Dictionary, estado: String, motivo: String) -> void:
	var a: Dictionary = m.fundador.agencia
	x.estado = estado
	x.fechado = m.semana
	x.retorno = motivo
	a.ativos.erase(x)
	# Um contrato pago mantém o histórico completo. Convites vencidos não acumulam séculos de dados.
	if estado == "expirado":
		a.vencidos += 1
	else:
		_evento(m, x, motivo)
	a.historico.push_front(x)
	if a.historico.size() > 80:
		for i in range(a.historico.size() - 1, -1, -1):
			if a.historico[i].estado == "expirado":
				a.historico.remove_at(i)
				break


## Uma contraproposta fixa data, cachê e prêmio até o fim do prazo. A assinatura continua separada.
static func negociar(m: Mundo, chave: String, pct: int, adiar: int, bonus: bool) -> String:
	var x := buscar(m, chave)
	if not x or x.estado != "oferta" or m.semana > x.prazo: return "Esta negociação já terminou."
	if pct not in PERCENTUAIS or adiar not in ADIAMENTOS: return "Condições inválidas."
	if x.tentativas >= 2: return "A proposta é definitiva."
	x.tentativas += 1
	var pedido := "%d%%, %s, %s" % [pct, m.data_curta(x.inicio + adiar), "com bônus" if bonus else "sem bônus"]
	var teto: int = maxi(90, x.limite - adiar * 2 - (8 if bonus else 0))
	if pct > teto and x.tentativas == 2:
		_arquivar(m, x, "encerrado", "O estúdio encerrou a negociação após a segunda proposta acima do orçamento · " + pedido)
		return ""
	x.de = x.inicio + adiar
	x.ate = x.de + x.duracao - 1
	x.pct = mini(pct, teto)
	x.valor = x.base * x.pct / 100.0
	x.bonus = bonus
	x.retorno = "Proposta aceita. Falta assinar." if pct <= teto else "O estúdio oferece %d%% do cachê inicial. Se insistir acima do limite, perde a vaga." % teto
	_evento(m, x, "Pedido de %s. %s" % [pedido, x.retorno])
	return ""


static func responder(m: Mundo, chave: String, aceitar: bool) -> String:
	var x := buscar(m, chave)
	if not x or x.estado != "oferta" or m.semana > x.prazo: return "Esta proposta já terminou."
	if not aceitar:
		m.fundador.agencia.recusas += 1
		_arquivar(m, x, "recusado", "Você recusou o convite. A agenda ficou livre.")
		return ""
	var impedimento := conflito(m, x)
	if impedimento: return impedimento
	m.compromisso(Fundador.ID, x.de, x.ate, x.titulo, x.id)
	x.estado = "assinado"
	x.retorno = ""
	x.assinatura = m.semana
	_evento(m, x, "Assinatura · %s de %s a %s" % [m.dinheiro(x.valor), m.data_curta(x.de), m.data_curta(x.ate)])
	return ""


static func metodo(m: Mundo, chave: String, escolha: int) -> String:
	var x := buscar(m, chave)
	if not x or x.estado not in ["assinado", "trabalho"] or escolha not in [0, 1, 2]: return "A equipe já encerrou o trabalho."
	x.metodo = escolha
	return ""


static func desistir(m: Mundo, chave: String) -> String:
	var x := buscar(m, chave)
	if not x or x.estado not in ["assinado", "trabalho"]: return "O contrato já terminou."
	var d := m.fundador
	d.reputacao = maxf(0, d.reputacao - 4)
	d.agencia.rede[x.parceiro] = maxi(-10, d.agencia.rede.get(x.parceiro, 0) - 3)
	var e := m.mexe(Fundador.ID)
	e.agenda = e.agenda.filter(func(c): return c.filme != chave)
	_arquivar(m, x, "rescindido", "Você deixou a equipe sem receber. A ruptura custou até 4 pontos de reputação e 3 de confiança.")
	return ""


static func _pagar(m: Mundo, x: Dictionary, v: float, texto: String) -> void:
	var d := m.fundador
	x.pago += v
	d.patrimonio += v
	d.caches = d.get("caches", 0.0) + v
	d.agencia.ganhos += v
	_evento(m, x, "%s · %s" % [texto, m.dinheiro(v)], v)


static func _estrear(m: Mundo, x: Dictionary) -> void:
	var d := m.fundador
	var a: Dictionary = d.agencia
	var tecnica: float = Elenco.atrib(m, Fundador.ID, "atuacao") if x.atuar else 40.0 + a.experiencia * 0.28 + 4.0 * Fundador.nivel(m, "lideranca") + 2.0 * Fundador.nivel(m, "financas")
	var risco: float = [0.0, -3.0, 12.0 if x.chave / 101 % 5 >= 2 else -16.0][x.metodo]
	var nota := clampi(roundi(tecnica * 0.46 + 30 + x.chave / 67 % 31 - 15 + risco), 15, 99)
	var premio: float = x.valor * 0.25 if x.bonus and nota >= 70 else 0.0
	if premio > 0: _pagar(m, x, premio, "Bônus da estreia")
	var ganho := 0
	if x.atuar:
		ganho = Fundador.aprender(m, x.peso, nota)
	else:
		ganho = mini(100 - int(a.experiencia), 3 + int(nota >= 65) * 2)
		a.experiencia += ganho
	var antes: float = d.reputacao
	var fama := m.fama(Fundador.ID)
	var delta := 1 + int(nota >= 65) + int(x.metodo == 1) * 2 - int(nota < 45) * 3
	a.rede[x.parceiro] = clampi(int(a.rede.get(x.parceiro, 0)) + delta, -10, 10)
	x.depois = a.rede[x.parceiro]
	# Antigas produtoras também se lembram do contrato na ficha de mercado.
	var casa: Dictionary = m.mercado_vivo.get("casas", {}).get(x.rival, {})
	if casa:
		casa.relacoes[Fundador.ID] = clampi(int(casa.relacoes.get(Fundador.ID, 0)) + delta, -8, 8)
		Rivais._registrar(m, casa, x, "Contrato com %s · %s · nota %d" % [d.nome, x.tipo, nota])
	d.reputacao = clampf(antes + delta + (nota - 55.0) / 10.0, 0, 100)
	m.soma_fama(Fundador.ID, (nota - 44.0) / 13.0 * (x.peso if x.atuar else 0.35))
	x.critica = nota
	x.ganho = ganho
	x.reputacao = d.reputacao - antes
	x.fama = m.fama(Fundador.ID) - fama
	x.premio = premio
	x.funcoes = ["Atuação · " + x.papel] if x.atuar else ["Produção"]
	x.estreia = m.semana
	var o := obra(m, x)
	a.obras[x.id] = o
	d.filmografia.push_front({"s": m.semana, "id": x.id, "titulo": x.titulo, "estudio": x.estudio, "funcoes": x.funcoes,
		"tipo": x.tipo, "externa": true, "ganho": ganho, "cache": x.pago, "critica": nota})
	m.mexe(Fundador.ID).filmes.append(x.id)
	var frase := "A crítica elogiou o filme." if nota >= 70 else ("O filme dividiu a crítica." if nota >= 50 else "O lançamento decepcionou.")
	if x.metodo == 1: frase += " A equipe recomendou você para novos trabalhos."
	elif x.metodo == 2: frase += " A aposta ousada funcionou." if risco > 0 else " A aposta ousada não convenceu."
	if x.bonus and premio == 0: frase += " A nota não atingiu o mínimo para o bônus."
	_arquivar(m, x, "estreou", "%s Nota %d. Você recebeu %s pelo contrato." % [frase, nota, m.dinheiro(x.pago)])
	m.noticia("elenco", "%s lançou %s. %s" % [x.estudio, x.titulo, x.retorno], "", Fundador.ID)


## Os cartazes de proposta usam a mesma identidade do catálogo. Só os títulos lançados entram na filmografia.
static func obra(m: Mundo, x: Dictionary) -> Dictionary:
	var s: int = x.get("estreia", x.ate + 3)
	return {"id": x.id, "real": false, "meu": false, "externa": true, "titulo": x.titulo, "ano": m.ano0 + s / 52,
		"semana": s % 52, "semana_abs": s, "genero": x.genero, "genero2": "", "elenco": [Fundador.ID] if x.atuar else [],
		"diretor": "", "produtor": "" if x.atuar else Fundador.ID, "critica": x.get("critica", 0.0), "bil": 0.0, "est": false,
		"pais": x.pais, "estudio": x.estudio, "n": 20, "lingua": Banco.paises[x.pais].lingua, "dur": 87 + x.chave % 41}


## Cada contrato já assinado mantém a sua prioridade. O projeto que sofreu o atraso
## avança de uma vez até uma janela inteira, sem empurrar a reserva seguinte.
static func _remarcar(m: Mundo, x: Dictionary) -> void:
	var de := maxi(m.semana, x.de)
	var agenda: Array = m.vivo(Fundador.ID).get("agenda", []).duplicate()
	agenda.sort_custom(func(a, b): return a.de < b.de)
	for c in agenda:
		if c.filme == x.id or c.ate < de: continue
		if c.de >= de + x.duracao: break
		de = c.ate + 1
	x.de = de
	x.ate = de + x.duracao - 1
	m.compromisso(Fundador.ID, x.de, x.ate, x.titulo, x.id)
	_evento(m, x, "A equipe remarcou o trabalho para %s a %s após um atraso na agenda." % [m.data_curta(x.de), m.data_curta(x.ate)])


static func semana(m: Mundo) -> void:
	preparar(m)
	if not m.fundador: return
	var a: Dictionary = m.fundador.agencia
	for x in a.ativos.duplicate():
		match x.estado:
			"oferta":
				if m.semana > x.prazo: _arquivar(m, x, "expirado", "O prazo terminou sem resposta.")
			"assinado", "trabalho":
				if m.semana < x.de: continue
				if conflito(m, x):
					# Um filme próprio pode ter ganhado diárias após o aceite. O estúdio aguarda a agenda liberar.
					_remarcar(m, x)
					continue
				x.estado = "trabalho"
				if m.semana >= x.ate:
					x.estado = "montagem"
					_pagar(m, x, x.valor, "Entrega do trabalho")
			"montagem":
				if m.semana >= x.ate + 3: _estrear(m, x)
	if m.semana >= a.proxima: _rodada(m)
