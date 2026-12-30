class_name Predios
extends RefCounted
## Os prédios do lote. Cada um desenha com as peças do Iso, a partir do canto do fundo (0,0). Nível muda tamanho e capricho.

## chave: [largura x, profundidade y, altura] em metros, para clicar, ordenar e reservar terreno.
const PLANTA := {"portao": [15.0, 3.0, 7.0], "escritorio": [13.0, 10.0, 18.0], "som": [22.0, 15.0, 11.0], "elenco": [12.0, 9.0, 7.5], "roteiros": [10.0, 8.0, 6.0], "pos": [12.0, 10.0, 9.0], "talentos": [12.0, 8.0, 9.0], "clube": [13.0, 8.0, 8.6], "cinema": [14.0, 12.0, 12.0],
	"atelie": [12.0, 9.0, 8.0], "museu": [14.0, 11.0, 9.5], "banca": [3.6, 2.6, 3.2], "caixa_dagua": [6.0, 6.0, 19.0], "tv": [12.0, 10.0, 11.0], "dados": [11.0, 9.0, 9.0], "aeroporto": [14.0, 10.0, 9.0], "palacio": [24.0, 9.0, 15.0], "cenario": [18.0, 12.0, 8.0], "obra": [14.0, 10.0, 5.0]}
const F := "LeagueGothic"
## De que são feitas as paredes. Os outros são de reboco.
const MATERIAL := {"atelie": "tijolo", "clube": "tijolo", "cinema": "tijolo", "dados": "liso", "pos": "metal", "tv": "liso", "banca": "metal", "aeroporto": "metal"}


static func desenha(i: Iso, nome: String, op := {}) -> void:
	var t: Array = PLANTA[nome]
	if nome != "portao" and nome != "caixa_dagua":
		i.sombra(0, 0, t[0], t[1], t[2] * 0.8)
	Predios.new().call(nome, i, op)


## Imagem do prédio com a posição do canto (0,0,0) dentro dela.
static func imagem(nome: String, esc: float, op := {}, noite := false, geo := [], calcula := false) -> Dictionary:
	var t: Array = PLANTA[nome]
	var s := Svg.new()
	var i := Iso.new(s, esc, noite)
	if geo and not noite: i.grava()
	i.calcula = calcula
	i.mat = MATERIAL.get(nome, "")
	desenha(i, nome, op)
	return recorte(s, t, esc, i, geo)


## Rasteriza o desenho de uma peça de planta [w, d, h] e diz onde ficou o canto (0,0,0).
static func recorte(s: Svg, t: Array, esc: float, i: Iso = null, relevo := [], amplia := 1.0) -> Dictionary:
	var esq: float = t[1] * Iso.KX * esc + 2.0 * esc
	var dir: float = t[0] * Iso.KX * esc + (2.5 + minf(t[2] * 0.36, 9.0)) * esc
	var cima: float = (t[2] + 5.0) * esc
	var baixo: float = (t[0] + t[1]) * Iso.KY * esc + 1.6 * esc
	var vb := Rect2(-esq, -cima, int(esq + dir), int(cima + baixo))
	var im := s.imagem(int(vb.size.x), int(vb.size.y), vb)
	if i == null or i.geo == null: return {"img": im, "o": Vector2(esq, cima)}
	var r := Rect2(-1.0, -1.0, t[0] + 2.0, t[1] + 4.0)
	return Solar.empilha(im, i, vb).merged({"o": Vector2(esq, cima), "alto": Solar.planta(i, r, relevo[0] * amplia, relevo[1] / amplia), "folga": r.position * amplia, "teto": i.tampas.reduce(func(a, q): return maxf(a, q.z), 0.0) * amplia})


## O portão leva o nome na letra da marca e o símbolo num medalhão em cima da viga.
func portao(i: Iso, op: Dictionary) -> void:
	var c := Color("e9dcc0")
	var marca: Dictionary = op.get("marca", {})
	var tintas: Array = Marca.de_fachada(marca) if marca else [Color("4a0f1c"), Color("f5c542"), Color("e9dcc0")]
	for x in [0.0, 12.2]:
		i.sombra(x, 0.4, 2.8, 2.2, 5.0)
		i.caixa(x, 0.4, 0, 2.8, 2.2, 5.4, c); i.caixa(x - 0.2, 0.2, 5.4, 3.2, 2.6, 0.4, c.lightened(0.1))
		i.na_y(x, 2.6, 5.0); i.r2(0.7, 0.8, 1.4, 3.2, tintas[0]); i.s.fecha()
	i.caixa(2.8, 1.0, 4.1, 9.4, 1.0, 1.9, tintas[0])
	i.na_y(2.8, 2.0, 6.0)
	var nome := String(op.get("nome", "FILMDOM"))
	var letra: Array = Marca.LETRAS[Marca.completa(marca).letra] if marca else ["", F, true, 0.03]
	if letra[2]: nome = nome.to_upper()
	var t := Letras.tinta(nome, letra[1], letra[3])
	var tam := minf(8.5 / maxf(t.size.x, 0.1), 1.02 / maxf(t.size.y, 0.1))
	i.texto(nome, letra[1], tam, 4.7, 0.95 - (t.position.y + t.size.y * 0.5) * tam, tintas[1], 0.5, true, letra[3])
	if marca:
		var o := Vector2(4.7, -1.46) * i.e
		if i.noite: i.s.forma(Svg.oval(o, 3.0 * i.e, 3.0 * i.e), i.s.radial(o, 3.0 * i.e, [[0.0, Color(tintas[1], 0.42)], [1.0, Color(tintas[1], 0.0)]]))
		else:
			i.s.pinta(Svg.oval(o + Vector2(0.10, 0.06) * i.e, 1.62 * i.e, 1.62 * i.e), tintas[0].darkened(0.45))
			i.s.pinta(Svg.oval(o, 1.62 * i.e, 1.62 * i.e), tintas[1])
			i.s.pinta(Svg.oval(o, 1.47 * i.e, 1.47 * i.e), tintas[0])
		Marca.pintada(i.s, marca, o, 1.24 * i.e, tintas[1].lightened(0.35) if i.noite else tintas[1], tintas[2], tintas[0])
	i.s.fecha()
	if op.get("gato", false): _gato(i, i.p(1.4, 1.5, 5.8))
	for k in 7:
		var x := 3.6 + k * 1.3
		if marca and absf(x - 7.5) < 1.5: continue   # o medalhão fica no meio
		if i.noite:
			i.s.pinta(Svg.oval(i.p(x, 2.05, 6.15), 0.16 * i.e, 0.16 * i.e), Color(1, 0.9, 0.6))
		else:
			i.s.pinta(Svg.oval(i.p(x, 1.5, 6.15), 0.13 * i.e, 0.13 * i.e), Color("fff3cf"))


