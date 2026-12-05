extends SceneTree
const Field = preload("res://region_game/field.gd")
const Model = preload("res://region_game/model.gd")
const ID := Field.GUARD_FLOWER_ID
const DT := 0.05
var checks := 0
var failures := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL "+label)

func fresh(region := "pond"):
	var field = Field.new()
	field.configure(region,0,1)
	return field

func advance(field, ticks: int, collect := false) -> void:
	for i in ticks:
		field.step(DT,Vector2.ZERO,collect)

func wait_for(field, state: String) -> void:
	for i in 160:
		if field.guards[2].state == state: return
		advance(field,1)
	check(false,"reach "+state)

func _initialize() -> void:
	butterfly_at_flower()
	guard_contact()
	close_pass()
	for region in ["pond","violet"]: material_trip(region)
	wind_reach()
	other_routes()
	exclusive_inputs()
	legacy_pending_reward()
	regional_save()
	print("Pond guard: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

func butterfly_at_flower() -> void:
	var pond = fresh()
	var butterfly = pond.guards[2]
	var start: Vector2 = butterfly.position()
	advance(pond,11)
	check(butterfly.name_text()=="蝴蝶" and butterfly.state=="perch" and start.distance_to(butterfly.position())>9.0,"butterfly flutters above its flower before the bee approaches")
	var resume = Field.new()
	check(resume.restore(pond.snapshot()) and resume.guards[2].position().is_equal_approx(butterfly.position()),"the restored butterfly shares the saved field clock")
	var meadow = fresh("violet")
	var perch: Vector2 = meadow.guards[2].position()
	advance(meadow,11)
	check(meadow.guards[2].name_text()=="画眉" and meadow.guards[2].position().is_equal_approx(perch),"hwamei keeps its perch until the bee approaches")

func guard_contact() -> void:
	var field = fresh()
	field.p = field.flowers[ID].p
	advance(field,1,true)
	check(field.guards[2].state == "warn" and field.guards[2].hp == 3,"new bee sees a warning before a three-hit enemy")
	var old_p: Vector2 = field.p
	var energy: float = field.energy
	var progress := 0.0
	for i in 40:
		progress = float(field.flowers[ID].progress)
		field.step(DT,Vector2.ZERO,true)
		if field.guard_hurt_left>0: break
	check(field.guard_hurt_left>0 and field.p.distance_to(old_p)>22,"standing bee is knocked off the flower")
	check(energy-field.energy>=3 and field.events.filter(func(e): return e.kind=="guard_contact").size()==1,"one lunge charges contact once")
	check(progress>0 and is_equal_approx(field.flowers[ID].progress,progress),"contact interrupts while keeping earned harvest progress")
	advance(field,2,true)
	check(is_equal_approx(field.flowers[ID].progress,progress),"continuing to hold harvest cannot bypass the interruption")
	wait_for(field,"recover")
	check(field.events.filter(func(e): return e.kind=="guard_contact").size()==1,"one pass cannot hit twice")

	var dodge = fresh()
	dodge.p = dodge.flowers[ID].p
	advance(dodge,1)
	var side: Vector2 = dodge.guards[2].direction().orthogonal()
	for i in 25:
		dodge.step(DT,side,false)
	check(not dodge.events.any(func(e): return e.kind=="guard_contact"),"moving across the committed line evades the strike")

func close_pass() -> void:
	# On open ground this timing keeps the centres at least 21.25 units apart.
	# Leaving one frame later crosses the 20-unit contact radius.
	for still_frames in [6,7]:
		var field = fresh()
		var start: Vector2 = field.guards[2].position()
		field.p = start + Vector2(55,0)
		wait_for(field,"sweep")
		for frame in 21:
			field.step(1.0/60.0,Vector2.ZERO if frame < still_frames else Vector2.RIGHT,false)
		var contacts: Array = field.events.filter(func(e): return e.kind=="guard_contact")
		check(contacts.size()==(0 if still_frames==6 else 1),"relative motion distinguishes a grazing escape from contact (%d frames)" % still_frames)

	# Fly into the very last segment of the sweep. State changes to recover on this tick.
	var last = fresh()
	var perch: Vector2 = last.guards[2].position()
	last.p = perch+Vector2(110,0)
	wait_for(last,"sweep")
	last.p = perch+Vector2(0,65)
	advance(last,6)
	last.p = last.guards[2].position()+Vector2(42,0)
	last.v = Vector2.LEFT*last.SPEED
	last.step(DT,Vector2.LEFT,false)
	check(last.guards[2].state=="recover" and last.guard_hurt_left>0,"approaching bee contacts the final moving segment before recovery")

func material_trip(region: String) -> void:
	var field = fresh(region)
	var guard = field.guards[2]
	var source: Dictionary = field.materials[2]
	var bird := region=="violet"
	var hp: int = guard.max_hp()
	check(hp==(4 if bird else 3),"regional health")
	field.p = guard.position()+Vector2(-90,0)
	field.step(DT,Vector2.ZERO,false,false,true,Vector2.LEFT)
	check(guard.hp==hp,"backward attack misses")
	field.step(DT,Vector2.ZERO,false,false,true,field.p.direction_to(guard.position()))
	check(guard.hp==hp-1,"ordinary hit removes one segment")
	var first: Dictionary = field.events.filter(func(e): return e.kind=="guard_hit").back()
	check(first.guard_slot==guard.slot and first.power==1 and first.damage==1 and not first.counter,"ordinary impact identifies exact victim and damage")
	field.step(DT,Vector2.ZERO,false,false,true,field.p.direction_to(guard.position()))
	check(guard.hp==hp-1,"no damage during cooldown")
	var clone = Field.new()
	check(clone.restore(field.snapshot()) and clone.guards[2].hp==hp-1,"midfight cold restore")
	# A lateral approach puts a bird's crossing over the flower, away from the bee.
	if bird:
		check(guard.direction().dot(guard.perch.direction_to(Vector2.ZERO))>.99,"bird commits across its flower")
		wait_for(field,"recover")
		field.p = guard.position()+Vector2(0,55)
		field.step(DT,Vector2.ZERO,false,false,true,field.p.direction_to(guard.position()))
		check(guard.hp==1,"catch a recovering bird for two segments")
		var counter: Dictionary = field.events.filter(func(e): return e.kind=="guard_hit").back()
		check(counter.counter and counter.power==1 and counter.damage==2,"recovery bonus is distinct from wing power")
	field.cargo = field.capacity()
	while guard.hp>0:
		while field.pulse_left>.00001: advance(field,1)
		field.p = guard.position()+Vector2(-88,0)
		field.step(DT,Vector2.ZERO,false,false,true,field.p.direction_to(guard.position()))
	check(field.material_count==1 and source.taken and not source.dropped,"final blow at range credits one regional reward even with full nectar bag")
	var rewards: Array = field.events.filter(func(e): return e.kind=="material_picked")
	check(rewards.size()==1 and rewards[0].world_target.is_equal_approx(guard.anchor+guard.flee_from),"one material effect starts at defeated guard")
	check(not field.events.any(func(e): return e.kind=="material_dropped"),"no pickup object spawned")
	check(clone.restore(field.snapshot()) and clone.material_count==1 and clone.guards[2].hp==0,"immediate reward survives cold restore")
	if not bird:
		var old_trip: Dictionary = field.snapshot()
		for old_name in ["蚊翅鳞","银翅粉"]:
			old_trip.last_action = old_name+" +1"
			check(clone.restore(old_trip) and clone.last_action=="蝶粉 +1" and clone.material_count==1,"previous material carries forward: "+old_name)
		check(field.last_action=="蝶粉 +1","finishing wingbeat banks butterfly powder immediately")
	advance(clone,30)
	check(clone.material_count==1,"no repeat credit after reload")
	var new_trip=fresh(region)
	check(new_trip.guards[2].hp==hp,"next visit replenishes encounter")
	new_trip.stats.owned.append("beat")
	var other = new_trip.guards[2]
	new_trip.p = other.position()+Vector2(-80,0)
	new_trip.step(DT,Vector2.ZERO,false,false,true,new_trip.p.direction_to(other.position()))
	check(other.hp==hp-2,"purchased beat changes combat in this region")
	var attack: Dictionary = new_trip.events.filter(func(e): return e.kind=="guard_hit").back()
	check(attack.power==2 and attack.damage==2,"strong wing produces one sourced two-pip impact")
	other.hp=1
	other.hit(new_trip,Vector2.RIGHT,2)
	attack = new_trip.events.filter(func(e): return e.kind=="guard_hit").back()
	check(attack.power==2 and attack.damage==1,"strong finishing stroke only reports the remaining pip")


func wind_reach() -> void:
	var f = fresh()
	f.p = f.layout.nodes[1].p
	var aim := Vector2.RIGHT
	for skill in ["base","reach"]:
		if skill=="reach": f.stats.owned.append(skill)
		f.step(DT,Vector2.ZERO,false)
		f.step(DT,Vector2.ZERO,false,false,true,aim)
		var misses: Array = f.events.filter(func(e): return e.kind=="pulse_empty")
		check(not misses.is_empty(),"one air stroke is observable")
		if misses.is_empty(): return
		var span: float = f.p.distance_to(misses.back().world_target)
		check(is_equal_approx(span,f.stats.pulse_radius()),"open wind reaches its actual radius "+skill)
	var edge: Vector2 = f.layout.nodes[0].p
	while f.Layout.walkable(f.layout,edge+Vector2.LEFT*4,0): edge.x-=4
	f.p = edge
	var end: Vector2 = f._empty_pulse_end(Vector2.LEFT)
	check(f.clear_line(edge,end) and edge.distance_to(end)<8,"wind stops at the shore boundary")

func other_routes() -> void:
	for region in ["pond","violet"]:
		var field = fresh(region)
		var source: Dictionary = field.materials[0]
		field.p = source.anchor
		for i in 50: field.step(DT,Vector2.ZERO,true,false,true)
		check(field.material_count==0 and not source.dropped,"former plant cannot award material "+region)
		field.p = field.flowers[0].p
		advance(field,1,false)
		advance(field,42,true)
		check(field.cargo>0 and field.guards[2].hp==field.guards[2].max_hp(),"near flowers can be harvested in peace")
		var guard=field.guards[2]
		field.p=guard.position()+Vector2(-90,0)
		field.step(DT,Vector2.ZERO,false,true,true,field.p.direction_to(guard.position()))
		check(field.charging and guard.hp==guard.max_hp(),"charge excludes attack")

func exclusive_inputs() -> void:
	var model = Model.new()
	check(model.transition_to("pond"),"enter field for ordinary inputs")
	var f = model.field
	var flower: Dictionary = f.flowers[0]
	f.p = flower.p
	model.step(DT,Vector2.ZERO,true,false)
	var progress: float = flower.progress
	check(progress>0 and progress<1 and f.cargo==0,"harvest alone starts a flower without early credit")
	for tick in 30:
		model.step(DT,Vector2.ZERO,true,false,true,Vector2.LEFT)
	check(is_equal_approx(flower.progress,progress) and model.harvesting_ids.is_empty(),"overlapping inputs cannot harvest through an empty swing or cooldown")
	model.step(DT,Vector2.ZERO,true,false)
	check(is_equal_approx(flower.progress,progress),"releasing only attack does not restart harvesting")
	model.step(DT,Vector2.ZERO,false,false)
	for tick in 40:
		model.step(DT,Vector2.ZERO,true,false)
	check(f.cargo==1 and model.cargo.blue==1 and flower.stock==0,"fresh harvest press finishes flower and credits exactly one nectar")
	var guard = f.guards[2]
	f.p = guard.position()+Vector2(-70,0)
	var before: float = f.harvest_seconds
	for tick in 14:
		model.step(DT,Vector2.ZERO,true,false,true,f.p.direction_to(guard.position()))
	check(guard.hp<guard.max_hp() and is_equal_approx(before,f.harvest_seconds),"successful hit and cooldown frames never advance a flower")

func legacy_pending_reward() -> void:
	var model = Model.new()
	model.transition_to("pond")
	var saved: Dictionary = model.to_payload()
	var state: Dictionary = bytes_to_var(Marshalls.base64_to_raw(saved.field))
	var guard: Dictionary = state.encounters[2]
	guard.hp = 0
	guard.state = "flee"
	guard.flee_from = Vector2(-38,-28)
	var item: Dictionary = state.materials[2]
	item.phase = "fading"
	item.phase_duration = Field.DROP_SECONDS
	item.dropped = true
	item.drop_origin = state.flowers[ID].p+guard.flee_from
	item.drop_end = item.drop_origin+Vector2(12,0)
	item.p = item.drop_origin
	state.population_version = 2
	saved.field = Marshalls.raw_to_base64(var_to_bytes(state))
	var loaded = Model.new()
	check(loaded.restore_payload(saved),"load previous-version airborne scale")
	check(loaded.materials.fiber==1 and loaded.field.material_count==1 and loaded.field.materials[2].taken,"pending scale credited to wallet and trip")
	var again = Model.new()
	check(again.restore_payload(loaded.to_payload()) and again.materials.fiber==1 and again.field.material_count==1,"re-saving settled reward cannot pay twice")

func regional_save() -> void:
	var model=Model.new()
	check(model.transition_to("pond"),"ordinary exit")
	var f=model.field
	var g=f.guards[2]
	f.p=g.position()+Vector2(-90,0)
	model.step(DT,Vector2.ZERO,false,false,true,f.p.direction_to(g.position()))
	var next=Model.new()
	check(next.restore_payload(model.to_payload()) and next.field.guards[2].hp==2,"regional save restores fight")
	var invalid: Dictionary=f.snapshot()
	invalid.encounters[2].time=1000
	check(not next.field.restore(invalid) and next.field.guards[2].hp==2,"invalid encounter is transactional")
	f.energy=.001
	model.step(DT,Vector2.ZERO,false,false)
	check(model.at_home() and model.field==null,"exhaustion preserves rescue")
