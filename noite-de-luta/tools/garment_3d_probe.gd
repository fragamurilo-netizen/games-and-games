extends SceneTree
## godot --headless --script res://tools/garment_3d_probe.gd
## Confere a malha do uniforme, os dois lados do forro e a seleção das
## tramas. O material de apresentação continua usando o molde inteiro.

var errors := 0
var checks := 0
var pieces := 0
var range_tri := Vector2i(999999, 0)


func _check(ok: bool, label: String) -> void:
	checks += 1
	if ok:
		return
	errors += 1
	if errors <= 8:
		push_error(label)


func _piece(source: Array, dress: HumanDress) -> void:
	var r := dress.r
	var shape := dress.shorts_cut()
	var layered := r.kit_cut == "duplo" and not r.boxing
	var mat := dress.cloth()
	var liner_end := float(mat.get_shader_parameter("liner_end"))
	_check(mat.get_shader_parameter("textile") == Wardrobe.weave(r.kit_fabric), "Trama incorreta")
	_check(mat.get_shader_parameter("cloth_type") == r.kit_fabric, "Acabamento trocado")
	_check(mat.get_shader_parameter("patch") == (r.kit_label != ""), "Opção de sobrenome ignorada")
	_check(mat.get_shader_parameter("emblem") == HumanDress.KitPrint.emblem(r.kit_title), "Emblema do campeão")
	_check(layered == (liner_end > 0.0), "Forro no corte errado")
	var arr := dress.panels(source.duplicate())
	var index: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var tags: PackedFloat32Array = arr[Mesh.ARRAY_CUSTOM0]
	var vertices: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var weights: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
	var uv: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
	var tri := index.size() / 3
	range_tri.x = mini(range_tri.x,tri)
	range_tri.y = maxi(range_tri.y,tri)
	_check(tri > 100 and index.size() < source[Mesh.ARRAY_INDEX].size(), "Corte vazio ou molde inteiro")
	_check(tags.size() == vertices.size()*4 and tags.size() == weights.size(), "Tamanho de atributos")
	_check(uv.size() == vertices.size(), "Coordenada de cintura")
	var top := 0
	var hem := [0,0]
	var inner := [0,0]
	var valid := true
	for i in index:
		var p := i*4
		var kind := tags[p]
		var y := tags[p+1]
		var side := 1 if tags[p+3] > 0.0 else 0
		if kind == 0.0 and y > -0.70 and y < -0.54 and uv[i].x > 0.7:
			top += 1
		if kind == 1.0 and absf(y-shape.x) < 0.079:
			hem[side] += 1
		if kind == 3.0:
			var total := weights[p]+weights[p+1]+weights[p+2]+weights[p+3]
			valid = valid and absf(total-1.0) < 0.002 and vertices[i].is_finite()
			if y > shape.x and y < liner_end:
				inner[side] += 1
	_check(valid, "Peso ou vértice inválido no forro")
	_check((top > 0) == r.fem, "Remoção do top ou malha invisível no tronco")
	_check(hem.min() > 15, "Bainha incompleta")
	_check(inner.min() > 15 if layered else inner.max() == 0, "Forro assimétrico")
	pieces += 1


func _initialize() -> void:
	var world := GameWorld.new()
	world.rng.seed = 21378
	var data := HumanData.get_one()
	_check(HumanDress.KitPrint.emblem(true) != HumanDress.KitPrint.emblem(false), "Coroa trocada pelo pulso")
	for division: String in ["M77","F57"]:
		var fighter := FighterGenerator.make(world,division,78.0,28,false,"BRA")
		var rig := Rig2D.from_fighter(world,fighter,1.0)
		var holder := Node3D.new()
		var body := Human3D.make(rig,holder)
		var dress := HumanDress.new(body,rig)
		var shell := dress.bridge(data,body.shape_pos)
		var moved := 0
		var valid := true
		for i in shell.size():
			var step := shell[i]-body.shape_pos[i]
			if step.length_squared() < 0.00000001:
				continue
			moved += 1
			# A alça do top assenta na pele do ombro; aqui conta só o painel do calção.
			if data.cloth[i].y < -.80:
				continue
			# O calção solto passa reto de um glúteo ao outro; a borda do painel fica dentro da coxa.
			valid = valid and step.is_finite() and step.length() <= .621*body.unit
			valid = valid and absf(data.pos[i].z) < 1.021 and absf(data.pos[i].x) > .079
		_check(moved > 0, "O tecido não cruzou os vãos da malha")
		_check(valid, "O painel alterou um apoio ou o contorno do corpo")
		var normals := body._normals_of(data,shell,["cloth"])
		var source := body._surface(data,"cloth",shell,normals)
		for kind: String in Wardrobe.CUT_IDS:
			rig.kit_cut = kind
			for length: float in [0.82,1.12]:
				rig.kit_fabric = pieces % Wardrobe.FABRICS.size()
				rig.kit_length = length
				rig.kit_label = KitLabel.text_of(fighter) if length > 1.0 else ""
				rig.kit_title = length < 1.0
				_piece(source,dress)
		rig.equip_boxer(fighter,false)
		_piece(source,dress)
		rig.outfit = "walk"
		_check(dress.panels(source)[Mesh.ARRAY_INDEX] == source[Mesh.ARRAY_INDEX],"Entrada sem camisa")
		holder.free()
	print("Uniformes 3D · %d peças · %d a %d triângulos · %d verificações · %d erros" % [
		pieces,range_tri.x,range_tri.y,checks,errors])
	quit(int(errors > 0))