## O gato preto que a casa adotou dorme em cima do pilar. De noite, só os olhos.
func _gato(i: Iso, o: Vector2) -> void:
	var e := i.e * 1.15
	var pelo := Color("1b161e")
	if not i.noite:
		i.s.traco(Svg.curva(PackedVector2Array([o + Vector2(0.30, -0.12) * e, o + Vector2(0.62, 0.05) * e, o + Vector2(0.66, 0.48) * e, o + Vector2(0.48, 0.72) * e])), pelo, 0.13 * e, 'stroke-linecap="round"')
		i.s.pinta(Svg.oval(o + Vector2(0.06, -0.36) * e, 0.33 * e, 0.42 * e), pelo)
		i.s.pinta(Svg.oval(o + Vector2(-0.02, -0.88) * e, 0.27 * e, 0.24 * e), pelo)
		for q in [-1.0, 1.0]: i.s.pinta(Svg.reta(PackedVector2Array([o + Vector2(-0.02 + q * 0.25, -0.92) * e, o + Vector2(-0.02 + q * 0.21, -1.26) * e, o + Vector2(-0.02 + q * 0.04, -1.06) * e])), pelo)
		i.s.pinta(Svg.oval(o + Vector2(-0.10, -0.03) * e, 0.10 * e, 0.06 * e), pelo.lightened(0.1))
	for q in [-1.0, 1.0]: i.s.pinta(Svg.oval(o + Vector2(-0.02 + q * 0.10, -0.90) * e, 0.045 * e, 0.055 * e), Color("ffd75a"))


func escritorio(i: Iso, op: Dictionary) -> void:
	var nv: int = op.get("nivel", 1)
	var c := Color("ead9b5")
	var an := 2 + nv
	i.caixa(0, 0, 0, 13, 10, 4.2, c)
	i.terraco(0, 0, 4.2, 13, 10, c, func():
		i.caixa(2.2, 1.6, 4.2, 8.4, 6.6, 3.2 * an, c.lightened(0.03))
		if i.geo: i.ar(11.0, 1.4, 4.2, 0.8), 0.5 if i.geo else 0.0)
	for a in an:
		var z := 4.2 + 3.2 * (a + 1)
		i.na_y(2.2, 8.2, z); 
		for k in 4: i.janela(0.6 + k * 1.95, 0.75, 1.25, 1.7, (a + k) % 3 != 0)
		i.s.fecha()
		i.na_x(10.6, 8.2, z)
		for k in 3: i.janela(0.65 + k * 1.95, 0.75, 1.25, 1.7, (a * 2 + k) % 3 != 1)
		i.s.fecha()
	var zt := 4.2 + 3.2 * an
	i.caixa(1.9, 1.3, zt, 9.0, 7.2, 0.5, Color("4a0f1c")); i.caixa(4.4, 3.0, zt + 0.5, 4.0, 3.6, 1.6, c)
	if i.geo:
		i.ar(2.4, 5.6, zt + 0.5); i.respiro(9.6, 2.2, zt + 0.5); i.respiro(10.1, 2.2, zt + 0.5, 0.55); i.placa_solar(4.7, 3.9, zt + 2.1, 3)
		i.cilindro(3.2, 2.6, zt + 0.5, 0.05, 3.2, Color("6c757b"))
	i.na_y(0, 10, 4.2)
	i.placa("ESCRITÓRIO", F, 1.05, 6.5, 0.95, Color("4a0f1c"), Color("f5c542"))
	i.r2(5.2, 1.9, 2.6, 2.3, Color("3a2a22")); i.janela(5.4, 2.05, 1.0, 2.1); i.janela(6.6, 2.05, 1.0, 2.1)
	for k in 2: i.janela(0.8 + k * 1.9, 2.0, 1.3, 1.5); 
	for k in 2: i.janela(8.8 + k * 1.9, 2.0, 1.3, 1.5)
	i.s.fecha()
	i.na_x(13, 10, 4.2)
	i.friso(10, 4.2, c)
	for k in 4: i.janela(0.9 + k * 2.2, 1.2, 1.4, 1.9, k % 2 == 0)
	i.s.fecha()
	i.caixa(4.9, 10, 2.35, 3.2, 1.0, 0.18, Color("7a1f33"))
	if i.geo:
		i.topo(4.9, 10, 8.1, 12.4, 0.03, Color("7a1f33"))
		for x in [4.5, 8.5]: i.vaso(x, 10.7)
		for k in 3: i.arbusto(1.0 + k * 1.25, 10.6, 0.95); i.arbusto(9.7 + k * 1.2, 10.6, 0.95)


func som(i: Iso, op: Dictionary) -> void:
	var n: int = op.get("n", 1)
	var c := Color(op.get("cor", "d8cdb6"))
	i.caixa(0, 0, 0, 22, 15, 6.6, c)
	i.arco(0, 0, 6.6, 22, 15, 3.6, Color(op.get("telhado", "8a3b3f")), c)
	i.na_y(0, 15, 6.6)
	i.r2(0, 5.9, 22, 0.7, c.darkened(0.25))
	if i.geo:
		for k in 5: i.s.pinta(Svg.ret((0.35 + k * 5.35) * i.e, 0, 0.34 * i.e, 5.9 * i.e), c.lightened(0.1)); i.s.pinta(Svg.ret((0.69 + k * 5.35) * i.e, 0, 0.1 * i.e, 5.9 * i.e), Color(0, 0, 0, 0.2))
		i.r2(0, 0, 22, 0.32, c.darkened(0.2)); i.s.pinta(Svg.ret(0, 0.32 * i.e, 22 * i.e, 0.16 * i.e), Color(0, 0, 0, 0.3))
	i.r2(1.2, 1.4, 6.4, 5.2, Color("5b6a72"), 0.05)
	for k in 6: i.r2(1.2, 1.4 + k * 0.86, 6.4, 0.09, Color("45525a"))
	i.texto("ESTÚDIO", F, 1.5, 10.9, 2.3, Color("4a0f1c"), 0.5)
	i.texto(str(n), F, 3.9, 10.9, 5.7, Color("4a0f1c"), 0.5)
	i.r2(14.0, 0.75, 6.4, 4.6, Color("3a2a22")); i.r2(14.15, 0.9, 6.1, 4.3, Color("efe6d2"))  # moldura do cartaz: a cena cola o cartaz por cima
	i.r2(20.75, 4.3, 0.95, 2.3, Color("6b1a2b"))
	i.luz2(20.95, 3.6, 0.55, 0.4, Color(1.0, 0.25, 0.2) if op.get("gravando", false) else Color(0.3, 0.8, 0.4))
	i.s.fecha()
	i.na_x(22, 15, 6.6)
	i.r2(0, 5.9, 15, 0.7, c.darkened(0.45))
	i.r2(4.4, 1.1, 6.2, 5.5, Color("48545b"), 0.05)
	for k in 6: i.r2(4.4, 1.1 + k * 0.9, 6.2, 0.09, Color("39444b"))
	i.texto(str(n), F, 2.4, 7.5, 4.9, Color(1, 1, 1, 0.5), 0.5)
	i.s.fecha()
	if i.geo:
		i.mat = "metal"
		i.duto(6.6, 7.0, 9.9, 7.6, 0.7)
		for x in [4.4, 14.2]: i.ar(x, 6.7, 9.95, 1.35)
		i.mat = ""
		for x in [2.2, 11.0, 18.6]: i.respiro(x, 5.0, 9.6, 0.9)
		for x in [7.9, 13.4]: i.caixa(x, 15.0, 0, 0.2, 0.55, 1.0, Color("d8b13c"))
		i.caixote(20.4, 15.2, 0.7); i.caixa(8.5, 15.05, 2.0, 0.5, 0.5, 0.6, Color("4b555b"))
		i.caixa(1.0, 15.0, 5.35, 6.8, 1.1, 0.16, Color("5a656c"))
	else:
		i.caixa(4, 6.4, 10.0, 1.8, 1.8, 0.9, Color("9aa3a9")); i.caixa(14, 6.4, 10.0, 1.8, 1.8, 0.9, Color("9aa3a9"))


