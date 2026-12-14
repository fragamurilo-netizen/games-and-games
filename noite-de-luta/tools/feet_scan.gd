extends SceneTree
## Varredura dos pés: roda todos os lances da fight_strip quadro a quadro, sem tela, nos dois
## sexos, e conta perna de pé (canela em pé, tornozelo perto da lona) com o pé virado para trás.
## O esperado é zero em todos. godot --headless --path . --script res://tools/feet_scan.gd

var SW := 568
var SH := 384


func _b(type: String, side: int, pos: String, data: Dictionary = {}) -> Dictionary:
	var parts := pos.split(":")
	var b := {"r": 1, "t": 12.3, "type": type, "side": side, "pos": parts[0], "g": parts[1] if parts.size() > 1 else "",
		"top": int(parts[2]) if parts.size() > 2 else -1, "cage": parts.size() > 3 and parts[3] == "cage", "dist": 1}
	b.merge(data, true)
	return b


func _cases() -> Dictionary:
	var S := "solto"
	return {
		"ritmo": [
			_b("golpe", 0, S, {"k": "jab", "z": "head", "hit": false, "def": "parry", "ci": 0}),
			_b("golpe", 1, S, {"k": "direto_cruzado", "z": "head", "hit": true, "dmg": 0.3, "ctr": true, "intercept": "parry"}),
			_b("golpe", 1, S, {"k": "gancho", "z": "head", "hit": false, "def": "roll", "ci": 0}),
			_b("golpe", 0, S, {"k": "gancho_pa", "z": "body", "hit": false, "def": "cover", "ctr": true, "intercept": "roll"}),
			_b("golpe", 0, S, {"k": "chute_baixo", "z": "legs", "hit": false, "def": "check", "ci": 0}),
			_b("golpe", 1, S, {"k": "direto", "z": "head", "hit": true, "dmg": 0.3, "ctr": true, "intercept": "check"}),
			_b("clinch", 0, "clinch:::cage"), _b("solta", 1, S, {"exit": "giro"}),
			_b("clinch", 1, "clinch"), _b("solta", 0, S, {"exit": "passo"}),
			_b("clinch", 0, "clinch"), _b("solta", 1, S, {"exit": "quadro"}),
			_b("queda", 1, "chao:guarda:1", {"td": "single", "ok": true}),
			_b("disputa", 0, "chao:guarda:1", {"attempt": "trava", "partial": true, "hips": 0.3}),
			_b("disputa", 0, "chao:guarda:1", {"attempt": "ponte", "partial": false, "hips": 0.1}),
			_b("passa", 1, "chao:meia:1:cage"),
			_b("disputa", 0, "chao:meia:1:cage", {"attempt": "sobe", "partial": true, "hips": 0.84}),
			_b("levanta", 0, "clinch:::cage"), _b("solta", 0, S, {"exit": "giro"}),
		],
		"parado": [{"wait": 30.0}],
		"pos": [
			_b("queda", 0, "chao:guarda:0", {"td": "duas_pernas", "ok": true}), {"wait": 2.0},
			_b("passa", 0, "chao:meia:0"), {"wait": 2.0},
			_b("passa", 0, "chao:lateral:0"), {"wait": 2.0},
			_b("passa", 0, "chao:montada:0"), {"wait": 2.0},
			_b("passa", 0, "chao:costas:0"), {"wait": 2.0},
		],
		"fins": _fins(subs_arg),
		"quedas": _tds(["duas_pernas", "single", "suplex", "quadril", "uchi_mata", "seoi", "trip", "puxar_guarda"]),
		"calco": [_b("queda", 0, "chao:guarda:0", {"td": "trip", "ok": true}), {"wait": 1.0}, _b("levanta", 1, "solto"), {"wait": 0.6},
			_b("queda", 1, "solto", {"td": "trip", "ok": false}), {"wait": 1.0}],
		"golpes14": _each(["jab_finta", "jab_vertical", "jab_ombro", "direto_esquiva", "direto_troca", "direto_plexo", "overhand_passo", "gancho_pivo", "gancho_ombro", "uppercut_intercepta", "uppercut_curto", "cruzado_finta"]),
		"golpes15": _each(["chute_baixo_passo", "chute_baixo_externo", "chute_panturrilha_troca", "chute_frontal_passo", "chute_frontal_troca", "chute_lateral_tras", "chute_medio_troca", "chute_medio_pivo", "chute_alto_passo", "chute_pergunta_frente"]),
		"golpes16": _each(["joelhada_entrada", "joelhada_tras", "joelhada_coxa_interna", "cotovelada_cruzada", "cotovelada_subida", "cotovelada_corte"]),
		"golpes13": _each(["jab_peito", "jab_angulo", "direto_alto", "direto_baixo", "gancho_retorno", "gancho_interno", "uppercut_saida", "uppercut_costela", "cruzado_salto", "chute_baixo_dentro", "chute_panturrilha_frente", "chute_joelho_falso", "chute_costela", "chute_pontape", "chute_alto_troca", "joelhada_coxa_frente", "joelhada_lateral", "cotovelada_interna", "cotovelada_recuo", "soco_cintura"]),
		"golpes12": _each(["jab_recuo","direto_passo","gancho_longo","cruzado_corpo","overhand_frente","chute_lateral_passo","chute_redondo_frente","chute_baixo_recuo","joelhada_diagonal","cotovelada_volta"]),
		"golpes11": _each(["jab_encontro", "direto_cruzado", "gancho_pa", "chute_baixo_troca", "chute_chicote", "chute_lateral_alto", "joelhada_longa", "cotovelada_passo"]),
		"golpes9": _each(["jab_passo", "jab_ascendente", "direto_corpo", "gancho_figado", "uppercut_frente", "cruzado_saida", "soco_curto"]),
		"golpes7": _each(["chute_baixo_frente", "chute_frontal_tras", "chute_alto_frente", "chute_lateral_perna", "chute_crescente"]),
		"golpes8": _each(["cotovelada_diagonal", "cotovelada_curta", "joelhada_curva", "joelhada_frente"]),
		"golpes": _each(["jab", "direto", "gancho", "uppercut", "overhand", "cotovelada", "joelhada", "chute_baixo", "chute_corpo", "chute_alto", "chute_frontal", "chute_giratorio"]),
		"golpes2": _each(["backfist", "superman", "joelhada_voadora", "chute_obliquo", "chute_giratorio", "chute_rodado"]),
		"golpes3": _each(["chute_lateral", "chute_machado", "cotovelada_giratoria"]),
		"defesas": _misses(),
		"trans": [
			_b("queda", 0, "chao:guarda:0", {"td": "duas_pernas", "ok": true}), {"wait": 0.8},
			_b("raspa", 1, "chao:guarda:1"), {"wait": 0.9},
			_b("passa", 1, "chao:lateral:1"), {"wait": 0.8},
			_b("repoe", 0, "chao:meia:1"), {"wait": 0.8},
			_b("mat_return", 1, "chao:costas:1"), {"wait": 0.9},
			_b("levanta", 0, S), {"wait": 0.8},
		],
		"intro": [_b("round", -1, S, {"n": 1}), _b("estudo", 0, S, {"t": 1.0}), _b("golpe", 0, S, {"k": "jab", "z": "head", "hit": true, "dmg": 0.4})],
		"troca": [
			_b("estudo", 0, S, {"t": 2.0, "dist": 0}),
			_b("golpe", 0, S, {"k": "jab", "z": "head", "hit": true, "dmg": 0.4, "dist": 1}),
			_b("golpe", 0, S, {"k": "direto", "z": "head", "hit": true, "dmg": 1.0, "dist": 1}),
			_b("golpe", 1, S, {"k": "chute_baixo", "z": "leg", "hit": true, "dmg": 0.7, "dist": 1}),
			_b("golpe", 0, S, {"k": "gancho", "z": "head", "hit": false, "t": 3.0, "dist": 2}),
			_b("golpe", 1, S, {"k": "chute_corpo", "z": "body", "hit": true, "dmg": 0.9, "dist": 1}),
			_b("golpe", 1, S, {"k": "chute_baixo", "z": "leg", "hit": true, "dmg": 0.8, "dist": 1}),
			_b("golpe", 0, S, {"k": "overhand", "z": "head", "hit": true, "dmg": 1.6, "dist": 2, "cut": [0.0, 0.6], "head": [0.2, 1.4]}),
			_b("balanca", 0, S, {"dist": 2}),
			_b("golpe", 1, S, {"k": "chute_alto", "z": "head", "hit": true, "dmg": 1.3, "dist": 1}),
			_b("estudo", 1, S, {"t": 4.0, "dist": 0}),
		],
		"clinch": [
			_b("clinch", 1, "clinch", {"plum": true}),
			_b("golpe", 1, "clinch", {"k": "joelhada", "z": "body", "hit": true, "dmg": 0.9}),
			_b("golpe", 0, "clinch", {"k": "cotovelada", "z": "head", "hit": true, "dmg": 0.8}),
			_b("clinch", 0, "clinch::-1:cage"),
			_b("golpe", 0, "clinch::-1:cage", {"k": "joelhada", "z": "body", "hit": true, "dmg": 0.6}),
			_b("solta", 0, S),
		],
		"chao": [
			_b("queda", 0, "chao:guarda:0", {"td": "duas_pernas", "ok": true}),
			_b("gnp", 0, "chao:guarda:0", {"hit": true, "dmg": 0.6}),
			_b("gnp", 0, "chao:guarda:0", {"hit": true, "dmg": 0.9, "t": 12.4}),
			_b("passa", 0, "chao:meia:0"),
			_b("passa", 0, "chao:montada:0"),
			_b("gnp", 0, "chao:montada:0", {"hit": true, "dmg": 1.0}),
			_b("fin", 0, "chao:montada:0", {"sub": "chave_braco", "lock": true}),
			_b("levanta", 1, S),
			_b("queda", 1, "chao:guarda:1", {"td": "suplex", "ok": true}),
		],
		"intervalo": [
			_b("golpe", 0, S, {"k": "direto", "z": "head", "hit": true, "dmg": 1.5}),
			_b("queda", 1, "chao:guarda:1", {"td": "duas_pernas", "ok": true}),
			_b("levanta", 0, S),
			_b("fim_round", -1, S, {"n": 1}),
			{"wait": 9.5},
			_b("round", -1, S, {"n": 2}),
			_b("golpe", 1, S, {"k": "jab", "z": "head", "hit": true, "dmg": 0.4}),
		],
		"ko": [
			_b("golpe", 0, S, {"k": "jab", "z": "head", "hit": true, "dmg": 0.4}),
			_b("golpe", 1, S, {"k": "direto", "z": "head", "hit": true, "dmg": 1.1, "cut": [0.5, 0.0], "head": [1.2, 0.3]}),
			_b("kd", 1, S, {"k": "direto"}),
			_b("golpe", 0, S, {"k": "gancho", "z": "head", "hit": true, "dmg": 2.0, "dist": 2}),
			_b("fim", 0, S, {"m": "KO"}),
		],
	}


