extends RefCounted
## Voz sintetizada por formantes. O texto vira sílabas (vogal, consoante, tônica); a voz murmura no ritmo delas.
## speak(texto, voz, emocao, stop) / react(tipo, voz, stop) -> {pcm: PackedByteArray, sr, env: PackedFloat32Array (60 por s), dur}
## Roda em qualquer thread; nada estático é escrito.

const SR := 16000
const ENV_HZ := 60
const MAX_SECS := 7.0
const REACT := ["riso", "choro", "suspiro", "grito", "susto", "bocejo", "tosse", "gemido_esforco"]

# F1, F2, F3 (voz grave de referência)
const VOW := {
	"a": [760.0, 1300.0, 2550.0], "A": [640.0, 1350.0, 2500.0], "e": [400.0, 2050.0, 2650.0], "E": [560.0, 1850.0, 2600.0],
	"i": [290.0, 2250.0, 2950.0], "o": [410.0, 850.0, 2450.0], "O": [560.0, 950.0, 2450.0], "u": [310.0, 750.0, 2350.0], "@": [520.0, 1450.0, 2500.0],
}
# consoante: [tipo, duração, F1, F2, freq do ruído, força do ruído, voz]
const CON := {
	"p": ["stop", 0.075, 300.0, 800.0, 900.0, 0.5, 0.0], "b": ["stop", 0.06, 280.0, 800.0, 700.0, 0.2, 0.35],
	"t": ["stop", 0.07, 300.0, 1700.0, 3800.0, 0.6, 0.0], "d": ["stop", 0.05, 280.0, 1700.0, 3200.0, 0.2, 0.35],
	"k": ["stop", 0.08, 300.0, 1500.0, 1800.0, 0.6, 0.0], "g": ["stop", 0.06, 280.0, 1500.0, 1600.0, 0.2, 0.35],
	"C": ["fric", 0.085, 300.0, 2000.0, 3000.0, 0.55, 0.0], "J": ["fric", 0.065, 280.0, 2000.0, 2700.0, 0.28, 0.5],
	"s": ["fric", 0.085, 300.0, 1700.0, 5600.0, 0.42, 0.0], "z": ["fric", 0.065, 280.0, 1700.0, 5200.0, 0.22, 0.5],
	"S": ["fric", 0.09, 300.0, 1900.0, 2900.0, 0.5, 0.0], "f": ["fric", 0.08, 300.0, 1000.0, 4500.0, 0.25, 0.0],
	"v": ["fric", 0.055, 280.0, 1000.0, 4000.0, 0.12, 0.6], "h": ["fric", 0.07, 500.0, 1300.0, 1500.0, 0.3, 0.05],
	"m": ["nas", 0.065, 260.0, 1000.0, 0.0, 0.0, 0.55], "n": ["nas", 0.055, 260.0, 1600.0, 0.0, 0.0, 0.55], "N": ["nas", 0.07, 260.0, 2100.0, 0.0, 0.0, 0.55],
	"l": ["liq", 0.055, 340.0, 1250.0, 0.0, 0.0, 0.7], "L": ["liq", 0.065, 300.0, 2000.0, 0.0, 0.0, 0.7], "r": ["liq", 0.03, 380.0, 1500.0, 0.0, 0.0, 0.4],
	"R": ["liq", 0.07, 420.0, 1350.0, 0.0, 0.0, 0.65], "y": ["liq", 0.05, 300.0, 2100.0, 0.0, 0.0, 0.75], "w": ["liq", 0.05, 320.0, 780.0, 0.0, 0.0, 0.75],
}
# emoção: [tom (semitons), variação, velocidade, força, sopro, tensão, tremor]
const EMO := {
	"neutro": [0.0, 1.0, 1.0, 1.0, 0.10, 0.0, 0.0], "felicidade": [1.8, 1.4, 1.08, 1.05, 0.08, 0.1, 0.0], "euforia": [3.5, 1.7, 1.18, 1.2, 0.07, 0.3, 0.0],
	"entusiasmo": [2.5, 1.55, 1.14, 1.1, 0.07, 0.2, 0.0], "raiva": [2.2, 1.35, 1.12, 1.35, 0.05, 0.75, 0.0], "frustracao": [0.6, 1.1, 1.0, 1.1, 0.08, 0.4, 0.0],
	"tristeza": [-1.8, 0.55, 0.80, 0.75, 0.22, -0.3, 0.25], "solidao": [-1.5, 0.6, 0.82, 0.75, 0.2, -0.3, 0.1], "saudade": [-0.8, 0.75, 0.85, 0.8, 0.2, -0.25, 0.15],
	"culpa": [-1.2, 0.6, 0.85, 0.75, 0.2, -0.2, 0.15], "vergonha": [-0.5, 0.6, 0.95, 0.65, 0.26, -0.2, 0.1], "medo": [2.8, 0.9, 1.15, 0.8, 0.24, 0.1, 0.6],
	"ansiedade": [1.5, 1.0, 1.18, 0.95, 0.15, 0.2, 0.3], "estresse": [1.0, 1.0, 1.12, 1.05, 0.1, 0.4, 0.1], "tedio": [-1.5, 0.45, 0.82, 0.75, 0.16, -0.3, 0.0],
	"exaustao": [-2.0, 0.5, 0.78, 0.7, 0.26, -0.4, 0.05], "orgulho": [0.4, 1.2, 0.95, 1.1, 0.06, 0.15, 0.0], "esperanca": [0.8, 1.15, 0.98, 0.95, 0.12, 0.0, 0.0],
	"desconfianca": [-0.8, 0.8, 0.92, 0.8, 0.18, 0.1, 0.0], "alivio": [-0.5, 0.9, 0.9, 0.85, 0.22, -0.2, 0.0], "sussurro": [-0.5, 0.5, 0.95, 0.4, 0.9, -0.5, 0.0],
}
# região: [amplitude da melodia, alongamento da tônica, desenho do fim da frase, velocidade, chiado do s final, t/d chiados antes de i, r caipira]
const REG := {
	"nordeste": [1.45, 1.10, 3.0, 1.0, 0.35, false, false], "norte": [1.15, 1.05, 1.0, 0.98, 0.8, true, false], "centro_oeste": [0.9, 1.22, -1.0, 0.92, 0.0, true, true],
	"sudeste": [1.0, 1.0, 0.0, 1.04, 0.15, true, false], "sul": [1.25, 1.14, 2.0, 0.97, 0.0, true, false],
}

