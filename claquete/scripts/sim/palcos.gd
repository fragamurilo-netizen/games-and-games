extends RefCounted
## Cada reserva cobre a montagem de cenário, os ensaios e a rodagem.
## A agenda lê o prazo atual do filme, inclusive as semanas extras por imprevistos.

const MAXIMO := 3
const TIPOS := {"compartilhado": "Conveniado", "proprio": "Próprio", "galpao": "Galpão alugado"}
const ACUSTICA := {"compartilhado": 62, "proprio": 90, "galpao": 52}
const OBRA := 6


static func preparar(m: Mundo) -> void:
	var d := m.diretoria
	d.palcos = 1
	d.espacos = [_palco(1, "compartilhado" if m.estudio.sala else "proprio", m.semana)]


static func _palco(n: int, tipo: String, libera: int) -> Dictionary:
	return {"n": n, "tipo": tipo, "libera": libera, "uso": 0, "obras": [], "revisao": false}


static func lista(m: Mundo) -> Array:
	return m.diretoria.get("espacos", [])


static func palco(m: Mundo, n: int) -> Dictionary:
	for p in lista(m):
		if p.n == n: return p
	return {}


static func acustica(p: Dictionary) -> int:
	return maxi(20, int(ACUSTICA[p.tipo]) - p.uso)


static func ajuste(qualidade: int) -> float:
	return (qualidade - 60) * 0.04


static func custo(m: Mundo, operacao: String) -> float:
	return {"proprio": 0.22, "galpao": 0.018, "revisar": 0.013, "devolver": 0.0}.get(operacao, INF) * Diretoria.escala(m)


static func semanal(m: Mundo, tipo: String) -> float:
	return (0.005 if tipo == "galpao" else 0.002) * Diretoria.escala(m)


## A base de cada palco adicional já entra em Diretoria.folha.
static func aluguel(m: Mundo) -> float:
	var adicional := semanal(m, "galpao") - semanal(m, "proprio")
	return lista(m).filter(func(p): return p.tipo == "galpao").size() * adicional


static func reserva(m: Mundo, n: int) -> Dictionary:
	for f in m.filmes.values():
		if f.fase in ["pre", "filmagem"] and f.get("palco", -1) == n:
			var falta: int = int(f.prazo.filmagem) - f.semana_fase + (int(f.prazo.pre) if f.fase == "pre" else 0)
			return {"id": f.id, "titulo": f.titulo, "etapa": f.fase, "libera": m.semana + maxi(1, falta)}
	return {}


static func situacao(m: Mundo, n: int) -> String:
	var p := palco(m, n)
	if not p: return "Disponível para construir ou alugar"
	if p.libera > m.semana: return ("Manutenção" if p.revisao else "Obra") + " até " + m.data_curta(p.libera)
	var r := reserva(m, n)
	if r:
		return "%s · %s até %s" % ["Filmagem" if r.etapa == "filmagem" else "Preparação", r.titulo, m.data_curta(r.libera)]
	if p.uso >= 40: return "Fechado para revisão"
	return "Livre · acústica %d de 100" % acustica(p)


static func gerir(m: Mundo, op: String, n := 0) -> String:
	if not m.fundador or not lista(m): return "Registre sua carreira para administrar o lote."
	var v := custo(m, op)
	if v > 0 and v > m.estudio.caixa - m.comprometido(): return "Sem caixa livre para esta operação."
	var p := palco(m, n)
	var texto := ""
	if op in ["proprio", "galpao"]:
		if m.fundador.votos <= 50: return "O conselho bloqueou a ampliação. Recupere a maioria dos votos."
		if lista(m).size() >= MAXIMO: return "Os três endereços do lote estão em uso."
		for i in range(1, MAXIMO + 1):
			if not palco(m, i):
				n = i
				break
		var pronto := m.semana + (OBRA if op == "proprio" else 0)
		lista(m).append(_palco(n, op, pronto))
		texto = "Construção do palco %d" % n if op == "proprio" else "Locação do galpão %d" % n
	else:
		if not p or p.libera > m.semana or reserva(m, n): return "Aguarde a liberação deste espaço."
		if op == "devolver" and p.tipo == "galpao":
			lista(m).erase(p)
			texto = "Devolução do galpão %d" % n
		elif op == "revisar" and p.uso > 0:
			p.libera = m.semana + 2
			p.uso = 0
			p.revisao = true
			texto = "Revisão do palco %d" % n
		else: return "Operação indisponível para este espaço."
	m.diretoria.palcos = lista(m).size()
	if op in ["proprio", "galpao"]: Dados.expansao(m, texto, v)
	if v > 0: m.pagar(v)
	Fundador.registrar(m, texto, 0.0, -v)
	return ""


static func externo(m: Mundo, f: Dictionary) -> float:
	return 0.0018 * Diretoria.escala(m) * Producao.prazos(m, f).filmagem


static func planejar(m: Mundo, f: Dictionary) -> Dictionary:
	var n: int = f.get("preferencia_palco", -1)
	var proposta := {"n": n, "custo": 0.0, "acustica": 60, "veto": ""}
	if n == 0:
		if f.tecnica != "live" or not f.locais: proposta.veto = "Selecione uma locação no filme de ação ao vivo para rodar fora."
		proposta.custo = externo(m, f)
		proposta.acustica = 46
		if proposta.custo * (1.0 - f.socio.parte) > m.estudio.caixa - m.comprometido():
			proposta.veto = "Sem caixa livre para a equipe externa."
		return proposta
	var melhor := -1
	for p in lista(m):
		if n != -1 and p.n != n: continue
		if p.libera > m.semana or p.uso >= 40 or reserva(m, p.n): continue
		if acustica(p) > melhor:
			melhor = acustica(p)
			proposta.n = p.n
			proposta.acustica = melhor
	if melhor < 0: proposta.veto = "Sem palco livre para a reserva. Na carreira, escolha outro espaço, alugue um galpão ou rode fora."
	return proposta


static func agendar(m: Mundo, f: Dictionary) -> void:
	if not lista(m) or f.has("palco"): return
	var a := planejar(m, f)
	if a.veto: return
	f.palco = a.n
	f.acustica = a.acustica
	if m.ano() >= 1927 and f.tecnica == "live": f.ajuste += ajuste(a.acustica)
	if a.n == 0:
		m.paga_filme(f, a.custo)
		Fundador.registrar(m, "Equipe externa · " + f.titulo, 0.0, -float(a.custo) * (1.0 - f.socio.parte), false)
	else:
		var p := palco(m, a.n)
		p.obras.push_front({"s": m.semana, "titulo": f.titulo, "id": f.id})


static func semana(m: Mundo) -> void:
	for p in lista(m):
		if p.libera == m.semana:
			Fundador.registrar(m, "Palco %d liberado para reservas" % p.n)
			p.revisao = false
		if reserva(m, p.n).get("etapa", "") == "filmagem":
			p.uso += 1
			if p.uso == 40: Fundador.registrar(m, "Revise o palco %d ao terminar a filmagem" % p.n)
