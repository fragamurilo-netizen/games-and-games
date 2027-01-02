class_name Archetype
extends RefCounted
## Estilo de jogo: o jeito de lutar que sai dos atributos, como os perfis que a transmissão usa
## para apresentar alguém (o lutador de pressão que afoga em volume, o contra-atacador que espera o
## erro, o sprawl and brawl que não deixa a luta cair, o wrestler que derruba e não deixa levantar,
## o caçador de finalização...). A arte de base diz de onde ele veio; o estilo de jogo diz como ele
## luta hoje. Sai só dos atributos e das marcas da escola (nada salvo), então acompanha a evolução.
##
## O motor lê o estilo de jogo de duas formas: o plano sugerido puxa para o jeito dele (`plan`) e
## o repertório ganha marcas a mais (`marks`): volume, potência, sprawl, contra-ataque, controle.

const IDS := ["pressao", "contragolpe", "nocauteador", "distancia", "sprawl", "wrestleboxe", "grade",
	"pressao_chao", "controle", "finalizador", "brigador", "completo"]

## name: rótulo; noun: para frases ("é um contra-atacador"); desc: uma frase para a ficha.
const INFO := {
	"pressao": {"name": "Pressão e volume", "noun": "um lutador de pressão",
		"desc": "Anda para a frente o tempo todo, corta o caminho e afoga o outro em golpes. Ganha no acúmulo e no fôlego."},
	"contragolpe": {"name": "Contra-atacador", "noun": "um contra-atacador",
		"desc": "Espera o outro entrar e responde no tempo certo. Perigoso para quem ataca sem defesa."},
	"nocauteador": {"name": "Nocauteador", "noun": "um nocauteador",
		"desc": "Mão pesada: troca menos, mas qualquer golpe pode desligar a luta."},
	"distancia": {"name": "Chutador de distância", "noun": "um chutador de distância",
		"desc": "Luta longe, com chutes e jab, entrando e saindo. Quem quiser encurtar paga pedágio."},
	"sprawl": {"name": "Sprawl and brawl", "noun": "um trocador que não cai",
		"desc": "Defende a queda e obriga a luta a ficar em pé, onde ele é mais forte."},
	"wrestleboxe": {"name": "Wrestle-boxer", "noun": "um wrestle-boxer",
		"desc": "Mistura mãos e quedas: ameaça um para abrir o outro."},
	"grade": {"name": "Clinch e grade", "noun": "um lutador de clinch",
		"desc": "Cola no outro, prensa na grade, gasta com joelhadas, golpes curtos e quedas de perto."},
	"pressao_chao": {"name": "Pressão no chão", "noun": "um wrestler de pressão",
		"desc": "Derruba, não deixa levantar e castiga por cima até o fim. O pesadelo de quem só troca."},
	"controle": {"name": "Controle por cima", "noun": "um controlador",
		"desc": "Derruba e segura. Não é bonito, mas ganha round atrás de round."},
	"finalizador": {"name": "Caçador de finalização", "noun": "um finalizador",
		"desc": "Qualquer erro no chão vira chave ou estrangulamento. Luta de costas sem medo."},
	"brigador": {"name": "Brigador", "noun": "um brigador",
		"desc": "Troca de peito aberto, aguenta e devolve. Ninguém dorme numa luta dele."},
	"completo": {"name": "Completo", "noun": "um lutador completo",
		"desc": "Faz tudo bem e escolhe onde lutar conforme o adversário."},
}

## Marcas que cada estilo de jogo soma ao repertório da escola (0 a 1, ver styles.json → traits;
## volume, power e sprawl são lidas só pelo motor).
const MARKS := {
	"pressao": {"volume": 1.0, "cage": 0.3},
	"contragolpe": {"counter": 0.7, "head_movement": 0.3},
	"nocauteador": {"power": 0.7},
	"distancia": {"blitz": 0.5},
	"sprawl": {"sprawl": 1.0},
	"wrestleboxe": {"chain": 0.3, "dirty": 0.3},
	"grade": {"cage": 0.35, "dirty": 0.4},
	"pressao_chao": {"ride": 0.5, "gnp": 0.4, "chain": 0.3},
	"controle": {"ride": 0.8},
	"finalizador": {"guard": 0.4, "back": 0.4},
	"brigador": {"tough": 0.4, "volume": 0.4, "power": 0.3},
	"completo": {},
}
## As duas marcas que a medida do UFC baixou, como eram. Só para as provas de corpo (`FightEngine.flat_chin`).
const MARKS_BEFORE := {"nocauteador": {"power": 1.0}, "grade": {"cage": 0.6, "dirty": 0.4}}


