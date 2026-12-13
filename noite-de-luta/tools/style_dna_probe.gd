extends SceneTree
## DNA de cada estilo (1.61.0): cada arte de base luta contra lutadores do mundo do jogo (mesmo
## nível) e a sonda mede como ela luta de verdade no motor: mistura de golpes (socos, chutes,
## joelhadas, cotoveladas), onde bate (cabeça, corpo, pernas), tempo em pé, no clinch e no chão,
## quedas e finalizações tentadas por 15 minutos, golpes dentro das combinações da escola (comb),
## contragolpes (ctr), giros e como vence.
## Cada estilo tem marcas que a arte de verdade mostra (o boxeador quase não chuta, o tailandês
## vive de canela, joelho e cotovelo, o wrestler derruba, o jiu-jiteiro finaliza...). A sonda
## confere cada marca e diz quantas passam.
## godot --headless --path . --script res://tools/style_dna_probe.gd -- [--n=60] [--seed=7] [--only=boxe,muay_thai] [--div=M77]

const PUNCH := ["jab_encontro", "direto_cruzado", "gancho_pa", "jab_plexo", "direto_recuo", "gancho_costela", "uppercut_corpo", "cruzado_pivo",
	"jab_passo", "jab_ascendente", "direto_corpo", "gancho_figado", "uppercut_frente", "cruzado_saida", "soco_curto",
	"jab", "direto", "gancho", "uppercut", "overhand", "backfist", "superman", "gancho_tras", "palmada"]
const KNEE := ["joelhada_longa", "joelhada_curta", "joelhada_curva", "joelhada_frente",
	"joelhada", "joelhada_voadora", "joelhada_coxa"]
const ELBOW := ["cotovelada_passo", "cotovelada_horizontal", "cotovelada_diagonal", "cotovelada_curta",
	"cotovelada", "cotovelada_giratoria", "cotovelada_ascendente", "cotovelada_descendente"]
const SPIN := ["chute_giratorio", "chute_rodado", "backfist", "cotovelada_giratoria", "chute_meia_lua", "chute_voador"]
const THROW := ["suplex", "uchi_mata", "seoi", "harai", "quadril", "pegada_cinto", "levantamento", "corpo", "trip"]

## Marcas de cada estilo: [métrica, ">=" ou "<=", valor, explicação].
const DNA := {
	"boxe": [["kick", "<=", 8.0, "quase não chuta"], ["punch", ">=", 85.0, "vive das mãos"], ["body", ">=", 16.0, "trabalha o corpo"], ["combo", ">=", 20.0, "solta as combinações do boxe"], ["ctr", ">=", 9.0, "contragolpeia"]],
	"muay_thai": [["kick_knee_elbow", ">=", 45.0, "canela, joelho e cotovelo"], ["body", ">=", 22.0, "chuta o corpo"], ["clinch", ">=", 14.0, "clinch tailandês"], ["knee_elbow", ">=", 8.0, "joelho e cotovelo"]],
	"dutch_kb": [["legs", ">=", 28.0, "chute baixo holandês"], ["combo", ">=", 20.0, "combinação que termina na perna"], ["punch", ">=", 50.0, "mãos pesadas"]],
	"kickboxing": [["kick", ">=", 30.0, "chuta muito"], ["combo", ">=", 15.0, "mão e perna"]],
	"karate": [["kick", ">=", 30.0, "chuta de longe"], ["ctr", ">=", 10.0, "contra-ataque"], ["spin", ">=", 2.0, "giros"], ["ground", "<=", 38.0, "fica em pé (chão abaixo da média)"]],
	"kyokushin": [["kick", ">=", 35.0, "chute baixo e no corpo"], ["body", ">=", 22.0, "castiga o corpo"]],
	"taekwondo": [["kick", ">=", 50.0, "luta com as pernas"], ["head_kick", ">=", 6.0, "chute na cabeça"], ["spin", ">=", 4.0, "giros"]],
	"capoeira": [["kick", ">=", 40.0, "luta com as pernas"], ["spin", ">=", 8.0, "meia-lua e armada"]],
	"savate": [["kick", ">=", 35.0, "chute com a ponta do pé"]],
	"sanda": [["kick", ">=", 30.0, "chute lateral e no corpo"], ["catch", ">=", 0.3, "segura o chute"]],
	"wrestling": [["td", ">=", 4.0, "derruba muito"], ["ground", ">=", 30.0, "leva para o chão"], ["kick", "<=", 15.0, "pouco chute"]],
	"folkstyle": [["td", ">=", 4.0, "derruba muito"], ["ground", ">=", 30.0, "controle por cima"]],
	"greco": [["clinch", ">=", 16.0, "luta no clinch"], ["throw", ">=", 25.0, "projeta pelo corpo"]],
	"judo": [["throw", ">=", 45.0, "derruba projetando"], ["kick", "<=", 15.0, "pouco chute"]],
	"sambo": [["td", ">=", 2.0, "quedas de sambo"], ["leglock", ">=", 15.0, "chave de perna"]],
	"combat_sambo": [["td", ">=", 2.5, "derruba"], ["ground", ">=", 25.0, "bate por cima"]],
	"bjj": [["sub", ">=", 1.2, "finaliza"], ["fin_sub", ">=", 25.0, "vence finalizando"], ["kick", "<=", 18.0, "pouco chute"]],
	"nogi": [["sub", ">=", 1.2, "finaliza"], ["leglock", ">=", 15.0, "chave de perna"]],
	"luta_livre": [["sub", ">=", 1.0, "finaliza"]],
	"kurash": [["throw", ">=", 40.0, "projeta"]],
	"lethwei": [["knee_elbow", ">=", 10.0, "cotovelo e joelho"], ["kick_knee_elbow", ">=", 40.0, "tudo vale"]],
	"kenpo": [["spin", ">=", 3.0, "backfist e giros"]],
	"sumo": [["clinch", ">=", 14.0, "empurra e agarra"], ["kick", "<=", 8.0, "não chuta"]],
	"laamb": [["punch", ">=", 75.0, "mão pesada"]],
}


