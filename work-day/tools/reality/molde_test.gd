extends Node
## Tempo de montagem de uma pessoa por peça (sem tela). --pecas=camiseta+calca_jeans,...
## godot --headless --path . -- --tool=reality/molde_test

const Body = preload("res://scripts/reality/view/avatar_body.gd")
const Wardrobe = preload("res://scripts/reality/view/avatar_wardrobe.gd")


func _ready() -> void:
	var a := Time.get_ticks_msec()
	HumanBuilder.warm_up()
	print("preparo geral ", Time.get_ticks_msec() - a, " ms")
	a = Time.get_ticks_msec()
	Body.available()
	print("preparo do corpo ", Time.get_ticks_msec() - a, " ms")
	var list := "camiseta+calca_jeans,oversized+calca_cargo,camisa+calca_social,vestido_curto+nenhuma,biquini_cima+biquini_baixo"
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--pecas="):
			list = arg.substr(8)
	var bad := 0
	for two: String in list.split(","):
		var rng := RandomNumberGenerator.new()
		rng.seed = 7
		var p := Wardrobe.outfit(Wardrobe.random_looks("f" if two.begins_with("v") else "m", 30, rng), 3, "casual")
		p["blusa"] = two.get_slice("+", 0)
		p["calca"] = two.get_slice("+", 1)
		a = Time.get_ticks_msec()
		var r := Body.build_arrays(p)
		var info := ""
		for sf: Dictionary in r["surfaces"]:
			var V: PackedVector3Array = sf["arrays"][Mesh.ARRAY_VERTEX]
			for v in V:
				if not v.is_finite():
					bad += 1
			info += " %s:%d" % [sf.get("card", "corpo" if not sf["wear"] else "peças"), V.size()]
		print("%s %d ms |%s" % [two, Time.get_ticks_msec() - a, info])
	print("vértices sem posição válida: ", bad)
	print("MOLDE OK" if bad == 0 else "FALHA")
	get_tree().quit(0 if bad == 0 else 1)
