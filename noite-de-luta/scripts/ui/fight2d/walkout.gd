class_name Walkout
extends RefCounted
## A caminhada até o octógono (1.73.0, pedido do dono: "Walkout"). Antes do locutor abrir a noite,
## cada um sai do túnel e atravessa o corredor da arena: o azul primeiro, o vermelho (o favorito,
## o campeão) por último, como na vida real. A câmera anda de lado com ele; atrás, a grade baixa
## com o painel de LED na cor da casa e o nome dele correndo, e a torcida de celular na mão; o
## técnico e um da equipe atrás, o segurança na frente, o facho de luz em cima; na frente da
## câmera passam as cabeças da torcida. No fim aparece a escada do octógono.
##
## Cada um entra do jeito dele (Signature.night): a música (gênero, título e artista inventados),
## a entrada (concentrado, festa, bandeira na mão, capuz, oração...) e a roupa (camiseta ou
## moletom da equipe). As passadas são de verdade: o pé de apoio fica parado no chão enquanto o
## corpo passa por cima dele (nada de pé deslizando).
##
## Só desenho: nada aqui mexe no sorteio da carreira nem no do palco (as sementes vêm do lutador).

## Segundos de cada um no corredor.
const WALK_S := 6.6
const SLOW_AT := 4.85
const STOP_AT := 5.85
const BPM := {"entrada_rock": 136, "entrada_rua": 92, "entrada_latina": 104, "entrada_pista": 128,
	"entrada_cordas": 112, "entrada": 120}
## Onde ele aparece (U do corredor), ainda dentro do túnel, e a boca do túnel.
const X0 := -2.4
const TUNNEL := [-5.2, -0.8]
## Onde a câmera mantém quem anda (fração da largura do quadro).
const SCREEN_X := 0.42
const QUAD_IDX := [0, 1, 2, 0, 2, 3]

## Jeito de andar de cada entrada: passos por segundo, abertura da passada e do braço, cotovelo,
## inclinação do tronco e da cabeça (positivo = olhando para baixo).
const STYLES := {
	"concentrado": {"f": 1.5, "amp": 18.0, "arm": 9.0, "elbow": 26.0, "torso": 8.0, "head": 13.0},
	"intimidador": {"f": 1.36, "amp": 17.0, "arm": 17.0, "elbow": 32.0, "torso": 1.0, "head": -9.0},
	"festa": {"f": 1.78, "amp": 19.0, "arm": 20.0, "elbow": 30.0, "torso": 4.0, "head": -5.0},
	"agitado": {"f": 1.72, "amp": 19.0, "arm": 12.0, "elbow": 62.0, "torso": 8.0, "head": 4.0},
	"oracao": {"f": 1.42, "amp": 16.0, "arm": 0.0, "elbow": 0.0, "torso": 6.0, "head": 15.0},
	"bandeira": {"f": 1.55, "amp": 18.0, "arm": 5.0, "elbow": 0.0, "torso": 4.0, "head": -3.0},
	"capuz": {"f": 1.46, "amp": 17.0, "arm": 8.0, "elbow": 28.0, "torso": 8.0, "head": 9.0},
	"equipe": {"f": 1.6, "amp": 17.0, "arm": 13.0, "elbow": 22.0, "torso": 4.0, "head": -1.0},
}

var st: FightStage2D
## Tempo da caminhada inteira e quem anda em cada trecho (o azul primeiro).
var t := 0.0
var total := WALK_S * 2.0
var order := [1, 0]
## Por canto: o lutador, a noite dele (Signature.night), a roupa, a equipe que anda junto e as
## passadas de cada um.
var cast: Array = [{}, {}]
var _seg := -1
var _said := [false, false]
var _cheer := [false, false]
var _wiped := [false, false]
## Medidas do quadro do corredor (calculadas a cada quadro).
var _w := 0.0
var _h := 0.0
var _Uw := 40.0
var _gy := 100.0
var _cam := 0.0
## Torcida montada uma vez por tamanho de quadro: fileiras atrás da grade e cabeças na frente.
var _bake_key := Vector2.ZERO
var _rows: Array = []
var _front: Array = []
var _phones: Array = []
var _font: Font
var _wipe_keep := ""


func _init(stage: FightStage2D) -> void:
	st = stage
	for i in 2:
		cast[i] = _cast_of(i)
		var c: Dictionary = cast[i]
		var r: Rig2D = st.rigs[i]
		c["keep"] = {"outfit": r.outfit, "walk_top": r.walk_top, "shirt": r.shirt, "trim": r.trim}
		r.outfit = "walk"
		r.walk_top = int(c["top"])
		r.shirt = c["shirt"]
		r.trim = c["trim"]
	_wipe_keep = st.wipe_text
	st.wipe_text = ""


## Devolve a roupa de luta (o fim da caminhada, ou o "Pular").
func finish() -> void:
	for i in 2:
		var r: Rig2D = st.rigs[i]
		var keep: Dictionary = (cast[i] as Dictionary).get("keep", {})
		if keep.is_empty():
			continue
		r.outfit = String(keep["outfit"])
		r.walk_top = int(keep["walk_top"])
		r.shirt = keep["shirt"]
		r.trim = keep["trim"]
	st.wipe_text = _wipe_keep


## Quem está no corredor agora (0 = vermelho, 1 = azul) e há quanto tempo.
func who() -> int:
	return int(order[clampi(int(t / WALK_S), 0, 1)])


func local_t() -> float:
	return t - float(clampi(int(t / WALK_S), 0, 1)) * WALK_S


static func song(genre: String) -> String:
	match genre:
		"rock", "rock latino", "rock russo", "metal", "punk":
			return "entrada_rock"
		"hip-hop", "rap", "rap russo", "rap nacional", "trap", "trap latino", "funk":
			return "entrada_rua"
		"cumbia", "reggaeton", "dancehall", "afrobeat", "samba-rock", "pagode":
			return "entrada_latina"
		"sertanejo", "country", "forró", "corrido":
			return "entrada_cordas"
		"eletrônica":
			return "entrada_pista"
	return "entrada"