func elenco(i: Iso, _op: Dictionary) -> void:
	var c := Color("cfe0da")
	i.caixa(0, 0, 0, 12, 9, 5.4, c); i.caixa(-0.3, -0.3, 5.4, 12.6, 9.6, 0.6, Color("2f6f73"))
	if i.geo: i.terraco(-0.3, -0.3, 6.0, 12.6, 9.6, Color("2f6f73"), func(): i.ar(1.2, 1.4, 6.0); i.claraboia(5.0, 2.6, 6.0, 3.0, 1.8); i.respiro(10.4, 1.6, 6.0); i.ar(8.6, 5.4, 6.0, 0.85), 0.4)
	i.na_y(0, 9, 5.4)
	i.placa("ELENCO", F, 1.45, 6, 1.75, Color("2f6f73"), Color("fff4d8"))
	i.r2(4.9, 2.6, 2.2, 2.8, Color("234b4e")); i.janela(5.05, 2.75, 0.9, 2.5); i.janela(6.05, 2.75, 0.9, 2.5)
	for k in 2: i.janela(0.8 + k * 1.9, 2.5, 1.4, 1.8)
	for k in 2: i.janela(8.0 + k * 1.9, 2.5, 1.4, 1.8)
	i.s.fecha()
	i.na_x(12, 9, 5.4)
	for k in 3: i.janela(1.0 + k * 2.7, 1.8, 1.7, 1.9, k != 1)
	i.s.fecha()
	for k in 5: i.poli([[4.0 + k * 0.8, 9.0, 2.75], [4.8 + k * 0.8, 9.0, 2.75], [4.8 + k * 0.8, 10.0, 2.3], [4.0 + k * 0.8, 10.0, 2.3]], Color("f4efe4") if k % 2 else Color("c0392f"))
	if i.geo:
		for x in [3.6, 8.5]: i.vaso(x, 9.7)
		for k in 2: i.arbusto(0.9 + k * 1.3, 9.6); i.arbusto(9.7 + k * 1.3, 9.6)


func roteiros(i: Iso, _op: Dictionary) -> void:
	var c := Color("efe3cc")
	i.caixa(0, 0, 0, 10, 8, 3.6, c)
	i.telhado(0, 0, 3.6, 10, 8, 2.6, Color("a14b33"))
	i.na_y(0, 8, 3.6)
	i.r2(4.2, 1.1, 1.5, 2.5, Color("6b4527")); i.janela(1.0, 1.1, 1.7, 1.3); i.janela(7.2, 1.1, 1.7, 1.3)
	i.s.fecha()
	i.na_x(10, 8, 3.6); i.janela(1.6, 1.0, 1.6, 1.4); i.janela(4.8, 1.0, 1.6, 1.4); i.s.fecha()
	i.caixa(6.8, 1.2, 4.6, 1.0, 1.0, 2.3, Color("9d5a40"))
	if i.geo:
		i.caixa(6.68, 1.08, 6.9, 1.24, 1.24, 0.2, Color("7c4530"))
		i.mat = "madeira"
		i.caixa(3.7, 8, 0, 2.5, 1.5, 0.22, Color("8b6a48"))
		for x in [3.8, 5.95]: i.caixa(x, 9.25, 0.22, 0.14, 0.14, 2.3, Color("f1e7d2"))
		i.mat = "telha"
		i.poli([[3.4, 9.8, 2.45], [6.5, 9.8, 2.45], [6.5, 8, 3.15], [3.4, 8, 3.15]], Color("a14b33"))
		i.mat = ""
		for k in 3: i.arbusto(0.8 + k * 1.15, 8.7, 0.9, Color("6b8f45")); i.arbusto(7.1 + k * 1.1, 8.7, 0.9)
	i.caixa(0.6, 9.4, 0, 0.14, 0.14, 1.9, Color("6b4527")); i.caixa(4.2, 9.4, 0, 0.14, 0.14, 1.9, Color("6b4527")); i.caixa(0.5, 9.45, 1.0, 3.9, 0.1, 1.1, Color("6b4527"))
	i.na_y(0.5, 9.55, 2.1); i.texto("ROTEIROS", F, 0.85, 1.95, 0.88, Color("ffe9b8"), 0.5, true); i.s.fecha()


## Teatrinho de audições: marquise com lâmpadas, cortina na entrada e a estrela no alto.
func talentos(i: Iso, _op: Dictionary) -> void:
	var c := Color("d9a3ae")
	var vinho := Color("7c1f38")
	i.caixa(0, 0, 0, 12, 8, 5.2, c); i.caixa(-0.25, -0.25, 5.2, 12.5, 8.5, 0.5, vinho)
	if i.geo: i.terraco(-0.25, -0.25, 5.7, 12.5, 8.5, vinho, func(): i.ar(1.0, 1.2, 5.7); i.duto(3.0, 1.6, 5.7, 4.5, 0.6); i.respiro(9.8, 2.0, 5.7); i.ar(9.3, 4.0, 5.7, 0.8), 0.35)
	i.caixa(2.6, 6.6, 5.7, 6.8, 1.0, 1.9, c.lightened(0.1)); i.caixa(2.4, 6.5, 7.6, 7.2, 1.2, 0.35, vinho)
	i.na_y(2.6, 7.6, 7.6)
	i.s.pinta(Bandeira.estrela(Vector2(3.4, 0.98), 0.78), Color("ffd766"))
	i.s.fecha()
	i.na_y(0, 8, 5.2)
	i.r2(3.6, 1.7, 4.8, 3.5, Color("2a1018"))
	for k in 8: i.r2(3.6 + k * 0.6, 1.7, 0.34, 3.5 - absf(k - 3.5) * 0.12, Color("a02742") if k % 2 else Color("8b1e37"))
	i.r2(5.5, 2.5, 1.0, 2.7, Color("ffdf9c", 0.85))
	for k in 2: i.r2(0.8 + k * 9.0, 1.5, 1.5, 2.3, Color("f3e6cf")); i.r2(0.95 + k * 9.0, 1.65, 1.2, 1.65, [Color("3f6f86"), Color("c98a35")][k])
	i.s.fecha()
	i.caixa(2.4, 8.0, 3.4, 7.2, 1.7, 1.05, vinho)
	i.na_y(2.4, 9.7, 4.45)
	i.placa("TALENTOS", F, 0.92, 3.6, 0.1, Color("fff1cf"), Color("7c1f38"))
	for k in 13: i.luz2(0.25 + k * 0.555, 0.9, 0.16, 0.16, Color("ffe08a"), 0.08)
	i.s.fecha()
	i.na_x(12, 8, 5.2)
	for k in 3: i.janela(0.9 + k * 2.4, 1.5, 1.4, 1.9, k != 1)
	i.s.fecha()


