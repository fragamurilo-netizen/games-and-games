extends Node
## Capturas do editor com os atletas fictícios da sonda.
## godot --path . --resolution 390x844 --script res://tools/design_shots.gd -- --runner=career_editor_shots_runner --out=/tmp/editor

const Sample := preload("res://tools/career_editor_probe.gd")
var out_dir := "user://shots"
var prefix := ""


func _shot(slug: String) -> void:
	for i in 10:
		await get_tree().process_frame
	var n := 0
	while Portraits.pending() > 0 and n < 480:
		await get_tree().process_frame
		n += 1
	for i in 16:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var result := get_viewport().get_texture().get_image().save_png("%s/%s%s.png" % [out_dir, prefix, slug])
	print("[editor] ", slug, " ", result)


func _ready() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	for i in 8:
		await get_tree().process_frame
	var w := Sample.scene_world()
	GameManager.world = w
	w.tut = {"on": false, "tips_on": false, "skipped": true}
	var b: Bout = w.bouts.values()[0]
	UIManager.goto("settings")
	UIManager.push("career_editor")
	await _shot("01_editor")
	UIManager.current().call("_open", "fighter", b.a)
	await _shot("02_ficha")
	UIManager.push("career_editor", {"fighter": b.a, "tab": "estilo"})
	await _shot("03_estilo")
	UIManager.push("career_editor", {"fighter": b.a, "tab": "atributos"})
	var values: Dictionary = UIManager.current().get("_edit")
	values.draft.defesa = 92
	values.draft.maos = 95
	UIManager.current().refresh()
	await _shot("04_atributos")
	UIManager.push("career_editor", {"fighter": b.a, "tab": "valor"})
	var edit: Dictionary = UIManager.current().get("_edit")
	edit.draft.show = "45000"
	edit.draft.win = "20000"
	edit.draft.cut = "12,5"
	UIManager.current().refresh()
	await _shot("05_contratos")
	UIManager.current().call("_review")
	await _shot("06_confirmacao")
	UIManager.close_modal()
	UIManager.push("career_editor", {"team": w.user_team_id, "tab": "marca"})
	await _shot("07_escudo")
	UIManager.push("career_editor", {"team": w.user_team_id})
	await _shot("10_academia")
	w = Sample.scene_world(true)
	GameManager.world = w
	w.tut = {"on": false, "tips_on": false, "skipped": true}
	UIManager.goto("settings")
	UIManager.push("career_editor", {"team": w.user_team_id})
	await _shot("08_presidencia")
	UIManager.push("career_editor", {"team": w.user_team_id, "tab": "valor"})
	await _shot("09_televisao")
	get_tree().quit()
