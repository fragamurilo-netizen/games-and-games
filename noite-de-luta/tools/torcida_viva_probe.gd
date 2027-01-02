extends SceneTree
## Torcida em 3D: as malhas cabem no celular, ninguém se desmancha em nenhuma das 16 ações, cada nível de imagem
## põe a quantidade certa de gente, e a luz e a reação das figuras de trás chegam nela.
##   godot --headless --path . --script res://tools/torcida_viva_probe.gd

## De perto para longe. A primeira só vai na grade do corredor, a um braço da câmera; cadeira e mesa do celular começam na segunda.
const MOST := [1600, 660, 350]

var _bad := 0
var _seen := 0


func _ok(good: bool, what: String) -> void:
	_seen += 1
	if not good:
		_bad += 1
		printerr("FALHA: ", what)


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var kit := CrowdPeople.pack(false)
	_ok(not kit.is_empty(), "o arquivo da torcida abre")
	if kit.is_empty():
		quit(1)
		return
	var moves: Image = (kit.moves as ImageTexture).get_image()
	var bones := int(kit.bones)
	var frames := int(kit.frames)
	var clips := (moves.get_height() - 1) / (frames + 1)
	_ok(clips == 16, "são 16 ações (%d)" % clips)
	_ok(moves.get_width() == bones * 2 * (kit.meshes[0] as Array).size(), "a tabela tem uma coluna por osso")
	_ok((kit.people as Texture2D).get_width() <= 2048, "a folha de fotos cabe em qualquer celular")
	for level in (kit.meshes as Array).size():
		for who in (kit.meshes[level] as Array).size():
			_person(kit.meshes[level][who], moves, bones, frames, clips, level, who)
	await _arena()
	print("Torcida em 3D — %d verificações, %d falhas." % [_seen, _bad])
	quit(int(_bad > 0))


func _person(mesh: ArrayMesh, moves: Image, bones: int, frames: int, clips: int, level: int, who: int) -> void:
	var tag := "malha %d, pessoa %d" % [level, who]
	var a := mesh.surface_get_arrays(0)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var grip: PackedFloat32Array = a[Mesh.ARRAY_CUSTOM0]
	var hang: PackedFloat32Array = a[Mesh.ARRAY_CUSTOM1]
	var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
	_ok(idx.size() / 3 <= MOST[level], "%s: %d triângulos" % [tag, idx.size() / 3])
	var flesh := PackedInt32Array()
	var good := true
	for i in v.size():
		var sum := hang[i * 4] + hang[i * 4 + 1] + hang[i * 4 + 2]
		if uv[i].x < -4.0:
			good = good and sum < 0.001
			continue
		good = good and absf(sum - 1.0) < 0.01 and int(grip[i * 4 + 3]) == who
		if uv[i].x > -0.25:
			flesh.append(i)
			good = good and uv[i].x <= 1.0 and uv[i].y >= 0.0 and uv[i].y <= 1.0
	_ok(good, tag + ": pesos, ossos e fotos no lugar")
	# Comprimento de cada triângulo antes e depois: a pele não pode rasgar nem virar espeto.
	var rest := 0.0
	for k in range(0, idx.size(), 3):
		rest = maxf(rest, v[idx[k]].distance_to(v[idx[k + 1]]))
	for clip in clips:
		var low := INF
		var high := -INF
		var far := 0.0
		var torn := 0.0
		for frame: int in [0, frames / 3, frames * 2 / 3, frames]:
			var row := 1 + clip * (frames + 1) + frame
			var now := {}
			for i in flesh:
				var p := Vector3.ZERO
				for k in 3:
					var w := hang[i * 4 + k]
					if w < 0.004:
						continue
					var col := (who * bones + int(grip[i * 4 + k])) * 2
					var q := moves.get_pixel(col, row)
					var o := moves.get_pixel(col + 1, row)
					var c := moves.get_pixel(col, 0)
					p += w * (Vector3(o.r, o.g, o.b) + Quaternion(q.r, q.g, q.b, q.a).normalized() * (v[i] - Vector3(c.r, c.g, c.b)))
				now[i] = p
				low = minf(low, p.y)
				high = maxf(high, p.y)
				far = maxf(far, Vector2(p.x, p.z).length())
			for k in range(0, idx.size(), 3):
				if now.has(idx[k]) and now.has(idx[k + 1]):
					torn = maxf(torn, now[idx[k]].distance_to(now[idx[k + 1]]))
		var sitting := clip in [0, 1, 2, 15]
		_ok(low > -0.45 and low < 0.6, "%s, ação %d: pé no chão (%.2f)" % [tag, clip, low])
		_ok(high > (4.4 if sitting else 6.6) and high < (8.0 if sitting else 12.4), "%s, ação %d: altura (%.2f)" % [tag, clip, high])
		_ok(far < 4.2, "%s, ação %d: cabe no lugar (%.2f)" % [tag, clip, far])
		_ok(torn < rest * 2.2 + 0.4, "%s, ação %d: pele inteira (%.2f de %.2f)" % [tag, clip, torn, rest])


func _arena() -> void:
	var was := AppSettings.fight_quality
	var phone := GraphicsOptions.handheld()
	var kept: Dictionary = GraphicsOptions._mine[phone].duplicate()
	GraphicsOptions._mine[phone].clear()
	root.size = Vector2i(640, 360)
	RenderingServer.render_loop_enabled = false
	var heads := []
	for level in 4:
		AppSettings.fight_quality = level
		GraphicsOptions._mine[phone]["torcida"] = level
		GraphicsOptions.rev += 1
		var bench := FightBench.new()
		root.add_child(bench)
		bench.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		await bench.meet()
		bench.mount("trocacao")
		for i in 3:
			bench.advance()
			await process_frame
		var view := bench.view
		var count := 0
		if view._people != null:
			for node in view._people.nodes:
				count += node.multimesh.instance_count
			for key: StringName in [&"reaction", &"house", &"spill"]:
				_ok(view._people.mat.get_shader_parameter(key) == view._fans.get_shader_parameter(key), "nível %d: %s chega na torcida em 3D" % [level, key])
			_ok(view._people.nodes.size() <= 96, "nível %d: %d desenhos" % [level, view._people.nodes.size()])
		heads.append(count)
		bench.queue_free()
		await process_frame
	_ok(heads[0] == 0, "no nível Baixo a torcida fica só com as figuras")
	_ok(heads[1] >= 60 and heads[1] < heads[2] and heads[2] < heads[3], "cada nível põe mais gente: %s" % [heads])
	GraphicsOptions._mine[phone] = kept
	GraphicsOptions.rev += 1
	AppSettings.fight_quality = was
