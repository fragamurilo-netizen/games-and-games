extends RefCounted
## Peças do MakeHuman presas à pele HM08: cabelos em mechas com a textura de fios do próprio
## acervo (CC0). As sobrancelhas do acervo entram como desenho na pele (`brow_box`). `tools/content/makehuman_pecas.py` prende cada vértice a quatro
## vértices da pele; aqui a conta é refeita com a pele de cada morador, então a peça acompanha o
## formato da cabeça, a idade e a animação. A cor é a do cabelo da pessoa.

const MO = preload("res://scripts/actors/body/mesh_out.gd")
const PARTS := preload("res://assets/characters/hm08_pecas.tres")
## Material do shader: fios com textura própria (luminância e transparência em CUSTOM2).
const M_FIBER := 17
## Material do shader: dente e língua, foscos e escuros enquanto a boca está fechada.
const M_TOOTH := 18
## Osso da mandíbula no esqueleto do jogo.
const JAW := 19


## Corte do acervo para o estilo e o tipo de fio da pessoa: {"name", "volume"}; vazio quando o
## corte é só pintado na pele (raspado, careca). "bun" pede o nó do coque por cima. "hang" diz
## quanto o fio é solto ou preso (cresce pouco em volume) e "fall", quanto ele desce ao crescer.
static func hair_for(style: String, strand: String, pick: float) -> Dictionary:
	var curly := strand in ["cacheado", "crespo"]
	match style:
		"black":
			return {"name": "afro01", "volume": 1.0}
		"cacheado_curto":
			return {"name": "afro01", "volume": 0.62}
		"cacheado":
			return {"name": "afro01", "volume": 1.28}
		"militar":
			return {"name": "afro01" if curly else "short04", "volume": 0.2 if curly else 0.35}
		"curto":
			if curly:
				return {"name": "afro01", "volume": 0.4}
			return {"name": "short02" if pick < 0.5 else "short04", "volume": 1.0}
		"topete":
			if curly:
				return {"name": "afro01", "volume": 0.52}
			return {"name": "short01" if pick < 0.5 else "short03", "volume": 1.0}
		"rabo":
			return {"name": "ponytail01", "volume": 1.0, "hang": 1.0, "fall": 1.0}
		"coque":
			return {"name": "coque01", "volume": 1.0, "bun": true, "hang": 1.0}
		"trancas":
			return {"name": "braid01", "volume": 1.0, "hang": 1.0, "fall": 1.0}
	match style:
		"medio":
			return {"name": "afro01", "volume": 1.1} if curly else {"name": "bob02", "volume": 1.0, "hang": 0.6, "fall": 0.6}
		"chanel":
			return {"name": "afro01", "volume": 0.95} if curly else {"name": "bob01", "volume": 1.0, "hang": 0.6, "fall": 0.6}
		"longo":
			return {"name": "afro01", "volume": 1.35} if curly else {"name": "long01", "volume": 1.0, "hang": 1.0, "fall": 1.0}
	return {}


## Desenho da sobrancelha pelo traço da pessoa (-1 fina a 1 grossa): onde ele fica na camada de
## sobrancelhas, (u de dentro, v de cima, u da ponta, v de baixo). O shader do rosto aplica na pele.
static func brow_box(thickness: float) -> Vector4:
	var k := 0 if thickness < -0.3 else (1 if thickness < 0.25 else (2 if thickness < 0.65 else 3))
	var boxes: PackedFloat32Array = PARTS.get_meta("brow_boxes")
	return Vector4(boxes[k * 4], boxes[k * 4 + 1], boxes[k * 4 + 2], boxes[k * 4 + 3])


