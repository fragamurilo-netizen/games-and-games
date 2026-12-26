extends Node
## Foto opcional dos acabamentos, com luz e perspectiva fixas.
## RES=1152x648 bash tools/run.sh --foto surface_test --out=/tmp/textura
func _ready() -> void:
	var prefix := ""
	for s in OS.get_cmdline_user_args():
		if s.begins_with("--out="):
			prefix = s.substr(6)
	var bad := 0
	RenderingServer.render_loop_enabled = false
	Stage.quality = 2
	var world := Node3D.new()
	add_child(world)
	var camera := Camera3D.new()
	world.add_child(camera)
	if not prefix.is_empty():
		var light := Stage.sky(world,"dia",26.0)
		light.env.tonemap_exposure *= 0.78
		Stage.ground(world,"grama",Vector2(60,80))
	for kind: String in ["futebol","tenis","basquete","volei","rugbi"]:
		var ball := Gear.oval() if kind=="rugbi" else Gear.ball(kind)
		world.add_child(ball)
		var radius := ball.mesh.get_aabb().size.y*0.5
		ball.position = Vector3(0,radius,0)
		ball.rotation = Vector3(0.23,0.52,0.27) if kind!="rugbi" else Vector3(0,1.1,0)
		if radius < 0.032 or radius > 0.13:
			bad += 1
		if not prefix.is_empty():
			if kind=="tenis" and (ball.get_child_count()==0 or ball.get_child(0).mesh.get_faces().size()<30000):
				bad += 1
			camera.position = ball.position + Vector3(0.38,1.46,5.5)*radius
			camera.near = radius*0.6
			camera.look_at(ball.position)
			camera.fov = 26.0
			for j in 2:
				await get_tree().process_frame
				RenderingServer.force_draw(false)
			get_viewport().get_texture().get_image().save_jpg(prefix+"_"+kind+".jpg",0.96)
		ball.free()
	for kind: String in ["tenis","badminton","squash"]:
		var frame := Gear.racket(kind,Color("#137f8b"))
		world.add_child(frame)
		var surface := frame as MeshInstance3D
		if surface == null or surface.mesh.get_faces().is_empty() or not surface.mesh.get_aabb().size.is_finite():
			bad += 1
		if not prefix.is_empty():
			var head := Vector3(0,0.50 if kind=="squash" else 0.52,0)
			camera.near = 0.02
			camera.position = head+Vector3(0.35,0.24,0.76)
			camera.look_at(head)
			camera.fov = 26.0
			for j in 2:
				await get_tree().process_frame
				RenderingServer.force_draw(false)
			get_viewport().get_texture().get_image().save_jpg(prefix+"_raquete_"+kind+".jpg",0.96)
		frame.free()
	if not prefix.is_empty():
		camera.position = Vector3(0, 26, 15)
		camera.look_at(Vector3.ZERO)
		camera.fov = 40.0
		for i in Grass.PITCHES.size():
			var pitch := Stage.ground(world,"grama",Vector2(60,80), Vector3.UP * 0.09, Grass.cut_options(i, {}))
			for j in 2:
				await get_tree().process_frame
				RenderingServer.force_draw(false)
			get_viewport().get_texture().get_image().save_jpg(prefix+"_piso%d.jpg" % i,0.96)
			pitch.free()
	print("Superfícies de cinco bolas e três raquetes: %d falhas" % bad)
	get_tree().quit(int(bad>0))
