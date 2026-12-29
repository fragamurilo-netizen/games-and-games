extends RefCounted
## Skiff de dupla da vela: casco estreito e chato, asas largas para o trapézio, gurupés de carbono, leme e bolina em lâmina.
## Proa em +Z, quilha em y = 0. O mastro entra em z = 0,85.

const ASA_X := 1.42
const ASA_Y := 0.56


static func skiff(c1: Color, c2: Color, cod := "") -> Node3D:
	var n := Barcos.seco("skiff49", c1, c2)
	var par := Barcos._cores(c1, c2)
	var b := Build.new()
	# asas: convés largo que sai da borda do casco e sobe até o tubo da ponta
	var zs := [-2.32, -1.7, -0.9, -0.1, 0.45, 0.80]
	var xs := [1.30, 1.42, 1.42, 1.40, 1.22, 0.70]
	for s: float in [1.0, -1.0]:
		var ant: Array = []
		for i in zs.size():
			var z: float = zs[i]
			var dentro := Vector3(s * 0.46, 0.405, z)
			var fora := Vector3(s * float(xs[i]), lerpf(0.43, ASA_Y, clampf((float(xs[i]) - 0.6) / 0.8, 0.0, 1.0)), z)
			var q := [dentro, fora, fora - Vector3(0, 0.045, 0), dentro - Vector3(0, 0.10, 0)]
			if i > 0:
				for k in 4:
					b.color(Color("#e8ebef") if k == 0 else par[0], 0.55 if k == 0 else 0.35).mat("borracha" if k == 0 else "polido")
					var j := (k + 1) % 4
					if s > 0.0:
						b.quad(ant[k], ant[j], q[j], q[k])
					else:
						b.quad(ant[j], ant[k], q[k], q[j])
			else:
				b.color(par[0], 0.35).mat("polido")
				if s > 0.0:
					b.quad(q[0], q[1], q[2], q[3])
				else:
					b.quad(q[3], q[2], q[1], q[0])
			ant = q
		b.color(Color("#17191f"), 0.35).mat("polido")
		var borda: Array = []
		for i in zs.size():
			borda.append(Vector3(s * float(xs[i]), lerpf(0.43, ASA_Y, clampf((float(xs[i]) - 0.6) / 0.8, 0.0, 1.0)) - 0.02, zs[i]))
		b.tube(borda, 0.024, 10)
	# gurupés do balão, caixa da bolina, leme com cana dupla
	b.color(Color("#1a1c22"), 0.3).mat("polido")
	b.tube([Vector3(0.05, 0.44, 1.3), Vector3(0.05, 0.47, 4.15)], 0.026, 12)
	b.rbox(Vector3(0, 0.43, 0.10), Vector3(0.06, 0.06, 0.55), 0.02)
	b.color(Color("#f3f4f6"), 0.3).mat("polido")
	b.at(Transform3D(Basis(Vector3.BACK, -PI * 0.5), Vector3.ZERO))
	Veleiros._asa(b, Vector3(-0.35, 0, 0.30), 1.40, 0.38, 0.28, 0.05)
	Veleiros._asa(b, Vector3(-0.20, 0, -2.58), 0.95, 0.24, 0.17, 0.03)
	b.at(Transform3D.IDENTITY)
	b.color(Color("#2a2e38"), 0.5).mat("plastico")
	b.rbox(Vector3(0, 0.33, -2.56), Vector3(0.05, 0.34, 0.12), 0.012)
	for s: float in [1.0, -1.0]:
		b.tube([Vector3(0, 0.52, -2.52), Vector3(0.10 * s, 0.52, -1.95)], 0.012, 8)
		b.beam(Vector3(0.30 * s, 0.43, -1.9), Vector3(0.30 * s, 0.43, 0.2), 0.05, 0.008)
	n.add_child(b.node())
	if cod != "":
		Barcos.pais(n, "skiff49", cod, 1.15, 0.72, 0.17, Color("#1b2033") if (par[0] as Color).get_luminance() > 0.6 else Color.WHITE)
	return n
