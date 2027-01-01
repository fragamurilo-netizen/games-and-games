extends Node
## O cinturão fora da luta: a cena do título da campanha.
## xvfb-run -a -s "-screen 0 1400x1000x24" godot --audio-driver Dummy --path . --resolution 960x720
##   --script res://tools/design_shots.gd -- --runner=cinturoes_palco_runner --out=DIR [--loja] [--t=.2,1.2,3]
const Stage := preload("res://scripts/ui/components/campaign_stage.gd")
var out_dir := "user://cinturao"


func _ready() -> void:
	get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	AppSettings.reduce_motion = false
	AppSettings.fight_quality = 2 if "--alta" in OS.get_cmdline_user_args() else 1
	var mirror := "--loja" in OS.get_cmdline_user_args()
	var times: Array = [0.2, 1.2, 3.0]
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--t="):
			times = Array(a.substr(4).split(",")).map(func(x: String) -> float: return float(x))
	RealWorld.activate(true, mirror)
	var w := GameWorld.new()
	w.rng.seed = 71
	var hero := FighterGenerator.make(w, "M77", 77.0, 27, false, "BRA")
	hero.title_defenses = 2
	var stage := Stage.new()
	stage.setup("belt", hero, null, 71)
	stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stage.shot(0, "player")
	add_child(stage)
	await get_tree().process_frame
	stage.set_process(false)
	for t: float in times:
		stage._clock = t
		stage._age = t
		stage._direct(true)
		for i in 3:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(out_dir.path_join("campanha%s_%.1f.png" % ["_loja" if mirror else "", t]))
	get_tree().quit()
