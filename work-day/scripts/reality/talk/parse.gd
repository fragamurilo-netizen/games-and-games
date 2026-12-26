extends RefCounted
## Entende o texto livre do jogador: intenção, pessoa citada e tom. Tolera falta de acento, gíria e erro de digitação.

const FILE := "res://data/reality/falas/entender.json"

static var _d: Dictionary = {}
static var _pat: Array = []          # [inter, [tokens], peso]
static var _words: Dictionary = {}   # palavras inteiras conhecidas
static var _stems: Array = []
static var _catalog: Dictionary = {}


static func _load() -> void:
	if not _d.is_empty():
		return
	_d = JSON.parse_string(FileAccess.get_file_as_string(FILE))
	for w: String in _d["comuns"]:
		_words[w] = 1
	for k: String in _d["inter"]:
		for raw: String in _d["inter"][k]:
			var e := raw.rfind("=")
			var toks: Array = []
			for t: String in raw.left(e).split(" ", false):
				var alts := t.split("|")
				toks.append(alts)
				for a: String in alts:
					if a.ends_with("*"):
						_stems.append(a.left(-1))
					elif a != "@":
						_words[a] = 1
			_pat.append([k, toks, raw.substr(e + 1).to_float()])
	var f := "res://data/reality/interacoes.json"
	if FileAccess.file_exists(f):
		var l: Variant = JSON.parse_string(FileAccess.get_file_as_string(f))
		if l is Array:
			for x: Dictionary in l:
				_catalog[x["id"]] = 1


static func plain(t: String) -> String:
	t = t.to_lower()
	var from := "áàãâäéêèíìóôõòöúùüçñ"
	var to := "aaaaaeeeiiooooouuucn"
	var o := ""
	for ch: String in t:
		var i := from.find(ch)
		o += to[i] if i >= 0 else ch
	return o


