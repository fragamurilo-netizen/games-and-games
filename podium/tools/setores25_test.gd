extends Node
## Cenários de campo espelhados. Executar com bash tools/run.sh setores25_test.
const Lines := preload("res://scripts/sports/football_lines.gd")
const Lineup := preload("res://scripts/ui/lineup_panel.gd")
const Changes := preload("res://scripts/sports/trocas.gd")
const DT := 1.0 / 60.0
var checks := 0
var bad := 0
var sel := 0


func _ready() -> void:
	Sport.draw_anim = false
	Cast.stub = true
	Save.dry = true
	var offside: bool = Save.opt("imped")
	Save.d.opcoes.imped = true
	for side in 2:
		_scenarios(side)
		_game(side)
	_lineups()
	Save.d.opcoes.imped = offside
	print("Setores · %d verificações · %d falhas" % [checks, bad])
	get_tree().quit(int(bad > 0))


func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		bad += 1
		print("FALHA ", message)


func _fixture() -> TeamSport:
	var g := TeamSport.new()
	g.ev = Roster.event("fut_m")
	g._rules()
	g.me = 0
	g.foe = 1
	g.people = [{"forca": 0.80, "estilo": "estrategista"}, {"forca": 0.80, "estilo": "estrategista"}]
	g.HL = g.C.HL
	g.HW = g.C.HW
	g.T_all = 100.0
	g.st = "jogo"
	g.rng.seed = 112
	for side in 2:
		var shape := Escalacao.desenho(g.ev, "4-3-3")
		for i in shape.size():
			var m := Mover.new(Athlete.new(), g.W(side, shape[i]), PI if side == 0 else 0.0)
			m.acc = 9.6
			m.inert = true
			m.grip_v = 9.24
			m.a.info = {"forca": 0.72, "estilo": "conservador", "traco": "calmo"}
			m.data = {"s": side, "i": i, "gk": i == 0, "base": shape[i], "gas": 1.0,
				"run": 0.0, "stun": 0.0, "cool": 0.0, "ph": i * 0.47}
			g.M[side].append(m)
			g.all.append(m)
	g.tat.serve()
	g.tat.start_match()
	return g


func _scenarios(side: int) -> void:
	var g := _fixture()
	var lines := Lines.new(side)
	var front := Vector3(0.0, 0.0, g.dz(side))
	var lateral := Vector3(-g.dz(side), 0.0, 0.0)
	var carrier: Mover = g.M[1 - side][6]
	g.own = carrier
	carrier.p = Vector3.ZERO
	g.bp = carrier.p
	var runner: Mover = g.M[1 - side][9]
	runner.p = -front * 10.0 + lateral * 7.0
	runner.v = -front * 5.0
	for m: Mover in g.M[side]:
		m.p = -front * 25.0
	var near: Mover = g.M[side][5]
	var early: Mover = g.M[side][6]
	near.p = -front * 3.6
	near.v = -front * 5.0
	early.p = -front * 5.0 + lateral
	early.v = front * 5.5
	lines.read(g, DT, 0.62)
	_check(lines.presser == early, "Quem chega primeiro faz a pressão")
	_check(lines.cover != null and lines.cover != lines.presser, "Cobertura distinta da pressão")
	var centre := lines.defend(g, lines.cover, Vector3.ZERO, carrier.p, 0.50)
	_check(centre.dot(front) < -2.5, "Cobre o caminho para o próprio gol")
	_check(centre.dot(lateral) > 0.25, "Acompanha a diagonal nas costas")
	var trap := lines.trap
	carrier.p = lateral * 29.0
	carrier.yaw += PI
	lines.read(g, 0.30, 0.62)
	_check(lines.trap > trap + 0.25, "Pressionar na lateral de costas")
	early.data["fora"] = true
	near.data.stun = 1.2
	lines.read(g, 0.30, 0.62)
	_check(lines.presser not in [early, near] and lines.cover not in [early, near], "Ignorar quem caiu ou saiu")
	early.data.erase("fora")
	near.data.stun = 0.0
	g.own = near
	near.p = front * 6.0 + lateral * 21.0
	near.v = Vector3.ZERO
	g.bp = near.p
	for rival: Mover in g.M[1 - side]:
		rival.p = front * 17.0 + lateral * 15.0
	lines.read(g, DT, 0.52)
	_check(lines.pivot != null and lines.relay != null and lines.pivot != lines.relay, "Dois apoios diferentes")
	_check(lines.switch_play > 0.7 and lines.wide != null, "Enxerga lado oposto livre")
	_check(lines.overlap != null, "Lateral do lado da bola ganha corredor")
	var base_at := front * 5.0 + lateral * 6.0
	var support := lines.attack(g, lines.pivot, base_at, 0.55)
	var relay := lines.attack(g, lines.relay, base_at, 0.55)
	_check(support.dot(front) < near.p.dot(front) and relay.dot(front) > near.p.dot(front), "Volante oferece retorno e meia avança")
	_check(lines.pass_bonus(g, near, lines.wide, 2.9, 0.2, 1.0) > 0.9, "Valoriza inversão segura")
	_check(lines.pass_bonus(g, near, lines.wide, 0.1, 0.2, 1.0) == 0, "Linha fechada cancela inversão")
	var wide := lines.wide
	for rival: Mover in g.M[1 - side]:
		rival.p.x *= -1.0
	lines.read(g, 0.3, 0.52)
	_check(lines.pass_bonus(g, near, wide, 2.9, 0.2, 1.0) == 0, "Reavalia lado oposto ocupado")
	_tempo(g, lines, near, front)
	for m: Mover in g.all:
		m.a.free()
	g.free()


