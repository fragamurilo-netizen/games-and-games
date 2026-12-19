extends Node
const Catalog := preload("res://scripts/systems/real_catalog.gd")
var out_dir := ""
var prefix := ""
var fails := 0
func ok(value: bool, msg: String) -> void:
	print(("OK " if value else "FAIL ") + msg)
	if not value: fails += 1
func frames(n := 8) -> void:
	for i in n: await get_tree().process_frame
func press(text: String) -> void:
	var found := false
	for node: Node in UIManager.current().find_children("*", "Button", true, false):
		if node.text.to_lower() == text.to_lower() or node.accessibility_name.to_lower() == text.to_lower():
			node.pressed.emit();found=true;break
	ok(found, "Toque: " + text)
	await frames()
func shot(name: String) -> void:
	await frames()
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out_dir.path_join(name+".png"))
	var page := UIManager.current()
	var readable := true
	for node: Node in page.find_children("*", "Label", true, false):
		if node.text.contains("academia_base") or node.text.contains("atual_no_recorte"):
			readable = false
	ok(readable, "rótulos legíveis: " + name)
	ok(page.scroll().get_child(0).get_combined_minimum_size().x <= page.scroll().size.x + 3, "sem overflow: " + name)
func _ready() -> void:
	if not OS.get_user_data_dir().contains("cage351"):
		push_error("Requer user dir descartável cage351");get_tree().quit(1);return
	var args := OS.get_cmdline_user_args()
	var role := "org" if "--org" in args else "manager"
	var path := ""
	for arg: String in args:
		if arg.begins_with("--fixture="):path=arg.trim_prefix("--fixture=")
	var w := GameWorld.from_dict(JSON.parse_string(FileAccess.get_file_as_string(path)))
	RealWorld.sync(w)
	AppSettings.intro=false
	AppSettings.reduce_motion=true
	I18n.apply("pt")
	add_sibling(load("res://scenes/main.tscn").instantiate())
	await frames()
	GameManager.start_career(w)
	await frames()
	for theme: String in ["claro", "escuro"]:
		AppSettings.appearance=theme
		get_tree().root.size=Vector2i(320 if theme=="claro" else 390,844)
		UIManager.goto("history")
		await frames()
		await press("Arquivo do MMA e academias")
		ok(UIManager.current().screen_name == "real_catalog", "rota História->Arquivo " + role)
		var field: LineEdit = UIManager.current().find_children("*","LineEdit",true,false)[0]

		for entry: Array in [["Masanori Kanehara", "masanori-kanehara"], ["Miyuu Yamamoto", "miyuu-yamamoto"]]:
			UIManager.goto("real_catalog")
			await frames()
			field=UIManager.current().find_children("*","LineEdit",true,false)[0]
			field.text=entry[0];field.text_changed.emit(entry[0])
			await frames()
			await press(entry[0])
			await shot(role+"-"+theme+"-"+entry[1])
			var action_count := 0
			for node: Node in UIManager.current().find_children("*", "Button", true, false):
				if node.text.to_lower() == "abrir ficha na carreira": action_count+=1
			ok(action_count == 0, "consulta não cria Fighter: " + entry[0] + " " + role)
		UIManager.goto("real_catalog")
		await frames()
		field=UIManager.current().find_children("*","LineEdit",true,false)[0]
		field.text="Mizugaki";field.text_changed.emit("Mizugaki")
		await frames()
		await press("Takeya Mizugaki")
		await shot(role+"-"+theme+"-mizugaki")
		await press("Abrir ficha na carreira")
		ok(UIManager.current().screen_name == "fighter", "Mizugaki abre identidade histórica " + role)
		UIManager.goto("real_catalog", {"athlete": "masanori-kanehara"})
		await frames()
		await press(Catalog.team_name("reversal-gym-tachikawa-alpha"))
		await shot(role+"-"+theme+"-alpha")
		await press("Masanori Kanehara")
		ok(UIManager.current().screen_name == "real_catalog", "academia volta à pessoa correta " + role)
		# Consultar as fontes não pode gravar nem mudar contrato/recorde/equipe do save.
		var before := JSON.stringify(w.to_dict())
		var rev := GameManager.rev
		UIManager.push("real_catalog", {"athlete":"jose-aldo"})
		await shot(role+"-"+theme+"-aldo")
		ok(before == JSON.stringify(w.to_dict()) and rev == GameManager.rev, "arquivo só leitura " + role)
	print("UI CATALOGO FAILS=",fails)
	get_tree().quit(1 if fails else 0)
