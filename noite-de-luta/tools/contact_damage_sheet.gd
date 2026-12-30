extends SceneTree
## Ensaio roteirizado de dano na arena 3D, com fichas fictícias.
## Os quatro eventos especificam intensidade, corte, hematoma, inchaço e fluxo.
## A cena do jogo calcula o contato, as trajetórias, a transferência e as marcas.
## A captura oculta a interface e ajusta a câmera para os detalhes.
## godot --audio-driver Dummy --resolution 1280x760 --script res://tools/contact_damage_sheet.gd -- /tmp/dano
var opts := OS.get_cmdline_user_args()
var dir: String
var st: FightStage2D
var arena: FightView3D
var div: String
var frames:=0
const DT:=1./60.
var errors:=0


func _initialize() -> void:
	if opts.is_empty():
		push_error("Indique uma pasta de saída depois de --")
		quit(2)
		return
	dir = opts[0].path_join("")
	if not dir.ends_with("/"):
		dir += "/"
	DirAccess.make_dir_recursive_absolute(dir)
	run.call_deferred()


func tick(n: int = 1) -> void:
	for i in n:
		st._process(DT)
		arena._process(DT)
		frames+=1


func check(ok: bool, note: String) -> void:
	if not ok:
		print("FALHOU ",note)
		errors+=1


func run() -> void:
	root.content_scale_mode=Window.CONTENT_SCALE_MODE_DISABLED
	AppSettings.fight_quality = 2
	AppSettings.injuries = 0
	AppSettings.cinema = true
	AppSettings.reduce_motion = false
	div="M77"
	await pair(5)
	arena.queue_free()
	await process_frame
	print("RESULTADO ",errors," falhas")
	quit(int(errors>0))


