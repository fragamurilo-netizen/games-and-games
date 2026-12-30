extends RefCounted
## Folhas de contato do motor 2D, sem precisar de tela: --tool=arte --o=rostos|idades|angulos|cabelos ...

const SAIDA := "res://build/arte"


## Amostra do gerador: --o=nomes [--ano=1960 --quantos=10]
func nomes(args: Dictionary) -> Image:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(args.get("semente", 3))
	var ano := int(args.get("ano", 2027))
	for iso in ["BR", "US", "KR", "JP", "FR", "NG", "IN", "RU", "EG", "MX", "CN", "SE"]:
		var v := []
		for i in 6: v.append(Nomes.pessoa(rng, iso, "MF"[i % 2], ano - 35))
		print(iso, ": ", ", ".join(v), "   | estúdios: ", Nomes.estudio(rng, iso), ", ", Nomes.estudio(rng, iso))
	for e in ["antiguidade", "medieval", "sec19", "espaco", "fabula"]:
		var v := []
		for i in 6: v.append(Nomes.personagem(rng, ["IT", "GR", "EG", "FR", "BR", "JP"][i], "FM"[i % 2], e, 30, ano))
		print(e, ": ", ", ".join(v))
	var m := Mundo.novo("Teste", "medio", ano, "BR", 7)
	for g in Banco.GEN:
		var r := Roteiro.criar(m, {"genero": g})
		var t0 := Time.get_ticks_usec()
		var l = Nomes.leva(m, rng, r, int(args.get("quantos", 10)), {"palavra": args.get("palavra", ""), "estilo": args.get("estilo", "tudo")})
		print("%s (%d ms): " % [g, (Time.get_ticks_usec() - t0) / 1000], " | ".join(l.map(func(x): return "%s %d" % x if false else "%s [%d]" % [x[0], x[1].v])))
	return Image.create_empty(8, 8, false, Image.FORMAT_RGBA8)


func rodar(args: Dictionary) -> int:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SAIDA))
	var t := Time.get_ticks_msec()
	for o in String(args.get("o", "rostos")).split(","):
		var im: Image = call(o, args)
		im.save_png(SAIDA + "/%s.png" % args.get("nome", o))
		print("%s: %s em %d ms" % [o, im.get_size(), Time.get_ticks_msec() - t])
	return 0


func grade(celulas: Array, colunas: int, w: int, h: int, fundo := Color("cfd6db")) -> Image:
	var im := Image.create_empty(colunas * w, ceili(float(celulas.size()) / colunas) * h, false, Image.FORMAT_RGBA8)
	im.fill(fundo)
	for i in celulas.size():
		im.blend_rect(celulas[i], Rect2i(0, 0, w, h), Vector2i((i % colunas) * w, (i / colunas) * h))
	return im


func cabeca(f: Dictionary, op := {}, w := 200, h := 240) -> Image:
	var s := Svg.new()
	var r := Rosto.new(s, f, op)
	var c := Cabelo.new(r)
	c.tras()
	s.forma(Svg.ret(-0.36, 0.6, 0.72, 1.4), s.linear(Vector2(0, 0.8), Vector2(0, 1.5), [[0.0, r.sombra(0.8)], [1.0, r.pele]]))
	r.desenha()
	c.sombra()
	c.frente()
	c.oculos()
	c.chapeu()
	return s.imagem(w, h, Rect2(-1.35, -1.5, 2.7, 3.24))


func rostos(args: Dictionary) -> Image:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(args.get("semente", 5))
	var l := []
	for i in 24:
		var f := Fisico.sortear(rng, {"regiao": Fisico.REGIOES.keys()[i % 9]})
		l.append(cabeca(f, {"idade": rng.randf_range(20, 62), "expr": ["neutro", "sorriso", "serio", "charme"][i % 4], "vira": [0.0, 18.0, -18.0, 28.0][i % 4]}))
	return grade(l, 8, 200, 240)


func grandes(args: Dictionary) -> Image:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(args.get("semente", 9))
	var l := []
	for i in 8:
		var f := Fisico.sortear(rng, {"regiao": Fisico.REGIOES.keys()[(i * 2 + 1) % 9]})
		l.append(cabeca(f, {"idade": rng.randf_range(22, 66), "expr": ["sorriso", "neutro", "charme", "determinado"][i % 4], "vira": [0.0, 22.0, -14.0, -28.0][i % 4]}, 400, 480))
	return grade(l, 4, 400, 480)


func corpo(f: Dictionary, op: Dictionary, w: int, h: int, tipo := "inteiro") -> Image:
	var s := Svg.new()
	op = op.duplicate()
	op.malha_corpo = clampf(h / Corpo.quadro(tipo, 16.4).size.y * (0.62 if tipo == "inteiro" else 0.42), 10.0, 40.0)
	var c := Corpo.new(s, f, op)
	if tipo == "inteiro":
		c.desenha()
	else:
		c.busto()
	return s.imagem(w, h, Corpo.quadro(tipo, 16.4))