## Clube Refletor: tijolo escuro, toldo, tapete e o néon que acende à noite.
func clube(i: Iso, _op: Dictionary) -> void:
	var c := Color("4a3550")
	var rosa := Color("ff5c93")
	i.caixa(0, 0, 0, 13, 8, 5.4, c); i.caixa(-0.2, -0.2, 5.4, 13.4, 8.4, 0.45, Color("2c1f33"))
	if i.geo: i.terraco(-0.2, -0.2, 5.85, 13.4, 8.4, Color("3a2a42"), func(): i.duto(1.5, 1.0, 5.85, 5.0, 0.6); i.ar(6.8, 0.9, 5.85); i.respiro(3.0, 3.6, 5.85), 0.4)
	i.caixa(1.2, 6.9, 5.85, 7.4, 0.5, 2.1, Color("22182a"))
	i.na_y(1.2, 7.4, 7.95)
	i.texto("REFLETOR", F, 1.5, 3.7, 1.55, rosa, 0.5, true, 0.03)
	i.s.fecha()
	i.na_y(0, 8, 5.4)
	for k in 6: i.r2(0.0, 0.7 + k * 0.8, 13.0, 0.07, Color(1, 1, 1, 0.05))
	i.r2(5.1, 1.5, 2.8, 3.9, Color("1b1220"), 0.2)
	i.luz2(5.35, 1.8, 1.1, 3.6, Color("ffcf8a", 0.9)); i.luz2(6.55, 1.8, 1.1, 3.6, Color("ffcf8a", 0.9))
	for k in 2:
		i.r2(1.0 + k * 8.6, 1.4, 2.4, 2.9, Color("1b1220"), 0.15)
		i.luz2(1.15 + k * 8.6, 1.55, 2.1, 2.6, [Color("ff7fae", 0.75), Color("8f7bff", 0.75)][k], 0.12)
	i.s.fecha()
	i.caixa(4.5, 8.0, 3.7, 4.0, 2.4, 0.25, Color("c2305f")); i.caixa(4.5, 10.3, 3.3, 4.0, 0.12, 0.45, Color("e8507f"))
	for x in [4.65, 8.3]: i.cilindro(x, 10.2, 0, 0.07, 3.4, Color("d9b65a"))
	i.topo(5.2, 8.0, 7.8, 12.4, 0.03, Color("8e1d3c"))
	i.na_x(13, 8, 5.4)
	for k in 3: i.r2(0.8 + k * 2.4, 1.3, 1.6, 2.6, Color("1b1220"), 0.1); i.luz2(0.95 + k * 2.4, 1.45, 1.3, 2.3, Color("ffb36b", 0.55), 0.1)
	i.s.fecha()
	i.cilindro(11.2, 2.2, 5.85, 0.5, 1.1, Color("6b5a73")); i.caixa(9.6, 1.2, 5.85, 1.0, 1.0, 0.8, Color("6b5a73"))
	if i.noite and not i.calcula:
		i.s.forma(Svg.oval(i.p(6.5, 10.5), 7 * i.e, 3.4 * i.e), i.s.radial(i.p(6.5, 10.5), 7 * i.e, [[0.0, Color(1, 0.4, 0.62, 0.42)], [1.0, Color(1, 0.4, 0.6, 0.0)]]))


func pos(i: Iso, _op: Dictionary) -> void:
	var c := Color("5a6b7d")
	i.caixa(0, 0, 0, 12, 10, 7.6, c)
	i.na_y(0, 10, 7.6)
	for a in 2: i.r2(0.5, 1.9 + a * 2.2, 11, 1.3, Color("20303f")); 
	for a in 2:
		for k in 8: i.luz2(0.7 + k * 1.37, 2.0 + a * 2.2, 1.1, 1.1, Color(0.45, 0.8, 1.0, 0.85) if (k + a) % 3 else Color(1, 0.8, 0.5, 0.8))
		for k in 7: i.r2(1.85 + k * 1.37, 1.9 + a * 2.2, 0.1, 1.3, c.lightened(0.2))
	i.placa("MONTAGEM", F, 1.35, 6, 1.5, Color("20303f"), Color("8fd3ff"))
	i.r2(5.0, 5.6, 2.0, 2.0, Color("152029"))
	i.s.fecha()
	i.na_x(12, 10, 7.6)
	for a in 2: i.r2(0.5, 1.9 + a * 2.2, 9, 1.3, Color("1a2733"))
	i.s.fecha()
	i.cilindro(9, 3, 7.6, 0.14, 2.6, Color("c5ccd1"))
	if not i.noite:
		i.s.pinta(Svg.oval(i.p(9, 3, 10.6), 1.25 * i.e, 0.95 * i.e), Color("e7ebee")); i.s.pinta(Svg.oval(i.p(9, 3, 10.6) + Vector2(0.14, -0.06) * i.e, 1.0 * i.e, 0.74 * i.e), Color("b9c2c8"))
	if i.geo:
		i.terraco(0, 0, 7.6, 12, 10, c, func(): i.ar(1.6, 1.6, 7.6, 1.2); i.ar(4.0, 1.6, 7.6, 1.2); i.duto(1.8, 4.2, 7.6, 4.6, 0.7); i.claraboia(2.0, 6.4, 7.6, 3.4, 1.8); i.placa_solar(7.4, 5.6, 7.6, 3), 0.45)
		i.cilindro(9, 3, 7.6, 0.14, 2.6, Color("c5ccd1"))
		i.s.pinta(Svg.oval(i.p(9, 3, 10.6), 1.25 * i.e, 0.95 * i.e), Color("dfe4e7")); i.s.pinta(Svg.oval(i.p(9, 3, 10.6) + Vector2(0.14, -0.06) * i.e, 1.0 * i.e, 0.74 * i.e), Color("a9b3b9"))
		i.s.traco(Svg.reta([i.p(9, 3, 10.6), i.p(9, 3, 10.6) + Vector2(0.55, -0.3) * i.e], false), Color("6a747a"), 0.09 * i.e)
	else: i.caixa(2, 2, 7.6, 2.4, 1.6, 1.0, Color("8b969e"))


