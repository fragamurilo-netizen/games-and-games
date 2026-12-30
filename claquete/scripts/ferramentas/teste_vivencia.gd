extends RefCounted
## Temperamento, história de vida, ambição e momentos pessoais: cada promessa escrita na criação precisa valer no jogo.


static func _op(mais := {}) -> Dictionary:
	var op := Fundador.opcoes()
	op.merge({"tracos": [], "capitulos": {}, "artistico": "Elisa Machado"}, true)
	op.merge(mais, true)
	return op


static func _mundo(mais := {}, semente := 77, ano := 2027, bastidor := 0) -> Mundo:
	return Mundo.novo("Luz", "independente", ano, "BR", semente, bastidor, _op(mais))


static func rodar(t: Variant) -> void:
	var ok: Callable = t if t is Callable else t.ok
	Banco.carregar()
	_catalogo(ok)
	_efeitos(ok)
	_passado(ok)
	_tempo(ok)
	_momentos(ok)
	_album(ok)


## O álbum da carreira: toda página tem ilustração, e quem começou antes da história de vida pode contá-la uma vez.
static func _album(ok: Callable) -> void:
	var sem := []
	for x in Banco.vivencia: if not Gravura.existe(Vivencia.imagem({}, {"id": x.id, "titulo": ""})): sem.append(x.id)
	for c in Vivencia.CAPITULOS:
		for k in Vivencia.CAPITULOS[c][2]: if not Gravura.existe(Vivencia.imagem({"capitulos": {c: k}}, {"id": c, "titulo": ""})): sem.append(k)
	for k in Vivencia.AMBICOES: if not Gravura.existe(k) or Vivencia.imagem({}, {"id": "ambicao", "titulo": Vivencia.AMBICOES[k][0]}) != k: sem.append(k)
	ok.call(sem.is_empty() and Gravura.existe(Vivencia.imagem({}, {"id": "dupla", "titulo": ""})), "Toda página do álbum tem ilustração: " + ", ".join(sem))
	var m := Mundo.novo("Luz", "medio", 2027, "BR", 91)
	Fundador.comecar(m, Fundador.opcoes(), true)
	ok.call(Vivencia.falta(m.fundador), "Carreira registrada no meio do caminho ainda não tem história")
	var bolso: float = m.fundador.patrimonio
	var dado: int = m.rng.state
	var x := {"tracos": ["carisma"], "capitulos": {"infancia": "radio", "trabalho": "banco", "virada": "heranca"}, "meta": "acervo"}
	Vivencia.conta(m, x)
	ok.call(m.fundador.vida.album.size() == 3 and m.fundador.tracos == ["carisma"] and m.fundador.meta == "acervo" and Vivencia.efeito(m, "credito") > 0.0, "Contar a história vale dali em diante")
	ok.call(m.fundador.patrimonio == bolso and m.rng.state == dado, "Contar tarde não dá dinheiro nem mexe na sorte da partida")
	Vivencia.conta(m, {"tracos": ["risco"], "capitulos": {"infancia": "circo"}})
	ok.call(m.fundador.tracos == ["carisma"] and m.fundador.vida.album.size() == 3, "A história só se conta uma vez")


