extends Node
## bash tools/run.sh venue_detail_test
## Distância do carrinho às linhas, batentes, lastro da cesta e mesa.
## As placas identificam corredores reais. A escada do túnel fica livre.
const Perimeter := preload("res://scripts/venue/perimeter.gd")
var checks := 0
var bad := 0


func check(ok: bool, item: String) -> void:
	checks += 1
	if not ok:
		bad += 1
		if bad < 12:
			print("FALHOU ", item)


func _ready() -> void:
	Sport.draw_anim = true
	var stand := Node3D.new()
	add_child(stand)
	var b := Build.new()
	var a := Vector3(-19.6, 0, 15)
	var c := Vector3(19.6, 0, 15)
	var section := {"base": 1.3, "tunel": [23.0 / 70.0, 2.3]}
	Stage.quality = 0
	Arch.aisles(stand, b, a, c, Vector3.BACK, 16, section)
	check(stand.get_child_count() == 0 and b._n == 0, "qualidade baixa")
	Stage.quality = 1
	Arch.aisles(stand, b, a, c, Vector3.BACK, 16, section)
	check(stand.get_child_count() == 0 and b._n > 0, "só a sinalização")
	Stage.quality = 2
	b = Build.new()
	# O renderizador sem tela devolve identidade na leitura do MultiMesh.
	# Validamos as mesmas matrizes entregues à renderização, antes do envio.
	var spots := Arch.aisles(stand, b, a, c, Vector3.BACK, 16, section)
	check(stand.get_child_count() == 1, "balizadores agrupados")
	var batch := stand.get_child(0) as MultiMeshInstance3D
	var mm := batch.multimesh
	check(mm.instance_count == 48 and spots.size() == mm.instance_count, "suficiência de balizadores")
	for i in mm.instance_count:
		var xf := spots[i]
		var step := (xf.origin.z - 15.0) / 0.82 - 0.5
		check(xf.basis.z.is_equal_approx(Vector3.FORWARD), "balizador voltado à arena")
		check(absf(step - roundf(step)) < 0.001, "espelho da escada")
		check(absf(xf.origin.y - 0.95 - 0.42 * (step + 0.25)) < 0.001, "altura do balizador")
		check(absf(xf.origin.x + 6.72) > 2.30, "vão do túnel")
	stand.free()
	var court := Node3D.new()
	add_child(court)
	Perimeter.court(court, 11.5, 18.0)
	var track := court.get_child(0) as Perimeter
	_motion(track)
	court.free()
	var field := Perimeter.new()
	add_child(field)
	field._track(Vector3(40.4,0,0), 43.75, 2)
	_motion(field)
	field.free()
	if "--completo" in OS.get_cmdline_user_args():
		_integration()
	print("Arquibancadas e trilhos · %d verificações · %d falhas" % [checks, bad])
	get_tree().quit(int(bad != 0))


func _motion(site: Perimeter) -> void:
	for fps in [30.0, 60.0, 120.0]:
		var prev := site.rail.position
		var wheel := site.rail.basis.x
		for i in roundi(fps * 12.0):
			var target := Vector3(6.9, 4.0, 50.0) if i < fps * 6.0 else Vector3(-6.9, 0.2, -50.0)
			site._follow(target, Vector3.ZERO, 1.0 / fps)
			var p := site.rail.position
			check(p.is_finite() and site.head.basis.is_finite(), "posição finita")
			check(p.distance_to(prev) <= 5.601 / fps, "velocidade")
			check(absf(p[site.axis] - site.centre[site.axis]) < site.reach - 0.33, "batentes")
			check(site.rail.basis.x.is_equal_approx(wheel), "rodas alinhadas")
			if site.axis == 0:
				check(p.x > 1.35 and p.x < 5.25 and p.z > 16, "fora do lastro e da mesa")
			else:
				check(p.x > 39.5, "fora das quatro linhas")
			prev = p
	var aim := Vector3(0, 4.0, 0)
	for i in 180:
		site._follow(aim, Vector3.ZERO, 1.0 / 60.0)
	var look := (aim - site.head.global_position).normalized()
	check(look.dot(-site.head.global_basis.z) > 0.999, "lente acompanha a altura da bola")


## --completo monta a geometria das duas arquibancadas em escala de jogo.
func _integration() -> void:
	for outdoor in [false, true]:
		var room := Node3D.new()
		add_child(room)
		if outdoor:
			Stage.stand(room, Vector3(43,0,62.5), Vector3(43,0,-62.5), 20, {"seed": 4})
		else:
			Stage.arena(room, 11.5, 18.0, 16, {"porte": 2, "planta": "oval", "teto": "arco"})
		var fixtures := 0
		var batches := 0
		for item in room.find_children("*", "MultiMeshInstance3D", true, false):
			var batch := item as MultiMeshInstance3D
			if batch.multimesh != null and batch.multimesh.mesh == Arch._step_mesh:
				fixtures += batch.multimesh.instance_count
				batches += 1
		check(fixtures > 0 and batches > 0 and batches <= 4, "grupos de luz na arena")
		print("%s · %d conjuntos de balizadores em %d %s" % ["Estádio" if outdoor else "Ginásio", fixtures, batches, "lote" if batches == 1 else "lotes"])
		room.free()
