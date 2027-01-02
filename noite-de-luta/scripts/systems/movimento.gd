class_name Movimento
extends RefCounted
## Como cada atleta se posta e anda (4.63): altura das mãos, perfil, tronco, base, passo, distância, cabeça, fintas,
## troca de base e o jeito de entrar e de sair. É só o que se vê: o motor da luta não lê nada daqui.
##
## Três origens, e `fonte` diz qual vale para o atleta:
## 2. a tabela escrita à mão de quem todo mundo reconhece (tools/movimento_real.tsv, com as análises lidas);
## 1. o que os números dele no UFC dizem sobre o movimento (tools/movimento_real.py);
## 0. o jeito em pé dele (`OwnStyle.STAND`), o peso e um pouco que é só dele: gerados, circuito e quem não tem luta medida.
##
## Nada é salvo e nada sorteia: o mesmo atleta anda igual em toda luta, no Mundo real, no mundo fictício e na loja.
## A luta 3D recebe por `OwnStyle.guard` (a guarda) e por `no_boneco` (passo, ritmo e manias). O perfil inteiro fica em
## `Rig2D.manner.mov` para quem desenha a luta.

const PATH := "res://data/world/movimento_real.json"

## Médias de cada jeito em pé entre os 172 atletas da tabela que estão no elenco (puxadas para a média geral onde há poucos).
## Mãos: 0 cintura, 1 peito, 2 queixo, 3 alta. Perfil: 0 de frente, 3 de lado. Tronco: 0 para trás, 3 curvado. Base e altura:
## 0 curta ou agachada, 2 comprida ou em pé. Cadência, quique e passada: 1 é o comum. Vai: -2 espera, 2 persegue.
const JEITO := {
	"jab_longo": {"mao_f": 1.57, "longe_f": 0.80, "mao_t": 1.79, "perfil": 1.40, "tronco": 1.18, "base": 1.02, "altura": 1.50, "cadencia": 1.16, "quica": 1.07, "passada": 0.98, "vai": 0.76, "gira": 1.25, "dist": 0.44, "puxa": 0.39, "linha": 0.63, "finta": 1.62, "troca": 0.62},
	"pressao_boxe": {"mao_f": 2.01, "longe_f": 0.34, "mao_t": 2.29, "perfil": 1.10, "tronco": 1.53, "base": 1.04, "altura": 1.09, "cadencia": 0.97, "quica": 0.80, "passada": 0.94, "vai": 1.21, "gira": 0.69, "dist": 0.06, "puxa": 0.05, "linha": 1.02, "finta": 1.24, "troca": 0.36},
	"contragolpe": {"mao_f": 1.59, "longe_f": 0.93, "mao_t": 1.82, "perfil": 1.54, "tronco": 1.03, "base": 1.17, "altura": 1.36, "cadencia": 1.13, "quica": 1.04, "passada": 0.96, "vai": 0.40, "gira": 1.12, "dist": 0.52, "puxa": 0.74, "linha": 0.31, "finta": 1.55, "troca": 0.45},
	"mao_pesada": {"mao_f": 1.67, "longe_f": 0.53, "mao_t": 1.86, "perfil": 1.10, "tronco": 1.42, "base": 1.10, "altura": 1.17, "cadencia": 0.95, "quica": 0.74, "passada": 1.01, "vai": 1.04, "gira": 0.55, "dist": 0.23, "puxa": 0.22, "linha": 0.39, "finta": 1.13, "troca": 0.28},
	"chute_baixo": {"mao_f": 1.99, "longe_f": 0.61, "mao_t": 2.18, "perfil": 0.94, "tronco": 1.43, "base": 0.99, "altura": 1.35, "cadencia": 0.98, "quica": 0.80, "passada": 0.96, "vai": 0.95, "gira": 0.83, "dist": 0.37, "puxa": 0.12, "linha": 0.62, "finta": 1.13, "troca": 0.43},
	"chutador": {"mao_f": 1.82, "longe_f": 0.63, "mao_t": 2.07, "perfil": 1.18, "tronco": 1.08, "base": 1.02, "altura": 1.57, "cadencia": 1.12, "quica": 1.01, "passada": 0.95, "vai": 0.77, "gira": 0.78, "dist": 0.43, "puxa": 0.49, "linha": 0.29, "finta": 1.18, "troca": 0.44},
	"lateral": {"mao_f": 1.26, "longe_f": 0.93, "mao_t": 1.51, "perfil": 2.07, "tronco": 1.01, "base": 1.26, "altura": 1.35, "cadencia": 1.34, "quica": 1.34, "passada": 1.00, "vai": 0.45, "gira": 1.86, "dist": 0.71, "puxa": 0.45, "linha": 0.77, "finta": 2.02, "troca": 0.41},
	"giros": {"mao_f": 1.08, "longe_f": 0.88, "mao_t": 1.21, "perfil": 1.80, "tronco": 1.14, "base": 1.15, "altura": 1.60, "cadencia": 1.39, "quica": 1.42, "passada": 1.02, "vai": 0.27, "gira": 1.87, "dist": 0.68, "puxa": 0.62, "linha": 0.59, "finta": 2.03, "troca": 1.15},
	"clinch_thai": {"mao_f": 2.00, "longe_f": 0.67, "mao_t": 2.16, "perfil": 0.90, "tronco": 1.21, "base": 0.93, "altura": 1.56, "cadencia": 0.92, "quica": 0.77, "passada": 0.85, "vai": 1.28, "gira": 0.56, "dist": 0.08, "puxa": 0.13, "linha": 0.39, "finta": 1.00, "troca": 0.35},
	"dirty": {"mao_f": 1.79, "longe_f": 0.73, "mao_t": 1.88, "perfil": 0.98, "tronco": 1.59, "base": 1.08, "altura": 1.02, "cadencia": 1.02, "quica": 0.83, "passada": 1.02, "vai": 1.23, "gira": 0.49, "dist": -0.06, "puxa": 0.08, "linha": 0.44, "finta": 1.09, "troca": 0.27},
	"volume": {"mao_f": 1.67, "longe_f": 0.64, "mao_t": 1.81, "perfil": 1.08, "tronco": 1.63, "base": 1.07, "altura": 1.07, "cadencia": 1.22, "quica": 1.16, "passada": 1.02, "vai": 1.25, "gira": 1.06, "dist": 0.19, "puxa": 0.11, "linha": 0.86, "finta": 1.47, "troca": 0.58},
}
## O que o peso muda para o mesmo jeito de lutar: por unidade de log(peso / 77 kg), entre os homens da tabela. O pesado anda
## mais devagar, quica menos, dá passo menor e tira menos a cabeça do lugar.
const PESO := {"cadencia": -0.39, "quica": -0.50, "passada": -0.24, "altura": 0.24, "linha": -0.57, "troca": -0.41}
## Quanto cada um foge da média do seu jeito, para os dois lados.
const PROPRIO := {"mao_f": 0.32, "longe_f": 0.28, "mao_t": 0.26, "perfil": 0.36, "tronco": 0.30, "base": 0.20, "altura": 0.26, "cadencia": 0.18,
	"quica": 0.28, "passada": 0.14, "vai": 0.45, "gira": 0.50, "lado": 0.60, "dist": 0.26, "puxa": 0.25, "linha": 0.35, "finta": 0.45}
