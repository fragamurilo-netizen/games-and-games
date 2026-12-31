class_name Fala extends Translation
## Idiomas do jogo. O português é a fonte: o jogo escreve tudo em português e a tradução acontece na hora de mostrar.
## Os textos de Label, Button e afins passam por aqui sozinhos (TranslationServer). Desenho à mão usa Fala.t(texto).
##
## Catálogos em data/idiomas/*.json, português -> tradução. Uma chave com %s, %d ou {nome} é um molde: acha a frase pronta
## e traduz também o que foi encaixado. Na tradução os %s seguem a ordem; {1}, {2} escolhem o encaixe; [1:um|muitos] é o plural.
## Sem chave para a frase inteira, tenta por partes: linhas, frases, " · ", ": " e vírgulas.

const LINGUAS := [["pt", "Português"], ["en", "English"], ["es", "Español"]]
const CACHE_MAX := 12000

static var atual := "pt"
static var _ativa: Fala
static var faltas := {}          ## o que ninguém traduziu; só enche quando anota é true
static var anota := false

var _exato := {}                 ## chave -> tradução
var _baixa := {}                 ## chave em minúsculas -> chave
var _moldes := {}                ## começo de palavra -> [molde]
var _cache := {}
var _ing := false
static var _tok := RegEx.create_from_string("%[+0-9]*(?:\\.\\d+)?[sdf]|\\{[A-Za-z_][A-Za-z_0-9]*\\}")
static var _alvo := RegEx.create_from_string("%%|%[+0-9]*(?:\\.\\d+)?[sdf]|\\{[A-Za-z_0-9]+\\}|\\[(\\d+):([^|\\]]*)\\|([^\\]]*)\\]")
static var _pal := RegEx.create_from_string("\\p{L}+")
static var _letra := RegEx.create_from_string("\\p{L}")
static var _marca := RegEx.create_from_string("\\[/?[a-z_]+(?:=[^\\]]*)?\\]")
static var _bordas := RegEx.create_from_string("^([^\\p{L}\\d%$]*)([\\s\\S]*?)([^\\p{L}\\d%)$]*)$")
static var _qtd := RegEx.create_from_string("^([-+]?)(US\\$[ \\x{a0}])?([-+]?[\\d.,]+)[ \\x{a0}](mil|mi|bi|milhão|milhões|bilhão|bilhões)$")
static var _fecha := RegEx.create_from_string("[.!?:,;…]$")
static var _ficha := RegEx.create_from_string("^([^,.]+)(?:, de (\\p{Lu}[^,]*))?(?:, com (\\p{Lu}[^.]*))?(?<=.)$")
static var _fim_n := RegEx.create_from_string("^([^.,:]+) (\\d+)$")
static var _dia := RegEx.create_from_string("^(\\d{1,2}) (\\p{L}{3})( \\d{4})?$")
static var _par := RegEx.create_from_string("^(.+) \\(([^()]+)\\)$")
static var _dec := RegEx.create_from_string("(?<=\\d)(?:(\\.)(?=\\d{3}(?!\\d))|(,)(?=\\d))")

class Encaixe:
	var src: String
	var dst: String
	var toks: PackedStringArray
	var peso := 0
	var fraco := false
	var re: RegEx
	var re_alta: RegEx
	var posicional := false

	func casa(txt: String, alta: bool) -> RegExMatch:
		if alta:
			if re_alta == null: re_alta = RegEx.create_from_string("(?i)" + _padrao())
			return re_alta.search(txt)
		if re == null: re = RegEx.create_from_string(_padrao())
		return re.search(txt)

	func _padrao() -> String:
		var s := "^"; var fim := 0
		for m in Fala._tok.search_all(src):
			s += _seguro(src.substr(fim, m.get_start() - fim)); fim = m.get_end()
			var k := m.get_string()
			s += "([\\s\\S]*?)" if k.ends_with("s") else ("([-+]?\\d+)" if k.ends_with("d") else ("([-+]?\\d+[.,]\\d+)" if k.ends_with("f") else "([\\s\\S]+?)"))
		return s + _seguro(src.substr(fim)) + "$"

	func _seguro(t: String) -> String:
		var s := ""
		for c in t.replace("%%", "%"): s += ("\\" + c) if c in "\\^$.|?*+()[]{}/-" else c
		return s


