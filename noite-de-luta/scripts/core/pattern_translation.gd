class_name PatternTranslation
extends Translation
## Tradução por texto exato e por molde ("Meta: %s", "{a} derruba {b}.").
## Usada pelo I18n; o TranslationServer consulta _get_message para todo texto de Control.
##
## Moldes: cada "%s", "%d", "%.1f" ou "{nome}" da chave vira um trecho capturado do texto
## pronto. Na tradução, "%s" segue a ordem original e "{1}", "{2}"... escolhem o trecho.
## Trechos capturados que também são textos do jogo ("Pesado", "Rússia") vão traduzidos.
## "[[masc|fem]]" na tradução escolhe pela concordância que o português marcou com {o}, {a},
## {ao} ou {um} (o trecho capturado é "o"/"a", "ão"/"ã", "um"/"uma").

## "%s", "%d", "%.1f" e também os com sinal ou largura ("%+d", "%02d").
const _TOKEN := "%[+0-9]*(?:\\.\\d+)?[sdf]|\\{[A-Za-z_][A-Za-z0-9_]*\\}"
const _CACHE_MAX := 6000
## Moldes com até tantas letras fixas são fracos (ver `_lookup_uncached`).
const _WEAK_LETTERS := 3
const _GENDER_TOKENS := ["{o}", "{a_}", "{ao}", "{um}", "{ele}", "{dele}"]
## Trechos que são nome próprio: a palavra de uma equipe, organização ou arena ({w}) e a cidade
## ({c}). Antes do sentido comum da palavra vale a chave "marca|palavra" ou "cidade|nome".
const _NAME_TOKENS := {"{w}": "marca|", "{c}": "cidade|"}
const _FEM_VALUES := ["a", "ã", "uma", "ela", "dela"]

var lang := ""
## Títulos em caixa alta ("NOITE DE LUTA") usam cópias em maiúsculas das chaves.
var _exact: Dictionary = {}
var _exact_upper: Dictionary = {}
var _exact_lower_first: Dictionary = {} # "pesado" → chave "Pesado" (texto que vem cortado)
## Traduções com formas separadas por "|" (gênero do gentílico, plurais do russo): a tela
## mostra a primeira; quem sabe escolher pede todas com `forms`.
var _forms: Dictionary = {}
## Moldes por palavra: a palavra mais longa do molde aponta para ele; o texto só testa os
## moldes das palavras que tem.
var _by_word: Dictionary = {}
var _by_word_upper: Dictionary = {}
var _cache: Dictionary = {}
var _token_re := RegEx.create_from_string(_TOKEN)
var _target_re := RegEx.create_from_string("%[+0-9]*(?:\\.\\d+)?[sdf]|\\{[A-Za-z0-9_]+\\}")
var _letter_re := RegEx.create_from_string("\\p{L}")
var _word_re := RegEx.create_from_string("\\p{L}+")
var _ordinal_re := RegEx.create_from_string("(\\d+)[ºª]")
var _lead_num_re := RegEx.create_from_string("^([-+]?[\\d.,%]+ )(\\p{L}.*)$")
var _punct_re := RegEx.create_from_string("^(.*?)([.!?:…]+)$")
var _affix_re := RegEx.create_from_string("^(.*?)( [-+]?[\\d.,%]+| \\([^()]*\\)|[.!?:…]+)$")
## Fim de uma frase e começo de outra: ponto e espaço antes de maiúscula, número ou aspas.
var _cut_re := RegEx.create_from_string("[.!?] (?=[\\p{Lu}\\d\"“«„¿¡(])")
var _lower_re := RegEx.create_from_string("\\p{Ll}")
var _pattern_count := 0
## Nomes e sobrenomes dos lutadores (I18n preenche): dentro de uma frase nunca se traduzem, mesmo
## quando são também uma palavra do jogo ("Cruz", "Mercado", "Moreno", "Marco").
var people: Dictionary = {}
## Cidades do jogo (I18n preenche): "Rio de Janeiro" não vira "Rio of Janeiro" nem "Juiz de Fora"
## passa por molde. Só a chave "cidade|Nome" ou a exata ("Londres") muda uma cidade.
var places: Dictionary = {}
## Regiões dessas cidades ("Sudeste", "Daguestão"): com a cidade formam a terra do lutador.
var regions: Dictionary = {}
var _gender_re := RegEx.create_from_string("\\[\\[([^|\\]]*)\\|([^\\]]*)\\]\\]")


