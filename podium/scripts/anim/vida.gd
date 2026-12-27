class_name Vida
extends RefCounted
## O que o atleta faz quando a bola está longe: larga a guarda, fica em pé de verdade, pede o passe, orienta o colega,
## reclama, enxuga o suor, apoia as mãos no joelho quando cansa. Só muda a imagem: não mexe em posição, em sorteio da
## prova nem em decisão, e nem roda quando os corpos não são desenhados.

const GRITO := {
	"pede": ["aqui aqui", "toca", "sozinho", "bola bola", "tô livre"],
	"aponta": ["marca ali", "fecha o meio", "olha as costas", "sobe sobe", "pega o seu"],
	"reclama": ["pô juiz", "não foi nada", "e aí", "o que foi isso"],
}

var _rng := RandomNumberGenerator.new()
var _t := 0.0
var _st := ""
var dupla := Interacao.new()
var _time := {}                    # lado -> instante do último gesto do time, para não gesticularem juntos


func _init(sd := 1) -> void:
	_rng.seed = sd + 4021


## Um passo para um time em campo. bola no chão do mundo; dono: quem está com ela; vivo: a bola está em jogo;
## perto: distância em que o atleta volta à guarda; cansa: 0 a 1.
func step(times: Array, bola: Vector3, dono: Mover, st: String, vivo: bool, perto: float, cansa: float, dt: float) -> void:
	_t += dt
	var mudou := st != _st
	_st = st
	for lado in times.size():
		for m: Mover in times[lado]:
			_um(m, lado, bola, dono, vivo, perto, cansa, dt, mudou)
	dupla.step(times, vivo, _rng, dt)


func _um(m: Mover, lado: int, bola: Vector3, dono: Mover, vivo: bool, perto: float, cansa: float, dt: float, mudou: bool) -> void:
	var a := m.a
	# o goleiro se arma bem antes: o chute pode vir de longe
	if a == null or not a.is_visible_in_tree() or m.data.get("gk", false) and vivo and m.dist(bola) < perto * 3.4:
		m.solto = false
		return
	var d := m.dist(bola)
	var ataque: bool = dono != null and int(dono.data.get("s", -1)) == lado
	# quem ataca sem a bola relaxa mais perto dela do que quem marca
	var limite := perto * (0.72 if ataque else 1.0)
	var livre: bool = m != dono and not m.busy() and not m.air() and not a.fallen() and not a.held[0] and not a.held[1]
	var quer: bool = livre and (not vivo or d > limite * (0.88 if m.solto else 1.0))
	if not quer:
		if m.solto:
			m.solto = false
			a.emote("")
			m.data["vida"] = _rng.randf_range(1.0, 2.5)
		return
	m.solto = true
	var falta := float(m.data.get("vida", _rng.randf_range(0.6, 5.0))) - dt
	if mudou:
		falta = minf(falta, _rng.randf_range(0.25, 1.8))
	m.data["vida"] = falta
	if falta > 0.0 or a.face.talking() or m.par != null:
		return
	if _t - float(_time.get(lado, -9.0)) < 0.55:
		m.data["vida"] = 0.3
		return
	_time[lado] = _t
	var g := _escolhe(m, dono, ataque, vivo, d, perto, cansa)
	m.data["vida"] = float(g[1]) + _rng.randf_range(2.4, 7.5) * (0.62 if not vivo else 1.0)
	a.emote_seq([[g[0], g[1], g[2]], ["", 0.2]])
	# quem pede, orienta ou reclama também abre a boca
	if GRITO.has(g[0]) and _rng.randf() < 0.75:
		var l: Array = GRITO[g[0]]
		a.face.say(str(l[_rng.randi() % l.size()]))


## [gesto, segundos, intensidade]
func _escolhe(m: Mover, dono: Mover, ataque: bool, vivo: bool, d: float, perto: float, cansa: float) -> Array:
	var tr := str(m.a.info.get("traco", "calmo"))
	var anda := m.v.length() > 0.7
	var r := _rng.randf()
	if vivo:
		if ataque and d < perto * 2.4 and r < 0.52:
			return ["pede", _rng.randf_range(0.9, 1.6), 1.0]
		if r < 0.70 and tr in ["explosivo", "showman", "focado", "brincalhao"]:
			return ["aponta", _rng.randf_range(0.9, 1.5), 1.0]
	else:
		if r < 0.16 and tr in ["explosivo", "emotivo", "showman"]:
			return ["reclama", _rng.randf_range(1.0, 1.7), 0.9]
		if r < 0.36:
			return ["aponta", _rng.randf_range(0.9, 1.6), 0.9]
		if r < 0.48:
			return ["aplauso", _rng.randf_range(0.9, 1.5), 0.8]
	if not anda and cansa > 0.45 and _rng.randf() < cansa * 0.7:
		return ["joelhos", _rng.randf_range(2.0, 3.6), 0.85]
	var q := _rng.randf()
	if q < 0.34:
		return ["enxuga", _rng.randf_range(1.0, 1.5), 1.0]
	if q < 0.74 and not anda:
		return ["quadril", _rng.randf_range(2.2, 4.4), 0.9]
	return ["soltar", _rng.randf_range(0.8, 1.4), 0.55]
