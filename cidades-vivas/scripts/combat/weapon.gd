class_name Weapon
extends RefCounted
## Uma arma de verdade nas mãos de alguém: a ficha vem de `data/weapons.json` (DB.weapons) e aqui
## fica o estado dela (balas no carregador, modo de tiro, desgaste, trava, número de série e
## acessórios). Serve igual para o jogador, para o policial e para o soldado de facção.
##
## O gatilho é decidido por `pull()`: no semi sai um tiro por aperto, no automático sai enquanto
## o dedo segura, na rajada saem três, na bomba e no ferrolho há o tempo de manobrar. A dispersão
## cresce com o tiro seguido (recuo acumulado), com o movimento e com o ferimento no braço, e
## volta devagar quando o atirador para.

var id := ""
var def: Dictionary = {}
var cal: Dictionary = {}
var mag := 0                    # balas no carregador (ou no tambor)
var ammo_type := "comum"
var mode_i := 0
var wear := 0.0                 # 0 nova, 1 gasta (trava mais)
var serial := ""
var scraped := false            # número raspado (crime a mais)
var mods: Array = []
var jammed := false
var bloom := 0.0                # recuo acumulado (graus a mais de dispersão)
var cool := 0.0                 # tempo até o próximo tiro ou golpe
var burst_left := 0
var reload_t := 0.0             # >0 = recarregando
var reload_len := 0.0
var _held_last := false


static func make(weapon_id: String, rng: RandomNumberGenerator = null, full := true) -> Weapon:
	var w := Weapon.new()
	w.id = weapon_id
	w.def = DB.weapons.get(weapon_id, {})
	w.cal = DB.calibres.get(String(w.def.get("calibre", "")), {})
	if full:
		w.mag = w.capacity()
	var r := rng if rng else RandomNumberGenerator.new()
	var pre := String(w.def.get("fabricante", "XX")).substr(0, 2).to_upper()
	w.serial = "%s%06d" % [pre, r.randi_range(0, 999999)]
	return w


func nome() -> String:
	return String(def.get("nome", id))


func category() -> String:
	return String(def.get("categoria", ""))


func is_firearm() -> bool:
	return def.get("classe", "") == "fogo" or def.get("classe", "") == "choque"


func is_melee() -> bool:
	return def.get("classe", "") == "corpo_a_corpo"


func is_throw() -> bool:
	return def.get("classe", "") == "arremesso"


func hold() -> String:
	return String(def.get("empunhadura", "punho"))


func action() -> String:
	return String(def.get("acao", "tiro"))


func two_handed() -> bool:
	return hold() in ["fuzil", "espingarda", "smg", "machado", "duas_maos_peso", "motosserra"]


func modes() -> Array:
	return def.get("modos", ["semi"])


func mode() -> String:
	var m := modes()
	return String(m[mode_i % m.size()]) if m.size() > 0 else "semi"


func next_mode() -> String:
	mode_i = (mode_i + 1) % maxi(modes().size(), 1)
	return mode()


func _mod_mult(key: String) -> float:
	var k := 1.0
	for m: String in mods:
		for md: Dictionary in DB.arms.get("mods", []):
			if md.get("id", "") == m and md.has(key):
				k *= float(md[key])
	return k


func _ammo_mult(key: String) -> float:
	for t: Dictionary in DB.arms.get("municao_tipos", []):
		if t.get("id", "") == ammo_type:
			return float(t.get(key, 1.0))
	return 1.0


func capacity() -> int:
	return maxi(int(round(float(def.get("capacidade", 1)) * _mod_mult("capacidade"))), 1)


func calibre() -> String:
	return String(def.get("calibre", ""))


## Dano de um projétil (ou de um golpe) antes da região do corpo.
func damage() -> float:
	if is_firearm():
		return float(cal.get("dano", def.get("dano", 20))) * float(def.get("mult_dano", 1.0)) * _ammo_mult("dano") * _mod_mult("dano")
	return float(def.get("dano", 10))


## Penetração de um projétil (escala de `resistencia` do catálogo).
func penetration() -> float:
	return float(cal.get("penetracao", 0)) * _ammo_mult("penetracao")


## Poder de separar um membro (0 a ~3): o do calibre para arma de fogo, o da lâmina para branca.
func sever_power() -> float:
	if is_firearm():
		return float(cal.get("corte", 0.0)) * _ammo_mult("corte")
	return float(def.get("corte", 0.0))