func load_entries(entries: Dictionary) -> void:
	for key in entries:
		var src := String(key)
		var dst := String(entries[key])
		if src.begins_with("_") or dst == "":
			continue
		var has_tok := _token_re.search(src) != null
		if dst.contains("|") and not dst.contains("[["):
			_forms[src] = dst.split("|")
			dst = String(_forms[src][0])
		_exact[src] = dst if has_tok else _finish(dst, false)
		# "MÉDIO" em maiúsculas é o de "Médio" (o peso), não o de "médio" no meio de uma frase.
		var up := src.to_upper()
		if not _exact_upper.has(up) or src.substr(0, 1) != src.substr(0, 1).to_lower():
			_exact_upper[up] = _exact[src].to_upper()
		var lf := src.substr(0, 1).to_lower() + src.substr(1)
		if lf != src and not _exact_lower_first.has(lf):
			_exact_lower_first[lf] = src
		if has_tok:
			# Molde de nome com duas formas ("Файт-клуб «{w}»|{w} Fight Club"): a segunda vale quando
			# a palavra do nome não tem tradução (equipe estrangeira fica inteira no alfabeto dela).
			var alt := String(_forms[src][1]) if _forms.has(src) and (_forms[src] as PackedStringArray).size() > 1 else ""
			_add_pattern(src, dst, false, alt)
			_add_pattern(src, dst, true, alt)
	# Moldes mais longos primeiro: o mais específico vence.
	for idx: Dictionary in [_by_word, _by_word_upper]:
		for w in idx:
			(idx[w] as Array).sort_custom(func(a, b): return a["len"] > b["len"] or (a["len"] == b["len"] and a["ord"] < b["ord"]))


func _get_message(src_message: StringName, _context: StringName) -> StringName:
	var src := String(src_message)
	var out := lookup(src)
	if out == "" and I18n.log_misses and _letter_re.search(src) != null:
		I18n.note_miss(src)
	return StringName(out) if out != "" else StringName()


## Todas as formas da tradução ("brasileño", "brasileña"); vazio se não houver tradução.
## Só a chave exata, sem moldes nem pedaços (chaves com contexto "ctx|texto").
func exact(src: String) -> String:
	return String(_exact.get(src, ""))


func forms(src: String) -> PackedStringArray:
	if _forms.has(src):
		return _forms[src]
	var t := lookup(src)
	return PackedStringArray([t]) if t != "" else PackedStringArray()


## Tradução do texto, ou "" se não houver.
func lookup(src: String, depth: int = 0) -> String:
	if src == "":
		return ""
	var hit: Variant = _exact.get(src, null)
	if hit != null:
		return hit
	if depth == 0 and _cache.has(src):
		return _cache[src]
	var out := _lookup_uncached(src, depth)
	if depth == 0:
		if _cache.size() >= _CACHE_MAX:
			_cache.clear()
		_cache[src] = out
	return out


