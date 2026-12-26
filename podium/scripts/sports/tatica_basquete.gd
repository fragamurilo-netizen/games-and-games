class_name TaticaBasquete
extends Tatica
## A cabeça do ataque no basquete. O armador sobe a bola para a cabeça do garrafão enquanto os companheiros correm para as
## vagas; ali o time joga: corta-luz, um contra um, corte ou bola rodando. Quem tem a bola compara, em pontos esperados, o
## arremesso de agora com o do companheiro livre e com o que a posse ainda pode dar. A exigência cai com o relógio de posse.

## Vagas (x para o lado, distância da cesta em direção ao meio): os dois cantos ficam sempre cheios, para a defesa não caber no garrafão.
const CANTO := Vector2(6.75, 0.35)
const ALA := Vector2(5.7, 5.0)
const TOPO := Vector2(0.9, 7.9)

var _vaga := {}                     # quem está em qual vaga
var _vaga_t := 0.0
var _troca_t := 3.0
var _dono_v: Mover = null
var _rota := Vector3.ZERO
var _rota_t := 0.0


func _bq() -> Basket:
	return jogo as Basket


func zera() -> void:
	super.zera()
	_vaga.clear()
	_vaga_t = 0.0
	_troca_t = 3.0


## No 3x3 não há subida de bola: depois de sair do arco o time já está no ataque, mesmo com a bola lá no topo.
func _fase(s: int) -> String:
	if _bq().half:
		return "arma" if _bq().clear_need else "ataca"
	return super._fase(s)


## Quanto do tempo de posse já passou (0 a 1).
func gasto(s: int) -> float:
	var g := _bq()
	return clampf(float(g.poss[s]) / (12.0 if g.half else 15.0), 0.0, 1.0)


## Pontos esperados de um arremesso de m saindo do ponto p com esse aperto. A conta é a mesma de Basket._shoot.
func vale(m: Mover, p: Vector3, pr: float, recebe := false) -> float:
	var g := _bq()
	var s := int(m.data["s"])
	var d := g.arc(p, s)
	if d > 8.6 or absf(p.z) > absf(g.goal_of(s).z) + 0.5:
		return 0.0
	var ouro := 1.0 if g.half else 2.0
	if d < 2.7:
		return (0.88 - 0.30 * pr + 0.10 * (g.skill(m) - 0.6)) * ouro
	var b := lerpf(0.60, 0.52, smoothstep(3.0, 7.0, d)) - 0.10 * maxf(0.0, d - 7.4)
	b *= 0.80 + 0.40 * g.skill(m)
	b -= 0.20 * pr + (0.10 if pr > 0.78 else 0.0)
	if recebe:
		b += 0.05
	return maxf(b, 0.02) * (ouro + 1.0 if d > 6.85 else ouro)


## O que o time exige agora para arremessar.
func pede(s: int) -> float:
	var k := gasto(s)
	var alto := 1.86 if not jogo.kind == "3x3" else 1.20
	return lerpf(alto, alto * 0.34, smoothstep(0.18, 0.95, k)) - (0.30 if modo == "contra" else 0.0)


