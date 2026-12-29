class_name Fundador
extends RefCounted
## A pessoa atravessa empresas. Os lançamentos discriminam patrimônio pessoal, caixa e capital de terceiros.
## Todos os cálculos monetários usam milhões de dólares da época, inclusive no diário.

const Convites := preload("res://scripts/sim/convites.gd")
const Palcos := preload("res://scripts/sim/palcos.gd")
const ID := "fundador"
const PONTOS := 18
const COMPETENCIAS := {"leitura": "Leitura de roteiro", "criatividade": "Criatividade", "direcao": "Direção",
	"negociacao": "Negociação", "financas": "Finanças", "lideranca": "Liderança", "descoberta": "Descoberta de talentos", "marketing": "Marketing"}
const ORIGENS := {
	"cinefilo": ["Cineclube", "Programação de cinema", "Conheço o público e garimpo talentos. Preciso de ajuda com contratos.", "Mostras", [3, 3, 2, 1, 1, 2, 4, 2]],
	"interprete": ["Intérprete", "Atuação em teatro e cinema", "Tenho experiência de palco, voz treinada e público local. Posso produzir e atuar no mesmo filme.", "Agentes", [3, 5, 2, 1, 1, 4, 1, 1]],
	"roteirista": ["Roteiro", "Roteirista", "Escrevo com agilidade. Preciso de apoio na distribuição.", "Autores", [4, 5, 3, 1, 1, 2, 1, 1]],
	"montador": ["Ilha de edição", "Montagem", "Percebo falhas de ritmo. Tenho pouca prática com dinheiro.", "Montagem", [5, 3, 4, 1, 1, 1, 2, 1]],
	"agente": ["Agência", "Agenciamento de artistas", "Consigo reuniões e cachês melhores. Preciso aprender a dirigir.", "Agentes", [2, 1, 1, 5, 2, 2, 3, 2]],
	"empresario": ["Distribuidora", "Gestão de catálogo", "Conheço as contas e as salas. Preciso de alguém que leia os textos.", "Exibidores", [1, 1, 1, 3, 5, 2, 1, 4]]}
const CAPITAIS := {"proprio": "Dinheiro próprio", "credito": "Empréstimo", "socio": "Sócio investidor"}
const ESPACOS := {"sala": "Sala alugada", "independente": "Produtora independente", "medio": "Estúdio médio", "gigante": "Grande estúdio"}
const CONTATOS := ["Mostras", "Autores", "Montagem", "Agentes", "Exibidores"]
const PARCELAS := 104
## Jeito de ser: até dois. Cada um soma um ponto numa habilidade e tira de outra, em todas as contas do jogo.
const JEITOS := {"perfeccionista": ["Perfeccionista", "direcao", "financas", "Refaz a tomada até ficar certa. A conta sobe."],
	"carismatico": ["Do tapete vermelho", "marketing", "leitura", "Encanta a plateia. Lê o roteiro na véspera."],
	"mao_fechada": ["Mão fechada", "financas", "lideranca", "Nenhum centavo escapa. A equipe reclama do lanche."],
	"sonhador": ["De cabeça nas nuvens", "criatividade", "negociacao", "Tem a melhor ideia da sala e aceita a primeira oferta."],
	"garimpeiro": ["Olho clínico", "descoberta", "marketing", "Vê talento antes de todo mundo. Não sabe vender o achado."],
	"duro": ["Osso duro", "negociacao", "lideranca", "Ninguém ganha uma discussão sua. Nem quem trabalha com você."],
	"paizao": ["Coração da equipe", "lideranca", "negociacao", "Todo mundo quer voltar a trabalhar com você. Dizer não é difícil."],
	"estudioso": ["Rato de biblioteca", "leitura", "criatividade", "Conhece a estrutura de cor. Improvisar assusta."]}


static func sugestao(origem: String) -> Dictionary:
	var d := {}
	var v: Array = ORIGENS[origem][4]
	for i in v.size(): d[COMPETENCIAS.keys()[i]] = v[i]
	return d


static func pontos(d: Dictionary) -> int:
	var n := 0
	for k in COMPETENCIAS: n += clampi(int(d.get(k, 0)), 0, 5)
	return n


