class_name Walkout
extends RefCounted
## A caminhada até o octógono (1.73.0, pedido do dono: "Walkout"). Antes do locutor abrir a noite,
## cada um sai do túnel e atravessa o corredor da arena: o azul primeiro, o vermelho (o favorito,
## o campeão) por último, como na vida real. A câmera anda de lado com ele; atrás, a grade baixa
## com o painel de LED na cor da casa e o nome dele correndo, e a torcida de celular na mão; o
## técnico e um da equipe atrás, o segurança na frente, o facho de luz em cima; na frente da
## câmera passam as cabeças da torcida. No fim aparece a escada do octógono.
##
## Cada um entra do jeito dele (Signature.night): a música de verdade (EntranceMusic),
## a entrada (concentrado, festa, bandeira na mão, capuz, oração...) e a roupa (camiseta ou
## moletom da equipe). As passadas são de verdade: o pé de apoio fica parado no chão enquanto o
## corpo passa por cima dele (nada de pé deslizando).
##
## Só desenho: nada aqui mexe no sorteio da carreira nem no do palco (as sementes vêm do lutador).

## Segundos de cada um no corredor.
const TeeArt := preload("res://scripts/ui/fight2d/tee_art.gd")
const Tape := preload("res://scripts/ui/fight2d/tv_tape.gd")
const WALK_S := 10.4
const SLOW_AT := 8.55
const STOP_AT := 9.6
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
const Run := preload("res://scripts/ui/fight2d/run_cycle.gd")
const STYLES := {
	"escuta": {"f": 1.58, "amp": 18.0, "arm": 14.0, "elbow": 34.0, "torso": 2.0, "head": -5.0},
	"saudacao": {"f": 1.53, "amp": 17.0, "arm": 11.0, "elbow": 28.0, "torso": 5.0, "head": 0.0},
	"ombros": {"f": 1.66, "amp": 17.0, "arm": 10.0, "elbow": 21.0, "torso": 6.0, "head": 4.0},
	"esquiva": {"f": 1.8, "amp": 16.0, "arm": 6.0, "elbow": 77.0, "torso": 10.0, "head": 1.0},
	"respira": {"f": 1.39, "amp": 17.5, "arm": 8.0, "elbow": 22.0, "torso": 3.0, "head": 8.0},
	"punhos": {"f": 1.67, "amp": 18.0, "arm": 12.0, "elbow": 44.0, "torso": 5.0, "head": 3.0},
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
## Tempo de cada atleta: o corredor e, na vista 3D, a chegada ao ringue (`RingEntry`).
var seg_s := WALK_S
var arrive_s := 0.0
var order := [1, 0]
## Antes do primeiro atleta a TV mostra a casa por cima, com o título da luta: quanto já passou e quanto dura. O relógio da
## caminhada (`t`) só começa depois.
const HOUSE_S := 3.6
const HOUSE_BRIEF := 2.4
var house := 0.0
var house_s := 0.0
## Por canto: o lutador, a noite dele (Signature.night), a roupa, a equipe que anda junto e as
## passadas de cada um.
var cast: Array = [{}, {}]
var _seg := -1
var _playing := false
var _said := [false, false]
var _cheer := [false, false]
var _wiped := [false, false]
## Medidas do quadro do corredor (calculadas a cada quadro).
var _w := 0.0
var _h := 0.0
var _Uw := 40.0
var _gy := 100.0
var _cam := 0.0
var _scale := 1.0
var _close := 0.0
var _base_unit := 40.0
var _lamp := Color.WHITE
## Torcida montada uma vez por tamanho de quadro: fileiras atrás da grade e cabeças na frente.
var _bake_key := Vector2.ZERO
const Stands := preload("res://scripts/ui/fight2d/stands.gd")
var _rows: Array[Stands] = []
var _front: Array = []
var _phones: Array = []
var _font: Font
var _wipe_keep := ""


func _init(stage: FightStage2D) -> void:
	st = stage
	if stage.spatial_view and not AppSettings.reduce_motion:
		arrive_s = RingEntry.total(stage.ring)
		seg_s = WALK_S + arrive_s
		if on_tv():
			house_s = HOUSE_S if stage.marquee() else HOUSE_BRIEF
		total = house_s + seg_s * 2.0
	if stage.spatial_view:
		# As duas estampas saem juntas, fora do quadro.
		for i in 2:
			TeeArt.order.callv(st._tee_words(i))
	for i in 2:
		cast[i] = _cast_of(i)
		var c: Dictionary = cast[i]
		var r: Rig2D = st.rigs[i]
		c["keep"] = {"outfit": r.outfit, "walk_top": r.walk_top, "shirt": r.shirt, "trim": r.trim}
		r.outfit = "walk"
		r.walk_name = KitLabel.text_of(c["f"])
		if stage.spatial_view:
			r.tee_print = TeeArt.texture.callv(st._tee_words(i))
			# A equipe entra com a mesma camiseta do atleta, estampa inclusive.
			for g: Dictionary in c["crew"]:
				if (g.rig as Rig2D).duty in ["tecnico", "auxiliar"]:
					g.rig.tee_print = r.tee_print
		r.headwear = String(RealStyle.of(c["f"]).get("chapeu", ""))
		r.tee_cap = (c["shirt"] as Color).darkened(0.15)
		r.tee_cap_brim = c["trim"]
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
		_undress(i)
	st.wipe_text = _wipe_keep


## Tira a roupa de entrada de um canto e devolve a de luta.
func _undress(i: int) -> void:
	var r: Rig2D = st.rigs[i]
	var keep: Dictionary = (cast[i] as Dictionary).get("keep", {})
	if keep.is_empty() or r.outfit != "walk":
		return
	r.outfit = String(keep["outfit"])
	r.walk_top = int(keep["walk_top"])
	r.shirt = keep["shirt"]
	r.trim = keep["trim"]
	r.headwear = ""


## Quem está no corredor agora (0 = vermelho, 1 = azul) e há quanto tempo.
func who() -> int:
	return int(order[clampi(int(t / seg_s), 0, 1)])


## Entrada com cortes de TV (`tv_walk_3d.gd`): abre nos bastidores e só depois ele aparece na boca do túnel. O nome, o grito
## da casa e o fogo esperam por isso.
func on_tv() -> bool:
	return arrive_s > 0.0 and st.tv_cuts() and Tape.ready()


## Ainda na casa vista de cima, sem ninguém entrando.
func opening() -> bool:
	return house < house_s and t <= 0.0


const REVEAL := 3.8
## No MMA a camisa sai depois do abraço no técnico, no corte para o cutman.
const STRIP_AT := 13.0


func reveal_at() -> float:
	return REVEAL if on_tv() else 0.0


## Quando o nome de quem entra vai ao ar (a tela limpa mostra por poucos segundos).
func name_at() -> float:
	return 0.9 + reveal_at()


func local_t() -> float:
	return t - float(clampi(int(t / seg_s), 0, 1)) * seg_s


## Segundos de chegada ao ringue de quem está na vez, ou -1 enquanto ele ainda está no corredor.
func arrive_t() -> float:
	var lt := local_t()
	return lt - WALK_S if arrive_s > 0.0 and lt >= WALK_S else -1.0


static func song_line(night: Dictionary) -> String:
	var who := String(night["artist"])
	return String(night["song"]) if who == "" else "%s   /   %s" % [String(night["song"]), who]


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
static func stride_time(lt: float, entry: String = "") -> float:
	var brake := clampf(lt - SLOW_AT, 0.0, STOP_AT - SLOW_AT)
	return Run.advance(entry, lt) + minf(lt, SLOW_AT) + brake * (1.0 - 0.5 * brake / (STOP_AT - SLOW_AT))


func _pulse() -> float:
	var c: Dictionary = cast[who()]
	return pow(0.5 + 0.5 * cos(TAU * local_t() * float(c["bpm"]) / 60.0), 4.0)


func tick(dt: float) -> void:
	if opening():
		if house <= 0.0:
			st._crowd_react("aplauso", -11.0)
		house += dt
		return
	t += dt
	var seg := clampi(int(t / seg_s), 0, 1)
	var i := who()
	var c: Dictionary = cast[i]
	var lt := local_t()
	if seg == 1:
		# Quem entrou primeiro já espera no canto, de roupa de luta.
		_undress(int(order[0]))
	if arrive_t() >= 0.0 and (lt >= STRIP_AT or not on_tv()) and not st.boxed():
		# No MMA a camisa fica com o córner antes da escada; o pugilista sobe de roupão.
		_undress(i)
	_arrive_cues(seg, i)
	# A entrada usa uma pose própria. Integra o balanço uma vez por passo
	# da simulação, mesmo quando a câmera pinta o corredor várias vezes.
	var g: Dictionary = c["walker"]
	var ph := _phase(g, lt)
	var drape: Rig2D = c["drape"]
	drape.pose = pose_at(ph, g["sty"], String(c["ent"]), lt, g)
	drape.secondary(dt)
	if seg != _seg:
		_seg = seg
		_playing = false
		if st._audible():
			_strike_up(c, 0.24)
	elif not _playing and lt < WALK_S - 2.0 and EntranceMusic.clip(c["music"]) != null and st._audible():
		# O trecho chegou no meio do caminho: entra por cima da faixa do jogo.
		_strike_up(c, 0.7)
	if not _said[seg] and lt > 0.3:
		_said[seg] = true
		st._say(String(c["line"]), 2.3)
	if not _cheer[seg] and lt > (reveal_at() + 0.05 if on_tv() else 0.45):
		_cheer[seg] = true
		st._crowd_react(String(c["crowd"]), -5.0 if String(c["crowd"]) != "aplauso" else -7.0)
	# Vinheta da casa cobrindo o corte para o próximo (e para o locutor, no fim).
	if not _wiped[seg] and lt > seg_s - FightStage2D.WIPE_S * 0.5:
		_wiped[seg] = true
		st._wipe = FightStage2D.WIPE_S


## A casa reage quando ele entra no ringue e quando ergue o braço.
var _arrived := [0, 0]
func _arrive_cues(seg: int, i: int) -> void:
	var at := arrive_t()
	if at < 0.0:
		return
	var m := RingEntry.marks(st.ring)
	if int(_arrived[seg]) == 0 and at > float(m[1]) + 0.5:
		_arrived[seg] = 1
		st._crowd_react("aplauso", -8.0)
	elif int(_arrived[seg]) == 1 and at > float(m[3]) + 0.15:
		_arrived[seg] = 2
		st._hype = maxf(st._hype, 0.9 if bool((cast[i] as Dictionary).get("champ", false)) else 0.72)
		st._crowd_react("grito", -5.0)


## A música dele de verdade, ou a faixa do jogo com o clima do gênero enquanto ela não vem.
func _strike_up(c: Dictionary, fade: float) -> void:
	var clip := EntranceMusic.clip(c["music"])
	_playing = clip != null
	if _playing:
		if String((c["music"] as Dictionary).get("file", "")) == "":
			c["song"] = "♪ %s  ·  Deezer" % song_line(c["night"])
		Sfx.music_stream(clip, "entrada:%s" % String(c["song"]), fade)
	else:
		Sfx.music(String(c["track"]), fade, true)


# --- Quem anda e como ------------------------------------------------------------------------

func _cast_of(i: int) -> Dictionary:
	var f: Fighter = st._fgt[i]
	var w := st._wld
	var night := Signature.night(f)
	var r := RandomNumberGenerator.new()
	r.seed = hash([f.id, f.face_seed, "caminhada"])
	var ent := String(night["entrance"])
	# A ficha de ensaio pode pedir uma entrada específica (--ent).
	var chosen_entry := String(f.look.get("entrance", ""))
	if STYLES.has(chosen_entry) and chosen_entry != "equipe":
		ent = chosen_entry
		night["entrance"] = ent
	var top := 3 if ent == "capuz" else (1 if r.randf() < 0.45 else 2)
	var rig: Rig2D = st.rigs[i]
	var colors := Wardrobe.walk_colors(w, f, rig)
	var shirt := colors[0]
	var trim := colors[1]
	if st._org_key == "ufc" and not f.look.has("kit_color") and NightDesign.cloth(f).is_empty():
		# No UFC a camisa de entrada é a preta da casa, com o dourado só para o campeão.
		shirt = Color("#141519")
		trim = Color("#C9A24A") if rig.kit_title else Color("#E4E6EA")
	var chosen := NightDesign.top(f)
	if st.boxed():
		# O pugilista vem de roupão curto de cetim nas cores do calção, de capuz quando entra fechado.
		top = 3 if ent in ["capuz", "concentrado", "intimidador", "respira", "oracao"] else 2
		shirt = rig.shorts
		trim = rig.trim
		if absf(shirt.get_luminance() - trim.get_luminance()) < 0.12:
			trim = Color("#F1F0EC") if shirt.get_luminance() < 0.5 else Color("#16171B")
	if chosen > 0:
		top = chosen
	var c := {"f": f, "night": night, "ent": ent, "top": top, "shirt": shirt, "trim": trim}
	c["track"] = song(String(night["genre"]))
	c["music"] = night["music"]
	c["song"] = "♪ %s" % song_line(night)
	EntranceMusic.prepare(night["music"])
	c["screen_name"] = f.short_name().to_upper()
	c["profile"] = f.record_text() + "   ·   " + st.style_name(i)
	var info: Dictionary = st._info[i]
	var origin := f.city if f.city != "" else String(info.get("land", ""))
	if origin != "":
		c["profile"] += "   ·   " + origin
	c["line"] = _line(f, night, r)
	c["crowd"] = _crowd_kind(f)
	# Passadas: a dele, a do técnico e a de um da equipe atrás, e a do segurança na frente.
	# O passo procura uma divisão musical próxima da cadência natural do atleta.
	# A frequência das pernas continua mandando na velocidade e no pé de apoio.
	var sty: Dictionary = STYLES.get(ent, STYLES["equipe"]).duplicate()
	var bpm := float(BPM[c["track"]])
	var real := float((night["music"] as Dictionary).get("bpm", 0))
	if real > 40.0:
		# Fora da faixa de caminhada, conta a metade ou o dobro do tempo.
		bpm = real * 0.5 if real > 150.0 else (real * 2.0 if real < 76.0 else real)
	c["bpm"] = bpm
	var beat := 60.0 / bpm
	var pace := float(sty["f"]) * (0.94 + 0.12 * r.randf())
	var rhythm := 1.0 / beat
	for ratio: float in [0.66667, 0.75, 1.33333]:
		if absf(ratio / beat - pace) < absf(rhythm - pace):
			rhythm = ratio / beat
	sty["beat"] = beat
	sty["ritual"] = String(night["ritual"])
	sty["lead"] = rig.lead()
	c["champ"] = rig.kit_title or bool(info.get("champ", false))
	var sync := 0.69 if ent in ["agitado", "festa", "punhos", "esquiva"] else 0.25
	var walker := _gait(rig, sty, lerpf(pace, rhythm, sync), r.randf() * TAU, 1.0, 0.0, 0.0)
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
		if st._org_key == "ufc":
			coach.shirt = shirt
			coach.trim = trim
		crew.append(_crew(coach, -2.76, 0.87, 0.34, v, r, "coach"))
	var aide := Rig2D.referee(r, true)
	aide.dress_staff("auxiliar")
	aide.shirt = coach.shirt if coach != null else shirt
	aide.trim = coach.trim if coach != null else trim
	WalkHat3D.uniform(aide, KitLabel.text_of(f), f.nation, hash([f.id, "bone"]))
	aide.shorts = Color("#1E2027")
	aide.hand = aide.skin
	crew.append(_crew(aide, -5.12, 0.81, 0.47, v, r, "aide"))
	var guard := Rig2D.referee(r)
	guard.dress_staff("seguranca")
	guard.shirt = Color("#222731")
	guard.trim = Color("#3A3D44")
	guard.shorts = Color("#15161A")
	crew.append(_crew(guard, 4.32, 0.89, 0.25, v, r, "security"))
	c["crew"] = crew
	# Com a frequência definitiva da equipe, sincroniza o último apoio.
	for g: Dictionary in crew + [walker]:
		g["travel"] = ent
		var end_phase := PI * float(g["f"]) * stride_time(WALK_S)
		var support := PI * 0.5 - 0.55
		var steps := roundf((end_phase + float(g["ph0"]) - support) / PI)
		g["ph0"] = PI * steps + support - end_phase
		g["x0"] = _gx(g, float(g["ph0"]))
	# Bandeira: na mão dele (entrada "bandeira") ou num mastro com o da equipe.
	c["pole"] = ent != "bandeira" and (rig.kit_title or r.randf() < 0.55)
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
func _crew(rig: Rig2D, off: float, k: float, lift: float, v: float, r: RandomNumberGenerator, role: String) -> Dictionary:
	var g := _gait(rig, STYLES["equipe"], 1.0, r.randf() * TAU, k, off, lift)
	g["role"] = role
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
static func pose_at(ph: float, sty: Dictionary, ent: String, lt: float, gait: Dictionary = {}) -> Dictionary:
	var p := _legs(ph, sty)
	var s := sin(ph)
	var beat := float(sty.get("beat", 0.5))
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
			p.merge({"fa_s": 114.0 + 3.0 * s, "fa_e": 27.0, "na_s": 10.0 - arm * s, "na_e": 24.0,
				"head": -4.0 + 2.0 * sin(ph * 2.0)}, true)
		"agitado":
			# Solta o jab no caminho, de tempos em tempos, e rola os ombros.
			var jt := fposmod(lt, beat * 4.0) / beat
			var active := 1.0 - smoothstep(4.18, SLOW_AT, lt)
			var one := active * _gesture(jt, 0.8, 1.02, 1.09, 1.43)
			var two := active * _gesture(jt, 1.34, 1.65, 1.72, 2.19)
			var lead := "na" if String(sty.get("lead", "n")) == "n" else "fa"
			var back := "fa" if lead == "na" else "na"
			p[lead + "_s"] = lerpf(28.0 - arm * s, 87.0, one)
			p[lead + "_e"] = lerpf(99.0, 8.0, one)
			p[back + "_s"] = lerpf(27.0 + arm * s, 89.0, two)
			p[back + "_e"] = lerpf(107.0, 11.0, two)
			p["torso"] = float(p["torso"]) + 4.0 * one + 7.0 * two
			p["tw"] = float(p["tw"]) + 19.0 * (one - two)
			p["spine"] = 5.0 * _gesture(jt, 2.2, 2.6, 2.7, 3.6)
		"festa":
			# Punho para o alto chamando a torcida, e um pulinho no passo.
			var ft := fposmod(lt, beat * 4.0) / beat
			var fk := _gesture(ft, 0.0, 0.7, 2.3, 3.3)
			p["na_s"] = lerpf(float(p["na_s"]), 158.0, fk)
			p["na_e"] = lerpf(float(p["na_e"]), 44.0 - 21.0 * cos(ft * TAU), fk)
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
	var salute := _gesture(lt, 1.05, 1.62, 2.06, 2.69)
	if ent in ["intimidador", "concentrado", "capuz", "respira", "esquiva", "punhos", "escuta", "saudacao", "ombros"]:
		salute = 0.0
	var ready := smoothstep(SLOW_AT, STOP_AT, lt)
	var nod := sin(PI * smoothstep(STOP_AT - 0.2, WALK_S - 0.12, lt))
	p["tw"] = lerpf(float(p["tw"]), 13.0, salute * 0.72 + ready)
	p["head"] = lerpf(float(p["head"]) - 6.0 * salute, -5.0, ready) + nod * (17.0 if ent == "oracao" else 7.0)
	if ent == "bandeira":
		p["na_s"] = lerpf(float(p["na_s"]), 36.0, salute + ready)
		p["na_e"] = lerpf(float(p["na_e"]), 108.0, salute + ready)
		p["fa_s"] = lerpf(float(p["fa_s"]), 123.0, ready)
	elif ent == "festa":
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
	# O gesto da entrada prepara o ritual do canto, sem tirar o pé do chão.
	var focus := _gesture(lt, 2.55, 3.13, 3.86, 4.68)
	match ent:
		"intimidador":
			p["tw"] = lerpf(float(p["tw"]), 6.0, focus)
			p["torso"] = float(p["torso"]) - 4.0 * focus
			p["head"] = float(p["head"]) + 12.0 * focus
		"capuz":
			p["na_s"] = lerpf(float(p["na_s"]), 67.0, focus)
			p["na_e"] = lerpf(float(p["na_e"]), 136.0, focus)
			p["head"] = float(p["head"]) - 10.0 * focus
		"oracao":
			p["head"] = float(p["head"]) + 17.0 * focus
			p["torso"] = float(p["torso"]) + 4.0 * focus
		"concentrado":
			p["head"] = float(p["head"]) - 13.0 * focus
			p["rib"] = float(p["rib"]) + 1.4 * focus
	# Gestos sobrepostos ao passo. Não mudam o comprimento da perna nem
	# deslocam os pés. Cada um termina antes da transição para a escada.
	var phase := lt / beat
	var active := _gesture(lt, 0.42, 1.07, 4.09, SLOW_AT)
	match ent:
		"escuta":
			var ear := _gesture(lt, 0.62, 1.27, 2.78, 3.14)
			var call := _gesture(lt, 2.64, 3.19, 3.91, 4.64)
			p.na_s = lerpf(p.na_s, 60.0 + 12.0 * s, ear)
			p.na_e = lerpf(p.na_e, 143.0, ear)
			p.head += 12.0 * ear - 10.0 * call
			p.tw -= 27.0 * ear
			p.fa_s = lerpf(p.fa_s, 135.0 + 16.0 * sin(phase * PI), call)
			p.fa_e = lerpf(p.fa_e, 25.0, call)
		"saudacao":
			var wave := _gesture(lt, 0.76, 1.44, 2.4, 3.04)
			var chest := _gesture(lt, 2.63, 3.11, 3.82, 4.34)
			p.na_s = lerpf(p.na_s, 141.0 + 5.0 * s, wave)
			p.na_e = lerpf(p.na_e, 15.0 + 11.0 * s, wave)
			p.fa_s = lerpf(p.fa_s, 39.0, chest)
			p.fa_e = lerpf(p.fa_e, 129.0, chest)
			p.tw -= 13.0 * chest
			p.torso += 13.0 * chest
			p.head += 8.0 * chest - 7.0 * wave
		"ombros":
			var roll := sin(phase * PI) * active
			p.na_s += 20.0 * roll
			p.fa_s -= 17.0 * roll
			p.na_e += active * (27.0 + 19.0 * cos(phase * PI))
			p.fa_e += active * (27.0 - 19.0 * cos(phase * PI))
			p.tw -= 21.0 * roll
			p.spine += 4.0 * roll
			p.head -= 5.5 * roll
		"esquiva":
			var weave := sin(phase * PI) * active
			var dip := weave * weave
			p.torso += 11.0 * dip
			p.spine += 7.0 * weave
			p.head -= 12.0 * dip
			p.tw += 24.0 * weave
			p.na_s = lerpf(p.na_s, 41.0 + 11.0 * weave, active)
			p.na_e = lerpf(p.na_e, 114.0 + 6.0 * weave, active)
			p.fa_s = lerpf(p.fa_s, 42.0 - 12.0 * weave, active)
			p.fa_e = lerpf(p.fa_e, 115.0 - 7.0 * weave, active)
		"respira":
			var inhale := _gesture(lt, 0.72, 2.23, 2.63, 4.61)
			p.rib += 2.8 * inhale
			p.torso -= 6.0 * inhale
			p.head -= 20.0 * inhale
			p.na_s = lerpf(p.na_s, -37.0, inhale)
			p.fa_s = lerpf(p.fa_s, 41.0, inhale)
			p.na_e = lerpf(p.na_e, 12.0, inhale)
			p.fa_e = lerpf(p.fa_e, 13.0, inhale)
			p.tw -= 21.0 * inhale
		"punhos":
			var tap := _gesture(fposmod(phase, 2.0), 0.42, 0.95, 1.02, 1.49) * active
			p.na_s = lerpf(p.na_s, 22.0 + 32.0 * tap, active)
			p.fa_s = lerpf(p.fa_s, 71.0 - 17.0 * tap, active)
			p.na_e = lerpf(p.na_e, 124.0 - 20.0 * tap, active)
			p.fa_e = lerpf(p.fa_e, 88.0 + 16.0 * tap, active)
			p.tw = lerpf(p.tw, 32.0, tap)
			p.head += 8.0 * tap
	if ent != "bandeira":
		match String(sty.get("ritual", "")):
			"wai_kru", "reverencia":
				p["torso"] = float(p["torso"]) + 15.0 * nod
				p["head"] = float(p["head"]) + 9.0 * nod
			"aponta_ceu":
				p["head"] = float(p["head"]) - 20.0 * ready
				p["na_s"] = lerpf(float(p["na_s"]), 162.0, ready)
				p["na_e"] = lerpf(float(p["na_e"]), 13.0, ready)
			"grito", "tapa":
				p["na_e"] = float(p["na_e"]) + 16.0 * nod
				p["tw"] = float(p["tw"]) - 12.0 * nod
	# O técnico chega pelo ombro de trás. Escuta ainda no último apoio,
	# confirma com a cabeça e volta a encarar a porta da arena.
	var listen := _gesture(lt, 4.86, 5.45, 5.71, 6.21)
	p.tw -= 20.0 * listen
	p.head += 6.0 * listen
	p.rib -= 0.84 * listen
	p.spine += 3.5 * listen
	if ent in ["concentrado", "capuz", "respira", "oracao"]:
		p.torso += 7.0 * listen
	elif ent in ["agitado", "esquiva", "intimidador", "punhos", "ombros"]:
		p.na_s += 13.0 * nod
		p.fa_s -= 9.0 * nod
		p.rib += 1.6 * nod
	else:
		p.head -= 12.0 * nod
	# Duas batidas no peito na chegada. A troca do último apoio
	# precede a primeira batida, a outra mão segue em guarda.
	if ent in ["agitado","punhos","esquiva","intimidador","ombros"] and sty.get("ritual","") != "aponta_ceu" and not AppSettings.reduce_motion:
		var settle := smoothstep(8.45, 9.21, lt)
		var thump := _gesture(lt, 9.24, 9.44, 9.48, 9.69) + _gesture(lt, 9.68, 9.86, 9.90, 10.16)
		p["chest_tap"] = Vector2(settle, thump)
		p.tw = lerpf(p.tw, 12.0 - 11.0 * thump, settle)
		p.rib += 1.7 * settle - 1.4 * thump
		p.na_s = lerpf(p.na_s, 33.0 - 25.0 * thump, settle)
		p.na_e = lerpf(p.na_e, 113.0 + 27.0 * thump, settle)
		p.fa_s = lerpf(p.fa_s, 31.0, settle)
		p.fa_e = lerpf(p.fa_e, 113.0, settle)
		p.head += thump * 4.0
	var run := Run.weight(ent, lt)
	if run > 0.0 and not gait.is_empty():
		Run.planar(p, ph, gait, run)
	return p


static func _gesture(t0: float, start: float, at: float, until: float, end: float) -> float:
	return smoothstep(start, at, t0) * (1.0 - smoothstep(until, end, t0))


## O técnico incentiva o atleta, o assistente segura o mastro e o segurança
## atende o rádio antes de abrir caminho. As pernas seguem a mesma passada.
func _team_pose(p: Dictionary, role: String, lt: float, pole: bool) -> void:
	match role:
		"coach":
			var cheer := _gesture(lt, 0.82, 1.38, 2.04, 2.64)
			var call := _gesture(lt, 4.34, 4.95, 5.68, 6.34)
			p["na_s"] = lerpf(float(p["na_s"]), 82.0 + 24.0 * cheer, cheer + call)
			p["na_e"] = lerpf(float(p["na_e"]), 12.0 + 48.0 * cheer, cheer + call)
			p["head"] = float(p["head"]) - 7.0 * cheer + 4.0 * call
			p["torso"] += 8.0 * call
			p["tw"] += 13.0 * call
		"aide":
			if pole:
				p["fa_s"] = 37.0
				p["fa_e"] = 69.0
		"security":
			var ear := _gesture(lt, 0.08, 0.55, 1.4, 1.95)
			var guide := _gesture(lt, 3.96, 4.64, 4.92, 5.58)
			p["na_s"] = lerpf(float(p["na_s"]), 79.0, ear)
			p["na_e"] = lerpf(float(p["na_e"]), 147.0, ear)
			p["fa_s"] = lerpf(float(p["fa_s"]), 78.0, guide)
			p["fa_e"] = lerpf(float(p["fa_e"]), 13.0, guide)
			p["tw"] = float(p["tw"]) - 18.0 * guide - 37.0 * smoothstep(4.91, 5.67, lt)
			p["head"] = float(p["head"]) + 8.0 * ear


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
		"escuta": opts.append("“Quer ouvir a arena!”")
		"saudacao": opts.append("“Uma saudação ao público.”")
		"respira": opts.append("“Respira fundo. É a hora.”")
		"esquiva": opts.append("“Cabeça em movimento desde o túnel.”")
		"ombros": opts.append("“Soltando os ombros a caminho da grade.”")
		"punhos": opts.append("“Olha o ritmo das luvas!”")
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
	var c: Dictionary = cast[who()]
	var lt := local_t()
	var rig: Rig2D = c["walker"]["rig"]
	# Aberto para o portal, travelling de perfil e janela para o rosto antes da
	# chegada. A aproximação preserva o espaço da bandeira e o letreiro do canto.
	var track := _gesture(lt, 0.35, 2.25, 4.12, 5.54)
	_close = _gesture(lt, 2.1, 3.12, 4.04, 5.08) if not AppSettings.reduce_motion else 0.0
	if c["ent"] in ["bandeira", "festa", "escuta", "saudacao"]:
		_close *= 0.29 if c["ent"] == "bandeira" else 0.43
		track *= 0.46
	if st.production < 2:
		_close *= 0.68
	_base_unit = minf(h / 11.95, w / 12.25)
	var arrival := smoothstep(4.96, 6.09, lt) if not AppSettings.reduce_motion else 0.0
	_scale = (1.0 + 0.17 * track + 0.95 * _close + 0.17 * arrival) / lerpf(1.0, rig.height_k, track)
	_Uw = _base_unit * _scale
	_gy = h * 0.905 + _base_unit * (5.54 * _close + 0.25 * arrival)
	_cam = X0 + float(c["v"]) * stride_time(lt, c.ent)
	_cam += 0.48 * (1.0 - smoothstep(0.0, 1.5, lt)) - 0.67 * arrival
	_cam += 0.15 * _close
	if c["ent"] == "bandeira":
		_cam -= 0.88 * track
	var accent: Color = st._look.get("accent", st._org)
	var side := NightDesign.light(c["f"], Color("#ff3349") if who() == 0 else Color("#318dff"))
	_lamp = side.lerp(st._org.lerp(accent, 0.22), 0.24).lightened(0.09)
	if bool(c["champ"]):
		_lamp = _lamp.lerp(Color("#ffcf6a"), 0.83)


func _sx(x: float, par: float = 1.0) -> float:
	return _w * SCREEN_X + (x - _cam) * _Uw * par


func _quad(ci: CanvasItem, pts: PackedVector2Array, cols: PackedColorArray) -> void:
	RenderingServer.canvas_item_add_triangle_array(ci.get_canvas_item(), PackedInt32Array(QUAD_IDX), pts, cols)


## Halo com queda até alfa zero, inclusive nas sombras de contato e na fumaça.
static func _halo(ci: CanvasItem, center: Vector2, radius: Vector2, color: Color) -> void:
	var pts := PackedVector2Array([center])
	var colors := PackedColorArray([color])
	for i in 12:
		pts.append(center + radius * Vector2.from_angle(i * TAU / 12.0))
		colors.append(Color(color, 0.0))
	RenderingServer.canvas_item_add_triangle_array(ci.get_canvas_item(), _fan(), pts, colors)


static var _fan_idx := PackedInt32Array()


static func _fan() -> PackedInt32Array:
	if _fan_idx.is_empty():
		for i in 12:
			_fan_idx.append_array([0, i + 1, (i + 1) % 12 + 1])
	return _fan_idx


## A ponte de iluminação tem profundidade própria em relação ao público. Em
## arenas menores só aparecem os pares de refletores fixos, sem o anel de LED.
func _gallery(ci: CanvasItem, bar_top: float) -> void:
	var u := _Uw
	var high := st.production >= 2
	var y := bar_top - u * (3.42 if high else 3.05)
	if y < -u * 1.6:
		return
	var gap := u * (3.9 if high else 6.2)
	var x := fposmod(-_cam * u * 0.28, gap) - gap
	var pulse := _pulse()
	if high:
		_vgrad(ci, y - u * 1.3, y - u * 0.46, _lamp.darkened(0.53), _lamp.darkened(0.84))
		ci.draw_rect(Rect2(0, y - u * 0.51, _w, u * 0.035), Color(_lamp, 0.85))
		ci.draw_rect(Rect2(0, y - u * 1.31, _w, u * 0.042), Color(_lamp, 0.65))
	var mark := st._tv_mark()
	var label := String(cast[who()]["screen_name"])
	var font := UfcTv.heavy()
	var fs := UfcTv.fit(font, label, maxi(8, int(u * 0.54)), gap * 0.56)
	while x < _w + u:
		if high:
			if mark != null:
				OrgMarks.draw_centered(ci, mark, Vector2(x, y - 0.92 * u), 0.31 * u, Color(1, 1, 1, 0.85))
			ci.draw_string(font, Vector2(x + gap * 0.21, y - u * 0.91 + fs * 0.35), label,
				HORIZONTAL_ALIGNMENT_CENTER, gap * 0.58, fs, Color(1, 1, 1, 0.8))
		var light := Color("#bedbff").lerp(_lamp, 0.43 if high else 0.1)
		var at := Vector2(x, y)
		_halo(ci, at, u * Vector2(1.8, 1.2), Color(light, 0.22 + 0.15 * pulse))
		for bulb in (4 if high else 2):
			var center := at + Vector2((bulb % 2 - 0.5) * 0.31, (floorf(bulb * 0.5) - 0.5) * 0.26) * u
			ci.draw_circle(center, u * 0.135, Color("#080b13"))
			ci.draw_circle(center, u * 0.094, Color(light, 0.95))
			ci.draw_circle(center, u * (0.053 + 0.02 * pulse), Color.WHITE)
		x += gap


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
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var bar_top := _gy - _Uw * 4.7
	var bar_base := _gy - _Uw * 0.55
	_vgrad(ci, 0.0, bar_top, Color("#04050A"), Color("#0E1019"))
	_vgrad(ci, bar_top, h, Color("#0E1019"), Color("#090A0F"))
	# Arquibancada lá em cima: pontinhos dos celulares (piscam devagar).
	var period := (w + _base_unit * 6.0) * _scale
	for ph: Array in _phones:
		var px := fposmod(float(ph[0]) * _scale - _cam * _Uw * 0.25, period) - _Uw * 3.0
		var a := 0.35 + 0.35 * sin(st._rt * float(ph[3]) + float(ph[2]) * 9.0)
		ci.draw_circle(Vector2(px, float(ph[1])), maxf(1.0, _Uw * 0.05), Color(0.85, 0.9, 1.0, a))
	_gallery(ci, bar_top)
	# Fachos de luz varrendo a arena (devagar, em sentidos contrários).
	for b in (3 if st.production == 2 else 1):
		var bx := w * (0.2 + 0.3 * float(b)) + sin(st._rt * (0.35 + 0.12 * float(b)) + float(b) * 2.0) * w * 0.25
		var tx := bx + sin(st._rt * 0.5 + float(b)) * w * 0.35
		var bw := _Uw * (0.3 + 0.1 * float(b))
		var spread := _Uw * 2.6
		var bc := _lamp.lightened(0.21) if b == 1 else Color(0.85, 0.9, 1.0)
		_quad(ci, PackedVector2Array([Vector2(bx - bw, -2.0), Vector2(bx + bw, -2.0), Vector2(tx + spread, bar_top), Vector2(tx - spread, bar_top)]),
			PackedColorArray([Color(bc, 0.1), Color(bc, 0.1), Color(bc, 0.0), Color(bc, 0.0)]))
	# As arquibancadas estão muito além da barreira. O plano aproximado
	# aumenta o rosto do atleta mais que o fundo de torcida.
	var depth_scale := lerpf(1.0, _scale, 0.43)
	var row_period := (w + _base_unit * 6.0) * depth_scale
	for row_index in _rows.size():
		var par := 0.55 + row_index * 0.125
		var off := fposmod(-_cam * _base_unit * depth_scale * par, row_period)
		var bob := 0.0 if AppSettings.reduce_motion else -absf(sin(st._rt * (3.4 + par) + par * 5.0)) * _Uw * 0.06
		for k in 2:
			var dx := off - row_period * float(k)
			var shift := bar_top - (h * 0.905 - _base_unit * 4.7) * depth_scale
			ci.draw_set_transform(Vector2(dx, bob + shift), 0.0, Vector2.ONE * depth_scale)
			_rows[row_index].draw(ci, 0.0 if AppSettings.reduce_motion else st._rt, 0.68, not AppSettings.reduce_motion, -dx / depth_scale, (w - dx) / depth_scale)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	_vgrad(ci, 0.0, bar_top, Color(_lamp, 0.105), Color(0.012, 0.017, 0.04, 0.24 + _close * 0.42))
	# Refletores de contraluz entre a plateia e a pista. O brilho atravessa
	# a névoa perto da grade, atrás dos ombros e fora da linha dos olhos.
	if st.production > 0:
		var lamp_gap := _Uw * 6.2
		var x := fposmod(-_cam * _Uw * 0.86, lamp_gap) - lamp_gap
		var hit := 0.0 if AppSettings.reduce_motion else _pulse()
		while x < w + lamp_gap:
			var src := Vector2(x, bar_top - 0.12 * _Uw)
			var edge := _lamp.lightened(0.29)
			_halo(ci, src, Vector2(4.95, 3.58) * _Uw, Color(_lamp, 0.33 + 0.09 * hit))
			_halo(ci, src, Vector2(2.37, 0.95) * _Uw, Color(edge, 0.58))
			_halo(ci, src, Vector2(2.91, 0.058) * _Uw, Color(edge, 0.76))
			for index in 3:
				var spot := src + Vector2.RIGHT * _Uw * (index - 1.0) * 0.26
				ci.draw_circle(spot, _Uw * 0.093, Color.WHITE, true, -1, true)
			x += lamp_gap
	# Flashes de celular na torcida.
	for ph: Array in _phones:
		if not AppSettings.reduce_motion and fmod(float(ph[2]) * 53.0 + st._rt * 1.3, 7.0) < 0.05:
			var fx := fposmod(float(ph[0]) * _scale * 1.7 - _cam * _Uw * 0.6, period) - _Uw * 3.0
			var fy := bar_top - _Uw * (0.6 + float(ph[2]) * 2.2)
			ci.draw_circle(Vector2(fx, fy), _Uw * 0.25, Color(1, 1, 1, 0.22))
			ci.draw_circle(Vector2(fx, fy), _Uw * 0.09, Color(1, 1, 1, 0.95))
	_barricade(ci, i, bar_top, bar_base)
	# Chão do corredor: escuro, com o reflexo da luz do painel perto da grade.
	if bar_base < h:
		_vgrad(ci, bar_base, h, Color("#333D50"), Color("#121826"))
		_vgrad(ci, bar_base, bar_base + _Uw * 0.74, Color(_lamp, 0.22), Color(_lamp, 0.0))
		var panel := fposmod(-_cam * _Uw, _Uw * 3.15) - _Uw * 3.15
		while panel < w:
			ci.draw_line(Vector2(panel, bar_base), Vector2(panel + (panel - w * 0.5) * 0.1, h), Color(0, 0, 0, 0.19), 1.5)
			_halo(ci, Vector2(panel, bar_base), Vector2(0.9, 1.22) * _Uw, Color(_lamp, 0.17))
			for stripe in 2:
				var arrow := Vector2(panel + _Uw * (0.40 + stripe * 0.37),bar_base + 0.30 * _Uw)
				var ink := _lamp.lightened(0.21 + stripe * 0.38)
				ci.draw_polyline(PackedVector2Array([arrow - Vector2(.26,.14) * _Uw, arrow, arrow + Vector2(-.26,.14) * _Uw]), Color(ink,.69), .068 * _Uw, true)
			panel += _Uw * 3.15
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
	_vgrad(ci, led0, led1, _lamp.darkened(0.68), _lamp.darkened(0.93))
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
	var lit := _lamp.lightened(0.33)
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
	var lc := Color(1.0, 0.95, 0.84).lerp(_lamp, 0.17 * pulse)
	# Segundo refletor do lado da escada, alinhado ao compasso da entrada.
	var top := Vector2(w * 0.9, 0.0)
	var foot := Vector2(wx + _Uw * sin(lt * 1.9), _gy)
	var width := Vector2.RIGHT * _Uw
	var edge := Color(_lamp.lightened(0.35), 0.08 + 0.06 * pulse)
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
		var instruction := _gesture(lt, 4.42, 5.06, 5.74, 6.18) if g.role == "coach" else 0.0
		var shoulder := _back_shoulder(c, wx, lt) if instruction > 0.0 else Vector2.INF
		_draw_rig(ci, g, lt, "equipe", i, false, shoulder, instruction)
	_draw_rig(ci, walker, lt, String(c["ent"]), i, true)
	# Cabeças da torcida na frente da câmera, fora de foco.
	var period := w + _base_unit * 6.0
	var off := fposmod(-_cam * _Uw * 1.35, period)
	var rid := ci.get_canvas_item()
	for k in 2:
		ci.draw_set_transform(Vector2(off - period * float(k), 0.0), 0.0, Vector2.ONE)
		for layer: Array in _front:
			RenderingServer.canvas_item_add_triangle_array(rid, layer[2], layer[0], layer[1])
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## O segurança segue para a lateral, desimpedindo a escada. A posição e as
## pernas usam a mesma fase, inclusive quando o resto da equipe já parou.
static func _phase(g: Dictionary, lt: float) -> float:
	var travel := String(g.get("travel", ""))
	var steps := lt + Run.advance(travel, lt) if g.get("role", "") == "security" else stride_time(lt, travel)
	return float(g["ph0"]) + PI * float(g["f"]) * steps


## Onde (x na tela) fica quem anda, agora.
func _place(g: Dictionary, lt: float) -> float:
	var ph := _phase(g, lt)
	var x := X0 + float(g["off"]) + float(g["k"]) * (_gx(g, ph) - float(g["x0"]))
	if not g.has("role"):
		var ent := String(g.get("travel", ""))
		x = lerpf(x, X0 + float(g.off) + float(g.v) * stride_time(lt, ent), Run.weight(ent, lt))
	return _sx(x)


func _back_shoulder(c: Dictionary, wx: float, lt: float) -> Vector2:
	# O ponto é medido já com o tamanho do atleta e a passada dele.
	var r: Rig2D = c.walker.rig
	var keep := [r.pose, r.px, r.dir, r.plant]
	r.pose = c.drape.pose
	r.px = 0.0
	r.dir = 1.0
	r.plant = false
	var j := r.joints(wx, _gy, _Uw)
	r.pose = keep[0]
	r.px = keep[1]
	r.dir = keep[2]
	r.plant = keep[3]
	var pat := sin(PI * _gesture(lt, 5.1, 5.38, 5.43, 5.72))
	return Vector2(minf(j.na_sh.x, j.fa_sh.x) - 0.43 * _Uw, j.sh.y + (0.18 - 0.14 * pat) * _Uw)


## Desenha `g` (quem anda) na passada de agora. Troca por um instante a pose, o lugar e a luz do
## boneco e devolve tudo depois (o palco continua animando a pose de verdade embaixo).
func _draw_rig(ci: CanvasItem, g: Dictionary, lt: float, ent: String, i: int, main: bool = false,
		shoulder: Vector2 = Vector2.INF, instruction: float = 0.0) -> Dictionary:
	var rig: Rig2D = g["rig"]
	var ph := _phase(g, lt)
	var sx := _place(g, lt)
	if sx < -_Uw * 4.0 or sx > _w + _Uw * 4.0:
		return {}
	var keep := [rig.pose, rig.px, rig.dir, rig.plant, rig.view, rig.rim_light, rig.belt, rig.talk, rig.smirk, rig.blink, rig.gasp]
	rig.pose = pose_at(ph, g["sty"], ent, lt, g)
	if not main:
		_team_pose(rig.pose, String(g["role"]), lt, bool(cast[i]["pole"]))
	if main:
		var drape: Rig2D = cast[i]["drape"]
		for key in Rig2D.SOFT:
			rig.pose[key] = drape.pose.get(key, 0.0)
		var greet := _gesture(lt, 0.78, 1.64, 3.91, 4.94) if ent in ["escuta", "saudacao", "festa", "bandeira"] else 0.0
		var breath := _gesture(lt, 2.42, 3.11, 3.38, 4.57) if ent == "respira" else _gesture(lt, 5.28, 5.71, 5.89, 6.41)
		rig.smirk = 0.89 * greet
		rig.gasp = maxf(0.7 * breath, 0.46 * greet)
		rig.blink = 1.0 - smoothstep(0.019, 0.09, absf(lt - 2.08 - 0.4 * float(i)))
	rig.px = 0.0
	rig.dir = 1.0
	rig.plant = false
	rig.view = Transform2D.IDENTITY
	rig.rim_light = Color(Color("#fff3d6").lerp(_lamp, 0.43), 0.54 + 0.22 * _pulse() if main else 0.25)
	rig.belt = 0.0
	var u := _Uw * float(g["k"])
	var gy := _gy - _Uw * float(g["lift"])
	# O segurança acompanha o atleta por fora da escada.
	if g.get("role", "") == "security":
		gy += _Uw * 0.78 * smoothstep(3.5, 5.0, lt)
	if instruction > 0.0:
		rig.talk = instruction * (0.36 + 0.56 * absf(sin(lt * 11.0)))
		var anchor := (shoulder - Vector2(sx, gy)) / u
		SubScenes.apply_grab({"C":rig}, ["C", "na"], 1.0, instruction, 0.19, anchor)
	var j := rig.joints(sx, gy, u)
	for foot: String in ["nl_an", "fl_an"]:
		var ankle: Vector2 = j[foot]
		var shadow := clampf(1.3 - (gy - ankle.y) / u, 0.15, 1.0)
		_halo(ci, Vector2(ankle.x, gy), Vector2(0.96, 0.12) * u, Color(0, 0, 0, shadow * 0.86))
	var cd: Dictionary = cast[i]
	# O braço mais distante sustenta o mastro. O pano passa atrás do corpo.
	if (main and ent == "bandeira") or (g.get("role", "") == "aide" and bool(cd["pole"])):
		_pole_flag(ci, j, u, cd, main)
	rig.draw(ci, sx, gy, u)
	rig.pose = keep[0]
	rig.px = keep[1]
	rig.dir = keep[2]
	rig.plant = keep[3]
	rig.view = keep[4]
	rig.rim_light = keep[5]
	rig.belt = keep[6]
	rig.talk = keep[7]
	rig.smirk = keep[8]
	rig.blink = keep[9]
	rig.gasp = keep[10]
	return j


## Bandeira no mastro (o pano voa para trás e ondula): levada pelo da equipe ou, na entrada
## "bandeira", por ele mesmo, com o braço erguido (o mastro curto, a bandeira em cima da cabeça).
func _pole_flag(ci: CanvasItem, j: Dictionary, u: float, c: Dictionary, own: bool = false) -> void:
	var f: Fighter = c["f"]
	if st._flagp == null or f.nation == "":
		return
	var hand: Vector2 = j["fa_wr"]
	var run := 1.0 - smoothstep(SLOW_AT, STOP_AT, local_t())
	var phase := local_t() * 4.6
	var dx := 0.16 + 0.08 * sin(phase) * run
	var top := hand + u * Vector2(dx, -2.18 if own else -4.26)
	top.y = maxf(u * 0.2, top.y)
	var bot := hand + u * Vector2(-dx * 0.35, 0.54 if own else 0.98)
	ci.draw_line(bot, top, Color("#555863"), maxf(1.5, u * 0.083), true)
	ci.draw_line(bot, top, Color("#DDDFE8"), maxf(1.0, u * 0.047), true)
	ci.draw_circle(top, u * 0.094, Color("#E0B462"))
	var fw := u * lerpf(2.66, 2.92, run)
	var fh := fw / 1.5
	var xa := Vector2(1.0, -0.15 + 0.08 * run * sin(phase)).normalized()
	var ya := Vector2(-0.18 + 0.15 * run * sin(phase + 0.4), 1.0).normalized()
	# O mastro está à direita. O desenho preserva a leitura dos emblemas e do texto.
	ci.draw_set_transform_matrix(Transform2D(xa, ya, top + Vector2(0, u * 0.12) - xa * fw))
	st._flagp.paint_on(ci, f.nation, Rect2(0, 0, fw, fh))
	for k in 12:
		var a0 := sin(k * 1.26 + phase) * 0.14
		var a1 := sin((k + 1) * 1.26 + phase) * 0.14
		var left := Color.BLACK if a0 > 0.0 else Color.WHITE
		var right := Color.BLACK if a1 > 0.0 else Color.WHITE
		var x := fw * k / 12.0
		var width := fw / 12.0
		left.a = absf(a0)
		right.a = absf(a1)
		_quad(ci, PackedVector2Array([Vector2(x, 0), Vector2(x + width, 0), Vector2(x + width, fh), Vector2(x, fh)]),
			PackedColorArray([left, right, right, left]))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## Boca do túnel de onde eles saem: o arco de LED na cor da casa com a marca em cima.
func _tunnel(ci: CanvasItem) -> void:
	var x0 := _sx(float(TUNNEL[0]))
	var x1 := _sx(float(TUNNEL[1]))
	if x1 < -_Uw or x0 > _w + _Uw:
		return
	var top := _gy - _Uw * 8.6
	ci.draw_rect(Rect2(x0, top, x1 - x0, _gy - top), Color("#020203"))
	_vgrad(ci, top, _gy, Color(0, 0, 0, 0.0), Color(_lamp, 0.12), x0, x1)
	var beat := _pulse()
	var pw := _Uw * 0.45
	var depth := 5 if st.production >= 2 else 2
	var center := Vector2((x0 + x1) * 0.5, _gy - _Uw * 3.72)
	# Arcos vistos em perspectiva no fundo do túnel. O acendimento corre até a saída.
	for n in depth:
		var ratio := float(n + 1) / float(depth + 1)
		var scale := lerpf(0.32, 0.95, ratio)
		var left := center.x - scale * (x1 - x0) * 0.5
		var right := center.x + scale * (x1 - x0) * 0.5
		var roof := lerpf(center.y, top, scale)
		var floor_y := lerpf(center.y, _gy, scale)
		var hit := pow(0.5 + 0.5 * cos(TAU * (ratio - local_t() * 1.7)), 4)
		var c := Color(_lamp, 0.12 + 0.27 * ratio + 0.41 * hit)
		var sides := PackedVector2Array([Vector2(left, floor_y), Vector2(left, roof), Vector2(right, roof), Vector2(right, floor_y)])
		ci.draw_polyline(sides, Color(c, c.a * 0.30), _Uw * 0.155)
		ci.draw_polyline(sides, c, _Uw * 0.038)
		ci.draw_line(Vector2(left, floor_y), Vector2(right, floor_y), Color(c, 0.26), 1.0)
	_halo(ci, center, Vector2(2.2, 4.25) * _Uw, Color(_lamp, 0.32 + beat * 0.09))
	for x: float in [x0 - pw, x1]:
		ci.draw_rect(Rect2(x, top - pw, pw, _gy - top + pw), Color("#111217"))
		ci.draw_rect(Rect2(x + pw * 0.3, top - pw * 0.6, pw * 0.4, _gy - top + pw * 0.6), Color(_lamp.lightened(0.12), 0.94))
	ci.draw_rect(Rect2(x0 - pw, top - pw * 1.6, x1 - x0 + pw * 2.0, pw * 1.6), Color("#111217"))
	ci.draw_rect(Rect2(x0 - pw * 0.7, top - pw * 1.0, x1 - x0 + pw * 1.4, pw * 0.4), Color(_lamp.lightened(0.12), 0.94))
	for x: float in [x0, x1]:
		for n in 4:
			var at := Vector2(x + (-pw * 0.55 if x == x0 else pw * 0.55), top + (0.75 + n * 2.21) * _Uw)
			_halo(ci, at, Vector2(0.86, 1.32) * _Uw, Color(_lamp, 0.47))
			ci.draw_circle(at, _Uw * 0.046, Color.WHITE)
	var mark := st._tv_mark()
	if mark != null:
		var mh := _Uw * 0.8
		var mw := minf(mh * OrgMarks.aspect(mark), (x1 - x0) * 0.9)
		mh = mw / OrgMarks.aspect(mark)
		ci.draw_texture_rect(mark, Rect2(Vector2((x0 + x1) * 0.5 - mw * 0.5, top - pw * 2.4 - mh), Vector2(mw, mh)), false)
	if st.production >= 2 and not AppSettings.reduce_motion and local_t() < 2.42:
		_fountain(ci, x1 - _Uw * 0.45, local_t())
	# Fumaça saindo do túnel.
	for k in 4:
		var sp := Vector2(x1 + _Uw * (0.4 + 0.9 * float(k)) + sin(st._rt * 0.7 + float(k)) * _Uw * 0.4, _gy - _Uw * (0.6 + 0.5 * float(k % 2)))
		_halo(ci, sp, Vector2(2.35, 1.48) * _Uw, Color(0.75, 0.78, 0.85, 0.115))


## A mesma janela e gravidade do corredor 3D em projeção lateral.
func _fountain(ci: CanvasItem, x: float, time: float) -> void:
	var start := Vector2(x, _gy - 0.31*_Uw)
	var light := smoothstep(0.26,0.48,time)*(1.0-smoothstep(1.24,1.94,time))
	_halo(ci,start + Vector2.UP*2.7*_Uw,Vector2(2.2,4.5)*_Uw,Color(1,0.53,0.22,0.56*light))
	for n in range(1,85):
		var age := time - 0.26 - fposmod(sin(n*15.9)*4326.37,1.0)*1.06
		if age <= 0.0 or age > 1.07:
			continue
		var vx := (fposmod(sin(n*3.893)*4326.37,1.0)-0.5)*3.2
		var vy := 12.4+fposmod(sin(n*9.374)*4326.37,1.0)*19.0
		var before := maxf(0.0,age-0.025)
		var delta := Vector2(vx*age,age*(22.3*age-vy))
		if delta.y > 0.0:
			continue
		var tail := Vector2(vx*before,before*(22.3*before-vy))
		var ink := Color(1.0,0.89-0.51*age,0.57-0.42*age,1.0-smoothstep(0.34,1.07,age))
		ci.draw_line(start+tail*_Uw,start+delta*_Uw,ink,maxf(1.0,0.037*_Uw),true)


## Chegada: a escada e a borda do octógono (lona preta com a faixa da casa, grade e o poste).
func _cage_end(ci: CanvasItem, x_end: float) -> void:
	var x0 := _sx(x_end)
	if x0 > _w + _Uw:
		return
	var deck := _gy - _Uw * 1.5
	# Plataforma (saia preta com a faixa de LED) e a escada de três degraus.
	ci.draw_rect(Rect2(x0 + _Uw * 1.4, deck, _w, _gy - deck), Color("#0A0A0D"))
	_vgrad(ci, deck + _Uw * 0.28, deck + _Uw * 0.87, _lamp.darkened(0.22), _lamp.darkened(0.71), x0 + _Uw * 1.4)
	for s in 3:
		var sy := _gy - _Uw * 0.5 * float(s + 1)
		var sx := x0 + _Uw * 0.45 * float(s)
		var rim := Vector2(sx, sy)
		var run := _Uw * Vector2.RIGHT * 1.4
		var edge := Vector2(-0.18, -0.12) * _Uw
		_vgrad(ci, sy, sy + 0.5 * _Uw, Color("#343945"), Color("#101219"), sx, sx + run.x)
		_quad(ci, PackedVector2Array([rim + edge, rim + edge + run, rim + run, rim]),
			PackedColorArray([Color("#343844"), Color("#292E36"), Color("#555A60"), Color("#737983")]))
		ci.draw_line(rim, rim + run, Color(1, 1, 1, 0.38), maxf(1.0, _Uw * 0.04))
		ci.draw_line(rim + Vector2(0.08, 0.16) * _Uw, rim + Vector2(0.33, 0.16) * _Uw, _lamp.lightened(0.25), maxf(1.0, _Uw * 0.047))
	# Grade: o poste acolchoado da porta e a tela de losangos.
	var gx := x0 + _Uw * 1.6
	var gtop := deck - _Uw * 6.6
	ci.draw_rect(Rect2(gx, gtop, _Uw * 0.55, deck - gtop), Color("#101114"))
	ci.draw_rect(Rect2(gx + _Uw * 0.08, gtop, _Uw * 0.1, deck - gtop), Color(1, 1, 1, 0.12))
	var mx := gx + _Uw * 0.55
	var span := _w - mx
	if span <= 0.0:
		return
	_vgrad(ci, gtop, deck, Color("#373945"), Color("#111218"), gx + 0.04 * _Uw, mx - 0.05 * _Uw)
	ci.draw_rect(Rect2(gx, gtop, 0.08 * _Uw, deck - gtop), _lamp)
	var mark := st._tv_mark()
	if mark != null:
		ci.draw_set_transform(Vector2(gx + _Uw * 0.31, gtop + _Uw * 1.46), -PI * 0.5, Vector2.ONE)
		OrgMarks.draw_centered(ci, mark, Vector2.ZERO, _Uw * 0.27)
		ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if st.ring:
		for k in 4:
			var y := lerpf(gtop + 0.36 * _Uw, deck - 0.91 * _Uw, k / 3.0)
			var cord := _lamp if k == 0 else Color("#D4DAE2")
			ci.draw_rect(Rect2(mx, y, span, 0.105 * _Uw), cord)
			ci.draw_rect(Rect2(mx, y + 0.105 * _Uw, span, 0.06 * _Uw), cord.darkened(0.5))
		return
	# Limita cada diagonal à tela. Antes as pontas da malha atravessavam o rosto.
	var mesh := Color(0.55, 0.58, 0.64, 0.32)
	var step := _Uw * 0.56
	var distance := 0.0
	ci.draw_rect(Rect2(mx, gtop, span, deck - gtop), Color(0.015, 0.018, 0.035, 0.52))
	while distance < span + deck - gtop:
		var x := minf(distance, span)
		var y := maxf(0.0, distance - span)
		var run := minf(x, deck - gtop - y)
		for start: float in [gtop, deck]:
			var sign_y := 1.0 if start == gtop else -1.0
			var a := Vector2(mx + x, start + sign_y * y)
			ci.draw_line(a, a + Vector2(-run, sign_y * run), mesh, 1.0, true)
		distance += step
	ci.draw_rect(Rect2(mx, gtop, span, _Uw * 0.25), Color("#16171C"))


# --- Torcida ---------------------------------------------------------------------------------

func _bake(w: float, h: float) -> void:
	if _bake_key == Vector2(w, h) and not _rows.is_empty():
		return
	_bake_key = Vector2(w, h)
	var r := RandomNumberGenerator.new()
	r.seed = hash([(st._fgt[0] as Fighter).id, (st._fgt[1] as Fighter).id, "corredor"])
	var period := w + _base_unit * 6.0
	var bar_top := h * 0.905 - _base_unit * 4.7
	_rows = []
	# Três fileiras atrás da grade: a de trás menor, mais alta e mais escura.
	for row in 3:
		var depth := float(row) / 2.0
		var rad := _base_unit * lerpf(0.36, 0.5, depth)
		var y := bar_top - _base_unit * lerpf(2.2, 0.55, depth)
		var lum := lerpf(0.28, 0.5, depth)
		var line := Stands.new()
		line.build(r.randi(), period, y, rad, lum + 0.15, st._org, row > 0, true)
		_rows.append(line)
	# Cabeças e ombros na frente da câmera (bem escuros, grandes e com a borda macia).
	_front = []
	var fp := PackedVector2Array()
	var fc := PackedColorArray()
	var fi := PackedInt32Array()
	var x2 := 0.0
	while x2 < period:
		var rad2 := _base_unit * r.randf_range(0.95, 1.25)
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
		_phones.append([r.randf() * period, r.randf_range(h * 0.04, bar_top - _base_unit * 2.4), r.randf(), r.randf_range(0.6, 2.2)])


func _blob(pts: PackedVector2Array, cols: PackedColorArray, idx: PackedInt32Array, c: Vector2, rad: float, col: Color) -> void:
	var b0 := pts.size()
	pts.append(c)
	cols.append(col)
	for k in 10:
		pts.append(c + Vector2.RIGHT.rotated(TAU * float(k) / 10.0) * rad)
		cols.append(col)
	for k in 10:
		idx.append_array([b0, b0 + 1 + k, b0 + 1 + (k + 1) % 10])
