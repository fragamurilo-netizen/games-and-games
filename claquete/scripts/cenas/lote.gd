class_name Lote
extends CenaIso
## O lote do estúdio: o centro do jogo. Cada prédio abre um sistema; o que está em produção aparece acontecendo.

signal abrir(local: String)
signal pessoa(id: String)

## chave do prédio: [x, y, local que abre, nome mostrado]
const Palcos := preload("res://scripts/sim/palcos.gd")
const LUGARES := {
	"escritorio": [5, 13, "escritorio", "Escritório"], "museu": [24, 12, "premios", "Sala de prêmios"], "cinema": [43, 11, "mercado", "Bilheteria"],
	"dados": [71, 15, "dados", "Estatísticas"], "tv": [87, 14, "series", "Séries"], "aeroporto": [104, 14, "viagens", "Viagens e festivais"],
	"som1": [4, 37, "filmes", "Estúdio 1"], "som2": [32, 37, "filmes", "Estúdio 2"], "som3": [70, 37, "filmes", "Estúdio 3"], "cenario": [97, 39, "filmes", "Cidade cenográfica"],
	"roteiros": [6, 69, "roteiros", "Casa dos roteiros"], "elenco": [22, 68, "elenco", "Elenco"], "atelie": [40, 68, "atelie", "Ateliê de capas"], "pos": [71, 67, "montagem", "Montagem"], "talentos": [87.5, 69.6, "olheiros", "Casa de talentos"],
	"caixa_dagua": [111, 66, "", "Caixa-d'água"], "clube": [19.5, 87.4, "bastidores", "Clube Refletor"], "banca": [48, 88, "jornal", "Jornal e redes"], "portao": [55.5, 96, "", "Portão"]}

var m: Mundo
var nos := {}
var sobre := ""
var rotulo: PanelContainer
var rot_txt: Label
var rot_sub: Label
var rot_foto: CenterContainer
var avisos := {}           ## chave -> texto curto do selo
var gente: Array[Figurante] = []
var elenco := {}           ## id -> {g: Figurante, sub: o que faz e em qual obra}
var carros := []
var rng := RandomNumberGenerator.new()
var nuvens := []
var assinatura := ""


func _init() -> void:
	super()
	mundo = Rect2(-4, 4, 128, 100)
	zoom_min = 0.42
	solar = Solar.ligado()
	dens = 1.5
	area = Rect2(-50, -12, 200, 142)
	for y in [24.9, 53.2, 78.4]:
		for k in 9: lampadas.append([4.3 + k * 14.4, y + 0.3, 8.5, Color(1.0, 0.8, 0.5)])
	for q in [[51.6, 25.5, 9.0, Color(1.0, 0.75, 0.4)], [26, 97.5, 8.0, Color(1.0, 0.35, 0.6)], [94.5, 80, 6.0, Color(1.0, 0.7, 0.45)], [63, 99.5, 7.0, Color(1.0, 0.85, 0.6)], [94, 25, 6.0, Color(0.6, 0.5, 1.0)], [111, 25, 7.0, Color(1.0, 0.85, 0.6)], [77, 78.5, 6.0, Color(0.5, 0.75, 1.0)]]: lampadas.append(q)
	rng.seed = 77


func monta(mundo_: Mundo) -> void:
	m = mundo_
	var fora := Polygon2D.new()   # campo em volta do lote
	fora.polygon = PackedVector2Array([Vector2(-9000, -6000), Vector2(9000, -6000), Vector2(9000, 8000), Vector2(-9000, 8000)])
	fora.color = Color("6f8f5b")
	chao.add_child(fora)
	if solar:
		_ilumina(fora, "", 0, 0, false)
		fora.material.set_shader_parameter("buraco", Vector4(-49, -11, 198, 140))
	else: _pintaveis.append(fora)
	_bairro()
	piso("lote", _chao)
	_vizinhanca()
	for k in LUGARES:
		_predio(k)
	_paisagem()
	for i in 34:
		_figurante()
	for i in 7:
		_carro(i)
	rotulo = PanelContainer.new()
	rotulo.mouse_filter = MOUSE_FILTER_IGNORE
	rotulo.visible = false
	rotulo.add_theme_stylebox_override("panel", Ui.caixa(Color("12151cee"), 4, 10))
	rot_txt = Ui.rot("", 20, Ui.AMARELO, true)
	rot_sub = Ui.rot("", 15, Color("d5dae1"))
	rot_foto = CenterContainer.new()
	rotulo.add_child(Ui.linha([rot_foto, Ui.coluna([rot_txt, rot_sub], 0)], 10))
	add_child(rotulo)
	_elenco()
	_turnos()
	centra(tela(60, 53), 0.56, true)
	define_hora(15.0)


func _tipo(k: String) -> String:
	return "som" if k.begins_with("som") else k


