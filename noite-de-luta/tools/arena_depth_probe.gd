extends SceneTree
## godot --headless --path . --script res://tools/arena_depth_probe.gd
## Com vídeo habilitado, também lê de volta a matriz de cada instância.
## O driver vazio devolve identidades. Nele verificamos a entrada da projeção.
const J := preload("res://scripts/ui/fight2d/loose_body_3d.gd")
const Pool := preload("res://scripts/ui/fight2d/canvas_shadows.gd")
const Board := preload("res://scripts/ui/fight2d/arena_board_3d.gd")
class Sample extends Pool:
	var values := []
	func _capsule(a: Vector3, b: Vector3, radius: float, density: Vector2) -> void:
		values.append([a,b,radius,density])
		super(a,b,radius,density)


var checks := 0
var failures := 0


func _check(ok: bool, msg: String) -> void:
	checks += 1
	if not ok:
		push_error(msg)
		failures += 1


func _initialize() -> void:
	_run.call_deferred()


func _board() -> void:
	var panel := Board.new()
	panel.prepare(null,"")
	root.add_child(panel)
	panel.update_feed({},true,false)
	_check(panel._title.visible and not panel._clock.visible, "Sem relógio inventado")
	var score := {"r":2,"clock":"1:07","a":"Araújo","b":"Montenegro"}
	var old := score.duplicate(true)
	panel.update_feed(score,true,false)
	_check(panel._clock.visible and not panel._title.visible,"Troca para o sinal da luta")
	_check(panel._clock.text.contains("R2") and panel._clock.text.contains("1:07"),"Round e tempo")
	_check(panel._names[0].text == "ARAÚJO" and panel._names[1].text == "MONTENEGRO","Ordem dos cantos")
	var width := panel._names[1].pixel_size
	panel.update_feed(score,true,true)
	_check(panel._clock.text == "REPLAY" and old == score,"Reprise não altera o relógio")
	score.b = "Montenegro de Oliveira"
	score.clock = "1:06"
	panel.update_feed(score,true,false)
	_check(panel._names[1].pixel_size < width and panel._clock.text.ends_with("1:06"),"Nome longo e volta à luta")
	panel.update_feed(score,false,false)
	_check(panel._title.visible and not panel._names[0].visible,"Encerramento")
	panel.free()


func _pool(full: bool) -> void:
	var pool := Sample.new()
	pool.setup(full)
	root.add_child(pool)
	var mesh := pool.multimesh
	_check(mesh.instance_count == (45 if full else 15) + Pool.SOLES.size(),"Capacidade fixa por perfil")
	var points := PackedVector3Array()
	points.resize(J.COUNT)
	for angle in [-1.0,.0,.7]:
		var turn := Basis(Vector3.UP,angle)
		for height in [0.0,.48,1.55,4.0,9.0]:
			for k in J.COUNT:
				points[k] = Vector3(.32*k,height,sin(k*.88))
			pool.values.clear()
			pool.project_pose(points,.98,turn)
			_check(pool.values.size() == mesh.visible_instance_count,"Contagem de segmentos")
			_check(mesh.visible_instance_count <= mesh.instance_count,"Limite de cápsulas")
			if height == 0.0:
				_check(mesh.visible_instance_count == Pool.BONES.size() + Pool.SOLES.size(),"Sem duplicação na lona")
			if height > 8.0 and not full:
				_check(mesh.visible_instance_count == 0,"Membro distante sem marca de contato")
			for i in mesh.visible_instance_count:
				var v: Array = pool.values[i]
				_check(v[0].is_finite() and v[1].is_finite() and v[2] > 0.0,"Segmento válido")
				var density: Vector2 = v[3]
				_check(minf(density.x,density.y) > 0.0 and maxf(density.x,density.y) < .3,"Densidade da penumbra")
				if DisplayServer.get_name() == "headless":
					continue
				var t := mesh.get_instance_transform(i)
				var color := mesh.get_instance_custom_data(i)
				_check(t.is_finite() and t.basis.determinant()>0.0,"Projeção finita")
				_check(is_equal_approx(t.origin.y,.036) and is_zero_approx(t.basis.x.y) and is_zero_approx(t.basis.y.y),"Sombra paralela à lona")
				_check(color.r >= 0.0 and color.r < 1.0 and minf(color.g,color.b) > .0 and maxf(color.g,color.b) < .3,"Opacidade limitada")
	# Ao levantar a cabeça sem tirar a bacia do chão, a sombra
	# sob o quadril continua mais escura. A projeção invertida acompanha.
	points.fill(Vector3.ZERO)
	points[J.NECK] = Vector3(1.1,1.2,0.)
	pool.values.clear()
	pool.project_pose(points,1.0,Basis.IDENTITY)
	var seated: Vector2 = pool.values[0][3]
	_check(seated.x > seated.y, "Contato no quadril")
	points[J.HIP] = points[J.NECK]
	points[J.NECK] = Vector3.ZERO
	pool.values.clear()
	pool.project_pose(points,1.0,Basis.IDENTITY)
	var inverted: Vector2 = pool.values[0][3]
	_check(inverted.is_equal_approx(Vector2(seated.y,seated.x)), "Inversão de contato")
	pool.project_pose(PackedVector3Array(),1.0,Basis.IDENTITY)
	_check(mesh.visible_instance_count == 0,"Saída da pose")
	pool.free()


func _run() -> void:
	_board()
	_pool(false)
	_pool(true)
	print("Arena 3D · %d verificações · %d falhas" % [checks, failures])
	quit(int(failures > 0))