var subs_arg := "mata_leao:t:costas"


## Finalizações: "sub:t|b:posição[:fim|solta|sprawl]", separadas por vírgula. Cada uma parte da
## posição de chão, encaixa e o outro escapa ("fim": bate; "solta": não encaixa; "sprawl": vem de
## pegar o pescoço em pé). Quem ataca é o lutador 0.
func _fins(spec: String) -> Array:
	var out: Array = []
	for item: String in spec.split(","):
		var parts := item.split(":")
		var sub := parts[0]
		var on_top := parts.size() < 2 or parts[1] == "t"
		var g := parts[2] if parts.size() > 2 else "guarda"
		var how := parts[3] if parts.size() > 3 else ""
		var pos := "chao:%s:%d" % [g, 0 if on_top else 1]
		if how == "sprawl":
			out.append(_b("pega_pescoco", 0, pos, {"sub": sub}))
		else:
			out.append(_b("passa", 0 if on_top else 1, pos))
			out.append({"wait": 0.6})
		out.append(_b("fin", 0, pos, {"sub": sub, "lock": how != "solta"}))
		if how == "fim":
			out.append(_b("fim", 0, pos, {"m": "FIN"}))
			out.append({"wait": 3.0})
		elif how != "solta":
			out.append(_b("escapa", 1, pos, {"sub": sub}))
		out.append({"wait": 0.5})
		if how != "fim":
			out.append(_b("levanta", 1, "solto"))
			out.append({"wait": 0.5})
	return out


