extends RefCounted
## Só para fichas fictícias novas do circuito expandido e rascunhos criados
## pelo olheiro. Tudo parte da ficha já sorteada. Sem números por origem,
## sem migração em saves e sem sorteios no gerador compartilhado da carreira.

const Profile := preload("res://scripts/generation/generated_profile.gd")

## Um fundamento principal, outro de apoio e uma lacuna por forma de lutar.
## Os pesos de golpes só mudam a escolha de arma, nunca o acerto ou dano.
const PRACTICE := {
	"pressao": ["cardio", "maos", "por_baixo", ["gancho", "jab", "chute_baixo"]],
	"contragolpe": ["defesa", "qi", "clinch", ["direto", "uppercut", "gancho"]],
	"nocauteador": ["maos", "potencia", "cardio", ["overhand", "gancho", "direto"]],
	"distancia": ["chutes", "movimentacao", "clinch", ["chute_frontal", "jab", "chute_corpo", "chute_baixo"]],
	"sprawl": ["def_queda", "movimentacao", "queda", ["direto", "uppercut", "joelhada"]],
	"wrestleboxe": ["maos", "queda", "chutes", ["overhand", "jab", "gancho"]],
	"grade": ["clinch", "forca", "movimentacao", ["joelhada", "cotovelada", "uppercut"]],
	"pressao_chao": ["queda", "por_cima", "por_baixo", ["overhand", "gancho", "cotovelada"]],
	"controle": ["por_cima", "queda", "chutes", ["jab", "joelhada", "gancho"]],
	"finalizador": ["finalizacao", "por_baixo", "defesa", ["chute_baixo", "direto", "joelhada"]],
	"brigador": ["maos", "clinch", "defesa", ["overhand", "gancho", "uppercut"]],
	"completo": ["qi", "defesa", "potencia", ["direto", "jab", "chute_baixo", "joelhada"]],
}


## Depois das substituições da abertura. A vaga usada de molde para um atleta
## publicado nunca passa por aqui. O amador que sobrou ainda tinha o corpo
## do molde antigo e podia ter uma formação incompatível com a idade.
static func opening(w: GameWorld) -> void:
	if not Promotions.expanded(w) or w.week != 0:
		return
	for f: Fighter in w.fighters.values():
		if f.retired or RealWorld.is_real_fighter(f) or f.vida.has("espelho") or f.look.has("ed"):
			continue
		if not Profile.DIVISIONS.has(f.division) or f.vida.has("rep") or not f.history.is_empty():
			continue
		var age := w.age_of(f)
		var d := DataDB.division(f.division)
		var local := RandomNumberGenerator.new()
		local.seed = hash([w.seed, f.face_seed, "circuito inicial"])
		var level := f.level()
		var pro := f.is_pro()
		var before := AttrModel.body_mods(f)
		Profile.body(f, local, d)
		if f.vida.has("circuito"):
			# Preserva a seleção, o histórico e o ajuste de experiência de
			# Profile.regional. Só corrige o efeito das medidas do molde.
			_body_delta(f, before)
			finish(f, age, level, w.week, d)
			Profile.training_build(f, w.week)
			InkStudio.design(f,age)
			continue
		FighterGenerator._make_attrs(f, local, level, age, d, true)
		var gift: Dictionary = Bio.gift(f).get("attrs", {})
		for k: String in gift:
			f.attrs[k] = clampf(f.a(k) + float(gift[k]), 18.0, 99.0)
		Trajetoria.assign(f, local, level, age, not pro, true)
		if pro:
			var previous := int(f.record.w) - int(f.record.l)
			FighterGenerator._make_record(f, local, level, age, true)
			f.rating += 2.0 * (int(f.record.w) - int(f.record.l) - previous)
			f.wear = f.fights() * local.randf_range(0.02, 0.06)
		finish(f, age, level, w.week, d)
		Profile.training_build(f, w.week)
		InkStudio.design(f,age)


## A experiência amadora varia inclusive entre estreantes da mesma idade.
## Atletas vindos de outro esporte podem ir direto ao profissional. Quem
## ainda está no amador também pode chegar sem nenhuma luta ou com derrotas.
static func _amateur(f: Fighter, rng: RandomNumberGenerator, age: int, level: float, kind: String) -> void:
	var debut := int(f.vida.get("estreia_mma", age))
	var start := 17 if kind == "prodigio" else (23 if kind == "tardio" else 18)
	var cap := clampi(2 + 3 * (debut - start), 1, 12)
	var transfer := kind in ["selecao", "universitario", "estadio", "faixa_preta"]
	var typical := 1.6 if transfer else (3.1 if kind == "tardio" else 5.3)
	var fights := clampi(roundi(rng.randfn(minf(typical, cap * 0.72), 1.9)), 0, cap)
	var edge := clampf(0.52 + (level - 45.0) * 0.012 + rng.randfn(0.0, 0.10), 0.30, 0.91)
	var wins := 0
	for i in fights:
		wins += int(rng.randf() < edge)
	f.amateur = {"w": wins, "l": fights - wins}


