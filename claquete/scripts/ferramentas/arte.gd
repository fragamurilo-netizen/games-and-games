extends RefCounted
## Folhas de contato do motor 2D, sem precisar de tela: --tool=arte --o=rostos|idades|angulos|cabelos ...

const SAIDA := "res://build/arte"


func rodar(args: Dictionary) -> int:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SAIDA))
	var t := Time.get_ticks_msec()
	for o in String(args.get("o", "rostos")).split(","):
		var im: Image = call(o, args)
		im.save_png(SAIDA + "/%s.png" % o)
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
	var c := Corpo.new(s, f, op)
	if tipo == "inteiro":
		c.desenha()
	else:
		c.busto()
	return s.imagem(w, h, Corpo.quadro(tipo, 16.4))


func bustos(args: Dictionary) -> Image:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(args.get("semente", 21))
	var l := []
	var rs := ["terno", "vestido", "couro", "gala", "smoking", "epoca_f", "camisa", "hanbok", "armadura", "sari", "espacial", "quimono", "cowboy", "blazer", "heroi", "camiseta"]
	for i in 16:
		var f := Fisico.sortear(rng, {"fem": float(i % 2), "regiao": Fisico.REGIOES.keys()[(i * 4 + 2) % 9]})
		l.append(corpo(f, {"idade": rng.randf_range(22, 60), "roupa": rs[i], "vira": [0.0, 16.0, -20.0, 0.0][i % 4], "expr": ["neutro", "sorriso", "determinado", "charme"][(i / 2) % 4]}, 200, 240, "busto"))
	return grade(l, 8, 200, 240)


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
		var r := Predios.imagem(n, 15.0, {"nome": "Claquete", "letreiro": "A Noite do Farol", "tipo": args.get("tipo", "faroeste")}, noite)
		var g: Image = r.img
		if x + g.get_width() > 1600:
			x = 0; y += alt; alt = 0
		im.blend_rect(g, Rect2i(Vector2i.ZERO, g.get_size()), Vector2i(x, y))
		x += g.get_width(); alt = maxi(alt, g.get_height())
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
