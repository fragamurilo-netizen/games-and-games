extends Node
## Memória ao navegar no Mundo real (presidente do UFC): as cinco áreas, a mesma ficha 12 vezes
## (não pode crescer), N fichas diferentes (NFICHAS, padrão 80), os caches estáticos e 4 semanas
## viradas em outra thread. Mostra memória estática, camadas do cache de desenho e texturas.
## NFICHAS=80 [ESTILO=2d] xvfb-run -a -s "-screen 0 1400x1400x24" godot --path . --resolution 390x844 --script res://tools/design_shots.gd -- --runner=memoria_fichas_runner
var out_dir := "user://shots"
var prefix := ""
func _ready() -> void:
	_run()
func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame
func _settle() -> void:
	await _frames(6)
	var g := 0
	while Portraits.pending() > 0 and g < 1500:
		await get_tree().process_frame
		g += 1
func _m(tag: String) -> void:
	print("%-28s static %4.0f MB pico %4.0f · cmd_cache %d camadas · tex retratos %.0f MB · objetos %d · tex total %.0f MB" % [tag, OS.get_static_memory_usage()/1048576.0, OS.get_static_memory_peak_usage()/1048576.0, PortraitView._cmd_cache.size(), Portraits._bytes/1048576.0, Performance.get_monitor(Performance.OBJECT_COUNT), Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED)/1048576.0])
func _run() -> void:
	if OS.get_environment("ESTILO") == "2d":
		AppSettings.portrait_style = "2d"
	GameManager.delete_save()
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	await _frames(30)
	await UIManager.screens_ready()
	_m("menu")
	RealWorld.pending = true
	var w := Org.new_career("UFC", "UFC", "USA", Color.RED, Color.BLUE, 20000000, 8, "Las Vegas", "", true)
	GameManager.start_career(w)
	UIManager.goto("hub")
	await _settle()
	_m("inicio")
	for a in ["events", "rankings", "titles", "org"]:
		UIManager.switch_area(a)
		await _settle()
		var s: BaseScreen = UIManager.current()
		if s.scroll() != null:
			for k in 8:
				s.scroll().scroll_vertical += 600
				await _settle()
		_m(a)
	var ids: Array = []
	for div in w.rankings:
		ids.append_array(w.rankings[div])
	for i in 12:
		UIManager.push("fighter", {"id": int(ids[0])})
		await _settle()
		UIManager.back()
		await _settle()
		_m("mesma ficha %d" % i)
	for i in mini(int(OS.get_environment("NFICHAS")) if OS.get_environment("NFICHAS") != "" else 80, ids.size()):
		UIManager.push("fighter", {"id": int(ids[i])})
		await _settle()
		if i % 10 == 9:
			_m("ficha %d" % (i + 1))
		UIManager.back()
	_caches()
	for k in 4:
		await GameManager.advance_week_async()
		await _settle()
	_m("4 semanas")
	print("[fim]")
	get_tree().quit()

func _caches() -> void:
	var list := [["res://scripts/ui/components/portrait_view.gd", ["_cmd_cache", "_alpha_cache", "_detail_cache"]],
		["res://scripts/ui/components/body_view.gd", ["_topology"]],
		["res://scripts/ui/components/team_badge.gd", ["_ufc_cache"]],
		["res://scripts/ui/components/attribute_art.gd", ["_slices", "_plates"]],
		["res://scripts/ui/components/cage_raster_backdrop.gd", ["_images"]],
		["res://scripts/ui/brand/org_look.gd", ["_cache"]], ["res://scripts/ui/brand/game_emblem.gd", ["_cache"]],
		["res://scripts/ui/brand/gym_logo.gd", ["_cache"]], ["res://scripts/ui/brand/belt_art.gd", ["_plates"]],
		["res://scripts/ui/brand/org_marks.gd", ["_cache"]], ["res://scripts/ui/brand/ufc_art.gd", ["_tex"]],
		["res://scripts/ui/brand/org_emblems.gd", ["_cache", "_glyphs"]], ["res://scripts/ui/fight2d/hair_shape.gd", ["_cache", "_bcache"]],
		["res://scripts/ui/ui_kit.gd", ["_icons", "_pill_boxes", "_sized_icons"]], ["res://scripts/ui/title_art_kit.gd", ["_atlas"]],
		["res://scripts/generation/real_photos.gd", ["_modeled", "_merged", "_baked", "_profiles", "_has"]],
		["res://scripts/generation/face_scan.gd", ["_tex"]], ["res://scripts/ui/screens/ufc_roster_screen.gd", ["_fades"]]]
	for e in list:
		var sc: Script = load(e[0])
		for v in e[1]:
			var val = sc.get(v)
			print("   %s.%s = %s" % [e[0].get_file(), v, str(val.size()) if val != null else "null"])
	var a := OS.get_static_memory_usage()
	PortraitView._cmd_cache.clear()
	PortraitView._cmd_cache_order.clear()
	print("   limpar cmd_cache: %.0f MB" % ((a - OS.get_static_memory_usage())/1048576.0))