func cinema(i: Iso, op: Dictionary) -> void:
	var c := Color("e6cfa0")
	i.caixa(0, 0, 0, 14, 12, 8.4, c); i.caixa(-0.2, -0.2, 8.4, 14.4, 12.4, 0.5, Color("7a1f33"))
	if i.geo: i.terraco(-0.2, -0.2, 8.9, 14.4, 12.4, Color("7a1f33"), func(): i.ar(1.4, 1.6, 8.9, 1.3); i.duto(3.8, 2.0, 8.9, 5.0, 0.8); i.respiro(10.6, 2.0, 8.9, 1.1); i.respiro(11.4, 2.0, 8.9, 0.8); i.caixa(9.4, 4.6, 8.9, 3.0, 2.6, 2.0, Color("cbb588")), 0.45)
	i.caixa(5.6, 11.4, 0, 2.8, 1.3, 11.8, Color("7a1f33"))
	i.na_y(5.6, 12.7, 11.8)
	var l := "CINE"
	for k in l.length(): i.texto(l[k], F, 1.7, 1.4, 1.75 + k * 1.6, Color("ffd45e"), 0.5, true)
	i.s.fecha()
	i.na_y(0, 12, 8.4)
	for k in 2: i.r2(1.0 + k * 2.1, 4.9, 1.6, 2.4, Color("3a2a22")); 
	for k in 2: i.r2(1.1 + k * 2.1, 5.0, 1.4, 2.2, Color(["2f6f8c", "b0503a"][k]))
	for k in 2: i.r2(9.3 + k * 2.1, 4.9, 1.6, 2.4, Color("3a2a22"))
	for k in 2: i.r2(9.4 + k * 2.1, 5.0, 1.4, 2.2, Color(["6b8f4e", "3a3f78"][k]))
	i.s.fecha()
	i.caixa(1.6, 12, 3.4, 10.8, 2.0, 1.1, Color("f4efe4"))
	i.na_y(1.6, 14, 4.5)
	i.texto(String(op.get("letreiro", "EM CARTAZ")).to_upper().left(26), F, 0.86, 5.4, 0.87, Color("20140f"), 0.5)
	for k in 14:
		if i.noite: i.s.pinta(Svg.oval(Vector2(0.4 + k * 0.77, 0.0) * i.e, 0.13 * i.e, 0.13 * i.e), Color(1, 0.88, 0.5))
	i.s.fecha()
	i.na_x(14, 12, 8.4)
	for k in 3: i.r2(1.2 + k * 3.6, 1.6, 2.2, 5.0, c.darkened(0.12))
	i.s.fecha()
	if i.noite and not i.calcula:
		i.s.forma(Svg.oval(i.p(7, 14.5), 8 * i.e, 4 * i.e), i.s.radial(i.p(7, 14.5), 8 * i.e, [[0.0, Color(1, 0.85, 0.5, 0.5)], [1.0, Color(1, 0.8, 0.4, 0.0)]]))


## O palácio da noite de estreia, no gosto da época: colunas e leque até os anos 1950, moderno depois, vidro e painéis de luz hoje.
func palacio(i: Iso, op: Dictionary) -> void:
	var ano: int = op.get("ano", 2027)
	var jeito := 0 if ano < 1962 else (1 if ano < 1996 else 2)
	var c: Color = [Color("e2c792"), Color("c9b7a4"), Color("59647a")][jeito]
	var forte: Color = [Color("8a1f2f"), Color("c8552f"), Color("222a3a")][jeito]
	var luz: Color = [Color("ffd98a"), Color("ffb36b"), Color("9fd8ff")][jeito]
	i.caixa(0, 0, 0, 24, 9, 10.5, c)
	i.caixa(-0.25, -0.25, 10.5, 24.5, 9.5, 0.55, forte)
	if jeito == 0:
		for k in 3: i.caixa(6.0 + k * 1.6, 7.2, 11.05 + k * 1.15, 12.0 - k * 3.2, 1.8 - k * 0.2, 1.15, c.lightened(0.05 + k * 0.04))
	elif jeito == 1: i.caixa(3.0, 6.6, 11.05, 18.0, 1.6, 2.6, forte)
	else: i.caixa(0.8, 1.0, 11.05, 22.4, 7.2, 1.5, c.darkened(0.25))
	i.na_y(0, 9, 10.5)
	if jeito == 2:
		for a in 12:
			for b in 3:
				i.r2(0.5 + a * 1.95, 0.6 + b * 2.0, 1.75, 1.8, Color("7fa3bd").darkened(0.12 * ((a * 7 + b * 3) % 4)))
				# A marquise fica na frente destas janelas: a luz delas não pode vazar por cima.
				if i.noite and (b < 2 or a < 1 or a > 8): i.luz2(0.5 + a * 1.95, 0.6 + b * 2.0, 1.75, 1.8 if b == 0 or a < 1 or a > 8 else 1.25, Color(luz, 0.25 + 0.16 * ((a * 5 + b) % 4)))
	else:
		for k in 8:
			var x := 0.8 + k * 3.0
			if k in [3, 4]: continue
			i.r2(x, 0.8, 1.5, 5.2, c.darkened(0.16), 0.7 if jeito == 0 else 0.0)
			i.r2(x + 0.18, 1.0, 1.14, 4.8, Color("5a7488") if not i.noite else Color("6b5a3a"), 0.55 if jeito == 0 else 0.0)
			if i.noite: i.luz2(x + 0.18, 1.0, 1.14, 4.8 if k in [0, 6, 7] else 2.8, Color(luz, 0.75), 0.55 if jeito == 0 else 0.0)
			if jeito == 0: i.r2(x + 1.95, 0.2, 0.6, 10.1, c.lightened(0.1))
	# cartazes nas vitrines
	for k in 4:
		var x: float = [0.9, 3.9, 18.3, 21.3][k]
		i.r2(x, 6.7, 1.9, 2.9, Color("2a2220")); i.r2(x + 0.15, 6.85, 1.6, 2.6, [Color("b0503a"), Color("2f6f8c"), Color("c99a3e"), Color("5c3f78")][k])
		if i.noite: i.luz2(x + 0.15, 6.85 if k != 1 else 7.95, 1.6, 2.6 if k != 1 else 1.5, Color(1, 0.95, 0.8, 0.4))
	# portas
	i.r2(8.4, 6.2, 7.2, 4.3, Color("2b1a14"))
	for k in 4:
		i.r2(8.6 + k * 1.75, 6.5, 1.55, 4.0, Color("d9a860") if jeito < 2 else Color("8fb8cf"))
		if i.noite: i.luz2(8.6 + k * 1.75, 7.95, 1.55, 2.55, Color(1, 0.82, 0.5, 0.75))
	i.s.fecha()
	# marquise com o título do filme
	i.caixa(6.0, 9, 4.7, 12.0, 2.6, 1.9, Color("f6f0e2"))
	i.na_y(6.0, 11.6, 6.6)
	i.r2(0, 0, 12.0, 0.22, forte); i.r2(0, 1.68, 12.0, 0.22, forte)
	var nome := String(op.get("letreiro", "ESTREIA HOJE")).to_upper()
	var tam := minf(1.3, 1.3 * 11.0 / maxf(Letras.largura(nome, F, 1.3, 0.02), 0.1))
	i.texto(nome, F, tam, 6.0, 0.95 + tam * 0.36, Color("20140f"), 0.5, false, 0.02)
	if i.noite:
		i.luz2(0.05, 0.24, 11.9, 1.42, Color(1, 0.94, 0.76, 0.36 if not i.calcula else 0.48))
		for k in 20: for y in [0.1, 1.8]: i.s.pinta(Svg.oval(Vector2(0.35 + k * 0.595, y) * i.e, 0.12 * i.e, 0.12 * i.e), Color(1, 0.9, 0.55))
	i.s.fecha()
	# letreiro alto
	i.na_y(4.0, 9.3, 14.6)
	var placa := String(op.get("casa", "PALÁCIO")).to_upper()
	i.texto(placa, F, 2.1, 8.0, 2.6, luz if i.noite else forte.lightened(0.15), 0.5, true, 0.18)
	i.s.fecha()
	i.na_x(24, 9, 10.5)
	for k in 3: i.r2(1.2 + k * 2.7, 1.6, 1.5, 6.6, c.darkened(0.14))
	i.s.fecha()


