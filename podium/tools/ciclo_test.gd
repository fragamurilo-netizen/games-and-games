extends Node
## Marcas que a física do ciclismo dá para atletas médios e de ponta: 200 m lançados, voltas da velocidade por equipes.
const C = preload("res://scripts/sports/ciclo.gd")

func _ready() -> void:
	for fem: bool in [false, true]:
		for f: float in [0.5, 0.65, 0.85, 0.95]:
			var best := 99.0
			var bt := ""
			for ini: float in [270.0, 300.0, 330.0]:
				for mergulho: float in [225.0, 235.0, 245.0, 255.0]:
					var c := C.new()
					c.corpo("velocista", fem, f, f, f)
					c.s = -450.0
					c.x = 4.0
					c.v = 9.0
					var t := 0.0
					var top := 0.0
					while c.s < 0.0:
						var d := -c.s
						var quer := c.pede(13.0) if d > ini else 9999.0
						var alvo := 6.3 if d > mergulho else 0.3
						c.lado = clampf((alvo - c.x) * 2.0, -4.2, 1.2)
						c.anda(1.0 / 60.0, quer)
						if c.s > -200.0:
							t += 1.0 / 60.0
						top = maxf(top, c.v)
					if t < best:
						best = t
						bt = "ini %d merg %d top %.1f fim %.1f w %.2f" % [ini, mergulho, top * 3.6, c.v * 3.6, c.folego()]
			print("%s f=%.2f 200m %.3f  %s" % ["F" if fem else "M", f, best, bt])
		for f: float in [0.65, 0.9]:
			# velocidade por equipes: três voltas, cada um puxa uma
			var c := C.new()
			c.corpo("velocista", fem, f, f, f)
			c.dev *= 0.93
			c.x = 0.3
			var t := 0.0
			var par := []
			while c.s < C.VOLTA * 3.0:
				c.abrigo = 0.38 if c.s < C.VOLTA * 2.0 else 0.0
				c.anda(1.0 / 60.0, 9999.0)
				t += 1.0 / 60.0
				if c.s >= C.VOLTA * (par.size() + 1):
					par.append(snappedf(t, 0.01))
			print("   3 voltas no vácuo de duas: ", par, " fim ", snappedf(c.v * 3.6, 0.1), " w ", snappedf(c.folego(), 0.01))
			c = C.new()
			c.corpo("velocista", fem, f, f, f)
			c.dev *= 0.88
			c.x = 0.3
			t = 0.0
			while c.s < C.VOLTA:
				c.anda(1.0 / 60.0, 9999.0)
				t += 1.0 / 60.0
			print("   1a volta sozinho: %.2f" % t)
		for f: float in [0.65, 0.9]:
			for alvo: float in [17.0, 17.6, 18.2, 18.8]:
				var c := C.new()
				c.corpo("perseguidor", fem, f, f, f)
				c.abrigo = 0.0
				c.v = alvo * (0.9 if fem else 1.0)
				var ponta := c.pede(c.v)
				c.abrigo = 0.38
				var fila := c.pede(c.v)
				print("   perseguição f=%.2f %.1f km/h: ponta %d W, fila %d W, média %d W, cp %d" % [f, c.v * 3.6, ponta, fila, (ponta + 3 * fila) / 4, c.cp])
	get_tree().quit()
