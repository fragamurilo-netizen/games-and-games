class_name Circuito
extends RefCounted
## Temporada: catorze etapas pelo mundo. Homens e mulheres em chave de 16 (primeira fase com baterias de
## quatro, quartas, semi e final), completada com convidados. Quem não está na água tem a bateria simulada pelos atributos.

const PONTOS := {"campeao": 10000, "final": 7800, "semi": 6085, "quartas": 4745, "primeira": 3320}
const PREMIO := {"campeao": 20000, "final": 11000, "semi": 7000, "quartas": 4000, "primeira": 1500}
const FASES := {"primeira": "Primeira fase", "quartas": "Quartas de final", "semi": "Semifinal", "final": "Final"}
## Quatro convidados homens e, a partir de CONVIDADAS, as mulheres.
const CONVIDADAS := 4
const CONVIDADOS := [["Kai Nakoa", "florence", "HAV"], ["Rafa Tostes", "pupo", "BRA"], ["Manu Teihotu", "vaast", "FRA"], ["Dylan Mabry", "colapinto", "EUA"],
	["Leilani Makoa", "sakura", "HAV"], ["Inês Varela", "luana", "POR"], ["Maeva Tehani", "bryan", "FRA"]]

static func t() -> Dictionary:
	return Perfil.d["temporada"]


static func ativa() -> bool:
	return not (Perfil.d["temporada"] as Dictionary).is_empty()


static func ficha(id: String) -> Dictionary:
	if id == "eu":
		return Perfil.ficha(str(t().get("surfista", "")))
	if id.begins_with("conv"):
		var c: Array = CONVIDADOS[int(id.substr(4))]
		var f := Dados.surfista(c[1]).duplicate(true)
		f["id"] = id; f["nome"] = c[0]; f["pais"] = c[2]
		for k: String in f["atributos"]:
			f["atributos"][k] = float(f["atributos"][k]) * 0.94
		f["corpo"]["musculo"] = float(f["corpo"].get("musculo", 0.6)) - 0.08
		f["rosto"]["queixo"] = -float(f["rosto"].get("queixo", 0.2))
		f["cabelo_cor"] = "#2a1a10"
		return f
	return Dados.surfista(id)


static func nova(surfista: String) -> void:
	var f := Perfil.ficha(surfista)
	var sexo := str(f.get("sexo", "m"))
	var ids: Array = ["eu"]
	for s: Dictionary in Dados.surfistas:
		if s["sexo"] == sexo and s["id"] != surfista:
			ids.append(s["id"])
	var i := 0 if sexo == "m" else CONVIDADAS
	while ids.size() < 16:
		ids.append("conv%d" % i)
		i += 1
	ids = ids.slice(0, 16)
	var pt := {}
	for id: String in ids:
		pt[id] = 0
	Perfil.d["temporada"] = {"ano": 2027 + (Perfil.d["titulos"] as Array).size(), "surfista": surfista, "sexo": sexo, "etapa": 0, "ids": ids, "pontos": pt, "vitorias": {}, "chave": {}, "resultados": []}
	abrir_etapa()
	Perfil.salvar()


static func pico() -> Dictionary:
	return Dados.picos[mini(int(t()["etapa"]), Dados.picos.size() - 1)]


## O mar de cada etapa muda de um ano para o outro, mas é o mesmo em todas as fases do dia.
static func cond() -> Dictionary:
	var r := RandomNumberGenerator.new()
	r.seed = hash("%d-%d" % [int(t()["ano"]), int(t()["etapa"])])
	var p := pico()
	var fase := str(t()["chave"].get("fase", "primeira"))
	return {"altura": float(p["altura"]) * r.randf_range(0.82, 1.18), "periodo": float(p["periodo"]) + r.randf_range(-1.0, 1.5), "vento": float(p.get("vento", 3)) + r.randf_range(-2.5, 2.0),
		"chuva": r.randf_range(0.35, 0.95) if r.randf() < 0.18 else 0.0, "hora": {"primeira": 7.6, "quartas": 9.8, "semi": 14.0, "final": 16.4}.get(fase, 10.0) + r.randf_range(-0.3, 0.3), "festa": true, "semente": r.randi() % 900}


static func forca(id: String) -> float:
	var a: Dictionary = ficha(id).get("atributos", {})
	var p := pico()
	var oco := clampf((float(p.get("tipo", 1.8)) - 1.2) / 1.4, 0.0, 1.0)
	return float(a.get("tubo", 0.8)) * (0.25 + 0.45 * oco) + float(a.get("curva", 0.8)) * 0.35 + float(a.get("aereo", 0.8)) * (0.30 - 0.22 * oco) + float(a.get("velocidade", 0.8)) * 0.10


static func simula(id: String, r: RandomNumberGenerator) -> float:
	var f := forca(id)
	var n := []
	for k in 5:
		n.append(clampf(r.randfn(4.2 + (f - 0.8) * 16.0, 1.9), 0.3, 9.9))
	n.sort()
	return snappedf(n[4] + n[3], 0.01)


