extends Node
## Tempo de montagem de cada modelo de veículo (para não engasgar o trânsito ao surgir carro).
func _ready() -> void:
	for pass_i in 2:
		_pass(pass_i)
	get_tree().quit()


func _pass(pass_i: int) -> void:
	var tot := 0
	for vd: Dictionary in DB.vehicles.values():
		var t0 := Time.get_ticks_usec()
		var p := VehicleBuilder.build(vd, Color(0.5, 0.5, 0.5))
		var dt := Time.get_ticks_usec() - t0
		tot += dt
		p.root.free()
		if dt > 40000:
			print("%s: %d ms" % [vd["id"], dt / 1000])
	print("%s: total %d ms" % ["primeira vez" if pass_i == 0 else "de novo", tot / 1000])
