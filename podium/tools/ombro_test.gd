extends Node
## Quanto a clavícula sobe (graus) para cada altura do braço. Gente de verdade: quase nada até uns 40°, depois 1° a cada 4°.
## bash tools/run.sh ombro_test --ev=basq_m,100m
const Bn := preload("res://scripts/athlete/bones.gd")
func _ready() -> void:
	var a := {}
	for s in OS.get_cmdline_user_args():
		if "=" in s:
			a[s.get_slice("=", 0).trim_prefix("--")] = s.get_slice("=", 1)
	for id: String in str(a.get("ev", "basq_m")).split(","):
		seed(1)
		var ev := Roster.event(id)
		Sport.draw_anim = true
		Cast.stub = true
		Athlete.lod = false
		var hud := Hud.new()
		var s: Sport = (load("res://scripts/sports/%s.gd" % ev["script"]) as Script).new()
		add_child(s)
		add_child(hud)
		hud.sport = s
		hud.set_process(false)
		s.setup(ev, Roster.make(ev, "BRA", 1), hud, 78)
		Cast.wait(Cast.start(s.specs()))
		s.build()
		Ctl.clear()
		Ctl.bot_on = true
		var faixa := {}
		for i in 60 * 10:
			Ctl.poll()
			s.step(1.0 / 60.0)
			if i % 4 != 0:
				continue
			for at: Athlete in s.ath:
				if not is_instance_valid(at) or not at.visible or at.mode == 4:
					continue
				var pq := at.sk.get_bone_global_pose(Bn.PEITO).basis.get_rotation_quaternion().inverse()
				for l in 2:
					var o := Bn.OMBRO_E if l == 0 else Bn.OMBRO_D
					var p0 := at.sk.get_bone_global_pose(o).origin
					var p1 := at.sk.get_bone_global_pose(o + 1).origin
					var p2 := at.sk.get_bone_global_pose(o + 2).origin
					var c := pq * (p1 - p0)
					var r: Vector3 = (at.gp[o + 1] as Vector3) - (at.gp[o] as Vector3)
					var sobe := rad_to_deg(asin(clampf(c.normalized().y, -1, 1)) - asin(clampf(r.normalized().y, -1, 1)))
					var braco := rad_to_deg((pq * (p2 - p1)).angle_to(Vector3.DOWN))
					var k := int(braco / 30.0) * 30
					var v: Vector3 = faixa.get(k, Vector3(0, 0, -99))
					faixa[k] = Vector3(v.x + sobe, v.y + 1, maxf(v.z, sobe))
		var ks: Array = faixa.keys()
		ks.sort()
		var tx := ""
		for k: int in ks:
			tx += "  %d°: %.1f (máx %.0f, n %d)" % [k, faixa[k].x / faixa[k].y, faixa[k].z, int(faixa[k].y)]
		print(id, tx)
		Ctl.bot_on = false
		hud.queue_free()
		s.queue_free()
		await get_tree().process_frame
	get_tree().quit()
