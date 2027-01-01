extends RefCounted
## As variações de cada posição do chão que mudam a luta: de onde se bate, de onde se passa, de onde se foge.
## O motor continua com as cinco posições de sempre (`gpos`); a variação mora em `FightEngine.ground_hold` e só vale
## enquanto a posição e quem está por cima forem os mesmos. O palco recebe o nome em `hold` e escolhe a postura.
##
##   pos    a posição a que pertence;
##   by     quem faz a mudança: 1 por cima, -1 por baixo;
##   acc    precisão dos golpes de quem está por cima; force, o peso deles;
##   pass   chance de avançar; sweep, de raspar; rise, de levantar; back, de recuperar espaço; esc, de embaralhar;
##   ride   quanto a posição se firma sozinha; sub, o encaixe de finalização de quem está por cima;
##   cost   fôlego de quem muda; wear, o fôlego de quem sustenta, a cada trecho.
const SPEC := {
	"aberta": {"pos": "guarda", "by": -1, "pass": 0.03, "sweep": 0.02, "rise": 0.03, "esc": 0.02, "cost": 0.004},
	"borboleta": {"pos": "guarda", "by": -1, "acc": -0.04, "force": -0.06, "pass": -0.03, "sweep": 0.08, "rise": 0.03, "esc": 0.02, "cost": 0.006, "wear": 0.001},
	"em_pe": {"pos": "guarda", "by": 1, "acc": -0.03, "force": 0.20, "pass": 0.08, "rise": 0.07, "esc": 0.06, "ride": -0.12, "cost": 0.006, "wear": 0.001},
	"norte_sul": {"pos": "lateral", "by": 1, "acc": -0.05, "force": -0.10, "pass": -0.03, "back": -0.05, "ride": 0.14, "sub": 0.02, "cost": 0.005},
	"joelho": {"pos": "lateral", "by": 1, "acc": 0.04, "force": 0.16, "pass": 0.07, "back": 0.07, "ride": -0.12, "cost": 0.006, "wear": 0.001},
	"alta": {"pos": "montada", "by": 1, "acc": 0.05, "force": 0.10, "back": -0.03, "ride": -0.05, "sub": 0.03, "cost": 0.006},
	"tartaruga": {"pos": "costas", "by": -1, "acc": 0.02, "force": -0.06, "rise": 0.11, "back": 0.03, "esc": 0.07, "ride": -0.16, "sub": -0.11, "cost": 0.007},
	"brucos": {"pos": "costas", "by": 1, "acc": 0.06, "force": 0.06, "back": -0.08, "esc": -0.02, "ride": 0.12, "sub": 0.02, "cost": 0.006},
}
## Finalizações que cada variação abre ou fecha. O que não está aqui fica com o peso do atleta.
const SUBS := {
	"": {"norte_sul": 0.35},
	"aberta": {"triangulo": 1.5, "omoplata": 1.6, "chave_calcanhar": 1.3, "botinha": 1.3, "guilhotina": 0.6},
	"borboleta": {"guilhotina": 1.9, "kimura": 1.4, "chave_calcanhar": 1.5, "chave_joelho": 1.4, "triangulo": 0.5, "chave_braco": 0.6, "omoplata": 0.4},
	"em_pe": {"botinha": 1.6, "chave_calcanhar": 1.7, "chave_joelho": 1.8, "chave_braco": 0.7},
	"norte_sul": {"norte_sul": 4.5, "kimura": 2.2, "americana": 0.4, "katagatame": 0.3, "chave_braco": 1.3},
	"joelho": {"chave_braco": 2.8, "darce": 1.4, "katagatame": 0.5, "norte_sul": 0.2},
	"alta": {"chave_braco": 2.0, "triangulo": 2.6, "katagatame": 0.6, "americana": 0.5},
	"tartaruga": {"neck_crank": 1.6, "mata_leao": 0.8, "twister": 0.4},
	"brucos": {"mata_leao": 1.7},
}
const NAMES := {"aberta": "guarda aberta", "borboleta": "guarda borboleta", "em_pe": "de pé na guarda", "norte_sul": "norte-sul",
	"joelho": "joelho na barriga", "alta": "montada alta", "tartaruga": "tartaruga", "brucos": "de bruços"}
