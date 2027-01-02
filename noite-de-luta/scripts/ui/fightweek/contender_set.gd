extends "res://scripts/ui/gym3d/place_gym.gd"
## Os bastidores do Apex na noite do Contender Series: o banco e a televisão de quem já lutou, de um lado, e a parede de LED em que
## o presidente diz os nomes, do outro. Preto, concreto liso e luz dourada; ninguém na plateia.
const Type := preload("res://scripts/ui/night_art/night_type.gd")
const Crowd := preload("res://scripts/ui/fightweek/week_crowd.gd")
const BACK := -3.4
const LED := Vector2(5.4, 2.35)
const LED_AT := Vector3(2.95, 1.62, BACK + 0.10)
const TV_AT := Vector3(-4.95, 1.72, -2.35)
const TV := Vector2(1.34, 0.76)
const DARK := Color("#0D0E11")

## O mesmo nome que `week_act` espera de um palco.
var crowd: Crowd
var spots := {}
var screen: Screen


func build(place: Place, d: Dictionary) -> void:
	s = place
	info = d
	tier = 1
	c1 = d.get("c1", c1)
	c2 = d.get("c2", c2)
	rng.seed = 8123
	var gold: Color = d.gold
	s.size = Vector3(13.0, 4.4, 11.0)
	s.tone = Color(0.94, 0.96, 1.0)
	s.ambience = Color(0.13, 0.135, 0.15)
	s.lamp(Vector3(-3.3, 3.5, -1.2), Color(1.0, 0.95, 0.86), 0.95, 4.4)
	s.lamp(Vector3(3.0, 3.8, -0.2), Color(1.0, 0.96, 0.90), 1.15, 5.2)
	s.lamp(Vector3(3.0, 1.6, BACK + 0.7), gold.lerp(Color.WHITE, 0.25), 0.55, 3.4)
	var x := 6.5
	s.plane(Vector3(-x, 0, BACK), Vector3(x * 2.0, 0, 0), Vector3(0, 0, 9.0), Color("#24262B"), Place.CONCRETE, Color("#17181C"), 0.4)
	s.plane(Vector3(-x, 0, BACK), Vector3(0, 4.4, 0), Vector3(x * 2.0, 0, 0), DARK, Place.PAINT)
	s.plane(Vector3(-x, 0, BACK), Vector3(0, 0, 9.0), Vector3(0, 4.4, 0), Color("#101114"), Place.PAINT)
	s.plane(Vector3(x, 0, BACK), Vector3(0, 4.4, 0), Vector3(0, 0, 9.0), Color("#101114"), Place.PAINT)
	s.plane(Vector3(-x, 0, 5.6), Vector3(x * 2.0, 0, 0), Vector3(0, 4.4, 0), Color("#0B0C0E"), Place.CLOTH)
	s.plane(Vector3(-x, 4.4, BACK), Vector3(0, 0, 9.0), Vector3(x * 2.0, 0, 0), Color("#08090B"), Place.PAINT)
	_lounge(gold)
	_podium_side(d, gold)
	# Gente da produção no fundo, atrás da câmera e no canto: a sala trabalha enquanto ele espera.
	crowd = Crowd.new()
	crowd.rng.seed = 77
	place.add_child(crowd)
	for at: Vector3 in [Vector3(5.9, 0, -1.9), Vector3(-5.9, 0, 0.9)]:
		crowd.put(at, 0.0 if at.x < 0.0 else PI, 2, 0.8)
	crowd.light(Color(0.62, 0.60, 0.60), gold.lerp(Color.WHITE, 0.5))
	place.flush()
	crowd.flush()
	spots = {"banco": Vector2(-3.35, -2.96), "tecnico": Vector2(-2.28, -1.98), "colega": Vector2(-1.05, -2.45), "colega2": Vector2(-4.02, -2.96), "presidente": Vector2(4.75, -1.75),
		"host": Vector2(5.45, -2.05), "aperto": Vector2(3.55, -1.15), "torcida": Vector2(-0.75, -1.55)}


func step(delta: float) -> void:
	if crowd != null:
		crowd.step(delta)


## O lugar de cada um na fila de quem espera ouvir o nome.
static func lane(i: int, of: int) -> Vector2:
	return Vector2(lerpf(0.10, 3.45, 0.5 if of < 2 else float(i) / (of - 1)), -2.05 - 0.10 * float(i % 2))