## A vida inteira da mesma pessoa, uma por linha: --o=idades [--n=3 --anos=5,8,11,14,17,25,40,55,70,85 --corpo]
func idades(args: Dictionary) -> Image:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(args.get("semente", 21))
	var l := []
	var anos := Array(String(args.get("anos", "5,8,11,14,17,25,40,55,70,85")).split(",")).map(func(x): return float(x))
	for i in int(args.get("n", 3)):
		var f := Fisico.sortear(rng, {"fem": float(i % 2), "regiao": Fisico.REGIOES.keys()[(i * 4 + int(args.get("salta", 0))) % 9]})
		for a in anos:
			var op := {"idade": a, "roupa": "camisa", "vira": 8.0, "expr": args.get("expr", "neutro")}
			if not args.has("corpo"):
				var gw := int(args.get("w", 200))
				l.append(cabeca(f, op, gw, gw * 6 / 5) if not args.has("busto") else corpo(f, op, 200, 240, "busto"))
				continue
			# corpo inteiro na mesma régua: o chão é o mesmo e a altura é a de verdade
			var s := Svg.new()
			var c := Corpo.new(s, f, op)
			c.desenha()
			var k := c.cm()
			l.append(s.imagem(150, 400, Rect2(-34.0 / k, c.tot - 1.0 - 182.0 / k, 68.0 / k, 190.0 / k)))
	return grade(l, anos.size(), 150 if args.has("corpo") else int(args.get("w", 200)), 400 if args.has("corpo") else int(args.get("w", 200)) * 6 / 5)


func bustos(args: Dictionary) -> Image:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(args.get("semente", 21))
	var l := []
	var rs := ["terno", "vestido", "couro", "gala", "smoking", "epoca_f", "camisa", "hanbok", "armadura", "sari", "espacial", "quimono", "cowboy", "blazer", "heroi", "camiseta"]
	for i in 16:
		var f := Fisico.sortear(rng, {"fem": float(i % 2), "regiao": Fisico.REGIOES.keys()[(i * 4 + 2) % 9]})
		l.append(corpo(f, {"idade": rng.randf_range(22, 60), "roupa": rs[i], "vira": [0.0, 16.0, -20.0, 0.0][i % 4], "expr": ["neutro", "sorriso", "determinado", "charme"][(i / 2) % 4]}, 200, 240, "busto"))
	return grade(l, 8, 200, 240)


## Poucos corpos, grandes, para julgar o desenho: --o=provador --roupas=terno,seda [--poses=parado,mostra --idade=30 --w=320 --sexo=1,0 --semente=5]
func provador(args: Dictionary) -> Image:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(args.get("semente", 5))
	var rs := String(args.get("roupas", "camiseta,terno,cetim,denim,vestido_curto,bermuda")).split(",")
	var ps := String(args.get("poses", "parado,relaxado,mostra,cintura")).split(",")
	var w := int(args.get("w", 320))
	var l := []
	for i in rs.size():
		var r: Dictionary = Moda.modelo(rs[i])
		var fe := 1.0 if r.perna in ["longa", "media", "franja", "armada", "lapis"] and rs[i] not in ["toga", "manto"] else float(i % 2)
		if args.has("sexo"): fe = float(String(args.sexo).split(",")[i % String(args.sexo).split(",").size()])
		var f := Fisico.sortear(rng, {"fem": fe})
		if args.has("peso"): f.peso = float(args.peso)
		var op := {"idade": float(args.get("idade", rng.randf_range(22, 50))), "roupa": rs[i], "pose": ps[i % ps.size()], "vira": [0.0, 16.0, -20.0][i % 3]}
		l.append(corpo(f, op, w, w * 26 / 10) if not args.has("perto") else perto_do_corpo(f, op, w, String(args.perto)))
	return grade(l, int(args.get("cols", 6)), w, w * 26 / 10 if not args.has("perto") else w)


## Um pedaço ampliado: --perto=x,y,lado em unidades de desenho.
func perto_do_corpo(f: Dictionary, op: Dictionary, w: int, onde: String) -> Image:
	var s := Svg.new()
	Corpo.new(s, f, op).desenha()
	var v := onde.split_floats(",")
	return s.imagem(w, w, Rect2(v[0], v[1], v[2], v[2]))


func corpos(args: Dictionary) -> Image:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(args.get("semente", 33))
	var l := []
	var rs: Array = Corpo.ROUPAS.keys()
	var ps: Array = Corpo.POSES.keys()
	for i in int(args.get("n", 20)):
		var k := i + int(args.get("de", 0))
		var fe := 1.0 if Corpo.ROUPAS[rs[k % rs.size()]].perna in ["longa", "media", "franja", "armada", "lapis"] and rs[k % rs.size()] not in ["toga", "manto"] else 0.0
		var f := Fisico.sortear(rng, {"fem": fe})
		l.append(corpo(f, {"idade": rng.randf_range(22, 60), "roupa": rs[k % rs.size()], "pose": ps[i % ps.size()], "vira": [0.0, 16.0, -20.0][i % 3]}, 160, 416))
	return grade(l, 10, 160, 416)


func bonecos(args: Dictionary) -> Image:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(args.get("semente", 4))
	var l := []
	var rs := ["terno", "gala", "camisa", "vestido", "couro", "executiva", "xadrez", "melindrosa", "smoking", "sobretudo", "heroi", "epoca_f"]
	for i in 12:
		var fe := 1.0 if i % 2 else 0.0
		var f := Fisico.sortear(rng, {"fem": fe})
		l.append(Boneco.folha(f, {"idade": rng.randf_range(22, 70), "roupa": rs[i], "esc": 50.0}, ["anda", "parado", "camera", "aplaude", "vara", "trofeu", "claquete", "acena", "senta", "flash", "celebra", "fala"][i], 1, [45, 90, 180, 225, 315, 0], 130, 130))
	return grade(l, 12, 130, 780)


func boneco_zoom(args: Dictionary) -> Image:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(args.get("semente", 4))
	var l := []
	var rs := ["terno", "gala", "camisa", "melindrosa", "couro", "executiva", "xadrez", "vestido"]
	for i in 8:
		var fe := 1.0 if i % 2 else 0.0
		var f := Fisico.sortear(rng, {"fem": fe})
		l.append(Boneco.folha(f, {"idade": rng.randf_range(22, 70), "roupa": rs[i], "esc": 110.0}, ["anda", "parado", "camera", "aplaude", "parado", "trofeu", "claquete", "acena"][i], 1, [[45, 100][i % 2], [225, 0][i % 2]], 200, 280))
	return grade(l, 8, 200, 560)


