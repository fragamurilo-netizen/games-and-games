class_name Tatica
extends RefCounted
## A cabeça do time nos esportes coletivos. Antes todo mundo com a bola corria para o gol e o marcador dava um bote por
## segundo; o jogo virava um vai e vem. Aqui a posse tem fases, como num jogo de verdade:
##  * contra: recuperou com a defesa aberta, acelera;
##  * arma: ainda longe, toca com calma, vira o jogo, convida o adversário a sair;
##  * ataca: no campo de ataque. Nos esportes de ataque armado (PERFIL.pac > 0) espera a chance boa ou o relógio.
## Vale para os robôs dos dois times e para o robô que joga no lugar da pessoa (TeamSport._bot).

## pac: segundos de ataque até aceitar qualquer finalização. minp: passes que o time costuma trocar antes disso.
## solta: quanto segura a bola sem aperto. bote: intervalo entre as tentativas de roubo. cerca e longe: distância do marcador
## perto e longe da área. sobe: a partir de onde (0 a 1) a defesa sai no portador. conduz: velocidade com a cabeça erguida.
## rouba: quanto do bote dá certo. ideal: distância de um passe comum. arma: até onde vai a armação.
const PERFIL := {
	"futebol": {"rouba": 0.44, "pac": 0.0, "minp": 0, "solta": [0.9, 2.1], "bote": [2.0, 3.5], "cerca": 1.6, "longe": 3.2, "sobe": 0.0, "conduz": 3.9, "ideal": 14.0, "arma": 0.55, "campo": 7.0},
	"futsal": {"rouba": 0.42, "pac": 3.4, "minp": 2, "solta": [0.8, 1.8], "bote": [1.5, 2.6], "cerca": 1.4, "longe": 2.3, "sobe": 0.0, "conduz": 2.9, "ideal": 8.0, "arma": 0.52, "campo": 4.0},
	"areia": {"rouba": 0.45, "pac": 3.0, "minp": 2, "solta": [0.5, 1.2], "bote": [1.6, 2.8], "cerca": 1.5, "longe": 2.6, "sobe": 0.0, "conduz": 2.6, "ideal": 8.5, "arma": 0.50, "campo": 4.0},
	"hoquei": {"rouba": 0.50, "pac": 0.0, "minp": 0, "solta": [1.0, 2.2], "bote": [1.6, 2.8], "cerca": 1.6, "longe": 3.0, "sobe": 0.0, "conduz": 3.8, "ideal": 13.0, "arma": 0.58, "campo": 6.5},
	"handebol": {"rouba": 0.55, "pac": 9.0, "minp": 7, "solta": [0.30, 0.75], "bote": [2.6, 4.2], "cerca": 1.15, "longe": 2.2, "sobe": 0.68, "conduz": 3.6, "ideal": 5.5, "arma": 0.60, "campo": 4.0},
	"polo": {"rouba": 0.60, "pac": 9.0, "minp": 4, "solta": [0.8, 1.9], "bote": [2.8, 4.6], "cerca": 1.3, "longe": 1.9, "sobe": 0.50, "conduz": 1.1, "ideal": 5.0, "arma": 0.58, "campo": 3.0},
	"lacrosse": {"rouba": 0.50, "pac": 6.0, "minp": 3, "solta": [0.6, 1.5], "bote": [2.4, 4.0], "cerca": 1.45, "longe": 2.6, "sobe": 0.42, "conduz": 3.4, "ideal": 9.0, "arma": 0.56, "campo": 5.0},
	"basquete": {"rouba": 0.60, "pac": 6.5, "minp": 3, "solta": [1.2, 2.6], "bote": [3.0, 5.0], "cerca": 1.15, "longe": 2.2, "sobe": 0.40, "conduz": 4.9, "ideal": 5.5, "arma": 0.56, "campo": 3.4},
	"3x3": {"rouba": 0.60, "pac": 3.6, "minp": 1, "solta": [1.0, 2.2], "bote": [2.6, 4.4], "cerca": 1.15, "longe": 1.8, "sobe": 0.0, "conduz": 3.0, "ideal": 5.0, "arma": 0.30, "campo": 3.0},
}

