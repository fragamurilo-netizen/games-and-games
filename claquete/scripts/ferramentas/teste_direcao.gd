extends RefCounted
## Filme de teste integralmente fictício, dirigido pelo mesmo caminho da partida.
const Negativo := preload("res://scripts/sim/negativo.gd")


static func _avanca(m: Mundo, f: Dictionary, fase: String) -> void:
	for i in 80:
		if f.fase == fase: return
		while m.pendencias: m.decidir(0)
		m.avancar()


static func _talento(m: Mundo, papel: String, sexo: String) -> String:
	var p := m.novo_talento(papel, "BR", sexo, 31)
	p.id = m.novo_id("n")
	m.novatos[p.id] = p
	return p.id


static func preparar(m: Mundo) -> Dictionary:
	var r := Roteiro.criar(m, {"titulo": "O Último Rolo", "genero": "suspense", "genero2": "", "motivo": "projetor",
		"epoca": "atual", "sexo": "F", "loc": "poa", "autor": _talento(m, "roteiro", "F"), "lingua": "pt"})
	r.premissa = "Uma projecionista encontra uma gravação que contradiz a memória da família."
	m.roteiros.append(r)
	var f := m.comprar_roteiro(r.id)
	m.batizar(f, 0, "Inês")
	m.batizar(f, 1, "Vicente")
	for cargo in Producao.cargos(f):
		var ator: bool = cargo.begins_with("p")
		var id := _talento(m, "ator" if ator else cargo, Producao.contrato(f, cargo).get("sexo", "F"))
		m.contratar(f, id, cargo, {"cache": 0.01})
	f.locais = ["poa"]
	m.sinal_verde(f)
	_avanca(m, f, "filmagem")
	return f


