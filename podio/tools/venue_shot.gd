extends Node
func _ready() -> void:
	var w := Node3D.new()
	add_child(w)
	Stage.sky(w, "dia")
	var t0 := Time.get_ticks_msec()
	Stage.ground(w, "mato", Vector2(700, 700), Vector3(0, -0.05, 0))
	Stage.patch(w, "tartan", Venues.oval(42.2, 46.0), 0.0)
	Stage.patch(w, "grama", Venues.oval(42.2, 35.5), 0.01)
	Venues.track_lines(w)
	Stage.bowl(w, 42.2, 52.0, 22)
	Stage.hills(w)
	Stage.skyline(w, Vector3(0, 0, -330), 500)
	print("cena ", Time.get_ticks_msec() - t0, " ms")
	var cam := Camera3D.new()
	w.add_child(cam)
	cam.fov = 45
	cam.position = Vector3(-15, 9, 62)
	cam.look_at(Vector3(15, 2, 20))
	cam.far = 1500
	cam.position = Vector3(30, 7, 58)
	cam.look_at(Vector3(-20, 1.0, 36))
	for i in 3:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_jpg("/tmp/v1.jpg", 0.88)
	cam.position = Vector3(-90, 45, 90)
	cam.look_at(Vector3(5, 0, 0))
	for i in 3:
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_jpg("/tmp/v2.jpg", 0.88)
	get_tree().quit()
