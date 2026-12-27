class_name Interacao
extends RefCounted
## Gestos a dois, com a mão de um chegando ao corpo do outro: toque de mãos, mão no ombro de quem lamenta, mão estendida
## para quem caiu, conversa de dois colegas quando o jogo para. Só acontece com quem já está perto e à vontade (Vida); não tira ninguém do lugar da prova.

const ALCANCE := 1.55
const PROSA := 3.1                 # até onde dois colegas conversam sem chegar perto
## O que se fala dentro da quadra; quem ouve a legenda da boca lê sílabas de verdade.
const FALAS := ["vamos juntos agora", "fica comigo na marcação", "olha a segunda bola", "calma que a gente chega", "eu fecho o meio você abre", "boa essa foi boa",
	"na próxima eu passo antes", "cuidado com o contra-ataque", "respira e volta", "deixa que eu cubro", "eles estão cansados", "joga simples agora"]
const RESPOSTAS := ["fechado", "isso", "pode deixar", "tá bom vamos", "eu vi", "combinado", "boa"]

var pares: Array = []              # {a, b, tipo, t, dur, alto, bateu}
var _espera := 0.0
var _t := 0.0                      # tempo da prova, não o do relógio: a mesma semente dá os mesmos gestos


func step(times: Array, vivo: bool, rng: RandomNumberGenerator, dt: float) -> void:
	_t += dt
	for i in range(pares.size() - 1, -1, -1):
		if not _anda(pares[i], dt):
			_solta(pares[i])
			pares.remove_at(i)
	_espera -= dt
	if _espera > 0.0 or pares.size() >= 3:
		return
	_espera = 0.16
	for lado in times.size():
		for a: Mover in times[lado]:
			if not _pode(a):
				continue
			# rival ou colega no chão: quem está do lado estende a mão
			for l: Array in times:
				for b: Mover in l:
					if b != a and b.par == null and _caido(b) and a.dist(b.p) < ALCANCE and a.dist(b.p) > 0.45 and rng.randf() < (0.30 if l == times[lado] else 0.14):
						_abre(a, b, "ajuda", 1.5, false)
						return
			if vivo:
				continue
			for b: Mover in times[lado]:
				if b == a or not _pode(b):
					continue
				var d := a.dist(b.p)
				if d < 0.62 or d > ALCANCE:
					continue
				var triste := b.a.emo in ["lamento", "cabeca", "joelhos"]
				if triste and rng.randf() < 0.5:
					_abre(a, b, "ombro", 1.7, false)
					return
				if not triste and rng.randf() < 0.34:
					_abre(a, b, "toca", 1.0, rng.randf() < 0.45)
					return
	if vivo or rng.randf() > 0.30:
		return
	# com o jogo parado, dois colegas combinam a próxima jogada
	for p in pares:
		if p["tipo"] == "conversa":
			return
	for l: Array in times:
		for a: Mover in l:
			if not _pode(a) or a.v.length() > 0.9:
				continue
			for b: Mover in l:
				if b == a or not _pode(b) or b.v.length() > 0.9 or a.dist(b.p) > PROSA or a.dist(b.p) < 0.55:
					continue
				_abre(a, b, "conversa", rng.randf_range(2.6, 5.2), false)
				var c: Dictionary = pares[-1]
				c["fala"] = rng.randi() % FALAS.size()
				c["resp"] = rng.randi() % RESPOSTAS.size()
				c["vira"] = rng.randf_range(0.52, 0.70)       # em que altura da conversa o outro responde
				return


## Fim da prova no meio de um gesto: sem isto, os dois ficam presos um ao outro na memória.
func encerra() -> void:
	for p: Dictionary in pares:
		(p["a"] as Mover).par = null
		(p["b"] as Mover).par = null
	pares.clear()


func _pode(m: Mover) -> bool:
	return m.solto and m.par == null and m.v.length() < 0.9 and not m.a.held[0] and not m.a.held[1] and float(m.data.get("par_t", -99.0)) < _t - 4.0


func _caido(m: Mover) -> bool:
	return m.a.fallen() or m.a.mode == 0 and m.a.clip.begins_with("levantar")


func _abre(a: Mover, b: Mover, tipo: String, dur: float, alto: bool) -> void:
	a.par = b
	if tipo != "ajuda":
		b.par = a
	a.a.emote("explica" if tipo == "conversa" else "", 0.9)
	if tipo == "conversa":
		b.a.emote("escuta", 0.9)
	if tipo == "toca":
		b.a.emote("")
		b.a.feel("feliz", 0.55, 1.2)
		a.a.feel("feliz", 0.6, 1.2)
	a.a.glance_at(b.a, dur)
	b.a.glance_at(a.a, dur)
	pares.append({"a": a, "b": b, "tipo": tipo, "t": 0.0, "dur": dur, "alto": alto, "bateu": false})


