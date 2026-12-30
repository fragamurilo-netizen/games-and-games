class_name Festa
extends RefCounted
## O fim da prova em cena, antes do resultado:
##   times: quem venceu corre para a roda, abraçado e pulando em volta do craque; quem perdeu desaba, e um colega consola;
##   individuais em pé: os rivais do pódio vão até o vencedor cumprimentar.
## Só mexe nos corpos depois que o resultado já está decidido.

const TIMES := ["team", "basket", "volley", "rugby", "flag"]
const SOLO := ["race_track", "field_jump", "field_throw", "race_pace", "race_run", "archery", "climb", "climb_speed", "laser_run", "obstacle", "lifting", "routine", "pentathlon", "combined", "gym_geral"]
const RODA := 3.2                  # segundos do plano que gira em volta da roda

var dur := 4.4                     # quanto a transmissão fica no ar
var roda := false
var centro := Vector3.ZERO
var raio := 1.0
var _g: Array = []                 # {a, ang, fase} na roda
var _vem: Array = []               # {a, de, ate} de quem chega para cumprimentar
var _giro := 0.0
var _dois: Array[Athlete] = []       # quem se cumprimenta no fim de um duelo
var _enc: Encontro
var _enc_solo: Encontro              # o cumprimento em andamento numa prova individual
var _corte := 0.0                  # quando a lente deixa os dois
var _outros: Array = []            # {a, b, tipo, lag, e}: quem se fala fora do centro da festa
var _vira := 0.0                   # para onde o vencedor olhava antes de se virar para o rival


func begin(s: Sport, w: Athlete) -> void:
	if w == null or not is_instance_valid(w):
		return
	var sc := str(s.ev.get("script", ""))
	if sc in TIMES and s is Duel and str(s.ev.get("kit", "")) != "polo":
		_times(s as Duel, w)
	elif sc in ["racket", "fencing", "fight", "grapple"] and s is Duel:
		_aperto(s as Duel, w, sc)
	elif sc in SOLO:
		_cumprimento(s, w)


func _em_campo(l: Array[Athlete]) -> Array[Athlete]:
	var o: Array[Athlete] = []
	for a in l:
		if is_instance_valid(a) and a.is_visible_in_tree() and str(a.info.get("tipo", "")) != "tecnico":
			o.append(a)
	return o


func _times(d: Duel, w: Athlete) -> void:
	if d.cup != null and d.stage not in ["f","b"]:
		# Uma vitória na última rodada também pode eliminar a seleção.
		# Mantém os atletas em campo para a reação ao resultado da chave.
		dur = 3.6
		for a: Athlete in _em_campo(d.home):
			if a != w:
				a.glance_at(w,1.5)
				a.feel("frustrado",0.50,1.6)
		return
	var venceu: bool = bool(d.log_txt[-1][1]) if not d.log_txt.is_empty() else true
	# a festa é do time do jogador quando ele ganhou o último jogo; se perdeu, é dele a tristeza e do rival a roda
	var a := _em_campo(d.home if venceu else d.away)
	var b := _em_campo(d.away if venceu else d.home)
	if a.size() < 2 or b.is_empty():
		return
	var campo := Vector2(float(d.get("HW")) if d.get("HW") != null else 7.0, float(d.get("HL")) if d.get("HL") != null else 12.0)
	var c := w.global_position
	c.x = clampf(c.x, -campo.x * 0.45, campo.x * 0.45)
	c.z = clampf(c.z, -campo.y * 0.55, campo.y * 0.55)
	if str(d.ev.get("script", "")) == "volley":
		c.z = signf(c.z if absf(c.z) > 0.5 else 1.0) * campo.y * 0.45      # longe da rede
	c.y = a[0].global_position.y if a[0].global_position.y < 0.5 else 0.0
	centro = c
	roda = true
	var estrela: Athlete = w if w in a else a[0]
	var volta: Array[Athlete] = []
	for q in a:
		if q != estrela:
			volta.append(q)
	if volta.size() < 4:
		volta.append(estrela)       # dupla ou trio: todos na roda, ninguém no meio
		estrela = null
	raio = maxf(0.44 if volta.size() <= 2 else 0.62, volta.size() * 0.60 / TAU)
	for i in volta.size():
		_g.append({"a": volta[i], "ang": TAU * i / volta.size(), "fase": 0.05 * (i % 3)})
	for e: Dictionary in _g:
		var q: Athlete = e["a"]
		_livra(q)
		q.play("parado", {"blend": 0.0})
		q.emote_seq([["pulinhos", 30.0, 0.95]], true)
		q.emo_t = float(e["fase"])
		q.feel("euforia", 0.95, 5.0)
	if estrela != null:
		_livra(estrela)
		estrela.global_position = centro
		estrela.play("parado", {"blend": 0.0})
		estrela.emote_seq([["bracos", 3.6], ["punho", 1.4], ["bracos", 2.4]], true)
		estrela.feel("euforia", 1.0, 5.0)
	_perdem(b)
	dur = 6.8


