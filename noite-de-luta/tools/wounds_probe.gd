extends SceneTree
## As feridas ponto por ponto (4.63, `fight_wounds.gd` e `fight_hurt.gd`): onde cada golpe machuca, como o corte sangra, fecha e
## reabre, o olho que incha, o nariz, o canto, o arquivo, a tela e a luta de boxe que passa de um round para o outro.
## Uso: godot --headless --path . --script res://tools/wounds_probe.gd [-- --tabela]
const Wounds := preload("res://scripts/systems/fight_wounds.gd")
const Hurt := preload("res://scripts/systems/fight_hurt.gd")
const Cutman := preload("res://scripts/systems/cutman.gd")
const Match := preload("res://scripts/systems/boxing_match.gd")
const Bout := preload("res://scripts/systems/boxing_bout.gd")
const DT := 1.0 / 30.0
var _n := 0
var _bad := 0
var _table := false


func _check(ok: bool, what: String) -> void:
	_n += 1
	if not ok:
		_bad += 1
		print("FALHOU: ", what)


func _initialize() -> void:
	_table = "--tabela" in OS.get_cmdline_user_args()
	_run.call_deferred()


func _run() -> void:
	_hands()
	_edges()
	_life()
	_eye()
	_nose()
	_corner()
	_file()
	var beats := _played()
	_screen(beats)
	_watched()
	_boxing()
	_towel()
	print("Feridas · %d verificações · %d falhas" % [_n, _bad])
	quit(int(_bad > 0))


# --- O lado do golpe ----------------------------------------------------------------------

## O corte tem de nascer no lado do rosto em que a tela desenha a luva. A tabela do palco e a do motor contam a mesma mão.
func _hands() -> void:
	var w := GameWorld.new()
	w.rng.seed = 3
	var e := FightEngine.new()
	e.setup(FighterGenerator.make(w, "M70", 70.0, 26), FighterGenerator.make(w, "M70", 70.0, 26), 3, false, w.rng, {})
	var rear := 1 if e._stance(0) == 0 else -1
	for kind: String in FightEngine.STRIKES:
		if not FightStage2D.CONTACT.has(kind):
			continue
		var drawn := -rear if String(FightStage2D.CONTACT[kind][0]).begins_with("L") else rear
		_check(Hurt.limb(e, 0, kind) == drawn, "%s: o motor machuca do lado %d e a tela bate do lado %d" % [kind, Hurt.limb(e, 0, kind), drawn])
	_check(Wounds.flank_of("gancho", -1.0) == 1.0, "gancho de esquerda pega o lado direito de quem leva")
	_check(Wounds.flank_of("backfist", -1.0) == -1.0, "golpe girado chega pelo outro lado")


# --- Quanto corta -------------------------------------------------------------------------

## `n` golpes iguais, cada um num rosto novo: [cortes, sobrancelha e pálpebra, profundidade média, comprimento médio].
func _burst(kind: String, force: float, sport := "mma", ounces := 0.0, ground := false, before := Callable(), n := 6000) -> Array:
	var cuts := 0
	var brow := 0
	var deep := 0.0
	var long := 0.0
	var luck := RandomNumberGenerator.new()
	luck.seed = hash([kind, ground])
	var w := Wounds.new(sport, 1, ounces)
	w.reseed(hash([kind, sport, ground]))
	for k in n:
		w.clear()
		if before.is_valid():
			before.call(w)
		var out := w.strike(kind, force * luck.randf_range(0.55, 1.5), luck.randf_range(0.35, 1.0), 1.0 if k % 2 == 0 else -1.0, ground)
		if out.opened:
			cuts += 1
			brow += int(out.part == Wounds.BROW)
			deep += w.cut_now[out.cut].x
			long += w.cut_at[out.cut].w
	return [float(cuts) / n, float(brow) / maxi(1, cuts), deep / maxi(1, cuts), long / maxi(1, cuts)]