func _opcoes(k: String) -> Dictionary:
	if k.begins_with("som"):
		var n := int(k.right(1))
		var op := {"n": n, "telhado": ["8a3b3f", "3f5f7a", "7a6a3a"][n - 1], "gravando": n <= m.meus("filmagem").size()}
		if m.fundador:
			var p := Palcos.palco(m, n)
			var uso := Palcos.reserva(m, n)
			op.gravando = uso.get("etapa", "") == "filmagem"
			op.terreno = not p
			op.obra = p and p.libera > m.semana and not p.revisao
			if p and p.tipo == "galpao": op.cor = "99adb6"
			if p and (p.uso >= 40 or p.revisao): op.telhado = "595c67"
			if p and p.obras: op.placa = p.obras[0].titulo.left(15)
		return op
	match k:
		"portao": return {"nome": m.estudio.nome, "marca": m.estudio.get("marca", {"nome": m.estudio.nome}), "gato": m.estudio.has("gato")}
		"caixa_dagua": return {"sigla": String(m.estudio.nome).split(" ")[-1].left(1), "marca": m.estudio.get("marca", {"nome": m.estudio.nome})}
		"escritorio": return {"nivel": clampi(1 + int(m.estudio.prestigio / 34.0), 1, 3)}
		"cinema":
			var t: String = "EM CARTAZ"
			for f in m.meus("cartaz"): t = f.titulo
			return {"letreiro": t}
		"cenario":
			var g := "cidade"
			for f in m.meus("filmagem"): g = {"fantasia": "castelo", "historico": "castelo", "ficcao": "espaco", "terror": "terror", "suspense": "terror", "aventura": "praia", "acao": "cidade", "faroeste": "faroeste"}.get(f.genero, "cidade")
			return {"tipo": g}
	return {}


func _predio(k: String) -> void:
	if nos.has(k):
		nos[k].queue_free()
	var l: Array = LUGARES[k]
	var op := _opcoes(k)
	if m.fundador and k.begins_with("som"):
		nos[k] = objeto("lote|%s" % str(op), l[0], l[1], Predios.PLANTA.som, _fachada(op), true)
	else:
		nos[k] = predio(_tipo(k), l[0], l[1], op)


## Os projetistas usam medidas da planta. Só os dados de desenho seguem para a fábrica em segundo plano.
static func _fachada(op: Dictionary) -> Callable:
	return func(i: Iso):
		if op.terreno or op.obra:
			i.topo(0, 0, 22, 15, 0.04, Color("b89c78" if op.obra else "9dab80"))
			if op.obra: Predios.desenha(i, "obra")
			else:
				i.arvore(1.5, 6.5, 1.15)
				i.arvore(5.8, 2.1, 0.85)
				for k in 4: i.caixote(4.5 + k, 11, 0.88)
			for x in [13.3, 19.4]: i.caixa(x, 13.8, 0, 0.18, 0.18, 3.5, Color("734c32"))
			i.caixa(12.7, 14, 1.6, 7.5, 0.2, 2.65, Color("203442"))
			i.na_y(12.7, 14.2, 4.25)
			i.texto("EM OBRA" if op.obra else "DISPONÍVEL", Predios.F, 1.2, 3.75, 1.5, Color("efe6d2"))
			i.s.fecha()
		else:
			Predios.desenha(i, "som", op)
			if op.has("placa"):
				i.na_y(0, 15, 6.6)
				i.r2(14.28, 1.0, 5.85, 4.04, Color("263c4d"))
				i.texto("PRODUÇÃO", Predios.F, 0.7, 17.2, 2.6, Color("95dbca"))
				i.texto(op.placa.to_upper(), Predios.F, 0.64, 17.2, 3.68, Color("fff0cb"))
				i.s.fecha()


## Chamado a cada semana: troca o que mudou no lote.
func atualiza() -> void:
	_elenco()
	var a := str([m.estudio.nome, m.estudio.get("marca", {}), m.estudio.has("gato"), [_opcoes("som1"), _opcoes("som2"), _opcoes("som3")], m.meus("pre").map(func(f): return f.id), m.meus("filmagem").map(func(f): return f.id), m.meus("cartaz").map(func(f): return f.id), int(m.estudio.prestigio / 34.0)])
	if a == assinatura:
		return
	assinatura = a
	_turnos()
	for k in ["som1", "som2", "som3", "cenario", "cinema", "escritorio", "portao", "caixa_dagua"]:
		_predio(k)