func pellets() -> int:
	return maxi(int(def.get("projeteis", 1)), 1)


func reach() -> float:
	return float(def.get("alcance", 1.4)) * _mod_mult("alcance")


func noise() -> float:
	return float(def.get("barulho", 40)) * _mod_mult("barulho")


func recoil() -> float:
	return float(def.get("recuo", 1.0)) * _mod_mult("recuo")


func reload_time() -> float:
	return float(def.get("recarga", 2.0)) * _mod_mult("recarga")


## Carrega uma por uma (tambor de revólver, espingarda de bomba, dois canos)?
func loads_singly() -> bool:
	return mode() in ["bomba", "dupla", "alavanca"] or hold() == "revolver"


## Dispersão em graus agora. `moving` 0..1 (parado a correndo), `aiming` mirando com calma,
## `arm_hurt` 0..1 (braço ferido erra a mira), `skill` 0..1.
func spread(moving: float, aiming: bool, arm_hurt := 0.0, skill := 0.5) -> float:
	var s := float(def.get("dispersao", 2.0)) * _mod_mult("dispersao")
	s *= 1.0 + moving * 1.6
	s *= 0.65 if aiming else 1.0
	s *= 1.25 - skill * 0.5
	s += bloom
	s *= 1.0 + arm_hurt * 1.5
	return s


func tick(delta: float) -> void:
	cool = maxf(cool - delta, 0.0)
	bloom = maxf(bloom - delta * (2.5 + 2.0 / maxf(recoil(), 0.2)), 0.0)
	if reload_t > 0.0:
		reload_t = maxf(reload_t - delta, 0.0)


func reloading() -> bool:
	return reload_t > 0.0


## Aperta (ou segura) o gatilho. Devolve quantos tiros saem neste quadro (0 ou 1; a rajada e o
## automático voltam a disparar nos quadros seguintes enquanto `cool` deixar).
func pull(held: bool, rng: RandomNumberGenerator) -> int:
	var fresh := held and not _held_last
	_held_last = held
	if reloading() or cool > 0.0:
		return 0
	if not is_firearm() and not is_melee() and not is_throw():
		return 0
	if is_melee() or is_throw():
		if fresh or (held and is_melee() and hold() == "motosserra"):
			cool = float(def.get("cadencia", 0.6))
			return 1
		return 0
	var m := mode()
	var go := false
	if burst_left > 0:
		go = true
	elif m == "auto":
		go = held
	elif m == "rajada3":
		if fresh:
			burst_left = 3
			go = true
	else:
		go = fresh
	if not go:
		return 0
	if jammed:
		return -1
	if mag <= 0:
		burst_left = 0
		return -2
	if rng.randf() < float(def.get("chance_trava", 0.003)) * (1.0 + wear * 6.0):
		jammed = true
		burst_left = 0
		return -1
	mag -= 1
	if burst_left > 0:
		burst_left -= 1
	cool = float(def.get("cadencia", 0.2))
	bloom = minf(bloom + recoil() * 0.9, 12.0)
	wear = minf(wear + 0.00015, 1.0)
	return 1


## Começa a recarregar com o que tem na reserva. Devolve a duração (0 = não precisa ou não dá).
func start_reload(reserve: int) -> float:
	if not is_firearm() or reloading() or reserve <= 0:
		return 0.0
	if jammed:
		# destravar é puxar o ferrolho: metade do tempo de recarga
		jammed = false
		reload_len = reload_time() * 0.5
		reload_t = reload_len
		return reload_len
	var need := capacity() - mag
	if need <= 0:
		return 0.0
	if loads_singly():
		var n := mini(need, reserve)
		reload_len = 0.6 + reload_time() * float(n) / float(capacity()) * (1.0 if hold() == "revolver" else 1.6)
		if hold() == "revolver":
			reload_len = reload_time()
	else:
		reload_len = reload_time() * (1.0 if mag > 0 else 1.15)
	reload_t = reload_len
	return reload_len


## Termina a recarga: tira da reserva o que entrou e devolve quanto usou.
func finish_reload(reserve: int) -> int:
	var n := mini(capacity() - mag, reserve)
	mag += maxi(n, 0)
	return maxi(n, 0)
