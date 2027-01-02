class_name AttrModel
extends RefCounted
## O que é de nascença e o que se treina, como na vida real.
##
## - Queixo e coração são do lutador, não do nível: o garoto que acabou de chegar pode ter queixo
##   de granito, e o campeão pode ter queixo de vidro. O queixo só cai (dano, nocautes, idade);
##   o coração cresce um pouco quando ele vira luta perdida.
## - Velocidade e potência são mais genética do que treino: melhoram pouco na academia.
##   Força cresce bem até uns 26 anos e devagar depois; fôlego é o que mais responde ao treino e o
##   primeiro a ir embora quando ele fica parado.
## - A leitura de luta (QI) vem das lutas, não do saco de pancada.
## - O corpo pesa: braço longo para a altura ajuda as mãos e a distância; o alto da categoria chuta
##   de mais longe e é mais fácil de derrubar; quem anda bem acima do limite é mais forte.
## - Derrota ensina: quem foi finalizado estuda a defesa de finalização, quem foi derrubado o
##   tempo todo treina a defesa de queda.

## Sobe quando muda o modelo: o save antigo passa uma vez por `migrate`.
const VERSION := 1

## Quanto cada atributo responde ao treino (1 = técnica comum).
const TRAIN_K := {
	"maos": 1.05, "chutes": 1.05, "potencia": 0.4, "clinch": 1.05, "movimentacao": 0.95, "defesa": 1.0,
	"queda": 1.05, "def_queda": 1.05, "por_cima": 1.05, "por_baixo": 1.05, "finalizacao": 1.05, "def_finalizacao": 1.05,
	"forca": 0.8, "velocidade": 0.3, "cardio": 1.3, "queixo": 0.0, "coracao": 0.0, "qi": 0.35,
}
## Genética: média e desvio de quem nasceu com aquilo (antes da categoria e da arte).
const GENE := {"queixo": [61.0, 9.0], "coracao": [60.0, 10.0], "velocidade": [60.0, 9.0], "potencia": [58.0, 9.0]}
## No sorteio, quanto o nível pesa em cada atributo físico (o resto é genética).
const LEVEL_SHARE := {"queixo": 0.0, "coracao": 0.15, "velocidade": 0.45, "potencia": 0.5}


## Fator de treino do atributo `k` aos `age` anos.
static func train_k(k: String, age: int) -> float:
	var t := float(TRAIN_K.get(k, 1.0))
	if k == "forca" and age >= 27:
		t *= 0.5
	elif k == "velocidade" and age >= 26:
		t *= 0.4
	return t


## Valor de nascença de `k` (fixo pelo lutador; não gasta o sorteio do mundo).
static func gene(f: Fighter, k: String) -> float:
	# Guardado no lutador: o treino pede velocidade e potência de mil lutadores toda semana.
	var key := "%d|%s|%s" % [f.id, f.first, f.last]
	if f.get_meta(&"genes_key", "") != key:
		f.set_meta(&"genes_key", key)
		f.set_meta(&"genes", {})
	var memo: Dictionary = f.get_meta(&"genes")
	if not memo.has(k):
		memo[k] = _gene(f, k)
	return float(memo[k])


static func _gene(f: Fighter, k: String) -> float:
	var r := RandomNumberGenerator.new()
	r.seed = hash([0 if f.vida.has("real") else f.id, f.root_name()[0], f.root_name()[1], "genes", k])
	var g: Array = GENE.get(k, [60.0, 9.0])
	return float(g[0]) + clampf(r.randfn(0.0, 1.0), -2.6, 2.6) * float(g[1])


## Atributos de nascença no sorteio do lutador (antes do ajuste fino do nível).
static func roll_innate(f: Fighter, at: Dictionary, level: float, bias: Dictionary) -> void:
	for k: String in GENE:
		var share := float(LEVEL_SHARE[k])
		var g := gene(f, k)
		at[k] = g * (1.0 - share) + level * share + float(bias.get(k, 0.0)) * 0.6
	# Mulheres batem menos forte para o mesmo peso (no UFC o nocaute delas é bem mais raro).
	if f.is_female():
		at["potencia"] -= 4.0