const FAIXA := {"vai": [-2.0, 2.0], "lado": [-1.0, 1.0], "dist": [-1.0, 1.0], "longe_f": [0.0, 2.4], "base": [0.0, 2.0], "altura": [0.0, 2.0], "troca": [0.0, 2.0]}

const FINTAS := ["jab", "mao", "dir", "niv", "cab", "omb", "chu"]
const ENTRADAS := ["jab", "dir", "ovr", "raj", "niv", "chu", "cli", "mao", "esp"]
const SAIDAS := ["reto", "ang", "fica", "agarra"]

# --- Das réguas de leitura para as medidas do palco --------------------------------------------------------------
# Os pontos das mãos, do perfil e do tronco são as médias das 41 guardas acertadas à mão na vista 3D, na mesma régua.
const ALTURA_F := [[0.0, -0.92], [0.5, -0.72], [1.0, -0.42], [1.5, -0.20], [2.0, -0.02], [2.5, 0.12], [3.0, 0.19]]
const ALTURA_T := [[0.0, -0.80], [1.0, -0.32], [1.5, -0.15], [2.0, 0.01], [2.5, 0.08], [3.0, 0.17]]
const LONGE_F := [[0.0, 0.0], [0.5, 0.11], [1.0, 0.26], [1.5, 0.42], [2.0, 0.60], [2.4, 0.86]]
const LONGE_T := [[0.0, 0.22], [1.0, 0.12], [2.0, 0.04], [3.0, -0.02]]
## Quanto a linha dos ombros fica virada para o outro: 0 é o peito de frente, 42 graus é de lado.
const PERFIL := [[0.0, -2.0], [0.5, 5.0], [1.0, 12.0], [1.5, 19.0], [2.0, 27.0], [2.5, 34.0], [3.0, 42.0]]
## Cada gravação de guarda já traz o ombro virado, em graus (média do ciclo): a guarda só gira o que falta.
const GIRO := {"boxe_a": 19.0, "boxe_b": 8.9, "boxe_c": 20.8, "solto_a": 6.9, "solto_b": -11.4, "firme_a": 25.8, "firme_b": 37.8, "baixo_a": 11.3, "baixo_b": -2.9}
const TRONCO := [[0.0, -7.0], [0.5, -4.5], [1.0, -1.0], [1.5, 1.5], [2.0, 3.5], [2.5, 7.0], [3.0, 11.0]]
## Base em pernas (comprimento), largura pelo perfil e altura do quadril, como em `BASES` de capture_layer.gd.
const COMPRIDA := [[0.0, 0.45], [1.0, 0.55], [2.0, 0.72]]
const LARGA := [[0.0, 0.38], [1.0, 0.34], [2.0, 0.30], [3.0, 0.25]]
const QUADRIL := [[0.0, 0.866], [1.0, 0.912], [2.0, 0.952]]
## Até onde a perna estica na guarda, da bacia ao meio da base, em pernas: daí para cima o passo puxa o quadril para baixo. São uns
## 15 graus de joelho, o que a perna da frente dobra nas lutas medidas em vídeo.
const FOLGA := 0.992

