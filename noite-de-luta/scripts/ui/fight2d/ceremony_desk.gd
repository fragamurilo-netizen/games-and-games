extends RefCounted
## Escala editorial da noite. O quadro técnico contém exclusivamente texto.
## Não gera rostos, vozes nem animações a partir de nomes de profissionais.
const HOSTS := ["Dario Valença", "Sandro Vidal", "Mário Duarte", "Tomás Peña", "César Ito"]
const REFS := ["Raul Pinheiro", "Jonas Valente", "Caio Vilar", "Adriano Matos", "Leandro Neri"]
const WOMEN_REFS := ["Cida Carvalho", "Elisa Brandão", "Rita Oliveira", "Fernanda Dias", "Cássia Murta"]
const CREW := ["Talita Guerra", "Cora Bittencourt", "Marta Galvão", "Eva Costa", "Rita Alves"]
const UFC_REFS := ["Herb Dean", "Marc Goddard", "Jason Herzog", "Dan Miragliotta"]
var host: String = HOSTS[0]
var referee: String = REFS[0]
var caller: String = HOSTS[0]
var presenter: String = CREW[0]
var shift := 0
var mood := 0


func configure(key: String, event_id: int, nation: String, ppv: bool, pair: Array, licensed: bool, woman: bool) -> void:
	# A equipe roda por evento. O árbitro é escalado por luta. Nenhuma
	# dessas escolhas participa da decisão do motor ou altera um save.
	var slot := posmod(hash([key, nation, event_id]), HOSTS.size())
	shift = posmod(hash([event_id, key, "placa"]), CREW.size())
	mood = posmod(hash([key, event_id]), 3)
	host = HOSTS[slot]
	caller = host
	var seed_id := hash([key, event_id, pair])
	referee = (WOMEN_REFS if woman else REFS)[posmod(seed_id, REFS.size())]
	if licensed:
		match key:
			"ufc":
				caller = "Bruce Buffer" if ppv else "Joe Martinez"
				referee = UFC_REFS[posmod(seed_id, UFC_REFS.size())]
			"zen", "one":
				caller = "Dom Lau"
				referee = "Olivier Coste" if nation in ["THA","SGP"] else "Herb Dean"
			"vfl", "pfl":
				caller = "Lilian Garcia"
				referee = "Marc Goddard" if nation in ["GBR","FRA","IRL"] else "Dan Miragliotta"


func next_round(n: int) -> void:
	presenter = CREW[posmod(shift + posmod(n - 2, 4), CREW.size())]


static func _word(ci: CanvasItem, content: String, area: Rect2, height: float, ink: Color) -> void:
	var face := UfcTv.heavy()
	var px := UfcTv.fit(face, content, maxi(7, roundi(height)), area.size.x)
	var x := area.get_center().x - UfcTv.tw(face, content, px) * 0.5
	UfcTv.mid_text(ci, face, x, area.position.y, area.size.y, content, px, ink)


## Dois créditos independentes do desenho dos personagens. Só aparecem
## depois da saída da ficha técnica, antes de começar o relógio.
func credits(ci: CanvasItem, w: float, h: float, u: float, p: float, accent: Color) -> void:
	if p <= 0.797 or p >= 0.999:
		return
	var k := smoothstep(0.797, 0.821, p) * (1.0 - smoothstep(0.973, 0.999, p))
	var box := Rect2(0, 0, minf(w * 0.95, 10.6 * u), 1.08 * u)
	box.position = Vector2((w - box.size.x) * 0.5, h - 1.21 * u)
	ci.draw_rect(box, Color(0.025, 0.036, 0.054, k * 0.95))
	var mark := accent.lightened(0.32) if accent.get_luminance() < 0.13 else accent
	var at := box.get_center()
	ci.draw_line(at - Vector2(0, 0.34 * u), at + Vector2(0, 0.34 * u), Color(mark, k), 0.045 * u)
	for i in 2:
		var rect := Rect2(box.position + Vector2(i * box.size.x * 0.5, 0), Vector2(box.size.x * 0.5, u * 0.46))
		_word(ci, I18n.t("ARBITRAGEM" if i == 0 else "LOCUÇÃO"), rect, u * 0.29, Color(0.74, 0.77, 0.82, k))
		rect.position.y += 0.36 * u
		rect.size.y = 0.65 * u
		_word(ci, (referee if i == 0 else caller).to_upper(), rect, u * 0.48, Color(1,1,1,k))


static func _plate(box: Rect2, cut: float) -> PackedVector2Array:
	var a := box.position
	var b := box.end
	return PackedVector2Array([a+Vector2(cut,0),Vector2(b.x-cut,a.y),Vector2(b.x,a.y+cut),
		b-Vector2(0,cut),b-Vector2(cut,0),Vector2(a.x+cut,b.y),Vector2(a.x,b.y-cut),a+Vector2(0,cut)])


## A placa é um objeto de cena. As duas mãos definem largura, inclinação e
## o ponto de apoio. Não é uma etiqueta presa à câmera.
static func sign_2d(ci: CanvasItem, a: Vector2, b: Vector2, u: float, accent: Color, n: int, total: int) -> void:
	var width := maxf(2.03 * u, absf(a.x - b.x) + 0.38 * u)
	var box := Rect2((a+b)*0.5 - Vector2(width*0.5, 1.28*u), Vector2(width,1.55*u))
	var edge := Color("#EAE8DF")
	ci.draw_colored_polygon(_plate(box, 0.24*u), edge)
	ci.draw_colored_polygon(_plate(box.grow(-0.043*u), 0.21*u), Color("#0E121B"))
	var tab := Rect2(box.position + Vector2(0.16*u, 0.067*u), Vector2(width - 0.32*u, 0.33*u))
	ci.draw_colored_polygon(_plate(tab,0.09*u), accent)
	_word(ci, I18n.t("ROUND"), tab, 0.29 * u, OrgLook.ink_on(accent))
	_word(ci, str(n), Rect2(box.position+Vector2(0,0.36*u),Vector2(width,1.02*u)), 1.19*u, edge)
	for i in total:
		var x := box.get_center().x + (i - 0.5*(total-1))*0.222*u
		ci.draw_rect(Rect2(x-0.085*u,box.end.y-0.155*u,0.17*u,0.065*u), edge if i < n else Color("#525B67"))


func corner(ci: CanvasItem, w: float, h: float, u: float, n: int, total: int, t: float, still: bool) -> void:
	if t < 0.4 or t > 4.74 or still:
		return
	var k := smoothstep(0.4,0.78,t)*(1.0-smoothstep(4.26,4.74,t))
	var side := 0.26*u if n % 2 == 0 else w-4.13*u
	var pad := Rect2(side, h-1.55*u, 3.87*u, 1.3*u)
	ci.draw_rect(pad, Color(0.024,0.031,0.04,0.90*k))
	_word(ci, "%s %d / %d" % [I18n.t("ROUND"), n,total], Rect2(pad.position, Vector2(pad.size.x,0.70*u)), 0.50*u, Color(1,1,1,k))
	_word(ci, presenter.to_upper(), Rect2(pad.position+Vector2(0,0.6*u),Vector2(pad.size.x,0.54*u)), 0.34*u, Color(0.81,0.84,0.89,k))
