class_name Bilheteria
extends RefCounted
## Estreia e carreira nas salas, semana a semana e país a país. Valores em milhões de dólares da época.

const ALCANCES := {"casa": ["Um só país", 0.0, 0], "lingua": ["Países da mesma língua", 0.25, 0], "principais": ["Vinte maiores mercados", 0.9, 25], "mundo": ["Mundo inteiro", 2.2, 40]}
const GANCHOS := {"historia": ["A história", "O trailer conta uma premissa irresistível."], "elenco": ["O elenco", "Os nomes vêm antes de tudo."], "espetaculo": ["O espetáculo", "As maiores imagens, em três minutos."],
	"misterio": ["O mistério", "Mostra pouco e deixa a pergunta no ar."], "critica": ["Os elogios", "Frases de críticos e louros de festival."]}


static func temporada(semana_do_ano: int) -> Dictionary:
	for t in Banco.mercado.temporadas:
		if semana_do_ano >= int(t.de) and semana_do_ano <= int(t.ate):
			return t
	return Banco.mercado.temporadas[0]


## Crises, guerras e pandemia: o que as salas perdem naquele país e momento.
static func choque(ano: float, iso: String) -> float:
	var v := 1.0
	for c in Banco.mercado.choques:
		if ano >= float(c.de) and ano < float(c.ate) and (not c.has("paises") or iso in c.paises): v *= float(c.mult)
	return v


static func canais(m: Mundo) -> Array:
	return Banco.mercado.canais.keys().filter(func(c): return m.ano() >= int(Banco.mercado.canais[c].desde) and m.ano() <= int(Banco.mercado.canais[c].ate))


## Força do gancho escolhido para a campanha, de 0,8 a 1,25.
static func forca_gancho(m: Mundo, f: Dictionary) -> float:
	var v := 50.0
	match f.gancho_campanha:
		"historia": v = f.partes.comercial * 0.6 + f.partes.original * 0.4
		"elenco": v = estrela(m, f) * 118.0
		"espetaculo": v = f.comp.get("efeitos", 50.0) * 0.5 + f.comp.get("arte", 50.0) * 0.5 - (0.0 if float(Banco.generos[f.genero].orc) > 60 else 22.0)
		"misterio": v = f.partes.original * 0.7 + (26.0 if f.genero in ["suspense", "terror", "ficcao", "policial"] else 6.0)
		"critica": v = f.critica + 4.0 * f.premios.size() - 8.0
	return clampf(0.72 + v / 170.0, 0.78, 1.28)


## Quanto cada dólar rende naquele canal, para este filme e esta época.
static func rende(m: Mundo, f: Dictionary, canal: String) -> float:
	var c: Dictionary = Banco.mercado.canais[canal]
	var v := (1.25 if f.genero in c.bom else 0.82) * Banco.entre(c.forca, m.ano_f())
	if canal == "turne_elenco": v *= 0.45 + estrela(m, f)
	if canal in ["trailer", "tv", "digital"]: v *= Trailer.peso(f) if canal == "trailer" else lerpf(1.0, Trailer.peso(f), 0.4)
	if canal == "cartazes": v *= 0.7 + f.capa_nota / 130.0
	return v


## Quanto do público sabe que o filme existe, de 0 a 1.
static func conhecimento(m: Mundo, f: Dictionary) -> float:
	var efetivo := 0.0
	for canal in f.marketing: efetivo += maxf(0.0, f.marketing[canal]) / m.indice() * rende(m, f, canal)
	efetivo *= (1.0 + 0.08 * (m.nivel("marketing") - 1)) * (1.0 + Vivencia.efeito(m, "campanha")) * forca_gancho(m, f) * (0.9 + f.capa_nota / 420.0)
	# Estreia pequena fala com um público definido: cada dólar rende mais, com teto menor. Mercado de casa custa menos.
	efetivo *= float(Banco.mercado.estreias[f.estreia].foco) / sqrt(maxf(0.012, _fatia_praca(m, f, f.alcance)))
	# A lembrança altera a descoberta uma única vez, limitada a 5%.
	var lembranca := float(f.lembranca) if f.has("lembranca") else float(Nomes.avalia(m, f.titulo, f).v)
	efetivo *= clampf(1.0 + (lembranca - 60.0) * 0.0014, 0.95, 1.05)
	var tr := Trailer.publicado(f)
	if tr.has("conversao"): efetivo *= clampf(0.94 + tr.conversao * 0.65, 0.94, 1.11)
	return clampf(0.05 + 0.95 * (1.0 - exp(-pow(efetivo, 0.8) / 16.0)) + f.hype / 300.0 + Selo.empurrao(m, f), 0.02, 1.0)


