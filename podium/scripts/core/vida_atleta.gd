class_name VidaAtleta
extends RefCounted
## A carreira de uma pessoa, da primeira seletiva à despedida. Começa em 2025, aos 16 a 22 anos, e passa por seletivas nacionais,
## etapas do circuito, torneios continentais, Mundiais e três edições dos Jogos. Entre uma competição e outra o jogador decide o
## treino, descansa, trata lesões e responde ao que acontece fora da prova. Os rivais são os mesmos ano após ano: envelhecem,
## melhoram, se aposentam e dão lugar a outros. O estado inteiro fica em Save.d["vida"].

const INICIO := 2025
const FIM := 2036
const SEDES := {2028: "Jogos Mundiais 2028", 2032: "Brisbane 2032", 2036: "Jogos Mundiais 2036", 2026: "Milão-Cortina 2026", 2030: "Alpes 2030", 2034: "Utah 2034"}
const ETAPAS := ["Zurique", "Doha", "Xangai", "Bruxelas", "Nairóbi", "São Paulo", "Oslo", "Eugene", "Mônaco", "Tóquio", "Roma", "Cidade do México", "Rabat", "Estocolmo", "Sydney", "Montreal"]
const ETAPAS_FRIO := ["Innsbruck", "Cortina", "Zermatt", "Aspen", "Are", "Sapporo", "Bormio", "Whistler", "Val d'Isère", "Bansko"]
## Pontos do ranking por tipo de competição para o campeão. O resto cai com a colocação.
const PONTOS := {"N": 90.0, "E": 220.0, "C": 300.0, "F": 380.0, "M": 700.0, "J": 1000.0}
const QUEDA := [1.0, 0.72, 0.56, 0.45, 0.38, 0.32, 0.27, 0.23]
const TREINOS := [
	["Físico", "F", "Força, velocidade e fôlego. É o que mais cansa.", 0.19],
	["Técnica", "T", "Repetição do gesto da prova. Cansaço médio.", 0.13],
	["Tática", "A", "Vídeo, leitura e plano de prova. Cansa pouco.", 0.08],
	["Cabeça", "M", "Concentração e controle da pressão. Cansa pouco e anima.", 0.06],
	["Descanso", "", "Recupera as energias e diminui o risco de lesão.", -0.40],
]
const BLOCOS := 2                  # semanas de treino antes de cada competição

static var atual: VidaAtleta
static var jogando := false        # a prova aberta agora é da carreira

var d := {}


# ------------------------------------------------------------------ começo, gravação e fim

static func carrega() -> VidaAtleta:
	var s: Dictionary = Save.d.get("vida", {})
	if s.is_empty():
		atual = null
		return null
	atual = VidaAtleta.new()
	atual.d = s
	atual.entra()
	return atual


static func nova(ev: Dictionary, cod: String, idade: int, aparencia := {}) -> VidaAtleta:
	var v := VidaAtleta.new()
	var mundo := 100000 + randi() % 800000
	var p := Roster.person(ev, cod, mundo)
	if not aparencia.is_empty():
		p.merge(aparencia.duplicate(true), true)
	p["spec"]["idade"] = idade + 3                 # as fichas contam a idade em 2028
	var talento := clampf(0.52 + 0.14 * DB.tradicao(ev, cod) + randf_range(-0.03, 0.05), 0.48, 0.72)
	v.d = {
		"ev": ev["id"], "pais": cod, "sexo": p["sexo"], "mundo": mundo, "ano": INICIO, "etapa": 0, "blocos": BLOCOS,
		"p": {"nome": p["nome"], "sobrenome": p["sobrenome"], "traco": p["traco"], "mao": p["mao"], "spec": p["spec"], "visual": int(p.get("visual", p["semente"])), "semente": p["semente"], "num": p["num"], "estilo": p.get("estilo", "")},
		"base": talento - 0.10 + 0.012 * (idade - 18), "teto": talento + 0.30, "atr": {}, "energia": 1.0, "forma": 0.0, "moral": 0.55, "lesao": {}, "torcida": 4.0,
		"res": [], "anais": {}, "diario": [], "vagas": {}, "pontos": {}, "evento": {}, "marca": {}, "fim": false,
	}
	v.anota("Primeira convocação para a seleção de base, aos %d anos." % idade)
	Save.d["vida"] = v.d
	Save.write()
	atual = v
	v.entra()
	return v


func grava() -> void:
	Save.d["vida"] = d
	Save.write()


