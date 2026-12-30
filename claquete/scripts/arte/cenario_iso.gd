class_name CenarioIso
extends RefCounted
## O cenário de cada lugar de cena visto em isométrico: piso, paredes de tapadeira, enfeites e o que há em volta (estúdio ou externa).
## Fica separado da tela porque o desenho roda em outra thread e a tela pode fechar antes dele terminar.

const O := Vector2(5, 4)        ## canto do cenário no palco, em metros
const T := Vector2(9.0, 6.4)    ## tamanho do cenário
const MEIO := O + T * 0.5 + Vector2(0.3, 0.6)

## parede, piso, enfeites da parede clara (ao longo de x), enfeites da parede escura (ao longo de y), móveis [nome, x, y, cor].
const SETS := {
	"sala": {"parede": "a9b7a2", "piso": "tabua", "a": [["janela", 1.2], ["quadro", 4.6], ["janela", 6.4]], "b": [["quadro", 3.4]], "tapete": "8c3b34", "m": [["sofa", 2.9, 0.5, "7c3a35"], ["mesinha", 3.2, 2.3], ["estante", 6.6, 0.1], ["abajur", 2.0, 0.6], ["poltrona", 0.3, 2.6, "4f6b5a"], ["planta", 8.2, 1.0]]},
	"quarto": {"parede": "b9a3b5", "piso": "tabua", "a": [["janela", 5.4], ["quadro", 1.6]], "b": [["porta", 3.6]], "tapete": "4e5d86", "m": [["cama", 0.8, 0.2, "4e5d86"], ["abajur", 3.4, 0.4], ["penteadeira", 7.0, 0.1], ["poltrona", 5.4, 0.9, "8c6b4a"]]},
	"escritorio": {"parede": "8e9aa0", "piso": "carpete", "a": [["persiana", 1.4], ["persiana", 4.0], ["quadro", 7.2]], "b": [["porta", 3.6]], "m": [["mesa", 3.0, 1.6], ["cadeira", 3.8, 0.7], ["arquivo", 0.3, 0.2], ["arquivo", 1.1, 0.2], ["estante", 6.4, 0.1], ["planta", 8.3, 1.0]]},
	"delegacia": {"parede": "8a8f7c", "piso": "xadrez", "a": [["persiana", 0.8], ["lousa", 3.4], ["grade", 6.4]], "b": [["porta", 3.6]], "m": [["mesa", 1.4, 1.5], ["cadeira", 2.2, 0.6], ["arquivo", 0.2, 0.2], ["mesa", 4.4, 1.5], ["espera", 6.3, 1.0, "5a4a36"]]},
	"corredor": {"parede": "7d8a86", "piso": "xadrez", "a": [["porta", 0.8], ["quadro", 2.9], ["porta", 4.2], ["porta", 7.0]], "b": [["janela", 2.6]], "m": [["planta", 3.0, 0.3], ["espera", 5.8, 0.2, "8c4a3a"]]},
	"hospital": {"parede": "cfdcda", "piso": "azulejo", "a": [["porta", 0.8], ["janela", 3.4], ["janela", 6.2]], "b": [["quadro", 3.4]], "m": [["maca", 3.2, 0.3], ["maca", 6.2, 0.3], ["espera", 0.3, 3.4, "4f8f96"]]},
	"cafe": {"parede": "a4633f", "piso": "xadrez", "a": [["prateleira", 1.0], ["letreiro", 5.4]], "b": [["janela", 2.6]], "m": [["balcao", 0.6, 1.4, "6b4527"], ["mesa_redonda", 6.2, 1.2], ["cadeira", 5.7, 1.0], ["cadeira", 7.6, 1.4], ["mesa_redonda", 1.0, 3.8], ["cadeira", 1.4, 3.1]]},
	"bar": {"parede": "4b2f33", "piso": "tabua", "a": [["prateleira", 0.8], ["prateleira", 3.4], ["letreiro", 6.8]], "b": [["quadro", 3.0]], "m": [["balcao", 1.0, 1.4, "5a2f22"], ["banqueta", 1.5, 2.5, "8c2230"], ["banqueta", 2.7, 2.5, "8c2230"], ["banqueta", 3.9, 2.5, "8c2230"], ["mesa_redonda", 7.0, 1.6], ["cadeira", 6.5, 1.4], ["cadeira", 8.2, 1.7]]},
	"restaurante": {"parede": "7a2f3a", "piso": "tabua", "a": [["cortina", 0.6], ["quadro", 3.6], ["cortina", 6.4]], "b": [["quadro", 3.0]], "m": [["mesa_redonda", 1.2, 1.2], ["cadeira", 0.7, 1.0], ["cadeira", 2.5, 1.3], ["mesa_redonda", 4.6, 0.8], ["cadeira", 4.1, 0.6], ["cadeira", 6.0, 0.9], ["mesa_redonda", 7.2, 1.8], ["planta", 8.3, 0.3]]},
	"salao": {"parede": "b08a4a", "piso": "marmore", "a": [["cortina", 0.4], ["vitral", 3.4], ["cortina", 6.8]], "b": [["espelho", 2.6]], "tapete": "7a1626", "m": [["coluna", 0.5, 0.4], ["coluna", 7.6, 0.4], ["sofa", 3.2, 0.3, "7a1626"]]},
	"cozinha": {"parede": "d9cfae", "piso": "xadrez", "a": [["janela", 1.8], ["prateleira", 5.2]], "b": [["porta", 3.8]], "m": [["fogao", 0.3, 0.2], ["pia", 1.4, 0.2, "7fa08f"], ["pia", 3.5, 0.2, "7fa08f"], ["geladeira", 5.7, 0.2], ["mesa", 6.4, 2.0]]},
	"laboratorio": {"parede": "9db0b5", "piso": "azulejo", "a": [["lousa", 0.8], ["painel", 5.0]], "b": [["porta", 3.6]], "m": [["bancada", 0.8, 0.6], ["bancada", 4.6, 0.6], ["banqueta", 2.6, 2.0, "3a4148"], ["arquivo", 8.1, 0.2]]},
	"galpao": {"parede": "6b5f55", "piso": "cimento", "a": [["portao", 0.8], ["janelao", 5.4]], "b": [["janelao", 2.0]], "m": [["caixotes", 5.4, 0.4], ["barril", 8.0, 0.4], ["barril", 7.9, 1.4], ["caixote", 0.5, 3.6], ["caixotes", 0.3, 0.6]]},
	"porao": {"parede": "544a45", "piso": "cimento", "a": [["canos", 0.0], ["porta", 6.6]], "b": [["canos", 0.0]], "m": [["barril", 0.4, 0.4], ["barril", 1.4, 0.4], ["caixotes", 3.0, 0.4], ["cadeira", 5.6, 1.6], ["estante", 0.2, 3.4]]},
	"tribunal": {"parede": "6b4527", "piso": "marmore", "a": [["brasao", 3.8], ["painelado", 0.4], ["painelado", 6.4]], "b": [["painelado", 1.4]], "m": [["tribuna", 2.6, 0.2], ["mesa", 0.6, 3.0], ["mesa", 6.4, 2.6]]},
	"parlamento": {"parede": "5a3a2a", "piso": "marmore", "a": [["brasao", 3.8], ["cortina", 0.4], ["cortina", 7.0]], "b": [["painelado", 1.4]], "tapete": "7a1626", "m": [["tribuna", 2.6, 0.2], ["banco_igreja", 0.3, 3.0], ["banco_igreja", 5.6, 2.4]]},
	"igreja": {"parede": "b8b0a0", "piso": "marmore", "a": [["vitral", 0.8], ["vitral", 6.6], ["cruz", 4.0]], "b": [["vitral", 2.6]], "tapete": "8c2230", "m": [["altar", 3.0, 0.4], ["banco_igreja", 0.4, 3.2], ["coluna", 0.4, 0.3], ["coluna", 7.6, 0.3]]},
	"estacao": {"parede": "8f7a5c", "piso": "marmore", "a": [["relogio", 1.6], ["arco", 3.4], ["arco", 6.2]], "b": [["letreiro", 3.0]], "m": [["banco", 0.8, 1.0], ["malas", 3.4, 1.4], ["banco", 5.8, 1.0], ["malas", 8.0, 1.8]]},
	"aeroporto": {"parede": "b9c4cb", "piso": "azulejo", "a": [["painel", 0.8], ["janelao", 3.8], ["janelao", 6.4]], "b": [["letreiro", 3.0]], "m": [["espera", 0.6, 1.4, "37506b"], ["espera", 4.2, 1.0, "37506b"], ["malas", 7.6, 1.6]]},
	"camarim": {"parede": "8c4f63", "piso": "tabua", "a": [["quadro", 4.6]], "b": [["porta", 3.6]], "tapete": "c59b45", "m": [["penteadeira", 0.5, 0.1], ["penteadeira", 2.6, 0.1], ["cadeira", 1.0, 1.1], ["arara", 6.0, 0.4], ["poltrona", 0.3, 2.4, "7a1f4d"]]},
	"banheiro": {"parede": "8fb0ad", "piso": "xadrez", "a": [["espelho", 0.8], ["espelho", 3.0], ["porta", 6.4]], "b": [["janela", 2.6]], "m": [["pia", 0.8, 0.1, "e6e3da"], ["pia", 3.0, 0.1, "e6e3da"]]},
	"cofre": {"parede": "7f8890", "piso": "azulejo", "a": [["cofre", 3.2], ["gavetas", 0.4], ["gavetas", 6.6]], "b": [["gavetas", 1.6]], "m": [["mesa", 6.0, 1.8], ["malas", 1.4, 1.6]]},
	"nave": {"parede": "4d5966", "piso": "metal", "a": [["visor", 2.4], ["painel", 0.2], ["painel", 6.8]], "b": [["painel", 1.4]], "m": [["console", 3.0, 0.8], ["console", 0.3, 2.8], ["poltrona", 4.0, 2.2, "3a4654"], ["console", 6.2, 0.8]]},
	"palco": {"parede": "6b1624", "piso": "tabua", "a": [["cortina", 0.1], ["cortina", 2.3], ["cortina", 4.5], ["cortina", 6.7]], "b": [["cortina", 0.0], ["cortina", 2.1], ["cortina", 4.3]], "m": [["piano", 6.6, 0.9]]},
	"teatro": {"parede": "5a1f38", "piso": "tabua", "a": [["cortina", 0.1], ["cortina", 2.3], ["cortina", 4.5], ["cortina", 6.7]], "b": [["cortina", 0.0], ["cortina", 2.1], ["cortina", 4.3]], "m": [["coluna", 0.4, 0.4], ["coluna", 7.6, 0.4]]},
	"rua": {"parede": "9a5a44", "alto": 6.6, "piso": "asfalto", "a": [["vitrine", 0.6], ["porta", 3.8], ["vitrine", 5.6]], "b": [["vitrine", 1.6]], "m": [["poste", 0.9, 1.6], ["carro", 5.2, 0.5, "35588c"], ["poste", 8.6, 1.4]]},
	"patio": {"parede": "d8c49a", "alto": 4.4, "piso": "terra", "a": [["janela", 1.2], ["porta", 4.2], ["janela", 6.4]], "b": [["janela", 2.6]], "m": [["varal", 0.6, 1.4], ["planta", 3.6, 0.4], ["banco", 6.4, 0.7], ["arvore", 7.8, 1.6], ["barril", 0.3, 0.3]]},
	"mercado": {"parede": "c08a5a", "alto": 4.6, "piso": "pedra", "a": [["arco", 0.8], ["arco", 3.6], ["arco", 6.4]], "b": [["janela", 2.6]], "m": [["barraca", 0.4, 0.8, "b8402f"], ["barraca", 3.4, 0.6, "35684f"], ["barraca", 6.2, 0.8, "c59b45"], ["caixote", 0.5, 3.4]]},
	"castelo": {"parede": "8a8478", "alto": 6.0, "piso": "pedra", "a": [["arco", 3.6], ["seteira", 1.2], ["seteira", 7.4]], "b": [["seteira", 2.6]], "ameia": true, "m": [["tocha", 2.8, 0.4], ["tocha", 6.4, 0.4], ["barril", 0.6, 0.6], ["caixote", 7.6, 1.0]]},
	"ruinas": {"parede": "a89878", "alto": 3.0, "piso": "terra", "a": [["arco", 1.6]], "b": [], "quebra": true, "m": [["coluna", 0.6, 0.8], ["coluna_partida", 4.6, 0.6], ["coluna", 7.2, 0.6], ["pedra", 3.4, 2.2], ["moita", 0.4, 3.6]]},
	"telhado": {"parede": "7d6f68", "alto": 1.3, "piso": "cimento", "a": [], "b": [], "ceu": true, "m": [["caixa_agua", 0.6, 0.6], ["antena", 4.4, 0.4], ["antena", 7.8, 0.8], ["caixote", 3.0, 0.7]]},
	"praia": {"piso": "areia", "m": [["palmeira", 0.4, 1.4], ["palmeira", 8.2, 0.8], ["guarda_sol", 1.6, 1.8, "c4574a"], ["pedra", 6.4, 0.8], ["palmeira", -1.8, 4.2]]},
	"campo": {"piso": "grama", "m": [["arvore", 0.2, 0.6], ["arvore", 7.4, -0.6, "5d8a4e"], ["moita", 2.6, 0.6], ["pedra", 5.2, 0.8], ["arvore", -2.4, 3.2, "456f42"], ["moita", 8.6, 2.6]]},
	"horizonte": {"piso": "terra", "m": [["pedra", 0.8, 0.8], ["pedra", 6.8, 0.4], ["moita", 3.4, 0.4], ["moita", 8.4, 2.4], ["pedra", -1.4, 3.4], ["arvore", -2.6, 0.2, "6f7f45"]]}}

