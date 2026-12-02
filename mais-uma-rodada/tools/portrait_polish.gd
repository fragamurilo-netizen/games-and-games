extends SceneTree
## Retratos nos tamanhos do jogo, ampliados como no celular: 4 de cabeçalho (132) e 10 de linha (56).
## xvfb-run godot --path . --resolution 1300x470 --script res://tools/portrait_polish.gd -- --out=/tmp/polish.png
## --seed=N muda o grupo de rostos; --big=N e --small=N mudam os tamanhos; --clean tira barba;
## --suit veste terno (técnicos); --age=N fixa a faixa de idade; --ml=0 desliga a luz por malha; --zoom=N amplia os grandes; --from=N começa no retrato N.

var _out := "user://polish.png"
var _frames := 0


func _initialize() -> void:
	var base := 500
	var big := 132
	var small := 56
	var clean := false
	var zb := 2.4
	var zs := 1.8
	var first := 0
	var suit := false
	var age0 := -1
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
		elif a.begins_with("--seed="):
			base = int(a.substr(7))
		elif a.begins_with("--big="):
			big = int(a.substr(6))
		elif a.begins_with("--small="):
			small = int(a.substr(8))
		elif a == "--clean":
			clean = true
		elif a == "--suit":
			suit = true
		elif a.begins_with("--age="):
			age0 = int(a.substr(6))
		elif a.begins_with("--ml="):
			PortraitView.mesh_light_default = int(a.substr(5))
		elif a.begins_with("--zoom="):
			zb = float(a.substr(7))
		elif a.begins_with("--from="):
			first = int(a.substr(7))
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var bg := ColorRect.new()
	bg.color = Color("#17181C")
	bg.size = Vector2(6000, 6000)
	root.add_child(bg)
	var kits: Array = [
		{"pattern": "stripes_v", "c1": "#B3122E", "c2": "#FFFFFF", "c3": "#111111", "collar": "v", "sleeve": "cuff"},
		{"pattern": "plain", "c1": "#F2C230", "c2": "#0B2A6B", "c3": "#0B2A6B", "collar": "round", "sleeve": "same"},
		{"pattern": "halves", "c1": "#0B2A6B", "c2": "#FFFFFF", "c3": "#F2C14E", "collar": "polo", "sleeve": "contrast"},
		{"pattern": "plain", "c1": "#FFFFFF", "c2": "#111111", "c3": "#B3122E", "collar": "round", "sleeve": "tipped"},
		{"pattern": "hoops", "c1": "#1C7A3A", "c2": "#FFFFFF", "c3": "#111111", "collar": "ringer", "sleeve": "same"},
	]
	var crest := {"shape": "shield", "symbol": "star", "c1": "#222222", "c2": "#FFFFFF", "border": "thin", "initials": "FC"}
	for i in range(first, 14):
		var is_big := i < 4
		var px := big if is_big else small
		var z := zb if is_big else zs
		var holder := Control.new()
		holder.scale = Vector2(z, z)
		if is_big:
			holder.position = Vector2(6 + (i - first) * (big * zb + 6), 6)
		else:
			holder.position = Vector2(6 + (i - 4) * (small * zs + 6), 12 + big * zb)
		var frame := ColorRect.new()
		frame.color = Color("#24262B")
		frame.size = Vector2(px, px)
		holder.add_child(frame)
		var pv := PortraitView.new()
		pv.size = Vector2(px, px)
		pv.face_seed = base + i * 7919
		pv.eth = (i * 3 + base) % FaceGen.ETH_COUNT
		pv.age = 18 + (i * 5 + base) % 18 if age0 < 0 else age0 + (i * 3) % 9
		pv.suit = suit
		if clean:
			pv.look = {"bd": 0}
		var k: Dictionary = kits[i % kits.size()].duplicate()
		k["sp"] = {"n": "Banco Sul", "c": "#FFFFFF", "t": "#111111"}
		k["sup"] = {"n": "Volt", "logo": "curva", "c": "#FFFFFF"}
		pv.shirt_color = Color(String(k["c1"]))
		pv.trim_color = Color(String(k["c2"]))
		pv.bg_color = Color("#24262B")
		pv.kit = k
		pv.crest = crest
		pv.clip_contents = true
		holder.add_child(pv)
		root.add_child(holder)


func _process(_delta: float) -> bool:
	_frames += 1
	if _frames == 16:
		root.get_viewport().get_texture().get_image().save_png(_out)
		print("ok ", _out)
		return true
	return false
