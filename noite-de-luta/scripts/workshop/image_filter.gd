class_name ImageFilter
extends RefCounted
## Filtro da imagem da luta 3D. A cor sai pronta numa tabela (a mesma que revela o sinal da câmera em
## `arena_grade.gd`), então um filtro não custa nada por quadro. Grão, faixas, linhas e lente são números do
## shader final (`broadcast_grade.gdshader`). O placar fica fora: ele é desenhado depois.
##
## Sem filtro escolhido, vale o da competição (LeagueSheet) e, se ela não tiver um, a imagem do jogo.

const KIND := "filtro"
const Grade := preload("res://scripts/ui/fight2d/arena_grade.gd")
const LUMA := Vector3(0.2126, 0.7152, 0.0722)
## Tabela menor enquanto a mão arrasta a régua; a inteira entra quando ela para.
const QUICK := 17

const ONE_COLOR := [["nao", "Todas as cores"], ["vermelho", "Só o vermelho"], ["azul", "Só o azul"], ["amarelo", "Só o amarelo"], ["verde", "Só o verde"]]
const FRAMES := [["nao", "Tela cheia"], ["2.00", "Faixa fina"], ["2.39", "Cinema"], ["1.33", "TV antiga"]]

static var _fields: Array = []


static func fields() -> Array:
	if _fields.is_empty():
		_fields = [
			DesignSpec.num("exp", "Exposição", -1.2, 1.2, 0.0, "Luz"),
			DesignSpec.num("con", "Contraste", -1.0, 1.0, 0.0, "Luz"),
			DesignSpec.num("som", "Sombras", -1.0, 1.0, 0.0, "Luz", "Para a direita abre o escuro; para a esquerda fecha."),
			DesignSpec.num("rea", "Realces", -1.0, 1.0, 0.0, "Luz", "As partes mais claras: refletor, lona, suor."),
			DesignSpec.num("preto", "Preto lavado", 0.0, 1.0, 0.0, "Luz", "O preto vira cinza, como em filme antigo."),
			DesignSpec.num("sat", "Saturação", -1.0, 1.0, 0.0, "Cor", "No fim da esquerda a imagem fica em preto e branco."),
			DesignSpec.num("temp", "Temperatura", -1.0, 1.0, 0.0, "Cor", "Frio à esquerda, quente à direita."),
			DesignSpec.num("mat", "Verde ou magenta", -1.0, 1.0, 0.0, "Cor"),
			DesignSpec.num("k_som", "Cor nas sombras", 0.0, 1.0, 0.0, "Cor"),
			DesignSpec.tint("c_som", "Qual cor nas sombras", "#1d4e6b", "Cor"),
			DesignSpec.num("k_luz", "Cor nas luzes", 0.0, 1.0, 0.0, "Cor"),
			DesignSpec.tint("c_luz", "Qual cor nas luzes", "#f0b46a", "Cor"),
			DesignSpec.pick("uma", "Destaque", ONE_COLOR, "nao", "Cor", "O resto da imagem fica em preto e branco."),
			DesignSpec.num("tons", "Tons chapados", 0.0, 1.0, 0.0, "Cor", "Junta os tons em degraus, como numa gravura."),
			DesignSpec.num("vin", "Cantos escuros", -1.0, 1.0, 0.0, "Lente"),
			DesignSpec.num("nit", "Nitidez", -1.0, 1.0, 0.0, "Lente"),
			DesignSpec.num("grao", "Grão", 0.0, 1.0, 0.0, "Lente"),
			DesignSpec.num("aber", "Cores separadas na borda", 0.0, 1.0, 0.0, "Lente"),
			DesignSpec.num("borda", "Borda desfocada", 0.0, 1.0, 0.0, "Lente"),
			DesignSpec.num("curva", "Vidro curvo", 0.0, 1.0, 0.0, "Lente", "Entorta a imagem como numa TV de tubo."),
			DesignSpec.pick("faixa", "Formato", FRAMES, "nao", "Tela"),
			DesignSpec.num("linhas", "Linhas de TV", 0.0, 1.0, 0.0, "Tela"),
			DesignSpec.num("fita", "Fita gasta", 0.0, 1.0, 0.0, "Tela", "A imagem treme e a cor escorre, como numa gravação em fita."),
		]
	return _fields


