class_name Percurso
extends RefCounted
## O caminho inteiro de uma prova, da primeira série à final, como no programa oficial. Cada fase usa a mesma prova com
## outros inscritos: o jogador corre a dele, as outras séries são calculadas com a mesma régua de marcas.
## Os confrontos (futebol, tênis, judô) têm a chave própria em Tournament.

## Fases antes da final: [nome, séries, vagas diretas por série, vagas por marca, repescagem?, inscritos por série].
const FASES := {
	"100m": [["Eliminatórias", 6, 3, 6], ["Semifinais", 3, 2, 2]],
	"110mb": [["Eliminatórias", 5, 3, 0], ["Repescagem", 4, 2, 1, true], ["Semifinais", 3, 2, 2]],
	"100mb": [["Eliminatórias", 5, 3, 0], ["Repescagem", 4, 2, 1, true], ["Semifinais", 3, 2, 2]],
	"800m": [["Eliminatórias", 6, 3, 0], ["Repescagem", 4, 1, 2, true], ["Semifinais", 3, 2, 2]],
	"4x100": [["Eliminatórias", 2, 3, 2]],
	"200m": [["Eliminatórias", 6, 3, 0], ["Repescagem", 4, 1, 2, true], ["Semifinais", 3, 2, 2]],
	"400m": [["Eliminatórias", 6, 3, 0], ["Repescagem", 4, 1, 2, true], ["Semifinais", 3, 2, 2]],
	"400mb": [["Eliminatórias", 5, 4, 0], ["Repescagem", 2, 2, 0, true], ["Semifinais", 3, 2, 2]],
	"1500m": [["Eliminatórias", 3, 6, 0], ["Repescagem", 2, 3, 0, true], ["Semifinais", 2, 6, 0]],
	"5000m": [["Eliminatórias", 2, 8, 0]],
	"3000obs": [["Eliminatórias", 3, 5, 0]],
	"4x400": [["Eliminatórias", 2, 3, 2]],
	"4x400_x": [["Eliminatórias", 2, 3, 2]],
	"4x100_x": [["Eliminatórias", 2, 3, 2]],
	"400livre": [["Eliminatórias", 4, 0, 8]],
	"800livre": [["Eliminatórias", 4, 0, 8]],
	"1500livre": [["Eliminatórias", 4, 0, 8]],
	"400medley": [["Eliminatórias", 4, 0, 8]],
	"4x100livre": [["Eliminatórias", 2, 0, 8]],
	"4x200livre": [["Eliminatórias", 2, 0, 8]],
	"4x100medley": [["Eliminatórias", 2, 0, 8]],
	"4x100medley_x": [["Eliminatórias", 2, 0, 8]],
	"argolas": [["Classificação", 3, 0, 8]],
	"cavalo": [["Classificação", 3, 0, 8]],
	"geral": [["Classificação", 3, 0, 24]],
	"ritmica_geral": [["Classificação", 3, 0, 10]],
	"arco_r": [["Classificação", 3, 0, 8]],
	"bola_r": [["Classificação", 3, 0, 8]],
	"macas_r": [["Classificação", 3, 0, 8]],
	"slalom_c1": [["Eliminatórias", 3, 0, 16], ["Semifinais", 2, 0, 8]],
	"field_jump": [["Classificação", 2, 0, 8]],
	"field_throw": [["Classificação", 2, 0, 8]],
	"swim": [["Eliminatórias", 4, 0, 16], ["Semifinais", 2, 0, 8]],
	"remo8": [["Eliminatórias", 2, 1, 0], ["Repescagem", 1, 4, 0, true]],
	"boat_race": [["Eliminatórias", 6, 4, 0], ["Quartas de final", 3, 5, 1], ["Semifinais", 2, 4, 0]],
	"keirin": [["Primeira rodada", 4, 3, 2], ["Semifinais", 2, 3, 1]],
	"shooting": [["Classificação", 3, 0, 8]],
	"plataforma": [["Preliminares", 3, 0, 16], ["Semifinais", 2, 0, 8]],
	"trampolim3": [["Preliminares", 3, 0, 16], ["Semifinais", 2, 0, 8]],
	"mesa": [["Classificação", 3, 0, 8]],
	"salto": [["Classificação", 3, 0, 8]],
	"solo": [["Classificação", 3, 0, 8]],
	"trave": [["Classificação", 3, 0, 8]],
	"paralelas": [["Classificação", 3, 0, 8]],
	"barra": [["Classificação", 3, 0, 8]],
	"fita": [["Classificação", 3, 0, 8]],
	"surf": [["Primeira rodada", 3, 5, 1], ["Quartas de final", 2, 4, 0]],
	"skate": [["Preliminares", 3, 0, 8]],
	"bmx_race": [["Quartas de final", 4, 4, 0], ["Semifinais", 2, 4, 0]],
	"slalom_k1": [["Eliminatórias", 3, 0, 16], ["Semifinais", 2, 0, 8]],
	"slalom_x": [["Oitavas de final", 8, 2, 0, false, 4], ["Quartas de final", 4, 2, 0, false, 4], ["Semifinais", 2, 2, 0, false, 4]],
	"archery": [["Primeira rodada", 32, 1, 0, false, 2], ["Segunda rodada", 16, 1, 0, false, 2], ["Oitavas de final", 8, 1, 0, false, 2]],
	"climb": [["Semifinais", 2, 0, 8]],
	"hip_saltos": [["Classificação", 3, 0, 8]],
	"hip_adestramento": [["Grande Prêmio", 3, 0, 8]],
	"pentathlon": [["Semifinais", 2, 0, 8]],
}