## Jeito de jogar de cada seleção: multiplica (x) ou soma (m) no perfil do esporte. Só muda escolha e posição, nunca perna ou braço.
const ESTILOS := {
	"equilibrio": {"n": "JOGO EQUILIBRADO", "x": {}, "m": {}},
	"posse": {"n": "TROCA DE PASSES", "x": {"solta": 0.85, "ideal": 0.85, "conduz": 0.95}, "m": {"minp": 2, "sobe": -0.05}},
	"contra": {"n": "CONTRA-ATAQUE", "x": {"longe": 1.15, "solta": 0.90}, "m": {"sobe": 0.12}},
	"pressao": {"n": "MARCAÇÃO NO CAMPO TODO", "x": {"longe": 0.80, "bote": 0.80}, "m": {"sobe": -0.25}},
	"direto": {"n": "BOLA LONGA E RÁPIDA", "x": {"ideal": 1.30, "solta": 0.78, "pac": 0.75, "minp": 0.6}, "m": {"arma": -0.06}},
	"retranca": {"n": "DEFESA FECHADA", "x": {"longe": 1.20, "bote": 1.20, "pac": 1.10}, "m": {"sobe": 0.18}},
}
## O que o banco pede conforme o placar e o relógio.
const ORDEM := {
	"": {"x": {}, "m": {}},
	"vai": {"x": {"longe": 0.78, "bote": 0.85, "solta": 0.82, "pac": 0.70}, "m": {"sobe": -0.20, "arma": -0.04}},
	"segura": {"x": {"longe": 1.18, "solta": 1.25, "pac": 1.30, "conduz": 0.92}, "m": {"sobe": 0.10, "minp": 2}},
}

const FootballStrategy := preload("res://scripts/sports/football_strategy.gd")

var jogo: TeamSport
var plans: Array[FootballStrategy] = []
var monitor: Callable   # diagnóstico opcional, sem relógio no caminho normal
var PS := [{}, {}]                  # o perfil de cada lado, já com o estilo e a ordem do banco
var estilo := ["equilibrio", "equilibrio"]
var ordem := ["", ""]
var _rival := -9
var _relogio := 0.0
var P: Dictionary = {}
var lado := -1                      # quem tem a posse
var t := 0.0                        # segundos desta posse
var t_ataque := 0.0                 # segundos já no ataque armado
var passes := 0
var modo := "arma"
var veio: Mover = null              # quem deu o último passe
var _dono: Mover = null
var _k := ""
var _sentido := 0.0                 # lado para onde a bola vem rodando


func _init(g: TeamSport) -> void:
	jogo = g


## A bola parada reinicia a posse. Só um novo confronto troca a comissão.
func start_match() -> void:
	zera()
	plans.clear()
	if jogo.kind == "futebol" and jogo.pitch == "campo":
		for side in 2:
			plans.append(FootballStrategy.new(jogo, side))


func defensive_shape(m: Mover, q: Vector2, depth: float) -> Vector2:
	return q if plans.is_empty() else plans[int(m.data.s)].shape(m, q, depth)


## O esporte usa esta cabeça? Rúgbi e flag têm a sua própria.
func serve() -> bool:
	var k := jogo.pitch if jogo.pitch in ["futsal", "areia"] else jogo.kind
	if k != _k or jogo.foe != _rival:
		_k = k
		_rival = jogo.foe
		P = PERFIL.get(k, {})
		ordem = ["", ""]
		if not P.is_empty():
			for s in 2:
				var i := jogo.me if s == 0 else jogo.foe
				estilo[s] = _jeito(jogo.people[i]) if i >= 0 and i < jogo.people.size() else "equilibrio"
				if k == "futebol":
					estilo[s] = "equilibrio"     # no campo grande quem decide é FootballStrategy
				_perfil(s)
	return not P.is_empty()


## A escola do país no esporte. A mesma seleção joga do mesmo jeito em todos os Jogos desta edição.
func _jeito(p: Dictionary) -> String:
	if jogo.kind == "futebol" and jogo.pitch == "campo":
		return "equilibrio"           # no campo quem dá o estilo é a comissão (FootballStrategy)
	return ESTILOS.keys()[posmod(hash("escola|%s|%s|%d" % [p.get("pais", ""), _k, int(p.get("mundo", 1))]), ESTILOS.size())]


