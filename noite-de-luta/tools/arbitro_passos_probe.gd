extends SceneTree
## Passos do árbitro na vista 3D (4.46): pé no chão não escorrega, um pé de cada vez, o corpo não foge das pernas e
## ele para com a base embaixo do corpo. Vale de frente, de costas, de lado e girando no lugar.
## godot --headless --path . --script res://tools/arbitro_passos_probe.gd

var checks := 0
var failures := 0


func _check(ok: bool, text: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(text)


func _init() -> void:
	# Nome, para onde anda, para onde olha no começo e no fim, distância e velocidade (U/s).
	for row: Array in [["frente", Vector3(0, 0, 1), -PI * 0.5, -PI * 0.5, 7.3, 4.6], ["costas", Vector3(0, 0, -1), -PI * 0.5, -PI * 0.5, 7.3, 4.2],
			["lado", Vector3(1, 0, 0), -PI * 0.5, -PI * 0.5, 6.0, 5.0], ["giro", Vector3.ZERO, 0.0, -PI, 0.0, 0.0], ["ligeiro", Vector3(1, 0, 0), 0.0, 0.0, 14.0, 7.5],
			["lado esquerdo", Vector3(-1, 0, 0), -PI * 0.5, -PI * 0.5, 6.0, 5.0], ["lado virando", Vector3(1, 0, 0), -PI * 0.75, -PI * 0.25, 6.0, 4.0], ["meia-volta", Vector3(0, 0, 1), -PI * 0.5, PI * 0.5, 3.0, 3.0],
			["em volta da luta", Vector3(1, 0, 0), -PI * 0.2, -PI * 0.8, 9.0, 4.6]]:
		for hz: float in [30.0, 60.0]:
			var steps := RefSteps.new()
			var body := Vector3.ZERO
			var gone := 0.0
			var strides := 0
			var was := [false, false]
			var slip := 0.0
			var reach := 0.0
			var both := false
			var crossed := 0.0
			var tight := 9.0
			steps.walk(body, float(row[2]), 1.0, 0.0)
			for k in int(5.0 * hz):
				var dt := 1.0 / hz
				var go := minf(float(row[5]) * dt, float(row[4]) - gone)
				gone += go
				body += (row[1] as Vector3) * go
				var before: Array[Vector3] = [steps.spot[0], steps.spot[1]]
				var held := [float(steps._t[0]) >= 1.0, float(steps._t[1]) >= 1.0]
				steps.walk(body, lerp_angle(float(row[2]), float(row[3]), smoothstep(0.0, 1.0, k / hz)), 1.0, dt)
				for n in 2:
					var air := float(steps._t[n]) < 1.0
					if air and not was[n]:
						strides += 1
					was[n] = air
					if held[n] and not air:
						slip = maxf(slip, before[n].distance_to(steps.spot[n]))
					reach = maxf(reach, body.distance_to(steps.spot[n]))
				# Perna na frente da outra, no eixo do corpo: só pode ser passagem rápida de quem gira.
				var apart := steps.split(steps.pelvis, 1.0)
				tight = minf(tight, apart)
				if apart < 0.12:
					crossed += dt
				both = both or (was[0] and was[1])
			var tag := "%s a %d Hz" % [row[0], int(hz)]
			print("%s: %d passos, alcance %.2f, abertura mínima %.2f, cruzado por %.2f s" % [tag, strides, reach, tight, crossed])
			_check(crossed <= 0.0, "%s: pernas cruzadas por %.2f s" % [tag, crossed])
			_check(slip < 0.0001, "%s: pé apoiado escorregou %.3f" % [tag, slip])
			_check(not both, "%s: dois pés no ar" % tag)
			_check(strides >= (4 if float(row[4]) > 0.0 else 2), "%s: só %d passos" % [tag, strides])
			_check(reach < 2.0, "%s: pé ficou a %.2f do corpo" % [tag, reach])
			for n in 2:
				_check(steps.spot[n].distance_to(RefSteps._home(body, float(row[3]), n, 1.0)) < 0.45, "%s: parou fora da base" % tag)
	print("Passos do árbitro • %d verificações, %d falhas" % [checks, failures])
	quit(1 if failures else 0)
