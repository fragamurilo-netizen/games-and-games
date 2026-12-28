class_name Elenco
extends RefCounted
## Encaixe no papel, interesse do artista, cachê e negociação.

const TENTATIVAS := 3


static func idade(m, id: String) -> int:
	return m.ano() - int(m.pessoa(id).nasc)


## Quanto a pessoa rende naquele papel, de 0 a 100.
static func encaixe(m, id: String, f: Dictionary, papel: Dictionary) -> float:
	var p: Dictionary = m.pessoa(id)
	var v := 0.0
	var pesos: Dictionary = Banco.generos[f.genero].atrib
	for a in pesos:
		v += p.atrib[a] * float(pesos[a])
	var g: float = p.generos[f.genero]
	if f.genero2 != "":
		g = g * 0.7 + p.generos[f.genero2] * 0.3
	v = v * 0.6 + g * 0.25 + p.atrib.atuacao * 0.15
	var i := idade(m, id)
	var fora: int = maxi(0, maxi(int(papel.idade_min) - i, i - int(papel.idade_max)))
	v -= minf(30.0, fora * 1.6)
	return clampf(v, 1.0, 99.0)


static func encaixe_direcao(m, id: String, f: Dictionary) -> float:
	var p: Dictionary = m.pessoa(id)
	var g: float = p.generos[f.genero]
	if f.genero2 != "":
		g = g * 0.7 + p.generos[f.genero2] * 0.3
	return clampf(p.atrib.visao * 0.35 + g * 0.35 + p.atrib.elenco * 0.12 + p.atrib.ritmo * 0.09 + p.atrib.tecnica * 0.09, 1, 99)


static func serve(m, id: String, papel: Dictionary) -> bool:
	var p: Dictionary = m.pessoa(id)
	return p.papel == "ator" and (p.sexo == papel.sexo or p.sexo == "X")


static func livre(m, id: String) -> bool:
	var v: Dictionary = m.vivos[id]
	return not v.aposentado and int(v.ocupado) <= m.semana


static func cache_base(fama: float) -> float:
	return 20.0 * exp((fama - 95.0) / 10.7)


## O que a pessoa pensa da proposta: interesse de 0 a 100, cachê pedido e os motivos, em frases curtas.
static func avaliar(m, id: String, f: Dictionary, papel: Dictionary = {}) -> Dictionary:
	var p: Dictionary = m.pessoa(id)
	var v: Dictionary = m.vivos[id]
	var diretor: bool = p.papel == "diretor"
	var peso: float = 0.62 if diretor else float(papel.peso)
	var motivos := []
	var i := 50.0
	var rot: float = (f.q_roteiro - 55.0) * 0.55
	i += rot
	if rot > 7: motivos.append("+ Gostou muito do roteiro")
	elif rot < -7: motivos.append("- Achou o roteiro fraco")
	var g: float = (p.generos[f.genero] - 65.0) * 0.3
	i += g
	if g > 5: motivos.append("+ É o tipo de filme de que gosta")
	elif g < -4: motivos.append("- Não costuma fazer " + Banco.genero(f.genero).to_lower())
	var pres: float = (m.prestigio(f.estudio) - v.fama * 0.75) * 0.6
	i += clampf(pres, -34.0, 14.0)
	if pres < -9: motivos.append("- O estúdio ainda é pequeno para o nome")
	elif pres > 6: motivos.append("+ O estúdio tem prestígio")
	if f.estudio == "jogador":
		i += v.relacao * 0.35
		i += m.nivel("elenco") * 2.0
		if v.relacao > 15: motivos.append("+ Boa relação com você")
		elif v.relacao < -10: motivos.append("- Guarda mágoa de vocês")
	if not diretor:
		if v.fama > 78 and peso < 0.5:
			i -= 16.0
			motivos.append("- O papel é pequeno")
		if f.diretor != "":
			var d: float = (m.vivos[f.diretor].fama + m.pessoa(f.diretor).talento) * 0.5 - 70.0
			i += d * 0.35
			if d > 12: motivos.append("+ Quer trabalhar com " + m.pessoa(f.diretor).nome)
	if f.franquia != "" and int(f.parte) > 1:
		i -= 4.0
	i = clampf(i, 0.0, 100.0)
	var pedido: float = cache_base(v.fama) * peso * (1.35 - i / 160.0)
	if f.estudio == "jogador":
		pedido *= 1.0 - 0.025 * (m.nivel("elenco") - 1)
	return {"interesse": i, "pedido": maxf(0.03, snappedf(pedido, 0.01)), "motivos": motivos, "aceita_conversar": i >= 24.0}


## A cabeça do artista: percentual da receita vale pelo que ele espera do filme.
static func valor_oferta(f: Dictionary, cache: float, pct: float) -> float:
	var espera: float = Banco.generos[f.genero].alcance * 0.42 * clampf(f.orcamento / float(Banco.generos[f.genero].orc), 0.15, 1.3)
	return cache + pct / 100.0 * espera * 0.75


## Resposta: "aceito", "contra" (com novo pedido) ou "encerrado".
static func propor(m, id: String, f: Dictionary, papel: Dictionary, cache: float, pct: float) -> Dictionary:
	var ch := id + "|" + str(f.id)
	var n: Dictionary = m.negociacoes.get(ch, {"rodada": 0, "fechada": false})
	if n.fechada:
		return {"r": "encerrado", "txt": "A conversa sobre este filme acabou."}
	var av := avaliar(m, id, f, papel)
	if not av.aceita_conversar:
		return {"r": "encerrado", "txt": "Não há interesse neste projeto."}
	n.rodada += 1
	var pedido: float = n.get("pedido", av.pedido)
	var razao := valor_oferta(f, cache, pct) / pedido
	m.negociacoes[ch] = n
	if razao >= 0.985 or (razao > 0.8 and m.rng.randf() < (razao - 0.8) * 2.2 * (0.5 + av.interesse / 100.0)):
		m.mudar_relacao(id, 2.0 + clampf((razao - 1.0) * 10.0, 0.0, 4.0))
		return {"r": "aceito", "txt": "Fechado. O contrato está assinado."}
	if razao < 0.45:
		m.mudar_relacao(id, -4.0)
		n.rodada += 1
	if n.rodada >= TENTATIVAS:
		n.fechada = true
		return {"r": "encerrado", "txt": "O agente encerrou a conversa para este filme."}
	n.pedido = snappedf(maxf(pedido * (0.97 if razao > 0.7 else 1.0), 0.03), 0.01)
	return {"r": "contra", "pedido": n.pedido, "txt": "O agente recusou e pede %s de cachê. Restam %d tentativas." % [m.dinheiro(n.pedido), TENTATIVAS - n.rodada]}