func atelie(i: Iso, _op: Dictionary) -> void:
	var c := Color("d98a5b")
	i.caixa(0, 0, 0, 12, 9, 5.0, c)
	for k in 3:
		var x := k * 4.0
		i.poli([[x, 9, 5.0], [x + 4, 9, 5.0], [x + 4, 9, 7.4]], c.darkened(0.06))
		i.poli([[x, 0, 5.0], [x, 9, 5.0], [x + 4, 9, 7.4], [x + 4, 0, 7.4]], Color("a9cbd6") if not i.noite else Color("ffe2a0"))
		i.poli([[x + 4, 0, 5.0], [x + 4, 9, 5.0], [x + 4, 9, 7.4], [x + 4, 0, 7.4]], c.darkened(0.35))
	i.na_y(0, 9, 5.0)
	i.placa("ATELIÊ", F, 1.4, 6, 1.7, Color("fff4dc"), Color("b0503a"), false)
	i.r2(4.8, 2.3, 2.4, 2.7, Color("3a2a22")); i.janela(5.0, 2.45, 2.0, 2.4)
	for k in 2:
		i.r2(0.7 + k * 1.95, 2.2, 1.5, 2.2, Color("fdf8ec")); i.r2(0.82 + k * 1.95, 2.32, 1.26, 1.96, Color(["2f6f8c", "7a1f33"][k]))
		i.r2(8.0 + k * 1.95, 2.2, 1.5, 2.2, Color("fdf8ec")); i.r2(8.12 + k * 1.95, 2.32, 1.26, 1.96, Color(["e3bd55", "4f7f6a"][k]))
	i.s.fecha()
	i.na_x(12, 9, 5.0); i.janela(1.2, 1.4, 6.6, 2.2); i.s.fecha()


func museu(i: Iso, _op: Dictionary) -> void:
	var c := Color("f1ebdc")
	for k in 3: i.caixa(-0.9 + k * 0.3, -0.3, k * 0.25, 15.8 - k * 0.6, 12.6 - k * 0.45, 0.25, c.darkened(0.06))
	i.caixa(0, 0, 0.75, 14, 9.0, 5.6, c.darkened(0.05))
	i.na_y(0, 9, 6.35); i.r2(5.7, 2.4, 2.6, 3.2, Color("6b4527")); i.luz2(5.9, 2.6, 2.2, 3.0, Color(1, 0.84, 0.5)); i.s.fecha()
	i.na_x(14, 9, 6.35)
	for k in 3: i.janela(1.0 + k * 2.7, 1.4, 1.5, 2.8)
	i.s.fecha()
	for k in 6: i.cilindro(0.8 + k * 2.48, 10.6, 0.75, 0.42, 5.3, c)
	i.caixa(-0.3, 0, 6.05, 14.6, 11.4, 0.7, c)
	var y := 11.4
	i.poli([[-0.3, y, 6.75], [14.3, y, 6.75], [7, y, 9.6]], c)
	i.poli([[14.3, 0, 6.75], [14.3, y, 6.75], [7, y, 9.6], [7, 0, 9.6]], Color("9c5f46").darkened(0.3))
	i.na_y(-0.3, 11.4, 6.75); i.texto("PRÊMIOS", F, 0.68, 7.3, 0.62, Color("7a1f33"), 0.5, true, 0.04); i.s.fecha()
	i.na_y(0, y, 9.6); i.texto("★", "LibreFranklin", 1.6, 7.0, 2.3, Color("d9a72c"), 0.5, true); i.s.fecha()


func banca(i: Iso, _op: Dictionary) -> void:
	var c := Color("2f7a55")
	i.caixa(0, 0, 0, 3.6, 2.6, 2.5, c); i.caixa(-0.3, -0.3, 2.5, 4.2, 3.4, 0.3, Color("245f42"))
	i.na_y(0, 2.6, 2.5)
	for k in 9: i.r2(0.2 + (k % 5) * 0.66, 0.35 + (k / 5) * 0.95, 0.55, 0.78, Color(["f4efe4", "e3bd55", "c0392f", "8fb4c9", "f4efe4", "d98a5b", "6b4a9e", "f4efe4", "c0392f"][k]))
	i.s.fecha()
	i.na_y(-0.3, 3.1, 3.2); i.texto("JORNAIS", F, 0.6, 2.1, 0.12, Color("f5c542"), 0.5, true); i.s.fecha()


