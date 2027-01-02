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
## - rosto: a expressão da foto segue o jeito dele (confiante, sério, sorriso tímido...);
## - jeito de lutar (1.34): estrategista lê melhor a luta, matador bate mais forte e se expõe,
##   cauteloso fecha a guarda e quase não tenta golpe bonito, showman tenta mais; o plano do corner
##   (`plan`) e a escolha de golpes (`strike_k`) seguem o temperamento;
## - rotina (1.34): rato de academia evolui mais e se machuca mais no treino, baladeiro sofre na
##   balança e é querido pela torcida, leal renova mais fácil, líder faz a equipe treinar melhor.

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
	"showman": {"name": "Showman", "desc": "Luta para a plateia: tenta o golpe bonito, e nocaute bonito vira fama em dobro.", "ex": [2, 5]},
	"estrategista": {"name": "Estrategista", "desc": "Estuda o adversário a semana inteira: segue o plano e lê a luta melhor que os outros.", "ex": [0, 3]},
	"matador": {"name": "Matador", "desc": "Entra para acabar: bate mais forte, se expõe mais e vai na cabeça. Nocaute rende mais fama.", "ex": [9, 3]},
	"cauteloso": {"name": "Cauteloso", "desc": "Luta para não perder: guarda alta, poucos riscos, pensa duas vezes antes de aceitar luta.", "ex": [1, 0]},
	"obcecado": {"name": "Rato de academia", "desc": "Mora no tatame: evolui mais que todo mundo e chega mais inteiro no fim da luta, mas se machuca mais no treino.", "ex": [3, 0]},
	"festeiro": {"name": "Baladeiro", "desc": "Gosta da noite: rende menos no treino, sofre na balança e a torcida adora.", "ex": [5, 2]},
	"leal": {"name": "Leal", "desc": "Veste a camisa da equipe: renova com mais facilidade e reclama menos da divisão da bolsa.", "ex": [1, 2]},
	"lider": {"name": "Líder", "desc": "Puxa o treino: a equipe inteira evolui um pouco mais com ele no tatame.", "ex": [3, 2]},
}
## Pares que não combinam no mesmo lutador.
const CLASH := [["falastrao", "humilde"], ["disciplinado", "preguicoso"], ["frio", "nervoso"], ["mercenario", "guerreiro"],
	["festeiro", "disciplinado"], ["festeiro", "obcecado"], ["obcecado", "preguicoso"], ["cauteloso", "guerreiro"],
	["cauteloso", "matador"], ["cauteloso", "showman"], ["leal", "mercenario"], ["lider", "preguicoso"]]
## Golpes de quem quer aparecer (o showman tenta mais, o cauteloso quase nunca).
const FLASHY := ["chute_giratorio", "chute_rodado", "backfist", "cotovelada_giratoria", "joelhada_voadora", "superman",
	"chute_machado", "chute_frontal_rosto", "chute_pergunta", "chute_meia_lua", "chute_voador", "chute_gancho"]


