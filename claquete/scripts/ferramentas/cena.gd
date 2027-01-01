extends RefCounted
## Mostra cenas e telas e salva as imagens em build/arte. Uso com xvfb:
##   --tool=cena --o=menu [--saida=pasta]
##   --tool=cena --o=lote [--hora=20] [--zoom=1 --x= --y=]
##   --tool=cena --o=jogo --vaga=t2027 [--ano0=2027 --pais=BR --porte=medio --semanas=90 --semente=42]
##        --lista='nome|lugar|{"aba":"venda"}|filme:cartaz;outro|elenco||pessoa:Q123'
## Com --vaga, a partida preparada pelo robô fica salva e as próximas fotos abrem na hora.

static var pasta := ProjectSettings.globalize_path("res://build/arte")


func rodar(jogo: Node, args: Dictionary) -> int:
	OS.low_processor_usage_mode = false
	Solar.trava = not args.has("simples")
	Solar.leve = args.has("leve")
	if args.has("saida"): pasta = args.saida
	if args.has("escala"): jogo.get_window().content_scale_factor = float(args.escala) / 100.0
	if args.has("claro"):
		Ui.modo(true)
		jogo.theme = Ui.tema()
	match String(args.get("o", "jogo")):
		"menu":
			jogo.mostrar_menu()
			if args.has("sorteio"): jogo.get_child(-1)._sortear_tudo()
			var menu := jogo.get_child(-1)
			if args.has("editor"): menu.editor.merge(JSON.parse_string(args.editor), true)
			if args.has("modelo"): menu.opt.merge(Visual.modelo(menu.opt, Visual.MODELOS[int(args.modelo)], menu.onde.ano), true)
			if args.has("faz"): menu.call(args.faz)
			if args.has("onde"): menu.onde.merge(JSON.parse_string(args.onde), true)
			if args.has("opt"): menu.opt.merge(JSON.parse_string(args.opt), true)
			if args.has("criacao"): menu.criacao.merge(JSON.parse_string(args.criacao), true)
			if args.has("logo"): Marca.vestir(menu.opt, Logotipo.modelo(String(args.logo).replace("_", " ")))
			if args.has("etapa"): menu.etapa(int(args.etapa))
			if args.has("vai"):   # outra cidade depois de aberta, para ver a viagem no mapa
				await jogo.get_tree().create_timer(0.8).timeout
				menu.pagina.find_children("*", "MesaViagem", true, false)[0].escolher(args.vai)
			await foto(jogo, args.get("nome", "menu"), float(args.get("seg", 1.2)))
		"lote":
			var m := partida(args)
			var c := Lote.new()
			jogo.add_child(c)
			c.monta(m)
			c.define_hora(float(args.get("hora", 15)))
			if args.has("zoom"): c.centra(CenaIso.tela(float(args.get("x", 58)), float(args.get("y", 50))), float(args.zoom), true)
			await foto(jogo, args.get("nome", "lote"), float(args.get("seg", 1.2)))
		"campanha": await _campanha(jogo, args)
		"trailer": await _trailer(jogo, args)
		"atores": await _atores(jogo, args)
		"marcas": await _marcas(jogo, args)
		"abertura": await _abertura(jogo, args)
		"fachadas": await _fachadas(jogo, args)
		"promo": await load("res://scripts/ferramentas/%s.gd" % ("promo_cel" if args.has("cel") else "promo_en" if args.has("en") else "promo")).new().rodar(jogo, args)
		"jogo":
			var m := partida(args)
			while not m.pendencias.is_empty() and not args.has("decisao"): m.decidir(0)
			jogo.iniciar(m)
			for x in String(args.get("lista", "lote||")).split(";", false):
				var q := x.split("|")
				await _uma(jogo, q[0], q[1] if q.size() > 1 else "", q[2] if q.size() > 2 else "", q[3] if q.size() > 3 else "", float(args.get("seg", 0.5)))
	if Fala.anota:
		var fa := FileAccess.open("%s/faltas_%d.json" % [pasta, OS.get_process_id()], FileAccess.WRITE)
		fa.store_string(JSON.stringify(Fala.faltas))
	return 0