static func _catalogo(ok: Callable) -> void:
	var certo := true
	for k in Vivencia.TRACOS:
		var T: Array = Vivencia.TRACOS[k]
		var fr := Vivencia.frases(T[3])
		if T[3].keys().any(func(e): return not Vivencia.EFEITOS.has(e)) or fr.size() < 2: certo = false
		if not fr.any(func(x): return x[1]) or not fr.any(func(x): return not x[1]): certo = false
		if T[4] and Vivencia.TRACOS[T[4]][4] != k: certo = false
	ok.call(certo and Vivencia.TRACOS.size() == 16, "Cada traço ajuda e atrapalha, com oposto recíproco")
	certo = true
	for c in Vivencia.CAPITULOS:
		for k in Vivencia.CAPITULOS[c][2]: if Vivencia.heranca(Vivencia.CAPITULOS[c][2][k]).is_empty(): certo = false
	ok.call(certo, "Cada capítulo deixa uma marca que dá para ler")
	var d := _op()
	for k in ["risco", "garimpo", "carisma"]: Vivencia.troca_traco(d, k)
	ok.call(d.tracos.size() == 3 and Vivencia.troca_traco(d, "nuvens") != "" and d.tracos.size() == 3, "São no máximo três traços")
	Vivencia.troca_traco(d, "garimpo")
	ok.call(Vivencia.troca_traco(d, "timidez") != "" and "timidez" not in d.tracos and Vivencia.troca_traco(d, "nuvens") == "", "Opostos não convivem e trocar é livre")
	certo = true
	for ano in [1920, 1950, 1980, 2027]:
		for k in Vivencia.ARQUETIPOS:
			var x := Fundador.opcoes("BR", ano)
			Vivencia.veste(x, k, ano)
			if x.roupa not in EditorFundador.roupas_de(ano) or Fundador.pontos(x.experiencia) > Fundador.PONTOS or not Vivencia.AMBICOES.has(x.meta): certo = false
			if x.tracos.any(func(y): return not Vivencia.TRACOS.has(y)) or Vivencia.CAPITULOS.keys().any(func(c): return Vivencia.capitulo(x, c).is_empty()): certo = false
	ok.call(certo, "Os oito pontos de partida valem em qualquer época")


static func _efeitos(ok: Callable) -> void:
	var livre := _mundo()
	var sem := Mundo.novo("Luz", "independente", 2027, "BR", 77, 0)
	ok.call(Vivencia.efeito(sem, "cache") == 0.0 and Vivencia.efeito(livre, "cache") == 0.0, "Sem temperamento, a conta é a de sempre")
	var m := _mundo({"tracos": ["perfeccionismo", "mao_fechada", "garimpo"], "capitulos": {"infancia": "camera", "trabalho": "banco", "virada": "gaveta"}})
	ok.call(m.rng.state == livre.rng.state and m.roteiros.map(func(r): return r.titulo) == livre.roteiros.map(func(r): return r.titulo), "A história de vida não mexe na semente da partida")
	ok.call(m.limite_credito() > livre.limite_credito() * 1.15, "Quem veio do banco tem mais crédito")
	# A mesma pessoa inventada, com o mesmo id, nas duas partidas.
	var alvo := "teste_novata"
	var nova := livre.novo_talento("ator", "BR", "F", 24)
	nova.id = alvo
	for x in [m, livre]: x.novatos[alvo] = nova.duplicate(true)
	ok.call(Elenco.talento_visto(m, alvo).margem < Elenco.talento_visto(livre, alvo).margem, "Olho de garimpo erra menos")
	var f := _filme(m)
	var modo: String = Producao.abordagens(m, f.cenas[0])[0]
	var com := [Producao.valor_cena(m, f, f.cenas[0], modo), Producao.prazos(m, f).filmagem]
	var ef: Dictionary = m.fundador.efeitos
	m.fundador.efeitos = {}
	ok.call(com[0] > Producao.valor_cena(m, f, f.cenas[0], modo) and com[1] >= Producao.prazos(m, f).filmagem, "Perfeccionismo melhora a cena e pesa no prazo")
	m.fundador.efeitos = ef
	var rapido := _mundo({"tracos": ["folego"]})
	f.orcamento = Producao.orc_ideal(livre, f) * 2.0
	var a := Producao.prazos(rapido, f)
	var b := Producao.prazos(livre, f)
	ok.call(a.pre + a.filmagem + a.pos < b.pre + b.filmagem + b.pos, "Fôlego sem fim encurta a produção")
	var antes: float = m.vivo(alvo).rel
	m.mudar_relacao(alvo, 10.0)
	ok.call(is_equal_approx(m.vivo(alvo).rel - antes, 8.0), "Mão fechada faz amizade mais devagar")
	var show := _mundo({"tracos": ["palanque"]})
	f.marketing = {Bilheteria.canais(livre)[0]: 0.4 * livre.indice()}
	ok.call(Bilheteria.conhecimento(show, f) > Bilheteria.conhecimento(livre, f), "Gosto por palanque faz a campanha render")
	var brigao := _mundo({"tracos": ["memoria"]})
	var c: Dictionary = Concorrentes.casas(brigao)[0]
	c.rixa = 20.0
	Concorrentes._esquenta(brigao, c, 10.0)
	ok.call(is_equal_approx(c.rixa, 34.0), "Memória longa esquenta a rixa")
	brigao.fundador.gestao = "conselho"
	ok.call(Vivencia.efeito(brigao, "rixa") == 0.0, "Fora da direção, o temperamento deixa de pesar")


