class_name DesignSpec
extends RefCounted
## A ficha de um tipo de criação da Oficina: cada campo diz o nome, o tipo e os limites. A mesma ficha limpa o
## que vem de fora (arquivo, código, pacote), monta as linhas do editor e sorteia uma criação nova. Nada que
## não esteja na ficha passa.
##
## Campo: {k, nome, tipo, ini, grupo, dica, ...}
##   num    min, max, passo   número
##   lista  ops [[valor, nome]]   uma opção
##   varios ops [[valor, nome]]   várias opções; `menos` é o mínimo de ligadas
##   cor    "#rrggbb"
##   chave  verdadeiro ou falso
##   texto  max (letras)
##   imagem o resumo de uma imagem da Oficina (WorkshopImages)
##   musica [nome, artista, número da faixa, batidas por minuto]
##   itens  uma lista de peças, cada uma com a ficha que `ficha` (peça -> campos) devolve; `novos` são as que
##          dá para criar [[peça, nome]], `rotulo` (peça -> texto) é o nome na lista e `max` é quantas cabem
##   gente  o número de uma pessoa de um banco de rostos (`banco`); -1 quando `vazio` tem um nome para "ninguém"
##   pronto um punhado de números que só a conta de quem criou entende; `limpa` confere e devolve só o que serve
##
## `so` = [[campo, valores], ...]: a linha só aparece no editor quando todos estes campos têm um destes valores.
## `mostra` (ficha -> sim ou não) é a mesma coisa para regras que não cabem numa lista.
## `sempre`: o valor vai na criação mesmo igual ao de partida. `solto`: a linha some com a criação num atleta.
## `retrato`: a grade da lista mostra o próprio rosto em cada opção (PortraitPad).
## `nome_f`: o nome da linha quando o atleta é mulher.

const Names := preload("res://scripts/systems/career_edit.gd")


static func num(k: String, title: String, low: float, high: float, start: float, group := "", hint := "", step := 0.0) -> Dictionary:
	return {"k": k, "nome": title, "tipo": "num", "min": low, "max": high, "ini": start, "passo": step, "grupo": group, "dica": hint}


static func pick(k: String, title: String, options: Array, start: Variant, group := "", hint := "") -> Dictionary:
	return {"k": k, "nome": title, "tipo": "lista", "ops": options, "ini": start, "grupo": group, "dica": hint}


static func some(k: String, title: String, options: Array, start: Array, least := 1, group := "", hint := "") -> Dictionary:
	return {"k": k, "nome": title, "tipo": "varios", "ops": options, "ini": start, "menos": least, "grupo": group, "dica": hint}


static func tint(k: String, title: String, start: String, group := "", hint := "") -> Dictionary:
	return {"k": k, "nome": title, "tipo": "cor", "ini": start, "grupo": group, "dica": hint}


static func flag(k: String, title: String, start: bool, group := "", hint := "") -> Dictionary:
	return {"k": k, "nome": title, "tipo": "chave", "ini": start, "grupo": group, "dica": hint}


static func words(k: String, title: String, limit: int, group := "", hint := "") -> Dictionary:
	return {"k": k, "nome": title, "tipo": "texto", "max": limit, "ini": "", "grupo": group, "dica": hint}


## O número da régua sai na medida de verdade (18 cm, 45°) em vez de contar a partir do padrão.
static func measured(f: Dictionary, unit := "", times := 1.0, decimals := 0) -> Dictionary:
	f["unidade"] = unit
	f["vezes"] = times
	if decimals > 0:
		f["casas"] = decimals
	return f


static func image(k: String, title: String, group := "", hint := "") -> Dictionary:
	return {"k": k, "nome": title, "tipo": "imagem", "ini": "", "grupo": group, "dica": hint}


## A música de entrada: [nome, artista, número da faixa, batidas por minuto], ou [] para deixar a do atleta.
static func song(k: String, title: String, group := "", hint := "") -> Dictionary:
	return {"k": k, "nome": title, "tipo": "musica", "ini": [], "grupo": group, "dica": hint}


