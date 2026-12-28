class_name Atributos
extends RefCounted
## Atributos próprios de cada modalidade (data/atributos.json), jeito de competir e condição do dia.
##
## Um velocista tem largada, aceleração, velocidade máxima; um tenista, saque, devolução, direita. A média ponderada dos
## atributos de um atleta é a `forca` dele, então o equilíbrio das provas que ainda leem só a força continua igual.
## Tudo sai da semente do atleta, sem gastar sorteios da prova. Para ler: `Atributos.v(pessoa, "saque")`, de 0 a 1, na
## mesma escala de `forca` (0,3 fraco, 0,6 bom, 0,8 elite, 1 fora de série), já com idade, forma, cansaço e lesão.

const GRUPOS := {"F": "Físico", "T": "Técnico", "A": "Tático", "M": "Mental"}

## Jeito de competir. agr = ataca mais; risco = aceita a jogada difícil; ritmo = começa forte (1) ou guarda (0);
## ler = lê o adversário; var = oscila de um lance para o outro; fecha = protege vantagem e espera o erro.
## g = quanto cada grupo de atributos sobe ou desce para quem compete assim.
const Specialty := preload("res://scripts/core/specialty.gd")
const ESTILOS := {
	"agressivo":    {"nome": ["Agressivo", "Agressiva"], "agr": 0.85, "risco": 0.72, "ritmo": 0.70, "ler": 0.42, "var": 0.55, "fecha": 0.20, "g": {"F": 0.02, "T": 0.0, "A": -0.03, "M": 0.0}},
	"conservador":  {"nome": ["Conservador", "Conservadora"], "agr": 0.28, "risco": 0.20, "ritmo": 0.35, "ler": 0.55, "var": 0.22, "fecha": 0.80, "g": {"F": -0.01, "T": 0.01, "A": 0.02, "M": 0.02}},
	"explosivo":    {"nome": ["Explosivo", "Explosiva"], "agr": 0.70, "risco": 0.60, "ritmo": 0.90, "ler": 0.38, "var": 0.60, "fecha": 0.25, "g": {"F": 0.05, "T": -0.02, "A": -0.03, "M": -0.02}},
	"tecnico":      {"nome": ["Técnico", "Técnica"], "agr": 0.48, "risco": 0.45, "ritmo": 0.50, "ler": 0.60, "var": 0.30, "fecha": 0.45, "g": {"F": -0.03, "T": 0.04, "A": 0.01, "M": 0.0}},
	"defensivo":    {"nome": ["Defensivo", "Defensiva"], "agr": 0.22, "risco": 0.25, "ritmo": 0.40, "ler": 0.68, "var": 0.28, "fecha": 0.90, "g": {"F": 0.0, "T": 0.0, "A": 0.03, "M": 0.01}},
	"estrategista": {"nome": ["Estrategista", "Estrategista"], "agr": 0.50, "risco": 0.42, "ritmo": 0.30, "ler": 0.88, "var": 0.32, "fecha": 0.55, "g": {"F": -0.03, "T": 0.0, "A": 0.06, "M": 0.02}},
	"inconstante":  {"nome": ["Inconstante", "Inconstante"], "agr": 0.60, "risco": 0.78, "ritmo": 0.62, "ler": 0.45, "var": 0.95, "fecha": 0.25, "g": {"F": 0.02, "T": 0.02, "A": 0.0, "M": -0.07}},
	"equilibrado":  {"nome": ["Equilibrado", "Equilibrada"], "agr": 0.50, "risco": 0.48, "ritmo": 0.50, "ler": 0.55, "var": 0.40, "fecha": 0.50, "g": {"F": 0.0, "T": 0.0, "A": 0.0, "M": 0.0}},
}
# o temperamento puxa para dois ou três jeitos de competir, mas não obriga
const PUXA := {
	"calmo": ["conservador", "tecnico", "estrategista"], "explosivo": ["explosivo", "agressivo", "inconstante"], "showman": ["agressivo", "inconstante", "explosivo"],
	"timido": ["defensivo", "tecnico", "conservador"], "focado": ["tecnico", "estrategista", "equilibrado"], "brincalhao": ["inconstante", "equilibrado", "agressivo"],
	"frio": ["estrategista", "defensivo", "conservador"], "emotivo": ["inconstante", "agressivo", "explosivo"],
}
## Funções nos esportes coletivos: quanto cada atributo se afasta da média do time. Quem monta o time põe p["funcao"].
const FUNCOES := {
	"goleiro": {"goleiro": 0.30, "finalizacao": -0.30, "arremesso": -0.22, "conducao": -0.22, "velocidade": -0.12, "desarme": -0.18, "passe": -0.06},
	"defensor": {"desarme": 0.10, "defesa": 0.10, "fisico": 0.08, "cabeceio": 0.08, "finalizacao": -0.14, "conducao": -0.06, "tatica": 0.04, "tackle": 0.08, "contato": 0.06},
	"lateral": {"velocidade": 0.08, "resistencia": 0.08, "passe": 0.02, "finalizacao": -0.08, "cabeceio": -0.06},
	"meio": {"passe": 0.09, "visao": 0.10, "resistencia": 0.05, "tatica": 0.04, "finalizacao": -0.02, "cabeceio": -0.05},
	"atacante": {"finalizacao": 0.12, "conducao": 0.07, "velocidade": 0.07, "arremesso": 0.09, "desarme": -0.14, "defesa": -0.08, "tatica": -0.05},
	"armador": {"passe": 0.12, "drible": 0.10, "visao": 0.12, "tres": 0.04, "rebote": -0.18, "impulsao": -0.05, "levantamento": 0.24, "cortada": -0.16, "bloqueio": -0.06},
	"ala": {"infiltracao": 0.07, "tres": 0.06, "arremesso": 0.05, "defesa": 0.02, "cortada": 0.05, "recepcao": 0.05},
	"pivo": {"rebote": 0.14, "impulsao": 0.05, "defesa": 0.05, "fisico": 0.12, "tres": -0.22, "drible": -0.16, "passe": -0.06, "velocidade": -0.08, "bloqueio": 0.14, "recepcao": -0.12, "defesa_fundo": -0.10},
	"libero": {"recepcao": 0.18, "defesa_fundo": 0.18, "cortada": -0.30, "bloqueio": -0.30, "impulsao": -0.12, "saque": -0.10},
	"arremessador": {"arremessador": 0.16, "velocidade_bola": 0.16, "boliche": 0.16, "rebatida": -0.24, "potencia_taco": -0.20, "bases": -0.08},
	"rebatedor": {"rebatida": 0.08, "potencia_taco": 0.08, "selecao": 0.05, "arremessador": -0.24, "velocidade_bola": -0.20, "boliche": -0.24},
}
const LESOES := [["coxa", "Incômodo na coxa"], ["joelho", "Joelho enfaixado"], ["ombro", "Ombro sensível"], ["tornozelo", "Tornozelo em recuperação"], ["costas", "Dor nas costas"], ["punho", "Punho com proteção"], ["panturrilha", "Panturrilha pesada"]]