func _tempo(g: TeamSport, lines: Lines, m: Mover, front: Vector3) -> void:
	g.own_t = 1.0
	m.top = 5.8
	var straight := m.p + front * 3.0
	var free := lines.carry(g, m, [straight, 5.8], 0.25, 1.0)
	var blocked := lines.carry(g, m, [straight, 5.8], 0.25, 0.0)
	_check(float(free[1]) > float(blocked[1]) + 1.0, "Acelerar em campo aberto")
	_check(m.dist(free[0]) > m.dist(blocked[0]) + 1.0, "Espaço de frenagem ao conduzir")
	for i in 100:
		var intent := lines.carry(g, m, [straight, 5.8], DT, 1.0)
		m.top = 0.86 * float(intent[1])
	_check(m.top > 6.50, "Dificuldade não se multiplica a cada quadro")
	for i in 60:
		var intent := lines.carry(g, m, [straight, 3.0], DT, 0.0)
		m.top = 8.5 if float(intent[1]) > 5.7 else float(intent[1])
	_check(m.top < 3.1, "Soltar a corrida do robô ao fechar o espaço")
	m.top = 5.8
	m.v = front * 5.1
	m.data.run = 1.0
	var turn := lines.tempo(g, m, m.p - front * 8, 8.5, 0.21)
	var ahead := lines.tempo(g, m, m.p + front * 8, 8.5, 0.21)
	_check(turn < ahead - 2.5, "Frear para inverter a direção")
	m.data.gas = 0.16
	var tired := lines.tempo(g, m, m.p + front * 8, 8.5, 0.21)
	_check(tired < ahead - 0.8, "Poupar arrancadas no fim do fôlego")
	print("Lado %d · condução %.2f / %.2f m/s · reta %.2f · giro %.2f · cansaço %.2f" %
		[lines.side, free[1], blocked[1], ahead, turn, tired])
	m.go(m.p - front * 8.0, turn)
	var reverse := 0
	var previous := m.v
	var step := 0.0
	for frame in 56:
		m.step(DT, false)
		step = maxf(step, previous.distance_to(m.v))
		previous = m.v
		if reverse == 0 and m.v.dot(front) < 0.0:
			reverse = frame + 1
	_check(reverse > 18 and reverse < 51 and step < 0.23, "Frenagem física sem inversão instantânea")
	print("Lado %d · giro após %.3f s, maior mudança de velocidade %.3f m/s no quadro" %
		[lines.side, reverse * DT, step])