func _lookup_uncached(src: String, depth: int) -> String:
	var upper := src == src.to_upper() and src != src.to_lower()
	if upper:
		var hu: Variant = _exact_upper.get(src, null)
		if hu != null:
			return hu
	# Texto que perdeu a maiúscula do começo ("pesado" de "Pesado") ou ganhou ("Vitória" de "vitória").
	var lf := src.substr(0, 1).to_lower() + src.substr(1)
	if lf != src:
		var hl: Variant = _exact.get(lf, null)
		if hl != null:
			return _cap_first(hl)
	elif _exact_lower_first.has(src):
		# Em alemão o substantivo guarda a maiúscula no meio da frase ("ein Kampfsportgym").
		var th := String(_exact[_exact_lower_first[src]])
		return th if lang == "de" else _low_first(th)
	if _letter_re.search(src) == null:
		return ""
	if places.has(src):
		return exact("cidade|" + src)
	# "Cidade, Região" (a terra do lutador): a cidade fica, a região traduz. Vale também para a
	# cidade que é palavra do jogo ("Vitória, Sudeste" não vira "Win, Southeast").
	var comma := src.find(", ")
	if comma > 0 and places.has(src.left(comma)) and regions.has(src.substr(comma + 2)) and _exact.has(src.substr(comma + 2)):
		var city := src.left(comma)
		var tcity := exact("cidade|" + city)
		if tcity == "" and not _exact.has(city):
			tcity = city
		elif tcity == "":
			tcity = String(_exact[city]) if city == "Londres" else city
		return tcity + ("，" if lang == "zh" else ", ") + String(_exact[src.substr(comma + 2)])
	# Frase que está no catálogo sem o ponto ("Deixou o cinturão vago e não voltou." da história).
	if src.right(1) in [".", "!", "?"] and src.length() > 1:
		var eb := _exact_any(src.left(-1))
		if eb != "":
			return eb if eb.right(1) in [".", "!", "?", "。", "！", "？"] else eb + ("。" if lang == "zh" and src.right(1) == "." else src.right(1))
	# Texto com quebra de linha: cada linha sozinha.
	if src.contains("\n") and depth < 2:
		var lines := src.split("\n")
		var any := false
		for i in lines.size():
			var tl := lookup(lines[i], depth + 1) if lines[i].strip_edges() != "" else ""
			if tl != "":
				lines[i] = tl
				any = true
		if any:
			return "\n".join(lines)
	var out := _match_patterns(src, depth, upper, false)
	if out == "" and lf != src:
		var low := _match_patterns(lf, depth, false, false)
		if low != "":
			out = _cap_first(low)
	# Parágrafo: se cada frase tem a sua chave, vale frase por frase. Só depois disso um molde pode
	# engolir várias frases num trecho só ("%s venceu %s" pegando o parágrafo inteiro).
	var cuts := _cuts(src)
	if out == "" and (not cuts.is_empty() or src.right(1) in [".", "!", "?"]):
		if depth < 4 and not cuts.is_empty():
			out = _sentences(src, depth, cuts, true)
		if out == "":
			out = _match_patterns(src, depth, upper, false, true)
		if out == "" and lf != src:
			var low2 := _match_patterns(lf, depth, false, false, true)
			if low2 != "":
				out = _cap_first(low2)
	# Frase que perdeu a maiúscula ("teto entre %s e %s." de "Teto entre %s e %s.").
	if out == "" and lf == src and not upper:
		var capd := _cap_first(src)
		if capd != src:
			var hc := _match_patterns(capd, depth, false, false, true)
			if hc != "":
				out = hc if lang == "de" else _low_first(hc)
	if out == "" and depth < 4:
		out = _split_compound(src, depth)
	if out == "" and depth < 5:
		out = _strip_affix(src, depth)
	# Moldes quase sem texto fixo ("%s a %s", "%s e %s") só por último: pegam quase qualquer frase.
	if out == "":
		out = _match_patterns(src, depth, upper, true, true)
	return out


## "Chutes 91", "Pronto.", "confiante (+5)": traduz o miolo e devolve o resto como estava.
func _strip_affix(src: String, depth: int) -> String:
	var lead := _lead_num_re.search(src)
	if lead != null:
		var rest := lookup(lead.get_string(2), depth + 1)
		if rest != "":
			return lead.get_string(1) + rest
	var pm := _punct_re.search(src)
	if pm != null and _letter_re.search(pm.get_string(1)) != null:
		var tp := lookup(pm.get_string(1), depth + 1)
		if tp != "":
			return tp + pm.get_string(2)
	var m := _affix_re.search(src)
	if m == null:
		return ""
	var head := m.get_string(1)
	var tail := m.get_string(2)
	if head == "" or tail == "" or _letter_re.search(head) == null:
		return ""
	var th := lookup(head, depth + 1)
	if tail.begins_with(" (") and _letter_re.search(tail) != null:
		# "Michael Francis (Galo)": o nome fica, o que está entre parênteses traduz.
		var inner := lookup(tail.substr(2, tail.length() - 3), depth + 1)
		if inner != "":
			return (th if th != "" else head) + " (" + inner + ")"
	if th == "":
		return ""
	return th + tail