var d: Dictionary
var set_ := ""
var noite := false
var fora := false
var claro := false
var digital := false
var mundo: Rect2
var marcas := []
var trilho := true


func _init(d_: Dictionary, op: Dictionary) -> void:
	d = d_
	set_ = op.set
	noite = op.noite
	fora = op.fora
	claro = op.claro
	digital = op.digital
	mundo = op.mundo
	marcas = op.marcas
	trilho = op.get("trilho", true)


static func cor_do_chao(d: Dictionary) -> Color:
	return Color({"tabua": "8a6238", "carpete": "4d5a66", "xadrez": "d8d2c2", "azulejo": "c3ced0", "marmore": "cbc0aa", "cimento": "77726b", "metal": "3f4953", "asfalto": "4a4d52", "terra": "a5875c", "pedra": "8d8473", "areia": "e2c88f", "grama": "6f9350"}[d.piso])


func chao(i: Iso) -> void:
	var g := mundo
	var a: Vector2 = g.position
	var b: Vector2 = g.end
	var cor := cor_do_chao(d)
	var solo: String = {"tabua": "assoalho", "carpete": "feltro", "xadrez": "ceramica", "azulejo": "ceramica", "marmore": "ceramica", "cimento": "laje", "metal": "metal", "asfalto": "asfalto", "terra": "terra", "pedra": "calcada", "areia": "areia", "grama": "grama"}[d.piso]
	if i.geo: i.mat = solo if fora else "laje"
	if fora:
		i.topo(a.x, a.y, b.x, b.y, 0, cor.darkened(0.06))
		_textura_fora(i, d, cor)
	else:
		# o galpão do estúdio: piso preto fosco, paredes acolchoadas, passarela de luz
		i.topo(0, 0, b.x, b.y, 0, Color("3a3d44"))
		for x in range(2, int(b.x), 2): i.s.traco(Svg.reta([i.p(x, 0), i.p(x, b.y)], false), Color(0, 0, 0, 0.16), 1.2)
		if i.geo: i.mat = "feltro"
		i.face_y(0, b.x, 0, 0, 9, Color("4a4f5a")); i.face_x(0, 0, b.y, 0, 9, Color("5b616e"))
		i.na_y(0, 0, 9); for x in int(b.x / 1.5): i.r2(x * 1.5 + 0.05, 0.1, 1.38, 8.8, Color("434853" if x % 2 else "3d424c"))
		i.s.fecha(); i.na_x(0, b.y, 9); for x in int(b.y / 1.5): i.r2(x * 1.5 + 0.05, 0.1, 1.38, 8.8, Color("2f333c" if x % 2 else "2a2e36"))
		i.s.fecha()
		for z in [7.6, 8.0]: i.s.traco(Svg.reta([i.p(0.1, b.y, z), i.p(0.1, 0.1, z), i.p(b.x, 0.1, z)], false), Color("171a1f"), 3.0)
		for x in range(2, int(b.x), 3): i.bola(x, 0.5, 7.3, 0.3, Color("20242a")); i.s.pinta(Svg.oval(i.p(x, 0.7, 7.2), 0.17 * i.e, 0.17 * i.e), Color("ffeec2"))
	var alto: float = d.get("alto", 4.3)
	if i.geo: i.mat = "feltro" if digital else solo
	if digital:
		var v := Color("46b562")
		i.topo(O.x - 0.5, O.y - 0.5, O.x + T.x + 0.4, O.y + T.y + 0.6, 0.01, v)
		i.face_y(O.x - 0.5, O.x + T.x + 0.4, O.y - 0.5, 0, 5.6, v); i.face_x(O.x - 0.5, O.y - 0.5, O.y + T.y + 0.6, 0, 5.6, v.lightened(0.18))
		i.na_y(O.x - 0.5, O.y - 0.5, 5.6)
		for q in 10:
			var o := Vector2(0.9 + (q % 5) * 1.9, 1.3 + (q / 5) * 2.2)
			i.r2(o.x - 0.13, o.y - 0.02, 0.26, 0.04, Color("e9f7ea")); i.r2(o.x - 0.02, o.y - 0.13, 0.04, 0.26, Color("e9f7ea"))
		i.s.fecha()
	else:
		if not fora or d.piso in ["asfalto", "pedra", "cimento"]: _piso_do_set(i, d, cor)
		if i.geo: i.mat = "reboco" if fora else ("feltro" if set_ in ["palco", "teatro"] else ("metal" if set_ == "nave" else "liso"))
		if d.has("ceu"): _skyline(i)
		if d.has("parede"): _paredes(i, d, alto)
	# marcas de fita onde o elenco para
	for q in marcas: for w in [[-0.16, -0.16, 0.16, 0.16], [-0.16, 0.16, 0.16, -0.16]]: i.s.traco(Svg.reta([i.p(q.x + w[0], q.y + w[1], 0.02), i.p(q.x + w[2], q.y + w[3], 0.02)], false), Color("e9503a") if not digital else Color("f5f7f2"), 0.05 * i.e)
	# trilhos da câmera
	if trilho: for y in [12.62, 13.5]: i.s.traco(Svg.reta([i.p(6.2, y, 0.06), i.p(13.4, y, 0.06)], false), Color("aab3ba"), 0.09 * i.e)
	if trilho: for x in 13: i.s.traco(Svg.reta([i.p(6.4 + x * 0.57, 12.45, 0.03), i.p(6.4 + x * 0.57, 13.67, 0.03)], false), Color("6b4d31"), 0.12 * i.e)
	i.mat = ""
	if not claro and i.geo == null:
		var o := i.p(MEIO.x, MEIO.y); var raio := 13.0 * i.e
		var esc := Color("05070d") if not noite else Color("060b1c")
		var r := PackedVector2Array([i.p(a.x, b.y), i.p(a.x, b.y, 9.5), i.p(a.x, a.y, 9.5), i.p(b.x, a.y, 9.5), i.p(b.x, a.y), i.p(b.x, b.y)])
		i.s.forma(Svg.reta(r), i.s.radial(o - Vector2(0, 1.5 * i.e), raio, [[0.0, Color(esc, 0.0 if not noite else 0.16)], [0.42, Color(esc, 0.06 if not noite else 0.24)], [0.75, Color(esc, 0.6)], [1.0, Color(esc, 0.86)]]))


