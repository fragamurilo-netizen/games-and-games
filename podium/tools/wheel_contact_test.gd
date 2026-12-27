extends Node
## Geometria e recepção sem montar estádio, elenco ou renderizador.
var checks := 0
var errors := 0


func _check(ok: bool, summary: String) -> void:
	checks += 1
	if not ok:
		errors += 1
		print("FALHA rodas · ", summary)


func _ready() -> void:
	for kind: String in ["bmx","mtb"]:
		var s := DirtRace.new()
		s.tipo = kind
		s.bk = kind
		s.W = 9.0 if kind == "bmx" else 5.4
		s.c = Venues.curve([Vector3.ZERO,Vector3(180,0,0),Vector3(290,0,35),Vector3(385,0,41)],0.25)
		s.L = s.c.get_baked_length()
		s._profile()
		var a := s._point(-0.3,1.72,0)
		var b := s._point(-2.5,1.72,0)
		_check(absf(a.distance_to(b)-2.2)<0.001,kind + " espaço da segunda fila")
		var model: Dictionary = Gear.BIKES[kind]
		var up := 0.0
		var down := 0.0
		var peak_error := 0.0
		var peak_jump := 0.0
		var last_y := 0.0
		for k in 3801:
			var pos := float(k)*0.10
			var support := s._support(pos,0.0,0.0)
			var y := s._clearance(support,support.y)
			up = maxf(up,support.y)
			down = minf(down,support.y)
			for wheel: float in [float(model.zf),float(model.zr)]:
				var actual := y + wheel * sin(support.y)
				var ground := s._ground(pos+wheel*cos(support.y),0.0)
				peak_error = maxf(peak_error,absf(actual-ground))
			if k > 0:
				peak_jump = maxf(peak_jump,absf(last_y-y))
			last_y = y
		_check(up>0.1 and down < -0.1,kind + " subida e descida")
		_check(peak_error < 0.045,kind + " erro de apoio %.4f m" % peak_error)
		_check(peak_jump < 0.13,kind + " variação vertical %.4f m" % peak_jump)
		var flat := s._support(0,0,0)
		for tilt: float in [-0.32,0.0,0.34]:
			var root := s._clearance(flat,tilt)
			var rear := root + sin(tilt)*float(model.zr) - flat.z
			var front := root + sin(tilt)*float(model.zf) - flat.w
			_check(absf(minf(rear,front))<0.00001,kind + " primeiro contato")
		if kind == "mtb":
			var stone: Array = s.rocks[0]
			_check(s._ground(stone[0],stone[1])>s.height(stone[0],stone[1]),"MTB roda sobe na pedra")
		s.free()
	print("Apoio das rodas · %d verificações · %d falhas" % [checks, errors])
	get_tree().quit(int(errors>0))