func _edges() -> void:
	var elbow := _burst("cotovelada", 0.62)
	var floor_elbow := _burst("cotovelada", 0.62, "mma", 0.0, true)
	var glove := _burst("direto", 0.62, "mma", 0.0, false, Callable(), 16000)
	var hook := _burst("gancho", 0.62, "mma", 0.0, false, Callable(), 16000)
	var shin := _burst("chute_alto", 0.95)
	var box := _burst("gancho", 0.95, "boxe", 10.0, false, Callable(), 16000)
	var small := _burst("gancho", 1.35, "boxe", 8.0, false, Callable(), 16000)
	var big := _burst("gancho", 1.35, "boxe", 14.0, false, Callable(), 16000)
	if _table:
		for row: Array in [["cotovelo em pé", elbow], ["cotovelo no chão", floor_elbow], ["direto de 4 onças", glove], ["gancho de 4 onças", hook], ["canela", shin], ["gancho de 10 onças", box]]:
			print("%-20s abre %.2f%% · sobrancelha %.0f%% · fundo %.2f · %.1f cm" % [row[0], row[1][0] * 100.0, row[1][1] * 100.0, row[1][2], row[1][3]])
	_check(elbow[0] > 0.06 and elbow[0] < 0.22, "cotovelo em pé corta de 6 a 22%% do que entra (%.1f%%)" % (elbow[0] * 100.0))
	_check(floor_elbow[0] > 0.06 and floor_elbow[0] < 0.26, "cotovelo no chão corta de 6 a 26%% (%.1f%%)" % (floor_elbow[0] * 100.0))
	_check(glove[0] > 0.0005 and glove[0] < 0.011, "a luva de 4 onças corta pouco (%.2f%%)" % (glove[0] * 100.0))
	_check(elbow[0] > 12.0 * glove[0], "o cotovelo corta muito mais que a luva (%.1f vezes)" % (elbow[0] / maxf(0.0001, glove[0])))
	_check(box[0] < hook[0], "a luva de 10 onças corta menos que a de 4 (%.2f%% e %.2f%%)" % [box[0] * 100.0, hook[0] * 100.0])
	_check(small[0] > big[0] * 1.3, "a de 8 corta mais que a de 14 (%.2f%% e %.2f%%)" % [small[0] * 100.0, big[0] * 100.0])
	_check(elbow[1] > 0.38 and elbow[1] < 0.85, "a sobrancelha leva a maior parte dos cortes de cotovelo (%.0f%%)" % (elbow[1] * 100.0))
	_check(elbow[3] > 1.0 and elbow[3] < 3.6, "o corte mede de 1 a 3,6 cm (%.1f)" % elbow[3])
	var tender := _burst("gancho", 1.35, "boxe", 10.0, false, func(w: Wounds) -> void:
		w.swell.fill(Vector4(0.7, 0.7, 0.7, 0.7))
		w.raw.fill(Vector4(0.6, 0.6, 0.6, 0.6)), 16000)
	var whole := _burst("gancho", 1.35, "boxe", 10.0, false, func(w: Wounds) -> void: w.grease.fill(Vector4.ZERO), 16000)
	var oiled := _burst("gancho", 1.35, "boxe", 10.0, false, func(w: Wounds) -> void: w.grease.fill(Vector4.ONE), 16000)
	_check(tender[0] > whole[0] * 1.25, "pele inchada e ralada abre mais (%.2f%% e %.2f%%)" % [tender[0] * 100.0, whole[0] * 100.0])
	_check(oiled[0] < whole[0] * 0.8, "vaselina protege (%.2f%% e %.2f%%)" % [oiled[0] * 100.0, whole[0] * 100.0])


# --- A vida do corte ----------------------------------------------------------------------

func _with_cut(at: Vector2, deep := 0.5, sport := "mma") -> Wounds:
	var w := Wounds.new(sport, 7)
	w.grease.fill(Vector4.ZERO)
	w.strike("cotovelada", 0.62, 0.8, -1.0 if at.x > 0.0 else 1.0, false, 0.0, deep, -1, at)
	return w


func _wait(w: Wounds, seconds: float, strain := 0.5, resting := false) -> void:
	for k in roundi(seconds / DT):
		w.step(DT, strain, false, resting)