## O calendário do mundo passa a ser o da carreira: idades, edições já disputadas e pódios que ela viu.
func entra() -> void:
	Historico.muda(int(d["ano"]), d["anais"], INICIO)


static func sai() -> void:
	Historico.muda(2028, {}, 0)


func ev() -> Dictionary:
	return Roster.event(str(d["ev"]))


func idade() -> int:
	return int(d["p"]["spec"]["idade"]) + int(d["ano"]) - 2028


# ------------------------------------------------------------------ calendário

static func tem_mundial(e: Dictionary, ano: int) -> bool:
	var l := Historico.anos_de_mundial(e)
	if ano <= 2027:
		return ano in l
	var passo := maxi(1, int(l[-1]) - int(l[-2]))
	if tem_jogos(e, ano):
		return false
	return passo == 1 or (ano - int(l[-1])) % passo == 0


static func tem_jogos(e: Dictionary, ano: int) -> bool:
	return ano in ([2026, 2030, 2034] if Historico.inverno(e) else [2028, 2032, 2036])


## As competições de um ano: [{tipo, nome, mes}], na ordem.
func ano_todo(ano := 0) -> Array:
	if ano == 0:
		ano = int(d["ano"])
	var e := ev()
	var frio := Historico.inverno(e)
	var lista: Array = ETAPAS_FRIO if frio else ETAPAS
	var k := absi(hash("%d|%d" % [ano, int(d["mundo"])]))
	var time := bool(e.get("time", false))
	var out := [{"tipo": "N", "nome": "Torneio de acesso" if time else "Seletiva nacional", "mes": "novembro" if frio else "março"}]
	out.append({"tipo": "E", "nome": "Circuito, etapa de %s" % lista[k % lista.size()], "mes": "dezembro" if frio else "abril"})
	var g := Historico.continente(str(d["pais"]))
	if ano in (Historico.CONTINENTE[g][1] as Array) or ano > 2027 and (ano - int(Historico.CONTINENTE[g][1][-1])) % (2 if g in ["EU", "OC"] else 4) == 0:
		out.append({"tipo": "C", "nome": "Pan-Americano" if g == "AM" else "Campeonato %s" % Historico.CONTINENTE[g][0], "mes": "janeiro" if frio else "junho"})
	else:
		out.append({"tipo": "E", "nome": "Circuito, etapa de %s" % lista[(k / 7 + 3) % lista.size() if (k / 7 + 3) % lista.size() != k % lista.size() else (k + 1) % lista.size()], "mes": "janeiro" if frio else "junho"})
	if tem_jogos(e, ano):
		out.append({"tipo": "J", "nome": SEDES.get(ano, "Jogos %d" % ano), "mes": "fevereiro" if frio else "julho"})
	elif tem_mundial(e, ano):
		var nome := "Mundial"
		for m: Array in Historico.mundiais(e):
			if m[0] == ano:
				nome = str(m[1]).trim_suffix(" %d" % ano)
		if nome == "Mundial" and str(e.get("forte", "")) == "tenis":
			nome = Historico.TENIS[ano % 4]
		out.append({"tipo": "M", "nome": nome, "mes": "fevereiro" if frio else "agosto"})
	out.append({"tipo": "F", "nome": "Final do circuito", "mes": "março" if frio else "setembro"})
	return out


func agora() -> Dictionary:
	var l := ano_todo()
	return l[clampi(int(d["etapa"]), 0, l.size() - 1)]


## Mundial e Jogos têm o caminho inteiro, das eliminatórias à final. As outras vão direto ao ponto.
func completo() -> bool:
	return str(agora()["tipo"]) in ["M", "J"]


## Pode competir? Lesão grave tira da prova; grandes torneios pedem vaga; a final do circuito é dos oito melhores.
func vaga(tipo := "") -> Array:
	if tipo == "":
		tipo = str(agora()["tipo"])
	if float((d["lesao"] as Dictionary).get("peso", 0.0)) > 0.75:
		return [false, "Fora por lesão %s" % d["lesao"]["onde"]]
	var r := ranking()
	match tipo:
		"M", "J":
			if d["vagas"].get(str(d["ano"]), false):
				return [true, "Vaga conquistada na seletiva" if not ev().get("time", false) else "Vaga conquistada no torneio de acesso"]
			var corte := 40 if tipo == "M" else 32
			return [r <= corte, "Classificação pelo ranking: %dº do mundo" % r if r <= corte else "Sem vaga: %dº do ranking, entram os %d primeiros e quem passa na seletiva" % [r, corte]]
		"F":
			return [r <= 8, "Entre os oito do ranking" if r <= 8 else "Sem vaga: só os oito primeiros do ranking, você é o %dº" % r]
	return [true, ""]