func predios(args: Dictionary) -> Image:
	var noite: bool = args.has("noite")
	var im := Image.create_empty(1600, 1500, false, Image.FORMAT_RGBA8)
	im.fill(Color("1c2740") if noite else Color("aebd9a"))
	var x := 0; var y := 0; var alt := 0
	for n in String(args.get("quais", ",".join(Predios.PLANTA.keys()))).split(","):
		var r := Predios.imagem(n, 15.0, {"nome": "Filmdom", "letreiro": "A Noite do Farol", "tipo": args.get("tipo", "faroeste")}, noite)
		var g: Image = r.img
		if x + g.get_width() > 1600:
			x = 0; y += alt; alt = 0
		im.blend_rect(g, Rect2i(Vector2i.ZERO, g.get_size()), Vector2i(x, y))
		x += g.get_width(); alt = maxi(alt, g.get_height())
	return im


## As quatro maquetes da mesa do contrato: apagadas em cima, com as luzes somadas embaixo.
func maquetes(args: Dictionary) -> Image:
	var im := Image.create_empty(1640, 900, false, Image.FORMAT_RGBA8)
	im.fill(Color("6b4326"))
	var x := 10
	for porte in MaqueteEstudio.PLANTA:
		var w: int = {"sala": 220, "independente": 340, "medio": 460, "gigante": 580}[porte]
		var g := MaqueteEstudio.imagem(porte, args.get("casa", "Alvorada"), w)
		im.blend_rect(g, Rect2i(Vector2i.ZERO, g.get_size()), Vector2i(x, 440 - g.get_height()))
		g = MaqueteEstudio.imagem(porte, args.get("casa", "Alvorada"), w, true)
		im.blend_rect(g, Rect2i(Vector2i.ZERO, g.get_size()), Vector2i(x, 890 - g.get_height()))
		x += w + 6
	return im


func trofeus(args: Dictionary) -> Image:
	var w := int(args.get("w", 173))
	var h := int(w * 1.389)
	var l := []
	for id in Trofeu.DE:
		var s := Svg.new()
		Trofeu.desenha(s, Trofeu.DE[id][0], Trofeu.DE[id][1])
		l.append(s.imagem(w, h, Rect2(-0.4, -1.06, 0.8, 1.111)))
	return grade(l, 12, w, h, Color("1a1f2a"))


## Cenas de um filme em vários enquadramentos: --o=cenas [--sets=1 --genero=terror --plano=dois --ano=1955 --n=30 --w=320 --colunas=6]
func cenas(args: Dictionary) -> Image:
	var ano := int(args.get("ano", 2027))
	var m := Mundo.novo("Estúdio Alvorada", "medio", ano, "BR", 7)
	var w := int(args.get("w", 320))
	var n := int(args.get("n", 36))
	var gs: Array = [args.genero] if args.has("genero") else Banco.GEN
	var ds := []
	for i in n:
		var g: String = gs[i % gs.size()]
		var ro := Roteiro.criar(m, {"genero": g})
		if args.has("mirim"):   # --mirim: só histórias com criança ou adolescente
			for k in 200:
				if Mirins.tem(ro): break
				ro = Roteiro.criar(m, {"publico": "livre"})
			g = ro.genero
		var f := {"id": "c%d" % i, "genero": g, "epoca": ro.epoca, "temas": ro.temas, "loc": Banco.locacoes[i % Banco.locacoes.size()].id, "papeis": ro.papeis, "cenas": ro.cenas, "formato": "cor" if ano > 1950 else "pb"}
		if args.has("sets"):
			var c: Dictionary = Banco.roteiros.cenas[i % Banco.roteiros.cenas.size()]
			f.cenas = [c.merged({"quem": [0, 1, 2].slice(0, c.quem.size())}, true)]
		var pl := Quadro.PLANOS.keys()
		if args.has("planos"):   # --planos=olhos,longe: cada quadro numa cena em que o plano cabe
			pl = Array(String(args.planos).split(","))
			var p: String = pl[i % pl.size()]
			var cabem := range(f.cenas.size()).filter(func(k): return Quadro.cabe(p, f.cenas[k], f.epoca))
			ds.append(Quadro.dados(m, f, cabem[i % cabem.size()] if cabem else 0, {"plano": p, "semente": i}))
			continue
		ds.append(Quadro.dados(m, f, i % f.cenas.size(), {"plano": args.get("plano", "") if not args.has("misto") else pl[i % pl.size()], "adereco": "chave"}))
	var v := []
	v.resize(n)
	var id := WorkerThreadPool.add_group_task(func(i): v[i] = Quadro.desenha(ds[i], w), n, 4)
	WorkerThreadPool.wait_for_group_task_completion(id)
	return grade(v, int(args.get("colunas", 6)), w + 4, int(w * 9 / 16.0) + 4, Color("000000"))


## Os cartões-postais dos lugares (--o=postais [--w=300 --so=rio,paris]).
func postais(args: Dictionary) -> Image:
	var ids: Array = Array(String(args.so).split(",")) if args.has("so") else Postal.LUGARES.keys()
	var w := int(args.get("w", 260))
	var v := []
	v.resize(ids.size())
	var t := WorkerThreadPool.add_group_task(func(i):
		var s := Svg.new()
		Postal.desenha(s, ids[i])
		v[i] = s.imagem(w, w * 2 / 3, Postal.FOLHA), ids.size(), 4)
	WorkerThreadPool.wait_for_group_task_completion(t)
	return grade(v, int(args.get("colunas", 6)), w + 4, w * 2 / 3 + 4, Color.BLACK)