func pensa(m: Mover) -> Dictionary:
	var g := _bq()
	var s := int(m.data["s"])
	var rng := g.rng
	if g.half and g.clear_need:
		# no 3x3 o rebote sai da pintura com um passe para quem já está atrás do arco; só leva driblando se ninguém abriu
		if g.own_t > 0.35:
			for c: Mover in g.M[s]:
				if c != m and g.arc(c.p, s) > 6.9 and g._lane(m, c.p) > 1.0 and g._pressure(c) < 0.55 and rng.randf() < 0.55:
					return {"acao": "passa", "alvo": c, "alto": false}
		return {"acao": "segue"}
	var pr := aperto(m)
	var d := g.arc(m.p, s)
	var quer := pede(s) * rng.randf_range(0.94, 1.08)
	var dirige := m.data.has("infiltra") or modo == "contra"
	var gol := g.goal_of(s)
	var indo := m.v.dot(((gol - m.p) * Vector3(1, 0, 1)).normalized())
	var meu := vale(m, m.p, g._pressure(m), g.own_t < 1.2 and m.v.length() < 2.4)
	var aro := g._lane(m, gol)          # caminho até a cesta
	# perto e com caminho: termina a jogada
	if d < 4.2 and (indo > 2.4 and aro > 0.75 or d < 2.5):
		var fecha := 0.0
		for o: Mover in g.M[1 - s]:
			if g.arc(o.p, s) < d and o.dist(m.p) < 2.0:
				fecha += 1.0
		if fecha < 1.5 or gasto(s) > 0.7 or d < 1.8:
			return {"acao": "chuta"}
	elif g.own_t > 0.16 and meu >= quer and m.v.length() < 4.6:
		return {"acao": "chuta"}
	var o := opcao(m)
	var alvo: Mover = o[0]
	if alvo != null:
		var dele := float(o[1])
		var linha := float(o[2])
		if modo == "arma":
			# na subida só solta a bola para quem já correu livre na frente ou para fugir da pressão
			var ganho := g.prog(s, alvo.p) - g.prog(s, m.p)
			if ganho > 0.13 and linha > 1.7 and g._pressure(alvo) < 0.4 and rng.randf() < 0.5:
				return {"acao": "passa", "alvo": alvo, "alto": m.dist(alvo.p) > 9.0}
			if pr > 0.72 and linha > 1.0 and g.own_t > 0.7 and rng.randf() < 0.35:
				return {"acao": "passa", "alvo": alvo, "alto": false}
			if pr > 0.66 and rng.randf() < 0.45 * g.skill(m):
				return {"acao": "finta"}
			return {"acao": "segue"}
		if not m.data.has("solta"):
			m.data["solta"] = rng.randf_range(0.7, 1.7) if not g.half else rng.randf_range(0.45, 1.15)
		if dirige:
			# infiltrou e a ajuda veio: solta para quem ficou livre
			var ajuda := 0
			for r: Mover in g.M[1 - s]:
				if r.dist(m.p) < 2.3:
					ajuda += 1
			if linha > 0.85 and dele > meu + 0.18 and (ajuda >= 2 or aro < 0.8) and rng.randf() < 0.75:
				return {"acao": "passa", "alvo": alvo, "alto": linha < 1.1 and rng.randf() < 0.4}
		else:
			var espera := _esperando(m, s)
			if linha > 0.95 and dele > maxf(meu, quer * 0.90) + 0.10 and rng.randf() < 0.85:
				return {"acao": "passa", "alvo": alvo, "alto": false}
			if not espera and g.own_t > float(m.data["solta"]) * (1.0 - 0.5 * pr) and linha > 0.95 and rng.randf() < 0.75:
				m.data.erase("solta")
				return {"acao": "passa", "alvo": alvo, "alto": linha < 1.15 and rng.randf() < 0.3}
			if pr > 0.85 and g.own_t > 1.0 and linha > 0.8 and rng.randf() < 0.4:
				return {"acao": "passa", "alvo": alvo, "alto": rng.randf() < 0.5}
	if modo == "ataca" and not dirige:
		if _esperando(m, s):
			return {"acao": "segue"}
		# vai para cima: com espaço, no um contra um ou quando o tempo aperta
		var sozinho: bool = str((g.play[s] as Dictionary).get("k", "")) == "iso"
		var vontade := 0.05 + 0.24 * smoothstep(1.0, 2.0, aro) + 0.35 * smoothstep(0.45, 0.85, gasto(s)) + (0.40 if sozinho and g.own_t > 0.9 else 0.0)
		if d < 9.4 and rng.randf() < vontade * lerpf(0.6, 1.15, g.skill(m)):
			m.data["infiltra"] = rng.randf_range(1.5, 2.2)
			_rota_t = 0.0
			if pr > 0.35 and rng.randf() < g.drib + 0.25 * g.skill(m):
				return {"acao": "finta"}
	elif dirige and pr > 0.72 and indo < 2.0 and rng.randf() < g.drib * g.skill(m):
		return {"acao": "finta"}
	return {"acao": "segue"}


## O armador espera o corta-luz chegar em vez de se livrar da bola.
func _esperando(m: Mover, s: int) -> bool:
	var g := _bq()
	var pl: Dictionary = g.play[s]
	if str(pl.get("k", "")) != "pick" or float(pl.get("t", 9.0)) > 3.2 or g.arc(m.p, s) < 5.0:
		return false
	return gasto(s) < 0.8