static func presets() -> Array:
	return [
		["limpa", "Transmissão limpa", {"con": 0.16, "sat": 0.10, "nit": 0.35, "vin": -0.7}],
		["noite_grande", "Noite grande", {"exp": -0.12, "con": 0.42, "sat": 0.12, "som": -0.28, "temp": -0.10, "k_luz": 0.22, "c_luz": "#ffd9a0", "vin": 0.35, "nit": 0.2}],
		["cinema", "Cinema", {"con": 0.30, "sat": -0.08, "k_som": 0.45, "c_som": "#16485c", "k_luz": 0.38, "c_luz": "#f2b071", "preto": 0.16, "vin": 0.40, "grao": 0.16, "borda": 0.18, "faixa": "2.39"}],
		["fita_93", "Fita de 1993", {"exp": 0.10, "con": -0.16, "sat": -0.18, "temp": 0.14, "preto": 0.42, "nit": -0.8, "grao": 0.42, "aber": 0.48, "linhas": 0.46, "fita": 0.55, "curva": 0.35, "faixa": "1.33"}],
		["hd_2005", "Primeiro HD", {"exp": 0.08, "con": 0.36, "sat": 0.34, "nit": 0.85, "rea": 0.22, "vin": -0.4}],
		["preto_branco", "Preto e branco", {"sat": -1.0, "con": 0.38, "som": -0.12, "grao": 0.22, "vin": 0.30}],
		["arquivo", "Arquivo", {"sat": -0.86, "k_som": 0.34, "c_som": "#4b3524", "k_luz": 0.50, "c_luz": "#e7cfa2", "preto": 0.30, "con": 0.10, "grao": 0.48, "vin": 0.55, "borda": 0.25}],
		["sangue", "Só o sangue", {"uma": "vermelho", "con": 0.44, "som": -0.24, "sat": 0.24, "vin": 0.45, "grao": 0.14}],
		["porao", "Porão", {"exp": -0.22, "con": 0.26, "sat": -0.20, "mat": -0.42, "temp": 0.20, "som": -0.16, "k_som": 0.34, "c_som": "#1f3a20", "vin": 0.75, "grao": 0.34}],
		["neon", "Neon", {"con": 0.28, "sat": 0.30, "k_som": 0.62, "c_som": "#2a1a7a", "k_luz": 0.30, "c_luz": "#ff7ad0", "aber": 0.24, "vin": 0.30}],
		["sol", "Sol de verão", {"exp": 0.30, "con": 0.10, "sat": 0.24, "temp": 0.38, "som": 0.28, "vin": -0.5}],
		["inverno", "Inverno", {"con": 0.20, "sat": -0.34, "temp": -0.48, "rea": 0.10, "k_som": 0.26, "c_som": "#24405e"}],
		["ouro", "Era de ouro", {"con": 0.18, "sat": 0.06, "temp": 0.22, "k_som": 0.30, "c_som": "#3a1f12", "k_luz": 0.44, "c_luz": "#ffcf70", "preto": 0.18, "grao": 0.20, "vin": 0.35}],
		["gravura", "Gravura", {"tons": 0.62, "con": 0.50, "sat": 0.20, "nit": 1.0, "vin": 0.20}],
	]


static func clean(raw: Variant) -> Dictionary:
	return DesignSpec.trim(fields(), raw)


static func names() -> Array:
	return Workshop.options(KIND)


static func current() -> String:
	return Workshop.current(KIND)


static func use(key: String) -> void:
	Workshop.use(KIND, key)


## O que vale nesta luta: o filtro do jogador ou, sem ele, o da competição. Vazio é a imagem do jogo.
static func look(league := {}) -> Dictionary:
	var own := Workshop.now(KIND)
	if own.is_empty() and league.get("filtro") is String:
		own = Workshop.find(KIND, league.filtro).get("dados", {})
	return DesignSpec.full(fields(), own) if not own.is_empty() else {}


# --- Cor ---------------------------------------------------------------------------------------

## A cor revelada pela câmera passa pelo filtro. `d` vem de `look()` ou de `DesignSpec.full`. Devolve os bytes
## RGB da tabela: `side` fatias de azul, vermelho na horizontal e verde na vertical. Pode rodar em outra thread.
static func bake(d: Dictionary, side: int) -> PackedByteArray:
	var curves := _curves(d)
	var red: PackedFloat32Array = curves[0]
	var green: PackedFloat32Array = curves[1]
	var blue: PackedFloat32Array = curves[2]
	var lift := _lift(d)
	var sat := float(d.sat)
	var k_low := float(d.k_som)
	var k_high := float(d.k_luz)
	var low := _hue(d.c_som)
	var high := _hue(d.c_luz)
	var one := String(d.uma)
	var steps := roundi(lerpf(26.0, 4.0, float(d.tons))) if float(d.tons) > 0.0 else 0
	var out := PackedByteArray()
	out.resize(side * side * side * 3)
	var last := float(side - 1)
	for b in side:
		for g in side:
			var at := (g * side * side + b * side) * 3
			for r in side:
				var c: Vector3 = Grade.develop(Vector3(r, g, b) / last)
				c = Vector3(_read(red, c.x), _read(green, c.y), _read(blue, c.z))
				var y := clampf(c.dot(LUMA), 0.0, 1.0)
				c += Vector3.ONE * _read(lift, y)
				y = clampf(c.dot(LUMA), 0.0, 1.0)
				var keep := 1.0 + sat
				if sat > 0.0:
					# A pele já é a cor mais forte da cena: o ganho dela é menor.
					keep = 1.0 + sat * (1.0 - 0.5 * smoothstep(0.02, 0.14, c.x - c.y) * smoothstep(-0.01, 0.08, c.y - c.z) * (1.0 - smoothstep(0.28, 0.6, c.x - c.z)))
				if one != "nao":
					keep *= _kept(c, one)
				c = Vector3.ONE * y + (c - Vector3.ONE * y) * keep
				if k_low > 0.0:
					c = c.lerp(low * y, k_low * (1.0 - y) * (1.0 - y))
				if k_high > 0.0:
					c = c.lerp(high * y, k_high * smoothstep(0.15, 0.9, y))
				if steps > 0 and y > 0.002:
					c *= (floorf(y * steps + 0.5) / steps) / y
				out[at] = clampi(roundi(c.x * 255.0), 0, 255)
				out[at + 1] = clampi(roundi(c.y * 255.0), 0, 255)
				out[at + 2] = clampi(roundi(c.z * 255.0), 0, 255)
				at += 3
	return out


