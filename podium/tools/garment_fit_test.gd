extends Node
## bash tools/run.sh garment_fit_test
## Mede o molde de repouso e a margem de movimento das peças usadas
## pelo simulador. A resposta em movimento é medida em fabric_motion_test.
var checks := 0
var failures := 0


func check(condition: bool, summary: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		print("FALHA ",summary)


func _ready() -> void:
	AthleteBody.warm_up()
	var material := ShaderMaterial.new()
	material.shader = load("res://assets/shaders/athlete_kit.gdshader")
	check(material.shader != null, "material do uniforme")
	var ski := _inspect("ski_m",-1.0)
	var snow := _inspect("snow_m",1.0)
	check(snow.x>ski.x and snow.y>ski.y,"liberdade de tecido no cotovelo e joelho")
	ski = _inspect("ski_f",1.0)
	snow = _inspect("snow_f",-1.0)
	check(snow.x>ski.x and snow.y>ski.y,"cortes de neve permanecem distintos nos extremos do editor")
	_inspect("judo_f",0.0)
	_inspect("50livre",0.0)
	print("Moldes dos uniformes · %d verificações · %d falhas" % [checks,failures])
	get_tree().quit(int(failures>0))


func _inspect(id: String, fit: float) -> Vector2:
	var event := Roster.event(id)
	var person := Roster.person(event,"BRA",17)
	person.spec["caimento"] = fit
	var cuts := Kits.make(event.kit,person)
	var spec := Cast.spec_of(person,cuts[0])
	var kit: Dictionary = cuts[1]
	var is_snow := id.begins_with("snow_")
	var winter: bool = event.kit == "inverno"
	if winter:
		check(spec.get("winter_cut")== (2 if is_snow else 1),id+" molde")
		check(kit.design==Kits.Cut.CYCLING and kit.top_sleeve>0.83 and kit.bot_leg>0.84,id+" macacão ou jaqueta")
		check(kit.top_pattern==(6 if is_snow else 7),id+" painéis")
		check(spec.tecido.z==kit.absorption and kit.absorption<0.30,id+" absorção")
	var shape := AthleteBody._shape(spec)
	var p: PackedVector3Array = shape[0]
	p = Garment.encosta(p,AthleteBody._normals(p,"pele"),AthleteBody._normals(p,"justa"))
	var n := AthleteBody._normals(p,"justa")
	var result := Vector2.ZERO
	for side in 2:
		var name_part := "cima" if side==0 else "baixo"
		if not spec.get("tem_"+name_part,true):
			continue
		var slack := float(spec.get("folga_"+name_part,0.0))
		spec["folga"] = slack
		var part := Garment.build(name_part+("_s" if slack>0.0 else "_j"),p,n,shape[3],spec)
		var arrays: Array = part.arrays
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normal: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var c0: PackedFloat32Array = arrays[Mesh.ARRAY_CUSTOM0]
		var c1: PackedFloat32Array = arrays[Mesh.ARRAY_CUSTOM1]
		var sim: PackedFloat32Array = part.sim.to_float32_array()
		check(vertices.size()>64 and vertices.size()==normal.size(),id+" malha "+name_part)
		check(sim.size()==(8*vertices.size() if slack>0.0 else 0),id+" vínculo de simulação "+name_part)
		var ok := true
		var count := 0
		var margin := 0.0
		for j in vertices.size():
			if not vertices[j].is_finite() or not normal[j].is_finite():
				ok = false
				break
			if not winter:
				continue
			if side==0 and c0[4*j+2]<0.5:
				continue
			var along := c1[4*j+side]
			if along<0.42 or along>0.66:
				continue
			var move := sim[8*j+3]
			ok = ok and move>=0.0 and move<0.10
			margin += move
			count += 1
		check(ok,id+" posições, normais e limites "+name_part)
		if winter:
			check(count>10,id+" amostragem "+name_part)
			result[side] = 1000.0*margin/maxi(1,count)
	if winter:
		print("%s · margem no cotovelo %.2f mm · no joelho %.2f mm" % [id,result.x,result.y])
	return result