static func _filme(m: Mundo) -> Dictionary:
	m.estudio.merge({"caixa": 60.0, "prestigio": 65.0}, true)
	var f := m.comprar_roteiro(m.roteiros[0].id)
	f.orcamento = Producao.orc_ideal(m, f) * 0.6
	m.escalar_tudo(f)
	return f


static func _passado(ok: Callable) -> void:
	var livre := _mundo()
	var m := _mundo({"capitulos": {"infancia": "camera", "virada": "gaveta"}})
	ok.call(Fundador.nivel(m, "direcao") == mini(5, Fundador.nivel(livre, "direcao") + 1) and m.pessoa(Fundador.ID).atrib.visao > livre.pessoa(Fundador.ID).atrib.visao, "A infância sobe uma competência e chega aos atributos")
	var f: Dictionary = m.filmes.get(m.fundador.vida.gaveta, {})
	ok.call(not f.is_empty() and f.autor == Fundador.ID and f.fase == "desenvolvimento" and livre.filmes.is_empty(), "O roteiro da gaveta já está na mesa")
	m = _mundo({"capitulos": {"virada": "dupla"}, "dupla": {"nome": "Caio Prado", "oficio": "direcao", "sexo": "M"}})
	var p := m.pessoa(m.fundador.vida.dupla)
	ok.call(p.nome == "Caio Prado" and p.ficticio and Elenco.idade(m, p.id) >= 21 and m.vivo(p.id).rel >= 70.0 and int(p.bits) == 2, "A dupla de sempre existe no mercado e confia em você")
	m = _mundo({"capitulos": {"virada": "heranca"}})
	ok.call(m.fundador.patrimonio > livre.fundador.patrimonio * 1.4 and is_equal_approx(m.estudio.caixa, livre.estudio.caixa), "A herança cai na conta pessoal, não na empresa")
	m = _mundo({"capitulos": {"virada": "demissao"}})
	var c := Concorrentes.casa(m, m.fundador.vida.desafeto)
	ok.call(c.rixa > Concorrentes.casa(livre, c.id).rixa + 15.0, "A casa que demitiu começa como desafeto")
	m = _mundo({"capitulos": {"virada": "viagem"}})
	ok.call(m.fundador.linguas.size() == livre.fundador.linguas.size() + 1 and m.pessoa(Fundador.ID).linguas.size() == m.fundador.linguas.size(), "O ano fora deixou um idioma")
	m = _mundo({"capitulos": {"trabalho": "jornal", "virada": "premio"}})
	ok.call(m.fundador.reputacao > livre.fundador.reputacao and m.estudio.prestigio > livre.estudio.prestigio, "O passado já rende nome")
	ok.call(m.fundador.vida.album.size() == 2, "O álbum abre com os capítulos escolhidos")