static func texture(bytes: PackedByteArray, side: int) -> ImageTexture:
	return ImageTexture.create_from_image(Image.create_from_data(side * side, side, false, Image.FORMAT_RGB8, bytes))


static func _read(table: PackedFloat32Array, v: float) -> float:
	return table[clampi(roundi(v * 255.0), 0, 255)]


## Exposição, temperatura, contraste e preto lavado mexem em cada canal sozinho: viram três curvas.
static func _curves(d: Dictionary) -> Array:
	var gain := pow(2.0, float(d.exp) / 2.2)
	var t := float(d.temp)
	var m := float(d.mat)
	var tint := Vector3(1.0 + 0.17 * t + 0.05 * m, 1.0 + 0.01 * t - 0.11 * m, 1.0 - 0.21 * t + 0.06 * m)
	tint /= tint.dot(LUMA)
	var con := float(d.con)
	var fade := float(d.preto)
	var out := []
	for k: float in [tint.x, tint.y, tint.z]:
		var line := PackedFloat32Array()
		line.resize(256)
		for i in 256:
			var v := i / 255.0 * gain * k
			if v > 0.84:
				# O claro encosta no branco sem estourar.
				v = 0.84 + 0.16 * (1.0 - exp(-(v - 0.84) / 0.16))
			if con > 0.0:
				var s := v * v * (3.0 - 2.0 * v)
				v = lerpf(v, lerpf(s, s * s * (3.0 - 2.0 * s), 0.35), con)
			elif con < 0.0:
				v = lerpf(v, 0.42, -con * 0.5)
			line[i] = v * (1.0 - 0.14 * fade) + 0.085 * fade
		out.append(line)
	return out


static func _lift(d: Dictionary) -> PackedFloat32Array:
	var low := float(d.som)
	var high := float(d.rea)
	var line := PackedFloat32Array()
	line.resize(256)
	for i in 256:
		var y := i / 255.0
		var v := low * 0.55 * y * pow(1.0 - y, 2.6)
		if low > 0.0:
			v += low * 0.018 * pow(1.0 - y, 8.0)
		line[i] = v + high * 0.36 * y * y * (1.0 - y * (0.55 if high < 0.0 else 1.0))
	return line


## A cor com a claridade tirada: multiplicada pela claridade do ponto, pinta sem mudar a luz.
static func _hue(hex: String) -> Vector3:
	var c := Color(hex)
	var v := Vector3(c.r, c.g, c.b)
	return v / maxf(0.06, v.dot(LUMA))


static func _kept(c: Vector3, one: String) -> float:
	match one:
		"vermelho":
			# Sangue, luva e fita. A pele tem verde demais para passar.
			return smoothstep(0.15, 0.30, c.x - c.y) * smoothstep(0.15, 0.30, c.x - c.z) * (1.0 - smoothstep(0.07, 0.15, c.y - c.z))
		"azul":
			return smoothstep(0.05, 0.17, c.z - c.x)
		"amarelo":
			return smoothstep(0.20, 0.36, minf(c.x, c.y) - c.z) * (1.0 - smoothstep(0.16, 0.28, c.x - c.y))
	return smoothstep(0.05, 0.15, c.y - maxf(c.x, c.z))


# --- Lente e tela ------------------------------------------------------------------------------

## Os números do shader. Com `d` vazio, tudo volta ao da imagem do jogo.
static func dress(mat: ShaderMaterial, d: Dictionary, sharp: float) -> void:
	var on := not d.is_empty()
	mat.set_shader_parameter(&"own", 1.0 if on else 0.0)
	mat.set_shader_parameter(&"glass", Vector4(d.grao, d.aber, d.borda, d.curva) if on else Vector4.ZERO)
	mat.set_shader_parameter(&"tube", Vector4(d.linhas, d.fita, float(d.faixa) if on and d.faixa != "nao" else 0.0, 0.0) if on else Vector4.ZERO)
	mat.set_shader_parameter(&"vignette", 0.154 if not on else (0.154 * (1.0 + float(d.vin)) if float(d.vin) < 0.0 else lerpf(0.154, 0.86, float(d.vin))))
	mat.set_shader_parameter(&"sharp", sharp if not on else (lerpf(sharp, -0.45, -float(d.nit)) if float(d.nit) < 0.0 else lerpf(sharp, 1.05, float(d.nit))))
