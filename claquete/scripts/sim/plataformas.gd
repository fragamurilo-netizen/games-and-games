class_name Plataformas
extends RefCounted
## Streaming: quem disputa o filme, quanto paga, quanta gente vê por semana e o Top 10 de cada serviço.
## Os nomes são de serviços reais; ofertas, contratos e audiências são da partida.

const QUER := {"alcance": "Quer público", "critica": "Quer crítica", "familia": "Quer família", "festival": "Quer festival", "culto": "Quer fãs de terror", "casa": "Quer cinema local"}
const RITMO := 0.64      ## quanto da audiência fica de uma semana para outra


static func dados(id: String) -> Dictionary:
	return Banco.plataformas.servicos.get(id, {})


static func nome(id: String) -> String:
	return dados(id).get("nome", id)


static func ativas(ano: int) -> Array:
	return Banco.plataformas.servicos.keys().filter(func(k): return ano >= int(Banco.plataformas.servicos[k].de))


static func assinantes(id: String, ano: float) -> float:
	return Banco.entre(dados(id).assina, ano)


static func de_nome(n: String) -> String:
	for k in Banco.plataformas.servicos: if Banco.plataformas.servicos[k].nome == n: return k
	return ""


## Quanto o serviço quer este filme, de 0 (não leva) a perto de 2.
static func vontade(m: Mundo, f: Dictionary, id: String) -> float:
	var p := dados(id)
	var pais: String = f.get("pais", m.estudio.pais)
	if p.quer == "familia" and f.publico not in ["livre", "12"]: return 0.0
	if p.quer == "culto" and f.genero not in p.gosta and f.genero2 not in p.gosta: return 0.0
	var v := 0.62 + (0.38 if f.genero in p.gosta else 0.0) + (0.12 if f.genero2 in p.gosta else 0.0)
	match p.quer:
		"alcance": v *= 0.6 + clampf(f.publico_nota / 100.0, 0, 1) * 0.55 + Bilheteria.estrela(m, f) * 0.5
		"critica": v *= 0.35 + pow(clampf(f.critica / 100.0, 0, 1), 1.6) * 1.15 + f.premios.size() * 0.05
		"familia": v *= 0.75 + f.publico_nota / 180.0
		"festival": v *= 0.2 + pow(clampf(f.critica / 100.0, 0, 1), 2.2) * 1.3 + f.premios.size() * 0.12
		"culto": v *= 0.7 + f.publico_nota / 200.0
		"casa":
			if Banco.paises.get(pais, {}).get("lingua", "") != Banco.paises.get(p.iso, {}).get("lingua", "?") and f.lingua != Banco.paises.get(p.iso, {}).get("lingua", "?"): return 0.0
			v *= 1.25 if pais == p.iso else 0.8
	return v * (0.93 + (absi(hash([f.id, id])) % 100) / 700.0)


## As melhores propostas pelo filme, da maior para a menor: [{id, nome, valor, semanas, meta, bonus, motivo}]. base é o valor de mercado.
static func leilao(m: Mundo, f: Dictionary, base: float, quantas := 3) -> Array:
	var v := []
	for id in ativas(m.ano()):
		var q := vontade(m, f, id)
		if q < 0.32: continue
		var p := dados(id)
		var porte := clampf(pow(assinantes(id, m.ano_f()) / 90.0, 0.3), 0.22, 1.35)
		var valor: float = snappedf(base * (0.3 + 0.45 * q) * float(p.paga) * porte, 0.0001)
		v.append({"id": id, "nome": p.nome, "valor": valor, "semanas": 156 if p.quer == "festival" else 78, "meta": snappedf(previsao(m, f, id, false) * 1.12, 0.01), "bonus": snappedf(valor * 0.15, 0.0001), "motivo": QUER[p.quer]})
	v.sort_custom(func(a, b): return a.valor > b.valor)
	return v.slice(0, quantas)


## Interesse do assinante no filme, de 0 a 1.
static func interesse(m: Mundo, o: Dictionary, id: String) -> float:
	var p := dados(id)
	var publico: float = o.get("publico_nota", o.get("critica", 55.0))
	if publico <= 0.0: publico = o.get("critica", 55.0)
	var fama := clampf(log(1.0 + maxf(0.0, o.get("bilheteria", o.get("bil", 0.0))) / m.indice() / 12.0) / 4.2, 0.0, 1.0)
	return clampf(0.05 + fama * 0.55 + pow(publico / 100.0, 1.7) * 0.3 + (0.12 if o.genero in p.gosta else 0.0), 0.03, 1.0)


## Visualizações completas (em milhões) nas quatro primeiras semanas.
static func previsao(m: Mundo, f: Dictionary, id: String, original: bool) -> float:
	var t := 0.0
	for k in 4: t += _semana_de(m, f, id, k, original)
	return t


static func _semana_de(m: Mundo, o: Dictionary, id: String, k: int, original: bool) -> float:
	var base := pow(assinantes(id, m.ano_f()), 0.9) * 0.17 * interesse(m, o, id) * (1.3 if original else 1.0)
	var oscila := 0.85 + (absi(hash([o.id, id, k])) % 100) / 330.0
	# A cauda não morre: um filme querido volta quando alguém comenta.
	return base * oscila * maxf(pow(RITMO, k), 0.045 * pow(0.985, k))