## Todos os símbolos (--o=simbolos) ou todas as letras (--o=letras) numa folha.
func simbolos(_args: Dictionary) -> Image:
	var v := []
	for k in Motivos.TODOS:
		var s := Svg.new()
		s.pinta(Svg.ret(-0.75, -0.75, 1.5, 1.7), Color("20303c"))
		Motivos.desenha(s, k, Color("f28a2e"), Color("f7d9a6"), Color("0d1b2a"))
		s.pinta(Letras.caminho(k, "LibreFranklin:wght=600", 0.13, Vector2(0, 0.88), 0.5), Color.WHITE)
		v.append(s.imagem(120, 136, Rect2(-0.75, -0.75, 1.5, 1.7), false))
	return grade(v, 16, 124, 140)


func letras(args: Dictionary) -> Image:
	Banco.carregar()
	var v := []
	for k in Banco.capas.fontes:
		var s := Svg.new()
		s.pinta(Svg.ret(-2.4, -0.7, 4.8, 1.2), Color("20303c"))
		Capa._cabe(s, args.get("texto", "Coração de Ação"), k, 0.55, Vector2.ZERO, 4.4, Color("f7d9a6"))
		s.pinta(Letras.caminho(k, "LibreFranklin:wght=600", 0.17, Vector2(0, 0.4), 0.5), Color.WHITE)
		v.append(s.imagem(300, 75, Rect2(-2.4, -0.7, 4.8, 1.2), false))
	return grade(v, 6, 304, 79)


## Folha de capas e distribuição das notas: --o=capas [--genero=terror --ano=1955 --n=48 --w=150 --colunas=12 --comp=solo --so=pior]
func capas(args: Dictionary) -> Image:
	var m := Mundo.novo("Estúdio Alvorada", "medio", int(args.get("ano", 2027)), "BR", 7)
	var n := int(args.get("n", 48))
	var w := int(args.get("w", 150))
	var gs: Array = [args.genero] if args.has("genero") else Banco.capas.generos.keys()
	var rng := RandomNumberGenerator.new()
	rng.seed = int(args.get("semente", 5))
	var ps := []
	for i in n:
		var g: String = gs[i % gs.size()]
		var ano := int(args.get("ano", 1922 + (i * 9) % 106))
		var ep: Array = Banco.roteiros.epocas.keys().filter(func(k): return g in Banco.roteiros.epocas[k].bom)
		var d := Cartaz.avulsa(m, {"titulo": Nomes.titulo(rng, {"genero": g}, ano), "genero": g, "ano": ano, "semente": rng.randi(), "loc": Banco.locacoes[rng.randi() % Banco.locacoes.size()].id, "epoca": "atual" if ep.is_empty() or i % 3 else ep[rng.randi() % ep.size()]})
		d.nomes = ["Ana Prado", "Tomás Leal", "Rui Fontes"].slice(0, i % 4)
		if d.nomes: d.fama = 60.0
		ps.append([d, Cartaz.leva(d, rng.randi(), 1, {"comp": args.get("comp", ""), "olho": 2})[0].e, null, null])
		if args.has("varia"):   # percorre uma tabela inteira: --varia=tecnica, fundo, motivo, pal, comp, moldura...
			var tab: Dictionary = {"tecnica": Impressao.NOMES, "fundo": Fundos.NOMES if not args.has("postais") else Postal.LUGARES, "filme": Paisagem.NOMES, "motivo": Motivos.TODOS, "pal": Banco.capas.paletas, "comp": Banco.capas.composicoes, "moldura": Banco.capas.molduras, "textura": Banco.capas.texturas, "efeito": Banco.capas.efeitos, "fonte": Banco.capas.fontes, "estilo": Banco.capas.estilos.reduce(func(q, x): q[x.nome] = x; return q, {})}[args.varia]
			var ks: Array = tab.keys().filter(func(q): return Array(String(args.get("so_com", "")).split(",")).any(func(z): return String(q).begins_with(z)))
			var k: String = ks[(i + int(args.get("salta", 0))) % ks.size()]
			var e: Dictionary = ps[-1][1]
			if args.varia == "estilo":
				d.ano = clampi(d.ano, tab[k].de, tab[k].ate)
				if tab[k].has("gen"): d.genero = tab[k].gen[rng.randi() % tab[k].gen.size()]
				if tab[k].has("iso"): d.iso = tab[k].iso[0]
				e = Cartaz.leva(d, rng.randi(), 1, {"estilo": tab[k], "olho": 4})[0].e
			elif args.varia == "comp": e = Cartaz.leva(d, rng.randi(), 1, {"comp": k})[0].e
			elif args.varia == "filme": e.fundo = k
			else: e[args.varia] = ("postal_" if args.has("postais") else "") + k
			if args.varia == "motivo": e.merge({"comp": "motivo", "mt": 1.3, "mx": 1.0, "my": 1.1, "mc": 3, "ty": 0.82}, true)
			if args.varia in ["fundo", "filme"]: e.merge({"comp": "vista", "motivo": ""}, true)
			if args.has("tecnica"): e.tecnica = args.tecnica
			ps[-1][1] = e
			ps[-1].append(k)
	var id := WorkerThreadPool.add_group_task(func(i):
		var x: Dictionary = Capa.monta(ps[i][1], w)
		ps[i][2] = x.img
		ps[i][3] = x, n, 4)
	WorkerThreadPool.wait_for_group_task_completion(id)
	var tab := {}
	for x in ps:
		var a := Cartaz.avaliar(m, x[0], x[1], x[3])
		x.insert(4, a.nota)
		for q in a.itens + [["TOTAL", a.nota], ["luz", x[3].vista[0]], ["cor", x[3].vista[1]], ["centro", x[3].vista[2]]]:
			if not tab.has(q[0]): tab[q[0]] = []
			tab[q[0]].append(q[1])
	for k in tab:
		tab[k].sort()
		print("%-14s " % k, " ".join([0.0, 0.1, 0.25, 0.5, 0.75, 0.9, 1.0].map(func(p): return ("%6.3f" if tab[k][-1] < 1.5 else "%6.0f") % tab[k][int(p * (n - 1))])))
	if args.has("ordem"): ps.sort_custom(func(a, b): return a[4] > b[4])
	return grade(ps.map(func(x):
		var c := Image.create_empty(w + 6, int(w * 1.5) + 20, false, Image.FORMAT_RGBA8)
		c.fill(Color("1a1f2a"))
		c.blit_rect(x[2], Rect2i(0, 0, w, int(w * 1.5)), Vector2i(3, 0))
		var t := Svg.new()
		t.pinta(Letras.caminho(("%s, %d" % [Banco.capas.composicoes[x[5]][0] if args.get("varia", "") == "comp" else x[5] if x.size() > 5 else x[0].genero, x[0].ano]) if args.has("limpo") else "%d  %s %d  %s" % [x[4], x[0].genero, x[0].ano, x[5] if x.size() > 5 else x[1].comp], "LibreFranklin:wght=700", 0.085, Vector2(0, 0), 0.5), Color.WHITE)
		c.blend_rect(t.imagem(w, 16, Rect2(-w / 170.0 * 0.5, -0.075, w / 170.0, 0.1)), Rect2i(0, 0, w, 16), Vector2i(3, int(w * 1.5) + 2))
		return c), int(args.get("colunas", 12)), w + 6, int(w * 1.5) + 20)


