extends SceneTree
## Mede o contato de cada golpe no palco 2D: no quadro em que o golpe chega, quanto o membro que
## bate está esticado (1,0 = todo esticado), a distância entre os quadris e o quanto a ponta (luva,
## canela, joelho, cotovelo) ficou longe do alvo. Braço muito dobrado no contato = lutadores perto
## demais; ponta longe do alvo = golpe que "entra" no ar.
## xvfb-run -a -s "-screen 0 700x520x24" godot --path . --resolution 600x420 --script res://tools/contact_probe.gd -- [--ba=boxe --bb=muay_thai] [--miss] [--z=body]

const LIST := ["jab", "direto", "gancho", "uppercut", "overhand", "cotovelada", "joelhada", "chute_baixo", "chute_corpo",
	"chute_alto", "chute_frontal", "chute_giratorio", "chute_panturrilha", "backfist", "superman", "gancho_tras", "chute_obliquo"]

var SW := 568
var SH := 384


var force_z := ""


func _b(k: String, hit: bool, n: int) -> Dictionary:
	var z := "head" if force_z == "" else force_z
	if force_z != "":
		pass
	elif k in ["joelhada", "chute_corpo", "chute_frontal", "chute_giratorio"]:
		z = "body"
	elif k in ["chute_baixo", "chute_obliquo", "chute_panturrilha"]:
		z = "leg"
	return {"r": 1, "t": 10.0 + float(n) * 0.37, "type": "golpe", "side": n % 2, "pos": "solto", "g": "", "top": -1, "cage": false,
		"dist": 1, "k": k, "z": z, "hit": hit, "dmg": 0.5}


func _initialize() -> void:
	var base_a := "boxe"
	var base_b := "muay_thai"
	var hit := true
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--ba="):
			base_a = a.get_slice("=", 1)
		elif a.begins_with("--bb="):
			base_b = a.get_slice("=", 1)
		elif a == "--miss":
			hit = false
		elif a.begins_with("--z="):
			# Todos os golpes no mesmo alvo (--z=body: socos na linha da cintura).
			force_z = a.get_slice("=", 1)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var w := GameWorld.new()
	w.rng.seed = 5
	var fa := FighterGenerator.make(w, "M77", 70.0, 0, false, "BRA")
	var fb := FighterGenerator.make(w, "M77", 70.0, 0, false, "USA")
	fa.base = base_a
	fb.base = base_b
	var st := FightStage2D.new()
	st.setup(w, fa, fb)
	st.size = Vector2(SW, SH)
	root.add_child(st)
	await process_frame
	st.set_process(false)
	for k in 50:
		st._process(1.0 / 60.0)
	var beats: Array = []
	var n := 0
	for k: String in LIST:
		beats.append(_b(k, hit, n))
		n += 1
	var rows: Array = []
	var guard := 0
	var wait := 0.0
	while (not beats.is_empty() or not st.idle()) and guard < 20000:
		guard += 1
		if st.idle() and not beats.is_empty():
			if wait > 0.0:
				wait -= 1.0 / 60.0
			else:
				st.add_beat(beats.pop_front())
				wait = 0.8
		var was := bool(st._act.get("hit", true))
		st._process(1.0 / 60.0)
		if st._act.is_empty() or String(st._act["type"]) != "golpe":
			continue
		if was or not bool(st._act["hit"]):
			continue
		var b: Dictionary = st._act["b"]
		var k := String(b["k"])
		var a := int(b["side"])
		var ra: Rig2D = st.rigs[a]
		var rd: Rig2D = st.rigs[1 - a]
		var ja := ra.joints(0.0, 0.0, 1.0)
		var jd := rd.joints(0.0, 0.0, 1.0)
		var tip := st._strike_tip(a, k)
		var code := String((FightStage2D.CONTACT[k] as Array)[0])
		var side := "n" if (ra.dir > 0.0) != ra.southpaw else "f"
		if code.begins_with("R"):
			side = "f" if side == "n" else "n"
		var part := code.substr(1, 1)
		var root_pt: Vector2 = ja[side + "a_sh"] if part in ["a", "e"] else ja["hip"]
		var reach: float = {"a": (ra.upper_arm + ra.forearm) * ra.reach_k, "e": ra.upper_arm * ra.reach_k, "l": ra.thigh_length + ra.shin_length, "k": ra.thigh_length}[part]
		var limb_end: Vector2 = ja[side + "a_wr"] if part == "a" else (ja[side + "a_el"] if part == "e" else (ja[side + "l_an"] if part == "l" else ja[side + "l_kn"]))
		var ext := root_pt.distance_to(limb_end) / reach
		var z := String(b["z"])
		var tgt: Vector2 = jd["head"]
		if z == "body":
			tgt = (jd["neck"] as Vector2).lerp(jd["hip"], 0.45)
		elif z == "leg":
			tgt = (jd[rd.lead() + "l_kn"] as Vector2).lerp(jd["hip"], 0.3)
		var hip_gap := absf((jd["hip"] as Vector2).x - (ja["hip"] as Vector2).x)
		var torso_gap := absf((jd["neck"] as Vector2).x - (ja["neck"] as Vector2).x)
		rows.append("%-18s ext=%.2f  quadris=%.2f  peitos=%.2f  ponta->alvo=%.2f  passo=%.2f" % [k, ext, hip_gap, torso_gap,
			tip.distance_to(tgt) if tip != Vector2.INF else -1.0, float(st._act.get("step", 0.0))])
	for r: String in rows:
		print(r)
	quit()