# ------------------------------------------------------------------ quem compete

## O atleta do jogador, pronto para entrar na prova: força, atributos e condição saem do que ele treinou e viveu.
func pessoa() -> Dictionary:
	var e := ev()
	var p := Roster.person(e, d["pais"], int(d["mundo"]))
	p.merge((d["p"] as Dictionary).duplicate(true), true)
	p["spec"]["idade"] = idade()
	p["no_ano"] = int(d["ano"])
	p["eu"] = true
	p["vida"] = true
	p["forca"] = clampf(float(d["base"]), 0.28, 1.05)
	p.erase("atr")
	p.erase("cond")
	Atributos.prepara(p, e, int(d["mundo"]) + int(d["ano"]))
	for k: String in d["atr"]:
		if p.get("atr", {}).has(k):
			p["atr"][k] = clampf(float(p["atr"][k]) + float(d["atr"][k]), 0.12, 1.12)
	if p.has("cond"):
		var c: Dictionary = p["cond"]
		c["forma"] = clampf(float(d["forma"]), -1.0, 1.0)
		c["confianca"] = clampf(float(d["moral"]), 0.05, 1.0)
		c["fadiga"] = clampf((0.72 - float(d["energia"])) * 1.1, 0.0, 0.8)
		c["experiencia"] = clampf((d["res"] as Array).size() / 38.0, 0.02, 1.0)
		var l: Dictionary = d["lesao"]
		c["lesao"] = float(l.get("peso", 0.0))
		c["lesao_onde"] = str(l.get("parte", ""))
		c["lesao_txt"] = "Em recuperação: lesão %s" % l["onde"] if not l.is_empty() else ""
		Atributos.refaz(p)
	if e.get("time", false):
		p["time"] = DB.country(d["pais"])["nome"]
	return p


## Os inscritos da competição de agora, com o jogador na frente.
func elenco(e: Dictionary, total: int) -> Array:
	var tipo := str(agora()["tipo"])
	var ano := int(d["ano"])
	var sd := int(d["mundo"])
	var time: bool = e.get("time", false)
	var r := RandomNumberGenerator.new()
	r.seed = hash("elenco|%d|%d|%d" % [sd, ano, int(d["etapa"])])
	var out := [pessoa()]
	var nomes := {Person.full(out[0]): true}
	var tem := {}
	if time:
		tem[d["pais"]] = true
	if tipo == "N" and not time:
		# a casa: colegas de seleção e a turma que quer a vaga deles
		var forte := lerpf(0.50, 0.80, DB.tradicao(ev(), d["pais"]))
		for i in total * 2:
			if out.size() >= total:
				break
			var q := Roster.person(ev(), d["pais"], sd + 900 + i * 13)
			if nomes.has(Person.full(q)):
				continue
			nomes[Person.full(q)] = true
			q["forca"] = clampf(forte - 0.030 * out.size() + r.randfn(0.0, 0.035), 0.28, 0.95)
			out.append(q)
		return out
	var fila := []
	var g := Historico.continente(str(d["pais"]))
	for c: Dictionary in DB.countries:
		var cod := str(c["cod"])
		if (tipo == "C" or tipo == "N") and Historico.continente(cod) != g:
			continue
		var trad := DB.tradicao(ev(), cod)
		for k in (1 if time or str(e["id"]).begins_with("4x") else (3 if trad > 0.62 else (2 if int(c["nivel"]) >= 3 else 1))):
			if cod == str(d["pais"]) and k == 0:
				continue
			# grandes torneios chamam os melhores; as etapas do circuito misturam
			var nota := float(c["nivel"]) * 0.7 + 9.0 * trad - 2.2 * k + r.randf() * float({"M": 2.5, "J": 2.5, "F": 0.8, "C": 3.0}.get(tipo, 9.0))
			fila.append([nota, cod, k])
	fila.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	for f: Array in fila:
		if out.size() >= total:
			break
		if tem.has(f[1]) and time:
			continue
		var q := Historico.quem(ev(), sd, f[1], f[2], ano)
		if nomes.has(Person.full(q)):
			continue
		nomes[Person.full(q)] = true
		tem[f[1]] = true
		if tipo == "E":
			q["forca"] = clampf(float(q["forca"]) - 0.03, 0.28, 1.05)
		if time:
			q["time"] = DB.country(f[1])["nome"]
		out.append(q)
	return out