## Ombro caído, mão no joelho, agachado na linha. O capitão vai até quem está pior.
func _perdem(b: Array[Athlete]) -> void:
	var longe := (Vector3(-centro.x, 0, -centro.z).normalized() if Vector2(centro.x, centro.z).length() > 1.0 else Vector3(0, 0, -1))
	var lado := Vector3.UP.cross(longe).normalized()
	for i in b.size():
		var q := b[i]
		_livra(q)
		var k := float(i) - (b.size() - 1) * 0.5
		q.global_position = centro + longe * (5.2 + 1.7 * fposmod(i * 0.618, 1.0) + absf(k) * 0.35) + lado * (k * 1.45)
		q.global_position.y = centro.y
		q.rotation.y = fposmod(i * 2.4, TAU)
		q.play("parado", {"blend": 0.0})
		q.emote_seq([[["lamento", "joelhos", "cabeca", "quadril"][i % 4], 9.0]], true)
		q.feel("frustrado" if i % 3 > 0 else "triste", 0.8, 5.0)
	if b.size() > 1:
		var x := b[0]
		var y := b[1]
		y.global_position = x.global_position + Vector3(0.62, 0, 0.1)
		_olha(y, x.global_position)
		y.emote("")
		y.ik["mao_d"] = {"pos": Vector3(-0.10, x.height() * 0.80, 0.52), "w": 0.9, "polo": Vector3(-1, -0.4, -0.2), "dedos": Vector3(0, 0.1, 1), "palma": Vector3(0, -1, 0)}


func _livra(a: Athlete) -> void:
	a.emote_stop()
	a.stop_overlay()
	a.ik.clear()
	a.look = null
	a.rotation = Vector3(0, a.rotation.y, 0)


func _olha(a: Athlete, p: Vector3) -> void:
	var v := p - a.global_position
	if Vector2(v.x, v.z).length() > 0.05:
		a.global_rotation = Vector3(0, atan2(v.x, v.z), 0)


# ------------------------------------------------------------------ duelos