## Melhor companheiro: [quem, pontos esperados dele descontado o risco do passe, caminho livre em metros].
func opcao(m: Mover) -> Array:
	var g := _bq()
	var s := int(m.data["s"])
	var best: Mover = null
	var bn := -1e9
	var bv := 0.0
	var bl := 0.0
	for o: Mover in g.M[s]:
		if o == m or float(o.data.get("stun", 0.0)) > 0.20 or o.busy():
			continue
		var d := m.dist(o.p)
		if d < 1.8 or d > 15.0:
			continue
		var fim := o.p + o.v * minf(0.60, d / float(g.C["passe"])) * 0.75
		var linha := g._lane(m, fim)
		var pr := g._pressure(o)
		var v := vale(o, fim, pr, true)
		if g.arc(fim, s) < 3.4 and float(o.data["run"]) > 0.1:
			v += 0.25                       # cortando de frente para o aro
		var risco := clampf((1.35 - linha) / 1.35, 0.0, 1.0) * 0.75 + smoothstep(9.0, 15.0, d) * 0.25
		var n := v * (1.0 - risco) - risco * 0.8
		if modo == "arma":
			n = (g.prog(s, fim) - g.prog(s, m.p)) * 4.0 - risco * 1.6 + (1.0 - pr) * 0.6
		else:
			if o == veio:
				n -= 0.22                    # não fica no vai e volta com o mesmo
			if _sentido != 0.0 and signf(o.p.x - m.p.x) == _sentido:
				n += 0.10                    # a bola roda no mesmo sentido até achar a brecha
			n += g.rng.randf() * 0.16
		if n > bn:
			bn = n
			best = o
			bl = linha
			bv = v * (1.0 - risco)
	return [best, bv, bl]


## Na subida da bola a defesa volta e se arma; o bote fica para a meia quadra.
func hora_do_bote(m: Mover, dt: float) -> void:
	if modo == "arma" and not _bq().half and jogo.own != null and m.dist(jogo.own.p) > 1.3:
		m.data["bote"] = maxf(0.0, float(m.data.get("bote", 0.0)) - dt)
		return
	super.hora_do_bote(m, dt)


func rumo(m: Mover, dt: float) -> Array:
	var g := _bq()
	var s := int(m.data["s"])
	var gol := g.goal_of(s)
	var back := -g.dz(s)
	var run := float(g.C["run"])
	var sprint := float(g.C["sprint"])
	if m.data.has("infiltra"):
		m.data["infiltra"] = float(m.data["infiltra"]) - dt
		if float(m.data["infiltra"]) <= 0.0 or g.arc(m.p, s) < 1.4:
			m.data.erase("infiltra")
			m.data.erase("volta")
	if modo == "contra" or m.data.has("infiltra"):
		return [_caminho(m, s, gol, dt), lerpf(run, sprint, 0.86 if modo == "contra" or g.arc(m.p, s) > 3.0 else 0.6)]
	if modo == "arma":
		# sobe a bola pelo corredor do meio; marcador na frente faz mudar de lado
		var alvo := Vector3(clampf(m.p.x * 0.55, -2.8, 2.8), 0, gol.z + back * 7.9)
		var frente := ((alvo - m.p) * Vector3(1, 0, 1)).normalized()
		var perto := 99.0
		var desvio := 0.0
		for o: Mover in g.M[1 - s]:
			var v := (o.p - m.p) * Vector3(1, 0, 1)
			var l := v.length()
			if l < 3.4 and l > 0.01 and v.dot(frente) / l > 0.3 and l < perto:
				perto = l
				desvio = -signf(v.dot(frente.cross(Vector3.UP)) + 0.001)
				# perto da lateral a saída é sempre para o meio
				if absf(m.p.x) > 3.2:
					desvio = -signf(m.p.x) * signf(frente.cross(Vector3.UP).x)
		if m.dist(alvo) < 0.7:
			return [alvo, 1.2]
		var dir := (frente + frente.cross(Vector3.UP) * desvio * smoothstep(3.4, 1.4, perto) * 0.95).normalized()
		return [m.p + dir * 3.0, lerpf(run * 0.86, run * 1.16, smoothstep(2.0, 4.5, perto))]
	# corta-luz armado: passa raspando no ombro de quem bloqueia e ataca o aro
	var alto: Mover = g.M[s][int(g.C["n"]) - 1]
	if alto != m and float(alto.data["scr"]) > 0.05 and alto.dist(m.p) < 3.6 and g.arc(m.p, s) > 4.5:
		var lado := signf(alto.p.x - m.p.x)
		m.data["infiltra"] = 2.1
		m.data["volta"] = [alto.p + Vector3(lado * 0.85, 0, -back * 0.15), t]
		return [(m.data["volta"] as Array)[0], sprint * 0.9]
	return _posicional(m, s, gol, 9.0)