# ------------------------------------------------------------------ ranking

func _chave_ano(ano: int) -> String:
	return str(ano)


func meus_pontos() -> int:
	return int(round(float(d["pontos"].get(_chave_ano(int(d["ano"])), 0.0)) + 0.55 * float(d["pontos"].get(_chave_ano(int(d["ano"]) - 1), 0.0))))


## Os melhores do mundo agora: [{nome, cod, pontos, eu}], do primeiro ao vigésimo. A ordem dos rivais vem do que renderam no ano.
func tabela(n := 20) -> Array:
	var out := []
	var ano := int(d["ano"])
	var parte := float(d["etapa"]) / maxf(1.0, ano_todo().size())
	for x: Array in [[ano, parte], [ano - 1, 0.55]]:
		var l := Historico.edicao(ev(), int(d["mundo"]), "R", int(x[0]))
		for q: Dictionary in l:
			if q["cod"] == d["pais"] and int(q["k"]) == 0:
				continue
			var pts := 1450.0 * pow(clampf((float(q["valor"]) - 0.42) / 0.52, 0.0, 1.1), 1.7) * float(x[1])
			var achou := false
			for o: Dictionary in out:
				if o["nome"] == q["nome"]:
					o["pontos"] += pts
					achou = true
			if not achou and x[0] == ano:
				out.append({"nome": q["nome"], "cod": q["cod"], "pontos": pts, "eu": false})
	out.append({"nome": Person.full(d["p"]) if not ev().get("time", false) else str(DB.country(d["pais"])["nome"]), "cod": d["pais"], "pontos": float(meus_pontos()), "eu": true})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["pontos"] > b["pontos"])
	return out.slice(0, n) if n > 0 else out


func ranking() -> int:
	var l := tabela(0)
	for i in l.size():
		if l[i]["eu"]:
			# atrás dos conhecidos vem uma multidão: os pontos dizem quão longe
			return i + 1 if i < l.size() - 1 else l.size() + int(maxf(0.0, 260.0 - float(l[i]["pontos"])) * 0.55)
	return 300


# ------------------------------------------------------------------ o que acontece

func anota(txt: String, metal := 0) -> void:
	(d["diario"] as Array).append([int(d["ano"]), txt, metal])


## Resultado da competição de agora. rows: classificação geral, do campeão para baixo.
func registra(rows: Array) -> Dictionary:
	var a := agora()
	var pos := 0
	var txt := ""
	for i in rows.size():
		if rows[i]["p"].get("eu", false):
			pos = i + 1
			txt = str(rows[i]["txt"])
	var tipo := str(a["tipo"])
	var valeu := txt not in ["DQ", "DESCL.", "sem marca", "sem tempo"]
	var ganho := 0.0
	if pos > 0 and valeu:
		ganho = float(PONTOS[tipo]) * (float(QUEDA[pos - 1]) if pos <= QUEDA.size() else maxf(0.02, 0.20 * pow(0.93, pos - 8)))
	var k := _chave_ano(int(d["ano"]))
	d["pontos"][k] = float(d["pontos"].get(k, 0.0)) + ganho
	(d["res"] as Array).append({"ano": int(d["ano"]), "tipo": tipo, "nome": a["nome"], "pos": pos if valeu else 0, "txt": txt, "n": rows.size()})
	if tipo in ["J", "M", "C"]:
		var pod := []
		for i in mini(12, rows.size()):
			var q: Dictionary = rows[i]["p"]
			pod.append({"cod": q["pais"], "k": int(q.get("vaga", 0)), "nome": str(q["time"]) if q.has("time") else Person.full(q), "valor": 1.0 - 0.01 * i, "ativo": true, "eu": bool(q.get("eu", false))})
		d["anais"]["%s%d" % [tipo, int(d["ano"])]] = pod
	if tipo == "N" and pos > 0 and valeu and pos <= (3 if int(rows.size()) >= 6 else 2):
		d["vagas"][str(d["ano"])] = true
		anota("%s na %s: vaga garantida no ano." % ["%dº lugar" % pos, str(a["nome"]).to_lower()])
	# a cabeça e o corpo depois da prova
	var esperado := clampf(ranking(), 1, 40)
	var melhor := clampf((esperado - pos) / 14.0, -0.6, 0.8) if pos > 0 else -0.5
	d["moral"] = clampf(float(d["moral"]) + 0.07 * melhor + (0.05 if pos == 1 else (0.03 if pos in [2, 3] else 0.0)) - (0.06 if not valeu else 0.0), 0.08, 1.0)
	d["forma"] = clampf(float(d["forma"]) * 0.8 + 0.12 + 0.08 * melhor, -1.0, 1.0)
	d["energia"] = clampf(float(d["energia"]) - float({"N": 0.10, "E": 0.12, "C": 0.17, "F": 0.15, "M": 0.24, "J": 0.28}[tipo]), 0.05, 1.0)
	d["base"] = minf(float(d["teto"]), float(d["base"]) + float({"N": 0.003, "E": 0.005, "C": 0.007, "F": 0.007, "M": 0.011, "J": 0.013}[tipo]))
	d["torcida"] = clampf(float(d["torcida"]) + ganho * 0.028 - (0.4 if pos > 16 else 0.0), 0.0, 100.0)
	if pos in [1, 2, 3] and tipo != "N":
		anota("%s: %s%s." % [a["nome"], Historico.METAL[pos - 1], " (%s)" % txt if txt.length() in range(1, 12) and txt.to_lower() not in Historico.METAL else ""], pos)
	elif tipo in ["M", "J"] and pos > 0:
		anota("%s: %s." % [a["nome"], "%dº lugar" % pos])
	var out := {"pos": pos, "pontos": int(ganho), "ranking": ranking(), "nome": a["nome"], "tipo": tipo}
	_avanca()
	_sorteia_evento()
	grava()
	return out


