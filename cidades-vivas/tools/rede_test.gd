extends Node
## Audita todas as vias carregadas pelo jogo. Complementa estradas_test, que monta as malhas
## em uma amostra de células, e bridge_test, que dirige nos cruzamentos elevados.
## godot --headless --path . -- --tool=rede_test

const TOL := 0.01  # tolerância em metros para coordenadas de 32 bits e JSON em milímetros
var data := WorldData.new()
var failures := 0
var seams := 0
var claimed := {}
var head_sizes := {}


func _fail(msg: String) -> void:
	if failures < 12:
		print("FALHA: ", msg)
	failures += 1


func _ready() -> void:
	if not data.load_all():
		push_error("rede_test: falha ao carregar mapa")
		get_tree().quit(1)
		return
	var n := data._vias_offs.size()
	if data._seams.size() != 5 * n:
		_fail("tabela de emendas ausente ou incompleta")
	var previous := {}
	var visible := 0
	for id in n:
		if data._no_road.has(id):
			previous = {}
			continue
		visible += 1
		var road := data.road(id)
		var pts: PackedVector3Array = road.pts
		if pts.size() < 2 or pts.size() != road.flags.size():
			_fail("via %d sem geometria" % id)
			continue
		if road.start_dir != Vector3.ZERO:
			_check_seam(previous, road)
		elif not previous.is_empty() and previous.end_dir != Vector3.ZERO:
			_fail("continuação ausente antes da via %d" % id)
		var arc := float(road.arc)
		var cell := Vector2i(1 << 30, 0)
		for i in pts.size():
			var point := pts[i]
			if not point.is_finite():
				_fail("via %d com coordenada inválida" % id)
				break
			if i > 0:
				var delta := point - pts[i - 1]
				arc += Vector2(delta.x, delta.z).length()
			var next := CostaVerde.cell_of(point)
			if next != cell:
				cell = next
				if not data._cell_ids(data._vias_idx, cell.x, cell.y).has(id) and not data._link_cells.get(cell, []).has(id):
					_fail("via %d ausente na célula %s" % [id, cell])
		road["end_arc"] = arc
		previous = road
	var doc: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(WorldData.DIR + "ligacoes.json"))
	for link: Array in doc.ligacoes:
		var id := int(link[0])
		if int(link[1]) == 0:
			head_sizes[id] = link[4].size() / 3
		var p := _endpoint(id, int(link[1]))
		if int(link[2]) >= 0:
			var q := _endpoint(int(link[2]), int(link[3]))
			if p.distance_to(q) > TOL:
				_fail("ligação entre %d e %d com desvio de %.3f m" % [id, int(link[2]), p.distance_to(q)])
	for entry: Array in doc.entroncamentos:
		_check_junction(entry)
	print("rede_test: %d trechos, %d ativos, %d emendas, %d ligações (%d em T), %d falhas" % [
		n, visible, seams, doc.ligacoes.size(), doc.entroncamentos.size(), failures])
	data.wilds.data = null
	get_tree().quit(1 if failures else 0)


func _check_seam(prev: Dictionary, road: Dictionary) -> void:
	seams += 1
	if prev.is_empty() or prev.end_dir != road.start_dir or absf(road.start_dir.length() - 1.0) > 0.001:
		_fail("tangente inconsistente na via %d" % road.id)
		return
	var a: Vector3 = prev.pts[-1]
	var b: Vector3 = road.pts[0]
	if a.distance_to(b) > TOL:
		_fail("emenda da via %d deslocada %.3f m" % [road.id, a.distance_to(b)])
	if absf(prev.end_arc - road.arc) > TOL:
		_fail("pintura descontínua na via %d" % road.id)


func _endpoint(id: int, side: int) -> Vector3:
	var key := Vector2i(id, side)
	if claimed.has(key) or data._no_road.has(id):
		_fail("ligação duplicada ou desativada %s" % key)
	claimed[key] = true
	var rd := data.road(id)
	var i := 0 if side == 0 else -1
	if not (rd.flags[i] & WorldData.V_LINK):
		_fail("ligação não aplicada em %s" % key)
	return rd.pts[i]


func _check_junction(entry: Array) -> void:
	var id := int(entry[0])
	var target := int(entry[2])
	if data._no_road.has(target) or not claimed.has(Vector2i(id, int(entry[1]))):
		_fail("conexão ausente de %d para %d" % [id, target])
		return
	var p: Vector3 = data.road(id).pts[0 if int(entry[1]) == 0 else -1]
	var pts: PackedVector3Array = data.road(target).pts
	var j := int(entry[3]) + int(head_sizes.get(target, 0))
	if j < 0 or j + 1 >= pts.size():
		_fail("segmento de destino inexistente em %d" % target)
		return
	var q := Geometry3D.get_closest_point_to_segment(p, pts[j], pts[j + 1])
	if p.distance_to(q) > TOL:
		_fail("T de %d para %d com desvio de %.3f m" % [id, target, p.distance_to(q)])
