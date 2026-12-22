extends Node
## Capturas da repercussão com os atletas fictícios da sonda.
## godot --path . --resolution 390x844 --script res://tools/design_shots.gd -- --runner=media_shots_runner --out=/tmp/imprensa

const Sample := preload("res://tools/media_probe.gd")
var out_dir := "user://shots"
var prefix := ""


func _shot(slug: String) -> void:
	for i in 10:
		await get_tree().process_frame
	var n := 0
	while Portraits.pending() > 0 and n < 480:
		await get_tree().process_frame
		n += 1
	await RenderingServer.frame_post_draw
	var result := get_viewport().get_texture().get_image().save_png("%s/%s%s.png" % [out_dir, prefix, slug])
	print("[imprensa] ", slug, " ", result)


func _ready() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	get_tree().root.add_child(main)
	for i in 8:
		await get_tree().process_frame
	var w := Sample.scene_world()
	var b: Bout = w.bouts.values()[0]
	var me := w.fighter(b.a)
	var opp := w.fighter(b.b)
	var press := Press.presser_pick(w, b, "prometer")
	Social.reaction(w, opp, me, I18n.t("Dessa vez vou lutar em Recife. Quem vai estar lá?"), "pesagem", b.id)
	Sample.settle(w, b)
	var options := Press.talk_options(w, b)
	Press.talk_pick(w, b, options[0])
	w.week += 1
	Noticiario._ranking(w)
	var art: Dictionary = Combate._recap(w)
	art.wk = w.week
	w.site.ed = [{"wk": w.week, "a": [art], "g": []}]
	GameManager.world = w
	w.tut = {"on": false, "tips_on": false, "skipped": true}
	UIManager.goto("combate", {"tab": "redes"})
	await _shot("01_redes")
	UIManager.current().call("_compose", w, me)
	await _shot("02_publicacao")
	UIManager.close_modal()
	UIManager.goto("combate", {"tab": "noticias"})
	await _shot("03_noticias")
	UIManager.push("combate", {"art": art})
	await _shot("04_materia")
	PressKit._result_sheet(I18n.t("Coletiva"), me, w, String(b.press.q), press)
	await _shot("05_coletiva")
	UIManager.close_modal()
	await get_tree().process_frame
	await get_tree().process_frame
	get_tree().quit()
