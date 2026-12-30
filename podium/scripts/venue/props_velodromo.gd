extends RefCounted
## O miolo do velódromo: linhas de medição que faltavam, mesa dos comissários, contador de voltas e sino, box das equipes,
## rolos de aquecimento e o bloco de largada.
const Ciclo = preload("res://scripts/sports/ciclo.gd")


static func _faixa(b: Build, s: float, x0: float, x1: float, larg := 0.05) -> void:
	var a := Venues.velo_xf(s - larg * 0.5, 0.0)
	var c := Venues.velo_xf(s + larg * 0.5, 0.0)
	b.quad(a * Vector3(-x0, 0.013, 0), a * Vector3(-x1, 0.013, 0), c * Vector3(-x1, 0.013, 0), c * Vector3(-x0, 0.013, 0))


static func monta(w: Node3D, equipes := false) -> Dictionary:
	var b := Build.new()
	# linha dos 200 m, linhas de perseguição no meio da volta e na chegada, e a faixa preta da chegada
	b.color(Color.WHITE, 0.6)
	_faixa(b, Ciclo.VOLTA - 200.0, 0.0, 7.2)
	b.color(Color("#d8202c"), 0.6)
	_faixa(b, Ciclo.VOLTA * 0.5, 0.0, 3.6)
	_faixa(b, 0.35, 0.0, 3.6)
	b.color(Color("#101116"), 0.6)
	_faixa(b, -0.22, 0.0, 7.2, 0.36)
	# esponjas que impedem cortar pela faixa azul nas curvas
	b.color(Color("#f2c230"), 0.9).mat("espuma")
	for meio: float in [0.0, Ciclo.VOLTA * 0.5]:
		for k in 15:
			var t := Venues.velo_xf(meio + 8.0 + k * 5.0, 0.0)
			var o := t.origin + Vector3(-t.origin.x, 0, -t.origin.z).normalized() * 0.42
			b.box(o + Vector3(0, 0.05, 0), Vector3(0.10, 0.10, 0.46), Basis(Vector3.UP, atan2(t.basis.z.x, t.basis.z.z)))
	# contador de voltas e sino
	b.color(Color("#23262e"), 0.5).mat("metal_pintado")
	b.cyl(Vector3(19.4, 0, 25.6), Vector3(19.4, 1.7, 25.6), 0.035, 10)
	b.cyl(Vector3(19.4, 0, 25.6), Vector3(19.4, 0.03, 25.6), 0.30, 18)
	b.box(Vector3(19.4, 2.05, 25.6), Vector3(0.75, 0.75, 0.10), Basis.IDENTITY, 0.03)
	b.cyl(Vector3(17.6, 0, 25.6), Vector3(17.6, 1.35, 25.6), 0.03, 10)
	b.cyl(Vector3(17.6, 1.33, 25.6), Vector3(18.0, 1.33, 25.6), 0.018, 8)
	b.color(Color("#c79a34"), 0.25).mat("metal_escovado")
	b.lathe(Vector3(17.98, 0.98, 25.6), [[0.145, 0.0], [0.128, 0.05], [0.098, 0.12], [0.088, 0.21], [0.066, 0.28], [0.0, 0.30]], 20)
	# box das equipes: bancos e grades no centro
	var gente: Array = []
	var cores := [Color("#17c3b2"), Color("#ff5a4e"), Color("#2457c8"), Color("#ffc83d")]
	for i in 4:
		var px := -15.0 + i * 9.4
		gente.append_array(Props.bench(b, Props.xf(Vector3(px, 0, 6.0), 0.0), 5.0, cores[i]))
		gente.append_array(Props.bench(b, Props.xf(Vector3(px, 0, -6.0), 180.0), 5.0, cores[3 - i]))
		Props.cooler(b, Props.xf(Vector3(px + 3.4, 0, 6.2)), cores[i])
		Props.bag(b, Props.xf(Vector3(px - 3.3, 0, 6.9), 24.0), cores[i].darkened(0.4))
		Props.barrier(b, Vector3(px - 4.4, 0, 8.6), Vector3(px + 4.4, 0, 8.6))
		Props.barrier(b, Vector3(px - 4.4, 0, -8.6), Vector3(px + 4.4, 0, -8.6))
	var fotos := Props.photo_row(b, Vector3(23.5, 0, 24.2), Vector3(29.5, 0, 20.6), 5, Vector3(18, 0, 29))
	w.add_child(b.node())
	Props.people(w, gente.slice(0, 18), true, 17)
	Props.people(w, fotos, true, 31)
	Props.officials(w, Props.facing(Vector3(12.5, 0, 24.2), Vector3(12.5, 0, 40)), 4.6, {"txt": "COMISSÁRIOS", "mon": 3})
	Props.camera_crew(w, Props.facing(Vector3(24.5, 0, 25.4), Vector3(0, 0, 30)))
	Props.camera_crew(w, Props.facing(Vector3(-23.0, 0, -24.0), Vector3(0, 0, -30)))
	# bicicletas de reserva nos suportes
	for i in 6:
		var bk := Gear.bike("pista", cores[i % 4])
		w.add_child(bk)
		bk.transform = Transform3D(Basis(Vector3.UP, 1.2) * Basis(Vector3.BACK, 0.10), Vector3(-17.5 + i * 7.0, 0, 9.4))
	var voltas := Stage.label(w, "", Vector3(19.4, 2.05, 25.66), 0.52, Color("#ffd23a"))
	var costas := Stage.label(w, "", Vector3(19.4, 2.05, 25.54), 0.52, Color("#ffd23a"), Vector3(0, 180, 0))
	var out := {"voltas": [voltas, costas], "blocos": []}
	if equipes:
		for q: float in [0.0, Ciclo.VOLTA * 0.5]:
			(out["blocos"] as Array).append(bloco(w, Venues.velo_xf(q - 0.45, 0.45)))
	return out


static func conta(d: Dictionary, n: int) -> void:
	for l: Label3D in d.get("voltas", []):
		l.text = str(n) if n >= 0 else ""


## Bloco que segura a roda de trás na largada e se afasta quando a corrida começa.
static func bloco(w: Node3D, t: Transform3D) -> Node3D:
	var b := Build.new()
	b.color(Color("#2b2f39"), 0.45).mat("metal_pintado")
	b.box(Vector3(0, 0.03, -0.55), Vector3(0.62, 0.05, 1.15), Basis.IDENTITY, 0.01)
	for sg: float in [-1.0, 1.0]:
		b.tube([Vector3(0.24 * sg, 0.05, -1.0), Vector3(0.20 * sg, 0.55, -0.72), Vector3(0.085 * sg, 0.42, -0.36)], 0.022, 9)
	b.color(Color("#d8202c"), 0.5)
	for sg: float in [-1.0, 1.0]:
		b.box(Vector3(0.075 * sg, 0.40, -0.36), Vector3(0.035, 0.10, 0.10), Basis.IDENTITY, 0.01)
	b.color(Color("#e9ecf0"), 0.5)
	b.box(Vector3(0, 0.12, -1.02), Vector3(0.44, 0.16, 0.16), Basis.IDENTITY, 0.02)
	var n := b.node()
	n.transform = t
	w.add_child(n)
	return n