static func opcoes(iso := "US", ano := 2027) -> Dictionary:
	var cidade := Sedes.inicial(iso)
	var ficha := Fisico.nova(0.85)
	for k in Constituicao.MEDIDAS: ficha[k]=0.0
	ficha.merge({"cabelo": "medio" if ano >= 1960 else "coque", "pele": 0.39, "oculos": "redondo", "olhos": "mel", "sob_arco": 0.5,
		"nariz_larg": 0.25, "boca_larg": 0.25, "batom": 0.45, "brinco": 1, "semente": 678733}, true)
	var nome := "Marta Ribeiro" if iso in ["BR", "PT"] else "Martha Rivers"
	return {"civil": nome, "artistico": nome, "pronomes": "ela/dela", "idade": 31, "nacionalidade": iso,
		"residencia": iso, "moradia": cidade, "linguas": Sedes.idiomas(cidade) if cidade else ["pt"], "formacao": "Autodidata",
		"origem": "cinefilo", "profissao": ORIGENS.cinefilo[1], "historia": "", "ambicao": "Dirigir meu primeiro longa",
		"ficha": ficha, "roupa": "esporte_fino" if ano >= 2001 else ("blazer" if ano >= 1950 else "colete"), "experiencia": sugestao("cinefilo"), "jeito": [], "contato": "Mostras",
		"mentor": "Rosa Vidal" if iso in ["BR", "PT"] else "Rose Whitman", "historia_alternativa": true, "cidade": cidade, "sala": true, "capital": "proprio",
		"lema": "Histórias de perto", "editorial": "Revelar talentos locais", "simbolo": 0, "cores": Logotipo.modelo("Era de ouro").cores, "vinheta": 0, "logo": Logotipo.modelo("Era de ouro").logo}


static func nivel(m: Mundo, k: String) -> int:
	return com_jeito(m.fundador, k)


## Pontos da habilidade com o efeito do jeito de ser.
static func com_jeito(d: Dictionary, k: String) -> int:
	var n := int(d.get("experiencia", {}).get(k, 0))
	for j in d.get("jeito", []):
		if JEITOS.has(j): n += int(JEITOS[j][1] == k) - int(JEITOS[j][2] == k)
	return maxi(0, n)


## Troca o visual no meio da carreira. Não custa nada e vale a partir do próximo retrato.
static func mudar_visual(m: Mundo, novo: Dictionary) -> void:
	var d := m.fundador
	d.ficha = novo.ficha.duplicate(true)
	d.roupa = novo.roupa
	var p: Dictionary = m.novatos[ID]
	p.merge({"ficha_propria": d.ficha.duplicate(true), "roupa": d.roupa, "altura": int(d.ficha.altura), "peso": int(d.ficha.peso)}, true)
	m.mexe(ID).erase("traje_pessoal")


static func capital_inicial(porte: String, ano: int, iso: String, sala: bool) -> float:
	var base := 0.18 if sala else float(Banco.mercado.inicios[porte].caixa)
	return base * Banco.indice(ano) * (0.04 + 0.96 * Banco.custo_pais(iso))


## Prévia sem criar uma partida ou consumir sorteios.
static func plano(porte: String, ano: int, iso: String, op: Dictionary) -> Dictionary:
	var sala: bool = op.get("sala", false) and porte == "independente"
	var total := capital_inicial(porte, ano, iso, sala)
	var credito := total * 0.4 if op.capital == "credito" else 0.0
	var socio := total * 0.35 if op.capital == "socio" else 0.0
	var investimento := total - credito - socio
	var patrimonio := total * 1.10
	var aluguel := Sedes.aluguel(Sedes.inicial(iso, op.cidade), ano)
	var estrutura := 0.0
	if not sala:
		var niveis := int(Banco.mercado.inicios[porte].deps)
		estrutura = (0.014 + 0.0085 * pow(niveis, 1.75) * Banco.mercado.departamentos.size()) * Banco.indice(ano) * (0.08 + 0.92 * Banco.custo_pais(iso))
	# Seis contratações iniciais. A estimativa usa a nota média de uma seleção aberta.
	var folha := 0.0
	if porte == "gigante":
		for cargo in ["executivo", "desenvolvimento", "distribuicao", "financas", "juridico", "arte"]:
			folha += (0.0014 + 0.0028 * pow(58.0 / 85.0, 2)) * Diretoria.CARGOS[cargo][2] * Banco.indice(ano) * (0.04 + 0.96 * Banco.custo_pais(iso)) * 1.10
	var primeira := aluguel + estrutura + folha + credito * (1.0 / PARCELAS + 0.09 / 52.0)
	return {"total": total, "folha": folha, "aluguel": aluguel, "aporte": investimento, "patrimonio": patrimonio, "saldo": patrimonio - investimento,
		"credito": credito, "socio": socio, "parcela": credito / PARCELAS, "votos": 65 if socio else 100, "base": primeira}