## Força do elenco para levar gente ao cinema, de 0 a 1. Com país, usa a fama que cada um tem ali.
static func estrela(m: Mundo, f: Dictionary, iso := "") -> float:
	var s := 0.0
	var peso := 0.0
	for p in f.papeis:
		if p.ator == "": continue
		var fama := m.fama(p.ator) if iso == "" else m.fama_em(p.ator, iso)
		s += pow(fama / 100.0, 2.4) * p.peso * (1.12 if p.get("nome_cartaz", false) else 1.0)
		peso += p.peso
	var e := s / maxf(0.01, peso)
	var d: String = f.equipe.direcao.id
	if d != "": e = e * 0.85 + pow((m.fama(d) if iso == "" else m.fama_em(d, iso)) / 100.0, 2.4) * 0.15
	return clampf(e, 0.0, 1.0)


## Filme em outra língua precisa de motivo para viajar: crítica, prêmio, astro e prestígio.
static func projecao(m: Mundo, f: Dictionary) -> float:
	return clampf((f.critica - 58.0) / 70.0 + m.estudio.prestigio / 300.0 + estrela(m, f) * 0.35 + f.premios.size() * 0.08 + (float(Banco.generos[f.genero].exporta) - 0.8) * 0.4, 0.04, 0.9)


## Um distribuidor pequeno perde espaço se emplacar muitas estreias simultâneas.
## Não afeta a praça de origem nem as praças com contrato, parceiro ou filial.
static func sobrecarga(m: Mundo, f: Dictionary, data: int) -> float:
	var custo := float(f.orcamento) / m.indice()
	var rede := 2.0 + minf(3.0, custo / 30.0) + (1.0 if Diretoria.pessoa(m, "distribuicao") else 0.0)
	var titulos := 0
	for x in m.filmes.values():
		if x.id == f.id or x.get("empresa_anterior", false) or x.fase == "cancelado" or x.get("alcance", "") not in ["mundo", "principais"]: continue
		if x.data >= 0 and x.data > data - 52 and x.data <= data: titulos += 1
	return clampf((titulos + 1.0 - rede) / 4.0, 0.0, 1.0) * 0.52 * smoothstep(1974, 1990, m.ano_f())


## Fora da rede própria, o pacote de entrega disputa espaço com os
## distribuidores locais. Uma pré-venda ou coprodução dá acesso direto.
static func acesso(m: Mundo, f: Dictionary, iso: String) -> float:
	if Sedes.presente(m, iso) or f.socio.iso == iso or iso in f.get("vendas", []): return 1.0
	# Uma circulação dirigida não exige a infraestrutura de um lançamento simultâneo.
	if f.get("alcance", "mundo") in ["casa", "lingua"]: return 1.0
	# O custo de entrega acompanha o tamanho da produção em dólares da época.
	# A verba publicitária já afeta o conhecimento, não entra uma segunda vez.
	var escala := clampf(float(f.orcamento) / (65.0 * m.indice()), 0.0, 1.0)
	var v := 0.25 + 0.75 * sqrt(escala)
	if Banco.paises[iso].get("lingua", "") == f.lingua or f.formato == "mudo": v += 0.24
	if Diretoria.pessoa(m, "distribuicao"): v += 0.13
	# Cópias em rodízio para micro-orçamentos e lançamentos antes da estreia simultânea.
	var intensidade := smoothstep(1974.0, 1990.0, m.ano_f()) * smoothstep(2.0, 10.0, float(f.orcamento) / m.indice())
	return lerpf(1.0, minf(1.0, v), intensidade) * (1.0 - f.get("sobrecarga", 0.0))