static func inicia(lingua: String) -> void:
	if not LINGUAS.any(func(l): return l[0] == lingua): lingua = "en"
	if lingua == atual and (_ativa != null or lingua == "pt"): return
	if _ativa: TranslationServer.remove_translation(_ativa)
	_ativa = null; atual = lingua
	if lingua != "pt":
		_ativa = Fala.new(); _ativa.locale = lingua; _ativa._ing = lingua == "en"
		_ativa._carrega(JSON.parse_string(FileAccess.get_file_as_string("res://data/idiomas/%s.json" % lingua)))
		TranslationServer.add_translation(_ativa)
	TranslationServer.set_locale("pt_BR" if lingua == "pt" else lingua)

static func do_aparelho() -> String:
	var l := OS.get_locale_language()
	return l if l in ["pt", "es"] else "en"

static func t(txt: String) -> String:
	return txt if _ativa == null else _ativa._diz(txt)

## Só o texto exato, sem anotar nem guardar: serve às linhas de execução que desenham capas e letreiros.
static func arte(txt: String) -> String:
	if _ativa == null: return txt
	var k = _ativa._baixa.get(txt.to_lower())
	if k == null: return txt
	return _ativa._exato[k].to_upper() if txt == txt.to_upper() else String(_ativa._exato[k])

## Filme de verdade aparece com o título original fora do português.
static func filmes(lista: Array) -> void:
	if _ativa == null: return
	for x in lista:
		if x[2] == "" or x[1] == "" or _ativa._exato.has(x[1]): continue
		_ativa._exato[x[1]] = x[2]
		var b: String = x[1].to_lower()
		if not _ativa._baixa.has(b): _ativa._baixa[b] = x[1]

func _get_message(src: StringName, _ctx: StringName) -> StringName:
	return StringName(_diz(String(src)))


func _carrega(d: Dictionary) -> void:
	var conta := {}; var fila := []
	# Começo ou fim de frase guardado sozinho ("Respostas até "): vale também colado ao resto, como molde.
	for k: String in d.keys():
		if d[k] == "" or k.length() < 7 or _tok.search(k) != null: continue
		if k.ends_with(" ") and not k.begins_with(" ") and d[k].ends_with(" ") and not d.has(k + "%s"): d[k + "%s"] = d[k] + "%s"
	for k: String in d:
		if d[k] == "": continue
		if _tok.search(k) == null:
			_exato[k] = d[k]
			var b := k.to_lower()
			if not _baixa.has(b) or k != b: _baixa[b] = k
			continue
		_exato[k] = d[k]
		var chaves := _raizes(k)
		if chaves.is_empty(): continue
		for c in chaves: conta[c] = conta.get(c, 0) + 1
		fila.append([k, chaves])
	for x in fila:
		var melhor: String = x[1][0]
		for c in x[1]: if conta[c] < conta[melhor]: melhor = c
		var m := Encaixe.new(); m.src = x[0]; m.dst = d[x[0]]
		for t_ in _tok.search_all(m.src): m.toks.append(t_.get_string())
		m.peso = _tok.sub(m.src, "", true).length()
		m.fraco = _pal.search_all(_tok.sub(m.src, " ", true)).reduce(func(a, p): return a + p.get_string().length(), 0) <= 3
		m.posicional = RegEx.create_from_string("\\{\\d+\\}|\\[\\d+:").search(m.dst) != null
		if not _moldes.has(melhor): _moldes[melhor] = []
		_moldes[melhor].append(m)
	for c in _moldes: _moldes[c].sort_custom(func(a, b): return a.peso > b.peso)