func _perfil(s: int) -> void:
	var out: Dictionary = (PERFIL[_k] as Dictionary).duplicate(true)
	for mod: Dictionary in [ESTILOS[estilo[s]], ORDEM[ordem[s]]]:
		for c: String in mod["x"]:
			var f: float = mod["x"][c]
			out[c] = [float(out[c][0]) * f, float(out[c][1]) * f] if out[c] is Array else float(out[c]) * f
		for c: String in mod["m"]:
			if c != "minp" or float(out["pac"]) > 0.0:
				out[c] = float(out[c]) + float(mod["m"][c])
	out["sobe"] = clampf(float(out["sobe"]), 0.0, 0.80)
	PS[s] = out


## Perfil de quem defende a posse atual.
func defesa() -> Dictionary:
	return PS[1 - lado] if lado >= 0 and not (PS[0] as Dictionary).is_empty() else P


## O banco lê o placar: atrás e com pouco tempo, sobe a marcação e acelera; na frente, recua e roda a bola.
func _banco() -> void:
	var g := jogo
	if g.T_all <= 0.0 or not plans.is_empty():
		return
	var foi := g.tm / g.T_all
	for s in 2:
		var d := int(g.pts[s]) - int(g.pts[1 - s])
		var o := ""
		if foi > 0.62 and d < 0:
			o = "vai"
		elif foi > 0.72 and d > 0:
			o = "segura"
		if o != ordem[s]:
			ordem[s] = o
			_perfil(s)
			if o != "" and g.live:
				g.note("banco %d %s" % [s, o])
				if s == 1 and g.hud != null:
					g.hud.pop("%s %s" % [g.name_of(g.foe_p()).to_upper(), "SOBE A MARCAÇÃO" if o == "vai" else "FECHA A DEFESA"], Hud.WHITE, Vector2(g.hud.W * 0.5, g.hud.H * 0.20), 1.8)


func passo(dt: float) -> void:
	var g := jogo
	for plan in plans:
		plan.watch(g, dt, g.own != null and int(g.own.data.s) != lado)
	if g.own == null:
		if lado >= 0:
			t += dt
		return
	var s := int(g.own.data["s"])
	_relogio -= dt
	if _relogio <= 0.0 and not P.is_empty():
		_relogio = 1.0
		_banco()
	if s != lado:
		lado = s
		if not (PS[s] as Dictionary).is_empty():
			P = PS[s]
		t = 0.0
		t_ataque = 0.0
		passes = 0
		veio = null
		_dono = g.own
		modo = "arma"
	elif g.own != _dono:
		passes += 1
		veio = _dono
		if _dono != null:
			_sentido = signf(g.own.p.x - _dono.p.x)
		_dono = g.own
	t += dt
	if P.is_empty():
		return
	modo = _fase(s)
	if modo == "ataca":
		t_ataque += dt


## Bola parada ou fim de jogada: a próxima posse começa do zero.
func zera() -> void:
	for plan in plans:
		plan.lines.reset()
	lado = -1
	t = 0.0
	t_ataque = 0.0
	passes = 0
	veio = null
	_dono = null
	modo = "arma"
	_sentido = 0.0


func _fase(s: int) -> String:
	var g := jogo
	var pb := g.prog(s, g.own.p)
	var n := 0
	var atras := 0
	for o: Mover in g.M[1 - s]:
		if o.data["gk"] or o.data.has("fora"):
			continue
		n += 1
		if g.prog(s, o.p) > pb + 0.01 and float(o.data["stun"]) <= 0.0:
			atras += 1
	# contra-ataque: menos da metade da defesa entre a bola e o gol, logo depois de recuperar
	if t < (6.5 if float(P["pac"]) > 0.0 else 8.0) and atras <= maxi(1, int(n * 0.42)) and pb > 0.16 and (modo == "contra" or t < 2.2):
		return "contra"
	return "arma" if pb < float(P["arma"]) - (0.03 if modo == "ataca" else 0.0) else "ataca"


## Quanto o time aceita finalizar agora (0 a 1): no ataque armado cresce com o tempo e com a troca de passes.
func aceita(q: float) -> float:
	if modo == "contra" or float(P["pac"]) <= 0.0:
		return 1.0
	if q > 0.72:
		return 1.0            # cara a cara ninguém espera
	var k := clampf(0.62 * t_ataque / float(P["pac"]) + 0.38 * passes / maxf(float(P["minp"]), 1.0) + (0.22 if lado == 1 and jogo.kind == "handebol" else 0.0), 0.0, 1.0)
	return lerpf(0.08, 1.0, k * k)