## `cross`: aceita molde em que um trecho capturado atravessa o fim de uma frase ou engole o
## ponto final (molde de pedaço, como "%s contra %s", pegando a frase inteira).
## `closed`: o texto é uma frase que perdeu o ponto; molde que acaba num trecho capturado não vale.
func _match_patterns(src: String, depth: int, upper: bool, weak: bool, cross: bool = false, closed: bool = false) -> String:
	var idx: Dictionary = _by_word_upper if upper else _by_word
	var ends := closed or src.strip_edges(false, true).right(1) in [".", "!", "?"]
	var guard := not cross and (ends or not _cuts(src).is_empty())
	var tried := {}
	var best: Dictionary = {}
	var best_m: RegExMatch = null
	for wm in _word_re.search_all(src):
		var w := wm.get_string()
		if tried.has(w):
			continue
		tried[w] = true
		var list: Variant = idx.get(w, null)
		if list == null:
			continue
		for p: Dictionary in list:
			if not best.is_empty() and p["len"] <= best["len"]:
				break
			if bool(p["weak"]) != weak:
				continue
			var m: RegExMatch = p["re"].search(src)
			if m == null:
				continue
			var pn: int = (p["names"] as Array).size()
			if guard and ((ends and bool(p["open"]) and m.get_string(pn).strip_edges() != "") or _crosses(m, pn)):
				continue
			best = p
			best_m = m
			break
	if best.is_empty():
		return ""
	var out := _finish(_render(best, best_m, depth), true)
	if upper:
		return out.to_upper()
	# "Ingresso padrão" → "%s ticket" → "Standard ticket": a frase começa maiúscula como a original.
	if src.substr(0, 1) != src.substr(0, 1).to_lower() and out.substr(0, 1) == out.substr(0, 1).to_lower():
		out = _cap_first(out)
	return out


## "Rodada 3 · Brasil A", "Vitória / Derrota", "Meta um; Meta dois": cada parte sozinha.
func _split_compound(src: String, depth: int) -> String:
	# Lista colada com "; " (as metas do ano na caixa de entrada): vale quando cada parte tem
	# tradução inteira (chave ou molde, sem pedaços; prosa com ponto e vírgula segue adiante), e
	# vem antes das frases porque "US$ 120 Tsd." e "тыс." parecem fim de frase.
	if src.contains("; "):
		var items := src.split("; ")
		var whole := true
		for j in items.size():
			var it := items[j].strip_edges()
			if _letter_re.search(it) == null:
				continue
			var ti := _whole(it, depth + 1)
			if ti == "":
				whole = false
				break
			items[j] = ti
		if whole:
			return ("；" if lang == "zh" else "; ").join(items)
	# Parágrafo de três frases ou mais: cada frase sozinha (a que não tem tradução fica como veio).
	var cuts := _cuts(src)
	if cuts.size() >= 2:
		var st := _sentences(src, depth, cuts, false)
		if st != "":
			return st
	# Frases coladas no código ("Ajuda." + " Outra frase."): tenta cortar em dois pedaços inteiros.
	var at := src.find(". ")
	while at >= 0:
		var left := lookup(src.substr(0, at + 1), depth + 1)
		if left != "":
			var right := src.substr(at + 1)
			var tr: Variant = _exact.get(right, null)
			# " O que mais pesou: %s.": o molde que já vem com o espaço da frente vale antes.
			var tr2 := String(tr) if tr != null else _whole(right, depth + 1)
			if tr2 == "":
				tr2 = lookup(right.strip_edges(), depth + 1)
			if tr2 != "":
				if left.right(1) in ["。", "！", "？"]:
					return left + tr2.strip_edges(true, false)
				return left + (tr2 if tr2.begins_with(" ") else " " + tr2)
		at = src.find(". ", at + 1)
	if cuts.size() == 1:
		var st1 := _sentences(src, depth, cuts, false)
		if st1 != "":
			return st1
	for sep in [" · ", " — ", " / ", "; ", ": ", " | ", ". ", ", "]:
		if not src.contains(sep):
			continue
		var parts := src.split(sep)
		var any := false
		for j in parts.size():
			var core := parts[j].strip_edges()
			if sep == ". " and j < parts.size() - 1:
				parts[j] += "."
				core += "."
			var tp := lookup(core, depth + 1) if core != "" else ""
			if tp != "":
				parts[j] = parts[j].replace(core, tp)
				any = true
		if any:
			if sep == ". ":
				return _join_sentences(parts)
			return sep.join(parts)
	return ""