func _life() -> void:
	var w := _with_cut(Vector2(0.36, 0.33))
	_check(w.has_cut(0) and w.cut_kind[0] == Wounds.SLICED, "cotovelo fatia")
	_check(w.cut_now[0].z < 0.02, "a pele leva um instante para encher de sangue")
	_wait(w, 6.0)
	var fresh := w.cut_now[0].z
	_check(fresh > 0.25, "corte novo corre (%.2f)" % fresh)
	var open := w.cut_now[0].y
	_wait(w, 240.0)
	_check(w.cut_now[0].z < fresh * 0.60, "em quatro minutos ele segura parte do sangue (%.2f para %.2f)" % [fresh, w.cut_now[0].z])
	_check(w.cut_now[0].y >= open, "a abertura não fecha sozinha")
	_check(w.cut_past[0].x > 0.35 and w.cut_past[0].y > 0.02, "o sangue fica no rosto e seca (%.2f, %.2f)" % [w.cut_past[0].x, w.cut_past[0].y])
	_check(w.stain[0].z > 0.05, "pinga no peito")
	var calm := w.cut_now[0].z
	var again := w.strike("direto", 0.9, 1.0, -1.0, false, 0.0, 0.0, -1, Vector2(0.36, 0.33))
	_check(again.cut == 0 and not again.opened, "o golpe em cima do corte pega nele, sem abrir outro")
	_wait(w, 6.0)
	_check(w.cut_now[0].z > calm * 1.35 and w.cut_now[0].y > open, "e ele volta a correr, mais aberto (%.2f para %.2f)" % [calm, w.cut_now[0].z])
	_check(float(again.burst) > 0.1, "o sangue que estava ali salta (%.2f)" % again.burst)
	var far := w.cut_now[0].x
	w.strike("direto", 0.9, 1.0, 1.0, false, 0.0, 0.0, -1, Vector2(-0.54, -0.19))
	_check(is_equal_approx(w.cut_now[0].x, far), "golpe do outro lado do rosto não abre este corte")
	# Descanso e esforço.
	var rested := _with_cut(Vector2(0.36, 0.33))
	var racing := _with_cut(Vector2(0.36, 0.33))
	_wait(rested, 60.0, 0.1)
	_wait(racing, 60.0, 1.0)
	_check(racing.cut_now[0].z > rested.cut_now[0].z * 1.2, "coração acelerado sangra mais (%.2f e %.2f)" % [racing.cut_now[0].z, rested.cut_now[0].z])
	# A mesma semente dá o mesmo rosto.
	var one := Wounds.new("mma", 99)
	var two := Wounds.new("mma", 99)
	for k in 40:
		one.strike(["gancho", "direto", "cotovelada"][k % 3], 0.8, 0.7, 1.0 if k % 2 == 0 else -1.0)
		two.strike(["gancho", "direto", "cotovelada"][k % 3], 0.8, 0.7, 1.0 if k % 2 == 0 else -1.0)
		one.step(0.5, 0.6)
		two.step(0.5, 0.6)
	_check(one.freeze() == two.freeze(), "a mesma semente dá o mesmo rosto")


# --- O olho -------------------------------------------------------------------------------

func _eye() -> void:
	var w := Wounds.new("mma", 5)
	w.puffy = 1.0
	for k in 9:
		w.strike("cruzado", 0.75, 0.9, -1.0, false, 0.0, 0.0, 1, Vector2(0.37, -0.10))
	var now := w.bulk(Wounds.RIGHT)
	_wait(w, 180.0)
	_check(w.bulk(Wounds.RIGHT) > now * 1.6, "o olho continua inchando depois do golpe (%.2f para %.2f)" % [now, w.bulk(Wounds.RIGHT)])
	_check(w.lids.x > w.lids.y + 0.1, "fecha o olho que levou (%.2f e %.2f)" % [w.lids.x, w.lids.y])
	_check(w.sight(Wounds.LEFT) > 0.95, "o outro continua inteiro")
	_check(w.blind(1.0, true) > w.blind(-1.0, true) + 0.05, "a mão em arco some do lado fechado")
	_check(w.puffed(1) == Wounds.RIGHT and w.work_at(1)[1].x > 0.0, "o ferro vai para o lado inchado")
	var iced := w.twin()
	iced.ice_eye(Wounds.RIGHT, 1.0)
	_check(iced.bulk(Wounds.RIGHT) < w.bulk(Wounds.RIGHT) * 0.85, "o ferro desincha (%.2f para %.2f)" % [w.bulk(Wounds.RIGHT), iced.bulk(Wounds.RIGHT)])
	# O corte de sobrancelha pinga no olho de baixo dele, o da maçã não.
	var brow := _with_cut(Vector2(0.36, 0.30), 0.6)
	var cheek := _with_cut(Vector2(0.54, -0.19), 0.6)
	_wait(brow, 25.0, 0.8)
	_wait(cheek, 25.0, 0.8)
	_check(brow.eyes.x > 0.3 and brow.eyes.y < 0.02, "o sangue da sobrancelha direita cega o olho direito (%.2f, %.2f)" % [brow.eyes.x, brow.eyes.y])
	_check(cheek.eyes.x < 0.02, "o corte da maçã não cega")
	var dim := brow.sight(Wounds.RIGHT)
	brow.wipe(Wounds.RIGHT)
	_check(brow.sight(Wounds.RIGHT) > dim + 0.1, "passar a luva devolve a vista (%.2f para %.2f)" % [dim, brow.sight(Wounds.RIGHT)])
	_check(brow.stain[0].x > 0.05, "e suja a luva")