## O corpo no atributo: envergadura, altura na categoria e peso fora da balança.
static func body_mods(f: Fighter) -> Dictionary:
	var hm := float(FighterGenerator.HEIGHT.get(f.division, 176))
	# Envergadura contra a média da categoria (no UFC ela passa a altura em 3 a 6 cm nos homens).
	var ape := clampf(float(f.reach_cm - f.height_cm) - float(GenReal.APE.get(f.division, 2.0)), -10.0, 14.0)
	var tall := clampf(float(f.height_cm) - hm, -14.0, 14.0)
	var limit := float(DataDB.division(f.division).get("limit_kg", 70.0))
	# Quanto ele anda acima do limite (o peso-pesado não corta: conta o quanto falta).
	var over := (f.natural_kg / limit - 1.1) if f.division != "M120" else (f.natural_kg - limit + 7.0) / limit
	var m := {}
	m["maos"] = ape * 0.3
	m["movimentacao"] = ape * 0.2 + tall * 0.15
	m["defesa"] = ape * 0.15
	m["chutes"] = tall * 0.3
	m["clinch"] = tall * 0.15
	m["queda"] = -tall * 0.3
	m["def_queda"] = -tall * 0.25
	m["forca"] = clampf(over * 90.0, -6.0, 7.0) - tall * 0.15
	m["potencia"] = clampf(over * 30.0, -3.0, 3.0)
	m["cardio"] = -clampf(over * 25.0, -2.0, 3.0)
	return m


## Teto de treino dos atributos de nascença: a velocidade não passa muito do que ele nasceu com.
static func innate_cap(f: Fighter, k: String, cap: float) -> float:
	if k == "velocidade":
		var wt := float(DataDB.division(f.division).get("wt", 0.5))
		return minf(cap, maxf(f.a(k), gene(f, k) + 9.0 - (wt - 0.5) * 14.0))
	if k == "potencia":
		var ko := float(DataDB.division(f.division).get("ko", 1.0))
		return minf(cap, maxf(f.a(k), gene(f, k) + 10.0 + (ko - 1.0) * 22.0))
	return cap


## Depois da luta: experiência (QI), lição da derrota e coração de quem virou.
static func after_fight(w: GameWorld, f: Fighter, o: Fighter, st: Dictionary, st_opp: Dictionary, res_code: String, method: String, rounds_done: int) -> void:
	if o == null:
		return
	var r := RandomNumberGenerator.new()
	r.seed = hash([f.id, o.id, w.week, "licao"])
	var n := f.fights()
	var stage := 1.4 if n <= 8 else (1.0 if n <= 20 else 0.6)
	var p := clampf(0.2 + rounds_done * 0.08 + (o.level() - f.level()) / 50.0, 0.08, 0.75) * stage
	var qi_cap := Development.skill_ceiling(f, "qi") + 6.0
	if f.a("qi") < minf(97.0, qi_cap) and r.randf() < p:
		_up(w, f, "qi")
	if res_code == "D" and r.randf() < 0.45:
		var opp_tot: Dictionary = st_opp.get("total", {})
		var lesson := ""
		if method == "FIN":
			lesson = "def_finalizacao"
		elif int(opp_tot.get("td", 0)) >= 3:
			lesson = "def_queda"
		elif method in ["KO", "TKO"]:
			lesson = "defesa"
		elif float(opp_tot.get("ctrl", 0.0)) > 240.0:
			lesson = "por_baixo"
		if lesson != "" and f.a(lesson) < Development.skill_ceiling(f, lesson):
			_up(w, f, lesson)
	# Foi ao chão ou esteve perto de apagar e venceu mesmo assim.
	if res_code == "V" and (int(st.get("kd", 0)) > 0 or float(st.get("head", 0.0)) > 1.6) and f.a("coracao") < 95.0 and r.randf() < 0.5:
		_up(w, f, "coracao")


static func _up(w: GameWorld, f: Fighter, k: String) -> void:
	f.attrs[k] = f.a(k) + 1.0
	Evolution.note(w, f, k, 1.0, "luta")


## Parado por lesão: o fôlego vai embora (e volta rápido no treino).
static func idle_week(w: GameWorld, f: Fighter) -> void:
	if f.a("cardio") > 30.0 and w.rng.randf() < 0.09:
		var c0 := f.a("cardio")
		f.attrs["cardio"] = c0 - 1.0
		Evolution.note(w, f, "cardio", -1.0, "lesao")


## Save de antes do modelo: a safra nova tinha queixo e coração do nível de amador e levava isso
## para a elite. Quem ainda tem pouca estrada recebe o queixo e o coração de nascença (menos o
## dano que já tomou); ninguém perde ponto.
static func migrate(w: GameWorld) -> void:
	for f: Fighter in w.fighters.values():
		if f.retired or f.fights() > 12:
			continue
		var chin := gene(f, "queixo") + float(Styles.attr_bias(f.base, f.base2).get("queixo", 0.0)) * 0.6 - f.wear * 1.5 - int(f.record.get("ko_l", 0)) * 2.0
		if chin > f.a("queixo"):
			f.attrs["queixo"] = roundf(clampf(chin, 18.0, 95.0))
		var heart := gene(f, "coracao") * 0.85 + f.level() * 0.15
		if heart > f.a("coracao"):
			f.attrs["coracao"] = roundf(clampf(heart, 18.0, 95.0))
