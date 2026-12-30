extends Node
## Folha de rostos gerados, como a ficha os mostra. Serve para olhar naturalidade e repetição.
## xvfb-run -a -s "-screen 0 2000x1400x24" godot --path . --resolution 1980x1320 \
##   --script res://tools/design_shots.gd -- --runner=rostos_folha_runner --out=/tmp/rostos [--fem] [--seed=N] [--pula=N] [--px=330] [--ufc] [--dupla]
## `--pula` salta os primeiros atletas, `--save=ARQ` usa uma carreira salva e `--nome` escreve quem é.
## `--dupla` mostra só os rostos feitos de duas pessoas.

const PersonCast := preload("res://scripts/generation/person_cast.gd")

var out_dir := "/tmp/rostos"
var prefix := ""


func _ready() -> void:
	_run()


func _opt(key: String, fallback: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % key):
			return a.substr(key.length() + 3)
	return fallback


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var fem := "--fem" in args
	var px := int(_opt("px", "330"))
	var skip := int(_opt("pula", "0"))
	var save := _opt("save", "")
	var w: GameWorld
	if save.is_empty():
		w = WorldGenerator.generate(int(_opt("seed", "2027")))
	else:
		w = GameWorld.from_dict(JSON.parse_string(FileAccess.get_file_as_string(save)))
	GameManager.world = w
	get_tree().root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	for i in 3:
		await get_tree().process_frame
	var area := get_tree().root.size
	var bg := ColorRect.new()
	bg.color = Color("#1b1c20")
	bg.size = area
	get_tree().root.add_child(bg)
	var pool: Array = w.fighters.values().filter(func(f: Fighter) -> bool:
		return f.is_female() == fem and not f.retired and f.is_pro() and not RealPhotos.has_photo(f, w) and Portraits.spec_of(w, f).get("procedural", false))
	if "--dupla" in args:
		pool = pool.filter(func(f: Fighter) -> bool: return PersonCast.second_of(int(f.look.get(PersonCast.FIELD, -1))) >= 0)
	pool.sort_custom(func(a: Fighter, b: Fighter) -> bool: return hash(a.id) < hash(b.id))
	var cols := int(area.x / float(px))
	var rows := int(area.y / float(px))
	for i in mini(cols * rows, pool.size() - skip):
		var f: Fighter = pool[i + skip]
		var spec := Portraits.spec_of(w, f)
		spec["studio"] = true
		spec.look = (spec.look as Dictionary).duplicate()
		spec.look["studio_pose"] = true
		var p := Portrait.new()
		p.position = Vector2((i % cols) * px, (i / cols) * px)
		p.size = Vector2(px - 6, px - 6)
		bg.add_child(p)
		p.setup(spec, px - 6)
		if "--nome" in args:
			var t := Label.new()
			t.text = "%s · %d · %s" % [f.display_name(), w.age_of(f), f.nation]
			t.position = p.position + Vector2(24, 2)
			t.add_theme_font_size_override(&"font_size", 13)
			bg.add_child(t)
	var t0 := Time.get_ticks_msec()
	while Portraits.pending() > 0 and Time.get_ticks_msec() - t0 < 200000:
		await get_tree().process_frame
	for i in 6:
		await get_tree().process_frame
	DirAccess.make_dir_recursive_absolute(out_dir)
	var path := out_dir.path_join("%srostos_%s.png" % [prefix, "f" if fem else "m"])
	get_tree().root.get_texture().get_image().save_png(path)
	print("ok ", path, " ", pool.size(), " gerados")
	get_tree().quit()