## Começos de palavra que toda frase desse molde tem. Palavra grudada num encaixe só serve se o começo for dela.
func _raizes(k: String) -> Array:
	var v := []; var fim := 0; var trechos := []
	for m in _tok.search_all(k): trechos.append([k.substr(fim, m.get_start() - fim), fim > 0, true]); fim = m.get_end()
	trechos.append([k.substr(fim), fim > 0, false])
	for x in trechos:
		for p in _pal.search_all(x[0]):
			if x[1] and p.get_start() == 0: continue
			var w := p.get_string().to_lower()
			if x[2] and p.get_end() == String(x[0]).length() and w.length() < 4: continue
			v.append(w.left(4))
	return v


func _diz(txt: String) -> String:
	if txt == "": return txt
	var r = _cache.get(txt)
	if r != null: return r
	var s := _traduz(txt, 0)
	if s == "" and _letra.search(txt) == null: s = _numeros(txt)
	if s == "":
		s = _numeros(txt)
		if anota: faltas[txt] = int(faltas.get(txt, 0)) + 1
	if _cache.size() > CACHE_MAX: _cache.clear()
	_cache[txt] = s
	return s

## "" quando ninguém soube traduzir nada.
func _traduz(txt: String, fundo: int) -> String:
	if fundo > 6: return ""
	var q := _qtd.search(txt)
	if q: return _quanto(q)
	q = _dia.search(txt)
	if q and _exato.has(q.get_string(2).to_lower()):
		var mes: String = _exato[q.get_string(2).to_lower()]
		if q.get_string(2) == q.get_string(2).to_upper(): mes = mes.to_upper()
		return ("%s %s%s" % [mes, q.get_string(1), "," + q.get_string(3) if q.get_string(3) else ""]) if _ing else "%s %s%s" % [q.get_string(1), mes, q.get_string(3)]
	var s := _inteira(txt, fundo)
	if s != "": return s
	if _letra.search(txt) == null: return ""
	if txt.length() > 8 and " " in txt and _fecha.search(txt) == null:      # manchete: a frase sem o ponto do fim
		s = _inteira(txt + ".", fundo)
		if s != "": return s.trim_suffix(".")
	if "[" in txt and _marca.search(txt): return _em_partes_re(txt, _marca, fundo)
	# pontas: espaço, sinais, pontuação
	var b := _bordas.search(txt)
	if b and (b.get_string(1) != "" or b.get_string(3) != "") and b.get_string(2) != "":
		s = _inteira(b.get_string(2), fundo)
		if s != "": return b.get_string(1) + s + b.get_string(3)
	q = _par.search(txt)
	if q:
		var x := _traduz(q.get_string(1), fundo + 1); var y := _traduz(q.get_string(2), fundo + 1)
		if x != "" or y != "": return "%s (%s)" % [x if x != "" else q.get_string(1), y if y != "" else _numeros(q.get_string(2))]
	q = _fim_n.search(txt)
	if q:
		s = _traduz(q.get_string(1), fundo + 1)
		if s != "": return s + " " + q.get_string(2)
	s = _obra(txt, fundo)
	if s != "": return s
	s = _colado(txt)
	if s != "": return s
	var em := txt.rfind(", em ")       # "Personagem, em Título": os dois podem ser nomes que ficam como estão
	if em > 0 and txt.substr(em + 5, 1) != txt.substr(em + 5, 1).to_lower():
		var x := _traduz(txt.left(em), fundo + 1); var y := _traduz(txt.substr(em + 5), fundo + 1)
		return (x if x != "" else txt.left(em)) + (", in " if _ing else ", en ") + (y if y != "" else txt.substr(em + 5))
	for corte in ["\n", ". ", "! ", "? ", " · ", "  ", " | ", ": ", " — ", "; ", ", "]:
		if corte in txt.strip_edges():
			s = _em_partes(txt, corte, fundo)
			if s != "": return s
	for c in [[" e ", " and ", " y "], [" ou ", " or ", " o "]]:
		if not c[0] in txt: continue
		var i := txt.rfind(c[0]); var x := _traduz(txt.left(i), fundo + 1); var y := _traduz(txt.substr(i + c[0].length()), fundo + 1)
		if x != "" and y != "": return x + (c[1] if _ing else c[2]) + y
	return _por_molde(txt, true, fundo)