## Integral da velocidade. Quadril, pés, câmera e equipe freiam juntos na escada.
static func stride_time(lt: float) -> float:
	var brake := clampf(lt - SLOW_AT, 0.0, STOP_AT - SLOW_AT)
	return minf(lt, SLOW_AT) + brake * (1.0 - 0.5 * brake / (STOP_AT - SLOW_AT))


func _pulse() -> float:
	var c: Dictionary = cast[who()]
	return pow(0.5 + 0.5 * cos(TAU * local_t() * float(BPM[c["track"]]) / 60.0), 4.0)


func tick(dt: float) -> void:
	t += dt
	var seg := clampi(int(t / WALK_S), 0, 1)
	var i := who()
	var c: Dictionary = cast[i]
	var lt := local_t()
	# A entrada usa uma pose própria. Integra o balanço uma vez por passo
	# da simulação, mesmo quando a câmera pinta o corredor várias vezes.
	var g: Dictionary = c["walker"]
	var ph := float(g["ph0"]) + PI * float(g["f"]) * stride_time(lt)
	var drape: Rig2D = c["drape"]
	drape.pose = pose_at(ph, g["sty"], String(c["ent"]), lt)
	drape.secondary(dt)
	if seg != _seg:
		_seg = seg
		if st._audible():
			Sfx.music(String(c["track"]), 0.24, true)
	if not _said[seg] and lt > 0.3:
		_said[seg] = true
		st._say(String(c["line"]), 2.3)
	if not _cheer[seg] and lt > 0.45:
		_cheer[seg] = true
		st._crowd_react(String(c["crowd"]), -5.0 if String(c["crowd"]) != "aplauso" else -7.0)
	# Vinheta da casa cobrindo o corte para o próximo (e para o locutor, no fim).
	if not _wiped[seg] and lt > WALK_S - FightStage2D.WIPE_S * 0.5:
		_wiped[seg] = true
		st._wipe = FightStage2D.WIPE_S


# --- Quem anda e como ------------------------------------------------------------------------

func _cast_of(i: int) -> Dictionary:
	var f: Fighter = st._fgt[i]
	var w := st._wld
	var night := Signature.night(f)
	var r := RandomNumberGenerator.new()
	r.seed = hash([f.id, f.face_seed, "caminhada"])
	var ent := String(night["entrance"])
	var top := 3 if ent == "capuz" else (1 if r.randf() < 0.45 else 2)
	var rig: Rig2D = st.rigs[i]
	var colors := Wardrobe.walk_colors(w, f, rig)
	var shirt := colors[0]
	var trim := colors[1]
	var chosen := clampi(int(f.look.get("sh_walk", 0)), 0, Wardrobe.WALK.size() - 1)
	if chosen > 0:
		top = chosen
	var c := {"f": f, "night": night, "ent": ent, "top": top, "shirt": shirt, "trim": trim}
	c["track"] = song(String(night["genre"]))
	c["line"] = _line(f, night, r)
	c["crowd"] = _crowd_kind(f)
	# Passadas: a dele, a do técnico e a de um da equipe atrás, e a do segurança na frente.
	var sty: Dictionary = STYLES.get(ent, STYLES["equipe"])
	var walker := _gait(rig, sty, float(sty["f"]) * (0.94 + 0.12 * r.randf()), r.randf() * TAU, 1.0, 0.0, 0.0)
	var v := float(walker["v"])
	c["walker"] = walker
	var drape := Rig2D.new()
	drape.kit_cut = rig.kit_cut
	drape.kit_fabric = rig.kit_fabric
	drape.fem = rig.fem
	c["drape"] = drape
	var crew: Array = []
	var coach: Rig2D = st.coaches[i] if i < st.coaches.size() else null
	if coach != null:
		crew.append(_crew(coach, -3.1, 0.92, 0.32, v, r, "equipe"))
	var aide := Rig2D.referee(r)
	aide.outfit = "polo"
	aide.shirt = shirt
	aide.trim = trim
	aide.shorts = Color("#1E2027")
	aide.hand = aide.skin
	crew.append(_crew(aide, -5.7, 0.9, 0.38, v, r, "equipe"))
	var guard := Rig2D.referee(r)
	guard.outfit = "polo"
	guard.shirt = Color("#101114")
	guard.trim = Color("#3A3D44")
	guard.shorts = Color("#15161A")
	guard.hand = guard.skin
	guard.chest_k = 1.12
	guard.arm_k = 1.1
	guard.belly = 0.22
	crew.append(_crew(guard, 3.5, 0.9, 0.36, v, r, "equipe"))
	c["crew"] = crew
	# Com a frequência definitiva da equipe, sincroniza o último apoio.
	for g: Dictionary in crew + [walker]:
		var end_phase := PI * float(g["f"]) * stride_time(WALK_S)
		var support := PI * 0.5 - 0.55
		var steps := roundf((end_phase + float(g["ph0"]) - support) / PI)
		g["ph0"] = PI * steps + support - end_phase
		g["x0"] = _gx(g, float(g["ph0"]))
	# Bandeira: na mão dele (entrada "bandeira") ou num mastro com o da equipe.
	c["pole"] = ent != "bandeira" and r.randf() < 0.55
	c["v"] = v
	c["end"] = X0 + v * stride_time(WALK_S) + 0.85
	return c


## Passada de `rig` no estilo `sty`: `f` passos por segundo, fase inicial, escala e quanto mais
## alto ele pisa (quem vem atrás fica um pouco mais longe da câmera). `S` é o quanto o corpo anda
## a cada passo (do pé que pousa na frente até ele sair atrás), e `v` a velocidade média.
func _gait(rig: Rig2D, sty: Dictionary, f: float, ph0: float, k: float, off: float, lift: float) -> Dictionary:
	var g := {"rig": rig, "sty": sty, "f": f, "ph0": ph0, "k": k, "off": off, "lift": lift}
	var S := _ankle(rig, PI * 0.5, sty, "nl") - _ankle(rig, PI * 1.5, sty, "nl")
	g["S"] = S
	g["v"] = S * f * k
	return g