## O jovem normalmente está mais perto do limite do que um veterano
## acostumado a cortar. Não altera a correlação altura/envergadura da divisão.
static func _mass(f: Fighter, age: int, d: Dictionary) -> void:
	if age >= 25 or f.division == "M120":
		return
	var before := AttrModel.body_mods(f)
	var excess := maxf(0.0, f.natural_kg - float(d.limit_kg))
	f.natural_kg = snappedf(f.natural_kg - excess * 0.31 * (1.0 - smoothstep(18.0, 25.0, age)), 0.1)
	_body_delta(f, before)


static func _body_delta(f: Fighter, before: Dictionary) -> void:
	var after := AttrModel.body_mods(f)
	for k: String in after:
		f.attrs[k] = clampf(f.a(k) + roundf(float(after[k]) - float(before[k])), 18.0, 99.0)


## O repertório nasce da escola, das qualidades atuais e do que funcionou
## no cartel. Um resultado isolado pesa pouco. A escolha é entre soluções
## próximas, sem favorecer um estilo por país ou por equipe.
static func _practice(f: Fighter, rng: RandomNumberGenerator, level: float) -> void:
	var row: Array = Profile.DIVISIONS[f.division]
	var span := clampf((f.reach_cm - float(row[2])) / float(row[3]), -2.0, 2.0)
	var scores := Archetype.scores(f)
	var wins := float(f.record.w)
	scores.distancia += 4.6 * span
	scores.grade -= 3.1 * span
	scores.finalizador += 11.0 * (float(f.record.sub_w) - wins * 0.20) / (wins + 5.0)
	scores.nocauteador += 10.0 * (float(f.record.ko_w) - wins * 0.32) / (wins + 5.0)
	# Em novatos o queixo e a coragem já são adultos. Não tomar a diferença
	# em relação à técnica em formação como predileção por brigar de peito aberto.
	scores.brigador -= maxf(0.0, 59.0 - level) * 0.78
	var weights := {}
	for id: String in PRACTICE:
		weights[id] = exp(float(scores[id]) / 5.0)
	var id := String(RngUtil.weighted_key(rng, weights))
	var drill: Array = PRACTICE[id]
	var developed := smoothstep(1.0, 22.0, f.fights() + 0.5 * (int(f.amateur.w) + int(f.amateur.l)))
	var emphasis := rng.randf_range(3.5, 6.5) * (1.0 - 0.28 * developed)
	var shifts := [emphasis, 0.65 * emphasis, -0.82 * emphasis]
	for i in shifts.size():
		var k := String(drill[i])
		f.attrs[k] = clampf(f.a(k) + roundf(float(shifts[i])), 18.0, 99.0)
	# O veterano cobre parte da lacuna mais exposta no cartel.
	if f.fights() >= 6:
		var guard := "def_finalizacao" if int(f.record.sub_l) > int(f.record.ko_l) else "defesa"
		var losses := maxi(int(f.record.ko_l), int(f.record.sub_l))
		f.attrs[guard] = minf(99.0, f.a(guard) + mini(3, losses))
	for i in 3:
		var gap := roundi(level) - f.level()
		if gap == 0:
			break
		for key: String in Fighter.ATTRS:
			if not AttrModel.GENE.has(key):
				f.attrs[key] = clampf(f.a(key) + gap, 18.0, 99.0)
	_repertoire(f, rng, drill[3], span)


