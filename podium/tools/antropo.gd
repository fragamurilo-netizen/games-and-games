extends Node
## Proporções dos corpos gerados contra medidas de atletas de verdade (fração da estatura; Winter 2009, NASA-STD-3000
## e ANSUR II, com folga para o tipo físico). bash tools/run.sh antropo
func _ready() -> void:
	AthleteBody.warm_up()
	var soma := {}
	for sx: String in ["m", "f"]:
		var c := {}
		for id: String in ["100m", "maratona", "peso_m", "volei_m", "fut_m", "solo_m", "50livre"]:
			for sd in 6:
				var ev: Dictionary = Roster.event(id).duplicate(true)
				ev["sexo"] = sx
				var p := Roster.person(ev, ["BRA", "USA", "JPN", "KEN", "GER", "AUS"][sd], sd)
				var sh := AthleteBody._shape(p["spec"])
				var V: PackedVector3Array = sh[0]
				var J: Dictionary = sh[1]
				var H := float(p["spec"]["altura"])
				var m := {}
				var eye := (J["l-eye"] as Vector3)
				var top := -INF
				var lado := 0.0
				var chin := INF
				var sola := [INF, -INF]
				var dedo := 0.0
				var pulso: Vector3 = J["l-hand"]
				var ombro := 0.0
				var quadril := 0.0
				var hy := (J["l-upper-leg"] as Vector3).y
				var sy := (J["l-shoulder"] as Vector3).y
				for i in MhBase._parts["pele"]["v"]:
					var v := V[i]
					top = maxf(top, v.y)
					if absf(v.y - eye.y) < 0.09 and absf(v.x) < 0.12:
						lado = maxf(lado, absf(v.x)) if v.z < eye.z - 0.03 and v.y > eye.y + 0.025 else lado
					if v.z > eye.z - 0.02 and absf(v.x) < 0.012 and v.y < eye.y - 0.07 and v.y > eye.y - 0.16:
						chin = minf(chin, v.y)
					if v.y < 0.05 * H and v.x > 0.0:
						sola = [minf(sola[0], v.z), maxf(sola[1], v.z)]
					if v.distance_to(pulso) < 0.26:
						var d := (v - pulso).dot(((J["l-finger-3-4"] as Vector3) - pulso).normalized())
						dedo = maxf(dedo, d)
					if absf(v.y - sy) < 0.05 and absf(v.x) < 0.30:
						ombro = maxf(ombro, absf(v.x))
					if absf(v.y - hy) < 0.03 and absf(v.x) < 0.26:
						quadril = maxf(quadril, absf(v.x))
				m["cabeça altura"] = (top - chin) / H
				m["cabeça largura"] = lado * 2.0 / H
				m["mão"] = dedo / H
				m["pé"] = (sola[1] - sola[0]) / H
				m["ombros (juntas)"] = (J["l-shoulder"] as Vector3).distance_to(J["r-shoulder"]) / H
				m["quadril largura"] = quadril * 2.0 / H
				m["braço"] = (J["l-shoulder"] as Vector3).distance_to(J["l-elbow"]) / H
				m["antebraço"] = (J["l-elbow"] as Vector3).distance_to(J["l-hand"]) / H
				m["coxa"] = (J["l-upper-leg"] as Vector3).distance_to(J["l-knee"]) / H
				m["canela"] = (J["l-knee"] as Vector3).distance_to(J["l-ankle"]) / H
				m["olhos"] = eye.y / H
				var j1: Vector3 = J["l-finger-3-1"]
				m["punho até o nó"] = pulso.distance_to(j1) / H
				m["dedo médio"] = (j1.distance_to(J["l-finger-3-2"]) + (J["l-finger-3-2"] as Vector3).distance_to(J["l-finger-3-3"]) + (J["l-finger-3-3"] as Vector3).distance_to(J["l-finger-3-4"])) / H
				m["palma largura"] = (J["l-finger-2-1"] as Vector3).distance_to(J["l-finger-5-1"]) / H
				m["mão (pelas juntas)"] = m["punho até o nó"] + m["dedo médio"]
				m["envergadura"] = m["ombros (juntas)"] + 2.0 * (m["braço"] + m["antebraço"] + m["mão (pelas juntas)"])
				for k: String in m:
					if not c.has(k):
						c[k] = []
					c[k].append(m[k])
		for k: String in c:
			var a: Array = c[k]
			var s := 0.0
			for v: float in a:
				s += v
			print("%s %-18s média %.4f  de %.4f a %.4f" % [sx, k, s / a.size(), a.min(), a.max()])
	get_tree().quit()
