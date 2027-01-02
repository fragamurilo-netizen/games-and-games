extends SceneTree
## Godot 4.7.2 · intenção do controle, alcance, resposta, custo e fita.
const Pad := preload("res://scripts/ui/components/play_pad.gd")
const STEP := 1.0 / 30.0
const MOVES := ["jab_chicote", "soco_bolo", "chute_travao", "chute_brasileiro"]
const FAMILY := ["jab", "uppercut", "chute_obliquo", "chute_alto"]
const LABELS := ["Jab chicote", "Soco bolo", "Chute de contenção", "Chute brasileiro"]
const N := 64
var a: Fighter
var b: Fighter
var checks := 0
var failures := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		if failures <= 6:
			printerr(what)


func _bout(side: int, number: int, range_u := 1.0) -> FightEngine:
	var rng := RandomNumberGenerator.new()
	rng.seed = number
	var e := FightEngine.new()
	e.setup(a,b,1,false,rng,{"capture":true})
	e.begin_round()
	e.set_control(side)
	e.play_rules = true
	e.dist = clampi(roundi(range_u), 0, 2)
	e._pilot.distance = range_u
	e._pilot._decide[1-side] = 10.0
	return e


func _key(pad: Pad, code: Key) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.pressed = true
	pad.handle(ev)


func _button(pad: Pad, btn: JoyButton) -> void:
	var ev := InputEventJoypadButton.new()
	ev.device = 1
	ev.button_index = btn
	ev.pressed = true
	pad.handle(ev)


func _controls() -> void:
	for side in 2:
		var e := _bout(side, 791)
		var pad := Pad.new()
		root.add_child(pad)
		pad.set_anchors_preset(Control.PRESET_TOP_LEFT)
		pad.size = Vector2(1280,720)
		pad.setup(e, true)
		for stance in 2:
			e.plans[side].base = stance + 1
			for member in 4:
				var want: String = MOVES[member ^ stance]
				var back := -1.0 if side == 0 else 1.0
				pad.clear_input()
				_key(pad,KEY_A if side == 0 else KEY_D)
				_key(pad,KEY_Q)
				_key(pad,[KEY_U,KEY_I,KEY_J,KEY_K][member])
				_check(pad.take_action()==want and pad.take_action()=="","Teclado " + want)
				pad.clear_input()
				var axis := InputEventJoypadMotion.new()
				axis.device = 1
				axis.axis = JOY_AXIS_LEFT_X
				axis.axis_value = back
				pad.handle(axis)
				_button(pad,JOY_BUTTON_LEFT_SHOULDER)
				_button(pad,[JOY_BUTTON_X,JOY_BUTTON_Y,JOY_BUTTON_A,JOY_BUTTON_B][member])
				_check(pad.take_action()==want,"Controle " + want)
				pad.clear_input()
				pad._device = Pad.Device.TOUCH
				pad._layout()
				var spot: Dictionary = pad._spots.le
				var key: String = ["oeste","norte","sul","leste"][member]
				pad._touch(0,spot.at+Vector2.RIGHT*back*float(spot.r)*.95,true)
				pad._touch(1,pad._spots.l1.at,true)
				pad._name_buttons()
				_check(pad._captions[key]==I18n.t(LABELS[member ^ stance]),"Legenda " + want)
				pad._drag(1,pad._spots[key].at)
				_check(pad.take_action()==want,"Toque com deslizamento " + want)
				_check(PadMoves.button(e,member,Vector2.LEFT,false,false,false) not in MOVES,"Recuo sem Técnica")
				_check(PadMoves.button(e,member,Vector2.ZERO,true,false,false) not in MOVES,"Técnica sem recuo")
		pad.free()


func _last(e: FightEngine) -> Dictionary:
	for k in range(e.beats.size()-1,-1,-1):
		if e.beats[k].type=="golpe":
			return e.beats[k]
	return {}


func _attack(idx: int) -> void:
	var id: String = MOVES[idx]
	var family: String = FAMILY[idx]
	var hit := 0
	var blocked := 0
	var spent := 0.
	var recovery := 0.
	var landed := 0.
	var normal := 0.
	var gap := 0.
	for k in N:
		var side := k%2
		var start: float = [1.,1.6,.85,.94][idx]
		for special: bool in [false,true]:
			var e := _bout(side, 5821+k, start)
			e.direct_step(STEP,Vector2.ZERO,id if special else family)
			var beat := _last(e)
			_check(beat.get("k","")==family and beat.get("tecnica","")== (id if special else ""),"Família/variante " + id)
			if beat.is_empty():
				continue
			if not special:
				normal += e.direct_ready()
				continue
			var zone := "legs" if idx==2 else "head"
			_check(e.s[side].total.sig_att==1 and beat.z==zone,"Um único ataque " + id)
			_check(e.s[side].total.sig_land==int(beat.hit),"Placar " + id)
			_check(e._pilot._striking.variant.is_empty(),"A técnica vazou para o golpe seguinte")
			_check(e.s[side].st<1. and e.direct_ready()>.18,"Custo e recuperação " + id)
			var clip := FightEngine.Reel.unpack(e.reel.pack()[0])
			var match_beat := false
			for sample: Dictionary in clip:
				if sample.type=="golpe" and sample.get("tecnica","")==id:
					match_beat = sample.k==family and sample.hit==beat.hit and sample.cadence==beat.cadence
			_check(match_beat and Pad.title_of(e,id)==I18n.t(LABELS[idx]),"Nome, técnica e ritmo na fita " + id)
			recovery += e.direct_ready()
			spent += 1.-float(e.s[side].st)
			if beat.hit:
				hit += 1
				landed += float(beat.dmg)
				_check(beat.dmg>0. and e.s[1-side][zone]>0.,"Impacto " + id)
				if idx==2:
					gap += start-e.direct_range
			else:
				_check(beat.def!="","Defesa sem nome " + id)
				if beat.def in ["check","parry","block"]:
					blocked += 1
	_check(hit>0 and hit<N and blocked>0,"Acerto e defesa " + id)
	_check(absf(normal-recovery)>.04*N, "Tempo igual ao da família " + id)
	if idx==2:
		_check(gap>.03*hit,"A sola não afastou o adversário")
	print("%s · %d/%d acertos · %d bloqueios e aparos · gasto %.4f · recuperação %.3f s · dano por acerto %.3f" % [id,hit,N,blocked,spent/N,recovery/N,landed/maxi(1,hit)])