## Quanto o portador está apertado (0 a 1). Na quadra marcação a um braço é o normal; aperto é o bote ou o corpo colado.
func aperto(m: Mover) -> float:
	if jogo.kind in ["futebol", "hoquei", "lacrosse"]:
		return jogo._pressure(m)
	var d := 9.0
	for o: Mover in jogo.M[1 - int(m.data["s"])]:
		if not o.data["gk"]:
			d = minf(d, o.dist(m.p))
	return 1.0 - smoothstep(0.62, 1.55, d)


## Decide a jogada do portador. acao: chuta, passa, finta ou segue; alvo e alto valem para o passe.
func pensa(m: Mover) -> Dictionary:
	if monitor.is_null():
		return _choose(m)
	var start := Time.get_ticks_usec()
	var choice := _choose(m)
	monitor.call(m, choice, Time.get_ticks_usec() - start)
	return choice


func _choose(m: Mover) -> Dictionary:
	var g := jogo
	var s := int(m.data["s"])
	var pr := aperto(m)
	var q := g._quality(m)
	var rng := g.rng
	var plan: FootballStrategy = null if plans.is_empty() else plans[s]
	var o: Array = []
	if plan != null:
		pr = plan.assess(g, m, pr)
		if q > 0.0:
			o = opcao(m)
			q = plan.shot_value(g, m, q, o)
	# futebol, hóquei e lacrosse: a partida é curta, então os dois arriscam mais do que num jogo de 90 minutos
	var fome := 1.0
	if g.kind in ["futebol", "hoquei", "lacrosse"]:
		fome = g.byd(1.3, 1.7, 2.0) if s == 1 else 1.7
		if s == 1 and g.pitch == "campo" and g.kind == "futebol":
			fome *= 1.45      # na frente da área o rival arrisca o chute em vez de rodar até perder a bola
	elif g.kind == "handebol" and s == 1:
		fome = g.byd(1.2, 1.9, 2.4)     # o rival finalizava uma em cada oito posses e o jogo ficava fácil
	if q > 0.0 and rng.randf() < q * aceita(q) * fome * lerpf(0.75, 1.25, g.skill(m)):
		return {"acao": "chuta"}
	if _k == "futebol" and jogo.pitch == "campo" and (modo != "arma" or g.prog(s, m.p) > 0.43):
		var c := _no_ataque(m, s, pr)
		if not c.is_empty():
			return c
	if not m.data.has("solta"):
		var f: Array = P["solta"]
		m.data["solta"] = rng.randf_range(f[0], f[1])
	var patience := plan.patience if plan != null else 1.0
	var tempo := g.own_t > float(m.data["solta"]) * patience * (1.0 - 0.55 * pr) * (0.72 if modo == "ataca" else 1.0) * (0.75 if s == 1 and _k == "futebol" else 1.0)
	if o.is_empty():
		o = opcao(m)
	var alvo: Mover = o[0]
	if alvo != null:
		var quer := 0.0
		match modo:
			"contra":
				var ganho := g.prog(s, alvo.p) - g.prog(s, m.p)
				quer = 0.06 + 0.45 * pr + (0.55 if ganho > 0.07 and float(o[2]) > 1.4 else 0.0)
			"arma":
				quer = (0.85 if tempo else 0.04) + 0.45 * pr
			_:
				quer = (0.80 if tempo else 0.06) + 0.40 * pr
		if m.data.has("infiltra"):
			quer *= 0.35 if pr < 0.75 else 1.0
		# na armação só passe seguro; lá na frente o time arrisca
		var risco := 1.0 if modo == "arma" else 0.62
		if plan != null:
			risco *= lerpf(1.36, 0.72, plan.risk)
			# Com campo para conduzir, uma bola lateral sem ganho pode
			# esperar. O passe que elimina a linha segue disponível.
			if alvo.dist(g.goal_of(s)) > m.dist(g.goal_of(s)) - 6.5:
				quer *= 1.0 - 0.88 * plan.runway
			elif float(o[1]) < 1.25 and pr < 0.46:
				quer *= 0.44
			# O aperto antecipa a decisão, mas não autoriza entregar no pé do adversário.
			if float(o[2]) < 0.42 and float(o[1]) < 0.5:
				quer = 0.0
			elif modo != "arma" and float(o[2]) > 1.4 and g._quality(alvo) > q + 0.16:
				quer += 0.54 * plan.vision
		if g.ginga != null:
			risco *= 1.45            # no salão e na areia o marcador está a dois passos da linha: pede caminho mais limpo
		if rng.randf() < quer and (float(o[2]) > risco or pr > 0.72):
			return {"acao": "passa", "alvo": alvo, "alto": float(o[2]) < 1.0 and rng.randf() < 0.45}
	# salão e areia: no mano a mano vale partir para cima antes de ser apertado
	if g.ginga != null and modo != "arma" and pr > 0.22 and float(m.data["cool"]) <= 0.0 and rng.randf() < 0.30 * g.action_skill(m, "conducao"):
		return {"acao": "finta"}
	var dribble := g.skill(m) if plan == null else g.action_skill(m, "conducao") * lerpf(0.46, 1.62, plan.risk)
	if pr > 0.6 and rng.randf() < g.drib * dribble * (0.30 if modo == "arma" else 0.9):
		return {"acao": "finta"}
	# infiltração: vai para cima com espaço, no corta-luz ou quando o tempo aperta
	if modo == "ataca" and float(P["pac"]) > 0.0 and not m.data.has("infiltra"):
		var livre := g._lane(m, g.goal_of(s))
		var vontade := 0.05 + 0.22 * smoothstep(0.9, 1.8, livre) + 0.30 * smoothstep(0.6, 1.0, t_ataque / float(P["pac"]))
		if rng.randf() < vontade * g.skill(m):
			m.data["infiltra"] = rng.randf_range(1.0, 1.7)
	return {"acao": "segue"}