func _game(side: int) -> void:
	var g := _fixture()
	var front := Vector3(0.0, 0.0, g.dz(side))
	var lateral := Vector3(-g.dz(side), 0.0, 0.0)
	var field := g.tat.plans[side].lines
	var defense := g.tat.plans[1 - side].lines
	var carrier: Mover = g.M[side][5]
	var target: Mover = g.M[side][9]
	var rivals: Array = g.M[1 - side]
	carrier.p = Vector3.ZERO
	g.own = carrier
	g.own_t = 0.67
	g.bp = carrier.p
	g.ctl = g.M[0][7]
	g.ctl.go(g.ctl.p + lateral * 1.9, 2.77)
	var manual := g.ctl.goal
	# Goleiro saiu. O último homem está a 15 m, o penúltimo a 9 m.
	for i in rivals.size():
		var m: Mover = rivals[i]
		m.p = front * 3.0 + lateral * (10.0 + i)
	rivals[0].p = front * 7.0 + lateral * 5.0
	rivals[2].p = front * 15.0 + lateral * 7.0
	rivals[3].p = front * 9.0 - lateral * 7.0
	target.p = front * 13.0
	g.line = [0.99, 0.99]
	g.tat.passo(DT)
	g._ai_shape(DT)
	var legal := float(Impedimento.linha(g, side)[0])
	_check(absf(legal - 9.0) < 0.001, "Penúltimo defensor com goleiro adiantado")
	_check(absf((0.5 - float(g.line[1 - side])) * 2.0 * g.HL - legal) < 0.01, "Linha do mesmo quadro nos dois sentidos")
	_check(target.goal.dot(front) < legal, "Desmarque em condição mesmo após contornar")
	_check(g.ctl.goal == manual and g.ctl.top == 2.77, "Não toma os comandos da pessoa")
	_check(g.ctl not in [defense.presser, defense.cover, field.pivot, field.relay], "Preservar controle na escolha de funções")
	var occupied := {}
	var unique := true
	for m: Mover in rivals:
		var assignment: Mover = g.pairs.get(m)
		if assignment == null:
			continue
		if occupied.has(assignment) or m in [defense.presser, defense.cover]:
			unique = false
		occupied[assignment] = true
	_check(unique and occupied.size() >= 6, "Um marcador por atacante disponível")
	# A bola já saiu do pé. O destino do receptor prevalece sobre
	# a linha, que só vale na hora do passe.
	g.own = null
	g.rcv = target
	g.receive_at = front * 21.0
	g.bv = front * 15.0
	g._ai_shape(DT)
	_check(target.goal.distance_to(g.receive_at) < 0.001, "Não freia quem já recebeu o lançamento")
	g.rcv = null
	g.own = carrier
	rivals[0].p = front * g.HL
	rivals[2].p = front * 18.0 + lateral * 11.0
	rivals[3].p = front * 18.0 - lateral * 11.0
	for m: Mover in g.M[side]:
		if m != target and (m.data.base as Vector2).y >= 0.55:
			m.data.stun = 1.2
	carrier.yaw = atan2(-front.x, -front.z)
	g._pede_na_frente(side, 0.50)
	_check(not target.data.has("rompe"), "Espera o passe quando o portador está de costas")
	carrier.yaw = atan2(front.x, front.z)
	target.data["fora"] = true
	g._pede_na_frente(side, 0.50)
	_check(not target.data.has("rompe"), "O expulso não tenta a ruptura")
	target.data.erase("fora")
	g._pede_na_frente(side, 0.50)
	_check(float(target.data.get("rompe", 0.0)) > 0.0, "Ataca o espaço com portador de frente")
	target.p = front * 22.0
	target.data["rompe"] = 0.8
	target.data["rompe_x"] = 0.0
	var retreat := g._rompe(target, side, DT)
	_check(retreat.dot(front) < 18.0 and target.data.run == 0.0, "Sem passe, retorna a uma posição legal")
	# O jogador que corria em direção ao gol é obrigado a recompor.
	target.data["rompe"] = 0.75
	target.data.run = 0.75
	g.own = rivals[2]
	g.bp = g.own.p
	g.tat.passo(DT)
	g._ai_shape(DT)
	_check(not target.data.has("rompe") and target.data.run == 0.0 and field.presser != null, "Transição defensiva limpa a corrida anterior")
	g.tat.zera()
	_check(field.presser == null and field.cover == null and defense.pivot == null and defense.wide == null, "Bola parada limpa as funções")
	print("Lado %d · linha %.1f m · %d marcas individuais além de pressão e cobertura" % [side, legal, occupied.size()])
	for m: Mover in g.all:
		m.a.free()
	g.free()


