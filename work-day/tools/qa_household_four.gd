extends "res://tools/qa_home_operacoes_777.gd"
const Flow = preload("res://scripts/home/home_reconstruction_flow.gd")
const PREFIX := "01234bcdef"
var retained: Dictionary = {}
var fail_write := false
var writes := 0

func _run() -> void:
	for tier in 4:
		_ck(await _with_house(tier), "family in tier %d" % tier)
	print("HOUSEHOLD_QA ",company," ",checks," ",fails)
	get_tree().quit(1 if fails>0 else 0)

func _commit_home(row: Dictionary) -> bool:
	if fail_write: return false
	retained = row.duplicate(true)
	writes += 1
	return true

func _input_key(key: int) -> void:
	for down: bool in [true,false]:
		var ev := InputEventKey.new()
		ev.keycode=key
		ev.physical_keycode=key
		ev.pressed=down
		Input.parse_input_event(ev)
		Input.flush_buffered_events()

func _with_house(tier: int) -> bool:
	var flow := Flow.new()
	add_child(flow)
	flow.set_process(false) # inputs set only the movement vector; E/F/O remain real.
	var campaign := PREFIX + "%022d" % (tier+1)
	var looks: Dictionary = DB.cfg("chefe.m",{}).duplicate(true)
	looks["sexo"]="m"
	if not flow.prepare_embedded(company,"m",campaign,looks,{},_commit_home).ok:
		return false
	# Synthetic credit and time for QA only; all four floorplans are bought/mounted by the real flow.
	flow.state.snapshot.cash_cents=60000000
	if not flow.state.begin_evening(1,[1158,1230,1300,1158][tier],430000).ok:
		return false
	for i in range(1,tier+1):
		if not flow.state.buy(flow.state.catalog.properties[i].id,true).ok:
			return false
	if not flow.resume():
		return false
	await _frames(8)
	var world: Node = flow.world
	if not _ck(world.plan==flow.state.plan() and int(flow.state.snapshot.tier)==tier,"owned house real layout"):
		return false
	var before := retained.duplicate(true)
	var from_writes := writes
	_input_key(KEY_F)
	_ck(writes==from_writes,"out of range F creates no action")
	var initial_cam: bool = world._high_camera
	_input_key(KEY_O)
	_ck(world._high_camera!=initial_cam,"O still toggles domestic camera")
	if not _ck(await _approach(world),"walk with collisions to Lia"):
		return false
	flow._process(0)
	_ck(flow._household.visible,"household control shown only near Lia")
	fail_write=true
	_input_key(KEY_F)
	fail_write=false
	_ck(retained==before and writes==from_writes,"failed household save leaves time and needs")
	_input_key(KEY_F)
	var configured := str(flow.state.snapshot.get("household_activity",""))
	var next_kind: String = ["mesa","quintal","semana","mesa"][tier]
	_ck(configured==next_kind and retained.last_action=="household" and int(retained.minute)>int(before.minute)
		and int(retained.needs.vinculo)>int(before.needs.vinculo) and retained.cash_cents==before.cash_cents,"real action and effects without cash duplication")
	_ck(writes==from_writes+1,"exactly one write")
	_input_key(KEY_F)
	_ck(writes==from_writes+1,"repeat no effect")
	var current := retained.duplicate(true)
	remove_child(flow); flow.queue_free()
	await _frames(2)
	var restored := Flow.new()
	add_child(restored)
	restored.set_process(false)
	_ck(restored.prepare_embedded(company,"m",campaign,looks,current,_commit_home).ok
		and restored.state.snapshot.household_activity==next_kind and int(restored.state.snapshot.paid_day)==1,"reopen same plan, household action and allowance")
	_ck(restored.state.share_household_time().get("no_change",false) and writes==from_writes+1,"cannot claim again on reloading")
	remove_child(restored); restored.queue_free()
	return true

func _approach(world: Node) -> bool:
	for time in 1000: # Lia walks to the room; overlap with the approaching player is not bypassed.
		if world._resident_route.is_empty():
			break
		await get_tree().physics_frame
	if not world._resident_route.is_empty():
		print("HOUSE_NAV residence stalled at=", world.resident.position, " path=", world._resident_route)
		return false
	var step := 0.25
	var bounds: AABB = world.foundation
	var nav := AStarGrid2D.new()
	nav.region=Rect2i(0,0,ceili(bounds.size.x/step),ceili(bounds.size.z/step))
	nav.diagonal_mode=AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	nav.update()
	var base := Vector2(bounds.position.x,bounds.position.z)+Vector2.ONE*step*0.5
	var look := SphereShape3D.new()
	look.radius=0.275
	var ask := PhysicsShapeQueryParameters3D.new()
	ask.shape=look
	ask.collision_mask=1
	var space: PhysicsDirectSpaceState3D = world.get_world_3d().direct_space_state
	var resident: Vector3 = world.resident.position
	var actor: Vector3 = world.player.position
	var origin := Vector2i(roundi((actor.x-base.x)/step),roundi((actor.z-base.y)/step))
	var goals: Array[Vector2i] = []
	for z in nav.region.size.y:
		for x in nav.region.size.x:
			var id := Vector2i(x,z)
			var v := base + Vector2(id)*step
			var p := Vector3(v.x,0.38,v.y)
			var dist:=Vector2(p.x-resident.x,p.z-resident.z).length()
			ask.transform=Transform3D(Basis.IDENTITY,p)
			var hit:=dist<0.50 or not space.intersect_shape(ask,1).is_empty()
			if hit:
				nav.set_point_solid(id,true)
			elif dist<=0.82 and dist>=0.57:
				var ray:=PhysicsRayQueryParameters3D.create(p+Vector3.UP*0.17,resident+Vector3.UP*0.55,1)
				if space.intersect_ray(ray).is_empty():
					goals.append(id)
	if not nav.region.has_point(origin):
		return false
	nav.set_point_solid(origin, false)
	var best: Array[Vector2i]=[]
	for g in goals:
		var path:=nav.get_id_path(origin,g)
		if not path.is_empty() and (best.is_empty() or path.size()<best.size()):
			best.assign(path)
	if best.is_empty():
		print("HOUSE_NAV origin=", actor, " liaison=", resident, " paths=",goals.size())
		return false
	for i in range(1,best.size()):
		if not await _walk(world,base+Vector2(best[i])*step):
			print("HOUSE_NAV blocked=", base + Vector2(best[i])*step," at=", world.player.position, " liaison=", world.resident.position)
			return false
	if not world.can_use("family"):
		print("HOUSE_NAV closest pos=",world.player.position, " liaison=",world.resident.position, " dist=", world.player.position.distance_to(world.resident.position))
	return world.can_use("family")
