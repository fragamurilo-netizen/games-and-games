extends RefCounted
## Sessões de repertório em circuito cultural. Nunca reabrem as contas de salas da estreia.
## O mapa de licenças reserva o direito, o registro na obra guarda o resultado para sempre.

const CIRCUITOS := [
	["Cinema de bairro", 3, 140, 0.23, 0.03],
	["Mostra regional", 24, 185, 0.28, 0.18],
	["Circuito nacional", 140, 230, 0.31, 0.35]]
const PROGRAMAS := ["Sessão popular", "Debate após o filme", "Cópia restaurada"]


static func plano(m: Mundo, f: Dictionary, iso: String, circuito: int, programa: int) -> Dictionary:
	if not Banco.fatias(m.ano()).has(iso) or circuito < 0 or circuito >= CIRCUITOS.size() or programa < 0 or programa >= PROGRAMAS.size(): return {}
	if not m.filmes.has(f.id) or not is_same(f, m.filmes[f.id]) or f.fase != "catalogo": return {}
	var trava := Licencas.disponivel(m, f, iso, "mostra", false)
	var ano := int(m.semana - f.lancado) / 52
	if not trava and programa == 2 and not f.get("restauro", {}).get("entregue", false):
		trava = "É preciso ter uma cópia restaurada. A partir do quinto aniversário, peça o restauro em Direitos."
	for a in f.get("mostras", []):
		if trava: break
		if not a.has("pessoas"): trava = "Já há uma mostra desta obra no calendário."
		elif a.iso == iso and m.semana < a.data + 52: trava = "Aguarde até %s para voltar a essa praça." % m.data_curta(a.data + 52)
	var c: Array = CIRCUITOS[circuito]
	var lugares: int = c[1] * c[2]
	var preco := Bilheteria.preco_ingresso(m.ano_f()) * (0.25 + 0.75 * Banco.custo_pais(iso))
	var ingresso: float = preco * [0.7, 1.1, 1.3][programa] / 1e6
	var custo: float = lugares * preco / 1e6 * (c[3] + [0.0, 0.08, 0.11][programa])
	var casa: float = custo * (1.0 - f.socio.parte)
	var repasse: float = ingresso * 0.65 * (1.0 - Producao.percentual(f) / 100.0)
	var liquido: float = repasse * (1.0 - f.socio.fica)
	var afinidade := clampf(float(f.por_pais.get(iso, 0.0)) / maxf(0.000001, f.bilheteria * m.fatia(iso)), 0, 2)
	var gosto: float = [f.publico_nota, f.critica, (f.publico_nota + f.critica) * 0.5][programa]
	var memoria := minf(0.12, ano * 0.009) + (0.09 if ano > 0 and ano % 5 == 0 else 0.0)
	var apelo: float = (gosto - 35.0) / 68.0 + afinidade * 0.085 + memoria + minf(0.10, f.premios.size() * 0.02)
	apelo += [0.10, 0.01, 0.06][programa] - c[4] + minf(0.13, sqrt(m.fatia(iso)) * 0.38)
	if Diretoria.pessoa(m, "imprensa"): apelo += 0.04
	if not trava and casa > m.estudio.caixa - m.comprometido(): trava = "O caixa livre não cobre a reserva."
	var publico := clampf(apelo, 0.05, 0.96)
	var erro := 0.09 if Diretoria.pessoa(m, "distribuicao") else 0.18
	return {"filme": f.id, "inicio": m.semana, "data": m.semana + 2 + circuito, "iso": iso, "circuito": circuito, "programa": programa,
		"custo": custo, "casa": casa, "repasse": repasse, "liquido": liquido, "publico": publico, "erro": erro, "lugares": lugares,
		"minimo": roundi(lugares * maxf(0.0, publico - erro)), "maximo": roundi(lugares * minf(1.0, publico + erro)),
		"equilibrio": ceili(casa / maxf(1e-12, liquido)), "trava": trava, "anos": ano, "afinidade": afinidade}


static func reservar(m: Mundo, p: Dictionary) -> String:
	var f: Dictionary = m.filmes.get(p.get("filme", ""), {})
	if not f or p.get("inicio", -1) != m.semana: return "Atualize a proposta."
	var a := plano(m, f, p.iso, p.circuito, p.programa)
	if not a: return "A sessão ficou indisponível."
	if a.trava: return a.trava
	if a != p: return "O plano mudou. Confira os valores antes de assinar."
	m.paga_filme(f, a.custo)
	f.get_or_add("mostras", []).push_front(a)
	m.diretoria.get_or_add("sessoes", []).append(f.id)
	m.diretoria.direitos.append({"filme": f.id, "titulo": f.titulo, "iso": a.iso, "midia": "mostra", "nome": "Mostra de repertório",
		"exclusiva": false, "inicio": m.semana, "fim": a.data, "dur": a.data - m.semana + 1, "valor": 0.0, "pre": false})
	Diretoria.registrar(m, "Mostra", "%s · reserva de %s em %s para %s." % [f.titulo, m.dinheiro(a.casa), Banco.pais(a.iso), m.data_curta(a.data)], f.id)
	return ""


static func semana(m: Mundo) -> void:
	for id in m.diretoria.get("sessoes", []).duplicate():
		var f: Dictionary = m.filmes.get(id, {})
		var a: Dictionary = f.mostras[0] if f.get("mostras", []) else {}
		if a and not a.has("pessoas") and m.semana < a.data: continue
		m.diretoria.sessoes.erase(id)
		if not a or a.has("pessoas") or f.get("empresa_anterior", false): continue
		a.pessoas = roundi(a.lugares * clampf(a.publico + m.rng.randf_range(-a.erro, a.erro), 0, 1))
		a.recebido = a.pessoas * a.liquido
		m.recebe_filme(f, a.pessoas * a.repasse)
		a.saldo = a.recebido - a.casa
		a.fas = roundi(a.pessoas * [0.04, 0.09, 0.06][a.programa] * f.publico_nota / 100.0)
		m.estudio.seguidores += a.fas
		var txt := "%s voltou à tela %s. Foram %d espectadores e %s de resultado para a casa." % [f.titulo, Banco.no_pais(a.iso), a.pessoas, m.dinheiro(a.saldo)]
		Diretoria.registrar(m, "Mostra", txt, f.id)
		m.noticia("estudio", txt, f.id)