static var _dados := {}
static var _prova := {}             # id da prova -> modalidade


static func dados() -> Dictionary:
	if _dados.is_empty():
		var d := DB.read("atributos")
		for m: String in d.get("provas", {}):
			for id: String in d["provas"][m]:
				_prova[id] = m
		_dados = d
	return _dados


## Chave da modalidade de uma prova. Prova nova: ponha "mod": "velocidade_curva" nela, em esportes.json.
static func modalidade(ev: Dictionary) -> String:
	dados()
	return str(ev.get("mod", _prova.get(str(ev.get("id", "")), "")))


static func pesos(mod: String) -> Dictionary:
	return dados()["modalidades"].get(mod, {}).get("pesos", {})


static func rotulo(k: String) -> String:
	return str(dados()["chaves"].get(k, [k.capitalize(), "T"])[0])


static func grupo(k: String) -> String:
	return str(dados()["chaves"].get(k, [k, "T"])[1])


## Dá ao atleta os atributos da modalidade, o jeito de competir e a condição do dia. sd é a semente dos Jogos.
static func prepara(p: Dictionary, ev: Dictionary, sd := 0) -> void:
	var mod := modalidade(ev)
	if p.has("atr") or pesos(mod).is_empty():
		return
	p["mod"] = mod
	var r := RandomNumberGenerator.new()
	r.seed = int(p["semente"]) + 550007
	if not ESTILOS.has(p.get("estilo", "")):
		var op: Array = PUXA.get(str(p.get("traco", "")), ["equilibrado"])
		p["estilo"] = op[r.randi() % op.size()] if r.randf() < 0.62 else ESTILOS.keys()[r.randi() % ESTILOS.size()]
	p["forca_base"] = float(p["forca"])
	p["cond"] = _condicao(p, mod, r, sd)
	_sorteia(p, mod, r)
	p["forca"] = clampf(float(p["forca_base"]) + ajuste(p), 0.25, 1.05)