func caixa_dagua(i: Iso, op: Dictionary) -> void:
	i.sombra(1.5, 1.5, 3, 3, 9.0, 0.2)
	var aco := Color("8d979e")
	if not i.noite:
		for a in [[0.8, 0.8], [5.2, 0.8], [0.8, 5.2], [5.2, 5.2]]:
			i.s.traco(Svg.reta([i.p(a[0], a[1]), i.p(3 + (a[0] - 3) * 0.72, 3 + (a[1] - 3) * 0.72, 11.6)], false), aco.darkened(0.25), 0.26 * i.e)
		for z in [3.5, 7.5]:
			var k: float = 1.0 - 0.28 * z / 11.6
			i.s.traco(Svg.reta([i.p(3 - 2.2 * k, 3 + 2.2 * k, z), i.p(3 + 2.2 * k, 3 + 2.2 * k, z), i.p(3 + 2.2 * k, 3 - 2.2 * k, z)], false), aco.darkened(0.2), 0.12 * i.e)
			i.s.traco(Svg.reta([i.p(3 - 2.2 * k, 3 + 2.2 * k, z), i.p(3 + 2.0 * k, 3 + 2.0 * k, z + 3.8)], false), aco.darkened(0.1), 0.07 * i.e)
			i.s.traco(Svg.reta([i.p(3 + 2.2 * k, 3 - 2.2 * k, z), i.p(3 + 2.0 * k, 3 + 2.0 * k, z + 3.8)], false), aco.darkened(0.3), 0.07 * i.e)
	i.cilindro(3, 3, 0, 0.35, 11.6, aco); i.cilindro(3, 3, 11.4, 3.1, 0.3, aco); i.cilindro(3, 3, 11.7, 2.8, 4.2, Color("f2ede1")); var marca: Dictionary = op.get("marca", {})
	var tintas: Array = Marca.de_fachada(marca) if marca else [Color("7a1f33"), Color("f5c542"), Color("c08a3a")]
	i.cone(3, 3, 15.9, 3.0, 2.0, tintas[0])
	if marca:
		var apoio: Color = tintas[2] if tintas[2].get_luminance() < 0.6 else tintas[2].darkened(0.35)
		if not i.noite: Marca.pintada(i.s, marca, i.p(3, 3, 13.8) + Vector2(0, 1.66 * i.e), 1.62 * i.e, tintas[0], apoio, Color("f2ede1"))
	else:
		var d := Letras.caminho(String(op.get("sigla", "C")).to_upper(), F, 2.7 * i.e, i.p(3, 3, 13.1) + Vector2(0, 1.2 * i.e), 0.5)
		if not i.noite: i.s.pinta(d, tintas[0])
	if i.noite: i.s.pinta(Svg.oval(i.p(3, 3, 18.2), 0.18 * i.e, 0.18 * i.e), Color(1, 0.25, 0.2))


func tv(i: Iso, _op: Dictionary) -> void:
	var c := Color("e4e0ea")
	i.caixa(0, 0, 0, 12, 10, 7.0, c); i.caixa(0, 0, 7.0, 5, 10, 2.8, Color("6b4a9e"))
	if i.geo:
		i.terraco(5, 0, 7.0, 7, 10, c, func(): i.ar(5.7, 1.2, 7.0); i.claraboia(6.0, 6.6, 7.0, 2.6, 1.6); i.ar(9.8, 7.2, 7.0, 0.9), 0.4)
		i.terraco(0, 0, 9.8, 5, 10, Color("6b4a9e"), func(): i.ar(1.0, 1.4, 9.8); i.placa_solar(0.8, 5.4, 9.8, 3), 0.35)
	i.na_y(0, 10, 7.0)
	i.r2(0.6, 1.0, 5.4, 3.6, Color("20222c"), 0.3); i.s.forma(Svg.ret(0.85 * i.e, 1.25 * i.e, 4.9 * i.e, 3.1 * i.e, 0.3 * i.e), i.s.linear(Vector2(0, 1) * i.e, Vector2(6, 4) * i.e, [[0.0, Color("63c1d6")], [0.5, Color("6b4a9e")], [1.0, Color("e0667a")]]), 1.0 if not i.noite else 0.9)
	i.r2(8.0, 4.0, 2.6, 3.0, Color("38285c")); i.janela(8.2, 4.2, 1.0, 2.6); i.janela(9.4, 4.2, 1.0, 2.6)
	i.placa("SÉRIES", F, 1.5, 9.1, 2.6, Color("6b4a9e"), Color("fff4d8"))
	i.s.fecha()
	i.na_x(12, 10, 7.0)
	for a in 2:
		for k in 4: i.janela(0.8 + k * 2.3, 1.2 + a * 2.8, 1.4, 1.6, (a + k) % 2 == 0)
	i.s.fecha()
	if not i.noite:
		var b := i.p(8.5, 4, 7.0)
		for q in [[-0.7, 0.0], [0.7, 0.0]]: i.s.traco(Svg.reta([b + Vector2(q[0], q[1]) * i.e, b + Vector2(0, -5.2) * i.e], false), Color("a83a32"), 0.16 * i.e)
		for k in 5: i.s.traco(Svg.reta([b + Vector2(-0.6 + k * 0.12, -0.9 * k - 0.4) * i.e, b + Vector2(0.6 - k * 0.12, -0.9 * k - 0.4) * i.e], false), Color("a83a32"), 0.1 * i.e)
	if i.noite: i.s.pinta(Svg.oval(i.p(8.5, 4, 12.3), 0.2 * i.e, 0.2 * i.e), Color(1, 0.3, 0.25))


func dados(i: Iso, _op: Dictionary) -> void:
	var c := Color("eceef0")
	i.caixa(0, 0, 0, 11, 9, 7.2, c)
	i.na_y(0, 9, 7.2)
	i.placa("ESTATÍSTICAS", F, 0.95, 5.5, 1.35, Color("1f5f8b"), Color("ffffff"))
	for k in 7:
		var h := [1.2, 2.0, 1.6, 2.7, 2.3, 3.3, 3.8][k] as float
		i.r2(1.0 + k * 1.32, 6.0 - h, 0.9, h, Color("1f5f8b").lightened(0.07 * k)); i.luz2(1.0 + k * 1.32, 6.0 - h, 0.9, h, Color(0.4, 0.75, 1.0, 0.9))
	i.s.fecha()
	i.na_x(11, 9, 7.2)
	for a in 3: i.r2(0.6, 0.9 + a * 2.0, 7.8, 1.1, Color("6f93a8"))
	i.s.fecha()
	if i.geo: i.terraco(0, 0, 7.2, 11, 9, c, func(): i.ar(1.4, 1.4, 7.2, 1.2); i.ar(4.0, 1.4, 7.2, 1.2); i.respiro(9.4, 1.6, 7.2); i.placa_solar(1.4, 4.4, 7.2, 4); i.placa_solar(1.4, 6.3, 7.2, 4), 0.4)
	else: i.caixa(2, 2, 7.2, 3, 2, 0.8, Color("aab3b9")); i.caixa(6.4, 2, 7.2, 3, 2, 0.8, Color("aab3b9"))


