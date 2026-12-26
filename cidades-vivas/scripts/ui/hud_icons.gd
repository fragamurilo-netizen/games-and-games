class_name HudIcons
extends RefCounted
## Ícones próprios da interface, desenhados em vetor (sem imagem de fora): vida, colete, fôlego,
## armas por categoria, avisos, lugares de volta ao jogo, clima e telas. Todos cabem num quadrado
## de lado "s" centrado em "c" e usam uma cor só (o fundo é de quem chama).
##   HudIcons.draw(self, "pistola", Vector2(20, 20), 24.0, Color.WHITE)

## categoria de arma (weapons.json "categoria" e "maos") -> ícone
const WEAPON := {
	"maos": "punho", "branca": "faca", "contundente": "taco", "pistola": "pistola", "revolver": "revolver",
	"fuzil": "fuzil", "espingarda": "espingarda", "submetralhadora": "submetralhadora", "arremesso": "granada",
	"pesada": "fuzil", "artesanal": "pistola", "nao_letal": "raio",
}
## tipo de aviso (hud.toast) -> ícone
const NOTICE := {
	"info": "info", "crime": "sirene", "dinheiro": "dinheiro", "missao": "alvo", "arma": "pistola",
	"salvar": "salvar", "alerta": "alerta", "gps": "pino", "saude": "vida",
}