## Dar entrada no escritório só acontece por escolha explícita. O caminho legado e o robô não ganham despesas extras.
static func comecar(m: Mundo, op: Dictionary, migrar := false) -> void:
	if op.is_empty() or not m.fundador.is_empty(): return
	var e := m.estudio
	var d := opcoes(e.pais, m.ano())
	d.sala = false
	d.merge(op.duplicate(true), true)
	d.id = ID
	d.idade = clampi(int(d.idade), 18, 90)
	d.nasc = m.ano() - d.idade
	d.civil = d.civil.strip_edges()
	if not d.civil: d.civil = "Alex Silva"
	d.nome = d.artistico.strip_edges() if d.artistico.strip_edges() else d.civil
	if not ORIGENS.has(d.origem): d.origem = "cinefilo"
	if pontos(d.experiencia) > PONTOS: d.experiencia = sugestao(d.origem)
	d.jeito = d.get("jeito", []).filter(func(j): return JEITOS.has(j)).slice(0, 2)
	for k in COMPETENCIAS: d.experiencia[k] = clampi(int(d.experiencia.get(k, 0)), 0, 5)
	if not d.linguas: d.linguas = [Banco.paises[e.pais].lingua]
	d.cidade = Sedes.inicial(e.pais, d.cidade)
	d.sala = d.sala and e.porte == "independente" and not migrar
	if migrar: d.capital = "proprio"
	if not CAPITAIS.has(d.capital): d.capital = "proprio"
	var a := plano(e.porte, m.ano(), e.pais, d)
	d.merge({"participacao": a.votos, "votos": a.votos, "salario": 0.0, "dividendos": 0.0, "caches": 0.0, "pagos": 0.0, "sacado": 0.0,
		"patrimonio": a.patrimonio if not migrar else 0.0, "gestao": "direta", "empresas": [], "diario": [], "filmografia": [],
		"amizades": {}, "rivais": {}, "mentores": [d.mentor] if d.mentor.strip_edges() else [], "sucessor": "", "formacao_ate": -1,
		"desde": m.semana, "ultima": m.semana, "reputacao": 12.0, "reconhecidos": {}, "migrado": migrar}, true)
	if d.contato == "Mostras": d.reputacao += 5.0
	m.fundador = d
	e.merge({"cidade": d.cidade, "sala": d.sala, "filiais": [], "parceiros": [], "editorial": d.editorial, "marca": marca(d, e.nome, e.pais),
		"alugado": not migrar, "parcela": a.parcela, "parcelas": PARCELAS if a.credito > 0 else 0, "principal": a.credito, "capital": d.capital}, true)
	if not migrar:
		e.caixa = a.total
		e.divida = a.credito
		d.patrimonio -= a.aporte
		if d.sala:
			e.prestigio = 5.0
			e.seguidores = 75
		if m.historico: m.historico[0].caixa = e.caixa
		registrar(m, "Capital próprio de abertura", -a.aporte, a.aporte)
		if a.credito > 0: registrar(m, "Crédito de abertura", 0, a.credito)
		if a.socio > 0: registrar(m, "Entrada de sócio com 35% dos votos", 0, a.socio)
	else:
		registrar(m, "Registro da carreira sem nova cobrança")
	Palcos.preparar(m)
	m.novatos[ID] = pessoa(d)
	m.mexe(ID).entrou_com = m.fama(ID)
	preparar(m)


static func preparar(m: Mundo) -> void:
	Convites.preparar(m)


static func pendentes(m: Mundo) -> int:
	var n := 0
	for x in m.fundador.get("agencia", {}).get("ativos", []):
		if x.estado == "oferta": n += 1
	return n


static func obra_externa(m: Mundo, id: String) -> Dictionary:
	return m.fundador.get("agencia", {}).get("obras", {}).get(id, {})


static func marca(d: Dictionary, nome: String, iso: String) -> Dictionary:
	return {"nome": nome, "pais": iso, "lema": d.lema, "simbolo": d.simbolo, "vinheta": d.vinheta, "cores": d.cores.duplicate(), "logo": d.get("logo", {}).duplicate(true)}


## Marca nova no meio da vida da casa. Filme já feito guarda a marca que tinha.
static func trocar_marca(m: Mundo, d: Dictionary) -> void:
	var e := m.estudio
	var nova: Dictionary = e.get("marca", {"nome": e.nome, "pais": e.pais}).duplicate(true)
	nova.merge({"cores": d.cores.duplicate(), "logo": d.logo.duplicate(true), "lema": d.lema, "simbolo": nova.get("simbolo", 0), "vinheta": nova.get("vinheta", 0)}, true)
	if hash(nova) == hash(e.get("marca", {})): return
	e.marca = nova
	if m.fundador: m.fundador.merge({"cores": d.cores.duplicate(), "logo": d.logo.duplicate(true), "lema": d.lema}, true)
	m.noticia("estudio", "%s apresenta a marca nova, que estreia na abertura do próximo filme." % e.nome)