static func rodar(t: Variant) -> void:
	var ok: Callable = t if t is Callable else t.ok
	var m := Mundo.novo("Cine Horizonte", "medio", 2027, "BR", 334)
	var f := preparar(m)
	ok.call(f.fase == "filmagem" and Producao.gente(f).all(func(id): return m.pessoa(id).ficticio), "rodagem com elenco fictício")
	if f.fase != "filmagem": return
	var k: int = f.cenas.size() - 3
	var c: Dictionary = f.cenas[k]
	var ab: String = Producao.abordagens(m, c)[0]
	c.abordagem = ab
	c.direcao = {"plano": "close", "luz": "projetor"}
	var a := Producao.previa(m, f, k)
	c.direcao.plano = "cobertura"
	var b := Producao.previa(m, f, k)
	ok.call(b.diarias == a.diarias + 1 and b.casa > a.casa, "rodar os dois planos custa uma diária a mais")
	var saldo: float = m.estudio.caixa
	ok.call(Producao.filmar_cena(m, f, k) and not Producao.filmar_cena(m, f, k), "rodar uma única vez")
	ok.call(is_equal_approx(saldo - m.estudio.caixa, float(b.casa)), "a diária fecha com a prévia")
	var primeiro := hash(c.tomadas[0])
	c.direcao.plano = "close"
	c.direcao.intencao = "aberta"
	var nova := Producao.previa(m, f, k)
	ok.call(Producao.refazer_cena(m, f, k, ab), "refilmar reação")
	c.direcao.plano = "geral"
	ok.call(Producao.previa(m, f, k).casa > nova.casa, "remontar o cenário é mais caro")
	ok.call(c.tomadas.size() == 2 and hash(c.tomadas[0]) == primeiro and c.tomadas[0].id != c.tomadas[1].id, "a tomada A é preservada")
	_avanca(m, f, "pos")
	ok.call(f.fase == "pos" and f.cenas.all(func(x): return not x.tomadas.is_empty()), "todas as cenas guardaram tomada")
	if f.fase != "pos": return
	ok.call(Negativo.escolher(c, 0), "recupera A")
	var cedo := Producao.nota_corte(m, f)
	Negativo.guardar(f, "sala")
	c.guardar = true
	var tarde := Producao.nota_corte(m, f)
	ok.call(tarde > cedo, "reter imagem com pista protege o suspense")
	f.cenas[1].corte = false
	var sem := Producao.nota_corte(m, f)
	ok.call(sem < tarde and not Producao.parecer_corte(f).is_empty(), "falta da pista produz dúvida com minuto")
	print("O Último Rolo · semente 334 · corte cedo %.2f · tarde %.2f · sem pista %.2f · %s" % [cedo, tarde, sem, Producao.parecer_corte(f)])
	ok.call(Negativo.reparar(m, f) and not Negativo.reparar(m, f), "corrigir uma vez sem repetir a cobrança")
	ok.call(Negativo.mover(f, 1, 1) and Negativo.continuidade(f).avisos.size() > 0, "inverter causa e efeito traz alerta")
	Negativo.mover(f, 1, -1)
	Negativo.escolher(c, 0, 1)
	Negativo.guardar(f, "diretor")
	ok.call(Negativo.restaurar(f, "sala") and not c.guardar and c.reacao < 0, "restaura o comercial")
	ok.call(Negativo.restaurar(f, "diretor") and c.guardar and c.reacao == 1, "restaura a montagem da direção A+B")
	var antes := m.rng.state
	var fita := Negativo.copia(m, f)
	ok.call(m.rng.state == antes and fita.seg >= 90 and fita.seg <= 180, "cópia de 90 a 180 s sem consumir sorte")
	ok.call(fita.imagens.has(c.tomadas[0].id) and fita.imagens.has(c.tomadas[1].id), "dois planos no negativo")
	var sem_cobertura := f.duplicate(true)
	sem_cobertura.corte.cobertura_auto = false
	var original := Negativo.copia(m, sem_cobertura)
	ok.call(fita.cortes.size() > original.cortes.size() and fita.imagens == original.imagens and fita.capitulos.size() == original.capitulos.size(), "a cobertura reaproveita as tomadas e mantém os capítulos")
	ok.call(fita.cortes.any(func(x): return x.t == "quadro" and x.foco != x.locutor and x.locutor >= 0), "há contraplano de quem ouve")
	var dupla := {"foco": 0, "dur": 4.5}
	var falou := false
	for i in 80:
		falou = falou or TocaTrailer.expressao({"papel": 0, "ritmo": 0.2}, dupla, i * 0.05) == "fala"
		if TocaTrailer.expressao({"papel": 1, "ritmo": 0.7}, dupla, i * 0.05) == "fala":
			falou = false
			break
	ok.call(falou, "apenas uma pessoa articula a fala")
	var trecho := f.duplicate(true)
	for i in trecho.cenas.size():
		if i >= 2 and i < trecho.cenas.size() - 2: trecho.cenas[i].filmada = -1
	var tr := Trailer.montar(m, trecho, {"revela": 0, "seg": 30})
	ok.call(Trailer.pode(trecho) and tr.cortes.all(func(x): return x.t != "quadro" or x.cena in [0, 1]), "duas cenas liberadas e dois finais sem spoiler")
	trecho.cenas[0].filmada = -1
	trecho.cenas[1].filmada = -1
	ok.call(Trailer.montar(m, trecho, {"revela": 0}).cortes.all(func(x): return x.t != "quadro"), "cartelas quando não há cena permitida")
	f.trailer = tr
	ok.call(Trailer.soltar(m, f) and not Trailer.soltar(m, f), "publicação única por peça")
	var hash_tr := hash(f.campanha_video[0])
	f.trailer = Trailer.montar(m, f, {"peca": "principal"})
	ok.call(Trailer.soltar(m, f) and f.trailer.saturacao > 0 and f.trailer.incremento < f.trailer.vistas, "duas peças, saturação e alcance incremental")
	_avanca(m, f, "pronto")
	ok.call(f.fase == "pronto" and f.copia.versao == 1, "cópia criada pela produção")
	Negativo.lacrar(m, f)
	var hash_copia := hash(f.copia)
	var vaga := "teste_copia_direcao"
	ok.call(m.salvar(vaga) == OK, "salvar a lata")
	var outra := Mundo.abrir(vaga)
	outra.semana += 52 * 30
	var futuro: Dictionary = outra.filmes[f.id]
	outra.estudio.nome = "Outra casa"
	futuro.titulo = "Outro nome"
	futuro.cenas[0].direcao = {"luz": "fria"}
	Negativo.lacrar(outra, futuro)
	ok.call(hash(futuro.copia) == hash_copia and hash(futuro.campanha_video[0]) == hash_tr, "30 anos depois, título, marca e imagens intactos")
	var d := Quadro.dados(outra, futuro, k)
	ok.call(hash(d.pers) == hash(c.tomadas[0].quadro.pers), "os intérpretes não envelhecem na lata")
	print("Cópia v%d · %.2f s · %d tomadas · %d bytes antes da compressão" % [fita.versao, fita.seg, fita.imagens.size(), var_to_bytes(fita).size()])
	_cartazes(m, f, ok)
	_interpretacao(m, f, k, ok)


