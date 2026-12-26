extends Node
const Leave = preload("res://scripts/reality/leave.gd")
const Plan := preload("res://scripts/reality/sim/plan.gd")
const House := preload("res://scripts/reality/view/house.gd")
func _ready() -> void:
	get_window().size = Vector2i(480, 270)
	var h := House.new()
	add_child(h)
	h.build(Plan.load_layout())
	GraphicsQuality.apply(get_viewport(), h, GraphicsQuality.levels()["media"])
	h.set_cutaway(false)
	var cam := Camera3D.new()
	cam.far = 900
	add_child(cam)
	cam.make_current()
	cam.position = Vector3(18, 3, 25.4)
	cam.look_at(Vector3(24, -0.5, 30))
	h.set_daylight(14)
	var agua: MeshInstance3D
	for m in h.find_children("*", "MeshInstance3D", true, false):
		if m.mesh is PlaneMesh and m.mesh.material == h._water: agua = m
	for k in 3:
		if k == 1: agua.visible = false
		if k == 2: h.sun.shadow_enabled = false
		for i in 4: await get_tree().process_frame
		get_viewport().get_texture().get_image().save_jpg("/tmp/b/run/luz/dbg/%d.jpg" % k, 0.9)
	Leave.close(get_tree())
