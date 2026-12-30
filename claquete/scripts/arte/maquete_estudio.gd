class_name MaqueteEstudio
extends RefCounted
## As maquetes da mesa do contrato: o mesmo desenho dos prédios do lote, em miniatura, sobre uma base de madeira.

## base em metros [largura x, profundidade y, altura do prédio mais alto]
const PLANTA := {"sala": [16.0, 14.0, 11.0], "independente": [38.0, 28.0, 14.0], "medio": [58.0, 44.0, 21.0], "gigante": [80.0, 58.0, 25.0]}
const F := "LeagueGothic"


## Imagem da maquete com w pontos de largura. luz: só as janelas e os letreiros acesos, para somar por cima.
static func textura(porte: String, nome: String, w: int, luz := false) -> ImageTexture:
	return Fabrica.textura("maquete|%s|%s|%d|%s" % [porte, nome, w, luz], func(): return imagem(porte, nome, w, luz))


## Altura da imagem para a largura dada, e a altura em que fica o canto da frente da base.
static func medida(porte: String, w: float) -> Vector2:
	var t: Array = PLANTA[porte]
	var esc: float = w / ((t[0] + t[1]) * Iso.KX)
	return Vector2(((t[0] + t[1]) * Iso.KY + t[2] + 3.0 * _k(t)) * esc, ((t[0] + t[1]) * Iso.KY + t[2]) * esc)


static func _k(t: Array) -> float:
	return (t[0] + t[1]) / 60.0


static func imagem(porte: String, nome: String, w: int, luz := false) -> Image:
	var t: Array = PLANTA[porte]
	var esc: float = w / ((t[0] + t[1]) * Iso.KX)
	var s := Svg.new()
	var i := Iso.new(s, esc, luz)
	var k := _k(t)
	i.caixa(0, 0, -2.6 * k, t[0], t[1], 2.6 * k, Color("7a4d2a"), Color("a9855a"))
	i.topo(0.7 * k, 0.7 * k, t[0] - 0.7 * k, t[1] - 0.7 * k, 0.02, Color("a3ab8c") if porte != "sala" else Color("b9b2a4"))
	MaqueteEstudio.new().call("_" + porte, i, nome)
	var alto := medida(porte, w).x
	return s.imagem(w, int(alto), Rect2(-t[1] * Iso.KX * esc, -t[2] * esc, w, alto))


## Um prédio do lote deslocado para o canto (x, y) da base.
func _p(i: Iso, x: float, y: float, qual: String, op := {}) -> void:
	i.s.abre('transform="translate(%s)"' % Svg.pt(i.p(x, y)))
	Predios.desenha(i, qual, op)
	i.s.fecha()


func _rua(i: Iso, x0: float, y0: float, x1: float, y1: float, ao_longo_x := true) -> void:
	i.topo(x0, y0, x1, y1, 0.05, Color("6d6f78"))
	var n := int((x1 - x0 if ao_longo_x else y1 - y0) / 4.0)
	for k in n:
		if ao_longo_x: i.topo(x0 + 1.0 + k * 4.0, (y0 + y1) * 0.5 - 0.12, x0 + 2.8 + k * 4.0, (y0 + y1) * 0.5 + 0.12, 0.08, Color("e8dcae"))
		else: i.topo((x0 + x1) * 0.5 - 0.12, y0 + 1.0 + k * 4.0, (x0 + x1) * 0.5 + 0.12, y0 + 2.8 + k * 4.0, 0.08, Color("e8dcae"))


## Sala alugada: o segundo andar de um sobrado de esquina, em cima da padaria.
func _sala(i: Iso, nome: String) -> void:
	var c := Color("d08a62")
	i.s.abre('transform="translate(%s)"' % Svg.pt(i.p(2.0, 1.6)))
	i.sombra(0, 0, 10.6, 8.2, 6.4)
	i.caixa(0, 0, 0, 10.6, 8.2, 7.6, c)
	i.caixa(-0.3, -0.3, 7.6, 11.2, 8.8, 0.5, Color("7e3b28"))
	i.cilindro(8.2, 2.4, 8.1, 1.1, 1.5, Color("9fb0ba"))
	i.na_y(0, 8.2, 7.6)
	i.r2(0, 3.55, 10.6, 0.28, c.darkened(0.28))
	i.r2(0.7, 0.75, 5.5, 2.2, Color("3a2622")); i.luz2(0.85, 0.9, 5.2, 1.9, Color("ffd98a"))
	i.r2(2.5, 0.75, 0.16, 2.2, Color("3a2622")); i.r2(4.4, 0.75, 0.16, 2.2, Color("3a2622"))
	i.texto(nome.to_upper().left(14), F, 1.05, 3.45, 2.2, Color("4a1420"), 0.5)
	i.janela(7.4, 0.8, 1.9, 2.1, false)
	i.r2(0.6, 4.7, 6.3, 2.5, Color("3a2622")); i.luz2(0.8, 4.9, 5.9, 2.1, Color("f7d9a0"))
	for k in 4: i.r2(1.1 + k * 1.45, 6.2, 1.1, 0.7, Color("b8743a"))
	i.r2(7.7, 4.5, 1.7, 3.1, Color("4a2a1c")); i.r2(8.95, 6.0, 0.2, 0.3, Color("f0c050"))
	i.s.fecha()
	i.na_x(10.6, 8.2, 7.6)
	for k in 2: i.janela(1.1 + k * 3.6, 0.8, 1.7, 2.0, k == 0)
	for k in 2: i.janela(1.1 + k * 3.6, 4.6, 1.7, 2.0, k == 1)
	i.s.fecha()
	if not i.noite:   # toldo listrado da padaria
		for k in 8: i.poli([[0.5 + k * 0.82, 8.2, 3.5], [1.32 + k * 0.82, 8.2, 3.5], [1.32 + k * 0.82, 9.6, 2.7], [0.5 + k * 0.82, 9.6, 2.7]], Color("f6efe0") if k % 2 else Color("b03a35"))
	i.s.fecha()
	i.poste(13.7, 12.2, 5.2)
	i.arvore(13.4, 3.0, 0.8)
	i.carro(3.4, 11.7, Color("4a7a8c"))


