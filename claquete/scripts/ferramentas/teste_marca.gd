extends RefCounted
## Logotipo do estúdio: toda opção desenha alguma coisa diferente, marca antiga ou de outro ateliê continua valendo,
## trocar a marca não mexe em filme pronto nem no sorteio da partida.


static func rodar(t: Variant) -> void:
	var ok := func(a, b): t.ok(a, b)
	Banco.carregar()
	var vazios := []
	var iguais := {}
	var total := 0
	for q in [["simbolo", Marca.SIMBOLOS, "simbolo"], ["moldura", Marca.MOLDURAS, "simbolo"], ["letra", Marca.LETRAS, "nome"], ["arranjo", Marca.ARRANJOS, "nome"]]:
		for x in q[1]:
			if x == "" or x in ["selo", "so_simbolo"] and q[0] == "arranjo": continue
			var d := Marca.completa({"nome": "Casa Azul", "lema": "", "simbolo": "estrela", "moldura": ""})
			d[q[0]] = x
			var im := Marca.folha(d, q[2], 48)
			total += 1
			if im.get_used_rect().size.x < 8: vazios.append(q[0] + ":" + str(x))
			iguais["%s|%s" % [q[0], hash(im.get_data())]] = true
	ok.call(vazios.is_empty(), "toda opção desenha: %s" % [vazios])
	ok.call(iguais.size() >= total - 3, "cada opção tem um desenho próprio: %d de %d" % [iguais.size(), total])
	ok.call(Marca.SIMBOLOS.size() >= 140 and Marca.SIMBOLOS.values().all(func(x): return x[1] in Marca.FAMILIAS), "%d símbolos, todos em alguma família" % Marca.SIMBOLOS.size())
	for f in Marca.LETRAS.values(): if not ResourceLoader.exists("res://assets/fontes/%s.ttf" % String(f[1]).get_slice(":", 0)): ok.call(false, "fonte ausente: %s" % f[1])
	for k in Abertura.SONS:
		if not Abertura.NOTAS.has(k): ok.call(false, "som sem notas: " + k)
		for n in Abertura.NOTAS[k]: if n[1] not in Som.NOTAS: ok.call(false, "instrumento ausente em %s: %s" % [k, n[1]])
	# modelos prontos: só usam o que existe e o nome aparece sobre o fundo
	var fracos := []
	for x in Logotipo.MODELOS:
		var d := Logotipo.modelo(x[0])
		for q in [["simbolo", Marca.SIMBOLOS], ["moldura", Marca.MOLDURAS], ["arranjo", Marca.ARRANJOS], ["letra", Marca.LETRAS], ["material", Lustro.MATERIAIS], ["efeito", Lustro.EFEITOS], ["fundo", Logotipo.FUNDOS], ["entrada", Logotipo.ENTRADAS], ["som", Abertura.SONS], ["abertura", Abertura.LISTA]]:
			if not q[1].has(d[q[0]]): ok.call(false, "%s usa %s que não existe: %s" % [x[0], q[0], d[q[0]]])
		if not d.enfeites.all(func(e): return Logotipo.EFEITOS.has(e)): ok.call(false, "%s usa efeito que não existe" % x[0])
		var c := Marca.completa(d)
		for k in ["simbolo", "moldura", "arranjo", "letra", "material", "fundo", "entrada"]: if c[k] != d[k]: ok.call(false, "%s perde %s ao completar" % [x[0], k])
	for p in Logotipo.MODELOS.map(func(x): return x[1]) + Marca.PALETAS:
		if absf(Color(p[0]).get_luminance() - Color(p[1]).get_luminance()) < 0.25: fracos.append(p)
	ok.call(fracos.is_empty(), "nome legível em toda combinação pronta: %s" % [fracos])
	# sorteio
	var a := Marca.sortear(Sorteio.novo_dado(5), "Casa")
	ok.call(hash(a) == hash(Marca.sortear(Sorteio.novo_dado(5), "Casa")) and hash(a) != hash(Marca.sortear(Sorteio.novo_dado(6), "Casa")), "o mesmo dado repete a marca")
	# marcas de antes
	var velha := Marca.completa({"nome": "Velha", "simbolo": 1, "vinheta": 2, "cores": ["000000", "ffffff"]})
	ok.call(velha.simbolo == "rolo" and velha.abertura == "bobina" and velha.cores.size() == 3, "marca da primeira versão continua com símbolo, cena e cores")
	var outra := Marca.completa({"nome": "Outra", "lema": "Luz", "simbolo": 0, "vinheta": 0, "cores": ["0c0c24", "ffe14a"], "logo": {"simbolo": "robo", "moldura": "circulo", "arranjo": "acima", "fonte": "PressStart2P", "material": "bloco", "fundo": "grade", "entrada": "letras", "efeitos": ["faiscas", "neve"], "toque": "sinte", "destaque": "ff3c7e"}})
	ok.call(outra.simbolo == "robo" and outra.moldura == "anel" and outra.letra == "pixel" and outra.efeito == "bloco" and outra.cores == ["0c0c24", "ffe14a", "ff3c7e"], "marca do ateliê de camadas mantém símbolo, letra, relevo e cores")
	ok.call(outra.abertura == "livre" and outra.fundo == "grade" and outra.entrada == "letras" and outra.enfeites == ["faiscas", "neve"] and outra.som == "sinte" and not outra.has("logo"), "e também fundo, entrada, efeitos e som")
	# na partida
	var m := Mundo.novo("Luz", "independente", 2027, "US", 31, 0, Fundador.opcoes())
	var antiga: Dictionary = m.estudio.marca.duplicate(true)
	var f := Producao.criar(m, Roteiro.criar(m, {"genero": "drama", "genero2": "", "publico": "12", "base": 70.0}))
	f.marca = m.estudio.marca.duplicate(true)
	var estado := m.rng.state
	Fundador.trocar_marca(m, a.merged({"lema": "Outra luz"}, true))
	ok.call(m.estudio.marca.simbolo == a.simbolo and m.estudio.marca.lema == "Outra luz" and m.estudio.marca.nome == antiga.nome and m.fundador.simbolo == a.simbolo, "a marca nova vale para a casa e para quem fundou")
	ok.call(f.marca == antiga and m.rng.state == estado, "filme feito guarda a marca antiga e nada gasta sorteio")
	var n: int = m.noticias.size()
	Fundador.trocar_marca(m, a.merged({"lema": "Outra luz"}, true))
	ok.call(m.noticias.size() == n, "confirmar sem mudar nada não vira notícia")
	ok.call(Concorrentes.casas(m).size() > 0 and Concorrentes.casas(m).all(func(c): return Marca.SIMBOLOS.has(Marca.completa(c.marca).simbolo)), "as casas rivais também têm logotipo")
