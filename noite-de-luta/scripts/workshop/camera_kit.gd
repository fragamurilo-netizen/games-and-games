class_name CameraKit
extends RefCounted
## Câmeras da luta 3D. Duas partes: quais planos a direção usa e por quanto tempo (a cópia das tabelas LIVE e
## ROTATION que a vista lê) e a lente, aplicada depois que a direção escolheu o quadro. Por isso uma câmera
## feita aqui continua valendo quando a direção ganha um plano novo.
##
## Distância, altura, lado e lente têm três ajustes: quem joga, quem assiste e a luta no chão.

const KIND := "camera"
const SHOTS := [["aberto", "Principal"], ["lateral", "De lado"], ["fechado", "Fechada"], ["ombro", "No ombro"], ["baixa", "Da lona"], ["grua", "Do alto"], ["rosto", "Nos rostos"]]
const MAT_SHOTS := [["cima", "De cima"], ["lateral", "De lado"], ["fechado", "Plano fechado"], ["aberto", "Plano aberto"]]

static var _fields: Array = []


static func fields() -> Array:
	if _fields.is_empty():
		_fields = []
		for part: Array in [["j", "Jogando"], ["t", "Assistindo"], ["c", "No chão"]]:
			_fields.append_array([
				DesignSpec.num(part[0] + "_dist", "Distância", 0.72, 1.9, 1.0, part[1]),
				DesignSpec.num(part[0] + "_alt", "Altura", -10.0, 40.0, 0.0, part[1]),
				DesignSpec.num(part[0] + "_giro", "Lado", -42.0, 42.0, 0.0, part[1], "Gira em volta da dupla: o zero é de lado, como na TV."),
				DesignSpec.num(part[0] + "_lente", "Lente", -1.0, 1.0, 0.0, part[1], "À esquerda a grande angular, com a arena toda atrás; à direita a teleobjetiva, que achata o fundo."),
			])
		_fields.append_array([
			DesignSpec.some("planos", "Planos", SHOTS, ["aberto", "lateral", "fechado", "ombro", "baixa", "grua", "rosto"], 1, "Assistindo", "Quais câmeras entram no ar."),
			DesignSpec.num("ritmo", "Ritmo dos cortes", 0.3, 2.6, 1.0, "Assistindo"),
			DesignSpec.some("chao", "Planos no chão", MAT_SHOTS, ["cima", "lateral", "fechado", "aberto"], 1, "No chão"),
			DesignSpec.num("mao", "Câmera na mão", 0.0, 4.0, 1.0, "Movimento"),
			DesignSpec.num("tremor", "Tremor no golpe", 0.0, 2.5, 1.0, "Movimento"),
			DesignSpec.num("empurra", "Aproximar no golpe", 0.0, 1.0, 0.0, "Movimento", "A lente fecha um instante quando o golpe entra."),
			DesignSpec.num("inclina", "Horizonte", -14.0, 14.0, 0.0, "Movimento"),
			DesignSpec.num("atraso", "Atraso do operador", 0.0, 1.0, 0.0, "Movimento", "A câmera demora a alcançar a dupla."),
		])
	return _fields


