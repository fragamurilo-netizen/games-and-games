class_name Producao
extends RefCounted
## Do sinal verde ao corte final: prazos, gasto semanal, imprevistos e a nota do filme.

const FASES := ["pre", "filmagem", "pos"]
const NOME_FASE := {"desenvolvimento": "Em desenvolvimento", "pre": "Pré-produção", "filmagem": "Filmagem", "pos": "Pós-produção", "pronto": "Pronto para lançar", "cartaz": "Em cartaz", "catalogo": "Catálogo", "cancelado": "Cancelado"}


static func criar(m, r: Dictionary, estudio: String) -> Dictionary:
	return {
		"id": m.novo_id("f"), "titulo": r.titulo, "genero": r.genero, "genero2": r.genero2, "tema": r.tema, "enredo": r.enredo,
		"estudio": estudio, "q_roteiro": r.q, "leitura": r.leitura, "original": r.original, "comercial": r.comercial, "autor": r.autor,
		"papeis": r.papeis.duplicate(true), "diretor": "", "dir_cache": 0.0, "dir_pct": 0.0, "roteiro_preco": r.preco,
		"orcamento": float(Banco.generos[r.genero].orc) * 0.6, "alocacao": Banco.generos[r.genero].pesos.duplicate(),
		"fase": "desenvolvimento", "semana_fase": 0, "prazo": {}, "gasto": float(r.preco), "ajuste": 0.0, "aj_critica": 0.0, "aj_publico": 0.0,
		"hype": 0.0, "acaso": 1.0, "marketing": {"digital": 0.0, "tv": 0.0, "imprensa": 0.0, "festival": 0.0}, "estreia": "amplo",
		"data": -1, "franquia": r.franquia, "parte": r.parte, "qualidade": 0.0, "critica": 0.0, "publico": 0.0, "eventos_vistos": [],
		"bilheteria": 0.0, "receita": 0.0, "receita_salas": 0.0, "cartaz_semana": 0, "semanas_bil": [], "por_regiao": {}, "potencial": 0.0,
		"premios": [], "resenhas": [], "refilmou": false, "testado": false, "streaming": "", "saiu": false, "lancado": -1, "sequencia": false,
	}


static func custo_elenco(f: Dictionary) -> float:
	var t: float = f.dir_cache
	for p in f.papeis:
		t += p.cache
	return t


static func custo_total(f: Dictionary) -> float:
	return f.orcamento + custo_elenco(f)


static func percentual(f: Dictionary) -> float:
	var t: float = f.dir_pct
	for p in f.papeis:
		t += p.pct
	return t


static func falta(f: Dictionary) -> Array:
	var fora := []
	if f.diretor == "":
		fora.append("direção")
	for p in f.papeis:
		if p.ator == "":
			fora.append(p.nome)
	return fora


static func sinal_verde(m, f: Dictionary) -> void:
	var esc: float = clampf(f.orcamento / 100.0, 0.05, 2.2)
	var np: int = m.nivel_de(f.estudio, "pos")
	f.prazo = {"pre": 4 + int(round(esc * 4.0)), "filmagem": 6 + int(round(esc * 7.0)), "pos": maxi(6, 9 + int(round(esc * 10.0)) - np)}
	f.fase = "pre"
	f.semana_fase = 0
	var fim: int = m.semana + int(f.prazo.pre) + int(f.prazo.filmagem)
	for p in f.papeis:
		m.vivos[p.ator].ocupado = fim
	m.vivos[f.diretor].ocupado = fim + int(f.prazo.pos)


## Avança uma semana. Devolve o gasto da semana.
static func avancar(m, f: Dictionary) -> float:
	var parte := {"pre": 0.15, "filmagem": 0.6, "pos": 0.25}
	var gasto: float = f.orcamento * parte[f.fase] / float(f.prazo[f.fase])
	if f.fase == "filmagem":
		gasto += custo_elenco(f) / float(f.prazo.filmagem)
	if f.semana_fase >= int(f.prazo[f.fase]):
		gasto *= 0.35
	f.gasto += gasto
	f.semana_fase += 1
	if f.semana_fase >= int(f.prazo[f.fase]):
		f.semana_fase = 0
		match f.fase:
			"pre": f.fase = "filmagem"
			"filmagem": f.fase = "pos"
			"pos":
				finalizar(m, f)
				f.fase = "pronto"
	return gasto