static func afinidade(m: Mundo, f: Dictionary, iso: String) -> float:
	var casa: String = m.estudio.pais
	var p: Dictionary = Banco.paises[iso]
	var exp_: float = Banco.generos[f.genero].exporta
	var a := 0.0
	# Quanto menor o mercado, mais o filme de casa pesa diante do importado.
	if iso == casa: a = clampf(1.55 * pow(0.265 / maxf(0.0008, m.fatia(iso)), 0.7), 1.55, 15.0) * {"GB": 0.72, "CN": 1.2}.get(iso, 1.0) * (1.0 if iso == "US" else Banco.entre(Banco.mercado.cinema_de_casa, m.ano_f()))
	elif f.formato == "mudo": a = 0.62
	elif p.get("lingua", "") == f.lingua: a = 1.15
	elif f.lingua == "en": a = 0.62 + 0.36 * exp_
	else: a = (0.07 + 0.62 * projecao(m, f)) * exp_
	if casa != "US" and iso != casa and f.lingua == "en": a *= 0.55 + 0.45 * clampf(m.estudio.prestigio / 60.0 + estrela(m, f) * 0.6, 0.0, 1.0)
	# Uma praça de cada vez. O lançamento local de uma produção pequena
	# concentra a equipe em sessões e entrevistas com a comunidade.
	if iso == casa and f.get("alcance", "") == "casa":
		var local := 1.0 - smoothstep(1.0, 5.0, float(f.orcamento) / m.indice())
		a *= 1.0 + 0.60 * local
		if m.estudio.porte == "independente" and f.get("estreia", "") in ["limitado", "turne"]:
			a *= 1.0 + 0.22 * (1.0 - smoothstep(1.0, 4.5, float(f.orcamento) / m.indice()))
	# Cota de tela no Brasil: lei obrigava as salas a passar filme nacional, com peso maior entre 1946 e 1990.
	if iso == "BR" and casa == "BR": a *= 1.0 + 0.3 * smoothstep(1939.0, 1947.0, m.ano_f()) * (1.0 - smoothstep(1986.0, 1992.0, m.ano_f()))
	a *= float(p.get("gosta", {}).get(f.genero, 1.0))
	if f.locais.any(func(l): return Banco.locacao(l).iso == iso): a *= 1.12
	if iso != casa and f.socio.iso == iso: a *= 1.35
	if iso in f.get("vendas", []): a *= 1.12
	if iso != casa: a *= 1.05 if Sedes.presente(m, iso) else acesso(m, f, iso)
	if f.has("adulto"): a *= Censura.porta(m, f, iso)
	for x in Banco.mercado.fechados:
		if x.pais == iso and iso != casa and m.ano() >= int(x.de) and m.ano() < int(x.ate): a *= float(x.mult)
	return a


## Parte do mercado mundial que a distribuição alcança, de 0 a 1.
static func _fatia_praca(m: Mundo, f: Dictionary, alcance: String) -> float:
	if alcance == "mundo": return 1.0
	if alcance == "casa": return m.fatia(f.get("mercado_estreia", m.estudio.pais))
	var g := {"alcance": alcance, "lingua": f.lingua}
	var t := 0.0
	for iso in praca(m, g): t += m.fatia(iso)
	return t