## Rumo da infiltração: contorna o corta-luz, se houver, e escolhe entre cinco saídas a que deixa mais defesa para trás.
func _caminho(m: Mover, s: int, gol: Vector3, dt: float) -> Vector3:
	var g := _bq()
	if m.data.has("volta"):
		var w: Array = m.data["volta"]
		var p: Vector3 = w[0]
		if m.dist(p) > 0.75 and t - float(w[1]) < 0.9:
			return m.p + ((p - m.p) * Vector3(1, 0, 1)).normalized() * 3.0
		m.data.erase("volta")
		_rota_t = 0.0
	_rota_t -= dt
	if _rota_t <= 0.0 or _rota == Vector3.ZERO:
		_rota_t = 0.22
		var reto := ((gol - m.p) * Vector3(1, 0, 1)).normalized()
		var nota := -1e9
		for a: float in [-1.0, -0.5, 0.0, 0.5, 1.0]:
			var d := reto.rotated(Vector3.UP, a)
			var fim := m.p + d * minf(2.4, m.dist(gol))
			if absf(fim.x) > g.HW - 0.6 or absf(fim.z) > absf(gol.z) + 0.35:
				continue
			var folga := minf(g._lane(m, fim), 1.8)
			var n := folga * 1.1 - absf(a) * 0.55 + (0.25 if _rota != Vector3.ZERO and d.dot(_rota) > 0.9 else 0.0)
			if n > nota:
				nota = n
				_rota = d
	return m.p + _rota * 3.0


# ------------------------------------------------------------------ quem está sem a bola

## Espaçamento: cantos cheios, uma ala (ou a cabeça do garrafão) do lado contrário e o pivô embaixo do aro no lado fraco. Quem
## passou pode cortar; de tempos em tempos o lado fraco troca de lugar para o marcador não descansar. Desde a defesa: enquanto
## o armador sobe a bola, os outros já correm para as vagas.
func espaco(s: int, dt: float) -> void:
	var g := _bq()
	var dono := g.own
	var gol := g.goal_of(s)
	var back := -g.dz(s)
	var n := int(g.C["n"])
	var bx := dono.p.x
	var lado := signf(bx) if absf(bx) > 2.7 else 0.0
	var dentro: bool = dono.data.has("infiltra") or g.arc(dono.p, s) < 5.0
	var pivo: Mover = g.M[s][n - 1]
	if pivo == dono:
		pivo = g.M[s][n - 2]
	var gente: Array[Mover] = []
	for m: Mover in g.M[s]:
		if m == dono or m == g.ctl and s == 0 or m.busy() or float(m.data["stun"]) > 0.0 or float(m.data["scr"]) > 0.0:
			continue
		if float(m.data.get("vem", -1.0)) > g.t:
			_vaga.erase(m)
			continue                        # está indo armar o corta-luz
		if m == pivo:
			_pivo(m, s, gol, back, dentro)
			continue
		if float(m.data["run"]) > 0.25 and g.prog(s, m.p) > 0.45:
			# corte: por trás do marcador até o aro; no fim da corrida repõe uma vaga
			_anda(m, Vector3(signf(m.p.x) * 0.7, 0, gol.z + back * 1.0), true)
			_vaga.erase(m)
			continue
		gente.append(m)
	if gente.is_empty():
		return
	var fraco := -lado if lado != 0.0 else (1.0 if pivo.p.x < 0.0 else -1.0)
	var vagas: Array[Vector2] = []
	var jogada := str((g.play[s] as Dictionary).get("k", "")) if modo == "ataca" else ""
	if g.half:
		vagas = [Vector2(fraco * 6.2, 2.4), Vector2(-fraco * 6.2, 2.4)]
	elif jogada == "iso":
		# todos no lado fraco: um contra um com a quadra aberta
		var l := lado if lado != 0.0 else -fraco
		vagas = [Vector2(-l * CANTO.x, CANTO.y), Vector2(-l * ALA.x, ALA.y), Vector2(-l * 2.2, 8.2)]
	else:
		vagas = [Vector2(-CANTO.x, CANTO.y), CANTO]
		vagas.append(Vector2(fraco * ALA.x, ALA.y) if lado == 0.0 or dentro else Vector2(fraco * TOPO.x, TOPO.y))
		vagas.append(Vector2(-fraco * ALA.x, ALA.y))
	_vaga_t -= dt
	_troca_t -= dt
	var falta := false
	for m: Mover in gente:
		falta = falta or not _vaga.has(m)
	if _vaga_t <= 0.0 or falta or dono != _dono_v:
		_vaga_t = 0.6
		_dono_v = dono
		_reparte(gente, vagas, dono, gol, back)
	if _troca_t <= 0.0 and not dentro and gente.size() >= 2 and modo == "ataca":
		# lado fraco troca: um sobe do canto, o outro desce
		_troca_t = g.rng.randf_range(2.4, 4.2)
		var a := gente[g.rng.randi() % gente.size()]
		var b: Mover = null
		for m: Mover in gente:
			if m != a and signf(m.p.x) == signf(a.p.x) and (b == null or m.dist(a.p) < b.dist(a.p)):
				b = m
		if b != null and a.dist(b.p) < 6.5 and a.dist(b.p) > 3.0:
			var i: int = _vaga[a]
			_vaga[a] = _vaga[b]
			_vaga[b] = i
			_vaga_t = 2.2
	for m: Mover in gente:
		var v: Vector2 = vagas[mini(int(_vaga.get(m, 0)), vagas.size() - 1)]
		var to := Vector3(v.x, 0, gol.z + back * v.y)
		if modo == "ataca" and not dentro and m.dist(to) < 2.2 and g._pressure(m) > 0.55:
			# negado: finge que entra e volta para receber
			if fmod(g.t * 0.45 + float(m.data["ph"]), 1.0) < 0.28:
				to += (gol - to).normalized() * 1.9
		_anda(m, to, false)


