extends RefCounted
## Matrizes originais. As coordenadas usam a folha vertical do ateliê.
## Uma lembrança da obra pode vir da arquitetura, de um objeto ou da luz.

static func _p(xy: Array) -> PackedVector2Array:
	var a := PackedVector2Array()
	for i in range(0, xy.size(), 2): a.append(Vector2(xy[i], xy[i+1]))
	return a


static func _forma(s: Svg, xy: Array, c: Color) -> void:
	s.pinta(Svg.reta(_p(xy)), c)


static func _traco(s: Svg, xy: Array, c: Color, l: float) -> void:
	s.traco(Svg.reta(_p(xy), false), c, l)


static func _cidade(s: Svg, c: Array, r: RandomNumberGenerator) -> void:
	# A cidade reaparece no vidro de uma objetiva em primeiro plano.
	s.em(Vector2(1.03, 1.02), 1.0, -13)
	s.pinta(Svg.ret(-0.84,-0.42,1.68,0.9,0.06), c[0])
	s.pinta(Svg.ret(-0.78,-0.39,1.55,0.16,0.02), c[1])
	s.pinta(Svg.ret(-0.61,-0.54,0.29,0.13,0.02), c[0])
	s.pinta(Svg.ret(0.36,-0.365,0.26,0.09), c[2])
	for i in 7: _traco(s, [-0.7+i*0.025,-0.14,-0.7+i*0.025,0.36],Color(c[3],0.39),0.008)
	for i in 6: s.pinta(Svg.oval(Vector2.ZERO,0.58-i*0.025,0.58-i*0.025), c[0] if i%2 == 0 else c[1])
	s.recorta(Svg.oval(Vector2.ZERO,0.45,0.45))
	s.em(Vector2(-1,-1.65),1.0,0)
	Fundos.desenha(s,"morro",c,r.randi(),1.63,220)
	s.fecha(2)
	s.traco(Svg.curva(_p([-0.34,-0.05,-0.26,-0.23,-0.04,-0.34])),Color(c[2],0.67),0.032)
	s.fecha()


static func _jardim(s: Svg, c: Array) -> void:
	# Um lance de escada iluminado atravessa a casa em corte.
	Fundos._ceu(s,c[1],c[2],1.3)
	s.pinta(Svg.ret(0,1.3,2,1.7),c[3].darkened(0.36))
	s.pinta(Svg.ret(-0.05,0.55,1.8,0.91),c[0])
	for i in 8:
		s.pinta(Svg.ret(0.02+i*0.211,0.62,0.192,0.75),c[1].darkened(0.14+0.06*i))
		_forma(s,[0.02+i*0.211,0.62,0.21+i*0.211,0.62,0.02+i*0.211,0.91],Color(c[2],0.1))
	s.pinta(Svg.ret(0.58,0.29,1.5,0.34),c[0])
	s.pinta(Svg.ret(0.54,0.52,1.54,0.06),c[2])
	for i in 11:
		s.pinta(Svg.ret(0.10+0.126*i,1.61-0.089*i,0.136,0.09),c[2].darkened(i*0.036))
		s.pinta(Svg.ret(0.10+0.126*i,1.61-0.089*i,0.136,0.015),Color.WHITE)
	_forma(s,[0.09,1.70,1.48,0.72,1.48,1.23,0.11,2.02],Color(c[0],0.88))
	_forma(s,[0.09,1.7,1.47,1.62,2.1,2.2,0.22,1.8],Color(c[0],0.26))
	s.pinta(Svg.oval(Vector2(1.53,1.59),0.1,0.025),Color(c[0],0.7))
	s.pinta(Svg.oval(Vector2(1.54,1.53),0.075,0.075),Color("b13735"))
	s.pinta(Svg.oval(Vector2(1.51,1.5),0.022,0.022),Color(c[2],0.77))
	s.forma(Svg.ret(0,1.8,2,1.2),s.linear(Vector2(0,1.8),Vector2(0,3),[[0.0,Color(c[0],0.0)],[1.0,c[0]]]))