## Em circuitos amplos, cópias, legendas e entrega também crescem com a
## escala da produção. Sessões locais pequenas mantêm só a tarifa básica.
static func operacao(m: Mundo, f: Dictionary, estreia: String, alcance: String) -> float:
	var escala := maxf(0.0, Producao.custo_total(f) - 4.0 * m.indice())
	var taxa: float = {"massivo": 0.14, "amplo": 0.08, "turne": 0.04}.get(estreia, 0.0)
	var entrega := escala * taxa * sqrt(tamanho_praca(m, f, alcance))
	if alcance in ["principais", "mundo"]:
		var territorios := 1.0 if alcance == "mundo" else 0.70
		var copias: float = {"massivo": 12.0, "amplo": 7.0, "turne": 1.5}.get(estreia, 0.4)
		# Menos cópias eram necessárias na circulação escalonada. Um circuito
		# pequeno também pode fazer sua tiragem de acordo com a verba do filme.
		var tiragem := clampf(Producao.custo_total(f) / (30.0 * m.indice()), 0.04, 1.0)
		var simultaneo := smoothstep(1974.0, 1990.0, m.ano_f())
		entrega += m.indice() * territorios * copias * tiragem * simultaneo * (0.8 if Diretoria.pessoa(m, "distribuicao") else 1.0)
	return entrega


## Custo e capacidade de um lançamento crescem com o tamanho da praça.
static func tamanho_praca(m: Mundo, f: Dictionary, alcance: String) -> float:
	return minf(1.0, 0.02 + 1.35 * _fatia_praca(m, f, alcance))


## Poucas salas lotam: a semana de estreia não passa da capacidade do circuito.
static func _cabe(m: Mundo, f: Dictionary, renda: float) -> float:
	var teto: float = float(Banco.mercado.estreias[f.estreia].cabe) * m.indice() * tamanho_praca(m, f, f.alcance)
	return teto * (1.0 - exp(-renda / teto))


## Países em que o filme abre, conforme a distribuição escolhida.
static func praca(m: Mundo, f: Dictionary) -> Array:
	var fat := Banco.fatias(m.ano())
	var isos: Array = fat.keys().filter(func(i): return fat[i] > 0.0002)
	match f.alcance:
		"casa": return [f.get("mercado_estreia", m.estudio.pais)]
		"lingua": return isos.filter(func(i): return i == m.estudio.pais or Banco.paises[i].lingua == f.lingua)
		"principais":
			isos.sort_custom(func(a, b): return fat[a] > fat[b])
			var v := isos.slice(0, 20)
			if m.estudio.pais not in v: v.append(m.estudio.pais)
			return v
	return isos


## Público possível no mundo se todos soubessem do filme e todos os países fossem iguais.
static func potencial(m: Mundo, f: Dictionary) -> float:
	var g: Dictionary = Banco.generos[f.genero]
	var alcance := float(g.alcance)
	if f.genero2 != "": alcance = alcance * 0.85 + float(Banco.generos[f.genero2].alcance) * 0.15
	var escala := clampf(pow(f.orcamento / orc_mundial(m, f), 0.34), 0.3, 1.45)
	var apelo: float = 0.12 + pow((f.partes.comercial * 0.38 + f.publico_nota * 0.62) / 100.0, 1.5) * 1.42
	var astro := 0.6 + estrela(m, f) * 0.8
	var franquia: float = Franquias.apelo(m, f).x
	var fm: Dictionary = Banco.mercado.formatos[f.formato]
	var formato := Banco.entre(fm.alcance, m.ano_f())
	if fm.has("bom") and f.genero not in fm.bom: formato = 1.0
	if f.tecnica != "live": formato *= 1.22 if f.publico in ["livre", "12"] else 0.7
	return alcance * m.indice() * escala * apelo * astro * franquia * formato * m.demanda[f.genero] * float(Banco.roteiros.publicos[f.publico].alcance) * (0.86 + f.capa_nota / 420.0) * f.acaso * Banco.entre(Banco.mercado.frequencia, m.ano_f()) * Censura.apelo(m, f)


## O tamanho que o público compara é o do valor na tela, não o preço local: filmar barato em outro país rende mais imagem.
static func orc_mundial(m: Mundo, f: Dictionary) -> float:
	return maxf(0.0001, Producao.orc_ideal(m, f))