static func person(k: String, title: String, bank: String, count: Callable, start: int, group := "", hint := "") -> Dictionary:
	return {"k": k, "nome": title, "tipo": "gente", "banco": bank, "quantos": count, "ini": start, "grupo": group, "dica": hint}


static func sealed(k: String, check: Callable, group := "") -> Dictionary:
	return {"k": k, "nome": "", "tipo": "pronto", "limpa": check, "ini": {}, "grupo": group, "dica": "", "fixo": true}


## Uma criação inteira de outro tipo dentro desta (o logo de uma liga): a linha abre o editor dela por cima deste.
static func made(k: String, title: String, kind: String, group := "") -> Dictionary:
	return sealed(k, Workshop.book(kind).clean, group).merged({"nome": title, "fixo": false, "criar": kind}, true)


## As linhas com o nome que vale para este atleta.
static func worded(fields: Array, fem: bool) -> Array:
	return fields.map(func(f: Dictionary) -> Dictionary: return f.merged({"nome": f.nome_f}, true) if fem and f.has("nome_f") else f)


## O valor fica escrito na criação mesmo quando é o de partida.
static func always(f: Dictionary) -> Dictionary:
	f["sempre"] = true
	return f


static func items(k: String, title: String, most: int, fresh: Array, sheet: Callable, label: Callable, group := "", hint := "") -> Dictionary:
	return {"k": k, "nome": title, "tipo": "itens", "max": most, "novos": fresh, "ficha": sheet, "rotulo": label, "ini": [], "grupo": group, "dica": hint}


## O campo `f` só aparece quando `k` vale um de `values`. Chamar de novo soma outra condição.
static func when(f: Dictionary, k: String, values: Array) -> Dictionary:
	f["so"] = f.get("so", []) + [[k, values]]
	return f


## O campo só aparece quando `test` (a ficha -> sim ou não) deixa: para regras que não são uma lista de valores.
static func seen(f: Dictionary, test: Callable) -> Dictionary:
	f["mostra"] = test
	return f


## As opções são criações da Oficina: [id, nome].
static func creation(k: String, title: String, kind: String, group := "") -> Dictionary:
	var f := pick(k, title, Workshop.options(kind, "Do jogo"), "", group)
	f["criacao"] = true
	return f


## A linha some quando a criação está num atleta: quem decide é ele.
static func loose(f: Dictionary) -> Dictionary:
	f["solto"] = true
	return f


static func visible(f: Dictionary, data: Dictionary) -> bool:
	if f.has("mostra") and not (f.mostra as Callable).call(data):
		return false
	for rule: Array in f.get("so", []):
		if not (rule[1] as Array).any(func(v: Variant) -> bool: return same(v, data.get(rule[0]))):
			return false
	return true


## Os grupos da ficha. Com `data`, só os que têm alguma linha para mostrar.
static func groups(fields: Array, data: Dictionary = {}) -> Array[String]:
	var out: Array[String] = []
	for f: Dictionary in fields:
		if String(f.grupo) not in out and (data.is_empty() or not bool(f.get("fixo", false)) and visible(f, data)):
			out.append(String(f.grupo))
	return out


static func field(fields: Array, k: String) -> Dictionary:
	for f: Dictionary in fields:
		if f.k == k:
			return f
	return {}


