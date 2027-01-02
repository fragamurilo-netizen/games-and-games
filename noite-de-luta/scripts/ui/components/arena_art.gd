class_name ArenaArt
extends RefCounted
## A arena e a academia em 3D do próprio jogo, fotografadas vazias (`tools/capas_menu.gd`) e impressas em uma
## tinta só atrás de fichas e cartões. Os nomes, as cores da casa e os retratos ficam em camadas separadas.
enum Scene { ARENA, GYM, CAGE, RED, BELT, BLUE, DUEL, TITLE, TUNNEL }
const PHONE := "res://assets/ui/cenarios/%s.webp"
const COMPUTER := "menus/cenarios/%s.webp"
const FILES := ["arena", "academia", "octogono", "octogono", "arena", "passarela", "grade", "grade", "passarela"]
const PAPER := Color(0.70, 0.69, 0.67)
const INKS := [PAPER, PAPER, PAPER, Color("#A31A1C"), Color("#A8802F"), Color("#3E62A8"), PAPER, Color("#A8802F"), PAPER]
## Os dois córneres, cada metade na tinta do seu lado.
const SIDES := [Color("#A31A1C"), Color("#3E62A8")]
## Largura do quadro, em alturas, a partir da qual cabe o cinturão do campeão.
const WIDE := 2.6
const FOCUS := [Vector2(0.50, 0.50), Vector2(0.64, 0.62), Vector2(0.52, 0.60), Vector2(0.55, 0.56), Vector2(0.55, 0.56),
	Vector2(0.50, 0.52), Vector2(0.50, 0.56), Vector2(0.50, 0.56), Vector2(0.50, 0.52)]


static func photo(scene: Scene) -> Texture2D:
	return PcAssets.take(COMPUTER % FILES[scene], PHONE % FILES[scene]) as Texture2D


static func profile(w: GameWorld, f: Fighter) -> Scene:
	if int(w.champions.get(f.division, -1)) == f.id or w.is_interim(f) or Bmf.holder(w) == f:
		return Scene.BELT
	if f.retired:
		return Scene.TUNNEL
	if not f.is_pro():
		return Scene.GYM
	var rank := w.rank_of(f)
	return Scene.RED if rank >= 1 and rank <= 15 else Scene.BLUE


static func fight(b: Bout) -> Scene:
	return Scene.TITLE if b != null and (b.title or b.interim or b.bmf) else Scene.DUEL


## O desenho ocorre no próprio painel, atrás dos controles. A fotografia não
## participa da medição, da navegação por foco ou dos toques.
## `owner`: o campeão da ficha. O fundo dele mostra o cinturão da casa dele, com a placa em `focus`, se o quadro for largo.
static func mount(host: Control, scene: Scene, exposure := 1.0, focus := -1.0, owner: Fighter = null) -> void:
	var held := BeltDesigns.held(Autoloads.world(), owner) if scene == Scene.BELT and BeltStudio.available() else {}
	host.draw.connect(func():
		if host.size.x < 1 or host.size.y < 1:
			return
		paint(host, Rect2(Vector2.ZERO, host.size), scene, exposure, focus if held.is_empty() else -1.0)
		if not held.is_empty():
			_belt(host, held, Color(exposure, exposure, exposure), 0.44 if focus < 0 else focus))


## A foto cobre a caixa inteira sem distorcer. `ink` troca a tinta da cena.
static func paint(ci: CanvasItem, box: Rect2, scene: Scene, exposure := 1.0, focus := -1.0, ink := Color.TRANSPARENT) -> void:
	var tex := photo(scene)
	if tex == null or box.size.x < 1 or box.size.y < 1:
		return
	# O desenho guarda só o número da textura: quem mostra a foto fica dono dela.
	ci.set_meta(&"arena_foto", tex)
	var full := tex.get_size()
	var crop := box.size / maxf(box.size.x / full.x, box.size.y / full.y)
	var at: Vector2 = FOCUS[scene]
	if focus >= 0:
		at.x = focus
	var from := (at * full - crop * 0.5).clamp(Vector2.ZERO, full - crop)
	if scene == Scene.DUEL and ink.a <= 0:
		for k in 2:
			ci.draw_texture_rect_region(tex, Rect2(box.position + Vector2(box.size.x * 0.5 * k, 0), box.size * Vector2(0.5, 1)),
				Rect2(from + Vector2(crop.x * 0.5 * k, 0), crop * Vector2(0.5, 1)), _lit(SIDES[k], exposure))
		return
	ci.draw_texture_rect_region(tex, box, Rect2(from, crop), _lit(INKS[scene] if ink.a <= 0 else ink, exposure))


static func _lit(ink: Color, exposure: float) -> Color:
	return Color(ink.r * exposure, ink.g * exposure, ink.b * exposure)


## No quadro largo, o cinturão do campeão fica entre o texto e o retrato.
static func _belt(host: Control, held: Dictionary, tint: Color, at: float) -> void:
	var s := host.size
	if s.x < s.y * WIDE:
		return
	var span := s.y * 1.12 / float(BeltStudio.ASPECT.capa)
	var photo_ := BeltStudio.photo(held.look, {"shot": "capa", "px": roundi(span * BeltArt.dense(host)), "kind": held.kind, "info": held.info})
	if photo_ == null:
		BeltStudio.wait(host)
		return
	# Quem mostra a foto é dono dela (ver BeltStudio._lent).
	host.set_meta(&"foto_cinturao", photo_)
	host.draw_texture_rect(photo_, Rect2(maxf(0.0, s.x * at - span * .42), -s.y * .06, span, s.y * 1.12), false, tint)


static func shade(host: Control, left: float, right: float, vertical := false) -> void:
	host.draw.connect(func():
		var s := host.size
		if s.x < 1 or s.y < 1:
			return
		var a := Color(0.016, 0.022, 0.035, left)
		var b := Color(0.016, 0.022, 0.035, right)
		host.draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(s.x, 0), s, Vector2(0, s.y)]),
			PackedColorArray([a, a if vertical else b, b, b if vertical else a])))


## Acabamento das faixas de transmissão, nas cores dos córneres ou da equipe.
static func rail(host: Control, left: Color, right: Color) -> void:
	host.draw.connect(func():
		var y := host.size.y - 4.0
		var width := host.size.x
		var end := width * 0.5
		if width < 48 or y < 1:
			return
		host.draw_colored_polygon(PackedVector2Array([Vector2(0,y),Vector2(end+1,y),Vector2(end-3,y+4),Vector2(0,y+4)]),left)
		host.draw_colored_polygon(PackedVector2Array([Vector2(end+5,y),Vector2(width,y),Vector2(width,y+4),Vector2(end+1,y+4)]),right))


static func house(host: Control, team: Team, gym := false) -> void:
	mount(host, Scene.GYM if gym else Scene.ARENA, 0.84)
	shade(host, 0.78, 0.10)
	shade(host, 0.05, 0.67, true)
	rail(host, team.color1, team.color2.lightened(0.16))