static func abrir_etapa() -> void:
	var tt := t()
	var ids: Array = (tt["ids"] as Array).duplicate()
	# cabeças de chave pelo ranking; no começo, pela força
	ids.sort_custom(func(a: String, b: String) -> bool: return float(tt["pontos"][a]) + forca(a) > float(tt["pontos"][b]) + forca(b))
	if ids.size() >= 16:
		var h := [[], [], [], []]
		for i in 16:
			var q := i % 8
			(h[q if q < 4 else 7 - q] as Array).append(ids[i])
		tt["chave"] = {"fase": "primeira", "baterias": h, "feitas": {}}
	else:
		tt["chave"] = {"fase": "quartas", "baterias": [[ids[0], ids[7]], [ids[3], ids[4]], [ids[1], ids[6]], [ids[2], ids[5]]], "feitas": {}}


static func minha_bateria() -> Array:
	for b: Array in t()["chave"]["baterias"]:
		if "eu" in b:
			return b
	return []


## Fecha a bateria do jogador com a ordem de chegada e simula o resto da fase.
static func fechar(ordem: Array, totais: Array) -> Dictionary:
	var tt := t()
	var ch: Dictionary = tt["chave"]
	var fase := str(ch["fase"])
	var r := RandomNumberGenerator.new()
	r.randomize()
	var passam := []
	var caem := []
	var linhas := []
	for b: Array in ch["baterias"]:
		var res := []
		if "eu" in b:
			for i in ordem.size():
				res.append([ordem[i], totais[i]])
		else:
			for id: String in b:
				res.append([id, simula(id, r)])
			res.sort_custom(func(a: Array, c: Array) -> bool: return a[1] > c[1])
		linhas.append(res)
		var vagas := 2 if fase == "primeira" else 1
		for i in res.size():
			(passam if i < vagas else caem).append(res[i][0])
	var nivel: String = {"primeira": "primeira", "quartas": "quartas", "semi": "semi", "final": "final"}[fase]
	for id: String in caem:
		tt["pontos"][id] = int(tt["pontos"][id]) + int(PONTOS[nivel])
	var eu_vivo := "eu" in passam
	var saida := {"fase": fase, "linhas": linhas, "vivo": eu_vivo, "acabou": false, "premio": 0, "pontos": 0, "campeao": ""}
	if not eu_vivo:
		saida["premio"] = PREMIO[nivel]
		saida["pontos"] = PONTOS[nivel]
	# próxima fase
	var prox := passam
	var f2: String = {"primeira": "quartas", "quartas": "semi", "semi": "final", "final": "fim"}[fase]
	var nb := []
	if f2 != "fim":
		if fase == "primeira":
			nb = [[prox[0], prox[3]], [prox[2], prox[1]], [prox[4], prox[7]], [prox[6], prox[5]]]
		else:
			for i in range(0, prox.size(), 2):
				nb.append([prox[i], prox[i + 1]])
		tt["chave"] = {"fase": f2, "baterias": nb, "feitas": {}}
		if not eu_vivo:
			_resto(r)
			saida["acabou"] = true
			saida["campeao"] = tt["resultados"][-1]["campeao"]
	else:
		_vence(prox[0])
		saida["acabou"] = true
		saida["campeao"] = prox[0]
		if prox[0] == "eu":
			saida["premio"] = PREMIO["campeao"]
			saida["pontos"] = PONTOS["campeao"]
	if saida["premio"] > 0:
		Perfil.ganhar(int(saida["premio"]))
	Perfil.salvar()
	return saida


static func _resto(r: RandomNumberGenerator) -> void:
	var tt := t()
	while true:
		var ch: Dictionary = tt["chave"]
		var fase := str(ch["fase"])
		var pas := []
		for b: Array in ch["baterias"]:
			var a := simula(b[0], r); var c := simula(b[1], r)
			pas.append(b[0] if a >= c else b[1])
			var perdeu: String = b[1] if a >= c else b[0]
			tt["pontos"][perdeu] = int(tt["pontos"][perdeu]) + int(PONTOS[fase])
		if fase == "final":
			_vence(pas[0])
			return
		var nb := []
		for i in range(0, pas.size(), 2):
			nb.append([pas[i], pas[i + 1]])
		tt["chave"] = {"fase": {"quartas": "semi", "semi": "final"}[fase], "baterias": nb, "feitas": {}}


static func _vence(id: String) -> void:
	var tt := t()
	tt["pontos"][id] = int(tt["pontos"][id]) + int(PONTOS["campeao"])
	tt["vitorias"][id] = int(tt["vitorias"].get(id, 0)) + 1
	(tt["resultados"] as Array).append({"pico": pico()["id"], "campeao": id})
	tt["etapa"] = int(tt["etapa"]) + 1
	if int(tt["etapa"]) < Dados.picos.size():
		abrir_etapa()
	else:
		tt["fim"] = true
		if ranking()[0] == "eu":
			(Perfil.d["titulos"] as Array).append({"ano": tt["ano"], "surfista": tt["surfista"]})


static func ranking() -> Array:
	var tt := t()
	var ids: Array = (tt["ids"] as Array).duplicate()
	ids.sort_custom(func(a: String, b: String) -> bool:
		return float(tt["pontos"][a]) > float(tt["pontos"][b]) if tt["pontos"][a] != tt["pontos"][b] else a < b)
	return ids