## Aperto de mão na rede ou no centro, abraço no ringue, reverência no judô. Depois a lente vai para quem venceu.
func _aperto(d: Duel, w: Athlete, sc: String) -> void:
	if d.home.size() != 1 or d.away.size() != 1:
		return
	var a := d.home[0]
	var b := d.away[0]
	if not is_instance_valid(a) or not is_instance_valid(b) or not a.is_visible_in_tree() or not b.is_visible_in_tree():
		return
	var modo := Encontro.escolhe(a.info, b.info, sc == "fight")
	if sc == "fight" and modo == "toque":
		modo = "abraco"
	elif sc == "grapple":
		modo = "reverencia" if str(d.ev["p"].get("tipo", "")) == "judo" else ("abraco" if modo == "abraco" else "aperto")
	elif sc in ["racket", "fencing"] and modo not in ["abraco", "reverencia"]:
		modo = "aperto"
	var y := w.global_position.y
	var c := Vector3(0, y, 0)
	var eixo := Vector3(0, 0, 1)
	var vao := Encontro.vao(modo, a, b) * 0.5
	if sc == "racket":
		var k := str(d.get("kind"))
		if k == "mesa":
			c = Vector3(1.55, y, 0)          # ao lado da mesa
		elif k == "squash":
			c = Vector3(0, y, 1.2)
	elif sc == "fencing":
		eixo = Vector3(1, 0, 0)
	else:
		eixo = Vector3(1, 0, 0)
	centro = c
	for i in 2:
		var q := a if i == 0 else b
		_livra(q)
		q.global_position = c + eixo * vao * (1.0 if i == 0 else -1.0)
		_olha(q, c)
		q.play("parado", {"blend": 0.0})
		q.feel("feliz" if q == w else "sereno", 0.6, 2.2)
	_enc = Encontro.new(w, b if w == a else a, modo)
	_dois = [a, b]
	_corte = _enc.dur + 0.05
	# a lente fica do lado do sol: rosto iluminado, não silhueta
	_giro = 1.0 if Vector3.UP.cross((a.global_position - b.global_position).normalized()).dot(_sol(d)) >= 0.0 else -1.0
	dur = _corte + 3.6


## Direção de onde vem a luz principal da cena, no plano do chão.
static func _sol(n: Node) -> Vector3:
	for l: Node in n.find_children("*", "DirectionalLight3D", true, false):
		var q := l as DirectionalLight3D
		if q.shadow_enabled and q.light_energy > 0.8:
			var v := q.global_basis.z
			return Vector3(v.x, 0, v.z).normalized()
	return Vector3(0.3, 0, 1)


# ------------------------------------------------------------------ provas individuais

## Os dois rivais do pódio vêm falar com quem venceu, um de cada vez, e cada dupla se cumprimenta do seu jeito. Os outros
## que ainda estão por perto falam entre si, consolam quem perdeu ou só olham o telão.
func _cumprimento(s: Sport, w: Athlete) -> void:
	if not w.can_react() and not w.reacting():
		return
	var fw := Vector3(w.global_basis.z.x, 0, w.global_basis.z.z).normalized()
	var lado := Vector3.UP.cross(fw)
	var n := 0
	var usados: Array[Athlete] = [w]
	for i in range(1, mini(6, s.results.size())):
		var a := s.athlete_of(s.index_of(s.results[i]["p"]))
		if a == null or a in usados or not is_instance_valid(a) or not a.is_visible_in_tree() or a.mode == 4 or a.fallen() or absf(a.global_position.y - w.global_position.y) > 0.25:
			continue
		if not a.can_react() and not a.reacting():
			continue
		var sg := -1.0 if n == 0 else 1.0
		var tipo := Encontro.escolhe(a.info, w.info, str(a.info.get("pais", "")) == str(w.info.get("pais", "")))
		var rumo := (lado * sg - fw * 0.10).normalized() if n == 0 else (lado * sg + fw * 0.16).normalized()
		var ate := w.global_position + rumo * Encontro.vao(tipo, a, w)
		_livra(a)
		var de := ate + rumo * (2.5 + n * 0.9) - fw * 0.7
		a.global_position = de
		_vem.append({"a": a, "de": de, "ate": ate, "w": w, "estado": 0, "lag": 0.0, "sg": sg, "tipo": tipo, "t": 0.0})
		usados.append(a)
		n += 1
		if n == 2:
			break
	if n > 0:
		_vira = w.global_rotation.y
		dur = 4.2 + 3.1 * n
		_giro = 1.0 if fw.dot(_sol(s)) >= -0.2 else -1.0
	# Quem não subiu ao pódio não fica parado de braços caídos: os que estão perto se falam.
	var resto: Array[Athlete] = []
	for a: Athlete in s.ath:
		if a not in usados and is_instance_valid(a) and a.is_visible_in_tree() and a.can_react() and not a.fallen() and a.global_position.distance_to(w.global_position) > 3.2:
			resto.append(a)
	for i in resto.size():
		var a := resto[i]
		var perto: Athlete = null
		for b: Athlete in resto:
			if b != a and b not in usados and a not in usados and a.global_position.distance_to(b.global_position) < 2.6 and absf(a.global_position.y - b.global_position.y) < 0.1:
				perto = b
				break
		if perto == null:
			continue
		usados.append(a)
		usados.append(perto)
		var consola := s.index_of(a.info) % 2 == 0
		var tipo := "consolo" if consola else Encontro.escolhe(a.info, perto.info)
		var v := a.global_position - perto.global_position
		v.y = 0.0
		var meio := (a.global_position + perto.global_position) * 0.5
		var eixo := v.normalized() if v.length() > 0.05 else lado
		var d := Encontro.vao(tipo, a, perto) * 0.5
		for q: Athlete in [a, perto]:
			_livra(q)
			q.play("parado", {"blend": 0.0})
			q.global_position = Vector3(meio.x, q.global_position.y, meio.z) + eixo * d * (1.0 if q == a else -1.0)
			Encontro.olha(q, meio)
		if consola:
			perto.global_rotation.y += 1.25          # quem perdeu olha para o lado; o colega chega de perfil
		_outros.append({"e": null, "a": a, "b": perto, "tipo": tipo, "lag": 0.4 + 1.1 * _outros.size()})