## Onde uma frase acaba e outra começa. A inicial de um nome ("J. Silva", "W. B.") e a abreviação
## no meio da frase ("120 Tsd. em caixa") não contam.
func _cuts(src: String) -> PackedInt32Array:
	var out := PackedInt32Array()
	if not (src.contains(". ") or src.contains("! ") or src.contains("? ")):
		return out
	for m in _cut_re.search_all(src):
		var i := m.get_start()
		if i < 1:
			continue
		if src[i] == "." and src[i - 1] != src[i - 1].to_lower() and (i < 2 or src[i - 2] in [" ", "(", "\"", "“", "«", "„"]):
			continue
		out.append(i)
	return out


func _crosses(m: RegExMatch, n: int) -> bool:
	for i in range(1, n + 1):
		var g := m.get_string(i)
		if g.length() > 3 and not _cuts(g).is_empty():
			return true
	return false


## Texto de várias frases: cada frase sozinha, ou o grupo de até três que é uma chave só (a fala
## com ponto no meio). `strict`: só vale se toda frase tem chave ou molde inteiro; sem ele, a frase
## sem tradução fica como veio.
func _sentences(src: String, depth: int, cuts: PackedInt32Array, strict: bool) -> String:
	var parts := PackedStringArray()
	var from := 0
	for at in cuts:
		parts.append(src.substr(from, at + 1 - from))
		from = at + 2
	parts.append(src.substr(from))
	var out := PackedStringArray()
	var any := false
	var i := 0
	while i < parts.size():
		var done := false
		for n in range(mini(3, parts.size() - i), 0, -1):
			if n == parts.size():
				continue
			var seg := " ".join(parts.slice(i, i + n))
			var t := _piece(seg, depth)
			if t == "" and n == 1 and not strict:
				t = lookup(seg, depth + 1)
			if t != "":
				out.append(t)
				any = true
				i += n
				done = true
				break
		if done:
			continue
		# Só iniciais e números ("W. B.", "30-27."): passa como está.
		if strict and _lower_re.search(parts[i]) != null:
			return ""
		out.append(parts[i])
		i += 1
	return _join_sentences(out) if any else ""


## Uma frase inteira: chave exata (também a que o código cola com espaço antes ou depois, como
## " O que mais pesou: %s.", e a que está no catálogo sem o ponto) ou molde forte. As chaves exatas
## valem antes de qualquer molde.
func _piece(seg: String, depth: int) -> String:
	var last := seg.right(1)
	var bare := seg.left(-1) if last in [".", "!", "?"] and seg.length() > 1 else ""
	var alts: Array = [seg, " " + seg, seg + " "]
	for alt: String in alts:
		var e := _exact_any(alt)
		if e != "":
			return e.strip_edges()
	if bare != "":
		var eb := _exact_any(bare)
		if eb != "":
			return eb if eb.right(1) in [".", "!", "?", "。", "！", "？"] else eb + ("。" if lang == "zh" and last == "." else last)
	for alt: String in alts:
		var t := _strong(alt, depth + 1)
		if t != "":
			return t.strip_edges()
	if bare != "":
		var tb := _strong(bare, depth + 1, true)
		if tb != "":
			return tb if tb.right(1) in [".", "!", "?", "。", "！", "？"] else tb + last
	return ""


## Chave exata, também a do texto que ganhou maiúscula no começo da frase.
func _exact_any(src: String) -> String:
	var hit: Variant = _exact.get(src, null)
	if hit != null:
		return hit
	var lf := src.substr(0, 1).to_lower() + src.substr(1)
	if lf != src and _exact.has(lf):
		return _cap_first(_exact[lf])
	return ""


## Molde forte que casa com o texto inteiro, sem atravessar frases.
func _strong(src: String, depth: int, closed: bool = false) -> String:
	var out := _match_patterns(src, depth, false, false, false, closed)
	var lf := src.substr(0, 1).to_lower() + src.substr(1)
	if out == "" and lf != src:
		var low := _match_patterns(lf, depth, false, false, false, closed)
		if low != "":
			out = _cap_first(low)
	return out


## Tradução de um item inteiro: chave exata ou molde forte, sem cortar em pedaços.
func _whole(src: String, depth: int) -> String:
	var e := _exact_any(src)
	return e if e != "" else _strong(src, depth)


