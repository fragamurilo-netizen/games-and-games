extends Node
## Física do cabelo sem tela: câmera lenta, quadro alternado, troca de lugar, salto de pose do replay e giro rápido.
## Confere que nada explode, estica ou entra na cabeça, e mede o custo. bash tools/run.sh cabelo_test
var bad := 0


func _ready() -> void:
	HairSim.force = true
	Gfx.level = Gfx.ALTA
	Athlete.lod = false
	AthleteBody.warm_up()
	var w := Node3D.new()
	add_child(w)
	for st: String in ["crop", "pompa", "burst", "franja_cacheada", "lob", "bixie",
			"rabo_alto", "rabo", "tranca", "tranca2", "longo", "chanel", "chanel2", "bob_ondas", "ondulado", "pixie", "baguncado", "nago",
			"rabos_duplos", "trancas_duplas", "coques_duplos", "nago_longo", "mullet", "moicano", "cortina", "halo", "crespo_fade", "repicado", "surf",
			"afro", "cacheado", "crespo_alto", "crespo_curto", "curto1", "curto2", "curto3", "curto4", "coque", "coque2", "degrade", "topete"]:
		var pr: Dictionary = Roster.make(Roster.event("volei_f"), "BRA", 3)[0].duplicate(true)
		pr["spec"]["cabelo"] = st
		var a := Athlete.create(pr["spec"], {})
		a.set_process(false)
		w.add_child(a)
		a.set_process(false)
		if a.hair == null:
			print("FALHOU ", st, ": sem física")
			bad += 1
			a.free()
			continue
		if st in ["rabos_duplos","trancas_duplas"] and (a.hair.nc != 2 or a.hair.rest[0].distance_to(a.hair.rest[a.hair.nn]) < 0.05):
			print("FALHOU ", st, ": amarrações independentes")
			bad += 1
		var us := 0.0
		var n := 0
		var x := Vector3.ZERO
		var yaw := 0.0
		var t := 0.0
		var ends := {}
		var calm := 0.0
		for q: Array in [["corrida", 1.0 / 60, 240, 8.0, 0.0], ["alternado", 3.0 / 60, 80, 8.0, 0.0], ["lenta", 0.15 / 60, 600, 8.0, 0.0], ["30 quadros", 1.0 / 30, 90, 8.0, 0.0],
				["giro", 1.0 / 60, 120, 0.0, 14.0], ["salto", 1.0 / 60, 60, 5.0, 0.0], ["parada", 1.0 / 60, 60, 0.0, 0.0], ["congelado", 1.0 / 60, 240, 0.0, 0.0],
				["chuva", 1.0 / 60, 90, 6.0, 3.0]]:
			if q[0] == "chuva":
				a.set_wetness(0.92)
			var worst := 0.0
			var deep := 0.0
			a.paused = q[0] == "congelado"     # corpo imóvel: o balanço tem de morrer sozinho
			var last := a.hair.p.duplicate()
			var jump := 0.0
			if q[0] == "salto":
				x += Vector3(40, 3, -25)      # replay ou outra prova: o corpo aparece em outro lugar
			for i in int(q[2]):
				var d: float = q[1]
				t += d
				yaw += float(q[4]) * d
				x += Vector3(sin(yaw), 0, cos(yaw)) * float(q[3]) * d
				if float(q[3]) > 0.0:
					a.run_at(q[3])
				elif a.clip != "parado":
					a.play("parado", {"blend": 0.2})
				a.position = x
				a.rotation.y = yaw
				a.advance(d)
				HairSim.tick()
				us += HairSim.cost_us
				n += 1
				var h := a.hair
				var hb := Basis(h._q).inverse()
				for j in h.p.size():
					if not h.p[j].is_finite():
						worst = 1e9
						continue
					if j % h.nn > 0:
						worst = maxf(worst, absf(h.p[j].distance_to(h.p[j - 1]) / h.ln[j] - 1.0))
						var s := hb * h.p[j] - h.hc
						deep = maxf(deep, (1.0 - (s / (h.he + Vector3.ONE * minf(h.rah[j], 0.0))).length()) * h.he.x)
					if i > 2:
						jump = maxf(jump, h.p[j].distance_to(last[j]) / maxf(d, 1.0 / 240.0))
					if q[0] == "congelado" and i > 200:
						calm = maxf(calm, h.p[j].distance_to(last[j]) / d)
				last = h.p.duplicate()
			if q[0] == "chuva" and not is_equal_approx(a.hair._wet, 0.92):
				print("FALHOU ", st, ": água da chuva na física")
				bad += 1
			ends[q[0]] = Vector2(jump, deep)
			# esticar mais de 12%, entrar mais de 1,5 cm no crânio ou andar a mais de 14 m/s em volta da cabeça é defeito
			if worst > 0.12 or deep > 0.015 or jump > 14.0:
				print("FALHOU %s %s: estica %.3f, entra %.3f m, corre %.1f m/s" % [st, q[0], worst, deep, jump])
				bad += 1
		if not a.hair.compact:
			_arms(a.hair, st)
		if calm > 0.12:
			print("FALHOU ", st, ": parado e ainda anda a ", calm, " m/s")
			bad += 1
		print("%s %s: %.0f us por passo, corrida %.1f m/s, lenta %.1f, alternado %.1f, giro %.1f, parado %.3f" % ["OK " if bad == 0 else "   ", st, us / n,
			ends["corrida"].x, ends["lenta"].x, ends["alternado"].x, ends["giro"].x, calm])
		a.free()
	print("lista ", HairSim._list.size(), " (tem de ser 0)")
	get_tree().quit(1 if bad > 0 or not HairSim._list.is_empty() else 0)


## Mechas longas acompanham os dois ombros. Verifica o interior e
## o exterior da cápsula após a última corrida, com ambos os braços.
func _arms(h: HairSim, style: String) -> void:
	for i in [0, 2]:
		var shoulder := h._sampled_arms[i]
		var elbow := h._sampled_arms[i + 1]
		if not shoulder.is_finite() or shoulder.distance_to(elbow) < 0.1:
			print("FALHOU ", style, ", cápsula do braço")
			bad += 1
			continue
		var normal := (elbow - shoulder).cross(Vector3.RIGHT).normalized()
		var arm := shoulder.lerp(elbow, 0.18)
		var inside := arm + normal * (h._deltoid * 0.55)
		var outside := arm + normal * (h._deltoid * 1.55)
		if h._arm_push(inside, 0.006).dot(normal) <= 0.0 or h._arm_push(outside, 0.006) != Vector3.ZERO:
			print("FALHOU ", style, ", contato com o ombro ", i)
			bad += 1