## A ficha não gasta sorteios. O gênero neutro separa a criação pessoal dos romances aleatórios do clube.
static func pessoa(d: Dictionary) -> Dictionary:
	var x := {}
	for k in COMPETENCIAS: x[k] = com_jeito(d, k)
	var atributos := {"atuacao": 40 + 6 * x.criatividade + 3 * x.direcao, "carisma": 45 + 8 * x.lideranca,
		"versatilidade": 44 + x.criatividade * 8, "humor": 40 + x.criatividade * 7, "fisico": 57, "voz": 42 + 7 * x.lideranca,
		"visao": 38 + x.direcao * 7 + x.criatividade * 4, "elenco": 40 + x.direcao * 6 + x.descoberta * 5,
		"ritmo": 38 + x.leitura * 6 + x.direcao * 4 + (8 if d.origem == "montador" else 0),
		"tecnica": 40 + 9 * x.direcao, "publico": 42 + 8 * x.marketing}
	var talento: int = 39 + 5 * x.leitura + 6 * x.criatividade
	var interprete: bool = d.origem == "interprete"
	if interprete:
		atributos.atuacao += 10
		atributos.voz += 10
		atributos.carisma += 6
	var gen := {}
	for g in Banco.GEN: gen[g] = 45 + 4 * x.criatividade + 4 * x.direcao
	var ficha: Dictionary = d.ficha.duplicate(true)
	return {"id": ID, "i": -1, "nome": d.nome, "sexo": "X", "bits": 7, "nasc": d.nasc, "dia": 0, "morte": 0,
		"pais": d.nacionalidade, "local": "", "iso_nasc": d.nacionalidade, "ficticio": true, "ficha_propria": ficha,
		"roupa": d.roupa, "altura": int(ficha.altura), "altura_est": false, "peso": int(ficha.peso), "peso_est": false,
		"linguas": d.linguas.duplicate(), "talento": talento, "atrib": atributos, "generos": gen, "fortes": [], "premios": [],
		"oficios": [], "desc": "Atuação e produção" if interprete else "Fundação e produção", "fama": 16.0 if interprete else 4.0, "bio": "%s · %s\n%s\n%s" % [d.profissao, d.formacao, d.historia, d.ambicao]}


static func registrar(m: Mundo, texto: String, pessoal := 0.0, empresa := 0.0, publicar := true) -> void:
	var d := m.fundador
	d.diario.push_front({"s": m.semana, "txt": texto, "quem": ID, "estudio": m.estudio.nome, "origem": "fundador",
		"pessoal": pessoal, "empresa": empresa, "saldo": d.patrimonio})
	if publicar: m.noticia("estudio", "%s · %s" % [m.estudio.nome, texto], "", ID)


## O Mundo já desconta este valor de uma vez ao pagar custo_fixo().
static func fixo(m: Mundo) -> float:
	if not m.fundador: return 0.0
	var e := m.estudio
	var v := float(m.fundador.salario) + Palcos.aluguel(m)
	if e.alugado: v += Sedes.aluguel(e.cidade, m.ano_f())
	for id in e.filiais: v += Sedes.aluguel(id, m.ano_f())
	if m.fundador.gestao != "direta": v += 0.0025 * m.indice()
	return v


static func parcela(m: Mundo) -> float:
	var e := m.estudio
	if not e.get("parcelas", 0): return 0.0
	return minf(e.divida, minf(e.principal, e.parcela))


static func autonomia(m: Mundo) -> int:
	var saldo := float(m.estudio.caixa) - m.comprometido()
	var fixo_ := m.custo_fixo() + m.juros()
	var prazo := int(m.estudio.get("parcelas", 0))
	var pagando := mini(prazo, maxi(0, floori(saldo / maxf(0.00000001, fixo_ + parcela(m)))))
	if pagando < prazo: return pagando
	return pagando + maxi(0, floori((saldo - pagando * (fixo_ + parcela(m))) / maxf(0.00000001, fixo_)))


static func semana(m: Mundo) -> void:
	var d := m.fundador
	if not d or d.ultima >= m.semana: return
	d.ultima = m.semana
	Convites.semana(m)
	Palcos.semana(m)
	var e := m.estudio
	if d.salario > 0:
		d.patrimonio += d.salario
		d.pagos += d.salario
		registrar(m, "Pró-labore", d.salario, -d.salario, false)
	var v := parcela(m)
	if v > 0:
		e.caixa -= v
		e.divida = maxf(0, e.divida - v)
		e.principal = maxf(0, e.principal - v)
		e.parcelas -= 1
		registrar(m, "Amortização do crédito inicial", 0, -v, false)
		if e.principal < 0.00000001 or e.divida < 0.00000001 or e.parcelas == 0:
			e.parcelas = 0
			registrar(m, "Crédito de abertura quitado")
	if d.formacao_ate == m.semana: registrar(m, "%s já pode assumir a gestão" % d.sucessor)
	for f in m.filmes.values():
		# Producao.avancar já descontou os cachês do orçamento durante a filmagem.
		# A pessoa recebe ao entrar na montagem. A liquidação não debita a empresa de novo.
		if f.fase == "pos" and f.get("cache_em_aberto", 0.0) > 0:
			var cache: float = f.cache_em_aberto
			f.cache_em_aberto = 0.0
			f.cache_recebido = cache
			d.patrimonio += cache
			d.caches = d.get("caches", 0.0) + cache
			registrar(m, "Cachê de atuação · " + f.titulo, cache, 0, false)
		if f.lancado >= d.desde and not d.reconhecidos.has(f.id): estreia(m, f)