## As telas da campanha e do tutorial: --o=campanha --ver=sala|sessao|lata|missao|pronta|premio|emperrou|manual|nova|guia
##   [--lata=set] [--quadro=2] [--estrelas=3] [--cap=1] [--feitas=3] [--lugar=roteiros]
func _campanha(jogo: Node, args: Dictionary) -> void:
	Banco.carregar()
	Campanha.ARQ = "user://fotos_campanha.cfg"
	Campanha.esquece()
	Campanha._abre().clear()
	Campanha.marca_visto("abertura")
	var id: String = args.get("lata", "rolo")
	for i in int(args.get("feitas", 0)):      # latas já vencidas, para a prateleira não aparecer vazia
		var r = load("res://scripts/ferramentas/teste_campanha.gd").jogar(Campanha.latas()[i].id)
		Campanha.fechar(r.m)
	jogo.mostrar_menu()
	var ver: String = args.get("ver", "sala")
	var seg := float(args.get("seg", 1.0))
	match ver:
		"sala": SalaCampanha.abrir(jogo, id)
		"sessao":
			var l := Campanha.lata(id)
			var qs: Array = Campanha.dados().abertura if args.has("abertura") else SalaCampanha.sessao(l)
			var c := Cinejornal.passar(jogo, qs)
			for k in int(args.get("quadro", 1)): c._mostra(k + 1 if k + 1 < qs.size() else k)
			c._veu = 0.0
			c._letras = 9999
			c._fala.visible_characters = -1
			c._t = float(args.get("t", 3.0))
			seg = 0.4
		"filme":         # a abertura e a sessão de uma lata, quadro a quadro, para montar um vídeo (rode com --fixed-fps 30)
			var qs: Array = ([{"cartela": "Campanha", "txt": Campanha.dados().titulo, "sub": Campanha.dados().frase}] + Campanha.dados().abertura if not args.has("so_lata") else []) + SalaCampanha.sessao(Campanha.lata(id))
			var c := Cinejornal.passar(jogo, qs)
			var n := 0
			var parado := 0
			while is_instance_valid(c) and not c._saindo and n < 4500:
				await RenderingServer.frame_post_draw
				var im: Image = jogo.get_viewport().get_texture().get_image()
				im.convert(Image.FORMAT_RGB8)
				im.save_jpg("%s/%05d.jpg" % [args.get("saida", "build/telas"), n], 0.92)
				n += 1
				parado = parado + 1 if c._letras >= c._total else 0
				if parado > (54 if c._total > 0 else 75):
					c.avanca()
					parado = 0
			print("filme: %d quadros" % n)
			Campanha.ARQ = "user://campanha.cfg"
			Campanha.esquece()
			return
		"manual": Manual.abrir(jogo, int(args.get("cap", 0)))
		"nova": jogo.get_child(0)._nova()
		"premio":
			var r = load("res://scripts/ferramentas/teste_campanha.gd").jogar(id)
			var g := Campanha.fechar(r.m)
			Missao.premio(jogo, Campanha.lata(id), g)
		"guia":
			var m := Mundo.novo("Estúdio Alvorada", "medio", 2027, "BR", 42, 0, Fundador.opcoes("BR", 2027).merged({"regras": MesaRegras.novas()}, true))
			Campanha.ligar_guia(m)
			jogo.iniciar(m)
			if args.has("lugar"):
				Campanha.conferir(m)
				Missao.ir(jogo, Missao.tarefa(m))
		_:
			var m := Campanha.comecar(id)
			var robo = load("res://scripts/ferramentas/teste_campanha.gd")
			for s in int(args.get("semanas", 0)):
				robo._maos(m, id)
				robo._decide(m)
				Campanha.conferir(m)
				if not m.avancar(): break
			if ver == "pronta":
				for a in Regras.LIA.tudo[1]: Assistente.entregar(m, a, true)
				while not Campanha.pronta(m) and Campanha.prazo(m) > 0:
					robo._maos(m, id)
					robo._decide(m)
					Campanha.conferir(m)
					if not m.avancar(): break
				robo._decide(m)
			jogo.iniciar(m)
			if ver == "missao": Missao.abrir(jogo)
			elif ver == "emperrou": Missao.emperrou(jogo)
			elif args.has("lugar"): Missao.ir(jogo, {"lugar": args.lugar, "aba": args.get("aba", "")})
	await foto(jogo, args.get("nome", "campanha_" + ver), seg)
	Campanha.ARQ = "user://campanha.cfg"
	Campanha.esquece()


## Quadros das aberturas animadas: --o=abertura [--qual=farol,neon] [--em=1.0,2.2,3.2,4.4] [--modelo=Terror]
## Com --varia=fundo|entrada|efeitos|modelos mostra cada opção da abertura montada à mão, uma por linha.
func _abertura(jogo: Node, args: Dictionary) -> void:
	Ui.limpar(jogo)
	var em: Array = String(args.get("em", "0.9,1.9,2.7,4.4")).split(",")
	var ls := []
	if args.has("varia"):
		var v: String = args.varia
		var base := Logotipo.modelo(String(args.get("modelo", "Superprodução")).replace("_", " ")).merged({"nome": "Lagoa Azul", "lema": "Histórias de perto"}, true)
		if v == "modelos": for x in Logotipo.MODELOS: ls.append(Logotipo.modelo(x[0]).merged({"nome": "Lagoa Azul", "lema": "Histórias de perto"}, true))
		else:
			for k in {"fundo": Logotipo.FUNDOS, "entrada": Logotipo.ENTRADAS, "efeitos": Logotipo.EFEITOS}[v]: ls.append(base.merged({"enfeites": [k]} if v == "efeitos" else {v: k}, true))
	else:
		var ids: Array = String(args.get("qual", ",".join(PackedStringArray(Abertura.LISTA.keys())))).split(",")
		for i in ids.size():
			var r := RandomNumberGenerator.new()
			r.seed = int(args.get("semente", 5)) + i
			var d := Marca.sortear(r, args.get("nome", ["Lagoa Azul", "Farol Filmes", "Casa do Vento", "Estúdio Alvorada", "Pássaro Preto"][i % 5]), "Histórias de perto")
			if args.has("material"): d.material = args.material
			if args.has("simbolo"): d.simbolo = args.simbolo
			d.abertura = ids[i]
			ls.append(d)
	var de := int(args.get("de", 0))
	ls = ls.slice(de, de + int(args.get("quantos", 99)))
	var col: int = em.size() * int(args.get("lado", 1))
	var g := Ui.grade(col, [], 4)
	jogo.add_child(g)
	var w := (1600.0 - 4.0 * col) / col
	for d in ls:
		for t in em:
			var a := Abertura.nova(d, false)
			a.custom_minimum_size = Vector2(w, w * 9.0 / 16.0)
			a.tocando = false
			a.t = float(t)
			g.add_child(a)
	await foto(jogo, args.get("nome_foto", "abertura"), 0.5)



## O portão e a caixa-d'água do lote com cada modelo de logotipo: --o=fachadas [--noite]
func _fachadas(jogo: Node, args: Dictionary) -> void:
	Ui.limpar(jogo)
	var base := ColorRect.new()
	base.color = Color("1c2440") if args.has("noite") else Color("86a76f")
	base.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	jogo.add_child(base)
	var i := 0
	for x in Logotipo.MODELOS:
		var d: Dictionary = Logotipo.modelo(x[0]).merged({"nome": ["Lagoa Azul", "Estúdio Alvorada", "Casa do Vento", "Bó"][i % 4]}, true)
		for q in [["portao", 15.0, 0.0], ["caixa_dagua", 13.0, 205.0]]:
			var im := Predios.imagem(q[0], q[1], {"nome": d.nome, "marca": d, "gato": i % 2 == 0}, false)
			var t := TextureRect.new()
			t.texture = ImageTexture.create_from_image(im.img)
			t.position = Vector2(8 + i % 5 * 318 + q[2], 4 + i / 5 * 300)
			if args.has("noite"): t.modulate = Color(0.35, 0.4, 0.62)
			jogo.add_child(t)
			if args.has("noite"):
				var l := TextureRect.new()
				l.texture = ImageTexture.create_from_image(Predios.imagem(q[0], q[1], {"nome": d.nome, "marca": d, "gato": i % 2 == 0}, true).img)
				l.position = t.position
				jogo.add_child(l)
		i += 1
	await foto(jogo, "fachadas", 0.3)