# --- Nariz e boca -------------------------------------------------------------------------

func _nose() -> void:
	var broke := 0
	var bled := 0
	for k in 1500:
		var w := Wounds.new("mma", k)
		var out := w.strike("direto", 1.35, 1.0, 1.0, false, 0.0, 0.0, -1, Vector2(0.0, 0.05))
		bled += int(w.nose_body.x + w.nose_body.y > 0.0)
		broke += int(out.nose == "quebra")
	_check(broke > 60 and broke < 750, "soco em cheio no nariz quebra às vezes (%d de 1500)" % broke)
	_check(bled > broke, "e sangra mais do que quebra (%d)" % bled)
	var w := Wounds.new("mma", 1)
	w._break_nose(1.4, 1.0)
	_wait(w, 20.0)
	_check(w.nose.z > 0.1 and w.nose.w > 0.1 and w.nose.x < 0.0, "nariz quebrado corre pelas duas narinas e entorta para o outro lado")
	_check(w.stuffy() > 0.3, "e tira o ar (%.2f)" % w.stuffy())
	var stuffed := w.nose.z
	w.cotton(1.0)
	_wait(w, 4.0)
	_check(w.nose.z < stuffed * 0.4, "o algodão segura (%.2f para %.2f)" % [stuffed, w.nose.z])
	_check(w.nose.y == 1.0, "mas quebrado continua quebrado")


# --- O canto ------------------------------------------------------------------------------

func _corner() -> void:
	var w := _with_cut(Vector2(-0.40, 0.31), 0.6, "boxe")
	w.strike("gancho", 1.3, 1.0, -1.0, false, 0.0, 0.0, 1, Vector2(0.37, -0.10))
	w.strike("gancho", 1.3, 1.0, -1.0, false, 0.0, 0.0, 1, Vector2(0.37, -0.10))
	_wait(w, 20.0)
	var c := Cutman.new()
	var face := w.old_face()
	c.setup(0.6, face[2], face[0], face[1], 0.6, 0.2, w)
	_check(c.spots[0].distance_to(Vector2(0.40, 0.31)) < 0.02, "o cotonete vai ao corte de verdade (%s)" % c.spots[0])
	_check(c.lumps[1].x < 0.0, "o ferro vai ao olho direito, do outro lado do corte (%s)" % c.lumps[1])
	_check(c.place("ferro", 1) == c.lumps[1] and c.place("cotonete", 0) == c.spots[0], "cada ferramenta tem o seu lugar")
	_check(c.tool == "cotonete", "sangue primeiro")
	c.work(DT, c.spots[0], 0.6)
	_check(c.on == 0 and c.fit > 0.9, "a mão em cima do corte trabalha nele")
	var none := w.twin()
	var all := w.twin()
	none.rest(60.0)
	all.rest(60.0)
	all.tend([1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0])
	_wait(none, 40.0, 0.7)
	_wait(all, 40.0, 0.7)
	_check(all.cut_now[0].z < none.cut_now[0].z * 0.35, "o cotonete segura o round seguinte (%.2f contra %.2f)" % [all.cut_now[0].z, none.cut_now[0].z])
	_check(all.bulk(Wounds.RIGHT) < none.bulk(Wounds.RIGHT), "o ferro também (%.2f contra %.2f)" % [all.bulk(Wounds.RIGHT), none.bulk(Wounds.RIGHT)])
	_check(all.cut_now[0].x >= w.cut_now[0].x and all.cut_now[0].y >= w.cut_now[0].y, "o canto não costura: a beirada continua aberta")
	all.strike("gancho", 1.5, 1.0, 1.0, false, 0.0, 0.0, -1, Vector2(-0.40, 0.31))
	_wait(all, 6.0, 0.8)
	_check(all.cut_now[0].z > none.cut_now[0].z * 0.5, "uma luva em cima desfaz o trabalho (%.2f)" % all.cut_now[0].z)
	# Sem trabalho nenhum a toalha limpa o rosto e não fecha nada.
	var wiped := w.twin()
	wiped.towel()
	_check(wiped.cut_past[0].z > 0.8 and is_equal_approx(wiped.cut_now[0].z, w.cut_now[0].z), "a toalha limpa, não fecha")
	var slow := w.twin()
	for k in 300:
		slow.mop(1.0 - exp(-DT * Wounds.MOP))
	_check(slow.cut_past[0].z > 0.8, "a toalha da tela chega ao mesmo lugar")