## O valor de um campo dentro das regras, ou nulo quando não serve. O JSON devolve inteiro como decimal: a
## lista compara o número, não o tipo.
static func value(f: Dictionary, v: Variant) -> Variant:
	match String(f.tipo):
		"num":
			if typeof(v) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(v)):
				return null
			var x := clampf(float(v), f.min, f.max)
			return snappedf(x, f.passo if float(f.passo) > 0.0 else 0.001)
		"lista":
			for op: Array in f.ops:
				if same(op[0], v):
					return op[0]
			# O pacote de onde ela vem pode ainda estar sendo lido, ou não estar instalado: aí vale o que o jogo faz.
			return v if f.get("criacao", false) and v is String and v.length() < 80 and v.get_slice(":", 0) in ["meu", "pacote", "jogo"] and Names._text_ok(v) else null
		"varios":
			if not v is Array:
				return null
			var on := []
			for op: Array in f.ops:
				if (v as Array).any(func(it: Variant) -> bool: return same(op[0], it)):
					on.append(op[0])
			return on if on.size() >= int(f.menos) else null
		"cor":
			return hex(v)
		"chave":
			return v if v is bool else null
		"gente":
			if typeof(v) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(v)):
				return null
			var who := int(v)
			return who if who >= (-1 if f.has("vazio") else 0) and who < int((f.quantos as Callable).call()) else null
		"texto":
			if not v is String:
				return null
			var s: String = (v as String).strip_edges()
			return s if s.length() <= int(f.max) and Names._text_ok(s) else null
		"imagem":
			return v if v is String and (v == "" or (v as String).length() == 20 and (v as String).is_valid_hex_number()) else null
		"musica":
			if not v is Array or (v as Array).size() not in [0, 4]:
				return null
			if (v as Array).is_empty():
				return []
			if not v[0] is String or not v[1] is String or typeof(v[2]) not in [TYPE_INT, TYPE_FLOAT] or typeof(v[3]) not in [TYPE_INT, TYPE_FLOAT]:
				return null
			var name_ := String(v[0]).strip_edges().left(80)
			var by := String(v[1]).strip_edges().left(60)
			return [name_, by, clampi(int(v[2]), 0, 9_999_999_999), clampi(int(v[3]), 0, 260)] if name_ != "" and Names._text_ok(name_) and Names._text_ok(by) else null
		"pronto":
			return (f.limpa as Callable).call(v) if v is Dictionary else null
		"itens":
			if not v is Array:
				return null
			var list := []
			for raw: Variant in v:
				var it := piece(f, raw)
				if not it.is_empty() and list.size() < int(f.max):
					list.append(it)
			return list
	return null


## Uma peça de um campo de itens, inteira e dentro das regras. {} quando não é nada que a ficha conheça.
static func piece(f: Dictionary, raw: Variant) -> Dictionary:
	if not raw is Dictionary:
		return {}
	var sheet: Array = (f.ficha as Callable).call(raw)
	return full(sheet, raw) if not sheet.is_empty() else {}


static func same(a: Variant, b: Variant) -> bool:
	var numbers := [TYPE_INT, TYPE_FLOAT]
	if typeof(a) in numbers and typeof(b) in numbers:
		return is_equal_approx(float(a), float(b))
	return typeof(a) == typeof(b) and a == b


## "#rrggbb" ou nulo. Aceita com e sem cerquilha; a transparência cai.
static func hex(v: Variant) -> Variant:
	if not v is String or not Color.html_is_valid(v):
		return null
	return "#" + Color(String(v)).to_html(false)


static func defaults(fields: Array) -> Dictionary:
	var out := {}
	for f: Dictionary in fields:
		out[f.k] = f.ini.duplicate() if f.ini is Array or f.ini is Dictionary else f.ini
	return out


## Só os campos da ficha que vieram com valor bom.
static func clean(fields: Array, raw: Variant) -> Dictionary:
	var out := {}
	if not raw is Dictionary:
		return out
	for f: Dictionary in fields:
		if (raw as Dictionary).has(f.k):
			var v: Variant = value(f, raw[f.k])
			if v != null:
				out[f.k] = v
	return out


## A ficha inteira: o que veio, e o valor de partida no resto.
static func full(fields: Array, raw: Variant) -> Dictionary:
	return defaults(fields).merged(clean(fields, raw), true)


## Só o que foi mudado: é o que se grava e o que vai no código de compartilhar.
static func trim(fields: Array, raw: Variant) -> Dictionary:
	var out := clean(fields, raw)
	for f: Dictionary in fields:
		if out.has(f.k) and (f.tipo == "pronto" or not bool(f.get("fixo", false))) and not bool(f.get("sempre", false)) and (out[f.k] == f.ini if out[f.k] is Array else same(out[f.k], f.ini)):
			out.erase(f.k)
		elif out.has(f.k) and f.tipo == "itens":
			out[f.k] = (out[f.k] as Array).map(func(it: Dictionary) -> Dictionary: return trim((f.ficha as Callable).call(it), it))
	return out