static func _cartazes(m: Mundo, f: Dictionary, ok: Callable) -> void:
	var d := Cartaz.dados(m, f)
	var matriz := Cartaz.ideias(d)
	var silhuetas := {}
	for x in matriz:
		var s := Svg.new()
		s.pinta(Svg.ret(0, 0, 2, 3), Color.BLACK)
		Capa.Ensaio.desenha(s, x.e, [Color.BLACK, Color.DIM_GRAY, Color.WHITE, Color.SILVER])
		var pb := s.imagem(76, 114, Capa.FOLHA, false)
		pb.convert(Image.FORMAT_L8)
		silhuetas[hash(pb.get_data())] = true
	ok.call(silhuetas.size() == 3 and matriz.all(func(x): return x.e.motivo == "rolo"), "três silhuetas distintas da mesma bobina em P&B sem letras")
	var familia := Cartaz.familia(matriz[1].e, 2027, "BR", "Último Rolo")
	ok.call(familia.size() == 4 and Cartaz.familia(matriz[1].e, 1940, "BR", "").size() == 2, "mídias disponíveis na época")
	for x in familia:
		var img := Capa.peca(x, 152)
		ok.call(x.e.ideia_visual == "cadeira" and absi(img.get_height() - roundi(152.0 / x.aspecto)) <= 1, "conceito preservado em " + x.midia)
	d.titulo = "Às Vésperas do Último Rolo da Cinemateca de Porto Alegre"
	var leva := Cartaz.leva(d, 741, 24)
	var total := 0
	var erros := 0
	var depois := 0
	var vistas := {}
	var chaves := {}
	for x in leva:
		x.e.fonte = "SixCaps" if total % 2 == 0 else "LeagueGothic"
		if total == 0:
			x.e.giro = 77.0
			x.e.ty = 0.06
			x.e.fmt = "linha"
			x.e.tam = 1.18
		if total == 1: x.e.cor_t = 0
		if total == 2: x.e = leva[0].e.duplicate(true)
		var info := Capa.monta(x.e, 108)
		var assinatura := Cartaz.assinatura(x.e)
		var repetiu := vistas.has(assinatura)
		vistas[assinatura] = true
		var avisos := Cartaz.conferir(x.e, info, repetiu)
		for k in avisos: chaves[k] = chaves.get(k, 0) + 1
		if avisos:
			erros += avisos.size()
			var y := Cartaz.corrigir(x.e, info, ["texto", "gente", "simbolo"], repetiu)
			ok.call(y.titulo == x.e.titulo and y.pers == x.e.pers and y.motivo == x.e.motivo and y.mx == x.e.mx, "camadas presas na revisão %d" % total)
			depois += Cartaz.conferir(y, Capa.monta(y, 108)).size()
		total += 1
	print("24 provas, semente 741 · %s · alertas %d antes, %d depois" % [chaves, erros, depois])
	ok.call(total == 24 and erros > depois and chaves.has("fora") and chaves.has("repete"), "revisão de títulos estreitos acentuados em miniatura")

	ok.call(depois <= 2, "no máximo dois alertas restantes na amostra fixa de 24 cartazes")
	_prova_leitura(m, d, matriz[0].e, ok)


