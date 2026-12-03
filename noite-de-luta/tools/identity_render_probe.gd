extends SceneTree
## Mede a montagem CPU e o cache real de texturas; não mede combate nem celular.
var output := "build/visual-1.16/desempenho.json"
var portraits: Node
var roster_path := "res://imagens/1.16.0/visual/atletas.json"

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			output = arg.substr(6)
		if arg.begins_with("--roster="):
			roster_path = arg.substr(9)
	call_deferred("_run")

func _stats(values: Array) -> Dictionary:
	var sorted := values.duplicate()
	sorted.sort()
	var total := 0.0
	for value: float in values:
		total += value
	return {"n":values.size(),"total_ms":total,"media_ms":total/values.size(),
		"p50_ms":sorted[values.size()/2],"p95_ms":sorted[ceili(values.size()*0.95)-1]}

func _run() -> void:
	portraits = root.get_node("Portraits")
	OS.low_processor_usage_mode = false
	var roster: Array = JSON.parse_string(FileAccess.get_file_as_string(roster_path))
	var w := GameWorld.new()
	var original_rng := w.rng.state
	var specs: Array = []
	for entry: Dictionary in roster:
		var f := Fighter.from_dict(entry)
		var spec: Dictionary = portraits.spec_of(w,f)
		spec.temp = true
		specs.append(spec)
	var specs_before := JSON.stringify(specs)
	var report := {"godot":Engine.get_version_info().string,"cpu":OS.get_processor_name(),
		"renderizador":RenderingServer.get_video_adapter_name(),"cache_version":portraits.VERSION,
		"atletas":roster.size(),"montagem":{},"celular_fisico":false}
	for side: int in [64,112,220]:
		var elapsed: Array = []
		for spec: Dictionary in specs:
			var view := PortraitView.new()
			view.size = Vector2(side,side)
			view.stage = false
			view.gear_color = spec.gear
			view.gear_trim = spec.trim
			view.set_face(spec.seed,spec.eth,spec.age,spec.look)
			var start := Time.get_ticks_usec()
			var layers := view.build_layers()
			elapsed.append((Time.get_ticks_usec()-start)/1000.0)
			assert(not layers.is_empty())
			view.free()
			await process_frame
		report.montagem[str(side)] = _stats(elapsed)
		print("MONTAGEM ",side,"px ",report.montagem[str(side)])
	var keys: Array = []
	var start := Time.get_ticks_usec()
	var made_before: int = portraits.made
	for spec: Dictionary in specs:
		keys.append(portraits.want(spec,220))
	while portraits.pending()>0:
		await process_frame
	report["cache_frio_40_ms"] = (Time.get_ticks_usec()-start)/1000.0
	report["texturas_geradas"] = portraits.made-made_before
	var made: int = portraits.made
	start = Time.get_ticks_usec()
	for repeat in 100:
		for i in specs.size():
			assert(portraits.want(specs[i],220)==keys[i])
			assert(portraits.texture(keys[i])!=null)
	report["reuso_4000_ms"] = (Time.get_ticks_usec()-start)/1000.0
	report["reuso_novas_texturas"] = portraits.made-made
	assert(portraits.made==made and portraits.pending()==0)
	assert(w.rng.state==original_rng)
	assert(JSON.stringify(specs)==specs_before)
	FileAccess.open(output,FileAccess.WRITE).store_string(JSON.stringify(report,"\t"))
	print("RENDER/CACHE OK ",JSON.stringify(report))
	quit()
