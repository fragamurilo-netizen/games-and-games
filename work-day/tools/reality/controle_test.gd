extends Node
## O personagem controlado sai de qualquer móvel e anda para onde a pessoa mandar: deita, senta e monta, aperta WASD
## de verdade (evento de tecla) e mede quanto o corpo andou, quanto demorou e se passou por dentro de algo.
##   bash tools/reality/nuvem.sh controle cego 110 controle_test --fixed-fps 30
const Game = preload("res://scripts/reality/game.gd")
const Anim = preload("res://scripts/reality/view/avatar_animator.gd")
const WHERE := [["dormir", "cama_pensando"], ["sentar", "sofa"], ["comer", "comer"], ["treinar", "treinar"], ["sol", "sol"], ["nadar", "nadar"], ["geladeira", "beber_agua"]]
const KEYS := [KEY_W, KEY_D, KEY_S, KEY_A]
var g: Node
var rects: Array = []
var fails := 0


func press(k: Key, on: bool) -> void:
	var e := InputEventKey.new()
	e.keycode = k
	e.physical_keycode = k
	e.pressed = on
	Input.parse_input_event(e)


func inside(at: Vector3) -> bool:
	for r: Array in rects:
		var l: Vector3 = (r[0] as Transform3D) * at
		var b: Rect2 = r[1]
		if minf(minf(l.x - b.position.x, b.end.x - l.x), minf(l.z - b.position.y, b.end.y - l.z)) > 0.12:
			return true
	return false


func _ready() -> void:
	g = Game.new()
	add_child(g)
	g.skip_budget = 400000
	g.begin({"modo": "participante", "seed": 5, "regras": {"participantes": 10, "dias": 60}, "jogador": 0})
	while not g.avatars.values().all(func(a: Node3D) -> bool: return a.ready_body()):
		await get_tree().process_frame
	for f: Dictionary in g.house.layout.furniture:
		for r: Array in (f["def"] as Dictionary).get("bloqueia", []):
			rects.append([(f["xf"] as Transform3D).affine_inverse(), Rect2(float(r[0]), float(r[1]), float(r[2]) - float(r[0]), float(r[3]) - float(r[1]))])
	g.skip_to = 1.45 * 1440.0
	while g.skip_to > 0.0 or not g.s.prompt.is_empty() or g.hud.cer.visible:
		if g.hud.cer.visible:
			g.hud.cer._end()
		if not g.s.prompt.is_empty() and g.skip_to <= 0.0:
			break
		await get_tree().process_frame
	g.speed = 1
	g.cam.mode = g.cam.Mode.TERCEIRA
	var p: RefCounted = g.s.cast[0]
	var a: Node3D = g.avatars[0]
	for w: Array in WHERE:
		var runs: Array = []
		var sl := -1
		for key: Key in KEYS:
			g.s.acts.drop(p)
			# as quatro teclas saem da mesma vaga: entre duas camas, a tecla que aponta para a parede não anda mesmo
			if sl < 0:
				sl = g.s.space.free_slot(w[0], g.s.pos_at(p), g.s.rng)
			if sl < 0:
				print("sem vaga de ", w[0])
				break
			g.s._go(p, sl)
			p.trip = {}
			p.act = {"id": w[1], "ate": g.s.now + 999.0, "nome": "teste", "ini": g.s.now}
			p.next = g.s.now + 999.0
			# chega de uma vez e fica um instante na pose
			var st: Dictionary = g.stage.state(p, g.avatars, true)
			st["warp"] = true
			a.tick(st, 0.0, 0.0)
			for k in 20:
				await get_tree().process_frame
			var pose: String = a.anim.pose
			var from: Vector3 = a.position
			var first := -1.0
			var bad := 0
			var t := 0.0
			var len := 0.0
			var last := from
			press(key, true)
			while t < 7.0:
				await get_tree().process_frame
				t += get_process_delta_time()
				if a.settled():
					len += Vector2(a.position.x - last.x, a.position.z - last.z).length()
					bad += 1 if inside(a.position) and not a.anim.pose in Anim.WATER else 0
				last = a.position
				if first < 0.0 and len > 0.6:
					first = t
			press(key, false)
			var line := "%-10s %-10s tecla %s: começou em %.1f s, andou %.1f m, %d quadros dentro de móvel" % [w[0], pose, OS.get_keycode_string(key), first, len, bad]
			print(line)
			runs.append([len, bad])
			await get_tree().process_frame
		var free := 0
		for r: Array in runs:
			free += 1 if r[0] > 1.5 else 0
			if r[1] > 6:
				fails += 1
				print("FALHA passou por dentro de móvel saindo de ", w[0])
		if free < 1 and not runs.is_empty():
			fails += 1
			print("FALHA preso em ", w[0])
	print("OK" if fails == 0 else "%d falhas" % fails)
	get_tree().quit(0 if fails == 0 else 1)
