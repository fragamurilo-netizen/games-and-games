class_name Som
extends RefCounted
## Orquestra de bolso: cada instrumento é uma amostra curta calculada na hora, sem arquivo de áudio nenhum.
## partitura() escreve a trilha de um trailer a partir dos cortes; quem toca só dispara as notas no tempo certo.

const TAXA := 22050
const NOTAS := ["bumbo", "boom", "braam", "subida", "prato", "tarola", "tique", "piano", "pizzicato", "cordas", "coro", "baixo", "sinte", "metais", "sino", "orgao", "sopro", "projetor", "drone", "estatica"]
static var _feitas := {}
static var _trava := Mutex.new()


static func amostra(nome: String) -> AudioStreamWAV:
	_trava.lock()
	var a = _feitas.get(nome)
	_trava.unlock()
	if a: return a
	var d := _onda(nome)
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = TAXA
	var b := PackedByteArray()
	b.resize(d.size() * 2)
	var topo := 0.001
	for x in d: topo = maxf(topo, absf(x))
	var k := 30000.0 / topo
	for i in d.size(): b.encode_s16(i * 2, int(d[i] * k))
	w.data = b
	if nome in ["projetor", "drone"]:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_end = d.size()
	_trava.lock()
	_feitas[nome] = w
	_trava.unlock()
	return w


static func limpa() -> void:
	_feitas.clear()


## Soma de harmônicos com ataque e queda. pt: [[múltiplo, força, queda por segundo], ...]
static func _tons(seg: float, f: float, pt: Array, ataque: float, solta := 0.05, vib := 0.0) -> PackedFloat32Array:
	var n := int(seg * TAXA)
	var d := PackedFloat32Array()
	d.resize(n)
	for q in pt:
		var w: float = TAU * f * q[0] / TAXA
		var fase: float = q[0] * 1.7
		var amp: float = q[1]
		var cai := exp(-float(q[2]) / TAXA)
		for i in n:
			d[i] += sin(fase) * amp
			fase += w * (1.0 + vib * sin(i * 0.0016)) if vib > 0.0 else w
			amp *= cai
	_envolve(d, ataque, solta)
	return d


static func _envolve(d: PackedFloat32Array, ataque: float, solta: float) -> void:
	var a := int(ataque * TAXA)
	for i in mini(a, d.size()): d[i] *= float(i) / a
	var s := mini(int(solta * TAXA), d.size())
	for i in s: d[d.size() - 1 - i] *= float(i) / s