static func _abismo(s: Svg, c: Array, r: RandomNumberGenerator) -> void:
	# A água vista de baixo. A barbatana corta os círculos do sonar.
	Fundos._ceu(s,c[2],c[0],2.5,c[1])
	for i in 22:
		var x := r.randf_range(-0.6,2.3)
		_forma(s,[x,0,x+0.13,0,0.4+x*0.32,1.8],Color(c[2],r.randf_range(0.025,0.12)))
	for i in 9:
		s.traco(Svg.oval(Vector2(1.04,1.1),0.25+i*0.105,0.135+i*0.043),Color(c[2],0.44-0.04*i),0.009)
	s.pinta(Svg.curva(_p([0.54,1.16,0.68,1.01,0.72,0.82,0.68,0.58,0.68,0.58,0.91,0.73,1.15,1.05,1.39,1.18,1.39,1.18]),true),c[0])
	for i in 90:
		var x := r.randf_range(0.0,2.0)
		var y := r.randf_range(1.13,1.63)
		_traco(s,[x,y,x+r.randf_range(0.03,0.15),y-0.008],Color(c[2],0.45),0.007)
	s.pinta(Svg.oval(Vector2(1.42,1.46),0.046,0.011),c[3])


static func _quimica(s: Svg, c: Array, r: RandomNumberGenerator) -> void:
	for i in 28:
		var y := r.randf_range(0.12,1.1)
		s.borrao(Vector2(0.94+0.23*sin(y*7)+r.randf_range(-0.08,0.08),y),0.12+y*0.2,0.14,Color(c[2],0.20))
	s.em(Vector2(1,0.89),0.73,14)
	Motivos.desenha(s,"atomo",Color(c[0],0.64),c[0],c[1])
	s.fecha()
	_forma(s,[0.86,1.08,0.86,1.29,0.56,1.76,1.41,1.76,1.11,1.29,1.11,1.08],Color(c[1],0.48))
	_forma(s,[0.75,1.48,1.24,1.50,1.38,1.74,0.6,1.74],c[0])
	_traco(s,[0.8,1.05,0.88,1.05,0.88,1.3,0.56,1.78,1.42,1.78,1.1,1.3,1.1,1.05,1.17,1.05],c[0],0.024)
	for i in 4: _traco(s,[0.8-i*0.053,1.49+0.077*i,0.88-i*0.053,1.49+0.077*i],c[2],0.013)


static func desenha(s: Svg, e: Dictionary, c: Array) -> bool:
	if not e.get("estudo",false): return false
	var r := RandomNumberGenerator.new()
	r.seed = e.semente
	match e.referencia:
		"Q220741": _cidade(s,c,r)
		"Q61448040": _jardim(s,c)
		"Q189505": _abismo(s,c,r)
		"Q1079": _quimica(s,c,r)
		"Q83495":
			for i in 36:
				var x := i * 0.058
				var y := r.randf_range(-1.8,0.54)
				for j in 19:
					var k := y+j*0.067
					_traco(s,[x,k,x,k+0.034,x+0.023,k+0.034],Color(c[3],j*0.026),0.009)
			s.em(Vector2(1,1.15),1.16,0)
			Motivos.desenha(s,"digital",c[3],c[2],c[0])
			s.fecha()
		"Q19798734":
			s.borrao(Vector2(1,1.69),0.95,0.5,Color(c[3],0.78))
			s.em(Vector2(1.01,1.55),0.88,-3)
			Motivos.desenha(s,"bicicleta",c[0],c[0],c[0])
			s.fecha()
			for i in 16:
				var a := Vector2(r.randf_range(-0.3,2.1),0.0)
				var b := a+Vector2(r.randf_range(-0.2,0.22),r.randf_range(0.6,1.4))
				s.traco(Svg.curva(PackedVector2Array([a,a.lerp(b,0.4)+Vector2(0.08,-0.02),b])),Color(c[0],0.84),0.017)
		_:
			return false
	return true
