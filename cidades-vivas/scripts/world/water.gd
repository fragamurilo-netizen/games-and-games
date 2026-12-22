class_name Water
extends RefCounted
## Porta única para toda água do mundo (cap. 12.5 e 22.4): o mar (`Ocean`) e as águas paradas ou
## de rio (`WaterBody`: piscina, lago, rio). Quem nada, boia ou molha (`Swimmer`, `Floater`) pergunta
## aqui e recebe um objeto com a mesma interface:
##   height_at(x, z)   altura da superfície          bed_at(x, z)        altura do fundo
##   water_depth_at    superfície menos fundo        current_at(x, z)    corrente média (m/s)
##   velocity_at       corrente + vai e vem da onda  rip_mask(Vector2)   0..1 corrente de retorno
##   splash(p, força)  respingo                      add_wake(p, força)  espuma/ondulação
## Águas menores vêm antes do mar (uma piscina na beira da praia é piscina).

static var bodies: Array = []           # [WaterBody]
static var _cfg: Dictionary = {}


static func at(x: float, z: float) -> Object:
	## A água que cobre (ou pode cobrir) o ponto, ou null.
	for b: WaterBody in bodies:
		if is_instance_valid(b) and b.contains(x, z):
			return b
	var oc := Ocean.current
	if oc and oc.covers(x, z):
		return oc
	return null


static func at_p(p: Vector3) -> Object:
	return at(p.x, p.z)


static func register(b: WaterBody) -> void:
	if not bodies.has(b):
		if b.mat:
			b.mat.set_shader_parameter("pool", b.kind == WaterBody.POOL)
		bodies.append(b)


static func unregister(b: WaterBody) -> void:
	bodies.erase(b)


static func set_rain(r: float) -> void:
	for b: WaterBody in bodies:
		if is_instance_valid(b) and b.mat:
			b.mat.set_shader_parameter("rain", r)


static func cfg() -> Dictionary:
	## data/water.json (o mesmo que o Ocean lê).
	if Ocean.current and not Ocean.current.cfg.is_empty():
		return Ocean.current.cfg
	if _cfg.is_empty():
		var f := FileAccess.open("res://data/water.json", FileAccess.READ)
		if f:
			var v: Variant = JSON.parse_string(f.get_as_text())
			if v is Dictionary:
				_cfg = v
	return _cfg


static func depth_at(x: float, z: float) -> float:
	## Coluna de água no ponto (<= 0 é seco ou fora de qualquer água).
	var w := at(x, z)
	return w.call("water_depth_at", x, z) if w else -1.0