func aeroporto(i: Iso, _op: Dictionary) -> void:
	i.caixa(0, 0, 0, 14, 10, 3.8, Color("e8edf0"))
	i.arco(0, 0, 3.8, 14, 10, 2.4, Color("b9c7cf"), Color("e8edf0"))
	i.na_y(0, 10, 3.8)
	i.r2(0.5, 0.5, 13, 2.2, Color("5f8296")); 
	for k in 9: i.r2(0.5 + k * 1.44, 0.5, 0.09, 2.2, Color("e8edf0"))
	i.luz2(0.5, 0.5, 13, 2.2, Color(1, 0.87, 0.6, 0.85))
	i.placa("VIAGENS", F, 1.0, 7.0, 0.2, Color("1f5f8b"), Color("ffffff"))
	i.s.fecha()
	i.caixa(14.0, 1.0, 0, 2.0, 2.0, 8.0, Color("dfe5e8")); i.caixa(13.6, 0.6, 8.0, 2.8, 2.8, 1.6, Color("5f8296"), Color("dfe5e8"))


## Rua cenográfica do quintal: fachadas escoradas, conforme o gênero em filmagem.
func cenario(i: Iso, op: Dictionary) -> void:
	var tipo: String = op.get("tipo", "cidade")
	i.topo(-0.5, -0.5, 18.5, 12.5, 0.05, Color({"faroeste": "d3b27c", "castelo": "8fa06e", "cidade": "9b9ea2", "espaco": "a9a4b5", "praia": "ecd9a4", "terror": "66705a"}.get(tipo, "9b9ea2")))
	match tipo:
		"faroeste":
			for k in 3:
				var c := Color(["9d6b43", "7d4f35", "b08a5b"][k])
				i.caixa(k * 6.0, 1.5, 0, 5.4, 1.6, [6.0, 7.2, 5.4][k], c)
				i.na_y(k * 6.0, 3.1, [6.0, 7.2, 5.4][k])
				i.texto(["SALOON", "HOTEL", "BANCO"][k], "LeagueGothic", 1.0, 2.7, 1.3, Color("f4e3b0"), 0.5)
				i.janela(0.6, 2.0, 1.1, 1.2); i.janela(3.7, 2.0, 1.1, 1.2); i.r2(2.0, [3.6, 4.8, 3.0][k], 1.4, 2.4, c.darkened(0.45))
				i.s.fecha()
				i.caixa(k * 6.0, 3.1, 2.7, 5.4, 1.5, 0.15, c.darkened(0.2))
		"castelo":
			var c := Color("a3a49f")
			i.caixa(3, 1, 0, 12, 2, 5.6, c)
			for k in 8: i.caixa(3 + k * 1.55, 2.2, 5.6, 0.8, 0.8, 0.8, c)
			i.cilindro(2.6, 2.4, 0, 1.9, 8.0, c); i.cone(2.6, 2.4, 8.0, 2.3, 3.0, Color("3f5b86")); i.cilindro(15.6, 2.4, 0, 1.9, 8.0, c); i.cone(15.6, 2.4, 8.0, 2.3, 3.0, Color("3f5b86"))
			i.na_y(3, 3, 5.6); i.s.pinta(Svg.curva(PackedVector2Array([Vector2(4.6, 5.6) * i.e, Vector2(4.6, 3.2) * i.e, Vector2(6, 1.9) * i.e, Vector2(7.4, 3.2) * i.e, Vector2(7.4, 5.6) * i.e]), true, 0.12), Color("3a2a22")); i.s.fecha()
		"espaco":
			i.cilindro(9, 5, 0, 4.4, 0.8, Color("70768a")); i.bola(9, 5, 2.4, 3.2, Color("cfd6df")); i.cilindro(9, 5, 2.0, 4.8, 0.45, Color("9aa3b5"))
			for k in 6: i.s.pinta(Svg.oval(i.p(9 + cos(k * 1.05) * 4.4, 5 + sin(k * 1.05) * 4.4, 2.2), 0.24 * i.e, 0.2 * i.e), Color("7fe0ff"))
			i.cilindro(2, 9, 0, 0.5, 5.0, Color("cfd6df")); i.cone(2, 9, 5.0, 0.6, 1.4, Color("d2562e"))
		"praia":
			i.s.forma(Svg.reta([i.p(-0.5, -0.5), i.p(18.5, -0.5), i.p(18.5, 4.5), i.p(-0.5, 5.5)]), Svg.hexa(Color("58b3c4")))
			i.palmeira(4, 7, 0.9); i.palmeira(14, 6.4, 1.1); i.caixa(8, 7, 0, 3.4, 2.4, 2.2, Color("c79a62")); i.telhado(8, 7, 2.2, 3.4, 2.4, 1.2, Color("c7a552"))
		"terror":
			var c := Color("4d4a55")
			i.caixa(5, 1, 0, 8, 5, 5.0, c); i.telhado(5, 1, 5.0, 8, 5, 3.4, Color("2d2a35")); i.caixa(5.6, 5.2, 0, 2.6, 2.2, 7.4, c); i.cone(6.9, 6.3, 7.4, 2.0, 3.2, Color("2d2a35"))
			i.na_y(8.4, 6.0, 5.0); i.janela(0.6, 0.8, 1.2, 1.5, true, Color("2d2a35")); i.janela(2.8, 0.8, 1.2, 1.5, true, Color("2d2a35")); i.r2(1.6, 2.9, 1.2, 2.1, Color("1d1a22")); i.s.fecha()
			i.arvore(2, 8, 0.9, Color("5a5148"))
		_:
			for k in 3:
				var c := Color(["b0604a", "8d8f99", "cbb58c"][k])
				i.caixa(k * 6.0, 1.0, 0, 5.8, 1.8, [7.4, 6.2, 8.2][k], c)
				i.na_y(k * 6.0, 2.8, [7.4, 6.2, 8.2][k])
				for a in 2:
					for w in 3: i.janela(0.6 + w * 1.75, 0.8 + a * 1.9, 1.05, 1.3, (a + w + k) % 2 == 0)
				i.r2(0.4, [7.4, 6.2, 8.2][k] - 2.6, 5.0, 2.6, c.darkened(0.4)); i.janela(0.7, [7.4, 6.2, 8.2][k] - 2.3, 2.6, 1.7); i.r2(3.8, [7.4, 6.2, 8.2][k] - 2.3, 1.2, 2.3, Color("3a2a22"))
				i.s.fecha()
	i.refletor(16.5, 10.5, 3.4, 200.0); i.refletor(3, 11, 3.0, -20.0)


func obra(i: Iso, _op: Dictionary) -> void:
	i.topo(0, 0, 14, 10, 0.03, Color("b59a72"))
	for k in 5: i.caixote(1.5 + k * 1.2, 7.5, 0.9)
	i.caixa(3, 2, 0, 8, 4, 0.5, Color("c9c2b4"))
	for k in 4: i.caixa(3.2 + k * 2.4, 2.2, 0.5, 0.35, 0.35, 3.2, Color("c9c2b4"))
	for k in 6: i.caixa(k * 2.4, 9.9, 0, 2.2, 0.08, 1.0, Color("e4902a") if k % 2 else Color("f4efe4"))
