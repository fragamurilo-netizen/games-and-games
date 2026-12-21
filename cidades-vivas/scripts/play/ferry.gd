extends Control
## Usa a via real indicada pelo GPS nos dois lados do rio e na ilha.
## A passagem de tempo inclui a espera no cais. Enquanto as células chegam,
## o painel mostra em qual sentido o jogador está fazendo a travessia.

const UI := preload("res://scripts/ui/aurora.gd")
const ACCESS := 14.0
var game: Node
var stops: Array = []
var busy := false
var _ticket := {}
var _progress := 0.0
var _cooldown := 0.0


func setup(g: Node) -> void:
	game = g
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hide()
	var terminals: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/world/terminais.json"))
	var rates: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/traffic/balsas.json"))
	for row: Dictionary in terminals:
		var id := int(row.id)
		var name_text: String = g.costa.data.meta.balsas[id].nome
		for side in 2:
			var a: Array = row.acessos[side]
			var b: Array = row.acessos[1 - side]
			stops.append({"id": id, "name": name_text, "side": side, "rate": rates.linhas[id],
				"from": Vector3(a[0], a[1], a[2]), "to": Vector3(b[0], b[1], b[2]), "yaw": float(b[3])})


func quote() -> Dictionary:
	if busy:
		return {}
	var p: Player = game.player
	if p.mode not in [Player.FOOT, Player.DRIVE] or p.carrying or p.board:
		return {}
	var driving := p.mode == Player.DRIVE
	if driving and (not is_instance_valid(p.vehicle) or p.vehicle.is_boat()):
		return {}
	for s: Dictionary in stops:
		if Clock.minutes < _cooldown and not _ticket.is_empty() and s.id == _ticket.stop.id:
			continue
		var off: Vector3 = p.global_position - s.from
		if absf(off.x) > ACCESS or absf(off.z) > ACCESS or absf(off.y) > 3.0 or Vector2(off.x, off.z).length() > ACCESS:
			continue
		if game.city.index.building_at(p.global_position).inside:
			return {}
		var cfg: Dictionary = s.rate
		var fee := int(cfg.veiculo if driving and not p.vehicle.ride else cfg.pedestre)
		var phase := float(s.side) * float(cfg.intervalo) * 0.5
		var wait := fposmod(phase - Clock.minutes, float(cfg.intervalo))
		return {"stop": s, "fee": fee, "wait": wait, "total": wait + float(cfg.viagem),
			"driving": driving, "brake": driving and absf(p.vehicle.speed) > 0.5}
	return {}


func prompt() -> String:
	var t := quote()
	if t.is_empty():
		return ""
	if t.brake:
		return "Pare para embarcar · " + t.stop.name
	var fare := "gratuito" if t.fee == 0 else "R$ %d" % t.fee
	return "E  Embarcar · %s · %s · %d min" % [t.stop.name, fare, ceili(t.total)]


func board() -> void:
	var t := quote()
	if t.is_empty() or t.brake or get_tree().paused:
		return
	if Game.money < int(t.fee):
		game.hud.toast("Saldo insuficiente para a passagem.", "dinheiro")
		return
	_ticket = t
	busy = true
	_progress = 0.0
	var xz: Vector3 = t.stop.to
	var land: Vector3 = game.costa.data.safe_stand(xz.x, xz.z)
	if Vector2(land.x - xz.x, land.z - xz.z).length() > ACCESS:
		game.hud.toast("Desembarque indisponível na outra margem.", "info")
		busy = false
		return
	get_tree().paused = true
	show()
	queue_redraw()
	await get_tree().process_frame
	await game.costa.preload_around(land, 1, _step)
	var p: Player = game.player
	if t.driving:
		var v := p.vehicle
		v.speed = 0.0
		v.velocity = Vector3.ZERO
		v._spin = 0.0
		v._vy = 0.0
		v._coast = Vector3.ZERO
		v.global_transform = Transform3D(Basis(Vector3.UP, t.stop.yaw), land)
		v.reset_physics_interpolation()
	else:
		p.release_for_teleport()
	game.place_at(land, p.vehicle if t.driving else p)
	p.reset_physics_interpolation()
	Game.add_money(-int(t.fee))
	Clock.advance(t.total)
	_cooldown = Clock.minutes + 1.0
	_progress = 1.0
	queue_redraw()
	await get_tree().process_frame
	hide()
	get_tree().paused = false
	busy = false
	game.hud.toast("%s · Desembarque às %s" % [t.stop.name, Clock.hhmm()], "info")


func _step() -> void:
	_progress = minf(0.94, _progress + 1.0 / 9.0)
	queue_redraw()
	await get_tree().process_frame


func _input(_event: InputEvent) -> void:
	if busy:
		get_viewport().set_input_as_handled()


func _draw() -> void:
	if not busy:
		return
	var c := size * 0.5
	draw_rect(Rect2(Vector2.ZERO, size), UI.INK)
	var s: Dictionary = _ticket.stop
	var offset: Vector3 = s.to - s.from
	var caption := "RUMO AO NORTE" if offset.z < 0 else "RUMO AO SUL"
	var eta := int(Clock.minutes + (_ticket.total if _progress < 1.0 else 0.0))
	var label := "Desembarque às %02d:%02d    ·    R$ %d" % [int(eta / 60) % 24, eta % 60, _ticket.fee]
	for row: Array in [[caption, -124, UI.MED, 26, UI.TEAL], [s.name, -48, UI.HEAD, 72, UI.TXT], [label, 120, UI.BODY, 31, UI.DIM]]:
		draw_string(row[2], Vector2(0, c.y + row[1]), row[0], HORIZONTAL_ALIGNMENT_CENTER, size.x, row[3], row[4])
	var a := c + Vector2(-310, 34)
	var b := a + Vector2(620, 0)
	draw_dashed_line(a, b, UI.EDGE, 5, 13)
	draw_line(a, a.lerp(b, _progress), UI.TEAL, 5)
	for dot: Vector2 in [a, b]:
		draw_circle(dot, 11, UI.TXT)
	draw_circle(a.lerp(b, _progress), 13, UI.ACCENT)