# --- O arquivo ----------------------------------------------------------------------------

func _file() -> void:
	var w := Wounds.new("boxe", 31)
	for k in 60:
		w.strike(["jab", "direto", "gancho", "uppercut"][k % 4], 1.3, 0.9, 1.0 if k % 2 == 0 else -1.0, false, 0.0, 0.5 if k % 23 == 0 else 0.0)
		_wait(w, 1.5)
	var page := w.freeze()
	_check(Wounds.valid(page) and page.size() < 260, "o rosto cabe em %d bytes" % page.size())
	var back := Wounds.new("boxe", 1)
	back.thaw(page)
	_check(back.freeze() == page, "ir e voltar não muda nada")
	_check(absf(back.cut_now[0].x - w.cut_now[0].x) < 0.01 and absf(back.bulk(0) - w.bulk(0)) < 0.02, "e o rosto é o mesmo")
	var copy := back.twin()
	copy.strike("gancho", 1.5, 1.0, 1.0)
	_check(back.freeze() == page, "a cópia não mexe no original")
	_check(not Wounds.valid(page.slice(0, page.size() - 3)) and not Wounds.valid("nada") and not Wounds.valid(PackedByteArray()), "arquivo cortado não entra")
	var broken := page.duplicate()
	broken[2 + 13] = 40
	_check(not Wounds.valid(broken), "ponto que não existe não entra")
	var sheet := w.sheet()
	var cut: Vector4 = sheet[1][0]
	w.strike("gancho", 1.5, 1.0, 1.0)
	_wait(w, 3.0)
	_check(sheet[1][0] == cut, "a folha da tela não muda depois")


# --- Luta jogada --------------------------------------------------------------------------

## Uma luta de MMA com golpes dos dois lados. Devolve os lances com a folha do rosto.
func _played() -> Dictionary:
	var w := GameWorld.new()
	w.rng.seed = 1204
	var a := FighterGenerator.make(w, "M70", 74.0, 26, false, "BRA", "muay_thai")
	var b := FighterGenerator.make(w, "M70", 74.0, 26, false, "BRA", "dutch_kb")
	var e := FightEngine.new()
	e.setup(a, b, 3, false, w.rng, {"narrate": true})
	_check(e.hurt == null, "a luta simulada não tem feridas ponto por ponto")
	e.play_rules = true
	e.set_level(2)
	var mem := {"wait": 0.0, "n": 0}
	var drift := 0.0
	var same := true
	for r in 2:
		e.set_control(-1)
		e.begin_round()
		e.set_control(0)
		if e.hurt == null:
			break
		while e.round_live and not e.finished:
			mem.wait = float(mem.wait) - DT
			var act := ""
			if e.pos == "solto" and mem.wait <= 0.0 and e.direct_range > -0.4:
				act = ["jab", "cotovelada", "direto", "gancho", "chute_baixo", "cotovelada"][int(mem.n) % 6]
				mem.n = int(mem.n) + 1
				mem.wait = 0.7
			e.direct_step(DT, Vector2(clampf(0.9 - e.direct_range, -1.0, 1.0), 0.0), act)
			for i in 2:
				var s: Dictionary = e.s[i]
				var face: Array = e.hurt.skin[i].old_face()
				for k in 4:
					drift = maxf(drift, absf(float(s.sites[k]) - float(face[0][k])))
		if e.finished or r == 1:
			break
		e.between_rounds()
		for i in 2:
			e.apply_corner(i)
	_check(e.hurt != null and e.hurt.skin.size() == 2, "a luta jogada tem")
	_check(drift < 0.03, "os números de sempre acompanham as feridas (%.3f)" % drift)
	var hits := 0
	for bt: Dictionary in e.beats:
		if bt.type in ["golpe", "gnp"] and bt.get("hit", false) and bt.get("z", "head") == "head":
			hits += 1
			same = same and bt.has("flank") and bt.has("spot") and int(bt.flank) in [-1, 1] and absf(float(bt.spot[0])) < 1.2
			same = same and Wounds.OLD[Wounds._nearest(Vector2(bt.spot[0], bt.spot[1]), int(bt.contact_site))] == int(bt.contact_site)
		if bt.type == "gnp":
			same = same and int(bt.get("hand", 0)) in [-1, 1]
	_check(hits > 10 and same, "cada golpe na cabeça diz o lado e o ponto (%d golpes)" % hits)
	return {"w": w, "a": a, "b": b, "beats": e.beats, "skin": e.hurt.skin}


