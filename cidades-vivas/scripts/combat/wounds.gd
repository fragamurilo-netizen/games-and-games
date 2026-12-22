class_name Wounds
extends RefCounted
## Dano no corpo de uma pessoa (GDD cap. 4.3): onde o tiro ou o golpe pegou, que ferimento
## ficou, quanto sangra, o que o ferimento atrapalha (braço erra a mira, perna manca, cabeça
## desmaia) e quando um membro se separa.
##
## O acerto é pelo esqueleto de verdade: a linha do tiro é testada contra cada osso grande (com a
## grossura do membro), então a bala pode passar entre as pernas ou entre o braço e o tronco.
## Cada ponto de corte (pescoço, ombro, cotovelo, pulso, quadril, joelho e tornozelo) tem
## integridade; o dano acumulado com poder de corte (calibre alto de perto, espingarda, facão,
## machado, explosão) separa a parte, que vira objeto físico (`Dismember`).
##
## Regra fixa: tudo passa pelo ActionGate. Crianças e adolescentes nunca são atingidos por arma,
## nunca sangram de forma persistente e nunca perdem membro.

const Bn = preload("res://scripts/actors/body/bones.gd")

## Pontos de corte (osso que sai junto com tudo o que vem depois dele) -> região da tabela.
const CUTS := {
	Bn.CABECA: "cabeca", Bn.BRACO_E: "braco", Bn.ANTEBRACO_E: "antebraco", Bn.MAO_E: "mao",
	Bn.BRACO_D: "braco", Bn.ANTEBRACO_D: "antebraco", Bn.MAO_D: "mao",
	Bn.COXA_E: "coxa", Bn.CANELA_E: "perna", Bn.PE_E: "pe",
	Bn.COXA_D: "coxa", Bn.CANELA_D: "perna", Bn.PE_D: "pe",
}

## Segmentos testados pelo tiro: osso -> [ponta (osso filho, ou -1 = ponta calculada), raio / altura]
const SEGS := {
	Bn.RAIZ: [Bn.COLUNA, 0.1], Bn.COLUNA: [Bn.PEITO, 0.095], Bn.PEITO: [Bn.PESCOCO, 0.105],
	Bn.PESCOCO: [Bn.CABECA, 0.034], Bn.CABECA: [-1, 0.064],
	Bn.OMBRO_E: [Bn.BRACO_E, 0.04], Bn.BRACO_E: [Bn.ANTEBRACO_E, 0.032], Bn.ANTEBRACO_E: [Bn.MAO_E, 0.027], Bn.MAO_E: [-1, 0.027],
	Bn.OMBRO_D: [Bn.BRACO_D, 0.04], Bn.BRACO_D: [Bn.ANTEBRACO_D, 0.032], Bn.ANTEBRACO_D: [Bn.MAO_D, 0.027], Bn.MAO_D: [-1, 0.027],
	Bn.COXA_E: [Bn.CANELA_E, 0.05], Bn.CANELA_E: [Bn.PE_E, 0.037], Bn.PE_E: [-1, 0.03],
	Bn.COXA_D: [Bn.CANELA_D, 0.05], Bn.CANELA_D: [Bn.PE_D, 0.037], Bn.PE_D: [-1, 0.03],
}

## Sangramento (pontos de vida por segundo) por tipo de ferimento, para cada 30 de dano.
const BLEED := {"perfuracao": 0.35, "corte": 0.45, "contusao": 0.02, "hematoma": 0.0, "fratura": 0.05,
	"queimadura": 0.04, "amputacao": 2.6, "explosao": 0.6}

var nb: Node3D                     # NpcBody (ou outro corpo com person, body e anim)
var integrity: Dictionary = {}     # osso de corte -> integridade restante
var wounds: Array = []             # {regiao, tipo, osso, dano, t}
var bleed := 0.0
var severed: Array = []            # ossos de corte já separados
var arm_hurt := 0.0                # 0..1
var leg_hurt := 0.0
var shock := 0.0
var killer_player := false
var _trail_d := 0.0
var _last_pos := Vector3.ZERO
var _pool: Node3D
var _t := 0.0