## Distribui as vagas com o menor caminho somado; quem já está a caminho de uma fica com ela.
func _reparte(gente: Array[Mover], vagas: Array[Vector2], dono: Mover, gol: Vector3, back: float) -> void:
	var livres: Array[int] = []
	for i in vagas.size():
		livres.append(i)
	var custo := func(m: Mover, i: int) -> float:
		var p := Vector3(vagas[i].x, 0, gol.z + back * vagas[i].y)
		return m.dist(p) - (2.2 if int(_vaga.get(m, -1)) == i else 0.0) + maxf(0.0, 4.0 - dono.dist(p)) * 2.0 + (3.0 if i == 3 else 0.0)
	var melhor: Array = [1e9, {}]
	_tenta(gente, 0, livres, custo, 0.0, {}, melhor)
	_vaga = melhor[1]


func _tenta(gente: Array[Mover], k: int, livres: Array[int], custo: Callable, soma: float, posto: Dictionary, melhor: Array) -> void:
	if soma >= float(melhor[0]):
		return
	if k >= gente.size() or livres.is_empty():
		melhor[0] = soma
		melhor[1] = posto.duplicate()
		return
	for i: int in livres.duplicate():
		livres.erase(i)
		posto[gente[k]] = i
		_tenta(gente, k + 1, livres, custo, soma + float(custo.call(gente[k], i)), posto, melhor)
		posto.erase(gente[k])
		livres.append(i)
	livres.sort()


func _pivo(m: Mover, s: int, gol: Vector3, back: float, dentro: bool) -> void:
	var g := _bq()
	var bx := g.own.p.x
	var fraco := -signf(bx) if absf(bx) > 0.8 else signf(m.p.x + 0.01)
	if float(m.data["run"]) > 0.25 and g.prog(s, m.p) > 0.5:
		_anda(m, Vector3(gol.x + signf(m.p.x + 0.001) * 0.8, 0, gol.z + back * 1.1), true)
		return
	var alto := not dentro and modo == "ataca" and fmod(g.t * 0.12 + float(m.data["ph"]), 1.0) < 0.38
	_anda(m, Vector3(fraco * (1.6 if alto else 3.1), 0, gol.z + back * (4.9 if alto else 0.7)), false)


func _anda(m: Mover, to: Vector3, corta: bool) -> void:
	var g := _bq()
	var d := m.dist(to)
	var run := float(g.C["run"])
	var sprint := float(g.C["sprint"])
	var v := sprint * 0.88 if corta else lerpf(1.6, run, smoothstep(0.6, 4.0, d))
	if not corta and d > 6.0:
		# quem está atrás da jogada corre: no contra-ataque a toda, na subida da bola no ritmo dela
		v = lerpf(run, sprint * (0.97 if modo == "contra" else 0.88), smoothstep(6.0, 11.0, d))
	m.go(to, v)
	m.face = g.own.p
