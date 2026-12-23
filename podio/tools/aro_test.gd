extends Node
## Confere a física do arremesso: a chance pedida em Basket precisa sair do choque com aro e tabela.
## bash tools/run.sh aro_test

func _ready() -> void:
	var b := Basket.new()
	b.kind = "basquete"
	b._rules()
	b.HL = 14.0
	b.HW = 7.5
	b.rng.seed = 7
	var bad := 0
	for d: float in [3.5, 5.5, 7.2]:
		for ang: float in [0.0, 50.0]:
			var line := "%.1f m, %2.0f°: " % [d, ang]
			for p: float in [0.3, 0.5, 0.7, 0.9]:
				var ok := 0
				var N := 250
				for i in N:
					ok += 1 if _one(b, d, ang, p) else 0
				line += "%d%%->%d%%  " % [p * 100, ok * 100 / N]
				if absf(float(ok) / N - p) > 0.13:
					bad += 1
			print(line)
	print("OK " if bad == 0 else "FALHOU %d" % bad)
	b.free()
	get_tree().quit(1 if bad > 0 else 0)


func _one(b: Basket, d: float, ang: float, p: float) -> bool:
	var g := b.goal_of(0)
	var from := g + Vector3(sin(deg_to_rad(ang)), 0, cos(deg_to_rad(ang))) * d + Vector3.UP * 2.5
	b.shot = {}
	var o := b.aim_at(from, g, p, 0.0)
	var v := b._launch_v(from, o, b._time_for(d))
	b.shot = {"s": 0}
	var q: Array = [from, v]
	for i in 200:
		b.bp = q[0]
		b._advance_ball(q, 1.0 / 60.0)
		var f := b.bp
		b.bp = q[0]
		if b._scored(f):
			return true
		if b.bp.y < 2.0 and i > 40:
			return false
	return false