func _textura_fora(i: Iso, d: Dictionary, cor: Color) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 9
	var g := mundo
	for q in 260:
		var o := i.p(r.randf_range(g.position.x, g.end.x), r.randf_range(g.position.y, g.end.y))
		var t := r.randf_range(0.05, 0.16) * i.e
		if d.piso == "grama": i.s.traco(Svg.reta([o, o + Vector2(r.randf_range(-0.6, 0.6), -1.7) * t], false), cor.lightened(0.12).darkened(r.randf() * 0.3), 1.6)
		else: i.s.pinta(Svg.oval(o, t, t * 0.5), Color(cor.lightened(0.1).darkened(r.randf() * 0.34), 0.7))
	if d.piso == "areia":   # o mar entra pelo fundo
		var mar := [[-4, -4], [23, -4], [23, 1.4], [16, 1.0], [10, 1.8], [4, 1.1], [-4, 1.7]]
		i.poli(mar.map(func(q): return [q[0], q[1] + 0.7]), Color("c9b078")); i.poli(mar.map(func(q): return [q[0], q[1] + 0.24]), Color("f6f7f1")); i.poli(mar, Color("3f97a8"))
		i.poli([[-4, -4], [23, -4], [23, -1.0], [-4, -0.6]], Color("2b7690"))
		for q in 26: var x := r.randf_range(-3.5, 20); var y := r.randf_range(-3.6, 0.8); i.s.traco(Svg.reta([i.p(x, y), i.p(x + r.randf_range(0.5, 1.6), y)], false), Color(1, 1, 1, 0.45), 2.0)
	if d.piso == "asfalto": i.topo(-4, 7.2, 23, 7.5, 0.0, Color("c9c2b4")); for x in 9: i.topo(-3.6 + x * 3.0, 15.3, -2.0 + x * 3.0, 15.55, 0.0, Color("e7e2d2"))


