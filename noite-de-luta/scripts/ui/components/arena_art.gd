class_name ArenaArt
extends RefCounted
## Pranchas de fotografia editorial. Cada faixa ocupa um terço da textura.
## O jogo conserva os nomes, as cores da casa e os retratos em camadas separadas.
enum Scene { ARENA, GYM, TV, RED, BELT, BLUE, DUEL, TITLE, TUNNEL }
const FILES := [
	"res://assets/ui/menu/bastidores.png",
	"res://assets/ui/profile/octogono.png",
	"res://assets/ui/eventos/noites.png",
]
const FOCUS := [0.68, 0.69, 0.52, 0.56, 0.56, 0.58, 0.50, 0.50, 0.32]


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
static func mount(host: Control, scene: Scene, exposure := 1.0, focus := -1.0) -> void:
	var atlas := load(FILES[int(scene / 3.0)]) as Texture2D
	if atlas == null:
		return
	host.set_meta(&"arena_scene", scene)
	var band := atlas.get_height() / 3.0
	var source := Rect2(0, (scene % 3) * band + 5, atlas.get_width(), band - 10)
	var x := float(FOCUS[scene]) if focus < 0 else focus
	var tint := Color(exposure, exposure, exposure)
	host.draw.connect(func():
		var s := host.size
		if s.x < 1 or s.y < 1:
			return
		var crop := s / maxf(s.x / source.size.x, s.y / source.size.y)
		# No confronto a área escura fica no centro. Conservar a luz dos dois
		# cantos quando a tela é estreita, mesmo no cartaz vertical.
		if scene == Scene.DUEL or scene == Scene.TITLE:
			crop.x = source.size.x
		var offset := (Vector2(x, 0.5) * source.size - crop * 0.5).clamp(Vector2.ZERO, source.size - crop)
		host.draw_texture_rect_region(atlas, Rect2(Vector2.ZERO, s), Rect2(source.position + offset, crop), tint))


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