## Gente da equipe: anda na mesma velocidade de quem entra (com a passada dela).
func _crew(rig: Rig2D, off: float, k: float, lift: float, v: float, r: RandomNumberGenerator, style: String) -> Dictionary:
	var sty: Dictionary = STYLES[style]
	var g := _gait(rig, sty, 1.0, r.randf() * TAU, k, off, lift)
	g["f"] = v / maxf(0.1, float(g["S"]) * k)
	g["v"] = v
	return g


## Pernas da passada na fase `ph` (um passo = meia volta): a perna que vai para a frente dobra o
## joelho logo depois de sair do chão e chega esticada; a de apoio fica quase reta.
static func _legs(ph: float, sty: Dictionary) -> Dictionary:
	var amp := float(sty["amp"])
	var s := sin(ph)
	return {"nl_h": 3.0 + amp * s, "fl_h": 3.0 - amp * s,
		"nl_k": 6.0 + 52.0 * pow(maxf(0.0, cos(ph + 0.55)), 2.0), "fl_k": 6.0 + 52.0 * pow(maxf(0.0, cos(ph + PI + 0.55)), 2.0),
		"crouch": 0.0, "rot": 0.0, "sit": 0.0}


## Tornozelo da perna `leg` em relação ao quadril (U), olhando para a direita.
static func _ankle(rig: Rig2D, ph: float, sty: Dictionary, leg: String) -> float:
	var keep := rig.dir
	rig.dir = 1.0
	var j := rig.joints_for(_legs(ph, sty))
	rig.dir = keep
	return (j[leg + "_an"] as Vector2).x


## Quanto o corpo andou até a fase `ph`: a cada passo o pé que pousou fica parado e o quadril
## passa por cima dele (por isso o corpo anda mais rápido no meio do passo, como de verdade).
func _gx(g: Dictionary, ph: float) -> float:
	var rig: Rig2D = g["rig"]
	var sty: Dictionary = g["sty"]
	var k := floori((ph - PI * 0.5) / PI)
	var ph_k := PI * 0.5 + float(k) * PI
	var leg := "nl" if posmod(k, 2) == 0 else "fl"
	return float(k) * float(g["S"]) + _ankle(rig, ph_k, sty, leg) - _ankle(rig, ph, sty, leg)


## Pose inteira da passada, com o jeito da entrada nos braços e na cabeça.
static func pose_at(ph: float, sty: Dictionary, ent: String, lt: float) -> Dictionary:
	var p := _legs(ph, sty)
	var s := sin(ph)
	var arm := float(sty["arm"])
	var el := float(sty["elbow"])
	# "tw" 32: o tronco de perfil puro (os dois ombros no mesmo lugar, como quem anda).
	p.merge({"x": 0.0, "y": 0.0, "torso": float(sty["torso"]), "head": float(sty["head"]), "tw": 32.0, "spine": 0.0,
		"na_s": 4.0 - arm * s, "fa_s": 4.0 + arm * s, "na_e": el + 10.0 * maxf(0.0, -s), "fa_e": el + 10.0 * maxf(0.0, s)}, true)
	# O corpo sobe e desce um pouco a cada passo (a perna de apoio passa reta embaixo dele).
	p["head"] = float(p["head"]) + 2.0 * sin(ph * 2.0)
	p["tw"] = 32.0 + 6.0 * s
	p["rib"] = sin(3.6 * lt) * 0.62
	match ent:
		"oracao":
			# Mãos juntas na frente do peito.
			p.merge({"na_s": 48.0, "na_e": 112.0, "fa_s": 46.0, "fa_e": 115.0}, true)
		"bandeira":
			# Leva a bandeira do país no mastro, com o braço de cá erguido.
			p.merge({"na_s": 118.0 + 4.0 * s, "na_e": 26.0, "head": -4.0 + 2.0 * sin(ph * 2.0)}, true)
		"agitado":
			# Solta o jab no caminho, de tempos em tempos, e rola os ombros.
			var jt := fmod(lt + 0.4, 1.15)
			var jk := sin(PI * clampf(jt / 0.26, 0.0, 1.0))
			p["na_s"] = lerpf(28.0 - arm * s, 86.0, jk)
			p["na_e"] = lerpf(el, 4.0, jk)
			p["fa_s"] = 26.0 + arm * s
			p["torso"] = float(p["torso"]) + 4.0 * jk
		"festa":
			# Punho para o alto chamando a torcida, e um pulinho no passo.
			var ft := fmod(lt + 0.2, 1.8)
			var fk := smoothstep(0.0, 0.25, ft) * (1.0 - smoothstep(0.85, 1.1, ft))
			p["na_s"] = lerpf(float(p["na_s"]), 158.0, fk)
			p["na_e"] = lerpf(float(p["na_e"]), 24.0, fk)
			p["y"] = 0.12 * absf(sin(ph)) * (1.0 - smoothstep(SLOW_AT, STOP_AT, lt))
			p["head"] = float(p["head"]) - 6.0 * fk
		"intimidador":
			p["spine"] = -6.0
		"capuz":
			p["na_e"] = 34.0 + 8.0 * maxf(0.0, -s)
			p["fa_e"] = 34.0 + 8.0 * maxf(0.0, s)
	if ent == "equipe":
		return p
	# Reconhece a arquibancada, depois firma o olhar na escada e faz o ritual do canto.
	var salute := smoothstep(1.05, 1.62, lt) * (1.0 - smoothstep(2.06, 2.69, lt))
	var ready := smoothstep(SLOW_AT, STOP_AT, lt)
	var nod := sin(PI * smoothstep(STOP_AT - 0.2, WALK_S - 0.12, lt))
	p["tw"] = lerpf(float(p["tw"]), 13.0, salute * 0.72 + ready)
	p["head"] = lerpf(float(p["head"]) - 6.0 * salute, -5.0, ready) + nod * (17.0 if ent == "oracao" else 7.0)
	if ent in ["festa", "bandeira"]:
		p["na_s"] = lerpf(float(p["na_s"]), 145.0, ready)
		p["fa_s"] = lerpf(float(p["fa_s"]), 123.0, salute + ready)
		p["fa_e"] = lerpf(float(p["fa_e"]), 40.0 + nod * 25.0, salute + ready)
	elif ent != "oracao":
		# Toca o peito e sobe a guarda. O segundo braço vem um pouco depois.
		var chest := salute if ent != "agitado" else 0.0
		p["na_s"] = lerpf(float(p["na_s"]), 42.0 + 14.0 * nod, chest + ready)
		p["na_e"] = lerpf(float(p["na_e"]), 117.0, chest + ready)
		p["fa_s"] = lerpf(float(p["fa_s"]), 44.0, ready * ready)
		p["fa_e"] = lerpf(float(p["fa_e"]), 114.0, ready * ready)
		p["torso"] = float(p["torso"]) + 5.0 * nod
	return p