## Uma criação nova ao acaso. O número cai mais perto do valor de partida que das pontas, para quase todo
## sorteio prestar. `keep` são os campos que ficam como estão.
static func random(fields: Array, rng: RandomNumberGenerator, now: Dictionary, keep: Array = []) -> Dictionary:
	var out := now.duplicate(true)
	for f: Dictionary in fields:
		if f.k in keep or bool(f.get("fixo", false)) or not visible(f, out):
			continue
		match String(f.tipo):
			"num":
				var side := rng.randf() < (float(f.max) - float(f.ini)) / maxf(0.0001, float(f.max) - float(f.min))
				var reach := pow(rng.randf(), 2.0)
				out[f.k] = value(f, lerpf(f.ini, f.max if side else f.min, reach))
			"lista":
				out[f.k] = f.ops[rng.randi() % (f.ops as Array).size()][0]
			"varios":
				var on: Array = (f.ops as Array).filter(func(_op: Array) -> bool: return rng.randf() < 0.55).map(func(op: Array) -> Variant: return op[0])
				out[f.k] = on if on.size() >= int(f.menos) else f.ini
			"cor":
				out[f.k] = "#" + Color.from_hsv(rng.randf(), rng.randf_range(0.1, 0.9), rng.randf_range(0.15, 0.95)).to_html(false)
			"chave":
				out[f.k] = rng.randf() < 0.5
	return out


## Nome da opção que está valendo, já no idioma do jogo.
## Uma palavra das fichas no idioma do jogo. Muitas têm outro sentido no resto dele: "Placar" aqui é o relógio da
## luta, não a papeleta; "Faixa" é uma listra, não o degrau da divisão. Por isso o contexto.
## Nas opções com retrato (olhos, nariz, cabelo) vale antes o sentido que a palavra tem no rosto.
static func word(text: String, face := false) -> String:
	var own := I18n.ctx("visual" if face else "oficina", text)
	return own if own != text or face else I18n.tc("visual", text)


static func shown(f: Dictionary, v: Variant) -> String:
	match String(f.tipo):
		"lista":
			for op: Array in f.ops:
				if same(op[0], v):
					return I18n.tc("tinta", String(op[1])) if f.has("tinta") else word(String(op[1]), f.has("retrato"))
		"varios":
			return "%d/%d" % [(v as Array).size(), (f.ops as Array).size()]
		"chave":
			return I18n.t("Ligado") if v else I18n.t("Desligado")
		"texto", "cor":
			return String(v)
		"pronto":
			return I18n.t("Editar") if v is Dictionary and not (v as Dictionary).is_empty() else I18n.t("Criar")
		"imagem":
			return I18n.t("Trocar") if String(v) != "" else I18n.t("Escolher")
		"musica":
			return String(v[0]) if (v as Array).size() == 4 else I18n.t("Do atleta")
		"itens":
			return "%d/%d" % [(v as Array).size(), int(f.max)]
		"gente":
			return I18n.t(String(f.get("vazio", ""))) if int(v) < 0 else ""
		"num":
			return number(f, float(v))
	return ""


## Sem unidade para decorar: o meio da régua é o padrão do jogo, e o número diz quanto se andou dele.
static func number(f: Dictionary, v: float) -> String:
	if f.has("unidade"):
		var real := v * float(f.get("vezes", 1.0))
		if f.has("casas"):
			var words := ("%." + str(int(f.casas)) + "f") % real
			return (words if I18n.lang == "en" else words.replace(".", ",")) + String(f.unidade)
		return "%d%s" % [roundi(real), f.unidade]
	var k := 0.0
	if v > float(f.ini):
		k = (v - float(f.ini)) / maxf(0.0001, float(f.max) - float(f.ini))
	elif v < float(f.ini):
		k = (v - float(f.ini)) / maxf(0.0001, float(f.ini) - float(f.min))
	var n := roundi(k * 100.0)
	return "%+d" % n if n != 0 else "0"
