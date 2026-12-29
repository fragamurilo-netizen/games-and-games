extends Node
## godot --headless --path . -- --tool=identidade25_test
const CUTS := ["taper_baixo", "risca_curva", "franja_partida", "afro_taper", "cachos_moicano", "bob_curto", "ondas_longas", "coque_no"]
const BEARDS := ["degrade_curto","barba_circular","verdi","bigode_fino","queixo_marcado"]
const FACIAL := ["curva_nasal","arco_labial","angulo_queixo","sulco_orbital","oleosidade","arco_frontal","largura_maxilar","projecao_malar","raiz_nasal","projecao_labios","subtom","poros","rubor","transpiracao"]
var failures := 0
var checks := 0


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		if failures <= 12:
			print("Falha · ", label)


func _ready() -> void:
	Save.dry = true
	_seeded()
	AthleteBody.warm_up()
	Gfx.level = Gfx.ALTA
	for id: String in ["100m_f", "fut_m"]:
		var ev := Roster.event(id)
		var p := Roster.person(ev, "BRA", Escalacao.MUNDO)
		if id == "fut_m":
			p = Escalacao.elenco(ev,p)[5]
		var spec: Dictionary = p.spec
		var shape := AthleteBody._shape(spec)
		var eye := FineHead.fit(shape[0],spec.altura,float(spec.get("palpebra",0.18)))
		print("Retrato · ", id, " · ", p.nome," · ", spec.cabelo, " · ", eye)
		check(eye.z >= 0.0 and eye.z < 0.25, "Limite de repouso da pálpebra " + id)
		var surface := HairCards.build(AthleteBody.FIOS.get(spec.cabelo,"curto"),shape[0],shape[1],spec.altura,Color.BLACK,0.0,spec)
		_geometry(spec, id + " retrato")
		var v: PackedVector3Array = surface.arrays[Mesh.ARRAY_VERTEX]
		var ix: PackedInt32Array = surface.arrays[Mesh.ARRAY_INDEX]
		var longest := 0.0
		for i in range(0,ix.size(),3):
			for j in 3:
				longest = maxf(longest,v[ix[i+j]].distance_to(v[ix[i+((j+1)%3)]]))
		print("Maior aresta do cabelo · ", longest)
		check(longest < 0.11, "Sem pontas espúrias no penteado " + id)
	for id: String in ["50livre","50livre_f","keirin_m","keirin","100m","100m_f","solo","solo_m","ski_m","ski_f"]:
		var spec: Dictionary = Roster.person(Roster.event(id),"BRA",24).spec
		_geometry(spec,id)
		if id in ["100m","100m_f"]:
			_portrait(spec,id)
			_hair(spec,id)
			_ponytail(spec, id)
	_masks()
	_wet_runs()
	print("Identidade · %d verificações · %d falhas" % [checks,failures])
	get_tree().quit(int(failures != 0))


func _seeded() -> void:
	var styles := {}
	var beards := {}
	var colors := {}
	for ev: Dictionary in DB.sports:
		for i in 8:
			var p := Roster.person(ev, "BRA", 500+i)
			var sp: Dictionary = p.spec
			var profile: Dictionary = sp.porte.relevo
			check(profile.size() == 6 and not sp.porte.silhueta.is_empty(), "Contorno em " + ev.id)
			for k in Person.Physique.REGIONS:
				check(float(profile[k]) >= 0.0 and float(profile[k]) <= 1.0, "Faixa de " + k)
			if i == 0:
				check(sp == Roster.person(ev, "BRA", 500).spec, "Repetição " + ev.id)
			if Person.Physique.WEIGHT_CLASSES.has(ev.id):
				check(Person.Physique.weight_kg(sp,sp.sexo=="f") <= int(Person.Physique.WEIGHT_CLASSES[ev.id]), "Pesagem " + ev.id)
			styles[sp.cabelo] = true
			beards[sp.barba_tipo] = true
			colors[sp.cabelo_cor] = true
	for id: String in ["fut_m","fut_f","basq_m","basq_f","volei_m","volei_f"]:
		var sp: Dictionary = Roster.person(Roster.event(id),"BRA",27).spec
		var pivot := sp.duplicate(true)
		var forward := sp.duplicate(true)
		var sport := Escalacao.chave(Roster.event(id))
		Person.Physique.role_contours(pivot,sport,"goleiro" if sport=="futebol" else "pivo")
		Person.Physique.role_contours(forward,sport,"lateral" if sport=="futebol" else "ala")
		check(pivot.porte.relevo.ombro > forward.porte.relevo.ombro, "Ombros por posição " + id)
		check(pivot.porte.relevo.panturrilha < forward.porte.relevo.panturrilha, "Pernas por posição " + id)
		check(Person.Physique.weight_kg(pivot,pivot.sexo=="f") == Person.Physique.weight_kg(forward,forward.sexo=="f"), "Mesma massa " + id)
	var swim := Person.Physique._loads("natacao")
	var track := Person.Physique._loads("keirin")
	check(swim[2] > track[2] and swim[3] < track[3], "Ênfases de natação e pista")
	print("Fichas · %d provas · %d cortes · %d cores · %d estilos de barba incluindo sem barba" % [DB.sports.size(), styles.size(), colors.size(), beards.size()])