func pair(v: int) -> void:
	seed(v)
	frames=0
	var w:=GameWorld.new()
	w.rng.seed=v
	var a:=FighterGenerator.make(w,div,78.,28,false,"BRA")
	var b:=FighterGenerator.make(w,div,76.,30,false,"USA")
	a.base="muay_thai"
	b.base="boxe"
	a.southpaw=false
	b.southpaw=true
	for f in [a,b]:
		check(w.age_of(f)>=18 and not RealPhotos.eligible(f,w),"adulto fictício")
		print("BIO ", div, " ", f.first," ", f.last, " · ",w.age_of(f)," anos · ",f.height_cm," cm / ",f.natural_kg," kg · ",f.face_seed)
	st=FightStage2D.new()
	b.look.merge({"bd":0,"hs":1,"tt":0,"marks":0},true)
	a.look.merge({"bd":1,"tt":0},true)
	st.setup(w,a,b)
	st._rng.seed=9123
	st.time_scale=AppSettings.FIGHT_MOTION[0]
	st.size=root.size
	st.intro=false
	for i in 2:
		var r:Rig2D=st.rigs[i]
		r.shorts=Color("#d2d4da") if i==0 else Color("#163d70")
		r.trim=Color("#ffe3a5") if i==0 else Color("#ecf7ff")
		r.kit_cut=["medio","curto"][i]
		r.kit_panel=1
		r.kit_band=true
		r.kit_piping=1
		r.kit_pattern=0
	arena=FightView3D.new()
	arena.setup(st)
	arena.size=Vector2(root.size)
	root.add_child(arena)
	arena._resize_surface()
	arena._vp.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	st.set_process(false)
	arena.set_process(false)
	arena._hud.visible=false
	await process_frame
	tick(80)
	var a0:Rig2D=st.rigs[0]
	var a1:Rig2D=st.rigs[1]
	await detail("00-luva",0)
	await detail("01-inicio",1)
	var jet:=-1
	var seen:=false
	for i in 4:
		var intensity:float=[.27,.55,.69,.77][i]
		var bleeding:float=[.33,.68,.83,.91][i]
		var nose:=maxf(0.,intensity-.53)*.63
		var zero:=[0.,0.,0.,0.]
		var sites:=[intensity,0.,nose,0.]
		var flow:=[bleeding-nose,0.,nose,0.]
		var marks:=[intensity*.89,.48*intensity,nose*1.5,.24*intensity]
		var hit := {
			"r":1, "t":2.+i*1.7, "type":"golpe", "side":0, "pos":"solto", "g":"", "top":-1,
			"cage":false, "dist":1, "k":["jab","direto","gancho","direto"][i], "z":"head", "hit":true,
			"quality":.91, "impulse":.84, "dmg":.66, "recoil":.17, "marks":[0,FightDamage.pack_marks(marks)],
			"swell":[0.,intensity*1.36], "head":[0.,intensity*2.1], "sites":[zero,sites], "flows":[zero,flow],
			"source":[0,0], "contact_site":0, "cut":[0.,intensity+nose], "bleed":[0.,bleeding]
		}
		st.add_beat(hit)
		var touched:=false
		for j in 155:
			tick()
			if "--frames" in opts and i==1 and j>=7 and j<=66:
				await pair_shot("quadro-%03d" % (j-6))
			var red:=arena._effects._red.visible_instance_count
			var cue:=st.motion_cue()
			if not touched and cue.get("type","")=="golpe" and is_zero_approx(float(cue.p)-float(cue.at)):
				touched=true
				print("CONTACT ",i, " frame ",frames," blood ",a1.bleed, " glove ",a0.glove_blood, " skin ",a0.wear.blood)
				if i==1:
					await pair_shot("03-contato")
			if red>4 and i>=1 and jet<0: jet=frames
			if jet>=0 and frames==jet+6:
				await pair_shot("04-respingos")
				seen=true
			if jet>=0 and frames==jet+14:
				await detail("05-impacto",1)
			if i==0 and j==42:
				await detail("02-abertura",1)
			if j>=90 and st.idle(): break
		print("Após ",i+1," golpes, quadro ",frames," fluxo ",a1.bleed," luva ",a0.glove_blood,
			" pele ",a0.wear.blood," lona ",st.stains.size()," trajetos ",a1.tracks)
	await detail("06-rosto",1)
	await detail("07-transferencia",0)
	var drip:=false
	for k in 120:
		tick()
		for e:Dictionary in st._fx:
			if e.kind!="drip" or e.get("caught",0)!=0 or e.t<.19 or e.t>.245:continue
			var p:=Vector3(e.x,e.y,-float(e.get("depth",0.0)))
			print("DROP ",p)
			var center:Vector3=(arena._figs[1].frame_head+p)*.5-Vector3.UP*.74
			await snap("08-gota",center,Vector3(-1.6,.38,6.2),23.)
			var velocity:=Vector2(e.vx,e.vy)
			var drop_point:=p
			for step in 36:
				tick()
				var travel:=FightStage2D._flight(velocity,e.t,.83)
				drop_point=p+Vector3(travel.x,-travel.y,0.)
				if e.get("caught",0)!=0: break
				if drop_point.y<1.07:
					print("FALL ",drop_point," t ",e.t)
					await snap("08b-queda",drop_point-Vector3.UP*.22,Vector3(-1.64,2.58,3.48),18.)
					break
			tick(8)
			if e.get("caught",0)==0 and not st.stains.is_empty() and st.stains.back().get("drop",false):
				await snap("08c-pouso",drop_point-Vector3.UP*.22,Vector3(-1.64,2.58,3.48),18.)
			drip=true
			break
		if drip:break
	tick(48)
	if not st.stains.is_empty():
		var point:=Vector3.ZERO
		for m:Dictionary in st.stains:point+=Vector3(m.x,.07,-float(m.depth))
		point/=st.stains.size()
		await snap("09-lona",point,Vector3(1.57,6.9,4.4),23.)
	await pair_shot("10-dupla")
	check(a0.glove_blood>.01 and a0.cut==0.,"transferência")
	check(not st.stains.is_empty(),"lona")
	check(drip and seen,"gotas")


func detail(label: String, i: int) -> void:
	var h:Vector3=arena._figs[i].frame_head
	var sign_x:=1. if i==0 else -1.
	await snap(label,h-Vector3.UP*(.32 if i==1 else .64),Vector3(4.65*sign_x,.61,4.15),17.8 if i==1 else 25.)


func pair_shot(label: String) -> void:
	var h:Vector3=(arena._figs[0].frame_head+arena._figs[1].frame_head)*.5
	var span:float=arena._figs[0].frame_head.distance_to(arena._figs[1].frame_head)
	var fov:=maxf(25.6,rad_to_deg(2.*atan((span+2.46)/(2.*7.8*1.68))))
	await snap(label,h-Vector3.UP*.61,Vector3(-1.59,.89,7.58),fov)


func snap(label: String, center: Vector3, relative: Vector3, fov: float) -> void:
	var cam:=arena._cam
	cam.fov=fov
	cam.look_at_from_position(center+relative,center,Vector3.UP)
	for tick_n in 2: await process_frame
	var im:=root.get_texture().get_image()
	check(im.save_jpg(dir+label+".jpg",.973)==OK,label)
	print("SHOT ",label," ",frames," foco ",center," gotas ",arena._effects._red.visible_instance_count,
		" lona ",arena._effects._floor.visible_instance_count)