static func concorrencia(m: Mundo, f: Dictionary, semana: int) -> float:
	var pressao := 0.0
	for o in Rivais.proximos(m, semana, 2):
		if o.id == f.id: continue
		if f.alcance == "casa" and o.pais != f.get("mercado_estreia", m.estudio.pais) and o.pais != "US": continue
		var forca := clampf(o.get("escala", o.get("custo", 0.0)) / m.indice() / 125.0, 0.0, 1.3)
		pressao += forca * (0.3 if o.genero == f.genero else 0.13) * (1.0 if o.semana_abs <= semana else 0.55)
	return 1.0 / (1.0 + pressao)


static func estrear(m: Mundo, f: Dictionary) -> void:
	var e: Dictionary = Banco.mercado.estreias[f.estreia]
	f.sobrecarga = sobrecarga(m, f, m.semana)
	f.potencial = potencial(m, f)
	f.con = conhecimento(m, f)
	var t := calendario(f, m.semana % 52)
	f.conc = concorrencia(m, f, m.semana)
	# A concorrência acima é só uma projeção. Na simulação a grade será
	# disputada uma vez, em cada mercado que de fato recebeu o filme.
	f.abertura_forca = f.potencial * f.con * float(e.teto) * t
	f.origem_salas = m.estudio.pais
	f.pracas = {}
	var est := maxf(0.05, estrela(m, f))
	var fat := Banco.fatias(m.ano())
	var soma := 0.0
	for iso in praca(m, f):
		var local := estrela(m, f, iso) / est
		var v: float = fat[iso] * afinidade(m, f, iso) * clampf(0.55 + 0.45 * local, 0.7, 1.7)
		if v > 0.00004:
			f.pracas[iso] = v
			soma += v
	if soma > 0.0: f.abertura_forca = _cabe(m, f, f.abertura_forca * soma) / soma
	f.cartaz_semana = 0
	f.salas = int(e.salas)
	f.bilheteria = 0.0
	f.receita_salas = 0.0
	f.por_pais = {}
	f.semanas_bil = []
	f.fase = "cartaz"


## O que o estúdio enxerga da recepção antes da estreia: a leitura da casa, com erro que a sessão-teste diminui.
static func leitura(m: Mundo, f: Dictionary) -> Dictionary:
	var margem := (13.0 - 1.6 * m.nivel("marketing")) * (0.35 if not f.testado.is_empty() else 1.0)
	var h := hash(f.id + f.titulo)
	var e1 := (absi(h) % 1000) / 500.0 - 1.0
	var e2 := (absi(h / 1000) % 1000) / 500.0 - 1.0
	return {"publico": clampf(f.publico_nota + e1 * margem * 0.8, 5, 98), "critica": clampf(f.critica + e2 * margem * 0.8, 5, 98), "margem": margem}