## Futebol de campo perto da área: enfiada para quem está partindo e bola cruzada (ou rolada para trás) da ponta.
func _no_ataque(m: Mover, s: int, pr: float) -> Dictionary:
	var g := jogo
	var pm := g.prog(s, m.p)
	if g.own_t < 0.30:
		return {}
	var L: Array = Impedimento.linha(g, s) if Impedimento.vale(g) else []
	if pm > 0.80 and absf(m.p.x) > g.HW * 0.44:
		var na_area := g._cross_to(s)
		# quanto mais perto do fundo ou mais apertado, mais cedo sai o cruzamento
		var pede := 0.10 + 0.65 * smoothstep(0.84, 0.95, pm) + 0.35 * pr
		if na_area != null and not na_area.busy() and m.dist(na_area.p) > 8.0 and (L.is_empty() or not _impedido(m, na_area, L)) and g.rng.randf() < pede:
			var atras := g.prog(s, na_area.p) < pm - 0.01 and g._lane(m, na_area.p) > 1.5
			return {"acao": "passa", "alvo": na_area, "alto": not atras}
	var melhor: Mover = null
	var nota := 0.0
	for o: Mover in g.M[s]:
		if o == m or o.data["gk"] or o.data.has("fora") or o.busy() or float(o.data.stun) > 0.20 or float(o.data["run"]) < 0.3:
			continue
		if not L.is_empty() and _impedido(m, o, L):
			continue
		var d := m.dist(o.p)
		if d < 7.0 or d > 30.0 or g.prog(s, o.p) < pm + 0.02 or g.prog(s, o.p) > 0.90:
			continue
		var cai := TeamSport.FootballRead.pass_target(g, m, o, 0.0, true)
		var livre := 9.0
		for r: Mover in g.M[1 - s]:
			if r.data.has("fora"):
				continue
			livre = minf(livre, r.dist(cai) + (2.0 if r.data["gk"] else 0.0))
		var n := minf(g._lane(m, cai), 2.6) + livre * 0.30 - absf(d - 15.0) * 0.04
		if not plans.is_empty():
			n += plans[s].pass_value(g, m, o, cai, g.prog(s, cai) - pm, true)
		if livre > 3.4 and n > nota and n > 2.3:
			nota = n
			melhor = o
	var chance := 0.55 if plans.is_empty() else 0.16 + 0.41 * plans[s].risk + 0.31 * plans[s].vision
	if melhor != null and g.rng.randf() < chance:
		m.data["enfiada"] = true
		return {"acao": "passa", "alvo": melhor, "alto": false}
	return {}