func _geometry(spec: Dictionary, id: String) -> void:
	var old := spec.duplicate(true)
	old.porte.erase("relevo")
	var a := AthleteBody._shape(old)
	var b := AthleteBody._shape(spec)
	check(a[1] == b[1] and a[2] == b[2], id + " mesmas articulações")
	check(Person.Physique.fitness(spec) == Person.Physique.fitness(old), id + " mesmos atributos")
	var verts: PackedVector3Array = a[0]
	var next: PackedVector3Array = b[0]
	var top := 0.0
	var moved := 0
	var lower := 0.0
	var upper := 0.0
	var knee := (a[1]["l-knee"] as Vector3).y
	var hip := (a[1]["l-upper-leg"] as Vector3).y
	var neck := (a[1].neck as Vector3).y
	var arm: PackedFloat32Array = AthleteBody._topo.arm
	var shoulder: Vector3 = a[1]["l-shoulder"]
	var elbow: Vector3 = a[1]["l-elbow"]
	var inner := 0.0
	var samples := 0
	for i: int in MhBase._parts.pele.v:
		var d := verts[i].distance_to(next[i])
		if d > 0.0002:
			moved += 1
		top = maxf(top, d)
		if verts[i].y > hip and verts[i].y < neck:
			upper = maxf(upper,d)
			var t := inverse_lerp(shoulder.y, elbow.y, verts[i].y)
			# O vinco no encontro com o tronco compartilha pesos da
			# clavícula. Meça quanto a face interna avança rumo às costelas.
			if t > 0.02 and t < 0.43 and arm[i] > 0.45 and absf(verts[i].x) < lerpf(shoulder.x,elbow.x,t) - 0.008:
				inner = maxf(inner, absf(verts[i].x) - absf(next[i].x))
				samples += 1
		if verts[i].y < hip and verts[i].y > knee:
			lower = maxf(lower,d)
	check(top < 0.014 and moved > 120 and upper > 0.0008 and lower > 0.0008, id + " relevo localizado")
	check(samples > 2 and inner < 0.001, "%s avanço da face interna do braço com %d pontos e %.2f mm" % [id, samples, inner * 1000.0])
	print("%s · %d pontos de pele · tronco e braços %.2f mm · coxa %.2f mm" % [id,moved,upper*1000.0,lower*1000.0])


func _portrait(spec: Dictionary, id: String) -> void:
	var legacy := spec.duplicate(true)
	for key in FACIAL:
		legacy.retrato.erase(key)
	var p: PackedVector3Array = AthleteBody._shape(legacy)[0]
	var q: PackedVector3Array = AthleteBody._shape(spec)[0]
	var delta := 0.0
	for i in p.size():
		delta = maxf(delta,p[i].distance_to(q[i]))
	check(delta > 0.0001 and delta < 0.005, "Relevo do rosto " + id)
	check(p[FineHead.LID_UP].distance_to(q[FineHead.LID_UP]) < 0.0001, "Preserva pálpebra " + id)


func _hair(spec: Dictionary, id: String) -> void:
	var shape := AthleteBody._shape(spec)
	var used := {}
	for cut in CUTS:
		spec.cabelo = cut
		check(AthleteEditor.CUTS.has(cut) and AthleteBody.FIOS.has(cut), "Corte no editor " + cut)
		var style: String = AthleteBody.FIOS[cut]
		var surface := HairCards.build(style,shape[0],shape[1],spec.altura,Color.BLACK,0.0,spec)
		var p: PackedVector3Array = surface.arrays[Mesh.ARRAY_VERTEX]
		var n: PackedVector3Array = surface.arrays[Mesh.ARRAY_NORMAL]
		var valid := p.size() == n.size() and p.size() > 0
		if cut == "coque_no":
			var top := 0.0
			for q: Vector3 in p:
				top = maxf(top, q.y)
			check(top < spec.altura * 1.045, "Nó junto à cabeça " + id)
		var curved := 0
		for i in range(0,p.size()-1,2):
			if not p[i].is_finite() or not n[i].is_finite():
				valid = false
				break
			if n[i].distance_to(n[i+1]) > 0.04:
				curved += 1
		check(valid and curved > p.size()*0.20, "Curvatura e normais " + cut)
		check(not used.has(hash(p)), "Silhueta distinta " + id + " " + cut)
		used[hash(p)] = true
		check(not surface.balanco.is_empty(), "Movimento de " + cut)


