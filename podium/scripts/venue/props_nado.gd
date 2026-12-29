class_name PropsNado
extends RefCounted
## Piscina de prova: raias, blocos, bandeirolas, placas de toque, árbitros, cadeiras, placar, câmeras e a linha do
## recorde que a transmissão projeta na água.

const LANE := 2.5
const Y := -0.12
const DEPTH := 3.0


static func raias(s: Node3D) -> void:
	for k in 9:
		var b := Build.new()
		var z := (k - 4) * LANE
		var n := 125
		for i in n:
			var x := -24.8 + 49.6 * (i + 0.5) / n
			# cores oficiais: verde nas bordas, azul nas raias 2, 3, 6 e 7, amarelo nas raias 4 e 5
			var c := Color("#1f9d57") if k in [0, 8] else (Color("#ffc83d") if k in [3, 4, 5] else Color("#2457c8"))
			if absf(x) > 20.0 or absf(absf(x) - 10.0) < 0.25 or absf(x) < 0.25:
				c = Color("#e8332e")      # 5 m de cada parede, marca dos 15 m e meio da piscina
			b.color(c, 0.4)
			b.tube([Vector3(x - 0.17, Y + 0.01, z), Vector3(x + 0.17, Y + 0.01, z)], 0.055, 6)
		s.add_child(b.node(null, false))
	var d := Build.new()
	d.color(Color("#123a78"), 0.6)
	for k in 8:
		var z := (k - 3.5) * LANE
		d.box(Vector3(0, -DEPTH + 0.01, z), Vector3(46, 0.02, 0.25))
		for sg: float in [-1.0, 1.0]:
			d.box(Vector3(23.0 * sg, -DEPTH + 0.01, z), Vector3(0.25, 0.022, 1.0))
	# borda das cabeceiras, calha e grelha
	d.color(Stage.NAVY, 0.4)
	for sg: float in [-1.0, 1.0]:
		d.box(Vector3(sg * 25.15, 0.005, 0), Vector3(0.3, 0.03, 8 * LANE + 5.6))
	d.color(Color("#d9dde4"), 0.5)
	for sg: float in [-1.0, 1.0]:
		d.box(Vector3(0, 0.006, sg * (4 * LANE + 2.95)), Vector3(51.2, 0.02, 0.5))
	for k in 8:
		var z := (k - 3.5) * LANE
		PropsRaias.start_block(d, Props.xf(Vector3(-25.0, 0, z), 90.0))
		PropsRaias.touch_pad(d, Props.xf(Vector3(-24.99, 0, z), 90.0))
		PropsRaias.touch_pad(d, Props.xf(Vector3(24.99, 0, z), -90.0))
		d.color(Color("#f2f4f8"), 0.5)
		d.box(Vector3(-25.42, 0.3, z), Vector3(0.3, 0.3, 0.37))
	# bandeirolas de costas a 5 m de cada parede e corda de saída falsa a 15 m da largada
	var hz := 4 * LANE + 2.5
	for sg: float in [-1.0, 1.0]:
		PropsRaias.span_line(d, Vector3(sg * 20.0, 0, -hz - 0.6), Vector3(sg * 20.0, 0, hz + 0.6), 1.9, true)
	PropsRaias.span_line(d, Vector3(-10.0, 0, -hz - 0.6), Vector3(-10.0, 0, hz + 0.6), 1.3, false)
	# escadas nos cantos
	d.color(Color("#d8dce6"), 0.25)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			for e: float in [-0.25, 0.25]:
				d.tube([Vector3(sx * 22.0 + e, -1.0, sz * (hz - 0.06)), Vector3(sx * 22.0 + e, 0.75, sz * (hz - 0.06)), Vector3(sx * 22.0 + e, 0.85, sz * (hz + 0.3)), Vector3(sx * 22.0 + e, 0.0, sz * (hz + 0.5))], 0.022, 6)
	s.add_child(d.node())
	for k in 8:
		var z := (k - 3.5) * LANE
		Stage.label(s, str(k + 1), Vector3(-25.42, 0.3, z + 0.19), 0.26, Hud.NAVY, Vector3.ZERO, "numero")
		Stage.label(s, str(k + 1), Vector3(-25.42, 0.3, z - 0.19), 0.26, Hud.NAVY, Vector3(0, 180, 0), "numero")
		Stage.label(s, str(k + 1), Vector3(-25.58, 0.3, z), 0.26, Hud.NAVY, Vector3(0, -90, 0), "numero")