var rng := RandomNumberGenerator.new()


static func pitch_hz(voz: Dictionary) -> float:
	var t := float(voz.get("tom", 0.5))
	return clampf(t, 65.0, 340.0) if t > 2.0 else 68.0 * pow(2.0, clampf(t, 0.0, 1.0) * 2.25)


## Estimativa rápida da duração da fala, sem gerar (para o balão e para a fila de conversa).
static func est(texto: String, voz: Dictionary, emocao := "neutro") -> float:
	var v := 0
	var prev := false
	for c in texto.to_lower():
		var is_v := "aeiouáéíóúâêôãõà".contains(c)
		if is_v and not prev: v += 1
		prev = is_v
	var stops := texto.count(",") + texto.count(".") + texto.count("?") + texto.count("!")
	return minf(MAX_SECS, (0.186 * v + 0.12 * stops) / _rate(voz, emocao) + 0.12)


static func _rate(voz: Dictionary, emocao: String) -> float:
	var r := float(voz.get("ritmo", 0.5))
	var g: Array = REG.get(str(voz.get("regiao", "sudeste")), REG["sudeste"])
	return lerpf(0.82, 1.24, clampf(r, 0.0, 1.0)) * float(EMO.get(emocao, EMO["neutro"])[2]) * float(g[3])


# --- texto -> sílabas --------------------------------------------------------