## Folhas de prova do ateliê: --o=marcas --folha=simbolos|molduras|letras|materiais|arranjos|sorteio
func _marcas(jogo: Node, args: Dictionary) -> void:
	for folha in String(args.get("folha", "simbolos,molduras,letras,materiais,arranjos,sorteio")).split(","):
		Ui.limpar(jogo)
		var base := ColorRect.new()
		base.color = Color("1b1217")
		base.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		jogo.add_child(base)
		var ls := []
		match folha:
			"simbolos": for k in Marca.SIMBOLOS: if k != "": ls.append([Marca.SIMBOLOS[k][0], {"nome": "Lagoa Azul", "simbolo": k, "moldura": "", "cores": ["241a22", "ffe9c4", "f7a13a"], "material": args.get("material", "chapado")}, "simbolo"])
			"molduras": for k in Marca.MOLDURAS: ls.append([Marca.MOLDURAS[k], {"nome": "Lagoa Azul", "simbolo": "coruja", "moldura": k, "cores": ["241a22", "ffe9c4", "f7a13a"], "material": args.get("material", "chapado")}, "simbolo"])
			"letras": for k in Marca.LETRAS: ls.append([Marca.LETRAS[k][0], {"nome": args.get("nome", "Casa do Vento"), "arranjo": "so_letras", "letra": k, "cores": ["241a22", "ffe9c4", "f7a13a"]}, ""])
			"materiais": for k in Lustro.MATERIAIS: ls.append([Lustro.MATERIAIS[k][0], {"nome": "Lagoa Azul", "lema": "Histórias de perto", "simbolo": args.get("simbolo", "farol"), "moldura": args.get("moldura", "anel"), "letra": "righteous", "cores": ["241a22", "ffe9c4", "f7a13a"], "material": k, "efeito": args.get("efeito", "")}, ""])
			"arranjos":
				for e in ["", "sombra", "halo", "contorno"]: for k in Marca.ARRANJOS: ls.append([Marca.ARRANJOS[k], {"nome": "Estúdio Alvorada", "lema": "Histórias de perto", "simbolo": "sol", "moldura": "anel" if k != "selo" else "", "letra": "limelight", "arranjo": k, "cores": ["241a22", "ffe9c4", "f7a13a"], "material": "ouro" if e == "" else "chapado", "efeito": e, "desde": 1932}, ""])
			"modelos": for x in Logotipo.MODELOS: ls.append([x[0], Logotipo.modelo(x[0]).merged({"nome": args.get("nome", "Lagoa Azul"), "lema": "Histórias de perto"}, true), ""])
			_:
				var r := RandomNumberGenerator.new()
				r.seed = int(args.get("semente", 3))
				for i in 30: ls.append(["", Marca.sortear(r, Nomes.estudio(r, ["BR", "US", "FR", "JP", "IN"][i % 5]), "Desde a primeira sessão" if i % 3 == 0 else ""), ""])
		var col: int = {"simbolos": 17, "modelos": 6, "molduras": 7, "letras": 7, "materiais": 5, "arranjos": 7}.get(folha, 6)
		var g := Ui.grade(col, [], 8)
		var alto := (900.0 - 16.0) / ceilf(ls.size() / float(col)) - 8.0
		for x in ls:
			var d := Marca.completa(x[1])
			var p := PanelContainer.new()
			p.add_theme_stylebox_override("panel", Ui.caixa(Color(d.cores[0]), 4, 8))
			var e := Emblema.novo(d, false, x[2])
			p.custom_minimum_size = Vector2((1600.0 - 16.0) / col - 8.0, alto)
			p.add_child(e)
			if x[0] != "": p.add_child(Ui.fixa(Ui.rot(x[0], 11), Color(Color(d.cores[1]), 0.7)))
			if x[0] != "": p.get_child(1).size_flags_vertical = Control.SIZE_SHRINK_END
			g.add_child(p)
		g.position = Vector2(8, 8)
		jogo.add_child(g)
		await foto(jogo, "marcas_" + folha, 0.4)