# ---------------------------------------------------------------- contrato e audiência

## O filme entra no catálogo do serviço.
static func entra(m: Mundo, f: Dictionary, id: String, semanas: int, valor: float, original := false, espera := 0) -> void:
	if dados(id).is_empty(): return
	f.no_ar = {"servico": id, "desde": m.semana + espera, "ate": m.semana + espera + semanas, "valor": valor, "original": original, "semanas": [], "total": 0.0,
		"meta": snappedf(previsao(m, f, id, original) * 1.12, 0.01), "bonus": snappedf(valor * 0.15, 0.0001), "pago": false, "melhor": 0}


static func semana(m: Mundo) -> void:
	if m.ano() < 2008: return
	for f in m.filmes.values():
		if not f.has("no_ar"): continue
		var c: Dictionary = f.no_ar
		if m.semana < int(c.desde) or m.semana > int(c.ate): continue
		var k: int = m.semana - int(c.desde)
		var v := _semana_de(m, f, c.servico, k, c.original)
		c.semanas.append(v)
		c.total += v
		if k < 12:
			var pos := posicao(m, f, c.servico)
			if pos > 0 and (int(c.melhor) == 0 or pos < int(c.melhor)): c.melhor = pos
			if k == 0 and pos > 0: m.noticia("streaming", "%s estreia em %dº lugar na %s, com %s." % [f.titulo, pos, nome(c.servico), views(v)], f.id)
		if k == 3 and not c.pago and not f.get("empresa_anterior", false):
			c.pago = true
			if c.total >= c.meta:
				m.recebe_filme(f, c.bonus)
				m.noticia("streaming", "%s passa a meta da %s: %s em quatro semanas e bônus de %s." % [f.titulo, nome(c.servico), views(c.total), m.dinheiro(c.bonus)], f.id)
		if m.semana == int(c.ate): m.noticia("streaming", "%s sai da %s depois de %s." % [f.titulo, nome(c.servico), views(c.total)], f.id)


static func views(v: float) -> String:
	if v >= 10.0: return "%d milhões de visualizações" % roundi(v)
	if v >= 1.0: return ("%.1f milhões de visualizações" % v).replace(".", ",")
	return "%s mil visualizações" % Dados.milhar(maxi(1, roundi(v * 1000.0)))


## Serviço em que cai um filme de outra casa depois das salas; sempre o mesmo para o mesmo filme.
static func destino(o: Dictionary, ano: int) -> String:
	var est: String = o.get("estudio", "")
	for k in Banco.plataformas.casas:
		if est.contains(k) and ano >= int(dados(Banco.plataformas.casas[k]).de): return Banco.plataformas.casas[k]
	var v := ativas(ano).filter(func(k): return dados(k).quer != "casa" or dados(k).iso == o.pais)
	if v.is_empty(): return ""
	var melhor := ""
	var topo := -1.0
	for k in v:
		var x: float = (absi(hash([o.id, k])) % 1000) / 1000.0 + (0.8 if o.genero in dados(k).gosta else 0.0) + (0.9 if dados(k).quer == "casa" else 0.0) + minf(0.5, assinantes(k, ano) / 500.0)
		if x > topo:
			topo = x
			melhor = k
	return melhor


static var _cache := {}

## O Top 10 da semana num serviço: [{obra, v, k}]. k é a semana do filme no catálogo.
static func top(m: Mundo, id: String, s := -1, quantos := 10) -> Array:
	if s < 0: s = m.semana
	var ch := "%d|%s|%d|%d" % [m.get_instance_id(), id, s, m.filmes.size()]
	if not _cache.has(ch):
		if _cache.size() > 60: _cache.clear()
		var v := []
		var a := m.ano0 + floori(s / 52.0)
		for ano in [a - 1, a]:
			for o in Rivais.calendario(m, ano):
				var espera: int = 9 + absi(hash([o.id, "casa"])) % 9
				var k: int = s - int(o.semana_abs) - espera
				if k < 0 or k > 30 or destino(o, a) != id: continue
				v.append({"obra": o, "v": _semana_de(m, o, id, k, false), "k": k})
		_cache[ch] = v
	var tudo: Array = _cache[ch].duplicate()
	for f in m.filmes.values():
		if not f.has("no_ar") or f.no_ar.servico != id: continue
		var k: int = s - int(f.no_ar.desde)
		if k >= 0 and s <= int(f.no_ar.ate): tudo.append({"obra": m.obra(f.id), "v": _semana_de(m, f, id, k, f.no_ar.original), "k": k})
	tudo.sort_custom(func(x, y): return x.v > y.v)
	return tudo.slice(0, quantos)


## Lugar do filme no Top 10 do serviço esta semana; 0 se ficou fora.
static func posicao(m: Mundo, f: Dictionary, id: String) -> int:
	var t := top(m, id)
	for i in t.size(): if t[i].obra.id == f.id: return i + 1
	return 0