static func _line(f: Fighter, night: Dictionary, r: RandomNumberGenerator) -> String:
	var ele := "ela" if f.is_female() else "ele"
	var w := int(f.record["w"])
	var l := int(f.record["l"])
	var opts: Array = []
	if f.streak >= 3:
		opts.append("“%d vitórias seguidas... %s chega embalad%s!”" % [f.streak, ele, "a" if f.is_female() else "o"])
	if w >= 5 and l == 0:
		opts.append("“Invict%s! %d lutas, %d vitórias!”" % ["a" if f.is_female() else "o", w + int(f.record["d"]), w])
	if f.fights() == 0:
		opts.append("“A estreia como profissional... olha a concentração!”")
	if f.streak <= -2:
		opts.append("“Duas derrotas seguidas: hoje %s precisa da vitória.”" % ele)
	if Persona.has(f, "falastrao") or Persona.has(f, "encrenqueiro"):
		opts.append("“Falou a semana inteira... agora é com %s.”" % ele)
	match String(night["entrance"]):
		"concentrado":
			opts.append("“Concentrad%s, nem olha para a torcida.”" % ("a" if f.is_female() else "o"))
		"festa":
			opts.append("“Olha a festa! %s está curtindo cada segundo!”" % ele.capitalize())
		"capuz":
			opts.append("“De capuz, no mundo d%s.”" % ("ela" if f.is_female() else "ele"))
		"bandeira":
			opts.append("“Com a bandeira na mão: %s carrega o país inteiro!”" % ele)
		"intimidador":
			opts.append("“Olhar fechado: %s veio para brigar.”" % ele)
		"oracao":
			opts.append("“Entra rezando, de mãos juntas.”")
		"agitado":
			opts.append("“Soltando os golpes no caminho... está elétric%s!”" % ("a" if f.is_female() else "o"))
	if opts.is_empty():
		return "“Lá vem %s!”" % f.short_name()
	# O que mais importa vem primeiro (sequência, invicto, estreia); a entrada fica de reserva.
	return String(opts[0]) if opts.size() == 1 or r.randf() < 0.6 else String(opts[r.randi() % opts.size()])


func _crowd_kind(f: Fighter) -> String:
	var ev: FightEvent = st._ev
	if ev != null and ev.nation != "" and ev.nation == f.nation:
		return "explode"
	if Persona.has(f, "falastrao") or Persona.has(f, "encrenqueiro"):
		return "vaia"
	return "grito" if f.streak >= 3 else "aplauso"


# --- Quadro ----------------------------------------------------------------------------------

func _frame(w: float, h: float) -> void:
	_w = w
	_h = h
	_Uw = minf(h / 12.4, w / 12.6)
	_gy = h * 0.92
	var c: Dictionary = cast[who()]
	_cam = X0 + float(c["v"]) * stride_time(local_t())
	_cam += 0.72 * (1.0 - smoothstep(0.0, 1.5, local_t())) + 0.95 * smoothstep(SLOW_AT, WALK_S, local_t())


func _sx(x: float, par: float = 1.0) -> float:
	return _w * SCREEN_X + (x - _cam) * _Uw * par


func _quad(ci: CanvasItem, pts: PackedVector2Array, cols: PackedColorArray) -> void:
	RenderingServer.canvas_item_add_triangle_array(ci.get_canvas_item(), PackedInt32Array(QUAD_IDX), pts, cols)


func _vgrad(ci: CanvasItem, y0: float, y1: float, c0: Color, c1: Color, x0: float = 0.0, x1: float = -1.0) -> void:
	if x1 < 0.0:
		x1 = _w
	_quad(ci, PackedVector2Array([Vector2(x0, y0), Vector2(x1, y0), Vector2(x1, y1), Vector2(x0, y1)]), PackedColorArray([c0, c0, c1, c1]))