# --- A tela -------------------------------------------------------------------------------

## O palco recebe os lances e mostra o mesmo rosto que o motor tem. A reprise volta ao rosto de antes.
func _screen(fight: Dictionary) -> void:
	var stage := FightStage2D.new()
	root.add_child(stage)
	stage.set_process(false)
	stage.setup(fight.w, fight.a, fight.b)
	_check(stage.rigs[0].harm != null and stage.rigs[0].harm.clean(), "o palco começa com o rosto limpo")
	var seen := 0
	var hand_ok := true
	var early: Dictionary = {}
	for b: Dictionary in fight.beats:
		stage._apply_state(b, true)
		for i in 2:
			stage.rigs[i].harm.step(0.2, 0.5)
		if b.type == "gnp":
			stage._start(b)
			var arm := String(stage._act.get("arm", ""))
			var rig: Rig2D = stage.rigs[int(b.side)]
			var right := (arm.left(1) == rig.rear()) != stage._southpaw(int(b.side))
			hand_ok = hand_ok and right == (int(b.hand) > 0)
			seen += 1
		if early.is_empty() and not stage.rigs[1].harm.clean():
			early = stage._frame(DT)
	_check(hand_ok, "no chão a mão desenhada é a mão que machucou (%d golpes)" % seen)
	for i in 2:
		stage._wound(fight.beats.back(), i)
		var shown: Wounds = stage.rigs[i].harm
		var real: Wounds = fight.skin[i]
		var gap := 0.0
		for k in Wounds.CUTS:
			gap = maxf(gap, (shown.cut_at[k] - real.cut_at[k]).length() + absf(shown.cut_now[k].x - real.cut_now[k].x))
		_check(gap < 0.12, "atleta %d: os cortes da tela são os do motor (%.3f)" % [i, gap])
		_check((shown.lids - real.lids).length() < 0.12, "atleta %d: e os olhos também (%s e %s)" % [i, shown.lids, real.lids])
	if not early.is_empty():
		var late := stage._frame(DT)
		var now := (stage.rigs[1].harm as Wounds).freeze()
		stage._restore_damage(early)
		_check((stage.rigs[1].harm as Wounds).freeze() != now, "a reprise volta ao rosto daquele instante")
		stage._restore_damage(late)
		_check((stage.rigs[1].harm as Wounds).freeze() == now, "e o ao vivo volta ao de agora")
	stage.queue_free()


# --- Luta assistida -----------------------------------------------------------------------

## Na luta da CPU o rosto sai dos números dela, sem mudar nada na simulação.
func _watched() -> void:
	var off := 0.0
	var puff := 0.0
	var jumps := 0
	var cuts := 0
	for k in 14:
		var w := GameWorld.new()
		w.rng.seed = 300 + k
		var a := FighterGenerator.make(w, "M70", 72.0, 26, false, "BRA", ["muay_thai", "boxe", "wrestling"][k % 3])
		var b := FighterGenerator.make(w, "M70", 72.0, 26, false, "BRA", "mma")
		var e := FightEngine.new()
		e.setup(a, b, 3, false, w.rng, {"narrate": true})
		e.run_all()
		var skin: Array[Wounds] = [Wounds.new("mma", k), Wounds.new("mma", k + 50)]
		var where := [{}, {}]
		for bt: Dictionary in e.beats:
			for i in 2:
				if bt.type == "round" and int(bt.get("n", 1)) > 1:
					skin[i].rest(60.0)
				var hand := -1.0 if String((FightStage2D.CONTACT.get(String(bt.get("k", "")), ["R"]) as Array)[0]).begins_with("L") else 1.0
				skin[i].follow(bt, i, hand)
				skin[i].step(0.4, 0.6)
				for c in Wounds.CUTS:
					if not skin[i].has_cut(c):
						continue
					var way := signf(skin[i].cut_at[c].x)
					var id := "%d:%d" % [c, int(skin[i].cut_body[c].z)]
					if where[i].has(id) and where[i][id] != way:
						jumps += 1
					where[i][id] = way
				if bt.has("sites") and bt.type != "fim":
					var face: Array = skin[i].old_face()
					for site in 2:
						off = maxf(off, float(bt.sites[i][site]) - float(face[0][site]) if float(bt.sites[i][site]) < 0.9 else 0.0)
				if bt.has("swell"):
					puff = maxf(puff, absf(float(bt.swell[i]) - Wounds.old_puff(maxf(skin[i].bulk(0), skin[i].bulk(1)), "mma")) if float(bt.swell[i]) < 1.1 else 0.0)
		for i in 2:
			cuts += int(where[i].size() > 0)
	_check(cuts > 2, "luta assistida também corta (%d atletas de 28)" % cuts)
	_check(jumps == 0, "o corte não troca de lado do rosto (%d)" % jumps)
	_check(off < 0.14, "a profundidade segue a simulação (%.2f)" % off)
	_check(puff < 0.16, "o inchaço também (%.2f)" % puff)


