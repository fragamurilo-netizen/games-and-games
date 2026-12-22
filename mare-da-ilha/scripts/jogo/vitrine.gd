class_name Vitrine
extends Node3D
## Provador na areia, com o mar atrás: mostra o surfista ou a prancha ao vivo enquanto se escolhe.

var se: Sessao
var atleta: Atleta = null
var prancha: Prancha3D = null
var modo := "corpo"              # corpo, rosto, prancha
var _t := 0.0
var _troca := {}
var _esp := 0.0
var _giro := 0.0
var giro_quer := 0.0
var _cam_o := Vector3.ZERO
var _cam_a := Vector3.ZERO
var _fov := 30.0
var _novo := true
var lado_tela := -0.30           # desloca o assunto para a direita da tela
var o := Vector3.ZERO


func montar(s: Sessao) -> void:
	se = s
	var l := float(s.mar.lado)
	var x := -l * 14.0
	var z := s.mar.praia_z(x) + (11.0 if not s.mar.aberto else 0.0)
	o = Vector3(x, s.mar.chao(x, z), z)
	if s.mar.aberto:
		o.y = 0.4
	_novo = true


func mostrar(f: Dictionary, pr: Dictionary, m := "corpo", ja := false) -> void:
	modo = m
	_troca = {"f": f.duplicate(true), "p": pr.duplicate(true)}
	_esp = 0.0 if ja else 0.16


func _faz() -> void:
	var f: Dictionary = _troca["f"]
	var p: Dictionary = _troca["p"]
	_troca = {}
	if modo == "prancha":
		if atleta != null:
			atleta.visible = false
		if prancha == null:
			prancha = Prancha3D.new()
			add_child(prancha)
		prancha.visible = true
		prancha.montar(p)
		prancha.molhar(0.0)
		return
	if prancha != null:
		prancha.visible = false
	if atleta != null:
		atleta.s.queue_free()
		atleta.queue_free()
	var s := Surfista.new()
	add_child(s)
	s.montar(se.mar, f, p)
	atleta = Atleta.new()
	add_child(atleta)
	atleta.montar(s, f, p)
	atleta.leque.visible = false
	s.por(o, Vector3(0, 0, 1), Surfista.TERRA)
	s.na_mao = modo != "rosto"


func limpar() -> void:
	if atleta != null:
		atleta.s.queue_free()
		atleta.queue_free()
		atleta = null
	if prancha != null:
		prancha.queue_free()
		prancha = null
	_novo = true


func passo(d: float, cam: Camera3D) -> void:
	_t += d
	if not _troca.is_empty():
		_esp -= d
		if _esp <= 0.0:
			_faz()
	_giro = lerp_angle(_giro, giro_quer, 1.0 - exp(-d * 5.0))
	var alt := 1.75
	if atleta != null and modo != "prancha":
		alt = atleta.corpo.alt
		var fr := Vector3(sin(_giro + 0.22), 0, cos(_giro + 0.22))
		atleta.s.pos = o
		atleta.s.frente = fr
		atleta.s.normal = Vector3.UP
		atleta.passo(d)
	if prancha != null and modo == "prancha":
		var a := _t * 0.35 + _giro
		var c := float(prancha.ficha.get("comprimento", 1.85))
		var up := Vector3(0.05, 1, 0.04).normalized()
		var n := Vector3(sin(a), 0, cos(a))
		n = (n - up * n.dot(up)).normalized()
		prancha.global_transform = Transform3D(Basis(n.cross(up).normalized(), n, up), o + Vector3(0, c * 0.5 - 0.07, 0))
	var q: Array = {
		"corpo": [Vector3(0.0, alt * 0.60, 4.3), Vector3(0, alt * 0.52, 0), 32.0],
		"rosto": [Vector3(0.12, alt - 0.06, 1.35), Vector3(0, alt - 0.13, 0), 26.0],
		"prancha": [Vector3(0.0, 1.05, 4.1), Vector3(0, 0.90, 0), 32.0],
	}[modo]
	var k := 1.0 if _novo else 1.0 - exp(-d * 4.0)
	_novo = false
	_cam_o = _cam_o.lerp(q[0], k); _cam_a = _cam_a.lerp(q[1], k); _fov = lerpf(_fov, q[2], k)
	cam.fov = _fov
	# a câmera fica do lado da terra e olha para o mar
	var dist := (_cam_o - _cam_a).length()
	var asp := cam.get_viewport().get_visible_rect().size
	var lar := tan(deg_to_rad(_fov * 0.5)) * dist * asp.x / asp.y
	var desl := Vector3(1, 0, 0) * lar * lado_tela
	cam.global_position = o + _cam_o + desl + Vector3(0, sin(_t * 0.6) * 0.006, 0)
	cam.look_at(o + _cam_a + desl)