## Uma queda por vez; depois de cada uma os dois levantam.
func _tds(ks: Array) -> Array:
	var out: Array = []
	for k: String in ks:
		if k == "puxar_guarda":
			out.append(_b("puxa_guarda", 0, "chao:guarda:1"))
		else:
			out.append(_b("queda", 0, "chao:guarda:0", {"td": k, "ok": true}))
		out.append({"wait": 0.8})
		out.append(_b("levanta", 1, "solto"))
		out.append({"wait": 0.6})
	return out


## Golpes que não entram, para ver a defesa de cada escola (o lutador 1 defende; use --bb).
func _misses() -> Array:
	var out: Array = []
	var n := 0
	for it: Array in [["jab", "head"], ["direto", "head"], ["gancho", "head"], ["chute_alto", "head"], ["chute_corpo", "body"], ["chute_baixo", "leg"]]:
		n += 1
		out.append(_b("golpe", 0, "solto", {"k": it[0], "z": it[1], "hit": false, "dist": 1, "t": 10.0 + float(n) / 7.0 + 0.01}))
		out.append({"wait": 0.7})
	return out


## Um golpe por vez, todos acertando, com pausa entre eles (para --peak).
func _each(ks: Array) -> Array:
	var out: Array = []
	for k: String in ks:
		out.append(_b("golpe", 0, "solto", {"k": k, "z": "leg" if FightEngine.STRIKES[k]["zone"] == "legs" else FightEngine.STRIKES[k]["zone"], "hit": true, "dmg": 0.5, "dist": 1}))
		out.append({"wait": 0.7})
	return out