## Todas as versões de um mesmo filme, uma linha por filme: --o=campanha [--genero=terror --quando=1985 --ano=2027 --n=3]
func campanha(args: Dictionary) -> Image:
	var m := Mundo.novo("Estúdio Alvorada", "medio", int(args.get("ano", 2027)), "US", 7)
	var w := int(args.get("w", 200))
	var rng := RandomNumberGenerator.new()
	rng.seed = int(args.get("semente", 5))
	var gs: Array = [args.genero] if args.has("genero") else Banco.capas.generos.keys()
	var linhas := []
	for i in int(args.get("n", 3)):
		var g: String = gs[(i * 5) % gs.size()]
		var ano := int(args.get("quando", 1985 + i * 9))
		var d := Cartaz.avulsa(m, {"titulo": Nomes.titulo(rng, {"genero": g}, ano), "genero": g, "ano": ano, "semente": rng.randi(), "loc": "", "epoca": "atual"})
		d.nomes = ["Ana Prado", "Tomás Leal", "Rui Fontes"]
		d.parte = 3
		linhas.append(Versoes.campanha(d, Cartaz.sugerir(d, rng.randi()), rng.randi(), m.ano()))
	var cols: int = linhas.map(func(x): return x.size()).max()
	var cs := []
	for l in linhas: for i in cols:
		var c := Image.create_empty(w + 6, int(w * 1.5) + 20, false, Image.FORMAT_RGBA8)
		c.fill(Color("1a1f2a"))
		if i < l.size():
			c.blit_rect(Capa.monta(l[i].e, w).img, Rect2i(0, 0, w, int(w * 1.5)), Vector2i(3, 0))
			var t := Svg.new()
			t.pinta(Letras.caminho(l[i].txt, "LibreFranklin:wght=700", 0.085, Vector2.ZERO, 0.5), Color.WHITE)
			c.blend_rect(t.imagem(w, 16, Rect2(-w / 170.0 * 0.5, -0.075, w / 170.0, 0.1)), Rect2i(0, 0, w, 16), Vector2i(3, int(w * 1.5) + 2))
		cs.append(c)
	var q := int(args.get("colunas", cols))
	return grade(cs, q, w + 6, int(w * 1.5) + 20)