static func _chao(i: Iso) -> void:
	i.mat = "grama"
	i.topo(-4, 4, 124, 104, 0, Color("86a76f"))
	var r := RandomNumberGenerator.new()
	r.seed = 5
	for n in 900:
		var q := i.p(r.randf_range(-3, 123), r.randf_range(5, 103))
		i.s.pinta(Svg.oval(q, r.randf_range(4, 22), r.randf_range(2, 9)), Color(Color("7a9d63") if n % 2 else Color("93b37c"), 0.5))
	i.mat = "calcada"
	var asf := Color("5d6167"); var cal := Color("cfc9bc")
	for f in [[-4, 26, 128, 7.5], [-4, 54.5, 128, 7.5], [-4, 79.5, 128, 7.5]]:   # calçadas e ruas ao longo de x
		i.topo(f[0], f[1] - 1.8, f[0] + f[2], f[1] + f[3] + 1.8, 0, cal)
	i.topo(58.2, 4, 69.8, 104, 0, cal)
	for f in [[-4, 26, 128, 7.5], [-4, 54.5, 128, 7.5], [-4, 79.5, 128, 7.5]]:
		i.mat = "asfalto"
		i.topo(f[0], f[1], f[0] + f[2], f[1] + f[3], 0, asf)
		i.mat = "faixa"
		for x in range(int(f[0]), int(f[0] + f[2]), 5):
			if x < 55 or x > 70:
				i.topo(x, f[1] + 3.62, x + 2.4, f[1] + 3.88, 0, Color("e8d9a0"))
	i.mat = "asfalto"
	i.topo(60, 4, 68, 104, 0, asf)
	i.mat = "faixa"
	for y in range(5, 104, 5):
		if not (y in range(24, 35) or y in range(52, 63) or y in range(77, 88)):
			i.topo(63.87, y, 64.13, y + 2.4, 0, Color("e8d9a0"))
	for y0 in [24.4, 52.9, 77.9]:   # faixas de pedestre
		for k in 9:
			i.topo(60.4 + k * 0.86, y0 - 2.3, 60.9 + k * 0.86, y0 + 0.4, 0, Color("e9e6de"))
	i.mat = "calcada"
	for a in [[4, 52, 27, 53], [31, 52, 55, 53], [69.8, 52, 94, 53], [22, 23, 39, 24.5], [4, 23, 19, 24.5], [42, 23, 57.5, 24.5], [5, 77, 17, 78], [21, 77, 35, 78], [39, 77, 53, 78], [70, 77, 84, 78]]:
		i.topo(a[0], a[1], a[2], a[3], 0, Color("dcd5c5"))
	i.mat = "asfalto"
	i.topo(86, 64.5, 108, 77.7, 0, Color("85827a"))   # pátio dos trailers
	i.mat = "faixa"
	for k in 8:
		i.topo(86.6 + k * 2.7, 71.5, 86.75 + k * 2.7, 77.0, 0, Color("e9e6de"))
	i.mat = "asfalto"
	i.topo(74.6, 89.6, 99.5, 96.4, 0, Color("6d7075"))
	i.mat = "faixa"
	for k in 9:   # estacionamento da frente
		i.topo(76 + k * 2.7, 90, 76.15 + k * 2.7, 95.5, 0, Color("cfd3d6"))


