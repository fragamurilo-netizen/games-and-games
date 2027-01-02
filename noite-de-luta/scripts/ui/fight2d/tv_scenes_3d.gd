extends RefCounted
## Diretor das cenas de gente gravada na transmissão em 3D (4.63). Diz qual cena está no ar e chama quem a monta
## (`tv_finish_3d.gd` e companhia). O palco continua dono do tempo, do resultado e do som; aqui só muda o que a câmera
## mostra. Nada entra na reprise nem gasta sorteio da luta.
const Tape := preload("res://scripts/ui/fight2d/tv_tape.gd")
const Steady := preload("res://scripts/ui/fight2d/steady_3d.gd")
const P := preload("res://scripts/ui/fight2d/loose_body_3d.gd")
const Finish := preload("res://scripts/ui/fight2d/tv_finish_3d.gd")
const After := preload("res://scripts/ui/fight2d/tv_after_3d.gd")
const Talk := preload("res://scripts/ui/fight2d/tv_talk_3d.gd")
const Bench := preload("res://scripts/ui/fight2d/tv_corner_3d.gd")
const Way := preload("res://scripts/ui/fight2d/tv_walk_3d.gd")
const Opening := preload("res://scripts/ui/fight2d/tv_intro_3d.gd")
const Verdict := preload("res://scripts/ui/fight2d/tv_verdict_3d.gd")
const Contact := preload("res://scripts/ui/fight2d/tv_contact_3d.gd")
const TvScene := preload("res://scripts/ui/fight2d/tv_scene_3d.gd")

var v: FightView3D
## A cena no ar ("" = nenhuma).
var on := ""
var finish: Finish
var after: After
var talk: Talk
var corner: Bench
var walk: Way
var opening: Opening
var verdict: Verdict
var contact: Contact
var _extras := [null, null]
var _cuts: Rig2D


func _init(view: FightView3D) -> void:
	v = view
	finish = Finish.new(view)
	after = After.new(view)
	talk = Talk.new(view)
	corner = Bench.new(view)
	walk = Way.new(view)
	opening = Opening.new(view)
	verdict = Verdict.new(view)
	contact = Contact.new(view)


## A entrada com cortes de TV está no ar: dos bastidores ao canto dele.
func walks() -> bool:
	return v.brain._walk_on() and v.brain._wk.on_tv() and v._figs.size() == 2


## Quem está de pé, fora do chão e sem o corpo solto da queda.
func standing(side: int) -> bool:
	if v._floor.weight > 0.04 or v._loose[side] != null or v._rising[side] != null and v.brain._method != "FIN":
		return false
	var p := Steady.points(v._figs[side])
	var u: float = v._figs[side].rig.height_k
	return p.size() == P.COUNT and p[P.HIP].y > 3.1 * u and p[P.NECK].y > p[P.HIP].y + 1.7 * u


func _wanted() -> String:
	var st := v.brain
	if v._figs.size() != 2 or not Tape.ready():
		return ""
	if corner.treat >= 0 or corner.only >= 0 or corner.exam_side >= 0:
		return "canto"
	if not st.tv_cuts():
		return ""
	if st.tv_opens():
		return "abertura"
	if st.replay.is_empty() and (st._corner_on() and (st._girl_cam or st._bt >= FightView3D.ARENA_S or st._medical_side >= 0) \
			or st._medical_side >= 0 and st._method == "medical" and st._ann <= 0.2):
		return "canto"
	if st.verdict_on():
		return "veredito"
	if not st.tv_scenes():
		return ""
	if st.after_on():
		return "depois"
	if st.party_on():
		return "festa_final"
	if st._iv != null and st._iv.active() and st.replay.is_empty():
		return "entrevista"
	if st._ref_rushes() and not st._act.is_empty():
		if on == "festa" or st._celebration_time() >= Finish.START and standing(st._winner):
			return "festa"
		if st._celebration_time() > 0.3:
			# Ainda em cima de quem apagou: a imagem espera no plano aberto, com o árbitro.
			return "espera"
	return ""


