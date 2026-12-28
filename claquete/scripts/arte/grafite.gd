class_name Grafite
extends RefCounted
## Retrato a lápis: o mesmo motor em grafite sobre papel. É o jeito de desenhar quem não tem aparência registrada na base:
## idade, altura, peso, sexo e penteado da época são os da ficha; o rosto é um estudo, e a tela diz isso.

const PAPEL := Color("ece2cf")
const TINTA := Color("241f1d")
static var _risco: Image
static var _tranca := Mutex.new()


## Riscos inclinados na cor do papel: por cima do desenho deixam ver o fundo, por cima do papel somem.
static func riscos() -> Image:
	_tranca.lock()
	if _risco == null:
		var n := FastNoiseLite.new()
		n.seed = 8
		n.noise_type = FastNoiseLite.TYPE_VALUE_CUBIC
		n.frequency = 1.0
		var w := 260
		var h := 330
		var b := PackedByteArray(); b.resize(w * h * 4)
		for y in h:
			for x in w:
				var u := (x + y * 0.62)                              # ao longo do traço
				var v := (x * 0.62 - y)                              # de um traço para o outro
				var a := n.get_noise_2d(v * 0.52, u * 0.03) * 0.75 + n.get_noise_2d(v * 1.3 + 50.0, u * 0.09) * 0.4 + n.get_noise_2d(x * 1.1, y * 1.1 + 90.0) * 0.3
				var i := (y * w + x) * 4
				b[i] = PAPEL.r8; b[i + 1] = PAPEL.g8; b[i + 2] = PAPEL.b8
				b[i + 3] = int(clampf(0.16 + a * 0.62, 0.0, 0.62) * 255.0)
		_risco = Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, b)
	_tranca.unlock()
	return _risco


## Passa a folha inteira para grafite. area: o quadro que vai aparecer; papel falso quando a figura fica solta sobre outro fundo.
static func risca(s: Svg, area: Rect2, papel := true) -> void:
	s.troca(func(c: Color) -> Color: return TINTA.lerp(PAPEL, smoothstep(0.03, 0.9, c.get_luminance())))
	if not papel: return
	var q := Vector2(3.4, 3.4 * 330.0 / 260.0)
	var y := area.position.y
	while y < area.end.y:
		var x := area.position.x
		while x < area.end.x:
			s.pintura(riscos(), Rect2(Vector2(x, y), q))
			x += q.x
		y += q.y


## Ficha de estudo para gente sem traços conhecidos. Não diz cor de pele, de olhos nem origem.
static func ficha(p: Dictionary, ano: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([p.id, "estudo"])
	var fem := 1.0 if p.sexo == "F" else 0.0
	var f := Fisico.nova(fem)
	f.merge({"altura": float(p.altura), "peso": float(p.peso), "semente": hash(p.id) & 0x7fffffff, "palpebra": 0.15, "pele": 0.14, "olhos": "castanho", "cor": ["castanho_escuro", "castanho", "castanho_claro"][rng.randi() % 3], "textura": 0 if rng.randf() < 0.6 else 1,
		"gris_ini": rng.randf_range(40, 58), "batom": 0.25 * fem, "sombra": 0.2 * fem, "esboco": true}, true)
	for k in Fisico.FORMA:
		if k != "palpebra": f[k] = clampf(rng.randfn(0.0, 0.34), -0.8, 0.8)
	if fem < 0.5: f.barba = ["", "", "", "", "rala", "bigode" if ano < 1990 else "curta"][rng.randi() % 6]
	rng.seed = hash([p.id, ano / 10])
	f.cabelo = Cabelo.sortear(rng, fem, int(f.textura), ano)
	return f