func _piso_do_set(i: Iso, d: Dictionary, cor: Color) -> void:
	var x0 := O.x; var y0 := O.y; var x1 := O.x + T.x; var y1 := O.y + T.y
	if d.piso == "asfalto":
		i.topo(x0 - 4 if fora else x0, y0, x1 + 4 if fora else x1, y0 + 2.2, 0.0, Color("a7a196")); return
	i.topo(x0, y0, x1, y1, 0.0, cor)
	match d.piso:
		"tabua":
			for n in int(T.y / 0.32): i.topo(x0, y0 + n * 0.32, x1, minf(y0 + (n + 1) * 0.32, y1), 0.0, cor.lightened(0.05 * (n % 3)).darkened(0.05 * ((n * 7) % 4)))
		"xadrez", "azulejo", "marmore", "pedra":
			var t: float = {"xadrez": 0.6, "azulejo": 0.6, "marmore": 1.28, "pedra": 0.8}[d.piso]
			var esc: Color = {"xadrez": Color("5b4a44"), "azulejo": cor.darkened(0.06), "marmore": cor.darkened(0.14), "pedra": cor.darkened(0.12)}[d.piso]
			for x in ceili(T.x / t): for y in ceili(T.y / t): if (x + y) % 2: i.topo(x0 + x * t, y0 + y * t, minf(x0 + (x + 1) * t, x1), minf(y0 + (y + 1) * t, y1), 0.0, esc)
		"metal": for x in 6: for y in 4: i.topo(x0 + x * 1.5 + 0.06, y0 + y * 1.6 + 0.06, x0 + x * 1.5 + 1.44, y0 + y * 1.6 + 1.54, 0.0, cor.lightened(0.07 + 0.03 * ((x + y) % 2)))
	if d.has("tapete"):
		var tc := Color(d.tapete)
		if i.geo: i.mat = "feltro"
		i.topo(x0 + 2.2, y0 + 1.7, x0 + 7.2, y0 + 5.2, 0.01, tc.lightened(0.25)); i.topo(x0 + 2.4, y0 + 1.9, x0 + 7.0, y0 + 5.0, 0.01, tc); i.topo(x0 + 2.8, y0 + 2.3, x0 + 6.6, y0 + 4.6, 0.01, tc.lightened(0.1))


