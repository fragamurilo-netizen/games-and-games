extends Node
## Folha com todos os ícones de HudIcons, para conferir o desenho.
##   xvfb-run godot --path . --rendering-driver vulkan --resolution 1600x900 -- --tool=icon_sheet --out=/tmp/icones

const KINDS := ["vida", "colete", "folego", "ar", "dinheiro", "carteira", "estrela", "info", "alerta", "sirene", "alvo", "pino",
	"salvar", "relogio", "engrenagem", "casa", "hospital", "delegacia", "praca", "onibus", "praia", "carro", "celular", "mapa",
	"sol", "lua", "nuvem", "chuva", "som", "punho", "faca", "taco", "pistola", "revolver", "submetralhadora", "fuzil",
	"espingarda", "granada", "raio"]

var _out := "/tmp/icones"


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
	DirAccess.make_dir_recursive_absolute(_out)
	var bg := ColorRect.new()
	bg.color = Color("0a1422")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var sheet := Sheet.new()
	sheet.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(sheet)
	for i in 4:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_out.path_join("icones.png"))
	print("folha de ícones em ", _out)
	get_tree().quit()


class Sheet extends Control:
	func _draw() -> void:
		var f := preload("res://assets/fonts/Barlow-SemiBold.ttf")
		for i in KINDS.size():
			var c := Vector2(90 + (i % 10) * 150, 90 + (i / 10) * 200)
			draw_circle(c, 40, Color("345064"))
			HudIcons.draw(self, KINDS[i], c, 50.0, Color.WHITE)
			HudIcons.draw(self, KINDS[i], c + Vector2(-30, 75), 16.0, Color.WHITE)
			HudIcons.draw(self, KINDS[i], c + Vector2(10, 75), 26.0, Color("6de4ce"))
			draw_string(f, c + Vector2(-70, 120), KINDS[i], HORIZONTAL_ALIGNMENT_CENTER, 140, 18, Color("c6d4de"))