static func _prova_leitura(m: Mundo, d: Dictionary, base: Dictionary, ok: Callable) -> void:
	var sorte := m.rng.state
	var e := base.duplicate(true)
	e.erase("ideia_visual")
	e.merge({"titulo": "À Espera da Última Sessão", "cores": ["696969", "696969", "696969", "696969"],
		"cor_t": 0, "veu": 0.0, "efeito": "liso", "fundo": "liso", "motivo": "", "comp": "vista"}, true)
	var info := Capa.monta(e, 156)
	var original := e.duplicate(true)
	ok.call("contraste" in Cartaz.conferir(e, info), "letra cinza no fundo cinza exige revisão")
	ok.call(Cartaz.corrigir(e, info, Cartaz.PARTES.keys()) == e, "nenhuma revisão rompe as travas da prancheta")
	var nova := Cartaz.corrigir(e, info)
	var prova := Capa.monta(nova, 156)
	ok.call(prova.contraste >= 4.5 and nova.titulo == e.titulo and e == original, "medir a tinta sobre a faixa e conservar o original")
	ok.call(nova == Cartaz.corrigir(e, info), "revisão determinística")
	e.fmt = "vertical"
	e.tam = 1.6
	e.alinhar = "dir"
	var vertical := Capa.monta(e, 156)
	ok.call(Cartaz.SEGURA.encloses(vertical.titulo) and vertical.titulo == Capa._titulo(e, false).caixa, "a prova vertical cabe entre os nomes e os créditos")
	for tv in [false, true]:
		var guias := Cartaz.AcervoArte.referencias(d, tv, 2012)
		ok.call(guias.size() == 6 and guias.all(func(q): return Banco.artes.guias[q][7] <= 2012 and bool(Banco.artes.guias[q][8]) == tv), "seis referências disponíveis na época, TV = %s" % tv)
		for q in guias:
			var capa := Cartaz.AcervoArte.assinar(e.duplicate(true), q, false, [], 2012, false)
			ok.call(not capa.estudo and capa.titulo == e.titulo and capa.pers == e.pers and capa.ficha == e.ficha, "referência %s conserva a identidade da obra" % q)
	ok.call(m.rng.state == sorte, "a revisão e as referências não consomem sorteios da partida")


static func _interpretacao(m: Mundo, f: Dictionary, k: int, ok: Callable) -> void:
	var frente := Quadro.dados(m, f, k, {"plano": "ombro", "foco": 0})
	var volta := Quadro.dados(m, f, k, {"plano": "ombro", "foco": 1})
	var a: Array = Quadro.marca(frente)[0]
	var b: Array = Quadro.marca(volta)[0]
	ok.call(a[4] * b[4] < 0 and (a[1] - 1.0) * (b[1] - 1.0) < 0, "o foco vira e a posição dos olhares preserva o eixo")
	ok.call(frente.mao == volta.mao and frente.adereco == volta.adereco and frente.portador and frente.portador_id == volta.portador_id, "contraplano preserva mão e objeto")
	var d := Quadro.enquadrar(frente, {"plano": "dois", "intencao": "contida"})
	d.vivo = true
	var cena := Quadro.camadas(d, 204)
	d.intencao = "aberta"
	var e := Quadro.camadas(d, 204)
	ok.call(cena.atores.size() == 2 and cena.atores[0].papel != cena.atores[1].papel, "duas camadas de atuação")
	ok.call(cena.atores[1].fala.img.get_data() != e.atores[1].fala.img.get_data(), "intenção altera a interpretação")
	var medidas := {}
	for n in ["sala", "vento", "plateia"]:
		var faixa := TocaTrailer.Ambiente.ambiente(n, hash(f.id), 79)
		var pcm := faixa.data
		var pico := 0
		for i in range(0, pcm.size(), 2): pico = maxi(pico, absi(pcm.decode_s16(i)))
		medidas[n] = snappedf(linear_to_db(float(pico) / 32768.0), 0.1)
		ok.call(pico > 0 and pico < 30000, "PCM de " + n + " sem silêncio absoluto nem estouro")
	print("Picos digitais dos efeitos isolados, dBFS · %s · sem validação auditiva" % medidas)