func _lineups() -> void:
	var g := _fixture()
	g.trocas = Changes.new(g)
	g.people = Roster.make(g.ev, "BRA", Escalacao.MUNDO, {}, "JPN")
	for side in 2:
		var players := Escalacao.elenco(g.ev, g.P() if side == 0 else g.foe_p())
		for m: Mover in g.M[side]:
			m.a.info = players[m.data.i]
		g.trocas.elenco[side] = players.slice(11)
	var view := TelasPartida.new()
	view.abre_no_jogo(self, g)
	var roster: Array = view.elencos[0]
	for shape: String in Escalacao.formas(g.ev):
		_check(Lineup.SHAPES.has(shape), "Descrição de " + shape)
		g.muda_forma(shape)
		for slot in 11:
			var pos := Escalacao.vaga(g.ev, shape, slot)
			_check(Lineup.ROLES.has(pos) and Lineup.describe(g.ev, shape, roster[slot], slot)[1] != "", "Função de " + pos)
	var roles := Lineup.preview(5, 15, 11)
	_check(roles == Lineup.preview(15, 5, 11) and roles.z == 5, "Compara os dois no mesmo posto")
	var goalkeepers := Lineup.bench(g, view.forma[0], roster, 0)
	_check(goalkeepers.size() == 1 and roster[goalkeepers[0].index].funcao == "goleiro", "Reserva da meta")
	g.M[0][4].data["fora"] = true
	_check(Lineup.bench(g, view.forma[0], roster, 4).is_empty(), "Não oferece substituto a quem foi expulso")
	g.M[0][4].data.erase("fora")
	sel = 5
	view._compare_bench(self, 11)
	_check(sel >= 11 and view.pega == 5 and g.trocas.fila.is_empty(), "Só compara antes de confirmar")
	var options := Lineup.bench(g, view.forma[0], roster, 5)
	var next := TelasPartida._next_choice(options, sel)
	view._compare_bench(self, 11)
	_check(sel == next.index and sel != options[0].index and g.trocas.fila.is_empty(), "O próximo nome é o anunciado e ainda não entra")
	_check(TelasPartida._next_choice(options, options.back().index).index == options.front().index, "Volta à primeira opção ao terminar a lista")
	var first: Dictionary = roster[sel]
	view._troca(self, 5, sel, 11)
	_check(g.trocas.fila.size() == 1 and is_same(g.trocas.fila[0].p, first), "Primeira troca correta")
	_check(Lineup.bench(g, view.forma[0], view.elencos[0], 5).is_empty(), "Vaga aguardando a parada")
	var second: Dictionary = view.elencos[0].back()
	view._troca(self, 9, view.elencos[0].size() - 1, 11)
	_check(g.trocas.fila.size() == 2 and is_same(g.trocas.fila[1].p, second) and g.subs_livres() == 3, "Segunda troca mantém a identidade da escolha")
	for change: Dictionary in g.trocas.fila:
		Cast.wait(change.job)
	for m: Mover in g.all:
		m.a.free()
	g.free()
