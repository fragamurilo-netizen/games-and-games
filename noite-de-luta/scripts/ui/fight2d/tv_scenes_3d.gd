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

var v: FightView3D
## A cena no ar ("" = nenhuma).
var on := ""
var finish: Finish
var after: After
var talk: Talk
var _extras := [null, null]


func _init(view: FightView3D) -> void:
	v = view
	finish = Finish.new(view)
	after = After.new(view)
	talk = Talk.new(view)


## Quem está de pé, fora do chão e sem o corpo solto da queda.
func standing(side: int) -> bool:
	if v._floor.weight > 0.04 or v._loose[side] != null or v._rising[side] != null and v.brain._method != "FIN":
		return false
	var p := Steady.points(v._figs[side])
	var u: float = v._figs[side].rig.height_k
	return p.size() == P.COUNT and p[P.HIP].y > 3.1 * u and p[P.NECK].y > p[P.HIP].y + 1.7 * u


func _wanted() -> String:
	var st := v.brain
	if not st.tv_scenes() or v._figs.size() != 2 or not Tape.ready():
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


## Depois da pose da luta e antes das sombras.
func stage() -> void:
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
	match on:
		"festa", "festa_final":
			finish.play()
		"depois":
			after.play()
		"entrevista":
			talk.play()


## A cena e quem aparece nela, depois dos convidados do palco.
func cast() -> void:
	match on:
		"festa", "festa_final":
			finish.cast()
		"depois":
			after.cast()
		"entrevista":
			talk.cast()
		"espera":
			v._scene = "luta"
			v._subjects = [v._figs[0], v._figs[1]]
			if not v._ref_fig.is_empty():
				v._subjects.append(v._ref_fig)


func lens(dt: float, cut: bool) -> void:
	match on:
		"festa", "festa_final":
			finish.lens(dt, cut)
		"depois":
			after.lens(dt, cut)
		"entrevista":
			talk.lens(dt, cut)


## Gente do córner que só aparece nas cenas, com a camisa do técnico daquele lado.
func extra(side: int) -> Rig2D:
	if _extras[side] == null and side < v.brain.coaches.size():
		var coach: Rig2D = v.brain.coaches[side]
		var casting := RandomNumberGenerator.new()
		casting.seed = hash([v.brain._fgt[side].id, "segundo"])
		var r := Rig2D.referee(casting, true)
		r.dress_staff("auxiliar")
		r.shirt = coach.shirt
		r.trim = coach.trim
		r.shorts = Color("#1E2027")
		r.hand = r.skin
		_extras[side] = r
	return _extras[side]