## Silhueta da cidade pintada atrás do parapeito.
func _skyline(i: Iso) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 5
	for q in 13:
		var h := r.randf_range(3.0, 7.5); var w := r.randf_range(0.9, 1.7); var x := -3.0 + q * 1.7
		var cc := Color("6f86a0") if claro else Color("1c2740")
		i.face_y(x, x + w, 0.4, 0, h, cc.lightened(r.randf() * 0.1)); i.face_x(x + w, -0.4, 0.4, 0, h, cc)
		i.na_y(x, 0.4, h); for z in int(h / 0.7): for u in 3: if r.randf() < 0.55: i.r2(0.14 + u * w * 0.3, 0.25 + z * 0.66, w * 0.17, 0.32, Color("ffd98a") if not claro else Color("a9c3d6"))
		i.s.fecha()


func _paredes(i: Iso, d: Dictionary, h: float) -> void:
	var p := Color(d.parede)
	var x0 := O.x; var y0 := O.y; var x1 := O.x + T.x; var y1 := O.y + T.y
	i.face_y(x0, x1, y0, 0, h, p); i.face_x(x0, y0, y1, 0, h, p.lightened(0.1) if i.geo == null else p)
	# espessura da tapadeira e escoras: é cenário, não casa
	for q in [[x0 - 0.16, y0 - 0.16, x1, y0], [x0 - 0.16, y0 - 0.16, x0, y1]]: i.topo(q[0], q[1], q[2], q[3], h, Color("c9a878"))
	i.face_y(x0 - 0.16, x0, y1, 0, h, Color("b08d5e")); i.face_x(x1, y0 - 0.16, y0, 0, h, Color("b08d5e"))
	if not fora: i.s.traco(Svg.reta([i.p(x1 + 0.02, y0 - 0.1, h * 0.8), i.p(x1 + 1.5, y0 - 0.1, 0)], false), Color("a5834f"), 0.09 * i.e); i.s.traco(Svg.reta([i.p(x0 - 0.1, y1 + 0.02, h * 0.8), i.p(x0 - 0.1, y1 + 1.3, 0)], false), Color("8a6c40"), 0.09 * i.e)
	if d.has("ameia"): for x in 6: i.caixa(x0 + 0.2 + x * 1.5, y0 - 0.2, h, 0.8, 0.3, 0.6, p)
	for lado in 2:
		var larg := T.x if lado == 0 else T.y
		if lado == 0: i.na_y(x0, y0, h)
		else: i.na_x(x0, y1, h)
		var esc := 0.0 if lado == 0 or i.geo != null else 0.3
		var rod := p.darkened(0.3 + esc * 0.5)
		if d.piso in ["asfalto", "pedra", "terra"] or set_ in ["galpao", "castelo", "porao"]:   # tijolo ou pedra aparente
			var rr := RandomNumberGenerator.new(); rr.seed = 3 + lado
			for q in int(larg * h * 0.9): i.r2(rr.randf_range(0, larg - 0.5), rr.randf_range(0.1, h - 0.3), 0.42, 0.17, Color(p.darkened(rr.randf_range(0.04, 0.24) + esc), 0.6))
		elif set_ not in ["palco", "teatro", "nave"]:
			i.r2(0, h - 0.2, larg, 0.2, rod); i.r2(0, 0, larg, 0.13, rod.lightened(0.14))
			if set_ in ["sala", "quarto", "corredor", "salao", "restaurante", "camarim", "tribunal", "parlamento"]:
				i.r2(0, h - 1.35, larg, 1.15, Color(p.darkened(0.16 + esc * 0.7), 0.85)); i.r2(0, h - 1.4, larg, 0.07, rod)
		if d.has("quebra"): for q in 8: i.s.pinta(Svg.oval(Vector2(q * larg / 7.0, 0) * i.e, 0.8 * i.e, (0.3 + 0.35 * (q * 5 % 3)) * i.e), cor_do_chao(d).darkened(0.06))
		for q in d["ab"[lado]]:
			var u: float = q[1] if lado == 0 else larg - q[1] - 1.8
			_enfeite(i, q[0], u, h, p.darkened(esc), larg)
		i.s.fecha()