## Projeção da carreira com um plano de lançamento. Serve à mesa de estreia e ao robô de equilíbrio.
static func prever(m: Mundo, f: Dictionary, data: int, estreia: String, plano: Dictionary, alcance: String, gancho := "historia", visto := {}, cotacoes := {}) -> Dictionary:
	var g := f.duplicate(false)
	if visto.is_empty(): visto = leitura(m, f)
	g.merge({"critica": visto.critica, "publico_nota": visto.publico, "marketing": plano, "estreia": estreia, "alcance": alcance, "gancho_campanha": gancho, "acaso": 1.0}, true)
	# Durante uma comparação, o elenco e as praças são os mesmos em todas
	# as opções de campanha. Não guardamos a cotação além dessa chamada.
	if not cotacoes.has(alcance):
		g.sobrecarga = sobrecarga(m, g, data)
		var fat := Banco.fatias(m.ano())
		var est := maxf(0.05, estrela(m, g))
		var total := 0.0
		var repasse := 0.0
		var mercados := {}
		for iso in praca(m, g):
			var v: float = fat[iso] * afinidade(m, g, iso) * clampf(0.55 + 0.45 * estrela(m, g, iso) / est, 0.7, 1.7) * choque(m.ano_f(), iso)
			mercados[iso] = v
			total += v
			repasse += v * (0.52 + 0.1 * (1.0 - smoothstep(1948.0, 1975.0, m.ano_f())) if iso == m.estudio.pais else Exibicao.repasse(iso, "", 0))
		cotacoes[alcance] = [total, repasse, mercados, concorrencia(m, g, data)]
	var soma: float = cotacoes[alcance][0]
	var parte: float = cotacoes[alcance][1]
	var por: Dictionary = cotacoes[alcance][2]
	var con := conhecimento(m, g)
	var ab: float = potencial(m, g) * con * float(Banco.mercado.estreias[estreia].teto) * calendario(f, data % 52) * cotacoes[alcance][3] * (1.0 if m.ano() >= 1975 else 0.62)
	var hora: Array = Rivais.Circuito.HORAS[g.get("horario", "normal")]
	ab *= pow(float(g.get("preco_rel", 1.0)) * hora[1], -0.27)
	ab *= Rivais.Circuito.horario(g)
	if g.has("janela_dias"): ab *= lerpf(1.0, Exibicao.grade(m, g, 0), 0.7)
	if soma > 0.0: ab = _cabe(m, g, ab * soma) / soma
	var retem := retencao(m, g)
	var mult := 0.0
	for k in (18 if m.ano() >= 1985 else 30):
		var w := pow(retem, k) * (1.0 - 0.012 * k)
		if k > 0 and k >= Exibicao.semana_digital(m, g): w *= 0.55
		mult += w
		if k >= 3 and w < 0.03: break
	g.bilheteria = ab * soma * mult
	var depois := 0.0
	var js := m.valor_janelas(g)
	for k in js: depois += js[k][1]
	depois += Exibicao.digital_total(m, g, ab * soma)
	var custo := m.custo_lancamento(f, plano, estreia, alcance)
	var volta: float = ab * parte * mult * (1.0 - Producao.percentual(f) / 100.0) * (1.0 - f.socio.fica)
	depois *= 1.0 - float(f.socio.fica)
	custo *= 1.0 - float(f.socio.parte)
	return {"con": con, "abertura": ab * soma, "total": g.bilheteria, "volta": volta, "janelas": depois, "custo": custo, "saldo": volta + depois * 1.1 - custo, "por": por, "margem": 0.16 + visto.margem / 38.0}


## O plano que o setor de marketing sugere: a melhor projeção entre circuitos, praças e verbas que cabem no bolso.
static func melhor_plano(m: Mundo, f: Dictionary, data: int, bolso: float, visto := {}) -> Dictionary:
	var bons := canais(m)
	bons.sort_custom(func(a, b): return rende(m, f, a) > rende(m, f, b))
	bons = bons.slice(0, 2)
	if visto.is_empty(): visto = leitura(m, f)
	var base := Producao.custo_total(f)
	var melhor := {}
	var cotacoes := {}
	var copia := f.merged({"lembranca": Nomes.avalia(m, f.titulo, f).v}, true)
	for est in Banco.mercado.estreias:
		var e: Dictionary = Banco.mercado.estreias[est]
		if m.ano() < int(e.desde) or m.ano() > int(e.ate): continue
		for alc in ALCANCES:
			if m.estudio.prestigio < ALCANCES[alc][2]: continue
			for k in [0.08, 0.2, 0.42, 0.75]:
				var plano := {}
				for c in bons: plano[c] = snappedf(base * k / bons.size(), 0.0001)
				if m.custo_lancamento(f, plano, est, alc) * (1.0 - f.socio.parte) > bolso: continue
				var p := prever(m, copia, data, est, plano, alc, "historia", visto, cotacoes)
				if melhor.is_empty() or p.saldo > melhor.saldo:
					melhor = p
					melhor.merge({"estreia": est, "alcance": alc, "plano": plano, "verba": k})
	return melhor