func _initialize() -> void:
	var n := 60
	var seed_v := 7
	var div := "M77"
	var only: Array = []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--n="):
			n = int(a.substr(4))
		elif a.begins_with("--seed="):
			seed_v = int(a.substr(7))
		elif a.begins_with("--div="):
			div = a.substr(6)
		elif a.begins_with("--only="):
			only = Array(a.substr(7).split(","))
	var w := GameWorld.new()
	w.rng.seed = seed_v
	var passed := 0
	var total := 0
	var ids: Array = Styles.bases().keys()
	print("estilo            soco chute joel cot | cab corp pern | pé  clin chão | qd/15 fin/15 | comb ctr giro | vence KO/FIN/DEC")
	for id: String in ids:
		if not only.is_empty() and not (id in only):
			continue
		var m := _measure(w, id, div, n)
		var res := _check(id, m)
		passed += int(res[0])
		total += int(res[1])
		print("%-16s %4.0f %5.0f %4.0f %3.0f | %3.0f %4.0f %4.0f | %3.0f %4.0f %4.0f | %5.1f %6.2f | %4.0f %3.0f %4.1f | %3.0f%% %2.0f/%2.0f/%2.0f  %s" % [id,
			m["punch"], m["kick"], m["knee"], m["elbow"], m["head"], m["body"], m["legs"], m["standing"], m["clinch"], m["ground"],
			m["td"], m["sub"], m["combo"], m["ctr"], m["spin"], m["win"], m["fin_ko"], m["fin_sub"], m["fin_dec"], res[2]])
		if String(res[3]) != "":
			print("    falta: ", res[3])
		print("    golpes: ", m["top"])
	print("\nmarcas dos estilos: %d de %d" % [passed, total])
	quit()


func _make(w: GameWorld, base: String, div: String, lvl: float) -> Fighter:
	var f := FighterGenerator.make(w, div, lvl)
	f.base = base
	f.base2 = ""
	f.gift = ""
	FighterGenerator._make_attrs(f, w.rng, lvl, 28, DataDB.division(div))
	return f


