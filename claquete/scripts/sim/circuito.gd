extends RefCounted
## Uma competição por território. A unidade é uma sessão de 145 lugares.
## Estimamos oferta, preço e tráfego, sem atribuí-los a redes de cinema reais.

const LUGARES := 145.0
const POR_SALA := 24
const HORAS := {"normal": ["Grade variada", 1.0, 1.0], "tarde": ["Matinês", 0.89, 1.08], "noite": ["Horário nobre", 1.15, 0.84]}


static func horario(o: Dictionary) -> float:
	if o.get("horario") == "tarde": return 1.22 if o.genero in ["aventura", "fantasia", "musical"] else 0.84
	if o.get("horario") == "noite": return 1.12 if o.genero in ["terror", "suspense", "policial"] else 1.02
	return 1.0


static func _mercados(m: Mundo, fatias: Dictionary) -> Array:
	if m.mercado_vivo.get("ano", -1) != m.ano():
		var ordem := fatias.keys()
		ordem.sort_custom(func(a, b): return fatias[a] > fatias[b])
		m.mercado_vivo.ano = m.ano()
		m.mercado_vivo.mercados = ordem.slice(0, 16)
	return m.mercado_vivo.mercados


## Grade dos rivais. Cada lançamento tem circuito doméstico ou exportado
## e nunca absorve oferta nos países onde não foi distribuído.
static func _estreia(m: Mundo, o: Dictionary, fatias: Dictionary) -> void:
	var g: Dictionary = Banco.generos[o.genero]
	var porte := clampf(o.custo / maxf(0.01, float(g.orc) * m.indice() * Banco.custo_pais(o.pais)), 0.16, 2.5)
	var apelo := clampf(0.33 + o.elo * 0.45 + o.critica / 140.0, 0.45, 1.65)
	var verba := 1.0 + minf(0.2, 3.0 * o.get("extras", 0.0) / maxf(0.1, o.custo))
	var forca: float = g.alcance * m.indice() * pow(porte, 0.44) * apelo * verba * m.demanda[o.genero]
	forca *= Bilheteria.calendario(o, o.semana) * m.rng.randf_range(0.67, 1.33) * (1.12 if o.has("parte") else 1.0)
	forca *= float(o.get("sorte", 1.0))
	var pracas: Array = _mercados(m, fatias).duplicate() if o.pais == "US" or porte > 1.15 else []
	if o.pais not in pracas: pracas.append(o.pais)
	o.circuitos = {}
	for iso in pracas:
		var fatia: float = fatias.get(iso, 0.0003)
		var fator := 1.0
		if iso == o.pais:
			fator = clampf(pow(0.51 / maxf(fatia, 0.001), 0.62), 1.0, 12.0)
		elif o.lingua != Banco.paises[iso].lingua:
			fator = 0.87 if o.lingua == "en" else 0.23
		o.circuitos[iso] = forca * fatia * fator * float(Banco.paises[iso].get("gosta", {}).get(o.genero, 1.0))


## No período histórico o total de arquivo é preservado. Os concorrentes
## ocupam uma parte da grade em função da renda já alcançada na semana.
static func _arquivo(m: Mundo, por: Dictionary, fatias: Dictionary) -> void:
	if not por or m.ano() > Rivais.ULTIMO_REAL + 1: return
	for a in [m.ano() - 1, m.ano()]:
		if a > Rivais.ULTIMO_REAL or a < m.ano() and m.semana % 52 > 26: continue
		for o in Rivais.calendario(m, a):
			if not o.real: continue  # As antigas casas já pediram suas próprias sessões.
			var k: int = m.semana - o.semana_abs
			if k < 0 or k > 26: continue
			var renda := Rivais.renda_semana(o, k)
			if renda < m.indice() * 0.08: continue
			for iso in por:
				var p: Dictionary = por[iso]
				var peso := 1.5 if o.pais == iso else (1.0 if o.lingua in ["en", Banco.paises[iso].lingua] else 0.18)
				var publico: float = renda * peso * fatias.get(iso, 0.0003) / p.preco
				p.arquivo += publico
				p.generos[o.genero] = float(p.generos.get(o.genero, 0.0)) + publico


static func _praca(m: Mundo, iso: String, fatia: float) -> Dictionary:
	var choque := Bilheteria.choque(m.ano_f(), iso)
	var local := clampf(0.60 + sqrt(Banco.custo_pais(iso)) * 0.48, 0.55, 1.16)
	var preco := maxf(0.01, Bilheteria.preco_ingresso(m.ano_f()) * local)
	# A janela doméstica e o catálogo digital competem pelo tempo da plateia.
	var atencao := Banco.entre([[1930, 1.0], [1955, 0.93], [1975, 0.78], [2015, 0.74]], m.ano_f())
	var teto := 2500.0 * m.indice() * fatia * choque / preco
	var sessoes := maxi(0, roundi(teto * 1000000.0 / LUGARES))
	return {"preco": preco, "total": sessoes, "atencao": atencao, "procura": 0.0, "choque": choque, "fila": [], "generos": {}, "arquivo": 0.0, "pedidos": 0}