func _paisagem() -> void:
	var arv := func(n: int) -> Callable: return func(i: Iso): i.rng.seed = n; i.arvore(1.6, 1.6, 1.0 + 0.13 * n, [Color("4f7d4a"), Color("5b8a4f"), Color("6b8f45")][n % 3])
	var palm := func(i: Iso): i.palmeira(2.2, 2.2, 1.0)
	for k in 13:
		var x := 1.0 + k * 9.6
		if absf(x - 64) > 7:
			objeto("palm", x, 34.6 - 1.0, [4.4, 4.4, 9.0], palm)
	for q in [[-2, 8], [20, 6], [38, 7], [55, 7], [83, 7], [100, 8], [118, 9], [-3, 38], [27.6, 44], [55, 45], [93, 43], [118, 40], [-2, 64], [17, 71], [35, 70], [54, 66], [85, 60.8], [120, 64], [-1, 90], [8, 92], [34, 98.5], [45, 97], [74, 96.5], [84, 97], [95, 98], [106, 92], [114, 95], [120, 88], [3, 98], [15, 97]]:
		var n := absi(hash(q)) % 4
		objeto("arv%d" % n, q[0], q[1], [3.2, 3.2, 7.0], arv.call(n))
	var pos_ := func(i: Iso): i.poste(0.3, 0.3)
	for y in [24.9, 53.2, 78.4]:
		for k in 9:
			var x := 4.0 + k * 14.4
			if absf(x - 64) > 6:
				objeto("poste", x, y, [0.6, 0.6, 5.0], pos_, true)
	for k in 3:
		objeto("trailer%d" % (k % 2), 87.0 + k * 7.0, 65.6, [6.2, 2.4, 3.2], func(i: Iso): i.trailer(0, 0, Color("e7ebee") if k % 2 == 0 else Color("e9d9c0")))
	for k in 7:
		var c := Color(["b0203a", "2f6f8c", "e3bd55", "20262c", "f1efe9", "5b8a4f", "7a4a8c"][k])
		var ti: String = ["sedan", "sedan", "van", "limusine", "sedan", "van", "sedan"][k]
		objeto("park%d" % k, 76.6 + k * 2.75, 90.4, [2.2, 5.4 if ti != "limusine" else 7.4, 2.2], func(i: Iso): i.carro(0, 0, c, false, ti))
	objeto("caminhao1", 27.4, 62.6, [8.4, 2.5, 3.4], func(i: Iso): i.carro(0, 0, Color("b0503a"), true, "caminhao"))
	for q in [[6, 53.0], [34, 53.0], [72, 53.0], [90, 53.2]]:
		objeto("caixas%d" % (int(q[0]) % 3), q[0], q[1], [3.0, 1.4, 1.8], func(i: Iso): i.caixote(0, 0.2, 0.9); i.caixote(1.1, 0.3, 0.7, Color("55606a")); i.caixote(0.2, 0.3, 0.6))
	for q in [[10, 24.0], [30, 24.0], [47, 24.0], [77, 24.4], [11, 77.4], [27, 77.4], [46, 77.4]]:
		objeto("banco", q[0], q[1], [1.8, 0.6, 1.1], func(i: Iso): i.banco(0, 0.1))
	objeto("fonte", 37, 89.2, [7, 7, 3.4], _fonte)
	for q in [[-3.6, 8.0, 15.0], [-3.6, 36.0, 15.6], [-3.6, 64.4, 12.0], [-3.6, 89.5, 13.0]]:      # sebe em volta do lote
		_sebe(q[0], q[1], 0.8, q[2])
	for q in [[122.6, 8.0, 15.0], [122.6, 36.0, 15.6], [122.6, 64.4, 12.0], [122.6, 89.5, 13.0]]: _sebe(q[0], q[1], 0.8, q[2])
	for k in 9:
		if k != 4: _sebe(-2.6 + k * 13.9, 4.6, 12.8, 0.8)
		if k not in [4, 5]: _sebe(-2.6 + k * 13.9, 102.4, 12.8, 0.8)
	for q in [[6, 88.6, 9.0, 2.0], [100, 89, 8, 2.4], [36, 99, 9, 2.2]]:
		objeto("canteiro%d" % int(q[2]), q[0], q[1], [q[2], q[3], 0.8], func(i: Iso): i.canteiro(0, 0, q[2], q[3]))


func _sebe(x: float, y: float, w: float, d: float) -> void:
	objeto("sebe%.1f|%.1f" % [w, d], x, y, [w, d, 1.8], func(i: Iso): i.rng.seed = 3; i.sebe(0, 0, w, d))


## Ruas e calçadas do bairro, desenhadas com menos pontos: o material dá o detalhe.
func _bairro() -> void:
	var guarda := mundo
	mundo = Rect2(-50, -12, 200, 142)
	dens_piso = 0.6
	var chao_ := piso("bairro", func(i: Iso):
		var cal := Color("c4beb1"); var asf := Color("5d6167"); var fx := Color("d9d3c0")
		i.mat = "grama"; i.topo(-50, -12, 150, 130, 0, Color("6f8f5b"))      # o campo de fora é recortado aqui: o gramado das quadras é deste piso
		for q in [[-50, -2.6, 150, 3.4], [-50, 104.6, 150, 110.6]]:
			i.mat = "calcada"; i.topo(q[0], q[1] - 1.6, q[2], q[3] + 1.6, 0, cal)
		for q in [[-14.6, -12, -8.0, 130], [128.0, -12, 134.6, 130]]:
			i.mat = "calcada"; i.topo(q[0] - 1.6, q[1], q[2] + 1.6, q[3], 0, cal)
		for y in [26.0, 54.5, 79.5]:
			for q in [[-8.0, -4.0], [124.0, 128.0]]: i.mat = "calcada"; i.topo(q[0], y - 1.8, q[1], y + 9.3, 0, cal)
		i.mat = "calcada"; i.topo(58.2, 3.0, 69.8, 4.2, 0, cal); i.topo(58.2, 103.8, 69.8, 105, 0, cal)
		i.mat = "asfalto"
		for q in [[-50, -2.6, 150, 3.4], [-50, 104.6, 150, 110.6], [-14.6, -12, -8.0, 130], [128.0, -12, 134.6, 130]]: i.topo(q[0], q[1], q[2], q[3], 0, asf)
		for y in [26.0, 54.5, 79.5]:
			for q in [[-8.2, -3.9], [123.9, 128.2]]: i.topo(q[0], y, q[1], y + 7.5, 0, asf)
		i.topo(60, 3.2, 68, 4.2, 0, asf); i.topo(60, 103.8, 68, 104.8, 0, asf)
		i.mat = "faixa"
		for k in range(-48, 150, 5):
			for y in [0.4, 107.6]:
				if absf(k + 11.0) > 5 and absf(k - 131.0) > 5 and absf(k - 64.0) > 6: i.topo(k, y - 0.1, k + 2.3, y + 0.1, 0, fx)
		for k in range(-11, 130, 5):
			for x in [-11.3, 131.3]:
				if absf(k - 0.4) > 5 and absf(k - 107.6) > 5: i.topo(x - 0.1, k, x + 0.1, k + 2.3, 0, fx))
	if solar: chao_.material.set_shader_parameter("buraco", Vector4(-3, 5, 126, 98))
	mundo = guarda
	dens_piso = 1.0