func _initialize() -> void:
	var cases := ["ritmo", "troca", "clinch", "chao", "ko", "pos", "quedas", "golpes", "golpes2", "golpes3", "golpes7", "golpes8", "golpes9", "golpes11", "golpes12", "golpes13", "golpes14", "golpes15", "golpes16", "defesas", "trans", "fins", "intervalo", "calco"]
	var bad_total := 0
	var frames_total := 0
	for which: String in cases:
		for fem: bool in [false, true]:
			var w := GameWorld.new()
			w.rng.seed = 5
			var div := "F57" if fem else "M77"
			var fa := FighterGenerator.make(w, div, 70.0, 0, false, "BRA")
			var fb := FighterGenerator.make(w, div, 70.0, 0, false, "USA")
			fa.base = "boxe"
			fb.base = "muay_thai"
			# O palco é carregado na hora: pelo nome da classe, ele seria compilado antes de os autoloads
			# existirem (o palco puxa o UIKit, que usa o UIManager) e o Godot acusaria erro de script.
			var st: Control = (load("res://scripts/ui/fight2d/fight_stage_2d.gd") as GDScript).new()
			st.setup(w, fa, fb)
			st.size = Vector2(SW, SH)
			root.add_child(st)
			await process_frame
			st.set_process(false)
			var beats: Array = (_cases().get(which, []) as Array).duplicate(true)
			var frame := 0
			var after := 0.0
			var bad := 0
			var first := []
			for k in 50:
				st._process(1.0 / 60.0)
			while frame < 20000:
				if st.idle() and not beats.is_empty() and (beats[0] as Dictionary).has("wait"):
					beats[0]["wait"] = float(beats[0]["wait"]) - 1.0 / 60.0
					if float(beats[0]["wait"]) <= 0.0:
						beats.pop_front()
				elif st.idle() and not beats.is_empty():
					st.add_beat(beats.pop_front())
				elif st.idle():
					after += 1.0 / 60.0
					if after > 1.2:
						break
				st._process(1.0 / 60.0)
				for ri in st.rigs.size():
					var rg: Rig2D = st.rigs[ri]
					var jj: Dictionary = rg.joints(300.0, 600.0, 40.0)
					var Uh: float = jj["U"]
					for sd in ["nl", "fl"]:
						var an: Vector2 = jj[sd + "_an"]
						var kn: Vector2 = jj[sd + "_kn"]
						var toe: Vector2 = jj[sd + "_toe"]
						var tdv := (toe - an).normalized()
						var shin := (an - kn).normalized()
						var h := (600.0 - an.y) / Uh
						# Perna de pé (canela quase em pé, tornozelo perto do chão) com o pé para trás.
						if shin.y > 0.6 and h < 0.6 and tdv.x * rg.dir < -0.2:
							bad += 1
							if first.size() < 6:
								first.append("f%d r%d %s toe(%.2f,%.2f) shin(%.2f,%.2f) h%.2f sit%.1f" % [frame, ri, sd, tdv.x, tdv.y, shin.x, shin.y, h, float(rg.pose.get("sit", 0.0))])
				frame += 1
			frames_total += frame
			bad_total += bad
			print(which, " fem=", fem, " quadros=", frame, " pes_para_tras=", bad, " ", first)
			st.queue_free()
			await process_frame
	print("TOTAL quadros=", frames_total, " ruins=", bad_total)
	quit()
