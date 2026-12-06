class_name Persona
extends RefCounted
## Personalidade do lutador: dois traços (`Fighter.traits`) que mexem no jogo e no rosto.
##
## Onde cada traço pesa:
## - balança (`weight_k`): disciplinado quase nunca erra o peso, preguiçoso erra o dobro;
## - treino (`train_k`): disciplinado evolui mais, preguiçoso menos;
## - fama (`fame_k`): falastrão, showman e encrenqueiro ganham nome mais rápido, humilde mais devagar;
## - aceitar luta (`accept_mod`): mercenário segue o dinheiro, guerreiro topa quase tudo, humilde não
##   se importa com adversário de ranking baixo, e o falastrão quer nome grande;
## - noite grande (`fight_mods`): frio cresce em luta principal e de cinturão, nervoso trava;
##   guerreiro aguenta mais (coração);
## - coletiva e semana da luta (FightWeek): falastrão e encrenqueiro arrumam confusão na coletiva
##   antes da luta (mais público, risco de multa); na pós-luta, humilde aceita conselho, os
##   esquentados se ofendem;
## - rosto: a expressão da foto segue o jeito dele (confiante, sério, sorriso tímido...).

const TRAITS := {
	"falastrao": {"name": "Falastrão", "desc": "Provoca todo mundo e vende a luta. A fama cresce rápido; quer adversário de nome.", "ex": [5, 2]},
	"humilde": {"name": "Humilde", "desc": "Respeita todo adversário e aceita conselho. Cresce devagar na mídia.", "ex": [1, 0]},
	"disciplinado": {"name": "Disciplinado", "desc": "Camp sério: evolui mais no treino e quase nunca erra o peso.", "ex": [3, 0]},
	"preguicoso": {"name": "Preguiçoso", "desc": "Treina no automático e sofre na balança.", "ex": [0, 1]},
	"encrenqueiro": {"name": "Encrenqueiro", "desc": "Briga na coletiva, rende manchete e às vezes multa.", "ex": [9, 3]},
	"frio": {"name": "Frio", "desc": "Não sente a pressão: rende mais em luta principal e de cinturão.", "ex": [0, 3]},
	"nervoso": {"name": "Nervoso", "desc": "Sente o peso das noites grandes e trava um pouco.", "ex": [8, 0]},
	"mercenario": {"name": "Mercenário", "desc": "Luta por dinheiro: bolsa maior convence, bolsa da tabela não.", "ex": [5, 8]},
	"guerreiro": {"name": "Guerreiro", "desc": "Gosta da guerra: topa quase qualquer luta e aguenta mais quando apanha.", "ex": [3, 5]},
	"showman": {"name": "Showman", "desc": "Luta para a plateia: nocaute bonito vira fama em dobro.", "ex": [2, 5]},
}
## Pares que não combinam no mesmo lutador.
const CLASH := [["falastrao", "humilde"], ["disciplinado", "preguicoso"], ["frio", "nervoso"], ["mercenario", "guerreiro"]]


static func make(f: Fighter, rng: RandomNumberGenerator, culture: String = "") -> void:
	var wts := {"falastrao": 1.0, "humilde": 1.2, "disciplinado": 1.3, "preguicoso": 0.7, "encrenqueiro": 0.6, "frio": 0.9,
		"nervoso": 0.6, "mercenario": 0.8, "guerreiro": 1.0, "showman": 0.7}
	for c: String in culture.split("+"):
		if c in ["dag", "chech", "kz", "uz", "tj", "jp", "kr"]:
			wts["humilde"] *= 2.0
			wts["disciplinado"] *= 1.8
			wts["falastrao"] *= 0.3
			wts["showman"] *= 0.4
	if f.nation in ["USA", "IRL", "GBR", "BRA", "MEX"]:
		wts["falastrao"] *= 1.5
		wts["showman"] *= 1.4
	if Styles.family(f.base) == "trocacao":
		wts["showman"] *= 1.3
		wts["guerreiro"] *= 1.2
	var out: Array = []
	for _i in 2:
		var pool := {}
		for k: String in wts:
			if out.has(k) or _clashes(k, out):
				continue
			pool[k] = wts[k]
		out.append(String(RngUtil.weighted_key(rng, pool)))
	f.traits = out
	# Expressão da foto pelo primeiro traço (a não ser que alguém já tenha escolhido no editor).
	if not f.look.has("ex"):
		var ex: Array = (TRAITS[out[0]] as Dictionary)["ex"]
		f.look["ex"] = int(ex[0] if rng.randf() < 0.65 else ex[1])


