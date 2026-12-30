extends RefCounted
## O DNA do rosto. Numa pessoa de verdade as medidas andam juntas: quem tem o maxilar largo costuma ter o
## queixo, a boca e as maçãs de acordo. Aqui ficam a média, os eixos e o espalhamento medidos em 1.626
## lutadores (data/retratos/dna.json, só números). Todo rosto fictício passa por `settle`: soma o que veio das
## pessoas de referência, o genoma da ficha e um sorteio próprio, e traz o conjunto para perto do que existe.
## A mesma ficha dá sempre as mesmas medidas, em qualquer tela, temporada ou aparelho.

const PATH := "res://data/retratos/dna.json"
const Bank := preload("res://scripts/generation/face_bank.gd")
## Até onde um eixo vai, em desvios. Rosto marcante sim, deformado não.
const REACH := 2.35

static var _lock := Mutex.new()
static var _loaded := false
static var names: PackedStringArray = []
static var _skip := PackedByteArray()
static var _sex: Array = []


static func ready() -> bool:
	if not _loaded:
		_lock.lock()
		if not _loaded:
			var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
			if data is Dictionary:
				names = PackedStringArray(data.medidas)
				for n in names:
					_skip.append(int(n in data.fora))
				for key: String in ["homem", "mulher"]:
					var axes: Array[PackedFloat32Array] = []
					for row: Array in data[key].eixos:
						axes.append(PackedFloat32Array(row))
					_sex.append({"mean": PackedFloat32Array(data[key].media), "axes": axes, "span": PackedFloat32Array(data[key].desvio), "rest": PackedFloat32Array(data[key].resto)})
			_loaded = true
		_lock.unlock()
	return not _sex.is_empty()


## Limite macio: perto do centro nada muda; longe, encosta em `top` sem passar.
static func _soft(x: float, top: float) -> float:
	var k := absf(x) / top
	return x / pow(1.0 + k * k * k * k, 0.25)


## Medidas que as quatro pessoas de referência já trazem, cada uma na sua região.
static func inherited(parts: Vector4i, own: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(names.size())
	for r in 4:
		var t := Bank.traits(parts[r], r)
		for j in mini(t.size(), out.size()):
			out[j] += t[j] * own
	return out


## Sorteio próprio de cada pessoa, já com as medidas andando juntas. `kin` é a semente de um parente: pouco mais
## da metade do que ele tem de seu passa adiante, e irmãos ficam parecidos sem ficarem iguais.
static func draw(person: int, fem: bool, force := 1.0, kin := 0) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(names.size())
	if not ready():
		return out
	var sex: Dictionary = _sex[int(fem)]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([person, "dna"])
	var blood := RandomNumberGenerator.new()
	blood.seed = hash([kin, "dna"])
	for k in sex.span.size():
		var luck := rng.randfn()
		if kin != 0:
			luck = luck * 0.75 + blood.randfn() * 0.66
		var amount := _soft(luck, REACH) * float(sex.span[k]) * force
		var axis: PackedFloat32Array = sex.axes[k]
		for j in out.size():
			out[j] += axis[j] * amount
	return out


## Devolve `values` com o rosto inteiro trazido para o que se vê em gente. O que não é osso nem carne
## (sorriso, aperto, assimetria) passa sem mexer.
static func settle(values: Dictionary, parts: Vector4i, own: float, person: int, fem: bool, force := 0.55, kin := 0) -> void:
	if not ready():
		return
	var sex: Dictionary = _sex[int(fem)]
	var base := inherited(parts, own)
	var luck := draw(person, fem, force, kin)
	var n := names.size()
	var whole := PackedFloat32Array()
	whole.resize(n)
	for j in n:
		whole[j] = 0.0 if _skip[j] else base[j] + float(values.get(names[j], 0.0)) + luck[j] - float(sex.mean[j])
	var kept := PackedFloat32Array()
	kept.resize(n)
	for k in sex.span.size():
		var axis: PackedFloat32Array = sex.axes[k]
		var z := 0.0
		for j in n:
			z += axis[j] * whole[j]
		var span := maxf(0.02, float(sex.span[k]))
		z = _soft(z / span, REACH) * span
		for j in n:
			kept[j] += axis[j] * z
	for j in n:
		if _skip[j]:
			continue
		var rest := maxf(0.05, float(sex.rest[j]))
		kept[j] += _soft((whole[j] - kept[j]) * 0.6, 2.5 * rest)
		values[names[j]] = kept[j] + float(sex.mean[j]) - base[j]


## Distância entre dois rostos em desvios por eixo. Abaixo de 0,6 passam por irmãos.
static func distance(a: PackedFloat32Array, b: PackedFloat32Array, fem: bool) -> float:
	if not ready():
		return 9.0
	var sex: Dictionary = _sex[int(fem)]
	var sum := 0.0
	for k in sex.span.size():
		var axis: PackedFloat32Array = sex.axes[k]
		var z := 0.0
		for j in names.size():
			if not _skip[j]:
				z += axis[j] * (a[j] - b[j])
		sum += pow(z / maxf(0.05, float(sex.span[k])), 2.0)
	return sqrt(sum / sex.span.size())


## Medidas finais do rosto de uma receita de StudioPortrait, contando o que veio das pessoas de referência.
static func measures(params: Dictionary) -> PackedFloat32Array:
	ready()
	var out := inherited(params.parts, params.own)
	for j in out.size():
		out[j] += float(params.values.get(names[j], 0.0))
	return out