## Cada segmento: {p: fonema, v: é vogal, n: nasal, s: tônica, pause: segundos, fim: "?", "!", "." no fim da frase}
func phones(texto: String, reg: Array) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var word := ""
	var t := texto.to_lower() + " "
	for c in t:
		if "abcdefghijklmnopqrstuvwxyzáéíóúâêôãõàçü".contains(c):
			word += c
			continue
		if word != "":
			_word(word, reg, out)
			word = ""
		if ",;:".contains(c):
			out.append({"p": "_", "d": 0.13, "fim": ","})
		elif ".!?…".contains(c):
			if out.size() and out[-1].p == "_":
				if c != ".": out[-1].fim = c
				else: out[-1].d = minf(0.5, out[-1].d + 0.08)
			else:
				out.append({"p": "_", "d": 0.24, "fim": c})
	if out.size() and out[-1].p != "_":
		out.append({"p": "_", "d": 0.05, "fim": "."})
	return out


func _word(w: String, reg: Array, out: Array[Dictionary]) -> void:
	var start := out.size()
	var i := 0
	var n := w.length()
	var vows: Array[int] = []
	var strong := -1
	while i < n:
		var c := w[i]
		var nx := w[i + 1] if i + 1 < n else ""
		var last := i == n - 1
		if "aeiouáéíóúâêôãõàü".contains(c):
			var base: String = {"á": "a", "à": "a", "â": "A", "ã": "A", "é": "E", "ê": "e", "í": "i", "ó": "O", "ô": "o", "õ": "o", "ú": "u", "ü": "u"}.get(c, c)
			if "áéíóúâêôãõ".contains(c) and (strong < 0 or not "ãõ".contains(c)):
				strong = vows.size()
			var nas := "ãõ".contains(c) or ((nx == "m" or nx == "n") and (i + 2 >= n or not "aeiouáéíóúâêôãõh".contains(w[i + 2])))
			if (last or (i == n - 2 and nx == "s")) and strong != vows.size() and n > 1 and vows.size() > 0:
				if base == "e" and reg != REG["sul"]: base = "i"
				elif base == "o" and reg != REG["sul"]: base = "u"
				elif base == "a": base = "A"
			# ditongo: a segunda vogal fraca vira semivogal
			if vows.size() and i > 0 and "aeoáéóâêôã".contains(w[i - 1]) and c in ["i", "u"]:
				out.append({"p": "y" if c == "i" else "w", "d": -1.0})
				i += 1
				continue
			if nas and base == "a": base = "A"
			vows.append(out.size())
			out.append({"p": base, "v": true, "n": nas, "s": false, "d": -1.0})
			i += 2 if nas and (nx == "m" or nx == "n") else 1
			continue
		var ph := c
		var skip := 1
		match c:
			"c":
				ph = "k"
				if nx == "h": ph = "S"; skip = 2
				elif nx != "" and "eiéêí".contains(nx): ph = "s"
			"ç": ph = "s"
			"g":
				if nx != "" and "eiéêí".contains(nx): ph = "J"
				elif nx == "u" and i + 2 < n and "eiéêí".contains(w[i + 2]): skip = 2
			"q": ph = "k"; skip = 2 if nx == "u" and i + 2 < n and "eiéêí".contains(w[i + 2]) else 1
			"j": ph = "J"
			"x": ph = "S"
			"h": ph = ""
			"l":
				if nx == "h": ph = "L"; skip = 2
				elif last or not "aeiouáéíóúâêôãõ".contains(nx): ph = "w"
			"n":
				if nx == "h": ph = "N"; skip = 2
			"r":
				if nx == "r": ph = "h"; skip = 2
				elif i == 0: ph = "h"
				elif last or not "aeiouáéíóúâêôãõ".contains(nx): ph = "R" if reg[6] else "h"
			"s":
				if nx == "s": skip = 2
				elif last or not "aeiouáéíóúâêôãõ".contains(nx): ph = "S" if rng.randf() < float(reg[4]) else "s"
				elif i > 0 and "aeiouáéíóúâêôãõ".contains(w[i - 1]): ph = "z"
			"t", "d":
				var soft := nx in ["i", "í"] or (nx == "e" and i + 2 >= n)
				if soft and reg[5]: ph = "C" if c == "t" else "J"
			"z": ph = "s" if last else "z"
			"w": ph = "w"
			"y": ph = "y"
		if ph != "" and CON.has(ph):
			out.append({"p": ph, "d": -1.0})
		i += skip
	if vows.is_empty():
		if out.size() > start:      # sigla ou risada escrita sem vogal
			out.append({"p": "@", "v": true, "n": false, "s": false, "d": -1.0})
		return
	if strong < 0 or strong >= vows.size():
		var e := w[n - 1]
		var oxi := "rlziuxn".contains(e) or (e == "s" and n > 1 and "iu".contains(w[n - 2])) or w.ends_with("im") or w.ends_with("om") or w.ends_with("um")
		strong = vows.size() - 1 if oxi or vows.size() == 1 else vows.size() - 2
	var weak := w in ["o", "a", "e", "de", "do", "da", "que", "em", "um", "no", "na", "os", "as", "se", "me", "te", "pra", "com", "por"]
	if not weak:
		out[vows[strong]].s = true
	out[vows[-1]]["w"] = true


