class_name Jumbotron3D
extends Node3D
## Telões pendurados na treliça, na régua do prédio (`ArenaBowl`). Mostram o sinal que está no ar: a imagem da própria luta, copiada
## numa textura pequena, sem desenhar a arena de novo. O placar embaixo é o mesmo dos outros painéis.
const Board := preload("res://scripts/ui/fight2d/arena_board_3d.gd")
const FightQuality := preload("res://scripts/ui/fight2d/fight_quality.gd")
const FEED := [Vector2i(256, 144), Vector2i(320, 180), Vector2i(480, 270), Vector2i(640, 360)]
## De quantos em quantos quadros a cópia é refeita, por nível de qualidade.
const EVERY := [4, 3, 2, 1]
const ANGLES := [PI, PI - 1.02, PI + 1.02, 0.0]
const Art := preload("res://scripts/ui/fight2d/canvas_art.gd")

var boards: Array[Board] = []
var _feed: SubViewport
var _hangs: Array[Node3D] = []
var _every := 1
var _level := 0
var _tick := 0


func setup(view: FightView3D, source: SubViewport, low: bool, top: float, reach: float) -> void:
	var level: int = view._quality.level
	_level = level
	_every = EVERY[level]
	_feed = SubViewport.new()
	_feed.size = FEED[level]
	_feed.disable_3d = true
	_feed.gui_disable_input = true
	_feed.render_target_update_mode = SubViewport.UPDATE_ONCE
	view.add_child(_feed)
	var picture := TextureRect.new()
	picture.texture = source.get_texture()
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_feed.add_child(picture)
	var glass := ShaderMaterial.new()
	glass.shader = preload("res://scripts/ui/fight2d/jumbotron_3d.gdshader")
	glass.set_shader_parameter("feed", _feed.get_texture())
	glass.set_shader_parameter("tint", view._org)
	if not low:
		_cube(view, glass, top, 42.0)
		return
	var wide := 15.0
	var tall := wide * 9.0 / 16.0
	# A borda de baixo fica acima da cabeça de quem está na passarela e fora do quadro da câmera da luta.
	var base := 16.0
	var metal := FightView3D._mat(Color("#1B1D22"), 0.5)
	for angle: float in (ANGLES.slice(0, 1) if level == FightQuality.PERFORMANCE else ANGLES):
		var hang := Node3D.new()
		hang.position = Vector3(sin(angle) * reach, 0.0, cos(angle) * reach)
		hang.rotation.y = angle + PI
		add_child(hang)
		_hangs.append(hang)
		var strip := 3.1 * wide / 25.0
		var mid := base + strip + tall * 0.5
		var pane := QuadMesh.new()
		pane.size = Vector2(wide, tall)
		_part(hang, pane, glass, Vector3(0, mid, 0.42))
		# Caixa do painel, faixa do placar e os cabos até a treliça.
		_part(hang, ArenaSet._box(wide + 0.9, tall + strip + 0.9, 0.7), metal, Vector3(0, base + (tall + strip) * 0.5, 0))
		for x: float in [-0.36, 0.36]:
			_part(hang, ArenaSet._box(0.14, maxf(0.5, top - base - tall - strip), 0.14), metal, Vector3(x * wide, (top + base + tall + strip) * 0.5, 0))
		var board := Board.new()
		board.prepare_strip(view._logo, wide, strip)
		board.position = Vector3(0, base + strip * 0.5, 0.40)
		hang.add_child(board)
		boards.append(board)


## Ginásio e estádio: o cubo da casa, pendurado do teto logo acima da treliça, com uma tela em cada face, o placar embaixo
## e uma tarja de LED em cima. É a peça mais clara do plano geral.
func _cube(view: FightView3D, glass: Material, top: float, wide: float) -> void:
	var tall := wide * 9.0 / 16.0
	var strip := wide * 0.125
	var belt := wide * 0.075
	var base := top + 6.5
	var high := tall + strip + belt + 1.4
	var metal := FightView3D._mat(Color("#14151A"), 0.5)
	_part(self, ArenaSet._box(wide + 1.2, high, wide + 1.2), metal, Vector3(0, base + high * 0.5, 0))
	_part(self, ArenaSet._box(wide * 0.55, wide * 0.16, wide * 0.55), metal, Vector3(0, base - wide * 0.08, 0))
	for x: float in [-0.4, 0.4]:
		for z: float in [-0.4, 0.4]:
			_part(self, ArenaSet._box(0.3, 60.0, 0.3), metal, Vector3(x * wide, base + high + 30.0, z * wide))
	var lamp := view._lit(Color.WHITE)
	lamp.vertex_color_is_srgb = true
	lamp.disable_fog = true
	var name := view._logo.to_upper() if not view._logo.is_empty() else "CAGEPULSE MMA"
	for k in 4:
		var angle := PI * 0.5 * k
		var hang := Node3D.new()
		hang.position = Vector3(sin(angle), 0.0, cos(angle)) * (wide * 0.5 + 0.62)
		hang.rotation.y = angle
		add_child(hang)
		_hangs.append(hang)
		var pane := QuadMesh.new()
		pane.size = Vector2(wide, tall)
		_part(hang, pane, glass, Vector3(0, base + 0.4 + strip + tall * 0.5, 0.06))
		_part(hang, Art.strip([name, name], Vector2(wide, belt), Color("#14161A"), Color("#E3A521"), false), lamp, Vector3(0, base + 0.9 + strip + tall + belt * 0.5, 0.06))
		var board := Board.new()
		board.prepare_strip(view._logo, wide, strip)
		board.position = Vector3(0, base + 0.2 + strip * 0.5, 0.06)
		hang.add_child(board)
		boards.append(board)


func _part(parent: Node3D, mesh: Mesh, mat: Material, at: Vector3) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = at
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)


## 0: a imagem fica parada no primeiro quadro; 1: o ritmo do nível; 2: todo quadro.
func pace(v: int) -> void:
	_every = [1 << 30, EVERY[_level], 1][v]


## O telão do lado da câmera sai da frente dela. Com todos fora, a cópia da imagem também para. No cubo cada face só
## existe para quem está do lado dela.
func frame(camera: Vector3, walking: bool) -> void:
	var flat := Vector3(camera.x, 0.0, camera.z)
	var seen := false
	for hang in _hangs:
		var out := hang.position.normalized()
		if _hangs.size() == 4 and hang.basis.z.dot(out) > 0.0:
			hang.visible = (flat - hang.position).dot(out) > 0.0
		else:
			hang.visible = flat.dot(out) < 18.0 and not (walking and out.x < -0.5)
		seen = seen or hang.visible
	if not seen:
		return
	_tick += 1
	if _tick == 1 or _tick % _every == 0:
		_feed.render_target_update_mode = SubViewport.UPDATE_ONCE