## O que o passador enxerga da linha de impedimento quando a bola sair do pé dele. A visão erra a conta, então de vez em
## quando o passe sai tarde e o companheiro já passou do ponto.
func _impedido(m: Mover, o: Mover, L: Array) -> bool:
	var g := jogo
	var x := Impedimento.margem(g, o, L)
	if x < -4.0:
		return false
	var zaga: Mover = L[1]
	var d := g.dz(int(m.data["s"]))
	x += (o.v.z - (zaga.v.z if zaga != null else 0.0)) * d * 0.20
	return x + g.rng.randfn(0.0, lerpf(1.25, 0.40, clampf(g.action_skill(m, "visao"), 0.0, 1.0))) > 0.50


## Melhor companheiro para esta fase: [quem, nota, caminho livre em metros].
func opcao(m: Mover) -> Array:
	var g := jogo
	var campo := Impedimento.vale(g) and g.fixo <= 0.0
	var L: Array = Impedimento.linha(g, int(m.data["s"])) if campo else []
	var s := int(m.data["s"])
	var best: Mover = null
	var bs := -1e9
	var bl := 0.0
	var pm := g.prog(s, m.p)
	var pr := aperto(m)
	var ideal := float(P["ideal"])
	for o: Mover in g.M[s]:
		if o == m or o.data.has("fora") or float(o.data.get("stun", 0.0)) > 0.20 or o.busy():
			continue
		if o.data["gk"] and not (g.kind in ["futebol", "hoquei"] and modo == "arma" and pr > 0.4 and pm < 0.36):
			continue
		var d := m.dist(o.p)
		if d < 1.8 or campo and _impedido(m, o, L):
			continue
		var fim := o.p + o.v * minf(0.68, d / float(g.C["passe"])) * 0.75
		if not plans.is_empty() and o.v.length_squared() > 0.01:
			fim = TeamSport.FootballRead.pass_target(g, m, o, 0.0, false)
		var lane := g._lane(m, fim)
		var livre := 1.0 - g._pressure(o)
		var ganho := g.prog(s, fim) - pm
		var n := minf(lane, 3.0) * 0.85 + livre * 1.35 + g.rng.randf() * 0.55 - absf(d - ideal) / ideal * 0.55
		if not plans.is_empty():
			n += plans[s].pass_value(g, m, o, fim, ganho)
			n += plans[s].lines.pass_bonus(g, m, o, lane, pr, livre) * plans[s].vision
		var limpo := 1.7 if g.ginga != null else 1.2
		if lane < limpo:
			n -= 1.1 * (limpo - lane)
		if o == veio:
			n -= 0.75                        # não fica no vai e volta com o mesmo
		if o.data["gk"]:
			n -= 1.2
		match modo:
			"contra":
				n += ganho * 7.5
			"arma":
				# no futebol de 11 a bola também volta e vira de lado até a defesa abrir: o avanço pesa menos
				n += ganho * (2.3 if _k == "futebol" else 3.6) + 0.45 * absf(o.p.x - m.p.x) / g.HW
				if ganho > 0.0 and pr < 0.25:
					n += 0.25
			_:
				n += ganho * (1.6 if float(P["pac"]) > 2.0 else 3.4) + g._quality(o) * (1.7 if float(P["pac"]) > 2.0 else 2.6)
				# a bola roda no mesmo sentido até achar a brecha
				if _sentido != 0.0 and signf(o.p.x - m.p.x) == _sentido:
					n += 0.35
				if float(o.data["run"]) > 0.2:
					n += 0.45
		if n > bs:
			bs = n
			best = o
			bl = lane
	return [best, bs, bl]


## Para onde e a que velocidade o portador leva a bola: [destino, velocidade].
func rumo(m: Mover, dt: float) -> Array:
	var desired := _path(m, dt)
	if not plans.is_empty() and jogo.fixo <= 0.0 and jogo.st == "jogo" and jogo.own == m:
		var plan := plans[int(m.data.s)]
		return plan.lines.carry(jogo, m, desired, dt, plan.runway if plan.can_cut_inside(m) else 0.0)
	return desired