# --- fala ---------------------------------------------------------------------

func speak(texto: String, voz: Dictionary, emocao := "neutro", stop := {"v": false}) -> Dictionary:
	rng.seed = hash(texto) ^ hash(str(voz.get("tom", 0)))
	var em: Array = EMO.get(emocao, EMO["neutro"])
	var reg: Array = REG.get(str(voz.get("regiao", "sudeste")), REG["sudeste"])
	var ph := phones(texto, reg)
	if ph.is_empty():
		return {}
	var rate := _rate(voz, emocao)
	var formal := clampf(float(voz.get("formal", 0.4)), 0.0, 1.0)
	# frases: melodia desenhada de pausa em pausa
	var segs: Array = []
	var a := 0
	var base := pitch_hz(voz) * pow(2.0, float(em[0]) / 12.0)
	var span := float(em[1]) * float(reg[0]) * (1.1 - 0.35 * formal)
	var total := 0.0
	while a < ph.size() and total < MAX_SECS:
		var b := a
		while b < ph.size() and ph[b].p != "_":
			b += 1
		var fim := str(ph[b].fim) if b < ph.size() else "."
		var vows: Array[int] = []
		for i in range(a, b):
			if ph[i].get("v", false): vows.append(i)
		var lasts := -1
		for i in vows:
			if ph[i].s: lasts = i
		var k := 0
		var st := 0.0
		for i in range(a, b):
			var p := ph[i]
			if p.get("v", false):
				var u := float(k) / maxf(1.0, vows.size() - 1)
				k += 1
				st = lerpf(1.4, -1.8, u) * span + rng.randf_range(-0.5, 0.5) * span      # declinação
				if p.s: st += 2.3 * span
				if i >= lasts and lasts >= 0:
					match fim:
						"?": st = (1.0 if i == lasts else 5.0) * maxf(0.8, span) + (1.5 if i == lasts else 0.0)
						"!": st = (4.6 if i == lasts else -0.5) * span
						",": st += 1.6 * span
						"…": st -= 1.5
						_: st = float(reg[2]) * 0.9 if i == lasts else -3.2 * maxf(0.6, span)
				var dur := 0.078 + (0.042 * float(reg[1]) if p.s else 0.0) + (0.02 if p.n else 0.0)
				if i == lasts or (lasts >= 0 and i > lasts): dur *= 1.32 * float(reg[1])
				if fim == "…" and i >= lasts: dur *= 1.4
				var v: Array = VOW[p.p]
				segs.append({"k": "vow", "d": dur / rate, "f": v, "st": st, "g": (1.0 if p.s else 0.74) * (0.8 if p.n else 1.0), "n": p.n, "hf": 0.0, "hg": 0.0})
			else:
				var c: Array = CON[p.p]
				segs.append({"k": c[0], "d": float(c[1]) / rate, "f": [c[2], c[3], 2500.0], "st": st, "g": c[6], "n": c[0] == "nas", "hf": c[4], "hg": c[5]})
			total += segs[-1].d
		if b < ph.size():
			segs.append({"k": "sil", "d": ph[b].d / rate, "f": VOW["@"], "st": -2.0, "g": 0.0, "n": false, "hf": 0.0, "hg": 0.0})
			total += segs[-1].d
		a = b + 1
	return _render(segs, voz, base, float(em[3]), float(em[4]), float(em[5]), float(em[6]), stop)