static func of(body: Node3D) -> Wounds:
	if body.has_meta("dano"):
		return body.get_meta("dano")
	var d := Wounds.new()
	d.nb = body
	d._last_pos = body.global_position
	var p = body.get("person")
	if p is Person and (p as Person).has_meta("membros_perdidos"):
		d.severed = ((p as Person).get_meta("membros_perdidos") as Array).duplicate()
	body.set_meta("dano", d)
	return d


## Ajustes do menu "Violência" (contida, realista, brutal).
static func violence() -> Dictionary:
	var v: Dictionary = DB.arms.get("violencia", {})
	var lvl := String(DB.cfg("violencia", v.get("padrao", "brutal")))
	return (v.get("niveis", {}) as Dictionary).get(lvl, {"sangue": 1.0, "desmembrar": true, "corte": 1.0, "decalques": 400})


# ------------------------------------------------------------------ onde pegou

static func _seg_points(sk: Skeleton3D, bone: int, H: float) -> Array:
	var xf := sk.global_transform * sk.get_bone_global_pose(bone)
	var a := xf.origin
	var spec: Array = SEGS[bone]
	var child: int = spec[0]
	var b: Vector3
	if child >= 0:
		b = (sk.global_transform * sk.get_bone_global_pose(child)).origin
	elif bone == Bn.CABECA:
		b = a + xf.basis.y.normalized() * 0.13 * H
	elif bone in [Bn.MAO_E, Bn.MAO_D]:
		var par := (sk.global_transform * sk.get_bone_global_pose(Bn.PARENTS[bone])).origin
		b = a + (a - par).normalized() * 0.095 * H
	else:
		b = a + xf.basis.z.normalized() * 0.13 * H
	return [a, b]


## Acha o osso que a linha `from` + `dir`·t (t até `max_t`) atravessa primeiro.
## Devolve {} se a linha passa sem tocar o corpo; senão {osso, regiao, ponto, t, frente}.
static func locate(sk: Skeleton3D, from: Vector3, dir: Vector3, max_t: float, H: float, skip: Array = []) -> Dictionary:
	var best := {}
	var best_t := max_t
	var cut_skip: Array = []
	for c: int in skip:
		cut_skip.append_array(subtree(c))
	for bone: int in SEGS:
		if bone in cut_skip:
			continue
		var pts := _seg_points(sk, bone, H)
		var r := float((SEGS[bone] as Array)[1]) * H
		var hit := _ray_capsule(from, dir, pts[0], pts[1], r)
		if hit >= 0.0 and hit < best_t:
			best_t = hit
			var p := from + dir * hit
			var ab: Vector3 = pts[1] - pts[0]
			var frac := clampf((p - pts[0]).dot(ab) / maxf(ab.length_squared(), 1e-6), 0.0, 1.0)
			var fwd := (sk.global_transform.basis * sk.get_bone_global_pose(Bn.PEITO).basis).z.normalized()
			var front := dir.dot(fwd) < 0.0
			best = {"osso": bone, "regiao": region_of(bone, frac, front), "ponto": p, "t": hit, "frente": front}
	return best


## Entrada de um raio numa cápsula (segmento a–b com raio r); -1 se não toca.
static func _ray_capsule(o: Vector3, d: Vector3, a: Vector3, b: Vector3, r: float) -> float:
	var ba := b - a
	var oa := o - a
	var baba := ba.dot(ba)
	var bard := ba.dot(d)
	var baoa := ba.dot(oa)
	var rdoa := d.dot(oa)
	var oaoa := oa.dot(oa)
	var A := baba - bard * bard
	var B := baba * rdoa - baoa * bard
	var C := baba * oaoa - baoa * baoa - r * r * baba
	var h := B * B - A * C
	if h >= 0.0 and A > 1e-9:
		var t := (-B - sqrt(h)) / A
		var y := baoa + t * bard
		if y > 0.0 and y < baba and t >= 0.0:
			return t
	# pontas (esferas)
	var best := -1.0
	for c: Vector3 in [a, b]:
		var oc := o - c
		var bb := oc.dot(d)
		var cc := oc.dot(oc) - r * r
		var hh := bb * bb - cc
		if hh >= 0.0:
			var t2 := -bb - sqrt(hh)
			if t2 >= 0.0 and (best < 0.0 or t2 < best):
				best = t2
	return best