## Junta frases que já trazem a própria pontuação ("。", "!", ".") sem repetir o ponto.
func _join_sentences(parts: PackedStringArray) -> String:
	var out := ""
	for j in parts.size():
		var p := parts[j]
		out += p
		if j == parts.size() - 1:
			break
		var last := p.right(1)
		if last in ["。", "！", "？"]:
			continue
		out += " " if last in [".", "!", "?", "…"] else ". "
	return out


func _add_pattern(src: String, dst: String, upper: bool, alt: String = "") -> void:
	var rx := "^"
	var names: Array = []
	var last := 0
	var literal_len := 0
	var lits := ""
	var raw := ""
	for m in _token_re.search_all(src):
		var lit := src.substr(last, m.get_start() - last).replace("%%", "%")
		if upper:
			lit = lit.to_upper()
		rx += _escape(lit)
		literal_len += lit.length()
		lits += " " + _whole_words(lit, last > 0, true)
		raw += lit
		var tok := m.get_string()
		names.append(tok)
		if tok.begins_with("%") and (tok.ends_with("d") or tok.ends_with("f")):
			rx += "([-+−]?[\\d.,]+)"
		elif tok in _GENDER_TOKENS:
			rx += "(\\p{L}{0,4})"
		else:
			rx += "(.*?)"
		last = m.get_end()
	var tail := src.substr(last).replace("%%", "%")
	if upper:
		tail = tail.to_upper()
	rx += _escape(tail) + "$"
	literal_len += tail.length()
	lits += " " + _whole_words(tail, last > 0, false)
	raw += tail
	# A palavra mais longa do molde é a porta de entrada; molde sem palavra não traduz nada.
	var key := ""
	for wm in _word_re.search_all(lits):
		var w := wm.get_string()
		if w.length() > key.length():
			key = w
	if key == "":
		return
	var re := RegEx.create_from_string(rx)
	if not re.is_valid():
		return
	var idx: Dictionary = _by_word_upper if upper else _by_word
	if not idx.has(key):
		idx[key] = []
	var letters := 0
	for ch in raw:
		if _is_letter(ch):
			letters += 1
	# "ord": no empate de tamanho vence o molde que veio antes no catálogo ("Desafio {c}" antes de "Desafio {w}").
	_pattern_count += 1
	idx[key].append({"re": re, "names": names, "target": dst, "len": literal_len, "weak": letters <= _WEAK_LETTERS, "ord": _pattern_count, "alt": alt, "open": tail == ""})


