class_name HoopNet
extends Node3D
## Rede da cesta de basquete: tiras de NetCloth presas só no aro, formando o funil. Não entram na física da bola do
## jogo (saem de NetCloth.nets): só reagem à passagem da bola, cuja posição vem de `src`.

var panels: Array = []
var src := Callable()              # devolve a posição da bola no mundo
var _last := Vector3.ZERO
var _seen := false


func build(r_top := 0.235, r_bot := 0.125, h := 0.42, n := 8) -> void:
	for i in n:
		var a0 := TAU * i / n
		var a1 := TAU * (i + 1) / n
		var A := Vector3(cos(a0) * r_top, -0.02, sin(a0) * r_top)
		var B := Vector3(cos(a1) * r_top, -0.02, sin(a1) * r_top)
		var C := Vector3(cos(a1) * r_bot, -h, sin(a1) * r_bot)
		var D := Vector3(cos(a0) * r_bot, -h, sin(a0) * r_bot)
		var p := NetCloth.make(self, A, B, C, D, {"cell": 0.046, "folga": 1.0, "barriga": 0.0, "malha": 0.14, "presa": "c", "cor": Color(0.98, 0.98, 0.98)})
		NetCloth.nets.erase(p)
		panels.append(p)


func _process(dt: float) -> void:
	if not src.is_valid() or not Sport.draw_anim:
		return
	var p: Vector3 = src.call()
	var v := ((p - _last) / maxf(dt, 1.0 / 120.0)).limit_length(14.0) if _seen else Vector3.ZERO
	_last = p
	_seen = true
	for n: NetCloth in panels:
		n._step([p, v], 0.12, 1.0 / 60.0)