static func region_of(bone: int, frac: float, front: bool) -> String:
	match bone:
		Bn.CABECA:
			return "cabeca"
		Bn.PESCOCO:
			return "pescoco"
		Bn.PEITO:
			return ("peito" if front else "costas") if frac < 0.8 else "pescoco"
		Bn.COLUNA:
			return "abdomen" if front else "costas"
		Bn.RAIZ:
			return "pelve" if frac < 0.6 else ("abdomen" if front else "costas")
		Bn.OMBRO_E, Bn.OMBRO_D:
			return "ombro"
		Bn.BRACO_E, Bn.BRACO_D:
			return "ombro" if frac < 0.15 else "braco"
		Bn.ANTEBRACO_E, Bn.ANTEBRACO_D:
			return "antebraco"
		Bn.MAO_E, Bn.MAO_D:
			return "mao"
		Bn.COXA_E, Bn.COXA_D:
			return "coxa"
		Bn.CANELA_E, Bn.CANELA_D:
			return "perna"
		Bn.PE_E, Bn.PE_D:
			return "pe"
	return "peito"


## Ponto de corte responsável por um osso atingido (o pescoço corta a cabeça, a mão tem o pulso,
## o ombro e o quadril não se separam do tronco por tiro: quem separa é o corte do braço/coxa).
static func cut_for(bone: int, frac := 0.5) -> int:
	match bone:
		Bn.PESCOCO, Bn.CABECA:
			return Bn.CABECA
		Bn.OMBRO_E:
			return Bn.BRACO_E
		Bn.OMBRO_D:
			return Bn.BRACO_D
	if bone in CUTS:
		return bone
	if bone >= Bn.DEDOS_E and bone < Bn.DEDOS_D:
		return Bn.MAO_E
	if bone >= Bn.DEDOS_D:
		return Bn.MAO_D
	return -1


## O osso e todos os que vêm depois dele.
static func subtree(bone: int) -> Array:
	var out: Array = [bone]
	var changed := true
	while changed:
		changed = false
		for i in Bn.PARENTS.size():
			if not i in out and int(Bn.PARENTS[i]) in out:
				out.append(i)
				changed = true
	return out


func is_severed(bone: int) -> bool:
	for c: int in severed:
		if bone in subtree(c):
			return true
	return false


# ------------------------------------------------------------------ aplicar