## Quantos de cada tipo existem em cada peso, medido no UFC (docs/COMPORTAMENTO_REAL.md): o nocauteador é coisa de
## pesado, o finalizador de peso leve, a pressão das mulheres, e muita gente é completa. Sem isto sobrava
## contra-atacador e chutador de distância. Pontos somados em leves, médios, pesados e mulheres.
const PULL := {
	"pressao": Vector4(0.7, 3.9, 4.0, 2.4),
	"contragolpe": Vector4(-4.0, -3.4, -3.8, -7.3),
	"nocauteador": Vector4(0.9, -1.8, -8.8, -4.7),
	"distancia": Vector4(-7.1, -4.0, -6.6, -4.4),
	"sprawl": Vector4(1.5, 2.5, -0.9, 4.4),
	"wrestleboxe": Vector4(9.7, 7.1, 6.2, 6.5),
	"grade": Vector4(-6.8, -4.7, -0.1, 2.1),
	"pressao_chao": Vector4(-0.8, 1.0, 3.6, 2.1),
	"controle": Vector4(1.2, 1.3, 2.3, 1.6),
	"finalizador": Vector4(-2.5, -6.2, -3.3, -12.5),
	"brigador": Vector4(-6.1, -7.3, -6.5, -3.0),
	"completo": Vector4(13.2, 11.6, 13.8, 12.9),
}
## O que o nível sozinho soma em cada tipo, por ponto de média dos atributos. Queixo e coração são de nascença: no
## novato parecem enormes ao lado da técnica, e quase todo atleta fraco virava brigador.
const LEVEL_SLOPE := {
	"pressao": -0.08, "contragolpe": 0.14, "nocauteador": -0.33, "distancia": 0.18, "sprawl": 0.04, "wrestleboxe": 0.13,
	"grade": 0.19, "pressao_chao": 0.14, "controle": 0.17, "finalizador": 0.16, "brigador": -0.94, "completo": 0.07,
}


const PLAIN := 30.0


static func name_of(id: String) -> String:
	return String((INFO.get(id, INFO["completo"]) as Dictionary)["name"])


static func noun_of(id: String) -> String:
	return String((INFO.get(id, INFO["completo"]) as Dictionary)["noun"])


static func desc_of(id: String) -> String:
	return String((INFO.get(id, INFO["completo"]) as Dictionary)["desc"])