## Tanto a venda direta como a estreia nas salas registram uma única obra por filme.
static func estreia(m: Mundo, f: Dictionary) -> void:
	var d := m.fundador
	if not d or f.lancado < d.desde or d.reconhecidos.has(f.id): return
	d.reconhecidos[f.id] = true
	var lista := funcoes(f)
	if not lista: return
	var obra := {"s": f.lancado, "id": f.id, "titulo": f.titulo, "estudio": f.get("marca", m.estudio.marca).nome, "funcoes": lista}
	var k := papel(f)
	if k:
		var p := Producao.contrato(f, k)
		obra.ganho = aprender(m, p.peso, f.critica)
		obra.cache = f.get("cache_recebido", 0.0)
		obra.personagem = p.nome
		obra.tipo = Roteiro.TIPOS_PAPEL[p.tipo]
		registrar(m, "Estreia · %s · %s" % [f.titulo, " / ".join(lista)], 0, 0, false)
	d.filmografia.push_front(obra)
	d.reputacao = clampf(d.reputacao + (float(f.critica) - 45.0) * 0.15 + lista.size(), 0, 100)
	for id in Producao.gente(f):
		if id == ID or not m.novatos.has(id): continue
		var amistoso: bool = f.critica >= 55
		var rede: Dictionary = d.amizades if amistoso else d.rivais
		rede[id] = rede.get(id, 0) + 1
		(d.rivais if amistoso else d.amizades).erase(id)


## O elenco, os testes de câmera e a nota das cenas consultam os mesmos atributos.
static func aprender(m: Mundo, peso: float, critica: float) -> int:
	if not m.fundador: return 0
	var a: Dictionary = m.pessoa(ID).atrib
	var ganho := mini(99 - int(a.atuacao), 1 + int(peso >= 0.8) + int(critica >= 75))
	if ganho <= 0: return 0
	a.atuacao += ganho
	return ganho


static func produz(m: Mundo, f: Dictionary) -> bool:
	if not m.fundador: return false
	return f.get("produtor", ID if f.fase == "desenvolvimento" and m.fundador.gestao == "direta" else "") == ID


static func papel(f: Dictionary) -> String:
	for i in f.papeis.size():
		if f.papeis[i].ator == ID: return "p%d" % i
	return ""


static func cache_atuacao(m: Mundo, f: Dictionary, cargo: String) -> float:
	return Elenco.preco(m, ID) * Elenco.peso_cargo(f, cargo)


## A pessoa pode abrir mão de seu cachê antes do sinal verde, inclusive ao deixar um papel.
static func _sair(f: Dictionary, cargo: String) -> void:
	var c := Producao.contrato(f, cargo)
	c.merge({"cache": 0.0, "pct": 0.0, "bonus": 0.0}, true)
	if cargo == "direcao": c.id = ""
	else: c.merge({"ator": "", "nome_cartaz": false}, true)


## Uma escolha para as duas funções. Só troca contrato de terceiro com autorização do jogador.
static func produzir_e_atuar(m: Mundo, f: Dictionary, cargo: String, percentual := 0, substituir := false) -> String:
	if not m.fundador or f.fase != "desenvolvimento": return "Escolha seu papel antes do sinal verde."
	if not cargo.begins_with("p") or cargo not in Producao.cargos(f): return "Escolha um papel do roteiro."
	if percentual not in [0, 50, 100]: return "Escolha um valor de cachê."
	if m.fundador.gestao != "direta": return "Retome a gestão para produzir. Você ainda pode atuar em Meus filmes."
	if f.equipe.direcao.id == ID: return "Para atuar e dirigir, delegue a produção. Para produzir e atuar, saia da direção."
	var recusa := Censura.aceita(m, f, ID, cargo)
	if recusa: return recusa
	var atual := Producao.quem(f, cargo)
	if atual and atual != ID and not substituir: return "Confirme a rescisão do contrato anterior."
	var antes := papel(f)
	var valor := cache_atuacao(m, f, cargo) * percentual / 100.0
	if atual == ID and f.get("produtor", "") == ID and is_equal_approx(Producao.contrato(f, cargo).cache, valor): return ""
	if antes and antes != cargo: _sair(f, antes)
	if atual and atual != ID: m.dispensar(f, cargo)
	if atual != ID:
		m.contratar(f, ID, cargo, {"cache": valor})
	else:
		Producao.contrato(f, cargo).cache = valor
	f.produtor = ID
	f.cache_percentual = percentual
	registrar(m, "Produção e atuação · %s · %s · cachê previsto de %s" % [f.titulo, Producao.nome_cargo(f, cargo), m.dinheiro(valor)])
	return ""


static func funcoes(f: Dictionary) -> Array:
	var l := []
	if f.get("produtor", "") == ID: l.append("Produção")
	if f.autor == ID: l.append("Roteiro")
	if f.equipe.direcao.id == ID: l.append("Direção")
	for p in f.papeis:
		if p.ator == ID: l.append("Atuação · " + p.nome)
	return l


