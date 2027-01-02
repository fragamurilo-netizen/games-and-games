extends SceneTree
## lote.gd -- --parte=i/n --px=320 : desenha o retrato 2D medido de cada atleta e grava malha
const SP := preload("res://scripts/generation/studio_portrait.gd")
const L := preload("res://scripts/ui/fight2d/human_likeness.gd")
func _arg(n: String, o := "") -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % n): return a.substr(n.length() + 3)
	return o
func _initialize() -> void:
	await process_frame
	RealWorld.pending = true
	AppSettings.portrait_style = "realista"
	var w := GameWorld.from_dict(bytes_to_var(FileAccess.get_file_as_bytes("/root/work/mundo.bin")))
	var of := _arg("parte", "0/1").split("/")
	var px := int(_arg("px", "320"))
	var out := _arg("out", "/root/work/r2d/v1")
	var only := _arg("nomes").split(",", false)
	DirAccess.make_dir_recursive_absolute(out)
	var P := root.get_node("Portraits")
	var list: Array = []
	for f: Fighter in w.fighters.values():
		if L.has(OwnStyle.key(f)): list.append(f)
	var info := {}
	var k := -1
	var free: Array = []
	for f: Fighter in list:
		k += 1
		var key := OwnStyle.key(f)
		if (k % int(of[1]) != int(of[0]) and only.is_empty()) or (not only.is_empty() and not key in only): continue
		var spec: Dictionary = P.spec_of(w, f)
		info[key] = {"hs": int(spec.look.get("hs", -9)) if spec.has("look") else -9, "bd": int(spec.look.get("bd", -9)) if spec.has("look") else -9, "scan": spec.get("scan", "")}
		if px == 0 or not spec.has("look"): continue
		spec["scan"] = key
		var params: Dictionary = SP.recipe(spec)
		params.pose = Vector2.ZERO
		if "--nu" in OS.get_cmdline_user_args():
			params.erase("tracos")
		var pages := SP.load_pages(false, params, px)
		var vp := SubViewport.new()
		vp.size = Vector2i(px, px)
		vp.transparent_bg = true
		vp.render_target_update_mode = SubViewport.UPDATE_ONCE
		root.add_child(vp)
		var v: Control = SP.draw_at(px, params, pages)
		vp.add_child(v)
		free.append([key, vp, SP.mesh_of(params), params])
		if free.size() >= 8:
			await _flush(free, out, info)
	await _flush(free, out, info)
	FileAccess.open("%s/info_%s.json" % [out, of[0]], FileAccess.WRITE).store_string(JSON.stringify(info))
	print("fim ", info.size())
	quit()
func _flush(free: Array, out: String, info: Dictionary) -> void:
	await process_frame
	await process_frame
	for r: Array in free:
		(r[1] as SubViewport).get_texture().get_image().save_png("%s/%s.png" % [out, r[0]])
		FileAccess.open("%s/%s.pts" % [out, r[0]], FileAccess.WRITE).store_buffer((r[2] as PackedVector2Array).to_byte_array())
		info[r[0]].merge({"cap": r[3].cap, "b": r[3].whiskers, "parts": [r[3].parts.x, r[3].parts.y, r[3].parts.z, r[3].parts.w], "fuzz": str(r[3].fuzz), "pig": str(r[3].pigment)})
		(r[1] as Node).queue_free()
	free.clear()