## Só para comparar o antes e o depois nas sondas e nos filmes (NDL_SEM_MOVIMENTO=1).
static var off := OS.get_environment("NDL_SEM_MOVIMENTO") == "1"
static var _doc := {}
static var _index := {}
static var _cards := {}
static var _lock := Mutex.new()


static func _rows() -> Dictionary:
	if _doc.is_empty():
		var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH)) if FileAccess.file_exists(PATH) else null
		_doc = raw if raw is Dictionary else {"campos": [], "atletas": {}, "manias": {}}
		for n: int in (_doc.campos as Array).size():
			_index[String(_doc.campos[n])] = n
	return _doc


static func reset() -> void:
	_lock.lock()
	_cards.clear()
	_lock.unlock()


## O perfil de movimento do atleta. Campos nas réguas de `JEITO`, mais: `lado` (-1 gira para a esquerda dele, 1 para a
## direita), `dist` (-1 colado, 1 longe), `puxa`, `linha` e `rola` (como tira a cabeça, 0 a 3), `finta` (0 a 3) com o gosto em
## `fintas`, `entra` e `sai` ({jeito: peso}), `troca` (0 a 2; ver `trocas_por_minuto`), `mania` e `fonte`.
static func de(f: Fighter) -> Dictionary:
	if f == null:
		return {}
	var slug := OwnStyle.key(f)
	var stand := String(OwnStyle.card(f)["pe"])
	var id := hash([f.face_seed, f.id, slug, stand, roundi(f.natural_kg)])
	_lock.lock()
	var got: Variant = _cards.get(id)
	if got == null:
		if _cards.size() > 3000:
			_cards.clear()
		got = _build(f, slug, stand)
		_cards[id] = got
	_lock.unlock()
	return got