## Atributos em volta da força: função em campo, físico do corpo, idade, jeito e um pouco de cada um.
static func _sorteia(p: Dictionary, mod: String, r: RandomNumberGenerator) -> void:
	var w := pesos(mod)
	var est: Dictionary = ESTILOS[p["estilo"]]
	var fun: Dictionary = FUNCOES.get(str(p.get("funcao", "")), {})
	var corpo := Person.Physique.fitness(p.get("spec", {}))
	var fis := {"potencia": corpo.power, "forca": corpo.power, "explosao": corpo.power, "poder": corpo.power, "impulsao": corpo.power, "fisico": corpo.balance, "base": corpo.balance,
		"equilibrio": corpo.balance, "aceleracao": corpo.acceleration, "sprint": corpo.acceleration, "largada": corpo.acceleration, "deslocamento": corpo.agility, "pes": corpo.agility, "evasao": corpo.agility,
		"alcance": corpo.reach, "envergadura": corpo.reach, "bloqueio": corpo.reach, "rebote": corpo.reach, "resistencia": corpo.endurance, "limiar": corpo.endurance, "lactato": corpo.endurance}
	var idade := float(p.get("spec", {}).get("idade", 26))
	var pico := float(dados()["modalidades"][mod]["pico"])
	var passou := clampf((idade - pico) / 8.0, -1.0, 1.5)
	var out := {}
	var soma := 0.0
	var peso := 0.0
	for k: String in w:
		var g := grupo(k)
		var d := r.randfn(0.0, 0.075) + float(est["g"].get(g, 0.0)) + float(fun.get(k, 0.0))
		if fis.has(k):
			d += (float(fis[k]) - 1.0) * 1.6
		# o corpo cai depois do pico; a leitura e a cabeça seguem subindo
		d += {"F": -0.045, "T": 0.012, "A": 0.040, "M": 0.035}[g] * passou
		out[k] = d
	Specialty.train(p,mod,out,w)
	for k: String in out:
		soma += float(out[k]) * float(w[k])
		peso += float(w[k])
	var meio := soma / maxf(peso, 0.01)
	var base := float(p["forca_base"])
	# Mantém a média ponderada até nos extremos. Uma vantagem do
	# atacante sai da defesa, sem criar força ao escolher uma posição.
	var spread := 1.0
	for k: String in out:
		if float(w[k]) == 0.0:
			continue
		var delta := float(out[k]) - meio
		if delta > 0.0:
			spread = minf(spread, (1.12 - base) / delta)
		elif delta < 0.0:
			spread = minf(spread, (0.12 - base) / delta)
	for k: String in out:
		var delta := float(out[k]) - meio
		out[k] = clampf(base + delta * (spread if float(w[k]) > 0.0 else 1.0), 0.12, 1.12)
	p["atr"] = out