## Fica de fora desta competição (por escolha, lesão ou falta de vaga). O mundo segue sem ele.
func pula() -> void:
	var a := agora()
	if str(a["tipo"]) in ["M", "J"]:
		anota("Acompanha %s de fora." % ("os " + str(a["nome"]) if str(a["tipo"]) == "J" and str(a["nome"]).begins_with("Jogos") else str(a["nome"])))
		d["moral"] = clampf(float(d["moral"]) - 0.08, 0.05, 1.0)
	d["energia"] = minf(1.0, float(d["energia"]) + 0.18)
	_avanca()
	_sorteia_evento()
	grava()


func _avanca() -> void:
	d["etapa"] = int(d["etapa"]) + 1
	d["blocos"] = BLOCOS
	var l: Dictionary = d["lesao"]
	if not l.is_empty():
		l["peso"] = float(l["peso"]) - 0.34
		if float(l["peso"]) <= 0.02:
			d["lesao"] = {}
			anota("Volta a treinar sem dor %s." % l["onde"])
	if int(d["etapa"]) >= ano_todo().size():
		_vira_ano()


func _vira_ano() -> void:
	var r := ranking()
	(d["diario"] as Array).append([int(d["ano"]), "Fecha a temporada em %dº no ranking mundial." % r, 0])
	d["etapa"] = 0
	d["ano"] = int(d["ano"]) + 1
	d["energia"] = 1.0
	d["forma"] = float(d["forma"]) * 0.25
	d["moral"] = lerpf(float(d["moral"]), 0.55, 0.35)      # férias: a euforia e a mágoa assentam
	var i := idade()
	var auge := float(Atributos.dados()["modalidades"].get(Atributos.modalidade(ev()), {}).get("pico", 27))
	if i > auge + 3.0:
		# o corpo cobra: cada ano depois do auge tira um pouco, e o treino só segura
		d["base"] = float(d["base"]) - 0.010 * minf(4.0, i - auge - 3.0)
	if int(d["ano"]) > FIM or i >= 41:
		encerra()
		return
	entra()


func encerra() -> void:
	d["fim"] = true
	d["ano"] = mini(int(d["ano"]), FIM + 1)
	(d["diario"] as Array).append([mini(int(d["ano"]), FIM), "Despede-se das competições aos %d anos." % (idade() - int(int(d["ano"]) > FIM)), 0])
	grava()


# ------------------------------------------------------------------ treino

