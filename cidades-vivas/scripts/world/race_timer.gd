class_name RaceTimer
extends Node
## Cronômetro do autódromo (lugar grande "autodromo" do marcos.json): com o jogador num veículo,
## cada passagem pela linha de chegada no sentido da corrida fecha uma volta, desde que ele tenha
## passado pelos três setores na ordem (não vale cortar pelo meio). Mostra o tempo da volta, a
## melhor volta e a diferença no aviso da HUD; entrar na pista avisa como funciona.

const SECTORS := 3

var game: Node
var site: Dictionary = {}
var best := INF
var _lap_t := -1.0          # tempo da volta em andamento (-1 = ainda não cruzou a linha)
var _next_sector := 0
var _prev_local := Vector2.INF
var _sector_idx: Array = []  # índice do ponto do traçado onde começa cada setor
var _inside := false
var _check := 0.0


func setup(g: Node) -> void:
	game = g
	name = "Cronometro"
	var w: Wilds = g.costa.data.wilds if g.get("costa") and g.costa and g.costa.data else null
	if w == null:
		return
	for s: Dictionary in w.marcos:
		if String(s.get("modelo", "")) == "autodromo":
			site = s
	var cir := BigPlaces.circuit()
	if site.is_empty() or cir.is_empty():
		return
	var N: int = (cir["pts"] as PackedVector2Array).size()
	for k in SECTORS:
		_sector_idx.append(int(N * (k + 0.5) / SECTORS))


func _process(delta: float) -> void:
	if site.is_empty() or game == null or game.player == null:
		return
	var pl: Node3D = game.player
	var p := pl.global_position
	var lp := BigPlaces.to_local(site, p.x, p.z)
	_check -= delta
	if _check <= 0.0:
		_check = 1.0
		var now_in := absf(lp.x) < float(site["meia_largura"]) and absf(lp.y) < float(site["meio"])
		if now_in and not _inside and game.get("hud"):
			game.hud.toast("%s · cruze a linha de chegada dirigindo para marcar a volta" % String(site["nome"]))
		_inside = now_in
	if not _inside:
		_prev_local = Vector2.INF
		return
	var driving: bool = pl.get("mode") != null and int(pl.get("mode")) == Player.DRIVE
	if not driving:
		_prev_local = Vector2.INF
		_lap_t = -1.0
		return
	if _lap_t >= 0.0:
		_lap_t += delta
	var cir := BigPlaces.circuit()
	var pts: PackedVector2Array = cir["pts"]
	var hw := float((cir["cfg"] as Dictionary).get("largura", 14.0)) * 0.5
	# setores: passar perto do ponto de cada um, na ordem
	if _lap_t >= 0.0 and _next_sector < SECTORS:
		var q: Vector2 = pts[_sector_idx[_next_sector]]
		if q.distance_to(lp) < hw + 18.0:
			_next_sector += 1
	# linha de chegada: x da reta, z = largada_z, atravessando para +z
	var lz := float((cir["cfg"] as Dictionary).get("largada_z", 0.0))
	if _prev_local != Vector2.INF and absf(lp.x - (-300.0)) < hw + 3.0 and _prev_local.y < lz and lp.y >= lz:
		_cross()
	_prev_local = lp


func _cross() -> void:
	var hud: Node = game.hud if game.get("hud") else null
	if _lap_t < 0.0:
		_lap_t = 0.0
		_next_sector = 0
		if hud:
			hud.toast("Volta lançada: valendo!")
		return
	if _next_sector < SECTORS:
		if hud:
			hud.toast("Volta inválida: cortou caminho")
	else:
		var t := _lap_t
		var msg := "Volta %s" % _fmt(t)
		if t < best:
			if best < INF:
				msg += "  ·  melhor volta! (−%.3f)" % (best - t)
			else:
				msg += "  ·  melhor volta"
			best = t
		else:
			msg += "  ·  melhor %s (+%.3f)" % [_fmt(best), t - best]
		if hud:
			hud.toast(msg)
	_lap_t = 0.0
	_next_sector = 0


static func _fmt(t: float) -> String:
	var m := int(t / 60.0)
	return "%d:%06.3f" % [m, t - m * 60.0]
