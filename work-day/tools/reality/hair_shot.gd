extends Node


const Wardrobe = preload("res://scripts/reality/view/avatar_wardrobe.gd")
const Portrait = preload("res://scripts/reality/view/portrait.gd")
const HM = preload("res://scripts/reality/sim/housemate.gd")


class Studio extends Portrait:
	var turning := false
	var wet := 0.0
	func _place(built: Dictionary) -> void:
		super._place(built)
		var mesh: MeshInstance3D = _body.get_node("esqueleto/malha")
		mesh.set_instance_shader_parameter("coast", Vector4(3.0 + 4.0 * round(wet * 63.0), 0, 0, 0))
		if not turning: return
		var an := Anim.new()
		var sk: Skeleton3D = _body.get_node("esqueleto")
		an.setup(sk, _body.get_meta("j"), int(_now.seed))
		var final := _body.rotation.y
		for t in 24:
			_body.rotation.y = final - 0.96 * (1.0 - smoothstep(0.0, 23.0, t))
			an.hair_step(1.0 / 60.0, wet)
		sk.force_update_all_bone_transforms()


func _ready() -> void:
	var out := "user://fotos"
	var actors := []
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="): out = arg.trim_prefix("--out=")
		if arg.begins_with("--ler="):
			actors = HM.dec(JSON.parse_string(FileAccess.get_file_as_string(arg.trim_prefix("--ler="))))
	DirAccess.make_dir_recursive_absolute(out)
	var studio := Studio.new()
	add_child(studio)
	studio.framing = 1.13
	var rng := RandomNumberGenerator.new()
	rng.seed = 9014
	var cell := Vector2i(335, 373)
	var result := Image.create(cell.x * 4, cell.y * 2, false, Image.FORMAT_RGB8)
	for row in 2:
		var p: Dictionary
		if actors.size() > 2: p = actors[row + 1].duplicate(true)
		else: p = Wardrobe.random_looks("m" if row == 0 else "f", 30 + row * 6, rng)
		p.cabelo = "bro_flow" if row == 0 else "escova_longa"
		p.cabelo_cor = "#6c3c25" if row == 0 else "#794729"
		p.cabeca = ""
		p.mechas_cor = "#b98157" if row == 0 else "#ebbd83"
		p.cabelo_fx = {"tinta": "contorno" if row == 0 else "balayage", "balanco": 0.9, "brilho": 0.74}
		studio.side = deg_to_rad(31 if row == 0 else 42)
		for col in 4:
			studio.turning = col in [1, 2]
			studio.wet = 1.0 if col >= 2 else 0.0
			Portrait.clear_cache()
			var frames := []
			studio.request(p, int(p.semente), cell, func(t: Texture2D) -> void: frames.append(t))
			while frames.is_empty(): await get_tree().process_frame
			var tile: Image = frames[0].get_image()
			if tile.has_mipmaps(): tile.clear_mipmaps()
			tile.convert(Image.FORMAT_RGB8)
			result.blit_rect(tile, Rect2i(Vector2i.ZERO, cell), Vector2i(col, row) * cell)
	var path := out.path_join("balanco.png")
	print(path)
	get_tree().quit(result.save_png(path))
