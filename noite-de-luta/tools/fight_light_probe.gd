extends "res://tools/impact_sequence_probe.gd"
## godot --headless --script res://tools/fight_light_probe.gd
## Para a tomada dupla, use vídeo, --resolution 864x544 e
## -- --gallery=/tmp/luz --ultra. Salva uma imagem por quadro (60 Hz).
## As duas imagens vêm do mesmo avanço dos lutadores fictícios.

var _frames := 0
var _resting := 0
var _rolls := 0
var _travels := 0
var _last := {}
var _calls := 0
var _peak_fill := 0.0


func _check_framing(f: Dictionary) -> void:
	var viewport := Rect2(Vector2.ZERO,Vector2(arena._vp.size))
	var top := INF
	var bottom := -INF
	for key: String in FightView3D.FRAME_RADII:
		var point: Vector3 = f[key]
		var screen := arena._cam.unproject_position(point)
		if arena._cam.is_position_behind(point) or not viewport.has_point(screen):
			errors += 1
		if key == "frame_head":
			top = screen.y
		if key.ends_with("_foot"):
			bottom = maxf(bottom,screen.y)
	_peak_fill = maxf(_peak_fill,(bottom-top)/viewport.size.y)


func _check_light(f: Dictionary) -> void:
	var mat: ShaderMaterial = f.surface
	for key: StringName in [&"fist_a",&"fist_b"]:
		var point: Vector3 = mat.get_shader_parameter(key)
		if not point.is_finite() or point.is_zero_approx():
			errors += 1
		var grip := str(f.rig.get_instance_id())+key
		if _last.has(grip) and point.distance_to(_last[grip]) > 0.015:
			_travels += 1
		_last[grip] = point
	for decal: Sprite3D in [f.nl_contact,f.fl_contact]:
		if not decal.visible:
			continue
		if not decal.transform.is_finite() or not is_equal_approx(decal.position.y,0.048) or decal.modulate.a > 0.8:
			errors += 1
		var span := decal.scale.x / float(f.rig.height_k)
		if span > 1.6:
			_resting += 1
		if span < 1.2:
			_rolls += 1


func _write_pair() -> void:
	var spatial := arena._vp.get_texture().get_image()
	var lateral := root.get_texture().get_image()
	spatial.resize(lateral.get_width(),lateral.get_height(),Image.INTERPOLATE_LANCZOS)
	spatial.convert(lateral.get_format())
	var extent := lateral.get_size()
	var pair := Image.create(extent.x,extent.y*2,false,lateral.get_format())
	pair.blit_rect(spatial,Rect2i(Vector2i.ZERO,extent),Vector2i.ZERO)
	pair.blit_rect(lateral,Rect2i(Vector2i.ZERO,extent),Vector2i(0,extent.y))
	if pair.save_png(gallery.path_join("%03d.png" % _frames)) != OK:
		errors += 1
	_calls = maxi(_calls,int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)))


func _run() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg == "--ultra":
			AppSettings.fight_quality = FightView3D.FightQuality.ULTRA
		if arg.begins_with("--gallery="):
			gallery = arg.trim_prefix("--gallery=")
			root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	if gallery != "":
		if DisplayServer.get_name()=="headless" or DirAccess.make_dir_recursive_absolute(gallery)!=OK:
			quit(1)
			return
	var w := GameWorld.new()
	w.rng.seed = 5
	var a := FighterGenerator.make(w,"M77",70,0,false,"BRA")
	var b := FighterGenerator.make(w,"M77",70,0,false,"USA")
	a.base = "boxe"
	b.base = "muay_thai"
	stage = FightStage2D.new()
	stage.setup(w,a,b)
	arena = FightView3D.new()
	arena.setup(stage)
	root.add_child(arena)
	arena.size = Vector2(root.size) if gallery != "" else Vector2(540,360)
	stage.set_process(false)
	arena.set_process(false)
	if gallery != "":
		arena._vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		arena._hud.visible = false
		for child in arena.get_children():
			if child is TextureRect:
				child.visible = false
		stage.set_spatial_view(false)
		await process_frame
	for frame in 60:
		stage._process(DT)
	for i in STEPS.size():
		var beat := {"r":1,"t":11.5+i,"type":"golpe","pos":"solto","top":-1,"g":"","cage":false,
			"dist":1,"hit":i!=0,"quality":0.82,"dmg":0.0 if i==0 else 0.51,
			"winded":[0.22,0.6],"sting":[0.07,0.12],"impact_kind":"clean"}
		beat.merge(STEPS[i],true)
		stage.add_beat(beat)
	var rng := w.rng.state
	for i in 180:
		stage._process(DT)
		arena._process(DT)
		if stage.motion_cue().get("type") == "golpe":
			for actor: Dictionary in arena._figs:
				_check_light(actor)
				_check_framing(actor)
			if gallery != "":
				await RenderingServer.frame_post_draw
				_write_pair()
			_frames += 1
		if stage.idle():
			break
	print("Altura máxima do centro da cabeça ao apoio = %.1f%%" % (_peak_fill*100.0))
	if _peak_fill < 0.65 or w.rng.state != rng or _resting == 0 or _rolls == 0 or _travels == 0:
		errors += 1
	print("quadros=%d sola=%d pivô=%d guarda=%d chamadas_máx=%d falhas=%d" % [_frames,_resting,_rolls,_travels,_calls,errors])
	arena.free()
	quit(1 if errors else 0)
