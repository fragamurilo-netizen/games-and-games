extends SceneTree

## Mede a superfície da espuma comprimida contra o perfil desenhado.
## O ataque de ombro tem um alvo diferente da ponta da luva.
var failures := 0
var contacts := 0
var error := 0.0


func _check(ok: bool, detail: String) -> void:
	if not ok:
		failures += 1
		print("Falha em ", detail)


## Num gancho ou ascendente, o primeiro ponto de contato pode estar na
## lateral da luva. Distância assinada em raios, negativa dentro do rosto.
func _gap(ra: Rig2D, rd: Rig2D, ja: Dictionary, jd: Dictionary, hand: String, state: Vector3) -> float:
	if rd._hp_fan.is_empty():
		rd._prep_head()
	var up := (Vector2(jd.head) - Vector2(jd.neck)).normalized()
	var front := Vector2(-up.y,up.x) * rd.dir
	var unit := Rig2D.R_HEAD * float(jd.U)
	var face := Transform2D(front * unit,up * unit,jd.head)
	var fan := rd._jaw_mesh(rd._hp_fan, rd._jaw_pose())
	var outline := PackedVector2Array()
	for index in range(1,fan.size(),2):
		outline.append(fan[index])
	var grip := clampf(state.y,0,1) * (1.0 - state.z)
	var spread := clampf(state.x,0,1) * (1.0 - state.z)
	var bend := (0.094 * spread - 0.166 * grip) * ra.dir
	var wrist: Vector2 = ja[hand+"_wr"]
	var axis := (wrist - Vector2(ja[hand+"_el"])).normalized().rotated(bend)
	axis *= ra.hand_size * float(ja.U)
	var pad := face.affine_inverse() * Transform2D(axis,Vector2(axis.y,-axis.x)*ra.dir,wrist)
	var gap := INF
	for section in Rig2D.MITT.size():
		for lane in [0.0,0.5,1.0]:
			var sample := pad * Rig2D._pad_point(section,lane,maxf(spread,grip*0.81),grip,state.z)
			var nearest := INF
			for i in range(1,outline.size()):
				var p := Geometry2D.get_closest_point_to_segment(sample,outline[i-1],outline[i])
				nearest = minf(nearest,sample.distance_squared_to(p))
			var inside := Geometry2D.is_point_in_polygon(sample,outline)
			gap = minf(gap, -sqrt(nearest) if inside else sqrt(nearest))
	return gap


func _initialize() -> void:
	var w := GameWorld.new()
	w.rng.seed = 11
	var a := FighterGenerator.make(w, "M77", 74, 28, false, "BRA")
	var b := FighterGenerator.make(w, "M77", 74, 28, false, "USA")
	a.base = "boxe"
	b.base = "kickboxing"
	for mode in 2:
		if mode == 1:
			a.height_cm = 173
			b.height_cm = 192
			a.reach_cm = 170
			b.reach_cm = 204
			VisualIdentity.sync(a)
			VisualIdentity.sync(b)
		for k: String in FightEngine.STRIKES:
			var spec: Dictionary = FightEngine.STRIKES[k]
			if not FightStage2D.CONTACT.has(k) or not String(FightStage2D.CONTACT[k][0]).ends_with("a") or spec.zone != "head" or k == "jab_ombro":
				continue
			for side in 2:
				var hz: int = 30 if side == mode else 60
				var dt := 1.0 / hz
				var stage := FightStage2D.new()
				stage.setup(w, a, b)
				stage.intro = false
				stage.time_scale = AppSettings.FIGHT_MOTION[0]
				for i in roundi(hz * 0.42):
					stage._process(dt)
				stage.add_beat({"r":1,"t":12.3,"type":"golpe","side":side,"pos":"solto","g":"","top":-1,"cage":false,"dist":1,"k":k,"z":"head","hit":true,"dmg":0.75})
				var found := false
				for i in hz * 2:
					stage._process(dt)
					if stage._act.is_empty():
						break
					if absf(float(stage._act.p) - FightStage2D._contact_time(k)) < 0.0001:
						var ra: Rig2D = stage.rigs[side]
						var rd: Rig2D = stage.rigs[1-side]
						var ja := ra.joints(0,0,1)
						var jd := rd.joints(0,0,1)
						var hand := (ra.lead() if String(FightStage2D.CONTACT[k][0]).begins_with("L") else ra.rear())+"a"
						var wr: Vector2 = ja[hand+"_wr"]
						var el: Vector2 = ja[hand+"_el"]
						var state := ra.hand_near if hand == "na" else ra.hand_far
						var tip := wr + (wr - el).normalized() * float(ja.U) * ra.hand_size * (0.544 - 0.035 * state.z)
						_check(state.z > 0.0 and state.x < 0.18, k + " punho no contato")
						_check(tip.is_equal_approx(stage._strike_tip(side, k)), k + " ponta da luva")
						var offset := (tip - Vector2(jd.head)) / float(jd.U)
						# Mantém os limites originais de penetração e afastamento,
						# agora medidos a partir da pele, que tem distância zero.
						var gap := _gap(ra,rd,ja,jd,hand,state)
						_check(gap > -0.36 and gap < 0.4 and offset.x * rd.dir > 0.0, "%s lado %d folga %.3f" % [k, side, gap])
						error += absf(gap)
						contacts += 1
						found = true
						if k == "direto":
							var fr := stage._frame(dt)
							var near := ra.hand_near
							var far := ra.hand_far
							stage._apply_frame(fr, {}, 0.0, true)
							_check(ra.hand_near == far and ra.hand_far == near, "espelho")
							stage._apply_frame(fr)
							_check(ra.hand_near == near and ra.hand_far == far, "reprise")
							fr.erase("hands")
							stage._apply_frame(fr)
							_check(ra.hand_near.z == 0.0 and ra.hand_far.z == 0.0, "reprise antiga")
						break
				_check(found, "contato ausente " + k)
				stage.free()
	_check(FightStage2D._contact_load({"hit": false, "def": "slip"}, 0.4, 0.4) == 0.0, "pressão no vazio")
	_check(contacts >= 148 and error < 0.12 * contacts, "erro médio de contato")
	print("Luvas · %d contatos · desvio médio %.4f raio · falhas %d" % [contacts, error / maxi(contacts, 1), failures])
	quit(1 if failures else 0)
