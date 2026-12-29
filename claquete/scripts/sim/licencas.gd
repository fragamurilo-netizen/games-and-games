class_name Licencas
extends RefCounted
## A chave de um direito contém obra, meio, praça e vigência. * significa o pacote inteiro.

static func disponivel(m: Mundo, f: Dictionary, iso: String, midia: String, exclusiva: bool) -> String:
	if f.fase not in ["catalogo", "pos", "pronto"]: return "Aguarde a pós-produção."
	if not m.filmes.has(f.id) or f.get("empresa_anterior", false): return "A obra não pertence mais à produtora."
	if f.get("reserva_festival", 0) > m.semana: return "Estreia reservada para o festival. Retire a inscrição ou aguarde a exibição."
	for a in m.diretoria.direitos:
		if a.filme != f.id or a.fim < m.semana: continue
		if iso != "*" and a.iso != "*" and iso != a.iso: continue
		if midia != "*" and a.midia != "*" and midia != a.midia: continue
		if exclusiva or a.exclusiva or (a.iso == iso and a.midia == midia):
			return "Já há contrato para essa janela até %s." % m.data_curta(a.fim)
	if f.get("janela", "") != "" and not f.get("gestao_direitos", false): return "Acordo de catálogo anterior a esta versão."
	return ""


static func oferta(m: Mundo, f: Dictionary, iso: String, midia: String, dur: int, exc: bool) -> Dictionary:
	var epocas := m.valor_janelas(f)
	if not epocas.has(midia) or dur not in [26, 52, 104, 208] or (iso != "*" and not Banco.paises.has(iso)): return {}
	var pre: bool = f.fase in ["pos", "pronto"]
	var base := float(epocas[midia][1])
	var custo := Producao.custo_total(f)
	if pre: base = maxf(base, custo * 0.025)
	var idade := maxi(0, m.semana - f.lancado) if f.lancado >= 0 else 0
	var alcance := 1.0
	if iso != "*":
		alcance = clampf(m.fatia(iso) * 0.6 + float(f.por_pais.get(iso, 0.0)) / maxf(f.bilheteria, 0.00001) * 0.4, 0.0001, 1.0)
	var vigor := clampf((1.0 + 0.04 * mini(6, f.premios.size())) / (1.0 + idade / 300.0), 0.08, 1.35)
	var valor := base * alcance * vigor * sqrt(dur / 104.0) * (1.0 if exc else 0.6) * (0.75 if pre else 1.0)
	if f.get("restauro", {}).get("entregue", false):
		# Uma nova cópia aumenta o interesse por dois anos, sem revogar cessões anteriores.
		valor *= 1.0 + 0.6 * clampf(1.0 - (m.semana - f.restauro.pronta) / 104.0, 0, 1)
	if Diretoria.pessoa(m, "juridico"): valor *= 1.06
	if Diretoria.pessoa(m, "distribuicao"): valor *= 1.04
	var trava := disponivel(m, f, iso, midia, exc)
	return {"filme": f.id, "titulo": f.titulo, "midia": midia, "nome": epocas[midia][0], "iso": iso, "exclusiva": exc,
		"inicio": m.semana, "fim": m.semana + dur - 1, "dur": dur, "valor": valor, "pre": pre, "trava": trava}


static func assinar(m: Mundo, f: Dictionary, o: Dictionary) -> String:
	if o.is_empty() or f.id != o.filme or o.inicio != m.semana: return "Atualize a oferta."
	var novo := oferta(m, f, o.iso, o.midia, o.dur, o.exclusiva)
	if not novo: return "Oferta indisponível."
	if novo.trava: return novo.trava
	if novo.valor <= 0: return "A compradora retirou a proposta."
	f.gestao_direitos = true
	m.diretoria.direitos.append(novo)
	m.recebe_filme(f, novo.valor)
	if novo.midia == "streaming":
		var l := Plataformas.leilao(m, f, novo.valor, 6).filter(func(x): return novo.iso == "*" or Plataformas.dados(x.id).quer != "casa" or Plataformas.dados(x.id).iso == novo.iso)
		if l:
			Plataformas.entra(m, f, l[0].id, novo.dur, novo.valor, false, 0 if f.lancado >= 0 else 12)
			novo.servico = l[0].id
	Diretoria.registrar(m, "Pré-venda" if novo.pre else "Licença", "%s · %s em %s, %s por %d semanas." % [f.titulo, novo.nome, "todo o mundo" if novo.iso == "*" else Banco.pais(novo.iso), m.dinheiro(novo.valor), novo.dur], f.id)
	return "Licença registrada até %s." % m.data_curta(novo.fim)