func _measure(w: GameWorld, id: String, div: String, n: int) -> Dictionary:
	var c := {"punch": 0, "kick": 0, "knee": 0, "elbow": 0, "spin": 0, "head_kick": 0, "head": 0, "body": 0, "legs": 0,
		"att": 0, "combo_hits": 0, "ctr": 0, "td": 0, "throw": 0, "sub": 0, "leglock": 0, "catch": 0, "win": 0,
		"ko": 0, "fin": 0, "dec": 0}
	var kinds := {}
	var t_pos := {"solto": 0.0, "clinch": 0.0, "chao": 0.0}
	var minutes := 0.0
	var d := DataDB.division(div)
	for i in n:
		var lvl := w.rng.randf_range(55.0, 78.0)
		var me := _make(w, id, div, lvl + w.rng.randf_range(-3.0, 3.0))
		var opp := FighterGenerator.make(w, div, lvl + w.rng.randf_range(-3.0, 3.0))
		var side := i % 2
		var fa := me if side == 0 else opp
		var fb := opp if side == 0 else me
		var e := FightEngine.new()
		e.setup(fa, fb, 3, false, w.rng, {"narrate": true, "ko": float(d.get("ko", 1.0))})
		var res := e.run_all()
		var last_t := 0.0
		var last_pos := "solto"
		var last_r := 1
		for b: Dictionary in e.beats:
			var r := int(b.get("r", 1))
			var t := float(b.get("t", 0.0))
			if r != last_r:
				t_pos[last_pos] = float(t_pos[last_pos]) + maxf(0.0, FightEngine.ROUND_S - last_t)
				minutes += FightEngine.ROUND_S / 60.0
				last_t = 0.0
				last_r = r
				last_pos = "solto"
			t_pos[last_pos] = float(t_pos[last_pos]) + maxf(0.0, t - last_t)
			last_t = t
			last_pos = String(b.get("pos", "solto"))
			if int(b.get("side", -1)) != side:
				continue
			match String(b.get("type", "")):
				"golpe":
					var k := String(b.get("k", ""))
					c["att"] += 1
					kinds[k] = int(kinds.get(k, 0)) + 1
					if k in PUNCH:
						c["punch"] += 1
					elif k in KNEE:
						c["knee"] += 1
					elif k in ELBOW:
						c["elbow"] += 1
					else:
						c["kick"] += 1
					if k in SPIN:
						c["spin"] += 1
					var z := String(b.get("z", "head"))
					c[z if z in ["head", "body", "legs"] else "head"] += 1
					if z == "head" and k.begins_with("chute"):
						c["head_kick"] += 1
					if bool(b.get("ctr", false)):
						c["ctr"] += 1
					if bool(b.get("sc", false)):
						c["combo_hits"] += 1
				"queda":
					c["td"] += 1
					if String(b.get("td", "")) in THROW:
						c["throw"] += 1
				"puxa_guarda":
					c["td"] += 1
				"fin":
					c["sub"] += 1
					var sid := String(b.get("sub", ""))
					if bool(Styles.sub(sid).get("leg", false)):
						c["leglock"] += 1
				"segura_chute":
					c["catch"] += 1
		var end_t := last_t
		t_pos[last_pos] = float(t_pos[last_pos]) + maxf(0.0, (FightEngine.ROUND_S if not e.finished else end_t) - last_t)
		minutes += (FightEngine.ROUND_S if not e.finished else end_t) / 60.0
		if int(res["winner"]) == side:
			c["win"] += 1
			var m := String(res.get("method", ""))
			if m in ["KO", "TKO"]:
				c["ko"] += 1
			elif m.begins_with("Fin") or m == "SUB" or m == "FIN":
				c["fin"] += 1
			else:
				c["dec"] += 1
	var att := maxf(1.0, float(c["att"]))
	var zt := maxf(1.0, float(c["head"] + c["body"] + c["legs"]))
	var tt := maxf(1.0, float(t_pos["solto"]) + float(t_pos["clinch"]) + float(t_pos["chao"]))
	var p15 := 15.0 / maxf(1.0, minutes)
	var wins := maxf(1.0, float(c["win"]))
	var keys := kinds.keys()
	keys.sort_custom(func(a: String, b: String) -> bool: return int(kinds[a]) > int(kinds[b]))
	var top := ""
	for k: String in keys.slice(0, 7):
		top += "%s %.0f%%  " % [k, float(kinds[k]) * 100.0 / att]
	return {
		"punch": c["punch"] * 100.0 / att, "kick": c["kick"] * 100.0 / att, "knee": c["knee"] * 100.0 / att, "elbow": c["elbow"] * 100.0 / att,
		"kick_knee_elbow": (c["kick"] + c["knee"] + c["elbow"]) * 100.0 / att, "knee_elbow": (c["knee"] + c["elbow"]) * 100.0 / att,
		"spin": c["spin"] * 100.0 / att, "head_kick": c["head_kick"] * 100.0 / att,
		"head": c["head"] * 100.0 / zt, "body": c["body"] * 100.0 / zt, "legs": c["legs"] * 100.0 / zt,
		"standing": float(t_pos["solto"]) * 100.0 / tt, "clinch": float(t_pos["clinch"]) * 100.0 / tt, "ground": float(t_pos["chao"]) * 100.0 / tt,
		"td": c["td"] * p15, "sub": c["sub"] * p15, "catch": c["catch"] * p15,
		"throw": c["throw"] * 100.0 / maxf(1.0, float(c["td"])), "leglock": c["leglock"] * 100.0 / maxf(1.0, float(c["sub"])),
		"combo": c["combo_hits"] * 100.0 / att, "ctr": c["ctr"] * 100.0 / att,
		"win": c["win"] * 100.0 / float(n), "fin_ko": c["ko"] * 100.0 / wins, "fin_sub": c["fin"] * 100.0 / wins, "fin_dec": c["dec"] * 100.0 / wins,
		"top": top,
	}


func _check(id: String, m: Dictionary) -> Array:
	var marks: Array = DNA.get(id, [])
	var ok := 0
	var miss: Array = []
	for mk: Array in marks:
		var v := float(m.get(String(mk[0]), 0.0))
		var good := v >= float(mk[2]) if String(mk[1]) == ">=" else v <= float(mk[2])
		if good:
			ok += 1
		else:
			miss.append("%s (%s %.1f, quer %s %.1f)" % [mk[3], mk[0], v, mk[1], float(mk[2])])
	return [ok, marks.size(), "%d/%d" % [ok, marks.size()], ", ".join(miss)]
