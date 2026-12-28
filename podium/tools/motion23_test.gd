extends Node
## Recuperação após uma ação técnica, sem desenhar nem alterar o jogo.
## godot --headless --path . -- --tool=motion23_test
const Bn := preload("res://scripts/athlete/bones.gd")
var checks := 0
var failures := 0


func check(ok: bool, why: String) -> void:
	checks += 1
	if not ok:
		push_error(why)
		failures += 1


func _ready() -> void:
	for id: String in ["peso_m","esc_guia_f","solo","cama_m","dardo","plataforma_f","fut_m"]:
		var base := sample(id, 60)
		for rate: int in [30, 120]:
			var other := sample(id, rate)
			check(absf(other - base) < 0.001, id + " · estabilidade entre frequências")
		print("%s · recuperação aos 0,5 s = %.3f" % [id, base])
	print("Recuperação · %d verificações, %d falhas" % [checks, failures])
	get_tree().quit(int(failures > 0))


func frame(a: Athlete, dt: float) -> void:
	a.pose.q.fill(Quaternion.IDENTITY)
	a._manner(dt)
	a.acabamento._respira(a, dt)


func sample(id: String, hz: int) -> float:
	var a := Athlete.new(42)
	var ref := Athlete.new(42)
	var dt := 1.0 / hz
	var ev := Roster.event(id)
	var p := Roster.person(ev, "BRA", 31)
	for body: Athlete in [a, ref]:
		body.info = p
		body.spec = p.spec
		body.mode = 1
		body.acabamento._t = 0.17
		body.ik["mao_e"] = {"pos":Vector3(0.20,0.35,0.10)}
	# Só o primeiro atleta faz força. O outro produz a mesma pose sem carga.
	a.strain = 1.0 if id == "peso_m" else 0.0
	a.esforco = 0.0 if id == "peso_m" else 0.75
	for i in hz:
		frame(a,dt)
		frame(ref,dt)
	check(a.pose.q == ref.pose.q and a.manner.recovery == 0.0, id + " · gesto técnico")
	for body: Athlete in [a, ref]:
		body.mode = 0
		body.strain = 0.0
		body.esforco = 0.0
		frame(body,dt)
		body.ik.clear()
		body.held[0] = true
		frame(body,dt)
		body.held[0] = false
	check(a.pose.q == ref.pose.q and a.manner.recovery == 0.0, id + " · mão ocupada")
	# Limpa o efeito da diferença de dois quadros de espera entre frequências.
	for i in range(2, hz / 10):
		a.held[0] = true
		ref.held[0] = true
		frame(a,dt)
		frame(ref,dt)
	a.held[0] = false
	ref.held[0] = false
	for i in hz / 2:
		frame(a,dt)
		frame(ref,dt)
	var available := a.manner.recovery
	check(ref.manner.recovery == 0.0, id + " · descanso sem carga")
	check(a.pose.hip == ref.pose.hip and a.pose.q[Bn.RAIZ] == ref.pose.q[Bn.RAIZ] and a.pose.q[Bn.PE_E] == ref.pose.q[Bn.PE_E], id + " · apoio")
	if id == "fut_m":
		check(available == 0.0 and a.pose.q == ref.pose.q, id + " · modalidade externa")
	else:
		check(available > 0.25 and a.pose.q[Bn.COLUNA] != ref.pose.q[Bn.COLUNA], id + " · postura após esforço")
		check(absf(a.acabamento.ar - ref.acabamento.ar) > 0.02, id + " · malha respira")
	a.ik["pe_e"] = {"pos": Vector3.ZERO}
	ref.ik["pe_e"] = {"pos": Vector3.ZERO}
	frame(a,dt)
	frame(ref,dt)
	check(a.pose.q == ref.pose.q and a.manner.recovery == 0.0, id + " · novo apoio interrompe a pausa")
	a.ik.clear()
	for i in 12 * hz:
		frame(a,dt)
	check(a.manner.recovery < 0.035, id + " · volta ao repouso")
	a.free()
	ref.free()
	return available
