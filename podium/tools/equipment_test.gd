extends Node
## Verifica dimensões, materiais, coordenadas e triângulos dos instrumentos.
## --foto equipment_test --out=/tmp/itens também compara o equipamento de perto.
var bad := 0
var total := 0


func inspect(n: Node3D, bounds := AABB()) -> AABB:
	if n is MeshInstance3D:
		var mesh: Mesh = n.mesh
		bounds = bounds.merge(n.transform * mesh.get_aabb())
		for j in mesh.get_surface_count():
			var a := mesh.surface_get_arrays(j)
			var count: int = a[Mesh.ARRAY_VERTEX].size()
			total += count
			if count < 3 or n.get_active_material(j) == null:
				bad += 1
			for p: Vector3 in a[Mesh.ARRAY_VERTEX]:
				if not p.is_finite():
					bad += 1
	for child: Node3D in n.get_children():
		bounds = inspect(child, bounds)
	return bounds


func _ready() -> void:
	var out := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
	RenderingServer.render_loop_enabled = false
	var eye := Camera3D.new()
	eye.projection = Camera3D.PROJECTION_ORTHOGONAL
	eye.environment = Environment.new()
	eye.environment.background_mode = Environment.BG_COLOR
	eye.environment.background_color = Color("#122231")
	eye.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	eye.environment.ambient_light_color = Color("#d2deee")
	eye.environment.ambient_light_energy = 0.47
	add_child(eye)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-24,-35,0)
	sun.light_energy = 2.15
	add_child(sun)
	for quality in [0,2]:
		Stage.quality = quality
		var groups := [["tenis","squash","badminton"],["mesa","shuttle"],["beisebol","softbol","cricket"],["0","1","2"]]
		for i in groups.size():
			var root := Node3D.new()
			add_child(root)
			var row: Array = groups[i]
			for j in row.size():
				var k: String = row[j]
				var col: Color = [Hud.CORAL,Hud.GOLD,Color("#207eda")][j]
				var n: Node3D
				if k == "shuttle":
					n = Gear.shuttle()
				elif i < 2:
					n = Gear.racket(k,col)
				elif i == 2:
					n = Gear.bat(k,Color("#bf854a") if j==0 else col)
				else:
					n = Gear.club(int(k))
				root.add_child(n)
				var before := total
				var bounds := inspect(n)
				var size := bounds.size.y if i<2 else bounds.size.z
				var expected: float = [0.80,0.26,0.88,1.08][i] if k != "shuttle" else 0.088
				if size < expected * 0.84 or size > expected * 1.16 or total-before > 42000:
					bad += 1
					print("FALHA ",k," ",bounds," ",total-before)
				if quality == 2:
					print("Malha ",k," ",total-before," vértices")
				var rot := Basis(Vector3.UP,0.34 if j != 2 else -0.32)
				if i >= 2:
					rot *= Basis(Vector3.RIGHT,-PI/2)
					rot *= Basis(Vector3.BACK,-1.18 if i == 2 else -0.44)
				if k == "shuttle":
					rot *= Basis(Vector3.BACK,0.48)
				n.basis = rot
				if i==1 and j==1:
					n.scale *= 2.25
				var loc := Vector3((j-(row.size()-1)*0.5)*[0.37,0.21,0.28,0.33][i],0,0)
				n.position = loc - n.basis * bounds.get_center()
			if out != "" and quality == 2:
				eye.position = Vector3(0,0,2)
				eye.size = [0.90,0.315,0.995,1.23][i]
				for j in 2:
					await get_tree().process_frame
					RenderingServer.force_draw(false)
				get_viewport().get_texture().get_image().save_jpg(out + str(i) + ".jpg",0.96)
			root.free()
		var skate := SkateRun.new()
		var number := 4
		for k: String in ["shape","bmx","mtb","pista","estrada"]:
			var is_deck := k == "shape"
			var n: Node3D = skate._deck(Hud.TEAL,Hud.GOLD) if is_deck else Gear.bike(k)
			add_child(n)
			var before := total
			var bounds := inspect(n)
			if total-before > 130000 or total == before or bounds.size.z < (0.805 if is_deck else 0.94):
				print("FALHA ",k," ",bounds," ",total-before)
				bad += 1
			if not is_deck:
				Gear.spin(n,k,2.58,0.125)
				for wheel in ["Tras","Frente"]:
					var tire := n.get_node(wheel) as MeshInstance3D
					if absf(tire.position.y + tire.mesh.get_aabb().position.y)>0.006:
						bad += 1
			if out != "" and quality == 2:
				eye.size = 0.55 if is_deck else (1.18 if k=="bmx" else 1.38)
				var center := Vector3(0,0.063,0) if is_deck else Vector3(0,0.5,0.09)
				eye.position = center + (Vector3(-1.5,-1,0.9) if is_deck else Vector3(-2.4,0.42,0.62))
				eye.look_at(center)
				await get_tree().process_frame
				RenderingServer.force_draw(false)
				get_viewport().get_texture().get_image().save_jpg(out + str(number) + ".jpg",0.96)
			number += 1
			n.free()
		skate.free()
	print("Equipamentos · %d vértices · %d falhas" % [total,bad])
	get_tree().quit(1 if bad > 0 else 0)