## Gente real com traços conhecidos, para conferir a semelhança. --de=0 --ate=40, ou --nomes="Fulano,Sicrana"; --ano muda a idade.
func reais(args: Dictionary) -> Image:
	Banco.carregar()
	var ids := []
	var so_foto: bool = args.has("foto")
	for k in Banco.rostos:
		if not so_foto or Banco.cabelos.has(k): ids.append("Q" + k)
	if args.has("sem"):   # gente sem ficha na curadoria, algumas de cada país: --sem=US,BR,KR
		ids = []
		for iso in String(args.sem).split(","):
			var n := 0
			for i in range(int(args.get("de", 0)), Banco.G.size()):
				if Banco.G[i][7] == iso and not Banco.rostos.has(str(int(Banco.G[i][0]))):
					ids.append("Q%d" % Banco.G[i][0])
					n += 1
					if n >= int(args.get("cada", 5)): break
	if args.has("senhoras"):   # mulheres com mais de 65 anos e sem ficha na curadoria
		ids = ["Q512420"]
		for i in range(0, Banco.G.size(), 37):
			var x := Banco.pessoa("Q%d" % Banco.G[i][0])
			if x.sexo == "F" and int(x.nasc) < 1960 and int(x.nasc) > 1930 and int(x.morte) == 0 and not Banco.rostos.has(String(x.id).substr(1)): ids.append(x.id)
			if ids.size() >= 12: break
	elif args.has("nomes"):
		var quer := Array(String(args.nomes).split(","))
		ids = ids.filter(func(i): return Banco.pessoa(i).nome in quer)
		ids.sort_custom(func(a, b): return quer.find(Banco.pessoa(a).nome) < quer.find(Banco.pessoa(b).nome))
	elif not args.has("sem") and not args.has("senhoras"):
		ids = ids.slice(int(args.get("de", 0)), int(args.get("ate", 40)))
	var w := int(args.get("w", 200))
	var h := int(w * 1.2)
	var l := []
	for i in ids:
		var p := Banco.pessoa(i)
		var idade := int(args.get("idade", 0))
		if idade == 0: idade = clampi((int(p.morte) if int(p.morte) else 2026) - int(p.nasc), 20, 999)
		if idade > 46 and not args.has("idade"): idade = 46
		var im: Image = Fabrica.pinta_busto(Figurino.ficha(p, int(args.get("ano", 2027))), {"idade": idade, "roupa": Figurino.traje(p, int(args.get("ano", 2027))), "expr": Figurino.semblante(p)}, w, h, "retrato") if args.has("posado") else corpo(Figurino.ficha(p, int(args.get("ano", 2027))), {"idade": idade, "roupa": Array(String(args.roupas).split(","))[l.size() % String(args.roupas).split(",").size()] if args.has("roupas") else ("blazer" if p.sexo == "F" else "camisa"), "expr": args.get("expr", "sorriso"), "cena": args.get("cena", "estudio")}, w, h, "busto")
		var t := Svg.new()
		t.pinta(Letras.caminho(p.nome, "LibreFranklin:wght=700", 0.085, Vector2(0, 0), 0.5), Color("14171c"))
		var tx := t.imagem(w, 18, Rect2(-w / 180.0 * 0.5, -0.085, w / 180.0, 0.1))
		var c := Image.create_empty(w, h + 18, false, Image.FORMAT_RGBA8)
		c.fill(Color("e6eaec"))
		c.blit_rect(tx, Rect2i(0, 0, w, 18), Vector2i(0, h))
		c.fill_rect(Rect2i(0, 0, w, h), Color("cfd6db"))
		c.blend_rect(im, Rect2i(0, 0, w, h), Vector2i.ZERO)
		c.blend_rect(tx, Rect2i(0, 0, w, 18), Vector2i(0, h))
		l.append(c)
	return grade(l, int(args.get("colunas", 8)), w, h + 18)


## Rosto médio, sem cabelo, para esculpir o motor: --o=medias [--w=640 --cena=retrato --vira=0 --ajuste="nariz_larg:0.8,velho..." --expr=neutro --idade=30 --cabelo=calvo]
func medias(args: Dictionary) -> Image:
	var w := int(args.get("w", 640))
	var l := []
	for i in int(args.get("n", 3)):
		var f := Fisico.nova([0.0, 1.0, 0.0][i % 3])
		f.merge({"pele": [0.16, 0.12, 0.72][i % 3], "semente": 11 + i, "cabelo": args.get("cabelo", "calvo"), "olhos": ["castanho", "verde", "castanho_escuro"][i % 3], "batom": 0.35 * f.fem, "sombra": 0.25 * f.fem, "palpebra": 0.3}, true)
		for q in String(args.get("ajuste", "")).split(",", false):
			f[q.get_slice(":", 0)] = float(q.get_slice(":", 1)) if q.get_slice(":", 1).is_valid_float() else q.get_slice(":", 1)
		var op := {"idade": float(args.get("idade", 30)), "roupa": "camiseta", "expr": args.get("expr", "neutro"), "cena": args.get("cena", "estudio"), "vira": float(args.get("vira", 0.0)), "ergue": float(args.get("ergue", 0.0))}
		var s := Svg.new()
		var c := Corpo.new(s, f, op)
		c.busto()
		l.append(s.imagem(w, int(w * 1.2), Rect2(-1.05, -1.25, 2.1, 2.52)))
	return grade(l, int(args.get("colunas", 3)), w, int(w * 1.2))


## Todos os penteados do motor em cabeças grandes: --o=penteados [--so=F --w=300 --cor=castanho --tex=1 --de=0 --ate=99 --vira=8]
func penteados(args: Dictionary) -> Image:
	var w := int(args.get("w", 300))
	var l := []
	var nomes_ := Cabelo.ESTILOS.keys()
	if args.has("lista"): nomes_ = Array(String(args.lista).split(","))
	for k in nomes_.slice(int(args.get("de", 0)), int(args.get("ate", 999))):
		var g: String = Cabelo.ESTILOS[k].g
		var so := String(args.get("so", ""))
		if so != "" and g != so.to_lower() and g != "u": continue
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(k)
		var fem := 1.0 if g == "f" or (g == "u" and so.to_upper() == "F") else 0.0
		var f := Fisico.sortear(rng, {"fem": fem, "regiao": args.get("regiao", ["america_latina", "sul_europa", "norte_europa", "leste_asia", "africa"][l.size() % 5]), "cabelo": k, "barba": "", "calv_ini": 99.0})
		if args.has("cor"): f.cor = args.cor
		if args.has("tex"): f.textura = int(args.tex)
		var im := corpo(f, {"idade": 30.0, "roupa": "camisa", "expr": "neutro", "vira": float(args.get("vira", 8.0))}, w, int(w * 1.2), "busto") if args.has("busto") else cabeca(f, {"idade": 30.0, "expr": "neutro", "vira": float(args.get("vira", 8.0))}, w, int(w * 1.2))
		var t := Svg.new()
		t.pinta(Letras.caminho(k, "LibreFranklin:wght=700", 0.085, Vector2(0, 0), 0.5), Color("14171c"))
		im.blend_rect(t.imagem(w, 18, Rect2(-w / 180.0 * 0.5, -0.085, w / 180.0, 0.1)), Rect2i(0, 0, w, 18), Vector2i(0, int(w * 1.2) - 18))
		l.append(im)
	return grade(l, int(args.get("colunas", 8)), w, int(w * 1.2))