static func _onda(nome: String) -> PackedFloat32Array:
	var r := RandomNumberGenerator.new()
	r.seed = hash(nome)
	var d := PackedFloat32Array()
	match nome:
		"piano": return _tons(2.4, 261.6, [[1.0, 1.0, 2.2], [2.0, 0.5, 3.0], [3.0, 0.28, 4.2], [4.01, 0.16, 5.5], [5.02, 0.08, 7.0], [7.03, 0.04, 9.0]], 0.004, 0.3)
		"pizzicato": return _tons(0.5, 261.6, [[1.0, 1.0, 11.0], [2.0, 0.5, 15.0], [3.0, 0.3, 20.0], [4.0, 0.12, 26.0]], 0.003)
		"cordas":
			var v := []
			for h in range(1, 8): for q in [-0.004, 0.0035]: v.append([h * (1.0 + q), 0.7 / pow(h, 1.25), 0.25])
			return _tons(2.6, 261.6, v, 0.16, 0.7, 0.003)
		"coro": return _tons(3.4, 261.6, [[1.0, 0.8, 0.2], [1.004, 0.7, 0.2], [2.0, 0.45, 0.2], [2.99, 0.32, 0.2], [4.01, 0.22, 0.3], [0.5, 0.35, 0.2]], 0.55, 1.1, 0.006)
		"orgao": return _tons(2.6, 130.8, [[1.0, 1.0, 0.1], [2.0, 0.7, 0.1], [3.0, 0.35, 0.1], [4.0, 0.45, 0.1], [6.0, 0.2, 0.1], [8.0, 0.22, 0.1]], 0.03, 0.4)
		"baixo": return _tons(0.8, 65.4, [[1.0, 1.0, 4.0], [2.0, 0.55, 6.0], [3.0, 0.3, 9.0], [4.0, 0.12, 12.0]], 0.006, 0.1)
		"sinte": return _tons(0.55, 261.6, [[1.0, 1.0, 7.0], [2.0, 0.55, 10.0], [3.0, 0.4, 14.0], [4.0, 0.28, 18.0], [5.0, 0.2, 22.0], [6.0, 0.14, 28.0]], 0.004)
		"metais": return _tons(1.1, 130.8, [[1.0, 0.7, 1.6], [2.0, 0.75, 1.9], [3.0, 0.62, 2.4], [4.0, 0.45, 3.0], [5.0, 0.33, 3.6], [6.0, 0.22, 4.4], [7.0, 0.14, 5.0]], 0.045, 0.25)
		"sino": return _tons(3.2, 523.2, [[1.0, 1.0, 1.4], [2.76, 0.5, 2.4], [5.4, 0.25, 4.0], [0.5, 0.4, 1.0], [8.9, 0.1, 7.0]], 0.002, 0.4)
		"drone":
			d = _tons(4.0, 55.0, [[1.0, 1.0, 0.0], [1.5, 0.35, 0.0], [2.0, 0.4, 0.0], [2.25, 0.12, 0.0]], 0.0, 0.0)
			for i in d.size(): d[i] *= 0.75 + 0.25 * sin(TAU * i / d.size() * 2.0)
			return d
		"braam":
			var v := []
			for h in range(1, 13): for q in [-0.006, 0.0, 0.007]: v.append([h * (1.0 + q), 1.0 / pow(h, 0.72), 0.55 + h * 0.16])
			d = _tons(2.8, 55.0, v, 0.03, 0.9)
			for i in d.size(): d[i] = tanh(d[i] * 0.55)
			return d
		"bumbo", "boom":
			var seg := 0.45 if nome == "bumbo" else 2.4
			d.resize(int(seg * TAXA))
			var fase := 0.0
			for i in d.size():
				var t := float(i) / TAXA
				fase += TAU * (lerpf(46.0, 150.0, exp(-t * 28.0)) if nome == "bumbo" else lerpf(30.0, 98.0, exp(-t * 5.0))) / TAXA
				d[i] = sin(fase) * exp(-t * (8.5 if nome == "bumbo" else 1.9)) + (r.randf() * 2.0 - 1.0) * exp(-t * 60.0) * 0.4
			_envolve(d, 0.001, 0.05)
			return d
	# ruídos: um filtro simples de um polo dá a cor
	var seg: float = {"subida": 3.0, "prato": 2.2, "tarola": 0.3, "tique": 0.05, "sopro": 0.55, "projetor": 1.0, "estatica": 0.35}.get(nome, 0.3)
	d.resize(int(seg * TAXA))
	var baixa := 0.0
	var n := d.size()
	var fase := 0.0
	for i in n:
		var t := float(i) / TAXA
		var u := float(i) / n
		var z := r.randf() * 2.0 - 1.0
		match nome:
			"subida":
				baixa += (z - baixa) * lerpf(0.03, 0.7, u * u)
				fase += TAU * lerpf(110.0, 880.0, pow(u, 2.2)) / TAXA
				d[i] = (baixa * 1.3 + sin(fase) * 0.22) * pow(u, 2.4)
			"prato":
				baixa += (z - baixa) * 0.25
				d[i] = (z - baixa) * exp(-t * 2.1)
			"tarola": d[i] = z * exp(-t * 16.0) + sin(TAU * 185.0 * t) * exp(-t * 26.0) * 0.8
			"tique": d[i] = sin(TAU * 2100.0 * t) * exp(-t * 110.0) + z * exp(-t * 300.0) * 0.4
			"sopro":
				baixa += (z - baixa) * lerpf(0.05, 0.4, sin(PI * u))
				d[i] = baixa * pow(sin(PI * u), 2.0)
			"projetor":
				var k := fmod(t * 24.0, 1.0)
				baixa += (z - baixa) * 0.3
				d[i] = baixa * (0.25 + exp(-k * 9.0) * 1.0)
			_:
				baixa += (z - baixa) * 0.5
				d[i] = baixa * (1.0 - u)
	return d