## Fundo: a arena escura com as luzes dos celulares lá em cima, a torcida de pé atrás da grade,
## os fachos de luz varrendo, a grade com o painel de LED e o chão do corredor.
func paint_back(ci: CanvasItem) -> void:
	var w := st.size.x
	var h := st.size.y
	_frame(w, h)
	_bake(w, h)
	var i := who()
	var rid := ci.get_canvas_item()
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var bar_top := _gy - _Uw * 4.7
	var bar_base := _gy - _Uw * 0.55
	_vgrad(ci, 0.0, bar_top, Color("#04050A"), Color("#0E1019"))
	_vgrad(ci, bar_top, h, Color("#0E1019"), Color("#090A0F"))
	# Arquibancada lá em cima: pontinhos dos celulares (piscam devagar).
	var period := w + _Uw * 6.0
	for ph: Array in _phones:
		var px := fposmod(float(ph[0]) - _cam * _Uw * 0.25, period) - _Uw * 3.0
		var a := 0.35 + 0.35 * sin(st._rt * float(ph[3]) + float(ph[2]) * 9.0)
		ci.draw_circle(Vector2(px, float(ph[1])), maxf(1.0, _Uw * 0.05), Color(0.85, 0.9, 1.0, a))
	# Fachos de luz varrendo a arena (devagar, em sentidos contrários).
	for b in 3:
		var bx := w * (0.2 + 0.3 * float(b)) + sin(st._rt * (0.35 + 0.12 * float(b)) + float(b) * 2.0) * w * 0.25
		var tx := bx + sin(st._rt * 0.5 + float(b)) * w * 0.35
		var bw := _Uw * (0.3 + 0.1 * float(b))
		var spread := _Uw * 2.6
		var bc := st._org.lightened(0.35) if b == 1 else Color(0.85, 0.9, 1.0)
		_quad(ci, PackedVector2Array([Vector2(bx - bw, -2.0), Vector2(bx + bw, -2.0), Vector2(tx + spread, bar_top), Vector2(tx - spread, bar_top)]),
			PackedColorArray([Color(bc, 0.1), Color(bc, 0.1), Color(bc, 0.0), Color(bc, 0.0)]))
	# Torcida de pé atrás da grade, em três fileiras (as de trás menores, mais apagadas e mais lentas).
	for row: Array in _rows:
		var par := float(row[3])
		var off := fposmod(-_cam * _Uw * par, period)
		var bob := -absf(sin(st._rt * (3.4 + par) + par * 5.0)) * _Uw * 0.06
		for k in 2:
			ci.draw_set_transform(Vector2(off - period * float(k), bob), 0.0, Vector2.ONE)
			RenderingServer.canvas_item_add_triangle_array(rid, row[2], row[0], row[1])
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# Flashes de celular na torcida.
	for ph: Array in _phones:
		if fmod(float(ph[2]) * 53.0 + st._rt * 1.3, 7.0) < 0.05:
			var fx := fposmod(float(ph[0]) * 1.7 - _cam * _Uw * 0.6, period) - _Uw * 3.0
			var fy := bar_top - _Uw * (0.6 + float(ph[2]) * 2.2)
			ci.draw_circle(Vector2(fx, fy), _Uw * 0.25, Color(1, 1, 1, 0.22))
			ci.draw_circle(Vector2(fx, fy), _Uw * 0.09, Color(1, 1, 1, 0.95))
	_barricade(ci, i, bar_top, bar_base)
	# Chão do corredor: escuro, com o reflexo da luz do painel perto da grade.
	_vgrad(ci, bar_base, h, Color("#17181F"), Color("#0B0C10"))
	_vgrad(ci, bar_base, bar_base + _Uw * 0.9, Color(st._org, 0.16), Color(st._org, 0.0))
	if st._lay_dof != null:
		var m := st._lay_dof.material as ShaderMaterial
		m.set_shader_parameter("y_feet", (_gy - _Uw * 0.2) / h)
		m.set_shader_parameter("y_base", bar_base / h)
		m.set_shader_parameter("y_top", bar_top / h)


## Grade baixa do corredor com o painel de LED: o sobrenome dele correndo na cor da casa, com
## os riscos das linhas de LED, o corrimão de metal e as colunas.
func _barricade(ci: CanvasItem, i: int, top: float, base: float) -> void:
	var w := _w
	var par := 0.9
	var led0 := top + _Uw * 0.55
	var led1 := base - _Uw * 0.45
	ci.draw_rect(Rect2(0, top + _Uw * 0.35, w, base - top - _Uw * 0.35), Color("#07080B"))
	_vgrad(ci, led0, led1, st._org.darkened(0.55), st._org.darkened(0.78))
	var f: Fighter = st._fgt[i]
	var name := (f.last if f.last != "" else f.short_name()).to_upper()
	if _font == null:
		_font = OrgLook.title_font(st._look) if not st._look.is_empty() else BrandLogo.font(760.0, 88.0)
	var fs := int((led1 - led0) * 0.6)
	var txt := name
	var tw := maxf(_Uw, _font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x * 1.12 + _Uw * 2.2)
	var scroll := fposmod(-_cam * _Uw * par - st._rt * _Uw * 1.2, tw)
	var x := scroll - tw
	var ty := (led0 + led1) * 0.5 + fs * 0.36
	var lit := st._org.lightened(0.45)
	while x < w:
		ci.draw_string(_font, Vector2(x, ty), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(lit, 0.8))
		x += tw
	# Linhas do painel de LED e o brilho de cima.
	var n := int((led1 - led0) / maxf(2.0, _Uw * 0.11))
	for k in n:
		var ly := led0 + float(k) * (led1 - led0) / float(maxi(1, n))
		ci.draw_line(Vector2(0, ly), Vector2(w, ly), Color(0, 0, 0, 0.28), maxf(1.0, _Uw * 0.03))
	_vgrad(ci, led0, led0 + _Uw * 0.4, Color(1, 1, 1, 0.1), Color(1, 1, 1, 0.0))
	# Corrimão e colunas (andam junto com o painel).
	ci.draw_rect(Rect2(0, top + _Uw * 0.2, w, _Uw * 0.18), Color("#5C616B"))
	ci.draw_line(Vector2(0, top + _Uw * 0.22), Vector2(w, top + _Uw * 0.22), Color(1, 1, 1, 0.35), maxf(1.0, _Uw * 0.04))
	var gap := _Uw * 4.2
	var px := fposmod(-_cam * _Uw * par, gap) - gap
	while px < w + gap:
		ci.draw_rect(Rect2(px, top + _Uw * 0.2, _Uw * 0.16, base - top - _Uw * 0.2), Color("#2A2D33"))
		px += gap