## Todas as barbas e bigodes: --o=barbas [--w=400 --tipos=cheia,longa --vira=18]
func barbas(args: Dictionary) -> Image:
	var w := int(args.get("w", 400))
	var l := []
	var cores := ["castanho_escuro", "loiro", "preto", "ruivo", "castanho", "preto"]
	for k in String(args.get("tipos", "rala,curta,cheia,longa,cavanhaque,ancora,costeleta,bigode,bigodinho,guidao,morsa,cheia,longa,curta,cheia")).split(","):
		var i := l.size()
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([k, i])
		var f := Fisico.sortear(rng, {"fem": 0.0, "regiao": ["sul_europa", "norte_europa", "leste_asia", "norte_europa", "america_latina", "africa"][i % 6], "cabelo": ["lado", "topete", "social", "cortina_k", "tras", "crespo_curto"][i % 6], "calv_ini": 99.0})
		f.barba = k
		f.cor = cores[i % 6]
		if i % 6 == 5: f.textura = 3
		l.append(cabeca(f, {"idade": 34.0 if i != 13 else 68.0, "expr": ["neutro", "sorriso", "neutro"][i % 3], "vira": [8.0, 26.0, -20.0][i % 3]}, w, w))
	return grade(l, int(args.get("colunas", 5)), w, w)


## Só a cabeça, bem de perto, para julgar o desenho: --o=perto --nomes="Fulano,Sicrana" [--w=640 --cena=retrato --expr=neutro --ano=2027]
func perto(args: Dictionary) -> Image:
	Banco.carregar()
	var w := int(args.get("w", 640))
	var quer := Array(String(args.get("nomes", "Leonardo DiCaprio,Audrey Hepburn,Denzel Washington")).split(","))
	var por := {}
	for g in Banco.G:
		if g[1] in quer and not por.has(g[1]): por[g[1]] = "Q%d" % g[0]
	var l := []
	for n in quer:
		if not por.has(n):
			print("não achei ", n)
			continue
		var p := Banco.pessoa(por[n])
		var ano := int(args.get("ano", 2027))
		var idade := int(args.get("idade", 0))
		if idade == 0: idade = mini(clampi((int(p.morte) if int(p.morte) else 2026) - int(p.nasc), 20, 999), 46)
		var op := {"idade": idade, "roupa": args.get("roupa", "blazer" if p.sexo == "F" else "camisa"), "expr": args.get("expr", "sorriso"), "cena": args.get("cena", "estudio")}
		if args.has("vira"): op.vira = float(args.vira)
		var s := Svg.new()
		var c := Corpo.new(s, Figurino.ficha(p, ano), op)
		c.busto()
		l.append(s.imagem(w, int(w * 1.2), Rect2(-1.25, -1.55, 2.5, 3.0)))
	return grade(l, int(args.get("colunas", 3)), w, int(w * 1.2))


## O ator articulado das cenas, em repouso e em gesto: --o=fantoche [--semente=3]
func fantoche(args: Dictionary) -> Image:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(args.get("semente", 3))
	var im := Image.create_empty(1600, 900, false, Image.FORMAT_RGBA8)
	im.fill(Color("5b6472"))
	var rs := ["terno", "vestido", "camiseta", "couro", "gala", "farda"]
	for i in 6:
		var f := Fisico.em(Fisico.sortear(rng, {"fem": float(i % 2)}), 34.0)
		for parte in ["coxa_e", "canela_e", "coxa_d", "canela_d", "costas", "tronco", "rosto", "braco_e", "braco_d", "pulso_e", "pulso_d"]:
			var s := Svg.new()
			var c := Interpretacao._prova(s, f, rs[i])
			var l := -1.0 if parte.ends_with("_e") else 1.0
			var tipo: String = parte.get_slice("_", 0)
			var o := Vector2.ZERO
			var h := c.tot
			match tipo:
				"braco": o = Vector2(l * (c.so - lerpf(0.36, 0.27, c.fem)), 2.12)
				"pulso": o = Vector2(l * (c.so - lerpf(0.36, 0.27, c.fem)), 2.12 + h * 0.168)
				"coxa": o = Vector2(l * (c.qu - 0.63), c.y(0.415))
				"canela": o = Vector2(l * (c.qu - 0.63), c.y(0.415) + (h - 2.0) * 0.285)
			if tipo in ["coxa", "canela"] and c.ro.perna not in ["calca", "justa"]: continue
			Interpretacao._peca(c, tipo, l, true, c.ro.perna in ["calca", "justa"])
			var g := s.imagem(260, 900, Rect2(-2.9 - o.x, -2.0 - o.y, 5.8, 20.0), false)
			im.blend_rect(g, Rect2i(0, 0, 260, 900), Vector2i(10 + i * 264, 0))
	return im


## Parede de artes interpretadas. Usar --ids=Q47703,Q220741 ou --de e --ate para percorrer estudos.
func cartazes(args: Dictionary) -> Image:
	var m := Mundo.novo("Arquivo", "medio", 2027, "BR", 721)
	var lista: Array = Array(String(args.ids).split(",")) if args.has("ids") else Banco.artes.ordem.slice(int(args.get("de", 0)), int(args.get("ate", 12)))
	var w := int(args.get("w", 240))
	var h := int(w * 1.5)
	var esp := maxi(3, int(w * 0.04))
	var col := int(args.get("colunas", 4))
	var im := Image.create_empty(col * (w + esp) + esp, ceili(float(lista.size()) / col) * (h + esp) + esp, false, Image.FORMAT_RGBA8)
	im.fill(Color("111316"))
	for i in lista.size():
		var o := m.obra(lista[i])
		if o.is_empty():
			push_error("Obra ausente " + str(lista[i]))
			continue
		var e := Cartaz.de(m, o)
		Capa.fontes(e)
		var prova := Capa.monta(e, w)
		im.blit_rect(prova.img, Rect2i(0, 0, w, h), Vector2i(esp + (i % col) * (w + esp), esp + (i / col) * (h + esp)))
	return im