## Quanto a época do ano ajuda este filme.
static func calendario(f: Dictionary, sem: int) -> float:
	var t := float(temporada(sem).mult)
	if f.genero == "terror" and sem >= 39 and sem <= 43: t *= 1.3
	if f.genero in ["fantasia", "aventura", "musical"] and sem >= 46: t *= 1.08
	return t


## Fração do público que volta a encher a sala na semana seguinte.
static func retencao(m: Mundo, f: Dictionary) -> float:
	var p := minf(0.9, pernas(f) + Selo.pernas(m, f))
	return p if m.ano() >= 1975 else lerpf(p, 0.86, 0.35)   # antes da estreia em massa os filmes rodavam meses


static func pernas(f: Dictionary) -> float:
	var boca: float = (f.publico_nota * 0.7 + f.critica * 0.3 - 58.0) / 100.0 + Tomate.conversa(f)
	return clampf(float(Banco.generos[f.genero].pernas) + boca * 0.52 + float(Banco.mercado.estreias[f.estreia].pernas), 0.2, 0.88)


## Separa cada desconto sobre os ingressos. O repasse abaixo já vem
## líquido de exibição, distribuição e imposto modelado. Mundo desconta
## participações e coprodução uma única vez, na entrada efetiva do caixa.
static func semana(m: Mundo, f: Dictionary) -> float:
	var bruto := 0.0
	var repasse := 0.0
	var ingressos := 0.0
	var sessoes := 0
	var locais := {}
	var exibidor := 0.0
	var casa: String = f.get("origem_salas", m.estudio.pais)
	for iso in f.get("em_sala", {}):
		var sala: Dictionary = f.em_sala[iso]
		f.por_pais[iso] = f.por_pais.get(iso, 0.0) + sala.bruta
		bruto += sala.bruta
		ingressos += sala.ingressos
		sessoes += sala.sessoes
		var parte := Exibicao.repasse(iso, casa, int(f.cartaz_semana), m.ano_f())
		var regra := Regras.f(m, "salas")
		if regra != 1.0: parte = minf(parte * regra, 0.92 if iso == casa else 0.52)
		repasse += sala.bruta * parte
		exibidor += sala.bruta * (0.95 - parte if iso == casa else 0.45)
		locais[iso] = [sala.sessoes, sala.ingressos, sala.bruta]
	var imposto := bruto * 0.03
	var distribuicao := bruto - repasse - exibidor - imposto
	var participacoes := repasse * Producao.percentual(f) / 100.0
	var socio: float = (repasse - participacoes) * f.socio.fica
	var caixa := repasse - participacoes - socio
	f.ingressos += ingressos
	f.bilheteria += bruto
	f.receita_salas += repasse
	f.semanas_bil.append(bruto)
	f.salas = ceili(float(sessoes) / Rivais.Circuito.POR_SALA)
	f.get_or_add("extrato_salas", []).append({"semana": m.semana, "bruta": bruto, "exibidor": exibidor,
		"distribuicao": distribuicao, "imposto": imposto, "participacoes": participacoes, "coproducao": socio,
		"caixa": caixa, "sessoes": sessoes, "salas": f.salas, "ingressos": ingressos,
		"ocupacao": ingressos * 1000000.0 / maxf(1, sessoes * Rivais.Circuito.LUGARES), "locais": locais})
	f.cartaz_semana += 1
	if f.cartaz_semana >= 4 and (bruto < maxf(0.02 * m.indice(), f.semanas_bil[0] * 0.03) or f.cartaz_semana >= (18 if m.ano() >= 1985 else 30)):
		f.saiu = true
	f.parte_semana = repasse
	return bruto


## Preço médio do ingresso no mundo, em dólares (para estimar público).
static func preco_ingresso(ano: float) -> float:
	return Banco.entre([[1915, 0.09], [1930, 0.22], [1948, 0.38], [1960, 0.6], [1970, 1.2], [1980, 2.2], [1990, 3.6], [2000, 4.6], [2010, 5.9], [2020, 6.6], [2027, 7.4], [2060, 12.0]], ano)