var ev := {}                       # a prova original
var fases := []
var i := 0                         # fase em disputa; fases.size() é a final
var series := []                   # listas de pessoas da fase atual
var minha := 0                     # em qual série está o jogador
var tabela := []                   # resultado da fase que acabou: [{p, valor, txt, serie, pos, vaga}]
var historia := []                 # uma linha por fase disputada: {fase, serie, pos, txt, vaga}
var eliminado := false
var acabou := false
var _fora := []                    # eliminados, do melhor para o pior; começa pelos que caíram mais tarde
var _direto := []                  # classificados que esperam a repescagem
var _caidos := []
var _ranking := {}                 # lugar de cada inscrito no ranking do ano
var _temporada := {}
var rng := RandomNumberGenerator.new()


static func de(e: Dictionary) -> Array:
	var id := str(e["id"])
	if e.get("p", {}).get("eq", false):
		return []                      # equipes mistas: classificação e final já estão dentro da prova
	var da_edicao := Regulamento.fases(e)
	if not da_edicao.is_empty():
		return da_edicao
	for k: String in [id, id.trim_suffix("_m").trim_suffix("_f"), str(e["script"])]:
		if FASES.has(k) and not (k == "mesa" and str(e["script"]) == "racket"):
			return FASES[k]
	return []


## Monta os inscritos e sorteia a primeira fase. Falso quando a prova é final direta, como na vida real.
func comeca(e: Dictionary, cod: String, sd: int) -> bool:
	fases = de(e)
	if fases.is_empty():
		return false
	ev = e
	rng.seed = hash("percurso|%s|%d" % [e["id"], sd])
	var n: int = int(fases[0][5]) if fases[0].size() > 5 else int(e.get("n", 8))
	var total: int = n * int(fases[0][1])
	var gente := inscritos(e, cod, sd, total)
	var ordem := gente.duplicate()
	ordem.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["forca"]) > float(b["forca"]))
	for k in ordem.size():
		_ranking["%s|%s" % [ordem[k]["pais"], Person.full(ordem[k])]] = k + 1
	_sorteia(gente)
	return true