## Aplica um acerto. `hit` vem de `locate` (ou de um osso de ragdoll), `dmg` é o dano bruto do
## projétil ou golpe, `sever` o poder de corte, `kind` o tipo de ferimento (perfuracao, corte,
## contusao, explosao), `action` a ação do catálogo (tiro, golpe_arma, explosao...), `actor` o
## atacante (Player, Dictionary com idade ou null). Devolve o que aconteceu.
func apply(hit: Dictionary, dmg: float, sever: float, kind: String, action: String, actor: Variant, from: Vector3, dir: Vector3) -> Dictionary:
	var p: Person = nb.get("person")
	if p == null or not p.alive():
		return _apply_corpse(hit, dmg, sever, actor, dir)
	if not ActionGate.allows(action, actor, p):
		return {"bloqueado": true}
	var by_player := ActionGate.who(actor)["player"] as bool
	killer_player = killer_player or by_player
	var region := String(hit.get("regiao", "peito"))
	var reg: Dictionary = (DB.arms.get("regioes", {}) as Dictionary).get(region, {})
	var d := dmg * float(reg.get("dano", 1.0))
	var sim: SimWorld = nb.get("sim")
	var lethal_now := region == "cabeca" and d >= 38.0 or region == "pescoco" and d >= 60.0 or d >= 140.0
	# morte não é instantânea (GDD 4.3): ferido grave cai, sangra, rasteja e pede ajuda
	var downed := false
	if not lethal_now and p.health - d <= 0.0 and p.is_adult():
		d = maxf(p.health - 6.0, 0.0)
		downed = true
	var applied := sim.hurt(p, d, from, by_player, action) if d > 0.0 else 0.0
	if applied <= 0.0 and not downed:
		return {"bloqueado": d > 0.0}
	var gore_ok := ActionGate.allows("sangue_persistente", actor, p)
	var vio := violence()
	var res := {"regiao": region, "dano": applied, "morto": not p.alive()}
	wounds.append({"regiao": region, "tipo": kind, "osso": int(hit.get("osso", Bn.PEITO)), "dano": applied, "t": Clock.minutes})
	if gore_ok:
		bleed += float(BLEED.get(kind, 0.2)) * applied / 30.0 * (3.0 if region == "pescoco" else 1.0)
	match String(reg.get("efeito", "")):
		"mira":
			arm_hurt = minf(arm_hurt + applied / 40.0, 1.0)
		"manca":
			leg_hurt = minf(leg_hurt + applied / 40.0, 1.0)
		"desmaio":
			if p.alive() and applied > 12.0:
				downed = true
	# desmembramento (adulto, opção de violência ligada)
	var bone := int(hit.get("osso", -1))
	var cut := cut_for(bone)
	if cut >= 0 and sever > 0.0 and gore_ok and bool(vio.get("desmembrar", true)) \
			and ActionGate.allows("desmembrar", actor, p) and not is_severed(cut):
		var reg_c: Dictionary = (DB.arms.get("regioes", {}) as Dictionary).get(CUTS[cut], {})
		var left := float(integrity.get(cut, reg_c.get("integridade", 80)))
		left -= dmg * sever * float(vio.get("corte", 1.0))
		integrity[cut] = left
		if left <= 0.0:
			_sever(cut, dir * (2.0 + dmg * sever * 0.08) + Vector3.UP * 1.5, actor, from)
			res["separou"] = CUTS[cut]
	if p.alive() and downed:
		sim.wound_down(p)
	_react(region, p.alive())
	if gore_ok and GoreFx.current:
		var pt: Vector3 = hit.get("ponto", nb.global_position + Vector3.UP)
		GoreFx.current.spray(pt, dir, applied * float(vio.get("sangue", 1.0)), kind)
		if kind in ["perfuracao", "corte", "explosao"] and int(hit.get("osso", -1)) >= 0:
			GoreFx.current.wound(nb, int(hit["osso"]), pt, dir, kind)
	return res


## Corpo já morto: ainda recebe tiro e golpe (sangra, pode perder membro), mas não "morre de novo".
func _apply_corpse(hit: Dictionary, dmg: float, sever: float, actor: Variant, dir: Vector3) -> Dictionary:
	var p: Person = nb.get("person")
	if p == null or not ActionGate.allows("desmembrar", actor, p):
		return {"bloqueado": true}
	var vio := violence()
	var res := {"regiao": hit.get("regiao", ""), "dano": 0.0, "morto": true}
	var cut := cut_for(int(hit.get("osso", -1)))
	if cut >= 0 and sever > 0.0 and bool(vio.get("desmembrar", true)) and not is_severed(cut):
		var reg_c: Dictionary = (DB.arms.get("regioes", {}) as Dictionary).get(CUTS[cut], {})
		var left := float(integrity.get(cut, reg_c.get("integridade", 80))) - dmg * sever * float(vio.get("corte", 1.0))
		integrity[cut] = left
		if left <= 0.0:
			_sever(cut, dir * (2.0 + dmg * sever * 0.08) + Vector3.UP * 1.2, actor, Vector3.ZERO)
			res["separou"] = CUTS[cut]
	if GoreFx.current:
		var pt: Vector3 = hit.get("ponto", nb.global_position + Vector3.UP * 0.3)
		GoreFx.current.spray(pt, dir, dmg * 0.5 * float(vio.get("sangue", 1.0)), "perfuracao")
	return res