## Capas de filmes com atores mirins e adolescentes: --o=mirins [--n=12 --w=300]
func mirins(args: Dictionary) -> Image:
	var m := Mundo.novo("Estúdio Alvorada", "medio", int(args.get("ano", 2024)), "US", int(args.get("semente", 5)))
	var w := int(args.get("w", 300))
	var es := []
	for i in int(args.get("n", 14)):
		var r := {}
		for k in 300:
			r = Roteiro.criar(m, {"publico": "livre"})
			if r.mirim in ["heroi", "par"]: break
		var f := Producao.criar(m, r)
		print("%s (%s, %s): %s" % [r.titulo, r.genero, r.mirim, r.premissa])
		es.append(Cartaz.sugerir(Cartaz.dados(m, f), 31 * i + 5))
	var v := []
	v.resize(es.size())
	var id := WorkerThreadPool.add_group_task(func(i): v[i] = Capa.monta(es[i], w).img, es.size(), 4)
	WorkerThreadPool.wait_for_group_task_completion(id)
	return grade(v, int(args.get("colunas", 7)), w + 6, int(w * 1.5) + 6, Color("15181c"))


## Cada marca, piercing, colar, adereço, óculos, chapéu e barba do editor: --o=marcas [--so=colar]
func marcas(args: Dictionary) -> Image:
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	var l := []
	var grupos := {"cicatriz": Marcas.CICATRIZES, "tatu_rosto": Marcas.TATU_ROSTO, "tatu_pescoco": Marcas.TATU_PESCOCO, "piercing": Marcas.PIERCINGS, "colar": Marcas.COLARES,
		"adereco": Marcas.ADERECOS, "oculos": Marcas.OCULOS, "chapeu": Marcas.CHAPEUS, "barba": Marcas.BARBAS}
	for k in grupos:
		if args.has("so") and k not in String(args.so).split(","): continue
		for x in grupos[k]:
			if x == "": continue
			var f := Fisico.sortear(rng, {"fem": 0.0 if k == "barba" else float(l.size() % 2), "regiao": Fisico.REGIOES.keys()[l.size() % 9]})
			f.merge({"oculos": "", "chapeu": "", "barba": "", k: x}, true)
			l.append(corpo(f, {"idade": 32.0, "roupa": "camiseta" if k != "tatu_pescoco" else "gala", "vira": [0.0, 14.0, -14.0][l.size() % 3], "expr": "charme"}, 220, 264, "busto"))
	for q in [{"vitiligo": 0.5}, {"vitiligo": 1.0}, {"blush": 1.0, "iluminador": 1.0, "delineado": 1.0, "batom": 1.0}, {"pintas": 6}, {"olhos": "azul", "olhos2": "castanho"}, {"mecha": "e0559a"}, {"cor_livre": "3aa0c8"}, {"oculos": "aviador", "lente": "c8742c", "oculos_cor": "e3bd55"}]:
		if args.has("so"): break
		var f := Fisico.sortear(rng, {"fem": 1.0, "regiao": Fisico.REGIOES.keys()[(l.size() * 4) % 9]})
		f.merge(q, true)
		l.append(corpo(f, {"idade": 28.0, "roupa": "camiseta", "vira": 0.0, "expr": "neutro"}, 220, 264, "busto"))
	return grade(l, 10, 220, 264)


## Onde vai o tempo de um retrato: --o=tempo [--w=88 --h=110 --tipo=retrato --vezes=6]
func tempo(args: Dictionary) -> Image:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var w := int(args.get("w", 88))
	var h := int(args.get("h", 110))
	var soma := {}
	var n := int(args.get("vezes", 6))
	var im: Image
	for i in n:
		var f := Fisico.sortear(rng, {"fem": float(i % 2)})
		var tipo := String(args.get("tipo", "retrato"))
		var t0 := Time.get_ticks_usec()
		im = load("res://scripts/arte/fabrica.gd").pinta_busto(f, {"idade": 35.0, "roupa": "terno" if i % 2 == 0 else "vestido"}, w, h, tipo)
		soma["total"] = soma.get("total", 0) + Time.get_ticks_usec() - t0
		var s := Svg.new()
		t0 = Time.get_ticks_usec()
		var c := Corpo.new(s, f, {"idade": 35.0, "malha": 34.0, "malha_corpo": 14.0, "roupa": "terno", "expr": "neutro"})
		var t1 := Time.get_ticks_usec()
		soma["novo"] = soma.get("novo", 0) + t1 - t0
		for q in [["cabelo atrás", c._tras], ["cabeça", c._cabeca]]:
			t0 = Time.get_ticks_usec()
			q[1].call()
			soma[q[0]] = soma.get(q[0], 0) + Time.get_ticks_usec() - t0
		c._postura(); c._liga()
		for q in [["pernas", Membros.pernas.bind(c)], ["meio", c._meio.bind(false)], ["braços", c._camada_bracos], ["luz", c._ilumina]]:
			if q[0] == "meio": c._reserva(0)
			t0 = Time.get_ticks_usec()
			q[1].call()
			soma[q[0]] = soma.get(q[0], 0) + Time.get_ticks_usec() - t0
		t0 = Time.get_ticks_usec()
		var tx := s.texto(w, h, Corpo.quadro(tipo, 16.4))
		soma["texto"] = soma.get("texto", 0) + Time.get_ticks_usec() - t0
		t0 = Time.get_ticks_usec()
		Image.new().load_svg_from_string(tx, 1.0)
		soma["raster"] = soma.get("raster", 0) + Time.get_ticks_usec() - t0
	for k in soma: print("%-14s %6.1f ms" % [k, soma[k] / 1000.0 / n])
	return im