## Um bloco de treino. Devolve o que aconteceu, em uma frase.
func treina(i: int) -> String:
	if int(d["blocos"]) <= 0:
		return ""
	d["blocos"] = int(d["blocos"]) - 1
	var t: Array = TREINOS[i]
	var g := str(t[1])
	if g == "":
		d["energia"] = minf(1.0, float(d["energia"]) + 0.40)
		d["moral"] = clampf(float(d["moral"]) + 0.03, 0.05, 1.0)
		if not (d["lesao"] as Dictionary).is_empty():
			d["lesao"]["peso"] = float(d["lesao"]["peso"]) - 0.22
			if float(d["lesao"]["peso"]) <= 0.02:
				d["lesao"] = {}
				grava()
				return "Descanso e fisioterapia. A lesão ficou para trás."
			grava()
			return "Descanso e fisioterapia. A dor diminuiu."
		grava()
		return "Corpo descansado, cabeça leve."
	var cansado := float(d["energia"]) < 0.35
	var rende := (0.55 if cansado else 1.0) * (0.45 if not (d["lesao"] as Dictionary).is_empty() and g in ["F", "T"] else 1.0)
	var folga := clampf((float(d["teto"]) - float(d["base"])) / 0.30, 0.12, 1.0)
	d["base"] = minf(float(d["teto"]), float(d["base"]) + 0.0085 * rende * folga)
	var quais := []
	for k: String in Atributos.pesos(Atributos.modalidade(ev())):
		if Atributos.grupo(k) == g:
			quais.append(k)
			d["atr"][k] = clampf(float(d["atr"].get(k, 0.0)) + 0.014 * rende * folga, -0.1, 0.22)
	d["energia"] = clampf(float(d["energia"]) - float(t[3]), 0.0, 1.0)
	d["forma"] = clampf(float(d["forma"]) + (0.10 if not cansado else -0.10), -1.0, 1.0)
	if g == "M":
		d["moral"] = clampf(float(d["moral"]) + 0.045, 0.05, 1.0)
	var risco := (0.015 if g in ["A", "M"] else 0.05) + maxf(0.0, 0.45 - float(d["energia"])) * (0.55 if g == "F" else 0.30)
	if randf() < risco and (d["lesao"] as Dictionary).is_empty():
		_machuca(randf_range(0.30, 1.05) if cansado else randf_range(0.2, 0.6))
		grava()
		return "Lesão %s no meio do treino. %s" % [d["lesao"]["onde"], "Vai precisar parar." if float(d["lesao"]["peso"]) > 0.75 else "Dá para competir com dor."]
	grava()
	if cansado:
		return "O corpo está no limite: o treino rendeu metade."
	return "Melhorou: %s." % ", ".join(quais.slice(0, 3).map(func(k: String) -> String: return Atributos.rotulo(k).to_lower())) if not quais.is_empty() else "Treino feito."


func _machuca(peso: float) -> void:
	var l: Array = [["coxa", "na coxa"], ["joelho", "no joelho"], ["ombro", "no ombro"], ["tornozelo", "no tornozelo"], ["costas", "nas costas"], ["punho", "no punho"]][randi() % 6]
	d["lesao"] = {"peso": snappedf(peso, 0.01), "parte": l[0], "onde": l[1]}
	anota("Lesão %s." % l[1])


# ------------------------------------------------------------------ fora da prova

