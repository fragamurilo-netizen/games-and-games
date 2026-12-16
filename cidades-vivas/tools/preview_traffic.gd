extends Node
## Cidade com trânsito: simula alguns minutos e fotografa cruzamentos, a orla e o ônibus.
## Também imprime estatísticas (carros, parados, ônibus nos pontos) — serve de teste de fumaça.

var _out := "/tmp/transito"
var _secs := 90.0
var _bus_stops := 0


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.substr(6)
		elif a.begins_with("--segundos="):
			_secs = float(a.substr(11))
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _run() -> void:
	var world := Node3D.new()
	add_child(world)
	var sky := SkyRig.new()
	sky.fixed_hour = 16.0
	world.add_child(sky)
	var res := CityBuilder.build(DB.cities["porto_aurora"], world)
	var tr := Traffic.new()
	world.add_child(tr)
	tr.setup(res)
	tr.bus_at_stop.connect(func(_b: Vehicle, _s: Dictionary) -> void: _bus_stops += 1)
	tr.focus = Vector3(0, 0, 9999)
	var steps := int(_secs * 30.0)
	var t0 := Time.get_ticks_msec()
	for i in steps:
		tr._physics_process(1.0 / 30.0)
	var stopped := 0
	var why := {}
	for c: Traffic.Car in tr.cars:
		if c.spd < 0.3:
			stopped += 1
			var k := "%s%s" % [c.reason, " (ônibus)" if c.v.is_bus else ""]
			why[k] = int(why.get(k, 0)) + 1
	print("parados por: ", why)
	print("trânsito: %d s simulados em %d ms; %d veículos andando (%d parados), %d estacionados, %d paradas de ônibus" % [
		int(_secs), Time.get_ticks_msec() - t0, tr.cars.size(), stopped, tr.parked.size(), _bus_stops])
	if DisplayServer.get_name() == "headless":
		get_tree().quit()
		return
	var rig := CameraRig.new()
	world.add_child(rig)
	rig.zoom_max = 1000.0
	var shots := {"cruzamento_orla": [Vector3(-35, 0, 30), 46.0], "orla": [Vector3(30, 0, 28), 60.0], "rua": [Vector3(0, 0, -45), 40.0], "geral": [Vector3(0, 0, -30), 200.0]}
	for nm in shots:
		rig.focus = shots[nm][0]
		rig.zoom = shots[nm][1]
		rig.distance = 140.0 if shots[nm][1] < 100 else 300.0
		rig.cam.far = rig.distance * 2.5
		rig._apply(true)
		for k in 3:
			await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png("%s/%s.png" % [_out, nm])
		print("foto: ", nm)
	get_tree().quit()