func _path(m: Mover, dt: float) -> Array:
	var g := jogo
	var s := int(m.data["s"])
	var gol := g.goal_of(s)
	var run := float(g.C["run"])
	var sprint := float(g.C["sprint"])
	var frente := Vector3(0, 0, g.dz(s))
	var perto: Mover = null
	var pd := 99.0
	var espaco := 99.0                  # até o primeiro adversário à frente
	for o: Mover in g.M[1 - s]:
		if o.data["gk"] or o.data.has("fora"):
			continue
		var v := (o.p - m.p) * Vector3(1, 0, 1)
		var l := v.length()
		if l < pd:
			pd = l
			perto = o
		if l > 0.01 and v.dot(frente) / l > 0.45:
			espaco = minf(espaco, l)
	if m.data.has("infiltra"):
		m.data["infiltra"] = float(m.data["infiltra"]) - dt
		if float(m.data["infiltra"]) <= 0.0:
			m.data.erase("infiltra")
	var campo := float(P["campo"])
	if not plans.is_empty() and modo == "arma" and plans[s].can_cut_inside(m) and plans[s].channel != Vector3.ZERO:
		return [m.p + plans[s].channel * 3.2, run]
	if _k == "futebol" and g.pitch == "campo" and modo == "ataca" and aperto(m) <= 0.62:
		var r := _conduz_ataque(m, s, gol, frente, espaco)
		if not r.is_empty():
			return r
	if modo == "contra" or m.data.has("infiltra") or (float(P["pac"]) <= 0.0 and modo == "ataca"):
		# acelera para o gol desviando de quem está na frente
		var dir := ((gol - m.p) * Vector3(1, 0, 1)).normalized()
		for o: Mover in g.M[1 - s]:
			var v := (m.p - o.p) * Vector3(1, 0, 1)
			var l := v.length()
			if l < 4.0 and l > 0.01 and not o.data["gk"]:
				dir += v / l * (4.0 - l) * 0.28
		dir += dir.cross(Vector3.UP) * float(m.data.get("desv", 0.0)) * 0.35
		var vel := lerpf(run, sprint, 0.80 if espaco > campo * 1.6 else 0.45)
		if modo != "contra" and not m.data.has("infiltra"):
			vel = lerpf(run * 0.72, run, smoothstep(campo * 0.4, campo * 1.3, espaco))
		return [m.p + dir.normalized() * 3.0, vel]
	var pr := aperto(m)
	if pr > 0.5 and perto != null:
		# apertado: vira o corpo, protege e sai de lado
		var foge := ((m.p - perto.p) * Vector3(1, 0, 1)).normalized()
		var tang := Vector3(foge.z, 0, -foge.x)
		if tang.dot(frente) < 0.0:
			tang = -tang
		return [m.p + (foge * 0.75 + tang * 0.65 - Vector3(m.p.x / g.HW, 0, 0) * 0.5).normalized() * 2.5, lerpf(float(P["conduz"]) * 0.85, run, smoothstep(0.7, 1.0, pr))]
	if modo == "arma":
		if espaco > campo:
			# caminho aberto: conduz de cabeça erguida e acelera se o campo está vazio
			var d2 := (frente + Vector3(-m.p.x / g.HW * 0.25, 0, 0)).normalized()
			return [m.p + d2 * 3.0, lerpf(float(P["conduz"]), run, smoothstep(campo * 1.4, campo * 3.0, espaco))]
		# parou alguém na frente: anda de lado procurando o passe
		return [m.p + Vector3(float(m.data.get("desv", 0.3)), 0, frente.z * 0.2).normalized() * 2.0, float(P["conduz"]) * 0.45]
	return _posicional(m, s, gol, espaco)


## Campo de ataque no futebol de 11. Na ponta, desce rente à linha para cruzar; no meio com gente à frente, abre para o lado
## em vez de se enfiar na marcação. Com o caminho livre devolve vazio e o portador acelera para o gol.
func _conduz_ataque(m: Mover, s: int, gol: Vector3, frente: Vector3, espaco: float) -> Array:
	var g := jogo
	var pm := g.prog(s, m.p)
	var campo := float(P["campo"])
	var run := float(g.C["run"])
	if absf(m.p.x) > g.HW * 0.46 and pm < 0.955:
		# A ponta pode cortar para dentro se a defesa deixa o corredor
		# livre. Sem essa saída o portador só corria até a bandeirinha.
		if not plans.is_empty() and plans[s].can_cut_inside(m) and pm > 0.60:
			return []
		var ld := signf(m.p.x)
		var fundo := Vector3(ld * g.HW * lerpf(0.80, 0.66, smoothstep(0.84, 0.95, pm)), 0, gol.z - frente.z * 4.5)
		return [m.p + ((fundo - m.p) * Vector3(1, 0, 1)).normalized() * 3.0, lerpf(run * 0.72, float(g.C["sprint"]) * 0.90, smoothstep(campo * 0.5, campo * 1.7, espaco))]
	if espaco < campo * 1.15 and g._lane(m, m.p + (gol - m.p).normalized() * campo) < 1.5:
		var abre := float(m.data.get("desv", 0.3))
		if absf(abre) < 0.25:
			abre = 0.25 if m.p.x < 0.0 else -0.25
		return [m.p + Vector3(signf(abre), 0, frente.z * (0.30 if espaco > 4.0 else -0.15)).normalized() * 3.0, float(P["conduz"]) * lerpf(0.62, 0.95, smoothstep(3.0, campo, espaco))]
	return []