## --o=trailer --vaga=x [--genero=terror --seg=60 --promessa=fiel --semente=3 --fotos=2.0]: projeta o trailer de um filme da
## partida. Com --write-movie do Godot vira vídeo; com --fotos salva uma imagem a cada tantos segundos.
func _trailer(jogo: Node, args: Dictionary) -> void:
	var m := partida(args)
	jogo.m = m
	if args.has("logo"): Fundador.trocar_marca(m, Logotipo.modelo(String(args.logo).replace("_", " ")).merged({"lema": "Histórias de perto"}, true))
	var fs: Array = m.filmes.values().filter(func(x): return x.estudio == "jogador" and Trailer.pode(x) and (not args.has("genero") or x.genero == args.genero))
	if fs.is_empty():
		print("nenhum filme filmado nesta partida")
		return
	fs.sort_custom(func(a, b): return a.qualidade > b.qualidade)
	var f: Dictionary = fs[int(args.get("filme", 0)) % fs.size()]
	if args.has("logo"): f.marca = m.estudio.marca.duplicate(true)
	var tr: Dictionary = f.get("copia", {}) if args.has("copia") else Trailer.montar(m, f, {"seg": int(args.get("seg", 60)), "promessa": args.get("promessa", "fiel"), "semente": int(args.get("semente", 1)), "revela": 1})
	if args.has("estilo"): tr = Trailer.montar(m, f, {"seg": int(args.get("seg", 60)), "semente": int(args.get("semente", 1)), "estilo": args.estilo})
	if args.has("editado") and not f.get("trailer",{}).is_empty(): tr=f.trailer
	if tr.is_empty() or args.get("copia", "") == "nova": tr = Producao.Negativo.copia(m, f)
	if tr.is_empty(): return
	print("%s, %s: %d cortes, %.1f s, nota %d %s" % [f.titulo, f.genero, tr.cortes.size(), Trailer.duracao(tr.cortes), int(tr.get("nota", f.qualidade)), tr.get("itens", []).map(func(x): return "%s %d" % [x[0], int(x[1])])])
	var x := TocaTrailer.novo(m, f, tr, {"cheio": true})
	x.tudo = not args.has("cedo")
	jogo.add_child(x)
	x.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	x._barra.visible = false
	if not args.has("fotos"):
		while x._falta() > 0:   # no vídeo, a contagem de película fica de fora
			x._recolhe()
			OS.delay_msec(20)
		x._espera = 9.0
		await x.acabou
		print("Pico do barramento Trailer %.2f dB · medição digital, sem validação auditiva" % x.pico_db)
		return
	# Sem desenhar enquanto espera: rode com --fixed-fps 60 e retire se o jogo ganhar partículas de GPU.
	RenderingServer.render_loop_enabled = false
	var antes := Time.get_ticks_msec()
	while not x.pronto: await jogo.get_tree().process_frame
	print("aviso: %d imagens carregadas em %.1f s" % [x._tex.size(), (Time.get_ticks_msec() - antes) / 1000.0])
	RenderingServer.render_loop_enabled = true
	x.set_process(false)
	DirAccess.make_dir_recursive_absolute(pasta)
	var passo := float(args.fotos)
	var i := 0
	var t := 0.05
	while t < x.total:
		x.t = t
		x.tocando = false
		x._process(0.0)
		for k in 2: await RenderingServer.frame_post_draw
		jogo.get_viewport().get_texture().get_image().save_png("%s/t%03d.png" % [pasta, i])
		i += 1
		t += passo


static func partida(args: Dictionary) -> Mundo:
	if args.has("oficina"):
		var ensaio:=Mundo.novo("Lagoa Filmes","medio",2027,"BR",919,2)
		load("res://scripts/ferramentas/teste_oficina.gd").amostra(ensaio,args.oficina!="pre")
		return ensaio
	var vaga: String = args.get("vaga", "")
	if vaga != "" and Mundo.existe(vaga):
		var s := Mundo.abrir(vaga)
		if s:
			if args.has("series") and s.series.is_empty(): _series(s, args)
			return s
	var m := Mundo.novo("Estúdio Alvorada", args.get("porte", "medio"), int(args.get("ano0", 2027)), args.get("pais", "BR"), int(args.get("semente", 42)), int(args.get("bastidor", 0)))
	var robo = load("res://scripts/ferramentas/robo.gd")
	for i in int(args.get("semanas", 0)):
		robo._decide(m, 1.0)
		if i % 2 == 0: robo._projetos(m, 1.0)
		if not m.avancar(): break
	var ate: String = args.get("ate", "")   # segue até haver filme nesta fase
	for i in 80:
		if ate == "" or not m.meus(ate).is_empty(): break
		robo._decide(m, 1.0)
		robo._projetos(m, 1.0)
		if not m.avancar(): break
	if vaga != "": m.salvar(vaga)
	if args.has("series"): _series(m, args)
	return m


## --series=semanal:drama,curta:suspense --mais=60: cria séries na partida e deixa o tempo correr.
static func _series(m: Mundo, args: Dictionary) -> void:
	var robo = load("res://scripts/ferramentas/robo.gd")
	for x in String(args.series).split(","):
		var s := Series.criar(m, {"formato": x.get_slice(":", 0), "genero": x.get_slice(":", 1)})
		Series.escalar(m, s)
		m.estudio.caixa = maxf(m.estudio.caixa, s.custo_ep * 40.0)
		print("piloto de ", s.titulo, ": ", Series.gravar_piloto(m, s))
	for i in int(args.get("mais", 60)):
		robo._decide(m, 1.0)
		if not m.avancar(): break
	for s in m.series.values(): print(s.titulo, " | ", s.fase, " | ", s.canal, " | nota ", s.temporadas.map(func(t): return int(t.critica)), " | média ", s.temporadas.map(func(t): return snappedf(t.media, 0.1)), " | ", m.dinheiro(s.receita - s.gasto))
	if args.has("vaga"): m.salvar(args.vaga)


## Abre a busca de elenco no papel jovem do filme.
func args_mirim(jogo: Node, f: Dictionary) -> bool:
	for k in f.papeis.size():
		if Mirins.papel(f.papeis[k]) and f.papeis[k].ator == "": jogo.escalando = {"filme": f.id, "cargo": "p%d" % k}
	return true