func _lounge(gold: Color) -> void:
	_lockers(Vector3(-3.95, 0, BACK + 0.26), Vector3(0.52, 0, 0), 6)
	_seat(Vector2(-3.10, -2.98), 2.3)
	s.box(Vector3(-2.35, 0.50, -2.98), Vector3(0.34, 0.05, 0.28), WHITE, Place.CLOTH)
	# Saco de gelo, garrafa e o par de luvas cortadas em cima do banco.
	s.ball(Vector3(-2.62, 0.53, -2.92), Vector3(0.20, 0.11, 0.16), Color("#9FC4DA"), Place.VINYL)
	s.tube(Vector3(-2.88, 0.47, -2.94), Vector3(-2.88, 0.67, -2.94), 0.034, Color("#4E8FB8"), Place.VINYL)
	s.ball(Vector3(-3.72, 0.05, -2.58), Vector3(0.13, 0.09, 0.17), BLACK, Place.LEATHER)
	s.ball(Vector3(-3.58, 0.05, -2.66), Vector3(0.13, 0.09, 0.17), BLACK, Place.LEATHER)
	# A televisão no suporte, virada para o banco.
	var turn := 0.96
	s.tube(Vector3(TV_AT.x, 0, TV_AT.z), Vector3(TV_AT.x, 2.0, TV_AT.z), 0.03, STEEL)
	for k: float in [-0.35, 0.35]:
		s.box(Vector3(TV_AT.x, 0.03, TV_AT.z), Vector3(0.72, 0.05, 0.06), STEEL, Place.METAL, turn + k * 2.2)
	s.box(TV_AT, Vector3(TV.x + 0.06, TV.y + 0.06, 0.06), BLACK, Place.METAL, turn)
	s.lamp(TV_AT + Vector3(0.5, 0, 0.35), Color("#8FB7E0"), 0.45, 2.3)
	screen = Screen.new()
	screen.gold = gold
	var vp := SubViewport.new()
	vp.size = Vector2i(672, 380)
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	screen.size = Vector2(672, 380)
	vp.add_child(screen)
	s.add_child(vp)
	screen.owner_view = vp
	s.picture(TV_AT + Vector3(sin(turn), 0, cos(turn)) * 0.036, TV, vp.get_texture(), turn, Color(1, 1, 1))
	# Caixas de equipamento com o nome da casa no estêncil.
	for one: Array in [[Vector3(-5.9, 0.42, -0.4), 0.84], [Vector3(-5.9, 1.10, -0.35), 0.52]]:
		var at: Vector3 = one[0]
		s.box(at, Vector3(0.66, float(one[1]), 0.98), Color("#15171B"), Place.PAINT)
		for e: float in [-0.48, 0.48]:
			s.box(at + Vector3(0.0, 0, e), Vector3(0.69, float(one[1]) + 0.02, 0.03), CHROME, Place.METAL)
	s.words(Vector3(-5.56, 0.42, -0.4), "APEX", 0.20, Color("#C9C6BC"), PI * 0.5)


func _podium_side(d: Dictionary, gold: Color) -> void:
	var half := LED.x * 0.5
	s.box(LED_AT - Vector3(0, 0, 0.05), Vector3(LED.x + 0.14, LED.y + 0.14, 0.08), BLACK, Place.METAL)
	s.picture(LED_AT, LED, d.art, 0.0, Color(0.66, 0.66, 0.66))
	# Tubos de luz em pé dos dois lados e o praticável baixo com o fio dourado.
	for k: float in [-1.0, 1.0]:
		for i in 2:
			var px := LED_AT.x + k * (half + 0.20 + 0.16 * i)
			if absf(px) < 6.3:
				s.box(Vector3(px, 1.65, BACK + 0.14), Vector3(0.045, 2.9 - 0.5 * i, 0.045), gold.lightened(0.15), Place.GLOW)
	s.box(Vector3(LED_AT.x, 0.03, -1.95), Vector3(LED.x + 0.9, 0.06, 2.3), Color("#121318"), Place.VINYL)
	s.box(Vector3(LED_AT.x, 0.045, -0.79), Vector3(LED.x + 0.9, 0.03, 0.03), gold, Place.GLOW)
	# Treliça com os refletores.
	for off: Array in [[0.0, 0.0], [0.28, 0.0], [0.0, 0.28], [0.28, 0.28]]:
		s.tube(Vector3(-0.2, 3.72 + float(off[0]), 0.3 + float(off[1])), Vector3(6.3, 3.72 + float(off[0]), 0.3 + float(off[1])), 0.022, STEEL)
	for i in 5:
		var from := Vector3(0.5 + 1.25 * i, 3.55, 0.45)
		var aim := Vector3(lerpf(from.x, LED_AT.x, 0.3), 0.6, -2.0)
		var dir := (aim - from).normalized()
		s.tube(from, from + dir * 0.28, 0.09, BLACK)
		s.halo(from + dir * 0.31, Vector2(0.6, 0.6), Color(1.0, 0.94, 0.82, 0.8))
	for i in 2:
		s.shaft(Vector3(1.3 + 3.2 * i, 3.5, 0.45), Vector3(1.9 + 2.1 * i, 0.1, -2.0), Color("#FFE9C4"), 0.10, 0.85, 0.12)


