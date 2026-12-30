extends RefCounted
## Exposição curta da câmera de TV. Só recebe os ossos da pose já resolvida.
## A câmera e o jogo pausado não criam velocidade no corpo.
const J := preload("res://scripts/ui/fight2d/loose_body_3d.gd")
const TIPS := [J.WR, J.WR+1, J.TO, J.TO+1]
const JOINTS := [J.EL, J.EL+1, J.KN, J.KN+1]
const EXPOSURE := 1.0/145.0
var _last := PackedVector3Array()
var _side := -1
var _phase := 0.0
var tip := Vector4.ZERO
var hinge := Vector3.ZERO
var displacement := Vector3.ZERO


func clear() -> void:
	_side = -1
	_clear_image()


func sample(side: int, phase: float, hit: float, points: PackedVector3Array, frame: Transform3D, unit: float, dt: float) -> void:
	_clear_image()
	if points.size()!=J.COUNT or unit<=0.0 or side not in [0,1] or dt<=0.0 or dt>.075:
		_side = -1
		return
	var follow := side==_side and phase>_phase and phase-_phase<.28
	_phase = phase
	_side = side
	_last.resize(4)
	var speed := 0.
	# A ponta mais rápida governa a exposição. Descontar a troca de base
	# e os saltos de tempo. O quadro marcado do contato permanece nítido.
	for i in 4:
		var p := frame * points[TIPS[i]]
		var delta := p-_last[i]
		_last[i] = p
		if not follow:
			continue
		var rate := delta.length()/(dt*unit)
		if rate <= maxf(speed,7.) or rate>100.:
			continue
		speed = rate
		var amount := smoothstep(7.,23.,rate)*smoothstep(.004,.068,absf(phase-hit))
		displacement = delta.limit_length(40.*dt*unit)*(amount*EXPOSURE/dt)
		hinge = frame * points[JOINTS[i]]
		tip = Vector4(p.x,p.y,p.z,(.60 if i<2 else .55)*unit)


func _clear_image() -> void:
	tip = Vector4.ZERO
	displacement = Vector3.ZERO