func _uma(jogo: Node, nome: String, lugar: String, est: String, alvo: String, seg: float) -> void:
	var m: Mundo = jogo.m
	if alvo.begins_with("carreira"):   # carreira:vivida conta uma história e junta momentos no álbum
		if not m.fundador:
			var op := Fundador.opcoes(m.estudio.pais, m.ano())
			op.cidade = "poa"
			Fundador.comecar(m, op, true)
		if alvo.ends_with("vivida") and Vivencia.falta(m.fundador):
			Vivencia.conta(m, {"tracos": ["perfeccionismo", "garimpo"], "capitulos": {"infancia": "cabine", "trabalho": "cabos", "virada": "curta"}, "meta": "autoria", "assinatura": "fina"})
			for x in [["gato", "O gato preto do estúdio", "Ele atende por Claquete e dorme no arquivo."], ["mais_uma", "Só mais uma", "A nona tomada valeu a madrugada."], ["banda", "A banda da garagem", "Tocaram de graça e viraram trilha."], ["aniversario", "Bolo no set", "A equipe inteira cantou, fora do tom."]]:
				m.semana += 9
				Vivencia.album(m, x[0], x[1], x[2])
			var ami := Bastidores.inventar(m, "ator", "BR", "F", 33, 50.0)
			m.fundador.amizades[ami] = 1
			m.fundador.rivais[Bastidores.inventar(m, "direcao", "BR", "M", 45, 50.0)] = 1
		var ideia := Pauta.criar(m, true)
		var vaga := Diretoria.abrir_vaga(m, "executivo")
		for p in vaga.lista: Diretoria.entrevistar(m, p, ideia, true)
		jogo.estado("diretoria").vaga = vaga.id
	elif alvo.begins_with("casa"):   # um filme lançado, vendido ao streaming e já com audiência
		m.estudio.caixa += 900.0
		var r := Roteiro.criar(m, {"genero": "aventura", "publico": "12", "base": 78.0})
		var f := Producao.criar(m, r)
		m.filmes[f.id] = f
		m.escalar_tudo(f)
		Producao.sinal_verde(m, f)
		for i in 150:
			for p in m.pendencias: if p.tipo == "janela" and p.filme == f.id: m._vender_janela(f, p.opcoes[0])
			m.pendencias.clear()
			if f.fase == "pronto" and f.data < 0: m.agendar(f, m.semana + 2, "amplo", {"trailer": 14.0, "digital": 14.0}, "mundo")
			if f.has("no_ar") and f.no_ar.semanas.size() > 5: break
			m.avancar()
		jogo.filme_sel = f.id
		if f.has("no_ar"): jogo.estado("mercado").svc = f.no_ar.servico
	elif alvo.begins_with("selo"):   # selo com história: um filme certo, um errado, uma compra, um diretor e a loja
		m.estudio.caixa += 300.0
		if alvo != "selo:novo":
			Selo.fundar(m, "autor")
			for f in m.lancados().slice(-4): Selo.encerrou(m, f)
			m.estudio.selo.amor = 71.0
			m.estudio.selo.fas = 164.0
			for i in 60:
				if Selo.mercado(m) and Selo.mercado(m).s == m.semana and i > 20: break
				if m.pendencias: m.pendencias.clear()
				m.avancar()
				var ld := m.lancados()
				if i == 4 and ld: for k in Selo.PRODUTOS: Selo.lancar_produto(m, ld[-1], k)
				if i == 8: for id in Selo.candidatos(m).slice(0, 5): Selo.assinar(m, id)
			m.pendencias.clear()
			var k := Selo.mercado(m)
			if k: Selo.ofertar(m, k.filmes[0], 1.65)
	elif alvo.begins_with("rival"):   # rival ou rival:roteiro abre um lance; rival:placar inventa disputas para a foto
		var sub := alvo.get_slice(":", 1) if alvo.contains(":") else ""
		for i in 34:
			m.pendencias.clear()
			m.avancar()
		m.pendencias.clear()
		if sub == "placar":
			for f in m.lancados().slice(-3):
				var c: Dictionary = m.sortear(Concorrentes.casas(m).filter(func(x): return x.lancados > 0))
				var o: Dictionary = Concorrentes.filmes(m, c).filter(func(x): return x.bil > 0.0)[0]
				Concorrentes._marca_duelo(m, c, o, f, "aposta" if m.rng.randf() < 0.5 else "data", 3.0)
			Concorrentes._duelos(m)
		elif sub:
			for c in Concorrentes.casas(m): if m.pendencias.is_empty():
				c.rixa = 50.0 if sub != "parceria" else 10.0
				c.respeito = 60.0
				Concorrentes._tenta(m, sub, c)
			if m.pendencias.is_empty(): print("sem lance de ", sub)
			jogo.atualizar()
	elif alvo == "mirim":   # filme com papel jovem, ainda escalando
		for i in 400:
			var r := Roteiro.criar(m, {"publico": "livre", "genero": "aventura", "genero2": ""})
			if r.mirim != "heroi": continue
			var f := Producao.criar(m, r)
			m.filmes[f.id] = f
			jogo.filme_sel = f.id
			m.estudio.caixa += 200.0
			var v := Elenco.sugerir(m, f, "p0")
			if v: m.contratar(f, v[0][0], "p0", {"cache": v[0][2]})
			if args_mirim(jogo, f): break
			break
	elif alvo == "saga":   # uma franquia de mentira, já lançada, para fotografar
		var v := m.lancados().filter(func(x): return x.fase == "catalogo")
		v.sort_custom(func(a, b): return a.publico_nota > b.publico_nota)
		m.estudio.caixa += 900.0
		var f: Dictionary = v[0]
		Franquias.anunciar(m, f)
		for tipo in ["preludio", "derivado", "sequencia"]:
			var n := Franquias.criar(m, f, tipo, {"titulo": Franquias.titulos(m, f, tipo)[1 if tipo == "sequencia" else 0]})
			n.merge({"fase": "catalogo", "lancado": m.semana - 20, "critica": 71.0, "publico_nota": 74.0, "bilheteria": 90.0, "gasto": 30.0}, true)
			if tipo == "sequencia": f = n
		jogo.estado("roteiros").merge({"aba": "franquias", "saga": Franquias.nome(f), "saga_filme": f.id, "saga_tipo": "derivado"}, true)
	elif alvo.begins_with("filme:"):
		var fs := m.meus(alvo.substr(6))
		if fs: jogo.filme_sel = fs[-1].id
		else: print("sem filme na fase ", alvo.substr(6))
	elif alvo.begins_with("fest:"):    # inscreve o filme mais novo num festival e o leva até a sessão (fest:cannes:sessao)
		var c := Premios.festival(alvo.get_slice(":", 1))
		var fs := m.filmes.values().filter(func(x): return x.estudio == "jogador" and x.get("critica", 0) > 0)
		if fs:
			fs[-1].merge({"festival": c.id, "fest_fase": "selecionado", "comitiva": 2}, true)
			if alvo.ends_with("sessao"): Viagens.sessao(m, fs[-1], c)
		for id in ["paris", "rio", "toquio", "gize"]: m.viagens.visitas[id] = {"s": m.semana, "achado": 1}
	elif alvo.begins_with("set:"):     # set:bar:2:digital põe o filme mais novo a rodar uma cena no bar, já na ação, do jeito digital
		var fs := m.filmes.values().filter(func(x): return x.estudio == "jogador" and not x.cenas.is_empty() and x.papeis[0].ator != "")
		var f: Dictionary = fs[-1]
		var pd := alvo.split(":")
		f.fase = "pre" if "pre" in pd else "filmagem"
		if CenarioIso.SETS.has(pd[1]): f.cenas[0].merge({"set": pd[1], "ext": not CenarioIso.SETS[pd[1]].has("parede") or CenarioIso.SETS[pd[1]].has("alto"), "noite": pd.size() > 4, "filmada": -1, "abordagem": pd[3] if pd.size() > 3 and pd[3] != "pre" else "texto"}, true)
		jogo.estado("filmes").merge({"aba": "set", "cena_" + f.id: 0}, true)
		jogo.filme_sel = f.id
	elif alvo.begins_with("aberto:"):  # aberto:3 ou aberto:fim: teste aberto para o papel principal de um filme novo
		var r := Roteiro.criar(m, {"genero": "drama"})
		r.preco = 0.0
		m.roteiros.append(r)
		var f := m.comprar_roteiro(r.id)
		f.equipe.direcao.id = Elenco.sugerir(m, f, "direcao", 1)[0][0]
		var n := NoiteTeste.new()
		jogo.noite(n, {"filme": f.id, "cargo": "p0", "ids": Olheiros.teste_aberto(m, f, "p0")})
		if alvo.ends_with("dupla"):
			n.pula()
			if n.ids: n._ler(n.ids[0])
		elif alvo.ends_with("fim"): n.pula()
		else:
			for i in int(alvo.substr(7)): n.segue()
		n.falta = 99.0
		seg = 5.0
	elif alvo.begins_with("solta:"):   # filme pronto, sem data marcada
		var fs := m.meus("pronto")
		if fs:
			fs[-1].data = -1
			jogo.filme_sel = fs[-1].id
	elif alvo.begins_with("rua:"):     # reúne os contratados na rua e aproxima; o ponteiro para no primeiro
		var k := 0
		for id in jogo.lote.elenco:
			var g: Figurante = jogo.lote.elenco[id].g
			g.gx = 52.0 + (k % 5) * 2.3
			g.gy = 52.0 + (k / 5) * 2.6
			g.faz("parado", [45.0, 0.0, 90.0][k % 3]) if k % 4 != 3 else g.faz("anda")
			g.rota.clear()
			k += 1
		jogo.lote.centra(CenaIso.tela(57, 54), float(alvo.substr(4)), true)
		await jogo.get_tree().process_frame
		if k: jogo.lote.passou(jogo.lote.elenco.values()[0].g.position + Vector2(0, -20))
	elif alvo.begins_with("tom:"):     # filme novo com tom adulto (tom:thriller:2)
		var tid := alvo.get_slice(":", 1)
		var t: Dictionary = Banco.bastidores.tons.filter(func(x): return x.id == tid)[0]
		var r := Roteiro.criar(m, {"genero": t.generos[0], "publico": "16"})
		r.preco = 0.0
		m.roteiros.append(r)
		var f := m.comprar_roteiro(r.id)
		print("tom ", tid, ": ", Censura.definir(m, f, tid, int(alvo.get_slice(":", 2))))
		jogo.filme_sel = f.id
	elif alvo.begins_with("carta:"):   # abre uma decisão dos bastidores: carta:favor, carta:casal, carta:crise, carta:denuncia
		m.pendencias.clear()
		for i in 30: if m.pendencias.is_empty(): Bastidores._acontece({"casal": "carta"}.get(alvo.substr(6), alvo.substr(6)), m)
		if m.pendencias.is_empty(): print("sem carta de ", alvo.substr(6))
		jogo.atualizar()
	elif alvo.begins_with("decisao:"): # qualquer decisão do jogo: decisao:favor:sobrinho, decisao:janela:muitas (lista em decisoes.gd)
		if alvo.ends_with(":fim"): jogo.m.fim = "falencia"
		elif not load("res://scripts/ferramentas/decisoes.gd").por(m, alvo.trim_prefix("decisao:")): print("sem decisão ", alvo)
		jogo.atualizar()
	elif alvo.begins_with("noite:"):   # noite:estreia:4 abre a estreia do filme mais novo no quinto momento; noite:gala:2 abre a última festa com o estúdio
		var fs := m.filmes.values().filter(func(x): return x.estudio == "jogador" and not x.get("semanas_bil", []).is_empty())
		m.pendencias.clear()
		if alvo.get_slice(":", 1) == "estreia": m.pendencias.append({"tipo": "estreia", "filme": fs[-1].id, "titulo": "", "texto": "", "opcoes": [{"t": "", "det": "", "custo": 0.0, "r": ""}]})
		else:
			var qs := m.premiacoes.filter(func(q): return q.cats.any(func(c): return c.indicados.any(func(x): return x.meu)) and q.get("festival", false) == alvo.contains("festival"))
			var q: Dictionary = qs[0] if qs else m.premiacoes[0]
			if alvo.contains("venceu"):    # só para a foto: o filme mais novo do estúdio leva três prêmios
				q = q.duplicate(true)
				q.cerimonia = "oscar"
				m.premiacoes.push_front(q)
				for c in q.cats:
					if c.cat not in ["filme", "atriz", "ator", "roteiro"]: continue
					var pes := ""
					for x in fs[-1].papeis: if pes == "" and m.pessoa(x.ator).get("sexo", "") == {"atriz": "F", "ator": "M"}.get(c.cat, "-"): pes = x.ator
					if c.cat in ["ator", "atriz"] and pes == "": continue
					c.indicados.push_front({"obra": fs[-1].id, "pessoa": pes, "titulo": fs[-1].titulo, "nota": 90.0, "meu": true, "real": false})
					c.merge({"meu": c.cat != "roteiro", "vence": fs[-1].id if c.cat != "roteiro" else c.vence, "pessoa": pes if c.cat != "roteiro" else c.pessoa}, true)
			m.pendencias.append({"tipo": "festa", "titulo": q.nome, "texto": "", "cerimonia": q.cerimonia, "ano": q.ano, "opcoes": [{"t": "", "det": "", "custo": 0.0, "r": ""}]})
		jogo.atualizar()
		var no_: Noite = jogo.camada.get_child(0)
		for i in int(alvo.get_slice(":", 2)): no_.segue()
		if alvo.ends_with(":fim"): no_.pula()
	elif alvo.begins_with("pessoa:"): jogo.pessoa_sel = alvo.substr(7)
	elif alvo.begins_with("escala:"):
		var fs := m.meus("desenvolvimento")
		if fs: jogo.escalando = {"filme": fs[-1].id, "cargo": alvo.substr(7)}
	if lugar == "": jogo.fechar()
	else:
		var d = JSON.parse_string(est) if est != "" else {}
		if d is Dictionary: jogo.estado(lugar).merge(d, true)
		jogo._abre(lugar)
	if alvo.begins_with("caderno:"):
		var ds := m.meus("desenvolvimento")
		var f: Dictionary = ds[0] if ds else m.comprar_roteiro(m.roteiros[0].id)
		if alvo.ends_with("gente"): Caderno.gente(jogo, {"iso": "KR", "sexo": "F", "idade": 30, "atual": f.papeis[0].nome}, func(_n, _i): pass)
		else:
			jogo.estado("caderno").favoritos = ["Cais sem Nome", "Garoa"]
			Caderno.titulos(jogo, f, f.titulo, func(_t): pass)
	if alvo.begins_with("faz:"):       # chama um método da tela aberta, ou de uma peça dela, antes da foto: faz:_varia
		await foto(jogo, nome, 0.1)
		var onde: Node = jogo.tela_no if jogo.tela_no else jogo
		for x in [onde] + onde.find_children("*", "", true, false) + [jogo] + jogo.find_children("*", "", true, false):
			if x.has_method(alvo.get_slice(":", 1)):
				x.callv(alvo.get_slice(":", 1), str_to_var(alvo.get_slice(":", 2)) if alvo.get_slice_count(":") > 2 else [])
				break
	if alvo.begins_with("lia"):        # gaveta da assistente: lia, lia:piloto, lia:diario ou lia:pede:quero um terror
		jogo.lia.aba = alvo.get_slice(":", 1) if alvo.get_slice_count(":") == 2 else "agora"
		jogo.lia.abre()
		if alvo.get_slice_count(":") > 2: jogo.lia._pede(alvo.get_slice(":", 2))
	if alvo == "loja": Balcao.abrir(jogo)
	if alvo == "loja:fim": Balcao.fim_da_parte_gratis(jogo)
	if alvo == "loja:comprou":
		Loja.eu.compra("aporte_2")
		Balcao.abrir(jogo)
		Loja.eu.compra(Loja.COMPLETA)
	if alvo == "central": jogo.central()
	if alvo == "pausa": jogo.menu_pausa()
	if alvo.begins_with("carretel:") and jogo.hud.carreteis:   # carretel:1 solta a película de Gente
		Ui.calmo = true
		jogo.hud.carreteis.abre(int(alvo.substr(9)), true)
	if alvo == "busca": jogo.busca()
	if alvo.begins_with("agenda"):     # agenda, agenda:8 ou agenda:-18 escolhem a semana a partir de hoje, com latas de mentira que não tocam no disco
		var latas := {}
		for x in [["semana", -1], ["copia0", -5], ["copia1", -18], ["copia2", -31], ["depois", 7]]:
			var s_: int = m.semana + x[1]
			if s_ >= 0: latas[s_] = {"vaga": x[0], "semana": s_, "nome": "Cópia", "txt": "%s, %s em caixa, %d filmes lançados" % [m.data_txt(s_), m.dinheiro(m.estudio.caixa), m.lancados().size()]}
		Folhinha.abrir(jogo, m.semana + (int(alvo.get_slice(":", 1)) if alvo.contains(":") else 0), latas)
	if alvo.begins_with("contagem"):   # o contador da viagem até uma data: contagem ou contagem:para
		jogo.destino = {"nome": "Estreia de Noite Americana", "de": m.semana - 3, "ate": m.semana + 9}
		jogo.define_veloc(0 if alvo.ends_with("para") else 3)
		jogo.hud.viagem()
		jogo.set_process(false)
	if alvo.begins_with("opcoes"): jogo.opcoes(alvo.get_slice(":", 1) if alvo.contains(":") else "tela")
	if alvo.begins_with("escalacao"):  # escalacao ou escalacao:estrelas
		if m.meus("desenvolvimento").is_empty(): m.comprar_roteiro(m.roteiros[0].id)
		Escalacao.abre(jogo, m.meus("desenvolvimento")[-1])
		if alvo.contains(":"):
			var es: Escalacao = jogo.camada.find_children("*", "Escalacao", true, false)[0]
			es.estilo = alvo.get_slice(":", 1)
			es._mostra()
	if alvo.begins_with("rola:"):      # desce todas as áreas de rolagem antes da foto: rola:600
		await foto(jogo, nome, 0.1)
		for s in jogo.tela_no.find_children("*", "ScrollContainer", true, false): s.scroll_vertical = int(alvo.substr(5))
	if alvo.begins_with("set:"):       # espera os desenhos e chega ao momento pedido: 0 preparo, 1 claquete, 2 ação, 3 corta
		var pal: SetIso = jogo.tela_no.find_children("*", "SetIso", true, false)[0]
		while pal.estado != int(alvo.get_slice(":", 2)): pal._proximo()
		pal.falta = 99.0
		seg = 1.5
	await foto(jogo, nome, seg)
	jogo.lia.fecha()
	jogo._fecha_camada()