func _render(p: Dictionary, m: RegExMatch, depth: int) -> String:
	var names: Array = p["names"]
	var groups: Array = []
	var fem := false
	var named := false
	var hit := false
	var caps: PackedStringArray = []
	for i in names.size():
		caps.append(m.get_string(i + 1))
	# "De Rio de Janeiro, Sudeste, Arruda soma…": o molde corta na primeira vírgula; a região que
	# vem depois da cidade volta para o trecho da cidade.
	for i in names.size() - 1:
		if places.has(caps[i]) and m.get_start(i + 2) - m.get_end(i + 1) == 2 and m.subject.substr(m.get_end(i + 1), 2) == ", ":
			var c2 := caps[i + 1].find(", ")
			if c2 > 0 and regions.has(caps[i + 1].left(c2)):
				caps[i] = caps[i] + ", " + caps[i + 1].left(c2)
				caps[i + 1] = caps[i + 1].substr(c2 + 2)
	for i in names.size():
		var g := caps[i]
		if names[i] in _GENDER_TOKENS or (g.length() <= 2 and g in ["a", "o", "ã", "ão"]):
			# Marca de gênero do português ("Nascid%s", "campe{ao}"): decide o [[m|f]].
			if g in _FEM_VALUES:
				fem = true
			groups.append(g)
			continue
		if _NAME_TOKENS.has(names[i]):
			# Nome próprio: a chave do contexto dele, a do outro (cidade no lugar da palavra em
			# "{w} MMA") ou a chave exata ("Tóquio"). Nunca moldes nem pedaços: "Ferro e Fuoco"
			# não vira "Ferro and Fuoco". Sem chave, fica como está.
			named = true
			var tb := _name_word(String(_NAME_TOKENS[names[i]]), g)
			if tb != "":
				# Chave que devolve a mesma palavra ("marca|Bulldog") não conta como tradução.
				hit = hit or tb != g
				g = tb
			groups.append(g)
			continue
		if people.has(g):
			groups.append(g)
			continue
		if places.has(g):
			# Cidade que também é palavra do jogo ("Loja", "Granada"): depois de "de" ou "em" é a
			# cidade ("Vem de Loja."), e aí vale a chave "cidade|Loja".
			var ck := exact("cidade|" + g)
			var st := m.get_start(i + 1)
			if not _exact.has(g) or (ck != "" and st >= 3 and m.subject.substr(st - 3, 3).to_lower() in ["de ", "em "]):
				groups.append(ck if ck != "" else g)
				continue
		if depth < 4 and not g.is_valid_int() and _letter_re.search(g) != null:
			var tg := lookup(g, depth + 1)
			if tg != "":
				g = tg
		groups.append(g)
	var target: String = p["target"]
	if named and not hit and String(p["alt"]) != "":
		target = p["alt"]
	if target.contains("[["):
		target = _gender(target, fem)
	var out := ""
	var last := 0
	var seq := 0
	for tm in _target_re.search_all(target):
		out += target.substr(last, tm.get_start() - last)
		var tok := tm.get_string()
		var val := tok
		if tok.begins_with("%"):
			# Placeholders "%" seguem a ordem da frase original.
			while seq < names.size() and not String(names[seq]).begins_with("%"):
				seq += 1
			if seq < groups.size():
				val = groups[seq]
			seq += 1
		else:
			var inner := tok.substr(1, tok.length() - 2)
			if inner.is_valid_int():
				var idx := int(inner) - 1
				if idx >= 0 and idx < groups.size():
					val = groups[idx]
			else:
				var idx := names.find(tok)
				if idx >= 0:
					val = groups[idx]
		out += val
		last = tm.get_end()
	return (out + target.substr(last)).replace("%%", "%")


func _name_word(ctx: String, g: String) -> String:
	for c: String in [ctx, "cidade|" if ctx == "marca|" else "marca|", ""]:
		var out := exact(c + g)
		if out == "" and g == g.to_upper() and g != g.to_lower():
			out = String(_exact_upper.get((c + g).to_upper(), ""))
		if out != "":
			return out
	return ""


func _gender(text: String, fem: bool) -> String:
	var out := ""
	var last := 0
	for m in _gender_re.search_all(text):
		out += text.substr(last, m.get_start() - last) + m.get_string(2 if fem else 1)
		last = m.get_end()
	return out + text.substr(last)


## Tira do trecho fixo as palavras coladas num marcador ("Nascid" de "Nascid%s"): no texto pronto
## elas aparecem com outro final e não serviriam de porta de entrada.
static func _whole_words(lit: String, token_before: bool, token_after: bool) -> String:
	var out := lit
	if token_after and out != "" and _is_letter(out[out.length() - 1]):
		var cut := out.length()
		while cut > 0 and _is_letter(out[cut - 1]):
			cut -= 1
		out = out.substr(0, cut)
	if token_before and out != "" and _is_letter(out[0]):
		var start := 0
		while start < out.length() and _is_letter(out[start]):
			start += 1
		out = out.substr(start)
	return out


static func _is_letter(ch: String) -> bool:
	return ch.to_upper() != ch.to_lower()


static func _escape(s: String) -> String:
	var out := ""
	for ch in s:
		if "\\^$.|?*+()[]{}".contains(ch):
			out += "\\"
		out += ch
	return out


static func _cap_first(s: String) -> String:
	return s.substr(0, 1).to_upper() + s.substr(1)


static func _low_first(s: String) -> String:
	return s.substr(0, 1).to_lower() + s.substr(1)


## Acabamento do texto traduzido: concordância padrão (masculino) e ordinais do idioma
## ("3º" vira "3rd", "3.", "3e"...).
func _finish(text: String, rendered: bool) -> String:
	var out := text
	if not rendered and out.contains("[["):
		out = _gender(out, false)
	if out.contains("º") or out.contains("ª"):
		for m in _ordinal_re.search_all(out):
			out = out.replace(m.get_string(), Fmt.ordinal_in(lang, int(m.get_string(1))))
	return out