## Pontuação de cada estilo de jogo para o lutador (a maior vence).
static func scores(f: Fighter) -> Dictionary:
	var m := 0.0
	for k: String in Fighter.ATTRS:
		m += f.a(k)
	m /= float(Fighter.ATTRS.size())
	var r := func(k: String) -> float: return f.a(k) - m
	var pr := Styles.profile(f)
	var mk := func(t: String) -> float: return Styles.mark(pr, t)
	var st := (f.a("maos") + f.a("chutes") + f.a("potencia")) / 3.0
	var wr := (f.a("queda") + f.a("por_cima")) / 2.0
	var bj := (f.a("finalizacao") + f.a("por_baixo")) / 2.0
	var spread := maxf(st, maxf(wr, bj)) - minf(st, minf(wr, bj))
	var st_rel := st - m
	var out := {}
	out["pressao"] = r.call("cardio") * 0.9 + r.call("coracao") * 0.5 + r.call("maos") * 0.5 + r.call("movimentacao") * 0.2 + st_rel * 0.2 \
		+ (8.0 if f.gift == "pressao" or f.gift == "folego_sem_fim" else 0.0)
	out["contragolpe"] = r.call("defesa") * 0.8 + r.call("velocidade") * 0.5 + r.call("qi") * 0.7 + r.call("maos") * 0.2 \
		+ 9.0 * mk.call("counter") + 5.0 * mk.call("head_movement")
	out["nocauteador"] = r.call("potencia") * 1.3 + r.call("maos") * 0.35 + r.call("queixo") * 0.1 - 2.0
	out["distancia"] = r.call("chutes") * 1.0 + r.call("movimentacao") * 0.7 - r.call("clinch") * 0.3 \
		+ 7.0 * mk.call("blitz") + 3.0 * mk.call("spin")
	out["sprawl"] = r.call("def_queda") * 0.9 + st_rel * 0.6 - r.call("queda") * 0.5 - r.call("finalizacao") * 0.2 - 3.0
	out["wrestleboxe"] = (r.call("queda") + r.call("maos")) * 0.6 - absf(f.a("queda") - f.a("maos")) * 0.3 + r.call("def_queda") * 0.15 + 2.0
	out["grade"] = r.call("clinch") * 1.1 + r.call("forca") * 0.4 + 5.0 * maxf(mk.call("cage"), mk.call("plum")) + 2.0 * mk.call("dirty") - 2.0
	out["pressao_chao"] = r.call("queda") * 0.6 + r.call("por_cima") * 0.7 + r.call("cardio") * 0.3 \
		+ 3.5 * mk.call("chain") + 2.0 * mk.call("ride") + 2.5 * mk.call("gnp") - 1.0
	out["controle"] = r.call("por_cima") * 0.7 + r.call("queda") * 0.6 - r.call("potencia") * 0.4 - r.call("finalizacao") * 0.3 - r.call("cardio") * 0.2 + 2.5 * mk.call("ride") - 1.0
	out["finalizador"] = r.call("finalizacao") * 1.1 + r.call("por_baixo") * 0.6 + 3.5 * mk.call("guard") + 2.5 * mk.call("back") + 2.0 * mk.call("legs") - 1.5
	out["brigador"] = r.call("queixo") * 0.7 + r.call("coracao") * 0.6 + r.call("potencia") * 0.4 - r.call("defesa") * 0.7 - 2.0
	out["completo"] = 12.0 - spread * 1.1 + (minf(st, minf(wr, bj)) - m) * 0.6
	return out


## O estilo de jogo de hoje.
static func of(f: Fighter) -> String:
	# Atleta real com números claros no UFC: o jeito que ele mostrou nas lutas (RealRep).
	var real := RealRep.game_style(f)
	if real != "" and INFO.has(real):
		return real
	var sc := scores(f)
	if FightEngine.flat_chin:
		return _top(sc)
	var above := -58.0
	for k: String in Fighter.ATTRS:
		above += f.a(k) / float(Fighter.ATTRS.size())
	# Real com números e sem um jeito que se destaque: no UFC isso é o completo. Cada luta medida dá mais certeza.
	var rep := RealRep.of(f)
	if rep.has("r") and not rep.has("treino"):
		sc["completo"] = float(sc["completo"]) + PLAIN * minf(1.0, float(rep.get("n", 1)) / 5.0)
	for id: String in IDS:
		sc[id] = float(sc[id]) + _pull(id, f.division) - float(LEVEL_SLOPE[id]) * above
	return _top(sc)


static func _top(sc: Dictionary) -> String:
	var best := "completo"
	var bv := -INF
	for id: String in IDS:
		if float(sc[id]) > bv:
			bv = float(sc[id])
			best = id
	return best


## Entre um peso e outro a conta anda aos poucos: quem sobe de categoria não troca de jeito de lutar por isso.
static func _pull(id: String, division: String) -> float:
	var p: Vector4 = PULL[id]
	if division.begins_with("F"):
		return p.w
	var kg := float(division.substr(1))
	if kg <= 73.5:
		return lerpf(p.x, p.y, clampf((kg - 61.0) / 12.5, 0.0, 1.0))
	return lerpf(p.y, p.z, clampf((kg - 73.5) / 24.5, 0.0, 1.0))