static func _build(f: Fighter, slug: String, stand: String) -> Dictionary:
	var row: Array = (_rows().atletas as Dictionary).get(slug, []) if slug != "" else []
	var out := {}
	var fonte := 0
	if row.is_empty():
		out = (JEITO.get(stand, JEITO.jab_longo) as Dictionary).duplicate()
		out.merge({"lado": 0.0, "rola": 0.0})
		var weight := log(clampf(f.natural_kg, 50.0, 130.0) / 77.0)
		for k: String in PESO:
			out[k] = float(out[k]) + float(PESO[k]) * weight
	else:
		for k: String in _index:
			out[k] = float(row[_index[k]]) * 0.1
		fonte = roundi(float(row[_index["fonte"]]))
	if fonte < 2:
		# O que os números não dizem: cada um foge um pouco da média, sempre para o mesmo lado.
		var seed_v := hash([f.face_seed, f.birth_year, f.birth_month, slug, "movimento"])
		for k: String in PROPRIO:
			out[k] = float(out.get(k, 0.0)) + float(PROPRIO[k]) * (_noise(seed_v, k) + _noise(seed_v, k + " 2") - 1.0) * (1.0 if fonte == 0 else 0.7)
		if f.vida.has("alterna"):
			out["troca"] = maxf(float(out.troca), 0.9)
		elif float(out.troca) < 0.55:
			# Quem quase não troca, não troca: uma base só.
			out["troca"] = 0.0
	for k: String in out:
		var span: Array = FAIXA.get(k, [0.0, 3.0])
		out[k] = clampf(float(out[k]), float(span[0]), float(span[1]))
	out["fintas"] = _weights(out, "f_", FINTAS) if fonte > 0 else {}
	out["entra"] = _weights(out, "e_", ENTRADAS) if fonte > 0 else {}
	out["sai"] = _weights(out, "s_", SAIDAS) if fonte > 0 else {}
	out["mania"] = String((_rows().manias as Dictionary).get(slug, ""))
	out["fonte"] = fonte
	return out


static func _noise(seed_v: int, salt: String) -> float:
	return float(absi(hash([seed_v, salt])) % 10007) / 10006.0


## Junta os pesos de um grupo e tira os campos soltos do perfil.
static func _weights(out: Dictionary, prefix: String, names: Array) -> Dictionary:
	var got := {}
	for k: String in names:
		var w := float(out.get(prefix + k, 0.0))
		out.erase(prefix + k)
		if w >= 0.12:
			got[k] = w
	return got


static func _curve(points: Array, x: float) -> float:
	if x <= float(points[0][0]):
		return float(points[0][1])
	for n in range(1, points.size()):
		if x <= float(points[n][0]):
			return remap(x, float(points[n - 1][0]), float(points[n][0]), float(points[n - 1][1]), float(points[n][1]))
	return float(points[-1][1])


## Quantas vezes por minuto ele troca a perna da frente na luta vista de fora (0 para quem só luta de um lado).
static func trocas_por_minuto(m: Dictionary) -> float:
	return 4.0 * pow(float(m.get("troca", 0.0)) * 0.5, 1.6)


# --- Na luta 3D ----------------------------------------------------------------------------------------------------