## Enfeites chapados na parede: u anda para a direita, v desce a partir do alto (h é o alto da parede).
func _enfeite(i: Iso, n: String, u: float, h: float, p: Color, larg: float) -> void:
	var ceu := Color("9cc6dd") if not noite else Color("22345a")
	var mad := Color("7a5233")
	var claro_ := Color("f0e9da")
	match n:
		"janela": i.r2(u, h - 3.4, 1.9, 1.9, claro_); _vidro(i, u + 0.1, h - 3.3, 1.7, 1.7, ceu); i.r2(u + 0.92, h - 3.3, 0.07, 1.7, claro_); i.r2(u, h - 2.5, 1.9, 0.07, claro_); i.r2(u - 0.2, h - 3.55, 0.5, 2.3, Color(p.lightened(0.3), 0.92)); i.r2(u + 1.6, h - 3.55, 0.5, 2.3, Color(p.lightened(0.3), 0.92))
		"persiana": _vidro(i, u, h - 3.4, 2.1, 1.9, ceu); for z in 11: i.r2(u - 0.05, h - 3.42 + z * 0.175, 2.2, 0.09, Color("e9e2cf"))
		"janelao": i.r2(u, h - 3.9, 2.3, 2.5, Color("2b2f35")); for x in 4: for z in 4: _vidro(i, u + 0.08 + x * 0.55, h - 3.82 + z * 0.6, 0.48, 0.53, ceu.darkened(0.08 * ((x + z) % 3)))
		"porta": i.r2(u - 0.1, h - 3.0, 1.5, 3.0, claro_.darkened(0.12)); i.r2(u, h - 2.9, 1.3, 2.9, mad); for z in 2: i.r2(u + 0.18, h - 2.65 + z * 1.3, 0.94, 1.05, mad.lightened(0.12)); i.s.pinta(Svg.oval(Vector2(u + 1.14, h - 1.4) * i.e, 0.07 * i.e, 0.07 * i.e), Color("e2b64c"))
		"portao": i.r2(u, h - 3.9, 3.4, 3.9, Color("59626b")); for z in 13: i.r2(u, h - 3.9 + z * 0.3, 3.4, 0.05, Color("3d444b"))
		"quadro": i.r2(u, h - 3.3, 1.6, 1.15, Color("c9a24a")); i.r2(u + 0.1, h - 3.2, 1.4, 0.95, Color("5a7f8c")); i.r2(u + 0.1, h - 2.7, 1.4, 0.45, Color("6b7f4a")); i.s.pinta(Svg.oval(Vector2(u + 1.1, h - 2.95) * i.e, 0.13 * i.e, 0.13 * i.e), Color("f3d27a"))
		"espelho": i.r2(u, h - 3.6, 1.9, 2.2, Color("d9b45c"), 0.2); _vidro(i, u + 0.12, h - 3.48, 1.66, 1.96, Color("b9d2d8"))
		"prateleira":
			for z in 3:
				i.r2(u, h - 3.3 + z * 0.72 + 0.52, 2.4, 0.07, mad.lightened(0.1))
				for x in 11: var a := 0.26 + 0.05 * ((x * 5 + z) % 4); i.r2(u + 0.08 + x * 0.21, h - 3.3 + z * 0.72 + 0.52 - a, 0.13, a, Color(["37603f", "8c3b34", "c9a24a", "7fa2b5", "d8d0bf"][(x * 3 + z) % 5]), 0.03)
		"letreiro": i.r2(u, h - 3.7, 2.0, 0.95, Color("1d2025"), 0.12); i.s.traco(Svg.ret((u + 0.08) * i.e, (h - 3.62) * i.e, 1.84 * i.e, 0.79 * i.e, 0.1 * i.e), Color("ff8a5c"), 0.05 * i.e); i.texto({"cafe": "CAFÉ", "bar": "BAR", "estacao": "TRENS", "aeroporto": "EMBARQUE"}.get(set_, "ABERTO"), "LeagueGothic", 0.58, u + 1.0, h - 3.02, Color("ffe1b0"))
		"lousa": i.r2(u, h - 3.5, 2.6, 1.6, mad); i.r2(u + 0.08, h - 3.42, 2.44, 1.44, Color("2f4a40")); for z in 4: i.r2(u + 0.3, h - 3.2 + z * 0.28, [1.4, 0.9, 1.7, 0.7][z], 0.05, Color(1, 1, 1, 0.6))
		"grade": i.r2(u, h - 3.5, 2.4, 3.5, Color("22252a")); i.r2(u, h - 1.9, 2.4, 0.1, Color("8b949c")); for x in 9: i.r2(u + 0.05 + x * 0.28, h - 3.5, 0.08, 3.5, Color("8b949c"))
		"cortina":
			for x in 9: i.r2(u + x * 0.25, 0.1, 0.26, h - 0.15, Color("a3202f").lerp(p, 0.25).darkened(0.34 * absf(sin(x * 1.1))))
			i.r2(u - 0.05, 0, 2.35, 0.32, Color("c59b45"))
		"vitral":
			i.s.pinta(_ogiva(i, u, h - 4.0, 1.7, 3.0), Color("4b443c")); i.s.pinta(_ogiva(i, u + 0.12, h - 3.86, 1.46, 2.74), Color("e2b64c") if not noite else Color("6a5a7c"))
			for x in 3: for z in 5: i.r2(u + 0.2 + x * 0.45, h - 3.2 + z * 0.41, 0.39, 0.35, Color(["b8402f", "35588c", "e2b64c", "35684f", "7a4a8c"][(x * 2 + z) % 5]).darkened(0.4 if noite else 0.0))
		"arco": i.s.pinta(_ogiva(i, u, h - 3.6, 2.0, 3.6, 0.5), p.darkened(0.3)); i.s.pinta(_ogiva(i, u + 0.16, h - 3.42, 1.68, 3.42, 0.5), p.darkened(0.62))
		"seteira": i.r2(u, h - 3.4, 0.34, 1.6, p.darkened(0.7))
		"cruz": i.r2(u + 0.42, h - 4.1, 0.2, 1.9, Color("7a5233")); i.r2(u, h - 3.6, 1.04, 0.2, Color("7a5233"))
		"relogio": i.s.pinta(Svg.oval(Vector2(u + 0.7, h - 3.2) * i.e, 0.72 * i.e, 0.72 * i.e), Color("2b2f35")); i.s.pinta(Svg.oval(Vector2(u + 0.7, h - 3.2) * i.e, 0.6 * i.e, 0.6 * i.e), claro_); i.r2(u + 0.67, h - 3.65, 0.06, 0.48, Color("1d2025")); i.r2(u + 0.68, h - 3.22, 0.36, 0.06, Color("1d2025"))
		"brasao": i.s.pinta(Svg.oval(Vector2(u + 0.7, h - 3.5) * i.e, 0.62 * i.e, 0.62 * i.e), Color("e2b64c")); i.s.pinta(Svg.oval(Vector2(u + 0.7, h - 3.5) * i.e, 0.48 * i.e, 0.48 * i.e), Color("35588c")); i.r2(u + 0.62, h - 3.8, 0.16, 0.6, claro_)
		"painelado": for x in 3: i.r2(u + x * 0.85, h - 3.6, 0.72, 3.1, p.lightened(0.09), 0.03); i.r2(u + 0.08 + x * 0.85, h - 3.5, 0.56, 2.9, p.darkened(0.06), 0.03)
		"painel":
			i.r2(u, h - 3.6, 2.0, 1.9, Color("2b333c"), 0.08)
			for x in 5: for z in 4: i.r2(u + 0.13 + x * 0.36, h - 3.46 + z * 0.42, 0.28, 0.3, Color(["4fd3ff", "ffb04a", "78f0b0", "39505f", "ff6a5a"][(x * 3 + z * 2) % 5]), 0.03)
		"visor":
			i.r2(u, h - 3.9, 4.2, 2.1, Color("1d232b"), 0.3); i.r2(u + 0.15, h - 3.75, 3.9, 1.8, Color("060a1a"), 0.22)
			var r := RandomNumberGenerator.new(); r.seed = 4
			for q in 40: i.s.pinta(Svg.oval(Vector2(u + r.randf_range(0.3, 3.9), h - r.randf_range(2.1, 3.6)) * i.e, 0.02 * i.e, 0.02 * i.e), Color(1, 1, 1, r.randf_range(0.4, 1)))
			i.s.pinta(Svg.oval(Vector2(u + 3.0, h - 2.6) * i.e, 0.55 * i.e, 0.55 * i.e), Color("c9764a")); i.s.traco(Svg.oval(Vector2(u + 3.0, h - 2.6) * i.e, 0.85 * i.e, 0.16 * i.e), Color("e9c79a"), 0.05 * i.e)
		"canos": for z in 3: i.r2(0, 0.4 + z * 0.4, larg, 0.16, Color(["8a5a3c", "59626b", "6b7f4a"][z])); i.r2(0.6 + z * 2.6, 0.34 + z * 0.4, 0.2, 0.28, Color("2b2f35"))
		"vitrine":
			i.r2(u, h - 3.3, 2.6, 3.0, Color("3a2a22")); _vidro(i, u + 0.12, h - 2.9, 2.36, 2.1, Color("f3cf86") if noite else Color("9cc6dd"))
			for x in 7: i.r2(u - 0.1 + x * 0.4, h - 3.5, 0.4, 0.65, Color("b8402f") if x % 2 == 0 else claro_)
			for x in 2: i.r2(u + 0.2 + x * 1.3, h - 5.8, 0.9, 1.5, claro_); _vidro(i, u + 0.28 + x * 1.3, h - 5.72, 0.74, 1.34, Color("f3cf86") if noite and x == 0 else Color("4b6070"))
		"gavetas": for x in 5: for z in 7: i.r2(u + x * 0.42, h - 3.6 + z * 0.48, 0.38, 0.44, Color("b9a15c").darkened(0.05 * ((x + z) % 3))); i.r2(u + 0.15 + x * 0.42, h - 3.42 + z * 0.48, 0.1, 0.05, Color("5a4a24"))
		"cofre":
			var o := Vector2(u + 1.3, h - 1.9) * i.e
			i.s.pinta(Svg.oval(o, 1.65 * i.e, 1.65 * i.e), Color("4b535b")); i.s.pinta(Svg.oval(o, 1.45 * i.e, 1.45 * i.e), Color("a9b3ba")); i.s.traco(Svg.oval(o, 1.1 * i.e, 1.1 * i.e), Color("6d7780"), 0.09 * i.e)
			for q in 8: i.s.pinta(Svg.oval(o + Vector2.from_angle(q * TAU / 8) * 1.28 * i.e, 0.09 * i.e, 0.09 * i.e), Color("59626b"))
			for q in 3: i.s.traco(Svg.reta([o + Vector2.from_angle(q * PI / 3) * 0.6 * i.e, o - Vector2.from_angle(q * PI / 3) * 0.6 * i.e], false), Color("3d444b"), 0.11 * i.e)


func _vidro(i: Iso, x: float, y: float, w: float, h: float, cor: Color) -> void:
	i.r2(x, y, w, h, cor); i.s.pinta(Svg.reta([Vector2(x + w * 0.1, y + h) * i.e, Vector2(x + w * 0.55, y) * i.e, Vector2(x + w * 0.75, y) * i.e, Vector2(x + w * 0.3, y + h) * i.e]), Color(1, 1, 1, 0.16))


func _ogiva(i: Iso, x: float, y: float, w: float, h: float, bico := 0.75) -> String:
	var v := PackedVector2Array([Vector2(x, y + h) * i.e])
	for q in 13:
		var t := q / 12.0
		v.append(Vector2(x + w * t, y + bico * w * 0.8 * pow(absf(t * 2.0 - 1.0), 1.7)) * i.e)
	v.append(Vector2(x + w, y + h) * i.e)
	return Svg.reta(v)