static func foto(jogo: Node, nome: String, seg := 0.6) -> void:
	# Sem placa de vídeo, desenhar quadro que ninguém guarda é o que mais demora: a tela só volta a ser pintada no fim.
	var t0 := Time.get_ticks_msec()
	RenderingServer.render_loop_enabled = false
	for i in 4: await jogo.get_tree().process_frame
	while Fabrica.ocupada() and Time.get_ticks_msec() - t0 < 40000: await jogo.get_tree().process_frame
	await jogo.get_tree().create_timer(seg).timeout
	RenderingServer.render_loop_enabled = true
	for i in 3: await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(pasta)
	var im := jogo.get_viewport().get_texture().get_image()
	im.save_png("%s/%s.png" % [pasta, nome])
	print("foto ", nome, " ", Time.get_ticks_msec() - t0, " ms")
	_confere(jogo, nome, im)


## Lê a foto pronta e acusa texto difícil de ler (contraste abaixo de 3) ou cortado pela borda da janela.
static func _confere(jogo: Node, nome: String, im: Image) -> void:
	var tela := Rect2(Vector2.ZERO, im.get_size())
	var ruins := {}
	var topo: Control = jogo.camada if jogo.get("camada") and jogo.camada.visible else jogo
	for l in topo.find_children("*", "Label", true, false) + topo.find_children("*", "Button", true, false):
		if not l.is_visible_in_tree() or l.text.strip_edges() == "" or (l is Button and l.disabled): continue
		if jogo.get("lia") and jogo.lia.visible and not jogo.lia.is_ancestor_of(l) and topo == jogo: continue
		var r: Rect2 = l.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, l.size)
		var vis := r.intersection(tela)
		var solto := true
		var a := 1.0
		var p: Node = l
		while p is Control:
			a *= p.modulate.a * (p.self_modulate.a if p == l else 1.0)
			if p is ScrollContainer or p.clip_contents:
				solto = false
				vis = vis.intersection(p.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, p.size))
			p = p.get_parent()
		if solto and not tela.grow(1).encloses(r) and vis.has_area(): ruins["cortado: " + l.text.left(40)] = true
		if vis.size.x < 8 or vis.size.y < 8 or a < 0.6: continue
		var luzes := []
		for y in 9: for x in 24: luzes.append(Ui.luz(im.get_pixelv(Vector2i(vis.position + vis.size * Vector2((x + 0.5) / 24.0, (y + 0.5) / 9.0)))))
		luzes.sort()
		var fundo: float = luzes[luzes.size() / 2]
		var cor := Ui.luz(l.get_theme_color("font_color"))
		var k := (maxf(cor, fundo) + 0.05) / (minf(cor, fundo) + 0.05)
		if k < 3.0: ruins["contraste %.1f: %s" % [k, l.text.left(40).replace("\n", " ")]] = true
	# no celular, cartões um embaixo do outro com meia tela vazia ao lado
	if Ui.cel:
		for g in topo.find_children("*", "HFlowContainer", true, false):
			var fs: Array = g.get_children().filter(func(c): return c is Control and c.visible)
			if not g.is_visible_in_tree() or fs.size() < 3 or fs.any(func(c): return c.size.x < 90.0 or c.size.x > g.size.x * 0.62 or c.position.x > 1.0): continue
			ruins["coluna sozinha: %d de %d (%d peças)" % [fs[0].size.x, g.size.x, fs.size()]] = true
	for x in ruins.keys().slice(0, 8): print("aviso ", nome, " ", x)