# ------------------------------------------------------------------ andamento

func step(t: float, dt: float) -> void:
	if not _dois.is_empty() and _enc != null and not _enc.passo(dt):
		_enc = null
	for o: Dictionary in _outros:
		if o["lag"] > 0.0:
			o["lag"] -= dt
			if o["lag"] <= 0.0 and is_instance_valid(o["a"]) and is_instance_valid(o["b"]):
				o["e"] = Encontro.new(o["a"], o["b"], o["tipo"])
		elif o["e"] != null and not (o["e"] as Encontro).passo(dt):
			o["e"] = null
	if roda:
		_giro += dt * 0.42
		var n := _g.size()
		for i in n:
			var e: Dictionary = _g[i]
			var a: Athlete = e["a"]
			if not is_instance_valid(a):
				continue
			var ang := float(e["ang"]) + _giro
			var p := centro + Vector3(sin(ang), 0, cos(ang)) * raio
			a.global_position = Vector3(p.x, centro.y, p.z)
			_olha(a, centro)
			# braço por cima do ombro de cada vizinho
			for sd in 2:
				var viz: Athlete = _g[(i + (n - 1 if sd == 0 else 1)) % n]["a"] if n > 2 else (_g[1 - i]["a"] as Athlete)
				if not is_instance_valid(viz) or a.held[sd]:
					continue
				var alvo := viz.bone_pos(Athlete.Bn.BRACO_E if sd == 1 else Athlete.Bn.BRACO_D).lerp(viz.bone_pos(Athlete.Bn.PEITO), 0.35)
				alvo += (viz.global_position - centro).normalized() * 0.13 + Vector3.UP * 0.05
				var q := a.global_transform.affine_inverse() * alvo
				var sg := 1.0 if sd == 0 else -1.0
				a.ik["mao_e" if sd == 0 else "mao_d"] = {"pos": q, "w": smoothstep(0.0, 0.25, t), "polo": Vector3(sg, -0.35, -0.5), "dedos": Vector3(sg, -0.15, 0.3), "palma": Vector3(0, -0.5, 1)}
	_chegadas(dt)


