extends RefCounted
## Logotipo do estúdio: toda opção desenha alguma coisa, o sorteio respeita os cadeados e marca antiga continua valendo.


static func rodar(t: Variant) -> void:
	var ok := func(a, b): t.ok(a, b)
	Banco.carregar()
	var listas := {"simbolo": Logotipo.simbolos(), "moldura": Logotipo.MOLDURAS, "material": Logotipo.MATERIAIS, "fonte": Logotipo.FONTES}
	var vazios := []
	var iguais := {}
	for k in listas:
		for x in listas[k]:
			if x == "nenhum": continue
			var d := Logotipo.modelo("Festival").merged({"nome": "Casa Azul", "lema": ""})
			d.logo[k] = x
			var im := Logotipo._camada(d, d.logo, "nome" if k == "fonte" else "simbolo", 48)
			if im.get_used_rect().size.x < 8: vazios.append(k + ":" + str(x))
			iguais["%s|%s" % [k, hash(im.get_data())]] = true
	ok.call(vazios.is_empty(), "toda opção desenha: %s" % [vazios])
	var total := 0
	for k in listas: total += listas[k].size()
	ok.call(iguais.size() >= total - 2, "cada opção tem um desenho próprio: %d de %d" % [iguais.size(), total])
	for x in Logotipo.MODELOS:
		var l: Dictionary = Logotipo.modelo(x[0]).logo
		for q in [["simbolo", Logotipo.simbolos()], ["moldura", Logotipo.MOLDURAS], ["arranjo", Logotipo.ARRANJOS], ["fonte", Logotipo.FONTES], ["material", Logotipo.MATERIAIS], ["fundo", Logotipo.FUNDOS], ["entrada", Logotipo.ENTRADAS], ["toque", Logotipo.TOQUES]]:
			if not q[1].has(l[q[0]]): ok.call(false, "%s usa %s que não existe: %s" % [x[0], q[0], l[q[0]]])
		if not l.efeitos.all(func(e): return Logotipo.EFEITOS.has(e)): ok.call(false, "%s usa efeito que não existe" % x[0])
	for f in Logotipo.FONTES: if not ResourceLoader.exists("res://assets/fontes/%s.ttf" % f): ok.call(false, "fonte ausente: " + f)
	for k in Logotipo.TOQUES: for q in Logotipo.TOQUES[k][1]: if q[1] not in Som.NOTAS: ok.call(false, "instrumento ausente em %s: %s" % [k, q[1]])
	# leitura: a tinta aparece sobre o fundo em todo modelo e em toda paleta
	var fracos := []
	for p in Logotipo.MODELOS.map(func(x): return x[1]) + Logotipo.PALETAS:
		if absf(Color(p[0]).get_luminance() - Color(p[1]).get_luminance()) < 0.35: fracos.append(p)
	ok.call(fracos.is_empty(), "nome legível em toda combinação pronta: %s" % [fracos])
	# sorteio
	var a := Logotipo.sortear(Sorteio.novo_dado(5))
	ok.call(hash(a) == hash(Logotipo.sortear(Sorteio.novo_dado(5))) and hash(a) != hash(Logotipo.sortear(Sorteio.novo_dado(6))), "o mesmo dado repete a marca")
	var solta := 0
	for i in 30:
		var b := Logotipo.sortear(Sorteio.novo_dado(100 + i), a, ["fonte", "cores", "simbolo"])
		if b.logo.fonte != a.logo.fonte or b.cores != a.cores or b.logo.simbolo != a.logo.simbolo or b.logo.destaque != a.logo.destaque: ok.call(false, "o cadeado não segurou")
		if b.logo.fundo != a.logo.fundo: solta += 1
	ok.call(solta > 15, "o que está solto muda: %d de 30" % solta)
	ok.call(Logotipo.iniciais("Estúdio da Boa Vista do Sul") == "EBV" and Logotipo.iniciais("") == "F", "iniciais pulam as preposições")
	ok.call(Logotipo._linhas({"nome": "Companhia Cinematográfica Paulista"}, Logotipo.PADRAO).size() == 2 and Logotipo._linhas({"nome": "Alfa"}, Logotipo.PADRAO).size() == 1, "nome comprido quebra em duas linhas")
	# na partida
	var m := Mundo.novo("Luz", "independente", 2027, "US", 31, 0, Fundador.opcoes())
	var antiga: Dictionary = m.estudio.marca.duplicate(true)
	ok.call(not antiga.logo.is_empty(), "o estúdio novo já nasce com logotipo")
	var f := Producao.criar(m, Roteiro.criar(m, {"genero": "drama", "genero2": "", "publico": "12", "base": 70.0}))
	f.marca = m.estudio.marca.duplicate(true)
	var estado := m.rng.state
	Fundador.trocar_marca(m, a.merged({"lema": "Outra luz"}))
	ok.call(m.estudio.marca.logo.simbolo == a.logo.simbolo and m.estudio.marca.lema == "Outra luz" and m.estudio.marca.nome == antiga.nome and m.fundador.logo.simbolo == a.logo.simbolo, "a marca nova vale para a casa e para quem fundou")
	ok.call(f.marca == antiga and m.rng.state == estado, "filme feito guarda a marca antiga e nada gasta sorteio")
	var n: int = m.noticias.size()
	Fundador.trocar_marca(m, a.merged({"lema": "Outra luz"}))
	ok.call(m.noticias.size() == n, "confirmar sem mudar nada não vira notícia")
	ok.call(Concorrentes.casas(m).size() > 0 and Concorrentes.casas(m).all(func(c): return not c.marca.logo.is_empty()), "as casas rivais também têm logotipo")
	var sem := Fundador.marca({"lema": "", "simbolo": 1, "vinheta": 2, "cores": ["000000", "ffffff"]}, "Velha", "BR")
	ok.call(sem.logo.is_empty() and Vinheta.duracao(sem) == 2.5 and Vinheta.duracao(antiga) == Logotipo.DUR, "marca de partida antiga continua com o desenho dela")
	_heranca(ok)