## Os mais fortes entram primeiro. País de tradição na prova leva até três atletas, revezamento só um.
static func inscritos(e: Dictionary, cod: String, sd: int, total: int) -> Array:
	if VidaAtleta.atual != null and VidaAtleta.jogando:
		return VidaAtleta.atual.elenco(e, total)
	var out := Roster.make(e, cod, sd)
	var tem := {}
	for p: Dictionary in out:
		tem[str(p["pais"])] = 1
	var r := RandomNumberGenerator.new()
	r.seed = hash("inscritos|%s|%d" % [e["id"], sd])
	var fila := []
	var cota := Regulamento.cota(e)
	for c: Dictionary in DB.countries:
		var trad := DB.tradicao(e, c["cod"])
		var bom := trad > 0.62
		for k in (1 if e.get("time", false) or str(e["id"]).begins_with("4x") else (3 if bom else (2 if int(c["nivel"]) >= 3 else 1))):
			if k < int(tem.get(c["cod"], 0)) or k >= cota:
				continue
			fila.append([float(c["nivel"]) * 0.7 + 9.0 * trad - 2.4 * k + r.randf() * 4.5, c["cod"], k])
	fila.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	var nomes := {}
	for p: Dictionary in out:
		nomes["%s|%s" % [p["pais"], Person.full(p)]] = true
	for f: Array in fila:
		if out.size() >= total:
			break
		var p := Roster.person(e, f[1], sd, f[2])
		var chave := "%s|%s" % [p["pais"], Person.full(p)]
		if nomes.has(chave):
			continue
		nomes[chave] = true
		if e.get("time", false):
			p["time"] = Person.country(p["pais"])["nome"]
		out.append(p)
	return out


func fase() -> Array:
	return fases[i] if i < fases.size() else ["Final", 1, 0, 0]


func final() -> bool:
	return i >= fases.size()


## Regra da vaga, por extenso: "Avançam os 3 primeiros de cada série e os 6 melhores tempos".
func regra() -> String:
	if final():
		return "Vale medalha"
	var f := fase()
	var alvo := {"s": "tempos", "m": "marcas", "pontos": "notas"}.get(str(ev.get("un", "")), "resultados") as String
	var partes := []
	if f.size() > 5 and int(f[5]) == 2:
		return "Mata-mata: quem vence segue"
	if int(f[2]) > 0:
		partes.append("vence a série" if int(f[2]) == 1 else "os %d primeiros de cada série" % f[2])
	if int(f[3]) > 0:
		partes.append("%s %d melhores %s" % ["as" if alvo in ["marcas", "notas"] else "os", f[3], alvo])
	return ("Avança quem " if int(f[2]) == 1 else "Avançam ") + " e ".join(partes).replace("vence a série e", "vence a série, mais")


## Distribui em serpentina pelo favoritismo, com raias de verdade: nenhuma série fica só com os fortes.
func _sorteia(gente: Array) -> void:
	var k: int = fase()[1]
	var ordem := []
	for p: Dictionary in gente:
		ordem.append([float(p["forca"]) + rng.randfn(0.0, 0.05), p])
	ordem.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	series = []
	for s in k:
		series.append([])
	for j in ordem.size():
		var volta := j / k
		var s := j % k if volta % 2 == 0 else k - 1 - j % k
		series[s].append(ordem[j][1])
	for s in k:
		for p: Dictionary in series[s]:
			if p.get("eu", false):
				minha = s
				series[s].erase(p)
				(series[s] as Array).push_front(p)
				return
	minha = -1                     # o jogador descansa: já tem vaga na fase seguinte


## A prova desta fase, com o nome para os letreiros. A final usa a prova original.
func prova() -> Dictionary:
	var e := ev.duplicate(true)
	var f := fase()
	e["fase"] = {"nome": f[0], "serie": minha + 1 if int(f[1]) > 1 else 0, "series": f[1], "regra": regra(), "final": final()}
	e["n"] = elenco().size()
	return e


func elenco() -> Array:
	return series[maxi(minha, 0)]


