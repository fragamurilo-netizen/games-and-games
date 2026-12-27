extends Node
## Confere a física das bolas, do ar e dos pisos. Sem tela: bash tools/run.sh fisica_test
## Referências publicadas: golfe (TrackMan), quedas de tênis, mesa, basquete, futebol e futsal (regras das federações), ar (ISA).
## São estimativas nossas, só para pegar erro grosseiro: saque de tênis, topspin, diferença entre pisos, falta e rebatida.
var bad := 0


func _ok(nome: String, v: float, alvo: float, folga: float) -> void:
	var certo := absf(v - alvo) <= folga
	if not certo:
		bad += 1
	print("%s %-46s %8.3f   (referência %.3f ± %.3f)" % ["OK    " if certo else "FALHOU", nome, v, alvo, folga])


func _ready() -> void:
	Ar.calmo()
	var rpm := TAU / 60.0
	# golfe: médias do PGA Tour (TrackMan)
	for q: Array in [["driver", 74.7, 10.9, 2686.0, 251.0, 29.0, 38.0], ["ferro 6", 56.8, 14.1, 6231.0, 167.0, 27.0, 50.0], ["pitching wedge", 45.6, 24.2, 9304.0, 124.0, 27.0, 52.0]]:
		var a := deg_to_rad(float(q[2]))
		var f := Bola.voo("golfe", Vector3.ZERO, Vector3(cos(a), sin(a), 0) * float(q[1]), Vector3(0, 0, 1) * float(q[3]) * rpm)
		_ok("golfe %s, voo (m)" % q[0], (f["p"] as Vector3).x, q[4], float(q[4]) * 0.05)
		_ok("golfe %s, altura (m)" % q[0], f["topo"], q[5], 3.5)
		var v: Vector3 = f["v"]
		_ok("golfe %s, queda (graus)" % q[0], rad_to_deg(atan2(-v.y, v.x)), q[6], 9.0)
	# tênis: saque de 193 km/h chega ao quique com uns 75% da velocidade
	var s := Bola.voo("tenis", Vector3(0, 2.7, 0), Vector3(53.6, -5.4, 0), Vector3(0, 0, -100))
	_ok("tênis, saque: velocidade no quique / saída", (s["v"] as Vector3).length() / 53.9, 0.75, 0.05)
	# queda livre de 2,54 m no piso duro: volta entre 1,35 e 1,47 m (regra da ITF)
	_ok("tênis, queda de 2,54 m volta a (m)", _solta("tenis", 2.54, "dura", 1.0 / 0.97), 1.41, 0.06)
	_ok("mesa, queda de 0,30 m volta a (m)", _solta("mesa", 0.30, "mesa"), 0.245, 0.015)
	_ok("basquete, queda de 1,80 m volta a (m)", _solta("basquete", 1.80, "madeira") + 0.24, 1.40, 0.09)
	_ok("futebol, queda de 2,0 m na grama volta a (m)", _solta("futebol", 2.0, "grama"), 0.75, 0.15)
	_ok("futsal, queda de 2,0 m volta a (m)", _solta("futsal", 2.0, "madeira"), 0.575, 0.075)
	# ordem dos pisos no tênis: depois do quique a grama deixa mais velocidade e sai baixa, o saibro freia e sobe
	var r := {}
	for piso: String in ["grama_tenis", "dura", "saibro"]:
		var o := Bola.quica("tenis", Vector3(27, -7.5, 0), Vector3(0, 0, -150), Vector3.UP, Piso.de(piso))
		var v: Vector3 = o[0]
		r[piso] = v
		print("       tênis em %-12s sai a %.1f m/s, ângulo %.1f graus, giro %d rpm" % [piso, v.length(), rad_to_deg(atan2(v.y, v.x)), int((o[1] as Vector3).length() / rpm)])
	_ok("tênis, saibro mais lento que a grama (m/s)", r["grama_tenis"].x - r["saibro"].x, 4.0, 3.0)
	_ok("tênis, saibro mais alto que a grama (m/s)", r["saibro"].y - r["grama_tenis"].y, 1.7, 0.8)
	# topspin mergulha: mesma saída, 3000 rpm para a frente cai antes
	var chapada := Bola.voo("tenis", Vector3(0, 1, 0), Vector3(30, 5, 0))
	var top := Bola.voo("tenis", Vector3(0, 1, 0), Vector3(30, 5, 0), Vector3(0, 0, -3000 * rpm))
	_ok("tênis, topspin encurta o voo (fração)", (top["p"] as Vector3).x / (chapada["p"] as Vector3).x, 0.72, 0.08)
	# futebol: falta de 25 m a 27 m/s e 8 voltas por segundo desvia entre 2 e 4 m
	var c := Bola.voo("futebol", Vector3(0, 0.11, 0), Vector3(26, 7, 0), Vector3(0, 50, 0), Vector3.ZERO, 1.2)
	_ok("futebol, curva da falta por 25 m (m)", absf((c["p"] as Vector3).z) * pow(25.0 / (c["p"] as Vector3).x, 2.0), 3.0, 1.2)
	# beisebol: 100 mph a 28 graus com 2000 rpm voa uns 120 m
	var bb := Bola.voo("beisebol", Vector3(0, 1, 0), Vector3(cos(0.489), sin(0.489), 0) * 44.7, Vector3(0, 0, 2000 * rpm))
	_ok("beisebol, rebatida de 161 km/h a 28 graus (m)", (bb["p"] as Vector3).x, 119.0, 8.0)
	# a queda do arrasto tem de cair na faixa de Reynolds dos túneis de vento: vôlei 1,1 a 3,0 x 10^5, futebol 1,3 a 3,3
	_ok("vôlei, Reynolds da queda do arrasto (x 10^5)", _reynolds("volei"), 2.05, 0.95)
	_ok("futebol, Reynolds da queda do arrasto (x 10^5)", _reynolds("futebol"), 2.3, 1.0)
	# ar
	_ok("ar seco a 15 °C ao nível do mar (kg/m³)", Ar.densidade(15, 0, 0), 1.225, 0.002)
	_ok("ar em 2240 m a 20 °C (Cidade do México)", Ar.densidade(20, 0.4, 2240), 0.915, 0.02)
	# mira: chega no alvo com vento e efeito
	var alvo := Vector3(28, 1.6, 6)
	var v0 := Bola.mira("futebol", Vector3(0, 0.11, 0), alvo, 1.5, Vector3(0, 40, 0), Vector3(-6, 0, 3))
	var q := [Vector3(0, 0.11, 0), v0, Vector3(0, 40, 0)]
	for i in 90:
		q = Bola.passo("futebol", q[0], q[1], q[2], Vector3(-6, 0, 3), 1.0 / 60.0)
	_ok("mira com vento e efeito, erro (m)", (q[0] as Vector3).distance_to(alvo), 0.0, 0.08)
	# quique nunca cria energia
	var pior := -1.0
	var rg := RandomNumberGenerator.new()
	rg.seed = 3
	for tipo: String in Bola.K:
		for piso: String in Piso.P:
			for i in 60:
				var v := Vector3(rg.randf_range(-40, 40), -rg.randf_range(0.5, 30), rg.randf_range(-40, 40))
				var w := Vector3(rg.randf_range(-300, 300), rg.randf_range(-300, 300), rg.randf_range(-300, 300))
				var o := Bola.quica(tipo, v, w, Vector3.UP, Piso.de(piso, rg.randf()))
				pior = maxf(pior, _energia(tipo, o[0], o[1]) / _energia(tipo, v, w))
	_ok("quique: maior energia de saída / entrada", pior, 0.9, 0.1001)
	var t0 := Time.get_ticks_usec()
	for i in 200:
		Bola.mira("futebol", Vector3.ZERO, alvo, 1.5, Vector3(0, 40, 0))
	print("       mira de 1,5 s custa %.2f ms" % ((Time.get_ticks_usec() - t0) / 200000.0))
	print("FALHOU %d medidas" % bad if bad else "OK  física das bolas confere")
	print("Física em voo · %d falhas" % bad)
	get_tree().quit(1 if bad else 0)


func _solta(tipo: String, h: float, piso: String, k := 1.0) -> float:
	var f := Bola.voo(tipo, Vector3(0, h, 0), Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, 0.0, 1.0 / 240.0)
	var ps := Piso.de(piso).duplicate()
	ps["e"] = float(ps["e"]) * k
	var o := Bola.quica(tipo, f["v"], Vector3.ZERO, Vector3.UP, ps)
	return float(Bola.voo(tipo, Vector3.ZERO, o[0], Vector3.ZERO, Vector3.ZERO, 0.0, 1.0 / 240.0)["topo"])


func _reynolds(tipo: String) -> float:
	var b: Dictionary = Bola.K[tipo]
	return float(b["vc"]) * float(b["r"]) * 2.0 / 1.5e-5 / 1.0e5


func _energia(tipo: String, v: Vector3, w: Vector3) -> float:
	var b: Dictionary = Bola.K[tipo]
	return v.length_squared() + float(b["i"]) * pow(float(b["r"]), 2.0) * w.length_squared()
