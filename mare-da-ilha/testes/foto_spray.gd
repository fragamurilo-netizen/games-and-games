extends Node
## Respingos em passo fixo: fotografa a mesma onda depois de vários quadros, em baixa resolução.
func _ready() -> void:
	var m := Mundo.new(); add_child(m); m.montar(Dados.pico("pipeline"), {})
	var mar := m.mar
	var alvo: Mar.Onda = null
	while alvo == null:
		mar.avancar(0.25)
		for o in mar.ondas:
			if o.serie and mar.t - o.chegada > 0.5 and mar.t - o.chegada < 1.0: alvo = o
	var cam := Camera3D.new(); add_child(cam); cam.far = 9000; cam.current = true; cam.fov = 50
	var t0 := Time.get_ticks_msec()
	for k in 75:
		mar.avancar(1.0 / 30.0)
		var q := mar.quebras()
		var xb := 0.0
		for i in 4:
			if mar.ondas[i] == alvo and q[i].y < 9000.0: xb = q[i].y
		mar.foco = Vector3(xb, 0, alvo.zc)
		cam.position = Vector3(xb + 13.5, 1.2, alvo.zc + 9); cam.look_at(Vector3(xb, 1.4, alvo.zc + 1.8))
		await get_tree().process_frame
		if k in [25, 50, 74]:
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_jpg("/tmp/v/sp_%03d.jpg" % k, 0.92)
			print(k, " xb ", xb, " quebras ", q, " ms ", Time.get_ticks_msec() - t0)
	get_tree().quit()