## rows: resultado da série do jogador, do melhor para o pior (vazio para simular também a dele).
func registra(rows: Array) -> void:
	tabela = []
	var regua := _regua(rows)
	for s in series.size():
		var linhas := []
		if s == minha and not rows.is_empty():
			for r: Dictionary in rows:
				linhas.append({"p": r["p"], "valor": float(r["valor"]), "txt": str(r["txt"])})
		else:
			linhas = _simula(series[s], regua)
		for k in linhas.size():
			linhas[k]["serie"] = s
			linhas[k]["pos"] = k + 1
			linhas[k]["vaga"] = ""
			tabela.append(linhas[k])
	var baixo: bool = regua["baixo"]
	if final():
		_encerra()
		return
	var f := fase()
	var resto := []
	for l: Dictionary in tabela:
		if int(l["pos"]) <= int(f[2]) and _valida(l):
			l["vaga"] = "Q"
		else:
			resto.append(l)
	resto.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return _melhor(a, b, baixo, bool(regua["marca"])))
	for k in mini(int(f[3]), resto.size()):
		resto[k]["vaga"] = "q" if int(f[2]) > 0 else "Q"
	var passa := []
	var cai := []
	for l: Dictionary in tabela:
		if l["vaga"] != "":
			passa.append(l["p"])
	for l: Dictionary in resto:
		if l["vaga"] == "":
			cai.append(l)
		if l["p"].get("eu", false):
			eliminado = l["vaga"] == ""
	for l: Dictionary in tabela:
		if l["p"].get("eu", false):
			eliminado = l["vaga"] == ""
			historia.append({"fase": f[0], "serie": int(l["serie"]) + 1, "pos": l["pos"], "txt": l["txt"], "vaga": l["vaga"]})
	i += 1
	if not final() and fase().size() > 4 and fase()[4]:
		# os eliminados têm mais uma chance; quem já passou espera as semifinais
		_direto = passa
		if eliminado:
			eliminado = false
		_sorteia(cai.map(func(l: Dictionary) -> Dictionary: return l["p"]))
		return
	_fora = cai + _fora
	passa += _direto
	_direto = []
	_sorteia(passa)


## Cabeçalho da coluna de favoritismo: a marca do ano, a nota ou o lugar no ranking.
func coluna() -> String:
	return "Melhor do ano" if str(ev.get("un", "")) in ["s", "m", "pontos"] and bool(_regua([])["marca"]) else "Ranking"


## A melhor marca do atleta na temporada, coerente com a força dele e igual em todas as fases.
func temporada(p: Dictionary) -> String:
	if coluna() == "Ranking":
		return ""
	var g := _temporada
	if g.is_empty():
		g = _regua([]).duplicate()
		_temporada = g
	var r := RandomNumberGenerator.new()
	r.seed = hash("ano|%s|%s" % [Person.full(p), ev["id"]])
	var v := lerpf(float(g["a"]), float(g["b"]), float(p["forca"])) + r.randfn(0.0, float(g["s"]) * 0.35)
	return texto(Recordes.past_limit(ev, p.pais, v), "")


func ranking(p: Dictionary) -> int:
	return int(_ranking.get("%s|%s" % [p["pais"], Person.full(p)], 0))


func _encerra() -> void:
	acabou = true
	for l: Dictionary in tabela:
		if l["p"].get("eu", false):
			historia.append({"fase": "Final", "serie": 0, "pos": l["pos"], "txt": l["txt"], "vaga": ""})


## Joga sozinho o que falta. Serve para quem foi eliminado e para "simular esta fase".
func completa() -> Array:
	while not acabou:
		registra([])
	return classificacao()


## Classificação geral: a final em ordem, depois quem caiu, da fase mais avançada para a primeira.
func classificacao() -> Array:
	var rows := tabela.map(func(l: Dictionary) -> Dictionary: return {"p": l["p"], "valor": l["valor"], "txt": l["txt"]})
	for l: Dictionary in _fora:
		rows.append({"p": l["p"], "valor": l["valor"], "txt": l["txt"]})
	return rows


static func _valida(l: Dictionary) -> bool:
	return str(l["txt"]) not in ["sem marca", "sem tempo", "DQ", "DESCL.", "NC"]


func tabela_melhor(a: Dictionary, b: Dictionary) -> bool:
	return _melhor(a, b, bool(_ultima.get("baixo", ev.get("menor", false))), bool(_ultima.get("marca", ev.has("un"))))


func _melhor(a: Dictionary, b: Dictionary, baixo: bool, marca: bool) -> bool:
	if _valida(a) != _valida(b):
		return _valida(a)
	if marca:
		return float(a["valor"]) < float(b["valor"]) if baixo else float(a["valor"]) > float(b["valor"])
	if int(a["pos"]) != int(b["pos"]):
		return int(a["pos"]) < int(b["pos"])
	return float(a["p"]["forca"]) > float(b["p"]["forca"])