## Idade, forma, confiança, experiência, cansaço acumulado e lesão. Quase todo mundo chega inteiro; um em catorze, não.
static func _condicao(p: Dictionary, mod: String, r: RandomNumberGenerator, sd: int) -> Dictionary:
	var idade := float(p.get("spec", {}).get("idade", 26))
	var pico := float(dados()["modalidades"][mod]["pico"])
	var fr := RandomNumberGenerator.new()
	fr.seed = int(p["semente"]) + sd * 7919 + 13
	var c := {
		"forma": snappedf(clampf(fr.randfn(0.0, 0.42), -1.0, 1.0), 0.01),
		"confianca": snappedf(clampf(fr.randfn(0.55, 0.16), 0.1, 1.0), 0.01),
		"experiencia": snappedf(clampf((idade - 18.0) / 14.0 + r.randfn(0.0, 0.10), 0.02, 1.0), 0.01),
		"fadiga": 0.0, "lesao": 0.0, "lesao_onde": "", "lesao_txt": "",
		"idade": snappedf(-clampf(pow(absf(idade - pico) / 9.0, 2.0), 0.0, 1.2), 0.01),
		"potencial": snappedf(clampf(float(p["forca_base"]) + maxf(0.0, pico - idade) * 0.018 + absf(r.randfn(0.0, 0.03)), 0.3, 1.05), 0.01),
	}
	if fr.randf() < 0.07:
		var l: Array = LESOES[fr.randi() % LESOES.size()]
		c["lesao"] = snappedf(fr.randf_range(0.15, 0.6), 0.01)
		c["lesao_onde"] = l[0]
		c["lesao_txt"] = l[1]
	return c


## Quanto a condição muda a força do atleta hoje (em geral entre -0,07 e +0,05).
static func ajuste(p: Dictionary) -> float:
	var c: Dictionary = p.get("cond", {})
	if c.is_empty():
		return 0.0
	var general := 0.045 * float(c["forma"]) + 0.03 * (float(c["confianca"]) - 0.55) + 0.02 * float(c["idade"]) - 0.12 * float(c["fadiga"]) - 0.11 * float(c["lesao"])
	# O motor também lê a força geral em provas decididas numa jogada.
	# Pondera os fundamentos do dia com os pesos da própria prova.
	# Combinar as duas leituras evita somar a mesma lesão duas vezes.
	var weights := pesos(str(p.get("mod", "")))
	var weighted := 0.0
	var total := 0.0
	for key: String in weights:
		weighted += _today(p, key) * float(weights[key])
		total += float(weights[key])
	if total <= 0.0:
		return general
	return lerpf(general, weighted / total - float(p["forca_base"]), 0.45)


## Recalcula a força depois de mexer na condição (cansaço entre as fases, lesão que piora, confiança que muda).
static func refaz(p: Dictionary) -> void:
	if p.has("cond"):
		p["forca"] = clampf(float(p["forca_base"]) + ajuste(p), 0.25, 1.05)


## Atributo de hoje, 0 a 1. Sem ele (outra modalidade, árbitro), devolve a força do atleta.
static func v(p: Dictionary, k: String) -> float:
	var a: Dictionary = p.get("atr", {})
	if not a.has(k):
		return float(p.get("forca", 0.6))
	return clampf(_today(p, k), 0.05, 1.0)


# A média é calculada antes do limite individual para não penalizar
# a especialização dos atletas que já estão perto do teto da escala.
static func _today(p: Dictionary, k: String) -> float:
	var c: Dictionary = p["cond"]
	var x := float(p["atr"][k])
	match grupo(k):
		"F": x += 0.06 * float(c["forma"]) + 0.03 * float(c["idade"]) - 0.20 * float(c["fadiga"]) - 0.16 * float(c["lesao"])
		"T": x += 0.03 * float(c["forma"]) - 0.08 * float(c["fadiga"]) - 0.08 * float(c["lesao"])
		"A": x += 0.02 * float(c["forma"]) - 0.05 * float(c["fadiga"])
		"M": x += 0.12 * (float(c["confianca"]) - 0.55) + 0.05 * (float(c["experiencia"]) - 0.5) - 0.05 * float(c["fadiga"])
	return x


## Atributo em volta de 1: `Atributos.k(p, "saque", 0.06)` vai de 0,94 a 1,06. Serve de multiplicador sem mudar a média.
static func k(p: Dictionary, chave: String, faixa := 0.06) -> float:
	return 1.0 + clampf((v(p, chave) - float(p.get("forca", 0.6))) / 0.22, -1.0, 1.0) * faixa