## Na camada da frente (nítida): o túnel e a escada do octógono, a luz em cima de quem anda, a
## equipe, ele e as cabeças da torcida na frente da câmera.
func paint_actors(ci: CanvasItem) -> void:
	var w := st.size.x
	var h := st.size.y
	_frame(w, h)
	var i := who()
	var c: Dictionary = cast[i]
	var lt := local_t()
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	_tunnel(ci)
	_cage_end(ci, float(c["end"]))
	# Facho de luz em cima dele e a poça de luz no chão.
	var walker: Dictionary = c["walker"]
	var wx := _place(walker, lt)
	var pulse := _pulse()
	var lc := Color(1.0, 0.95, 0.84).lerp(st._org, 0.17 * pulse)
	# Segundo refletor do lado da escada, alinhado ao compasso da entrada.
	var top := Vector2(w * 0.9, 0.0)
	var foot := Vector2(wx + _Uw * sin(lt * 1.9), _gy)
	var width := Vector2.RIGHT * _Uw
	var edge := Color(st._org.lightened(0.35), 0.08 + 0.06 * pulse)
	_quad(ci, PackedVector2Array([top - width * 0.2, top + width * 0.2, foot + width * 2.4, foot - width * 2.4]),
		PackedColorArray([edge, edge, Color(edge, 0.0), Color(edge, 0.0)]))
	_quad(ci, PackedVector2Array([Vector2(wx - _Uw * 0.5, -2.0), Vector2(wx + _Uw * 0.5, -2.0), Vector2(wx + _Uw * 2.8, _gy), Vector2(wx - _Uw * 2.8, _gy)]),
		PackedColorArray([Color(lc, 0.12), Color(lc, 0.12), Color(lc, 0.02), Color(lc, 0.02)]))
	for k in 3:
		var rk := 1.0 - 0.28 * float(k)
		ci.draw_colored_polygon(Rig2D._oval(Vector2(wx, _gy + _Uw * 0.05), Vector2(_Uw * 2.9 * rk, 0), Vector2(0, _Uw * 0.42 * rk), 20), Color(lc, 0.05))
	# Equipe atrás e o segurança na frente (um pouco mais longe da câmera: menores e mais altos).
	var crew: Array = c["crew"]
	for g: Dictionary in crew:
		_draw_rig(ci, g, lt, "equipe", i)
	_draw_rig(ci, walker, lt, String(c["ent"]), i, true)
	# Cabeças da torcida na frente da câmera, fora de foco.
	var period := w + _Uw * 6.0
	var off := fposmod(-_cam * _Uw * 1.35, period)
	var rid := ci.get_canvas_item()
	for k in 2:
		ci.draw_set_transform(Vector2(off - period * float(k), 0.0), 0.0, Vector2.ONE)
		for layer: Array in _front:
			RenderingServer.canvas_item_add_triangle_array(rid, layer[2], layer[0], layer[1])
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Onde (x na tela) fica quem anda, agora.
func _place(g: Dictionary, lt: float) -> float:
	var ph := float(g["ph0"]) + PI * float(g["f"]) * stride_time(lt)
	var x := X0 + float(g["off"]) + float(g["k"]) * (_gx(g, ph) - float(g["x0"]))
	return _sx(x)


## Desenha `g` (quem anda) na passada de agora. Troca por um instante a pose, o lugar e a luz do
## boneco e devolve tudo depois (o palco continua animando a pose de verdade embaixo).
func _draw_rig(ci: CanvasItem, g: Dictionary, lt: float, ent: String, i: int, main: bool = false) -> Dictionary:
	var rig: Rig2D = g["rig"]
	var ph := float(g["ph0"]) + PI * float(g["f"]) * stride_time(lt)
	var sx := _place(g, lt)
	if sx < -_Uw * 4.0 or sx > _w + _Uw * 4.0:
		return {}
	var keep := [rig.pose, rig.px, rig.dir, rig.plant, rig.view, rig.rim_light, rig.belt]
	rig.pose = pose_at(ph, g["sty"], ent, lt)
	if main:
		var drape: Rig2D = cast[i]["drape"]
		for key in Rig2D.SOFT:
			rig.pose[key] = drape.pose.get(key, 0.0)
	rig.px = 0.0
	rig.dir = 1.0
	rig.plant = false
	rig.view = Transform2D.IDENTITY
	rig.rim_light = Color(1.0, 0.94, 0.82, 0.48 + 0.22 * _pulse() if main else 0.25)
	rig.belt = 0.0
	var u := _Uw * float(g["k"])
	var gy := _gy - _Uw * float(g["lift"])
	var j := rig.joints(sx, gy, u)
	var cd: Dictionary = cast[i]
	rig.draw(ci, sx, gy, u)
	if (main and ent == "bandeira") or (not main and g == (cd["crew"] as Array)[1] and bool(cd["pole"])):
		_pole_flag(ci, j, u, cd, main)
	rig.pose = keep[0]
	rig.px = keep[1]
	rig.dir = keep[2]
	rig.plant = keep[3]
	rig.view = keep[4]
	rig.rim_light = keep[5]
	rig.belt = keep[6]
	return j


## Bandeira no mastro (o pano voa para trás e ondula): levada pelo da equipe ou, na entrada
## "bandeira", por ele mesmo, com o braço erguido (o mastro curto, a bandeira em cima da cabeça).
func _pole_flag(ci: CanvasItem, j: Dictionary, u: float, c: Dictionary, own: bool = false) -> void:
	var f: Fighter = c["f"]
	if st._flagp == null or f.nation == "":
		return
	var hand: Vector2 = j["na_wr"]
	var top := hand + (Vector2(u * 0.2, -u * 2.6) if own else Vector2(u * 0.35, -u * 4.6))
	var bot := hand + (Vector2(-u * 0.05, u * 0.6) if own else Vector2(-u * 0.1, u * 1.3))
	ci.draw_line(bot, top, Color("#B9BCC3"), maxf(1.5, u * 0.09))
	ci.draw_circle(top, u * 0.12, Color("#D7B24A"))
	var wave := sin(st._rt * 4.2) * 0.1
	var fw := u * 3.3
	var fh := fw / 1.5
	var xa := Vector2(-1.0, 0.08 + wave * 0.5).normalized()
	var ya := Vector2(0.12 * sin(st._rt * 3.1), 1.0).normalized()
	ci.draw_set_transform_matrix(Transform2D(xa, ya, top + Vector2(0, u * 0.12)))
	st._flagp.paint_on(ci, f.nation, Rect2(0, 0, fw, fh))
	# Dobras do pano: faixas de sombra que andam com o vento.
	for k in 3:
		var fx := fmod(float(k) / 3.0 + st._rt * 0.45, 1.0) * fw
		ci.draw_rect(Rect2(fx, 0, fw * 0.12, fh), Color(0, 0, 0, 0.16))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Boca do túnel de onde eles saem: o arco de LED na cor da casa com a marca em cima.