static func make(f: Fighter, rng: RandomNumberGenerator, culture: String = "") -> void:
	var wts := {"falastrao": 1.0, "humilde": 1.2, "disciplinado": 1.3, "preguicoso": 0.7, "encrenqueiro": 0.6, "frio": 0.9,
		"nervoso": 0.6, "mercenario": 0.8, "guerreiro": 1.0, "showman": 0.7, "estrategista": 0.7, "matador": 0.7,
		"cauteloso": 0.6, "obcecado": 0.6, "festeiro": 0.5, "leal": 0.8, "lider": 0.45}
	for c: String in culture.split("+"):
		if c in ["dag", "chech", "kz", "uz", "tj", "jp", "kr"]:
			wts["humilde"] *= 2.0
			wts["disciplinado"] *= 1.8
			wts["falastrao"] *= 0.3
			wts["showman"] *= 0.4
			wts["obcecado"] *= 1.6
			wts["leal"] *= 1.5
			wts["lider"] *= 1.3
			wts["festeiro"] *= 0.2
	if f.nation in ["USA", "IRL", "GBR", "BRA", "MEX"]:
		wts["falastrao"] *= 1.5
		wts["showman"] *= 1.4
	if f.nation in ["BRA", "USA", "AUS", "IRL", "GBR", "POL", "ARG", "COL"]:
		wts["festeiro"] *= 1.5
	if Styles.family(f.base) == "trocacao":
		wts["showman"] *= 1.3
		wts["guerreiro"] *= 1.2
		wts["matador"] *= 1.5
	else:
		wts["estrategista"] *= 1.3
		wts["cauteloso"] *= 1.2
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
	r.seed = hash([f.id,f.root_name()[0],f.root_name()[1],"persona-v1"])
	var p := {}
	for axis: String in ["discipline","composure","ambition","boldness","coachability"]:
		p[axis] = r.randf_range(0.30,0.70)
	var influences := {"disciplinado":{"discipline":0.35},"preguicoso":{"discipline":-0.35},
		"frio":{"composure":0.35},"nervoso":{"composure":-0.35},
		"guerreiro":{"boldness":0.30},"mercenario":{"ambition":0.25},
		"humilde":{"coachability":0.28},"encrenqueiro":{"coachability":-0.24,"boldness":0.15},
		"falastrao":{"ambition":0.15},"showman":{"boldness":0.18},
		"estrategista":{"composure":0.12,"coachability":0.14},"matador":{"boldness":0.25,"ambition":0.1},
		"cauteloso":{"boldness":-0.3,"composure":0.08},"obcecado":{"discipline":0.3},
		"festeiro":{"discipline":-0.25,"coachability":-0.08},"leal":{"ambition":-0.15,"coachability":0.12},
		"lider":{"discipline":0.12,"composure":0.12}}
	for t: String in f.traits:
		for axis: String in influences.get(t,{}):
			p[axis] = clampf(float(p[axis])+float(influences[t][axis]),0.05,0.95)
	f.set_meta(&"persona_key",key)
	f.set_meta(&"persona_profile",p)
	return p

static func weight_k(f: Fighter) -> float:
	var k := lerpf(1.95,0.30,float(profile(f).discipline))
	if has(f, "festeiro"):
		k *= 1.35
	if has(f, "obcecado"):
		k *= 0.85
	return k

static func train_k(f: Fighter) -> float:
	var p := profile(f)
	var k := 0.76+float(p.discipline)*0.42+float(p.coachability)*0.08
	if has(f, "obcecado"):
		k *= 1.1
	if has(f, "festeiro"):
		k *= 0.92
	return k


## Treino de equipe com um líder no tatame (lista das equipes refeita uma vez por semana, sem
## varrer o mundo para cada lutador).
static func team_k(w: GameWorld, f: Fighter) -> float:
	if f.team_id < 0:
		return 1.0
	if int(w.get_meta(&"leaders_week", -1)) != w.week:
		var teams := {}
		for g: Fighter in w.fighters.values():
			if not g.retired and g.team_id >= 0 and g.traits.has("lider"):
				teams[g.team_id] = int(teams.get(g.team_id, 0)) + 1
		w.set_meta(&"leaders_week", w.week)
		w.set_meta(&"leaders", teams)
	var n := int((w.get_meta(&"leaders") as Dictionary).get(f.team_id, 0))
	if has(f, "lider"):
		n -= 1
	return 1.04 if n > 0 else 1.0


