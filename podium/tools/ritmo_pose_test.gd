extends Node
## Quem está longe calcula a pose em parte dos quadros e, nos do meio, segue na mesma velocidade. Aqui se mede quanto a pose
## seguida erra quando chega a calculada, quanto o pé de apoio anda no chão e quanto tempo se economiza.
const Bn := preload("res://scripts/athlete/bones.gd")
var falhas := 0
var n := 0


func ok(v: bool, o: String) -> void:
	n += 1
	if not v:
		falhas += 1
		print("FALHA ", o)


func _ready() -> void:
	Cast.stub = true
	AthleteBody.warm_up()
	var built := AthleteBody.build({"sexo": "m", "altura": 1.80})
	var cam := Camera3D.new()
	add_child(cam)
	cam.current = true
	# [quadros por segundo, distância, economia mínima]
	for caso: Array in [[120.0, 5.0, -1.0], [120.0, 25.0, 0.30], [144.0, 25.0, 0.35], [120.0, 60.0, 0.55], [60.0, 60.0, 0.30]]:
		await _caso(caso[0], caso[1], caso[2], cam, built)
	print("Ritmo da pose · %d verificações, %d falhas" % [n, falhas])
	get_tree().quit(1 if falhas > 0 else 0)


func _caso(hz: float, longe: float, poupa: float, cam: Camera3D, built: Dictionary) -> void:
	var a := Athlete.create({"sexo": "m", "altura": 1.80}, {"top_sleeve": -1.0, "top_hem": -0.3, "bot_leg": 0.3}, built)
	add_child(a)
	a.set_process(false)
	var m := Mover.new(a, Vector3.ZERO)
	var custo := [0.0, 0.0]
	var erros: Array[float] = []
	var pisa := [0.0, 0.0]
	var np := 0
	var dt := 1.0 / hz
	for f in roundi(hz * 5.0):
		var t := f * dt
		m.go(Vector3(0, 0, 14.0) if fposmod(t, 4.0) < 2.0 else Vector3(3.0, 0, -4.0), 6.0)
		m.step(dt)
		cam.global_position = m.p + Vector3(longe * 0.5 / tan(deg_to_rad(cam.fov) * 0.5), 1.0, 0)
		cam.look_at(m.p + Vector3.UP)
		await get_tree().process_frame
		var antes := [a.bone_pos(Bn.PE_E), a.bone_pos(Bn.PE_D)]
		# a pose que o jogo mostraria se este quadro também fosse seguido
		var prevista: Array = []
		var vai: bool = a._seg_ok and a._passo_dt > 0.0
		if vai:
			a._segue((a._owed + dt) / a._passo_dt)
			for b: int in [Bn.MAO_E, Bn.MAO_D, Bn.PE_E, Bn.PE_D, Bn.CABECA]:
				prevista.append(a.bone_pos(b))
		var t0 := Time.get_ticks_usec()
		a.tick(dt)
		var us := float(Time.get_ticks_usec() - t0)
		custo[1] += us
		var calculou: bool = a._owed == 0.0
		if calculou:
			custo[0] += us
			np += 1
			if vai and t > 0.5:
				var k := 0
				for b: int in [Bn.MAO_E, Bn.MAO_D, Bn.PE_E, Bn.PE_D, Bn.CABECA]:
					erros.append(a.bone_pos(b).distance_to(prevista[k]))
					k += 1
		if t > 0.5:
			for s in 2:
				var p := a.bone_pos(Bn.PE_E if s == 0 else Bn.PE_D)
				if p.y < 0.10:
					pisa[0] += Vector2(p.x - antes[s].x, p.z - antes[s].z).length()
					pisa[1] += dt
	erros.sort()
	var inteiro: float = custo[0] / np
	var medio: float = custo[1] / (hz * 5.0)
	print("%3.0f Hz a %2.0f m · pose calculada em %3.0f%% dos quadros · erro mediano %.1f mm, 95%% até %.1f mm · pé baixo anda %.2f m/s · %.0f µs em vez de %.0f" % [hz, longe, 100.0 * np / (hz * 5.0), erros[erros.size() / 2] * 1000.0, erros[int(erros.size() * 0.95)] * 1000.0, pisa[0] / maxf(pisa[1], 0.01), medio, inteiro])
	# o que importa é o que se vê: a essa distância a tela de 1080 linhas mostra 1080 / longe pixels por metro
	var px := 1080.0 / longe
	if poupa < 0.0:
		# de perto nenhum quadro é seguido: não há erro para ver
		ok(np == roundi(hz * 5.0), "%d Hz a %d m: de perto toda pose é calculada" % [hz, longe])
	else:
		ok(erros[erros.size() / 2] * px < 1.0, "%d Hz a %d m: erro mediano acima de um pixel" % [hz, longe])
		ok(erros[int(erros.size() * 0.95)] * px < 4.0, "%d Hz a %d m: erro acima de quatro pixels" % [hz, longe])
		ok(medio < inteiro * (1.0 - poupa), "%d Hz a %d m: economia" % [hz, longe])
	a.queue_free()
