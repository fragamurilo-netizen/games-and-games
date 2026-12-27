extends Node
## Gestos da alavanca direita no skate: cada desenho vira a manobra certa, no tail e no nose, rápido ou devagar.
## bash tools/run.sh gesto_skate_test
const DT := 1.0 / 60.0


func _ready() -> void:
	var bad := 0
	var n := 0
	# caminho em pontos da alavanca (x, y para a frente) e a manobra esperada
	var T := Vector2(0, -1)
	var casos := [
		[[T, Vector2(0, 1)], 0, 0], [[T, Vector2(-0.7, 0.7)], 0, 1], [[T, Vector2(0.7, 0.7)], 0, -1],
		[[Vector2(0.7, -0.7), Vector2(-0.7, 0.7)], 2, 1], [[Vector2(-0.7, -0.7), Vector2(-0.7, 0.7)], 1, 1],
		[[Vector2(0.7, -0.7), Vector2(0.7, 0.7)], -1, -1], [[Vector2(-0.7, -0.7), Vector2(0.7, 0.7)], -2, -1],
		[[Vector2(0.7, -0.7), Vector2(0, 1)], -1, 1], [[Vector2(-0.7, -0.7), Vector2(0, 1)], 1, -1],
		[[T, Vector2(-0.8, -0.6), Vector2(-1, 0), Vector2.ZERO], 1, 0], [[T, Vector2(0.8, -0.6), Vector2(1, 0), Vector2.ZERO], -1, 0],
		[[Vector2(0.8, -0.6), T, Vector2(-0.8, -0.6), Vector2(-1, 0), Vector2.ZERO], 2, 0],
		[[T, Vector2.ZERO], 9, 9], [[T, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2(0, 1)], 9, 9],
	]
	for c: Array in casos:
		for espelho: float in [1.0, -1.0]:
			for q: int in [2, 4]:
				var g := Manobras.new()
				var out := {}
				var pontos: Array = c[0]
				var todos := PackedVector2Array()
				for i in 14:
					todos.append(pontos[0] * minf(1.0, i / 3.0))
				for k in pontos.size() - 1:
					for i in q:
						todos.append((pontos[k] as Vector2).lerp(pontos[k + 1], float(i + 1) / q))
				for i in 20:
					todos.append(pontos[-1])
				for v in todos:
					var r := g.ler(Vector2(v.x, v.y * espelho), DT)
					out = r if out.is_empty() else out
				n += 1
				var quer: Array = [] if int(c[1]) == 9 else [int(c[1]), int(c[2])]
				var veio: Array = [] if out.is_empty() else out["flip"]
				if veio != quer or (not out.is_empty() and bool(out["nollie"]) != (espelho < 0.0)):
					bad += 1
					print("FALHOU %s em %d quadros, espelho %d: veio %s, queria %s" % [pontos, q, espelho, veio, quer])
	# nenhum giro sem nome nem com ponto ou tempo fora da escala
	for m in range(-3, 4):
		for f in range(-3, 4):
			if m == 0 and f == 0:
				continue
			var d := Manobras.flip(m, f)
			n += 1
			if str(d[0]).is_empty() or float(d[1]) < 4.0 or float(d[2]) < 0.3 or float(d[2]) > 1.1:
				bad += 1
				print("FALHOU ", m, " ", f, " ", d)
	print("gestos do skate: %d verificações, %d falhas" % [n, bad])
	get_tree().quit(int(bad > 0))
