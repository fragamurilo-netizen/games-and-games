extends RefCounted
## Sons, música e cenários pedidos pelo código: tudo o que uma tela chama precisa existir, e cada ano precisa ter a sua banda.


static func rodar(t: Variant) -> void:
	_toques(t)
	_musica(t)
	_cenarios(t)


static func _codigo() -> Dictionary:
	var v := {}
	for p in ["res://scripts", "res://scripts/ui", "res://scripts/arte", "res://scripts/cenas", "res://scripts/sim"]:
		for a in DirAccess.get_files_at(p):
			if a.ends_with(".gd"): v[p + "/" + a] = FileAccess.get_file_as_string(p + "/" + a)
	return v


## Todos os nomes entre aspas no primeiro argumento de uma chamada.
static func _pedidos(chamada: String) -> Dictionary:
	var v := {}
	var acha := RegEx.create_from_string(chamada + "\\(([^,)]*)")
	var nome := RegEx.create_from_string("\"([a-z_]+)\"")
	var fontes := _codigo()
	for a in fontes:
		for x in acha.search_all(fontes[a]):
			for n in nome.search_all(x.get_string(1)): v[n.get_string(1)] = a.get_file()
	return v


static func _toques(t: Variant) -> void:
	var v := _pedidos("Sons\\.toque(?:_raro)?")
	t.ok(v.size() >= 9, "o código pede %d sons diferentes" % v.size())
	for n in v: t.ok(ResourceLoader.exists(Sons.PASTA + n + ".ogg"), "o som %s, pedido em %s, existe" % [n, v[n]])
	var n := 0
	for a in ResourceLoader.list_directory(Sons.PASTA):
		if not a.ends_with(".ogg"): continue
		var s: AudioStream = load(Sons.PASTA + a)
		n += 1
		t.ok(s != null and s.get_length() > 0.02 and s.get_length() < 6.0, "%s é curto: %.2f s" % [a, s.get_length() if s else 0.0])
	t.ok(n >= 15, "%d sons curtos na pasta" % n)


static func _musica(t: Variant) -> void:
	for k in Trilha.FAIXAS:
		var a: String = Trilha.PASTA + k + ".ogg"
		t.ok(ResourceLoader.exists(a), "a faixa %s existe" % k)
		if not ResourceLoader.exists(a): continue
		var s: AudioStreamOggVorbis = load(a)
		t.ok(s.get_length() > 60.0 and s.get_length() < 180.0, "%s dura %.0f s" % [Trilha.FAIXAS[k][2], s.get_length()])
	var buracos := []
	for ano in range(1895, 2130):
		var donas: Array = Trilha.FAIXAS.keys().filter(func(k): return k != "tema" and ano >= Trilha.FAIXAS[k][0] and ano <= Trilha.FAIXAS[k][1])
		if donas.size() != 1 or Trilha.da_epoca(ano) != donas[0]: buracos.append(ano)
	t.ok(buracos.is_empty(), "cada ano tem uma banda e só uma: %s" % str(buracos))
	var antes := Trilha.fixa
	Trilha.fixa = ""
	t.ok(Trilha.vez(0) == "tema" and Trilha.vez(1925) == "mudo" and Trilha.vez(1965) == "bossa" and Trilha.vez(2028) == "agora", "o menu toca o tema e a partida acompanha a época")
	Trilha.fixa = "neon"
	t.ok(Trilha.vez(0) == "tema" and Trilha.vez(1925) == "neon", "a banda fixa vale na partida e não no menu")
	Trilha.fixa = "não existe"
	t.ok(Trilha.vez(1925) == "mudo", "banda desconhecida volta para a época")
	Trilha.fixa = antes
	Trilha.prova("swing")
	t.ok(Trilha.vez(0) == "swing" and Trilha.vez(2028) == "swing", "a audição passa na frente")
	Trilha.prova("")


## Uma sala pintada com o nome errado abre transparente, por cima do jogo. Já aconteceu com o ateliê.
static func _cenarios(t: Variant) -> void:
	var fontes := _codigo()
	var sala := RegEx.create_from_string("SalaPintada\\.abrir\\(\\w+, \"([a-z_]+)\"")
	var pinta := RegEx.create_from_string("[tT]elao\\.(?:mostra|pintura|mini)\\(\"([a-z_]+)\"")
	var n := 0
	for a in fontes:
		for x in sala.search_all(fontes[a]) + pinta.search_all(fontes[a]):
			n += 1
			t.ok(Telao.tem(x.get_string(1)), "%s pede o cenário %s" % [a.get_file(), x.get_string(1)])
	t.ok(n >= 7, "%d pedidos de cenário conferidos" % n)
	for k in load("res://scripts/principal.gd").LUGARES: t.ok(Telao.tem(k), "o lugar %s tem cenário pintado" % k)
