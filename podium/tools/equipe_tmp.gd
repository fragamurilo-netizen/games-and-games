extends Node
const E = preload("res://scripts/sports/equipe_pista.gd")
func _ready() -> void:
	var d := []
	for k in 4:
		var q := {}
		for n: String in ["puxa", "resiste", "larga", "roda", "ritmo", "frio"]:
			q[n] = 0.65
		d.append(q)
	var e := E.new()
	e.monta(range(4), d, false, false, 0.0, 2000.0, 1.9, 3)
	e.solta = 0.2
	var ac := [0.0,0.0,0.0,0.0]
	var n := 0
	while e.tempo < 0.0 and e.t < 200.0:
		e.passo(0.05, e.pensa(0.05))
		for k in 4: ac[k] += e.c[k].pot
		n += 1
		if n % 40 == 0 and e.t < 60.0:
			print("%.0f alvo %.1f fila %s fora %d  v %s  gap %s w %s pot %s x %s" % [e.t, e.alvo, e.fila, e.fora, e.c.map(func(b: RefCounted) -> float: return snappedf(b.v, 0.1)), range(1, e.fila.size()).map(func(i: int) -> float: return snappedf(e.c[e.fila[i-1]].s - e.c[e.fila[i]].s, 0.01)), e.c.map(func(b: RefCounted) -> float: return snappedf(b.folego(), 0.01)), ac.map(func(x: float) -> int: return int(x / n)), e.c.map(func(b: RefCounted) -> float: return snappedf(b.x, 0.1))])
			ac = [0.0,0.0,0.0,0.0]
			n = 0
	print(e.tempo)
	get_tree().quit()