## Treino pesado demais: o rato de academia se machuca mais.
static func injury_k(f: Fighter) -> float:
	return 1.35 if has(f, "obcecado") else 1.0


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
	if has(f, "matador") and finish:
		k *= 1.35
	if has(f, "festeiro"):
		k *= 1.15
	if has(f, "cauteloso"):
		k *= 0.85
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
	if has(f, "matador"):
		p += 0.06
	if has(f, "cauteloso"):
		p -= 0.06 + (0.1 if short_notice else 0.0)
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
	# Jeito de lutar: quem estuda lê melhor, quem quer acabar se expõe, quem tem medo de perder
	# fecha a guarda e bate menos.
	if has(f, "estrategista"):
		m["qi"] = float(m.get("qi", 0.0)) + 3.0
	if has(f, "matador"):
		m["potencia"] = float(m.get("potencia", 0.0)) + 2.5
		m["defesa"] = float(m.get("defesa", 0.0)) - 2.0
	if has(f, "cauteloso"):
		m["defesa"] = float(m.get("defesa", 0.0)) + 3.0
		m["potencia"] = float(m.get("potencia", 0.0)) - 1.5
	if has(f, "obcecado"):
		m["cardio"] = float(m.get("cardio", 0.0)) + 2.0
	if has(f, "festeiro"):
		m["cardio"] = float(m.get("cardio", 0.0)) - 2.0
	return m


## O plano que o corner monta leva o temperamento do lutador em conta (depois da escola e do
## estilo de jogo): o matador sai para acabar, o cauteloso luta no contra-ataque, o guerreiro
## acelera.
static func plan(p: Dictionary, me: Fighter) -> void:
	var standing := int(p["jogo"]) != 2
	if has(me, "matador") and standing:
		p["postura"] = 2
		if int(p["alvo"]) == 0:
			p["alvo"] = 1
	elif has(me, "cauteloso") and standing:
		p["postura"] = 0
		p["contra"] = 1
		p["ritmo"] = mini(int(p["ritmo"]), 1)
	if has(me, "guerreiro") and int(p["ritmo"]) < 2 and me.a("cardio") >= 55.0:
		p["ritmo"] = int(p["ritmo"]) + 1
	if has(me, "showman") and standing and int(p["combinacoes"]) < 2 and me.a("maos") >= 60.0:
		p["combinacoes"] = int(p["combinacoes"]) + 1


## Peso de um golpe na escolha do lutador pelo temperamento (só em pé).
static func strike_k(f: Fighter, kind: String, zone: String) -> float:
	var k := 1.0
	if kind in FLASHY:
		if has(f, "showman"):
			k *= 1.8
		if has(f, "cauteloso"):
			k *= 0.45
	if has(f, "matador") and zone == "head":
		k *= 1.25
	if has(f, "cauteloso") and kind in ["jab", "chute_baixo", "chute_frontal", "chute_panturrilha"]:
		k *= 1.25
	# 4.33: as armas do estilo próprio, golpe por golpe.
	return k * OwnStyle.strike_k(f, kind)


## Jeito do lutador em frases, sem números: só o que foge do comum (até três).
const AXIS_WORDS := {
	"discipline": ["Foge do treino pesado", "Treina sério todo dia"],
	"composure": ["Trava quando a noite é grande", "Sangue-frio nas noites grandes"],
	"ambition": ["Luta pelo prazer de lutar", "Quer cinturão e bolsa grande"],
	"boldness": ["Pensa duas vezes antes de arriscar", "Topa qualquer briga"],
	"coachability": ["Faz do jeito dele", "Ouve o técnico"],
}


static func temper_lines(f: Fighter) -> Array:
	var p := profile(f)
	var out: Array = []
	var scored: Array = []
	for axis: String in AXIS_WORDS:
		var v := float(p[axis])
		if v >= 0.64 or v <= 0.36:
			scored.append([absf(v - 0.5), String((AXIS_WORDS[axis] as Array)[1 if v >= 0.64 else 0])])
	scored.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) > float(b[0]))
	for e: Array in scored.slice(0, 3):
		out.append(String(e[1]))
	return out


## Esquentado: arruma confusão na coletiva antes da luta.
static func hothead(f: Fighter) -> bool:
	return has(f, "falastrao") or has(f, "encrenqueiro")


