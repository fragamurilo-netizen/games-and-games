class_name Recordes
extends RefCounted
## Recordes mundiais, dos Jogos e nacionais. Os dos Jogos são as marcas oficiais (data/recordes.json); os mundiais vêm do
## catálogo; os nacionais são os oficiais onde a tabela existe (hoje o Brasil)
## e, nos outros países, uma estimativa pela tradição na prova, que a tela marca com ~.
## O que o jogador vê cair fica guardado e passa a ser a marca a bater. Nas provas de velocidade e nos saltos horizontais,
## vento acima de 2,0 m/s dá a medalha, mas não o recorde.

const NOME := {"RM": "Recorde mundial", "RJ": "Recorde dos Jogos", "RN": "Recorde nacional"}
## Quanto o recorde de um país sem tradição fica atrás do mundial, por tipo de prova.
const FOLGA := {"race_track": 0.085, "race_pace": 0.10, "swim": 0.12, "boat_race": 0.11, "field_jump": 0.17, "field_throw": 0.30, "lifting": 0.30, "air": 0.30}

static var _d := {}


static func _oficiais() -> Dictionary:
	if _d.is_empty():
		_d = DB.read("recordes")
	return _d.get("jogos", {})


static func _guardado(tipo: String, chave: String) -> Dictionary:
	return (Save.d["marcas"].get(tipo, {}) as Dictionary).get(chave, {})


static func melhor(ev: Dictionary, a: float, b: float) -> bool:
	return a < b if bool(ev.get("menor", false)) else a > b


## Marca mundial em vigor: a do catálogo ou a que caiu no jogo.
static func mundial(ev: Dictionary) -> Dictionary:
	var id := str(ev["id"])
	var g := _guardado("RM", id)
	if not g.is_empty():
		return g
	return {"v": float(DB.rm.get(id, ev.get("rm", 0.0)))} if ev.has("rm") else {}


## Marca dos Jogos em vigor. Vazio nas provas em que não há recorde oficial, como os saltos ornamentais.
static func dos_jogos(ev: Dictionary) -> Dictionary:
	var id := str(ev["id"])
	var g := _guardado("RJ", id)
	if not g.is_empty():
		return g
	var o: Array = _oficiais().get(id, [])
	return {} if o.is_empty() else {"v": float(o[0]), "ano": int(o[1])}


static func nacional(ev: Dictionary, cod: String, catalog := false) -> Dictionary:
	if not ev.has("rm"):
		return {}
	var id := str(ev["id"])
	var g := {} if catalog else _guardado("RN", cod + "|" + id)
	if not g.is_empty():
		return g
	_oficiais()
	var o: Array = (_d.get("nacionais", {}).get(cod, {}) as Dictionary).get(id, [])
	if not o.is_empty():
		return {"v": float(o[0]), "ano": int(o[1])}
	var rm := float(DB.rm.get(id, ev["rm"]))
	var r := RandomNumberGenerator.new()
	r.seed = hash("rn|%s|%s" % [cod, id])
	var forte := clampf(DB.tradicao(ev, cod) * 0.72 + float(Person.country(cod).get("nivel", 1)) * 0.055, 0.0, 1.0)
	var atras := float(FOLGA.get(str(ev.get("script", "")), 0.12)) * clampf(1.04 - forte + r.randf_range(-0.06, 0.06), 0.03, 1.0)
	var passo := pow(10.0, -int(ev.get("dec", 2)))
	return {"v": snappedf(rm * (1.0 + atras if bool(ev.get("menor", false)) else 1.0 - atras), passo), "estimado": true}


## A carreira anterior aos Jogos deve respeitar a referência do país.
## Não se aplica a tentativas ao vivo, que podem quebrar qualquer uma das marcas.
static func past_limit(ev: Dictionary, cod: String, value: float) -> float:
	var ref := nacional(ev, cod, true)
	if ref.is_empty():
		return value
	var border := float(ref.v)
	return maxf(border,value) if ev.get("menor", false) else minf(border,value)


## Texto do recorde nacional para as telas. O til avisa que é estimativa.
static func nacional_txt(g: Node, ev: Dictionary, cod: String) -> String:
	var n := nacional(ev, cod)
	return ("~ " if n.has("estimado") else "") + str(g.mark(ev, float(n["v"])))


## Confere o resultado de uma prova. Devolve o que caiu, do menor para o maior: [{tipo, p, txt}]. vale(p) diz se a marca pode
## contar (vento). Só a melhor marca da prova leva o mundial e o dos Jogos. grava = false só consulta.
static func confere(ev: Dictionary, rows: Array, nos_jogos: bool, vale: Callable, ano: int, grava := true) -> Array:
	var out := []
	if not ev.has("rm"):
		return out
	var lider := {}
	for row: Dictionary in rows:
		if Save.valid_mark(row) and vale.call(row["p"]) and (lider.is_empty() or melhor(ev, float(row["valor"]), float(lider["valor"]))):
			lider = row
	if lider.is_empty():
		return out
	var v := float(lider["valor"])
	var novo := func(tipo: String, chave: String, row: Dictionary) -> void:
		out.append({"tipo": tipo, "p": row["p"], "txt": row["txt"]})
		if grava:
			if not Save.d["marcas"].has(tipo):
				Save.d["marcas"][tipo] = {}
			Save.d["marcas"][tipo][chave] = {"v": float(row["valor"]), "txt": str(row["txt"]), "nome": Person.full(row["p"]), "pais": str(row["p"]["pais"]), "ano": ano}
	# do menor para o maior: quem bate o mundial leva também o dos Jogos
	for row: Dictionary in rows:
		if row["p"].get("eu", false) and Save.valid_mark(row) and vale.call(row["p"]):
			var rn := nacional(ev, str(row["p"]["pais"]))
			if melhor(ev, float(row["valor"]), float(rn["v"])):
				novo.call("RN", "%s|%s" % [row["p"]["pais"], ev["id"]], row)
	if nos_jogos:
		var rj := dos_jogos(ev)
		if not rj.is_empty() and melhor(ev, v, float(rj["v"])):
			novo.call("RJ", str(ev["id"]), lider)
	var rm := mundial(ev)
	if melhor(ev, v, float(rm["v"])):
		novo.call("RM", str(ev["id"]), lider)
	return out


## Prova com as marcas em vigor, para os letreiros, a linha na piscina e as fitas no gramado.
static func vigentes(ev: Dictionary) -> Dictionary:
	if not ev.has("rm"):
		return ev
	var e := ev.duplicate()
	e["rm"] = float(mundial(ev)["v"])
	var rj := dos_jogos(ev)
	if not rj.is_empty():
		e["rj"] = float(rj["v"])
	return e


## O recorde mais alto que p bateu nesta prova: "RM", "RJ", "RN" ou "".
static func selo(quedas: Array, p: Dictionary) -> String:
	var out := ""
	for q: Dictionary in quedas:
		if is_same(q["p"], p):
			out = q["tipo"]
	return out
