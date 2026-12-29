extends Node
## Bola do futebol contra medidas de verdade: teste de quique e de rolagem da FIFA, curva da falta, passe que chega na
## velocidade certa e giro para trás que segura a bola alta. bash tools/run.sh bola_campo_test
const R := 0.11
var n := 0
var ruim := 0


func _ready() -> void:
	_quique()
	_rolagem()
	_escorrega()
	_curva()
	_passe()
	_lancamento()
	print("Bola no campo · %d verificações, %d falhas" % [n, ruim])
	get_tree().quit(int(ruim > 0))


func _ve(ok: bool, o: String) -> void:
	n += 1
	if not ok:
		ruim += 1
		print("FALHA ", o)


func _anda(q: Array, T: float, hz: float, freio := 0.42, pula := 0.80, tipo := "futebol") -> void:
	for i in roundi(T * hz):
		BolaCampo.passo(q, tipo, R, freio, pula, 1.0, 1.0 / hz)


## Solta de 2 m: a grama profissional devolve de 0,60 a 1,00 m; o piso de futsal, de 0,50 a 0,65 m com a bola pesada.
func _quique() -> void:
	for c: Array in [["futebol", 0.80, 0.60, 1.00], ["futsal", 0.976, 0.48, 0.70]]:
		for hz: float in [30.0, 60.0, 120.0]:
			var q := [Vector3(0, 2.0 + R, 0), Vector3.ZERO, Vector3.ZERO]
			var topo := 0.0
			var bateu := false
			for i in int(hz * 1.6):
				_anda(q, 1.0 / hz, hz, 0.42, c[1], c[0])
				bateu = bateu or (q[1] as Vector3).y > 0.5
				if bateu:
					topo = maxf(topo, (q[0] as Vector3).y - R)
			_ve(topo > c[2] and topo < c[3], "quique %s a %d Hz: %.2f m" % [c[0], hz, topo])
			if hz == 60.0:
				print("QUIQUE %s · 2,00 m devolve %.2f m" % [c[0], topo])


## Rampa da FIFA: sai rolando a 3,4 m/s e anda de 4 a 10 m.
func _rolagem() -> void:
	for freio: float in [0.36, 0.42, 0.50]:
		var fim := Vector2.ZERO
		for hz: float in [30.0, 60.0, 120.0]:
			var v := Vector3(0, 0, 3.4)
			var q := [Vector3(0, R, 0), v, BolaCampo.rolando(v, R)]
			_anda(q, 12.0, hz, freio)
			var d: float = (q[0] as Vector3).z
			_ve(d > 4.0 and d < 10.0 and (q[1] as Vector3).is_zero_approx(), "rolagem %.2f: %.2f m" % [freio, d])
			if hz == 30.0:
				fim.x = d
			else:
				_ve(absf(d - fim.x) < 0.05, "rolagem igual em %d Hz" % hz)
		print("ROLAGEM freio %.2f · %.1f m" % [freio, fim.x])


## Batida sem giro no chão: escorrega, passa a rolar a uns 60% da velocidade e nunca ganha energia.
func _escorrega() -> void:
	var q := [Vector3(0, R, 0), Vector3(0, 0, 8.0), Vector3.ZERO]
	var antes := 64.0
	var rolou := false
	for i in 180:
		_anda(q, 1.0 / 60.0, 60.0)
		var v: Vector3 = q[1]
		var w: Vector3 = q[2]
		var e := v.length_squared() + 0.667 * R * R * w.length_squared()
		_ve(e <= antes + 0.001, "energia no quadro %d" % i)
		antes = e
		if not rolou and absf(w.x * R - v.z) < 0.06:
			rolou = true
			_ve(i > 12 and v.z < 5.4 and v.z > 2.5, "passa a rolar a %.1f m/s no quadro %d" % [v.z, i])
	_ve(rolou, "a bola acaba rolando")


## Falta de 25 m a 27 m/s com 9 voltas por segundo: a curva fica entre 1,5 e 4 m.
func _curva() -> void:
	var v := Vector3(0, 6.6, -26.0)
	var a := [Vector3(0, R, 0), v, Vector3.ZERO]
	var b := [Vector3(0, R, 0), v, Vector3(0, 57.0, 0)]
	_anda(a, 1.0, 60.0)
	_anda(b, 1.0, 60.0)
	var d: float = absf((b[0] as Vector3).x - (a[0] as Vector3).x)
	_ve(d > 1.5 and d < 4.0 and (b[0] as Vector3).x < 0.0, "curva da falta: %.2f m" % d)
	print("FALTA · %.2f m de curva em 25 m" % d)


func _passe() -> void:
	for freio: float in [0.24, 0.36, 0.42, 0.55, 0.92]:
		for d: float in [3.0, 8.0, 15.0, 26.0]:
			for enfia: bool in [false, true]:
				var g := TeamSport.ground_pass(d, enfia, freio)
				var v := Vector3(0, 0, g.x)
				var q := [Vector3(0, R, 0), v, BolaCampo.rolando(v, R)]
				_anda(q, g.y, 240.0, freio)
				if g.x < 27.9:
					_ve(absf((q[0] as Vector3).z - d) < 0.15, "passe de %.0f m no piso %.2f para em %.2f" % [d, freio, (q[0] as Vector3).z])
				if freio == 0.42 and not enfia:
					print("PASSE %2.0f m · sai a %.1f, chega a %.1f m/s em %.2f s" % [d, g.x, (q[1] as Vector3).length(), g.y])
				_ve((q[1] as Vector3).length() < 11.0, "passe de %.0f m chega forte demais" % d)


## O mesmo lançamento de 35 m com giro para trás corre menos depois de cair.
func _lancamento() -> void:
	var corre := []
	for giro: float in [0.0, 36.0]:
		var de := Vector3(0, R, 0)
		var w := Vector3(-giro, 0, 0)
		var q := [de, BolaCampo.mira("futebol", de, Vector3(0, 0.4, 35.0), 2.0, w), w]
		var topo := 0.0
		for i in 60 * 9:
			_anda(q, 1.0 / 60.0, 60.0)
			topo = maxf(topo, (q[0] as Vector3).y)
		corre.append((q[0] as Vector3).z - 35.0)
		_ve(topo > 3.0 and topo < 9.0, "altura do lançamento: %.1f m" % topo)
	_ve(corre[1] < corre[0] - 1.0 and corre[1] > 2.0, "giro para trás segura a bola: %s" % [corre])
	print("LANÇAMENTO · corre %.1f m sem giro, %.1f m com giro para trás" % corre)