static func lote(m: Mundo, f: Dictionary, valor: float, dur: int, nome: String) -> void:
	f.gestao_direitos = true
	m.diretoria.direitos.append({"filme": f.id, "titulo": f.titulo, "midia": "*", "nome": nome, "iso": "*", "exclusiva": true, "valor": valor,
		"inicio": m.semana, "fim": m.semana + dur - 1, "dur": dur, "pre": false})
	Diretoria.registrar(m, "Catálogo", "%s · %s, %s por %d semanas." % [f.titulo, nome, m.dinheiro(valor), dur], f.id)


static func csv(m: Mundo, destino := "user://anuario.csv") -> int:
	var a := FileAccess.open(destino, FileAccess.WRITE)
	if not a: return FileAccess.get_open_error()
	a.store_csv_line(["Empresa", "Produção", "Situação", "Estreia", "Custo da casa (USD)", "Bilheteria (USD)", "Recebido (USD)", "Resultado (USD)", "Ingressos", "Crítica", "Público", "Prêmios", "Valor bruto das licenças (USD)"], ";")
	for f in m.filmes.values():
		var lic := 0.0
		for l in m.diretoria.direitos:
			if l.filme == f.id: lic += l.valor
		a.store_csv_line([_texto(f.get("marca", {}).get("nome", m.estudio.nome)), _texto(f.titulo), Producao.NOME_FASE[f.fase], m.data_curta(f.lancado) if f.lancado >= 0 else "",
			str(roundi(f.gasto * 1e6)), str(roundi(f.bilheteria * 1e6)), str(roundi(f.receita * 1e6)), str(roundi(m.lucro(f) * 1e6)), str(roundi(f.ingressos * 1e6)), str(roundi(f.critica)), str(roundi(f.publico_nota)), str(f.premios.size()), str(roundi(lic * 1e6))], ";")
	a.flush()
	var e := a.get_error()
	a.close()
	return e


static func _texto(t: String) -> String:
	return "'" + t if t.strip_edges().left(1) in ["=", "+", "-", "@"] else t


## A nova edição trabalha sobre uma cópia da receita visual. A lata de estreia fica intacta.
static func restauro(m: Mundo, f: Dictionary) -> Dictionary:
	if f.fase != "catalogo" or f.get("empresa_anterior", false) or not f.get("copia", {}): return {}
	var anos := int((m.semana - f.lancado) / 52)
	if anos < 5 or f.has("restauro"): return {}
	var valor: float = (0.02 + 0.0025 * f.copia.cortes.size()) * Diretoria.escala(m)
	var prazo := 6 if Diretoria.pessoa(m, "montagem") else 10
	return {"anos": anos, "valor": valor, "casa": valor * (1.0 - float(f.socio.parte)), "semanas": prazo}


static func restaurar(m: Mundo, f: Dictionary) -> String:
	var d := restauro(m, f)
	if not d: return "A obra ainda não está disponível para restauração."
	if d.casa > m.estudio.caixa - m.comprometido(): return "O caixa disponível não cobre a restauração."
	m.paga_filme(f, d.valor)
	f.restauro = {"inicio": m.semana, "pronta": m.semana + d.semanas, "custo": d.casa, "entregue": false, "anos": d.anos}
	Diretoria.registrar(m, "Arquivo", "%s · restauro autorizado por %s." % [f.titulo, m.dinheiro(d.casa)], f.id)
	return "A nova cópia chega em " + Mundo.semanas_txt(d.semanas) + "."


static func semana(m: Mundo) -> void:
	for f in m.filmes.values():
		var r: Dictionary = f.get("restauro", {})
		if not r or r.entregue or r.pronta > m.semana or f.get("empresa_anterior", false): continue
		r.entregue = true
		r.sessao = f.copia.duplicate(true)
		r.sessao.restauro = m.ano()
		var cartela := Trailer._corte("cartela", 3.0, "abre", {"txt": "Cópia restaurada", "sub": "%s · %d" % [m.estudio.nome, m.ano()]})
		r.sessao.cortes.push_front(cartela)
		r.sessao.seg += 3.0
		for cap in r.sessao.capitulos: cap[0] += 1
		m.noticia("estudio", "%s ganha cópia restaurada %d anos depois da estreia." % [f.titulo, r.anos], f.id)
		Diretoria.registrar(m, "Arquivo", "%s voltou à mesa de licenças. A versão de estreia foi preservada." % f.titulo, f.id)
		if m.ano() >= 1995: m.postar("Clube da Última Sessão", "A cópia restaurada de %s merece uma sessão no cinema do bairro." % f.titulo, f.id, int(f.publico_nota * 6), 14, "bom")