## Formato de repertório já consumido pelo motor e pelo rig. A marca
## "treino" indica uma preferência fictícia. Não grava contagens observadas,
## posições de luta ou um estilo fixo que impeça a evolução do arquétipo.
static func _repertoire(f: Fighter, rng: RandomNumberGenerator, tools: Array, span: float) -> void:
	var school := Styles.profile(f)
	var weights := {}
	for k: String in tools:
		var skill := String(FightEngine.STRIKES[k].skill)
		weights[k] = Styles.strike_mult(school, k) * exp((f.a(skill) - f.level()) / 20.0)
	var weapon := String(RngUtil.weighted_key(rng, weights))
	var g := {weapon: snappedf(rng.randf_range(1.25, 1.52), 0.01)}
	var kicks := clampf((f.a("chutes") - f.a("maos")) / 18.0, -1.0, 1.0)
	var legs := clampf(0.10 + 0.047 * kicks + rng.randfn(0.0, 0.023), 0.055, 0.19)
	var body := clampf(0.14 - 0.013 * span + rng.randfn(0.0, 0.03), 0.085, 0.235)
	if weapon in ["gancho", "joelhada", "chute_corpo"]:
		body += 0.027
	if weapon == "chute_baixo":
		legs += 0.031
	var tempo := clampf(1.0 + (f.a("cardio") - f.level()) * 0.005 + rng.randfn(0.0, 0.044), 0.86, 1.15)
	var mv := RealRep.motion(f)
	mv[0] = snappedf(float(mv[0]) * lerpf(1.0, tempo, 0.65), 0.01)
	mv[1] = snappedf(float(mv[1]) * rng.randf_range(0.88, 1.12), 0.01)
	mv[2] = snappedf(clampf(float(mv[2]) - span * 0.09, -1.0, 1.0), 0.01)
	mv[3] = snappedf(float(mv[3]) * rng.randf_range(0.89, 1.11), 0.01)
	var rep := {"treino": true, "mv": mv, "g": g, "r": snappedf(7.6 * tempo, 0.01),
		"z": [snappedf(1.0 - legs - body, 0.001), snappedf(body, 0.001), snappedf(legs, 0.001)]}
	if f.a("finalizacao") >= f.level() + 3.0 and not school.subs.is_empty():
		var hold := String(RngUtil.weighted_key(rng, school.subs))
		rep.s = {hold: snappedf(maxf(0.5, float(school.subs[hold]) * 0.54), 0.01)}
		if f.a("finalizacao") >= f.avg(["maos", "chutes"]) + 6.0:
			f.sig = hold
	elif f.a(String(FightEngine.STRIKES[weapon].skill)) >= f.level() and weapon in Signature.STRIKE_SIGS:
		f.sig = weapon
	f.vida["rep"] = rep


static func finish(f: Fighter, age: int, level: float, week: int, d: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([f.id, f.face_seed, "safra mma"])
	var kind := String(Trajetoria.of(f)[0])
	if not f.vida.has("circuito"):
		_amateur(f, rng, age, level, kind)
		Profile.experience(f, week, age)
	_mass(f, age, d)
	_practice(f, rng, level)
	# A margem herdada do talento diminui perto do auge. O estreante tardio
	# pode amadurecer depois, enquanto um longo histórico de KOs cobra preço.
	var punishment := mini(3, int(f.record.ko_l))
	var early := int(kind == "prodigio" and f.fights() >= 20)
	f.peak_age = clampi(f.peak_age + int(kind == "tardio") - early - int(punishment >= 3), 26, 35)
	var room := maxf(0.0, f.potential - level)
	var runway := smoothstep(-1.0, 5.0, f.peak_age - age)
	var progress := rng.randf_range(0.88, 1.13) * lerpf(0.16, 1.0, runway)
	var ceiling := maxf(f.level(), 97.0 if f.gift != "" else 96.0)
	f.potential = snappedf(clampf(f.level() + room * progress + runway * 1.1, f.level(), ceiling), 0.01)
	f.wear += 0.08 * punishment
	VisualIdentity.sync(f)


## Só nas vitórias regionais simuladas. Uma parte dos desfechos ilustra
## a técnica de formação. A chave vem da ficha inicial para a lembrança
## não mudar com o treino atual, sem trocar método, rival, data ou resultado.
static func finish_detail(f: Fighter, bout: Dictionary, index: int) -> void:
	var rep := RealRep.of(f)
	if not rep.get("treino", false) or RealWorld.is_real_fighter(f) or f.vida.has("espelho"):
		return
	if absi(hash([f.face_seed, index, "desfecho"])) % 100 >= 42:
		return
	if bout.method == "FIN":
		var subs: Dictionary = rep.get("s", {})
		if not subs.is_empty():
			bout.detail = "finalização (%s)" % Styles.sub(String(subs.keys()[0])).name
		return
	var punches: Dictionary = rep.get("g", {})
	if punches.is_empty():
		return
	var strike := String(punches.keys()[0])
	if bout.method == "KO" and strike in ["gancho", "direto", "uppercut", "overhand", "joelhada", "cotovelada", "chute_corpo"]:
		bout.detail = "nocaute (%s)" % String(Signature.NAMES[strike]).to_lower()
	elif bout.method == "TKO" and strike == "chute_baixo":
		bout.detail = "chutes nas pernas"
