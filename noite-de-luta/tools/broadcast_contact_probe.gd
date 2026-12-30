extends "res://tools/strike_contact_3d_probe.gd"
## godot --headless --path . --script res://tools/broadcast_contact_probe.gd
## Sessão curta em dois ritmos com os mesmos atletas e eventos fictícios.
## Distâncias em U. Interseções são estimadas pelas esferas das cabeças,
## não por colisão de todos os triângulos da pele e do equipamento.

const SEQUENCE := [
	{"type":"golpe","k":"jab","z":"head","hit":true},
	{"type":"golpe","k":"direto","z":"head","hit":false,"def":"block","side":1},
	{"type":"golpe","k":"direto","z":"head","hit":false,"def":"slip"},
	{"type":"move","move":"cortar","mover":1,"stances":[1,1]},
	{"type":"clinch","pos":"clinch","grip":"grade","control":0,"cage":true},
	{"type":"clinch","pos":"clinch","grip":"cintura","side":1,"control":1,"switch":true,"cage":true},
	{"type":"queda","pos":"chao","td":"duas_pernas","ok":true,"top":0,"g":"guarda","cage":true},
	{"type":"passa","pos":"chao","top":0,"g":"meia"},
	{"type":"raspa","pos":"chao","top":1,"side":1,"g":"guarda"},
	{"type":"levanta","side":0,"cage":true},
	{"type":"kd","side":1},
	{"type":"fim","side":1,"ko":"em_pe","m":"TKO"},
]
const DT := 1.0/30.0


func _run() -> void:
	for rate: float in [1.0,0.25]:
		await _play(rate)
	print("Transmissão · %d contatos · %d falhas" % [contacts,failures])
	quit(int(failures > 0))


func _play(rate: float) -> void:
	var w := GameWorld.new()
	w.rng.seed = 525
	var a := FighterGenerator.make(w,"M77",75.0,28,false,"BRA")
	var b := FighterGenerator.make(w,"M77",76.0,29,false,"CAN")
	a.height_cm = 173
	a.reach_cm = 170
	a.base = "wrestling"
	b.height_cm = 192
	b.reach_cm = 204
	b.base = "karate"
	b.southpaw = true
	VisualIdentity.sync(a)
	VisualIdentity.sync(b)
	var stage := FightStage2D.new()
	stage.setup(w,a,b)
	stage.archive_clip = true
	stage.intro = false
	stage.time_scale = AppSettings.FIGHT_MOTION[0] * rate
	stage.size = Vector2(640,360)
	var view := FightView3D.new()
	view.setup(stage)
	view.size = Vector2(640,360)
	root.add_child(view)
	view.set_process(false)
	stage.set_process(false)
	await process_frame
	var original := w.rng.state
	var pins := {}
	var support_count := 0
	var drift := 0.0
	var max_drift := 0.0
	var drift_at := ""
	var peak_overlap := 0.0
	var overlap_at := ""
	var frames := 0
	var old_lead := ""
	nearest_miss = INF
	for n in roundi(15.0/rate):
		stage._process(DT)
		view._process(DT)
	for part: Dictionary in SEQUENCE:
		var event := {"r":1,"t":frames*DT*rate,"side":0,"pos":"solto","dist":1,"top":-1,"g":"","cage":false,"dmg":0.64}
		event.merge(part,true)
		var copy := event.duplicate(true)
		stage.add_beat(event)
		var found := false
		var sampled := false
		for n in roundi(240.0/rate):
			stage._process(DT)
			view._process(DT)
			frames += 1
			var cue := stage.motion_cue()
			var key := String(event.type)
			if stage._act.get("type") == key:
				sampled = true
			if cue.get("type") == "golpe":
				var strike := not found and is_zero_approx(float(cue.p)-float(cue.at))
				if strike:
					fit_error = 0.0
					_measure(view,cue,true)
					print("%.2fx · %s %s · t=%.3fs · fase %.3f · %s %.4f U" % [rate,cue.k,cue.defense,frames*DT*rate,cue.p,"distância ao centro" if cue.defense=="slip" else "erro", nearest_miss if cue.defense=="slip" else fit_error])
					found = true
			var overlap := 0.0
			var heads := []
			for i in 2:
				var f: Dictionary = view._figs[i]
				var pose: PackedVector3Array = f.spots[0]
				var rig: Rig2D = f.rig
				var unit := float(f.joints.U)
				heads.append(f.root.transform * pose[J.HEAD])
				overlap += J.RADIUS[J.HEAD]*unit
				for point: Vector3 in pose:
					_check(point.is_finite(),"Junta inválida em " + key)
				for side in 2:
					var foot := "nl" if (side == 0) == (rig.dir > 0.0) else "fl"
					var toe: Vector3 = f.root.transform * pose[J.TO+side]
					# Só conta a passada gravada enquanto o pé está marcado
					# como fixo no mundo. No solo e no voo não há esse apoio.
					var planted: bool = stage.st.pos == "solto" and view._free[i].is_empty() and float(view._capture._firm[i]) > 0.5
					planted = planted and view._capture.resting(i,1 if foot.begins_with(rig.lead()) else 0) and toe.y < 0.25 and float(rig._free_w[foot])<0.006 and float(rig.feet_up[foot])<0.003
					var index := 2*i + side
					if planted:
						var xz := Vector2(toe.x,toe.z)
						if pins.has(index):
							var slide := xz.distance_to(pins[index])/unit
							drift += slide
							if slide > max_drift:
								max_drift = slide
								drift_at = "%s %.3fs" % [key,frames*DT*rate]
							support_count += 1
						pins[index] = xz
					else:
						pins.erase(index)
			overlap -= heads[0].distance_to(heads[1])
			if overlap > 0.07 and "--detail" in OS.get_cmdline_user_args():
				print("Contato das cabeças ", key," fase=",stage._act.get("p")," ",heads, " topo=",stage._prev.top)
			if overlap > peak_overlap:
				peak_overlap = overlap
				overlap_at = "%s %.3fs" % [key,frames*DT*rate]
			if sampled and (stage.idle() or (key == "fim" and float(stage._act.get("p",1.0))>0.94)):
				break
		_check(event==copy,"Evento alterado")
		_check(sampled and (event.type!="golpe" or found),"Lance ausente em "+event.type)
		if event.type == "golpe":
			old_lead = stage.rigs[0].lead()
		if event.has("stances"):
			_check(stage.rigs[0].lead()!=old_lead,"Base não trocada")
		if event.type == "raspa":
			_check(stage.st.top==1,"Raspagem sem reversão")
		if event.type == "kd":
			_check(not stage.rigs[0].ko and stage.st.pos=="solto","Faltou recuperação")
	_check(stage._ended and stage._method=="TKO","Sem interrupção")
	_check(support_count>0 and original==w.rng.state,"Apoios ausentes ou sorteio no mundo")
	_check(max_drift < 0.09,"Apoio deslizou em " + drift_at)
	_check(peak_overlap < 0.09,"Cabeças sobrepostas em " + overlap_at)
	_check(nearest_miss>0.50 and is_finite(nearest_miss),"O direto atravessou a esquiva")
	print("%.2fx · %d quadros · %d apoios · deslize médio/pico %.4f/%.4f U %s · sobreposição estimada das cabeças %.3f U %s" % [rate,frames,support_count,drift/maxi(1,support_count),max_drift,drift_at,peak_overlap,overlap_at])
	view.queue_free()
	await process_frame