## Bairro em volta, só para o lote não terminar no vazio.
func _vizinhanca() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 12
	for faixa in [[-46, -8, 176, 1, -1], [-46, 116, 176, 1, 1], [-26, -8, 128, 0, -1], [136, -8, 128, 0, 1]]:
		var pos_ := 0.0
		while pos_ < faixa[2]:
			var t: int = r.randi() % 5
			var w := [9.0, 11.0, 8.0, 13.0, 10.0][t] as float
			var x: float = faixa[0] + (pos_ if faixa[3] == 1 else 0.0)
			var y: float = faixa[1] + (0.0 if faixa[3] == 1 else pos_)
			var h := [6.0, 9.0, 4.0, 12.0, 7.5][t] as float
			objeto("viz%d" % t, x, y, [w, 9.0, h + 3.0], _casa.bind(t, w, h), true)
			if r.randf() < 0.5:
				objeto("arv%d" % (r.randi() % 4), x + w + 0.5, y + 5.0, [3.2, 3.2, 7.0], func(i: Iso): i.arvore(1.6, 1.6, 1.0))
			pos_ += w + r.randf_range(3.5, 7.5)


static func _casa(i: Iso, t: int, w: float, h: float) -> void:
	var c := Color(["c9b79a", "b0a59a", "d8c9a8", "9aa6b0", "bf9a80"][t])
	i.sombra(0, 0, w, 9, h)
	i.mat = ["", "tijolo", "", "", "tijolo"][t]
	i.rng.seed = 40 + t
	i.caixa(0, 0, 0, w, 9, h, c)
	if t in [0, 2]:
		i.telhado(0, 0, h, w, 9, 2.6, Color(["8d5a48", "", "6f7a86"][t]))
		if i.geo: i.mat = "tijolo"; i.caixa(w * 0.7, 1.6, h + 0.9, 0.9, 0.9, 2.2, Color("9d5a40")); i.mat = ""
	elif i.geo:
		i.terraco(-0.2, -0.2, h, w + 0.4, 9.4, c.darkened(0.1), func():
			i.ar(1.0, 1.0, h); i.caixa(w * 0.5, 1.0, h, 2.6, 2.4, 2.0, c)
			i.cilindro(1.9, 5.6, h + 0.5, 1.0, 1.5, Color("d7dbdc")); i.respiro(w - 1.4, 5.2, h); i.ar(w - 3.2, 6.6, h, 0.8), 0.6)
	else:
		i.caixa(1, 1, h, 2.2, 2.2, 1.0, c.darkened(0.2))
	i.na_y(0, 9, h)
	if i.geo: i.friso(w, h, c)
	var andares := int(h / 3.0)
	for a in andares:
		for k in int((w - 1.0) / 2.2):
			if a == andares - 1 and k == 1:
				i.r2(0.85 + k * 2.2, h - 2.5, 1.35, 2.5, Color("4a3326") if t % 2 else Color("355a5e"))
				i.r2(1.0 + k * 2.2, h - 2.3, 1.05, 0.7, Color("9fb9c4"))
				continue
			i.janela(0.9 + k * 2.2, 0.8 + a * 2.9, 1.2, 1.4, (a * 3 + k * 2 + t) % 3 != 0)
	i.s.fecha()
	i.na_x(w, 9, h)
	if i.geo: i.friso(9, h, c, false)
	for a in andares:
		for k in 3:
			i.janela(1.0 + k * 2.6, 0.8 + a * 2.9, 1.2, 1.4, (a + k + t) % 3 == 0)
	i.s.fecha()
	if i.geo:
		if t in [1, 3]:      # sacadas
			for a in andares - 1:
				i.caixa(4.9, 9, h - 2.55 - a * 2.9, 2.4, 0.9, 0.14, c.darkened(0.2))
				i.na_y(4.9, 9.9, h - 1.7 - a * 2.9)
				i.s.traco(Svg.reta([Vector2(0, 0), Vector2(2.4 * i.e, 0)], false), Color("33383c"), 0.07 * i.e)
				for k in 9: i.s.traco(Svg.reta([Vector2(k * 0.3, 0) * i.e, Vector2(k * 0.3, 0.72) * i.e], false), Color("33383c"), 0.04 * i.e)
				i.s.fecha()
		i.mat = ""
		i.caixa(2.8, 9, 2.55, 2.0, 0.9, 0.12, c.darkened(0.35))
		for k in 3: i.arbusto(5.6 + k * 1.1, 9.5, 0.9)