static func veto(m: Mundo, f: Dictionary) -> String:
	var d := m.fundador
	if not d: return ""
	var espaco := Palcos.planejar(m, f)
	if espaco.veto: return espaco.veto
	if d.votos < 100:
		var teto := maxf(0, m.estudio.caixa - m.comprometido()) * (0.80 if d.votos > 50 else 0.55)
		if (Producao.custo_total(f) + espaco.custo) * (1.0 - f.socio.parte) > teto + 0.000001:
			return "Conselho exige custo próprio até %s. Reduza o orçamento ou traga coprodução." % m.dinheiro(teto)
	if f.equipe.direcao.id == ID and papel(f) and produz(m, f):
		return "Para atuar e dirigir, delegue a produção na sua carreira."
	if produz(m, f) or ID in Producao.gente(f):
		var p := Producao.prazos(m, f)
		var ate: int = m.semana + p.pre + p.filmagem + p.pos
		for c in m.vivo(ID).get("agenda", []):
			if c.filme == f.id or c.de > ate or c.ate < m.semana: continue
			return "Agenda ocupada até %s. Delegue a produção ou aguarde." % m.data_curta(c.ate)
	return ""


static func agendar(m: Mundo, f: Dictionary) -> void:
	if not m.fundador: return
	Palcos.agendar(m, f)
	f.marca = m.estudio.marca.duplicate(true)
	if not f.has("produtor"): f.produtor = ID if m.fundador.gestao == "direta" else ""
	var k := papel(f)
	if k: f.cache_em_aberto = Producao.contrato(f, k).cache
	if ID in Producao.gente(f) or f.produtor == ID:
		m.compromisso(ID, m.semana, m.semana + int(f.prazo.pre + f.prazo.filmagem + f.prazo.pos), f.titulo, f.id)
	if funcoes(f):
		f.ano_equipe = m.ano()
		f.foto_equipe = [m.pessoa(ID)]
		for p in m.diretoria.get("equipe", []):
			if p.inicio <= m.semana and p.fim >= m.semana and p.obra in ["", f.id]: f.foto_equipe.append(p.perfil)
			if f.foto_equipe.size() == 5: break
		for id in Producao.gente(f):
			if f.foto_equipe.size() == 5: break
			if id != ID and m.novatos.has(id) and m.pessoa(id) not in f.foto_equipe: f.foto_equipe.append(m.pessoa(id))


## Informar uma quitação voluntária antes do lançamento feito por Mundo.quitar.
static func amortizar(m: Mundo, v: float) -> void:
	if not m.fundador or v <= 0: return
	var e := m.estudio
	e.principal = maxf(0, e.principal - v)
	if e.principal == 0: e.parcelas = 0
	elif e.parcelas: e.parcela = e.principal / e.parcelas
	registrar(m, "Quitação voluntária", 0, -v, false)


# ---------------------------------------------------------------- créditos e agenda

static func escrever(m: Mundo, f: Dictionary) -> void:
	if not m.fundador or f.autor != ID or f.get("autor_agendado", false): return
	var inicio := m.semana
	for c in m.vivo(ID).get("agenda", []):
		if c.filme != f.id: inicio = maxi(inicio, c.ate + 1)
	var bonus := 1 if nivel(m, "criatividade") >= 4 or m.fundador.contato == "Autores" else 0
	var duracao := maxi(1, f.reescrita_ate - m.semana - bonus)
	f.reescrita_ate = inicio + duracao
	f.autor_agendado = true
	m.compromisso(ID, inicio, f.reescrita_ate - 1, "Roteiro de " + f.titulo, f.id)


static func custo_delegar(m: Mundo, f: Dictionary) -> float:
	if f.get("delegacao_paga", false) or Diretoria.pessoa(m, "executivo") or Diretoria.pessoa(m, "producao"): return 0.0
	return 0.015 * Diretoria.escala(m)


static func assumir(m: Mundo, f: Dictionary, cargo: String) -> String:
	if not m.fundador or f.fase != "desenvolvimento": return "Só é possível assumir funções antes do sinal verde."
	var titulo := "Produção"
	if cargo == "producao":
		if f.get("produtor", ID if m.fundador.gestao == "direta" else "") == ID:
			var v := custo_delegar(m, f)
			if v > float(m.estudio.caixa) - m.comprometido(): return "O caixa livre não cobre a produção externa."
			if v > 0:
				m.pagar(v)
				f.gasto += v
				f.delegacao_paga = true
			f.produtor = ""
			registrar(m, "Produção delegada · " + f.titulo, 0, -v)
			return ""
		if m.fundador.gestao != "direta": return "A produção está com a nova gestão."
		f.produtor = ID
	elif cargo in Producao.cargos(f) and (cargo == "direcao" or cargo.begins_with("p")):
		var atual := Producao.quem(f, cargo)
		titulo = Producao.nome_cargo(f, cargo)
		if atual == ID:
			_sair(f, cargo)
			if cargo.begins_with("p"): f.erase("cache_percentual")
			registrar(m, "Saída de " + titulo + " · " + f.titulo)
			return ""
		if atual: return "Dispense o contrato anterior na ficha do filme antes de assumir."
		if cargo.begins_with("p") and f.papeis.any(func(p): return p.ator == ID): return "Você já interpreta um papel neste projeto."
		var recusa := Censura.aceita(m, f, ID, cargo)
		if recusa: return recusa
		m.contratar(f, ID, cargo, {"cache": 0.0, "pct": 0.0})
	else: return "Escolha direção, produção ou um papel do roteiro."
	registrar(m, "Assumi " + titulo + " · " + f.titulo)
	return ""