static func presets() -> Array:
	return [
		["classica", "Transmissão clássica", {"planos": ["aberto", "grua"], "ritmo": 0.55, "t_dist": 1.06, "t_alt": 2.0, "mao": 0.0, "chao": ["lateral", "cima"]}],
		["beira", "Beira da grade", {"j_dist": 0.86, "j_alt": -4.5, "j_lente": -0.34, "t_dist": 0.9, "t_alt": -3.0, "t_lente": -0.3, "planos": ["baixa", "ombro", "lateral"], "ritmo": 1.15, "mao": 2.0, "tremor": 1.5, "c_alt": -6.0, "chao": ["lateral", "fechado"]}],
		["na_mao", "Câmera na mão", {"j_dist": 0.9, "t_dist": 0.84, "planos": ["ombro", "fechado", "lateral", "rosto"], "ritmo": 1.5, "mao": 3.4, "tremor": 1.9, "empurra": 0.55, "atraso": 0.5, "inclina": 1.5}],
		["arquibancada", "Da arquibancada", {"j_dist": 1.55, "j_alt": 13.0, "t_dist": 1.6, "t_alt": 15.0, "t_lente": 0.5, "planos": ["aberto"], "ritmo": 0.3, "mao": 0.5, "c_dist": 1.5, "chao": ["aberto"]}],
		["tatica", "Tática", {"j_dist": 1.28, "j_alt": 24.0, "j_lente": 0.2, "t_dist": 1.25, "t_alt": 22.0, "planos": ["aberto", "grua"], "ritmo": 0.5, "mao": 0.0, "tremor": 0.3}],
		["arcade", "Jogo de luta", {"j_dist": 0.84, "j_alt": -5.0, "j_lente": 0.55, "t_dist": 0.9, "t_alt": -4.0, "planos": ["aberto"], "ritmo": 0.3, "mao": 0.0, "tremor": 1.6, "empurra": 0.35}],
		["diagonal", "Diagonal", {"j_giro": 30.0, "j_dist": 0.94, "j_alt": 2.0, "j_lente": -0.24, "t_giro": 20.0}],
		["cinema", "Cinema", {"j_dist": 1.06, "j_lente": 0.6, "j_alt": -3.0, "t_lente": 0.7, "t_alt": -2.0, "planos": ["aberto", "fechado", "ombro", "rosto"], "ritmo": 0.6, "mao": 0.7, "atraso": 0.35, "c_lente": 0.5}],
		["angular", "Grande angular", {"j_lente": -0.9, "j_dist": 0.9, "j_alt": -3.0, "t_lente": -0.9, "t_dist": 0.88, "c_lente": -0.7, "mao": 1.5, "tremor": 1.6}],
		["torta", "Câmera torta", {"inclina": -9.0, "t_dist": 0.9, "planos": ["baixa", "ombro", "fechado"], "ritmo": 1.3, "mao": 2.2, "empurra": 0.4}],
	]


static func clean(raw: Variant) -> Dictionary:
	return DesignSpec.trim(fields(), raw)


static func names() -> Array:
	return Workshop.options(KIND)


static func current() -> String:
	return Workshop.current(KIND)


static func use(key: String) -> void:
	Workshop.use(KIND, key)


## A câmera do jogador ou, sem ela, a da competição. Vazio é a direção do jogo.
static func look(league := {}) -> Dictionary:
	var own := Workshop.now(KIND)
	if own.is_empty() and league.get("camera") is String:
		own = Workshop.find(KIND, league.camera).get("dados", {})
	return DesignSpec.full(fields(), own) if not own.is_empty() else {}


# --- Direção -----------------------------------------------------------------------------------

const GROUND := ["fechado", "aberto", "lateral", "aberto", "cima"]


## A ordem dos cortes só com os planos escolhidos. Um plano que a ordem do jogo não usa também entra.
static func tour(d: Dictionary, base: Array) -> Array:
	if d.is_empty():
		return base
	var on: Array = d.planos
	var out: Array = base.filter(func(key: String) -> bool: return key in on)
	for op: Array in SHOTS:
		if op[0] in on and op[0] != "rosto" and op[0] not in out:
			out.append(op[0])
	return out if not out.is_empty() else ["aberto"]


static func ground(d: Dictionary) -> Array:
	return GROUND if d.is_empty() else GROUND.filter(func(key: String) -> bool: return key in (d.chao as Array))


# --- Lente -------------------------------------------------------------------------------------

## Distância, altura, lado e lente de uma parte ("j", "t" ou "c").
static func lens(d: Dictionary, part: String) -> Vector4:
	return Vector4(d[part + "_dist"], d[part + "_alt"], d[part + "_giro"], d[part + "_lente"])


## O ponto de onde se filma e a abertura, a partir do que a direção pediu: [posição, lente]. A lente muda a
## perspectiva sem mudar o tamanho da dupla no quadro: quem aproxima é a distância.
static func place(l: Vector4, eye: Vector3, aim: Vector3, fov: float) -> Array:
	var arm := eye - aim
	var reach := maxf(0.5, arm.length())
	var yaw := atan2(arm.x, arm.z) + deg_to_rad(l.z)
	var pitch := clampf(asin(clampf(arm.y / reach, -1.0, 1.0)) + deg_to_rad(l.y), deg_to_rad(-9.0), deg_to_rad(84.0))
	var wide := clampf(fov * (lerpf(1.0, 2.05, -l.w) if l.w < 0.0 else lerpf(1.0, 0.5, l.w)), 8.0, 84.0)
	reach = maxf(CameraHand.REACH_MIN, reach * l.x * tan(deg_to_rad(fov * 0.5)) / tan(deg_to_rad(wide * 0.5)))
	var at := aim + Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch)) * reach
	# Abaixo disto a lente entra na lona.
	at.y = maxf(at.y, 0.55)
	return [at, wide]
