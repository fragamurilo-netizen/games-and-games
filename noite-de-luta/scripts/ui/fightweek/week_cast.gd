extends RefCounted
## Quem aparece na semana da luta além dos dois: o dirigente da casa, o fotógrafo, o técnico.
const Body := preload("res://scripts/ui/gym3d/walk_body.gd")
const Desk := preload("res://scripts/systems/scale_desk.gd")
const Day := preload("res://scripts/systems/gym_day.gd")


## O dirigente fictício da casa: o mesmo rosto que entrega o cinturão na noite. `top`: o da maior liga, seja qual for o evento.
static func promoter(room: Node3D, w: GameWorld, ev: FightEvent, top := false) -> RefCounted:
	var ident := Promotions.identity(w, ev)
	var org := "ufc" if top else String(ident.get("league", ident.get("key", "")))
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([org, "dirigente"])
	var rig := Rig2D.referee(rng)
	var p := Desk.profile(org, String(ident.get("name", "")))
	var look := {"staff_role": "promotor"}
	if p.fem:
		look["fem"] = 1
	rig.face = FaceGen.features(p.face, p.eth, p.age, look)
	rig.skin = rig.face.skin
	rig.hair = rig.face.hair
	rig.beard = rig.face.get("beard_col", rig.hair)
	rig._read_face()
	rig.dress_staff("promotor")
	rig.shirt = Color("#1D222C")
	rig.shorts = Color("#161A22")
	rig.trim = Color("#CDAD63")
	var who := Body.new()
	who.staff(room, rig, String(p.name), 1.70 if p.fem else 1.80)
	who.role = "dirigente"
	return who


static func coach(room: Node3D, w: GameWorld) -> RefCounted:
	var c := Day.coach(w)
	var t := Day.home(w)
	var who := Body.new()
	who.person(room, {"seed": int(c.face), "ethnic": int(c.eth), "age": int(c.age), "fem": int(c.get("fem", 0)), "name": String(c.name)}, "tecnico",
		t.color1 if t != null else Color("#3B4A5C"), t.color2 if t != null else Color.WHITE)
	who.role = "tecnico"
	return who


## Gente da imprensa e da comissão: o rosto sai da casa e da função, então é sempre a mesma pessoa.
static func crew(room: Node3D, seed_v: int, job: String, name := "") -> RefCounted:
	var r := RandomNumberGenerator.new()
	r.seed = seed_v
	var who := Body.new()
	who.person(room, {"seed": r.randi() % 99991, "ethnic": [FaceGen.E_LAT, FaceGen.E_EUR, FaceGen.E_AFR, FaceGen.E_MED][r.randi() % 4], "age": r.randi_range(27, 52), "fem": int(r.randf() < 0.35), "name": name},
		"reporter" if job == "oficial" else "auxiliar", Color("#15171B") if job != "oficial" else Color("#23324A"), Color("#8A8F99"))
	who.role = job
	return who