func _ponytail(spec: Dictionary, id: String) -> void:
	var shape := AthleteBody._shape(spec)
	for cut in ["rabo", "rabo_alto", "tranca", "trancas_duplas", "rabos_duplos"] + HairCards.LONG_TAILS.keys():
		spec.cabelo = cut
		var surface := HairCards.build(AthleteBody.FIOS[cut],shape[0],shape[1],spec.altura,Color.BLACK,0.0,spec)
		var cu: PackedFloat32Array = surface.arrays[Mesh.ARRAY_CUSTOM0]
		var aligned := true
		var mobile := 0
		for j in range(3,cu.size(),8):
			if cu[j] != cu[j+4]:
				aligned = false
			if cu[j] > 1.0:
				mobile += 1
		check(aligned and mobile > 100, "Pares de fios acompanham o mesmo elo " + cut + " " + id)


func _wet_runs() -> void:
	HairSim.force = true
	Athlete.lod = false
	var world := Node3D.new()
	add_child(world)
	var frame := 1.0 / 60.0
	for cut: String in HairCards.LONG_TAILS:
		check(AthleteEditor.CUTS.has(cut), "Corte longo disponível no editor " + cut)
		var person := Roster.person(Roster.event("100m_f"), "BRA", Escalacao.MUNDO)
		var spec: Dictionary = person.spec
		spec.cabelo = cut
		var a := Athlete.create(spec, {})
		world.add_child(a)
		a.set_process(false)
		var h := a.hair
		if h == null:
			check(false, "Movimento ausente " + cut)
			a.free()
			continue
		var response: Vector4 = a.body.skin.get_shader_parameter("response_skin")
		check(is_equal_approx(response.w,spec.retrato.transpiracao) and is_equal_approx(response.x,spec.retrato.subtom), "Parâmetros da pele " + cut)
		check(h.nc == (2 if cut == "trancas_boxe" else 1), "Amarrações " + cut)
		var length := 0.0
		for j in range(1,h.nn):
			length += h.ln[j]
		check(length > spec.altura * 0.185, "Comprimento " + cut)
		var deep := 0.0
		var shoulder := 0.0
		var stretch := 0.0
		var back := 0.0
		for i in 150:
			if i == 65:
				a.set_wetness(0.92)
			if i < 100:
				a.run_at(7.0)
				if i >= 55:
					a.rotation.y += 3.4 * frame
				a.position += a.basis.z * (7.0 * frame)
			elif i == 100:
				a.play("parado", {"blend": 0.28})
			a.advance(frame)
			HairSim.tick()
			var inverse := Basis(h._q).inverse()
			for j in h.p.size():
				if j % h.nn == 0:
					continue
				var local := h._chest * h.p[j]
				var q := inverse * h.p[j] - h.hc
				deep = maxf(deep,(1.0 - (q / (h.he + Vector3.ONE * minf(h.rah[j],0.0))).length()) * h.he.x)
				stretch = maxf(stretch,absf(h.p[j].distance_to(h.p[j-1]) / h.ln[j] - 1.0))
				shoulder = maxf(shoulder,h._arm_push(local,0.0).length())
				back = maxf(back,local.z - h._depth(local.x,local.y))
		print("%s · %.1f cm · crânio %.2f mm · braço %.2f mm · costas %.2f mm" % [cut,length * 100,deep * 1000,shoulder * 1000,back * 1000])
		check(deep < 0.015 and stretch < 0.12, "Física do cabelo longo " + cut)
		check(shoulder < 0.008 and back < 0.008, "Contato com ombros e costas " + cut)
		check(is_equal_approx(h._wet,0.92), "Chuva no cabelo " + cut)
		a.free()
	world.free()


func _masks() -> void:
	var masks := {}
	for style in BEARDS:
		check(AthleteEditor.BEARDS.has(style) and Person.BEARD_LENGTHS.has(style), "Barba no editor " + style)
		var contour := PackedByteArray()
		var active := 0
		for x in 35:
			for y in range(-30,31):
				var opacity := AthleteBody._beard_mask(style,x*0.002,y*0.002,x*0.050,0.0,0.0)
				contour.append(roundi(opacity * 255.0))
				if opacity > 0.25:
					active += 1
		check(active > 30 and not masks.has(hash(contour)), "Máscara de barba distinta " + style)
		masks[hash(contour)] = true