static func draw(ci: CanvasItem, kind: String, c: Vector2, s: float, col: Color) -> void:
	var k := s / 24.0
	var p := func(x: float, y: float) -> Vector2: return c + Vector2(x, y) * k
	var w := maxf(1.2, 2.0 * k)
	match kind:
		"vida":
			ci.draw_circle(p.call(-4.5, -3.0), 5.2 * k, col)
			ci.draw_circle(p.call(4.5, -3.0), 5.2 * k, col)
			ci.draw_colored_polygon(PackedVector2Array([p.call(-9.6, -1.2), p.call(9.6, -1.2), p.call(0, 9.5)]), col)
		"colete":
			ci.draw_colored_polygon(PackedVector2Array([p.call(0, -10), p.call(8.5, -6.5), p.call(7.5, 3), p.call(0, 10),
				p.call(-7.5, 3), p.call(-8.5, -6.5)]), col)
		"folego":
			# dois pulmões arredondados e a traqueia
			for sx: float in [-1.0, 1.0]:
				ci.draw_circle(p.call(4.6 * sx, -1.5), 4.4 * k, col)
				ci.draw_circle(p.call(5.0 * sx, 4.0), 5.0 * k, col)
				ci.draw_rect(Rect2(p.call(1.6 if sx > 0 else -9.8, -1.5), Vector2(8.2, 6) * k), col)
			ci.draw_line(p.call(0, -10.5), p.call(0, -3), col, w * 1.2)
			ci.draw_line(p.call(0, -3), p.call(-2.6, 0), col, w)
			ci.draw_line(p.call(0, -3), p.call(2.6, 0), col, w)
		"ar":
			ci.draw_arc(p.call(-3.5, 4), 5.5 * k, 0, TAU, 18, col, w * 1.1, true)
			ci.draw_arc(p.call(5, -2), 3.6 * k, 0, TAU, 14, col, w * 1.1, true)
			ci.draw_arc(p.call(-1, -7.5), 2.4 * k, 0, TAU, 12, col, w, true)
		"dinheiro":
			ci.draw_rect(Rect2(p.call(-10, -6.5), Vector2(20, 13) * k), col, false, w)
			ci.draw_circle(c, 3.2 * k, col)
			ci.draw_circle(p.call(-7, 0), 1.0 * k, col)
			ci.draw_circle(p.call(7, 0), 1.0 * k, col)
		"carteira":
			ci.draw_rect(Rect2(p.call(-10, -6.5), Vector2(20, 14) * k), col, false, w)
			ci.draw_rect(Rect2(p.call(3, -2.5), Vector2(8, 6) * k), col)
		"estrela":
			_star(ci, c, 10.5 * k, 4.4 * k, col)
		"info":
			ci.draw_circle(p.call(0, -6.5), 1.8 * k, col)
			ci.draw_rect(Rect2(p.call(-1.6, -2.5), Vector2(3.2, 11) * k), col)
		"alerta":
			ci.draw_colored_polygon(PackedVector2Array([p.call(0, -10), p.call(10.5, 8.5), p.call(-10.5, 8.5)]), col)
			var hole := Color(0, 0, 0, 0.75)
			ci.draw_rect(Rect2(p.call(-1.2, -3.5), Vector2(2.4, 7) * k), hole)
			ci.draw_circle(p.call(0, 5.6), 1.4 * k, hole)
		"sirene":
			ci.draw_colored_polygon(PackedVector2Array([p.call(-6.5, 6), p.call(-6.5, -1), p.call(-3.5, -6), p.call(3.5, -6),
				p.call(6.5, -1), p.call(6.5, 6)]), col)
			ci.draw_rect(Rect2(p.call(-9, 6), Vector2(18, 3.5) * k), col)
			for a: float in [-2.4, -1.57, -0.74]:
				var d := Vector2.from_angle(a)
				ci.draw_line(c + d * 10.0 * k + Vector2(0, -2) * k, c + d * 12.5 * k + Vector2(0, -2) * k, col, w)
		"alvo":
			ci.draw_arc(c, 9.5 * k, 0, TAU, 24, col, w, true)
			ci.draw_arc(c, 5.0 * k, 0, TAU, 18, col, w, true)
			ci.draw_circle(c, 1.8 * k, col)
		"pino":
			ci.draw_circle(p.call(0, -3.5), 6.5 * k, col)
			ci.draw_colored_polygon(PackedVector2Array([p.call(-5.6, -0.5), p.call(5.6, -0.5), p.call(0, 10)]), col)
			ci.draw_circle(p.call(0, -3.5), 2.4 * k, Color(0, 0, 0, 0.6))
		"salvar":
			ci.draw_rect(Rect2(p.call(-9, -9), Vector2(18, 18) * k), col, false, w)
			ci.draw_rect(Rect2(p.call(-5, -9), Vector2(10, 6) * k), col)
			ci.draw_rect(Rect2(p.call(-5.5, 2), Vector2(11, 7) * k), col)
		"relogio":
			ci.draw_arc(c, 9.5 * k, 0, TAU, 24, col, w, true)
			ci.draw_line(c, p.call(0, -6), col, w)
			ci.draw_line(c, p.call(4.5, 2), col, w)
		"engrenagem":
			for i in 8:
				var d := Vector2.from_angle(i * TAU / 8.0)
				ci.draw_line(c + d * 6.0 * k, c + d * 10.5 * k, col, 3.6 * k)
			ci.draw_arc(c, 6.5 * k, 0, TAU, 20, col, 3.0 * k, true)
		"casa":
			ci.draw_colored_polygon(PackedVector2Array([p.call(0, -10), p.call(10.5, -0.5), p.call(-10.5, -0.5)]), col)
			ci.draw_rect(Rect2(p.call(-7, -1), Vector2(14, 10) * k), col)
			ci.draw_rect(Rect2(p.call(-2, 3), Vector2(4, 6) * k), Color(0, 0, 0, 0.6))
		"hospital":
			ci.draw_rect(Rect2(p.call(-3, -9.5), Vector2(6, 19) * k), col)
			ci.draw_rect(Rect2(p.call(-9.5, -3), Vector2(19, 6) * k), col)
		"delegacia":
			ci.draw_colored_polygon(PackedVector2Array([p.call(0, -10), p.call(8.5, -6.5), p.call(7.5, 3), p.call(0, 10),
				p.call(-7.5, 3), p.call(-8.5, -6.5)]), col)
			_star(ci, p.call(0, -0.5), 5.0 * k, 2.1 * k, Color(0, 0, 0, 0.6))
		"praca":
			# árvore e banco
			ci.draw_circle(p.call(-3.5, -4.5), 6.5 * k, col)
			ci.draw_circle(p.call(1.5, -2.5), 4.5 * k, col)
			ci.draw_rect(Rect2(p.call(-4.6, -1), Vector2(2.4, 10) * k), col)
			ci.draw_rect(Rect2(p.call(2, 3), Vector2(9, 2.2) * k), col)
			ci.draw_rect(Rect2(p.call(2.6, 5), Vector2(1.6, 4) * k), col)
			ci.draw_rect(Rect2(p.call(8.8, 5), Vector2(1.6, 4) * k), col)
			ci.draw_rect(Rect2(p.call(-11, 9), Vector2(22, 1.8) * k), col)
		"onibus":
			ci.draw_rect(Rect2(p.call(-8, -9), Vector2(16, 15) * k), col)
			ci.draw_rect(Rect2(p.call(-6, -7), Vector2(12, 5) * k), Color(0, 0, 0, 0.55))
			ci.draw_rect(Rect2(p.call(-7, 6), Vector2(3, 3.5) * k), col)
			ci.draw_rect(Rect2(p.call(4, 6), Vector2(3, 3.5) * k), col)
		"praia":
			# guarda-sol e ondas
			var dome := PackedVector2Array()
			for i in 13:
				dome.append(c + Vector2(-9.5, 0).rotated(i * PI / 12.0) * k + Vector2(0, -2) * k)
			ci.draw_colored_polygon(dome, col)
			ci.draw_line(p.call(0, -2), p.call(0, 6), col, w)
			for i in 2:
				var y := 6.5 + i * 3.4
				var pts := PackedVector2Array()
				for j in 9:
					var x := -10.0 + j * 2.5
					pts.append(p.call(x, y + sin(j * 1.6) * 0.9))
				ci.draw_polyline(pts, col, w * 0.8)
		"carro":
			ci.draw_colored_polygon(PackedVector2Array([p.call(-10, 4), p.call(-10, -1), p.call(-6, -2), p.call(-3.5, -7.5),
				p.call(4.5, -7.5), p.call(7, -2), p.call(10, -1), p.call(10, 4)]), col)
			ci.draw_circle(p.call(-5.5, 5), 2.6 * k, col)
			ci.draw_circle(p.call(5.5, 5), 2.6 * k, col)
		"celular":
			ci.draw_rect(Rect2(p.call(-6, -10.5), Vector2(12, 21) * k), col, false, w)
			ci.draw_rect(Rect2(p.call(-2, 7), Vector2(4, 1.5) * k), col)
		"mapa":
			ci.draw_colored_polygon(PackedVector2Array([p.call(-10, -7), p.call(-3.5, -9.5), p.call(3.5, -7), p.call(10, -9.5),
				p.call(10, 7), p.call(3.5, 9.5), p.call(-3.5, 7), p.call(-10, 9.5)]), col)
			ci.draw_line(p.call(-3.5, -9.5), p.call(-3.5, 7), Color(0, 0, 0, 0.5), w * 0.7)
			ci.draw_line(p.call(3.5, -7), p.call(3.5, 9.5), Color(0, 0, 0, 0.5), w * 0.7)
		"sol":
			ci.draw_circle(c, 4.6 * k, col)
			for i in 8:
				var d := Vector2.from_angle(i * TAU / 8.0)
				ci.draw_line(c + d * 7.0 * k, c + d * 10.0 * k, col, w)
		"lua":
			ci.draw_circle(c, 8.0 * k, col)
			ci.draw_circle(p.call(4, -3), 6.8 * k, Color(0, 0, 0, 0.0) if col.a == 0.0 else Color(0.06, 0.1, 0.16, 1.0))
		"nuvem":
			_cloud(ci, c, k, col)
		"chuva":
			_cloud(ci, p.call(0, -3), k, col)
			for i in 3:
				ci.draw_line(p.call(-5 + i * 5, 5), p.call(-6.5 + i * 5, 9.5), col, w)
		"punho":
			# punho fechado: quatro dedos dobrados, polegar por cima e o pulso
			for i in 4:
				ci.draw_rect(Rect2(p.call(-8.5 + i * 4.3, -8), Vector2(3.8, 8.5) * k), col)
				ci.draw_circle(p.call(-6.6 + i * 4.3, -8), 1.9 * k, col)
			ci.draw_rect(Rect2(p.call(-8.5, -1), Vector2(17, 7) * k), col)
			ci.draw_rect(Rect2(p.call(-9.5, 1.5), Vector2(11.5, 3) * k), Color(0, 0, 0, 0.5))
			ci.draw_rect(Rect2(p.call(-9.5, 1.5), Vector2(11, 2.4) * k), col)
			ci.draw_rect(Rect2(p.call(-5.5, 6), Vector2(11, 4.5) * k), col)
		"faca":
			# lâmina larga com fio curvo, guarda e cabo
			ci.draw_colored_polygon(PackedVector2Array([p.call(-2, 3), p.call(10, -9), p.call(9.5, -4.5), p.call(1, 5.5)]), col)
			ci.draw_line(p.call(-4, 0.5), p.call(2.5, 7), col, w * 1.2)
			ci.draw_line(p.call(-1, 4.5), p.call(-9, 11), col, 4.2 * k)
		"taco":
			# taco engrossando para a ponta
			ci.draw_colored_polygon(PackedVector2Array([p.call(-10, 9.5), p.call(-8.5, 11), p.call(10.5, -5.5), p.call(5.5, -10.5)]), col)
			ci.draw_circle(p.call(8, -8), 3.6 * k, col)
			ci.draw_circle(p.call(-9.5, 10.5), 2.2 * k, col)
		"pistola", "revolver":
			ci.draw_rect(Rect2(p.call(-10, -6), Vector2(19, 5.5) * k), col)
			ci.draw_colored_polygon(PackedVector2Array([p.call(-9, -1), p.call(-3, -1), p.call(-4.5, 9), p.call(-10, 9)]), col)
			if kind == "revolver":
				ci.draw_circle(p.call(-1, -1.5), 3.6 * k, col)
			ci.draw_arc(p.call(-1.5, 1.5), 2.6 * k, 0, PI, 8, col, w * 0.8)
		"submetralhadora":
			ci.draw_rect(Rect2(p.call(-9, -5), Vector2(19, 5.5) * k), col)
			ci.draw_rect(Rect2(p.call(-4, 0), Vector2(3.5, 8.5) * k), col)
			ci.draw_rect(Rect2(p.call(2.5, 0), Vector2(3, 6) * k), col)
			ci.draw_line(p.call(-9, -2), p.call(-12, 2), col, 2.4 * k)
		"fuzil":
			ci.draw_rect(Rect2(p.call(-8, -5), Vector2(20, 4.6) * k), col)
			ci.draw_colored_polygon(PackedVector2Array([p.call(-8, -5), p.call(-13, -2), p.call(-13, 3), p.call(-8, 0)]), col)
			ci.draw_colored_polygon(PackedVector2Array([p.call(1, -1), p.call(4.5, -1), p.call(6, 7), p.call(3, 7)]), col)
			ci.draw_rect(Rect2(p.call(-3, -1), Vector2(3, 5) * k), col)
		"espingarda":
			ci.draw_rect(Rect2(p.call(-6, -4.5), Vector2(18, 3.6) * k), col)
			ci.draw_rect(Rect2(p.call(1, -1), Vector2(7, 3) * k), col)
			ci.draw_colored_polygon(PackedVector2Array([p.call(-6, -4.5), p.call(-13, -1), p.call(-13, 4), p.call(-6, -1)]), col)
		"granada":
			ci.draw_circle(p.call(0, 2.5), 7.5 * k, col)
			ci.draw_rect(Rect2(p.call(-2.5, -8.5), Vector2(5, 4.5) * k), col)
			ci.draw_arc(p.call(5, -6.5), 3.0 * k, PI, TAU * 0.95, 8, col, w * 0.8)
		"som":
			ci.draw_colored_polygon(PackedVector2Array([p.call(-10, -3.5), p.call(-5, -3.5), p.call(1, -9), p.call(1, 9),
				p.call(-5, 3.5), p.call(-10, 3.5)]), col)
			ci.draw_arc(p.call(1, 0), 5.0 * k, -0.9, 0.9, 10, col, w)
			ci.draw_arc(p.call(1, 0), 9.0 * k, -0.9, 0.9, 12, col, w)
		"raio":
			ci.draw_colored_polygon(PackedVector2Array([p.call(2, -11), p.call(-7, 2), p.call(-1, 2), p.call(-3, 11),
				p.call(7, -2), p.call(1, -2)]), col)
		_:
			ci.draw_circle(c, 4.0 * k, col)


