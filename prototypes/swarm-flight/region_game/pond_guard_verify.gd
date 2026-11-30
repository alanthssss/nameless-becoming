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
	guard_contact()
	close_pass()
	for region in ["pond","violet"]: material_trip(region)
	other_routes()
	regional_save()
	print("Pond guard: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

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
	while guard.hp>0:
		while field.pulse_left>.00001: advance(field,1)
		field.p = guard.position()+Vector2(-88,0)
		field.step(DT,Vector2.ZERO,false,false,true,field.p.direction_to(guard.position()))
	check(source.dropped and field.material_count==0,"visible reward precedes wallet credit")
	check(clone.restore(field.snapshot()) and clone.materials[2].p==source.p,"resume drifting reward")
	advance(clone,8)
	clone.cargo = clone.capacity()
	clone.p = clone.materials[2].p
	advance(clone,1)
	check(clone.material_count==1 and not clone.materials[2].dropped,"full nectar bag accepts the separate reward")
	var after = Field.new()
	check(after.restore(clone.snapshot()) and after.guards[2].hp==0,"defeat and pickup persist")
	advance(after,30)
	check(after.material_count==1,"no repeat credit")
	advance(field,245)
	check(not source.dropped and field.material_count==0,"missed reward expires")
	var new_trip=fresh(region)
	check(new_trip.guards[2].hp==hp,"next visit replenishes encounter")
	new_trip.stats.owned.append("beat")
	var other = new_trip.guards[2]
	new_trip.p = other.position()+Vector2(-80,0)
	new_trip.step(DT,Vector2.ZERO,false,false,true,new_trip.p.direction_to(other.position()))
	check(other.hp==hp-2,"purchased beat changes combat in this region")

func other_routes() -> void:
	for region in ["pond","violet"]:
		var field = fresh(region)
		var source: Dictionary = field.materials[0]
		field.p = source.anchor
		for i in 50: field.step(DT,Vector2.ZERO,true,false,true)
		check(field.material_count==0 and not source.dropped,"former plant cannot award material "+region)
		field.p = field.flowers[0].p
		advance(field,42,true)
		check(field.cargo>0 and field.guards[2].hp==field.guards[2].max_hp(),"near flowers can be harvested in peace")
		var guard=field.guards[2]
		field.p=guard.position()+Vector2(-90,0)
		field.step(DT,Vector2.ZERO,false,true,true,field.p.direction_to(guard.position()))
		check(field.charging and guard.hp==guard.max_hp(),"charge excludes attack")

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