## "Título, de Fulana, com Beltrano": o título e os nomes ficam.
func _obra(txt: String, fundo: int) -> String:
	var q := _ficha.search(txt)
	if q == null or q.get_string(2) + q.get_string(3) == "": return ""
	var t_ := _traduz(q.get_string(1), fundo + 1)
	var s := t_ if t_ != "" else q.get_string(1)
	if q.get_string(2) != "": s += (", by " if _ing else ", de ") + q.get_string(2)
	if q.get_string(3) != "": s += (", with " if _ing else ", con ") + q.get_string(3).replace(" e ", " and " if _ing else " y ")
	return s

## Premissa: "protagonista" + "gatilho" + " e " + "objetivo", cada pedaço com a sua chave.
func _colado(txt: String) -> String:
	var ponto := "." if txt.ends_with(".") else ""
	var c := txt.trim_suffix(".")
	var i := c.rfind(" e ")
	while i > 0:
		var fim = _baixa.get(c.substr(i + 3).to_lower())
		if fim != null:
			var esq := c.left(i)
			var j := esq.find(" ")
			while j > 0:
				var a = _baixa.get(esq.left(j).to_lower()); var b = _baixa.get(esq.substr(j + 1).to_lower())
				if a != null and b != null:
					var s := "%s %s%s%s%s" % [_exato[a], _exato[b], " and " if _ing else " y ", _exato[fim], ponto]
					return _grande(s) if c.left(1) == c.left(1).to_upper() else s
				j = esq.find(" ", j + 1)
		i = c.rfind(" e ", i - 1)
	return ""

func _inteira(txt: String, fundo: int) -> String:
	var r = _exato.get(txt)
	if r != null: return r
	var k = _baixa.get(txt.to_lower())
	var alta := txt.length() > 1 and txt == txt.to_upper() and _letra.search(txt) != null
	if k != null:
		r = _exato[k]
		if alta: return String(r).to_upper()
		if txt.left(1) != txt.left(1).to_upper() and String(k).left(1) == String(k).left(1).to_upper(): return _miuda(r)
		return _grande(r) if txt.left(1) == txt.left(1).to_upper() else r
	return _por_molde(txt, false, fundo)

## Do molde mais comprido ao mais curto. Os fracos ("%s de %s") ficam para o fim e só valem se tudo o que encaixou tiver tradução.
func _por_molde(txt: String, fracos: bool, fundo: int) -> String:
	var alta := txt.length() > 1 and txt == txt.to_upper() and _letra.search(txt) != null
	var vistos := {}; var cand := []
	for p in _pal.search_all(txt):
		var w := p.get_string().to_lower().left(4)
		if vistos.has(w): continue
		vistos[w] = true
		if _moldes.has(w): cand.append_array(_moldes[w])
	if cand.is_empty(): return ""
	if vistos.size() > 1: cand.sort_custom(func(a, b): return a.peso > b.peso)
	for m: Encaixe in cand:
		if m.fraco != fracos or m.peso > txt.length() + 2: continue
		if "·" in txt and m.src.count("·") < txt.count("·"): continue      # lista com pontos: cada pedaço por si
		var x: RegExMatch = m.casa(txt, false)
		if x == null and alta: x = m.casa(txt, true)
		if x == null: continue
		var s := _monta(m, x, alta, fundo)
		if s != "": return s
	return ""