## A parede de LED da noite: a marca da série repetida e o título no meio.
static func wall(host: Node, ident: Dictionary, title: String, small: String, gold: Color) -> Texture2D:
	var px := Vector2(1240, 540) * (0.7 if OS.has_feature("mobile") or AppSettings.fight_quality <= 1 else 1.0)
	var vp := SubViewport.new()
	vp.size = Vector2i(px)
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	vp.disable_3d = true
	host.add_child(vp)
	var back := ColorRect.new()
	back.color = Color("#0B0C0F")
	back.size = px
	vp.add_child(back)
	var logo := OrgMarks.logo(ident, true)
	if logo == null:
		logo = OrgLook.mark(OrgLook.of(ident), 256)
	if logo != null:
		for row in 4:
			for i in 7:
				if row in [0, 1] and i in [1, 2, 3, 4, 5]:
					continue
				var mark := TextureRect.new()
				mark.texture = logo
				mark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				mark.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				mark.position = Vector2(px.x * (0.02 + 0.14 * i), px.y * (0.045 + 0.238 * row))
				mark.size = Vector2(px.x * 0.115, px.y * 0.19)
				mark.modulate.a = 0.75
				vp.add_child(mark)
	var face := Fonts.cut(900.0, 96.0)
	vp.add_child(Type.make(title, face, Rect2(px.x * 0.15, px.y * 0.07, px.x * 0.70, px.y * 0.22), Color.WHITE))
	vp.add_child(Type.make(small, face, Rect2(px.x * 0.30, px.y * 0.325, px.x * 0.40, px.y * 0.095), gold))
	return vp.get_texture()


## O que passa na televisão do vestiário: a luta que está no ar e, quando acaba, quem venceu e como.
class Screen extends Control:
	const CAGE := preload("res://assets/ui/cenarios/octogono.webp")
	var owner_view: SubViewport
	var gold := Color("#E2BF45")
	var top := ""
	var names := ["", ""]
	var line := ""
	var winner := -1

	func put(head: String, a: String, b: String, text := "", who := -1) -> void:
		top = head
		names = [a, b]
		line = text
		winner = who
		queue_redraw()
		if owner_view != null:
			owner_view.render_target_update_mode = SubViewport.UPDATE_ONCE

	func _draw() -> void:
		draw_texture_rect_region(CAGE, Rect2(Vector2.ZERO, size), Rect2(Vector2(0, CAGE.get_height() * 0.06), Vector2(CAGE.get_width(), CAGE.get_width() * size.y / size.x)))
		draw_rect(Rect2(0, size.y * 0.56, size.x, size.y * 0.44), Color("#0B0C0F"))
		draw_rect(Rect2(0, size.y * 0.56, size.x, 5), gold)
		draw_string(Fonts.ui(700, 88), Vector2(24, size.y * 0.56 - 16), top, HORIZONTAL_ALIGNMENT_LEFT, size.x - 48, 30, Color.WHITE)
		for i in 2:
			var tint := Color.WHITE if winner < 0 or winner == i else Color(1, 1, 1, 0.38)
			PosterLabel.print_line(self, Rect2(24, size.y * (0.585 + 0.135 * i), size.x - 48, size.y * 0.13), String(names[i]).to_upper(), 52, tint, 100.0)
		if line != "":
			draw_string(Fonts.ui(750, 92), Vector2(24, size.y * 0.955), line, HORIZONTAL_ALIGNMENT_LEFT, size.x - 48, 31, gold)