## No ataque armado o portador ocupa o seu lugar e balança a defesa, em vez de se enfiar nela.
func _posicional(m: Mover, s: int, gol: Vector3, espaco: float) -> Array:
	var g := jogo
	var conduz := float(P["conduz"])
	var base := m.p
	match g.kind:
		"basquete", "3x3":
			# de 7,2 a 8,5 m da cesta, no seu corredor; o armador leva para o meio
			var v := (m.p - gol) * Vector3(1, 0, 1)
			var r := v.length()
			var quer := clampf(r, 7.2, 8.3)
			var ang := atan2(v.x, -g.dz(s) * v.z) if r > 0.1 else 0.0
			ang = clampf(ang, -1.15, 1.15) + 0.16 * sin(g.t * 1.1 + float(m.data["ph"]))
			base = gol + Vector3(sin(ang), 0, -g.dz(s) * cos(ang)) * quer
		"handebol":
			# engaja: recebe em movimento, ataca o intervalo entre dois defensores e solta
			var alvo := gol + ((m.p - gol) * Vector3(1, 0, 1)).normalized() * 8.8
			var vai := g.own_t < 0.62 and m.dist(gol) > 9.2
			return [alvo if vai else m.p + Vector3(float(m.data.get("desv", 0.0)) * 0.6, 0, 0), float(g.C["run"]) * 0.95 if vai else conduz * 0.5]
		"polo":
			base = m.p + Vector3(float(m.data.get("desv", 0.0)) * 0.8, 0, 0)
		_:
			# lacrosse, futsal, hóquei e areia: carrega na diagonal, pronto para girar
			var d := (Vector3(float(m.data.get("desv", 0.3)), 0, g.dz(s) * (0.55 if espaco > float(P["campo"]) else -0.10))).normalized()
			base = m.p + d * 2.0
	return [base, conduz * (0.55 if espaco < float(P["campo"]) else 0.85)]


## Distância que o marcador do portador guarda: longe da área cerca, perto encosta. No bote, vai.
func distancia(m: Mover, s_atk: int) -> float:
	if float(m.data.get("bote", 0.0)) > 0.0:
		return 0.55
	var pb := jogo.prog(s_atk, jogo.own.p)
	var d := defesa()
	var distance := lerpf(float(d["longe"]), float(d["cerca"]), smoothstep(0.42, 0.80, pb))
	return distance if plans.is_empty() else distance * lerpf(1.15, 0.82, plans[1 - s_atk].press)


## O marcador escolhe a hora do bote: bola exposta, adversário de costas ou recebendo; de frente e parado, só cerca.
func hora_do_bote(m: Mover, dt: float) -> void:
	var g := jogo
	m.data["bote"] = maxf(0.0, float(m.data.get("bote", 0.0)) - dt)
	if g.own == null:
		return
	var falta := float(m.data.get("bote_t", 0.0)) - dt
	m.data["bote_t"] = falta
	if falta > 0.0 or m.dist(g.own.p) > 3.4:
		return
	var o := g.own
	var de_costas := ((m.p - o.p) * Vector3(1, 0, 1)).normalized().dot(Vector3(sin(o.yaw), 0, cos(o.yaw))) < -0.2
	var exposta := g.own_t < 0.45 or de_costas or o.v.length() > float(g.C["run"]) * 0.95
	var f: Array = defesa()["bote"]
	if not exposta and falta > -0.9:
		return
	m.data["bote_t"] = g.rng.randf_range(f[0], f[1]) * (g.byd(1.30, 1.0, 0.82) if int(m.data["s"]) == 1 else 1.0)
	if not plans.is_empty():
		m.data["bote_t"] *= plans[int(m.data.s)].challenge_delay(m)
	m.data["bote"] = 0.42