## Escreve a peça `name` em `o`. `skin` = vértices da pele pronta (HM08.build), `scale` e
## `head_scale` = tamanho do corpo e da cabeça em relação à pessoa de referência, `center` = centro
## da cabeça (as normais saem dele, para a luz correr lisa pelas mechas). `volume` encolhe a
## peça para perto da pele; acima de `press_y` (altura no corpo) ela é achatada, debaixo do chapéu;
## `lift` afasta da pele (sobrancelha, que nasce rente). `growth` = cabelo crescido desde o
## último corte, em metros: os cortes curtos e os crespos ganham volume; os de fio solto ou
## preso (`hang` de 0 a 1) quase não, e descem pela nuca e pelos ombros (`drop` de 0 a 1).
## `gray` = parte dos fios que já embranqueceu (0 a 1).
static func add(o: MO, name: String, skin: PackedVector3Array, scale: float, head_scale: float, color: Color,
		center: Vector3, volume := 1.0, press_y := INF, lift := 0.0, growth := 0.0, hang := 0.0, drop := 0.0, gray := 0.0) -> void:
	if not PARTS.has_meta(name + "_ids"):
		return
	var ids: PackedInt32Array = PARTS.get_meta(name + "_ids")
	var mix: PackedFloat32Array = PARTS.get_meta(name + "_mix")
	var rest: PackedVector3Array = PARTS.get_meta(name + "_rest")
	var head: PackedFloat32Array = PARTS.get_meta(name + "_head")
	var uv: PackedVector2Array = PARTS.get_meta(name + "_uv")
	var fade: PackedFloat32Array = PARTS.get_meta(name + "_fade")
	var colors := PackedColorArray()
	colors.resize(rest.size())
	var layer := float(PARTS.get_meta(name + "_layer"))
	var n := rest.size()
	var first := o.verts.size()
	var verts := PackedVector3Array()
	verts.resize(n)
	var normals := PackedVector3Array()
	normals.resize(n)
	var tex := PackedFloat32Array()
	tex.resize(n * 4)
	var puff := growth * lerpf(0.86, 0.09, hang)
	var fall := growth * drop
	var reach := 0.012 * head_scale
	var span := 0.14 * head_scale
	for i in n:
		var k := i * 4
		var p := skin[ids[k]] * mix[k] + skin[ids[k + 1]] * mix[k + 1] + skin[ids[k + 2]] * mix[k + 2] + skin[ids[k + 3]] * mix[k + 3]
		var r := rest[i] * (lerpf(scale, head_scale, head[i]) * volume)
		if p.y + r.y > press_y:
			r *= 0.22
		p += r
		var d := p - Vector3(center.x, minf(p.y, center.y), center.z)
		normals[i] = d.normalized() if d.length_squared() > 1e-10 else Vector3.UP
		# A raiz fica na pele; o volume cresce com a distância que o fio já tinha dela.
		p += normals[i] * (lift + puff * clampf(r.length() / reach, 0.25, 1.0))
		if p.y < center.y:
			p.y -= fall * smoothstep(0.0, span, center.y - p.y)
		verts[i] = p
		colors[i] = Color(color.r, color.g, color.b, fade[i])
		tex[k] = uv[i].x
		tex[k + 1] = uv[i].y
		tex[k + 2] = layer
		# 1 = tem desenho de fios; a fração acima disso é a parte de fios brancos
		tex[k + 3] = 1.0 + clampf(gray, 0.0, 1.0) * 0.98
	o.verts.append_array(verts)
	o.norms.append_array(normals)
	o.cols.append_array(colors)
	var material := PackedVector2Array()
	material.resize(n)
	material.fill(Vector2(M_FIBER, 0))
	o.uvs.append_array(material)
	o.uv2s.append_array(uv)
	var flat := PackedByteArray()
	flat.resize(n)
	o.smooth.append_array(flat)
	var layers := PackedFloat32Array()
	layers.resize(n * 4)
	o.lay_top.append_array(layers)
	for i in n:
		layers[i * 4 + 3] = -1.0
	o.lay_bot.append_array(layers)
	o.tex.resize(first * 4)
	o.tex.append_array(tex)
	o.bones.append_array(PARTS.get_meta(name + "_bones"))
	o.weights.append_array(PARTS.get_meta(name + "_weights"))
	o.idx.append_array(_shift(PARTS.get_meta(name + "_tris0"), first))
	o.lod1.append_array(_shift(PARTS.get_meta(name + "_tris1"), first))
	o.lod2.append_array(_shift(PARTS.get_meta(name + "_tris2"), first))


## Dentes ou língua: peça lisa dentro da boca, na superfície da pele. A de cima fica presa à
## cabeça e a de baixo à mandíbula. De longe (último nível de detalhe) não entra.
static func add_solid(o: MO, name: String, skin: PackedVector3Array, head_scale: float, material: int) -> void:
	if not PARTS.has_meta(name + "_rest"):
		return
	var anchors: PackedInt32Array = PARTS.get_meta(name + "_anchors")
	var rest: PackedVector3Array = PARTS.get_meta(name + "_rest")
	var bone: PackedInt32Array = PARTS.get_meta(name + "_bone")
	var tint: PackedVector3Array = PARTS.get_meta(name + "_tint")
	# Meio da boca desta pessoa, um para a arcada de cima e outro para a de baixo.
	var per := anchors.size() / 2
	var centers: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
	for g in 2:
		for k in per:
			centers[g] += skin[anchors[g * per + k]]
		centers[g] /= float(per)
	var n := rest.size()
	var first := o.verts.size()
	var verts := PackedVector3Array()
	verts.resize(n)
	var colors := PackedColorArray()
	colors.resize(n)
	var bones := PackedInt32Array()
	bones.resize(n * 4)
	var weights := PackedFloat32Array()
	weights.resize(n * 4)
	for i in n:
		var k := i * 4
		verts[i] = centers[1 if bone[i] == JAW else 0] + rest[i] * head_scale
		colors[i] = Color(tint[i].x, tint[i].y, tint[i].z)
		bones[k] = bone[i]
		weights[k] = 1.0
	o.verts.append_array(verts)
	o.norms.append_array(PARTS.get_meta(name + "_normal"))
	o.cols.append_array(colors)
	var uv := PackedVector2Array()
	uv.resize(n)
	uv.fill(Vector2(material, 0))
	o.uvs.append_array(uv)
	uv.fill(Vector2.ZERO)
	o.uv2s.append_array(uv)
	var flat := PackedByteArray()
	flat.resize(n)
	o.smooth.append_array(flat)
	var layers := PackedFloat32Array()
	layers.resize(n * 4)
	o.lay_top.append_array(layers)
	for i in n:
		layers[i * 4 + 3] = -1.0
	o.lay_bot.append_array(layers)
	o.bones.append_array(bones)
	o.weights.append_array(weights)
	var tris := _shift(PARTS.get_meta(name + "_tris"), first)
	o.idx.append_array(tris)


static func _shift(tris: PackedInt32Array, first: int) -> PackedInt32Array:
	var out := tris.duplicate()
	for i in out.size():
		out[i] += first
	return out
