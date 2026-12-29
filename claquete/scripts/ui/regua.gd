class_name Regua
extends Control
## Prova de altura: corpos na escala certa, lado a lado, com linhas a cada 10 cm. Quem não tem aparência na base vai a lápis.

const BAIXO := 24.0
var gente := []   # [{nome, altura, peso, tex, est, cor}]
var topo := 200.0


static func nova(m: Mundo, ids: Array, alt := 250.0) -> Regua:
	var r := Regua.new()
	r.custom_minimum_size = Vector2(120, alt)
	Ui.cresce(r)
	for k in ids.size():
		var p := m.pessoa(ids[k])
		if p.is_empty(): continue
		var ficha := Figurino.ficha(p, m.ano())
		var fisico:=Constituicao.medidas(p,m.ano())
		r.gente.append({"nome": p.nome, "altura": fisico.x, "peso": fisico.y, "est": p.altura_est, "cor": Color(0.96, 0.76, 0.2) if k == 0 else Color("7d8aa0"), "tex": corpo(ficha, p, m.ano(), m.roupa_de(p, m.ano()))})
		r.topo = maxf(r.topo, float(p.altura) + 14.0)
	return r


## Corpo inteiro com o rosto da pessoa, na escala da régua.
static func corpo(ficha: Dictionary, p: Dictionary, ano: int, traje := "", pose := "", grande := false) -> ImageTexture:
	var idade := Figurino.idade(p, ano)
	var roupa := traje if traje else Figurino.traje(p, ano)
	var posicao: String = pose if pose else ["parado", "relaxado", "cintura", "uma_mao"][absi(ficha.semente) % 4]
	return Fabrica.textura("corpo|%s|%d|%s|%s|%s" % [hash(ficha), idade, roupa, posicao, grande], func():
		var s := Svg.new()
		var c := Corpo.new(s, ficha, {"idade": idade, "roupa": roupa, "pose": posicao, "expr": "neutro"})
		c.desenha()
		var u: float = float(c.p.altura) / c.tot
		var vb := Rect2(-60.0 / u, -1.0 - (230.0 - float(c.p.altura)) / u, 120.0 / u, 230.0 / u)
		if ficha.has("esboco"): Grafite.risca(s, vb, false)
		return s.imagem(624, 1196, vb) if grande else s.imagem(312, 598, vb))


func _ready() -> void:
	for g in gente: g.tex.changed.connect(queue_redraw)


func _draw() -> void:
	var h := size.y - BAIXO
	var k := h / topo
	draw_style_box(Ui.caixa(Ui.PAINEL2, 4), Rect2(Vector2.ZERO, size))
	for cm in range(20, int(topo), 10):
		var y := h - cm * k
		var forte_ := cm % 50 == 0
		draw_line(Vector2(0, y), Vector2(size.x, y), Color(1, 1, 1, 0.14 if forte_ else 0.05), 1)
		if forte_: draw_string(Ui.texto, Vector2(5, y - 3), "%d,%02d" % [cm / 100, cm % 100], HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Ui.CINZA)
	var passo := (size.x - 34.0) / maxf(1.0, gente.size())
	for i in gente.size():
		var g: Dictionary = gente[i]
		var x := 34.0 + passo * (i + 0.5)
		var t := Vector2(120.0, 230.0) * k
		for sombra in 8:
			draw_set_transform(Vector2(x,h-1),0,Vector2(1,0.13))
			draw_circle(Vector2.ZERO,minf(t.x*0.22,passo*0.43)*(1.0-sombra*0.083),Color(0,0,0,0.11))
		draw_set_transform(Vector2.ZERO)
		draw_texture_rect(g.tex, Rect2(Vector2(x - t.x * 0.5, h - t.y), t), false, Color.WHITE)
		var y: float = h - g.altura * k
		draw_line(Vector2(x - 26, y), Vector2(x + 26, y), g.cor, 2)
		draw_string(Ui.forte, Vector2(x - passo * 0.5, y - 5), "%s%d,%02d m" % ["~" if g.est else "", int(g.altura) / 100, int(g.altura) % 100], HORIZONTAL_ALIGNMENT_CENTER, passo, 13, g.cor.darkened(0.45) if Ui.claro else g.cor.lightened(0.25))
		draw_string(Ui.texto, Vector2(x - passo * 0.5 + 2, size.y - 7), String(g.nome).split(" ")[0] if passo < 110 else g.nome, HORIZONTAL_ALIGNMENT_CENTER, passo - 4, 13, Ui.TINTA)