## A indicação vem do roteiro em mãos, sem revelar as notas ocultas.
static func apontamento(m: Mundo, f: Dictionary) -> String:
	if not m.fundador: return ""
	if m.fundador.origem == "montador" or m.fundador.contato == "Montagem" or nivel(m, "leitura") >= 4:
		var repetidas := []
		for i in range(1, f.cenas.size()):
			if f.cenas[i].get("tipo", "") == f.cenas[i - 1].get("tipo", ""): repetidas.append("%d–%d" % [i, i + 1])
		if repetidas: return "Ritmo · ações parecidas nas cenas %s. Experimente variar o ponto de vista." % ", ".join(repetidas)
		return "Ritmo · %s" % ("As ações mudam, mas a leitura aponta uma estrutura frágil." if f.leitura.estrutura < 55 else "As ações se alternam sem sequências repetidas.")
	return "Aperfeiçoe sua leitura ou traga alguém de montagem para avaliar o ritmo."


# ---------------------------------------------------------------- empresa e patrimônio

static func teto_salario(m: Mundo) -> float:
	return Diretoria.escala(m) * (0.004 if m.estudio.sala else 0.04)


static func salario(m: Mundo, valor: float) -> String:
	if valor < 0 or not is_finite(valor) or valor > teto_salario(m): return "Valor fora do teto de remuneração."
	if valor > 0 and (m.fundador.gestao != "direta" or m.fundador.votos <= 50): return "A gestão não é mais sua."
	if valor > 0 and valor > m.estudio.caixa - m.comprometido(): return "Sem caixa para este pró-labore."
	if valor == m.fundador.salario: return "A remuneração já tem esse valor."
	m.fundador.salario = valor
	registrar(m, "Pró-labore definido em %s por semana" % m.dinheiro(valor), 0, 0, false)
	return ""


static func reinvestir(m: Mundo, v: float) -> String:
	if v <= 0 or not is_finite(v) or v > m.fundador.patrimonio: return "Saldo pessoal insuficiente."
	if m.fundador.participacao <= 0: return "Compre uma participação para aportar capital."
	m.fundador.patrimonio -= v
	m.estudio.caixa += v
	registrar(m, "Reinvestimento sem emissão de ações", -v, v)
	return ""


static func distribuivel(m: Mundo) -> float:
	var e := m.estudio
	return maxf(0, minf(e.caixa - e.divida - m.comprometido(), e.faturou - e.gastou - m.fundador.sacado))


static func distribuir(m: Mundo, v: float) -> String:
	var d := m.fundador
	if d.votos <= 50: return "Sem maioria para propor a distribuição."
	if v <= 0 or not is_finite(v) or v > distribuivel(m): return "Não há lucro livre para essa distribuição."
	var parte: float = v * d.participacao / 100.0
	d.sacado += v
	d.dividendos += parte
	d.patrimonio += parte
	m.estudio.caixa -= v
	registrar(m, "Dividendos proporcionais às ações", parte, -v)
	return ""


## Estimativa conservadora de patrimônio líquido da empresa. O dinheiro de uma venda de ações vai ao acionista.
static func avaliacao(m: Mundo) -> float:
	var ativos: float = float(m.estudio.caixa) - m.estudio.divida - m.comprometido()
	for r in m.recebiveis: ativos += float(r.valor) * r.semanas * 0.85
	return maxf(0, ativos)


static func valor_cotas(m: Mundo, pct: float, acao: String) -> float:
	var preco := avaliacao(m)
	if acao == "emitir":
		if pct <= 0 or pct >= 100: return 0
		return preco * pct / (100 - pct)
	return preco * pct / 100.0 * (1.10 if acao == "comprar" else 1.0)


static func cotas(m: Mundo, pct: float, acao: String) -> String:
	var d := m.fundador
	if not is_finite(pct) or pct <= 0 or pct > 100: return "Participação inválida."
	var v := valor_cotas(m, pct, acao)
	var pessoal := 0.0
	var empresa := 0.0
	var nome := ""
	match acao:
		"vender":
			if pct > d.participacao: return "A participação disponível é menor."
			d.participacao -= pct
			pessoal = v
			nome = "Venda de %d%% ao conselho" % pct
		"comprar":
			if pct + d.participacao > 100 or v <= 0: return "Não há essa fração à venda."
			if v > d.patrimonio: return "O patrimônio pessoal não cobre a recompra."
			d.participacao += pct
			pessoal = -v
			nome = "Recompra de %d%%" % pct
		"emitir":
			if d.votos <= 50 or pct >= 100 or v <= 0: return "O conselho recusou a emissão."
			d.participacao *= 1.0 - pct / 100.0
			empresa = v
			nome = "Novo sócio com %d%% após a emissão" % pct
		_: return "Operação inválida."
	d.votos = d.participacao
	if d.votos <= 50:
		d.salario = 0
		if d.gestao == "direta": d.gestao = "conselho"
	d.patrimonio += pessoal
	m.estudio.caixa += empresa
	registrar(m, nome, pessoal, empresa)
	return ""


