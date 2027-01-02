extends SceneTree
## Cada régua do criador de personagem nas duas pontas e no meio, no corpo 3D do jogo: uma tira por régua com
## frente, lado e costas (corpo) ou frente, três quartos e perfil (rosto). É a prova de que a faixa não deforma.
## xvfb-run -a -s "-screen 0 800x600x24" godot --audio-driver Dummy --path . --script res://tools/reguas_sheet.gd -- --out=DIR
##   [--sexo=m|f] [--parte=corpo|rosto] [--grupo=Braços,Pernas] [--so=ombros,braco] [--par=ombros:1,cintura:-1;...] [--peso=77] [--retrato=0]
##   --prontos: os corpos prontos da Oficina daquele sexo, de frente, de lado e de costas

const Studio := preload("res://scripts/ui/fight2d/athlete_studio_3d.gd")
## Onde a câmera olha e quantos decímetros cabem na altura, por grupo.
const FRAMES := {"Proporções": [8.9, 20.5], "Ombros e peito": [13.0, 8.6], "Cintura e quadril": [10.2, 7.4], "Braços": [11.6, 9.4], "Pernas": [4.9, 10.8], "Pele": [10.4, 13.0], "Mãos e pés": [4.0, 9.0]}
const HEAD := [15.9, 3.1]
const CELL := Vector2i(230, 330)

var _view: SubViewport
var _cam: Camera3D
var _lamps: Node3D
var _world: GameWorld


func _arg(k: String, d: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % k):
			return a.substr(k.length() + 3)
	return d


func _initialize() -> void:
	OS.low_processor_usage_mode = false
	AppSettings.fight_quality = int(_arg("qualidade", "1"))
	var out := _arg("out", "/tmp/reguas")
	DirAccess.make_dir_recursive_absolute(out)
	var fem := _arg("sexo", "m") == "f"
	_world = GameWorld.new()
	_world.rng.seed = int(_arg("semente", "11"))
	var f := FighterGenerator.make(_world, _arg("div", "F57" if fem else "M77"), 78.0, 0, false, "BRA")
	# Pele clara e sem desenho: a forma aparece.
	for pair: Array in [["sk", 2.2], ["tt", 0], ["chest_hair", 0.0], ["bd", 0]]:
		f.look[pair[0]] = pair[1]
	f.look.erase("ink")
	_view = SubViewport.new()
	_view.size = CELL
	_view.own_world_3d = true
	_view.msaa_3d = Viewport.MSAA_4X
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_view)
	_cam = Camera3D.new()
	_view.add_child(_cam)
	_lamps = Studio.lighting(_view, _cam)
	_shoot.call_deferred(f, out)


func _shoot(f: Fighter, out: String) -> void:
	var part := Sculpt.BODY if _arg("parte", "corpo") == "corpo" else Sculpt.FACE
	if _arg("retrato", "1") == "1" and part == Sculpt.FACE:
		await _portrait(f)
	var only := _arg("so", "").split(",", false)
	var groups := _arg("grupo", "").split(",", false)
	var jobs := []
	if "--prontos" in OS.get_cmdline_user_args():
		await _ready_bodies(f, only, out)
		return
	for pair: String in _arg("par", "").split(";", false):
		var rule := {}
		for it: String in pair.split(","):
			rule[it.get_slice(":", 0)] = float(it.get_slice(":", 1))
		jobs.append([pair.replace(":", "").replace(",", "_"), "Proporções", [{}, rule]])
	if jobs.is_empty():
		for row: Array in Sculpt.rows(part):
			if (only.is_empty() or row[0] in only) and (groups.is_empty() or row[2] in groups):
				jobs.append([row[0], row[2], [{row[0]: -1.0}, {}, {row[0]: 1.0}]])
	var plain := {}
	for job: Array in jobs:
		var strip: Image
		var cells: Array = job[2]
		for n in cells.size():
			var rule: Dictionary = cells[n]
			var frame: Array = HEAD if part == Sculpt.FACE else FRAMES[job[1]]
			var shots: Array = plain.get(job[1], []) if rule.is_empty() else []
			if shots.is_empty():
				var who := Workshop.double_of(f)
				if not rule.is_empty():
					who.look[part] = rule
				if part == Sculpt.FACE and _arg("retrato", "1") == "1":
					await _portrait(who)
				shots = await _three(who, frame, part == Sculpt.FACE)
				if rule.is_empty():
					plain[job[1]] = shots
			for k in shots.size():
				if strip == null:
					strip = Image.create_empty(CELL.x * shots.size() * cells.size(), CELL.y, false, Image.FORMAT_RGBA8)
				strip.blit_rect(shots[k], Rect2i(Vector2i.ZERO, CELL), Vector2i((n * shots.size() + k) * CELL.x, 0))
		strip.save_png(out.path_join("%s.png" % job[0]))
	print("tiras: ", jobs.size())
	quit()


func _ready_bodies(f: Fighter, only: PackedStringArray, out: String) -> void:
	var count := 0
	for p: Array in BodyDesign.presets():
		if p[2].sexo != f.sex or (not only.is_empty() and not p[0] in only):
			continue
		var who := Workshop.double_of(f)
		BodyDesign.put_on(who, p[2])
		var shots := await _three(who, FRAMES["Proporções"], false)
		var strip := Image.create_empty(CELL.x * shots.size(), CELL.y, false, Image.FORMAT_RGBA8)
		for k in shots.size():
			strip.blit_rect(shots[k], Rect2i(Vector2i.ZERO, CELL), Vector2i(k * CELL.x, 0))
		strip.save_png(out.path_join("%s.png" % p[0]))
		count += 1
	print("corpos: ", count)
	quit()


func _portrait(f: Fighter) -> void:
	var start := Time.get_ticks_msec()
	while not HumanPortrait.ensure(f, _world) and Time.get_ticks_msec() - start < 20000:
		await process_frame


func _three(f: Fighter, frame: Array, head: bool) -> Array:
	var model: Node3D = Studio.build(_world, f, _view)
	var body: Human3D = model.get_meta("body")
	var k := model.scale.y * body.unit
	var out := []
	var tall := float(frame[1]) * k
	var target := Vector3(0.0, model.position.y + float(frame[0]) * k, 0.0)
	if head:
		target.y = model.get_meta("eye_height") - 0.30 * k
		target.x += 0.55 * k
	_cam.fov = 13.0
	_cam.current = true
	for angle: float in ([0.0, 0.75, PI * 0.5] if head else [0.0, PI * 0.5, PI]):
		_lamps.rotation.y = -angle
		_cam.look_at_from_position(target + Vector3(cos(angle), 0.04, sin(angle)).normalized() * (tall * 0.5 / tan(deg_to_rad(_cam.fov) * 0.5)), target)
		await process_frame
		await RenderingServer.frame_post_draw
		var img := _view.get_texture().get_image()
		img.convert(Image.FORMAT_RGBA8)
		out.append(img)
	_view.remove_child(model)
	model.queue_free()
	return out