## A forma de falar se apoia nos traços e nas intensidades já salvas. Uma fase
## difícil pode mudar a disposição de se expor sem trocar os traços do atleta.
static func voice(f: Fighter) -> String:
	if has(f, "humilde") or has(f, "leal") or has(f, "lider"):
		return "grupo"
	if hothead(f):
		return "provoca"
	if has(f, "mercenario"):
		return "bolsa"
	if has(f, "showman") or has(f, "festeiro"):
		return "torcida"
	if has(f, "estrategista") or has(f, "obcecado"):
		return "tecnica"
	var p := profile(f)
	if f.morale < 35.0 or f.streak <= -2 or float(p.composure) < 0.29:
		return "reserva"
	if float(p.boldness) > 0.67:
		return "desafio"
	if float(p.ambition) > 0.62:
		return "bolsa"
	return "tecnica" if float(p.discipline) >= 0.54 else "reserva"


## Conselho do assessor. As mesmas preferências afetam a moral ao publicar.
static func mic_advice(f: Fighter) -> String:
	match voice(f):
		"grupo": return I18n.t("Gosta de dividir o mérito com a equipe.")
		"provoca": return I18n.t("Cresce quando alguém responde à provocação.")
		"bolsa": return I18n.t("Quer uma luta que mude sua posição na fila ou o valor da bolsa.")
		"torcida": return I18n.t("Ganha confiança quando a torcida entra na conversa.")
		"tecnica": return I18n.t("Prefere explicar o plano de luta e o que mudou no treino.")
		"desafio": return I18n.t("Quer um desafio e gosta de chamar o próximo adversário.")
	return I18n.t("Prefere falar pouco e deixar a pressão do lado de fora.")


static func mic_fit(f: Fighter, stance: String) -> int:
	var tone := voice(f)
	match stance:
		"equipe", "respeito", "aceitar":
			return 1 if tone in ["grupo", "reserva"] else 0
		"analise":
			return 1 if tone in ["tecnica", "reserva"] else 0
		"torcida":
			return 1 if tone in ["torcida", "provoca"] else (-1 if tone == "reserva" else 0)
		"provocar", "juizes":
			return 1 if tone == "provoca" else (-1 if tone in ["grupo", "reserva"] else 0)
		"cinturao", "chamar", "revanche":
			return 1 if tone in ["bolsa", "desafio", "provoca"] else (-1 if tone == "reserva" else 0)
		"prometer":
			return 1 if tone in ["desafio", "torcida"] else (-1 if tone == "reserva" or has(f, "nervoso") else 0)
	return 0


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
	elif has(f, "festeiro") and age >= 30 and r < 0.25:
		from = "festeiro"
		to = "disciplinado"
		why = "a família cresceu e a noite ficou para trás"
	elif has(f, "matador") and Health.recent_kos(w, f) >= 2 and r < 0.3:
		from = "matador"
		to = "cauteloso"
		why = "apagou vezes demais e aprendeu a se proteger"
	elif has(f, "cauteloso") and champ and r < 0.25:
		from = "cauteloso"
		to = "frio"
		why = "o cinturão trouxe confiança"
	elif has(f, "obcecado") and age >= 34 and r < 0.2:
		from = "obcecado"
		to = "estrategista"
		why = "o corpo pediu menos treino e a cabeça assumiu"
	elif not has(f, "lider") and age >= 30 and f.fights() >= 18 and r < 0.06:
		from = String(f.traits[1])
		to = "lider"
		why = "virou referência para os mais novos da academia"
	if from == "" or to == "" or has(f, to):
		return
	var other: Array = f.traits.filter(func(t: String) -> bool: return t != from)
	if _clashes(to, other):
		return
	var i := f.traits.find(from)
	if i < 0:
		return
	f.traits[i] = to
	if w.is_user_fighter(f) or w.is_followed(f) or (w.rank_of(f) >= 0 and w.rank_of(f) <= 5):
		w.add_news("perfil", I18n.t("%s mudou de postura. Segundo a equipe, %s.") % [f.display_name(), why], [f.id], w.is_user_fighter(f))
		Social.post(w, f, "perfil", I18n.t("Quando me perguntam por que mudei, a resposta é simples. %s.") % (why.left(1).to_upper() + why.substr(1)))
