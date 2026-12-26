class_name HoopNet
extends Node3D
## Rede da cesta de basquete: tiras de NetCloth presas só no aro, formando o funil. Não entram na física da bola do
## jogo (saem de NetCloth.nets): só reagem à passagem da bola, cuja posição vem de `src`.

var panels: Array = []
var src := Callable()              # devolve a posição da bola no mundo
var _last := Vector3.ZERO
var _seen := false


func build(r_top := 0.235, r_bot := 0.125, h := 0.42, n := 12) -> void:
	for i in n:
		var a0 := TAU * i / n
		var a1 := TAU * (i + 1) / n
		var A := Vector3(cos(a0) * r_top, -0.02, sin(a0) * r_top)
		var B := Vector3(cos(a1) * r_top, -0.02, sin(a1) * r_top)
		var C := Vector3(cos(a1) * r_bot, -h, sin(a1) * r_bot)
		var D := Vector3(cos(a0) * r_bot, -h, sin(a0) * r_bot)
		var p := NetCloth.make(self, A, B, C, D, {"aro":true,"cell": 0.046, "folga": 1.0, "barriga": 0.0, "malha": 0.14, "presa": "c", "cor": Color(0.98, 0.98, 0.98)})
		NetCloth.nets.erase(p)
		panels.append(p)


func _process(dt: float) -> void:
	if Replay.playing or not src.is_valid() or not Sport.draw_anim:
		return
	var p: Vector3 = src.call()
	var v := (p - _last) / maxf(dt, 0.0001) if _seen else Vector3.ZERO
	_last = p
	_seen = true
	var remaining := 0.0
	var active := false
	for n: NetCloth in panels:
		active = active or n.awake > 0.0
		n.step_ball(p, v, 0.12, dt, false)
		remaining = maxf(remaining, n.awake)
	if not active and remaining <= 0.0:
		return
	# Os painéis compartilham a posição e a velocidade nas costuras.
	for i in panels.size():
		var a: NetCloth = panels[i]
		a.awake = remaining
		var b: NetCloth = panels[(i + 1) % panels.size()]
		for j in range(1, a.NV):
			var u := (j + 1) * a.NU - 1
			var w := j * b.NU
			a.P[u] = (a.P[u] + b.P[w]) * 0.5
			a.Q[u] = (a.Q[u] + b.Q[w]) * 0.5
			b.P[w] = a.P[u]
			b.Q[w] = a.Q[u]
	# A bola afasta os fios também na saída do funil. A correção vale
	# nas duas bordas da costura e não libera os ganchos presos ao aro.
	var center := to_local(p)
	for n: NetCloth in panels:
		if center.length_squared() < 0.49:
			for k in n.P.size():
				if n.pin[k]:
					continue
				var d := n.P[k] - center
				if d.length_squared() < 0.123 * 0.123:
					var axis := d.normalized() if d.length_squared() > 0.000001 else Vector3(n.H[k].x, 0, n.H[k].z).normalized()
					var fix := axis * 0.123 - d
					n.P[k] += fix
					n.Q[k] += fix * 0.78
		n._draw_mesh()


## O impacto se propaga do aro para a boca inferior. Os ganchos continuam
## imóveis e a rede acompanha a direção e a velocidade da entrada.
func strike(pos: Vector3, velocity: Vector3, strength: float) -> void:
	var center := to_local(pos)
	var incoming := global_basis.inverse() * velocity
	var axis := Vector3(incoming.x, 0.0, incoming.z).limit_length(4.0)
	for n: NetCloth in panels:
		n.awake = 1.3
		for k in n.P.size():
			if n.pin[k]:
				continue
			var depth := n.uvs[k].y
			var weight := 1.0 - 0.55 * smoothstep(0.045, 0.34, Vector2(n.H[k].x - center.x, n.H[k].z - center.z).length())
			var expand := Vector3(n.H[k].x,0,n.H[k].z).normalized()
			var pull := expand * 1.35 * sin(PI*depth) + Vector3.DOWN * clampf(absf(incoming.y), 2.0, 6.0) * 0.7 + axis * 0.4
			n.Q[k] -= pull * (strength * weight * depth * n._last_dt)
