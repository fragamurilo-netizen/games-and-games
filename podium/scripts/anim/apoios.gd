class_name Apoios
extends RefCounted
## Pés plantados. Na espera e no passo curto cada pé guarda o ponto do mundo onde pisou e só sai dali quando o corpo já
## passou dele ou girou demais: um pé por vez, o do lado para onde se vai primeiro, sem cruzar e sem deslizar.

var at: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]     # onde está a planta de cada pé, no mundo
var rumo := [0.0, 0.0]             # para onde cada ponta aponta (rad)
var u := [-1.0, -1.0]              # passo em curso, 0 a 1; -1 plantado
var alto := [0.0, 0.0]
var vivo := false
var _de: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _para: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _rumo0 := [0.0, 0.0]
var _ultimo := 1


## Começa de onde os pés estão agora, vindos de outro movimento.
func assume(l: Vector3, r: Vector3, gira: float) -> void:
	at = [Vector3(l.x, 0, l.z), Vector3(r.x, 0, r.z)]
	rumo = [gira, gira]
	u = [-1.0, -1.0]
	alto = [0.0, 0.0]
	vivo = true


## x: corpo no mundo. pes: base pedida pela postura, no corpo. s: escala da perna.
func passo(x: Transform3D, gira: float, pes: Array[Vector3], v: Vector3, s: float, dt: float, spin := 0.0) -> void:
	var sp := Vector2(v.x, v.z).length()
	var dur := lerpf(0.31, 0.19, clampf(sp / 2.2, 0.0, 1.0))
	# Na meia-volta, o pé livre abre na direção em que o quadril vai
	# estar quando ele pousar. O outro fica plantado até a troca.
	var pivot := smoothstep(0.9, 6.6, absf(spin))
	dur = lerpf(dur, 0.133, pivot)
	var lead := clampf(spin * dur * 0.47, -0.54, 0.54) * pivot
	var target := x.rotated_local(Vector3.UP, lead) if pivot > 0.0 else x
	var quer: Array[Vector3] = [target * Vector3(pes[0].x, 0, pes[0].z), target * Vector3(pes[1].x, 0, pes[1].z)]
	for i in 2:
		quer[i].y = 0.0
		if not vivo or (at[i] - quer[i]).length() > 0.95 * s:
			assume(quer[0], quer[1], gira)
			break
	for i in 2:
		if u[i] < 0.0:
			continue
		u[i] = float(u[i]) + dt / dur
		var k := minf(u[i], 1.0)
		# cai um pouco à frente do corpo, para o corpo passar por cima dele
		if k < 0.78:
			_para[i] = _para[i].lerp(quer[i] + v * dur * 0.55, 1.0 - exp(-dt * 24.0))
		var e := smoothstep(0.0, 1.0, k)
		at[i] = _de[i].lerp(_para[i], e)
		rumo[i] = lerp_angle(_rumo0[i], gira + lead * (1.0 - e), e)
		alto[i] = sin(PI * k) * clampf(0.030 + 0.13 * _de[i].distance_to(_para[i]), 0.030, 0.085) * s
		if k >= 1.0:
			u[i] = -1.0
			alto[i] = 0.0
			_ultimo = i
	var no_ar := int(float(u[0]) >= 0.0) + int(float(u[1]) >= 0.0)
	if no_ar == 2 or no_ar == 1 and (sp < 1.1 or maxf(u[0], u[1]) < 0.74):
		return
	var melhor := -1
	var nota := lerpf(0.075, 0.045, clampf(sp / 1.2, 0.0, 1.0)) * s
	for i in 2:
		if float(u[i]) >= 0.0:
			continue
		var falta := at[i].distance_to(quer[i] + v * dur * 0.30)
		var torce := absf(wrapf(gira - float(rumo[i]), -PI, PI))
		var n := maxf(falta, 0.0) + maxf(0.0, torce - 0.12) * 0.22 * s
		if n > nota:
			if pivot > 0.0:
				n += 0.11 * s * pivot * signf(spin) * (1.0 if i == 0 else -1.0)
			if sp > 0.15:
				var lado := x.basis.x.normalized() * (1.0 if i == 0 else -1.0)
				n += 0.10 * s * lado.dot(v / sp)
			if i == _ultimo:
				n -= 0.09 * s
			if melhor < 0 or n > nota:
				nota = maxf(nota, n)
				melhor = i
	if melhor >= 0:
		u[melhor] = 0.0
		_de[melhor] = at[melhor]
		_para[melhor] = quer[melhor] + v * dur * 0.55
		_rumo0[melhor] = rumo[melhor]


## De que lado está o peso: -1 no pé direito, 1 no esquerdo, 0 nos dois.
func peso() -> float:
	return (sin(PI * minf(u[1], 1.0)) if float(u[1]) >= 0.0 else 0.0) - (sin(PI * minf(u[0], 1.0)) if float(u[0]) >= 0.0 else 0.0)