## O comando de quem joga: cada um só aparece quando o corpo está no lugar certo.
const ORDER := "muda_"
const LABELS := {"muda_aberta": "Abrir guarda", "muda_borboleta": "Borboleta", "muda_em_pe": "Ficar de pé", "muda_norte_sul": "Norte-sul", "muda_joelho": "Joelho",
	"muda_alta": "Montada alta", "muda_tartaruga": "Virar de 4", "muda_brucos": "Achatar", "muda_ganchos": "Ganchos", "muda_base": "Firmar"}
const TEXTS := {
	"aberta": ["{a} abre a guarda e põe os pés no quadril de {b}."],
	"borboleta": ["{a} senta e engancha os dois pés: guarda borboleta.", "Guarda borboleta de {a}, que procura a raspagem."],
	"em_pe": ["{a} fica de pé dentro da guarda de {b}.", "{a} levanta, segura os tornozelos e procura passar."],
	"norte_sul": ["{a} gira para o norte-sul e pesa no peito de {b}."],
	"joelho": ["{a} põe o joelho na barriga de {b}!", "Joelho na barriga de {a}, com espaço para bater."],
	"alta": ["{a} sobe os joelhos até as axilas: montada alta.", "Montada alta de {a}, {b} perde os braços."],
	"tartaruga": ["{a} vira de quatro para não aceitar os cem quilos."],
	"brucos": ["{a} achata {b} de bruços e pesa o quadril."],
	"ganchos": ["{a} põe os dois ganchos nas costas de {b}!"],
	"base": ["{a} volta para a base e firma o peso."],
}


static func current(e: FightEngine) -> String:
	var name := e.ground_hold
	if name == "" or e.pos != "chao" or e.top != e.hold_top or String(SPEC[name].pos) != e.gpos:
		return ""
	return name


static func mod(e: FightEngine, key: String) -> float:
	var name := current(e)
	return float((SPEC[name] as Dictionary).get(key, 0.0)) if name != "" else 0.0


## Quanto a variação de agora favorece a finalização `sid`.
static func sub_weight(e: FightEngine, sid: String) -> float:
	var table: Dictionary = SUBS.get(current(e), {})
	return float(table.get(sid, 1.0))


## Para onde o lado `i` pode mudar daqui. "ganchos" e "base" voltam para a posição comum.
static func options(e: FightEngine, i: int) -> Array[String]:
	var out: Array[String] = []
	if e.pos != "chao" or e._submission != null or e.top not in [0, 1]:
		return out
	var now := current(e)
	var above := i == e.top
	match e.gpos:
		"guarda":
			if above:
				out.append("base" if now == "em_pe" else "em_pe")
			else:
				if now != "borboleta" and now != "em_pe":
					out.append("borboleta")
				if now != "aberta":
					out.append("aberta")
		"lateral":
			if above:
				for name: String in ["joelho", "norte_sul"]:
					out.append(name if name != now else "base")
			else:
				out.append("tartaruga")
		"montada":
			if above:
				out.append("base" if now == "alta" else "alta")
		"costas":
			if above:
				out.append("ganchos" if now != "" else "brucos")
				if now == "tartaruga":
					out.append("brucos")
	return out