## Partidas de quando o jogo se chamava Claquete chegam ao Filmdom uma vez só, sem apagar nem sobrescrever nada.
static func _heranca(ok: Callable) -> void:
	var raiz := ProjectSettings.globalize_path("user://teste_heranca_%d" % OS.get_process_id())
	var de := raiz.path_join("Claquete")
	var para := raiz.path_join("Filmdom")
	for p in [de.path_join("partidas/historico"), para]: DirAccess.make_dir_recursive_absolute(p)
	var arqs := {"preferencias.cfg": "som=1", "partidas/auto.json": "A", "partidas/visuais.json": "B", "partidas/historico/s1.json": "C"}
	for a in arqs: _grava(de.path_join(a), arqs[a])
	ok.call(Heranca.trazer(de, para) == 4 and arqs.keys().all(func(a): return FileAccess.get_file_as_string(para.path_join(a)) == arqs[a] and FileAccess.file_exists(de.path_join(a))), "as partidas antigas chegam inteiras e as originais ficam")
	_grava(para.path_join("partidas/auto.json"), "nova")
	ok.call(Heranca.trazer(de, para) == 0 and FileAccess.get_file_as_string(para.path_join("partidas/auto.json")) == "nova", "a segunda abertura não sobrescreve")
	DirAccess.remove_absolute(para.path_join("herdado.txt"))
	ok.call(Heranca.trazer(de, para) == 0 and FileAccess.get_file_as_string(para.path_join("partidas/auto.json")) == "nova", "quem já tem partida nova não recebe a antiga por cima")
	ok.call(Heranca.trazer(raiz.path_join("nada"), para) == 0, "instalação sem jogo antigo segue normal")
	_apaga(raiz)


static func _grava(arq: String, txt: String) -> void:
	var f := FileAccess.open(arq, FileAccess.WRITE)
	f.store_string(txt)


static func _apaga(p: String) -> void:
	for a in DirAccess.get_files_at(p): DirAccess.remove_absolute(p.path_join(a))
	for d in DirAccess.get_directories_at(p): _apaga(p.path_join(d))
	DirAccess.remove_absolute(p)