## Um rival por vez: anda, o vencedor o vê chegar e se vira, os dois se cumprimentam e o rival abre espaço aplaudindo.
func _chegadas(dt: float) -> void:
	for k in _vem.size():
		var e: Dictionary = _vem[k]
		var a: Athlete = e["a"]
		var w: Athlete = e["w"]
		if not is_instance_valid(a) or not is_instance_valid(w):
			continue
		var de: Vector3 = e["de"]
		var ate: Vector3 = e["ate"]
		var L := maxf(0.1, de.distance_to(ate))
		match int(e["estado"]):
			0:
				# o segundo espera o primeiro terminar, já a caminho, mais devagar
				var vez := k == 0 or int(_vem[k - 1]["estado"]) >= 2
				var teto := L if vez else L - 1.25
				var x := minf(teto, float(e["t"]) + dt * (1.55 if vez else 1.15))
				var v := (x - float(e["t"])) / maxf(dt, 0.0001)
				e["t"] = x
				a.global_position = de.lerp(ate, x / L)
				_olha(a, ate if x < L - 0.4 else w.global_position)
				if v > 0.2:
					a.run_at(clampf(v, 0.9, 1.55))
				elif a.mode == 3:
					a.play("parado", {"blend": 0.25})
					a.emote_seq([["aplauso", 1.6, 0.9], ["", 1.0]], true)
				if L - x < 1.15 and vez:
					if not e.has("viu"):
						e["viu"] = true
						w.emote("")
						w.glance_at(a, 1.4)
						w.feel("surpresa", 0.35, 0.5)
						a.feel("feliz", 0.7, 2.4)
					var alvo := a.global_position - w.global_position
					w.global_rotation = Vector3(0, lerp_angle(w.global_rotation.y, atan2(alvo.x, alvo.z), 1.0 - exp(-dt * 5.0)), 0)
				if x >= L - 0.001:
					e["estado"] = 1
					a.play("parado", {"blend": 0.22})
					_olha(a, w.global_position)
					_olha(w, a.global_position)
					w.play("parado", {"blend": 0.2})
					_enc_solo = Encontro.new(a, w, str(e["tipo"]))
			1:
				if _enc_solo == null or not _enc_solo.passo(dt):
					_enc_solo = null
					e["estado"] = 2
					e["t"] = 0.0
					a.emote_seq([["aplauso", 2.4, 0.9], ["quadril", 2.2], ["aplauso", 2.0, 0.8]], true)
					w.feel("feliz", 0.8, 2.0)
					if k == _vem.size() - 1:
						w.celebrate(1, 8, 0.4)
			2:
				# dá um passo atrás e deixa o vencedor sozinho no quadro
				e["t"] = float(e["t"]) + dt
				var u := smoothstep(0.0, 0.9, float(e["t"]))
				a.global_position = ate.lerp(ate + (ate - w.global_position).normalized() * 0.85, u)
				if k == _vem.size() - 1:
					w.global_rotation = Vector3(0, lerp_angle(w.global_rotation.y, _vira, 1.0 - exp(-dt * 3.2)), 0)


## Plano que gira em volta da roda, com quem perdeu ao fundo. Falso: vale o plano comum do vencedor.
func camera(cam: TvCam, t: float, dt: float) -> bool:
	if not _dois.is_empty():
		if t >= _corte:
			return false
		var lado := Vector3.UP.cross((_dois[0].global_position - _dois[1].global_position).normalized()) * _giro
		var k := smoothstep(0.0, 1.0, t / _corte)
		var foco := centro + Vector3.UP * 1.28
		var p0 := foco + lado.rotated(Vector3.UP, lerpf(-0.42, -0.12, k)) * lerpf(3.3, 2.8, k) + Vector3.UP * 0.16
		cam.foco = p0.distance_to(foco)
		cam.abertura = 1.3
		cam.mao = 1.2
		cam.place(p0, foco, 33.0, dt)
		return true
	if _dupla(cam, dt):
		return true
	if not roda or t >= RODA:
		return false
	var u := t / RODA
	var longe := Vector3(-centro.x, 0, -centro.z).normalized() if Vector2(centro.x, centro.z).length() > 1.0 else Vector3(0, 0, -1)
	var ang := lerpf(-0.62, 0.34, smoothstep(0.0, 1.0, u)) if not Hud.calm else 0.0
	var alvo := centro + Vector3.UP * 1.22
	var p := alvo - longe.rotated(Vector3.UP, ang) * (raio + lerpf(4.1, 3.3, u)) + Vector3.UP * lerpf(1.25, 0.25, u)
	cam.foco = p.distance_to(alvo)
	cam.abertura = 1.0
	cam.mao = 0.0 if Hud.calm else 2.4
	cam.place(p, alvo, 38.0, dt)
	return true