# ---------------------------------------------------------------- partitura

const ESCALAS := {   ## acordes em semitons a partir da tônica, um por compasso
	"menor": [[0, 3, 7], [-4, 0, 3], [3, 7, 10], [-2, 2, 5]], "maior": [[0, 4, 7], [5, 9, 12], [7, 11, 14], [0, 4, 7]], "terno": [[0, 4, 7], [-5, -1, 2], [-3, 0, 4], [-7, -3, 0]],
	"heroico": [[0, 4, 7], [-4, 0, 3], [-2, 2, 5], [0, 4, 7]], "sombrio": [[0, 3, 7], [0, 3, 6], [1, 5, 8], [0, 3, 7]]}


## Lista de [segundo, instrumento, semitons, volume de 0 a 1], em ordem. mus: {bpm, modo, banda, tom}. era: a de Trailer.
static func partitura(cortes: Array, mus: Dictionary, era: String) -> Array:
	var v := []
	var b: float = 60.0 / float(mus.bpm)
	var tom: float = mus.tom
	var ac: Array = ESCALAS[mus.modo]
	var banda: Array = mus.banda
	if era == "mudo": banda = ["piano"]
	elif era in ["classico", "moderno"]: banda = banda.map(func(x): return {"sinte": "orgao", "braam": "metais"}.get(x, x))
	var t := 0.0
	var ini := {}
	var tit := -1.0
	for c in cortes:
		if not ini.has(c.parte): ini[c.parte] = t
		if c.t == "titulo": tit = t
		t += c.dur
	var fim := t
	var mudo := func(x: float) -> bool:   # nada toca durante o preto
		var s := 0.0
		for c in cortes:
			if x < s + c.dur - 0.01: return c.t == "preto"
			s += c.dur
		return false
	var parte := func(x: float) -> String:
		var p := "abre"
		for k in ini: if x >= ini[k] - 0.01: p = k
		return p
	var climax: float = ini.get("climax", fim)
	var i := 0
	while i * b * 0.5 < fim - 0.2:   # anda de colcheia em colcheia
		var x := i * b * 0.5
		var compasso := (i / 8) % 4
		var a: Array = ac[compasso]
		var no := i % 8
		var p: String = parte.call(x)
		i += 1
		if mudo.call(x) or (tit >= 0.0 and x > tit - 0.05 and era != "mudo"): continue
		if era == "mudo": # pianista da sala
			v.append([x, "piano", tom - 12 + a[0] if no % 4 == 0 else tom + a[(no / 2) % 3], 0.5 if no % 2 == 0 else 0.3])
			if no % 2 == 1: v.append([x, "piano", tom + a[1], 0.22])
			if p == "climax" or no == 0: v.append([x, "piano", tom + 12 + a[no % 3], 0.38])
			continue
		match p:
			"abre", "vira":
				if "piano" in banda or "pizzicato" in banda or "sino" in banda:
					var ins: String = "pizzicato" if "pizzicato" in banda else ("piano" if "piano" in banda else "sino")
					if no in ([0, 3, 4, 6] if ins == "pizzicato" else ([0, 2, 5] if ins == "piano" else [0])): v.append([x, ins, tom + a[[0, 1, 2, 1, 2, 0, 1, 2][no]] + (12 if no > 4 and ins == "piano" else 0), 0.5 if no == 0 else 0.34])
				elif no % 4 == 0: v.append([x, "sino" if banda[0] in ["coro", "cordas"] else "baixo", tom + a[(no / 4) * 2 % 3], 0.32])
				if no == 0: v.append([x, "coro" if "coro" in banda else ("orgao" if "orgao" in banda else "cordas"), tom - (0 if "coro" in banda else 12) + a[0], 0.2])
				if "tique" in banda and no % 2 == 0: v.append([x, "tique", 0, 0.3])
				if "tarola" in banda and no in [2, 6]: v.append([x, "tarola", 4, 0.14])
			"sobe", "climax":
				var forte: float = 1.0 if p == "climax" else clampf(0.62 + 0.3 * (x - ini.get("sobe", 0.0)) / maxf(climax - ini.get("sobe", 0.0), 1.0), 0.6, 0.92)
				if no == 0:
					for q in 3: v.append([x, "coro" if "coro" in banda else ("orgao" if "orgao" in banda else "cordas"), tom + a[q], 0.2 * forte])
					v.append([x, "boom" if era in ["atual", "video"] else "bumbo", 0, 0.62 * forte])
				if "sinte" in banda: v.append([x, "sinte", tom + a[i % 3] + (12 if i % 4 == 0 else 0), 0.34 * forte])
				elif "cordas" in banda or "orgao" in banda: v.append([x, "pizzicato", tom + [a[0], a[0], a[1], a[0], a[2], a[0], a[1], a[2]][no], 0.44 * forte])
				if "baixo" in banda or "bumbo" in banda: if no % 2 == 0: v.append([x, "baixo", tom + a[0], 0.5 * forte])
				if "bumbo" in banda and no % (2 if p == "climax" else 4) == 0: v.append([x, "bumbo", 0, 0.62 * forte])
				if "metais" in banda and (no in [0, 3, 6] if p == "climax" else no == 0): v.append([x, "metais", tom + a[no % 3], 0.32 * forte])
				if "tarola" in banda and no in [2, 6] or p == "climax" and no in [2, 6] and "bumbo" in banda: v.append([x, "tarola", 0, 0.3 * forte])
				if "tique" in banda: v.append([x, "tique", 0 if no % 2 == 0 else -4, 0.26 * forte])
				if "piano" in banda and no % 2 == 0: v.append([x, "piano", tom + 12 + a[(no / 2) % 3], 0.34 * forte])
				if "pizzicato" in banda: v.append([x, "pizzicato", tom + 12 + a[(i * 2) % 3], 0.3 * forte])
				if "sino" in banda and no == 4: v.append([x, "sino", tom + a[2], 0.2])
			"fim": if no == 0: v.append([x, "piano" if "piano" in banda else "sino", tom + a[0], 0.3])
	# golpes nos cortes que pedem
	t = 0.0
	for k in cortes.size():
		var c: Dictionary = cortes[k]
		if era != "mudo":
			if c.t in ["cartela", "credito"]: v.append([t, "boom" if era in ["atual", "video"] else "bumbo", 0, 0.45])
			if c.trans == "flash": v.append([t, "prato", 0, 0.3])
			if c.t == "quadro" and c.mov in ["dir", "esq"] and c.dur > 0.5 and era in ["atual", "video", "moderno"]: v.append([maxf(0.0, t - 0.2), "sopro", 0, 0.3])
			if c.t == "titulo":
				if era == "atual": v.append([t, "braam", tom, 0.85])
				for q in 3: v.append([t, "metais" if era != "atual" or "metais" in banda else "cordas", tom + ac[0][q], 0.42])
				v.append([t, "boom", 0, 0.95]); v.append([t, "prato", 0, 0.42])
				v.append([t + b * 2.0, "coro" if era != "classico" else "cordas", tom + ac[0][0], 0.3])
			if c.t == "estudio": v.append([t, "sino", tom, 0.24])
			if c.t == "data": v.append([t, "piano" if "piano" in banda else "boom", tom, 0.5])
		elif c.t == "titulo": for q in 3: v.append([t, "piano", tom + ac[0][q], 0.6])
		t += c.dur
	if climax < fim and era in ["atual", "video", "moderno"]:
		v.append([maxf(0.0, climax - 3.0), "subida", 0, 0.42])
		if tit > 0.0:
			var para: float = tit
			var s := 0.0
			for c in cortes:
				if c.t == "preto" and c.parte == "fim":
					para = s
					break
				s += c.dur
			v.append([maxf(0.0, para - 3.0), "subida", 3, 0.6])
	if mus.modo == "sombrio" and era != "mudo":
		for q in int(climax / 4.0) + 1: v.append([q * 4.0, "coro", tom - 12, 0.16])
	v.sort_custom(func(x, y): return x[0] < y[0])
	return v