## Sons sem palavra: riso, choro, suspiro, grito, susto, bocejo, tosse, gemido_esforco.
func react(tipo: String, voz: Dictionary, stop := {"v": false}) -> Dictionary:
	rng.randomize()
	var base := pitch_hz(voz)
	var S: Array = []
	var seg := func(k: String, d: float, v: String, st: float, g: float, hf := 0.0, hg := 0.0) -> void:
		S.append({"k": k, "d": d, "f": VOW[v], "st": st, "g": g, "n": false, "hf": hf, "hg": hg})
	var e := 1.0
	var br := 0.12
	var ten := 0.0
	var tr := 0.0
	match tipo:
		"riso":
			var v: String = ["a", "E", "i", "a"][absi(hash(str(voz.get("tom", 0)) + str(voz.get("bordao", "")))) % 4]
			var n := rng.randi_range(4, 8)
			for i in n:
				var q := float(i) / n
				seg.call("fric", 0.055 + 0.02 * q, v, 6.0 - 6.0 * q, 0.0, 1500.0, 0.35 * (1.0 - 0.5 * q))
				seg.call("vow", 0.075 + 0.03 * q, v, 7.0 - 7.5 * q + rng.randf_range(-0.8, 0.8), 1.0 - 0.6 * q)
			seg.call("fric", 0.28, "@", -2.0, 0.0, 1700.0, 0.16)
			br = 0.2
		"choro":
			for i in rng.randi_range(3, 5):
				seg.call("fric", 0.13, "@", 3.0, 0.0, 2100.0, 0.22)
				seg.call("vow", rng.randf_range(0.18, 0.3), "u", 6.0 - i, 0.75)
				seg.call("vow", rng.randf_range(0.2, 0.42), "A", 2.0 - i, 0.55)
				seg.call("sil", 0.09, "@", 0.0, 0.0)
			br = 0.35
			tr = 1.0
		"suspiro":
			seg.call("fric", 0.45, "@", 0.0, 0.0, 1900.0, 0.18)
			seg.call("vow", 0.25, "a", 1.0, 0.35)
			seg.call("vow", 0.5, "@", -4.0, 0.16)
			seg.call("fric", 0.4, "@", -5.0, 0.0, 1200.0, 0.14)
			br = 0.7
		"grito":
			seg.call("vow", 0.09, "E", 7.0, 0.7)
			seg.call("vow", 0.42, "a", 13.0, 1.0)
			seg.call("vow", 0.32, "a", 11.0, 0.95)
			seg.call("vow", 0.18, "A", 4.0, 0.5)
			e = 1.5
			ten = 1.0
			br = 0.1
		"susto":
			seg.call("fric", 0.12, "a", 6.0, 0.0, 2200.0, 0.45)
			seg.call("vow", 0.22, "a", 9.0, 0.8)
			br = 0.3
		"bocejo":
			seg.call("fric", 0.5, "a", 0.0, 0.0, 1300.0, 0.16)
			seg.call("vow", 0.6, "a", 2.0, 0.45)
			seg.call("vow", 0.45, "O", -3.0, 0.35)
			seg.call("vow", 0.3, "u", -6.0, 0.18)
			br = 0.5
			ten = -0.4
		"tosse":
			for i in 2:
				seg.call("stop", 0.05, "@", 0.0, 0.0, 1100.0, 0.9)
				seg.call("vow", 0.07, "@", 1.0 - i * 2, 0.6, 1400.0, 0.5)
				seg.call("fric", 0.1, "@", 0.0, 0.0, 1300.0, 0.3)
				seg.call("sil", 0.12, "@", 0.0, 0.0)
			br = 0.6
		"gemido_esforco":
			seg.call("vow", 0.12, "@", 2.0, 0.5)
			seg.call("vow", 0.35, "@", 4.5, 0.85)
			seg.call("fric", 0.18, "@", 0.0, 0.0, 1300.0, 0.3)
			ten = 0.8
		_:
			return {}
	return _render(S, voz, base, e, br, ten, tr, stop)