func _tunnel(ci: CanvasItem) -> void:
	var x0 := _sx(float(TUNNEL[0]))
	var x1 := _sx(float(TUNNEL[1]))
	if x1 < -_Uw or x0 > _w + _Uw:
		return
	var top := _gy - _Uw * 8.6
	ci.draw_rect(Rect2(x0, top, x1 - x0, _gy - top), Color("#020203"))
	_vgrad(ci, top, _gy, Color(0, 0, 0, 0.0), Color(st._org, 0.12), x0, x1)
	var pw := _Uw * 0.45
	for x: float in [x0 - pw, x1]:
		ci.draw_rect(Rect2(x, top - pw, pw, _gy - top + pw), Color("#111217"))
		ci.draw_rect(Rect2(x + pw * 0.3, top - pw * 0.6, pw * 0.4, _gy - top + pw * 0.6), Color(st._org.lightened(0.2), 0.9))
	ci.draw_rect(Rect2(x0 - pw, top - pw * 1.6, x1 - x0 + pw * 2.0, pw * 1.6), Color("#111217"))
	ci.draw_rect(Rect2(x0 - pw * 0.7, top - pw * 1.0, x1 - x0 + pw * 1.4, pw * 0.4), Color(st._org.lightened(0.2), 0.9))
	var mark := st._tv_mark()
	if mark != null:
		var mh := _Uw * 0.8
		var mw := minf(mh * OrgMarks.aspect(mark), (x1 - x0) * 0.9)
		mh = mw / OrgMarks.aspect(mark)
		ci.draw_texture_rect(mark, Rect2(Vector2((x0 + x1) * 0.5 - mw * 0.5, top - pw * 2.4 - mh), Vector2(mw, mh)), false)
	# Fumaça saindo do túnel.
	for k in 4:
		var sp := Vector2(x1 + _Uw * (0.4 + 0.9 * float(k)) + sin(st._rt * 0.7 + float(k)) * _Uw * 0.4, _gy - _Uw * (0.6 + 0.5 * float(k % 2)))
		ci.draw_circle(sp, _Uw * (1.3 + 0.3 * float(k)), Color(0.75, 0.78, 0.85, 0.045))


## Chegada: a escada e a borda do octógono (lona preta com a faixa da casa, grade e o poste).
func _cage_end(ci: CanvasItem, x_end: float) -> void:
	var x0 := _sx(x_end)
	if x0 > _w + _Uw:
		return
	var deck := _gy - _Uw * 1.5
	# Plataforma (saia preta com a faixa de LED) e a escada de três degraus.
	ci.draw_rect(Rect2(x0 + _Uw * 1.4, deck, _w, _gy - deck), Color("#0A0A0D"))
	ci.draw_rect(Rect2(x0 + _Uw * 1.4, deck + _Uw * 0.35, _w, _Uw * 0.5), st._org.darkened(0.3))
	for s in 3:
		var sy := _gy - _Uw * 0.5 * float(s + 1)
		ci.draw_rect(Rect2(x0 + _Uw * 0.45 * float(s), sy, _Uw * 1.4, _Uw * 0.5), Color("#1A1B21"))
		ci.draw_line(Vector2(x0 + _Uw * 0.45 * float(s), sy), Vector2(x0 + _Uw * 0.45 * float(s) + _Uw * 1.4, sy), Color(1, 1, 1, 0.25), maxf(1.0, _Uw * 0.04))
	# Grade: o poste acolchoado da porta e a tela de losangos.
	var gx := x0 + _Uw * 1.6
	var gtop := deck - _Uw * 6.6
	ci.draw_rect(Rect2(gx, gtop, _Uw * 0.55, deck - gtop), Color("#101114"))
	ci.draw_rect(Rect2(gx + _Uw * 0.08, gtop, _Uw * 0.1, deck - gtop), Color(1, 1, 1, 0.12))
	var mesh := Color(0.55, 0.58, 0.64, 0.25)
	var step := _Uw * 0.55
	var mx := gx + _Uw * 0.55
	var span := _w - mx
	if span > 0.0:
		var k := 0.0
		while k < span + (deck - gtop):
			ci.draw_line(Vector2(mx + k, gtop), Vector2(mx + k - (deck - gtop), deck), mesh, 1.0)
			ci.draw_line(Vector2(mx + k - (deck - gtop), gtop), Vector2(mx + k, deck), mesh, 1.0)
			k += step
		ci.draw_rect(Rect2(mx, gtop - _Uw * 0.15, span, _Uw * 0.25), Color("#16171C"))


## Lower third: a entrada dele com a música.
func draw_plates(w: float, h: float) -> void:
	var i := who()
	var c: Dictionary = cast[i]
	var lt := local_t()
	var k := smoothstep(0.5, 0.85, lt) * (1.0 - smoothstep(WALK_S - 0.95, WALK_S - 0.65, lt))
	if k <= 0.0:
		return
	var night: Dictionary = c["night"]
	var info: Dictionary = st._info[i]
	var song := "Música: “%s”, de %s" % [String(night["song"]), String(night["artist"])]
	var corner := "CANTO VERMELHO" if i == 0 else "CANTO AZUL"
	if st._ufc():
		var tag := "%s  ·  %s" % [I18n.t("ENTRADA"), I18n.t(corner)]
		UfcTv.name_super(st._ci, w, h, st._U, k, st._mark_w, {"tag": tag, "name": String(info["name"]), "line": song, "nat": st._nat(i),
			"rank": st._rank_tag(i), "side": i}, st._flagp)
		return
	st._plate(w, h, i, k, "ENTRADA  ·  " + corner, String(info["name"]), song)


# --- Torcida ---------------------------------------------------------------------------------