static func _fonte(i: Iso) -> void:
	i.cilindro(3.5, 3.5, 0, 3.1, 0.6, Color("d9d3c5"), Color("6fb3c9"))
	i.cilindro(3.5, 3.5, 0.5, 0.5, 1.2, Color("d9d3c5")); i.cilindro(3.5, 3.5, 1.7, 1.2, 0.25, Color("d9d3c5"), Color("6fb3c9"))
	if not i.noite:
		for k in 7:
			var a := TAU * k / 7
			var t := i.p(3.5, 3.5, 2.9)
			i.s.traco(Svg.curva(Svg.quad(t, t + Vector2(cos(a) * 14, -8), i.p(3.5 + cos(a) * 1.9, 3.5 + sin(a) * 1.9, 0.6), 6)), Color(0.85, 0.95, 1.0, 0.75), 1.8)


# ---------------------------------------------------------------- vida

const RUAS_X := [24.6, 34.9, 53.4, 63.2, 78.2, 88.0]
const RUAS_Y := [59.0, 69.0]
const FANTASIAS := ["soldado", "armadura", "espacial", "cowboy", "epoca_f", "epoca_m", "toga", "heroi", "quimono", "cangaceiro", "policial", "melindrosa", "rei"]
const EQUIPE_R := ["camisa", "xadrez", "camiseta", "moletom", "polo", "colete", "executiva", "blazer", "vestido", "terno"]


func _ficha_solta(n: int) -> Dictionary:
	var r := RandomNumberGenerator.new()
	r.seed = 1000 + n
	return Fisico.sortear(r)


func _figurante() -> void:
	var n := gente.size()
	var f := _ficha_solta(n)
	var fan := n % 5 == 0
	var ro: String = (FANTASIAS if fan else EQUIPE_R)[rng.randi() % (FANTASIAS.size() if fan else EQUIPE_R.size())]
	if (Corpo.ROUPAS[ro].perna in ["longa", "media", "franja", "armada", "lapis"] and f.fem < 0.5 and ro != "toga"):
		ro = "camisa"
	var g := Figurante.novo(f, {"idade": rng.randf_range(20, 62), "roupa": ro}, 0, 0)
	g.veloc = rng.randf_range(1.2, 1.9)
	g.ritmo = g.veloc * 1.05
	gente.append(anda(g))
	var y: float = RUAS_X[rng.randi() % RUAS_X.size()]
	g.gx = rng.randf_range(0, 120)
	g.gy = y + rng.randf_range(-0.7, 0.7)
	_passeia(g)


const MAX_ELENCO := 16

## Quem trabalha para o estúdio anda pelo lote com o próprio rosto: direção e elenco do que está em preparo ou gravando.
func _elenco() -> void:
	var quem := {}
	if m.fundador: quem[Fundador.ID] = "Minha carreira · " + m.estudio.nome
	for fase in ["filmagem", "pre", "pos", "pronto", "desenvolvimento", "cartaz"]:
		for f in m.meus(fase):
			var l := [[f.equipe.direcao.id, "Dirige %s" % f.titulo]]
			for p in f.papeis: l.append([p.ator, "%s em %s" % [p.nome, f.titulo]])
			for x in l:
				if x[0] != "" and not quem.has(x[0]) and quem.size() < MAX_ELENCO: quem[x[0]] = x[1]
	for s in m.series.values():
		if s.fase in ["encerrada", "oferta"]: continue
		for p in s.papeis:
			if p.ator != "" and not quem.has(p.ator) and quem.size() < MAX_ELENCO: quem[p.ator] = "%s na série %s" % [p.nome, s.titulo]
	for id in elenco.keys():
		if not quem.has(id) or (id == Fundador.ID and elenco[id].get("ano", 0) != m.ano()):
			elenco[id].g.queue_free()
			elenco.erase(id)
	for id in quem:
		if elenco.has(id):
			elenco[id].sub = quem[id]
			continue
		var p := m.pessoa(id)
		var fi := Figurino.ficha(p, m.ano())
		if fi.is_empty(): continue
		var g := Figurante.novo(fi, {"idade": Figurino.idade(p, m.ano()), "roupa": m.roupa_de(p, m.ano()), "fiel": true}, 0, 0, 60.0)
		g.scale = Vector2(0.5, 0.5)
		g.nome = p.nome
		g.veloc = rng.randf_range(1.0, 1.5)
		g.ritmo = g.veloc * 1.05
		g.gx = rng.randf_range(18, 100)
		g.gy = [34.9, 53.4, 63.2][rng.randi() % 3] + rng.randf_range(-0.6, 0.6)
		if id == Fundador.ID:
			g.gx = 15.0
			g.gy = 24.6
		var marca := Polygon2D.new()
		var pts := PackedVector2Array()
		for i in 10: pts.append(Vector2.from_angle(-PI / 2 + i * PI / 5) * (15.0 if i % 2 == 0 else 6.5))
		marca.polygon = pts
		marca.color = Color("91edcf") if id == Fundador.ID else Ui.AMARELO
		marca.position = Vector2(0, -(float(p.altura) / 100.0 + 0.42) * 60.0)
		g.add_child(marca)
		elenco[id] = {"g": anda(g), "sub": quem[id], "ano": m.ano()}
		_passeia(g)