## O que o atleta quer da posição, pelo jogo dele. Vazio quando prefere ficar onde está.
static func wish(e: FightEngine, i: int) -> String:
	var plan: Dictionary = e.plans[i]
	var fresh := float(e.s[i].st)
	if float(e.s[i].rock) > 0.45 or fresh < 0.12:
		return ""
	var now := current(e)
	var w := {}
	for name: String in options(e, i):
		var pull := 0.0
		match name:
			"em_pe": pull = 0.10 + 0.16 * e._tr(i, "gnp") + 0.10 * float(int(plan.por_cima) == 1) - 0.12 * e._tr(1 - i, "legs") + 0.08 * maxf(0.0, e._hip_space)
			"joelho": pull = 0.11 + 0.20 * e._tr(i, "gnp") + 0.05 * float(int(plan.por_cima) == 0)
			"norte_sul": pull = 0.09 + 0.12 * e._tr(i, "ride") + 0.08 * float(int(plan.por_cima) >= 1)
			"alta": pull = 0.16 + 0.12 * e._tr(i, "gnp") + 0.10 * float(int(plan.por_cima) == 1)
			"brucos": pull = 0.09 + 0.14 * e._tr(i, "ride") + 0.08 * e.pin_edge
			"ganchos": pull = 0.30 + 0.22 * e._tr(i, "back") if now == "tartaruga" else 0.20
			"base": pull = 0.24 + 0.26 * e._hip_space + 0.10 * float(int(plan.por_cima) == 2)
			"borboleta": pull = 0.24 + 0.13 * e._tr(i, "guard") + 0.07 * float(int(plan.por_baixo) == 1)
			"aberta": pull = 0.20 + 0.10 * e._tr(i, "guard") + 0.12 * e._tr(i, "legs")
			"tartaruga": pull = 0.26 + 0.13 * e._tr(i, "scramble") + 0.05 * float(int(plan.por_baixo) == 0) - 0.08 * e._tr(1 - i, "back")
		if pull > 0.0:
			w[name] = pull * lerpf(0.55, 1.0, fresh)
	var total := 0.0
	for name: String in w:
		total += w[name]
	if total <= 0.0 or e.rng.randf() >= minf(0.62, total):
		return ""
	return String(RngUtil.weighted_key(e.rng, w))


## A cada trecho os dois podem mudar de base. Não toma o lugar do golpe, da passagem ou da fuga.
static func work(e: FightEngine, i: int) -> void:
	var held := current(e)
	if held != "":
		var by := e.top if int(SPEC[held].by) == 1 else 1 - e.top
		e._spend(by, float((SPEC[held] as Dictionary).get("wear", 0.0)))
	var name := wish(e, i)
	if name != "":
		change(e, i, name)


## Muda de variação. O outro pode travar: quem perde a disputa gasta fôlego e continua onde estava.
static func change(e: FightEngine, i: int, name: String) -> bool:
	if name not in options(e, i):
		return false
	var above := i == e.top
	var o := 1 - i
	var edge := (e._at(i, "por_cima" if above else "por_baixo") - e._at(o, "por_baixo" if above else "por_cima")) / 170.0
	edge += (0.16 * e.pin_edge) if above else (0.20 * e._hip_space - 0.14 * e.pin_edge)
	edge += 0.05 * (float(e.s[i].st) - float(e.s[o].st))
	var base := {"base": 0.95, "ganchos": 0.60, "tartaruga": 0.62, "brucos": 0.62}.get(name, 0.78) as float
	e._spend(i, float((SPEC.get(name, {}) as Dictionary).get("cost", 0.004)))
	if e.rng.randf() >= clampf(base + edge, 0.15, 0.96) * lerpf(0.75, 1.0, e._support(i)):
		e._beat("disputa", 1 - e.top, {"attempt": "trava", "partial": not above, "hips": e._hip_space})
		return false
	var before := e.gpos
	if name == "tartaruga":
		# Virar de quatro entrega as costas, mas põe joelhos e mãos na lona para levantar.
		e.gpos = "costas"
		e._hip_space = maxf(e._hip_space, 0.12)
	e.ground_hold = "" if name in ["base", "ganchos"] else name
	e.hold_top = e.top
	if above and name != "base":
		# Trocar de base tira peso por um instante. Quem está por baixo ganha um pouco de espaço.
		e._hip_space = minf(1.0, e._hip_space + (0.05 if name in ["em_pe", "joelho", "alta"] else 0.0))
	if name == "ganchos":
		var rs: Array = e.round_stats.back()
		rs[i]["adv"] += 1
		e.s[i]["total"]["adv"] += 1
		e._hip_space *= 0.4
	e._beat("disputa", 1 - e.top, {"attempt": "troca", "to": name, "by": i, "partial": false, "hips": e._hip_space, "from": before})
	if e.narrate and (name in ["joelho", "tartaruga", "ganchos", "norte_sul"] or e.commentary_rng.randf() < 0.55):
		e._log(i, "chao", e._say(TEXTS[name], i))
	return true