## A guarda dele para `Rig2D.capture_style`. `school` é a que a escola e o jeito em pé dão (`OwnStyle`), `tables` as
## constantes de capture_layer.gd e de guard_play.gd. Quem está na tabela fica com a própria; quem só tem números fica no meio
## do caminho; o gerado guarda a da escola e ganha base, quique e fintas.
static func guarda(f: Fighter, family: String, school: Dictionary, tables: Dictionary) -> Dictionary:
	var m := {} if off else de(f)
	if m.is_empty():
		return school
	var k: float = [0.0, 0.5, 1.0][int(m.fonte)]
	var out := school.duplicate()
	out.erase("whole")
	if k > 0.0:
		var low := minf(0.0, _hands(m))
		var lead: Vector3 = school.lead
		var rear: Vector3 = school.rear
		# `manner.hands` também desce a luva no palco; a conta inteira é a da régua.
		lead = lead.lerp(Vector3(_curve(LONGE_F, m.longe_f), _curve(ALTURA_F, m.mao_f) - deg_to_rad(low) * 0.85, lead.z), k)
		rear = rear.lerp(Vector3(_curve(LONGE_T, m.mao_t), _curve(ALTURA_T, m.mao_t) - deg_to_rad(low) * 0.85, rear.z), k)
		out["lead"] = lead
		out["rear"] = rear
		out["lean"] = lerpf(float(school.lean), _curve(TRONCO, m.tronco), k)
		out["speed"] = lerpf(float(school.speed), 0.76 + 0.18 * float(m.cadencia) + 0.10 * float(m.quica), k)
		if k >= 1.0 and not school.has("whole"):
			out["idle"] = _clips(m)
		out["blade"] = lerpf(float(school.blade), clampf(_curve(PERFIL, m.perfil) - giro(out.idle), -24.0, 30.0), k)
	var bases: Dictionary = tables.get("BASES", {})
	var base: Vector4 = bases.get(family, bases.get("mma", Vector4(0.66, 0.33, 0.958, 0.896)))
	# A régua é a mesma para todos; a escola já pôs a parte dela na tabela de bases.
	var full: float = [0.6, 0.7, 1.0][int(m.fonte)]
	var usual := Vector3(base.x, base.y, base.w)
	if int(m.fonte) == 0:
		# No gerado quem manda na base é a escola: dele mesmo é o quanto o peso e o costume o tiram do jeito dele.
		var kin: Dictionary = JEITO.get(String(OwnStyle.card(f)["pe"]), JEITO.jab_longo)
		usual = Vector3(_curve(COMPRIDA, kin.base), _curve(LARGA, kin.perfil), _curve(QUADRIL, kin.altura))
	out["length"] = clampf(lerpf(1.0, _curve(COMPRIDA, m.base) / usual.x, full), 0.80, 1.30)
	out["width"] = clampf(lerpf(1.0, _curve(LARGA, m.perfil) / usual.y, full), 0.80, 1.20)
	# Base comprida pede joelho dobrado: o quadril sobe até onde a perna ainda tem folga para dar o passo.
	var half := Vector2(base.x * float(out.length), base.y * float(out.width)) * 0.5
	var room := sqrt(maxf(0.1, FOLGA * FOLGA - half.length_squared())) / base.w
	out["height"] = clampf(minf(lerpf(1.0, _curve(QUADRIL, m.altura) / usual.z, full), maxf(room, 0.0)), 0.92, 1.06)
	out["own"] = k
	if k > 0.0 and float(m.altura) < 0.9:
		out["low"] = true
	out["bounce"] = clampf(lerpf(1.0, 0.10 + 0.92 * float(m.quica), [0.35, 0.7, 1.0][int(m.fonte)]), 0.20, 1.90)
	# A mão desce longe do outro; a guarda alta quase não solta, e a que já é baixa não tem para onde descer.
	out["loose"] = clampf(1.22 - 0.20 * (float(m.mao_f) + float(m.mao_t) - 2.0), 0.42, 1.05)
	out["side"] = float(m.lado)
	out["switch"] = trocas_por_minuto(m)
	var tastes: Dictionary = tables.get("TASTE", {})
	if not tastes.is_empty():
		out["taste"] = _taste(tastes.get(family, tastes.get("mma")), m)
	return out


## Quanto as gravações desta guarda já viram o ombro, em graus.
static func giro(idle: Array) -> float:
	var sum := 0.0
	for c: String in idle:
		sum += float(GIRO.get(c, 10.0)) / idle.size()
	return sum


