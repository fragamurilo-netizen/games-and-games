extends Node
## Rastro de uma série sem cena: bash tools/run.sh gym_rastro --k=cavalo --niv=1 --hab=0.8 --sd=3
func _ready() -> void:
	var a := {}
	for s in OS.get_cmdline_user_args():
		if "=" in s:
			a[s.get_slice("=", 0).trim_prefix("--")] = s.get_slice("=", 1)
	GymPerf.masc = a.has("masc")
	var k := str(a.get("k", "cavalo"))
	var pk: Array = []
	for n in GymPerf.slots(k).size():
		pk.append(int(a.get("niv", 1)))
	var p := GymPerf.make(k, pk, int(a.get("sd", 3)), 1.0, float(a.get("hab", 0.8)), a.has("curta"))
	var st := ""
	while not p.done and p.T < 200.0:
		var b := p.ai()
		p.set_in(b[0], b[1], b[2])
		p.step(1.0 / 60.0)
		if p.st != st:
			st = p.st
			print("%6.2f  estado %s  %s" % [p.T, st, str(p.e.get("n", ""))])
		for x: Array in p.evs:
			if str(x[0]) != "ded" or float(x[2]) > 0.09:
				print("%6.2f     %s" % [p.T, str(x)])
	print("D %.2f E %.2f quedas %d" % [p.d_score(), p.e_score(), p.falls])
	get_tree().quit()
