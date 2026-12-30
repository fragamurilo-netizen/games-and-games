extends "res://tools/trailer/luta_trailer_runner.gd"
## Roda só o motor em muitas sementes e lista as lutas que acabam cedo. Os números servem ao luta_trailer_runner.
## --pesos=M77:0:1,F57:0:2 --de=1 --ate=60 --fim=70   (fim = segundo máximo do primeiro round)

const Engine2 := preload("res://scripts/systems/fight_night.gd")


func _ready() -> void:
	AppSettings.world_real = false
	get_tree().root.add_child(load("res://scenes/main.tscn").instantiate())
	for i in 8:
		await get_tree().process_frame
	await Roster.ensure(get_tree())
	for item: String in _arg("pesos", "M77:0:1").split(","):
		var p := item.split(":")
		var pair: Array[Fighter] = [Roster.fighters("ufc", p[0])[int(p[1])], Roster.fighters("ufc", p[0])[int(p[2])]]
		for s in range(int(_arg("de", "1")), int(_arg("ate", "60")) + 1):
			var show := Show.plan("ufc")
			show.rounds = 3
			show.belt = true
			seed(s)
			var w := Show.create(show, 1, s)
			var b: Bout = w.bouts.values()[0]
			Show.book(w, b, pair, show)
			var e: Variant = Engine2.engine(w, b)
			e.begin_round()
			while e.step_round():
				pass
			var last: Dictionary = {}
			for bt: Dictionary in e.beats:
				if String(bt.type) in ["golpe", "fin", "kd", "gnp"]:
					last = bt
			if e.is_over() and float(e.beats.back().t) < float(_arg("fim", "70")):
				print("ACHOU %s s=%d t=%.0f %s | %s kd=%d %s" % [item, s, float(e.beats.back().t), str(e.beats.back()).left(160), last.get("k", last.get("type", "")), e.beats.filter(func(x: Dictionary) -> bool: return String(x.type) == "kd").size(), pair[0].display_name() + " x " + pair[1].display_name()])
	get_tree().quit()