## Graus que `manner.hands` tira (mão baixa) ou põe (guarda alta): mão baixa de hábito não volta sozinha para o queixo.
static func _hands(m: Dictionary) -> float:
	return clampf((float(m.mao_f) + float(m.mao_t) - 3.6) * 8.0, -18.0, 5.0)


## As gravações que mais parecem com ele entre as quatro famílias de guarda. Quem luta de lado usa as que já viram o ombro.
static func _clips(m: Dictionary) -> Array:
	var closed := float(m.mao_f) >= 1.8
	var side_on := float(m.perfil) >= 2.2
	if float(m.tronco) >= 2.4:
		return ["boxe_b", "baixo_b"] if closed else ["baixo_b", "solto_b"]
	if float(m.quica) >= 1.4:
		if side_on:
			return ["solto_a", "boxe_c"]
		return ["boxe_c", "solto_b"] if closed else ["solto_a", "solto_b"]
	if side_on:
		return ["firme_b", "boxe_a"] if closed else ["firme_b", "solto_a"]
	if float(m.passada) >= 1.4:
		return ["boxe_c", "solto_a"] if closed else ["solto_a", "boxe_c"]
	if float(m.cadencia) <= 0.7:
		return ["firme_a", "boxe_b"] if closed else ["firme_a", "firme_b"]
	return ["boxe_b", "boxe_a"] if closed else ["solto_b", "firme_b"]


## O gosto dele por cada finta, na ordem de guard_play.gd, e a vontade geral. O chute que não sai (`chu`) fica no perfil.
static func _taste(school: Array, m: Dictionary) -> Array:
	var out := school.duplicate()
	var likes: Dictionary = m.fintas
	var will := clampf(0.26 + 0.22 * float(m.finta), 0.15, 0.93)
	if likes.is_empty():
		out[6] = lerpf(float(out[6]), will, 0.6)
		return out
	var k := 0.85 if int(m.fonte) == 2 else 0.5
	var total := 0.0
	for n in 6:
		total += float(out[n])
	for n in 6:
		out[n] = lerpf(float(out[n]), 0.25 + 3.4 * float(likes.get(FINTAS[n], 0.0)), k)
	# A cabeça que não para também é gesto: quem foge com ela o tempo todo mostra isso entre um golpe e outro.
	out[4] = maxf(float(out[4]), 1.1 * maxf(float(m.linha), maxf(float(m.puxa), float(m.rola))) * k)
	out[6] = lerpf(float(out[6]), will, k)
	return out


## O resto mora no boneco: passo, quique, manias e a distância que ele procura.
static func no_boneco(r: Rig2D, f: Fighter) -> void:
	if off or OwnStyle.off or OwnStyle.no_guard:
		return
	var m := de(f)
	if m.is_empty():
		return
	r.manner["mov"] = m
	var k: float = [0.35, 0.55, 0.85][int(m.fonte)]
	# Cadência, comprimento da passada, altura da sola e quanto anda para o lado (`StyleMotion.GAIT`).
	var gait := Vector4(0.76 + 0.24 * float(m.cadencia), 0.60 + 0.42 * float(m.passada), r.style_motion.gait.z, 0.58 + 0.36 * float(m.gira))
	if int(m.fonte) == 0:
		# Quem é gerado anda no compasso da escola dele. O peso e o jeito mexem no tamanho do passo e em quanto ele roda.
		gait.x = r.style_motion.gait.x
	r.style_motion.gait = r.style_motion.gait.lerp(gait, k)
	r.manner["bounce"] = lerpf(float(r.manner.bounce), 0.45 + 0.62 * float(m.quica), k)
	r.manner["sway"] = lerpf(float(r.manner.sway), 0.55 + 0.42 * maxf(float(m.linha), maxf(float(m.puxa), float(m.rola))), k)
	if int(m.fonte) == 0:
		return
	r.manner["hands"] = lerpf(float(r.manner.hands), _hands(m), k)
	r.manner["range"] = clampf(lerpf(float(r.manner.get("range", 0.0)), float(m.dist), 0.6 * k), -1.0, 1.0)
	if int(m.fonte) == 2:
		# Cacoete sorteado não serve para quem todo mundo conhece: vale o dele, e o que mexe na guarda só se for dele.
		if String(m.mania) != "":
			r.manner["habit"] = m.mania
		elif String(r.manner.habit) in ["mao_baixa", "pendulo", "aponta"]:
			r.manner["habit"] = ""


