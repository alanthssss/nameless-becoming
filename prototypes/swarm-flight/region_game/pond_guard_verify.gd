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
		if field.guard_state == state: return
		advance(field,1)
	check(false,"reach "+state)

func _initialize() -> void:
	guard_contact()
	close_pass()
	fiber_trip()
	other_routes()
	regional_save()
	print("Pond guard: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)

func guard_contact() -> void:
	var field = fresh()
	field.p = field.flowers[ID].p
	advance(field,1,true)
	check(field.guard_state == "warn" and field.guard_hp == 3,"new bee sees a warning before a three-hit enemy")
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
	var side: Vector2 = dodge.guard_warning_direction().orthogonal()
	for i in 25:
		dodge.step(DT,side,false)
	check(not dodge.events.any(func(e): return e.kind=="guard_contact"),"moving across the committed line evades the strike")

func close_pass() -> void:
	# On open ground this timing keeps the centres at least 21.25 units apart.
	# Leaving one frame later crosses the 20-unit contact radius.
	for still_frames in [6,7]:
		var field = fresh()
		var start: Vector2 = field.guard_position()
		field.p = start + Vector2(55,0)
		wait_for(field,"sweep")
		for frame in 21:
			field.step(1.0/60.0,Vector2.ZERO if frame < still_frames else Vector2.RIGHT,false)
		var contacts: Array = field.events.filter(func(e): return e.kind=="guard_contact")
		check(contacts.size()==(0 if still_frames==6 else 1),"relative motion distinguishes a grazing escape from contact (%d frames)" % still_frames)

	# Fly into the very last segment of the sweep. State changes to recover on this tick.
	var last = fresh()
	var perch: Vector2 = last.guard_position()
	last.p = perch+Vector2(110,0)
	wait_for(last,"sweep")
	last.p = perch+Vector2(0,65)
	advance(last,6)
	last.p = last.guard_position()+Vector2(42,0)
	last.v = Vector2.LEFT*last.SPEED
	last.step(DT,Vector2.LEFT,false)
	check(last.guard_state=="recover" and last.guard_hurt_left>0,"approaching bee contacts the final moving segment before recovery")

func fiber_trip() -> void:
	var field = fresh()
	var source: Dictionary = field.materials[Field.GUARD_MATERIAL_ID]
	check(field.guard_carries_fiber() and not Field.available(source),"guard carries the allocation of the original empty husk")
	check(field.materials.filter(func(m): return m.enabled and Field.available(m)).size()==2,"two ordinary ripe fiber sources remain at starting abundance")
	var rest: Vector2 = field.guard_position()
	field.p = rest+Vector2(-110,0)
	var aim: Vector2 = field.p.direction_to(rest)
	var energy: float = field.energy
	field.step(DT,Vector2.ZERO,false,false,true,-aim)
	check(field.guard_hp==3 and energy-field.energy<.1,"backward pulse misses without spending two stamina")
	field.step(DT,Vector2.ZERO,false,false,true,field.p.direction_to(field.guard_position()))
	check(field.guard_hp==2 and is_equal_approx(energy-field.energy,2+.6*2*DT),"aimed hit removes one segment for two stamina")
	var copy = Field.new()
	check(copy.restore(field.snapshot()) and copy.guard_hp==2 and copy.guard_carries_fiber(),"resume after first hit preserves carried fiber and HP")
	field.step(DT,Vector2.ZERO,false,false,true,field.p.direction_to(field.guard_position()))
	check(field.guard_hp==2,"holding pulse cannot deal damage during cooldown")
	for expected in [1,0]:
		while field.pulse_left>.00001: advance(field,1)
		field.p = field.guard_position()+Vector2(-94,0)
		field.step(DT,Vector2.ZERO,false,false,true,field.p.direction_to(field.guard_position()))
		check(field.guard_hp==expected,"one segment per ready aimed pulse")
	check(field.material_count==0 and source.dropped and not field.guard_carries_fiber(),"final hit releases a physical tuft before credit")
	var source_at: Vector2 = source.p
	field.p = field.layout.nodes[0].p
	advance(field,7)
	check(source.dropped and source_at.distance_to(source.p)>1,"released fiber moves from the guard")
	copy = Field.new()
	check(copy.restore(field.snapshot()) and copy.materials[Field.GUARD_MATERIAL_ID].p.is_equal_approx(source.p),"save while drifting restores the same tuft")
	copy.p = copy.materials[Field.GUARD_MATERIAL_ID].p
	advance(copy,1)
	check(copy.material_count==1 and not copy.materials[Field.GUARD_MATERIAL_ID].dropped,"flying into the tuft credits its original source once")
	var after = Field.new()
	check(after.restore(copy.snapshot()),"save after collecting restores")
	advance(after,28)
	check(after.material_count==1 and after.guard_state=="away" and after.guard_hp==0,"defeated guard and single pickup persist")
	advance(field,245)
	check(field.material_count==0 and not source.dropped and not Field.available(source),"unclaimed guard fiber expires without credit")
	check(field.material_host_anchor(source).distance_to(rest)<120,"first outing shows the emptied husk beside the carrying guard")
	var next = fresh()
	check(next.guard_hp==3 and next.guard_carries_fiber(),"next outing starts a fresh optional encounter")

func other_routes() -> void:
	var field = fresh()
	var head: Dictionary = field.materials[0]
	field.p = head.anchor+Vector2(-4,0)
	field.step(DT,Vector2.ZERO,false,false,true,Vector2.RIGHT)
	check(field.material_count==1 and field.guard_hp==3,"ordinary pond fiber can be collected with no combat")
	var flower: Dictionary = field.flowers[0]
	field.p = flower.p
	advance(field,42,true)
	check(field.cargo>0 and field.guard_hp==3,"starting flowers can still be harvested in peace")
	var violet = fresh("violet")
	check(violet.guard_state=="none" and not violet.snapshot().has("guard"),"violet retains its existing sources")
	var charging = fresh()
	charging.p = charging.flowers[ID].p
	charging.step(DT,Vector2.ZERO,false,true,true,charging.p.direction_to(charging.guard_position()))
	check(charging.charging and charging.guard_hp==3,"simultaneous charge excludes the attack")

func regional_save() -> void:
	var model = Model.new()
	check(model.transition_to("pond"),"normal departure enters pond")
	model.field.p = model.field.guard_position()+Vector2(-90,0)
	model.step(DT,Vector2.ZERO,false,false,true,model.field.p.direction_to(model.field.guard_position()))
	check(model.events.any(func(e): return e.kind=="pulse" and e.get("guard_hit",false) and e.has("to")),"regional game renders aimed pulses on the guard")
	var data: Dictionary = model.to_payload()
	var clone = Model.new()
	check(clone.restore_payload(data) and clone.field.guard_hp==2 and clone.p==model.p,"regional save round-trip preserves fight and position")
	var decoded: Dictionary = bytes_to_var(Marshalls.base64_to_raw(data.field))
	decoded.guard.time = 1000.0
	data.field = Marshalls.raw_to_base64(var_to_bytes(decoded))
	var before: Dictionary = clone.to_payload()
	check(not clone.restore_payload(data) and clone.to_payload()==before,"malformed guard data cannot partially replace a profile")
	var legacy: Dictionary = model.field.snapshot()
	legacy.erase("guard")
	# Before the carrier existed the same slot could already contain a loose tuft.
	var old_source: Dictionary = legacy.materials[Field.GUARD_MATERIAL_ID]
	old_source.phase="fading"
	old_source.phase_time=.23
	old_source.phase_duration=Field.DROP_SECONDS
	old_source.dropped=true
	old_source.p=old_source.anchor+Vector2(7,0)
	var saved_sources: Array=legacy.materials.duplicate(true)
	var old_field=Field.new()
	check(old_field.restore(legacy) and not old_field.guard_carries_fiber() and old_field.materials==saved_sources,"older pond retains a previously detached tuft")
	check(old_field.material_host_anchor(old_field.materials[Field.GUARD_MATERIAL_ID])==old_source.anchor,"legacy husk stays in its original position")
	model.field.energy=.001
	model.step(DT,Vector2.ZERO,false,false,true)
	check(model.at_home() and model.field==null,"exhaustion during the encounter still returns home")