func _independente(i: Iso, nome: String) -> void:
	_rua(i, 0.7, 19.6, 37.3, 24.0)
	_p(i, 2.4, 2.6, "som", {"n": 1})
	i.arvore(27.0, 2.6, 1.0); i.arvore(34.8, 2.2, 1.2)
	_p(i, 26.4, 7.2, "roteiros")
	i.arvore(3.0, 26.0, 0.8); i.arvore(35.6, 18.0, 0.8)
	i.carro(8.0, 21.4, Color("c04a3a")); i.carro(24.0, 22.2, Color("e2c26a"))
	i.caixote(26.2, 18.0, 1.0); i.caixote(27.6, 18.2, 0.8)
	_p(i, 11.0, 24.6, "portao", {"nome": nome})


func _medio(i: Iso, nome: String) -> void:
	_rua(i, 25.8, 0.8, 30.2, 36.0, false)
	_rua(i, 0.8, 36.0, 57.2, 40.4)
	_p(i, 2.2, 2.4, "som", {"n": 1})
	_p(i, 32.0, 2.4, "escritorio", {"nivel": 1})
	i.arvore(48.0, 4.0, 1.3); i.arvore(52.6, 7.4, 1.1); i.arvore(54.8, 2.6, 1.2)
	_p(i, 2.2, 20.0, "som", {"n": 2, "telhado": "3f5f7a"})
	_p(i, 33.4, 18.6, "pos")
	_p(i, 47.4, 19.4, "roteiros")
	i.carro(27.0, 12.0, Color("d8d2c4"), false); i.carro(12.0, 38.0, Color("c04a3a")); i.carro(44.0, 38.4, Color("4a7a8c"))
	i.arvore(35.0, 33.4, 1.0); i.arvore(42.0, 33.4, 1.0); i.arvore(50.0, 33.4, 1.0)
	_p(i, 20.6, 40.4, "portao", {"nome": nome})


func _gigante(i: Iso, nome: String) -> void:
	_rua(i, 25.6, 0.8, 30.0, 50.0, false)
	_rua(i, 0.8, 50.0, 79.2, 54.4)
	_p(i, 2.0, 1.8, "som", {"n": 1})
	_p(i, 32.4, 1.8, "escritorio", {"nivel": 2})
	_p(i, 48.6, 2.0, "cinema", {"letreiro": nome})
	_p(i, 69.0, 3.4, "caixa_dagua", {"sigla": nome.left(1)})
	_p(i, 2.0, 17.8, "som", {"n": 2, "telhado": "3f5f7a"})
	_p(i, 32.4, 17.4, "pos")
	_p(i, 47.4, 19.6, "atelie")
	_p(i, 63.4, 18.4, "museu")
	_p(i, 2.0, 33.8, "som", {"n": 3, "telhado": "7a6a3a"})
	_p(i, 32.4, 33.2, "elenco")
	_p(i, 47.6, 34.4, "talentos")
	i.arvore(64.0, 33.0, 1.3); i.arvore(69.0, 36.4, 1.1); i.arvore(74.6, 33.6, 1.4); i.arvore(66.4, 42.6, 1.2); i.arvore(73.6, 43.0, 1.2)
	i.carro(27.0, 10.0, Color("d8d2c4"), false); i.carro(27.4, 40.0, Color("c04a3a"), false); i.carro(10.0, 52.0, Color("4a7a8c")); i.carro(58.0, 52.4, Color("e2c26a")); i.carro(66.0, 51.6, Color("8a8fa0"))
	_p(i, 33.0, 54.0, "portao", {"nome": nome})
