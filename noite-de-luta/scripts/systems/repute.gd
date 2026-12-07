class_name Repute
extends RefCounted
## Reputação de cada lutador, além da fama (popularidade):
## - **imagem** (`Fighter.image`, -100 a 100): como o público vê. Provocação, confusão na coletiva,
##   doping, errar o peso e comemorar na cara do outro puxam para vilão; respeito ao adversário,
##   humildade, substituir alguém em cima da hora e ajudar quem caiu puxam para querido. Vilão
##   também vende: o ódio enche a arena tanto quanto o carinho.
## - **respeito** (`Fighter.respect`, 0 a 100): como o meio da luta vê (lutadores, técnicos e a
##   imprensa especializada). Sobe com vitória sobre gente boa, defesa de cinturão, guerra e luta
##   difícil aceita; cai com doping, peso errado, fuga de luta e derrota feia para quem é fraco.
##
## Onde pesa: patrocínio pessoal (querido e respeitado vende mais marca), apelo da luta (imagem
## forte, para qualquer lado, vende), coletiva, matérias do Combate e prêmios.

const IMAGE_LABELS := [[55.0, "Ídolo"], [20.0, "Querido"], [-20.0, "Neutro"], [-55.0, "Polêmico"], [-101.0, "Vilão"]]
const RESPECT_LABELS := [[80.0, "Lenda viva"], [60.0, "Respeitado"], [38.0, "Em construção"], [20.0, "Contestado"], [-1.0, "Desacreditado"]]


## Primeira vez (save antigo ou lutador novo): imagem pelo jeito dele, respeito pelo que já fez.
## Sem sorteio do mundo: sai dos dados guardados.
static func ensure(f: Fighter) -> void:
	if f.respect >= 0.0:
		return
	var img := 0.0
	var bonus := {"falastrao": -14.0, "encrenqueiro": -22.0, "humilde": 18.0, "showman": 8.0, "guerreiro": 9.0, "mercenario": -6.0, "frio": -2.0}
	for t: String in f.traits:
		img += float(bonus.get(t, 0.0))
	# Quem tem torcida é, quase sempre, querido por ela.
	img += clampf((f.popularity - 25.0) * 0.3, -4.0, 16.0)
	img += float(f.titles_won) * 4.0
	var r := RandomNumberGenerator.new()
	r.seed = hash([f.id, f.face_seed, "imagem"])
	img += r.randfn(0.0, 9.0)
	f.image = clampf(img, -70.0, 70.0)
	var wins := float(f.record.get("w", 0))
	var losses := float(f.record.get("l", 0))
	var resp := 18.0 + (float(f.level()) - 50.0) * 0.9 + minf(wins, 30.0) * 0.6 - maxf(0.0, losses - wins) * 1.2
	resp += float(f.titles_won) * 8.0 + float(f.title_defenses) * 4.0
	f.respect = clampf(resp + r.randfn(0.0, 4.0), 5.0, 90.0)


static func add(w: GameWorld, f: Fighter, d_image: float, d_respect: float, _why: String = "") -> void:
	if f == null:
		return
	ensure(f)
	# Perto da ponta a imagem anda mais devagar: ninguém fica ídolo (ou vilão) de uma vez.
	if d_image != 0.0:
		var room := 1.0 - absf(f.image) / 120.0 if signf(d_image) == signf(f.image) else 1.0
		f.image = clampf(f.image + d_image * maxf(0.25, room), -100.0, 100.0)
	if d_respect != 0.0:
		var room2 := (1.0 - f.respect / 115.0) if d_respect > 0.0 else 1.0
		f.respect = clampf(f.respect + d_respect * maxf(0.2, room2), 0.0, 100.0)


static func image_label(f: Fighter) -> String:
	ensure(f)
	for it: Array in IMAGE_LABELS:
		if f.image >= float(it[0]):
			return String(it[1])
	return "Vilão"


static func respect_label(f: Fighter) -> String:
	ensure(f)
	for it: Array in RESPECT_LABELS:
		if f.respect >= float(it[0]):
			return String(it[1])
	return "Desacreditado"


static func image_color(f: Fighter) -> Color:
	ensure(f)
	if f.image >= 20.0:
		return UIColors.GREEN
	if f.image <= -20.0:
		return UIColors.RED
	return UIColors.MUTED


## Patrocínio pessoal: querido e respeitado vende mais (o vilão famoso ainda vende, menos).
static func sponsor_k(f: Fighter) -> float:
	ensure(f)
	return clampf(1.0 + f.image / 250.0 + (f.respect - 40.0) / 300.0, 0.7, 1.45)


## Apelo: imagem forte, para qualquer lado, enche a arena.
static func hype_k(f: Fighter) -> float:
	ensure(f)
	return 1.0 + absf(f.image) / 400.0


## Depois da luta: quem ganhou de gente boa ganha respeito; derrota feia para gente fraca tira;
## guerra dá respeito aos dois; quem provocou e perdeu vira piada (imagem cai).
static func after_fight(w: GameWorld, f: Fighter, o: Fighter, b: Bout, res_code: String, method: String) -> void:
	ensure(f)
	ensure(o)
	var lvl_gap := float(o.level() - f.level())
	var resp := 0.0
	var img := 0.0
	if res_code == "V":
		resp += 1.0 + clampf(lvl_gap * 0.25, -1.0, 4.0) + (3.0 if b.title else (1.5 if b.interim else 0.0))
		if b.title or b.interim:
			img += 3.0
		if method in ["KO", "TKO", "FIN"]:
			resp += 0.8
			img += 1.0 + (1.0 if Persona.has(f, "showman") else 0.0)
		if Persona.has(f, "humilde"):
			img += 0.8
	elif res_code == "D":
		resp -= clampf(-lvl_gap * 0.2, 0.0, 3.5)
		if method == "DEC":
			resp += 0.3
	# Guerra (os dois apanharam e ninguém fugiu): o meio respeita os dois.
	var pf := 0
	if not f.history.is_empty():
		pf = int((f.history.back() as Dictionary).get("pf", 50))
	if res_code == "D" and pf >= 45 and method == "DEC":
		resp += 1.0
	var pr: Dictionary = b.press
	if not pr.is_empty() and int(pr.get("fid", -1)) == f.id:
		var kind := String(pr.get("k", ""))
		if kind == "provocar":
			img -= 2.5 if res_code == "D" else 1.0
			if bool(pr.get("brawl", false)):
				img -= 3.0
				resp -= 1.5
		elif kind == "respeito":
			img += 1.5
	# Errou o peso: o público e o meio cobram.
	if (b.weigh.get("missed", []) as Array).has(f.id):
		img -= 4.0
		resp -= 4.0
	add(w, f, img, resp)


## Semana a semana: com o tempo a imagem volta devagar para o jeito dele (a polêmica esfria).
static func week(w: GameWorld, f: Fighter) -> void:
	if w.week % 8 != 0 or f.respect < 0.0:
		return
	f.image = move_toward(f.image, 0.0, 0.6)
	if w.week - f.last_fight_week > 52:
		f.respect = maxf(0.0, f.respect - 0.4)
