extends "res://tools/confront_motion_test.gd"
## --headless -- --tool=prank_stream_test
## Mede a balística, a posição da poça e a cobertura com o rig da partida.

func _ready() -> void:
	var initial := OfficeSim.new()
	initial.setup("agencia","m",78)
	boss.setup_boss(initial)
	peer.setup_employee(initial.by_id.camila,initial)
	add_child(boss)
	add_child(peer)
	while not boss.ready_body() or not peer.ready_body():
		boss.tick(0,0)
		peer.tick(0,0)
		await get_tree().process_frame
	for result: String in ["humiliated","miss"]:
		await _exercise(result)
	boss.queue_free()
	peer.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	print("STREAM_REPORT checks ",checks," failed ",failures)
	get_tree().quit(1 if failures else 0)


func _exercise(outcome: String) -> void:
	var started := _start("prank",outcome,false,false)
	_check(started, "roteiro "+outcome)
	if not started:
		return
	var fx := boss._incident_fx
	var dt := 1.0/60.0
	var shown := false
	var frozen := false
	var finished := false
	var previous_mark := Vector3.INF
	var old_stream: WeakRef
	var old_jet: WeakRef
	var old_material: WeakRef
	var old_buffer: WeakRef
	for i in 360:
		sim.tick(dt/1.5)
		boss.tick(dt,dt)
		peer.tick(dt,dt)
		var stream := fx._stream
		if stream == null:
			continue
		var t := boss.anim.confront.relative
		if t < -0.64:
			_check(not stream.jet.visible and not stream.spray.visible and not stream.mark.visible,"início limpo")
		if stream.jet.visible or stream.spray.visible:
			_check(fx.cover != null and fx.cover.force_visible and fx.cover.visible and fx.cover._quad.visible,"mosaico obrigatório")
			var waist := boss.anim.sk.global_transform * boss.anim.sk.get_bone_global_pose(B.RAIZ).origin
			_check(waist.distance_to(fx.cover.global_position) < 0.2,"mosaico acompanha corpo")
		if t > 0.16 and t < 1.37:
			shown = true
			_check(stream.spray.multimesh.visible_instance_count > 0,"respingos")
			_check(stream.mark.visible,"poça")
			if previous_mark.is_finite():
				_check(previous_mark == stream.mark.global_position,"poça fixa")
			previous_mark = stream.mark.global_position
			var arc := stream.jet.multimesh
			_check(arc.instance_count == 24 and stream.jet.visible,"arco completo")
			# No servidor de renderização Dummy, a leitura de qualquer instância
			# devolve a identidade. Verifique os pontos que alimentam cada trecho.
			var a := stream._path(0.0,t)
			var b := stream._path(0.5,t)
			var c := stream._path(1.0,t)
			_check(a.is_finite() and b.y > (a.y+c.y)*0.5+0.3 and c.y < 0.17,"parábola até o piso")
			var landing_gap := stream.mark.global_position.distance_to(e.pos)
			_check((landing_gap > 0.42) == (outcome == "miss"),"desvio")
			if not frozen:
				frozen = true
				old_stream = weakref(stream)
				old_jet = weakref(stream.jet)
				old_material = weakref(arc.mesh.material)
				old_buffer = weakref(arc)
				var spray := stream.spray.multimesh.visible_instance_count
				var size := stream.mark.scale
				var ring := stream._ring.scale
				boss.tick(0.0,0.16)
				_check(t == boss.anim.confront.relative and b == stream._path(0.5,t),"relógio e curva pausados")
				_check(spray == stream.spray.multimesh.visible_instance_count and size == stream.mark.scale and ring == stream._ring.scale,"respingos e ondulação pausados")
		if t > 2.68 and t < 2.98:
			finished = not stream.jet.visible and not stream.spray.visible and stream.mark.visible
	_check(shown and frozen and finished,"fluxo completo")
	_check(fx._stream == null and fx.cover == null and not fx.active(),"estado reiniciado")
	await get_tree().process_frame
	await get_tree().process_frame
	if frozen:
		_check(old_stream.get_ref() == null and old_jet.get_ref() == null,"nós liberados")
		_check(old_material.get_ref() == null and old_buffer.get_ref() == null,"material e instâncias liberados")