# Que qualidades de jogo mudam a resposta do corpo. O alcance é anatômico.
const MOVEMENT := {
	"acceleration": ["aceleracao", "largada", "velocidade", "vel_max", "explosao", "sprint", "arrancada", "gate"],
	"power": ["potencia", "impulsao", "fisico", "poder", "forca", "contato", "cortada", "arremesso", "finalizacao"],
	"agility": ["deslocamento", "pes", "rapidez", "evasao", "drible", "conducao", "finta", "antecipacao"],
	"balance": ["base", "equilibrio", "recepcao", "defesa", "desarme", "dominio", "rebote"],
	"endurance": ["resistencia", "economia", "lactato", "limiar", "resist_vel", "sofrimento", "ritmo"],
}


## Distribui a mesma capacidade física entre valências da modalidade.
## O ajuste é relativo ao próprio atleta, sem aplicar a força do time
## nem a dificuldade duas vezes. Conserva os limites físicos do motor.
static func fitness(p: Dictionary, body: Dictionary) -> Dictionary:
	var ratings: Dictionary = p.get("atr", {})
	if ratings.is_empty():
		return body
	var delta := {}
	var mean := 0.0
	for axis: String in MOVEMENT:
		var sum := 0.0
		var count := 0
		for key: String in MOVEMENT[axis]:
			if ratings.has(key):
				sum += v(p, key) - float(p["forca"])
				count += 1
		var shift := clampf(sum / maxi(count, 1), -0.25, 0.25) * 0.075
		delta[axis] = shift
		mean += shift / MOVEMENT.size()
	# O que encostar em um limite volta para as demais valências.
	var out := body.duplicate()
	for axis: String in delta:
		out[axis] = float(body[axis]) + float(delta[axis]) - mean
	for pass_id in delta.size():
		var excess := 0.0
		for axis: String in delta:
			var adjusted := clampf(float(out[axis]), 0.96, 1.04)
			excess += float(out[axis]) - adjusted
			out[axis] = adjusted
		if absf(excess) < 0.000001:
			break
		var free_axes := []
		for axis: String in delta:
			if (float(out[axis]) < 1.04 if excess > 0.0 else float(out[axis]) > 0.96):
				free_axes.append(axis)
		for axis: String in free_axes:
			out[axis] += excess / free_axes.size()
	out.make_read_only()
	return out


static func estilo(p: Dictionary) -> Dictionary:
	return ESTILOS.get(str(p.get("estilo", "")), ESTILOS["equilibrado"])


## Nome do jeito de competir, no gênero do atleta.
static func estilo_nome(p: Dictionary) -> String:
	return str(estilo(p)["nome"][1 if str(p.get("sexo", "m")) == "f" else 0])


## Os atributos em ordem, para a ficha: [[chave, rótulo, grupo, valor], ...]. n > 0 devolve só os n melhores.
static func lista(p: Dictionary, n := 0) -> Array:
	var out: Array = []
	for c: String in p.get("atr", {}):
		if float(pesos(str(p["mod"])).get(c, 0.0)) <= 0.0 and str(p.get("funcao", "")) != c:
			continue
		out.append([c, rotulo(c), grupo(c), v(p, c)])
	if n > 0:
		out.sort_custom(func(a: Array, b: Array) -> bool: return float(a[3]) > float(b[3]))
		out = out.slice(0, n)
	return out


## Ponto forte e ponto fraco em relação à própria média: [chave, chave].
static func extremos(p: Dictionary) -> Array:
	var l := lista(p)
	if l.is_empty():
		return ["", ""]
	l.sort_custom(func(a: Array, b: Array) -> bool: return float(a[3]) > float(b[3]))
	return [l[0][0], l[-1][0]]


## Uma linha sobre o dia do atleta, ou vazio quando não há nada a dizer.
static func recado(p: Dictionary) -> String:
	var c: Dictionary = p.get("cond", {})
	if c.is_empty():
		return ""
	if float(c["lesao"]) > 0.0:
		return str(c["lesao_txt"])
	if float(c["fadiga"]) > 0.35:
		return "Pernas pesadas das fases anteriores"
	if float(c["forma"]) > 0.55:
		return "Melhor fase da temporada"
	if float(c["forma"]) < -0.55:
		return "Busca ritmo depois de um começo de ano ruim"
	if float(c["confianca"]) > 0.80:
		return "Confiança em alta"
	if float(c["experiencia"]) < 0.12:
		return "Estreia em Jogos"
	return ""