func _limits() -> void:
	for id: String in MOVES:
		var e := _bout(0, 418)
		e.play_rules = false
		e.direct_step(STEP,Vector2.ZERO,id)
		_check(e.s[0].total.sig_att==0,"Atalho invadiu o painel de ações")
		e.play_rules = true
		e._pilot._cool[0] = .1
		e.direct_step(STEP,Vector2.ZERO,id)
		_check(e.direct_buffered()==id,"Perdeu o gesto solicitado")
		e.direct_cover_down()
		e.direct_step(.18,Vector2.ZERO)
		_check(e.s[0].total.sig_att==0,"Guarda não cancelou a técnica")
		e.pos = "clinch"
		e.tie_owner = 0
		e.direct_step(STEP,Vector2.ZERO,id)
		_check(e.s[0].total.sig_att==0,"Golpe de pé sobreviveu ao clinch")
	for id: String in ["jab_chicote","soco_bolo","chute_brasileiro"]:
		# Da zona de fora, a mais de um passo: ninguém é alcançado.
		var e := _bout(0, 218, -2.0)
		e.direct_step(STEP,Vector2.ZERO,id)
		var beat := _last(e)
		if id=="soco_bolo":
			_check(beat.is_empty() and e.direct_feedback==I18n.t("Encurte a distância"),"Bolo na longa")
		else:
			_check(beat.get("def","")=="back" and e.s[0].total.sig_land==0,"Contato fantasma " + id)
	# A um passo do alcance o pé entra antes da mão: o golpe sai, e sai de perto.
	for id: String in ["jab_chicote","soco_bolo","chute_brasileiro"]:
		var e := _bout(0, 218, 0.15 if id == "soco_bolo" else -0.15)
		var from := e._pilot.distance
		e.direct_step(STEP,Vector2.ZERO,id)
		var wait := 0
		while _last(e).is_empty() and wait < 24:
			wait += 1
			e.direct_step(STEP,Vector2.ZERO)
		_check(e.s[0].total.sig_att == 1 and String(_last(e).get("k", "")) == FAMILY[MOVES.find(id)],"O passo de entrada engoliu o golpe " + id)
		_check(wait > 0 and e._pilot.distance > from + 0.15,"O golpe saiu sem o pé " + id)


func _rival() -> void:
	# Os sinais que escolhem a técnica vêm de duas trocas encerradas.
	# O controle responde só depois de o adversário já ter decidido.
	for idx in 4:
		var id: String = MOVES[idx]
		var family: String = FAMILY[idx]
		var defended := 0
		var clean := 0
		for k in 32:
			for react: bool in [false,true]:
				var side := k%2
				var e := _bout(side,742+k,1.55 if idx==1 else 1.0)
				var rival := e._pilot._rival
				e.t = 3.
				for time in [1.,2.]:
					if idx in [0,2]:
						rival.observe_strike("gancho" if idx==0 else "jab",time)
					else:
						rival.observe("esquiva" if idx==1 else "guarda_baixa",time)
					if time==1.:
						_check(rival.variation(e,1-side,family)=="","Adivinhou após um único gesto")
				var intent := rival.variation(e,1-side,family)
				_check(intent==id,"Rival não usou a leitura " + id)
				e._pilot._preparing = family
				e._pilot._wind_variant = intent
				e._pilot._winds = .09
				var guard := "checar" if idx==2 else "guarda"
				e.direct_step(.11,Vector2.ZERO,guard if react else "")
				var beat := _last(e)
				_check(beat.get("tecnica")==id and e._pilot._wind_variant.is_empty(),"Rival trocou o golpe após a defesa")
				if react:
					defended += int(beat.get("hit",false))
				else:
					clean += int(beat.get("hit",false))
		_check(defended<clean,"Defesa sem efeito contra " + id)
		print("Defesa contra %s · 32 pares · recebidos %d → %d" % [id,clean,defended])


func _run() -> void:
	var w := GameWorld.new()
	w.rng.seed = 2901
	a = FighterGenerator.make(w,"M77",71,0,false,"BRA","boxe")
	b = FighterGenerator.make(w,"M77",71,0,false,"JPN","muay_thai")
	_controls()
	for idx in 4:
		_attack(idx)
	_limits()
	_rival()
	print("Técnicas no modo Jogo · %d verificações · %d falhas" % [checks,failures])
	quit(int(failures>0))