## O sintetizador: pulso glotal + sopro por três ressonadores em série, ruído das consoantes num quarto.
func _render(segs: Array, voz: Dictionary, base: float, force: float, breath: float, tens: float, tremor: float, stop: Dictionary) -> Dictionary:
	# timbre próprio: tamanho do trato vocal, rouquidão, nariz
	var h := absi(hash("%s|%s|%s|%s" % [voz.get("tom", 0), voz.get("bordao", ""), voz.get("id", 0), voz.get("ritmo", 0)]))
	var u1 := (h % 1000) / 1000.0
	var u2 := (h / 1000 % 1000) / 1000.0
	var u3 := (h / 1000000 % 1000) / 1000.0
	var ref := pitch_hz(voz)
	var scale := lerpf(0.94, 1.24, clampf((ref - 95.0) / 130.0, 0.0, 1.0)) * lerpf(0.95, 1.05, u1)
	var rough := 0.012 + 0.05 * u2 * u2 + 0.03 * maxf(0.0, tens)
	breath = clampf(breath + 0.10 * u3, 0.0, 1.0)
	var tot := 0.0
	for s: Dictionary in segs: tot += s.d
	var n := int((tot + 0.06) * SR)
	if n < 400:
		return {}
	var buf := PackedFloat32Array()
	buf.resize(n)
	var f1 := 500.0
	var f2 := 1400.0
	var f3 := 2500.0
	var g := 0.0
	var hg := 0.0
	var st := float(segs[0].st)
	var hf := 2000.0
	var y11 := 0.0
	var y12 := 0.0
	var y21 := 0.0
	var y22 := 0.0
	var y31 := 0.0
	var y32 := 0.0
	var n1 := 0.0
	var n2 := 0.0
	var tilt := 0.0
	var ktilt := clampf(0.52 + 0.30 * tens + 0.10 * (force - 1.0), 0.14, 0.9)
	var ph := 0.0
	var jit := 1.0
	var i := 0
	var t := 0.0
	const B := 40
	var dt := float(B) / SR
	for si in segs.size():
		if stop.v:
			return {}
		var s: Dictionary = segs[si]
		var m := int(s.d * SR)
		var e := mini(i + m, n)
		var i0 := i
		var kind: String = s.k
		var tf1 := float(s.f[0]) * scale
		var tf2 := float(s.f[1]) * scale
		var tf3 := float(s.f[2]) * scale
		var kf := 1.0 - exp(-dt / (0.018 if kind == "vow" else 0.012))
		var kst := 1.0 - exp(-dt / 0.045)
		while i < e:
			var q := float(i - i0) / maxf(1.0, m)
			f1 += (tf1 - f1) * kf
			f2 += (tf2 - f2) * kf
			f3 += (tf3 - f3) * kf
			st += (float(s.st) - st) * kst
			var tg := float(s.g)
			var thg := float(s.hg)
			if kind == "stop":       # silêncio e estouro
				thg = 0.0 if q < 0.6 else thg * 1.5
				if s.g > 0.0 and q > 0.8: tg = 0.1
			elif kind == "vow" and thg == 0.0:
				tg *= 0.88 + 0.12 * sin(PI * minf(1.0, q * 1.2))
			g += (tg - g) * (1.0 - exp(-dt / (0.010 if kind != "sil" else 0.035)))
			hg += (thg - hg) * (1.0 - exp(-dt / 0.006))
			if s.hf > 0.0: hf = s.hf
			var trm := tremor * 0.45 * sin(TAU * 6.3 * t) * (0.6 + 0.4 * sin(TAU * 1.7 * t))
			var f0 := base * pow(2.0, (st + trm + 0.12 * sin(TAU * 5.1 * t)) / 12.0)
			f0 = clampf(f0, 55.0, 720.0)
			var bw1 := 70.0 + (110.0 if s.n else 0.0) + 60.0 * breath
			var bw2 := 95.0 + (90.0 if s.n else 0.0)
			var r1 := exp(-PI * bw1 / SR)
			var b1 := 2.0 * r1 * cos(TAU * f1 / SR)
			var c1 := -r1 * r1
			var a1 := 1.0 - b1 - c1
			var r2 := exp(-PI * bw2 / SR)
			var b2 := 2.0 * r2 * cos(TAU * f2 / SR)
			var c2 := -r2 * r2
			var a2 := 1.0 - b2 - c2
			var r3 := exp(-PI * 150.0 / SR)
			var b3 := 2.0 * r3 * cos(TAU * minf(f3, 7000.0) / SR)
			var c3 := -r3 * r3
			var a3 := 1.0 - b3 - c3
			var rn := exp(-PI * (500.0 + hf * 0.16) / SR)
			var bn := 2.0 * rn * cos(TAU * minf(hf, 7300.0) / SR)
			var cn := -rn * rn
			var an := (1.0 - rn) * 1.6
			var inc := f0 / SR
			var oq := 0.62 - 0.12 * tens
			var be := mini(i + B, e)
			var br := breath * g * 0.5
			var vg := g * (1.0 - 0.75 * maxf(0.0, breath - 0.4))
			while i < be:
				ph += inc * jit
				if ph >= 1.0:
					ph -= 1.0
					jit = 1.0 + rng.randf_range(-rough, rough)
				# pulso: abre devagar, fecha de repente
				var x := 0.0
				if ph < oq:
					var z := ph / oq
					x = z * z * (3.0 - 4.0 * z)
				var w := rng.randf() * 2.0 - 1.0
				tilt += (x - tilt) * ktilt
				var src := (tilt - 0.12) * vg + w * br * (0.35 + 0.65 * x)
				var p := a1 * src + b1 * y11 + c1 * y12
				y12 = y11
				y11 = p
				var p2 := a2 * p + b2 * y21 + c2 * y22
				y22 = y21
				y21 = p2
				var p3 := a3 * (p2 * 0.7 + p * 0.3) + b3 * y31 + c3 * y32
				y32 = y31
				y31 = p3
				var fr := an * w + bn * n1 + cn * n2
				n2 = n1
				n1 = fr
				buf[i] = p3 + p * 0.10 + fr * hg * 0.22
				i += 1
			t += dt
		i = maxi(i, e)
	# realce de presença (diferença), normalização, contorno de volume e boca
	var peak := 0.0001
	var prev := 0.0
	var z1 := 0.0
	for k in n:
		var x := buf[k]
		var y := x - 0.78 * prev
		prev = x
		z1 += (y - z1) * 0.02      # tira o grave parado
		y -= z1
		buf[k] = y
		if absf(y) > peak: peak = absf(y)
	var amp := clampf(0.62 * force, 0.2, 0.88) / peak
	var fd := int(0.02 * SR)
	var pcm := PackedByteArray()
	pcm.resize(n * 2)
	var env := PackedFloat32Array()
	var win := SR / ENV_HZ
	env.resize(n / win + 1)
	var acc := 0.0
	var em := 0.0001
	for k in n:
		var y := buf[k] * amp
		if k > n - fd: y *= float(n - k) / fd
		if k < 64: y *= k / 64.0
		y = clampf(y, -0.95, 0.95)
		pcm.encode_s16(k * 2, int(y * 32767.0))
		acc += y * y
		if (k + 1) % win == 0:
			var v := sqrt(acc / win)
			env[k / win] = v
			em = maxf(em, v)
			acc = 0.0
	for k in env.size():
		env[k] = pow(clampf(env[k] / em, 0.0, 1.0), 0.7)
	return {"pcm": pcm, "sr": SR, "env": env, "dur": float(n) / SR}