## Gente e mobília em volta: juízes de virada, árbitro, cronometragem, cadeiras e cestos, placar, câmeras.
static func borda(s: Node3D) -> Dictionary:
	var b := Build.new()
	var standing: Array = []
	var seated: Array = []
	var hz := 4 * LANE + 2.5
	for k in 8:
		var z := (k - 3.5) * LANE
		# cadeira e cesto do nadador atrás do bloco; juiz de virada ao lado de cada raia nas duas cabeceiras
		Props.chair(b, Props.xf(Vector3(-28.3, 0, z - 0.35), 90.0), Props.NAVY)
		PropsRaias.basket(b, Props.xf(Vector3(-28.2, 0, z + 0.45), 90.0), [Color("#2457c8"), Color("#e8332e")][k % 2])
		seated.append(Props.chair(b, Props.xf(Vector3(-26.9, 0, z + 0.95), 90.0), Props.TEAL))
		standing.append(Props.xf(Vector3(25.75, 0, z + 0.7), -90.0))
	# pódio do árbitro de partida e cadeira alta do árbitro geral
	b.color(Color("#30364f"), 0.8)
	b.box(Vector3(-24.2, 0.225, -15.6), Vector3(1.2, 0.45, 1.2))
	b.color(Props.STEEL, 0.4)
	b.cyl(Vector3(-23.75, 0.45, -15.15), Vector3(-23.75, 1.5, -15.15), 0.02, 5)
	b.box(Vector3(-23.75, 1.52, -15.15), Vector3(0.1, 0.16, 0.08))
	seated.append(PropsRaias.high_chair(b, Props.xf(Vector3(-18.0, 0, -15.4), 0.0)))
	seated.append(PropsRaias.high_chair(b, Props.xf(Vector3(18.0, 0, -15.4), 0.0)))
	# mesa de cronometragem na cabeceira de largada e banco dos nadadores da próxima série
	seated.append_array(Props.table(b, Props.xf(Vector3(-31.2, 0, 0), 90.0), 7.0, {"mon": 4}))
	seated.append_array(Props.bench(b, Props.xf(Vector3(-30.6, 0, -11.0), 90.0), 4.4, Props.TEAL))
	Props.barrier(b, Vector3(-29.6, 0, -hz - 1.0), Vector3(-29.6, 0, -6.0))
	Props.barrier(b, Vector3(-29.6, 0, 6.0), Vector3(-29.6, 0, hz + 1.0))
	# câmeras: cabeceiras, torre no meio do lado de lá e trilho na borda
	standing.append(Props.tv_cam(b, Props.facing(Vector3(-27.6, 0, -hz - 3.2), Vector3(-25, 0.7, 0))))
	standing.append(Props.tv_cam(b, Props.facing(Vector3(27.4, 0, hz + 1.2), Vector3(25, 0, 0))))
	standing.append(Props.cam_tower(b, Props.facing(Vector3(15.0, 0, -hz - 5.0), Vector3(5, 0, 0)), 2.0, 2.0))
	seated.append_array(Props.photo_row(b, Vector3(26.6, 0, -8.0), Vector3(26.6, 0, -2.0), 5, Vector3(20, 0, -5)))
	b.color(Props.STEEL, 0.35)
	for e: float in [-0.25, 0.25]:
		b.cyl(Vector3(-25.0, 0.04, -hz - 1.3 + e), Vector3(25.0, 0.04, -hz - 1.3 + e), 0.02, 5)
	s.add_child(b.node())
	Props.people(s, standing, false, 13)
	Props.people(s, seated, true, 14)
	var dolly := Node3D.new()
	var db := Build.new()
	db.color(Props.DARK, 0.5)
	db.box(Vector3(0, 0.12, 0), Vector3(0.7, 0.12, 0.6))
	Props.tv_cam(db, Props.xf(Vector3(0, 0.18, 0), 0.0), 0.9, 0.3)
	dolly.add_child(db.node())
	dolly.position = Vector3(-25.0, 0, -hz - 1.3)
	s.add_child(dolly)
	var sb := Props.scoreboard(s, Props.xf(Vector3(0, 0, -hz - 7.4), 0.0), 12.0, 5.0, 2.4, "")
	return {"placar": sb, "trilho": dolly, "recorde": _linha(s)}