## Os atores em movimento, uma linha por tipo de cena e uma coluna por instante:
## --o=atores [--tipos=dialogo,luta --plano=geral --tempos=4 --passo=0.3 --w=900 --semente=1]
func _atores(jogo: Node, args: Dictionary) -> void:
	Ui.limpar(jogo)
	var tipos := String(args.get("tipos", "dialogo,luta,perseguicao,numero")).split(",")
	var n := int(args.get("tempos", 4))
	var w := int(args.get("w", 900))
	var h := w * 9 / 16
	var m := Mundo.novo("Estúdio Alvorada", "medio", 2027, "BR", int(args.get("semente", 1)))
	var ds := []
	for i in tipos.size():
		var ro := Roteiro.criar(m, {"genero": Banco.GEN[(i * 3 + int(args.get("semente", 1))) % Banco.GEN.size()]})
		var f := {"id": "a%d" % i, "genero": ro.genero, "epoca": ro.epoca, "temas": ro.temas, "loc": Banco.locacoes[i % Banco.locacoes.size()].id, "papeis": ro.papeis, "cenas": ro.cenas, "formato": "cor"}
		var k := 0
		for j in ro.cenas.size(): if ro.cenas[j].quem.size() > 1: k = j
		var d := Quadro.dados(m, f, k, {"plano": args.get("plano", "geral"), "semente": i, "adereco": "chave"})
		d.tipo = tipos[i]
		d.vivo = true
		ds.append(d)
	var v := []
	v.resize(ds.size())
	var antes := Time.get_ticks_msec()
	WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(func(i): v[i] = Quadro.camadas(ds[i], w), ds.size(), 4))
	print("aviso: camadas em %d ms" % (Time.get_ticks_msec() - antes))
	var tela := SubViewport.new()
	tela.size = Vector2i(w * n, h * ds.size())
	tela.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	jogo.add_child(tela)
	for i in v.size():
		TocaTrailer.para_tela(v[i])
		for j in n:
			var c := Control.new()
			c.position = Vector2(j * w, i * h)
			c.size = Vector2(w, h)
			c.clip_contents = true
			var corte := {"dur": 4.0, "foco": ds[i].foco, "legenda": "A carta chegou ontem de manhã."}
			c.draw.connect(func():
				var r := Rect2(Vector2.ZERO, c.size)
				c.draw_texture_rect(v[i].fundo, r, false)
				c.draw_texture_rect(v[i].gente, r, false)
				var us := Time.get_ticks_usec()
				for a in v[i].atores:
					if a.has("partes"): Interpretacao.desenhar(c, a, corte, 0.4 + j * float(args.get("passo", 0.3)), r, false)
				if j == 0: print("aviso: atores em %.2f ms" % ((Time.get_ticks_usec() - us) / 1000.0))
				c.draw_texture_rect(v[i].frente, r, false))
			tela.add_child(c)
	for k in 3: await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(pasta)
	tela.get_texture().get_image().save_png("%s/%s.png" % [pasta, args.get("nome", "atores")])
	tela.queue_free()