static func nota_producao(m, f: Dictionary) -> float:
	var ideal: Dictionary = Banco.generos[f.genero].pesos
	var desvio := 0.0
	for k in ideal:
		desvio += absf(float(ideal[k]) - float(f.alocacao[k]))
	var tam: float = f.orcamento / float(Banco.generos[f.genero].orc)
	# Drama barato pode ser ótimo; fantasia barata aparece na tela.
	var base: float = 74.0 * (1.0 - exp(-2.1 * pow(tam, 0.45 if float(Banco.generos[f.genero].orc) < 60.0 else 0.8))) + 12.0
	return clampf(base - desvio * 26.0 + (m.nivel_de(f.estudio, "producao") + m.nivel_de(f.estudio, "pos")) * 2.4, 5, 99)


static func quimica(m, f: Dictionary) -> float:
	var a: String = f.papeis[0].ator
	var b: String = f.papeis[1].ator
	if a == "" or b == "":
		return 0.0
	var par := a + b if a < b else b + a
	return (absi(par.hash()) % 1000) / 1000.0 * 10.0 - 4.0


static func finalizar(m, f: Dictionary) -> void:
	var elenco := 0.0
	var peso := 0.0
	for p in f.papeis:
		var pw: float = maxf(0.2, p.peso)
		elenco += Elenco.encaixe(m, p.ator, f, p) * pw
		peso += pw
	elenco /= peso
	var dir := Elenco.encaixe_direcao(m, f.diretor, f)
	var prod := nota_producao(m, f)
	var q: float = f.q_roteiro * 0.33 + dir * 0.25 + elenco * 0.24 + prod * 0.18
	q += quimica(m, f) * 0.6 + f.ajuste + m.rng.randfn(0.0, 5.0)
	# Tudo bom ao mesmo tempo é raro: a curva abre as pontas para o filme memorável e o desastre existirem.
	q = 56.0 + (q - 73.0) * 1.45
	f.qualidade = clampf(q, 4.0, 98.0)
	f.elenco_nota = elenco
	f.dir_nota = dir
	f.prod_nota = prod
	var g: Dictionary = Banco.generos[f.genero]
	f.critica = clampf(q + float(g.critica) + (f.original - 50.0) * 0.14 + f.aj_critica + m.rng.randfn(0, 4), 3, 99)
	f.publico = clampf(q + 2.0 + (f.comercial - 50.0) * 0.16 + (prod - 60.0) * 0.08 + f.aj_publico + m.rng.randfn(0, 4), 3, 99)
	f.acaso = clampf(exp(m.rng.randfn(0.0, 0.3)), 0.5, 2.0)


static func sortear_evento(m, f: Dictionary) -> Dictionary:
	var chance: float = {"filmagem": 0.17, "pos": 0.1}.get(f.fase, 0.0)
	chance *= 1.12 - 0.08 * m.nivel_de(f.estudio, "producao")
	if m.rng.randf() > chance:
		return {}
	var op := []
	for e in Banco.eventos:
		if e.fase == f.fase and e.id not in f.eventos_vistos and (not e.has("generos") or f.genero in e.generos):
			op.append(e)
	if op.is_empty():
		return {}
	var e: Dictionary = m.sortear(op)
	f.eventos_vistos.append(e.id)
	var opcoes := []
	for o in e.opcoes:
		var custo: float = snappedf(float(o.custo) * f.orcamento, 0.01)
		var det := []
		if custo > 0: det.append(m.dinheiro(custo))
		if int(o.semanas) > 0: det.append("%d semana%s" % [int(o.semanas), "s" if int(o.semanas) > 1 else ""])
		opcoes.append({"t": o.t, "det": ", ".join(det) if det else "sem custo", "custo": custo, "o": o})
	return {"tipo": "producao", "filme": f.id, "titulo": _txt(m, f, e.titulo), "texto": _txt(m, f, e.texto), "opcoes": opcoes}


static func aplicar_evento(m, f: Dictionary, op: Dictionary) -> String:
	var o: Dictionary = op.o
	f.gasto += op.custo
	f.prazo[f.fase] = int(f.prazo[f.fase]) + int(o.semanas)
	if int(o.semanas) > 0:
		for p in f.papeis:
			if f.fase == "filmagem": m.vivos[p.ator].ocupado += int(o.semanas)
		m.vivos[f.diretor].ocupado += int(o.semanas)
	f.ajuste += _faixa(m, o.get("q", 0)) * 0.7
	f.hype += _faixa(m, o.get("hype", 0))
	f.aj_critica += float(o.get("critica", 0))
	f.aj_publico += float(o.get("publico", 0))
	if o.has("rel"):
		m.mudar_relacao(f.diretor, float(o.rel))
	return o.r


static func _faixa(m, v: Variant) -> float:
	return m.rng.randf_range(v[0], v[1]) if v is Array else float(v)


static func _txt(m, f: Dictionary, t: String) -> String:
	return t.format({"filme": f.titulo, "diretor": m.pessoa(f.diretor).nome, "ator": m.pessoa(f.papeis[0].ator).nome})