static func _tokens(text: String) -> Array:
	var o := ""
	for ch: String in plain(text):
		o += ch if (ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9") else (" , " if ch in ",;:!?." else " ")
	var out: Array = []
	for w: String in o.split(" ", false):
		if w == ",":
			out.append(w)
			continue
		# letras esticadas: "oiiii", "muuuito"
		var z := ""
		for i in w.length():
			if w[i] != "k" and i > 0 and w[i] == w[i - 1] and ((i > 1 and w[i] == w[i - 2]) or (i + 1 < w.length() and w[i] == w[i + 1])):
				continue
			z += w[i]
		if (z.contains("haha") or z.contains("hehe") or z.contains("huehue")):
			z = "hahaha"
		elif z.begins_with("kk"):
			z = "kkk"
		var g: String = _d["giria"].get(z, z)
		for x: String in g.split(" "):
			out.append(x)
	return out


static func dist(a: String, b: String, lim: int) -> int:
	## Damerau-Levenshtein com corte.
	if absi(a.length() - b.length()) > lim:
		return lim + 1
	var p2: Array = []
	var p1: Array = range(b.length() + 1)
	for i in range(1, a.length() + 1):
		var cur: Array = [i]
		var low := i
		for j in range(1, b.length() + 1):
			var c := 0 if a[i - 1] == b[j - 1] else 1
			var v: int = mini(mini(int(p1[j]) + 1, int(cur[j - 1]) + 1), int(p1[j - 1]) + c)
			if i > 1 and j > 1 and a[i - 1] == b[j - 2] and a[i - 2] == b[j - 1]:
				v = mini(v, int(p2[j - 2]) + 1)
			cur.append(v)
			low = mini(low, v)
		if low > lim:
			return lim + 1
		p2 = p1
		p1 = cur
	return p1[-1]


static func _known(w: String) -> bool:
	if _words.has(w):
		return true
	for s: String in _stems:
		if w.begins_with(s):
			return true
	return false


static func _fix(w: String) -> String:
	if w.length() < 4 or _known(w):
		return w
	var lim := 1 if w.length() < 8 else 2
	var best := w
	var bd := lim + 1
	for k: String in _words:
		if k.length() >= 4 and k[0] == w[0] or k.length() >= 6:
			var x := dist(w, k, lim)
			if x < bd or (x == bd and best != w and k[0] == w[0] and best[0] != w[0]):
				bd = x
				best = k
	for s: String in _stems:
		if s.length() >= 5 and bd > 1 and w.length() >= s.length():
			if dist(w.left(s.length()), s, 1) <= 1:
				return s
	return best


static func _name_at(toks: Array, i: int, names: Array) -> Array:
	## [índice do nome, quantas palavras] ou [-1, 0]. Aceita "Rafa" para "Rafael" e um erro de digitação.
	var w: String = toks[i]
	if w.length() < 3:
		return [-1, 0]
	var best := -1
	var bd := 9
	for n in names.size():
		var full: PackedStringArray = plain(str(names[n])).split(" ", false)
		if full.is_empty():
			continue
		var f := full[0]
		var x := 9
		if w == f:
			x = 0
		elif w.length() >= 4 and f.begins_with(w) and not _words.has(w):
			x = 1
		elif w.length() >= 4 and f.length() >= 4 and w[0] == f[0] and not _known(w):
			var l := 1 if f.length() < 7 else 2
			var y := dist(w, f, l)
			if y <= l:
				x = 1 + y
		if x == 0 and full.size() > 1 and i + 1 < toks.size() and toks[i + 1] == full[1]:
			return [n, 2]
		if x < bd:
			bd = x
			best = n
	return [best, 1] if best >= 0 and bd < 9 else [-1, 0]


static func _match(toks: Array, pat: Array) -> bool:
	for st in toks.size():
		var i := st
		var good := true
		for k in pat.size():
			var hit := false
			var gap := 0 if k == 0 else 2
			while gap >= 0 and i < toks.size():
				var w: String = toks[i]
				if w == ",":
					i += 1
					continue
				i += 1
				if _alt(w, pat[k]):
					hit = true
					break
				gap -= 1
			if not hit:
				good = false
				break
		if good:
			return true
	return false


static func _alt(w: String, alts: PackedStringArray) -> bool:
	for a: String in alts:
		if a == "@":
			if w.begins_with("@"):
				return true
		elif a.ends_with("*"):
			if w.begins_with(a.left(-1)):
				return true
		elif w == a:
			return true
	return false


static func run(text: String, names: Array) -> Dictionary:
	_load()
	var raw := _tokens(text)
	var toks: Array = []
	var cited: Array = []            # [id, vocativo]
	var i := 0
	while i < raw.size():
		var w: String = raw[i]
		if w == ",":
			toks.append(w)
			i += 1
			continue
		var nm := _name_at(raw, i, names)
		if nm[0] >= 0:
			var j: int = i + nm[1]
			var prev: String = raw[i - 1] if i > 0 else ","
			var next: String = raw[j] if j < raw.size() else ","
			var voc := (prev == "," or prev in ["oi", "ola", "ai", "fala", "dia", "noite", "tarde", "valeu", "desculpa"]) and next == "," or next == "," and prev == "," or (i == 0 and next == ",")
			cited.append([nm[0], voc])
			toks.append(("~" if voc else "@") + str(nm[0]))
			i = j
			continue
		toks.append(_fix(w))
		i += 1
	var sc := {}
	for p: Array in _pat:
		if _match(toks, p[1]):
			var v: float = p[2]
			var o: float = sc.get(p[0], 0.0)
			sc[p[0]] = maxf(o, v) + minf(o, v) * 0.25
	var best := ""
	var bv := 0.0
	var second := 0.0
	for k: String in sc:
		if sc[k] > bv:
			second = bv
			bv = sc[k]
			best = k
		elif sc[k] > second:
			second = sc[k]
	var about := -1
	for c: Array in cited:
		if not c[1]:
			about = c[0]
	if about < 0 and not cited.is_empty() and best not in ["cumprimentar", "despedir"]:
		about = cited[-1][0]
	if best == "":
		best = "fofocar" if about >= 0 and not cited[-1][1] else "papo"
	if not _catalog.is_empty() and not _catalog.has(best):
		best = {"despedir": "cumprimentar"}.get(best, best)
	var conf := clampf(0.22 + bv * 0.13 + (bv - second) * 0.08, 0.1, 0.98) if bv > 0.0 else 0.2
	return {"inter": best, "about": about, "tone": _tone(toks, best, text), "conf": conf}


static func _tone(toks: Array, inter: String, text: String) -> String:
	var line := " " + " ".join(toks.filter(func(x: String) -> bool: return x != ",")) + " "
	var best: String = _d["tom_padrao"].get(inter, "neutro")
	var bv := 0.9 if best != "neutro" else 0.0
	for t: String in _d["tom"]:
		var n := 0.0
		for w: String in _d["tom"][t]:
			if line.contains(" " + w):
				n += 1.0
		if t == best:
			n += 0.9
		if n > bv:
			bv = n
			best = t
	var letters := 0
	var upper := 0
	for ch: String in text:
		if ch.to_lower() != ch.to_upper():
			letters += 1
			if ch == ch.to_upper():
				upper += 1
	if letters > 7 and float(upper) / letters > 0.75 and best in ["neutro", "firme", "deboche"]:
		return "raiva"
	return best