func _bake(w: float, h: float) -> void:
	if _bake_key == Vector2(w, h) and not _rows.is_empty():
		return
	_bake_key = Vector2(w, h)
	var r := RandomNumberGenerator.new()
	r.seed = hash([(st._fgt[0] as Fighter).id, (st._fgt[1] as Fighter).id, "corredor"])
	var period := w + _Uw * 6.0
	var bar_top := _gy - _Uw * 4.7
	_rows = []
	# Três fileiras atrás da grade: a de trás menor, mais alta e mais escura.
	for row in 3:
		var depth := float(row) / 2.0
		var par := lerpf(0.55, 0.8, depth)
		var rad := _Uw * lerpf(0.36, 0.5, depth)
		var y := bar_top - _Uw * lerpf(2.2, 0.55, depth)
		var lum := lerpf(0.28, 0.5, depth)
		var pts := PackedVector2Array()
		var cols := PackedColorArray()
		var idx := PackedInt32Array()
		var x := -_Uw * 2.0 + r.randf() * rad
		while x < period:
			_person(pts, cols, idx, Vector2(x, y + r.randf_range(-0.3, 0.3) * rad), rad, lum, r)
			x += rad * r.randf_range(1.9, 2.6)
		_rows.append([pts, cols, idx, par])
	# Cabeças e ombros na frente da câmera (bem escuros, grandes e com a borda macia).
	_front = []
	var fp := PackedVector2Array()
	var fc := PackedColorArray()
	var fi := PackedInt32Array()
	var x2 := 0.0
	while x2 < period:
		var rad2 := _Uw * r.randf_range(0.95, 1.25)
		var c := Vector2(x2, h + rad2 * r.randf_range(0.15, 0.55))
		var col := Color(0.02, 0.02, 0.03, 0.97)
		_blob(fp, fc, fi, c, rad2 * 1.12, Color(col, 0.35))
		_blob(fp, fc, fi, c, rad2, col)
		_blob(fp, fc, fi, c + Vector2(0, rad2 * 1.7), rad2 * 1.9, col)
		x2 += rad2 * r.randf_range(2.2, 3.4)
	_front.append([fp, fc, fi])
	# Celulares lá em cima, na arquibancada escura.
	_phones = []
	for k in 70:
		_phones.append([r.randf() * period, r.randf_range(h * 0.04, bar_top - _Uw * 2.4), r.randf(), r.randf_range(0.6, 2.2)])


## Uma pessoa da torcida: tronco, cabeça, às vezes o braço para o alto com o celular; a luz do
## corredor pega por baixo e por trás (o recorte claro no alto da cabeça e dos ombros).
func _person(pts: PackedVector2Array, cols: PackedColorArray, idx: PackedInt32Array, at: Vector2, rad: float, lum: float, r: RandomNumberGenerator) -> void:
	var shirts := [Color("#3A3F4C"), Color("#2B2E38"), Color("#5A2A30"), Color("#27384F"), Color("#6B6E78"), Color("#3E4A3A"), Color("#8A8780"), Color("#4A3A52")]
	var skins := [Color("#C99E7C"), Color("#8E6243"), Color("#E0B896"), Color("#5E3D28"), Color("#B5825C")]
	var fog := Color(0.06, 0.07, 0.1)
	var sh: Color = shirts[r.randi() % shirts.size()]
	sh = Color(sh.r * lum, sh.g * lum, sh.b * lum * 1.1).lerp(fog, 0.3)
	var sk: Color = skins[r.randi() % skins.size()]
	sk = Color(sk.r * lum * 0.7, sk.g * lum * 0.66, sk.b * lum * 0.7).lerp(fog, 0.25)
	var rim := Color(1.0, 0.92, 0.8).lerp(sh, 0.55)
	var b0 := pts.size()
	for q: Vector2 in [Vector2(-0.8, 0.85), Vector2(0.8, 0.85), Vector2(1.4, 1.6), Vector2(1.4, 4.0), Vector2(-1.4, 4.0), Vector2(-1.4, 1.6)]:
		pts.append(at + q * rad + Vector2(0, -rad * 0.08))
		cols.append(rim)
	for t in 4:
		idx.append_array([b0, b0 + t + 1, b0 + t + 2])
	b0 = pts.size()
	for q: Vector2 in [Vector2(-0.8, 0.85), Vector2(0.8, 0.85), Vector2(1.4, 1.6), Vector2(1.4, 4.0), Vector2(-1.4, 4.0), Vector2(-1.4, 1.6)]:
		pts.append(at + q * rad)
		cols.append(sh)
	for t in 4:
		idx.append_array([b0, b0 + t + 1, b0 + t + 2])
	var up := r.randf()
	if up < 0.32:
		var side := 1.0 if r.randf() < 0.5 else -1.0
		var hand := at + Vector2(side * rad * 1.5, -rad * (2.2 + r.randf()))
		b0 = pts.size()
		for q: Vector2 in [at + Vector2(side * rad * 0.9, rad * 1.3), at + Vector2(side * rad * 1.35, rad * 1.3), hand + Vector2(side * rad * 0.2, 0), hand - Vector2(side * rad * 0.2, 0)]:
			pts.append(q)
			cols.append(sk)
		idx.append_array([b0, b0 + 1, b0 + 2, b0, b0 + 2, b0 + 3])
		if up < 0.16:
			var pr := Rect2(hand + Vector2(-rad * 0.25, -rad * 0.55), Vector2(rad * 0.5, rad * 0.7))
			b0 = pts.size()
			for q: Vector2 in [pr.position, pr.position + Vector2(pr.size.x, 0), pr.end, pr.position + Vector2(0, pr.size.y)]:
				pts.append(q)
				cols.append(Color(0.82, 0.88, 1.0))
			idx.append_array([b0, b0 + 1, b0 + 2, b0, b0 + 2, b0 + 3])
	for part in 3:
		var hc := at + (Vector2(0, -rad * 0.1) if part == 0 else (Vector2.ZERO if part == 1 else Vector2(0, -rad * 0.3)))
		var hr := rad * (0.86 if part != 1 else 1.0)
		var col := rim if part == 0 else (sk if part == 1 else sk.darkened(0.5))
		_blob(pts, cols, idx, hc, hr, col)


func _blob(pts: PackedVector2Array, cols: PackedColorArray, idx: PackedInt32Array, c: Vector2, rad: float, col: Color) -> void:
	var b0 := pts.size()
	pts.append(c)
	cols.append(col)
	for k in 10:
		pts.append(c + Vector2.RIGHT.rotated(TAU * float(k) / 10.0) * rad)
		cols.append(col)
	for k in 10:
		idx.append_array([b0, b0 + 1 + k, b0 + 1 + (k + 1) % 10])
