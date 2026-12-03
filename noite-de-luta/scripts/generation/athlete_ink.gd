class_name AthleteInk
extends RefCounted
## Motivos fechados e reutilizáveis. O suporte deforma a tinta junto da pele.
## A semente escolhe o desenho; não há ruído nem sorteios da carreira.

static func side(seed_value: int) -> float:
	var r := RandomNumberGenerator.new()
	r.seed = hash([seed_value,"tatuagem"])
	return -1.0 if r.randf()<0.5 else 1.0

static func paths(seed_value: int, zone: int = 0) -> Array:
	var out: Array = []
	var kind := posmod(hash([seed_value,"ink",zone]),3)
	if kind==0: # roseta: pétalas contínuas, sem círculos sobrepostos ao acaso
		for ring in 2:
			var line := PackedVector2Array()
			for i in 65:
				var a := TAU*i/64.0
				var radius := (0.57+0.2*cos(a*6.0))*(1.0-ring*0.47)
				line.append(Vector2(cos(a),sin(a))*radius)
			out.append(line)
	elif kind==1: # faixas geométricas com repetição e espaço negativo
		for row in 4:
			var line := PackedVector2Array()
			for i in 13:
				var x := lerpf(-0.85,0.85,i/12.0)
				line.append(Vector2(x,-0.7+row*0.38+0.15*absf(sin(x*PI*2))))
			out.append(line)
	else: # ramo, folhas pareadas em torno de um eixo
		out.append(PackedVector2Array([Vector2(-0.25,0.85),Vector2(0,0),Vector2(0.18,-0.85)]))
		for row in 4:
			for sx: float in [-1.0,1.0]:
				var y := -0.6+row*0.36
				var c := Vector2(-y*0.2,y)
				out.append(PackedVector2Array([c,c+Vector2(sx*0.3,-0.26),c+Vector2(sx*0.54,-0.21),c+Vector2(sx*0.28,0.02),c]))
	return out

static func project(path: PackedVector2Array, center: Vector2, radius: Vector2, side_value: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in path:
		# Projeção cilíndrica: o motivo comprime nas bordas e curva com o deltoide.
		out.append(center+Vector2(sin(p.x*1.1)*radius.x,p.y*radius.y+side_value*p.x*radius.y*0.12))
	return out