func _solta(p: Dictionary) -> void:
	for k: String in ["a", "b"]:
		var m: Mover = p[k]
		if m.par != null and (m.par == p["a"] or m.par == p["b"]):
			m.par = null
		m.data["par_t"] = _t
		if not is_instance_valid(m.a):
			continue
		if p["tipo"] == "conversa":
			if m.a._emo_next in ["explica", "escuta"]:
				m.a.emote("")
		elif k == "a" or p["tipo"] == "toca":
			m.a.ik.erase("mao_d")


## Falso quando o gesto acabou ou um dos dois precisou sair.
func _anda(p: Dictionary, dt: float) -> bool:
	var a: Mover = p["a"]
	var b: Mover = p["b"]
	if not is_instance_valid(a.a) or not is_instance_valid(b.a):
		return false
	p["t"] = float(p["t"]) + dt
	var t: float = p["t"]
	var dur: float = p["dur"]
	var longe := (PROSA if p["tipo"] == "conversa" else ALCANCE) + 0.35
	if t >= dur or a.dist(b.p) > longe or a.busy() or not a.solto:
		return false
	var w := smoothstep(0.0, 0.26, t) * (1.0 - smoothstep(dur - 0.32, dur, t))
	match str(p["tipo"]):
		"conversa":
			if not b.solto or b.busy() or a.v.length() > 1.4 or b.v.length() > 1.4:
				return false
			if not p.has("disse") and t > 0.30:
				p["disse"] = true
				a.a.face.say(FALAS[int(p["fala"])])
			elif not p["bateu"] and t > dur * float(p["vira"]):
				# troca de papel: quem ouvia responde, quem falava concorda
				p["bateu"] = true
				a.a.emote("escuta", 0.8)
				b.a.emote("explica", 0.7)
				b.a.face.say(RESPOSTAS[int(p["resp"])])
				a.a.feel("feliz", 0.35, 1.0)
		"toca":
			if not b.solto or b.busy():
				return false
			var u := (a.a.hip_h + b.a.hip_h) * 0.5 / 0.95
			var meio := (a.a.global_position + b.a.global_position) * 0.5 + Vector3.UP * (1.66 if p["alto"] else 1.24) * u
			# abre o braço, bate, e a mão recua um pouco
			var bate := smoothstep(0.20, 0.38, t) - 0.45 * smoothstep(0.46, 0.66, t)
			for q: Array in [[a, b], [b, a]]:
				var m: Mover = q[0]
				var de := (meio - (q[0] as Mover).a.global_position)
				de.y = 0.0
				var alvo := meio - de.normalized() * lerpf(0.30, 0.012, clampf(bate, 0.0, 1.0)) + Vector3.UP * 0.05 * (1.0 - bate)
				var inv := m.a.global_transform.affine_inverse()
				m.a.ik["mao_d"] = {"pos": inv * alvo, "w": w, "polo": Vector3(-0.8, -0.6, -0.3), "dedos": Vector3(0.1, 1, 0.12) if p["alto"] else Vector3(0.25, 0.35, 1), "palma": Vector3(0, 0, 1) if p["alto"] else Vector3(0.7, 0.3, 0.4)}
			if bate > 0.95 and not p["bateu"]:
				p["bateu"] = true
				Sfx.em("soco", meio, 0.2, 1.9)
		"ombro":
			if b.busy():
				return false
			var om := b.a.bone_pos(Athlete.Bn.BRACO_E if _lado(a, b) else Athlete.Bn.BRACO_D) + Vector3.UP * 0.055
			var tap := 0.02 * maxf(0.0, sin(t * 11.0))
			a.a.ik["mao_d"] = {"pos": a.a.global_transform.affine_inverse() * (om + Vector3.UP * tap), "w": w, "polo": Vector3(-1, -0.5, -0.2), "dedos": Vector3(0.1, 0.1, 1), "palma": Vector3(0, -1, 0)}
		"ajuda":
			if not _caido(b):
				return false
			var ma := b.a.bone_pos(Athlete.Bn.MAO_E)
			var mb := b.a.bone_pos(Athlete.Bn.MAO_D)
			var o := a.a.global_position
			var mao := ma if ma.distance_to(o) < mb.distance_to(o) else mb
			mao.y = clampf(mao.y, a.a.global_position.y + 0.55, a.a.global_position.y + 1.05)
			a.a.ik["mao_d"] = {"pos": a.a.global_transform.affine_inverse() * mao, "w": w, "polo": Vector3(-0.7, 0.3, -0.8), "dedos": Vector3(0, -0.45, 1), "palma": Vector3(0.6, 0.5, 0)}
	return true


## O ombro de b que está do lado de a.
func _lado(a: Mover, b: Mover) -> bool:
	return b.a.bone_pos(Athlete.Bn.BRACO_E).distance_squared_to(a.a.global_position) < b.a.bone_pos(Athlete.Bn.BRACO_D).distance_squared_to(a.a.global_position)
