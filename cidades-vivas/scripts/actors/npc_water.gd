class_name NpcWater
extends RefCounted
## Moradores no mar (cap. 12.5), para quem está na tela e "nadando no mar":
## · entram andando até a vaga escolhida; no raso ficam em pé e a espuma empurra;
## · quando uma onda grande vem quebrar perto, saem correndo para a areia e depois voltam;
## · no fundo boiam e a corrente leva; no retorno, quem sabe nada de lado (paralelo à praia) e
##   sai, quem não sabe nada contra, cansa e começa a se afogar (o salva-vidas vem, `BeachSafety`);
## · com bandeira vermelha (ou cansados) saem da água e encerram o banho.
## Mexe só em `Person.pos`, `yaw` e `swim`; devolve a pose (ou "" quando não está no mar).

const SWIM_D := 1.15


static func _escape_side(oc: Ocean, x: float, z: float, shore: Vector3) -> Vector3:
	## Lado (paralelo à praia) que leva para fora da corrente de retorno.
	var side := Vector3(shore.z, 0, -shore.x)
	var a := oc.rip_mask(Vector2(x + side.x * 6.0, z + side.z * 6.0))
	var b := oc.rip_mask(Vector2(x - side.x * 6.0, z - side.z * 6.0))
	return side if a <= b else -side


static func update(p: Person, delta: float) -> String:
	var oc := Ocean.current
	if oc == null or p.state != Person.ACT or str(p.goal.get("act", "")) != "nadar":
		if not p.swim.is_empty() and not p.swim.get("rebocado", false):
			p.swim = {}
		return ""
	if p.swim.get("rebocado", false):
		return p.pose
	var cfg: Dictionary = oc.cfg.get("npc", {})
	var st := p.swim
	if st.is_empty():
		st = {"vaga": p.goal.get("pos", p.pos), "fadiga": 0.0, "fuga": 0.0, "afogando": false, "afog_t": 0.0,
			"sabe": float((p.id * 7919) % 100) / 100.0 < float(cfg.get("chance_sabe_sair", 0.6))}
		p.swim = st
	var x := p.pos.x
	var z := p.pos.z
	var col := oc.water_depth_at(x, z)
	var smp := oc._sample(x, z)
	var shore := Vector3(smp.z, 0, smp.w)
	if shore.length() < 0.1:
		shore = Vector3(0, 0, -1)
	shore = shore.normalized()
	var vaga: Vector3 = st["vaga"]
	var to_vaga := Vector3(vaga.x - x, 0, vaga.z - z)
	var bs := BeachSafety.current
	if not st.get("sair", false) and bs and bs.is_red():
		st["sair"] = true
		p.say(DB.line("salva_vidas_apito"), 3.0)
	var leaving: bool = st.get("sair", false) or float(st["fadiga"]) > 0.7
	var v := Vector3.ZERO
	var pose := "em_pe"
	if col > SWIM_D:
		pose = "nadando"
		v += oc.current_at(x, z)
		var rip := oc.rip_mask(Vector2(x, z))
		var side := _escape_side(oc, x, z, shore)
		var cur := oc.current_at(x, z)
		var against := cur.dot(shore) < -0.25       # a água puxa para o fundo aqui
		if st["afogando"]:
			v *= 0.6
			st["afog_t"] = float(st["afog_t"]) + delta
			if float(st["afog_t"]) > 30.0:
				# sem resgate: a série seguinte joga para o raso, exausto
				st["afogando"] = false
				st["fadiga"] = 0.75
				st["sabe"] = true
		elif rip > 0.35:
			if st["sabe"]:
				v += side * 0.9
			else:
				v += shore * 0.45      # nada contra, em pânico: gasta muito e quase não sai do lugar
				st["fadiga"] = float(st["fadiga"]) + delta / float(cfg.get("fadiga_retorno_s", 60.0))
				if float(st["fadiga"]) >= 1.0:
					st["afogando"] = true
					st["afog_t"] = 0.0
		elif leaving:
			# saindo: para a areia; se a água puxa para o fundo, na diagonal, saindo da corrente
			v += shore * 0.9 + (side * 0.7 if against and st["sabe"] else Vector3.ZERO)
		elif to_vaga.length() > float(cfg.get("longe_da_vaga_m", 7.0)):
			v += to_vaga.normalized() * 0.6
		if rip < 0.2:
			st["fadiga"] = maxf(float(st["fadiga"]) - delta / 200.0, 0.0)
	else:
		# a pé: areia ou raso
		var wading := col > 0.05
		var sea_p := p.pos - shore * 5.0
		if wading and float(st["fuga"]) <= 0.0 and not leaving:
			var w := oc.eval_wave(sea_p.x, sea_p.z)
			if float(w["zone"]) > 0.4 and oc.height_at(sea_p.x, sea_p.z) - oc.height_at(x, z) > float(cfg.get("fuga_onda_altura", 0.45)):
				st["fuga"] = 1.8
				if p.id % 3 == 0:
					p.say(DB.line("fuga_onda"), 2.0)
		if float(st["fuga"]) > 0.0:
			st["fuga"] = float(st["fuga"]) - delta
			v = shore * 3.4
			pose = "correr"
		elif leaving:
			if not wading:
				p.swim = {}
				p.act_until = Clock.minutes     # a simulação encerra o banho
				return "em_pe"
			v = shore * 1.2
			pose = "andar"
		elif to_vaga.length() > 0.6:
			v = to_vaga.normalized() * (1.2 if not wading else 0.8)
			pose = "andar"
		if wading:
			var push := oc.velocity_at(x, z) * 0.25
			v += Vector3(push.x, 0, push.z)
	p.pos += Vector3(v.x, 0, v.z) * delta
	p.pos.y = oc.terrain.height(p.pos.x, p.pos.z)
	if Vector2(v.x, v.z).length() > 0.15:
		var face := v if pose != "em_pe" else -shore
		p.yaw = lerp_angle(p.yaw, atan2(face.x, face.z), clampf(delta * 4.0, 0.0, 1.0))
	elif pose == "em_pe":
		p.yaw = lerp_angle(p.yaw, atan2(-shore.x, -shore.z), clampf(delta * 2.0, 0.0, 1.0))
	return pose