# --- Boxe ---------------------------------------------------------------------------------

func _pair(w: GameWorld) -> Array:
	var out := []
	for k in 2:
		var f := FighterGenerator.make(w, "M70", 74.0, 26, false, "BRA", "boxe")
		f.look["bx_style"] = ["pressao", "equilibrado"][k]
		out.append(f)
	return out


## O robô bate e cobre. Serve para encher o rosto dos dois.
func _round(m: Match, e: FightEngine, mem: Dictionary) -> Array:
	var orders: Array = m.open_round("equilibrado", "")
	Bout.enter(m, e, 0)
	while e.round_live:
		mem.wait = float(mem.get("wait", 0.0)) - DT
		var act := ""
		if not e.boxe.counting() and e.pos == "solto" and mem.wait <= 0.0 and e.direct_range > -0.2:
			act = ["jab", "direto", "gancho", "uppercut"][int(mem.get("n", 0)) % 4]
			mem.n = int(mem.get("n", 0)) + 1
			mem.wait = 0.9
		e.direct_step(DT, Vector2(clampf(0.8 - e.direct_range, -1.0, 1.0), 0.0), act)
	m.write(m.round_no, Bout.pack(m, e))
	m.play_round(orders, m.record(m.round_no))
	return orders


func _boxing() -> void:
	var w := GameWorld.new()
	w.rng.seed = 8
	var two := _pair(w)
	var m := Match.new()
	m.setup(two[0], two[1], 6, 4421, {"corner": true, "pro": true})
	var e: FightEngine = null
	var mem := {}
	var orders := []
	for r in 3:
		if not m.result.is_empty():
			break
		if r == 2:
			m.write(3, {"care": [1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0, 1.0]})
		if e == null:
			# O motor nasce depois de o primeiro round abrir, como na tela.
			orders.append(m.open_round("equilibrado", ""))
			e = Bout.engine(m, two[0], two[1], 2, 1)
			Bout.enter(m, e, 0)
			while e.round_live:
				e.direct_step(DT, Vector2(clampf(0.8 - e.direct_range, -1.0, 1.0), 0.0), "jab" if e.direct_range > 0.0 and int(e.t * 30.0) % 40 == 0 else "")
			m.write(1, Bout.pack(m, e))
			m.play_round(orders[0], m.record(1))
			_check(m.boxer(0).wounds != null, "o round jogado deixa as feridas com o boxeador")
			_check(m.record(1).has("w"), "e no registro da luta")
			continue
		var before := [m.boxer(0).wounds.freeze(), m.boxer(1).wounds.freeze()]
		orders.append(_round(m, e, mem))
		_check(m.boxer(0).wounds.freeze() != before[0], "round %d: o rosto segue do anterior" % (r + 1))
	# O resto da luta sai da simulação, com o rosto que ele já tem.
	while m.result.is_empty():
		var go := ["equilibrado", ""]
		orders.append(go)
		m.run_round(go[0], go[1])
	var page := var_to_bytes(m.played)
	_check(page.size() < 40000, "três rounds jogados ocupam %d bytes" % page.size())
	var back: Array = bytes_to_var(page)
	for rec: Dictionary in back:
		_check(Bout.valid(rec), "registro lido é válido")
	var again := Match.new()
	again.setup(two[0], two[1], 6, 4421, {"corner": true, "pro": true, "played": back})
	for row: Array in orders:
		if again.result.is_empty():
			again.run_round(row[0], row[1])
	_check(str(again.result) == str(m.result), "salvar e recarregar dá a mesma luta")
	for i in 2:
		_check(again.boxer(i).wounds.freeze() == m.boxer(i).wounds.freeze(), "e o mesmo rosto no atleta %d" % i)
		_check(absf(again.boxer(i).swell - m.boxer(i).swell) < 0.01, "com o mesmo inchaço")
	var old: Array = bytes_to_var(page)
	for rec: Dictionary in old:
		rec.erase("w")
		_check(Bout.valid(rec), "registro de antes das feridas continua válido")
	var past := Match.new()
	past.setup(two[0], two[1], 6, 4421, {"corner": true, "pro": true, "played": old})
	for row: Array in orders:
		if past.result.is_empty():
			past.run_round(row[0], row[1])
	_check(not past.result.is_empty() and past.boxer(0).wounds == null, "carreira salva antes desta versão abre e termina a luta")
	var h: Array = m.health()
	_check(h.size() == 2 and h[0].has_all(["cuts", "nose", "hand", "eyes", "head", "weeks"]), "o laudo tem tudo")
	_check(str(h) == str(m.health()), "e não sorteia nada")