## Quem do elenco está debaixo do ponteiro.
func _pega(p: Vector2) -> String:
	for id in elenco:
		var d: Vector2 = p - elenco[id].g.position
		if absf(d.x) < 14.0 and d.y > -66.0 and d.y < 6.0: return id
	return ""


## Passeio sem fim pelas calçadas: escolhe um trecho, às vezes para e conversa.
func _passeia(g: Figurante) -> void:
	if g.has_meta("turno") or not is_inside_tree(): return
	var r := rng.randf()
	if r < 0.16:
		g.faz(["parado", "fala", "prancheta"][rng.randi() % 3], [45.0, 0.0, 90.0, 135.0][rng.randi() % 4])
		var tw := g.create_tween()   # presa a quem passeia: some junto com a pessoa
		tw.tween_interval(rng.randf_range(3, 9))
		tw.tween_callback(_passeia.bind(g))
		return
	var pts: Array[Vector2] = []
	if r < 0.62:
		pts.append(Vector2(clampf(g.gx + rng.randf_range(-38, 38), -2, 121), g.gy))
	else:
		var cx: float = RUAS_Y[rng.randi() % 2] + rng.randf_range(-0.5, 0.5)
		var ny: float = RUAS_X[rng.randi() % RUAS_X.size()] + rng.randf_range(-0.7, 0.7)
		pts.append(Vector2(cx, g.gy)); pts.append(Vector2(cx, ny)); pts.append(Vector2(rng.randf_range(0, 120), ny))
	g.vai(pts, "carrega" if rng.randf() < 0.12 else "anda", func(): _passeia(g))


func _carro(n: int) -> void:
	var tipo: String = ["carrinho", "sedan", "caminhao", "carrinho", "van", "carrinho", "limusine"][n]
	var c := Color(["f1efe9", "b0203a", "2f6f8c", "e3bd55", "5b8a4f", "f1efe9", "15171a"][n])
	var w: Array = {"carrinho": [2.4, 1.3], "sedan": [4.3, 1.8], "caminhao": [8.4, 2.5], "van": [5.4, 2.1], "limusine": [7.4, 1.9]}[tipo]
	var sp := objeto("mov%d" % n, 0, 0, [w[0], w[1], 3.4], func(i: Iso): i.carro(0, 0, c, true, tipo), true, true)
	var rua: float = [26.0, 54.5, 79.5][n % 3]
	var ida := n % 2 == 0
	carros.append({"n": sp, "y": rua + (4.4 if ida else 1.0), "x": rng.randf_range(0, 120), "v": (5.0 if tipo != "carrinho" else 3.2) * (1.0 if ida else -1.0), "w": w, "o": sp.offset - (tela(0, 0) - tela(w[0] * 0.5, w[1] * 0.5))})


func _process(dt: float) -> void:
	super(dt)
	for c in carros:
		c.x += c.v * dt
		if c.x > 124: c.x = -10.0
		elif c.x < -10: c.x = 124.0
		var b := tela(c.x + c.w[0] * 0.5, c.y + c.w[1] * 0.5)
		c.n.position = b
	if sobre != "" and rotulo.visible:
		rotulo.position = (get_local_mouse_position() + Vector2(18, 14)).clamp(Vector2.ZERO, size - rotulo.size)


func _acha(p: Vector2) -> String:
	var achou := ""
	var melhor := -1e9
	for k in LUGARES:
		if LUGARES[k][2] == "":
			continue
		var t: Array = Predios.PLANTA[_tipo(k)]
		var x: float = LUGARES[k][0]; var y: float = LUGARES[k][1]
		var h: float = t[2] * 0.82
		var pol := PackedVector2Array([tela(x, y + t[1]), tela(x + t[0], y + t[1]), tela(x + t[0], y), tela(x + t[0], y, h), tela(x, y, h), tela(x, y + t[1], h)])
		if Geometry2D.is_point_in_polygon(p, pol) and tela(x + t[0], y + t[1]).y > melhor:
			melhor = tela(x + t[0], y + t[1]).y
			achou = k
	return achou


