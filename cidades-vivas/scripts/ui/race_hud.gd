extends CanvasLayer
## Painel da corrida: luzes de largada, posição, volta, tempos e a torre de classificação.

const UI := preload("res://scripts/ui/aurora.gd")

var day: RaceDay
var _face := Control.new()
var _beep := AudioStreamPlayer.new()
var _t := 0.0


func setup(d: RaceDay) -> void:
	day = d
	layer = 12
	_face.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_face.draw.connect(_draw_face)
	add_child(_face)
	add_child(_beep)
	hide()


func _process(delta: float) -> void:
	visible = day.state != RaceDay.IDLE and not day.window.visible and _watching()
	if not visible:
		return
	_t -= delta
	if _t <= 0.0:
		_t = 0.05
		_face.queue_redraw()


## Assistindo da arquibancada, o painel só aparece perto da pista.
func _watching() -> bool:
	return day.mine != null or day.game.player.global_position.distance_to(day.track.at(0.0)) < 260.0


## Bipe das luzes: curto a cada vermelha, longo e agudo quando apagam.
func beep(go: bool) -> void:
	if DisplayServer.get_name() == "headless" or not visible:
		return
	var rate := 22050
	var secs := 0.55 if go else 0.16
	var raw := PackedByteArray()
	raw.resize(int(rate * secs) * 2)
	for i in raw.size() / 2:
		var t := i / float(rate)
		var env := minf(t * 90.0, 1.0) * minf((secs - t) * 40.0, 1.0)
		raw.encode_s16(i * 2, int(sin(TAU * (1180.0 if go else 590.0) * t) * env * 9000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.data = raw
	_beep.stream = w
	_beep.volume_db = -6.0
	_beep.play()


func _panel(r: Rect2, tint := UI.PANEL) -> void:
	var s := UI.panel(10, Color(tint, 0.86), UI.EDGE)
	_face.draw_style_box(s, r)


func _say(at: Vector2, text: String, font: Font, size: int, col := UI.TXT, align := HORIZONTAL_ALIGNMENT_LEFT, w := -1.0) -> void:
	_face.draw_string(font, at, text, align, w, size, col)


func _draw_face() -> void:
	var size := _face.size
	var rank := day.ranking()
	if day.lamps > 0 or day.state == RaceDay.LIGHTS:
		_lights(size)
	elif day._go_text > 0.0:
		_say(Vector2(0, size.y * 0.27), "LARGADA", UI.HEAD, 92, Color(UI.TEAL, minf(day._go_text, 1.0)), HORIZONTAL_ALIGNMENT_CENTER, size.x)
	elif day.state == RaceDay.GRID and day.mine:
		_say(Vector2(0, size.y * 0.27), "Espere as cinco luzes apagarem", UI.HEAD, 46, UI.TXT, HORIZONTAL_ALIGNMENT_CENTER, size.x)
	if rank.size() > 1:
		_tower(size, rank)
	if day.mine:
		_mine(size, rank)


func _lights(size: Vector2) -> void:
	var n := int(day.conf["prova"]["luzes"])
	var r := 26.0
	var step := 74.0
	var w := n * step + 26.0
	var box := Rect2(size.x * 0.5 - w * 0.5, size.y * 0.16, w, 92.0)
	_panel(box, UI.INK)
	for i in n:
		var c := Vector2(box.position.x + 13.0 + step * (i + 0.5), box.get_center().y)
		var on := i < day.lamps
		if on:
			_face.draw_circle(c, r + 9.0, Color(1.0, 0.12, 0.06, 0.22))
		_face.draw_circle(c, r, Color(0.98, 0.13, 0.08) if on else Color(0.13, 0.05, 0.05))


func _tower(size: Vector2, rank: Array[RaceDay.Racer]) -> void:
	var row := 31.0
	var w := 292.0
	var at := Vector2(size.x - w - 28.0, 176.0)
	_panel(Rect2(at, Vector2(w, row * rank.size() + 48.0)))
	var lead := rank[0]
	var lap := "Treino" if day.laps == 0 else "Volta %d de %d" % [clampi(lead.laps + 1, 1, day.laps), day.laps]
	_say(at + Vector2(14, 29), lap, UI.HEAD, 25, UI.GOLD)
	for i in rank.size():
		var r := rank[i]
		var y := at.y + 48.0 + row * i
		if r.me:
			_face.draw_rect(Rect2(at.x + 4, y - 2, w - 8, row - 2), Color(UI.ACCENT, 0.30))
		var team: Dictionary = day.conf["equipes"][r.team]
		_say(Vector2(at.x + 8, y + 21), str(i + 1), UI.HEAD, 23, UI.TXT, HORIZONTAL_ALIGNMENT_RIGHT, 24)
		_face.draw_rect(Rect2(at.x + 40, y + 2, 8, row - 8), Color(UI.TXT, 0.55))
		_face.draw_rect(Rect2(at.x + 41, y + 3, 6, row - 10), Color(String(team["cor"])))
		_say(Vector2(at.x + 56, y + 21), r.name, UI.MED, 21, UI.TXT if not r.out else UI.DIM, HORIZONTAL_ALIGNMENT_LEFT, 150)
		var note := ""
		if r.out:
			note = "abandonou"
		elif r.finish > 0.0:
			note = RaceDay.stamp(r.finish) if i == 0 else "+%.1f" % maxf(r.finish - lead.finish, 0.0)
		elif i > 0 and day.state >= RaceDay.RACING:
			var behind := lead.dist - r.dist
			note = "+%d v" % int(behind / day.track.total) if behind > day.track.total else "+%.1f" % (behind / maxf(absf(r.v.speed), 25.0) if is_instance_valid(r.v) else 0.0)
		_say(Vector2(at.x + w - 104, y + 21), note, UI.MED, 19, UI.DIM, HORIZONTAL_ALIGNMENT_RIGHT, 92)


func _mine(size: Vector2, rank: Array[RaceDay.Racer]) -> void:
	var r := day.mine
	var w := 548.0 if rank.size() > 1 else 406.0
	var at := Vector2(size.x * 0.5 - w * 0.5, 78.0)
	_panel(Rect2(at, Vector2(w, 74)))
	var x := at.x + 18.0
	if rank.size() > 1:
		_say(Vector2(x, at.y + 56), "%dº" % (rank.find(r) + 1), UI.HEAD, 58, UI.TXT)
		_say(Vector2(x + 74, at.y + 56), "de %d" % rank.size(), UI.MED, 24, UI.DIM)
		x += 150.0
	for q: Array in [["ESTA VOLTA", RaceDay.stamp(r.lap_t) if day.state >= RaceDay.RACING else "0:00.000", UI.TXT], ["ÚLTIMA", RaceDay.stamp(r.last) if r.last > 0.0 else "-", UI.TXT], ["MELHOR", RaceDay.stamp(r.best) if r.best > 0.0 else "-", UI.TEAL]]:
		_say(Vector2(x, at.y + 26), q[0], UI.MED, 17, UI.DIM)
		_say(Vector2(x, at.y + 56), q[1], UI.HEAD, 28, q[2])
		x += 128.0
	var warn := ""
	if day.game.player.vehicle != r.v:
		warn = "Volte para o carro ou a prova termina"
	elif absf(r.lat) > day.track.half + 1.5 and day.state >= RaceDay.RACING:
		warn = "Fora da pista"
	elif r.v.velocity.dot(day.track.heading(r.s)) < -4.0:
		warn = "Contramão"
	elif r.penalty > 0.0 and day.clock < 6.0:
		warn = "Punição de 5 segundos"
	if warn != "":
		_say(Vector2(0, at.y + 118), warn, UI.HEAD, 32, UI.ACCENT, HORIZONTAL_ALIGNMENT_CENTER, size.x)