# --- Toalha, luva, casa e risco -----------------------------------------------------------

func _towel() -> void:
	var w := GameWorld.new()
	w.rng.seed = 21
	var two := _pair(w)
	var m := Match.new()
	m.setup(two[0], two[1], 8, 77, {"corner": true, "pro": true})
	for r in 3:
		m.run_round("equilibrado", "")
	_check(m.result.is_empty(), "a luta está de pé")
	m.halt(0, "toalha")
	_check(m.result.get("method", "") == "TKO" and int(m.result.winner) == 1 and not m.result.medical and m.result.get("towel", false) and int(m.result.round) == 3, "a toalha entre os rounds: %s" % m.result.get("method", "nada"))
	var back: Array = bytes_to_var(var_to_bytes(m.played))
	_check(back.all(func(rec: Dictionary) -> bool: return Bout.valid(rec)), "registro da toalha é válido")
	var again := Match.new()
	again.setup(two[0], two[1], 8, 77, {"corner": true, "pro": true, "played": back})
	for r in 3:
		if again.result.is_empty():
			again.run_round("equilibrado", "")
	_check(str(again.result) == str(m.result), "recarregada, é a mesma parada")
	# No meio do round que está passando na tela.
	var mid := Match.new()
	mid.setup(two[0], two[1], 8, 77, {"corner": true, "pro": true})
	mid.run_round("equilibrado", "")
	var score := str(mid.cards)
	mid.run_round("equilibrado", "")
	mid.halt(1, "toalha", 64.5)
	_check(mid.result.get("method", "") == "TKO" and int(mid.result.winner) == 0 and absf(float(mid.result.time) - 64.5) < 0.1 and int(mid.result.round) == 2, "a toalha aos 64 segundos: %s" % [mid.result.get("time", -1.0)])
	_check(str(mid.cards) == score, "o round que não acabou não entra na papeleta (%s e %s)" % [score, mid.cards])
	_check(mid.health().size() == 2, "e o laudo sai")
	_check(m.halt(0, "corte").is_empty(), "luta acabada não para de novo")
	# As opções pesam para o lado certo e, sem elas, a luta é a mesma.
	var downs := [0, 0]
	var open := [0, 0]
	var home := [0, 0]
	for k in 240:
		var a: Fighter = two[k % 2]
		var b: Fighter = two[1 - k % 2]
		for n in 2:
			var risky := Match.new()
			risky.setup(a, b, 8, 9000 + k, {"corner": true, "pro": true, "risk": [0.5, 1.8][n]})
			risky.run_all()
			downs[n] += int(risky.result.method in ["KO", "TKO"])
			var pads := Match.new()
			pads.setup(a, b, 8, 9000 + k, {"corner": true, "pro": true, "gloves": [14.0, 8.0][n]})
			pads.run_all()
			open[n] += int(pads.boxer(0).cut > 0.0) + int(pads.boxer(1).cut > 0.0)
			var crowd := Match.new()
			crowd.setup(a, b, 8, 9000 + k, {"corner": true, "pro": true, "home": [-1, 1][n]})
			crowd.run_all()
			home[n] += int(int(crowd.result.winner) == 0)
	if _table:
		print("nocautes com risco 0,5 e 1,8: ", downs, " · cortes com 14 e 8 onças: ", open, " · vitórias fora e em casa: ", home)
	_check(downs[1] > downs[0] * 1.3, "mais risco, mais nocaute (%s)" % [downs])
	_check(open[1] > open[0] * 1.2, "luva menor, mais corte (%s)" % [open])
	_check(home[1] > home[0], "a casa ajuda em round parelho (%s)" % [home])