static func _clashes(k: String, have: Array) -> bool:
	for pair: Array in CLASH:
		if pair.has(k) and (have.has(pair[0]) or have.has(pair[1])):
			return true
	return false


static func has(f: Fighter, t: String) -> bool:
	return f != null and f.traits.has(t)


static func name_of(t: String) -> String:
	return String((TRAITS.get(t, {}) as Dictionary).get("name", t))


static func desc_of(t: String) -> String:
	return String((TRAITS.get(t, {}) as Dictionary).get("desc", ""))


static func label(f: Fighter) -> String:
	return " · ".join(f.traits.map(func(t: String) -> String: return name_of(t)))


## Intensidades individuais dos traços. Derivadas de dados persistidos, sem RNG do mundo.
## Dois disciplinados não têm exatamente a mesma rotina nem a mesma resposta à pressão.
static func profile(f: Fighter) -> Dictionary:
	var key := hash([f.id,f.first,f.last,f.traits])
	if f.has_meta(&"persona_profile") and f.get_meta(&"persona_key",0)==key:
		return f.get_meta(&"persona_profile")
	var r := RandomNumberGenerator.new()
	r.seed = hash([f.id,f.first,f.last,"persona-v1"])
	var p := {}
	for axis: String in ["discipline","composure","ambition","boldness","coachability"]:
		p[axis] = r.randf_range(0.30,0.70)
	var influences := {"disciplinado":{"discipline":0.35},"preguicoso":{"discipline":-0.35},
		"frio":{"composure":0.35},"nervoso":{"composure":-0.35},
		"guerreiro":{"boldness":0.30},"mercenario":{"ambition":0.25},
		"humilde":{"coachability":0.28},"encrenqueiro":{"coachability":-0.24,"boldness":0.15},
		"falastrao":{"ambition":0.15},"showman":{"boldness":0.18}}
	for t: String in f.traits:
		for axis: String in influences.get(t,{}):
			p[axis] = clampf(float(p[axis])+float(influences[t][axis]),0.05,0.95)
	f.set_meta(&"persona_key",key)
	f.set_meta(&"persona_profile",p)
	return p

static func weight_k(f: Fighter) -> float:
	return lerpf(1.95,0.30,float(profile(f).discipline))

static func train_k(f: Fighter) -> float:
	var p := profile(f)
	return 0.76+float(p.discipline)*0.42+float(p.coachability)*0.08


static func fame_k(f: Fighter, finish: bool) -> float:
	var k := 1.0
	if has(f, "falastrao"):
		k *= 1.5
	if has(f, "encrenqueiro"):
		k *= 1.25
	if has(f, "humilde"):
		k *= 0.8
	if has(f, "showman") and finish:
		k *= 2.0
	return k


## Ajuste na chance de aceitar uma luta (`rank_gap` > 0: adversário abaixo no ranking).
static func accept_mod(f: Fighter, rank_gap: int, mult: float, short_notice: bool) -> float:
	var p := 0.0
	if has(f, "mercenario"):
		p += (mult - 1.25) * 0.4
	if has(f, "guerreiro"):
		p += 0.12 + (0.1 if short_notice else 0.0)
	if has(f, "humilde") and rank_gap > 5:
		p += 0.15
	if has(f, "falastrao") and rank_gap > 5:
		p -= 0.1
	if has(f, "nervoso") and short_notice:
		p -= 0.1
	var temperament := profile(f)
	p += (float(temperament.boldness)-0.5)*(0.1 if short_notice else 0.04)
	p += (float(temperament.ambition)-0.5)*clampf(-rank_gap/10.0,-1.0,1.0)*0.08
	return p


