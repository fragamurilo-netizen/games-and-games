extends SceneTree
## godot --headless --path . --script res://tools/acabamento_jaula_probe.gd
const Trim := preload("res://scripts/ui/fight2d/cage_trim_3d.gd")
const Quality := preload("res://scripts/ui/fight2d/fight_quality.gd")
const Design := preload("res://scripts/ui/fight2d/venue_design.gd")
var checks := 0
var errors := 0


func _check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		push_error(what)
		errors += 1


func _cover(height: float, rail: bool, heavy: bool) -> int:
	var m := Trim.pad(height,rail,heavy)
	_check(m.get_surface_count()==1,"Capa com material único")
	var a := m.surface_get_arrays(0)
	var pos: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var tangents: PackedFloat32Array = a[Mesh.ARRAY_TANGENT]
	var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	var bounds := m.get_aabb()
	var diameter := .668 if rail else 1.28
	_check(is_equal_approx(bounds.size.x,diameter) and is_equal_approx(bounds.size.z,diameter),"Largura da capa")
	_check(is_equal_approx(bounds.size.y,height) and bounds.get_center().length() < .0001,"Vão entre apoios")
	_check(pos.size()==normals.size() and pos.size()*4==tangents.size(),"Tangente e normal por vértice")
	var winding := true
	var valid := true
	for i in range(0,idx.size(),3):
		var j := idx[i]
		var n := (pos[idx[i+1]]-pos[j]).cross(pos[idx[i+2]]-pos[j])
		if n.dot(normals[j]) >= 0.:
			winding = false
	for j in pos.size():
		var tangent := Vector3(tangents[j*4],tangents[j*4+1],tangents[j*4+2])
		if not tangent.is_finite() or not normals[j].is_finite() or absf(tangent.dot(normals[j]))>.002:
			valid = false
	_check(winding,"Faces invertidas ou sem área")
	_check(valid,"Base tangente inválida")
	return idx.size()/3


func _canvas(sides: int, ap: float) -> void:
	var stage := FightStage2D.new()
	stage.ring = sides == 4
	var view := FightView3D.new()
	view.brain = stage
	view._quality = Quality.new(2,false)
	view._bowl = ArenaBowl.new(Design.new(),stage.ring)
	view._oct = ap/cos(PI/8.)
	view._canvas(ap/cos(PI/sides),sides,PI/sides)
	var mat := view._surface_mat
	_check(mat.get_shader_parameter("padded_edge")==(not stage.ring),"Boxe sem marca de grade")
	_check(is_equal_approx(mat.get_shader_parameter("ap"),ap),"Tamanho da área de combate")
	_check(view._arena_load.spring.size()==(0 if stage.ring else sides),"Um estado de vibração por painel")
	var logos := 0
	for node in view._venue.get_children():
		if not node is Label3D or node.position.length()<ap*.4:
			continue
		logos += 1
		if not stage.ring:
			var width: float = node.font.get_string_size(node.text,HORIZONTAL_ALIGNMENT_LEFT,-1,100).x*node.pixel_size
			for x: float in [-.5,.5]:
				for y: float in [-.5,.5]:
					var corner: Vector3 = node.position + node.basis.x*width*x + node.basis.y*node.pixel_size*100.*y
					_check(corner.length() < ap-FightView3D.WARNING,"Impressão encosta na linha de aviso")
	_check(logos==8,"Oito marcas nas laterais da lona")
	view._venue.free()
	view.free()
	stage.free()


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var trim := Trim.new()
	var h := FightView3D.FENCE_H
	for feet in [25.,30.]:
		var ap := float(feet)*ArenaBowl.METER*.3048*.5
		for sides: int in [4,6,8,10,24]:
			_canvas(sides,ap)
			if sides==4:
				continue
			var width := 2.*ap*tan(PI/sides)
			for rail in [true,false]:
				var span := width if rail else h+.6
				var light := _cover(span,rail,false)
				var heavy := _cover(span,rail,true)
				_check(light<=150 and light < heavy and heavy<=700,"Custo da peça nas duas qualidades")
			if sides==24:
				continue
			var wall := trim.mesh_for(width,h,false,Color.RED)
			var door := trim.mesh_for(width,h,true,Color.RED)
			_check(door!=wall and door.get_faces().size()>wall.get_faces().size(),"Ferragens do portão")
			_check(door==trim.mesh_for(width,h,true,Color.RED),"Malha reaproveitada")
			_check(is_equal_approx(wall.get_aabb().size.x,width),"Módulo recortado no vértice da jaula")
			# No topo há um punho em volta do tubo, fora do vão do portão.
			var inside := 0.
			for pt: Vector3 in door.get_faces():
				if pt.y < h-.34:
					inside = minf(inside,pt.z)
			_check(inside>=-.28 and door.get_aabb().end.z<1.4,"Ferragens atrás do acolchoado")
	print("Octógono · 25 e 30 pés · 6, 8, 10 e 24 painéis e ringue · %d verificações · %d falhas" % [checks,errors])
	quit(int(errors>0))