func _monta(m: Encaixe, x: RegExMatch, alta: bool, fundo: int) -> String:
	var g := PackedStringArray()
	for i in m.toks.size():
		var v := x.get_string(i + 1)
		if v != "":
			if _letra.search(v) == null or (v == v.to_upper() and v.length() < 18 and v.right(1).is_valid_int()): v = _numeros(v)      # número ou valor, como US$ 3.240
			else:
				var s := _traduz(v, fundo + 1)
				if s != "": v = s
				elif m.fraco: return ""
				elif anota and fundo == 0: faltas["  <" + v + ">"] = int(faltas.get("  <" + v + ">", 0)) + 1
		g.append(v)
	var s := ""; var fim := 0; var n := 0
	for a in _alvo.search_all(m.dst):
		s += m.dst.substr(fim, a.get_start() - fim); fim = a.get_end()
		var k := a.get_string()
		if k == "%%": s += "%"
		elif k.begins_with("["):
			var j := int(a.get_string(1)) - 1
			s += a.get_string(2) if j < g.size() and x.get_string(j + 1).strip_edges() in ["1", "+1"] else a.get_string(3)
		elif k.begins_with("%"):
			while n < m.toks.size() and not m.toks[n].begins_with("%"): n += 1
			if n < g.size(): s += g[n]
			n += 1
		elif k.substr(1, k.length() - 2).is_valid_int():
			var j := int(k.substr(1, k.length() - 2)) - 1
			# a posição conta só os encaixes de %
			var q := 0
			for i in m.toks.size():
				if m.toks[i].begins_with("%"):
					if q == j: s += g[i]; break
					q += 1
		else:
			var i: int = m.toks.find(k)
			s += g[i] if i >= 0 else ""
	s += m.dst.substr(fim)
	return s.to_upper() if alta else s

func _em_partes(txt: String, corte: String, fundo: int) -> String:
	var v := PackedStringArray(); var algum := false; var partes := txt.split(corte)
	for i in partes.size():
		var p: String = partes[i]
		# devolve o ponto à frase, para achar a chave inteira
		var ponto := corte.strip_edges() if corte in [". ", "! ", "? "] and i < partes.size() - 1 else ""
		var s := _traduz(p + ponto, fundo + 1) if p != "" else ""
		if s != "": algum = true
		elif _letra.search(p) == null: s = _numeros(p) + ponto
		else:
			if corte == ", " and p.strip_edges() != "" and p.strip_edges()[0] != p.strip_edges()[0].to_upper(): return ""    # meia frase em cada língua é pior que uma só
			s = _numeros(p) + ponto
			if anota and fundo == 0: faltas["  <" + p + ponto + ">"] = 1
		v.append(s)
	if not algum: return ""
	return (" " if corte in [". ", "! ", "? "] else corte).join(v)

func _em_partes_re(txt: String, re: RegEx, fundo: int) -> String:
	var s := ""; var fim := 0; var algum := false
	for m in re.search_all(txt):
		var p := txt.substr(fim, m.get_start() - fim); var r := _traduz(p, fundo + 1) if p != "" else ""
		algum = algum or r != ""; s += (r if r != "" else p) + m.get_string(); fim = m.get_end()
	var q := txt.substr(fim); var z := _traduz(q, fundo + 1) if q != "" else ""
	return s + (z if z != "" else q) if algum or z != "" else ""

## "1.234,5" vira "1,234.5" em inglês.
func _numeros(v: String) -> String:
	if not _ing or not ("," in v or "." in v): return v
	var s := v
	for m in _dec.search_all(v): s[m.get_start()] = "," if m.get_string() == "." else "."
	return s

func _quanto(q: RegExMatch) -> String:
	var u: Array = {"mil": ["K", " mil"], "mi": ["M", " M"], "bi": ["B", " mil M"], "milhão": [" million", " millón"], "milhões": [" million", " millones"], "bilhão": [" billion", " mil millones"], "bilhões": [" billion", " mil millones"]}[q.get_string(4)]
	return q.get_string(1) + q.get_string(2) + _numeros(q.get_string(3)) + u[0 if _ing else 1]

func _miuda(s: String) -> String:
	return s if s.length() > 1 and s[1] == s[1].to_upper() and s[1] != s[1].to_lower() or s.begins_with("I ") or s.begins_with("I'") else s.left(1).to_lower() + s.substr(1)

func _grande(s: String) -> String:
	return s.left(1).to_upper() + s.substr(1)


## O logo com a frase no idioma do jogo.
static func logo() -> Texture2D: return load("res://assets/marca/logo%s.png" % ("" if atual == "pt" else "." + atual))


## A pintura com as palavras escritas no idioma do jogo, quando ela tem palavras.
static func pintura(base: String) -> String:
	var arq := base + "." + atual + ".cena"
	return arq if atual != "pt" and FileAccess.file_exists(arq) else base + ".cena"
