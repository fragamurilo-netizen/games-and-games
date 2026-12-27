extends Node
## Ninguém fica em pé dentro de móvel: acompanha a casa em 1x, sem tela, e anota corpo de pé ou andando dentro
## do que a planta marca como ocupado. Vários horários, para passar por cozinha, festa, quarto e quintal.
##   bash tools/reality/nuvem.sh movel cego 110 movel_test --fixed-fps 20 -- --part=16 --dias=4.35,4.55,4.73,4.89 --seg=60
const Game = preload("res://scripts/reality/game.gd")
const Anim = preload("res://scripts/reality/view/avatar_animator.gd")
const FOLGA := 0.10          # encostar pode; entrar mais do que isto, não
var g: Node
var rects: Array = []


func arg(k: String, d: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--" + k + "="):
			return a.get_slice("=", 1)
	return d


func inside(at: Vector3) -> Array:
	## [receita, quanto entrou] do móvel onde o ponto está; vazio se está livre.
	for r: Array in rects:
		var l: Vector3 = (r[1] as Transform3D) * at
		var b: Rect2 = r[2]
		var deep := minf(minf(l.x - b.position.x, b.end.x - l.x), minf(l.z - b.position.y, b.end.y - l.z))
		if deep > FOLGA:
			return [r[0], deep]
	return []


func _ready() -> void:
	g = Game.new()
	add_child(g)
	g.skip_budget = 400000
	g.begin({"modo": "espectador", "seed": int(arg("seed", "5")), "regras": {"participantes": int(arg("part", "16")), "dias": 90}, "jogador": -1})
	while not g.avatars.values().all(func(a: Node3D) -> bool: return a.ready_body()):
		await get_tree().process_frame
	for f: Dictionary in g.house.layout.furniture:
		for r: Array in (f["def"] as Dictionary).get("bloqueia", []):
			rects.append([f["recipe"], (f["xf"] as Transform3D).affine_inverse(), Rect2(float(r[0]), float(r[1]), float(r[2]) - float(r[0]), float(r[3]) - float(r[1]))])
	var seen := 0
	var bad := 0
	var why := {}
	# quem corre na esteira está em cima do aparelho
	for day: String in arg("dias", "4.35,4.55,4.73,4.89").split(","):
		g.skip_to = float(day) * 1440.0
		while g.skip_to > 0.0 or not g.s.prompt.is_empty() or g.hud.cer.visible:
			if g.hud.cer.visible:
				g.hud.cer._end()
			await get_tree().process_frame
		g.speed = 1
		var t := 0.0
		while t < float(arg("seg", "60")):
			await get_tree().process_frame
			t += get_process_delta_time()
			for p: RefCounted in g.s.cast:
				var a: Node3D = g.avatars[p.id]
				var pose: String = a.anim.pose
				if not p.in_house() or not a.visible or a._chair > 0.0 or pose == "esteira" or Anim.seated(pose) or pose in Anim.LYING or pose in Anim.MOUNT or pose in Anim.WATER or pose in Anim.Acts.CHAO:
					continue
				seen += 1
				var hit := inside(a.position)
				if hit.is_empty():
					continue
				bad += 1
				var k := "%s | %s | %s %s %s" % [hit[0], pose, p.act.get("id", "-"), p.act.get("cena_id", p.act.get("nome", "")), g.s.convs[p.conv]["inter"] if g.s.convs.has(p.conv) else "-"]
				if not why.has(k):
					why[k] = [0, 0.0, a.position.snapped(Vector3.ONE * 0.01), g.stage.travel(p)[0].snapped(Vector3.ONE * 0.01), p.slot]
				why[k][0] += 1
				why[k][1] = maxf(why[k][1], hit[1])
	var ks := why.keys()
	ks.sort_custom(func(x: String, y: String) -> bool: return why[x][0] > why[y][0])
	for k: String in ks:
		print("%6d quadros, entra %.2f m, corpo %s, alvo %s, vaga %d: %s" % [why[k][0], why[k][1], why[k][2], why[k][3], why[k][4], k])
	var pct := 100.0 * bad / maxf(1, seen)
	print("OK" if pct < 1.0 else "DENTRO DE MÓVEL %.1f%% de %d" % [pct, seen])
	get_tree().quit(0 if pct < 1.0 else 1)