## Primeira rodada. Todos os pedidos usam somente o estado do fim da semana anterior.
static func _pedir(m: Mundo, por: Dictionary, fatias: Dictionary, o: Dictionary, meu: bool) -> void:
	var pracas: Dictionary = o.pracas if meu else o.circuitos
	var k: int = o.cartaz_semana if meu else o.semanas_bil.size()
	var hora: Array = HORAS[o.get("horario", "normal")]
	var preco_rel: float = float(o.get("preco_rel", 1.0)) * hora[1]
	var base: float = (o.abertura_forca * (1.0 if m.ano() >= 1975 else 0.62)) if meu else 1.0
	var ret := Bilheteria.retencao(m, o) if meu else float(o.ret)
	var avaliacao: float = o.publico_nota if meu else o.critica
	var pequeno: bool = o.estreia in ["limitado", "turne"] if meu else o.escala < 14.0 * m.indice()
	var eco := 1.0
	if meu and k > 0:
		var a: Dictionary = o.get("plateia", {})
		eco = clampf(0.91 + a.get("recomenda", 0.4) * 0.25 - a.get("rejeita", 0.1) * 0.36, 0.7, 1.14)
	var escala: float = (Banco.mercado.estreias[o.estreia].cabe if meu else clampf(o.escala / m.indice() * 6.5, 24, 600)) * m.indice()
	var sala: Dictionary = o.get("em_sala", {})
	for iso in pracas:
		if not por.has(iso): por[iso] = _praca(m, iso, fatias.get(iso, 0.0003))
		var p: Dictionary = por[iso]
		if not p.total: continue
		var preco: float = p.preco * preco_rel
		var ant: Dictionary = sala.get(iso, {})
		var ocup: float = ant.get("ocupacao", 0.54)
		var gosto := horario(o)
		var demanda: float = pracas[iso] * base * p.choque * p.atencao / p.preco * gosto / pow(preco_rel, 1.27)
		var limite: float = escala * (0.02 + fatias.get(iso, 0.0003) * 1.35) / preco
		if k > 0:
			var ganho := clampf(ret * eco + 0.18 * (ocup - 0.65) - k * 0.011, 0.15, 0.96)
			if pequeno and avaliacao > 72.0 and ocup > 0.52 and k <= 3:
				ganho = 1.01 + (avaliacao - 72.0) / 145.0 + (ocup - 0.52) * 0.24
			demanda = float(ant.get("demanda", demanda * pow(ret, k - 1))) * ganho
			limite *= pow(1.38, mini(k, 5)) if pequeno else 1.0
		if meu: demanda *= Exibicao.folego(m, o, k)
		var alvo := minf(limite, demanda / clampf(0.66 - 0.29 * (ocup - 0.5), 0.46, 0.79))
		if meu: alvo *= Exibicao.grade(m, o, k)
		var pedidos := maxi(0, ceili(alvo * 1000000.0 / LUGARES * float(hora[2])))
		p.fila.append({"o": o, "meu": meu, "demanda": demanda, "pedidos": pedidos, "preco": preco})
		p.pedidos += pedidos
		# As casas inventadas ficam com parte do público que já era de outros filmes: não somam tudo à concorrência.
		var pesa := demanda * (0.45 if o.has("sorte") else 1.0)
		p.procura += pesa
		p.generos[o.genero] = float(p.generos.get(o.genero, 0.0)) + pesa
	# Uma praça sem sessões não carrega a arrecadação da semana passada.
	o.em_sala = {}


## Segunda rodada. As cotas são simultâneas e truncadas em sessões inteiras.
## O circuito local de filmes fora da amostra guarda uma reserva de sessões.
static func _distribuir(iso: String, p: Dictionary) -> Dictionary:
	var arquivo := mini(floori(p.total * 0.78), ceili(p.arquivo * 1000000.0 / (0.57 * LUGARES)))
	var reserva := floori(p.total * 0.12)
	var livres: int = p.total - reserva - arquivo
	var cota := minf(1.0, livres / maxf(1.0, p.pedidos))
	var usadas := 0
	var teto := maxf(0.000001, p.total * LUGARES / 1000000.0)
	for item in p.fila:
		var o: Dictionary = item.o
		var concorrencia: float = maxf(0.0, p.generos[o.genero] - item.demanda) / teto
		var outros: float = maxf(0, p.procura + p.arquivo - item.demanda) / teto
		var demanda: float = item.demanda / (1.0 + 1.35 * concorrencia + 0.93 * outros)
		var n := floori(item.pedidos * cota)
		var publico := minf(n * LUGARES / 1000000.0, demanda)
		usadas += n
		o.get_or_add("em_sala", {})[iso] = {"sessoes": n, "ocupacao": publico * 1000000.0 / maxf(1, n * LUGARES),
			"preco": item.preco, "ingressos": publico, "bruta": publico * item.preco, "demanda": item.demanda}
	return {"sessoes": p.total, "ocupadas": usadas, "arquivo": arquivo, "reserva": reserva, "preco": p.preco}


static func rodar(m: Mundo, meus: Array, outros: Array) -> void:
	var fatias := Banco.fatias(m.ano())
	var por := {}
	for o in outros:
		if not o.has("circuitos"): _estreia(m, o, fatias)
		_pedir(m, por, fatias, o, false)
	for f in meus: _pedir(m, por, fatias, f, true)
	_arquivo(m, por, fatias)
	var oferta := {}
	for iso in por: oferta[iso] = _distribuir(iso, por[iso])
	m.mercado_vivo.oferta = oferta
	for o in outros:
		var total := 0.0
		for sala in o.get("em_sala", {}).values():
			total += sala.bruta
			o.ingressos = float(o.get("ingressos", 0.0)) + sala.ingressos
		o.bil += total
		o.semanas_bil.append(total)