## Modificadores de atributo na noite (somados aos da pesagem).
static func fight_mods(f: Fighter, big: bool) -> Dictionary:
	var m := {}
	var p := profile(f)
	if big:
		# Experiência amortece a reação à pressão, sem transformar nervosismo em incapacidade.
		var experience := minf(0.35,f.fights()/100.0)
		var response := (float(p.composure)-0.5)*(1.0-experience)
		m["qi"] = response*10.0
		m["cardio"] = minf(0.0,response)*6.0
	if has(f,"guerreiro"):
		m["coracao"] = 2.0+float(p.boldness)*3.0
	return m


## Esquentado: arruma confusão na coletiva antes da luta.
static func hothead(f: Fighter) -> bool:
	return has(f, "falastrao") or has(f, "encrenqueiro")


# --- Gente muda --------------------------------------------------------------------------------

## Uma vez por ano a carreira mexe no jeito do lutador: o nervoso que virou campeão perde o medo,
## o falastrão que só apanha baixa a bola, o encrenqueiro sossega com a idade, o veterano passa a
## pensar no dinheiro, o preguiçoso pega no tranco com técnico exigente, o guerreiro que levou
## nocautes demais passa a hesitar. Sorteio por hash (não mexe no sorteio do mundo).
static func evolve(w: GameWorld, f: Fighter) -> void:
	if f.retired or not f.is_pro() or f.traits.size() < 2:
		return
	var age := w.age_of(f)
	var last: Array = f.history.slice(maxi(0, f.history.size() - 4))
	var losses := last.filter(func(h: Dictionary) -> bool: return String(h.get("res", "")) == "D").size()
	var title_fights := f.history.filter(func(h: Dictionary) -> bool: return bool(h.get("title", false))).size()
	var champ := int(w.champions.get(f.division, -1)) == f.id
	var r := float(absi(hash([w.seed, w.year(), f.id, "muda"])) % 1000) / 1000.0
	var from := ""
	var to := ""
	var why := ""
	if has(f, "nervoso") and (champ or title_fights >= 2) and r < 0.35:
		from = "nervoso"
		to = "frio"
		why = "as noites grandes viraram rotina"
	elif has(f, "falastrao") and losses >= 3 and r < 0.3:
		from = "falastrao"
		to = "humilde"
		why = "as derrotas ensinaram"
	elif has(f, "encrenqueiro") and age >= 33 and r < 0.25:
		from = "encrenqueiro"
		to = "frio"
		why = "a idade acalmou"
	elif has(f, "preguicoso") and w.is_user_fighter(f) and Crew.has_pers(w.team(f.team_id), "exigente") and r < 0.25:
		from = "preguicoso"
		to = "disciplinado"
		why = "o técnico exigente pegou no pé"
	elif has(f, "guerreiro") and Health.recent_kos(w, f) >= 2 and r < 0.25:
		from = "guerreiro"
		to = "nervoso" if not has(f, "frio") else "humilde"
		why = "os nocautes deixaram marca"
	elif age >= 33 and not has(f, "mercenario") and not has(f, "guerreiro") and r < 0.1:
		from = String(f.traits[1])
		to = "mercenario"
		why = "começou a pensar no pé-de-meia"
	elif champ and has(f, "humilde") and f.title_defenses >= 3 and r < 0.15:
		from = "humilde"
		to = "showman"
		why = "o cinturão mudou o tamanho dele"
	if from == "" or to == "" or has(f, to):
		return
	var other: Array = f.traits.filter(func(t: String) -> bool: return t != from)
	if _clashes(to, other):
		return
	var i := f.traits.find(from)
	if i < 0:
		return
	f.traits[i] = to
	if w.is_user_fighter(f) or w.is_followed(f) or w.rank_of(f) <= 5:
		w.add_news("perfil", "%s mudou: %s. Deixa de ser %s e passa a ser %s." % [f.display_name(), why, name_of(from).to_lower(), name_of(to).to_lower()], [f.id], w.is_user_fighter(f))