## Quem está na passarela, por fora da grade, aparece com o arame atrás: o lado de cá não some da frente da lente.
func keeps_fence() -> bool:
	return not v.brain.ring and (on == "canto" and corner.on_card() or on == "abertura" and opening.keeps_fence())


## Depois da pose da luta e antes das sombras.
func stage() -> void:
	walk.leave()
	var want := _wanted()
	if want != on:
		on = want
		match on:
			"festa", "festa_final":
				finish.begin(v.brain._winner, on == "festa_final")
			"depois":
				after.begin()
			"entrevista":
				talk.begin()
			"canto":
				corner.begin()
			"abertura":
				opening.begin()
			"veredito":
				verdict.begin()
	match on:
		"festa", "festa_final":
			finish.play()
		"depois":
			after.play()
		"entrevista":
			talk.play()
		"canto":
			corner.play()
		"abertura":
			opening.play()
		"veredito":
			verdict.play()


## A cena e quem aparece nela, depois dos convidados do palco.
func cast() -> void:
	match on:
		"festa", "festa_final":
			finish.cast()
		"depois":
			after.cast()
		"entrevista":
			talk.cast()
		"canto":
			corner.cast()
		"abertura":
			opening.cast()
		"veredito":
			verdict.cast()
		"espera":
			v._scene = "luta"
			v._subjects = [v._figs[0], v._figs[1]]
			if not v._ref_fig.is_empty():
				v._subjects.append(v._ref_fig)
	_finish_pose()


## Com todo mundo na pose da cena: ninguém atravessa ninguém e nada troca de lugar num quadro só.
func _finish_pose() -> void:
	var scene := playing()
	if scene != null:
		contact.settle(v._dt, on + ":" + scene.cue())
	elif v.brain._ended or v.brain._between:
		contact.watch(v._dt)


## A cena que está no ar, ou nada.
func playing() -> TvScene:
	match on:
		"festa", "festa_final":
			return finish
		"depois":
			return after
		"entrevista":
			return talk
		"canto":
			return corner
		"abertura":
			return opening
		"veredito":
			return verdict
	return null


func lens(dt: float, cut: bool) -> void:
	if walks():
		walk.lens(dt, cut)
		return
	match on:
		"festa", "festa_final":
			finish.lens(dt, cut)
		"depois":
			after.lens(dt, cut)
		"entrevista":
			talk.lens(dt, cut)
		"canto":
			corner.lens(dt, cut)
		"abertura":
			opening.lens(dt, cut)
		"veredito":
			verdict.lens(dt, cut)


## Gente do córner que só aparece nas cenas, com a camisa do técnico daquele lado.
func extra(side: int) -> Rig2D:
	if _extras[side] == null and side < v.brain.coaches.size():
		var coach: Rig2D = v.brain.coaches[side]
		var casting := RandomNumberGenerator.new()
		casting.seed = hash([v.brain._fgt[side].id, "segundo"])
		var r := Rig2D.referee(casting, true)
		r.dress_staff("auxiliar")
		WalkHat3D.uniform(r, coach.walk_name, coach.kit_nation, hash([v.brain._fgt[side].id, "bone"]))
		r.shirt = coach.shirt
		r.trim = coach.trim
		r.shorts = Color("#1E2027")
		r.hand = r.skin
		_extras[side] = r
	return _extras[side]


## O cutman da comissão, o mesmo nos dois cantos: camisa preta e luva azul.
func cutman(_side: int) -> Rig2D:
	if _cuts == null:
		var casting := RandomNumberGenerator.new()
		casting.seed = hash([v.brain.logo, "cutman"])
		var r := Rig2D.referee(casting, false)
		r.dress_staff("medico")
		# Mesma roupa de trabalho e luva, sem a cruz nem a credencial do médico.
		r.duty = "cutman"
		WalkHat3D.uniform(r, "", "", 0)
		r.shirt = Color("#17191E")
		r.trim = v._org
		r.shorts = Color("#1E2027")
		_cuts = r
	return _cuts