## [chave, texto, [[resposta, o que acontece, {efeitos}], ...]]. Efeitos: energia, moral, forma, torcida, base, risco (chance de lesão).
const EVENTOS := [
	["patrocinio", "Uma marca de tênis quer seu rosto numa campanha. As fotos caem na semana do treino mais pesado.", [["Aceitar", "O cartaz ficou enorme. A perna ficou pesada.", {"torcida": 6.0, "energia": -0.16}], ["Recusar por enquanto", "Quem treina com você agradeceu.", {"moral": 0.05, "base": 0.003}]]],
	["escola", "Sua antiga escola pede uma visita. São trezentas crianças e um ginásio sem ar.", [["Ir e jogar com a turma", "Você saiu sem voz e com quarenta desenhos na mochila.", {"moral": 0.12, "torcida": 4.0, "energia": -0.08}], ["Mandar um vídeo", "Passaram o vídeo três vezes no recreio.", {"torcida": 1.5}]]],
	["rival", "Um rival disse na televisão que você ainda não ganhou de ninguém importante.", [["Responder na pista", "O recorte de jornal foi parar na porta do armário.", {"forma": 0.18, "moral": 0.03}], ["Responder na entrevista", "Rendeu manchete a semana inteira.", {"torcida": 5.0, "moral": -0.05}], ["Ligar para ele", "Era mal-entendido. Combinaram um treino juntos.", {"base": 0.006, "moral": 0.05}]]],
	["altitude", "A comissão oferece três semanas de treino na montanha, longe de casa.", [["Subir", "Dias frios, fôlego novo.", {"base": 0.012, "moral": -0.06, "energia": -0.10}], ["Ficar em casa", "Almoço de domingo em família.", {"moral": 0.07, "energia": 0.10}]]],
	["doenca", "Você acorda com febre a poucos dias da competição.", [["Parar tudo", "Dois dias de cama resolveram.", {"energia": 0.12, "forma": -0.16}], ["Treinar leve", "O corpo reclamou.", {"energia": -0.18, "risco": 0.10}]]],
	["tecnico", "Quem treina você quer mudar um detalhe do seu gesto, que já funciona.", [["Mudar agora", "Semanas estranhas, e então encaixou.", {"base": 0.014, "forma": -0.22}], ["Deixar para o fim do ano", "Anotado no caderno verde.", {"forma": 0.06}]]],
	["jovem", "Uma atleta de 14 anos pede para treinar ao seu lado por uma semana.", [["Topar", "Explicar o movimento fez você entender melhor.", {"moral": 0.10, "base": 0.004}], ["Pedir para depois", "Ela disse que espera.", {"moral": -0.03, "energia": 0.05}]]],
	["festa", "Aniversário de quem dividiu quarto com você na base. A festa é na véspera do treino longo.", [["Ir e voltar cedo", "Voltou nem tão cedo assim.", {"moral": 0.12, "energia": -0.12}], ["Mandar um presente", "Chegou uma foto da turma com um lugar vazio.", {"moral": -0.04, "energia": 0.05}]]],
	["documentario", "Uma equipe de filmagem quer acompanhar sua rotina por um mês.", [["Abrir a porta", "Todo mundo viu você perder a chave de casa.", {"torcida": 10.0, "moral": -0.03, "energia": -0.06}], ["Agradecer e recusar", "Treinos em silêncio.", {"forma": 0.10}]]],
	["equipamento", "Chegou um equipamento novo, mais leve e mais duro que o seu.", [["Trocar já", "As bolhas passaram. A sensação ficou.", {"base": 0.008, "risco": 0.08}], ["Testar aos poucos", "Sem pressa.", {"base": 0.003}]]],
	["familia", "Alguém da sua família vai operar na mesma semana da concentração.", [["Ficar com a família", "Deu tudo certo. Você chegou à concentração de alma leve.", {"moral": 0.14, "forma": -0.12}], ["Ir para a concentração", "Você atendeu o telefone em todos os intervalos.", {"forma": 0.10, "moral": -0.12}]]],
	["torcida", "Uma torcida organizada compôs uma música com o seu nome. É grudenta.", [["Cantar junto na internet", "Doze mil comentários.", {"torcida": 8.0, "moral": 0.06}], ["Só sorrir", "A música tocou no ônibus da equipe.", {"moral": 0.05}]]],
	["insonia", "Três noites sem dormir direito antes da próxima prova.", [["Procurar a psicóloga da equipe", "Ajudou mais do que você esperava.", {"moral": 0.12, "energia": 0.06}], ["Treinar até cansar", "Dormiu. De exaustão.", {"energia": -0.20, "forma": 0.08, "risco": 0.06}]]],
	["clube", "O clube onde você começou pode fechar por falta de dinheiro.", [["Organizar um evento", "O ginásio lotou. As portas seguem abertas.", {"torcida": 7.0, "energia": -0.14, "moral": 0.10}], ["Doar parte do prêmio", "Sem fotos, sem nota. O portão abriu na segunda-feira.", {"moral": 0.08}]]],
]


func _sorteia_evento() -> void:
	d["evento"] = {}
	if d["fim"] or randf() > 0.42:
		return
	var i := randi() % EVENTOS.size()
	if EVENTOS[i][0] == str(d.get("ultimo", "")):
		i = (i + 1) % EVENTOS.size()
	d["evento"] = {"k": EVENTOS[i][0]}
	d["ultimo"] = EVENTOS[i][0]


func evento() -> Array:
	var k := str((d["evento"] as Dictionary).get("k", ""))
	for e: Array in EVENTOS:
		if e[0] == k:
			return e
	return []