static func duracao_formacao(m: Mundo) -> int:
	return 12 - nivel(m, "lideranca")


static func custo_formacao(m: Mundo) -> float:
	return Diretoria.escala(m) * (0.016 - 0.001 * nivel(m, "financas"))


static func formar(m: Mundo, nome: String) -> String:
	var d := m.fundador
	if d.votos <= 50 or d.gestao != "direta": return "A gestão precisa autorizar a formação."
	if d.sucessor: return "Já há um nome em preparação ou pronto para assumir."
	if not nome.strip_edges() or nome.strip_edges() == d.nome: return "Dê um nome à pessoa adulta que vai preparar."
	var v := custo_formacao(m)
	if v > m.estudio.caixa - m.comprometido(): return "O caixa livre não cobre a formação."
	m.pagar(v)
	d.sucessor = nome.strip_edges()
	d.formacao_ate = m.semana + duracao_formacao(m)
	registrar(m, "Formação de %s até %s" % [d.sucessor, m.data_curta(d.formacao_ate)], 0, -v)
	return ""


static func transferir(m: Mundo, retomar := false) -> String:
	var d := m.fundador
	if d.votos <= 50: return "O conselho tem a maioria dos votos."
	if retomar:
		if d.gestao == "direta": return "Você já está à frente do estúdio."
		d.gestao = "direta"
		registrar(m, "Retomei a gestão do estúdio")
	else:
		if d.gestao != "direta" or not d.sucessor or m.semana < d.formacao_ate: return "Termine a formação antes de entregar a gestão."
		d.gestao = "sucessao"
		d.salario = 0.0
		registrar(m, "Gestão entregue a %s. Continuo disponível para dirigir." % d.sucessor)
	return ""


static func restricao_nova(m: Mundo) -> String:
	if m.fundador.participacao > 0: return "Primeiro venda toda a sua participação."
	if m.estudio.divida > 0.00000001 or m.estudio.caixa < 0: return "Quite as dívidas da empresa antes da saída."
	if m.filmes.values().any(func(f): return f.fase not in ["catalogo", "cancelado"]): return "Conclua ou cancele os filmes em andamento."
	if m.series.values().any(func(s): return s.fase != "encerrada"): return "Conclua as séries em andamento."
	if m.diretoria.get("equipe", []) or m.olheiros.equipe or m.olheiros.casa: return "Encerre os contratos profissionais da empresa anterior."
	if m.filmes.values().any(func(f): return not f.get("empresa_anterior", false) and f.has("restauro") and not f.restauro.entregue): return "Aguarde a entrega da cópia restaurada."
	if m.recebiveis or m.diretoria.get("direitos", []).any(func(p): return p.fim >= m.semana): return "Aguarde o encerramento dos contratos de distribuição."
	if m.fundador.patrimonio < capital_inicial("independente", m.ano(), m.estudio.pais, true): return "O patrimônio pessoal não cobre a abertura de uma nova sala."
	return ""


static func recomecar(m: Mundo, nome: String) -> String:
	var motivo := restricao_nova(m)
	if motivo: return motivo
	var e := m.estudio
	var d := m.fundador
	if not nome.strip_edges() or nome.strip_edges() == e.nome: return "Escolha outro nome."
	var v := capital_inicial("independente", m.ano(), e.pais, true)
	d.empresas.push_front({"nome": e.nome, "s": m.semana, "inicio": e.fundado, "saldo": e.caixa, "prestigio": e.prestigio,
		"cidade": e.cidade, "marca": e.marca.duplicate(true), "gestao": d.sucessor if d.gestao == "sucessao" else "Conselho"})
	Rivais.desmembrar(m, d.empresas[0])
	for f in m.filmes.values():
		if not f.has("marca"): f.marca = e.marca.duplicate(true)
	d.merge({"participacao": 100.0, "votos": 100.0, "patrimonio": d.patrimonio - v, "sacado": 0.0, "salario": 0.0,
		"gestao": "direta", "sucessor": "", "formacao_ate": -1, "desde": m.semana, "capital": "proprio", "sala": true, "migrado": false}, true)
	e.merge({"nome": nome.strip_edges(), "porte": "independente", "caixa": v, "prestigio": 5.0, "divida": 0.0,
		"negativo": 0, "faturou": 0.0, "gastou": 0.0, "fundado": m.ano(), "seguidores": 75, "sala": true, "capital": "proprio",
		"filiais": [], "parceiros": [], "alugado": true, "principal": 0.0, "parcelas": 0, "parcela": 0.0, "marca": marca(d, nome.strip_edges(), e.pais)}, true)
	for dep in e.deps: e.deps[dep] = 1
	Diretoria.nova_empresa(m)
	Palcos.preparar(m)
	registrar(m, "Capital inicial da nova produtora", -v, v)
	return ""
