extends Node
## Catálogo de corpos sem cabeça, para conferir o encaixe das duas poses.
## godot -s res://tools/design_shots.gd -- --runner=body_catalog_runner --out=/tmp/corpos [--full]
const Pose := preload("res://scripts/ui/components/studio_pose.gd")
const TONES := ["edbfa2","d8a17c","bd825c","975e41","754531","502d23"]
const KITS := ["d43e34","2466d9","19855a","d7a22c","ebebeb","7748b1"]
const SIDE := 320
var out_dir := "/tmp/corpos"
var charts := []
var materials := []
var vp: SubViewport


func _ready() -> void:
	var shapes := {}
	for i in Pose.PROFILE_COUNT:
		var dims := Pose.physique(i, Vector4(1, 1, 1, 0), Vector4.ZERO, Vector4(1, 0, 0, 0))
		var key := Vector4(dims.build.x, dims.build.y, dims.build.z, dims.shape.y)
		shapes[key] = true
	for path: String in Pose.ATLAS + Pose.ALTERNATES:
		var tex := load(path) as Texture2D
		if tex == null or tex.get_size() != Vector2(1254, 1254):
			push_error(path)
			get_tree().quit(1)
			return
		charts.append(tex)
	print("Estruturas distintas com peso, pele, pose e uniforme fixos · ", shapes.size())
	if shapes.size() != Pose.PROFILE_COUNT:
		get_tree().quit(1)
		return
	if DisplayServer.get_name() == "headless":
		get_tree().quit()
		return
	DirAccess.make_dir_recursive_absolute(out_dir)
	# A mesma função de amostragem do jogo sem fundo, rosto ou degradê.
	# A gravação em WebP exige alfa reto, não pré-multiplicado.
	var shader := Shader.new()
	shader.code = Pose.ShaderPose.code.get_slice("void fragment()", 0).replace("blend_premul_alpha", "blend_disabled") + """
	void fragment() {
		vec2 p = vec2((UV.x - 0.5) * crop.x, UV.y * crop.y + 5.0);
		vec4 body = body_at(p);
		COLOR = vec4(body.rgb / max(0.001, body.a), body.a);
	}"""
	vp = SubViewport.new()
	vp.size = Vector2i.ONE * SIDE * 4
	vp.transparent_bg = true
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(vp)
	for i in 16:
		var cell := ColorRect.new()
		cell.position = Vector2(i % 4, floori(i / 4.0)) * SIDE
		cell.size = Vector2.ONE * SIDE
		var mat := ShaderMaterial.new()
		mat.shader = shader
		cell.material = mat
		materials.append(mat)
		vp.add_child(cell)
	for page in 2:
		for j in 4:
			_sheet(j, page * 4 + j, [2, 0, 5, 3][j], (j * 2 + page) % 6, 89 + j * 301 + page)
		var preview := await _render()
		if preview.save_png(out_dir.path_join("serie-%d.png" % page)) != OK:
			get_tree().quit(1)
			return
	if "--full" in OS.get_cmdline_user_args():
		var success := await _catalog()
		get_tree().quit(0 if success else 1)
		return
	get_tree().quit()


func _render() -> Image:
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	return vp.get_texture().get_image()


@warning_ignore("integer_division")
func _sheet(tile: int, chart: int, weight: int, tone: int, idx: int) -> void:
	var plate := chart % 4
	var frame := weight / 5.0 - 0.5
	var base := Vector4(0.987 + frame * 0.115, 0.983 + frame * 0.156, 1.0, 0.011)
	if chart == 6:
		base.x *= 0.926
		base.y *= 0.956
	var dims := Pose.physique(idx, base, Vector4(0, 0.128 * frame, 0.106 * frame, 0), Vector4(1.0 + frame * 0.093, 0, 0, 0))
	for q in 4:
		var female := q / 2
		var neck: Vector2 = Pose.NECK[chart][q]
		var mat: ShaderMaterial = materials[(tile / 2 * 2 + female) * 4 + tile % 2 * 2 + q % 2]
		var values := {"bodies":charts[chart], "plate":plate, "rashguard":chart == 7,
			"divider_shift":Pose.DIVIDER_SHIFT[chart], "quadrant":Vector2(q % 2, female), "collar":Vector4(0.75, neck.y / 265.0, neck.x, neck.y),
			"crop":Vector4(716 * dims.build.z, 603 * dims.build.z, 0, 265), "stance":Vector4(1, 0, 0, 0),
			"reference":Pose._rgb(Color(Pose.BASE[chart][female])), "pigment":Pose._rgb(Color(TONES[tone])),
			"build":dims.build, "trunk":dims.trunk, "shape":dims.shape, "dermis":Vector4(0.55, 0.22 + frame * 0.3, 0.19, idx),
			"piping":Pose._rgb(Color(KITS[(idx * 7 + weight) % 6])), "garment":Vector3(0.086,0.093,0.115),
			"shorts_cut":Vector4(0.8,0,0,0)}
		for name_: String in values:
			mat.set_shader_parameter(name_, values[name_])


@warning_ignore("integer_division")
func _catalog() -> bool:
	var fixed_weight := -1
	var fixed_tone := -1
	for arg in OS.get_cmdline_user_args():
		if not (arg.begins_with("--peso=") or arg.begins_with("--pele=")):
			continue
		var value := arg.get_slice("=", 1)
		if not value.is_valid_int() or int(value) < 1 or int(value) > 6:
			push_error("Escolha de 1 a 6 para peso e pele.")
			return false
		if arg.begins_with("--peso="):
			fixed_weight = int(value) - 1
		else:
			fixed_tone = int(value) - 1
	var index := FileAccess.open(out_dir.path_join("catalogo.csv"), FileAccess.WRITE)
	if index == null:
		push_error("Não foi possível gravar catalogo.csv em " + out_dir)
		return false
	index.store_line("arquivo,prancha,peso_relativo_1_a_6,pele_hex,ombros,cintura,tronco,bracos")
	var checksums := {}
	for first in range(0, Pose.PROFILE_COUNT, 4):
		for j in 4:
			var i := first + j
			var w := fixed_weight if fixed_weight >= 0 else (i / 6 + i / 216) % 6
			var tone := fixed_tone if fixed_tone >= 0 else (i + i / 36) % 6
			var chart: int = [[0,5,1,5],[5,0,3,1],[0,7,1,4],[3,1,4,7],[2,4,3,1],[6,2,6,3]][w][(i / 36 + i / 216 + i) % 4]
			_sheet(j, chart, w, tone, i)
			index.store_line("%04d.webp,%s,%d,%s,%d,%d,%d,%d" % [i, charts[chart].resource_path.get_file(), w + 1, TONES[tone], i % 6, i / 6 % 6, i / 36 % 6, i / 216 % 6])
		var atlas := await _render()
		for j in 4:
			var rect := Rect2i(Vector2i(j % 2, j / 2) * SIDE * 2, Vector2i.ONE * SIDE * 2)
			var img := atlas.get_region(rect)
			var path := out_dir.path_join("%04d.webp" % (first + j))
			if img.save_webp(path, true, 0.91) != OK or img.get_used_rect().size.y < SIDE:
				push_error(path)
				return false
			checksums[FileAccess.get_sha256(path)] = true
		if first % 100 == 0:
			print("Pranchas · ", first + 4)
	index.close()
	print("Pranchas diferentes · ", checksums.size())
	return checksums.size() == Pose.PROFILE_COUNT