static func _star(ci: CanvasItem, c: Vector2, ro: float, ri: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for i in 10:
		pts.append(c + Vector2(0, -(ro if i % 2 == 0 else ri)).rotated(i * PI / 5.0))
	ci.draw_colored_polygon(pts, col)


static func _cloud(ci: CanvasItem, c: Vector2, k: float, col: Color) -> void:
	ci.draw_circle(c + Vector2(-4.5, 1.5) * k, 4.6 * k, col)
	ci.draw_circle(c + Vector2(1.5, -2.0) * k, 6.0 * k, col)
	ci.draw_circle(c + Vector2(6.5, 2.0) * k, 4.0 * k, col)
	ci.draw_rect(Rect2(c + Vector2(-9, 1.5) * k, Vector2(19, 4.6) * k), col)


## Ícone de arma pela categoria do slot (Player.weapon_slots / weapons.json).
static func weapon_icon(categoria: String) -> String:
	return WEAPON.get(categoria, "pistola")


## Um Control que só desenha um ícone (para listas, botões, cartões).
class Glyph extends Control:
	var kind := "info"
	var tint := Color.WHITE
	var bubble := Color(0, 0, 0, 0)

	func _init(k := "info", t := Color.WHITE, side := 24.0, bg := Color(0, 0, 0, 0)) -> void:
		kind = k
		tint = t
		bubble = bg
		custom_minimum_size = Vector2(side, side)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size_flags_vertical = Control.SIZE_SHRINK_CENTER

	func set_kind(k: String, t := tint) -> void:
		if k != kind or t != tint:
			kind = k
			tint = t
			queue_redraw()

	func _draw() -> void:
		var side := minf(size.x, size.y)
		if bubble.a > 0.0:
			draw_circle(size * 0.5, side * 0.5, bubble)
			HudIcons.draw(self, kind, size * 0.5, side * 0.62, tint)
		else:
			HudIcons.draw(self, kind, size * 0.5, side, tint)
