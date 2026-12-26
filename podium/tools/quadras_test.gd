extends Node
## Medidas oficiais de campos, quadras, gols e redes (metros), contra o que cada esporte usa de verdade.
## bash tools/run.sh quadras_test
## Referências: Leis do Jogo da IFAB, regras da FIH, World Rugby, World Lacrosse Sixes, FIBA, FIVB, ITF, BWF, ITTF, WSF,
## IHF, World Aquatics, FIFA (futsal e areia) e IFAF (flag).
var bad := 0
var n := 0


func eq(nome: String, tem: float, oficial: float, folga := 0.03) -> void:
	n += 1
	if absf(tem - oficial) > folga:
		bad += 1
		print("FALHOU %s: %.2f m no jogo, %.2f m na regra" % [nome, tem, oficial])


func entre(nome: String, tem: float, a: float, b: float) -> void:
	n += 1
	if tem < a - 0.001 or tem > b + 0.001:
		bad += 1
		print("FALHOU %s: %.2f m no jogo, de %.2f a %.2f na regra" % [nome, tem, a, b])


func campo(nome: String, c: Dictionary, comp: float, larg: float, gol := Vector2.ZERO) -> void:
	eq(nome + " comprimento", float(c["HL"]) * 2.0, comp, 0.1)
	eq(nome + " largura", float(c["HW"]) * 2.0, larg, 0.1)
	if gol != Vector2.ZERO:
		eq(nome + " largura do gol", float(c["gw"]) * 2.0, gol.x)
		eq(nome + " altura do gol", float(c["gh"]), gol.y)


func _ready() -> void:
	var T: Dictionary = TeamSport.CFG
	campo("Futebol", T["futebol"], 105.0, 68.0, Vector2(7.32, 2.44))
	campo("Handebol", T["handebol"], 40.0, 20.0, Vector2(3.0, 2.0))
	campo("Hóquei sobre grama", T["hoquei"], 91.4, 55.0, Vector2(3.66, 2.14))
	campo("Polo aquático", T["polo"], 25.0, 20.0, Vector2(3.0, 0.90))
	eq("Lacrosse largura", float(T["lacrosse"]["HW"]) * 2.0, 36.0)
	eq("Lacrosse gol", float(T["lacrosse"]["gw"]) * 2.0, 1.83)
	eq("Futebol pênalti", float(TeamSport.REG["futebol"]["spot"]), 11.0)
	eq("Handebol sete metros", float(TeamSport.REG["handebol"]["spot"]), 7.0)
	eq("Hóquei pênalti", float(TeamSport.REG["hoquei"]["spot"]), 6.4)
	eq("Polo pênalti", float(TeamSport.REG["polo"]["spot"]), 5.0)
	var five: GDScript = load("res://scripts/sports/five_a_side.gd")
	campo("Futsal", five.configure(T["futebol"], false), 40.0, 20.0, Vector2(3.0, 2.0))
	var areia: Dictionary = five.configure(T["futebol"], true)
	entre("Futebol de areia comprimento", float(areia["HL"]) * 2.0, 35.0, 37.0)
	entre("Futebol de areia largura", float(areia["HW"]) * 2.0, 26.0, 28.0)
	eq("Futebol de areia gol", float(areia["gw"]) * 2.0, 5.5)
	campo("Rúgbi", Rugby.RULES, 100.0, 70.0, Vector2(5.6, 3.0))
	entre("Rúgbi área de validação", Rugby.FUNDO, 6.0, 22.0)
	campo("Flag football", FlagFootball.RULES, 45.72, 22.86)
	eq("Flag football zona final", FlagFootball.EZ, 9.14, 0.06)
	campo("Basquete", Basket.RULES["basquete"], 28.0, 15.0)
	campo("Basquete 3x3", Basket.RULES["3x3"], 22.0, 15.0)      # meia quadra de 11 m
	eq("Aro", Basket.RIM, 3.05)
	eq("Raio do aro", Basket.RIM_R, 0.225 + 0.01, 0.01)
	var R: Dictionary = (load("res://scripts/sports/racket.gd") as GDScript).get_script_constant_map()["D"]
	eq("Tênis comprimento", float(R["tenis"]["hl"]) * 2.0, 23.77)
	eq("Tênis largura", float(R["tenis"]["hw"]) * 2.0, 8.23)
	entre("Tênis rede", float(R["tenis"]["net"]), 0.914, 1.07)
	eq("Mesa comprimento", float(R["mesa"]["hl"]) * 2.0, 2.74)
	eq("Mesa largura", float(R["mesa"]["hw"]) * 2.0, 1.525)
	eq("Mesa rede", float(R["mesa"]["net"]), 0.1525, 0.001)
	eq("Badminton comprimento", float(R["badminton"]["hl"]) * 2.0, 13.40)
	eq("Badminton largura", float(R["badminton"]["hw"]) * 2.0, 5.18)
	entre("Badminton rede", float(R["badminton"]["net"]), 1.524, 1.55)
	eq("Squash comprimento", float(R["squash"]["hl"]), 9.75)
	eq("Squash largura", float(R["squash"]["hw"]) * 2.0, 6.40)
	eq("Squash lata", float(R["squash"]["net"]), 0.48)
	for q: Array in [["volei_m", 18.0, 9.0, 2.43], ["volei_f", 18.0, 9.0, 2.24], ["praia_m", 16.0, 8.0, 2.43], ["praia_f", 16.0, 8.0, 2.24]]:
		var v := Volley.new()
		v.ev = Roster.event(q[0])
		v.measures()
		eq(q[0] + " comprimento", v.HL * 2.0, q[1])
		eq(q[0] + " largura", v.HW * 2.0, q[2])
		eq(q[0] + " rede", v.NET, q[3], 0.001)
		v.free()
	print("Medidas oficiais: %d conferidas, %d falhas" % [n, bad])
	get_tree().quit(1 if bad > 0 else 0)