# --- Entre um golpe e outro, na luta assistida ---------------------------------------------------------------------
# O palco (`FightStage2D`) pergunta aqui quem roda, para que lado, quem entra e sai e quem troca de base. Nada disto
# muda o resultado: o motor já decidiu o que acontece, isto é o caminho entre um lance e o outro.

static func _no(r: Rig2D, field: String, common: float) -> float:
	var m: Dictionary = r.manner.get("mov", {})
	return float(m.get(field, common))


## Chance de ser quem está sob pressão a rodar (72% sem perfil): quem anda mais de lado roda mais.
static func roda(quiet: Rig2D, mover: Rig2D) -> float:
	return clampf(0.72 + 0.15 * (_no(quiet, "gira", 1.0) - _no(mover, "gira", 1.0)), 0.30, 0.94)


## Velocidade da roda. Quem roda sempre para o lado dele não freia nem volta, e com a velocidade de antes os dois pés saíam
## da lona ao mesmo tempo.
static func ritmo_da_roda(r: Rig2D) -> float:
	return 1.0 if (r.manner.get("mov", {}) as Dictionary).is_empty() else clampf(0.85 + 0.05 * (_no(r, "gira", 1.0) - 1.0), 0.80, 0.94)


## Para que lado a dupla gira quando é ele quem anda: 1 é a direita dele, -1 a esquerda. Sem lado conhecido fica `way`.
static func lado(r: Rig2D, way: float, luck: float) -> float:
	var side := _no(r, "lado", 0.0)
	if absf(side) < 0.1:
		return way
	return signf(side) if luck < 0.5 + 0.38 * absf(side) else -signf(side)


## As idas e voltas de um passo só: pausa entre uma e outra, chance de ser do atleta A, chance de ser para fora e chance de
## ser com ameaça de queda. `base` traz os valores sem perfil, na mesma ordem.
static func ida_e_volta(a: Rig2D, b: Rig2D, who: int, base: Vector4) -> Vector4:
	var ma: Dictionary = a.manner.get("mov", {})
	var mb: Dictionary = b.manner.get("mov", {})
	if ma.is_empty() or mb.is_empty():
		return base
	var busy := 0.25 * (float(ma.finta) + float(mb.finta)) * 0.5 + 0.35 * (float(ma.cadencia) + float(mb.cadencia)) * 0.5
	var out := Vector4(base.x * clampf(1.62 - 0.9 * busy, 0.70, 1.30), clampf(base.y + 0.09 * (float(ma.vai) - float(mb.vai)), 0.12, 0.88), base.z, base.w)
	var m := ma if who == 0 else mb
	out.z = clampf(base.z + 0.10 * float(m.dist) - 0.05 * float(m.vai), 0.08, 0.45)
	if int(m.fonte) > 0:
		out.w = clampf(0.05 + 0.55 * float((m.fintas as Dictionary).get("niv", 0.0)) + 0.15 * float((m.entra as Dictionary).get("niv", 0.0)), 0.05, 0.75)
	return out


## Segundos até ele trocar de base. Quem alterna sempre passa quase o mesmo tempo de cada lado; quem troca de vez em quando
## volta logo para a base dele. Quem quase nunca troca não troca.
static func ate_trocar(r: Rig2D, trocado: bool, luck: float) -> float:
	var m: Dictionary = r.manner.get("mov", {})
	var rate := trocas_por_minuto(m)
	if rate < 0.35:
		return INF
	var natural := lerpf(0.88, 0.56, clampf(float(m.troca) * 0.5, 0.0, 1.0))
	return maxf(3.5, 120.0 / rate * (1.0 - natural if trocado else natural) * (0.5 + luck))