func responde(i: int) -> String:
	var e := evento()
	if e.is_empty():
		return ""
	var r: Array = e[2][i]
	var f: Dictionary = r[2]
	for k: String in ["energia", "moral", "forma", "torcida", "base"]:
		if f.has(k):
			d[k] = float(d[k]) + float(f[k])
	d["energia"] = clampf(float(d["energia"]), 0.05, 1.0)
	d["moral"] = clampf(float(d["moral"]), 0.05, 1.0)
	d["forma"] = clampf(float(d["forma"]), -1.0, 1.0)
	d["torcida"] = clampf(float(d["torcida"]), 0.0, 100.0)
	d["base"] = minf(float(d["base"]), float(d["teto"]))
	if randf() < float(f.get("risco", 0.0)) and (d["lesao"] as Dictionary).is_empty():
		_machuca(randf_range(0.25, 0.7))
	d["evento"] = {}
	grava()
	return r[1]


# ------------------------------------------------------------------ a ficha

## Medalhas da carreira por tipo de competição: [ouro, prata, bronze].
func medalhas(tipo: String) -> Array:
	var m := [0, 0, 0]
	for r: Dictionary in d["res"]:
		if str(r["tipo"]) == tipo and int(r["pos"]) in [1, 2, 3]:
			m[int(r["pos"]) - 1] += 1
	return m


## A mesma ficha de Historico.de, com o que o jogador viveu de verdade.
func ficha() -> Dictionary:
	var e := ev()
	var j := medalhas("J")
	var m := medalhas("M")
	var de_onde := Person.profile(pessoa(), e, false)
	var melhor := ""
	var melhor_v := 0.0
	var melhor_ano := 0
	for r: Dictionary in d["res"]:
		var v := str(r["txt"]).replace(".", "").replace(",", ".")
		if e.has("rm") and int(r["pos"]) > 0 and v.is_valid_float() and (melhor == "" or (float(v) < melhor_v if e.get("menor", false) else float(v) > melhor_v)):
			melhor = str(r["txt"])
			melhor_v = float(v)
			melhor_ano = int(r["ano"])
	var f := {"jogos": [], "mundiais": [], "ouro": j[0], "prata": j[1], "bronze": j[2], "m_ouro": m[0], "m_prata": m[1], "m_bronze": m[2], "desde": INICIO, "time": bool(e.get("time", false)), "prova": e["prova"],
		"continental": Historico.CONTINENTE[Historico.continente(d["pais"])][0], "continentais": [], "marca": melhor, "marca_ano": melhor_ano, "nacional": false, "ranking": ranking(),
		"nacionais": (d["res"] as Array).filter(func(r: Dictionary) -> bool: return r["tipo"] == "N" and int(r["pos"]) == 1).size(), "cidade": de_onde["cidade"], "inicio": 9, "clube": "Seleção de base", "tecnico": "", "tecnico_f": false, "como": "", "lesao": d["lesao"]}
	var linha := []
	for r: Dictionary in d["res"]:
		var x := {"ano": int(r["ano"]), "nome": "%s %d" % [r["nome"], int(r["ano"])] if str(r["tipo"]) == "M" else str(r["nome"]), "pos": int(r["pos"]) if int(r["pos"]) > 0 else 99}
		if r["tipo"] in ["J", "M"]:
			f["jogos" if r["tipo"] == "J" else "mundiais"].append(x)
		elif r["tipo"] == "C" and int(x["pos"]) <= 3:
			f["continentais"].append(x)
	for l: Array in d["diario"]:
		linha.append([int(l[0]), str(l[1]).trim_suffix("."), int(l[2]), 1 if int(l[2]) > 0 else 0])
	f["linha"] = linha
	var r := RandomNumberGenerator.new()
	r.seed = int(d["mundo"])
	var tn: Array = Person.pick_name(DB.country(d["pais"]), "f" if r.randf() < 0.4 else "m", r)
	f["tecnico"] = "%s %s" % [tn[0], tn[1]]
	f["clube"] = "%s de %s" % [Historico.LUGAR.get(str(e.get("forte", "")), "Esporte Clube"), de_onde["cidade"]]
	f["texto"] = "Aos %d anos, é %dº do ranking mundial. %s" % [idade(), f["ranking"], ("Soma %s em Jogos e Mundiais." % Historico.soma(j[0] + m[0], j[1] + m[1], j[2] + m[2])) if j[0] + j[1] + j[2] + m[0] + m[1] + m[2] > 0 else "Ainda busca a primeira grande medalha."]
	return f