## Repertório da escola com as marcas do estilo de jogo somadas (cópia: o perfil da escola fica
## guardado em cache, igual para todo mundo da mesma escola).
static func profile(f: Fighter) -> Dictionary:
	var p: Dictionary = Styles.profile(f).duplicate(true)
	var tr: Dictionary = p["traits"]
	var kind := of(f)
	var add: Dictionary = MARKS.get(kind, {})
	if FightEngine.flat_chin:
		add = MARKS_BEFORE.get(kind, add)
	for t: String in add:
		tr[t] = minf(1.0, float(tr.get(t, 0.0)) + float(add[t]))
	RealRep.blend(f, p)
	# 4.33: o que é só dele (combinações, queda, finalização e marcas do jeito de lutar).
	OwnStyle.blend(f, p)
	return p


## Puxa o plano sugerido para o jeito dele, sem brigar com o que os números pedem contra esse
## adversário (quem é de pressão não sobe o ritmo sem fôlego; quem é de chão não força a queda em
## quem defende tudo).
static func plan(p: Dictionary, me: Fighter, opp: Fighter) -> void:
	var td_edge := (me.a("queda") + me.a("por_cima")) / 2.0 - opp.a("def_queda")
	var kind := of(me)
	if not FightEngine.flat_chin:
		_plan_ufc(p, kind, td_edge)
	match kind:
		"pressao":
			if me.a("cardio") >= opp.a("cardio") - 4.0:
				p["ritmo"] = 2
				p["postura"] = 2
		"contragolpe":
			p["contra"] = 1
			p["postura"] = mini(int(p["postura"]), 1)
		"nocauteador":
			if int(p["alvo"]) == 0:
				p["alvo"] = 1
		"distancia":
			if int(p["jogo"]) != 2:
				p["distancia"] = 0
		"sprawl":
			p["jogo"] = 0
		"wrestleboxe":
			if td_edge > -8.0:
				p["jogo"] = maxi(int(p["jogo"]), 1)
		"grade":
			if int(p["jogo"]) != 0 or me.a("clinch") >= opp.a("clinch"):
				p["distancia"] = 2
		"pressao_chao":
			if td_edge > -6.0:
				p["jogo"] = 2
				p["por_cima"] = 0
		"controle":
			if td_edge > -6.0:
				p["jogo"] = 2
			p["por_cima"] = 2
		"finalizador":
			p["por_cima"] = 1
			if me.a("por_baixo") >= opp.a("por_cima") - 4.0:
				p["por_baixo"] = 2
		"brigador":
			p["combinacoes"] = 2
			p["postura"] = 2


## O que as lutas do UFC mostram de cada jeito e o plano da escola não dizia (docs/COMPORTAMENTO_REAL.md).
static func _plan_ufc(p: Dictionary, kind: String, td_edge: float) -> void:
	match kind:
		"contragolpe":
			p["ritmo"] = mini(int(p["ritmo"]), 1)
			p["combinacoes"] = mini(int(p["combinacoes"]), 1)
			# Ele também derruba: a queda é a resposta a quem entra demais.
			if td_edge > -12.0:
				p["jogo"] = maxi(int(p["jogo"]), 1)
		"wrestleboxe":
			p["por_cima"] = 0
		"finalizador":
			# É agarrador: busca a queda em vez de esperar de costas.
			p["jogo"] = 2 if td_edge > -14.0 else maxi(int(p["jogo"]), 1)


## Os pontos mais fortes e o mais fraco dele (nomes dos atributos), para a ficha.
static func strengths(f: Fighter, n: int = 3) -> Array:
	var ks: Array = Fighter.ATTRS.duplicate()
	ks.sort_custom(func(a: String, b: String) -> bool: return f.a(a) > f.a(b))
	var top: Array = []
	for k: String in ks.slice(0, n):
		top.append(String(Fighter.ATTR_NAMES[k]))
	return [top, String(Fighter.ATTR_NAMES[ks.back()])]