## Linha do recorde: faixa amarela de borda a borda, com o rastro atrás dela e o nome deitado na água.
static func _linha(s: Node3D) -> Node3D:
	var n := Node3D.new()
	var b := Build.new()
	b.color(Color("#ffe23d"), 0.3)
	b.glow = 1.6
	b.box(Vector3(0, Y + 0.03, 0), Vector3(0.09, 0.02, 8 * LANE))
	n.add_child(b.node(null, false))
	for k in 4:
		var m := MeshInstance3D.new()
		var q := PlaneMesh.new()
		q.size = Vector2(0.30, 8 * LANE)
		m.mesh = q
		var mt := StandardMaterial3D.new()
		mt.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mt.albedo_color = Color(1.0, 0.86, 0.2, 0.26 - 0.06 * k)
		m.material_override = mt
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.position = Vector3(-0.2 - 0.30 * k, Y + 0.035, 0)
		m.name = "rastro%d" % k
		n.add_child(m)
	for k in 2:
		var l := _escrito("RECORDE MUNDIAL", 0.62, Color("#ffe23d"))
		l.name = "txt%d" % k
		n.add_child(l)
	n.visible = false
	s.add_child(n)
	return n


## Letra deitada na água, como a projeção da transmissão. Desenhada depois da água, para a onda não a cobrir.
static func _escrito(txt: String, alto: float, cor: Color) -> Label3D:
	var l := Label3D.new()
	l.text = txt
	l.font = load("res://assets/fonts/destaque.ttf")
	l.font_size = 96
	l.pixel_size = alto / 96.0
	l.shaded = false
	l.outline_size = 20
	l.outline_modulate = Color(0.03, 0.08, 0.2, 0.9)
	l.modulate = cor
	l.render_priority = 12
	l.outline_render_priority = 11
	l.position = Vector3(0, Y + 0.09, 0)
	l.rotation = Vector3(-PI / 2, 0, 0)
	return l


## Colocação e tempo projetados em cada raia quando o nadador toca a placa.
static func chegadas(s: Node3D) -> Array:
	var out: Array = []
	for k in 8:
		var l := _escrito("", 0.80, Color.WHITE)
		l.visible = false
		s.add_child(l)
		out.append(l)
	return out


## Contador submerso de voltas das provas de 800 e 1500 m: placa na parede da virada, abaixo da placa de toque.
static func contador(s: Node3D) -> Array:
	var b := Build.new()
	var out: Array = []
	for k in 8:
		var z := (k - 3.5) * LANE
		b.color(Color("#10141d"), 0.35)
		b.box(Vector3(24.93, -1.28, z), Vector3(0.07, 0.46, 0.80))
		b.color(Props.GOLD, 0.4)
		b.box(Vector3(24.90, -1.53, z), Vector3(0.03, 0.03, 0.80))
		var l := Label3D.new()
		l.text = ""
		l.font = load("res://assets/fonts/numero.ttf")
		l.font_size = 96
		l.pixel_size = 0.0042
		l.shaded = false
		l.modulate = Color("#ffb020")
		l.position = Vector3(24.885, -1.27, z)
		l.rotation = Vector3(0, -PI / 2, 0)
		s.add_child(l)
		out.append(l)
	s.add_child(b.node())
	return out