## Como a marca varia com a força nesta prova, medido na série que o jogador disputou (ou na fase anterior).
var _ultima := {}

func _regua(rows: Array) -> Dictionary:
	if ev.get("p", {}).get("tipo", "") == "cross":
		return {"baixo": false, "marca": false, "a": 0.0, "b": 1.0, "s": 0.08, "molde": ""}
	var ok := rows.filter(func(r: Dictionary) -> bool: return _valida(r) and not r["p"].get("eu", false))
	if ok.size() < 3:
		if not _ultima.is_empty():
			return _ultima
		var baixo := bool(ev.get("menor", false))
		var rm := float(ev.get("rm", 0.0))
		var fx: Variant = ev.get("p", {}).get("faixa", null)
		var a := rm * (1.10 if baixo else 0.84)
		var b := rm * (1.01 if baixo else 0.985)
		if fx is Array:
			a = float(fx[0])
			b = float(fx[1])
		elif rm <= 0.0:
			return {"baixo": false, "marca": false, "a": 0.0, "b": 1.0, "s": 0.08, "molde": ""}
		_ultima = {"baixo": a > b, "marca": true, "a": a, "b": b, "s": absf(b - a) * 0.13, "molde": ""}
		return _ultima
	var primeiro := float(ok[0]["valor"])
	var fim := float(ok[-1]["valor"])
	var fs := ok.map(func(r: Dictionary) -> float: return float(r["p"]["forca"]))
	var vs := ok.map(func(r: Dictionary) -> float: return float(r["valor"]))
	var fm: float = fs.reduce(func(x: float, y: float) -> float: return x + y, 0.0) / fs.size()
	var vm: float = vs.reduce(func(x: float, y: float) -> float: return x + y, 0.0) / vs.size()
	var amplo := absf(fim - primeiro)
	var baixo := primeiro < fim
	# reta pela média, com a inclinação que separa o mais forte do mais fraco nesta série
	var inc := amplo / maxf(0.12, float(fs.max()) - float(fs.min())) * 0.62 * (-1.0 if baixo else 1.0)
	_ultima = {"baixo": baixo, "marca": ev.has("un") and str(ev["un"]) != "", "a": vm - inc * fm, "b": vm + inc * (1.0 - fm), "s": amplo * 0.20, "molde": str(ok[0]["txt"]),
		"piso": (minf(primeiro, fim) - amplo * 0.12) if baixo else (maxf(primeiro, fim) + amplo * 0.12)}
	return _ultima


func _simula(gente: Array, g: Dictionary) -> Array:
	var out := []
	var baixo: bool = g["baixo"]
	for p: Dictionary in gente:
		var v := lerpf(float(g["a"]), float(g["b"]), float(p["forca"])) + rng.randfn(0.0, float(g["s"]))
		if g.has("piso"):
			v = maxf(v, float(g["piso"])) if baixo else minf(v, float(g["piso"]))
		out.append({"p": p, "valor": v, "txt": texto(v, str(g["molde"])) if bool(g["marca"]) else ""})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["valor"]) < float(b["valor"]) if baixo else float(a["valor"]) > float(b["valor"]))
	if gente.size() == 2 and str(ev["script"]) == "archery":
		var perde: int = [0, 2, 4, 5][rng.randi() % 4]
		out[0]["txt"] = "6–%d" % perde
		out[1]["txt"] = "%d–6" % perde
		return out
	if not bool(g["marca"]):
		for k in out.size():
			out[k]["txt"] = "%dº" % (k + 1)
			out[k]["valor"] = float(k + 1)
	return out


## Escreve a marca como a prova escreve: mesmas casas decimais e a mesma unidade no fim.
func texto(v: float, molde: String) -> String:
	if str(ev.get("un", "")) == "s":
		var casas := molde.length() - molde.rfind(",") - 1 if "," in molde else (2 if molde == "" else 0)
		return Sport.fmt_time(v, casas)
	var re := RegEx.create_from_string("^(\\d+)(?:,(\\d+))?(.*)$")
	var m := re.search(molde)
	if m == null:
		return Sport.num(v, int(ev.get("dec", 2)))
	return Sport.num(v, m.get_string(2).length()) + m.get_string(3)