static func _tempo(ok: Callable) -> void:
	var m := _mundo({"ensina": "financas", "meta": "primeiro", "mentor": "Rosa Vidal"})
	var antes := Fundador.nivel(m, "financas")
	m.semana = 52
	Vivencia.semana(m)
	ok.call(Fundador.nivel(m, "financas") == antes + 1 and m.fundador.vida.aulas == 1, "A mentoria ensina no primeiro ano")
	Vivencia.semana(m)
	ok.call(Fundador.nivel(m, "financas") == antes + 1, "E só ensina uma vez por etapa")
	# Meta: um filme no catálogo cumpre o primeiro longa, uma única vez.
	var f := _filme(m)
	f.merge({"fase": "catalogo", "lancado": 40, "critica": 92.0}, true)
	var rep: float = m.fundador.reputacao
	Vivencia._ambicao(m, m.fundador)
	Vivencia._ambicao(m, m.fundador)
	ok.call(m.fundador.metas_feitas == ["primeiro"] and is_equal_approx(m.fundador.reputacao, rep + 10.0), "A ambição cumprida conta uma vez")
	Vivencia.mira(m, "primeiro")
	Vivencia.mira(m, "obra")
	ok.call(m.fundador.meta == "obra" and Vivencia.andamento(m, "obra") == [1.0, 1.0], "Dá para mirar mais longe")
	for k in Vivencia.AMBICOES: if Vivencia.andamento(m, k).size() != 2: ok.call(false, "andamento de " + k)
	# Partida antiga: sem nada disto no fundador.
	var velha := _mundo()
	for k in ["vida", "efeitos", "tracos", "capitulos", "meta", "ensina"]: velha.fundador.erase(k)
	var estado := velha.rng.state
	Vivencia.semana(velha)
	ok.call(velha.fundador.has("vida") and velha.fundador.efeitos.is_empty() and velha.rng.state == estado, "Partida antiga ganha o álbum sem mudar a sorte")
	var vaga := "teste_vivencia_%d" % OS.get_process_id()
	m.salvar(vaga)
	var copia := Mundo.abrir(vaga)
	Mundo.apagar(vaga)
	ok.call(copia != null and copia.fundador == m.fundador, "O temperamento e o álbum voltam com a partida")


## Cada momento é montado no mundo que ele pede e todas as saídas são jogadas.
static func _momentos(ok: Callable) -> void:
	var limpo := true
	var n := 0
	var restos := []
	for x in Banco.vivencia:
		var m := _mundo({"tracos": [x.traco] if x.has("traco") else [], "capitulos": {"virada": x.get("capitulo", "dupla")}}, 90 + n, 2027, 1)
		var f := _filme(m)
		f.fase = x.get("fase", "pronto")
		f.orcamento = 0.5
		if f.fase in Producao.FASES: f.prazo = {"pre": 4, "filmagem": 9, "pos": 8}
		m.semana = 400
		for i in x.opcoes.size():
			m.fundador.vida.merge({"vistos": {}, "promessa": {}}, true)
			if not Vivencia._cabe(m, m.fundador, x) and not x.has("cinco"): restos.append(x.id + " não cabe")
			var p := Vivencia.cartao(m, m.fundador, x)
			if i >= p.opcoes.size(): continue
			m.pendencias = [p]
			var ficha: String = p.titulo + p.texto + p.opcoes[i].t + p.opcoes[i].det
			var r := m.decidir(i)
			n += 1
			if ficha.contains("{") or r.contains("{") or r.length() < 12: restos.append(x.id + ": " + r)
			if not m.pendencias.is_empty() or m.fundador.vida.album[0].id != x.id: limpo = false
		for q in m.novatos.values(): if not q.get("ficticio", false) or m.ano() - int(q.nasc) < 18 and int(q.get("idade_max", 99)) >= 18 and q.get("desc", "") == "talento novo": limpo = false
	ok.call(restos.is_empty(), "Todos os momentos têm texto completo " + str(restos.slice(0, 4)))
	ok.call(limpo and n >= 48, "As %d saídas dos momentos se resolvem e entram no álbum" % n)
	# A promessa feita à dupla vale nos dois sentidos.
	var m := _mundo({"capitulos": {"virada": "dupla"}})
	var id: String = m.fundador.vida.dupla
	m.fundador.vida.promessa = {"quem": id, "s": 0, "ate": 52}
	m.semana = 53
	var rel: float = m.vivo(id).rel
	Vivencia.semana(m)
	ok.call(m.vivo(id).rel < rel - 20.0 and m.fundador.vida.promessa.is_empty(), "Promessa esquecida custa a amizade")
	var pares := 0
	m = _mundo({"tracos": ["nuvens"]}, 5)
	for s in 130:
		while m.pendencias:
			if m.pendencias[0].tipo == "vida": pares += 1
			m.decidir(0)
		if m.fim: break
		m.avancar()
		m.estudio.caixa = maxf(m.estudio.caixa, 1.0)
	ok.call(pares >= 2 and pares <= 7, "Aparecem poucos momentos por ano (%d em dois anos e meio)" % pares)
