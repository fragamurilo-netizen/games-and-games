extends RefCounted
## Planos do rosto fictício em decímetros, no espaço da malha de repouso.
## A régua frontal não distingue um arco alto de um rosto de bochechas
## cheias com a mesma largura. O perfil do atleta já traz essa informação.
## As máscaras usam o índice original, inclusive nas emendas de textura.
static var _lock := Mutex.new()
static var _lower := PackedVector4Array()
static var _middle := PackedVector4Array()
static var _upper := PackedVector4Array()


static func _regions(d: HumanData) -> void:
	_lock.lock()
	if _lower.is_empty():
		var used := PackedByteArray()
		used.resize(d.pos.size())
		# Os vértices comuns à cabeça e ao tronco pertencem ao pescoço.
		for id: int in d.tris.body:
			used[d.rpos[id]] = 1
		for id: int in d.tris.head:
			var i := d.rpos[id]
			if used[i] != 0:
				continue
			used[i] = 1
			var t := d.pos[i]
			var z := absf(t.z)
			var front := smoothstep(.64,.872,t.x)
			if front <= 0.0:
				continue
			# Ângulo junto ao ramo ascendente, corpo da mandíbula e mento.
			var ramus := exp(-Vector2((t.x-.935)/.365,(t.y-6.545)/.30).length_squared())
			ramus *= front*smoothstep(.277,.475,z)*(1.-smoothstep(6.86,7.05,t.y))
			var base := front*smoothstep(.08,.34,z)*(1.-smoothstep(6.315,6.517,t.y))
			base *= smoothstep(6.00,6.25,t.y)*(1.-smoothstep(.41,.68,z))
			var chin := smoothstep(1.,1.32,t.x)*(1.-smoothstep(.13,.36,z))
			chin *= 1.-smoothstep(6.32,6.47,t.y)
			if ramus+base+chin > .001:
				_lower.append(Vector4(ramus,base,chin,i))
			# O relevo da maçã termina abaixo da pálpebra e a cavidade
			# bucal se fecha antes da comissura dos lábios.
			var cheek := front*smoothstep(.283,.46,z)*(1.-smoothstep(7.07,7.19,t.y))
			var ridge := exp(-Vector2((t.x-1.123)/.493,(t.y-7.018)/.194).length_squared())*cheek
			var hollow := exp(-Vector2((t.x-1.220)/.323,(t.y-6.766)/.169).length_squared())*cheek
			var upper_jaw := smoothstep(1.01,1.37,t.x)*smoothstep(.13,.30,z)
			upper_jaw *= exp(-Vector2((t.y-6.832)/.144,(z-.312)/.183).length_squared())*smoothstep(6.60,6.74,t.y)
			if ridge+hollow+upper_jaw > .001:
				_middle.append(Vector4(ridge,hollow,upper_jaw,i))
			# Têmpora e arcada orbitária ficam fora das margens dos olhos.
			var temple := front*smoothstep(.46,.64,z)*smoothstep(7.28,7.49,t.y)*(1.-smoothstep(7.62,8.04,t.y))
			var brow := smoothstep(1.,1.32,t.x)*smoothstep(7.39,7.50,t.y)
			brow *= exp(-Vector2((z-.299)/.323,(t.y-7.537)/.207).length_squared())
			var bridge := smoothstep(1.38,1.58,t.x)*(1.-smoothstep(.02,.154,z))
			bridge *= smoothstep(6.805,6.931,t.y)*(1.-smoothstep(7.027,7.306,t.y))
			if temple+brow+bridge > .001:
				_upper.append(Vector4(temple,brow,bridge,i))
	_lock.unlock()


static func sculpt(r: Rig2D, d: HumanData, p: PackedVector3Array) -> void:
	var f := r.face
	if not r.video_motion or r.outfit not in ["","walk"] or not f.has("jaw_plane") \
			or f.has("real_key") or f.has("measured_face") or f.has("m3d"):
		return
	_regions(d)
	# O retrato de estúdio já mede o contorno frontal. Preservar essa
	# largura e aproveitar sobretudo a profundidade que a foto não dá.
	var breadth := .37 if String(f.get("portrait_key","")) != "" else 1.
	var genes: Dictionary = f.dna
	var span := clampf((float(f.maxilla_span)-1.)/.173,-1.,1.)
	var width := float(genes.width)
	var jaw := clampf(.48*float(genes.jaw)+.29*width+.23*span,-1.,1.)
	var chin := clampf((float(f.chin_span)-1.)*2.45+.36*float(genes.chin),-1.,1.)
	var angle := float(f.jaw_plane)
	var jaw_z := breadth*clampf(.105*jaw+.055*(float(f.masseter)-.84),-.089,.089)
	var chin_z := breadth*(.047*chin+.017*jaw)
	var chin_x := clampf(.039*chin+.021*angle,-.045,.045)
	var chin_y := clampf(-.029*float(genes.length)-.021*float(genes.chin),-.04,.04)
	for field: Vector4 in _lower:
		var i := int(field.w)
		var side := signf(d.pos[i].z)
		p[i].z += side*(field.x*jaw_z+field.y*chin_z)
		p[i].x += field.z*chin_x
		p[i].y += field.x*(.062*angle-.025*jaw) + (field.y+field.z)*chin_y
	var arch := .52*float(genes.cheek)+.27*span+.21*width
	var slope := clampf((float(f.malar_angle)-.19)/.175,-1.,1.)
	var pad := clampf((float(f.buccal)-.94)*1.90-.26*arch,-1.,1.)
	var projection := clampf(float(f.maxilla_depth)-.051,-.04,.04)
	for field: Vector4 in _middle:
		var i := int(field.w)
		var side := signf(d.pos[i].z)
		p[i].z += side*breadth*(field.x*.067*arch+field.y*.052*pad+field.z*.038*span)
		p[i].x += field.x*.035*arch + field.y*.034*pad + field.z*projection
		p[i].y -= field.x*.036*slope
	var temples := breadth*(.043*width+.022*span)
	var ridge := clampf(.029*float(genes.orbit)-.48*float(f.orbital_set)+.018*float(genes.brow),-.041,.041)
	var tilt := .042*float(f.orbital_axis)
	var nose := clampf(.029*float(genes.bridge)+.016*float(genes.tip)+.084*(float(f.nose_tip_projection)-1.),-.037,.037)
	for field: Vector4 in _upper:
		var i := int(field.w)
		var at := d.pos[i]
		p[i].z += signf(at.z)*field.x*temples
		p[i].x += field.y*(ridge+tilt*(absf(at.z)-.3)) + field.z*nose