## Enquanto alguém cumprimenta o vencedor, a lente mostra os dois de perfil, do lado da luz.
func _dupla(cam: TvCam, dt: float) -> bool:
	for e: Dictionary in _vem:
		if not e.has("viu") or int(e["estado"]) == 2 and float(e["t"]) > 0.35:
			continue
		var a: Athlete = e["a"]
		var w: Athlete = e["w"]
		if not is_instance_valid(a) or not is_instance_valid(w):
			return false
		e["plano"] = float(e.get("plano", 0.0)) + dt
		var k := smoothstep(0.0, 1.0, float(e["plano"]) / 3.4)
		var eixo := (e["ate"] as Vector3) - w.global_position
		eixo = Vector3(eixo.x, 0, eixo.z).normalized()
		var fw := Vector3(sin(_vira), 0, cos(_vira)) * _giro
		var foco := (w.global_position + (e["ate"] as Vector3)) * 0.5 + Vector3.UP * 1.30 * (a.hip_h + w.hip_h) * 0.5 / 0.95
		var lado := Vector3.UP.cross(eixo)
		if lado.dot(fw) < 0.0:
			lado = -lado
		# de três quartos, por trás de quem chega: o rosto do vencedor é o assunto
		var p := foco + (lado + eixo * lerpf(0.42, 0.24, k)).normalized() * lerpf(3.3, 2.75, k) + Vector3.UP * 0.10
		cam.foco = p.distance_to(foco)
		cam.abertura = 1.3
		cam.mao = 0.0 if Hud.calm else 1.3
		cam.place(p, foco, 34.0, dt)
		return true
	return false


## Terminou o plano conjunto? Aí a lente passa ao vencedor.
func conjunto() -> bool:
	return roda or not _dois.is_empty()


## A roda se abre para o plano do craque: os braços descem e cada um comemora do seu jeito.
func abre(w: Athlete) -> void:
	if not _dois.is_empty():
		var outro := _dois[0] if _dois[1] == w else _dois[1]
		if _enc != null:
			_enc.solta()
			_enc = null
		_dois.clear()
		if is_instance_valid(outro):
			outro.global_position -= outro.global_basis.z * 1.7
			outro.emote_seq([["quadril", 2.4], ["lamento", 3.0]], true)
		w.celebrate(1, 2, 0.5)
		return
	if not roda:
		return
	roda = false
	var fw := Vector3(w.global_basis.z.x, 0, w.global_basis.z.z).normalized()
	for i in _g.size():
		var a: Athlete = _g[i]["a"]
		if not is_instance_valid(a):
			continue
		a.ik.clear()
		if a == w:
			w.emote_seq([["bracos", 2.0], ["aceno", 2.4], ["aplauso", 2.0]], true)
			continue
		# ficam atrás e dos lados: ninguém entre a lente e o craque
		var k := float(i) - (_g.size() - 1) * 0.5
		a.global_position = w.global_position - fw * (1.15 + 0.5 * fposmod(i * 0.618, 1.0)) + Vector3.UP.cross(fw) * k * 0.72
		_olha(a, w.global_position + fw * 1.5)
		a.emote_seq([[["aplauso", "bracos", "punho", "pulinhos"][i % 4], 2.6], ["aplauso", 2.2]], true)
