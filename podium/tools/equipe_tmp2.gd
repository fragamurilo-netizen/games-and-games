extends "res://tools/equipe_tmp.gd"
func _ready() -> void:
	var e := E.new()
	e.monta(range(3), dots(0.75, 3), false, true, 0.0, 750.0, 1.0, 3, 0.0, 1.0, 1.2)
	e.solta = 0.15
	e.t = 0.15
	var n := 0
	while e.tempo < 0.0 and e.t < 70.0:
		e.passo(0.05, e.pensa(0.05))
		n += 1
		if n % 20 == 0:
			print("%.1f f%s at%s v %s gap %s w %s pot %s abr %s" % [e.t, e.fila, e.ataque, e.c.map(func(b: RefCounted) -> float: return snappedf(b.v, 0.1)), range(1, e.fila.size()).map(func(i: int) -> float: return snappedf(e.c[e.fila[i-1]].s - e.c[e.fila[i]].s, 0.01)), e.c.map(func(b: RefCounted) -> float: return snappedf(b.folego(), 0.01)), e.c.map(func(b: RefCounted) -> int: return int(b.pot)), e.c.map(func(b: RefCounted) -> float: return snappedf(b.abrigo, 0.01))])
	get_tree().quit()