func _sever(cut: int, impulse: Vector3, actor: Variant, from: Vector3) -> void:
	severed.append(cut)
	var p: Person = nb.get("person")
	var keep: Array = p.get_meta("membros_perdidos", []) if p.has_meta("membros_perdidos") else []
	keep.append(cut)
	p.set_meta("membros_perdidos", keep)
	Dismember.cut(nb, cut, impulse)
	bleed += BLEED["amputacao"] * (2.5 if cut == Bn.CABECA else 1.0)
	shock = 1.0
	var sim: SimWorld = nb.get("sim")
	if p.alive():
		if cut == Bn.CABECA:
			sim.kill(p, ActionGate.who(actor)["player"] as bool)
		elif cut in [Bn.COXA_E, Bn.COXA_D, Bn.CANELA_E, Bn.CANELA_D, Bn.PE_E, Bn.PE_D]:
			leg_hurt = 1.0
			sim.wound_down(p)
		else:
			arm_hurt = 1.0
	if nb.has_method("on_severed"):
		nb.on_severed(cut, impulse)


func _react(region: String, alive: bool) -> void:
	var anim: HumanAnimator = nb.get("anim")
	if anim == null or not alive:
		return
	match region:
		"cabeca", "pescoco":
			anim.play_action("reacao_cabeca")
		"peito", "ombro":
			anim.play_action("reacao_peito")
		"abdomen", "pelve":
			anim.play_action("reacao_barriga")
		"costas":
			anim.play_action("reacao_costas")
		"braco", "antebraco", "mao":
			anim.play_action("reacao_braco")
		_:
			anim.play_action("reacao_perna")


# ------------------------------------------------------------------ tempo

## Sangra, deixa rastro e poça; quem sangra muito morre (o ferido grave pode ser socorrido antes).
func tick(delta: float) -> void:
	_t += delta
	var p: Person = nb.get("person")
	if p == null:
		return
	shock = maxf(shock - delta * 0.02, 0.0)
	if bleed <= 0.0:
		return
	if p.alive():
		p.health -= bleed * delta
		# ferimento pequeno coagula; amputação e pescoço não
		var grave: bool = p.goal.get("act", "") == "ferido_grave"
		if grave:
			bleed = maxf(bleed, 0.05)      # ferido grave sem socorro não para de sangrar
		var big := severed.size() > 0 or grave
		if not big:
			bleed = maxf(bleed - delta * 0.004 * (1.0 + 30.0 / maxf(bleed * 30.0, 1.0)), 0.0)
		if p.health <= 0.0:
			p.health = 0.0
			var sim: SimWorld = nb.get("sim")
			sim.kill(p, killer_player)
	else:
		bleed = maxf(bleed - delta * 0.03, 0.0)    # coração parado: só escorre
	if GoreFx.current == null:
		return
	var pos := nb.global_position
	var moved := (pos - _last_pos)
	moved.y = 0.0
	_trail_d += moved.length()
	_last_pos = pos
	if _trail_d > 0.55 and bleed > 0.05:
		_trail_d = 0.0
		GoreFx.current.drip(pos + Vector3(randf_range(-0.12, 0.12), 0, randf_range(-0.12, 0.12)), minf(bleed, 2.0))
	var down: bool = not p.alive() or p.goal.get("act", "") in ["ferido_grave", "nocaute", "caido_chao"]
	if down and moved.length() < 0.01:
		var c := pos
		var rd = nb.get("ragdoll")
		if rd and (rd as Ragdoll).active:
			c = (rd as Ragdoll).pelvis_position()
		if _pool == null or not is_instance_valid(_pool):
			_pool = GoreFx.current.pool(c)
		GoreFx.current.grow_pool(_pool, delta * bleed)