func passou(p: Vector2) -> void:
	var id := _pega(p)
	var k := "id:" + id if id else _acha(p)
	mouse_default_cursor_shape = CURSOR_POINTING_HAND if k else CURSOR_ARROW
	if k == sobre:
		return
	if sobre and nos.has(sobre):
		destaca(nos[sobre], false)
	sobre = k
	rotulo.visible = k != ""
	Ui.limpar(rot_foto)
	rot_foto.visible = id != ""
	if id:
		var pes := m.pessoa(id)
		rot_foto.add_child(Retrato.novo(m, id, 72, 90))
		rot_txt.text = pes.nome
		rot_sub.text = elenco[id].sub
		rot_sub.visible = true
		rotulo.reset_size()
	elif k:
		destaca(nos[k], true)
		rot_txt.text = LUGARES[k][3]
		rot_sub.text = _situacao(k)
		rot_sub.visible = rot_sub.text != ""
		rotulo.reset_size()


func _situacao(k: String) -> String:
	match k:
		"som1", "som2", "som3":
			if m.fundador: return Palcos.situacao(m, int(k.right(1)))
			var fs := m.meus("filmagem")
			var n := int(k.right(1)) - 1
			return "Filmando %s" % fs[n].titulo if n < fs.size() else "Livre"
		"roteiros": return "%d roteiros à venda" % m.roteiros.size()
		"elenco": return "%d nomes disponíveis" % m.vivos.size()
		"cinema":
			var c := m.meus("cartaz")
			return "%d filme%s seu%s em cartaz" % [c.size(), "s" if c.size() > 1 else "", "s" if c.size() > 1 else ""] if c.size() else "Nenhum filme seu em cartaz"
		"talentos":
			var novos: int = m.olheiros.relatorios.filter(func(r): return r.estado == "novo").size()
			return "%d relatório%s para ler" % [novos, "s" if novos > 1 else ""] if novos else ("%d olheiro%s na estrada" % [m.olheiros.equipe.filter(func(s): return not s.missao.is_empty()).size(), "" if m.olheiros.equipe.filter(func(s): return not s.missao.is_empty()).size() == 1 else "s"])
		"clube":
			if not Bastidores.ligado(m): return "Fechado nesta partida"
			var n := Bastidores.abertas(m).size()
			return "%d crise%s aberta%s" % [n, "s" if n > 1 else "", "s" if n > 1 else ""] if n else "Nenhuma crise esta semana"
		"pos": return "%d em pós-produção" % m.meus("pos").size()
	return ""


func clicou(p: Vector2) -> void:
	var id := _pega(p)
	if id == Fundador.ID:
		abrir.emit("fundador")
		return
	if id:
		pessoa.emit(id)
		return
	var k := _acha(p)
	if k.begins_with("som") and m.fundador:
		abrir.emit("palcos")
	elif k:
		abrir.emit(LUGARES[k][2])


## Reaproveita a figuração do lote. Os membros de cada dupla alternam a carga de equipamento.
func _turnos() -> void:
	if not m.fundador: return
	var postos := {}
	if m.meus("cartaz"):
		for i in 8:
			postos[i] = [Vector2(49.3 + i * 0.88, 23.9 + float(i % 2) * 0.35), "acena" if i == 0 else "fala", 180]
	for p in Palcos.lista(m):
		var r := Palcos.reserva(m, p.n)
		if not r: continue
		var n: int = 8 + (p.n - 1) * 4
		var x: float = LUGARES["som%d" % p.n][0] + 4.2
		postos[n] = [Vector2(x - 1.2, 53.0), "claquete" if r.etapa == "filmagem" else "prancheta", 0]
		postos[n + 1] = [Vector2(x, 53.1), "fala", 180]
		postos[n + 2] = [Vector2(x + 1.5, 53.5), "carrega", 0]
		postos[n + 3] = [Vector2(x + 6.5, 54.0), "anda", 180]
	for i in 20:
		var g := gente[i]
		if not postos.has(i):
			if g.has_meta("turno"):
				g.remove_meta("turno")
				g.rota.clear()
				_passeia(g)
			continue
		var posto: Array = postos[i]
		if g.get_meta("turno", []) == posto: continue
		g.set_meta("turno", posto)
		g.rota.clear()
		g.gx = posto[0].x
		g.gy = posto[0].y
		if posto[1] in ["anda", "carrega"]: _troca(g, posto)
		else: g.faz(posto[1], posto[2])


func _troca(g: Figurante, posto: Array) -> void:
	if g.get_meta("turno", []) != posto: return
	var a: Vector2 = posto[0]
	var b := a + Vector2(5 if posto[2] == 0 else -5, 0)
	var destino := a if absf(g.gx - b.x) < 0.01 else b
	g.vai([destino], "carrega" if destino.x > g.gx else "anda", _troca.bind(g, posto))
